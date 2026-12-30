--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureRadialTypes = require("../src/ui/radial_types")
	local RadialProps = require("../src/ui/radial_props")
	type Use = FixtureComposeTypes.Use
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local Compose = require("../src/vendor/compose/src/core")
	local find = require("./native_navigation_fixtures").find
	local buildRadial = require("./native_navigation_fixtures").buildRadial
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("validates combo custom commits and cancels editable text", function()
		local value, text, changes = Compose.cell("a"), Compose.cell("Alpha"), 0
		local world = setup(function(UI: FacetControls)
			return Nodes.invoke(UI.ComboBox, {
				value = value,
				text = text,
				options = {
					{ id = "a", label = "Alpha" },
					{ id = "b", label = "Beta" },
				},
				acceptCustom = function(candidate)
					return candidate == "Custom", "Rejected"
				end,
				onChange = function()
					changes += 1
				end,
			})
		end)
		local editor = Nodes.as(find(world.screen, "Editor"), "TextBox")
		Nodes.fire(editor.Focused)
		editor.Text = "Rejected"
		Nodes.fire(editor.FocusLost, true)
		expect((value:peek())):toBe("a")
		expect(Nodes.as(find(world.screen, "Validation"), "TextLabel").Text):toBe("Rejected")
		Nodes.fire(editor.Focused)
		editor.Text = "Custom"
		Nodes.fire(editor.FocusLost, true)
		expect((value:peek())):toBe("Custom")
		expect(changes):toBe(1)
		world.stop()
	end)

	case("hides an empty ComboBox popup and restores it when matches return", function()
		local text = Compose.cell("zzq")
		local world = setup(function(UI: FacetControls)
			return UI.ComboBox {
				value = Compose.cell("a"),
				text = text,
				options = { { value = "a", label = "Alpha" } },
				acceptCustom = function()
					return false, nil
				end,
			}
		end)
		Nodes.fire(Nodes.as(find(find(world.screen, "Suggestions"), "Trigger"), "TextButton").Activated)
		expect(find(world.screen, "MenuPanel")):toBe(nil)
		text:set("Al")
		expect(find(world.screen, "MenuPanel") ~= nil):toBe(true)
		text:set("zzq")
		expect(find(world.screen, "MenuPanel")):toBe(nil)
		world.stop()
	end)

	case("keeps combo suggestions beside a single line and preserves native typing until Down", function()
		local value, text, changes, validations = Compose.cell("a"), Compose.cell("Alpha"), 0, 0
		local world = setup(function(UI: FacetControls, _, engine)
			return UI.ComboBox "SearchCombo" {
				Size = engine.types.UDim2.fromOffset(320, 44),
				value = value,
				text = text,
				commitOnFocusLost = true,
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "locked", label = "Alabama", enabled = false }),
					typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha" }),
					typed<<Navigation.PickerOption<string>>>({ value = "b", label = "Beta" }),
				},
				acceptCustom = function()
					validations += 1
					return true, nil
				end,
				onChange = function()
					changes += 1
				end,
			}
		end)
		local root = Nodes.as(find(world.screen, "SearchCombo"), "Frame")
		local row, editor, suggestions =
			Nodes.as(find(root, "Row"), "Frame"),
			Nodes.as(find(root, "Editor"), "TextBox"),
			Nodes.as(find(root, "Suggestions"), "Frame")
		local trigger = Nodes.as(find(suggestions, "Trigger"), "TextButton")
		expect(editor.Parent):toBe(row)
		expect(suggestions.Parent):toBe(row)
		expect(row.Size.Y.Offset):toBe(44)
		expect(editor.Size.X.Scale):toBe(1)
		expect(editor.Size.X.Offset):toBe(-60)
		expect(editor.Size.Y.Scale):toBe(1)
		expect(suggestions.Position.X.Scale):toBe(1)
		expect(suggestions.Position.X.Offset):toBe(-56)
		expect(suggestions.Position.Y.Offset):toBe(0)
		expect(suggestions.Size.Y.Scale):toBe(1)
		expect(trigger.Size.Y.Scale):toBe(1)
		expect(trigger.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
		editor:CaptureFocus()
		world.gui.SelectedObject = editor
		editor.Text = "a"
		local overlay = Nodes.as(find(world.screen, "SuggestionsOverlay"), "Frame")
		expect(overlay ~= nil):toBe(true)
		expect(overlay.Parent):toBe(world.screen)
		expect((find(overlay, "ModalBack"))):toBe(nil)
		expect((editor:IsFocused())):toBe(true)
		expect(editor.TextEditable):toBe(true)
		expect(world.gui.SelectedObject):toBe(editor)
		editor.Text = "be"
		expect(find(overlay, "b") ~= nil):toBe(true)
		expect((find(overlay, "a"))):toBe(nil)
		expect((find(root, "Editor"))):toBe(editor)
		expect((editor:IsFocused())):toBe(true)
		Nodes.fire(Nodes.as(find(world.screen, "ComboSuggestions"), "InputAction").Pressed)
		expect((editor:IsFocused())):toBe(false)
		expect(world.gui.SelectedObject):toBe(find(overlay, "b"))
		expect(validations):toBe(0)
		expect(changes):toBe(0)
		Nodes.fire(Nodes.as(find(overlay, "b"), "TextButton").Activated)
		expect((value:peek())):toBe("b")
		expect((text:peek())):toBe("Beta")
		expect(changes):toBe(1)
		expect((find(world.screen, "SuggestionsOverlay"))):toBe(nil)
		expect(world.gui.SelectedObject):toBe(editor)
		editor:CaptureFocus()
		editor.Text = "al"
		Nodes.fire(Nodes.as(find(world.screen, "ComboSuggestions"), "InputAction").Pressed)
		expect(assert(world.gui.SelectedObject).Name):toBe("a")
		Nodes.fire(Nodes.as(find(world.screen, "ComboCancel"), "InputAction").Pressed)
		expect((text:peek())):toBe("Beta")
		expect((value:peek())):toBe("b")
		expect((editor:IsFocused())):toBe(true)
		expect((find(world.screen, "SuggestionsOverlay"))):toBe(nil)
		expect(validations):toBe(0)
		expect(changes):toBe(1)
		editor:ReleaseFocus(false)
		local E = world.engine.types.Enum
		world.engine.environment.poke(world.input, "PreferredInput", E.PreferredInput.Gamepad)
		text:set("")
		world.gui.SelectedObject = trigger
		Nodes.fire(trigger.Activated)
		local down = Nodes.as(find(world.screen, "ComboSuggestions"), "InputAction")
		local downContext = Nodes.as(down.Parent, "InputContext")
		expect(downContext.Enabled):toBe(true)
		expect(trigger.NextSelectionDown):toBe(trigger)
		Nodes.fire(down.Pressed)
		expect(assert(world.gui.SelectedObject).Name):toBe("a")
		expect(downContext.Enabled):toBe(false)
		Nodes.fire(Nodes.as(find(world.screen, "ComboCancel"), "InputAction").Pressed)
		expect((editor:IsFocused())):toBe(false)
		expect((find(world.screen, "SuggestionsOverlay"))):toBe(nil)
		world.stop()
	end)

	case("closes combo suggestions outside the field and honors custom focus-loss policy", function()
		local value, text, enabled = Compose.cell("a"), Compose.cell("Alpha"), Compose.cell(true)
		local world = setup(function(UI: FacetControls)
			return UI.ComboBox {
				value = value,
				text = text,
				enabled = enabled,
				options = { typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha" }) },
				acceptCustom = function()
					return true, nil
				end,
			}
		end)
		local editor = Nodes.as(find(world.screen, "Editor"), "TextBox")
		editor:CaptureFocus()
		editor.Text = "Custom"
		editor:ReleaseFocus(false)
		expect((value:peek())):toBe("a")
		expect((text:peek())):toBe("Custom")
		world.engine.environment.fire(world.input, "InputBegan", {
			UserInputType = world.engine.types.Enum.UserInputType.MouseButton1,
			Position = world.engine.types.Vector3.new(1000, 1000, 0),
		})
		expect((find(world.screen, "SuggestionsOverlay"))):toBe(nil)
		Nodes.fire(Nodes.as(find(find(world.screen, "Suggestions"), "Trigger"), "TextButton").Activated)
		expect(find(world.screen, "SuggestionsOverlay")):toBe(nil)
		text:set("Al")
		Nodes.fire(Nodes.as(find(find(world.screen, "Suggestions"), "Trigger"), "TextButton").Activated)
		expect(find(world.screen, "SuggestionsOverlay") ~= nil):toBe(true)
		enabled:set(false)
		expect((find(world.screen, "SuggestionsOverlay"))):toBe(nil)
		world.stop()

		local enabledCommit = Compose.cell(true)
		local committing = setup(function(UI: FacetControls)
			return UI.ComboBox {
				value = value,
				text = text,
				enabled = enabledCommit,
				commitOnFocusLost = true,
				options = { typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha" }) },
				acceptCustom = function(candidate)
					if candidate == "Disable" then
						enabledCommit:set(false)
					end
					return true, nil
				end,
			}
		end)
		local committingEditor = Nodes.as(find(committing.screen, "Editor"), "TextBox")
		committingEditor:CaptureFocus()
		committingEditor.Text = "Custom"
		committingEditor:ReleaseFocus(false)
		expect((value:peek())):toBe("Custom")
		committingEditor:CaptureFocus()
		committingEditor.Text = "Disable"
		committingEditor:ReleaseFocus(true)
		expect((value:peek())):toBe("Custom")
		committing.stop()
	end)

	case("closes open combo suggestions only on a press outside both the field and the suggestions", function()
		local text = Compose.cell("Al")
		local options: { Navigation.PickerOption<string> } = {
			{ value = "a", label = "Alpha" },
			{ value = "b", label = "Alder" },
		}
		local world = setup(function(UI: FacetControls)
			return UI.ComboBox {
				value = Compose.cell("a"),
				text = text,
				options = options,
				acceptCustom = function()
					return true, nil
				end,
			}
		end)
		local Enum, V2 = world.engine.types.Enum, world.engine.types.Vector2
		Nodes.fire(Nodes.as(find(find(world.screen, "Suggestions"), "Trigger"), "TextButton").Activated)
		expect(find(world.screen, "SuggestionsOverlay") ~= nil):toBe(true)
		local row = Nodes.as(find(find(world.screen, "ComboBox"), "Row"), "Frame")
		local menu = Nodes.as(find(find(world.screen, "SuggestionsOverlay"), "MenuPanel"), "Frame")
		world.engine.environment.poke(row, "AbsolutePosition", V2.new(100, 100))
		world.engine.environment.poke(row, "AbsoluteSize", V2.new(300, 44))
		world.engine.environment.poke(menu, "AbsolutePosition", V2.new(100, 150))
		world.engine.environment.poke(menu, "AbsoluteSize", V2.new(300, 200))
		local function fire(signal: string, x: number, y: number)
			world.engine.environment.fire(world.input, signal, {
				UserInputType = Enum.UserInputType.MouseButton1,
				UserInputState = if signal == "InputBegan" then Enum.UserInputState.Begin else Enum.UserInputState.End,
				Position = V2.new(x, y),
			}, false)
		end
		fire("InputBegan", 200, 120)
		expect(find(world.screen, "SuggestionsOverlay") ~= nil):toBe(true)
		fire("InputBegan", 200, 250)
		expect(find(world.screen, "SuggestionsOverlay") ~= nil):toBe(true)
		fire("InputEnded", 700, 700)
		expect(find(world.screen, "SuggestionsOverlay") ~= nil):toBe(true)
		fire("InputBegan", 700, 700)
		expect(find(world.screen, "SuggestionsOverlay") ~= nil):toBe(false)
		world.stop()
	end)

	case("reopens combo suggestions after selected-result alerts finish their exit and the editor refocuses", function()
		local value, text, presented = Compose.cell(""), Compose.cell(""), Compose.cell(false)
		local changes = 0
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local alertProps1: NavigationProps.AlertSpec<unknown> = {
				isPresented = presented,
				title = "Selected game",
				transition = { seconds = 0.1 },
				actions = {
					{ id = "CloseResult", label = "Close", role = "cancel" },
				},
			}
			return Host.Frame {
				UI.ComboBox "Search" {
					value = value,
					text = text,
					options = function(use: Use): { Navigation.PickerOption<string> }
						local query = string.lower(use(text))
						local options: { Navigation.PickerOption<string> } = {}
						for _, option in
							{
								{ value = "circuit", label = "Circuit" },
								{ value = "forest", label = "Forest" },
							}
						do
							if string.find(string.lower(option.label), query, 1, true) then
								table.insert(options, option)
							end
						end
						return options
					end,
					acceptCustom = function()
						return true, nil
					end,
					onChange = function()
						changes += 1
						presented:set(true)
					end,
				},
				UI.Alert "Result"(alertProps1),
			}
		end)
		local editor = Nodes.as(find(world.screen, "Editor"), "TextBox")
		world.engine.environment.fakeOn(world.input, "GetFocusedTextBox", function()
			return if editor:IsFocused() then editor else nil
		end)
		for index, choice in { "Circuit", "Forest", "Circuit" } do
			editor:CaptureFocus()
			expect((editor:IsFocused())):toBe(true)
			editor.Text = ""
			expect((text:peek())):toBe("")
			for length = 1, #choice do
				editor.Text = string.sub(choice, 1, length)
			end
			expect((text:peek())):toBe(choice)
			expect((editor:IsFocused())):toBe(true)
			local menu = Nodes.as(find(world.screen, "MenuPanel"), "Frame")
			expect(menu ~= nil):toBe(true)
			Nodes.fire(Nodes.as(find(menu, string.lower(choice)), "TextButton").Activated)
			expect((value:peek())):toBe(string.lower(choice))
			expect(changes):toBe(index)
			expect((find(world.screen, "MenuPanel"))):toBe(nil)
			expect((presented:peek())):toBe(true)
			expect((editor:IsFocused())):toBe(false)
			Nodes.fire(Nodes.as(find(world.screen, "CloseResult"), "TextButton").Activated)
			expect((presented:peek())):toBe(false)
			world.engine.heartbeat:Fire(0.2)
			expect((find(world.screen, "AlertModal"))):toBe(nil)
			expect((find(world.screen, "Editor"))):toBe(editor)
		end
		world.stop()
	end)

	case("snaps native sheet drags to declared detents and respects dismissal policy", function()
		local opened, detent = Compose.cell(true), Compose.cell("large")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.Sheet {
				isPresented = opened,
				detent = detent,
				title = "Sheet",
				content = function(): Instance
					return Host.Frame "Body" {}
				end,
				interactiveDismissDisabled = true,
			}
		end)
		local drag = Nodes.as(find(world.screen, "UIDragDetector"), "UIDragDetector")
		Nodes.fire(drag.DragStart, world.engine.types.Vector2.new(0, 0))
		Nodes.fire(drag.DragContinue, world.engine.types.Vector2.new(0, 400))
		Nodes.fire(drag.DragEnd)
		expect((detent:peek())):toBe("medium")
		Nodes.fire(Nodes.as(find(world.screen, "ModalBack"), "InputAction").Pressed)
		expect((opened:peek())):toBe(true)
		world.stop()
	end)

	case("opens wide centered sheets in landscape proportions on wide desktop screens", function()
		local opened = Compose.cell(true)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.Sheet {
				isPresented = opened,
				placement = "center",
				width = "wide",
				detent = "large",
				title = "Wide Desktop",
				content = function(): Instance
					return Host.Frame "Body" {}
				end,
			}
		end)
		local modal = assert(find(world.screen, "Modal"))
		local panel = Nodes.as(find(world.screen, "SheetPanel"), "Frame")
		world.engine.environment.poke(modal, "AbsoluteSize", world.engine.types.Vector2.new(1920, 1080))
		for _ = 1, 90 do
			world.engine.environment.step(1 / 60)
		end
		expect(panel.Size.X.Offset):toBe(1075)
		expect(panel.Size.Y.Offset):toBe(780)
		world.engine.environment.poke(modal, "AbsoluteSize", world.engine.types.Vector2.new(843, 389))
		for _ = 1, 90 do
			world.engine.environment.step(1 / 60)
		end
		expect(panel.Size.X.Offset <= 843):toBe(true)
		expect(panel.Size.Y.Offset < 389):toBe(true)
		world.stop()
	end)

	case("navigates radial branches and applies action completion", function()
		local opened, count = Compose.cell(true), 0
		local world = setup(function(UI: FacetControls)
			local action: FixtureRadialTypes.RadialAction<string> = {
				id = "Action",
				label = "Action",
				completion = "root",
				onSelect = function()
					count += 1
				end,
			}
			local branch: FixtureRadialTypes.RadialAction<string> = {
				id = "Branch",
				label = "Branch",
				children = { action },
			}
			local unavailable: FixtureRadialTypes.RadialAction<string> =
				{ id = "Unavailable", label = "Unavailable", enabled = false }
			local radialProps: RadialProps.RadialMenuSpec<string> = {
				isPresented = opened,
				items = { branch, unavailable },
			}
			return buildRadial(UI, radialProps)
		end)
		Nodes.fire(Nodes.as(find(world.screen, "Branch"), "TextButton").Activated)
		Nodes.fire(Nodes.as(find(world.screen, "Action"), "TextButton").Activated)
		expect(count):toBe(1)
		expect((opened:peek())):toBe(true)
		expect(find(world.screen, "Branch") ~= nil):toBe(true)
		world.stop()
	end)

	it("hides touch controls for a radial menu without suspending gameplay", function()
		local opened = Compose.cell(false)
		local suspended: Compose.ReadOnlyValue<boolean>
		local world = setup(function(UI: FacetControls)
			suspended = UI.environment().gameplaySuspended
			local action: FixtureRadialTypes.RadialAction<string> = { id = "Wave", label = "Wave" }
			local radialProps: RadialProps.RadialMenuSpec<string> = {
				isPresented = opened,
				items = { action },
			}
			return buildRadial(UI, radialProps)
		end, { suspendGameplay = true })
		opened:set(true)
		world.settle()
		expect(world.gui.TouchControlsEnabled):toBe(false)
		expect(suspended:peek()):toBe(false)
		opened:set(false)
		world.settle()
		expect(world.gui.TouchControlsEnabled):toBe(true)
		world.stop()
	end)
end
