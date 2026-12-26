--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type DialogAction = typeof(require("@repo/tools/typecheck/aliases").DialogAction)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ScreenGuiConstructor = typeof(require("@repo/tools/typecheck/aliases").ScreenGuiConstructor)

	local Compose = require("../src/vendor/compose/src/core")
	local OverlayProps = require("../src/ui/overlay_props")
	local Nav = require("../src/ui/navigation_types")
	local NavProps = require("../src/ui/navigation_props")
	type Builder = (FacetControls, RobloxHost) -> OverlayProps.DialogSpec
	local overlay = require("./lib/overlay_world")
	local fadeKit = require("./lib/fade")
	local parts = require("../src/ui/overlay_parts")
	local controls = require("../src/ui")
	local Types = require("../src/ui/types")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local UserInputType = require("./lib/native_engine").types.Enum.UserInputType

	type Log = { changes: { boolean }, dismissed: { string }, pressed: { string } }

	local function caller(accept: boolean?): (Compose.Value<boolean>, Log, (boolean) -> ())
		local open = Compose.cell(true)
		local log: Log = { changes = {}, dismissed = {}, pressed = {} }
		return open,
			log,
			function(nextValue: boolean)
				table.insert(log.changes, nextValue)
				if accept ~= false then
					open:set(nextValue)
				end
			end
	end

	local function standard(
		open: Compose.Value<boolean>,
		log: Log,
		change: (boolean) -> (),
		extra: Nodes.Fields?
	): Builder
		return function(UI: FacetControls, Host: RobloxHost)
			local spec: OverlayProps.DialogSpec = {
				isPresented = open,
				onPresentedChange = change,
				onDismiss = function(reason: string)
					table.insert(log.dismissed, reason)
				end,
				title = "Leave the race?",
				content = function(): Instance
					return Host.TextLabel "Line" { Text = "Your lap will not count." }
				end,
				actions = {
					{
						id = "Stay",
						label = "Stay",
						role = "cancel" :: "cancel",
						onActivate = function()
							table.insert(log.pressed, "Stay")
						end,
					} :: DialogAction,
					{
						id = "Leave",
						label = "Leave",
						role = "default" :: "default",
						onActivate = function()
							table.insert(log.pressed, "Leave")
						end,
					} :: DialogAction,
				},
			}
			Nodes.merge(spec, extra)
			return spec
		end
	end

	local function mount(specOf: Builder, options: Types.Config?, setup: overlay.Setup?)
		return overlay.new(function(UI: FacetControls, Host: RobloxHost, _, gui)
			local opener = UI.Button "Opener" { label = "Open" }
			gui.SelectedObject = opener
			return Host.Frame { opener, UI.Dialog(specOf(UI, Host), "Confirm") }
		end, options, setup)
	end

	local function actionButton(w: overlay.World, id: string)
		return Nodes.find(w.get("Actions", "Frame"), id)
	end

	describe("native Dialog: one Back press closes one modal", function()
		it("restores content after the fade shell ends before materialization", {
			id = "native_dialog::native Dialog: one Back press closes one modal::restores content after the fade shell ends before materialization",
			run = function()
				local shown, log, change = caller()
				local w = mount(standard(shown, log, change), nil, { runService = true })
				local panel, line = w.get("Panel", "Frame"), w.get("Line", "TextLabel")
				w.size(panel, 560, 200)
				w.advance(1, 60)
				expect(line:IsDescendantOf(panel)):toBe(true)
				expect(w.get("Line", "TextLabel")):toBe(line)
				w.stop()
			end,
		})
		it("fully masks the native preparation frame", {
			id = "native_dialog::native Dialog: one Back press closes one modal::fully masks the native preparation frame",
			run = function()
				local shown, log, change = caller()
				local w = mount(standard(shown, log, change), nil, { runService = true })
				expect(w.get("Fade", "CanvasGroup").GroupTransparency):toBe(1)
				w.size(w.get("Panel", "Frame"), 560, 200)
				w.advance(1, 60)
				expect(w.get("Line", "TextLabel") ~= nil):toBe(true)
				expect(fadeKit.of(w.get("Panel", "Frame"))):toBe(0)
				expect(w.get("Panel", "Frame"):FindFirstChild("FadeStroke")):toBe(nil)
				expect(w.get("Panel", "Frame"):HasTag("facet-fading")):toBe(false)
				w.stop()
			end,
		})

		it("keeps the panel slot fixed while its paint appears", {
			id = "native_dialog::native Dialog: one Back press closes one modal::keeps the panel slot fixed while its paint appears",
			run = function()
				local shown, log, change = caller()
				local w = mount(standard(shown, log, change))
				local panel = w.get("Panel", "Frame")
				w.size(panel, 560, 200)
				w.advance(1 / 60, 3)
				expect(panel.Size.X.Offset):toBe(560)
				expect(panel.Size.Y.Offset):toBe(200)
				w.stop()
			end,
		})
		it("converts viewport and held panel bounds to layout units", {
			id = "native_dialog::native Dialog: one Back press closes one modal::converts viewport and held panel bounds to layout units",
			run = function()
				local shown, log, change = caller()
				local w = mount(standard(shown, log, change))
				w.size(w.screen, 400 * 0.513, 600 * 0.513)
				local panel = w.get("Panel", "Frame")
				w.size(panel, 368 * 0.513, 200 * 0.513)
				for _, probe in w.all("LayoutUnit", "GuiObject") do
					w.size(probe, 100 * 0.513, 0.513)
				end
				w.advance(0.5, 30)
				expect(panel.Size.X.Offset):toBe(368)
				expect(panel.Position.Y.Offset):toBe(0)
				w.stop()
			end,
		})
		it("keeps the new destination selected when dismissal removes the opener", {
			id = "native_dialog::keeps the new destination selected when dismissal removes the opener",
			run = function()
				local open, log, change = caller()
				open:set(false)
				local w = assert(overlay.new(function(UI: FacetControls, Host: RobloxHost, _, gui)
					local opener = UI.Button "Opener" { label = "Open" }
					local destination = UI.Button "Home" { label = "Home" }
					gui.SelectedObject = opener
					Compose.watch(function(use: Compose.Use)
						if not use(open) and opener.Parent then
							opener.Parent = nil
							gui.SelectedObject = destination
						end
					end)
					return Host.Frame {
						opener,
						destination,
						UI.Dialog(standard(open, log, change)(UI, Host), "Confirm"),
					}
				end, { motionLevel = "none" }))
				w.gui.SelectedObject = w.get("Opener", "TextButton")
				open:set(true)
				w.advance(0.1)
				w.gui.SelectedObject = Nodes.as(actionButton(w, "Stay"), "TextButton")
				expect(assert(w.gui.SelectedObject):IsDescendantOf(Nodes.as(w.find("Panel"), "Frame"))):toBe(true)
				open:set(false)
				w.advance(0.1)
				expect(w.gui.SelectedObject == w.find("Home")):toBe(true)
				w.stop()
			end,
		})
		it("Back returns selection to an opener beside a NavigationStack", {
			id = "native_dialog::native Dialog: one Back press closes one modal::Back returns selection to an opener beside a NavigationStack",
			run = function()
				local open, log, change = caller()
				open:set(false)
				local opener: GuiObject
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, _, gui)
					opener = UI.Button "Opener" {
						label = "Open",
						onActivate = function()
							open:set(true)
						end,
					}
					gui.SelectedObject = opener
					local stackSpec: NavProps.NavigationStackSpec = {
						path = Compose.cell({}),
						destinations = {},
						root = {
							content = function(): Instance
								return UI.Button "Home" { label = "Home" }
							end,
						},
					}
					return Host.Frame {
						opener,
						UI.NavigationStack "App"(stackSpec),
						UI.Dialog(standard(open, log, change)(UI, Host), "Confirm"),
					}
				end, { motionLevel = "none" })
				w.gui.SelectedObject = opener
				open:set(true)
				w.advance(0.1)
				expect(w.gui.SelectedObject ~= opener):toBe(true)
				Nodes.fire(w.action("ModalBack").Pressed)
				w.advance(0.1)
				expect((open:peek())):toBe(false)
				expect(w.gui.SelectedObject):toBe(opener)
				w.stop()
			end,
		})
		it("the modal under a closing one ignores the Back press that closed it", {
			id = "native_dialog::native Dialog: one Back press closes one modal::the modal under a closing one ignores the Back press that closed it",
			run = function()
				local outerOpen, outerLog, outerChange = caller()
				local innerOpen, innerLog, innerChange = caller()
				local w = assert(overlay.new(function(UI: FacetControls, Host: RobloxHost, _, gui)
					local opener = UI.Button "Opener" { label = "Open" }
					gui.SelectedObject = opener
					return Host.Frame {
						opener,
						UI.Dialog(standard(outerOpen, outerLog, outerChange)(UI, Host), "Outer"),
						UI.Dialog(standard(innerOpen, innerLog, innerChange)(UI, Host), "Inner"),
					}
				end, { motionLevel = "none" }))
				assert(w.screen.Parent).Parent = w.engine.new("DataModel")
				w.advance(0.1)
				local closing = w.action("ModalBack")
				closing:Fire(true)
				expect((innerOpen:peek())):toBe(false)
				local under = w.action("ModalBack")
				expect(under ~= nil):toBe(true)
				expect(under ~= closing):toBe(true)
				expect((under:GetState())):toBe(false)
				expect((outerOpen:peek())):toBe(true)
				closing:Fire(false)
				under:Fire(false)
				expect((outerOpen:peek())):toBe(true)
				under:Fire(true)
				expect((outerOpen:peek())):toBe(false)
				w.stop()
			end,
		})
	end)

	describe("native Dialog: Tab and Escape arrive through UserInputService", function()
		local heldKeys: { [overlay.World]: { [string]: boolean } } = {}
		local function key(w: overlay.World, name: string, began: boolean, modifier: string?)
			local held: { [string]: boolean } = heldKeys[w] or {}
			heldKeys[w] = held
			held[name] = if began then true else nil
			w.engine.environment.fakeOn(w.input, "IsKeyDown", function(_: unknown, code: Enum.KeyCode): boolean
				return held[code.Name] == true
			end)
			local event = {
				KeyCode = assert(w.Enum.KeyCode:FromName(name)),
				UserInputType = w.Enum.UserInputType.Keyboard,
				IsModifierKeyDown = function(_: unknown, held: Enum.ModifierKey): boolean
					return held.Name == modifier
				end,
			}
			if began then
				Nodes.fire(w.input.InputBegan, event, true)
			else
				Nodes.fire(w.input.InputEnded, event, true)
			end
		end

		it("a Tab the engine keeps from input actions still walks the dialog, one step per press", {
			id = "native_dialog::native Dialog: Tab and Escape arrive through UserInputService::a Tab the engine keeps from input actions still walks the dialog, one step per press",
			run = function()
				local open, log, change = caller()
				local w = assert(
					mount(standard(open, log, change), nil, { inputs = true, lastInputType = UserInputType.Keyboard })
				)
				w.engine.environment.poke(w.input, "KeyboardEnabled", true)
				local first = w.gui.SelectedObject
				expect(first ~= nil):toBe(true)
				key(w, "Tab", true)
				local second = w.gui.SelectedObject
				expect(second ~= first):toBe(true)
				local traverse
				for _, node in assert(w.screen.Parent):GetDescendants() do
					if node:IsA("InputAction") and node.Name == "Traverse" then
						traverse = node
					end
				end
				Nodes.fire(Nodes.as(traverse, "InputAction").Pressed)
				expect(w.gui.SelectedObject):toBe(second)
				key(w, "Tab", false)
				Nodes.fire(Nodes.as(traverse, "InputAction").Released)
				Nodes.fire(Nodes.as(traverse, "InputAction").Pressed)
				expect(w.gui.SelectedObject ~= second):toBe(true)
				Nodes.fire(Nodes.as(traverse, "InputAction").Released)
				w.stop()
			end,
		})

		it("one Escape closes only the top of two stacked dialogs", {
			id = "native_dialog::native Dialog: Tab and Escape arrive through UserInputService::one Escape closes only the top of two stacked dialogs",
			run = function()
				local outerOpen, outerLog, outerChange = caller()
				local innerOpen, innerLog, innerChange = caller()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, _, gui)
					local opener = UI.Button "Opener" { label = "Open" }
					gui.SelectedObject = opener
					return Host.Frame {
						opener,
						UI.Dialog(standard(outerOpen, outerLog, outerChange)(UI, Host), "Outer"),
						UI.Dialog(standard(innerOpen, innerLog, innerChange)(UI, Host), "Inner"),
					}
				end, { motionLevel = "none" }, { inputs = true })
				w.advance(0.1)
				key(w, "Escape", true)
				key(w, "Escape", false)
				expect(`{innerOpen:peek()} {outerOpen:peek()}`):toBe("false true")
				w.stop()
			end,
		})

		it("an Escape while the Roblox menu is open closes nothing", {
			id = "native_dialog::native Dialog: Tab and Escape arrive through UserInputService::an Escape while the Roblox menu is open closes nothing",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change), { motionLevel = "none" }, { inputs = true })
				w.advance(0.1)
				w.engine.environment.poke(w.gui, "MenuIsOpen", true)
				key(w, "Escape", true)
				key(w, "Escape", false)
				expect((open:peek())):toBe(true)
				w.engine.environment.poke(w.gui, "MenuIsOpen", false)
				key(w, "Escape", true)
				key(w, "Escape", false)
				expect((open:peek())):toBe(false)
				w.stop()
			end,
		})

		it("with two Facet control sets, one Escape closes only the dialog that holds the selection", {
			id = "native_dialog::native Dialog: Tab and Escape arrive through UserInputService::with two Facet control sets, one Escape closes only the dialog that holds the selection",
			run = function()
				local firstOpen, firstLog, firstChange = caller()
				local secondOpen, secondLog, secondChange = caller()
				local w = mount(standard(firstOpen, firstLog, firstChange), { motionLevel = "none" }, { inputs = true })
				local target = w.engine.new("Folder")
				local other = controls(Compose, w.runtime, {
					types = w.engine.types,
					inputParent = target,
					services = { GuiService = w.gui, UserInputService = w.input },
					motionLevel = "none",
				})
				local stop = w.runtime.mount(function()
					return Facet.host(w.runtime).ScreenGui({
						other.Dialog(
							standard(secondOpen, secondLog, secondChange)(other, Facet.host(w.runtime)),
							"Second"
						),
					})
				end, target)
				w.advance(0.1)
				local panel = Nodes.find(target, "Actions")
				w.gui.SelectedObject = Nodes.as(Nodes.find(panel, "Stay"), "TextButton")
				key(w, "Escape", true)
				key(w, "Escape", false)
				expect(`{firstOpen:peek()} {secondOpen:peek()}`):toBe("true false")
				stop()
				w.stop()
			end,
		})

		it("Tab leaves only a Facet text field, and never with Ctrl, Alt or Meta held", {
			id = "native_dialog::native Dialog: Tab and Escape arrive through UserInputService::Tab leaves only a Facet text field, and never with Ctrl, Alt or Meta held",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change), nil, { inputs = true })
				w.engine.environment.poke(w.input, "KeyboardEnabled", true)
				local start = w.gui.SelectedObject
				local foreign = w.engine.new("TextBox")
				w.engine.environment.fakeOn(w.input, "GetFocusedTextBox", function()
					return foreign
				end)
				key(w, "Tab", true)
				key(w, "Tab", false)
				expect(w.gui.SelectedObject):toBe(start)
				w.engine.environment.fakeOn(w.input, "GetFocusedTextBox", function()
					return nil
				end)
				for _, modifier in { "Ctrl", "Alt", "Meta" } do
					key(w, "Tab", true, modifier)
					key(w, "Tab", false, modifier)
					expect(w.gui.SelectedObject):toBe(start)
				end
				key(w, "Tab", true, "Shift")
				key(w, "Tab", false, "Shift")
				expect(w.gui.SelectedObject ~= start):toBe(true)
				w.gui.SelectedObject = start
				key(w, "Tab", true)
				key(w, "Tab", false)
				expect(w.gui.SelectedObject ~= start):toBe(true)
				w.stop()
			end,
		})

		it("an Escape the engine keeps from input actions closes the dialog once, and not while typing", {
			id = "native_dialog::native Dialog: Tab and Escape arrive through UserInputService::an Escape the engine keeps from input actions closes the dialog once, and not while typing",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change), { motionLevel = "none" }, { inputs = true })
				w.advance(0.1)
				w.engine.environment.fakeOn(w.input, "GetFocusedTextBox", function()
					return w.engine.new("TextBox")
				end)
				key(w, "Escape", true)
				key(w, "Escape", false)
				expect((open:peek())):toBe(true)
				w.engine.environment.fakeOn(w.input, "GetFocusedTextBox", function()
					return nil
				end)
				key(w, "Escape", true)
				local back = w.findAction("ModalBack")
				if back then
					Nodes.fire(back.Pressed)
				end
				key(w, "Escape", false)
				expect((open:peek())):toBe(false)
				expect(#log.changes):toBe(1)
				w.stop()
			end,
		})

		it("escapeNavigation = false leaves Escape unbound on dialogs while ButtonB still closes them", {
			id = "native_dialog::native Dialog: Tab and Escape arrive through UserInputService::escapeNavigation = false leaves Escape unbound on dialogs while ButtonB still closes them",
			run = function()
				local open, log, change = caller()
				local w = mount(
					standard(open, log, change),
					{ motionLevel = "none", escapeNavigation = false },
					{ inputs = true }
				)
				w.advance(0.1)
				local back = assert(Nodes.action(assert(w.screen.Parent), "ModalBack"))
				local boundKeys: { string } = {}
				for _, child in back:GetChildren() do
					if child:IsA("InputBinding") then
						table.insert(boundKeys, child.KeyCode.Name)
					end
				end
				expect(table.concat(boundKeys, ",")):toBe("ButtonB")
				key(w, "Escape", true)
				key(w, "Escape", false)
				expect((open:peek())):toBe(true)
				Nodes.fire(back.Pressed)
				expect((open:peek())):toBe(false)
				expect(#log.changes):toBe(1)
				w.stop()
			end,
		})

		it("an Escape returns selection to an opener inside a NavigationStack page, which opens the dialog again", {
			id = "native_dialog::native Dialog: Tab and Escape arrive through UserInputService::an Escape returns selection to an opener inside a NavigationStack page, which opens the dialog again",
			run = function()
				local open, log, change = caller()
				open:set(false)
				local opener: GuiObject
				local entries: { Nav.NavigationEntry } = { { id = "detail" } }
				local path = Compose.cell(entries)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					local stackSpec: NavProps.NavigationStackSpec = {
						path = path,
						destinations = {
							detail = {
								content = function(): Instance
									opener = UI.Button "Opener" {
										label = "Open",
										onActivate = function()
											open:set(true)
										end,
									}
									return opener
								end,
							},
						},
						root = {
							content = function(): Instance
								return UI.Button "Home" { label = "Home" }
							end,
						},
					}
					return Host.Frame {
						UI.NavigationStack "App"(stackSpec),
						UI.Dialog(standard(open, log, change)(UI, Host), "Confirm"),
					}
				end, { motionLevel = "none" }, { inputs = true, lastInputType = UserInputType.Keyboard })
				w.advance(0.1)
				for cycle = 1, 2 do
					w.gui.SelectedObject = opener
					open:set(true)
					w.advance(0.1)
					expect(w.gui.SelectedObject ~= opener):toBe(true)
					key(w, "Escape", true)
					local back = w.findAction("ModalBack")
					if back then
						Nodes.fire(back.Pressed)
					end
					key(w, "Escape", false)
					w.advance(0.5)
					expect((open:peek())):toBe(false)
					expect(#path:peek()):toBe(1)
					expect(w.gui.SelectedObject):toBe(opener)
					expect(#log.changes):toBe(cycle)
				end
				w.stop()
			end,
		})
	end)

	describe("native Dialog: initial action", function()
		it("starts on the default action unless it is destructive, then on the safe choice", function()
			local parts = require("../src/ui/overlay_parts")
			local function pick(list: { parts.Candidate }): string
				return parts.initialAction(list) or "none"
			end
			expect(pick({
				{ id = "Later", role = "cancel", usable = true },
				{ id = "Claim", role = "default", usable = true },
			})):toBe("Claim")
			expect(pick({
				{ id = "Keep", role = "cancel", usable = true },
				{ id = "Sell", role = "destructive", usable = true },
			})):toBe("Keep")
			expect(pick({
				{ id = "Keep", role = "cancel", usable = true },
				{ id = "Sell", role = "destructive", usable = true, default = true },
			})):toBe("Keep")
			expect(pick({
				{ id = "Later", role = "cancel", usable = true },
				{ id = "Claim", role = "default", usable = false },
			})):toBe("Later")
			expect(pick({
				{ id = "Info", usable = false },
				{ id = "Delete", role = "destructive", usable = true },
			})):toBe("none")
			expect(pick({
				{ id = "One", usable = true },
				{ id = "Two", usable = true, default = true },
			})):toBe("Two")
		end)
	end)

	describe("native Dialog: the caller's fact decides", function()
		it("keeps the claimed selection and parent when the entry fade completes", {
			id = "native_dialog::native Dialog: the caller's fact decides::keeps the claimed selection and parent when the entry fade completes",
			run = function()
				local open, log, change = caller()
				local w = assert(mount(standard(open, log, change), nil, { lastInputType = UserInputType.Keyboard }))
				local stay = Nodes.as(actionButton(w, "Leave"), "TextButton")
				expect(w.find("Fade") ~= nil and stay:IsDescendantOf(Nodes.as(w.find("Fade"), "CanvasGroup"))):toBe(
					true
				)
				expect(w.gui.SelectedObject):toBe(stay)
				stay.AncestryChanged:Connect(function()
					if w.gui.SelectedObject == stay then
						w.gui.SelectedObject = nil
					end
				end)
				w.advance(1, 60)
				expect(Nodes.as(w.find("Fade"), "CanvasGroup").GroupTransparency):toBe(0)
				expect(w.gui.SelectedObject):toBe(stay)
				w.stop()
			end,
		})

		it("a child that arrives while the entry fade runs joins the fading group", {
			id = "native_dialog::native Dialog: the caller's fact decides::a child that arrives while the entry fade runs joins the fading group",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change))
				local fade = w.get("Fade", "CanvasGroup")
				expect(fade ~= nil):toBe(true)
				local late = w.engine.new("Frame")
				late.Name = "Late"
				late.Parent = fade.Parent
				w.advance(1 / 60)
				expect(late.Parent):toBe(fade)
				w.advance(1, 60)
				expect(w.get("Fade", "CanvasGroup").GroupTransparency):toBe(0)
				expect(late.Parent):toBe(fade)
				w.stop()
			end,
		})

		it("a dialog with actions has no close control unless it asks; one without actions keeps it", {
			id = "native_dialog::native Dialog: the caller's fact decides::a dialog with actions has no close control unless it asks; one without actions keeps it",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change, { closeButton = true }))
				expect((w.get("Close", "TextButton"):IsDescendantOf(w.get("Header", "Frame")))):toBe(true)
				w.stop()
				local bare = mount(standard(open, log, change, { actions = {} }))
				expect(bare.get("Close", "TextButton") ~= nil):toBe(true)
				bare.stop()
			end,
		})

		it("the icon close control meets the theme's minimum target at ten-foot distance", {
			id = "native_dialog::native Dialog: the caller's fact decides::the icon close control meets the theme's minimum target at ten-foot distance",
			run = function()
				local open, log, change = caller()
				local themes = require("../src/ui/themes")(Compose)
				local far = themes.forDistance(themes.neutralPackage(), "ten-foot")
				local minimum = far.metrics.targetSizes.minimum
				expect(minimum > 44):toBe(true)
				local options: Types.Config = { theme = far }
				local w = mount(standard(open, log, change, { closeButton = true }), options)
				local close = w.get("Close", "TextButton")
				expect(close.Size.X.Offset):toBe(minimum)
				expect(close.Size.Y.Offset):toBe(minimum)
				w.stop()
			end,
		})

		it("the close button proposes: refused keeps the same surface and focus, accepted reports close", {
			id = "native_dialog::native Dialog: the caller's fact decides::the close button proposes: refused keeps the same surface and focus, accepted reports close",
			run = function()
				local open, log, change = caller(false)
				local w = mount(
					standard(open, log, change, { closeButton = true }),
					nil,
					{ lastInputType = UserInputType.Keyboard }
				)
				local panel = w.get("Panel", "Frame")
				local close = w.get("Close", "TextButton")
				w.gui.SelectedObject = close
				Nodes.fire(close.Activated)
				expect((w.get("Panel", "Frame"))):toBe(panel)
				expect(w.gui.SelectedObject):toBe(close)
				expect(log.changes[#log.changes]):toBe(false)
				expect(#log.dismissed):toBe(0)
				w.stop()
				local open2, log2, change2 = caller()
				local w2 = assert(
					mount(
						standard(open2, log2, change2, { closeButton = true }),
						nil,
						{ lastInputType = UserInputType.Keyboard }
					)
				)
				expect(w2.gui.SelectedObject):toBe(actionButton(w2, "Leave"))
				Nodes.fire(Nodes.as(w2.find("Close"), "TextButton").Activated)
				expect((w2.find("Panel"))):toBe(nil)
				expect((table.concat(log2.dismissed, ","))):toBe("close")
				expect(w2.gui.SelectedObject):toBe(w2.find("Opener"))
				w2.stop()
			end,
		})

		it("Cancel runs an eligible cancel action first; without one it proposes cancel", {
			id = "native_dialog::native Dialog: the caller's fact decides::Cancel runs an eligible cancel action first; without one it proposes cancel",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change))
				Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
				expect((table.concat(log.pressed, ","))):toBe("Stay")
				expect((w.find("Panel"))):toBe(nil)
				expect((table.concat(log.dismissed, ","))):toBe("action")
				w.stop()
				local open2, log2, change2 = caller()
				local w2 = mount(standard(open2, log2, change2, {
					actions = {
						{
							id = "Stay",
							label = "Stay",
							role = "cancel" :: "cancel",
							enabled = false,
							onActivate = function() end,
						} :: DialogAction,
						{ id = "Leave", label = "Leave", onActivate = function() end } :: DialogAction,
					},
				}))
				Nodes.fire(w2.get("ModalBack", "InputAction").Pressed)
				expect((w2.find("Panel"))):toBe(nil)
				expect((table.concat(log2.dismissed, ","))):toBe("cancel")
				w2.stop()
			end,
		})

		it("an action that accepts false during its callback closes with reason action", {
			id = "native_dialog::native Dialog: the caller's fact decides::an action that accepts false during its callback closes with reason action",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change, {
					actions = {
						{
							id = "Leave",
							label = "Leave",
							role = "default" :: "default",
							onActivate = function()
								open:set(false)
							end,
						} :: DialogAction,
					},
				}))
				Nodes.fire(Nodes.as(actionButton(w, "Leave"), "TextButton").Activated)
				expect((w.find("Panel"))):toBe(nil)
				expect((table.concat(log.dismissed, ","))):toBe("action")
				w.stop()
			end,
		})

		it("an action press proposes the close after its callback; keepOpen opts out", {
			id = "native_dialog::native Dialog: the caller's fact decides::an action press proposes the close after its callback; keepOpen opts out",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change, {
					actions = {
						{
							id = "Apply",
							label = "Apply",
							keepOpen = true,
							onActivate = function()
								table.insert(log.pressed, "Apply")
							end,
						} :: DialogAction,
						{
							id = "Leave",
							label = "Leave",
							onActivate = function()
								table.insert(log.pressed, "Leave")
							end,
						} :: DialogAction,
					},
				}))
				Nodes.fire(Nodes.as(actionButton(w, "Apply"), "TextButton").Activated)
				expect(#log.changes):toBe(0)
				expect(w.find("Panel") ~= nil):toBe(true)
				Nodes.fire(Nodes.as(actionButton(w, "Leave"), "TextButton").Activated)
				expect((table.concat(log.pressed, ","))):toBe("Apply,Leave")
				expect(#log.changes == 1 and log.changes[1] == false):toBe(true)
				expect((table.concat(log.dismissed, ","))):toBe("action")
				w.stop()
				local refused, refusedLog, refuse = caller(false)
				local kept = mount(standard(refused, refusedLog, refuse))
				Nodes.fire(Nodes.as(actionButton(kept, "Leave"), "TextButton").Activated)
				expect(#refusedLog.changes == 1 and refusedLog.changes[1] == false):toBe(true)
				expect(kept.find("Panel") ~= nil):toBe(true)
				expect((table.concat(refusedLog.dismissed, ","))):toBe("")
				kept.stop()
				expect(function()
					parts.checkActions(
						{} :: never,
						"UI.Sheet",
						{ { id = "A", label = "A", keepOpen = true, onActivate = print } },
						2
					)
				end):toThrow()
			end,
		})

		it("a throwing action proposes nothing and leaves the bookkeeping sound", {
			id = "native_dialog::native Dialog: the caller's fact decides::a throwing action proposes nothing and leaves the bookkeeping sound",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change, {
					actions = {
						{
							id = "Boom",
							label = "Boom",
							onActivate = function()
								error("caller bug")
							end,
						} :: DialogAction,
					},
				}))
				local ok, failure = pcall(function()
					Nodes.fire(Nodes.as(actionButton(w, "Boom"), "TextButton").Activated)
				end)
				expect(ok):toBe(false)
				expect(string.find(tostring(failure), "caller bug", 1, true) ~= nil):toBe(true)
				expect(w.find("Panel") ~= nil):toBe(true)
				open:set(false)
				expect((table.concat(log.dismissed, ","))):toBe("cancel")
				w.stop()
			end,
		})

		it("a throwing proposal is raised and changes nothing", {
			id = "native_dialog::native Dialog: the caller's fact decides::a throwing proposal is raised and changes nothing",
			run = function()
				local open, log = caller()
				local w = mount(standard(open, log, function()
					error("proposal bug")
				end, { closeButton = true }))
				local ok, failure = pcall(function()
					Nodes.fire(w.get("Close", "TextButton").Activated)
				end)
				expect(ok):toBe(false)
				expect(string.find(tostring(failure), "proposal bug", 1, true) ~= nil):toBe(true)
				expect(w.get("Panel", "Frame") ~= nil):toBe(true)
				open:set(false)
				expect((table.concat(log.dismissed, ","))):toBe("cancel")
				w.stop()
			end,
		})

		it("the backdrop proposes outside; with no callback and no close it only swallows", {
			id = "native_dialog::native Dialog: the caller's fact decides::the backdrop proposes outside; with no callback and no close it only swallows",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change))
				Nodes.fire(w.get("DismissTarget", "TextButton").Activated)
				expect((table.concat(log.dismissed, ","))):toBe("outside")
				w.stop()
				local fact = Compose.cell(true)
				local w2 = mount(function(_, Host: RobloxHost)
					return {
						isPresented = fact,
						closeButton = false,
						title = "Read this",
						content = function(): Instance
							return Host.TextLabel "Line" { Text = "Body" }
						end,
					}
				end)
				expect((w2.find("Close"))):toBe(nil)
				Nodes.fire(w2.get("DismissTarget", "TextButton").Activated)
				Nodes.fire(w2.get("ModalBack", "InputAction").Pressed)
				expect(w2.get("Panel", "Frame") ~= nil):toBe(true)
				fact:set(false)
				expect((w2.find("Panel"))):toBe(nil)
				w2.stop()
			end,
		})

		it("Return fires the default action; a disabled or busy one cannot fire by any route", {
			id = "native_dialog::native Dialog: the caller's fact decides::Return fires the default action; a disabled or busy one cannot fire by any route",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change))
				Nodes.fire(w.action("Shortcut").Pressed)
				expect((table.concat(log.pressed, ","))):toBe("Leave")
				w.stop()
				local open2, log2, change2 = caller()
				local w2 = assert(mount(standard(open2, log2, change2, {
					closeButton = false,
					actions = {
						{
							id = "Go",
							label = "Go",
							role = "default" :: "default",
							busy = true,
							onActivate = function()
								table.insert(log2.pressed, "Go")
							end,
						} :: DialogAction,
						{
							id = "Stop",
							label = "Stop",
							role = "cancel" :: "cancel",
							busy = true,
							onActivate = function()
								table.insert(log2.pressed, "Stop")
							end,
						} :: DialogAction,
					},
				})))
				expect((w2.findAction("Shortcut"))):toBe(nil)
				Nodes.fire(Nodes.as(actionButton(w2, "Go"), "TextButton").Activated)
				expect(#log2.pressed):toBe(0)
				Nodes.fire(Nodes.as(w2.find("ModalBack"), "InputAction").Pressed)
				expect(#log2.pressed):toBe(0)
				expect((table.concat(log2.dismissed, ","))):toBe("cancel")
				w2.stop()
			end,
		})

		it("the default action has the emphasis appearance; cancel and destructive keep their paint", {
			id = "native_dialog::native Dialog: the caller's fact decides::the default action has the emphasis appearance; cancel and destructive keep their paint",
			run = function()
				local function act(id: string, role: ("default" | "cancel" | "destructive")?): DialogAction
					return { id = id, label = id, role = role, onActivate = function() end }
				end
				local open, log, change = caller()
				local list = { act("Stay", "cancel"), act("Sell", "destructive"), act("Later"), act("Buy", "default") }
				local w = mount(standard(open, log, change, { actions = list }))
				local buy, stay =
					Nodes.as(actionButton(w, "Buy"), "TextButton"), Nodes.as(actionButton(w, "Stay"), "TextButton")
				local sell, later =
					Nodes.as(actionButton(w, "Sell"), "TextButton"), Nodes.as(actionButton(w, "Later"), "TextButton")
				expect((buy:GetAttribute("appearance"))):toBe("emphasis")
				expect((buy:HasTag("facet-accent"))):toBe(true)
				expect((buy:HasTag("facet-role-default"))):toBe(true)
				expect((stay:GetAttribute("appearance"))):toBe("standard")
				expect((stay:HasTag("facet-accent"))):toBe(false)
				expect((stay:HasTag("facet-role-cancel"))):toBe(true)
				expect((sell:GetAttribute("appearance"))):toBe("standard")
				expect((sell:HasTag("facet-accent"))):toBe(false)
				expect((sell:HasTag("facet-role-destructive"))):toBe(true)
				expect((later:GetAttribute("appearance"))):toBe("standard")
				expect((later:HasTag("facet-accent"))):toBe(false)
				Nodes.fire(w.action("Shortcut").Pressed)
				expect((open:peek())):toBe(false)
				w.stop()
				local plainOpen, plainLog, plainChange = caller()
				local unranked = { act("Retry"), act("Leave") }
				local plain = mount(standard(plainOpen, plainLog, plainChange, { actions = unranked }))
				expect((Nodes.as(actionButton(plain, "Retry"), "TextButton"):GetAttribute("appearance"))):toBe(
					"standard"
				)
				expect((Nodes.as(actionButton(plain, "Leave"), "TextButton"):GetAttribute("appearance"))):toBe(
					"standard"
				)
				plain.stop()
			end,
		})
	end)

	describe("native Dialog: composition, layout and the height budget", function()
		it("the spec is closed and malformed compositions are refused by name", {
			id = "native_dialog::native Dialog: composition, layout and the height budget::the spec is closed and malformed compositions are refused by name",
			run = function()
				local function refuses(spec: Nodes.Fields, fragment: string)
					local ok, failure = pcall(function()
						local build: Builder = function(): OverlayProps.DialogSpec
							return (spec :: unknown) :: OverlayProps.DialogSpec
						end
						local w = mount(build)
						w.stop()
					end)
					expect(ok):toBe(false)
					expect(`{fragment}: {string.find(tostring(failure), fragment, 1, true) ~= nil}`):toBe(
						`{fragment}: true`
					)
				end
				local fact = Compose.cell(true)
				refuses({ title = "T", closeButton = false }, "isPresented")
				local readonlyFact = Compose.formula(function()
					return true
				end)
				refuses({ isPresented = readonlyFact, title = "T" }, "onPresentedChange")
				refuses({ isPresented = fact, closeButton = false }, "nothing to show")
				refuses({ isPresented = fact, closeButton = false, title = "T", widht = "wide" }, "widht")
				refuses({ isPresented = fact, closeButton = false, title = "T", width = "huge" :: "huge" }, "width")
				refuses({ isPresented = fact, closeButton = false, title = "T", actionLayout = "grid" }, "actionLayout")
				refuses(
					{ isPresented = fact, closeButton = false, title = "T", presentation = "cover" },
					"presentation"
				)
				for _, height in { -1, math.huge, 0 / 0, "hug" } do
					refuses({ isPresented = fact, closeButton = false, title = "T", bodyHeight = height }, "bodyHeight")
				end
				refuses({ isPresented = fact, closeButton = false, title = "T", hero = { image = "x" } }, "aspectRatio")
				refuses({
					isPresented = fact,
					closeButton = false,
					actions = {
						{ id = "A", label = "A", role = "default" :: "default", onActivate = function() end } :: DialogAction,
						{ id = "B", label = "B", role = "default" :: "default", onActivate = function() end } :: DialogAction,
					},
				}, "role default")
				refuses({
					isPresented = fact,
					closeButton = false,
					actions = {
						{ id = "A", label = "A", onActivate = function() end } :: DialogAction,
						{ id = "A", label = "B", onActivate = function() end } :: DialogAction,
					},
				}, "unique")
				refuses({ isPresented = fact, closeButton = false, content = "text" }, "content")
			end,
		})

		local function sized(w: overlay.World, bodyHeight: number)
			w.size(w.get("Header", "Frame"), 400, 44)
			if w.find("ActionLabel") then
				w.size(w.get("ActionLabel", "TextLabel"), 400, 20)
			end
			w.size(w.get("Actions", "Frame"), 400, 44)
			w.size(Nodes.as(Nodes.find(w.get("Body", "ScrollingFrame"), "Content"), "Frame"), 400, bodyHeight)
		end

		it("a tiny room unpins every region into one scroller: the last action is reachable", {
			id = "native_dialog::native Dialog: composition, layout and the height budget::a tiny room unpins every region into one scroller: the last action is reachable",
			run = function()
				local open, log, change = caller()
				local w = mount(
					standard(open, log, change, { actionLabel = "Leaving forfeits this heat." }),
					nil,
					{ size = Vector2.new(320, 160) }
				)
				sized(w, 400)
				local body, room =
					Nodes.as(w.find("Body"), "ScrollingFrame"), Nodes.as(w.find("Room"), "ScrollingFrame")
				expect(room.ScrollingEnabled):toBe(true)
				expect(room.Size.Y.Offset):toBe(160)
				expect(body.ScrollingEnabled):toBe(false)
				expect(body.Size.Y.Offset):toBe(400)
				expect((Nodes.as(actionButton(w, "Leave"), "TextButton"):IsDescendantOf(room))):toBe(true)
				expect(room.Selectable):toBe(false)
				local stay, leave =
					Nodes.as(actionButton(w, "Stay"), "TextButton"), Nodes.as(actionButton(w, "Leave"), "TextButton")
				w.at(room, 16, 32)
				w.size(room, 288, 96)
				w.engine.environment.poke(room, "AbsoluteWindowSize", Vector2.new(288, 96))
				w.engine.environment.poke(room, "AbsoluteCanvasSize", Vector2.new(288, 600))
				w.at(stay, 16, 60)
				w.size(stay, 120, 44)
				w.at(leave, 16, 520)
				w.size(leave, 120, 44)
				local scrolling = w.scrolls(room, { stay, leave })
				w.gui.SelectedObject = stay
				w.advance(1 / 60)
				Nodes.fire(w.input.InputBegan, { KeyCode = w.Enum.KeyCode.DPadDown })
				w.advance(1 / 10, 6)
				expect(w.gui.SelectedObject):toBe(leave)
				expect(room.CanvasPosition.Y):toBe(520 + 44 - (32 + 96 - 16))
				scrolling:Disconnect()
				w.gui.SelectedObject = leave
				w.at(leave, 16, 84)
				w.at(stay, 16, -376)
				w.advance(1 / 60)
				Nodes.fire(w.input.InputBegan, { KeyCode = w.Enum.KeyCode.DPadUp })
				w.advance(1 / 10, 6)
				expect(w.gui.SelectedObject):toBe(stay)
				w.advance(1 / 60)
				w.gui.SelectedObject = leave
				Nodes.fire(w.input.InputBegan, { KeyCode = w.Enum.KeyCode.DPadUp })
				w.advance(1 / 10, 6)
				expect(w.gui.SelectedObject):toBe(leave)
				w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(320, 900))
				expect(room.ScrollingEnabled):toBe(false)
				w.gui.SelectedObject = stay
				w.advance(1 / 60)
				Nodes.fire(w.input.InputBegan, { KeyCode = w.Enum.KeyCode.DPadDown })
				w.advance(1 / 10, 6)
				expect(w.gui.SelectedObject):toBe(stay)
				expect(room.ScrollingEnabled):toBe(false)
				expect(body.ScrollingEnabled):toBe(true)
				w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(320, 90))
				expect(room.Size.Y.Offset):toBe(90)
				w.stop()
			end,
		})

		it("a phone dialog hugs its content and rows two actions that fit", {
			id = "native_dialog::native Dialog: composition, layout and the height budget::a phone dialog hugs its content and rows two actions that fit",
			run = function()
				local open, log, change = caller()
				local w = assert(mount(standard(open, log, change), nil, { size = Vector2.new(390, 844) }))
				sized(w, 60)
				expect(Nodes.as(w.find("Body"), "ScrollingFrame").Size.Y.Offset):toBe(60)
				expect(Nodes.as(w.find("Panel"), "Frame").Size.X.Offset):toBe(390 - 32)
				expect(Nodes.as(w.find("Panel"), "Frame").AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				w.engine.environment.poke(
					Nodes.as(actionButton(w, "Stay"), "TextButton"),
					"TextBounds",
					Vector2.new(40, 20)
				)
				w.engine.environment.poke(
					Nodes.as(actionButton(w, "Leave"), "TextButton"),
					"TextBounds",
					Vector2.new(48, 20)
				)
				local list = assert(Nodes.as(w.find("Actions"), "Frame"):FindFirstChildWhichIsA("UIListLayout"))
				expect(list.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				expect(
					Nodes.as(actionButton(w, "Stay"), "TextButton").LayoutOrder
						< Nodes.as(actionButton(w, "Leave"), "TextButton").LayoutOrder
				):toBe(true)
				w.stop()
			end,
		})

		it("a dialog that cannot keep clear margins covers the safe area so page chrome cannot read as its own", {
			id = "native_dialog::native Dialog: composition, layout and the height budget::a dialog that cannot keep clear margins covers the safe area so page chrome cannot read as its own",
			run = function()
				local open, log, change = caller()
				local w = assert(mount(standard(open, log, change), nil, { size = Vector2.new(749, 323) }))
				sized(w, 40)
				local panel, room = Nodes.as(w.find("Panel"), "Frame"), Nodes.as(w.find("Room"), "ScrollingFrame")
				local padding =
					assert(Nodes.as(room:FindFirstChild("Regions"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
				local card = panel.Size.X.Offset
				expect(card < 749):toBe(true)
				expect(panel.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				expect(padding.PaddingLeft.Offset):toBe(16)
				sized(w, 180)
				expect(panel.AutomaticSize):toBe(w.Enum.AutomaticSize.None)
				expect(panel.Size.X.Offset):toBe(749)
				expect(panel.Size.Y.Offset):toBe(323)
				expect(room.Size.Y.Offset):toBe(323)
				expect(padding.PaddingLeft.Offset):toBe(16 + math.floor((749 - card) / 2))
				expect(padding.PaddingRight.Offset):toBe(16 + (749 - card) - math.floor((749 - card) / 2))
				expect(Nodes.as(w.find("Body"), "ScrollingFrame").Size.Y.Offset > 180):toBe(true)
				sized(w, 40)
				expect(panel.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				expect(panel.Size.X.Offset):toBe(card)
				w.stop()
			end,
		})

		it("a covering dialog sizes its room from the theme's real panel insets", {
			id = "native_dialog::native Dialog: composition, layout and the height budget::a covering dialog sizes its room from the theme's real panel insets",
			run = function()
				local open, log, change = caller()
				local insets = { left = 24, right = 24, top = 24, bottom = 24 }
				local themes = require("../src/ui/themes")(Compose)
				local package = themes.neutralPackage()
				package.chrome = { panel = { kind = "native", contentInsets = insets } }
				local defined = themes.define(package)
				local options: Types.Config = { theme = assert(defined) }
				local w = mount(standard(open, log, change), options, { size = Vector2.new(749, 323) })
				sized(w, 180)
				local panel, room = Nodes.as(w.find("Panel"), "Frame"), Nodes.as(w.find("Room"), "ScrollingFrame")
				local padding =
					assert(Nodes.as(room:FindFirstChild("Regions"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
				expect(panel.Size.Y.Offset):toBe(323)
				expect(padding.PaddingTop.Offset):toBe(24)
				expect(padding.PaddingBottom.Offset):toBe(24)
				expect(room.Size.Y.Offset):toBe(323)
				expect(padding.PaddingLeft.Offset > 24):toBe(true)
				w.stop()
			end,
		})

		it("stacks two actions when the longer label does not fit its equal share of the row", {
			id = "native_dialog::native Dialog: composition, layout and the height budget::stacks two actions when the longer label does not fit its equal share of the row",
			run = function()
				local open, log, change = caller()
				local w = assert(mount(standard(open, log, change), nil, { size = Vector2.new(390, 844) }))
				sized(w, 60)
				local list = assert(Nodes.as(w.find("Actions"), "Frame"):FindFirstChildWhichIsA("UIListLayout"))
				w.engine.environment.poke(
					Nodes.as(actionButton(w, "Stay"), "TextButton"),
					"TextBounds",
					Vector2.new(40, 20)
				)
				w.engine.environment.poke(
					Nodes.as(actionButton(w, "Leave"), "TextButton"),
					"TextBounds",
					Vector2.new(200, 20)
				)
				expect(list.FillDirection):toBe(w.Enum.FillDirection.Vertical)
				w.engine.environment.poke(
					Nodes.as(actionButton(w, "Leave"), "TextButton"),
					"TextBounds",
					Vector2.new(48, 20)
				)
				expect(list.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				w.stop()
			end,
		})

		it("automatic actions stack for three; an explicit row that cannot fit falls to the safe stack", {
			id = "native_dialog::native Dialog: composition, layout and the height budget::automatic actions stack for three; an explicit row that cannot fit falls to the safe stack",
			run = function()
				local function three()
					local list = {}
					for _, id in { "A", "B", "C" } do
						table.insert(list, { id = id, label = id, onActivate = function() end })
					end
					return list
				end
				local open, log, change = caller()
				local w = mount(standard(open, log, change, { actions = three() }))
				local list = assert(w.get("Actions", "Frame"):FindFirstChildWhichIsA("UIListLayout"))
				expect(list.FillDirection):toBe(w.Enum.FillDirection.Vertical)
				expect(Nodes.as(actionButton(w, "A"), "TextButton").Size.X.Scale):toBe(1)
				w.stop()
				local open2, log2, change2 = caller()
				local w2 = assert(
					mount(
						standard(open2, log2, change2, { actionLayout = "row" }),
						nil,
						{ size = Vector2.new(390, 844) }
					)
				)
				local list2 = assert(Nodes.as(w2.find("Actions"), "Frame"):FindFirstChildWhichIsA("UIListLayout"))
				expect(list2.FillDirection):toBe(w2.Enum.FillDirection.Horizontal)
				expect(Nodes.as(actionButton(w2, "Stay"), "TextButton").TextTruncate):toBe(w2.Enum.TextTruncate.None)
				w2.engine.environment.poke(
					Nodes.as(actionButton(w2, "Stay"), "TextButton"),
					"TextBounds",
					Vector2.new(200, 20)
				)
				w2.engine.environment.poke(
					Nodes.as(actionButton(w2, "Leave"), "TextButton"),
					"TextBounds",
					Vector2.new(200, 20)
				)
				expect(list2.FillDirection):toBe(w2.Enum.FillDirection.Vertical)
				expect(Nodes.as(actionButton(w2, "Stay"), "TextButton").TextTruncate):toBe(w2.Enum.TextTruncate.AtEnd)
				w2.stop()
				local open3, log3, change3 = caller()
				local open4, log4, change4 = caller()
				local w4 = assert(
					mount(
						standard(open4, log4, change4, { actions = three(), actionLayout = "row", width = "wide" }),
						nil,
						{ size = Vector2.new(844, 390) }
					)
				)
				expect(
					assert(Nodes.as(w4.find("Actions"), "Frame"):FindFirstChildWhichIsA("UIListLayout")).FillDirection
				):toBe(w4.Enum.FillDirection.Horizontal)
				w4.stop()
				local w3 = assert(mount(standard(open3, log3, change3, { actionLayout = "stacked" })))
				expect(
					assert(Nodes.as(w3.find("Actions"), "Frame"):FindFirstChildWhichIsA("UIListLayout")).FillDirection
				):toBe(w3.Enum.FillDirection.Vertical)
				expect(
					Nodes.as(actionButton(w3, "Stay"), "TextButton").LayoutOrder
						> Nodes.as(actionButton(w3, "Leave"), "TextButton").LayoutOrder
				):toBe(true)
				w3.stop()
			end,
		})
	end)

	describe("native Dialog: reactive width and action layout", function()
		it("follows a readable width and a readable actionLayout while presented", {
			id = "native_dialog::native Dialog: reactive width and action layout::follows a readable width and a readable actionLayout while presented",
			run = function()
				local width = Compose.cell("narrow")
				local layout = Compose.cell("row")
				local open, log, change = caller()
				local w = mount(standard(open, log, change, { width = width, actionLayout = layout }))
				local panel = w.get("Panel", "Frame")
				local narrow = panel.Size.X.Offset
				width:set("wide")
				expect(panel.Size.X.Offset > narrow):toBe(true)
				local list = assert(w.get("Actions", "Frame"):FindFirstChildWhichIsA("UIListLayout"))
				expect(list.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				layout:set("stacked")
				expect(list.FillDirection):toBe(w.Enum.FillDirection.Vertical)
				w.stop()
			end,
		})
	end)

	describe("native Dialog: a plain overflowing body is one pad stop that scrolls", function()
		it("the ring reaches the body, Down scrolls it to the end, and then moves on to the actions", {
			id = "native_dialog::native Dialog: a plain overflowing body is one pad stop that scrolls::the ring reaches the body, Down scrolls it to the end, and then moves on to the actions",
			run = function()
				local open, log, change = caller()
				local w = mount(standard(open, log, change))
				expect(w.screen:FindFirstChild("FacetDialogBodyDown")):toBe(nil)
				expect(w.screen:FindFirstChild("FacetDialogBodyUp")):toBe(nil)
				w.size(w.get("Header", "Frame"), 400, 44)
				w.size(w.get("Actions", "Frame"), 400, 44)
				local body = w.get("Body", "ScrollingFrame")
				w.size(Nodes.as(Nodes.find(body, "Content"), "Frame"), 400, 1500)
				w.engine.environment.poke(body, "AbsoluteWindowSize", Vector2.new(400, 400))
				w.engine.environment.poke(body, "AbsoluteCanvasSize", Vector2.new(400, 1500))
				expect(body.Selectable):toBe(true)
				w.gui.SelectedObject = body
				local down = w.action("DialogBodyDown")
				expect(down ~= nil):toBe(true)
				expect((w.findAction("DialogBodyUp"))):toBe(nil)
				Nodes.fire(down.Pressed)
				expect(body.CanvasPosition.Y):toBe(320)
				for _ = 1, 5 do
					local again = w.findAction("DialogBodyDown")
					if again then
						Nodes.fire(again.Pressed)
					end
				end
				expect(body.CanvasPosition.Y):toBe(1100)
				expect((w.findAction("DialogBodyDown"))):toBe(nil)
				expect(w.findAction("DialogBodyUp") ~= nil):toBe(true)
				w.size(Nodes.as(Nodes.find(body, "Content"), "Frame"), 400, 40)
				expect(w.screen:FindFirstChild("FacetDialogBodyDown")):toBe(nil)
				expect(w.screen:FindFirstChild("FacetDialogBodyUp")):toBe(nil)
				w.stop()
			end,
		})

		it("Tab and Shift+Tab stop on the overflowing body", {
			id = "native_dialog::native Dialog: a plain overflowing body is one pad stop that scrolls::Tab and Shift+Tab stop on the overflowing body",
			run = function()
				local open, log, change = caller()
				local w = assert(mount(standard(open, log, change), nil, { inputs = true }))
				w.size(w.get("Header", "Frame"), 400, 44)
				w.size(w.get("Actions", "Frame"), 400, 44)
				local body = w.get("Body", "ScrollingFrame")
				w.size(Nodes.as(Nodes.find(body, "Content"), "Frame"), 400, 1500)
				w.engine.environment.poke(body, "AbsoluteWindowSize", Vector2.new(400, 400))
				w.engine.environment.poke(body, "AbsoluteCanvasSize", Vector2.new(400, 1500))
				w.engine.environment.poke(w.input, "KeyboardEnabled", true)
				local traverse
				for _, node in assert(w.screen.Parent):GetDescendants() do
					if node:IsA("InputAction") and node.Name == "Traverse" then
						traverse = node
					end
				end
				expect(traverse ~= nil):toBe(true)
				local visited = {}
				for _ = 1, 8 do
					Nodes.fire(Nodes.as(traverse, "InputAction").Pressed)
					Nodes.fire(Nodes.as(traverse, "InputAction").Released)
					visited[w.gui.SelectedObject] = true
				end
				expect(visited[body]):toBe(true)
				w.stop()
			end,
		})

		it("a body that fits offers no stop, and contentSelectable = false never does", {
			id = "native_dialog::native Dialog: a plain overflowing body is one pad stop that scrolls::a body that fits offers no stop, and contentSelectable = false never does",
			run = function()
				local open, log, change = caller()
				local w = assert(mount(standard(open, log, change)))
				w.size(Nodes.as(Nodes.find(w.get("Body", "ScrollingFrame"), "Content"), "Frame"), 400, 40)
				expect(Nodes.as(w.find("Body"), "ScrollingFrame").Selectable):toBe(false)
				w.stop()
				local open2, log2, change2 = caller()
				local w2 = assert(mount(standard(open2, log2, change2, { contentSelectable = false })))
				w2.size(Nodes.as(Nodes.find(w2.find("Body"), "Content"), "Frame"), 400, 3000)
				expect(Nodes.as(w2.find("Body"), "ScrollingFrame").Selectable):toBe(false)
				w2.gui.SelectedObject = Nodes.as(w2.find("Body"), "ScrollingFrame")
				expect((w2.findAction("DialogBodyDown"))):toBe(nil)
				w2.stop()
			end,
		})
	end)

	describe("native Dialog: lifetime", function()
		it("reuses its body while closed and releases it with its owner", {
			id = "native_dialog::native Dialog: lifetime::reuses its body while closed and releases it with its owner",
			run = function()
				local open = Compose.cell(false)
				local message = Compose.cell("First")
				local built, released = 0, 0
				local w = mount(function(_, Host: RobloxHost)
					return {
						isPresented = open,
						onPresentedChange = function(value: boolean)
							open:set(value)
						end,
						content = function(): Instance
							built += 1
							Compose.cleanup(function()
								released += 1
							end)
							return Host.TextLabel "RetainedBody" { Text = message }
						end,
					}
				end)
				expect(built):toBe(0)
				open:set(true)
				local panel, body = w.get("Panel", "Frame"), w.get("RetainedBody", "TextLabel")
				open:set(false)
				expect(w.find("Panel")):toBe(nil)
				expect(panel.Parent):toBe(nil)
				expect(w.findAction("ModalBack")):toBe(nil)
				expect(released):toBe(0)
				message:set("Changed while closed")
				open:set(true)
				expect(w.find("Panel") ~= panel):toBe(true)
				expect(w.find("RetainedBody")):toBe(body)
				expect(body.Text):toBe("Changed while closed")
				expect(built):toBe(1)
				w.stop()
				expect(released):toBe(1)
				expect(w.engine.environment.isAlive(panel)):toBe(false)
				expect(w.engine.environment.isAlive(body)):toBe(false)
			end,
		})
		it("owner disposal releases physically and reports cancel once; reopen cycles return to baseline", {
			id = "native_dialog::native Dialog: lifetime::owner disposal releases physically and reports cancel once; reopen cycles return to baseline",
			run = function()
				local open, log, change = caller()
				local shown = Compose.cell(true)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						Compose.show(shown, function()
							return UI.Dialog(standard(open, log, change, { closeButton = true })(UI, Host), "Confirm")
						end),
					}
				end)
				expect(w.get("Panel", "Frame") ~= nil):toBe(true)
				shown:set(false)
				expect((w.find("Panel"))):toBe(nil)
				expect((table.concat(log.dismissed, ","))):toBe("cancel")
				expect(#log.changes):toBe(0)
				shown:set(true)
				open:set(false)
				local baseline = w.engine.census()
				for _ = 1, 3 do
					open:set(true)
					Nodes.fire(w.get("Close", "TextButton").Activated)
				end
				local after = w.engine.census()
				expect(after.live):toBe(baseline.live)
				expect(after.connections):toBe(baseline.connections)
				expect((table.concat(log.dismissed, ","))):toBe("cancel,cancel,close,close,close")
				w.stop()
			end,
		})
	end)
end
