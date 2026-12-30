--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)

	local ComposeTypes = require("../src/vendor/compose/src/core")
	type Use = ComposeTypes.Use
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local context = require("../src/ui/context")
	local register = require("./lib/control_families").inputs
	local Facet = require("../src")
	local fixtureTheme = require("./native_inputs_fixtures").fixtureTheme
	local engineLib = require("./lib/native_engine")
	local world = require("./native_inputs_fixtures").world
	local find = require("./native_inputs_fixtures").find
	local scenario = Cases.bdd(it, "native_inputs::native input controls::")

	scenario("owns busy animation only while visible and suppresses busy activation", function()
		local busy, actions = Compose.cell(false), 0
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button {
				label = "Loading",
				busy = busy,
				onActivate = function()
					actions += 1
				end,
			}
		end)
		expect((find(node, "Busy"))):toBe(nil)
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
		for _ = 1, 3 do
			busy:set(true)
			expect(find(node, "Busy") ~= nil):toBe(true)
			expect((engineLib.connections(engine.heartbeat))):toBe(1)
			Nodes.fire(Nodes.as(node, "TextButton").Activated)
			expect(node.Selectable):toBe(false)
			busy:set(false)
			expect((find(node, "Busy"))):toBe(nil)
			expect((engineLib.connections(engine.heartbeat))):toBe(0)
		end
		expect(actions):toBe(0)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(actions):toBe(1)
		stop()
	end)

	scenario("keeps pop and rejection scales below stable layout slots", function()
		local invalid = Compose.cell(false)
		local gui: GuiService
		local node, stop, engine = world(function(UI: FacetControls, engine, runtime)
			local Host = Facet.host(runtime)
			return Host.Frame {
				UI.Button "Pop" { label = "Pop", pop = true, onActivate = function() end },
				UI.TextInput "Field" { value = Compose.cell("abc"), invalid = invalid },
			}
		end, function(engine)
			gui = engine.new("GuiService")
			return { services = { GuiService = gui } }
		end)
		local button, field = Nodes.as(find(node, "Pop"), "TextButton"), Nodes.as(find(node, "Field"), "TextBox")
		engine.environment.poke(button, "AbsoluteSize", engine.types.Vector2.new(80, 44))
		engine.environment.poke(field, "AbsoluteSize", engine.types.Vector2.new(120, 44))
		local beforeButton, beforeField = button.Size, field.Size
		gui.SelectedObject = button
		Nodes.fire(button.Activated)
		invalid:set(true)
		engine.heartbeat:Fire(0.08)
		expect(button:FindFirstChildWhichIsA("UIScale")):toBe(nil)
		expect(field:FindFirstChildWhichIsA("UIScale")):toBe(nil)
		expect(
			Nodes.as(Nodes.as(find(button, "FeedbackPaint"), "TextLabel"):FindFirstChild("Pop"), "UIScale").Scale > 1
		):toBe(true)
		expect(
			Nodes.as(Nodes.as(find(field, "FeedbackPaint"), "TextLabel"):FindFirstChild("ValidationPulse"), "UIScale").Scale
				< 1
		):toBe(true)
		expect(button.Size):toBe(engine.types.UDim2.fromOffset(80, 44))
		expect(field.Size):toBe(engine.types.UDim2.fromOffset(120, 44))
		gui.SelectedObject = nil
		engine.heartbeat:Fire(1)
		expect(gui.SelectedObject):toBe(nil)
		expect(button.Size):toBe(beforeButton)
		expect(field.Size):toBe(beforeField)
		stop()
		expect(engineLib.connections(engine.heartbeat)):toBe(0)
	end)

	scenario("styles pop feedback paint with the control's tags while it moves", function()
		local node, stop, engine = world(function(UI: FacetControls, engine, runtime)
			local Host = Facet.host(runtime)
			return Host.Frame {
				UI.Button "Pop" { label = "Pop", pop = true, onActivate = function() end },
			}
		end)
		local button = Nodes.as(find(node, "Pop"), "TextButton")
		engine.environment.poke(button, "AbsoluteSize", engine.types.Vector2.new(80, 44))
		button:AddTag("game-round")
		local paint = Nodes.as(find(button, "FeedbackPaint"), "TextLabel")
		expect(paint:HasTag("facet-button")):toBe(false)
		Nodes.fire(button.Activated)
		engine.heartbeat:Fire(0.06)
		engine.heartbeat:Fire(0.02)
		expect(Nodes.as(paint:FindFirstChild("Pop"), "UIScale").Scale > 1):toBe(true)
		local function sorted(tags: { string }): string
			table.sort(tags)
			return table.concat(tags, ",")
		end
		expect(sorted(paint:GetTags())):toBe(sorted(button:GetTags()))
		expect(paint:HasTag("game-round")):toBe(true)
		button:RemoveTag("game-round")
		engine.heartbeat:Fire(0.02)
		expect(paint:HasTag("game-round")):toBe(false)
		engine.heartbeat:Fire(1)
		expect(paint.Visible):toBe(false)
		expect(#paint:GetTags()):toBe(0)
		stop()
	end)

	scenario("restarts Compose pop feedback and obeys live reduced motion", function()
		local reduced = Compose.cell(false)
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button { label = "Pop", pop = true, onActivate = function() end }
		end, function()
			return {
				motionLevel = (Compose.formula(function(use: Use): "normal" | "limited" | "none"
					return if use(reduced) then "none" else "normal"
				end)),
			}
		end)
		local scale = Nodes.as(find(node, "Pop"), "UIScale")
		expect(scale.Scale):toBe(1)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		engine.heartbeat:Fire(0.1)
		expect(scale.Scale > 1):toBe(true)
		local current = scale.Scale
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(scale.Scale):toBeCloseTo(current, 1e-4)
		reduced:set(true)
		expect(scale.Scale):toBe(1)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		engine.heartbeat:Fire(1)
		expect(scale.Scale):toBe(1)
		stop()
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
	end)

	scenario("recovers an automatic compact caption when its parent width returns", function()
		local node, stop, engine = world(function(UI: FacetControls, engine, runtime)
			return Facet.host(runtime).Frame {
				Name = "Row",
				UI.Button "Sort" { label = "Sorting", compactLabel = "Srt" },
			}
		end)
		local sort = Nodes.as(find(node, "Sort"), "TextButton")
		local measure = Nodes.as(find(sort, "FullLabelMeasure"), "TextLabel")
		engine.environment.poke(measure, "TextBounds", engine.types.Vector2.new(45, 18))
		engine.environment.poke(sort, "AbsoluteSize", engine.types.Vector2.new(43, 44))
		for _ = 1, 3 do
			engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(60, 44))
			expect(sort.Text):toBe("Srt")
			engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(300, 44))
			expect(sort.Text):toBe("Sorting")
			expect(sort.AbsoluteSize.X):toBe(43)
		end
		stop()
	end)

	scenario("chooses compact button text from native measurements and restores the full caption", function()
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button { label = "Continue to checkout", compactLabel = "Continue" }
		end)
		local measure = Nodes.as(find(node, "FullLabelMeasure"), "TextLabel")
		engine.environment.poke(assert(node.Parent), "AbsoluteSize", engine.types.Vector2.zero)
		engine.environment.poke(measure, "TextBounds", engine.types.Vector2.new(180, 20))
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(110, 44))
		expect(Nodes.as(node, "TextButton").Text):toBe("Continue")
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(240, 44))
		expect(Nodes.as(node, "TextButton").Text):toBe("Continue to checkout")
		stop()
	end)

	it("compact captions resolve width and glyph bounds once framed observations publish", function(_own, t)
		local engine = engineLib.new()
		local runtime = Roblox.createRuntime(engine)
		local ctx = context(Compose, runtime, { types = engine.types })
		local UI = require("./lib/control_families").blank()
		local size = Compose.cell(engine.types.Vector2.zero)
		local bounds = Compose.cell(engine.types.Vector2.zero)
		ctx.observe.AbsoluteSize = function()
			return size
		end
		ctx.observe.TextBounds = function()
			return bounds
		end
		register(ctx, UI)
		local button: TextButton? = nil
		local stop = runtime.mount(function()
			button = UI.Button {
				label = "Continue to checkout",
				compactLabel = "Continue",
				Size = engine.types.UDim2.fromOffset(110, 44),
				AutomaticSize = engine.types.Enum.AutomaticSize.None,
			}
			return button
		end, engine.new("ScreenGui"))
		local node = assert(button)
		local measure = assert(node:FindFirstChild("FullLabelMeasure"))
		local glyphs = measure
		local box = node
		local function publish(width: number, label: number)
			local wide, measured = engine.types.Vector2.new(width, 44), engine.types.Vector2.new(label, 20)
			engine.environment.poke(VerifyRoblox.assertInstance(glyphs), "TextBounds", measured)
			engine.environment.poke(VerifyRoblox.assertInstance(box), "AbsoluteSize", wide)
			size:set(wide)
			bounds:set(measured)
		end
		publish(110, 180)
		t:expect(node.Text):toBe("Continue")
		engine.environment.poke(VerifyRoblox.assertInstance(box), "AbsoluteSize", engine.types.Vector2.new(240, 44))
		t:expect(node.Text):toBe("Continue")
		publish(240, 180)
		t:expect(node.Text):toBe("Continue to checkout")
		publish(240, 300)
		t:expect(node.Text):toBe("Continue")
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)

	scenario("deduplicates shortcut/default bindings and yields shortcuts during native text editing", function()
		local editing, actions = false, 0
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button {
				label = "Default",
				shortcut = { keyCode = "Return" },
				dialogAction = "default",
				onActivate = function()
					actions += 1
				end,
			}
		end, function(engine)
			local input = engine.new("UserInputService")
			engine.environment.fakeOn(input, "GetLastInputType", function()
				return engine.types.Enum.UserInputType.MouseMovement
			end)
			engine.environment.fakeOn(input, "IsGamepadButtonDown", function()
				return false
			end)
			engine.environment.fakeOn(input, "IsKeyDown", function()
				return false
			end)
			engine.environment.fakeOn(input, "GetNavigationGamepads", function()
				return {}
			end)
			engine.environment.fakeOn(input, "GetFocusedTextBox", function()
				return if editing then {} else nil
			end)
			return {
				services = {
					UserInputService = input,
				},
			}
		end)
		local action = Nodes.as(find(assert(node.Parent), "Shortcut"), "InputAction")
		expect(#action:GetChildren()):toBe(1)
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(actions):toBe(1)
		editing = true
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(actions):toBe(1)
		stop()
		expect((engineLib.connections(action.Pressed))):toBe(0)
	end)

	scenario("binds one shortcut action to the key and the dialog button and activates once per press", function()
		local actions = 0
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button {
				label = "Close",
				shortcut = { keyCode = "K" },
				dialogAction = "cancel",
				onActivate = function()
					actions += 1
				end,
			}
		end)
		local action = Nodes.as(find(assert(node.Parent), "Shortcut"), "InputAction")
		local keys = {}
		for _, binding in action:GetChildren() do
			table.insert(keys, Nodes.as(binding, "InputBinding").KeyCode.Name)
		end
		table.sort(keys)
		expect((table.concat(keys, ","))):toBe("ButtonB,K")
		engine.environment.fire(VerifyRoblox.assertInstance(action), "Pressed")
		expect(actions):toBe(1)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(actions):toBe(2)
		stop()
	end)

	scenario("clamps a fixed-size button's icon to its content box and never to zero", function()
		local node, stop, engine = world(function(UI: FacetControls, host, runtime)
			return Facet.host(runtime).Frame({
				UI.Button "Tight" {
					icon = "rbxassetid://1",
					Size = host.types.UDim2.fromOffset(20, 20),
					AutomaticSize = host.types.Enum.AutomaticSize.None,
				},
				UI.Button "Free" { icon = "rbxassetid://1", label = "Free" },
			})
		end)
		local tight = Nodes.as(find(node, "Tight"), "TextButton")
		local content = Nodes.as(find(tight, "Content"), "Frame")
		local glyph = Nodes.as(find(tight, "LeadingIcon"), "ImageLabel")
		local limit = assert(glyph:FindFirstChildWhichIsA("UISizeConstraint"))
		expect(limit ~= nil):toBe(true)
		local aspect = assert(glyph:FindFirstChildWhichIsA("UIAspectRatioConstraint"))
		expect(aspect.AspectRatio):toBe(1)
		expect(aspect.AspectType):toBe(engine.types.Enum.AspectType.ScaleWithParentSize)
		engine.environment.poke(content, "AbsoluteSize", engine.types.Vector2.new(4, 6))
		expect(limit.MinSize.X):toBe(1)
		expect(limit.MinSize.Y):toBe(1)
		engine.environment.poke(content, "AbsoluteSize", engine.types.Vector2.new(0, 0))
		expect(limit.MinSize.X):toBe(1)
		expect(content.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.None)
		expect(
			(
				Nodes.as(find(Nodes.as(find(node, "Free"), "TextButton"), "LeadingIcon"), "ImageLabel")
					:FindFirstChildWhichIsA("UISizeConstraint")
			)
		):toBe(nil)
		stop()
	end)

	scenario("reserves nonzero icon content inside theme insets", function()
		local node, stop, engine = world(function(UI: FacetControls, host)
			return UI.Button "Tight" {
				icon = "rbxassetid://1",
				Size = host.types.UDim2.fromOffset(20, 20),
				AutomaticSize = host.types.Enum.AutomaticSize.None,
			}
		end, function()
			return {
				theme = fixtureTheme({
					identity = { id = "native-input-fixture" },
					chrome = {
						control = {
							kind = "native",
							contentInsets = { left = 12, right = 13, top = 14, bottom = 15 },
						},
					},
				}),
			}
		end)
		local floor = Nodes.as(node:FindFirstChild("ContentFloor"), "UISizeConstraint")
		expect(floor.MinSize):toBe(engine.types.Vector2.new(26, 30))
		stop()
	end)

	scenario("blocks background held repeats when a Compose-owned modal becomes active", function()
		local actions = 0
		local node, stop, engine, runtime, ctx = world(function(UI: FacetControls)
			return UI.Button {
				label = "Repeat",
				repeatInterval = 0.1,
				onActivate = function()
					actions += 1
				end,
			}
		end)
		Nodes.fire(node.InputBegan, {
			UserInputType = engine.types.Enum.UserInputType.MouseButton1,
			KeyCode = engine.types.Enum.KeyCode:FromValue(0),
		})
		engine.heartbeat:Fire(0.4)
		expect(actions):toBe(1)
		local modal = engine.new("Frame")
		modal.Parent = node.Parent
		ctx.modalScopes:set({ modal })
		engine.heartbeat:Fire(0.4)
		expect(actions):toBe(1)
		ctx.modalScopes:set({})
		engine.heartbeat:Fire(0.4)
		expect(actions):toBe(1)
		stop()
		runtime:dispose()
	end)

	scenario("taps a selected level back to zero and scrubs against the visible marks", function()
		local value = Compose.cell(1)
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.LevelPickerCellProps = { value = value, count = 3, allowZero = true }
			return UI.LevelPicker(props)
		end)
		local V = engine.types.Vector2
		engine.environment.poke(node, "AbsolutePosition", V.new(709, 0))
		engine.environment.poke(node, "AbsoluteSize", V.new(156, 44))
		local marks = Nodes.as(find(node, "Marks"), "Frame")
		engine.environment.poke(marks, "AbsolutePosition", V.new(755, 0))
		engine.environment.poke(marks, "AbsoluteSize", V.new(64, 20))
		local detector = Nodes.as(find(node, "Scrub"), "UIDragDetector")
		Nodes.fire(detector.DragStart, V.new(765, 0))
		Nodes.fire(detector.DragEnd, V.new(765, 0))
		Nodes.fire(Nodes.as(node, "TextButton").Activated, { Position = engine.types.Vector3.new(765, 0, 0) })
		expect(value:peek()):toBe(0)
		for i, x in { 765, 787, 809 } do
			Nodes.fire(detector.DragStart, V.new(x, 0))
			expect(value:peek()):toBe(i)
			Nodes.fire(detector.DragContinue, V.new(810, 0))
			Nodes.fire(detector.DragEnd, V.new(809, 0))
			expect(value:peek()):toBe(3)
		end
		stop()
	end)

	scenario("keeps level marks inert with one focus target and a cancellable native scrub", function()
		local value = Compose.cell(2)
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.LevelPickerCellProps = { value = value, count = 5 }
			return UI.LevelPicker(props)
		end)
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(100, 44))
		local selectable = if node.Selectable then 1 else 0
		for _, child in node:GetDescendants() do
			if child:IsA("GuiObject") and child.Selectable then
				selectable += 1
			end
		end
		expect(selectable):toBe(1)
		expect(Nodes.as(find(node, "Level3"), "Frame").ClassName):toBe("Frame")
		expect((find(assert(node.Parent), "FacetIncrease"))):toBe(nil)
		Nodes.fire(node.SelectionGained)
		expect(Nodes.as(find(assert(node.Parent), "FacetIncrease"), "InputContext").Enabled):toBe(true)
		Nodes.fire(Nodes.as(find(node, "Scrub"), "UIDragDetector").DragStart, engine.types.Vector2.new(90, 0))
		expect((value:peek())):toBe(5)
		Nodes.fire(Nodes.as(find(node, "Scrub"), "UIDragDetector").DragContinue, engine.types.Vector2.new(10, 0))
		expect((value:peek())):toBe(1)
		Nodes.fire(Nodes.as(find(assert(node.Parent), "Cancel"), "InputAction").Pressed)
		expect((value:peek())):toBe(2)
		stop()
	end)
end
