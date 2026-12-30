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
	local FixtureEngineTypes = require("../src/ui/engine_types")
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local NavigationFixtures = require("../src/ui/navigation_types")
	type Use = FixtureComposeTypes.Use
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local cells = require("./lib/cells")
	local Compose = require("../src/vendor/compose/src/core")
	local controls = require("../src/ui")
	local menuCommand = require("./native_navigation_fixtures").menuCommand
	local corner = require("./native_navigation_fixtures").corner
	local near = require("./native_navigation_fixtures").near
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("adapts automatic pickers and updates native segment axis and badges without replacing options", function()
		local value, axis, badge = Compose.cell("a"), cells.axis("x"), Compose.cell(1)
		local position, visible, interactable = Compose.cell(24), Compose.cell(true), Compose.cell(true)
		local reference, references, enters = nil, 0, 0
		local world = setup(function(UI: FacetControls, Host: RobloxHost, engine)
			local pickerProps1: NavigationProps.SinglePickerSpec<string> = {
				Position = function(use: Use)
					return engine.types.UDim2.fromOffset(use(position), 70)
				end,
				AnchorPoint = engine.types.Vector2.new(0.5, 0),
				Size = engine.types.UDim2.fromOffset(240, 44),
				AutomaticSize = engine.types.Enum.AutomaticSize.None,
				LayoutOrder = 7,
				Visible = visible,
				Interactable = interactable,
				Attributes = typed<<FixtureEngineTypes.Attributes>>({ role = "choice" }),
				ref = function(node)
					reference = node
					references += 1
				end,
				MouseEnter = function()
					enters += 1
				end,
				Host.UICorner "AuthoredCorner" {},
				selected = value,
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha" }),
					typed<<Navigation.PickerOption<string>>>({ value = "b", label = "Beta" }),
				},
			}
			local pickerProps2: NavigationProps.SinglePickerSpec<string> = {
				style = "segmented",
				axis = axis,
				selected = value,
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha", badge = badge }),
					typed<<Navigation.PickerOption<string>>>({ value = "b", label = "Beta" }),
				},
			}
			return Host.Frame {
				UI.Picker "Auto"(pickerProps1),
				UI.Picker "Segments"(pickerProps2),
			}
		end)
		local automatic = Nodes.as(find(world.screen, "Auto"), "Frame")
		local decoration = Nodes.as(find(automatic, "AuthoredCorner"), "UICorner")
		expect(reference):toBe(automatic)
		expect(automatic.Position.X.Offset):toBe(24)
		expect(automatic.Position.Y.Offset):toBe(70)
		expect(automatic.AnchorPoint.X):toBe(0.5)
		expect(automatic.Size.X.Offset):toBe(240)
		expect(automatic.Size.Y.Offset):toBe(44)
		expect(automatic.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
		expect(automatic.LayoutOrder):toBe(7)
		expect((automatic:GetAttribute("role"))):toBe("choice")
		expect(decoration.Parent):toBe(automatic)
		local presentation = Nodes.as(find(automatic, "Presentation"), "ScrollingFrame")
		expect(presentation.Position.X.Offset):toBe(0)
		expect(presentation.Size.X.Scale):toBe(1)
		expect(presentation.Size.Y.Scale):toBe(1)
		expect((presentation:GetAttribute("role"))):toBe(nil)
		Nodes.fire(automatic.MouseEnter)
		Nodes.fire(presentation.MouseEnter)
		expect(enters):toBe(1)
		position:set(52)
		visible:set(false)
		interactable:set(false)
		expect(automatic.Position.X.Offset):toBe(52)
		expect(automatic.Visible):toBe(false)
		expect(automatic.Interactable):toBe(false)
		visible:set(true)
		interactable:set(true)
		local segments = Nodes.as(find(world.screen, "Segments"), "ScrollingFrame")
		local a = Nodes.as(find(segments, "a"), "TextButton")
		axis:set("y")
		badge:set(3)
		expect((find(segments, "a"))):toBe(a)
		expect(a.Size.X.Scale):toBe(1)
		expect((a:GetAttribute("label"))):toBe("Alpha (3)")
		expect(Nodes.as(find(a, "Count"), "TextLabel").Text):toBe("3")
		expect(assert(segments:FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(
			world.engine.types.Enum.FillDirection.Vertical
		)

		world.engine.environment.poke(
			assert(find(automatic, "LabelMeasure")),
			"TextBounds",
			world.engine.types.Vector2.new(100, 18)
		)
		world.engine.environment.poke(automatic, "AbsoluteSize", world.engine.types.Vector2.new(120, 44))
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Touch)
		expect(find(find(world.screen, "Auto"), "Trigger") ~= nil):toBe(true)
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Gamepad)
		expect(find(find(world.screen, "Auto"), "b") ~= nil):toBe(true)
		expect((find(world.screen, "Auto"))):toBe(automatic)
		expect((find(automatic, "AuthoredCorner"))):toBe(decoration)
		expect(automatic.Position.X.Offset):toBe(52)
		expect(Nodes.as(find(automatic, "Presentation"), "Frame").Position.X.Offset):toBe(0)
		expect(references):toBe(1)
		Nodes.fire(automatic.MouseEnter)
		expect(enters):toBe(2)
		expect((value:peek())):toBe("a")
		world.stop()
	end)

	case("bounds menu picker triggers to authored widths without losing their full label", function()
		local selected = Compose.cell("hud")
		local sizing: FixtureComposeTypes.Value<Enum.AutomaticSize>
		local world = setup(function(UI: FacetControls, Host: RobloxHost, engine)
			sizing = Compose.cell(engine.types.Enum.AutomaticSize.None)
			local pickerProps1: NavigationProps.SinglePickerSpec<string> = {
				style = "menu",
				Size = engine.types.UDim2.new(1, -160, 0, 44),
				selected = selected,
				options = {
					typed<<Navigation.PickerOption<string>>>({
						value = "hud",
						label = "Screen-anchored HUD with a long title",
					}),
					typed<<Navigation.PickerOption<string>>>({
						value = "other",
						label = "Another destination with a long title",
					}),
				},
			}
			local menuProps1: NavigationProps.MenuSpec<string> = {
				Size = engine.types.UDim2.new(1, 0, 0, 0),
				AutomaticSize = sizing,
				label = "Menu",
				items = {
					menuCommand("one", "One"),
				},
			}
			return Host.Frame {
				UI.Picker "Bounded"(pickerProps1),
				UI.Menu "AdaptiveHeight"(menuProps1),
			}
		end)
		local bounded = Nodes.as(find(world.screen, "Bounded"), "Frame")
		local trigger = Nodes.as(find(bounded, "Trigger"), "TextButton")
		expect(bounded.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
		expect(trigger.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
		expect(trigger.Size.X.Scale):toBe(1)
		expect(trigger.Size.X.Offset):toBe(0)
		expect(trigger.Size.Y.Scale):toBe(1)
		expect(trigger.TextTruncate):toBe(world.engine.types.Enum.TextTruncate.AtEnd)
		expect(trigger.TextWrapped):toBe(false)
		expect(trigger.ClipsDescendants):toBe(true)
		expect(trigger.Text):toBe("Screen-anchored HUD with a long title")
		expect((trigger:GetAttribute("FacetLabel"))):toBe(trigger.Text)
		Nodes.fire(trigger.Activated)
		Nodes.fire(Nodes.as(find(find(world.screen, "MenuPanel"), "other"), "TextButton").Activated)
		expect((selected:peek())):toBe("other")
		expect(trigger.Text):toBe("Another destination with a long title")
		expect((trigger:GetAttribute("FacetLabel"))):toBe(trigger.Text)
		local adaptive = Nodes.as(find(find(world.screen, "AdaptiveHeight"), "Trigger"), "TextButton")
		sizing:set(world.engine.types.Enum.AutomaticSize.Y)
		expect(adaptive.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.Y)
		expect(adaptive.Size.X.Scale):toBe(1)
		expect(adaptive.Size.Y.Scale):toBe(0)
		expect(adaptive.Size.Y.Offset >= 44):toBe(true)
		world.stop()
	end)

	case("keeps plain picker segments native while retaining live description sources", function()
		local selected, description = Compose.cell("a"), Compose.cell("")
		local initial: { Navigation.PickerOption<string> } = { { value = "a", label = "Alpha" } }
		local options = Compose.cell(initial)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local pickerProps1: NavigationProps.SinglePickerSpec<string> = {
				style = "segmented",
				selected = selected,
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha" }),
					typed<<Navigation.PickerOption<string>>>({ value = "b", label = "Beta" }),
				},
			}
			local pickerProps2: NavigationProps.SinglePickerSpec<string> = {
				style = "segmented",
				selected = selected,
				options = {
					typed<<Navigation.PickerOption<string>>>({
						value = "a",
						label = "Alpha",
						description = description,
					}),
				},
			}
			local pickerProps3: NavigationProps.SinglePickerSpec<string> = {
				style = "segmented",
				selected = selected,
				options = options,
			}
			return Host.Frame {
				UI.Picker "Plain"(pickerProps1),
				UI.Picker "ReadableDescription"(pickerProps2),
				UI.Picker "ReadableOptions"(pickerProps3),
			}
		end)
		local plain = Nodes.as(find(find(world.screen, "Plain"), "a"), "TextButton")
		expect(plain.ClassName):toBe("TextButton")
		expect(plain.Text):toBe("Alpha")
		expect((find(plain, "Content"))):toBe(nil)
		expect((find(plain, "Description"))):toBe(nil)
		Nodes.fire(Nodes.as(find(find(world.screen, "Plain"), "b"), "TextButton").Activated)
		expect((selected:peek())):toBe("b")
		local described = Nodes.as(find(find(world.screen, "ReadableDescription"), "a"), "TextButton")
		description:set("Appeared")
		expect((find(find(world.screen, "ReadableDescription"), "a"))):toBe(described)
		expect(Nodes.as(find(described, "Description"), "TextLabel").Text):toBe("Appeared")
		expect(Nodes.as(find(described, "Description"), "TextLabel").Visible):toBe(true)
		description:set("")
		expect(Nodes.as(find(described, "Description"), "TextLabel").Visible):toBe(false)
		local replaced = Nodes.as(find(find(world.screen, "ReadableOptions"), "a"), "TextButton")
		options:set({ { value = "a", label = "Alpha updated", description = "Added later" } })
		expect((find(find(world.screen, "ReadableOptions"), "a"))):toBe(replaced)
		expect(Nodes.as(find(replaced, "Title"), "TextLabel").Text):toBe("Alpha updated")
		expect(Nodes.as(find(replaced, "Description"), "TextLabel").Text):toBe("Added later")
		expect((find(find(world.screen, "Plain"), "a"))):toBe(plain)
		world.stop()
	end)

	case("quarantines invalid paths and contains destination faults while preserving Back", function()
		local path, disposed = Compose.cell<<{ NavigationFixtures.NavigationEntry<unknown> }>>({}), 0
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
				path = path,
				root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
					content = function(): Instance
						return UI.Button "RootAction" { label = "Root" }
					end,
				}),
				destinations = {
					good = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
						content = function(): Instance
							return UI.Button "Good" { label = "Good" }
						end,
					}),
					bad = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
						content = function()
							Compose.cleanup(function()
								disposed += 1
							end)
							Host.Frame {}
							error("failed page")
						end,
					}),
				},
			}
			return UI.NavigationStack(controlProps)
		end)
		local root = Nodes.as(find(world.screen, "@root"), "Frame")
		expect(Nodes.as(find(root, "Destination"), "Frame").Position.Y.Offset):toBe(0)
		path:set({ { id = "good" } })
		local good = Nodes.as(find(world.screen, "Good"), "TextButton")
		path:set({ { id = "unknown" } })
		expect((find(world.screen, "Good"))):toBe(good)
		expect(Nodes.as(find(world.screen, "NavigationStack"), "Frame"):GetAttribute("FacetError") ~= nil):toBe(true)
		path:set({ { id = "bad" } })
		expect(find(world.screen, "DestinationError") ~= nil):toBe(true)
		expect(disposed):toBe(1)
		Nodes.fire(Nodes.as(find(find(world.screen, "bad"), "Back"), "TextButton").Activated)
		expect(#path:peek()):toBe(0)
		expect(find(world.screen, "RootAction") ~= nil):toBe(true)
		world.stop()
	end)

	case("routes nested Back through the focused native context before its parent", function()
		local outer, inner =
			Compose.cell<<{ NavigationFixtures.NavigationEntry<unknown> }>>({ { id = "child" } }),
			Compose.cell<<{ NavigationFixtures.NavigationEntry<unknown> }>>({ { id = "detail" } })
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
				path = outer,
				root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
					content = function(): Instance
						return UI.Button { label = "Root" }
					end,
				}),
				destinations = {
					child = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
						content = function(): Instance
							local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
								path = inner,
								root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
									content = function(): Instance
										return UI.Button { label = "Child root" }
									end,
								}),
								destinations = {
									detail = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
										content = function(): Instance
											return UI.Button "DeepAction" { label = "Deep" }
										end,
									}),
								},
							}
							return UI.NavigationStack "ChildStack"(controlProps)
						end,
					}),
				},
			}
			return UI.NavigationStack(controlProps)
		end)
		world.gui.SelectedObject = Nodes.as(find(world.screen, "DeepAction"), "TextButton")
		local winner
		for _, node in world.screen:GetDescendants() do
			local owner = if node.Name == "NavigationBack" then Nodes.as(node.Parent, "InputContext") else nil
			if
				owner
				and owner.Enabled
				and (not winner or owner.Priority > Nodes.as(winner.Parent, "InputContext").Priority)
			then
				winner = node
			end
		end
		expect(winner ~= nil):toBe(true)
		Nodes.fire(Nodes.as(winner, "InputAction").Pressed)
		expect(#inner:peek()):toBe(0)
		expect(#outer:peek()):toBe(1)
		world.stop()
	end)

	case("routes Back through separately created nested controls", function()
		local outer, inner =
			Compose.cell<<{ NavigationFixtures.NavigationEntry<unknown> }>>({ { id = "child" } }),
			Compose.cell<<{ NavigationFixtures.NavigationEntry<unknown> }>>({ { id = "detail" } })
		local world = setup(function(UI: FacetControls, _Host, engine, gui, runtime)
			local Child = controls(Compose, runtime, { types = engine.types, services = { GuiService = gui } })
			local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
				path = outer,
				root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
					content = function(): Instance
						return UI.Button { label = "Root" }
					end,
				}),
				destinations = {
					child = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
						content = function(): Instance
							local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
								path = inner,
								root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
									content = function(): Instance
										return UI.Button { label = "Child root" }
									end,
								}),
								destinations = {
									detail = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
										content = function(): Instance
											return UI.Button "DeepAction" { label = "Deep" }
										end,
									}),
								},
							}
							return Child.NavigationStack "ChildStack"(controlProps)
						end,
					}),
				},
			}
			return UI.NavigationStack(controlProps)
		end)
		world.gui.SelectedObject = Nodes.as(find(world.screen, "DeepAction"), "TextButton")
		local winner
		for _, node in world.screen:GetDescendants() do
			local owner = if node.Name == "NavigationBack" then Nodes.as(node.Parent, "InputContext") else nil
			if
				owner
				and owner.Enabled
				and (not winner or owner.Priority > Nodes.as(winner.Parent, "InputContext").Priority)
			then
				winner = node
			end
		end
		expect(winner ~= nil):toBe(true)
		Nodes.fire(Nodes.as(winner, "InputAction").Pressed)
		expect(#inner:peek()):toBe(0)
		expect(#outer:peek()):toBe(1)
		world.stop()
	end)

	case("keeps callouts nonmodal, fits their plate and observes nonconsuming tap away", function()
		local shown, retired, presses = Compose.cell(true), nil, 0
		local world = setup(function(UI: FacetControls, Host: RobloxHost, engine, gui)
			local anchor = UI.Button "Anchor" {
				label = "Anchor",
				onActivate = function()
					presses += 1
				end,
			}
			gui.SelectedObject = anchor
			return Host.Frame {
				anchor,
				UI.Callout {
					anchor = Nodes.as(anchor, "GuiObject"),
					isPresented = shown,
					onRetire = function(reason)
						retired = reason
					end,
					content = function(): Instance
						return UI.Button { label = "Tip" }
					end,
				},
			}
		end)
		local V = world.engine.types.Vector2
		world.engine.environment.poke(world.screen, "AbsoluteSize", V.new(320, 400))
		local anchor, panel =
			Nodes.as(find(world.screen, "Anchor"), "TextButton"), Nodes.as(find(world.screen, "CalloutPanel"), "Frame")
		world.engine.environment.poke(anchor, "AbsolutePosition", V.new(280, 20))
		world.engine.environment.poke(anchor, "AbsoluteSize", V.new(32, 44))
		world.engine.environment.poke(panel, "AbsoluteSize", V.new(280, 100))
		world.settle()
		expect((near((corner(panel)), 32))):toBe(true)
		expect(world.gui.SelectedObject):toBe(anchor)
		Nodes.fire(anchor.Activated)
		expect(presses):toBe(1)
		world.engine.environment.fire(
			world.input,
			"InputBegan",
			{ UserInputType = world.engine.types.Enum.UserInputType.MouseButton1, Position = V.new(10, 350) },
			true
		)
		expect(retired):toBe(nil)
		expect((find(world.screen, "CalloutPanel")) ~= nil):toBe(true)
		world.engine.environment.fire(
			world.input,
			"InputBegan",
			{ UserInputType = world.engine.types.Enum.UserInputType.MouseButton1, Position = V.new(10, 350) },
			false
		)
		expect(retired):toBe("tapAway")
		expect((shown:peek())):toBe(true)
		world.settle()
		expect((find(world.screen, "CalloutPanel"))):toBe(nil)
		world.stop()
	end)
end
