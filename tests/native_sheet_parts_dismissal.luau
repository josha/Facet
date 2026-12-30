--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness, c: (name: string, run: (Verify.Context) -> (), id: string?) -> ())
	type FrameNativeProps = typeof(require("@repo/tools/typecheck/aliases").FrameNativeProps)
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local Navigation = require("../src/ui/navigation_props")
	local overlay = require("./lib/overlay_world")
	local expect = require("./native_sheet_parts_fixtures").expect
	local built = require("./native_sheet_parts_fixtures").built
	local act = require("./native_sheet_parts_fixtures").act
	local mount = require("./native_sheet_parts_fixtures").mount
	local dragMove = require("./native_sheet_parts_fixtures").dragMove
	local three = require("./native_sheet_parts_margin_fixtures").three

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
				{ role = "default", expected = "Claim" },
				{ role = "destructive", expected = "Later" },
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

			local chosen = Compose.cell<<{ [string]: boolean }>>({ normal = true, hard = true })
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
end
