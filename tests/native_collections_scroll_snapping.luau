--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local pointerInput = require("./lib/pointer_input")
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	scenario("snaps native scrolling to Compose measured boundaries and yields animation to input", function()
		local now = 0
		local engine, runtime, UI, target = setup({
			clock = function()
				return now
			end,
			motionLevel = "normal",
		})
		local function advance(seconds: number)
			for _ = 1, math.ceil(seconds * 60) do
				now += 1 / 60
				engine.heartbeat:Fire(1 / 60)
			end
		end
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				itemSize = 40,
				snap = "item",
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		now = 1
		node.CanvasPosition = engine.types.Vector2.new(0, 26)
		advance(0.14)
		expect(node.CanvasPosition.Y >= 26 and node.CanvasPosition.Y < 40):toBe(true)
		local input = engine.new("InputObject")
		input.UserInputType = engine.types.Enum.UserInputType.MouseButton1
		input.UserInputState = engine.types.Enum.UserInputState.Begin
		input.Position = engine.types.Vector3.zero
		Nodes.fire(node.InputBegan, input)
		local interrupted = node.CanvasPosition.Y
		advance(0.5)
		expect(node.CanvasPosition.Y):toBe(interrupted)
		Nodes.fire(node.InputEnded, input)
		advance(0.4)
		expect(node.CanvasPosition.Y):toBe(40)
		stop()
		local stopMeasured, measured = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				itemSize = 20,
				measured = { [1] = 35 },
				snap = "item",
				reducedMotion = true,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(measured),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		now += 1
		measured.CanvasPosition = engine.types.Vector2.new(0, 23)
		advance(0.2)
		expect(measured.CanvasPosition.Y):toBe(35)
		stopMeasured()
		local stopGrid, grid = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				itemSize = 40,
				columns = 2,
				direction = "horizontal",
				snap = "item",
				reducedMotion = true,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualGrid(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(grid),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(100, 200)
		)
		Nodes.fire(grid.InputBegan, input)
		now += 0.01
		grid.CanvasPosition = engine.types.Vector2.new(5, 0)
		Nodes.fire(grid.InputEnded, input)
		advance(0.15)
		expect(grid.CanvasPosition.X):toBe(40)
		stopGrid()
		local stopLarge, large = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(5),
				key = key,
				itemSize = 120,
				snap = "item",
				reducedMotion = true,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(large),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		now += 1
		large.CanvasPosition = engine.types.Vector2.new(0, 23)
		advance(0.2)
		expect(large.CanvasPosition.Y):toBe(23)
		stopLarge()
		stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				itemSize = 40,
				snap = "item",
				reducedMotion = true,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteCanvasSize",
			engine.types.Vector2.new(200, 800)
		)
		now += 1
		node.CanvasPosition = engine.types.Vector2.new(0, 80)
		now += 0.001
		node.CanvasPosition = engine.types.Vector2.new(0, 40)
		advance(0.2)
		expect(node.CanvasPosition.Y):toBe(40)
		stop()
		runtime:dispose()
	end)

	scenario("a list that opts into motion still lands its snap when the device asks for reduced motion", function()
		local now = 0
		local engine, runtime, UI, target = setup({
			clock = function()
				return now
			end,
			motionLevel = "none",
		})
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				itemSize = 40,
				snap = "item",
				reducedMotion = false,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		now = 1
		node.CanvasPosition = engine.types.Vector2.new(0, 26)
		for _ = 1, 60 do
			now += 1 / 60
			engine.heartbeat:Fire(1 / 60)
		end
		expect(node.CanvasPosition.Y):toBe(40)
		stop()
		runtime:dispose()
	end)

	scenario("a snap starts gently from rest and lands flush", function()
		local now = 0
		local engine, runtime, UI, target = setup({
			clock = function()
				return now
			end,
			motionLevel = "normal",
		})
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				itemSize = 40,
				snap = "item",
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		now = 1
		node.CanvasPosition = engine.types.Vector2.new(0, 26)
		local offsets: { number } = {}
		for _ = 1, 40 do
			now += 1 / 60
			engine.heartbeat:Fire(1 / 60)
			table.insert(offsets, node.CanvasPosition.Y)
		end
		local moves: { number } = {}
		for index = 2, #offsets do
			if offsets[index] ~= offsets[index - 1] then
				table.insert(moves, offsets[index] - offsets[index - 1])
			end
		end
		expect(#moves >= 4):toBe(true)
		expect(moves[1] < moves[4]):toBe(true)
		expect(offsets[#offsets]):toBe(40)
		stop()
		runtime:dispose()
	end)

	scenario("cancels native row gestures and keeps destructive opt-outs behind every action route", function()
		local engine, runtime, UI, target, gui, ctx = setup({ userInputService = {} })
		local enabled, open: FixtureComposeTypes.Value<("leading" | "trailing")?>, invoked =
			Compose.cell(false), Compose.cell<<("leading" | "trailing")?>>(nil), 0
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				content = Nodes.as(UI.Button "Action" { label = "Protected" }, "GuiObject"),
				open = open,
				editing = Compose.cell(true),
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Remove",
						label = "Remove",
						role = "destructive",
						enabled = enabled,
						onActivate = function()
							invoked += 1
						end,
					}),
				},
			}
		end, target, "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(300, 40))
		local detector = assert(
			Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
		)
		local pointer = pointerInput.object(engine, {
			UserInputType = engine.types.Enum.UserInputType.Touch,
			UserInputState = engine.types.Enum.UserInputState.Begin,
		})
		Nodes.fire(node.InputBegan, pointer)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(280, 0))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(10, 0))
		Nodes.fire(detector.DragEnd)
		expect(invoked):toBe(0)
		open:set("trailing")
		Nodes.fire(Nodes.as(node:FindFirstChild("Remove", true), "TextButton").Activated)
		expect(invoked):toBe(0)
		expect((node:FindFirstChild("Delete", true))):toBeNil()
		gui.SelectedObject = Nodes.as(node:FindFirstChild("Action", true), "TextButton")
		open:set(nil)
		expect(Nodes.as(target:FindFirstChild("FacetRowActionsDelete"), "InputContext").Enabled):toBe(false)
		Nodes.fire(node.InputBegan, {
			UserInputType = engine.types.Enum.UserInputType.MouseButton2,
			Position = engine.types.Vector3.new(50, 50, 0),
		})
		local menuButton = Nodes.as(target:FindFirstChild("trailing:Remove", true), "TextButton")
		expect(menuButton.Interactable):toBe(false)
		Nodes.fire(menuButton.Activated)
		expect(invoked):toBe(0)
		Nodes.fire(
			Nodes.as(
				Nodes.as(target:FindFirstChild("FacetModalBack"), "InputContext"):FindFirstChild("ModalBack"),
				"InputAction"
			).Pressed
		)
		enabled:set(true)
		Nodes.fire(node.InputBegan, pointer)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(280, 0))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(10, 0))
		pointer.UserInputState = engine.types.Enum.UserInputState.Cancel
		Nodes.fire(assert(ctx.config.userInputService).InputChanged, pointer)
		Nodes.fire(detector.DragEnd)
		expect(invoked):toBe(0)
		expect((open:peek())):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("enters native focus after unfocused collection churn and reaches offscreen keys", function()
		local engine, runtime, UI, target, gui = setup()
		local source = Compose.cell(records(100))
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = source,
				key = key,
				itemSize = 20,
				overscan = 0,
				disabled = function(item)
					return item.id == 2
				end,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		local replaced = records(100)
		replaced[1] = { id = 101, label = "101" }
		source:set(replaced)
		local first = Nodes.as(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("101", true), "GuiObject")
				:FindFirstChild("Action", true),
			"TextButton"
		)
		gui.SelectedObject = first
		Nodes.fire(first.SelectionGained)
		Nodes.fire(
			Nodes.as(
				assert(target:FindFirstChild("FacetCollectionDown")):FindFirstChild("CollectionDown"),
				"InputAction"
			).Pressed
		)
		expect(Nodes.as(assert(gui.SelectedObject), "TextButton").Text):toBe("3")
		Nodes.fire(
			Nodes.as(
				assert(target:FindFirstChild("FacetCollectionLast")):FindFirstChild("CollectionLast"),
				"InputAction"
			).Pressed
		)
		expect(Nodes.as(assert(gui.SelectedObject), "TextButton").Text):toBe("100")
		expect(node.CanvasPosition.Y):toBe(1900)
		stop()
		runtime:dispose()
	end)

	scenario("pages a list by the viewport with the triggers and skips disabled rows", function()
		local engine, runtime, UI, target, gui = setup()
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(12),
				key = key,
				itemSize = 20,
				overscan = 0,
				disabled = function(item)
					return item.id == 5
				end,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		local first = Nodes.as(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject"):FindFirstChild("Action", true),
			"TextButton"
		)
		gui.SelectedObject = first
		Nodes.fire(first.SelectionGained)
		local function press(name: string)
			Nodes.fire(
				Nodes.as(assert(target:FindFirstChild("Facet" .. name)):FindFirstChild(name), "InputAction").Pressed
			)
		end
		local function selected(): string
			return Nodes.as(assert(gui.SelectedObject), "TextButton").Text
		end
		local pageDown = target:FindFirstChild("FacetCollectionPageDown")
		expect(pageDown ~= nil):toBe(true)
		press("CollectionPageDown")
		expect(selected()):toBe("4")
		press("CollectionPageDown")
		expect(selected()):toBe("8")
		press("CollectionPageDown")
		expect(selected()):toBe("12")
		press("CollectionPageDown")
		expect(selected()):toBe("12")
		press("CollectionPageUp")
		expect(selected()):toBe("8")
		press("CollectionPageUp")
		expect(selected()):toBe("4")
		stop()
		runtime:dispose()
	end)
end
