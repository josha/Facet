--!strict
local Bdd = require("@verify/src/bdd")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")
local Compose = require("../src/vendor/compose/src/core")
local controls = require("../src/ui")
local Nav = require("../src/ui/navigation_types")
local NavProps = require("../src/ui/navigation_props")
local OverlayProps = require("../src/ui/overlay_props")
local parts = require("../src/ui/overlay_parts")
local Types = require("../src/ui/types")
local fadeKit = require("./lib/fade")
local engineTypes = require("./lib/native_engine").types
local Nodes = require("./lib/nodes")
local overlay = require("./lib/overlay_world")
local World = require("./lib/world")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type Builder = (Facet.Controls, Facet.Host) -> OverlayProps.DialogSpec
	type Log = { changes: { boolean }, dismissed: { string }, pressed: { string } }
	local V2, UIT = engineTypes.Vector2, engineTypes.Enum.UserInputType
	local noop = function() end

	local function act(
		id: string,
		role: ("default" | "cancel" | "destructive")?,
		onActivate: (() -> ())?,
		extra: { enabled: boolean?, busy: boolean?, keepOpen: boolean? }?
	): Facet.DialogAction
		return {
			id = id,
			label = id,
			role = role,
			enabled = if extra then extra.enabled else nil,
			busy = if extra then extra.busy else nil,
			keepOpen = if extra then extra.keepOpen else nil,
			onActivate = onActivate or noop,
		}
	end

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
		return function(_UI: Facet.Controls, Host: Facet.Host)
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
					act("Stay", "cancel", function()
						table.insert(log.pressed, "Stay")
					end),
					act("Leave", "default", function()
						table.insert(log.pressed, "Leave")
					end),
				},
			}
			Nodes.merge(spec, extra)
			return spec
		end
	end

	local function mount(specOf: Builder, options: Types.Config?, setup: overlay.Setup?)
		return overlay.new(function(UI: Facet.Controls, Host: Facet.Host, _, gui)
			local opener = UI.Button "Opener" { label = "Open" }
			gui.SelectedObject = opener
			return Host.Frame { opener, UI.Dialog(specOf(UI, Host), "Confirm") }
		end, options, setup)
	end

	local function openDialog(
		own: (() -> ()) -> (),
		extra: Nodes.Fields?,
		options: Types.Config?,
		setup: overlay.Setup?,
		accept: boolean?
	): (overlay.World, Compose.Value<boolean>, Log, (boolean) -> ())
		local open, log, change = caller(accept)
		local w = mount(standard(open, log, change, extra), options, setup)
		own(w.stop)
		return w, open, log, change
	end

	local function btn(w: overlay.World, id: string): TextButton
		return Nodes.as(Nodes.find(w.get("Actions", "Frame"), id), "TextButton")
	end

	local function listOf(w: overlay.World): UIListLayout
		return assert(w.get("Actions", "Frame"):FindFirstChildWhichIsA("UIListLayout"))
	end

	local function poke(w: overlay.World, node: Instance, prop: string, value: unknown)
		w.engine.environment.poke(node, prop, value)
	end

	local function findTraverse(w: overlay.World): InputAction?
		for _, node in assert(w.screen.Parent):GetDescendants() do
			if node:IsA("InputAction") and node.Name == "Traverse" then
				return node
			end
		end
		return nil
	end

	local function suite(title: string, body: (case: (string, Bdd.Body, string?) -> ()) -> ())
		describe(title, function()
			body(Cases.bdd(it, `native_dialog::{title}::`))
		end)
	end

	suite("native Dialog: one Back press closes one modal", function(case)
		case("restores content after the fade shell ends before materialization", function(own)
			local w = openDialog(own, nil, nil, { runService = true })
			local panel, line = w.get("Panel", "Frame"), w.get("Line", "TextLabel")
			w.size(panel, 560, 200)
			w.advance(1, 60)
			expect(line:IsDescendantOf(panel)):toBe(true)
			expect(w.get("Line", "TextLabel")):toBe(line)
		end)

		case("fully masks the native preparation frame", function(own)
			local w = openDialog(own, nil, nil, { runService = true })
			expect(w.get("Fade", "CanvasGroup").GroupTransparency):toBe(1)
			local panel = w.get("Panel", "Frame")
			w.size(panel, 560, 200)
			w.advance(1, 60)
			expect(w.get("Line", "TextLabel") ~= nil):toBe(true)
			expect(fadeKit.of(panel)):toBe(0)
			expect(panel:FindFirstChild("FadeStroke")):toBe(nil)
			expect(panel:HasTag("facet-fading")):toBe(false)
		end)

		case("keeps the panel slot fixed while its paint appears", function(own)
			local w = openDialog(own)
			local panel = w.get("Panel", "Frame")
			w.size(panel, 560, 200)
			w.advance(1 / 60, 3)
			expect(panel.Size.X.Offset):toBe(560)
			expect(panel.Size.Y.Offset):toBe(200)
		end)

		case("converts viewport and held panel bounds to layout units", function(own)
			local w = openDialog(own)
			w.size(w.screen, 400 * 0.513, 600 * 0.513)
			local panel = w.get("Panel", "Frame")
			w.size(panel, 368 * 0.513, 200 * 0.513)
			for _, probe in w.all("LayoutUnit", "GuiObject") do
				w.size(probe, 100 * 0.513, 0.513)
			end
			w.advance(0.5, 30)
			expect(panel.Size.X.Offset):toBe(368)
			expect(panel.Position.Y.Offset):toBe(0)
		end)

		case("keeps the new destination selected when dismissal removes the opener", function(own)
			local open, log, change = caller()
			open:set(false)
			local w = overlay.new(function(UI: Facet.Controls, Host: Facet.Host, _, gui)
				local opener = UI.Button "Opener" { label = "Open" }
				local destination = UI.Button "Home" { label = "Home" }
				gui.SelectedObject = opener
				Compose.watch(function(use: Compose.Use)
					if not use(open) and opener.Parent then
						opener.Parent = nil
						gui.SelectedObject = destination
					end
				end)
				return Host.Frame { opener, destination, UI.Dialog(standard(open, log, change)(UI, Host), "Confirm") }
			end, { motionLevel = "none" })
			own(w.stop)
			w.gui.SelectedObject = w.get("Opener", "TextButton")
			open:set(true)
			w.advance(0.1)
			w.gui.SelectedObject = btn(w, "Stay")
			expect(assert(w.gui.SelectedObject):IsDescendantOf(w.get("Panel", "Frame"))):toBe(true)
			open:set(false)
			w.advance(0.1)
			expect(w.gui.SelectedObject == w.find("Home")):toBe(true)
		end, "native_dialog::keeps the new destination selected when dismissal removes the opener")

		case("Back returns selection to an opener beside a NavigationStack", function(own)
			local open, log, change = caller()
			open:set(false)
			local opener: GuiObject
			local w = overlay.new(function(UI: Facet.Controls, Host: Facet.Host, _, gui)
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
			own(w.stop)
			w.gui.SelectedObject = opener
			open:set(true)
			w.advance(0.1)
			expect(w.gui.SelectedObject ~= opener):toBe(true)
			Nodes.fire(w.action("ModalBack").Pressed)
			w.advance(0.1)
			expect((open:peek())):toBe(false)
			expect(w.gui.SelectedObject):toBe(opener)
		end)

		case("the modal under a closing one ignores the Back press that closed it", function(own)
			local outerOpen, outerLog, outerChange = caller()
			local innerOpen, innerLog, innerChange = caller()
			local w = overlay.new(function(UI: Facet.Controls, Host: Facet.Host, _, gui)
				local opener = UI.Button "Opener" { label = "Open" }
				gui.SelectedObject = opener
				return Host.Frame {
					opener,
					UI.Dialog(standard(outerOpen, outerLog, outerChange)(UI, Host), "Outer"),
					UI.Dialog(standard(innerOpen, innerLog, innerChange)(UI, Host), "Inner"),
				}
			end, { motionLevel = "none" })
			own(w.stop)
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
		end)
	end)

	suite("native Dialog: Tab and Escape arrive through UserInputService", function(case)
		local heldKeys: { [overlay.World]: { [string]: boolean } } = {}
		local function key(w: overlay.World, name: string, began: boolean, modifier: string?)
			local held = heldKeys[w] or {}
			heldKeys[w] = held
			held[name] = if began then true else nil
			w.engine.environment.fakeOn(w.input, "IsKeyDown", function(_: unknown, code: Enum.KeyCode): boolean
				return held[code.Name] == true
			end)
			local event = {
				KeyCode = assert(w.Enum.KeyCode:FromName(name)),
				UserInputType = w.Enum.UserInputType.Keyboard,
				IsModifierKeyDown = function(_: unknown, mod: Enum.ModifierKey): boolean
					return mod.Name == modifier
				end,
			}
			Nodes.fire(if began then w.input.InputBegan else w.input.InputEnded, event, true)
		end
		local function tap(w: overlay.World, name: string, modifier: string?)
			key(w, name, true, modifier)
			key(w, name, false, modifier)
		end

		case("a Tab the engine keeps from input actions still walks the dialog, one step per press", function(own)
			local w = openDialog(own, nil, nil, { inputs = true, lastInputType = UIT.Keyboard })
			poke(w, w.input, "KeyboardEnabled", true)
			local first = w.gui.SelectedObject
			expect(first ~= nil):toBe(true)
			key(w, "Tab", true)
			local second = w.gui.SelectedObject
			expect(second ~= first):toBe(true)
			local traverse = assert(findTraverse(w))
			Nodes.fire(traverse.Pressed)
			expect(w.gui.SelectedObject):toBe(second)
			key(w, "Tab", false)
			Nodes.fire(traverse.Released)
			Nodes.fire(traverse.Pressed)
			expect(w.gui.SelectedObject ~= second):toBe(true)
			Nodes.fire(traverse.Released)
		end)

		case("one Escape closes only the top of two stacked dialogs", function(own)
			local outerOpen, outerLog, outerChange = caller()
			local innerOpen, innerLog, innerChange = caller()
			local w = overlay.new(function(UI: Facet.Controls, Host: Facet.Host, _, gui)
				local opener = UI.Button "Opener" { label = "Open" }
				gui.SelectedObject = opener
				return Host.Frame {
					opener,
					UI.Dialog(standard(outerOpen, outerLog, outerChange)(UI, Host), "Outer"),
					UI.Dialog(standard(innerOpen, innerLog, innerChange)(UI, Host), "Inner"),
				}
			end, { motionLevel = "none" }, { inputs = true })
			own(w.stop)
			w.advance(0.1)
			tap(w, "Escape")
			expect(`{innerOpen:peek()} {outerOpen:peek()}`):toBe("false true")
		end)

		case("an Escape while the Roblox menu is open closes nothing", function(own)
			local w, open = openDialog(own, nil, { motionLevel = "none" }, { inputs = true })
			w.advance(0.1)
			poke(w, w.gui, "MenuIsOpen", true)
			tap(w, "Escape")
			expect((open:peek())):toBe(true)
			poke(w, w.gui, "MenuIsOpen", false)
			tap(w, "Escape")
			expect((open:peek())):toBe(false)
		end)

		case("with two Facet control sets, one Escape closes only the dialog that holds the selection", function(own)
			local w, firstOpen = openDialog(own, nil, { motionLevel = "none" }, { inputs = true })
			local secondOpen, secondLog, secondChange = caller()
			local target = w.engine.new("Folder")
			local other = controls(Compose, w.runtime, {
				types = w.engine.types,
				inputParent = target,
				services = { GuiService = w.gui, UserInputService = w.input },
				motionLevel = "none",
			})
			local stop = w.runtime.mount(function()
				local host = Facet.host(w.runtime)
				return host.ScreenGui {
					other.Dialog(standard(secondOpen, secondLog, secondChange)(other, host), "Second"),
				}
			end, target)
			own(stop)
			w.advance(0.1)
			w.gui.SelectedObject = Nodes.as(Nodes.find(Nodes.find(target, "Actions"), "Stay"), "TextButton")
			tap(w, "Escape")
			expect(`{firstOpen:peek()} {secondOpen:peek()}`):toBe("true false")
		end)

		case("Tab leaves only a Facet text field, and never with Ctrl, Alt or Meta held", function(own)
			local w = openDialog(own, nil, nil, { inputs = true })
			poke(w, w.input, "KeyboardEnabled", true)
			local start = w.gui.SelectedObject
			local foreign = w.engine.new("TextBox")
			w.engine.environment.fakeOn(w.input, "GetFocusedTextBox", function()
				return foreign
			end)
			tap(w, "Tab")
			expect(w.gui.SelectedObject):toBe(start)
			w.engine.environment.fakeOn(w.input, "GetFocusedTextBox", function()
				return nil
			end)
			for _, modifier in { "Ctrl", "Alt", "Meta" } do
				tap(w, "Tab", modifier)
				expect(w.gui.SelectedObject):toBe(start)
			end
			tap(w, "Tab", "Shift")
			expect(w.gui.SelectedObject ~= start):toBe(true)
			w.gui.SelectedObject = start
			tap(w, "Tab")
			expect(w.gui.SelectedObject ~= start):toBe(true)
		end)

		case("an Escape the engine keeps from input actions closes the dialog once, and not while typing", function(own)
			local w, open, log = openDialog(own, nil, { motionLevel = "none" }, { inputs = true })
			w.advance(0.1)
			w.engine.environment.fakeOn(w.input, "GetFocusedTextBox", function()
				return w.engine.new("TextBox")
			end)
			tap(w, "Escape")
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
		end)

		case("escapeNavigation = false leaves Escape unbound on dialogs while ButtonB still closes them", function(own)
			local w, open, log = openDialog(
				own,
				nil,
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
			tap(w, "Escape")
			expect((open:peek())):toBe(true)
			Nodes.fire(back.Pressed)
			expect((open:peek())):toBe(false)
			expect(#log.changes):toBe(1)
		end)

		case(
			"an Escape returns selection to an opener inside a NavigationStack page, which opens the dialog again",
			function(own)
				local open, log, change = caller()
				open:set(false)
				local opener: GuiObject
				local path = Compose.cell({ { id = "detail" } } :: { Nav.NavigationEntry })
				local w = overlay.new(function(UI: Facet.Controls, Host: Facet.Host)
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
				end, { motionLevel = "none" }, { inputs = true, lastInputType = UIT.Keyboard })
				own(w.stop)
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
			end
		)
	end)

	describe("native Dialog: initial action", function()
		it("starts on the default action unless it is destructive, then on the safe choice", function()
			local cases: { { list: { parts.Candidate }, expected: string } } = {
				{
					list = {
						{ id = "Later", role = "cancel", usable = true },
						{ id = "Claim", role = "default", usable = true },
					},
					expected = "Claim",
				},
				{
					list = {
						{ id = "Keep", role = "cancel", usable = true },
						{ id = "Sell", role = "destructive", usable = true },
					},
					expected = "Keep",
				},
				{
					list = {
						{ id = "Keep", role = "cancel", usable = true },
						{ id = "Sell", role = "destructive", usable = true, default = true },
					},
					expected = "Keep",
				},
				{
					list = {
						{ id = "Later", role = "cancel", usable = true },
						{ id = "Claim", role = "default", usable = false },
					},
					expected = "Later",
				},
				{
					list = { { id = "Info", usable = false }, { id = "Delete", role = "destructive", usable = true } },
					expected = "none",
				},
				{
					list = { { id = "One", usable = true }, { id = "Two", usable = true, default = true } },
					expected = "Two",
				},
			}
			for _, item in cases do
				expect(parts.initialAction(item.list) or "none"):toBe(item.expected)
			end
		end)
	end)

	suite("native Dialog: the caller's fact decides", function(case)
		case("keeps the claimed selection and parent when the entry fade completes", function(own)
			local w = openDialog(own, nil, nil, { lastInputType = UIT.Keyboard })
			local stay = btn(w, "Leave")
			expect(w.find("Fade") ~= nil and stay:IsDescendantOf(w.get("Fade", "CanvasGroup"))):toBe(true)
			expect(w.gui.SelectedObject):toBe(stay)
			stay.AncestryChanged:Connect(function()
				if w.gui.SelectedObject == stay then
					w.gui.SelectedObject = nil
				end
			end)
			w.advance(1, 60)
			expect(w.get("Fade", "CanvasGroup").GroupTransparency):toBe(0)
			expect(w.gui.SelectedObject):toBe(stay)
		end)

		case("a child that arrives while the entry fade runs joins the fading group", function(own)
			local w = openDialog(own)
			local fade = w.get("Fade", "CanvasGroup")
			expect(fade ~= nil):toBe(true)
			local late = w.engine.new("Frame")
			late.Name, late.Parent = "Late", fade.Parent
			w.advance(1 / 60)
			expect(late.Parent):toBe(fade)
			w.advance(1, 60)
			expect(w.get("Fade", "CanvasGroup").GroupTransparency):toBe(0)
			expect(late.Parent):toBe(fade)
		end)

		case("a dialog with actions has no close control unless it asks; one without actions keeps it", function(own)
			local w = openDialog(own, { closeButton = true })
			expect((w.get("Close", "TextButton"):IsDescendantOf(w.get("Header", "Frame")))):toBe(true)
			local bare = openDialog(own, { actions = {} })
			expect(bare.get("Close", "TextButton") ~= nil):toBe(true)
		end)

		case("the icon close control meets the theme's minimum target at ten-foot distance", function(own)
			local themes = require("../src/ui/themes")(Compose)
			local far = themes.forDistance(themes.neutralPackage(), "ten-foot")
			local minimum = far.metrics.targetSizes.minimum
			expect(minimum > 44):toBe(true)
			local w = openDialog(own, { closeButton = true }, { theme = far })
			local close = w.get("Close", "TextButton")
			expect(close.Size.X.Offset):toBe(minimum)
			expect(close.Size.Y.Offset):toBe(minimum)
		end)

		case(
			"the close button proposes: refused keeps the same surface and focus, accepted reports close",
			function(own)
				local w, _, log = openDialog(own, { closeButton = true }, nil, { lastInputType = UIT.Keyboard }, false)
				local panel, close = w.get("Panel", "Frame"), w.get("Close", "TextButton")
				w.gui.SelectedObject = close
				Nodes.fire(close.Activated)
				expect(w.get("Panel", "Frame")):toBe(panel)
				expect(w.gui.SelectedObject):toBe(close)
				expect(log.changes[#log.changes]):toBe(false)
				expect(#log.dismissed):toBe(0)
				local w2, _, log2 = openDialog(own, { closeButton = true }, nil, { lastInputType = UIT.Keyboard })
				expect(w2.gui.SelectedObject):toBe(btn(w2, "Leave"))
				Nodes.fire(w2.get("Close", "TextButton").Activated)
				expect(w2.find("Panel")):toBe(nil)
				expect(table.concat(log2.dismissed, ",")):toBe("close")
				expect(w2.gui.SelectedObject):toBe(w2.find("Opener"))
			end
		)

		case("Cancel runs an eligible cancel action first; without one it proposes cancel", function(own)
			local w, _, log = openDialog(own)
			Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
			expect(table.concat(log.pressed, ",")):toBe("Stay")
			expect(w.find("Panel")):toBe(nil)
			expect(table.concat(log.dismissed, ",")):toBe("action")
			local w2, _, log2 = openDialog(own, {
				actions = { act("Stay", "cancel", nil, { enabled = false }), act("Leave") },
			})
			Nodes.fire(w2.get("ModalBack", "InputAction").Pressed)
			expect(w2.find("Panel")):toBe(nil)
			expect(table.concat(log2.dismissed, ",")):toBe("cancel")
		end)

		case("an action that accepts false during its callback closes with reason action", function(own)
			local open, log, change = caller()
			local w = mount(standard(open, log, change, {
				actions = { act("Leave", "default", function()
					open:set(false)
				end) },
			}))
			own(w.stop)
			Nodes.fire(btn(w, "Leave").Activated)
			expect(w.find("Panel")):toBe(nil)
			expect(table.concat(log.dismissed, ",")):toBe("action")
		end)

		case("an action press proposes the close after its callback; keepOpen opts out", function(own)
			local open, log, change = caller()
			local w = mount(standard(open, log, change, {
				actions = {
					act("Apply", nil, function()
						table.insert(log.pressed, "Apply")
					end, { keepOpen = true }),
					act("Leave", nil, function()
						table.insert(log.pressed, "Leave")
					end),
				},
			}))
			own(w.stop)
			Nodes.fire(btn(w, "Apply").Activated)
			expect(#log.changes):toBe(0)
			expect(w.find("Panel") ~= nil):toBe(true)
			Nodes.fire(btn(w, "Leave").Activated)
			expect(table.concat(log.pressed, ",")):toBe("Apply,Leave")
			expect(#log.changes == 1 and log.changes[1] == false):toBe(true)
			expect(table.concat(log.dismissed, ",")):toBe("action")
			local kept, _, refusedLog = openDialog(own, nil, nil, nil, false)
			Nodes.fire(btn(kept, "Leave").Activated)
			expect(#refusedLog.changes == 1 and refusedLog.changes[1] == false):toBe(true)
			expect(kept.find("Panel") ~= nil):toBe(true)
			expect(table.concat(refusedLog.dismissed, ",")):toBe("")
			expect(function()
				parts.checkActions(
					{} :: never,
					"UI.Sheet",
					{ { id = "A", label = "A", keepOpen = true, onActivate = print } },
					2
				)
			end):toThrow()
		end)

		case("a throwing action proposes nothing and leaves the bookkeeping sound", function(own)
			local w, open, log = openDialog(own, {
				actions = { act("Boom", nil, function()
					error("caller bug")
				end) },
			})
			local ok, failure = pcall(function()
				Nodes.fire(btn(w, "Boom").Activated)
			end)
			expect(ok):toBe(false)
			expect(World.mentions(tostring(failure), "caller bug")):toBe(true)
			expect(w.find("Panel") ~= nil):toBe(true)
			open:set(false)
			expect(table.concat(log.dismissed, ",")):toBe("cancel")
		end)

		case("a throwing proposal is raised and changes nothing", function(own)
			local open, log = caller()
			local w = mount(standard(open, log, function()
				error("proposal bug")
			end, { closeButton = true }))
			own(w.stop)
			local ok, failure = pcall(function()
				Nodes.fire(w.get("Close", "TextButton").Activated)
			end)
			expect(ok):toBe(false)
			expect(World.mentions(tostring(failure), "proposal bug")):toBe(true)
			expect(w.get("Panel", "Frame") ~= nil):toBe(true)
			open:set(false)
			expect(table.concat(log.dismissed, ",")):toBe("cancel")
		end)

		case("the backdrop proposes outside; with no callback and no close it only swallows", function(own)
			local w, _, log = openDialog(own)
			Nodes.fire(w.get("DismissTarget", "TextButton").Activated)
			expect(table.concat(log.dismissed, ",")):toBe("outside")
			local fact = Compose.cell(true)
			local w2 = mount(function(_, Host: Facet.Host)
				return {
					isPresented = fact,
					closeButton = false,
					title = "Read this",
					content = function(): Instance
						return Host.TextLabel "Line" { Text = "Body" }
					end,
				}
			end)
			own(w2.stop)
			expect(w2.find("Close")):toBe(nil)
			Nodes.fire(w2.get("DismissTarget", "TextButton").Activated)
			Nodes.fire(w2.get("ModalBack", "InputAction").Pressed)
			expect(w2.get("Panel", "Frame") ~= nil):toBe(true)
			fact:set(false)
			expect(w2.find("Panel")):toBe(nil)
		end)

		case("Return fires the default action; a disabled or busy one cannot fire by any route", function(own)
			local w, _, log = openDialog(own)
			Nodes.fire(w.action("Shortcut").Pressed)
			expect(table.concat(log.pressed, ",")):toBe("Leave")
			local open2, log2, change2 = caller()
			local w2 = mount(standard(open2, log2, change2, {
				closeButton = false,
				actions = {
					act("Go", "default", function()
						table.insert(log2.pressed, "Go")
					end, { busy = true }),
					act("Stop", "cancel", function()
						table.insert(log2.pressed, "Stop")
					end, { busy = true }),
				},
			}))
			own(w2.stop)
			expect(w2.findAction("Shortcut")):toBe(nil)
			Nodes.fire(btn(w2, "Go").Activated)
			expect(#log2.pressed):toBe(0)
			Nodes.fire(w2.get("ModalBack", "InputAction").Pressed)
			expect(#log2.pressed):toBe(0)
			expect(table.concat(log2.dismissed, ",")):toBe("cancel")
		end)

		case("the default action has the emphasis appearance; cancel and destructive keep their paint", function(own)
			local w, open = openDialog(own, {
				actions = { act("Stay", "cancel"), act("Sell", "destructive"), act("Later"), act("Buy", "default") },
			})
			local checks: { { id: string, appearance: string, accent: boolean, tag: string? } } = {
				{ id = "Buy", appearance = "emphasis", accent = true, tag = "facet-role-default" },
				{ id = "Stay", appearance = "standard", accent = false, tag = "facet-role-cancel" },
				{ id = "Sell", appearance = "standard", accent = false, tag = "facet-role-destructive" },
				{ id = "Later", appearance = "standard", accent = false },
			}
			for _, item in checks do
				local button = btn(w, item.id)
				expect(button:GetAttribute("appearance")):toBe(item.appearance)
				expect(button:HasTag("facet-accent")):toBe(item.accent)
				if item.tag then
					expect(button:HasTag(item.tag)):toBe(true)
				end
			end
			Nodes.fire(w.action("Shortcut").Pressed)
			expect((open:peek())):toBe(false)
			local plain = openDialog(own, { actions = { act("Retry"), act("Leave") } })
			for _, id in { "Retry", "Leave" } do
				expect(btn(plain, id):GetAttribute("appearance")):toBe("standard")
			end
		end)
	end)

	suite("native Dialog: composition, layout and the height budget", function(case)
		case("the spec is closed and malformed compositions are refused by name", function()
			local function refuses(spec: Nodes.Fields, fragment: string)
				local ok, failure = pcall(function()
					local build: Builder = function(): OverlayProps.DialogSpec
						return (spec :: unknown) :: OverlayProps.DialogSpec
					end
					mount(build).stop()
				end)
				expect(ok):toBe(false)
				expect(`{fragment}: {string.find(tostring(failure), fragment, 1, true) ~= nil}`):toBe(
					`{fragment}: true`
				)
			end
			local fact = Compose.cell(true)
			local readonlyFact = Compose.formula(function()
				return true
			end)
			local badSpecs: { { spec: Nodes.Fields, fragment: string } } = {
				{ spec = { title = "T", closeButton = false }, fragment = "isPresented" },
				{ spec = { isPresented = readonlyFact, title = "T" }, fragment = "onPresentedChange" },
				{ spec = { isPresented = fact, closeButton = false }, fragment = "nothing to show" },
				{ spec = { isPresented = fact, closeButton = false, title = "T", widht = "wide" }, fragment = "widht" },
				{ spec = { isPresented = fact, closeButton = false, title = "T", width = "huge" }, fragment = "width" },
				{
					spec = { isPresented = fact, closeButton = false, title = "T", actionLayout = "grid" },
					fragment = "actionLayout",
				},
				{
					spec = { isPresented = fact, closeButton = false, title = "T", presentation = "cover" },
					fragment = "presentation",
				},
				{
					spec = { isPresented = fact, closeButton = false, title = "T", hero = { image = "x" } },
					fragment = "aspectRatio",
				},
				{
					spec = {
						isPresented = fact,
						closeButton = false,
						actions = { act("A", "default"), act("B", "default") },
					},
					fragment = "role default",
				},
				{
					spec = { isPresented = fact, closeButton = false, actions = { act("A"), act("A") } },
					fragment = "unique",
				},
				{ spec = { isPresented = fact, closeButton = false, content = "text" }, fragment = "content" },
			}
			for _, item in badSpecs do
				refuses(item.spec, item.fragment)
			end
			for _, height in { -1, math.huge, 0 / 0, "hug" } :: { unknown } do
				refuses({ isPresented = fact, closeButton = false, title = "T", bodyHeight = height }, "bodyHeight")
			end
		end)

		local function sized(w: overlay.World, bodyHeight: number)
			w.size(w.get("Header", "Frame"), 400, 44)
			if w.find("ActionLabel") then
				w.size(w.get("ActionLabel", "TextLabel"), 400, 20)
			end
			w.size(w.get("Actions", "Frame"), 400, 44)
			w.size(Nodes.as(Nodes.find(w.get("Body", "ScrollingFrame"), "Content"), "Frame"), 400, bodyHeight)
		end

		case("a tiny room unpins every region into one scroller: the last action is reachable", function(own)
			local w = openDialog(own, { actionLabel = "Leaving forfeits this heat." }, nil, { size = V2.new(320, 160) })
			sized(w, 400)
			local body, room = w.get("Body", "ScrollingFrame"), w.get("Room", "ScrollingFrame")
			local stay, leave = btn(w, "Stay"), btn(w, "Leave")
			expect(room.ScrollingEnabled):toBe(true)
			expect(room.Size.Y.Offset):toBe(160)
			expect(body.ScrollingEnabled):toBe(false)
			expect(body.Size.Y.Offset):toBe(400)
			expect(leave:IsDescendantOf(room)):toBe(true)
			expect(room.Selectable):toBe(false)
			w.at(room, 16, 32)
			w.size(room, 288, 96)
			poke(w, room, "AbsoluteWindowSize", V2.new(288, 96))
			poke(w, room, "AbsoluteCanvasSize", V2.new(288, 600))
			w.at(stay, 16, 60)
			w.size(stay, 120, 44)
			w.at(leave, 16, 520)
			w.size(leave, 120, 44)
			local scrolling = w.scrolls(room, { stay, leave })
			local function press(keyCode: Enum.KeyCode)
				Nodes.fire(w.input.InputBegan, { KeyCode = keyCode })
				w.advance(1 / 10, 6)
			end
			local function dpad(target: GuiObject, keyCode: Enum.KeyCode)
				w.gui.SelectedObject = target
				w.advance(1 / 60)
				press(keyCode)
			end
			dpad(stay, w.Enum.KeyCode.DPadDown)
			expect(w.gui.SelectedObject):toBe(leave)
			expect(room.CanvasPosition.Y):toBe(520 + 44 - (32 + 96 - 16))
			scrolling:Disconnect()
			w.gui.SelectedObject = leave
			w.at(leave, 16, 84)
			w.at(stay, 16, -376)
			dpad(leave, w.Enum.KeyCode.DPadUp)
			expect(w.gui.SelectedObject):toBe(stay)
			w.advance(1 / 60)
			w.gui.SelectedObject = leave
			press(w.Enum.KeyCode.DPadUp)
			expect(w.gui.SelectedObject):toBe(leave)
			poke(w, w.screen, "AbsoluteSize", V2.new(320, 900))
			expect(room.ScrollingEnabled):toBe(false)
			dpad(stay, w.Enum.KeyCode.DPadDown)
			expect(w.gui.SelectedObject):toBe(stay)
			expect(room.ScrollingEnabled):toBe(false)
			expect(body.ScrollingEnabled):toBe(true)
			poke(w, w.screen, "AbsoluteSize", V2.new(320, 90))
			expect(room.Size.Y.Offset):toBe(90)
		end)

		case("a phone dialog hugs its content and rows two actions that fit", function(own)
			local w = openDialog(own, nil, nil, { size = V2.new(390, 844) })
			sized(w, 60)
			local panel = w.get("Panel", "Frame")
			expect(w.get("Body", "ScrollingFrame").Size.Y.Offset):toBe(60)
			expect(panel.Size.X.Offset):toBe(390 - 32)
			expect(panel.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			poke(w, btn(w, "Stay"), "TextBounds", V2.new(40, 20))
			poke(w, btn(w, "Leave"), "TextBounds", V2.new(48, 20))
			expect(listOf(w).FillDirection):toBe(w.Enum.FillDirection.Horizontal)
			expect(btn(w, "Stay").LayoutOrder < btn(w, "Leave").LayoutOrder):toBe(true)
		end)

		case(
			"a dialog that cannot keep clear margins covers the safe area so page chrome cannot read as its own",
			function(own)
				local w = openDialog(own, nil, nil, { size = V2.new(749, 323) })
				sized(w, 40)
				local panel, room = w.get("Panel", "Frame"), w.get("Room", "ScrollingFrame")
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
				expect(w.get("Body", "ScrollingFrame").Size.Y.Offset > 180):toBe(true)
				sized(w, 40)
				expect(panel.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				expect(panel.Size.X.Offset):toBe(card)
			end
		)

		case("a covering dialog sizes its room from the theme's real panel insets", function(own)
			local themes = require("../src/ui/themes")(Compose)
			local package = themes.neutralPackage()
			package.chrome =
				{ panel = { kind = "native", contentInsets = { left = 24, right = 24, top = 24, bottom = 24 } } }
			local w = openDialog(own, nil, { theme = assert((themes.define(package))) }, { size = V2.new(749, 323) })
			sized(w, 180)
			local panel, room = w.get("Panel", "Frame"), w.get("Room", "ScrollingFrame")
			local padding =
				assert(Nodes.as(room:FindFirstChild("Regions"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
			expect(panel.Size.Y.Offset):toBe(323)
			expect(padding.PaddingTop.Offset):toBe(24)
			expect(padding.PaddingBottom.Offset):toBe(24)
			expect(room.Size.Y.Offset):toBe(323)
			expect(padding.PaddingLeft.Offset > 24):toBe(true)
		end)

		case("stacks two actions when the longer label does not fit its equal share of the row", function(own)
			local w = openDialog(own, nil, nil, { size = V2.new(390, 844) })
			sized(w, 60)
			local list = listOf(w)
			poke(w, btn(w, "Stay"), "TextBounds", V2.new(40, 20))
			poke(w, btn(w, "Leave"), "TextBounds", V2.new(200, 20))
			expect(list.FillDirection):toBe(w.Enum.FillDirection.Vertical)
			poke(w, btn(w, "Leave"), "TextBounds", V2.new(48, 20))
			expect(list.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
		end)

		case("automatic actions stack for three; an explicit row that cannot fit falls to the safe stack", function(own)
			local three = { act("A"), act("B"), act("C") }
			local w = openDialog(own, { actions = three })
			expect(listOf(w).FillDirection):toBe(w.Enum.FillDirection.Vertical)
			expect(btn(w, "A").Size.X.Scale):toBe(1)
			local w2 = openDialog(own, { actionLayout = "row" }, nil, { size = V2.new(390, 844) })
			local list2 = listOf(w2)
			expect(list2.FillDirection):toBe(w2.Enum.FillDirection.Horizontal)
			expect(btn(w2, "Stay").TextTruncate):toBe(w2.Enum.TextTruncate.None)
			poke(w2, btn(w2, "Stay"), "TextBounds", V2.new(200, 20))
			poke(w2, btn(w2, "Leave"), "TextBounds", V2.new(200, 20))
			expect(list2.FillDirection):toBe(w2.Enum.FillDirection.Vertical)
			expect(btn(w2, "Stay").TextTruncate):toBe(w2.Enum.TextTruncate.AtEnd)
			local w4 = openDialog(
				own,
				{ actions = three, actionLayout = "row", width = "wide" },
				nil,
				{ size = V2.new(844, 390) }
			)
			expect(listOf(w4).FillDirection):toBe(w4.Enum.FillDirection.Horizontal)
			local w3 = openDialog(own, { actionLayout = "stacked" })
			expect(listOf(w3).FillDirection):toBe(w3.Enum.FillDirection.Vertical)
			expect(btn(w3, "Stay").LayoutOrder > btn(w3, "Leave").LayoutOrder):toBe(true)
		end)
	end)

	suite("native Dialog: reactive width and action layout", function(case)
		case("follows a readable width and a readable actionLayout while presented", function(own)
			local width, layout = Compose.cell("narrow"), Compose.cell("row")
			local w = openDialog(own, { width = width, actionLayout = layout })
			local panel = w.get("Panel", "Frame")
			local narrow = panel.Size.X.Offset
			width:set("wide")
			expect(panel.Size.X.Offset > narrow):toBe(true)
			local list = listOf(w)
			expect(list.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
			layout:set("stacked")
			expect(list.FillDirection):toBe(w.Enum.FillDirection.Vertical)
		end)
	end)

	suite("native Dialog: a plain overflowing body is one pad stop that scrolls", function(case)
		local function overflow(w: overlay.World): ScrollingFrame
			w.size(w.get("Header", "Frame"), 400, 44)
			w.size(w.get("Actions", "Frame"), 400, 44)
			local body = w.get("Body", "ScrollingFrame")
			w.size(Nodes.as(Nodes.find(body, "Content"), "Frame"), 400, 1500)
			poke(w, body, "AbsoluteWindowSize", V2.new(400, 400))
			poke(w, body, "AbsoluteCanvasSize", V2.new(400, 1500))
			return body
		end

		case("the ring reaches the body, Down scrolls it to the end, and then moves on to the actions", function(own)
			local w = openDialog(own)
			expect(w.screen:FindFirstChild("FacetDialogBodyDown")):toBe(nil)
			expect(w.screen:FindFirstChild("FacetDialogBodyUp")):toBe(nil)
			local body = overflow(w)
			expect(body.Selectable):toBe(true)
			w.gui.SelectedObject = body
			local down = w.action("DialogBodyDown")
			expect(down ~= nil):toBe(true)
			expect(w.findAction("DialogBodyUp")):toBe(nil)
			Nodes.fire(down.Pressed)
			expect(body.CanvasPosition.Y):toBe(320)
			for _ = 1, 5 do
				local again = w.findAction("DialogBodyDown")
				if again then
					Nodes.fire(again.Pressed)
				end
			end
			expect(body.CanvasPosition.Y):toBe(1100)
			expect(w.findAction("DialogBodyDown")):toBe(nil)
			expect(w.findAction("DialogBodyUp") ~= nil):toBe(true)
			w.size(Nodes.as(Nodes.find(body, "Content"), "Frame"), 400, 40)
			expect(w.screen:FindFirstChild("FacetDialogBodyDown")):toBe(nil)
			expect(w.screen:FindFirstChild("FacetDialogBodyUp")):toBe(nil)
		end)

		case("Tab and Shift+Tab stop on the overflowing body", function(own)
			local w = openDialog(own, nil, nil, { inputs = true })
			local body = overflow(w)
			poke(w, w.input, "KeyboardEnabled", true)
			local traverse = assert(findTraverse(w))
			expect(traverse ~= nil):toBe(true)
			local visited: { [GuiObject?]: boolean } = {}
			for _ = 1, 8 do
				Nodes.fire(traverse.Pressed)
				Nodes.fire(traverse.Released)
				visited[w.gui.SelectedObject] = true
			end
			expect(visited[body]):toBe(true)
		end)

		case("a body that fits offers no stop, and contentSelectable = false never does", function(own)
			local w = openDialog(own)
			local body = w.get("Body", "ScrollingFrame")
			w.size(Nodes.as(Nodes.find(body, "Content"), "Frame"), 400, 40)
			expect(body.Selectable):toBe(false)
			local w2 = openDialog(own, { contentSelectable = false })
			local body2 = w2.get("Body", "ScrollingFrame")
			w2.size(Nodes.as(Nodes.find(body2, "Content"), "Frame"), 400, 3000)
			expect(body2.Selectable):toBe(false)
			w2.gui.SelectedObject = body2
			expect(w2.findAction("DialogBodyDown")):toBe(nil)
		end)
	end)

	suite("native Dialog: lifetime", function(case)
		case("reuses its body while closed and releases it with its owner", function()
			local open, message = Compose.cell(false), Compose.cell("First")
			local built, released = 0, 0
			local w = mount(function(_, Host: Facet.Host)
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
		end)

		case(
			"owner disposal releases physically and reports cancel once; reopen cycles return to baseline",
			function(own)
				local open, log, change = caller()
				local shown = Compose.cell(true)
				local w = overlay.new(function(UI: Facet.Controls, Host: Facet.Host)
					return Host.Frame {
						Compose.show(shown, function()
							return UI.Dialog(standard(open, log, change, { closeButton = true })(UI, Host), "Confirm")
						end),
					}
				end)
				own(w.stop)
				expect(w.get("Panel", "Frame") ~= nil):toBe(true)
				shown:set(false)
				expect(w.find("Panel")):toBe(nil)
				expect(table.concat(log.dismissed, ",")):toBe("cancel")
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
				expect(table.concat(log.dismissed, ",")):toBe("cancel,cancel,close,close,close")
			end
		)
	end)
end
