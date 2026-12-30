--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local ComposeTypes = require("../src/vendor/compose/src/core")
	type Use = ComposeTypes.Use
	local engineLib = require("./lib/native_engine")
	local Compose = require("./native_layout_fixtures").Compose
	local build = require("./native_layout_fixtures").build
	local scenario = Cases.bdd(it, "native_layout::native text layout::")

	scenario("owns a glyph floor only while text can grow without wrapping or truncation", function()
		local root, engine, stop = build(nil, function(UI)
			return UI.Text {
				text = "Inventory",
				wrap = true,
				AutomaticSize = engineLib.types.Enum.AutomaticSize.XY,
			}
		end)
		expect(root:FindFirstChild("TextBoundsFloor")):toBe(nil)
		expect(root:FindFirstChild("TextBoundsUnit")):toBe(nil)
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(80, 20))
		Nodes.as(root, "TextLabel").TextWrapped = false
		expect(Nodes.as(root:FindFirstChild("TextBoundsFloor"), "UISizeConstraint").MinSize):toBe(
			engine.types.Vector2.new(80, 20)
		)
		Nodes.as(root, "TextLabel").TextTruncate = engine.types.Enum.TextTruncate.AtEnd
		expect(root:FindFirstChild("TextBoundsFloor")):toBe(nil)
		expect(root:FindFirstChild("TextBoundsUnit")):toBe(nil)
		Nodes.as(root, "TextLabel").TextTruncate = engine.types.Enum.TextTruncate.None
		expect(Nodes.as(root:FindFirstChild("TextBoundsFloor"), "UISizeConstraint").MinSize):toBe(
			engine.types.Vector2.new(80, 20)
		)
		stop()
		expect(engine.census().connections):toBe(0)
	end)

	scenario("defers fixed text layout resources until native automatic sizing starts", function()
		local mode = Compose.cell(engineLib.types.Enum.AutomaticSize.None)
		local root, engine, stop = build(nil, function(UI)
			return UI.Text {
				text = "Player",
				Size = engineLib.types.UDim2.fromOffset(160, 40),
				AutomaticSize = mode,
			}
		end)
		expect(root:FindFirstChild("TextBoundsFloor")):toBe(nil)
		expect(root:FindFirstChild("TextBoundsUnit")):toBe(nil)
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(60, 20))
		mode:set(engine.types.Enum.AutomaticSize.XY)
		local floor = Nodes.as(root:FindFirstChild("TextBoundsFloor"), "UISizeConstraint")
		expect(floor ~= nil):toBe(true)
		expect(floor.MinSize):toBe(engine.types.Vector2.new(60, 20))
		mode:set(engine.types.Enum.AutomaticSize.None)
		mode:set(engine.types.Enum.AutomaticSize.XY)
		expect(root:FindFirstChild("TextBoundsFloor")):toBe(floor)
		stop()
		expect(engine.census().connections):toBe(0)
	end)

	scenario("keeps the Slider readout reservation across drag values", function()
		local value = Compose.cell(0)
		local root, engine, stop = build(nil, function(UI)
			local slider: Facet.SliderCellProps = { value = value, min = 0, max = 100 }
			return UI.Slider(slider)
		end)
		local label = Nodes.as(root:FindFirstChild("Value", true), "TextLabel")
		local floor = Nodes.as(label:FindFirstChild("TextBoundsFloor"), "UISizeConstraint")
		for _, sample in { { 0, 8 }, { 50, 16 }, { 55.08, 36 }, { 100, 24 } } do
			value:set(sample[1])
			engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(sample[2], 16))
			expect(floor.MaxSize.X):toBe(44)
		end
		label.Size = engine.types.UDim2.fromOffset(60, 0)
		expect(floor.MaxSize.X):toBe(60)
		label.Size = engine.types.UDim2.new(1, 0, 0, 0)
		expect(floor.MaxSize.X):toBe(math.huge)
		stop()
	end)

	scenario("keeps the Stepper readout reservation when a digit is added", function()
		local value = Compose.cell(9)
		local root, engine, stop = build(nil, function(UI)
			local stepper: Facet.StepperCellProps = { value = value, max = 100 }
			return UI.Stepper(stepper)
		end)
		local label = Nodes.as(root:FindFirstChild("Value", true), "TextLabel")
		local floor = Nodes.as(label:FindFirstChild("TextBoundsFloor"), "UISizeConstraint")
		engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(8, 16))
		expect(floor.MaxSize.X):toBe(40)
		value:set(10)
		engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(13, 16))
		expect(floor.MaxSize.X):toBe(40)
		stop()
	end)

	scenario("holds a counting Text at its widest and fits it again when its length changes", function()
		local text = Compose.cell("1,000,000")
		local root, engine, stop = build(nil, function(UI)
			return UI.Text { text = text }
		end)
		local floor = Nodes.as(root:FindFirstChild("TextBoundsFloor"), "UISizeConstraint")
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(100, 20))
		expect(floor.MinSize.X):toBe(100)
		text:set("1,000,001")
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(96, 20))
		expect(floor.MinSize.X):toBe(100)
		text:set("12")
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(14, 20))
		expect(floor.MinSize.X):toBe(14)
		text:set("19")
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(13, 20))
		expect(floor.MinSize.X):toBe(14)
		stop()
	end)

	scenario("grows both ShortcutHint axes with a taller painted key", function()
		local root, engine, stop = build(nil, function(UI)
			local hint: Facet.ShortcutHintKeysProps = { keys = { { "K" } } }
			return UI.ShortcutHint(hint)
		end)
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(6, 12))
		local before = root.Size.Y.Offset
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(13, 26))
		expect(root.Size.Y.Offset > before):toBe(true)
		expect(root.Size.X.Offset):toBe(root.Size.Y.Offset)
		expect(root.Size.Y.Offset >= 34):toBe(true)
		expect(root.Size.Y.Offset < 44):toBe(true)
		engine.environment.poke(
			assert(root:FindFirstChild("TextBoundsUnit")),
			"AbsoluteSize",
			engine.types.Vector2.new(50, 0.5)
		)
		engine.environment.poke(
			assert(root:FindFirstChild("CapUnit")),
			"AbsoluteSize",
			engine.types.Vector2.new(50, 0.5)
		)
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(6.5, 13))
		expect(root.Size.Y.Offset):toBe(34)
		stop()
	end)

	scenario("keeps a ShortcutHint square while allowing a longer chord", function()
		local root, engine, stop = build(nil, function(UI)
			local hint: Facet.ShortcutHintKeysProps = { keys = { { "K" } } }
			return UI.ShortcutHint(hint)
		end)
		local floor = Nodes.as(root:FindFirstChild("TextBoundsFloor"), "UISizeConstraint")
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(6, 12))
		expect(floor.MaxSize):toBe(engine.types.Vector2.new(root.Size.X.Offset, root.Size.Y.Offset))
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(60, 26))
		expect(floor.MaxSize.X):toBe(60)
		expect(floor.MaxSize.Y):toBe(math.max(26, root.Size.Y.Offset))
		local padding = assert(root:FindFirstChildWhichIsA("UIPadding"))
		padding.PaddingLeft = engine.types.UDim.new(0, 8)
		padding.PaddingRight = engine.types.UDim.new(0, 8)
		expect(floor.MaxSize.X):toBe(76)
		padding.PaddingRight = engine.types.UDim.new(0, 12)
		expect(floor.MaxSize.X):toBe(80)
		stop()
	end)

	scenario("yields the automatic glyph floor to a later wrapping constraint", function()
		local root, engine, stop = build(nil, function(UI)
			return UI.Text { text = "A long label" }
		end)
		engine.environment.poke(root, "TextBounds", engine.types.Vector2.new(300, 18))
		expect(Nodes.as(root:FindFirstChild("TextBoundsFloor"), "UISizeConstraint").MinSize.X):toBe(300)
		local cap = engine.new("UISizeConstraint")
		cap.MaxSize = engine.types.Vector2.new(100, math.huge)
		cap.Parent = root
		Nodes.as(root, "TextLabel").TextWrapped = true
		expect(root:FindFirstChild("TextBoundsFloor")):toBeNil()
		expect(root:FindFirstChildWhichIsA("UISizeConstraint")):toBe(cap)
		expect(cap.MaxSize.X):toBe(100)
		stop()
	end)

	scenario("reflows a late clipped automatic box after styled metrics have settled", function()
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local UI = Facet.controls(runtime, {
			types = engine.types,
			services = { RunService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService") },
		})
		local stop, result = Nodes.mount(runtime, function()
			return UI.Text "Value" { text = "50%" }
		end, engine.new("ScreenGui"), "TextLabel")
		local label = assert(result)
		engine.heartbeat:Fire(1 / 60)
		expect(engineLib.connections(engine.heartbeat)):toBe(0)
		local pulse = 0
		engine.onWrite(function(node, property, value)
			if node == label and property == "AutomaticSize" and value == engine.types.Enum.AutomaticSize.XY then
				pulse += 1
				engine.environment.poke(label, "AbsoluteSize", label.TextBounds)
			end
		end)
		engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(44, 12))
		engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(15, 13))
		expect(pulse):toBe(0)
		engine.heartbeat:Fire(1 / 60)
		expect(pulse):toBe(1)
		expect(label.AbsoluteSize.Y):toBe(13)
		expect(engineLib.connections(engine.heartbeat)):toBe(0)
		engine.heartbeat:Fire(1 / 60)
		expect(pulse):toBe(1)
		engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(44, 12))
		stop()
		runtime:dispose()
		engine.heartbeat:Fire(1 / 60)
		expect(pulse):toBe(1)
		expect(engineLib.connections(engine.heartbeat)):toBe(0)
	end)

	scenario(
		"leaves the first layout to the engine and reflows styled metric changes without local font overrides",
		function()
			local engine = engineLib.new()
			local points = 13
			local face = engine.types.Font.new("rbxasset://fonts/families/BuilderSans.json")
			engine.environment.onCreate(function(node)
				if node:IsA("TextLabel") then
					engine.environment.fakeOn(
						Nodes.as(node, "TextLabel"),
						"GetStyled",
						function(self: TextLabel, property: string): unknown
							if property == "FontFace" then
								return face
							elseif property == "TextSize" then
								return points
							end
							return Nodes.double(self)[property]
						end
					)
				end
			end)
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local UI = Facet.controls(runtime, {
				types = engine.types,
				services = { RunService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService") },
			})
			local nativeMetrics = {}
			engine.onWrite(function(node, property, value)
				if
					node.Name == "Summary"
					and property == "AutomaticSize"
					and value == engine.types.Enum.AutomaticSize.XY
				then
					table.insert(
						nativeMetrics,
						{ Nodes.as(node, "TextLabel").FontFace, Nodes.as(node, "TextLabel").TextSize }
					)
				end
			end)
			local stop, result = Nodes.mount(runtime, function()
				return UI.Text "Summary" { text = "Page 1 of 3" }
			end, engine.new("ScreenGui"), "TextLabel")
			local root = result
			local initialFace, initialSize = root.FontFace, root.TextSize
			local mounted = #nativeMetrics
			engine.heartbeat:Fire(1 / 60)
			expect(nativeMetrics):toHaveLength(mounted)
			expect(root.FontFace):toBe(initialFace)
			expect(root.TextSize):toBe(initialSize)
			points = 17
			Nodes.fire(root.StyledPropertiesChanged)
			engine.heartbeat:Fire(1 / 60)
			expect(nativeMetrics[#nativeMetrics][1]):toBe(face)
			expect(nativeMetrics[#nativeMetrics][2]):toBe(17)
			expect(root.TextSize):toBe(initialSize)
			expect(engineLib.connections(engine.heartbeat)):toBe(0)
			points = 19
			Nodes.fire(root.StyledPropertiesChanged)
			stop()
			runtime:dispose()
			local count = #nativeMetrics
			engine.heartbeat:Fire(1 / 60)
			expect(nativeMetrics):toHaveLength(count)
			expect(engineLib.connections(engine.heartbeat)):toBe(0)
		end
	)

	scenario("measures wrapped automatic-height text again with the styled size when its text changes", function()
		local points = 16
		local Enum, UDim2, Vector2 = engineLib.types.Enum, engineLib.types.UDim2, engineLib.types.Vector2
		local measured = {}
		local line = Compose.cell("Short.")
		local label, engine, stop = build(nil, function(UI)
			return UI.Text "Line" {
				text = line,
				wrap = true,
				Size = UDim2.fromOffset(168, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}
		end, {
			getStyled = function(node, property)
				if property == "TextSize" and node.ClassName == "TextLabel" then
					return points
				end
				return Nodes.double(node)[property]
			end,
		})
		engine.onWrite(function(node, property, value)
			if node.Name == "Line" and property == "AutomaticSize" and value == Enum.AutomaticSize.Y then
				table.insert(measured, Nodes.as(node, "TextLabel").TextSize)
			end
		end)
		line:set("Short, then longer.")
		engine.heartbeat:Fire(1 / 60)
		local settled = #measured
		expect(settled > 0):toBe(true)
		expect(measured[settled]):toBe(16)
		line:set("I tuned half these karts.  Including yours.  Drive it well.")
		engine.heartbeat:Fire(1 / 60)
		expect(#measured > settled):toBe(true)
		expect(measured[#measured]):toBe(16)
		expect(Nodes.as(label, "TextLabel").TextSize == 16):toBe(false)
		engine.environment.poke(label, "AbsoluteSize", Vector2.new(168, 19))
		local before = #measured
		engine.environment.poke(label, "TextBounds", Vector2.new(160, 38))
		engine.heartbeat:Fire(1 / 60)
		expect(#measured > before):toBe(true)
		stop()
		expect(engineLib.connections(engine.heartbeat)):toBe(0)
	end)

	scenario("keeps the line limit of a styled size when the text is laid out again", function()
		local Enum, UDim2 = engineLib.types.Enum, engineLib.types.UDim2
		local line = Compose.cell("Short.")
		local label, engine, stop = build(nil, function(UI)
			return UI.Text "Line" {
				text = line,
				wrap = true,
				lines = 2,
				Size = UDim2.fromOffset(168, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}
		end, {
			getStyled = function(node, property)
				if property == "TextSize" and node.ClassName == "TextLabel" then
					return 16
				end
				return Nodes.double(node)[property]
			end,
		})
		local writes = 0
		engine.onWrite(function(node, property)
			if node.Name == "Line" and property == "TextSize" then
				writes += 1
			end
		end)
		local clamp = Nodes.as(label:FindFirstChild("LineClamp"), "UISizeConstraint")
		local limit = clamp.MaxSize.Y
		expect(limit >= 32):toBe(true)
		line:set("Short, then longer.")
		engine.heartbeat:Fire(1 / 60)
		expect(writes > 0):toBe(true)
		expect(Nodes.as(label, "TextLabel").TextSize == 16):toBe(false)
		expect(clamp.MaxSize.Y):toBe(limit)
		stop()
	end)

	scenario("floors a wrapped automatic-height text at the height of its styled lines", function()
		local Enum, UDim2, Vector2 = engineLib.types.Enum, engineLib.types.UDim2, engineLib.types.Vector2
		local asked: { number } = {}
		local lines = 3
		local textService = {
			GetTextBoundsAsync = function(_, params: { Width: number, Size: number }): Vector2
				table.insert(asked, params.Width)
				return Vector2.new(params.Width, lines * params.Size)
			end,
		}
		local line = Compose.cell("Use your Soda Rocket: tap ITEM")
		local label, engine, stop = build({ services = { TextService = textService } }, function(UI)
			return UI.Text "Line" {
				text = line,
				wrap = true,
				Size = UDim2.fromOffset(300, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}
		end, {
			getStyled = function(node, property)
				return Nodes.double(node)[property]
			end,
		})
		engine.environment.poke(label, "AbsoluteSize", Vector2.new(300, 27))
		local floor = Nodes.as(label:FindFirstChild("TextBoundsFloor"), "UISizeConstraint")
		expect(#asked > 0):toBe(true)
		expect(asked[#asked]):toBe(300)
		for _, sample in { { 1, 2, 1 }, { 2, 1.25, 2.25 }, { 3, 2, 5 } } do
			lines = sample[1]
			Nodes.as(label, "TextLabel").LineHeight = sample[2]
			line:set(string.rep("Line ", lines))
			expect(floor.MinSize.Y):toBe(math.ceil(sample[3] * Nodes.as(label, "TextLabel").TextSize))
		end
		Nodes.as(label, "TextLabel").TextWrapped = false
		expect(floor.MinSize.Y):toBe(0)
		stop()
	end)

	scenario("reflows automatic text when font metrics change and preserves fixed text", function()
		local Enum = require("./lib/native_engine").types.Enum
		local frames = engineLib.new()
		local root, engine, stop = build(
			{ services = { RunService = Nodes.service({ Heartbeat = frames.heartbeat }, "RunService") } },
			function(UI, Host)
				return Host.Frame {
					UI.Text "Automatic" { text = "Ranger rifle" },
					UI.Text "Fixed" { text = "Ranger rifle", AutomaticSize = Enum.AutomaticSize.None },
					UI.Slider "Slider" { value = Compose.cell(0.5) },
				}
			end
		)
		local automatic = Nodes.as(root:FindFirstChild("Automatic"), "TextLabel")
		local fixed = Nodes.as(root:FindFirstChild("Fixed"), "TextLabel")
		local states: { Enum.AutomaticSize } = {}
		local connection = automatic:GetPropertyChangedSignal("AutomaticSize"):Connect(function()
			table.insert(states, automatic.AutomaticSize)
		end)
		automatic.TextSize = 12
		expect(states):toHaveLength(0)
		automatic.TextColor3 = engine.types.Color3.new(1, 0, 0)
		expect(states):toHaveLength(0)
		fixed.TextSize = 12
		expect(fixed.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.None)
		local readout = Nodes.as(assert(root:FindFirstChild("Slider")):FindFirstChild("Value", true), "TextLabel")
		local internal: { Enum.AutomaticSize } = {}
		local internalConnection = readout:GetPropertyChangedSignal("AutomaticSize"):Connect(function()
			table.insert(internal, readout.AutomaticSize)
		end)
		readout.TextSize = 12
		expect(internal):toHaveLength(0)
		frames.heartbeat:Fire(1 / 60)
		expect(states):toHaveLength(2)
		expect(states[1]):toBe(engine.types.Enum.AutomaticSize.None)
		expect(states[2]):toBe(engine.types.Enum.AutomaticSize.Y)
		expect(internal):toHaveLength(2)
		expect(internal[1]):toBe(engine.types.Enum.AutomaticSize.None)
		expect(internal[2]):toBe(engine.types.Enum.AutomaticSize.XY)
		expect(engineLib.connections(frames.heartbeat)):toBe(0)
		frames.heartbeat:Fire(1 / 60)
		expect(states):toHaveLength(2)
		expect(internal):toHaveLength(2)
		automatic.TextSize = 14
		stop()
		local released = #states
		frames.heartbeat:Fire(1 / 60)
		expect(states):toHaveLength(released)
		expect(engineLib.connections(frames.heartbeat)):toBe(0)
		internalConnection:Disconnect()
		connection:Disconnect()
		stop()
	end)
end
