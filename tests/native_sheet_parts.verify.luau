--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
	type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
	type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
	type FrameNativeProps = typeof(require("@repo/tools/typecheck/aliases").FrameNativeProps)

	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local Navigation = require("../src/ui/navigation_props")
	local overlay = require("./lib/overlay_world")
	local release = require("../src/ui/sheet_release")
	local bindThemes = require("../src/ui/themes")
	local themes = bindThemes(Compose)
	local fantasy = assert((require("../examples/themes/fantasy_ornate").build(themes)))
	local parchment = assert((require("../examples/themes/fantasy_parchment").build(themes)))
	local V2 = require("./lib/native_engine").types.Vector2
	local expect = Verify.expect
	local LONG = string.rep("A long line of body copy that wraps across the sheet. ", 40)
	local noop = function() end
	local builders: { [unknown]: (Facet.Controls, Facet.Host) -> unknown } = setmetatable({}, { __mode = "k" })

	type MountOptions = {
		read detent: string?,
		read shown: Compose.Value<boolean>?,
		read room: Vector2?,
		read unsettled: boolean?,
		read motionLevel: ("normal" | "limited" | "none")?,
		read theme: Facet.Input<Facet.ReadOnlyThemePackage>?,
		read environment: typeof(require("@repo/tools/typecheck/aliases").ControlOptions.environment),
	}

	type Mounted = overlay.World & {
		detent: Compose.Value<string>,
		shown: Compose.Value<boolean>,
		builds: () -> number,
		poke: (node: Instance, key: string, value: unknown) -> (),
		panel: () -> Frame,
		grabber: () -> TextButton,
		close: () -> TextButton,
		room: () -> ScrollingFrame,
		body: () -> ScrollingFrame,
		press: (name: string, root: Instance?) -> (),
		selected: () -> string,
		prefer: (kind: Enum.PreferredInput) -> (),
		kb: (height: number, visible: boolean, width: number?) -> (),
	}

	local function built(fn: (Facet.Controls, Facet.Host) -> unknown): unknown
		local token = {}
		builders[token] = fn
		return token
	end

	local function act(
		id: string,
		role: ("default" | "cancel" | "destructive")?,
		fn: (() -> ())?,
		label: string?
	): OverlayAction
		return { id = id, label = label or id, role = role, onActivate = fn or noop }
	end

	local function mount(extra: {}?, options: MountOptions?, setup: overlay.Setup?): Mounted
		local o: MountOptions = options or {}
		local detent, shown, builds = Compose.cell(o.detent or "medium"), o.shown or Compose.cell(true), 0
		local w = overlay.new(function(UI, Host)
			local spec: Facet.SheetSpec = {
				isPresented = shown,
				detent = detent,
				title = "Race details",
				content = function(): Instance
					builds += 1
					return Host.TextLabel "Copy" { Text = LONG, TextWrapped = true }
				end,
			}
			local parts: { [string]: unknown } = {}
			for key, value in extra or {} do
				local build = builders[value]
				parts[key] = if build then build(UI, Host) else value
			end
			Nodes.merge(spec, parts)
			return UI.Sheet "Sheet"(spec)
		end, { motionLevel = o.motionLevel, theme = o.theme, environment = o.environment }, setup)
		local modal = w.find("Modal")
		if modal then
			w.engine.environment.poke(modal, "AbsoluteSize", o.room or V2.new(800, 600))
		end
		if not o.unsettled then
			w.advance(1 / 300, 2)
		end
		local function poke(node: Instance, key: string, value: unknown)
			w.engine.environment.poke(node, key, value)
		end
		return Nodes.extend(w, {
			detent = detent,
			shown = shown,
			builds = function(): number
				return builds
			end,
			poke = poke,
			panel = function(): Frame
				return w.get("SheetPanel", "Frame")
			end,
			grabber = function(): TextButton
				return w.get("Grabber", "TextButton")
			end,
			close = function(): TextButton
				return w.get("Close", "TextButton")
			end,
			room = function(): ScrollingFrame
				return w.get("Room", "ScrollingFrame")
			end,
			body = function(): ScrollingFrame
				return w.get("SheetContent", "ScrollingFrame")
			end,
			press = function(name: string, root: Instance?)
				Nodes.fire(w.get(name, "TextButton", root).Activated)
			end,
			selected = function(): string
				return if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"
			end,
			prefer = function(kind: Enum.PreferredInput)
				poke(w.input, "PreferredInput", kind)
			end,
			kb = function(height: number, visible: boolean, width: number?)
				if visible or height == 0 then
					poke(w.input, "OnScreenKeyboardSize", V2.new(width or 800, height))
				end
				poke(w.input, "OnScreenKeyboardVisible", visible)
			end,
		})
	end

	local function content(w: Mounted, height: number)
		w.poke(
			assert(w.get("SheetFlow", "Frame"):FindFirstChildWhichIsA("UIListLayout")),
			"AbsoluteContentSize",
			V2.new(500, height - 16)
		)
	end

	local function sheetInsets(w: Mounted): { left: number, top: number, right: number, bottom: number }
		local room, panel = w.room(), w.panel()
		return {
			left = room.Position.X.Offset,
			top = room.Position.Y.Offset,
			right = -room.Size.X.Offset - room.Position.X.Offset,
			bottom = panel.Size.Y.Offset - room.Size.Y.Offset - room.Position.Y.Offset,
		}
	end

	local function insetSides(w: Mounted): string
		local inset = sheetInsets(w)
		return `{inset.top} {inset.right} {inset.bottom} {inset.left}`
	end

	local function sides(padding: UIPadding): string
		return `{padding.PaddingTop.Offset} {padding.PaddingRight.Offset} {padding.PaddingBottom.Offset} {padding.PaddingLeft.Offset}`
	end

	local function refuseAll(changes: { {} }, opts: MountOptions?)
		for _, change in changes do
			expect((pcall(function()
				mount(change, opts).stop()
			end))):toBe(false)
		end
	end

	local function dragMove(
		w: Mounted,
		drag: UIDragDetector,
		x0: number,
		y0: number,
		x1: number,
		y1: number,
		dt: number?
	)
		Nodes.fire(drag.DragStart, V2.new(x0, y0))
		if dt then
			w.tick(dt)
		end
		Nodes.fire(drag.DragContinue, V2.new(x1, y1))
		if dt then
			w.tick(dt)
		end
		Nodes.fire(drag.DragEnd)
	end

	local function suite(title: string, body: (c: (name: string, run: (Verify.Context) -> (), id: string?) -> ()) -> ())
		local prefix = `native_sheet_parts::{title}::`
		verifyHarness:suite(title, function()
			body(function(name: string, run: (Verify.Context) -> (), id: string?)
				if id == "" then
					verifyHarness:case(name, run)
				else
					verifyHarness:case(name, { id = id or (prefix .. name), run = run })
				end
			end)
		end)
	end

	suite("native Sheet: placement, width, title and close", function(c)
		c("lets the model reject and later accept dismissal without rebuilding the draft", function()
			for _, route in { "Close", "Grabber", "ModalBack", "DismissTarget", "Drag", "SideDrag" } do
				local shown, accept, requests = Compose.cell(true), false, 0
				local w = mount({
					detents = { "medium" },
					placement = if route == "SideDrag" then "side" else "bottom",
					closeButton = if route == "Close" then true else nil,
					onPresentedChange = function(nextValue: boolean)
						expect(nextValue):toBe(false)
						requests += 1
						if accept then
							shown:set(nextValue)
						end
					end,
				}, { shown = shown, motionLevel = "none" })
				local body = w.get("Copy", "TextLabel")
				local function dismiss()
					if route == "ModalBack" then
						Nodes.fire(w.action(route).Pressed)
					elseif route == "Drag" or route == "SideDrag" then
						w.tick(0.5)
						local drag = assert(w.grabber():FindFirstChildWhichIsA("UIDragDetector"))
						dragMove(
							w,
							drag,
							0,
							0,
							if route == "SideDrag" then 500 else 0,
							if route == "SideDrag" then 0 else 500
						)
					else
						w.press(route)
					end
				end
				dismiss()
				expect(requests == 1):toBeTrueWith(route .. " should request dismissal once")
				expect(shown:peek()):toBe(true)
				expect(w.get("Copy", "TextLabel")):toBe(body)
				expect(w.builds()):toBe(1)
				accept = true
				dismiss()
				expect(requests):toBe(2)
				expect(shown:peek()):toBe(false)
				w.stop()
			end
		end, "native_sheet_parts::guarded-dismissal")

		c("keeps background input blocked through a nested Sheet", function()
			local shown, child = Compose.cell(false), Compose.cell(false)
			local w = overlay.new(function(UI, Host)
				local props: FrameNativeProps = {
					Host.TextButton "HUDAction" { Text = "Shop", Selectable = true },
					UI.Sheet "Shop" {
						isPresented = shown,
						title = "Shop",
						content = function()
							local body: FrameNativeProps = {
								UI.Button "ParentAction" { label = "More" },
								UI.Sheet "More" {
									isPresented = child,
									title = "More",
									content = function()
										return UI.Button "ChildAction" { label = "Buy" }
									end,
								},
							}
							return Host.Frame(body)
						end,
					},
				}
				return Host.Frame(props)
			end)
			shown:set(true)
			child:set(true)
			for _, name in { "HUDAction", "ParentAction" } do
				local target = w.get(name, "TextButton")
				w.gui.SelectedObject = target
				expect(w.gui.SelectedObject == target):toBe(false)
			end
			expect(w.get("ChildAction", "TextButton").Interactable):toBe(true)
			child:set(false)
			local hud = w.get("HUDAction", "TextButton")
			w.gui.SelectedObject = hud
			expect(w.gui.SelectedObject == hud):toBe(false)
			expect(w.get("ParentAction", "TextButton").Interactable):toBe(true)
			shown:set(false)
			expect(hud.Interactable):toBe(true)
			w.stop()
		end, "native_sheet_parts::nested-modal-native-input")

		c("blocks native background actions and restores them after closing", function()
			local shown = Compose.cell(false)
			local w = overlay.new(function(UI, Host)
				local props: FrameNativeProps = {
					Host.TextButton "HUDAction" { Text = "Shop", Selectable = true, Interactable = true },
					Host.TextButton "DisabledAction" { Text = "Unavailable", Selectable = false, Interactable = false },
					UI.Sheet "Shop" {
						isPresented = shown,
						title = "Shop",
						content = function()
							return UI.Button "Buy" { label = "Buy" }
						end,
					},
				}
				return Host.Frame(props)
			end)
			local button, disabled = w.get("HUDAction", "TextButton"), w.get("DisabledAction", "TextButton")
			for _ = 1, 2 do
				shown:set(true)
				w.gui.SelectedObject = button
				expect(w.gui.SelectedObject == button):toBe(false)
				expect(w.get("Buy", "TextButton").Interactable):toBe(true)
				shown:set(false)
				expect(button.Interactable):toBe(true)
				expect(button.Selectable):toBe(true)
				expect(disabled.Interactable):toBe(false)
				expect(disabled.Selectable):toBe(false)
			end
			w.stop()
		end, "native_sheet_parts::modal-native-input")

		c("a gamepad lands on the task, not Close; initialFocus names where", function()
			type Case = { initialFocus: (string | () -> string?)?, expect: string }
			local cases: { Case } = {
				{ expect = "Blade" },
				{ initialFocus = "Speed", expect = "Speed" },
				{
					initialFocus = function(): string?
						return "Storage"
					end,
					expect = "Storage",
				},
				{ initialFocus = "Missing", expect = "Blade" },
			}
			for _, item in cases do
				local w = mount({
					placement = "center",
					closeButton = true,
					initialFocus = item.initialFocus,
					content = built(function(UI, Host)
						return Host.Frame {
							UI.Button "Blade" { label = "Blade" },
							Host.Frame "Speed" { UI.Button "Buy" { label = "Buy speed" } },
							UI.Button "Storage" { label = "Storage" },
						}
					end),
				}, { shown = Compose.cell(false), motionLevel = "none" })
				w.prefer(w.Enum.PreferredInput.Gamepad)
				w.shown:set(true)
				w.advance(1 / 60, 3)
				local selected = w.gui.SelectedObject
				local name = if selected
					then (if selected.Name == "Buy" then assert(selected.Parent).Name else selected.Name)
					else "nil"
				expect(name):toBe(item.expect)
				w.stop()
			end
		end, "native_sheet_parts::gamepad-entry-skips-close")

		c("gamepad entry skips hidden targets and hero Close, and waits for late content", function()
			local calls = 0
			local hidden = mount({
				placement = "center",
				closeButton = true,
				initialFocus = function(): string?
					calls += 1
					return "Secret"
				end,
				content = built(function(UI, Host)
					return Host.Frame {
						Host.Frame "Folded" { Visible = false, UI.Button "Secret" { label = "Secret" } },
						UI.Button "Visible" { label = "Visible" },
					}
				end),
			}, { shown = Compose.cell(false), motionLevel = "none" })
			hidden.prefer(hidden.Enum.PreferredInput.Gamepad)
			hidden.shown:set(true)
			hidden.advance(1 / 60, 30)
			expect(hidden.selected()):toBe("Visible")
			expect(calls):toBe(1)
			hidden.stop()

			local hero = mount({
				placement = "center",
				closeButton = true,
				header = false,
				hero = built(function(_, Host)
					return { height = 120, content = Host.TextLabel "Banner" { Text = "Lobby" } }
				end),
				content = built(function(UI)
					return UI.Button "Continue" { label = "Continue" }
				end),
			}, { shown = Compose.cell(false), motionLevel = "none" })
			hero.prefer(hero.Enum.PreferredInput.Gamepad)
			hero.shown:set(true)
			hero.advance(1 / 60, 3)
			expect(hero.selected()):toBe("Continue")
			hero.stop()

			for _, item in
				{
					{ role = "default" :: "default", expected = "Claim" },
					{ role = "destructive" :: "destructive", expected = "Later" },
				}
			do
				local reward = mount({
					placement = "center",
					content = built(function(_, Host)
						return Host.TextLabel "Reward" { Text = "Daily reward" }
					end),
					actions = { act("Later", "cancel"), act("Claim", item.role) },
				}, { shown = Compose.cell(false), motionLevel = "none" })
				reward.prefer(reward.Enum.PreferredInput.Gamepad)
				reward.shown:set(true)
				reward.advance(1 / 60, 3)
				expect(reward.selected()):toBe(item.expected)
				reward.stop()
			end

			local ready = Compose.cell(false)
			local late = mount({
				placement = "center",
				closeButton = true,
				content = built(function(UI, Host)
					return Host.Frame {
						Compose.show(ready, function()
							return UI.Button "Row" { label = "Row" }
						end),
					}
				end),
			}, { shown = Compose.cell(false), motionLevel = "none" })
			late.prefer(late.Enum.PreferredInput.Gamepad)
			late.shown:set(true)
			late.advance(1 / 60, 3)
			expect(late.selected()):toBe("Close")
			ready:set(true)
			late.advance(1 / 60, 3)
			expect(late.selected()):toBe("Close")
			late.size(late.get("Row", "TextButton"), 120, 44)
			late.advance(1 / 60, 3)
			expect(late.selected()):toBe("Row")
			late.stop()
		end, "native_sheet_parts::gamepad-entry-edges")

		c("a gamepad still lands on Close when the sheet has nothing else to act on", function()
			local w = mount({ placement = "center", closeButton = true }, { shown = Compose.cell(false) })
			w.prefer(w.Enum.PreferredInput.Gamepad)
			w.shown:set(true)
			w.advance(1 / 60, 3)
			expect(w.selected()):toBe("Close")
			w.stop()
		end, "native_sheet_parts::gamepad-entry-close-fallback")

		c("relinks Close when the first body control hides or leaves while the sheet is open", function()
			local pinned, grouped = Compose.cell(true), Compose.cell(true)
			local w = mount({
				placement = "center",
				closeButton = true,
				content = built(function(UI, Host)
					return Host.Frame {
						Host.Frame "Group" { Visible = pinned, UI.Button "ActivatePin" { label = "Pin" } },
						Compose.show(grouped, function()
							return UI.Button "Quest" { label = "Quest" }
						end),
						UI.Button "Track" { label = "Track" },
					}
				end),
			}, { motionLevel = "none" })
			local close = w.close()
			expect(close.NextSelectionDown):toBe(w.get("ActivatePin", "TextButton"))
			pinned:set(false)
			w.advance(1 / 60, 2)
			expect(close.NextSelectionDown):toBe(w.get("Quest", "TextButton"))
			expect(w.get("Quest", "TextButton").NextSelectionUp):toBe(close)
			grouped:set(false)
			w.advance(1 / 60, 2)
			expect(close.NextSelectionDown):toBe(w.get("Track", "TextButton"))
			expect(close.NextSelectionRight):toBe(w.get("Track", "TextButton"))
			w.stop()
		end, "native_sheet_parts::close-relinks-removed-entry")

		local three: { Facet.PickerOption<string> } = {
			{ value = "easy", label = "Easy" },
			{ value = "normal", label = "Normal" },
			{ value = "hard", label = "Hard" },
		}

		c("routes Close to the selected segment of a picker that leads the body", function()
			local mode = Compose.cell("hard")
			local w = mount({
				closeButton = true,
				content = built(function(UI)
					return UI.VStack "Form" {
						UI.Picker "Mode" { style = "segmented", selected = mode, options = three },
						UI.Button "Start" { label = "Start" },
					}
				end),
			})
			local close = w.close()
			expect(close.NextSelectionDown.Name):toBe("hard")
			expect(w.get("hard", "TextButton").NextSelectionUp):toBe(close)
			mode:set("easy")
			w.advance(1 / 300, 2)
			expect(close.NextSelectionDown.Name):toBe("easy")
			expect(w.get("hard", "TextButton").NextSelectionUp == close):toBe(false)
			w.stop()
		end, "native_sheet_parts::close-enters-selected-segment")

		c("routes Close through each change of a leading picker's selection and options", function()
			local styles: { "segmented" | "radioGroup" } = { "segmented", "radioGroup" }
			local function opened(picker: (Facet.Controls) -> GuiObject)
				local w = mount({
					closeButton = true,
					content = built(function(UI)
						return UI.VStack "Form" { picker(UI), UI.Button "Start" { label = "Start" } }
					end),
				}, { motionLevel = "none" })
				return w.stop,
					function(expected: string)
						w.advance(1 / 60, 2)
						expect(w.close().NextSelectionDown.Name):toBe(expected)
					end
			end
			for _, style in styles do
				local mode = Compose.cell("normal")
				local stop, enters = opened(function(UI)
					return UI.Picker "Mode" { style = style, selected = mode, options = three }
				end)
				enters("normal")
				for _, key in { "hard", "easy", "hard", "absent", "normal" } do
					mode:set(key)
					enters(if key == "absent" then "easy" else key)
				end
				stop()

				local offered = Compose.cell(three)
				local stopOffered, entersOffered = opened(function(UI)
					return UI.Picker "Mode" { style = style, selected = mode, options = offered }
				end)
				entersOffered("normal")
				offered:set({ three[1], three[3] })
				entersOffered("easy")
				offered:set({ three[1], three[3], three[2] })
				entersOffered("normal")
				mode:set("hard")
				entersOffered("hard")
				stopOffered()

				local chosen = Compose.cell({ normal = true, hard = true } :: { [string]: boolean })
				local stopSeveral, entersSeveral = opened(function(UI)
					local picker = UI.Picker "Mode"
					local spec: Navigation.MultiplePickerSpecInput<string> = {
						style = style,
						multiple = true,
						selected = chosen,
						options = three,
					}
					return picker<<string>>(spec)
				end)
				entersSeveral("normal")
				chosen:set({ hard = true })
				entersSeveral("hard")
				chosen:set({ normal = true, hard = true })
				entersSeveral("normal")
				chosen:set({})
				entersSeveral("easy")
				stopSeveral()
			end
		end, "native_sheet_parts::close-follows-leading-picker")

		c("follows a picker that mounts after the sheet opens and one that replaces it", function()
			local offered, mode = Compose.cell(false), Compose.cell("hard")
			local w = mount({
				closeButton = true,
				content = built(function(UI, Host)
					return Host.Frame {
						Host.Frame "Slot" {
							Compose.show(offered, function()
								return UI.Picker "Mode" { style = "segmented", selected = mode, options = three }
							end),
						},
						UI.Button "Start" { label = "Start" },
					}
				end),
			}, { motionLevel = "none" })
			local function enters(expected: string)
				w.advance(1 / 60, 2)
				local close, target = w.close(), w.get(expected, "TextButton")
				expect(close.NextSelectionDown):toBe(target)
				expect(target.NextSelectionUp):toBe(close)
			end
			enters("Start")
			offered:set(true)
			enters("hard")
			mode:set("easy")
			enters("easy")
			offered:set(false)
			enters("Start")
			offered:set(true)
			enters("easy")
			mode:set("normal")
			enters("normal")
			w.stop()
		end, "native_sheet_parts::close-follows-late-picker")

		c("routes Close to footer actions when the body has only text", function()
			local w = mount({ placement = "center", actions = { act("Buy") } })
			expect(w.body().Selectable):toBe(false)
			expect(w.body().SelectionGroup):toBe(false)
			expect(w.room().SelectionGroup):toBe(false)
			expect(w.close().NextSelectionDown):toBe(w.get("Buy", "TextButton"))
			expect(w.get("Buy", "TextButton").NextSelectionUp):toBe(w.close())
			w.stop()
		end, "native_sheet_parts::text-body-footer-selection")

		c("arrival wrapper releases supplied hero content before destroying its ancestors", function()
			local banner: Instance? = nil
			local w = mount({
				header = false,
				hero = built(function(_, Host)
					banner = Host.TextLabel "Banner" { Text = "Lobby" }
					return { height = 140, content = banner }
				end),
			}, { motionLevel = "none" }, { runService = true, preRender = true })
			for _ = 1, 3 do
				expect(w.get("OverlayArrival", "Frame") ~= nil):toBe(true)
				w.shown:set(false)
				w.advance(2, 60)
				expect(w.find("OverlayArrival") == nil):toBe(true)
				expect(not w.engine.environment.isAlive(assert(banner))):toBe(false)
				w.shown:set(true)
				w.advance(1 / 30, 2)
				expect(assert(banner):IsDescendantOf(w.get("Hero", "Frame"))):toBe(true)
			end
			w.stop()
		end, "native_sheet_parts::arrival-keeps-hero")

		c("hero close replaces the grabber and enters body controls without self links", function()
			for _, interactiveBody in { false, true } do
				local w = mount({
					header = false,
					closeButton = true,
					hero = { height = 140, image = "rbxassetid://1" },
					actions = { act("Join") },
					content = built(function(UI, Host)
						return if interactiveBody
							then UI.Button "Continue" { label = "Continue" }
							else Host.TextLabel "Copy" { Text = "Lobby details" }
					end),
				})
				local close, grabber = w.close(), w.grabber()
				expect(grabber.Visible or grabber.Selectable):toBe(false)
				expect(close.NextSelectionUp == grabber):toBe(false)
				expect(close.NextSelectionDown == close):toBe(false)
				if interactiveBody then
					expect(close.NextSelectionDown == w.get("Continue", "TextButton")):toBe(true)
				end
				w.stop()
			end
		end, "native_sheet_parts::hero-close-selection")

		c("keeps pinned regions in layout units under an ancestor scale", function()
			local w = mount(
				{ detents = { "hug", "large" }, actions = { act("Go") } },
				{ detent = "hug", motionLevel = "none" }
			)
			w.size(w.get("Modal", "Frame"), 400, 300)
			for _, probe in w.all("LayoutUnit", "GuiObject") do
				w.size(probe, 50, 0.5)
			end
			w.size(w.get("Header", "Frame"), 250, 22)
			w.size(w.get("Actions", "Frame"), 250, 22)
			w.poke(
				assert(w.get("SheetFlow", "Frame"):FindFirstChildWhichIsA("UIListLayout")),
				"AbsoluteContentSize",
				V2.new(250, 142)
			)
			expect(w.panel().Size.Y.Offset):toBe(464)
			expect(w.body().Size.Y.Offset):toBe(308)
			w.stop()
		end)

		c("shows Popover Close only for compact or covering modal content and explicit overrides", function()
			type Policy = {
				modal: boolean,
				closeButton: boolean?,
				width: number,
				height: number,
				bodyW: number,
				bodyH: number,
				expected: boolean,
			}
			for _, p: Policy in
				{
					{ modal = true, width = 800, height = 600, bodyW = 200, bodyH = 100, expected = false },
					{ modal = true, width = 390, height = 844, bodyW = 200, bodyH = 100, expected = true },
					{ modal = true, width = 800, height = 600, bodyW = 760, bodyH = 560, expected = true },
					{ modal = false, width = 390, height = 844, bodyW = 200, bodyH = 100, expected = false },
					{
						modal = false,
						closeButton = true,
						width = 800,
						height = 600,
						bodyW = 200,
						bodyH = 100,
						expected = true,
					},
					{
						modal = true,
						closeButton = false,
						width = 390,
						height = 844,
						bodyW = 200,
						bodyH = 100,
						expected = false,
					},
				}
			do
				local shown = Compose.cell(true)
				local w = overlay.new(function(UI, Host)
					return UI.Popover {
						isPresented = shown,
						onPresentedChange = function(v: boolean)
							shown:set(v)
						end,
						modal = p.modal,
						closeButton = p.closeButton,
						compact = "popover",
						source = { rect = { x = 20, y = 20, w = 20, h = 20 } },
						content = function(): Instance
							return Host.Frame "PolicyBody" {}
						end,
					}
				end, nil, { size = V2.new(p.width, p.height) })
				w.size(assert(w.find("PolicyBody")), p.bodyW, p.bodyH)
				local command = Nodes.maybe(w.find("CloseCommand"), "TextButton")
				expect(command ~= nil and command.Visible):toBe(p.expected)
				if p.expected then
					Nodes.fire(assert(command).Activated)
					expect(shown:peek()):toBe(false)
				end
				w.stop()
			end
		end)

		c("a function-bound title renders as its type promises", function()
			local w = mount({
				title = function()
					return "Live title"
				end,
			})
			expect(w.get("Title", "TextLabel").Text):toBe("Live title")
			w.stop()
		end)

		c("explicit placements pin the panel to the bottom or the center", function()
			local w = mount({ placement = "bottom" })
			expect(w.panel().AnchorPoint):toBe(V2.new(0.5, 1))
			expect(w.panel().Position.Y.Scale):toBe(1)
			expect(w.panel().Position.X.Scale):toBe(0.5)
			w.stop()
			local centered = mount({ placement = "center" })
			expect(centered.panel().AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(centered.panel().Position.Y.Scale):toBe(0.5)
			centered.stop()
			local auto = mount({ placement = "automatic" })
			expect(auto.panel().AnchorPoint):toBe(V2.new(0.5, 1))
			auto.stop()
		end)

		c("side placement docks to its physical edge, detents stay vertical", function()
			local w = mount({ placement = "side" }, { room = V2.new(1200, 800), motionLevel = "none" })
			local panel = w.panel()
			expect(panel.AnchorPoint):toBe(V2.new(1, 1))
			expect(panel.Position.X.Scale):toBe(1)
			expect(panel.Position.X.Offset):toBe(0)
			expect(panel.Position.Y.Scale):toBe(1)
			expect(panel.Size.Y.Offset):toBe(400)
			w.stop()
			local left = mount(
				{ placement = "side", edge = "left", width = "narrow" },
				{ room = V2.new(1200, 800), motionLevel = "none" }
			)
			expect(left.panel().AnchorPoint):toBe(V2.new(0, 1))
			expect(left.panel().Position.X.Scale):toBe(0)
			expect(left.panel().Size.X.Offset):toBe(360)
			left.stop()
		end)

		c("width presets reuse the dialog widths, bounded by safe room", function()
			local widths: { [string]: number } = {}
			for _, preset in { "narrow", "automatic", "wide" } do
				local w = mount({ width = preset }, { room = V2.new(1200, 800) })
				widths[preset] = w.panel().Size.X.Offset
				w.stop()
			end
			expect(widths):toEqual({ narrow = 360, automatic = 560, wide = 800 })
			local narrow = mount({ width = "wide" }, { room = V2.new(500, 800) })
			expect(narrow.panel().Size.X.Offset):toBe(500)
			narrow.stop()
			local centered = mount(
				{ width = "wide", placement = "center" },
				{ room = V2.new(390, 300), detent = "large", motionLevel = "none" }
			)
			expect(centered.panel().Size.X.Offset):toBe(390 - 2 * 16)
			expect(centered.panel().Size.Y.Offset <= 300 - 2 * 8):toBe(true)
			expect(centered.panel().Size.Y.Offset > 300 - 2 * 16):toBe(true)
			centered.stop()
			local roomy = mount(
				{ width = "wide", placement = "center" },
				{ room = V2.new(390, 700), detent = "large", motionLevel = "none" }
			)
			expect(roomy.panel().Size.Y.Offset <= (700 - 2 * 16) * 0.95 + 1):toBe(true)
			roomy.stop()
		end)

		local function marginTheme(space: { m: number, s: number }, sheet: { [string]: number }?): ThemePackage
			local def = Facet.themes.neutralPackage()
			def.metrics.space.m, def.metrics.space.s = space.m, space.s
			if sheet then
				def.metrics.controls.sheet = sheet
			end
			local pkg, report = Facet.themes.define(def)
			return assert(pkg, report and report.errors[1] and report.errors[1].message)
		end

		local function centeredPanel(theme: ThemePackage, w0: number, h0: number): (number, number)
			local w = mount(
				{ width = "wide", placement = "center" },
				{ room = V2.new(w0, h0), detent = "large", motionLevel = "none", theme = theme }
			)
			local width, height = w.panel().Size.X.Offset, w.panel().Size.Y.Offset
			w.stop()
			return width, height
		end

		c("a centered sheet keeps a space.m margin at its sides and space.s above a short screen by default", function()
			local theme = marginTheme({ m = 12, s = 8 })
			local sw, sh = centeredPanel(theme, 390, 300)
			expect(sw):toBe(390 - 2 * 12)
			expect(sh):toBe(math.floor((300 - 2 * 8) * 0.95))
			local tw, th = centeredPanel(theme, 390, 700)
			expect(tw):toBe(390 - 2 * 12)
			expect(th):toBe(math.floor((700 - 2 * 12) * 0.95))
		end)

		c("controls.sheet.edgeMargin sets the margin of a centered sheet", function()
			local flush = marginTheme({ m = 12, s = 8 }, { edgeMargin = 0 })
			for _, item in { { 390, 844 }, { 780, 390 } } do
				local pw, ph = centeredPanel(flush, item[1], item[2])
				expect(pw):toBe(item[1])
				expect(ph):toBe(math.floor(item[2] * 0.95))
			end
			local sw, sh =
				centeredPanel(marginTheme({ m = 12, s = 8 }, { edgeMargin = 0, shortEdgeMargin = 4 }), 390, 300)
			expect(sw):toBe(390)
			expect(sh):toBe(math.floor((300 - 2 * 4) * 0.95))
			local ww, wh = centeredPanel(marginTheme({ m = 12, s = 8 }, { edgeMargin = 20 }), 390, 300)
			expect(ww):toBe(390 - 2 * 20)
			expect(wh):toBe(math.floor((300 - 2 * 8) * 0.95))
		end)

		c("define refuses a sheet edge margin that is not a number of 0 or more", function()
			for _, name in { "edgeMargin", "shortEdgeMargin" } do
				for _, value in { -1, "12", 0 / 0, math.huge } :: { number | string } do
					local def = Facet.themes.neutralPackage()
					def.metrics.controls.sheet = { [name] = value :: never }
					local pkg, report = Facet.themes.define(def)
					expect(pkg == nil):toBeTrueWith(`{name} = {tostring(value)} should be refused`)
					local field = report and report.errors[1] and report.errors[1].field or ""
					expect(string.find(field, "metrics.controls.sheet." .. name, 1, true) ~= nil):toBeTrueWith(
						`{name} = {tostring(value)} reported {field}`
					)
				end
			end
			local def = Facet.themes.neutralPackage()
			def.metrics.controls.sheet = { edgeMargin = 0, shortEdgeMargin = 0 }
			expect(Facet.themes.define(def) ~= nil):toBe(true)
		end)

		c("side sheets enter and leave toward their own edge", function()
			local w = mount({ placement = "side", edge = "left" }, { room = V2.new(1200, 800), unsettled = true })
			local panel = w.panel()
			expect(panel.Position.X.Offset):toBe(-560)
			w.advance(1 / 300, 2)
			w.advance(0.3, 6)
			expect(panel.Position.X.Offset):toBe(0)
			w.shown:set(false)
			expect(w.panel()):toBe(panel)
			w.advance(0.1, 2)
			expect(panel.Position.X.Offset < 0):toBe(true)
			w.advance(0.3, 6)
			expect(w.find("SheetPanel")):toBeNil()
			w.stop()
			local right = mount({ placement = "side" }, { room = V2.new(1200, 800), unsettled = true })
			expect(right.panel().Position.X.Offset):toBe(560)
			right.stop()
			local bottom = mount(nil, { room = V2.new(1200, 800), unsettled = true })
			expect(bottom.panel().Position.X.Offset):toBe(0)
			bottom.shown:set(false)
			expect(bottom.find("SheetPanel")):toBeNil()
			bottom.stop()
		end)

		c("closeButton=false removes Close; Size and interactive dismissal remain", function()
			local w = mount({ closeButton = false })
			expect(w.find("Close")):toBeNil()
			expect(w.grabber().Selectable):toBe(true)
			Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
			expect(w.shown:peek()):toBe(false)
			w.stop()
			local label = Compose.cell("Fertig")
			local named = mount({ closeButton = label })
			local close = named.close()
			local function hasText(wanted: string): boolean
				if close.Text == wanted then
					return true
				end
				for _, node in close:GetDescendants() do
					if node:IsA("TextLabel") and node.Text == wanted then
						return true
					end
				end
				return false
			end
			expect(hasText("Fertig")):toBe(true)
			label:set("Schliessen")
			expect(hasText("Schliessen")):toBe(true)
			Nodes.fire(close.Activated)
			expect(named.shown:peek()):toBe(false)
			named.stop()
		end)

		c("refuses malformed placement, edge, width and closeButton", function()
			refuseAll({
				{ placement = "top" },
				{ edge = "left" },
				{ placement = "side", edge = "start" },
				{ width = "huge" },
				{ closeButton = 4 },
				{ dragIndicator = "sometimes" },
				{ scrollPolicy = "never" },
			})
		end)

		c("the Size control reads player words, never a detent id", function()
			local w = mount({ detents = { "hug", "medium" } :: { SheetDetent } })
			expect(w.grabber():GetAttribute("AccessibleLabel")):toBe("Close sheet")
			w.detent:set("hug")
			expect(w.grabber():GetAttribute("AccessibleLabel")):toBe("Resize: Fit")
			w.stop()
			local custom = mount(
				{ detents = { { id = "compact", fraction = 0.3 }, "large" } :: { SheetDetent } },
				{ detent = "compact" }
			)
			expect(custom.grabber():GetAttribute("AccessibleLabel")):toBe("Resize: Compact")
			custom.stop()
		end)
	end)

	suite("native Sheet: parts", function(c)
		c("default parts: pinned title and utilities, one body scroller (the panel no longer scrolls)", function()
			local w = mount({ closeButton = true })
			local room, body, flow = w.room(), w.body(), w.get("SheetFlow", "Frame")
			expect(assert(w.get("Title", "TextLabel").Parent).Name):toBe("Header")
			expect(assert(w.close().Parent).Name):toBe("Header")
			expect(body.ClassName):toBe("ScrollingFrame")
			expect(body.Parent):toBe(room)
			expect(w.get("Header", "Frame").Parent):toBe(room)
			expect(room.ScrollingEnabled):toBe(false)
			expect(body.ScrollingEnabled):toBe(true)
			expect(w.get("Copy", "TextLabel"):IsDescendantOf(flow)):toBe(true)
			expect(flow:IsDescendantOf(body)):toBe(true)
			w.stop()
		end)

		c("contentInset none drops only the body padding", function()
			local w = mount()
			local padding = assert(w.get("SheetFlow", "Frame"):FindFirstChildWhichIsA("UIPadding"))
			expect(padding.PaddingLeft.Scale > 0):toBe(true)
			expect(padding.PaddingTop.Offset):toBe(8)
			expect(padding.PaddingBottom.Offset):toBe(8)
			w.stop()
			local none = mount({ contentInset = "none" })
			local pad = assert(none.get("SheetFlow", "Frame"):FindFirstChildWhichIsA("UIPadding"))
			expect(pad.PaddingLeft.Offset):toBe(0)
			expect(pad.PaddingLeft.Scale):toBe(0)
			expect(sheetInsets(none).left):toBe(16)
			none.stop()
		end)

		c("updates horizontal feedback clearance with the theme while keeping its minimum inset", function()
			local theme = Compose.cell(Facet.themes.neutralPackage())
			local w = mount({ width = "wide" }, { theme = theme })
			local padding = assert(w.get("SheetFlow", "Frame"):FindFirstChildWhichIsA("UIPadding"))
			expect(padding.PaddingLeft.Scale):toBeCloseTo(0.04, 0.0001)
			local stronger = Facet.themes.neutralPackage()
			assert(stronger.metrics.motion.materialize).lift = 1.12
			theme:set(stronger)
			expect(padding.PaddingLeft.Scale):toBeCloseTo(0.12, 0.0001)
			expect(padding.PaddingRight.Scale):toBe(padding.PaddingLeft.Scale)
			local still = Facet.themes.neutralPackage()
			assert(still.metrics.motion.materialize).lift = 1
			theme:set(still)
			expect(padding.PaddingLeft.Scale):toBe(0)
			expect(padding.PaddingLeft.Offset):toBe(8)
			expect(padding.PaddingTop.Offset):toBe(8)
			expect(padding.PaddingBottom.Offset):toBe(8)
			w.stop()
		end)

		c("a header replaces the title; header=false removes it; utilities stay", function()
			local w = mount({
				header = built(function(_, Host)
					return Host.TextLabel "Custom" { Text = "Lobby" }
				end),
				closeButton = true,
			})
			expect(w.find("Title")):toBeNil()
			expect(assert(w.get("Custom", "TextLabel").Parent).Name):toBe("Header")
			expect(assert(w.close().Parent).Name):toBe("Header")
			expect(w.grabber() ~= nil):toBe(true)
			w.stop()
			local bare = mount({ header = false, closeButton = true })
			expect(bare.find("Title")):toBeNil()
			expect(assert(bare.close().Parent).Name):toBe("Header")
			bare.stop()
		end)

		c("pinned actions stay reachable over a long body; Cancel runs the cancel action", function()
			local pressed: { string } = {}
			local function log(name: string): () -> ()
				return function()
					table.insert(pressed, name)
				end
			end
			local w = mount({
				actions = { act("Later", "cancel", log("Later")), act("Join", "default", log("Join"), "Join race") },
			})
			local actions, body = w.get("Actions", "Frame"), w.body()
			expect(actions.Parent):toBe(w.room())
			expect(actions:IsDescendantOf(body)):toBe(false)
			w.press("Join", actions)
			expect(table.concat(pressed, ",")):toBe("Join")
			expect(w.shown:peek()):toBe(true)
			Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
			expect(table.concat(pressed, ",")):toBe("Join,Later")
			expect(w.shown:peek()):toBe(true)
			w.stop()
		end)

		c("the default action has the emphasis appearance, as in a Dialog", function()
			local w = mount({
				actions = { act("Skip", "cancel"), act("Reset", "destructive"), act("Map"), act("Join", "default") },
			})
			local actions = w.get("Actions", "Frame")
			local appearances: { string } = {}
			for _, id in { "Skip", "Reset", "Map", "Join" } do
				table.insert(appearances, `{id}={w.get(id, "TextButton", actions):GetAttribute("appearance")}`)
			end
			expect(table.concat(appearances, ",")):toBe("Skip=standard,Reset=standard,Map=standard,Join=emphasis")
			expect(w.get("Join", "TextButton", actions):HasTag("facet-accent")):toBe(true)
			expect(w.get("Reset", "TextButton", actions):HasTag("facet-role-destructive")):toBe(true)
			expect(w.get("Skip", "TextButton", actions):HasTag("facet-role-cancel")):toBe(true)
			w.stop()
		end)

		c("a room too small for the pinned regions unpins them into one scroller", function()
			local w = mount({
				closeButton = true,
				actionLayout = "stacked",
				actions = { act("One"), act("Two"), act("Three") },
			}, { room = V2.new(800, 400), motionLevel = "none" })
			local room, body, actions = w.room(), w.body(), w.get("Actions", "Frame")
			w.size(w.get("Header", "Frame"), 500, 44)
			w.size(actions, 500, 3 * 44 + 16)
			content(w, 900)
			expect(room.ScrollingEnabled):toBe(true)
			expect(body.ScrollingEnabled):toBe(false)
			expect(body.Size.Y.Offset):toBe(900)
			expect(assert(body:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(w.Enum.UIFlexMode.None)
			local one, two, three =
				w.get("One", "TextButton", actions),
				w.get("Two", "TextButton", actions),
				w.get("Three", "TextButton", actions)
			expect(three:IsDescendantOf(room)):toBe(true)
			expect(room.Selectable):toBe(false)
			w.at(room, 0, 200)
			w.size(room, 500, 150)
			w.poke(room, "AbsoluteWindowSize", V2.new(500, 150))
			w.poke(room, "AbsoluteCanvasSize", V2.new(500, 1200))
			for i, node in { one, two, three } do
				w.size(node, 500, 44)
				w.at(node, 0, 1048 + i * 52)
			end
			local close = w.close()
			w.at(close, 450, 210)
			w.size(close, 44, 44)
			local scrolling = w.scrolls(room, { one, two, three })
			w.gui.SelectedObject = close
			w.advance(1 / 60)
			Nodes.fire(w.input.InputBegan, { KeyCode = w.Enum.KeyCode.DPadDown })
			w.advance(1 / 10, 6)
			expect(w.gui.SelectedObject):toBe(one)
			expect(room.CanvasPosition.Y):toBe(1100 + 44 - 350)
			scrolling:Disconnect()
			w.detent:set("large")
			w.advance(0.5, 5)
			w.size(w.get("Modal", "Frame"), 800, 900)
			expect(room.ScrollingEnabled):toBe(false)
			expect(body.ScrollingEnabled):toBe(true)
			expect(assert(body:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(w.Enum.UIFlexMode.Fill)
			w.stop()
		end)

		c("a sticky image hero stays pinned; header=false puts Close over it", function()
			local w = mount({
				header = false,
				closeButton = true,
				hero = { image = "rbxassetid://1", height = 160, sticky = true },
			})
			local hero, close = w.get("Hero", "Frame"), w.close()
			expect(hero.Parent):toBe(w.room())
			expect(hero.Size.Y.Offset):toBe(160)
			expect(close:IsDescendantOf(hero)):toBe(true)
			expect(w.find("Header")):toBeNil()
			expect(close.Size.Y.Offset >= 44):toBe(true)
			Nodes.fire(close.Activated)
			expect(w.shown:peek()):toBe(false)
			w.stop()
		end)

		c("a scrolling content hero reserves the utility strip; utilities stay pinned", function()
			local w = mount({
				header = false,
				closeButton = true,
				hero = built(function(UI)
					return { height = 200, content = UI.Button "Top" { label = "Top of hero" } }
				end),
			})
			expect(w.get("Hero", "Frame"):IsDescendantOf(w.body())):toBe(true)
			local strip, top, close = w.get("Strip", "Frame"), w.get("Top", "TextButton"), w.close()
			expect(strip.Size.Y.Offset):toBeGreaterThanOrEqual(
				w.get("Utilities", "Frame").Position.Y.Offset + close.Size.Y.Offset
			)
			expect(strip.LayoutOrder < top.LayoutOrder):toBe(true)
			expect(close:IsDescendantOf(w.get("Utilities", "Frame"))):toBe(true)
			expect(close:HasTag("facet-appearance-inverse")):toBe(true)
			expect(assert(w.get("Art", "Frame"):FindFirstChildWhichIsA("UIPadding")).PaddingLeft.Offset):toBe(16)
			w.stop()
		end)

		c("a hero given as an Instance survives a dismissal and shows again on the next presentation", function()
			local banner: TextLabel
			local w = mount({
				header = false,
				hero = built(function(_, Host)
					banner = Host.TextLabel "Banner" { Text = "Lobby" }
					return { height = 140, content = banner }
				end),
			}, { motionLevel = "none" })
			expect(banner:IsDescendantOf(w.get("Hero", "Frame"))):toBe(true)
			w.shown:set(false)
			w.advance(1 / 30, 60)
			expect(not w.engine.environment.isAlive(banner)):toBe(false)
			w.shown:set(true)
			w.advance(1 / 300, 2)
			expect(w.shown:peek()):toBe(true)
			expect(banner:IsDescendantOf(w.get("Hero", "Frame"))):toBe(true)
			w.stop()
		end)

		c("content and a header given as Instances survive a dismissal and show again", function()
			local copy: TextLabel, head: TextLabel
			local w = mount({
				content = built(function(_, Host)
					copy = Host.TextLabel "Body" { Text = "Body" }
					return copy
				end),
				header = built(function(_, Host)
					head = Host.TextLabel "Head" { Text = "Head" }
					return head
				end),
			}, { motionLevel = "none" })
			for _ = 1, 2 do
				expect(copy:IsDescendantOf(w.get("SheetFlow", "Frame"))):toBe(true)
				expect(w.get("Head", "TextLabel")):toBe(head)
				w.shown:set(false)
				w.advance(1 / 30, 60)
				expect(not w.engine.environment.isAlive(copy)):toBe(false)
				expect(not w.engine.environment.isAlive(head)):toBe(false)
				w.shown:set(true)
				w.advance(1 / 300, 2)
				expect(w.shown:peek()):toBe(true)
			end
			w.stop()
		end)

		c("a non-sticky hero spans the panel width without the body inset", function()
			local w = mount({ hero = { image = "rbxassetid://1", aspectRatio = 16 / 9 } })
			local hero, flow, inset = w.get("Hero", "Frame"), w.get("SheetFlow", "Frame"), w.get("Inset", "Frame")
			expect(hero.Parent):toBe(flow)
			expect(flow:FindFirstChildWhichIsA("UIPadding")):toBeNil()
			expect(w.get("Copy", "TextLabel"):IsDescendantOf(inset)):toBe(true)
			expect(assert(inset:FindFirstChildWhichIsA("UIPadding")).PaddingLeft.Scale > 0):toBe(true)
			expect(hero.Size.X.Scale):toBe(1)
			local ratio = assert(hero:FindFirstChildWhichIsA("UIAspectRatioConstraint"))
			expect(ratio.AspectRatio):toBe(16 / 9)
			expect(ratio.DominantAxis.Name):toBe("Width")
			w.stop()
		end)

		c("the keyboard takes its room from the one safe rectangle", function()
			local w = mount({ actions = { act("Go") } }, { detent = "large", motionLevel = "none" })
			local panel = w.panel()
			local tall = panel.Size.Y.Offset
			w.kb(250, true)
			expect(panel.Size.Y.Offset):toBe(math.floor(350 * 0.95))
			expect(panel.Position.Y.Offset):toBe(-250)
			expect(panel.Size.Y.Offset < tall):toBe(true)
			expect(w.get("Actions", "Frame"):IsDescendantOf(panel)):toBe(true)
			w.kb(250, false)
			expect(panel.Size.Y.Offset):toBe(tall)
			w.stop()
		end)

		c("keyboard dismissal keeps the native pointer target still through release or cancellation", function()
			for _, kind in { "Touch", "MouseButton1" } do
				for _, ending in { "End", "Cancel", "Destroy" } do
					local w = mount({
						content = built(function(UI)
							return function(): Instance
								return UI.TextInput "Message" {
									value = Compose.cell("Draft"),
									trailing = UI.Button "Send" { label = "Send", onActivate = noop },
								}
							end
						end),
					}, { detent = "large", motionLevel = "none" })
					local panel, field = w.panel(), w.get("Field", "TextBox")
					w.kb(250, true)
					local connections = w.engine.census().connections
					local press = w.engine.new("InputObject")
					w.poke(press, "UserInputType", assert(w.Enum.UserInputType:FromName(kind)))
					w.poke(press, "UserInputState", w.Enum.UserInputState.Begin)
					Nodes.fire(field.FocusLost, false, press)
					w.poke(w.input, "OnScreenKeyboardSize", V2.new(0, 0))
					expect(panel.Position.Y.Offset):toBe(-250)
					w.poke(w.input, "OnScreenKeyboardVisible", false)
					expect(panel.Position.Y.Offset):toBe(-250)
					if ending == "Destroy" then
						w.stop()
						w.poke(press, "UserInputState", w.Enum.UserInputState.End)
						w.advance(1 / 60, 2)
					else
						w.poke(press, "UserInputState", assert(w.Enum.UserInputState:FromName(ending)))
						expect(panel.Position.Y.Offset):toBe(-250)
						w.advance(1 / 60, 2)
						expect(panel.Position.Y.Offset):toBe(0)
						expect(w.engine.census().connections):toBe(connections)
						w.stop()
					end
					expect(w.engine.census().connections):toBe(0)
				end
			end
		end)

		c("keyboard submission releases its clearance without waiting for a pointer", function()
			local w = mount({
				content = built(function(UI)
					return function(): Instance
						return UI.TextInput "Message" { value = Compose.cell("Draft") }
					end
				end),
			}, { detent = "large", motionLevel = "none" })
			w.kb(250, true)
			local press = w.engine.new("InputObject")
			w.poke(press, "UserInputType", w.Enum.UserInputType.Keyboard)
			w.poke(press, "KeyCode", w.Enum.KeyCode.Return)
			w.poke(press, "UserInputState", w.Enum.UserInputState.End)
			Nodes.fire(w.get("Message", "TextBox").FocusLost, true, press)
			w.kb(0, false)
			expect(w.panel().Position.Y.Offset):toBe(0)
			w.stop()
		end)

		c("refuses malformed header, hero, actions and inset before mounting", function()
			refuseAll({
				{ header = true },
				{ header = "Title" },
				{ headerVisible = "hidden" },
				{ contentInset = "wide" },
				{ hero = { image = "rbxassetid://1", content = function() end, height = 10 } },
				{ hero = { height = 10 } },
				{ hero = { content = function() end, height = 10, scaleMode = "fit" } },
				{ hero = { image = "rbxassetid://1", height = 10, sticky = "yes" } },
				{ actions = { { id = "A", label = "A" } } },
				{ actions = { act("A", "default"), act("B", "default") } },
				{ actionLayout = "grid" },
			})
		end)

		c("returns hidden header space without remounting its content", function()
			local headerVisible = Compose.cell(true)
			local w = mount({
				headerVisible = headerVisible,
				placement = "center",
				closeButton = true,
				detents = { { id = "fixed", height = 420 } },
			}, { detent = "fixed", motionLevel = "none" })
			local header, body, close = w.get("Header", "Frame"), w.body(), w.close()
			w.size(header, 500, 44)
			content(w, 600)
			local original = body.Size.Y.Offset
			headerVisible:set(false)
			w.advance(1 / 60, 3)
			expect(header.Visible):toBe(false)
			expect(close.Visible):toBe(false)
			expect(body.Size.Y.Offset):toBe(original + 52)
			expect(w.get("Header", "Frame")):toBe(header)
			expect(w.body()):toBe(body)
			expect(w.builds()):toBe(1)
			headerVisible:set(true)
			w.advance(1 / 60, 3)
			expect(header.Visible):toBe(true)
			expect(close.Visible):toBe(true)
			expect(body.Size.Y.Offset):toBe(original)
			Nodes.fire(close.Activated)
			expect(w.shown:peek()):toBe(false)
			w.stop()
		end, "native_sheet_parts::reactive-header-space")

		c("hug fits the whole body plus the pinned regions, and follows live copy both ways", function()
			local w = mount(
				{ detents = { "hug", "large" } :: { SheetDetent }, actions = { act("Go") } },
				{ detent = "hug", motionLevel = "none" }
			)
			local panel, body = w.panel(), w.body()
			w.size(w.get("Header", "Frame"), 500, 44)
			w.size(w.get("Actions", "Frame"), 500, 44)
			content(w, 120)
			local extra = (20 + 24 + 8 + 8) + (44 + 44 + 2 * 8)
			local short = panel.Size.Y.Offset
			expect(short):toBe(math.max(208, 120 + extra))
			expect(body.Size.Y.Offset >= 120):toBe(true)
			content(w, 300)
			expect(panel.Size.Y.Offset):toBe(300 + extra)
			expect(body.Size.Y.Offset >= 300):toBe(true)
			content(w, 120)
			expect(panel.Size.Y.Offset):toBe(short)
			expect(w.builds()):toBe(1)
			w.stop()
		end)

		c("keeps a growing hug detent above the bottom edge", function()
			local room = V2.new(390, 786)
			local w = mount({ detents = { "hug" } }, { detent = "hug", room = room }, { size = room })
			local panel = w.panel()
			content(w, 370)
			w.advance(2, 120)
			local before = panel.Size.Y.Offset
			content(w, 460)
			local standing = panel.Size.Y.Offset
			expect(standing >= before + 90):toBe(true)
			expect(standing - panel.Position.Y.Offset >= standing):toBe(true)
			expect(room.Y + panel.Position.Y.Offset <= room.Y):toBe(true)
			w.stop()
		end, "native_sheet_parts::hug-growth")

		c("hug measures the content, not the scroll canvas that fills the window", function()
			local w = mount({ detents = { "hug" } :: { SheetDetent } }, { detent = "hug" })
			local panel, body = w.panel(), w.body()
			content(w, 120)
			w.advance(1, 30)
			local settled = panel.Size.Y.Offset
			for _ = 1, 20 do
				w.poke(body, "AbsoluteCanvasSize", V2.new(500, math.max(body.Size.Y.Offset, 120) + 40))
				w.advance(1 / 60)
				expect(panel.Size.Y.Offset):toBe(settled)
			end
			w.stop()
		end)

		c("text and height settle off screen before the sheet moves, and hold during the slide", function()
			local w = mount({ detents = { "hug" } :: { SheetDetent } }, { detent = "hug", unsettled = true })
			local panel = w.panel()
			for _, h in { 40, 160 } do
				content(w, h)
				w.advance(1 / 60)
				expect(panel.Position.Y.Offset):toBe(panel.Size.Y.Offset)
			end
			w.advance(1 / 60)
			local height, previous = panel.Size.Y.Offset, panel.Position.Y.Offset
			for _ = 1, 20 do
				w.advance(1 / 60)
				expect(panel.Size.Y.Offset):toBe(height)
				expect(panel.Position.Y.Offset <= previous):toBe(true)
				previous = panel.Position.Y.Offset
			end
			expect(previous):toBe(0)
			w.stop()
		end)

		c("preparation frame cost does not advance the entrance clock", function()
			local function positions(preparationDelta: number): { number }
				local w = mount(nil, { unsettled = true })
				local panel, title = w.panel(), w.get("Title", "TextLabel")
				for width = 1, 2 do
					w.poke(title, "TextBounds", V2.new(width * 75, 25))
					w.advance(preparationDelta)
					expect(panel.Position.Y.Offset):toBe(panel.Size.Y.Offset)
				end
				w.advance(1 / 60)
				expect(panel.Position.Y.Offset):toBe(panel.Size.Y.Offset)
				local result: { number } = {}
				for _ = 1, 24 do
					w.advance(1 / 60)
					table.insert(result, panel.Position.Y.Offset)
				end
				expect(result[1] < panel.Size.Y.Offset):toBe(true)
				expect(result[#result]):toBe(0)
				w.stop()
				return result
			end
			local cold, warm = positions(0.12), positions(1 / 60)
			for index, position in cold do
				expect(position):toBe(warm[index])
			end
		end)

		c("appears when fonts finish after the preparation clock", function(t)
			local prepare = require("../src/ui/font_readiness")
			local environment = getfenv(prepare)
			local originalTask, pending, waiting = environment.task, {} :: { thread }, {} :: { thread }
			environment.task = {
				defer = function(callback: () -> ()): thread
					local work = coroutine.create(callback)
					table.insert(pending, work)
					return work
				end,
				cancel = function(work: thread)
					coroutine.close(work)
				end,
			}
			t:defer(function()
				environment.task = originalTask
			end)
			local engine, now = require("./lib/native_engine").new(), 0
			engine.clock = function()
				return now
			end
			local runtime = Facet.Roblox.createRuntime(engine)
			local Host = Facet.host(runtime)
			local provider = {
				PreloadAsync = function(_self: unknown, sources: { Instance })
					for _, source in sources do
						t:expect(source:IsA("TextLabel") or source:IsA("TextButton") or source:IsA("TextBox"))
							:toBe(true)
					end
					table.insert(waiting, coroutine.running())
					coroutine.yield()
				end,
			}
			local UI = Facet.controls(runtime, {
				types = engine.types,
				motionLevel = "none",
				services = { ContentProvider = (provider :: unknown) :: ContentProvider },
			})
			local stop, screen = Nodes.mount(runtime, function()
				return Host.ScreenGui {
					UI.Sheet {
						isPresented = Compose.cell(true),
						detent = Compose.cell("medium"),
						title = "Details",
						content = function()
							return Host.TextLabel { Text = "Sheet content" }
						end,
					},
				}
			end, engine.new("Folder"), "ScreenGui")
			t:defer(function()
				stop()
				runtime:dispose()
			end)
			engine.environment.poke(screen, "AbsoluteSize", V2.new(800, 600))
			t:expect(assert(Nodes.find(screen, "Sheet")):GetAttribute("FacetError")):toBe(nil)
			engine.environment.poke(Nodes.get(screen, "Modal", "Frame"), "AbsoluteSize", V2.new(800, 600))
			local panel = Nodes.get(screen, "SheetPanel", "Frame")
			local function advance()
				now += 1 / 60
				engine.heartbeat:Fire(1 / 60)
				while #pending > 0 do
					local queued = pending
					pending = {}
					for _, work in queued do
						if coroutine.status(work) == "suspended" then
							t:expect((coroutine.resume(work))):toBe(true)
						end
					end
				end
			end
			for _ = 1, 40 do
				advance()
			end
			t:expect(#waiting > 0):toBe(true)
			t:expect(panel.Position.Y.Offset):toBe(panel.Size.Y.Offset)
			for _, work in waiting do
				if coroutine.status(work) == "suspended" then
					t:expect((coroutine.resume(work))):toBe(true)
				end
			end
			for _ = 1, 5 do
				advance()
			end
			t:expect(panel.Position.Y.Offset):toBe(0)
		end, "")

		c("a late text size change, such as a font that loads, holds the sheet off screen", function()
			local w = mount(nil, { unsettled = true })
			local panel, title = w.panel(), w.get("Title", "TextLabel")
			w.poke(title, "TextBounds", V2.new(75, 12))
			w.advance(1 / 60)
			w.poke(title, "TextBounds", V2.new(143, 25))
			w.advance(1 / 60, 2)
			expect(panel.Position.Y.Offset):toBe(panel.Size.Y.Offset)
			w.advance(1 / 60, 2)
			expect(panel.Position.Y.Offset < panel.Size.Y.Offset):toBe(true)
			w.stop()
		end)

		c("reduced motion also waits for the settled layout, then appears at rest", function()
			local w = mount(nil, { unsettled = true, motionLevel = "none" })
			expect(w.panel().Position.Y.Offset):toBe(w.panel().Size.Y.Offset)
			w.advance(1 / 300, 2)
			expect(w.panel().Position.Y.Offset):toBe(0)
			w.stop()
		end)

		c("hug clamps to the safe room and keeps the minimum floor", function()
			local w = mount({ detents = { "hug" } :: { SheetDetent } }, { detent = "hug", motionLevel = "none" })
			content(w, 5000)
			expect(w.panel().Size.Y.Offset):toBe(600)
			content(w, 1)
			expect(w.panel().Size.Y.Offset):toBe(4 * 44 + 2 * 16)
			w.stop()
		end)

		c("coinciding heights keep the declared id; the grabber grows past ties, then closes", function()
			local w = mount({
				detents = { { id = "a", height = 300 }, { id = "b", height = 300 }, "large" } :: { SheetDetent },
			}, { detent = "b", motionLevel = "none" })
			expect(w.detent:peek()):toBe("b")
			expect(w.panel().Size.Y.Offset):toBe(300)
			Nodes.fire(w.grabber().Activated)
			expect(w.detent:peek()):toBe("large")
			w.detent:set("b")
			dragMove(w, w.get("UIDragDetector", "UIDragDetector"), 0, 0, 0, 2, 0.5)
			expect(w.detent:peek()):toBe("b")
			w.stop()
		end)

		c("an invalid late detent keeps the last geometry and a valid one recovers", function()
			local w = mount(nil, { motionLevel = "none" })
			local before = w.panel().Size.Y.Offset
			w.detent:set("bogus")
			expect(w.panel().Size.Y.Offset):toBe(before)
			w.detent:set("large")
			expect(w.panel().Size.Y.Offset):toBe(570)
			w.stop()
		end)

		c("a plain detent id starts the sheet there and the sheet owns later detent changes", function()
			local w = mount({ detent = "large" }, { motionLevel = "none" })
			expect(w.panel().Size.Y.Offset):toBe(570)
			expect(w.detent:peek()):toBe("medium")
			w.stop()
			local grown = mount({ detent = "medium" }, { motionLevel = "none" })
			local before = grown.panel().Size.Y.Offset
			Nodes.fire(grown.grabber().Activated)
			expect(grown.panel().Size.Y.Offset):toBe(570)
			expect(before < 570):toBe(true)
			expect(grown.detent:peek()):toBe("medium")
			grown.stop()
			local unknown = mount({ detent = "bogus" }, { motionLevel = "none" })
			expect(unknown.panel().Size.Y.Offset):toBe(before)
			unknown.stop()
		end)

		c("refuses a malformed hug entry", function()
			refuseAll({
				{ detents = { "hug", "hug" } },
				{ detents = { { id = "hug", fraction = 0.5 }, "hug" } },
				{ detents = { "Hug" } },
			}, { detent = "hug" })
		end)

		c("action callbacks that throw, close or dispose leave no stale surface", function()
			local shown, mounted = Compose.cell(false), Compose.cell(true)
			local w = overlay.new(function(UI, Host)
				return Host.Frame {
					Compose.show(mounted, function()
						return UI.Sheet "Sheet" {
							isPresented = shown,
							detent = Compose.cell("large"),
							title = "T",
							content = function(): Instance
								return Host.TextLabel "Body" { Text = "Body" }
							end,
							actions = {
								act("Boom", nil, function()
									error("caller bug")
								end),
								act("Finish", nil, function()
									shown:set(false)
									shown:set(true)
								end, "Done"),
								act("Drop", nil, function()
									mounted:set(false)
								end),
							},
						}
					end),
				}
			end)
			local baseline = w.engine.census()
			shown:set(true)
			expect((pcall(function()
				Nodes.fire(w.get("Boom", "TextButton", w.get("Actions", "Frame")).Activated)
			end))):toBe(false)
			expect(w.get("SheetPanel", "Frame") ~= nil):toBe(true)
			Nodes.fire(w.get("Finish", "TextButton", w.get("Actions", "Frame")).Activated)
			expect(w.find("SheetPanel") ~= nil):toBe(true)
			expect(shown:peek()):toBe(true)
			Nodes.fire(w.get("Drop", "TextButton", w.get("Actions", "Frame")).Activated)
			expect(w.find("SheetPanel")):toBeNil()
			mounted:set(true)
			shown:set(false)
			expect(w.engine.census().live):toBe(baseline.live)
			w.stop()
		end)

		c("a failing content build does not leave a surface behind", function()
			local failures = {}
			local shown = Compose.cell(true)
			local w = overlay.new(function(UI)
				return UI.Sheet "Sheet" {
					isPresented = shown,
					detent = Compose.cell("medium"),
					title = "T",
					content = function(): Instance
						error("content failed")
					end,
				}
			end)
			expect(w.find("SheetPanel")):toBeNil()
			expect(shown:peek()):toBe(false)
			expect(
				string.find(tostring(w.get("Sheet", "Frame"):GetAttribute("FacetError")), "content failed", 1, true)
					~= nil
			):toBe(true)
			expect(#failures):toBe(0)
			w.stop()
		end)
	end)

	suite("native Sheet: gestures", function(c)
		local function flick(w: overlay.World, steps: { { number } }, finish: boolean?): UIDragDetector
			local drag, y = w.get("UIDragDetector", "UIDragDetector"), 0
			Nodes.fire(drag.DragStart, V2.new(0, y))
			for _, step in steps do
				w.tick(step[2])
				y += step[1]
				Nodes.fire(drag.DragContinue, V2.new(0, y))
			end
			if finish ~= false then
				Nodes.fire(drag.DragEnd)
			end
			return drag
		end

		c("a fast flick projects past the nearest detent; a slow drag does not", function()
			local w = mount(nil, { motionLevel = "none" })
			flick(w, { { -40, 0.01 }, { -40, 0.01 } })
			expect(380 + 4000 * release.PROJECTION_S > 570):toBe(true)
			expect(w.detent:peek()):toBe("large")
			w.stop()
			local slow = mount(nil, { motionLevel = "none" })
			flick(slow, { { -40, 0.5 }, { -40, 0.5 } })
			expect(slow.detent:peek()):toBe("medium")
			slow.stop()
		end)

		c("a hold after motion does not fling", function()
			local w = mount(nil, { motionLevel = "none" })
			local drag = flick(w, { { -80, 0.01 } }, false)
			w.tick(0.6)
			Nodes.fire(drag.DragEnd)
			expect(w.detent:peek()):toBe("medium")
			w.stop()
		end)

		c("an unrelated input change carries the drag", function()
			local w = mount(nil, { motionLevel = "none" })
			flick(w, { { -150, 0.1 } }, false)
			w.prefer(w.Enum.PreferredInput.Gamepad)
			expect(w.panel().Size.Y.Offset):toBe(450)
			w.stop()
		end)

		c("an external detent change during a drag wins and drops the stale session", function()
			local w = mount(nil, { motionLevel = "none" })
			local drag = flick(w, { { -100, 0.1 } }, false)
			w.detent:set("large")
			expect(w.panel().Size.Y.Offset):toBe(570)
			Nodes.fire(drag.DragContinue, V2.new(0, -400))
			Nodes.fire(drag.DragEnd)
			expect(w.detent:peek()):toBe("large")
			expect(w.panel().Size.Y.Offset):toBe(570)
			w.stop()
		end)

		c("the panel's native detector acquires only past the pointer slop", function()
			local w = mount(nil, { motionLevel = "none" })
			local panel, detector = w.panel(), w.get("PanelDrag", "UIDragDetector")
			expect(detector.Parent):toBe(panel)
			Nodes.fire(detector.DragStart, V2.new(400, 300))
			w.tick(0.05)
			Nodes.fire(detector.DragContinue, V2.new(400, 296))
			expect(panel.Size.Y.Offset):toBe(300)
			w.tick(0.5)
			Nodes.fire(detector.DragContinue, V2.new(400, 50))
			expect(panel.Size.Y.Offset):toBe(300 + 250 - 6)
			w.tick(0.5)
			Nodes.fire(detector.DragEnd)
			expect(w.detent:peek()):toBe("large")
			w.prefer(w.Enum.PreferredInput.Touch)
			Nodes.fire(detector.DragStart, V2.new(400, 300))
			Nodes.fire(detector.DragContinue, V2.new(400, 310))
			expect(panel.Size.Y.Offset):toBe(570)
			Nodes.fire(detector.DragEnd)
			w.stop()
		end)

		c("a drag on the panel drives the sheet; a second stream cannot take it over", function()
			local w = mount(nil, { motionLevel = "none" })
			local detector, grip = w.get("PanelDrag", "UIDragDetector"), w.get("UIDragDetector", "UIDragDetector")
			Nodes.fire(detector.DragStart, V2.new(400, 300))
			w.tick(0.3)
			Nodes.fire(detector.DragContinue, V2.new(400, 100))
			local height = w.panel().Size.Y.Offset
			expect(height):toBe(300 + 200 - 6)
			dragMove(w, grip, 0, 0, 0, 300)
			expect(w.panel().Size.Y.Offset):toBe(height)
			expect(w.shown:peek()):toBe(true)
			w.tick(0.3)
			Nodes.fire(detector.DragEnd)
			expect(w.detent:peek()):toBe("large")
			w.stop()
			local touch = mount(nil, { motionLevel = "none" })
			touch.prefer(touch.Enum.PreferredInput.Touch)
			local panelDrag = touch.get("PanelDrag", "UIDragDetector")
			Nodes.fire(panelDrag.DragStart, V2.new(400, 300))
			Nodes.fire(panelDrag.DragContinue, V2.new(400, 290))
			expect(touch.panel().Size.Y.Offset):toBe(300)
			Nodes.fire(panelDrag.DragContinue, V2.new(400, 100))
			expect(touch.panel().Size.Y.Offset):toBe(300 + 200 - 14)
			Nodes.fire(panelDrag.DragEnd)
			expect(panelDrag.Enabled):toBe(true)
			touch.prefer(touch.Enum.PreferredInput.Gamepad)
			expect(panelDrag.Enabled):toBe(false)
			touch.stop()
		end)

		c(
			"default scrollPolicy never hands a body pan to the sheet; atLargestDetent yields below the tallest",
			function()
				local w = mount(nil, { motionLevel = "none" })
				expect(w.body().ScrollingEnabled):toBe(true)
				w.stop()
				local policy = mount({ scrollPolicy = "atLargestDetent" }, { motionLevel = "none" })
				local body = policy.body()
				expect(body.ScrollingEnabled):toBe(false)
				expect(body.Active):toBe(false)
				policy.detent:set("large")
				expect(body.ScrollingEnabled):toBe(true)
				expect(body.Active):toBe(true)
				policy.stop()
			end
		)

		c("resistance holds a dismissal-disabled sheet near its lowest detent", function()
			local w = mount({ interactiveDismissDisabled = true }, { motionLevel = "none" })
			local drag, panel = flick(w, { { 400, 0.5 } }, false), w.panel()
			expect(panel.Size.Y.Offset):toBe(300)
			expect(panel.Position.Y.Offset > 0 and panel.Position.Y.Offset <= 44):toBe(true)
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(w.shown:peek()):toBe(true)
			expect(panel.Size.Y.Offset):toBe(300)
			expect(panel.Position.Y.Offset):toBe(0)
			w.stop()
		end)

		c("a flick hands its speed to the settle and bounces under 2 percent; reduced motion snaps", function()
			local w = mount()
			flick(w, { { -40, 0.01 }, { -40, 0.01 } })
			expect(w.detent:peek()):toBe("large")
			expect(w.panel().Size.Y.Offset):toBe(380)
			w.advance(1 / 60)
			local early = w.panel().Size.Y.Offset
			expect(`early {early}: {early > 380 + 40 and early < 570}`):toBe(`early {early}: true`)
			local peak = 0
			for _ = 1, 60 do
				w.advance(1 / 60)
				peak = math.max(peak, w.panel().Size.Y.Offset)
			end
			expect(peak > 570 and peak <= 570 * 1.02 + 1):toBe(true)
			w.advance(1, 30)
			expect(w.panel().Size.Y.Offset):toBeCloseTo(570, 0.5)
			w.stop()
			local snap = mount(nil, { motionLevel = "none" })
			flick(snap, { { -40, 0.01 }, { -40, 0.01 } })
			expect(snap.panel().Size.Y.Offset):toBe(570)
			snap.stop()
		end)

		c("disposal mid-drag releases the session and returns to baseline", function()
			local mounted = Compose.cell(false)
			local w = overlay.new(function(UI, Host)
				return Host.Frame {
					Compose.show(mounted, function()
						return UI.Sheet "Sheet" {
							isPresented = Compose.cell(true),
							detent = Compose.cell("medium"),
							title = "T",
							content = function(): Instance
								return Host.TextLabel "Body" { Text = "Body" }
							end,
						}
					end),
				}
			end, { motionLevel = "none" })
			local baseline = w.engine.census()
			mounted:set(true)
			flick(w, { { -100, 0.1 } }, false)
			Nodes.fire(w.get("PanelDrag", "UIDragDetector").DragStart, V2.new(0, 0))
			mounted:set(false)
			expect(w.find("SheetPanel")):toBeNil()
			local after = w.engine.census()
			expect(after.live):toBe(baseline.live)
			expect(after.connections):toBe(baseline.connections)
			w.stop()
		end)
	end)

	suite("native Sheet: the grabber is the close and resize control", function(c)
		c("a docked sheet uses its grabber without a duplicate Close", function()
			local w = mount()
			expect(w.close().Visible):toBe(false)
			local grabber = w.grabber()
			expect(grabber.Selectable):toBe(true)
			expect(grabber:GetAttribute("AccessibleLabel")):toBe("Resize: Medium")
			Nodes.fire(grabber.Activated)
			expect(w.detent:peek()):toBe("large")
			expect(grabber:GetAttribute("AccessibleLabel")):toBe("Close sheet")
			Nodes.fire(grabber.Activated)
			expect(w.shown:peek()):toBe(false)
			w.stop()
			local single = mount({ detents = { "medium" } :: { SheetDetent } })
			local only = single.grabber()
			expect(only.Selectable):toBe(true)
			expect(only:GetAttribute("AccessibleLabel")):toBe("Close sheet")
			Nodes.fire(only.Activated)
			expect(single.shown:peek()):toBe(false)
			single.stop()
		end, "native_sheet_parts::docked-single-dismissal")

		c("an automatic sheet moves to the centre of a ten-foot screen and docks at the bottom nearby", function()
			local shown = Compose.cell(false)
			local w = mount(nil, { shown = shown })
			w.poke(w.gui, "ViewportDisplaySize", w.Enum.DisplaySize.Large)
			w.poke(w.input, "MouseEnabled", false)
			w.poke(w.input, "TouchEnabled", false)
			shown:set(true)
			local grabber = w.grabber()
			expect(w.panel():GetAttribute("FacetPlacement")):toBe("center")
			expect(grabber.Visible or grabber.Selectable):toBe(false)
			expect(w.close().Visible):toBe(true)
			expect(assert(grabber:FindFirstChildWhichIsA("UIDragDetector")).Enabled):toBe(false)
			local centeredInsets = sheetInsets(w)
			expect(centeredInsets.top):toBe(centeredInsets.bottom)
			w.poke(w.input, "MouseEnabled", true)
			expect(w.panel():GetAttribute("FacetPlacement")):toBe("bottom")
			expect(grabber.Visible and grabber.Selectable):toBe(true)
			expect(w.close().Visible):toBe(false)
			w.stop()
		end)

		c(
			"a press-drag that starts on the grabber pill drags the sheet, shows grab cursors and is not also a tap",
			function()
				local w = mount(nil, { motionLevel = "none" })
				local grabber = w.grabber()
				local drag = assert(grabber:FindFirstChildWhichIsA("UIDragDetector"))
				expect(drag ~= nil):toBe(true)
				expect(drag.CursorIcon):toBe("rbxasset://SystemCursors/SizeNS")
				expect(drag.ActivatedCursorIcon):toBe("rbxasset://SystemCursors/ClosedHand")
				dragMove(w, drag, 0, 0, 0, 30)
				Nodes.fire(grabber.Activated)
				expect(w.detent:peek()):toBe("medium")
				expect(w.shown:peek()):toBe(true)
				w.tick(0.5)
				dragMove(w, drag, 0, 0, 0, 500)
				expect(w.shown:peek()):toBe(false)
				w.stop()
			end
		)

		c("a hidden grabber gets an icon-only Close in the header's trailing corner", function()
			local w = mount({ dragIndicator = "hidden" })
			local close = w.close()
			expect(assert(close.Parent).Name):toBe("Header")
			expect(close:GetAttribute("label")):toBe("Close")
			expect(close.Text):toBe("")
			expect(close.Size.X.Offset >= 44 and close.Size.Y.Offset >= 44):toBe(true)
			expect(close.LayoutOrder > w.get("Title", "TextLabel").LayoutOrder):toBe(true)
			Nodes.fire(close.Activated)
			expect(w.shown:peek()):toBe(false)
			w.stop()
			local opted = mount({ closeButton = true })
			expect(opted.close():GetAttribute("label")):toBe("Close")
			expect(opted.close().Text):toBe("")
			opted.stop()
		end)
	end)

	suite("native Sheet: the grabber sits on the edge the sheet came from", function(c)
		local WIDE: MountOptions = { room = V2.new(1200, 800), motionLevel = "none" }
		local function grip(w: Mounted)
			local handle, part = w.grabber(), w.get("DragHandle", "Frame")
			expect(part.ClassName):toBe("Frame")
			expect(part.Selectable):toBe(false)
			return handle, part, sheetInsets(w)
		end

		c("explicit Close replaces the grabber without a hidden selection link", function()
			local w = mount({ closeButton = true }, WIDE)
			local grabber, close = w.grabber(), w.close()
			expect(grabber.Visible or grabber.Selectable):toBe(false)
			expect(close.NextSelectionUp == grabber or close.NextSelectionLeft == grabber):toBe(false)
			Nodes.fire(close.Activated)
			expect(w.shown:peek()):toBe(false)
			w.stop()
		end, "native_sheet_parts::explicit-close-replaces-grabber")

		c("links the visible dismissal control directly to content in every placement", function()
			local placements: { { [string]: unknown } } = {
				{},
				{ placement = "side", edge = "left" },
				{ placement = "side", edge = "right" },
				{ placement = "center" },
				{ dragIndicator = "hidden" },
				{ header = false, hero = { image = "rbxassetid://1", height = 100, sticky = true } },
			}
			for _, extra in placements do
				extra.content = built(function(UI)
					return UI.VStack { UI.Button "First" { label = "First" }, UI.Button "Second" { label = "Second" } }
				end)
				local w = mount(extra, WIDE)
				local grabber, close, first, panel = w.grabber(), w.close(), w.get("First", "TextButton"), w.panel()
				local command = if grabber.Visible then grabber else close
				expect(close.Visible ~= grabber.Visible):toBe(true)
				expect(command.Selectable):toBe(true)
				expect(command.NextSelectionDown):toBe(first)
				expect(first.NextSelectionUp):toBe(command)
				expect(command.SelectionOrder < first.SelectionOrder):toBe(true)
				expect(command:IsDescendantOf(panel)):toBe(true)
				local modal = Nodes.as(panel.Parent, "Frame")
				expect(modal.SelectionGroup):toBe(true)
				for _, direction in { "Up", "Down", "Left", "Right" } do
					expect(Nodes.selectionBehavior(modal)[direction]):toBe(w.Enum.SelectionBehavior.Stop)
				end
				Nodes.fire(command.Activated, { UserInputType = w.Enum.UserInputType.MouseButton1 })
				expect(w.shown:peek()):toBe(false)
				w.stop()
			end
		end, "native_sheet_parts::visible-dismissal-selection")

		c("the grip and content share an unpadded presentation group", function()
			for _, extra in { {}, { placement = "side" } } :: { {} } do
				local w = mount(extra, { room = WIDE.room, motionLevel = "none", theme = fantasy })
				local panel = w.panel()
				local group = Nodes.as(panel:FindFirstChild("Fade"), "CanvasGroup")
				expect(group.ClassName):toBe("CanvasGroup")
				expect(w.grabber().Parent):toBe(group)
				expect(group:FindFirstChildWhichIsA("UIListLayout")):toBeNil()
				expect(group:FindFirstChildWhichIsA("UIPadding")):toBeNil()
				expect(panel:FindFirstChildWhichIsA("UIListLayout")):toBeNil()
				local inset = assert(panel:FindFirstChildWhichIsA("UIPadding"))
				expect(inset.PaddingLeft.Offset == 0 and inset.PaddingTop.Offset == 0):toBe(true)
				expect(w.room().Parent):toBe(group)
				w.stop()
			end
		end)

		c("a bottom sheet has a horizontal bar at the top and reserves the top", function()
			local w = mount(nil, WIDE)
			local handle, pill, padding = grip(w)
			local D2 = w.engine.types.UDim2
			expect(handle.Size):toBe(D2.fromOffset(88, 44))
			expect(handle.Position):toBe(D2.new(0.5, 0, 0, 10))
			expect(handle.AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(pill.Size):toBe(D2.fromOffset(36, 5))
			expect(handle:IsDescendantOf(w.room())):toBe(false)
			expect(padding.top):toBe(40)
			expect(padding.left):toBe(padding.right)
			w.stop()
		end)

		c("a sheet from the right has a vertical bar on its left edge and reserves the left", function()
			local w = mount({ placement = "side" }, WIDE)
			local handle, pill, padding = grip(w)
			local D2 = w.engine.types.UDim2
			expect(handle.Size):toBe(D2.fromOffset(44, 88))
			expect(handle.AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(handle.Position):toBe(D2.new(0, 10, 0.5, 0))
			expect(pill.Size):toBe(D2.fromOffset(5, 36))
			expect(padding.left - 28):toBe(padding.right)
			expect(padding.top):toBe(12)
			expect(padding.right):toBe(16)
			w.stop()
			local left = mount({ placement = "side", edge = "left" }, WIDE)
			local leftHandle, _, leftPadding = grip(left)
			expect(leftHandle.AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(leftHandle.Position):toBe(left.engine.types.UDim2.new(1, -10, 0.5, 0))
			expect(leftPadding.right):toBe(44)
			expect(leftPadding.left):toBe(16)
			left.stop()
		end)

		c("a hidden grabber reserves no side", function()
			local w = mount({ dragIndicator = "hidden", placement = "side" }, WIDE)
			local handle, _, padding = grip(w)
			expect(handle.Visible):toBe(false)
			expect(padding.left):toBe(16)
			expect(padding.top):toBe(12)
			w.stop()
		end)

		c("dragging a side grabber toward its edge dismisses; a short pull springs back", function()
			local w = mount({ placement = "side" }, { room = V2.new(1200, 800) })
			w.advance(0.5, 10)
			local panel, drag = w.panel(), w.get("UIDragDetector", "UIDragDetector")
			expect(drag.DragAxis):toBe(V2.new(1, 0))
			Nodes.fire(drag.DragStart, V2.new(100, 300))
			w.tick(0.5)
			Nodes.fire(drag.DragContinue, V2.new(130, 300))
			expect(panel.Position.X.Offset):toBe(30)
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(w.shown:peek()):toBe(true)
			w.advance(0.5, 10)
			expect(panel.Position.X.Offset):toBe(0)
			Nodes.fire(drag.DragStart, V2.new(100, 300))
			w.tick(0.5)
			Nodes.fire(drag.DragContinue, V2.new(400, 300))
			expect(panel.Position.X.Offset):toBe(300)
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(w.shown:peek()):toBe(false)
			w.advance(0.05, 1)
			expect(panel.Position.X.Offset >= 300):toBe(true)
			w.stop()
		end)
	end)

	suite("native Sheet: the whole sheet moves as one unit", function(c)
		c("a drag below the lowest detent moves the whole sheet down; dismissal continues from there", function()
			local w = mount({ actions = { act("Apply") } })
			w.advance(0.5, 10)
			local panel, drag = w.panel(), w.get("UIDragDetector", "UIDragDetector")
			local rest = panel.Size.Y.Offset
			expect(rest):toBe(300)
			Nodes.fire(drag.DragStart, V2.new(0, 0))
			w.tick(0.5)
			Nodes.fire(drag.DragContinue, V2.new(0, 100))
			expect(panel.Size.Y.Offset):toBe(rest)
			expect(panel.Position.Y.Offset):toBe(100)
			expect(w.get("Actions", "Frame"):IsDescendantOf(panel)):toBe(true)
			Nodes.fire(drag.DragContinue, V2.new(0, 250))
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(w.shown:peek()):toBe(false)
			expect(panel.Position.Y.Offset):toBe(250)
			w.advance(0.02, 1)
			expect(panel.Size.Y.Offset):toBe(rest)
			expect(panel.Position.Y.Offset >= 250):toBe(true)
			w.stop()
		end)
	end)

	suite("native Sheet: a bottom sheet's plate reaches the glass", function(c)
		type Bands = { width: number, height: number, top: number, left: number, bottom: number, right: number }
		type GlassSpec = {
			width: string?,
			placement: string?,
			motionLevel: ("normal" | "limited" | "none")?,
			unsettled: boolean?,
		}
		local PORTRAIT: Bands = { width = 390, height = 844, top = 106, left = 0, bottom = 34, right = 0 }
		local LANDSCAPE: Bands = { width = 844, height = 390, top = 58, left = 47, bottom = 21, right = 47 }
		local RADIUS = 12

		local function glassSheet(bands: Bands, spec: GlassSpec): Mounted
			local safe = V2.new(bands.width - bands.left - bands.right, bands.height - bands.top - bands.bottom)
			local w = mount(
				{ width = spec.width, placement = spec.placement },
				{ shown = Compose.cell(false), motionLevel = spec.motionLevel, unsettled = spec.unsettled },
				{ size = safe }
			)
			local T = w.engine.types
			w.engine.environment.fakeOn(w.gui, "GetInsetArea", function(_self: unknown, inset: unknown): unknown
				if inset == T.Enum.ScreenInsets.None then
					return T.Rect.new(0, 0, bands.width, bands.height)
				end
				return T.Rect.new(bands.left, bands.top, bands.width - bands.right, bands.height - bands.bottom)
			end)
			w.poke(w.gui, "TopbarInset", T.Rect.new(0, 0, bands.width, bands.top))
			w.screen.ScreenInsets = T.Enum.ScreenInsets.CoreUISafeInsets
			w.screen.ClipToDeviceSafeArea = true
			w.shown:set(true)
			w.poke(w.get("Modal", "Frame"), "AbsoluteSize", safe)
			if not spec.unsettled then
				w.advance(1 / 300, 2)
			end
			return w
		end

		local function box(node: GuiObject): { number }
			return { node.Position.X.Offset, node.Position.Y.Offset, node.Size.X.Offset, node.Size.Y.Offset }
		end

		c("the plate continues under the home indicator; the content keeps its safe place", function()
			local safe = V2.new(390, 704)
			local plain = mount(nil, { room = safe, motionLevel = "none" }, { size = safe })
			local room, grip = box(plain.room()), box(plain.grabber())
			expect(box(plain.panel())):toEqual({ 0, 0, 390, 352 })
			plain.stop()
			local w = glassSheet(PORTRAIT, { motionLevel = "none" })
			local band = 34 + RADIUS
			expect(box(w.panel())):toEqual({ 0, band, 390, 352 + band })
			expect(box(w.room())):toEqual(room)
			expect(box(w.grabber())):toEqual(grip)
			expect(w.panel():HasTag("facet-sheet")):toBe(true)
			w.kb(250, true, 390)
			expect(box(w.panel())):toEqual({ 0, -250, 390, 227 })
			w.kb(250, false, 390)
			expect(box(w.panel())):toEqual({ 0, band, 390, 352 + band })
			w.stop()
		end)

		c("the plate shares the device clipping lease with the scrim and returns it", function()
			local w = glassSheet(PORTRAIT, { motionLevel = "none" })
			local scrim = w.get("Scrim", "ScrollingFrame")
			expect(scrim.Position.Y.Offset):toBe(-106)
			expect(scrim.Size.Y.Offset):toBe(106 + 34)
			expect(w.screen.ClipToDeviceSafeArea):toBe(false)
			w.kb(250, true, 390)
			expect(w.panel().Position.Y.Offset):toBe(-250)
			expect(w.screen.ClipToDeviceSafeArea):toBe(false)
			w.kb(250, false, 390)
			w.shown:set(false)
			w.advance(0.5, 10)
			expect(w.find("SheetPanel")):toBeNil()
			expect(w.find("Scrim")):toBeNil()
			expect(w.screen.ClipToDeviceSafeArea):toBe(true)
			w.shown:set(true)
			w.size(w.get("Modal", "Frame"), 390, 704)
			w.advance(1 / 300, 2)
			expect(w.panel().Position.Y.Offset):toBe(34 + RADIUS)
			expect(w.screen.ClipToDeviceSafeArea):toBe(false)
			w.stop()
		end)

		c("a sheet as wide as the screen also reaches the side cutouts", function()
			for _, side in
				{
					{ left = 47, right = 47, past = 47 },
					{ left = 0, right = 48, past = 0 },
					{ left = 0, right = 47, past = 1 },
				}
			do
				local bands: Bands =
					{ width = 844, height = 390, top = 58, left = side.left, bottom = 21, right = side.right }
				local band = 21 + RADIUS
				local w = glassSheet(bands, { width = "wide", motionLevel = "none" })
				local panel, room = w.panel(), w.room()
				expect(panel.Size.X.Offset):toBe(844 - side.left + side.past)
				expect(panel.Position.X.Offset):toBe((side.right - side.past) / 2)
				expect(panel.Position.Y.Offset):toBe(band)
				expect(room.Position.X.Offset):toBe(16 + side.past)
				expect(room.Size.X.Offset):toBe(-32 - side.past - side.right)
				expect(w.grabber().Position.X.Offset):toBe((side.past - side.right) / 2)
				w.stop()
				local narrow = glassSheet(bands, { motionLevel = "none" })
				local nb = box(narrow.panel())
				expect(nb[1]):toBe(0)
				expect(nb[2]):toBe(band)
				expect(nb[3]):toBe(560)
				expect(box(narrow.room())[1]):toBe(16)
				narrow.stop()
			end
		end)

		c("side and center sheets keep their plate at the safe area", function()
			local safe = V2.new(750, 311)
			for _, placement in { "side", "center" } do
				local plain = mount({ placement = placement }, { room = safe, motionLevel = "none" }, { size = safe })
				local panel, room = box(plain.panel()), box(plain.room())
				plain.stop()
				local w = glassSheet(LANDSCAPE, { placement = placement, motionLevel = "none" })
				expect(box(w.panel())):toEqual(panel)
				expect(box(w.room())):toEqual(room)
				expect(w.screen.ClipToDeviceSafeArea):toBe(false)
				w.shown:set(false)
				w.advance(0.5, 10)
				expect(w.screen.ClipToDeviceSafeArea):toBe(true)
				w.stop()
			end
		end)

		c("the plate moves with the panel past the glass and through a drag", function()
			local w = glassSheet(PORTRAIT, { unsettled = true })
			local panel, band = w.panel(), 34 + RADIUS
			expect(panel.Size.Y.Offset):toBe(352 + band)
			expect(panel.Position.Y.Offset - panel.Size.Y.Offset):toBe(band)
			w.advance(1 / 300, 2)
			w.advance(0.5, 10)
			expect(box(panel)):toEqual({ 0, band, 390, 352 + band })
			local drag = w.get("UIDragDetector", "UIDragDetector")
			Nodes.fire(drag.DragStart, V2.new(0, 0))
			w.tick(0.5)
			Nodes.fire(drag.DragContinue, V2.new(0, 100))
			expect(box(panel)):toEqual({ 0, 100 + band, 390, 352 + band })
			Nodes.fire(drag.DragContinue, V2.new(0, 250))
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(w.shown:peek()):toBe(false)
			w.advance(0.02, 1)
			expect(panel.Size.Y.Offset):toBe(352 + band)
			expect(panel.Position.Y.Offset >= 250 + band):toBe(true)
			w.advance(1, 20)
			expect(w.find("SheetPanel")):toBeNil()
			expect(w.screen.ClipToDeviceSafeArea):toBe(true)
			w.stop()
		end)
	end)

	suite("native panels: a skinned panel keeps its content inside the art carve", function(c)
		c("a skinned Sheet insets header, body and actions by the carve; the grabber sits inside it", function()
			local w = mount({ actions = { act("Apply") } }, { theme = fantasy })
			expect(insetSides(w)):toBe("70 46 42 46")
			local bar = w.grabber().Position.Y.Offset
			expect(bar - 10 >= 30 and bar + 10 <= 58):toBe(true)
			expect(w.grabber():GetAttribute("FacetFocusPart")):toBe("DragHandle")
			w.stop()
			local side = mount({ placement = "side" }, { theme = fantasy, room = V2.new(1200, 800) })
			expect(insetSides(side)):toBe("42 46 42 74")
			local x = side.grabber().Position.X.Offset
			expect(x - 10 >= 30 and x + 10 <= 58):toBe(true)
			side.stop()
		end)

		c("keeps Sheet spacing inside a live theme carve even without body padding", function()
			local theme = Compose.cell(fantasy)
			local w = mount({ contentInset = "none", dragIndicator = "hidden" }, { theme = theme })
			expect(insetSides(w)):toBe("42 46 42 46")
			theme:set(parchment)
			expect(insetSides(w)):toBe("30 34 30 34")
			theme:set(assert((themes.define(themes.neutralPackage()))))
			expect(insetSides(w)):toBe("12 16 12 16")
			w.stop()
		end)

		c("stacks Sheet actions when the theme frame leaves too little width", function()
			local w = mount({
				actionLayout = "row",
				actions = { act("Cancel"), act("Apply") },
			}, { theme = parchment, room = V2.new(390, 640) })
			w.poke(w.get("Cancel", "TextButton"), "TextBounds", V2.new(150, 20))
			w.poke(w.get("Apply", "TextButton"), "TextBounds", V2.new(150, 20))
			expect(assert(w.get("Actions", "Frame"):FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(
				w.Enum.FillDirection.Vertical
			)
			w.stop()
		end)

		c("a wrapping Sheet title takes its height at the width it gets, so it never runs into the body", function()
			local w = mount({ closeButton = true })
			local title = w.get("Title", "TextLabel")
			expect(title.TextWrapped):toBe(true)
			expect(title.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			expect(title.Size.X.Scale):toBe(1)
			w.stop()
		end)

		c("a skinned Dialog and Popover inset by the carve and follow a live theme change", function()
			local theme = Compose.cell(fantasy)
			local w = overlay.new(function(UI, Host)
				return Host.Frame {
					UI.Dialog "Confirm" {
						isPresented = Compose.cell(true),
						onPresentedChange = noop,
						title = "Leave?",
						content = function(): Instance
							return Host.TextLabel "Line" { Text = "Body" }
						end,
					},
					UI.Popover "Tip" {
						isPresented = Compose.cell(true),
						onPresentedChange = noop,
						trigger = UI.Button "Open" { label = "Open" },
						content = function(): Instance
							return Host.TextLabel "PopLine" { Text = "Body" }
						end,
					},
				}
			end, { theme = theme })
			local dialog, popover: Instance = w.get("Regions", "Frame"), w.get("PopLine", "TextLabel")
			while popover.Name ~= "Panel" do
				popover = assert(popover.Parent)
			end
			expect(sides(assert(dialog:FindFirstChildWhichIsA("UIPadding")))):toBe("30 30 30 30")
			expect(sides(assert(popover:FindFirstChildWhichIsA("UIPadding")))):toBe("30 30 30 30")
			theme:set(themes.neutralPackage())
			expect(sides(assert(dialog:FindFirstChildWhichIsA("UIPadding")))):toBe("16 16 16 16")
			w.stop()
		end)
	end)

	suite("native panels: the theme title plaque carries the surface title", function(c)
		local PLAQUE = assert(fantasy.assets).ornate_plaque.content
		local function plaque(root: Instance): ImageLabel
			for _, node in root:GetDescendants() do
				if node:IsA("ImageLabel") and node.Image == PLAQUE then
					return node
				end
			end
			error("missing plaque")
		end

		c("a titled Sheet paints its title in the plaque, and the header title steps aside", function()
			local w = mount({ title = "Filters" }, { theme = fantasy })
			local art = plaque(w.panel())
			expect(art.Visible):toBe(true)
			expect(w.get("PlaqueCaption", "TextLabel", art).Text):toBe("Filters")
			expect(w.panel():HasTag("facet-skin-caption")):toBe(true)
			expect(w.get("Title", "TextLabel").Visible):toBe(false)
			w.stop()
		end)

		c("a surface without a title draws no plaque", function()
			local w = overlay.new(function(UI, Host)
				return UI.Dialog "Plain" {
					isPresented = Compose.cell(true),
					onPresentedChange = noop,
					content = function(): Instance
						return Host.TextLabel "Line" { Text = "Body" }
					end,
				}
			end, { theme = fantasy })
			local panel = w.get("Panel", "Frame")
			local art = plaque(panel)
			expect(art.Visible):toBe(false)
			expect(Nodes.find(art, "PlaqueCaption")):toBeNil()
			expect(panel:HasTag("facet-skin-caption")):toBe(false)
			w.stop()
		end)

		c("the plaque grows around its title, centred on its edge, and never shrinks below its art", function()
			local w = mount({ title = "Filters" }, { theme = fantasy })
			local art, D2 = plaque(w.panel()), w.engine.types.UDim2
			expect(art.AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(art.Position):toBe(D2.new(0.5, 0, 0, 0))
			local caption = w.get("PlaqueCaption", "TextLabel", art)
			local insets = assert(caption:FindFirstChildWhichIsA("UIPadding"))
			local across = insets.PaddingLeft.Offset + insets.PaddingRight.Offset
			local down = insets.PaddingTop.Offset + insets.PaddingBottom.Offset
			expect(art.ScaleType):toBe(w.Enum.ScaleType.Slice)
			expect(insets.PaddingTop.Offset >= 13 and insets.PaddingBottom.Offset >= 15):toBe(true)
			w.poke(caption, "TextBounds", V2.new(300.4, 38))
			expect(art.Size):toBe(D2.fromOffset(301 + across, 38 + down))
			w.poke(caption, "TextBounds", V2.new(20, 10))
			expect(art.Size):toBe(D2.fromOffset(176, 40))
			w.stop()
		end)

		c(
			"a centered sheet opens at hug height when detents are omitted",
			function()
				for _, item in
					{
						{ name = "CenteredDefault", detents = nil, tall = false },
						{ name = "CenteredLarge", detents = { "large" } :: { SheetDetent }?, tall = true },
					}
				do
					local w = overlay.new(function(UI, Host)
						return UI.Sheet(item.name) {
							isPresented = Compose.cell(true),
							placement = "center",
							detents = item.detents,
							title = "Shop",
							content = function()
								return Host.TextLabel "Copy" { Text = LONG, TextWrapped = true }
							end,
						}
					end, { motionLevel = "none" })
					w.size(w.get("Modal", "Frame"), 1200, 800)
					w.advance(1 / 300, 2)
					local height = w.get("SheetPanel", "Frame").Size.Y.Offset
					expect(if item.tall then height > 650 else height < 650):toBe(true)
					w.stop()
				end
			end,
			"native_sheet_parts::native panels: the theme title plaque carries the surface title::a centered sheet opens at large height when detents are omitted"
		)

		c("a read-only Compose.formula for isPresented closes via onPresentedChange", function()
			local active = Compose.cell("shop" :: string?)
			local presented = Compose.formula(function(use: Facet.Use)
				return use(active) == "shop"
			end)
			local w = overlay.new(function(UI, Host)
				return UI.Sheet "FormulaSheet" {
					isPresented = presented,
					onPresentedChange = function(open: boolean)
						if not open and active:peek() == "shop" then
							active:set(nil)
						end
					end,
					closeButton = true,
					title = "Shop",
					content = function()
						return Host.TextLabel "Copy" { Text = "Body" }
					end,
				}
			end, { motionLevel = "none" })
			expect(w.find("SheetPanel") ~= nil):toBe(true)
			Nodes.fire(w.get("Close", "TextButton").Activated)
			expect(active:peek()):toBeNil()
			w.stop()
		end)
	end)
end
