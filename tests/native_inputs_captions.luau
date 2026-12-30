--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local ThemeTypes = require("../src/ui/theme_types")
local InputProps = require("../src/ui/input_props")
local FixtureBridge = require("@verify/src/roblox/fixture-bridge")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local fixtureTheme = require("./native_inputs_fixtures").fixtureTheme
	local engineLib = require("./lib/native_engine")
	local world = require("./native_inputs_fixtures").world
	local find = require("./native_inputs_fixtures").find
	local enabledAction = require("./native_inputs_fixtures").enabledAction
	local scenario = Cases.bdd(it, "native_inputs::native input controls::")

	scenario("allocates mirrored captions only while a reactive native theme has control artwork", function()
		local tracking: FixtureBridge.Tracking
		local neutral: ThemeTypes.ThemePackage =
			fixtureTheme({ identity = { id = "native-input-fixture" }, chrome = {} })
		local artwork: ThemeTypes.ThemePackage = fixtureTheme({
			identity = { id = "native-input-fixture" },
			chrome = { control = { kind = "nineSlice", asset = "control" } },
			assets = { control = { content = "rbxassetid://123" } },
		})
		local theme: Compose.Value<ThemeTypes.ThemePackage> = Compose.cell(neutral)
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button { label = "Caption" }
		end, function(_, fixture)
			tracking = fixture.track()
			return { theme = theme }
		end)
		expect((find(node, "Label"))):toBe(nil)
		expect((engineLib.connections(Nodes.as(node, "TextButton"):GetPropertyChangedSignal("FontFace")))):toBe(0)
		theme:set(artwork)
		local label = Nodes.as(find(node, "Label"), "TextLabel")
		local bounds, boundary = Nodes.as(label.Parent, "Frame"), Nodes.as(assert(label.Parent).Parent, "Frame")
		expect(label.Text):toBe("Caption")
		expect((node:HasTag("facet-button-captioned"))):toBe(true)
		theme:set(neutral)
		expect(engine.environment.isAlive(label)):toBe(true)
		expect(boundary.Visible):toBe(false)
		expect((node:HasTag("facet-button-captioned"))):toBe(false)
		Nodes.as(node, "TextButton").Text = "Retained caption"
		Nodes.as(node, "TextButton").TextSize = 22
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(80, 44))
		engine.environment.poke(boundary, "AbsoluteSize", engine.types.Vector2.new(2, 2))
		for _ = 1, 100 do
			theme:set(artwork)
			expect((find(node, "Label"))):toBe(label)
			expect(boundary.Visible):toBe(true)
			expect((node:HasTag("facet-button-captioned"))):toBe(true)
			theme:set(neutral)
			expect(boundary.Visible):toBe(false)
			expect((node:HasTag("facet-button-captioned"))):toBe(false)
		end
		theme:set(artwork)
		expect(label.Text):toBe("Retained caption")
		expect(label.TextSize):toBe(22)
		expect(bounds.Size):toBe(engine.types.UDim2.fromOffset(40, 22))
		local created = 0
		for _, item in tracking.created do
			local name = engine.environment.propertyOf(item, "Name")
			if name == "Label" or name == "LabelBounds" or name == "LabelBoundary" then
				created += 1
			end
		end
		expect(created):toBe(3)
		stop()
		tracking.stop()
		expect(engine.environment.isAlive(label)):toBe(false)
		expect(engine.environment.isAlive(bounds)):toBe(false)
		expect(engine.environment.isAlive(boundary)):toBe(false)
		expect((engineLib.connections(Nodes.as(node, "TextButton"):GetPropertyChangedSignal("FontFace")))):toBe(0)
	end)

	scenario("allocates native value actions only for the selected control, never for a part inside it", function()
		local gui: GuiService
		local stepperValue, sliderValue = Compose.cell(3), Compose.cell(0.5)
		local enabled = Compose.cell(true)
		local node, stop, engine = world(function(UI: FacetControls, _, runtime)
			return Facet.host(runtime).Frame({
				UI.Stepper "Stepper" { value = stepperValue, max = 10, enabled = enabled },
				UI.Slider "Slider" { value = sliderValue },
			})
		end, function(engine)
			gui = engine.new("GuiService")
			return { services = { GuiService = gui } }
		end)
		local function activeContextCount()
			local count = 0
			for _, object in assert(node.Parent):GetDescendants() do
				if object.ClassName == "InputContext" and Nodes.as(object, "InputContext").Enabled then
					count += 1
				end
			end
			return count
		end
		expect((activeContextCount())):toBe(0)
		gui.SelectedObject = Nodes.as(find(node, "Slider"), "Frame")
		expect((activeContextCount())):toBe(5)
		local sliderAction = Nodes.as(
			Nodes.as(find(assert(node.Parent), "FacetIncrease"), "InputContext"):FindFirstChild("Increase"),
			"InputAction"
		)
		sliderAction:Fire(true)
		expect((sliderValue:peek())):toBe(0.51)
		local stepper = Nodes.as(find(node, "Stepper"), "Frame")
		gui.SelectedObject = stepper
		expect((activeContextCount())):toBe(4)
		expect(engine.environment.isAlive(sliderAction)):toBe(false)
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
		local action = Nodes.as(
			Nodes.as(find(assert(node.Parent), "FacetIncrease"), "InputContext"):FindFirstChild("Increase"),
			"InputAction"
		)
		action:Fire(true)
		expect((stepperValue:peek())):toBe(4)
		enabled:set(false)
		expect((activeContextCount())):toBe(0)
		expect(engine.environment.isAlive(VerifyRoblox.assertInstance(action))):toBe(false)
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
		enabled:set(true)
		expect((activeContextCount())):toBe(4)
		gui.SelectedObject = nil
		expect((activeContextCount())):toBe(0)
		stop()
		local initial, initialStop, initialEngine = world(function(UI: FacetControls)
			local props: InputProps.StepperCellProps = {
				value = stepperValue,
				max = 10,
				ref = function(root)
					gui.SelectedObject = root
				end,
			}
			return UI.Stepper(props)
		end, function(engine)
			gui = engine.new("GuiService")
			return { services = { GuiService = gui } }
		end)
		local initialAction = Nodes.as(
			Nodes.as(find(assert(initial.Parent), "FacetIncrease"), "InputContext"):FindFirstChild("Increase"),
			"InputAction"
		)
		expect(Nodes.as(initialAction.Parent, "InputContext").Enabled):toBe(true)
		initialAction:Fire(true)
		expect((stepperValue:peek())):toBe(5)
		initialStop()
		expect(initialEngine.environment.isAlive(initialAction)):toBe(false)
	end)

	scenario("repeats a held Stepper button and a repeating Button only while held", function()
		local value = Compose.cell(0)
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.StepperCellProps = { value = value, max = 100 }
			return UI.Stepper(props)
		end)
		local held = {
			UserInputType = engine.types.Enum.UserInputType.Touch,
			KeyCode = engine.types.Enum.KeyCode:FromValue(0),
		}
		local increase = Nodes.as(find(node, "Increase"), "TextButton")
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
		Nodes.fire(increase.InputBegan, held)
		expect((engineLib.connections(engine.heartbeat))):toBe(1)
		engine.heartbeat:Fire(0.4)
		engine.heartbeat:Fire(0.1)
		expect((value:peek())):toBe(2)
		Nodes.fire(increase.InputEnded, held)
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
		stop()
	end)

	scenario("lets a game control opt into keyboard and gamepad adjustment with UI.adjustable", function()
		local steps: { number } = {}
		local calls = 0
		local gui: GuiService
		local node, stop, engine = world(function(UI: FacetControls, engine, runtime)
			local dial = Facet.host(runtime).TextButton({
				Name = "Dial",
				Selectable = true,
			})
			UI.adjustable(dial, {
				onAdjust = function(direction)
					calls += 1
					table.insert(steps, direction)
				end,
				axis = "vertical",
				repeats = true,
			})
			local knob = Facet.host(runtime).TextButton({
				Name = "Knob",
				Selectable = true,
			})
			UI.adjustable(knob, {
				onAdjust = function(direction)
					table.insert(steps, direction * 10)
				end,
				axis = "none",
			})
			return Facet.host(runtime).Frame({ dial, knob })
		end, function(engine)
			gui = engine.new("GuiService")
			return { services = { GuiService = gui }, guiService = gui }
		end)
		local dial, knob, screen =
			Nodes.as(find(node, "Dial"), "TextButton"), Nodes.as(find(node, "Knob"), "TextButton"), assert(node.Parent)
		expect((enabledAction(screen, "IncreaseArrow"))):toBe(nil)
		gui.SelectedObject = dial
		local up = assert(enabledAction(screen, "IncreaseArrow"))
		expect(up ~= nil):toBe(true)
		expect(assert(up:FindFirstChildWhichIsA("InputBinding")).KeyCode):toBe(engine.types.Enum.KeyCode.Up)
		up:Fire(true)
		expect(steps[1]):toBe(1)
		engine.heartbeat:Fire(0.4)
		expect(steps[2]):toBe(1)
		up:Fire(false)
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
		local decrease = assert(enabledAction(screen, "Decrease"))
		decrease:Fire(true)
		decrease:Fire(false)
		expect(steps[3]):toBe(-1)
		gui.SelectedObject = knob
		expect((enabledAction(screen, "IncreaseArrow"))):toBe(nil)
		local shoulder = assert(enabledAction(screen, "Increase"))
		shoulder:Fire(true)
		shoulder:Fire(false)
		expect(steps[4]):toBe(10)
		engine.heartbeat:Fire(1)
		expect(#steps):toBe(4)
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
		stop()
		expect(calls):toBe(3)
	end)

	scenario("makes the Slider its one selection stop and draws the engine ring on its thumb", function()
		local value = Compose.cell(0.5)
		local gui: GuiService
		local node, stop, engine = world(function(UI: FacetControls, _, runtime)
			return Facet.host(runtime).Frame({
				UI.Slider "Volume" { value = value, step = 0.1 },
				UI.Slider "Hidden" { value = Compose.cell(0.5), thumb = "auto" },
			})
		end, function(engine)
			gui = engine.new("GuiService")
			return { services = { GuiService = gui }, guiService = gui }
		end)
		local volume = Nodes.as(find(node, "Volume"), "Frame")
		local thumb, track = Nodes.as(find(volume, "ThumbStop"), "Frame"), Nodes.as(find(volume, "Track"), "Frame")
		expect(volume.Selectable):toBe(true)
		expect(thumb.Selectable):toBe(false)
		expect(track.Selectable):toBe(false)
		expect((volume:GetAttribute("FacetFocusPart"))):toBe("Track/ThumbStop")
		expect(Nodes.as(find(Nodes.as(find(node, "Hidden"), "Frame"), "Track"), "Frame").Selectable):toBe(false)
		expect((Nodes.as(find(node, "Hidden"), "Frame"):GetAttribute("FacetFocusPart"))):toBe("Track")
		gui.SelectedObject = volume
		local increase = assert(enabledAction(assert(node.Parent), "IncreaseArrow"))
		increase:Fire(true)
		expect(math.abs(value:peek() - 0.6) < 1e-9):toBe(true)
		stop()
	end)

	scenario("repeats focused value adjustments with bounded catch-up and no idle frame subscription", function()
		local value = Compose.cell(0)
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.StepperCellProps = { value = value, max = 100 }
			return UI.Stepper(props)
		end)
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
		Nodes.fire(node.SelectionGained)
		local increase = Nodes.as(
			Nodes.as(find(assert(node.Parent), "FacetIncrease"), "InputContext"):FindFirstChild("Increase"),
			"InputAction"
		)
		increase:Fire(true)
		expect((value:peek())):toBe(1)
		expect((engineLib.connections(engine.heartbeat))):toBe(1)
		engine.heartbeat:Fire(0.35)
		expect((value:peek())):toBe(1)
		engine.heartbeat:Fire(0.25)
		expect((value:peek())):toBe(4)
		engine.heartbeat:Fire(20)
		expect((value:peek())):toBe(9)
		increase:Fire(false)
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
		increase:Fire(true)
		Nodes.fire(node.SelectionLost)
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
		stop()
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
	end)

	scenario("a Stepper's repeatDelay and repeatInterval govern its held arrows and its held buttons alike", function()
		local value = Compose.cell(0)
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.StepperCellProps =
				{ value = value, max = 100, repeatDelay = 1, repeatInterval = 0.5 }
			return UI.Stepper(props)
		end)
		Nodes.fire(node.SelectionGained)
		local increase = Nodes.as(
			Nodes.as(find(assert(node.Parent), "FacetIncrease"), "InputContext"):FindFirstChild("Increase"),
			"InputAction"
		)
		increase:Fire(true)
		engine.heartbeat:Fire(0.9)
		expect((value:peek())):toBe(1)
		engine.heartbeat:Fire(0.2)
		expect((value:peek())):toBe(2)
		engine.heartbeat:Fire(0.5)
		expect((value:peek())):toBe(3)
		increase:Fire(false)
		local button
		for _, child in node:GetDescendants() do
			if child.ClassName == "TextButton" and child.Name == "Increase" then
				button = child
			end
		end
		Nodes.fire(Nodes.as(button, "TextButton").InputBegan, {
			UserInputType = engine.types.Enum.UserInputType.MouseButton1,
			KeyCode = engine.types.Enum.KeyCode:FromValue(0),
		})
		engine.heartbeat:Fire(0.9)
		expect((value:peek())):toBe(3)
		engine.heartbeat:Fire(0.2)
		expect((value:peek())):toBe(4)
		stop()
	end)

	scenario(
		"isolates artwork and mirrored captions from native automatic sizing while following real padding",
		function()
			local theme: Compose.Value<ThemeTypes.ThemePackage> =
				Compose.cell(fixtureTheme({ identity = { id = "native-input-fixture" }, chrome = {} }))
			local node, stop, engine = world(function(UI: FacetControls)
				return UI.Button { label = "Enter" }
			end, function()
				return { theme = theme }
			end)
			local nativeSize, automaticSize = node.Size, node.AutomaticSize
			engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(67, 44))
			theme:set(fixtureTheme({
				identity = { id = "native-input-fixture" },
				chrome = { control = { kind = "nineSlice", asset = "control" } },
				assets = { control = { content = "rbxassetid://123" } },
			}))
			local skin, label =
				Nodes.as(find(node, "SkinBounds"), "Frame"), Nodes.as(find(node, "LabelBounds"), "Frame")
			local skinHost = Nodes.as(find(node, "SkinHost"), "Frame")
			expect(skinHost.Parent):toBe(node)
			expect(skinHost.Size):toBe(engine.types.UDim2.fromOffset(0, 0))
			expect(skinHost.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.None)
			local decorations: { GuiObject } = { skin, label }
			for _, decoration in decorations do
				local bounds = decoration.Parent
				assert(bounds and bounds:IsA("GuiObject"))
				engine.environment.poke(
					VerifyRoblox.assertInstance(bounds),
					"AbsoluteSize",
					engine.types.Vector2.new(1, 1)
				)
				expect(bounds.Parent):toBe(if decoration == skin then skinHost else node)
				expect(bounds.Size):toBe(engine.types.UDim2.fromOffset(1, 1))
				expect(bounds.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.None)
				expect(bounds.ClipsDescendants):toBe(false)
			end
			local padding = assert(node:FindFirstChildWhichIsA("UIPadding"))
			padding.PaddingLeft = engine.types.UDim.new(0.1, 2)
			padding.PaddingRight = engine.types.UDim.new(0, 5)
			padding.PaddingTop = engine.types.UDim.new(0, 3)
			padding.PaddingBottom = engine.types.UDim.new(0, 4)
			padding.Parent = node
			engine.environment.poke(assert(skin.Parent), "AbsolutePosition", engine.types.Vector2.new(61, 39))
			engine.environment.poke(assert(label.Parent), "AbsolutePosition", engine.types.Vector2.new(61, 39))
			expect(skin.Size):toBe(engine.types.UDim2.fromOffset(67, 44))
			expect(skin.Position):toBe(engine.types.UDim2.fromOffset(6, 5))
			expect(skin.AnchorPoint):toBe(engine.types.Vector2.new(1, 1))

			expect(label.Size):toBe(engine.types.UDim2.fromOffset(54, 37))
			expect(label.Size.Y.Offset):toBe(37)
			expect(label.Position):toBe(engine.types.UDim2.fromOffset(1, 1))
			padding.PaddingLeft = engine.types.UDim.new(0, 12)
			expect(skin.Position.X.Offset):toBe(6)
			expect(label.Size.X.Offset):toBe(50)
			engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(80, 50))
			expect(skin.Size):toBe(engine.types.UDim2.fromOffset(80, 50))
			expect(label.Size):toBe(engine.types.UDim2.fromOffset(63, 43))
			expect(node.Size):toBe(nativeSize)
			expect(node.AutomaticSize):toBe(automaticSize)
			padding.Parent = nil
			engine.environment.poke(assert(skin.Parent), "AbsolutePosition", engine.types.Vector2.new(79, 49))
			expect(skin.Position):toBe(engine.types.UDim2.fromOffset(1, 1))
			expect(label.Size):toBe(engine.types.UDim2.fromOffset(80, 50))
			expect((engineLib.connections(padding:GetPropertyChangedSignal("PaddingLeft")))):toBe(0)
			stop()
			expect((engineLib.connections(node:GetPropertyChangedSignal("AbsoluteSize")))):toBe(0)
			expect((engineLib.connections(node.ChildAdded))):toBe(0)
			expect((engineLib.connections(node.ChildRemoved))):toBe(0)
		end
	)

	scenario("converts rendered decoration bounds through the native one pixel scale reference", function()
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button { label = "Enter" }
		end, function()
			return {
				theme = fixtureTheme({
					identity = { id = "native-input-fixture" },
					chrome = { control = { kind = "nineSlice", asset = "control" } },
					assets = { control = { content = "rbxassetid://123" } },
				}),
			}
		end)
		local skin, label = Nodes.as(find(node, "SkinBounds"), "Frame"), Nodes.as(find(node, "LabelBounds"), "Frame")
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(100, 55))
		expect(skin.Size):toBe(engine.types.UDim2.fromOffset(0, 0))
		expect(label.Size):toBe(engine.types.UDim2.fromOffset(0, 0))
		for _, scale in { 1.25, 0.5, 2, 0.75, 1.25, 1 } do
			engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(80.25 * scale, 44.5 * scale))
			local decorations: { GuiObject } = { skin, label }
			for _, decoration in decorations do
				engine.environment.poke(
					VerifyRoblox.assertInstance(decoration.Parent),
					"AbsoluteSize",
					engine.types.Vector2.new(scale, scale)
				)
				expect(decoration.Size):toBe(
					if decoration == skin
						then engine.types.UDim2.fromOffset(80.25, 44.5)
						else engine.types.UDim2.fromOffset(81, 45)
				)
				local bounds = decoration.Parent
				assert(bounds and bounds:IsA("GuiObject"))
				expect(bounds.Size):toBe(engine.types.UDim2.fromOffset(1, 1))
			end
		end
		local padding = assert(node:FindFirstChildWhichIsA("UIPadding"))
		padding.PaddingLeft = engine.types.UDim.new(0, 12)
		padding.PaddingRight = engine.types.UDim.new(0, 8)
		padding.Parent = node
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(100, 55))
		engine.environment.poke(assert(skin.Parent), "AbsoluteSize", engine.types.Vector2.new(1.25, 1.25))
		engine.environment.poke(assert(label.Parent), "AbsoluteSize", engine.types.Vector2.new(1.25, 1.25))
		engine.environment.poke(assert(skin.Parent), "AbsolutePosition", engine.types.Vector2.new(88.75, 53.75))
		engine.environment.poke(assert(label.Parent), "AbsolutePosition", engine.types.Vector2.new(88.75, 53.75))
		expect(skin.Size):toBe(engine.types.UDim2.fromOffset(80, 44))
		expect(skin.Position):toBe(engine.types.UDim2.fromOffset(9, 1))
		expect(label.Size):toBe(engine.types.UDim2.fromOffset(60, 44))
		local skinBoundary, captionBoundary = Nodes.as(skin.Parent, "Frame"), Nodes.as(label.Parent, "Frame")
		stop()
		expect((engineLib.connections(skinBoundary:GetPropertyChangedSignal("AbsoluteSize")))):toBe(0)
		expect((engineLib.connections(captionBoundary:GetPropertyChangedSignal("AbsoluteSize")))):toBe(0)
	end)
end
