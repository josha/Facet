--!strict
local Bdd = require("@verify/src/bdd")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")
local Compose = require("../src/vendor/compose/src/core")
local controls = require("../src/ui")
local Nav = require("../src/ui/navigation_types")
local NavProps = require("../src/ui/navigation_props")
local parts = require("../src/ui/overlay_parts")
local fadeKit = require("./lib/fade")
local Nodes = require("./lib/nodes")
local overlay = require("./lib/overlay_world")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local UIT = require("./native_dialog_fixtures").UIT
	local caller = require("./native_dialog_fixtures").caller
	local standard = require("./native_dialog_fixtures").standard
	local openDialog = require("./native_dialog_fixtures").openDialog
	local btn = require("./native_dialog_fixtures").btn
	local poke = require("./native_dialog_fixtures").poke
	local findTraverse = require("./native_dialog_fixtures").findTraverse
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

		case("holds the fading outline until the theme stroke is back", function(own)
			local w = openDialog(own, nil, nil, { runService = true })
			local panel = w.get("Panel", "Frame")
			w.size(panel, 560, 200)
			for _ = 1, 120 do
				if panel:HasTag("facet-fading") then
					expect(panel:FindFirstChild("FadeStroke") ~= nil):toBe(true)
					w.advance(1 / 60)
				end
			end
			expect(panel:HasTag("facet-fading")):toBe(false)
			expect(panel:FindFirstChild("FadeStroke") ~= nil):toBe(true)
			w.advance(1 / 60, 3)
			expect(panel:FindFirstChild("FadeStroke")):toBe(nil)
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
				local path = Compose.cell<<{ Nav.NavigationEntry }>>({ { id = "detail" } })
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

	require("./native_dialog_proposals")(verifyHarness)

	require("./native_dialog_layout")(verifyHarness)
end
