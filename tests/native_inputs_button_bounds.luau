--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")
local FixtureBridge = require("@verify/src/roblox/fixture-bridge")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local world = require("./native_inputs_fixtures").world
	local find = require("./native_inputs_fixtures").find
	local enabledAction = require("./native_inputs_fixtures").enabledAction
	local actionContext = require("./native_inputs_fixtures").actionContext
	local scenario = Cases.bdd(it, "native_inputs::native input controls::")

	scenario("bounds a described button to a reactive authored width", function()
		local width = Compose.cell(103)
		local node, stop, engine = world(function(UI: FacetControls, host)
			return UI.Button {
				label = "Boost Board",
				subtitle = "2 energy",
				Size = function(use)
					return host.types.UDim2.fromOffset(use(width), 0)
				end,
			}
		end)
		expect(node.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
		expect(node.Size.X.Offset):toBe(103)
		local content, captions = Nodes.as(find(node, "Content"), "Frame"), Nodes.as(find(node, "Captions"), "Frame")
		local title, description =
			Nodes.as(find(node, "Title"), "TextLabel"), Nodes.as(find(node, "Description"), "TextLabel")
		width:set(0)
		expect(node.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.XY)
		local children: { GuiObject } = { content, captions, title, description }
		for _, child in children do
			expect(child.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.XY)
			expect(child.Size.X.Scale):toBe(0)
		end
		expect(title.TextWrapped):toBe(false)
		expect(description.TextWrapped):toBe(false)
		expect(title.TextTruncate):toBe(engine.types.Enum.TextTruncate.None)
		expect(assert(captions:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(engine.types.Enum.UIFlexMode.None)
		width:set(120)
		expect(content.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
		expect(content.Size.X.Scale):toBe(1)
		expect(title.TextWrapped):toBe(true)
		expect(description.TextWrapped):toBe(true)
		expect(assert(captions:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(engine.types.Enum.UIFlexMode.Fill)
		stop()
	end)

	scenario("gives native dialog contexts ordered sink priority and live eligibility", function()
		local tracking: FixtureBridge.Tracking
		local firstEnabled = Compose.cell(false)
		local node, stop, engine = world(function(UI: FacetControls, _, runtime)
			return Facet.host(runtime).Frame({
				UI.Button "First" { dialogAction = "default", enabled = firstEnabled },
				UI.Button "Second" { dialogAction = "default" },
			})
		end, function(_, fixture)
			tracking = fixture.track()
			return {}
		end)
		local contexts: { VerifyRoblox.Object } = {}
		for _, instance in tracking.created do
			if instance.ClassName == "InputContext" then
				table.insert(contexts, instance)
			end
		end
		tracking.stop()
		expect(#contexts):toBe(2)
		local firstPriority, secondPriority =
			engine.environment.propertyOf(contexts[1], "Priority"),
			engine.environment.propertyOf(contexts[2], "Priority")
		assert(type(firstPriority) == "number" and type(secondPriority) == "number")
		expect(firstPriority > secondPriority):toBe(true)
		expect(engine.environment.propertyOf(contexts[1], "Sink")):toBe(true)
		expect(engine.environment.propertyOf(contexts[1], "Enabled")):toBe(false)
		expect(engine.environment.propertyOf(contexts[2], "Enabled")):toBe(true)
		firstEnabled:set(true)
		expect(engine.environment.propertyOf(contexts[1], "Enabled")):toBe(true)
		Nodes.as(find(node, "First"), "TextButton").Visible = false
		expect(engine.environment.propertyOf(contexts[1], "Enabled")):toBe(false)
		stop()
		expect(engine.environment.isAlive(contexts[1])):toBe(false)
	end)

	scenario("a held arrow repeats up to the bound and releases the axis at the bound", function()
		local value = Compose.cell(95)
		local gui: GuiService
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.SliderCellProps = { value = value, min = 0, max = 100, step = 1 }
			return UI.Slider(props)
		end, function(engine)
			gui = engine.new("GuiService")
			return { services = { GuiService = gui }, guiService = gui }
		end)
		gui.SelectedObject = node
		local increase = assert(enabledAction(assert(node.Parent), "IncreaseArrow"))
		increase:Fire(true)
		for _ = 1, 20 do
			engine.heartbeat:Fire(0.1)
		end
		expect((value:peek())):toBe(100)
		expect(actionContext(increase).Enabled):toBe(false)
		expect(increase:GetState()):toBe(false)
		increase:Fire(false)
		expect(actionContext(increase).Enabled):toBe(false)
		expect(actionContext(assert(enabledAction(assert(node.Parent), "DecreaseArrow"))).Enabled):toBe(true)
		value:set(99)
		expect(actionContext(increase).Enabled):toBe(true)
		expect(increase:GetState()):toBe(false)
		increase:Fire(true)
		expect((value:peek())):toBe(100)
		increase:Fire(false)
		stop()
	end)

	scenario("releases the axis at value bounds and rearms on focus return", function()
		local value = Compose.cell(4)
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.RatingCellProps = { value = value }
			return UI.Rating(props)
		end)
		expect((find(assert(node.Parent), "IncreaseArrow"))):toBe(nil)
		Nodes.fire(node.SelectionGained)
		local increase = Nodes.as(find(assert(node.Parent), "IncreaseArrow"), "InputAction")
		local decrease = Nodes.as(find(assert(node.Parent), "DecreaseArrow"), "InputAction")
		local bumper = Nodes.as(find(assert(node.Parent), "Increase"), "InputAction")
		expect(actionContext(increase).Enabled):toBe(true)
		increase:Fire(true)
		expect((value:peek())):toBe(5)
		expect(actionContext(increase).Enabled):toBe(false)
		expect(increase:GetState()):toBe(false)
		increase:Fire(false)
		expect(actionContext(increase).Enabled):toBe(false)
		expect(Nodes.as(bumper.Parent, "InputContext").Enabled):toBe(true)
		expect(actionContext(decrease).Enabled):toBe(true)
		decrease:Fire(true)
		expect((value:peek())):toBe(4)
		expect(actionContext(increase).Enabled):toBe(true)
		Nodes.fire(node.SelectionLost)
		expect(engine.environment.isAlive(increase)):toBe(false)
		expect((find(assert(node.Parent), "IncreaseArrow"))):toBe(nil)
		Nodes.fire(node.SelectionGained)
		local rearmed = Nodes.as(find(assert(node.Parent), "IncreaseArrow"), "InputAction")
		expect(rearmed ~= increase):toBe(true)
		expect(Nodes.as(rearmed.Parent, "InputContext").Enabled):toBe(true)
		rearmed:Fire(true)
		expect((value:peek())):toBe(5)
		stop()
	end)

	scenario("cancels slider pointer ownership on native gamepad handoff and reports bounded semantics", function()
		local value, input, commits = Compose.cell(0.5), nil, 0
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.SliderCellProps = {
				value = value,
				min = 0,
				max = 1,
				tapToPosition = false,
				onCommit = function()
					commits += 1
				end,
			}
			return UI.Slider(props)
		end, function(engine)
			input = engine.new("UserInputService")
			engine.environment.fakeOn(input, "GetLastInputType", function()
				return engine.types.Enum.UserInputType.MouseMovement
			end)
			return { services = { UserInputService = input } }
		end)
		local track, detector = Nodes.as(find(node, "Track"), "Frame"), Nodes.as(find(node, "Drag"), "UIDragDetector")
		engine.environment.poke(track, "AbsoluteSize", engine.types.Vector2.new(100, 44))
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(80, 0))
		expect((value:peek())):toBe(0.5)
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(80.4, 0))
		expect((value:peek())):toBeCloseTo(0.9, 1e-4)
		expect((node:GetAttribute("semanticValue"))):toBe("0.9 of 0 to 1")
		engine.environment.poke(
			VerifyRoblox.assertInstance(input),
			"PreferredInput",
			engine.types.Enum.PreferredInput.Gamepad
		)
		expect((value:peek())):toBe(0.5)
		Nodes.fire(detector.DragEnd)
		expect(commits):toBe(0)
		value:set(4)
		expect((node:GetAttribute("value"))):toBe(1)
		expect((node:GetAttribute("semanticValue"))):toBe("1 of 0 to 1")
		stop()
	end)

	scenario("ends a multiline edit when a native ancestor disables without late mutation", function()
		local value, commits = Compose.cell("line one\nline two"), 0
		local node, stop, engine = world(function(UI: FacetControls, _, runtime)
			return Facet.host(runtime).Frame({
				UI.TextInput "Editor" {
					value = value,
					multiline = true,
					onCommit = function()
						commits += 1
					end,
				},
			})
		end)
		local editor = Nodes.as(find(node, "Editor"), "TextBox")
		expect(editor.MultiLine):toBe(true)
		editor:CaptureFocus()
		editor.Text = "first\nsecond\n"
		expect((value:peek())):toBe("first\nsecond\n")
		Nodes.fire(editor.ReturnPressedFromOnScreenKeyboard)
		expect(commits):toBe(0)
		expect((editor:IsFocused())):toBe(true)
		node.Interactable = false
		expect((editor:IsFocused())):toBe(false)
		editor.Text = "late mutation"
		Nodes.fire(editor.FocusLost, true)
		expect((value:peek())):toBe("first\nsecond\n")
		expect(commits):toBe(0)
		node.Interactable = true
		editor:CaptureFocus()
		editor.Text = "accepted"
		editor:ReleaseFocus(false)
		expect(commits):toBe(1)
		stop()
	end)

	scenario("grows a multiline field from an unclamped measure of its wrapped text", function()
		local node, stop, engine = world(function(UI: FacetControls, _, runtime)
			return Facet.host(runtime).Frame({
				UI.TextInput "Notes" {
					value = Compose.cell("a\nb\n"),
					onChange = function() end,
					multiline = true,
				},
			})
		end)
		local field = Nodes.as(find(node, "Notes"), "TextBox")
		local measure = Nodes.as(find(field, "Measure"), "TextLabel")
		expect(measure ~= nil):toBe(true)
		expect((measure:IsA("TextLabel"))):toBe(true)
		expect(measure.TextTransparency):toBe(1)
		expect(measure.Text):toBe("a\nb\n ")
		expect(field.Size.Y.Offset):toBe(96)
		expect(measure.Visible):toBe(false)
		engine.environment.poke(measure, "TextBounds", engine.types.Vector2.new(280, 300))
		expect(field.Size.Y.Offset):toBe(316)
		stop()
	end)

	scenario("commits a touch edit when touch leaves with no keyboard and carries it otherwise", function()
		local value, reasons, input = Compose.cell("seed"), {}, nil
		local node, stop, engine = world(function(UI: FacetControls, _, runtime)
			return Facet.host(runtime).Frame({
				UI.TextInput "Name" {
					value = value,
					onCommit = function(_, reason)
						table.insert(reasons, reason)
					end,
				},
			})
		end, function(engine)
			input = engine.new("UserInputService")
			engine.environment.fakeOn(input, "GetLastInputType", function()
				return engine.types.Enum.UserInputType.MouseMovement
			end)
			engine.environment.fakeOn(input, "IsGamepadButtonDown", function()
				return false
			end)
			engine.environment.fakeOn(input, "GetNavigationGamepads", function()
				return {}
			end)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", true)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "KeyboardEnabled", false)
			engine.environment.fakeOn(input, "IsKeyDown", function()
				return false
			end)
			return { services = { UserInputService = input } }
		end)
		local field = Nodes.as(find(node, "Name"), "TextBox")
		field:CaptureFocus()
		field.Text = "hi"
		engine.environment.poke(VerifyRoblox.assertInstance(input), "GamepadEnabled", true)
		expect((field:IsFocused())):toBe(true)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "KeyboardEnabled", true)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", false)
		expect((field:IsFocused())):toBe(true)
		expect(#reasons):toBe(0)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", true)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "KeyboardEnabled", false)
		expect((field:IsFocused())):toBe(true)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", false)
		expect((field:IsFocused())):toBe(false)
		expect(reasons):toEqual({ "focusLost" })
		expect((value:peek())):toBe("hi")
		stop()
	end)

	scenario("retains native keyboard activation after first focus and gates it on live selection", function()
		local activated = 0
		local firstEnabled = Compose.cell(true)
		local node, stop, engine = world(function(UI: FacetControls, _, runtime)
			return Facet.host(runtime).Frame({
				UI.Button "First" {
					label = "First",
					enabled = firstEnabled,
					onActivate = function()
						activated += 1
					end,
				},
				UI.Button "Second" {
					label = "Second",
					onActivate = function()
						activated += 10
					end,
				},
			})
		end)
		local first, second = Nodes.as(find(node, "First"), "TextButton"), Nodes.as(find(node, "Second"), "TextButton")
		expect((find(assert(node.Parent), "Activate"))):toBe(nil)
		Nodes.fire(first.SelectionGained)
		local action = assert(enabledAction(assert(node.Parent), "Activate"))
		expect(action ~= nil):toBe(true)
		expect(actionContext(action).Parent):toBe(node.Parent)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(activated):toBe(1)
		Nodes.fire(first.SelectionLost)
		expect(engine.environment.isAlive(VerifyRoblox.assertInstance(action))):toBe(true)
		expect(actionContext(action).Enabled):toBe(false)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(activated):toBe(1)
		Nodes.fire(first.SelectionGained)
		expect((enabledAction(assert(node.Parent), "Activate"))):toBe(action)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(activated):toBe(2)
		first.Visible = false
		expect(actionContext(action).Enabled):toBe(false)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(activated):toBe(2)
		first.Visible = true
		firstEnabled:set(false)
		expect(actionContext(action).Enabled):toBe(false)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(activated):toBe(2)
		firstEnabled:set(true)
		expect((enabledAction(assert(node.Parent), "Activate"))):toBe(action)
		Nodes.fire(first.SelectionLost)
		Nodes.fire(second.SelectionGained)
		local secondAction = assert(enabledAction(assert(node.Parent), "Activate"))
		expect(secondAction ~= action):toBe(true)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(activated):toBe(2)
		engine.environment.fire(VerifyRoblox.assertInstance(secondAction), "Pressed")
		expect(activated):toBe(12)
		stop()
		expect(engine.environment.isAlive(VerifyRoblox.assertInstance(action))):toBe(false)
		expect(engine.environment.isAlive(VerifyRoblox.assertInstance(secondAction))):toBe(false)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		engine.environment.fire(VerifyRoblox.assertInstance(secondAction), "Pressed")
		expect(activated):toBe(12)
		expect((engineLib.connections(first.SelectionGained))):toBe(0)
	end)

	scenario("activates programmatically selected buttons through the native GuiService property", function()
		local gui: GuiService
		local firstCalls, secondCalls = 0, 0
		local node, stop, engine = world(function(UI: FacetControls, _, runtime)
			return Facet.host(runtime).Frame({
				UI.Button "First" {
					label = "First",
					onActivate = function()
						firstCalls += 1
					end,
				},
				UI.Button "Second" {
					label = "Second",
					onActivate = function()
						secondCalls += 1
					end,
				},
			})
		end, function(engine)
			gui = engine.new("GuiService")
			return { services = { GuiService = gui } }
		end)
		local first, second = Nodes.as(find(node, "First"), "TextButton"), Nodes.as(find(node, "Second"), "TextButton")
		expect((find(assert(node.Parent), "Activate"))):toBe(nil)
		gui.SelectedObject = first
		local action = assert(enabledAction(assert(node.Parent), "Activate"))
		expect(action ~= nil):toBe(true)
		expect(actionContext(action).Enabled):toBe(true)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(firstCalls):toBe(1)
		gui.SelectedObject = second
		expect(engine.environment.isAlive(VerifyRoblox.assertInstance(action))):toBe(true)
		expect(actionContext(action).Enabled):toBe(false)
		local secondAction = assert(enabledAction(assert(node.Parent), "Activate"))
		expect(secondAction ~= action):toBe(true)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		engine.environment.fire(VerifyRoblox.assertInstance(secondAction), "Pressed")
		expect(firstCalls):toBe(1)
		expect(secondCalls):toBe(1)
		gui.SelectedObject = nil
		expect((enabledAction(assert(node.Parent), "Activate"))):toBe(nil)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		engine.environment.fire(VerifyRoblox.assertInstance(secondAction), "Pressed")
		expect(firstCalls):toBe(1)
		expect(secondCalls):toBe(1)
		gui.SelectedObject = first
		expect((enabledAction(assert(node.Parent), "Activate"))):toBe(action)
		expect(actionContext(secondAction).Enabled):toBe(false)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(firstCalls):toBe(2)
		stop()
		expect(engine.environment.isAlive(VerifyRoblox.assertInstance(action))):toBe(false)
		expect(engine.environment.isAlive(VerifyRoblox.assertInstance(secondAction))):toBe(false)
		expect((engineLib.connections(gui:GetPropertyChangedSignal("SelectedObject")))):toBe(0)
	end)
end
