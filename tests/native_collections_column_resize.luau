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
	local nativeDrag = require("./lib/native_drag")
	local pointerInput = require("./lib/pointer_input")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local FixtureEnvironmentTypes = require("../src/ui/environment_types")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	scenario("resizes a touch column from its authored minimum without changing the width contract", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local E, V2 = engine.types.Enum, engine.types.Vector2
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			E.PreferredInput.Touch
		)
		local widths = Compose.cell<<{ [string]: number }>>({})
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(1),
				key = key,
				widths = widths,
				columns = {
					{ id = "label", minWidth = 180 },
					{ id = "kind", width = 100 },
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local header = Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame")
		local column = Nodes.as(header:FindFirstChild("label"), "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(column), "AbsoluteSize", V2.new(180, 44))
		local detector =
			assert(Nodes.as(column:FindFirstChild("Resize"), "TextButton"):FindFirstChildWhichIsA("UIDragDetector"))
		expect(column.ZIndex > Nodes.as(header:FindFirstChild("kind"), "Frame").ZIndex):toBe(true)
		Nodes.fire(detector.DragStart, V2.new(180, 0))
		Nodes.fire(detector.DragContinue, V2.new(190, 0))
		expect(widths:peek().label):toBe(190)
		Nodes.fire(detector.DragContinue, V2.new(80, 0))
		expect(widths:peek().label):toBe(180)
		Nodes.fire(detector.DragEnd)
		stop()
	end)

	scenario("leaves the cross-axis D-pad to the engine so focus can leave a rail for the next shelf", function()
		for _, direction in typed<<{ "horizontal" | "vertical" }>>({ "horizontal", "vertical" }) do
			local engine, runtime, UI, target, gui = setup()
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = records(6),
					key = key,
					itemSize = 40,
					direction = direction,
					render = function(current): GuiObject
						return button(UI, current)
					end,
				}
				return UI.VirtualList(listSpec)
			end, target, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 200)
			)
			gui.SelectedObject = Nodes.as(
				Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
					:FindFirstChild("Action", true),
				"TextButton"
			)
			local enabled = {}
			for _, context in target:GetChildren() do
				if context:IsA("InputContext") and context.Enabled then
					enabled[context.Name] = true
				end
			end
			local along = if direction == "horizontal" then "Right" else "Down"
			local across = if direction == "horizontal" then "Down" else "Right"
			expect(
				`{direction} {enabled["FacetCollection" .. along] == true} {enabled["FacetCollection" .. across] == true}`
			):toBe(`{direction} true false`)
			stop()
			runtime:dispose()
		end
	end)

	scenario("keeps focus on the item by default and on the slot with focusPolicy index", function()
		for _, policyName in { "key", "index" } do
			local engine, runtime, UI, target = setup()
			local source, focus: FixtureCollectionTypes.FocusControls<number> = Compose.cell(records(6)), {}
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = source,
					key = key,
					itemSize = 20,
					focus = focus,
					focusPolicy = policyName,
					render = function(current): GuiObject
						return button(UI, current)
					end,
				}
				return UI.VirtualList(listSpec)
			end, target, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 120)
			)
			assert(focus.focus)(2)
			local reversed = records(6)
			for index = 1, 3 do
				reversed[index], reversed[7 - index] = reversed[7 - index], reversed[index]
			end
			source:set(reversed)
			expect((assert(focus.current):peek())):toBe(if policyName == "index" then 5 else 2)
			source:set(records(6))
			expect((assert(focus.current):peek())):toBe(2)
			stop()
			runtime:dispose()
		end
		local _, runtime, UI, target = setup()
		expect((pcall(function()
			runtime.mount(function()
				local build: (FixtureCollectionProps.KeyedCollectionSpec<Record, number>, string?) -> ScrollingFrame =
					UI.VirtualList
				return Nodes.invoke(build, { from = {}, render = button, focusPolicy = "slot" })
			end, target)
		end))):toBe(false)
	end)

	scenario("picks a row up from a held finger anywhere on it and leaves a moving finger to the scroll", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local E, V3 = engine.types.Enum, engine.types.Vector3
		local reorders = 0
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(6),
				key = key,
				itemSize = 20,
				reorderable = true,
				onReorder = function()
					reorders += 1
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
			engine.types.Vector2.new(200, 120)
		)
		local input = assert(ctx.config.userInputService)
		local action = Nodes.as(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject"):FindFirstChild("Action", true),
			"TextButton"
		)
		local swipe =
			pointerInput.object(engine, { UserInputType = E.UserInputType.Touch, Position = V3.new(50, 10, 0) })
		Nodes.fire(action.InputBegan, swipe)
		swipe.Position = V3.new(50, 40, 0)
		for _ = 1, 30 do
			engine.heartbeat:Fire(1 / 60)
		end
		expect((node:FindFirstChild("DragImage", true))):toBeNil()
		local hold =
			pointerInput.object(engine, { UserInputType = E.UserInputType.Touch, Position = V3.new(50, 10, 0) })
		Nodes.fire(action.InputBegan, hold)
		engine.heartbeat:Fire(0.2)
		expect((node:FindFirstChild("DragImage", true))):toBeNil()
		engine.environment.fire(
			input,
			"TouchLongPress",
			{ engine.types.Vector2.new(50, 10) },
			E.UserInputState.Begin,
			true
		)
		expect(node:FindFirstChild("DragImage", true) ~= nil):toBe(true)
		expect(node.ScrollingEnabled):toBe(false)
		hold.Position = V3.new(50, 70, 0)
		hold.UserInputState = E.UserInputState.End
		expect(reorders):toBe(1)
		expect(node.ScrollingEnabled):toBe(true)
		stop()
		runtime:dispose()
	end)

	scenario("scrolls a dragged row at the list's edge unless autoscroll is off", function()
		for _, autoscroll in { true, false } do
			local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
			local E, V3 = engine.types.Enum, engine.types.Vector3
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = records(20),
					key = key,
					itemSize = 20,
					reorderable = true,
					autoscroll = autoscroll,
					onReorder = function() end,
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
			nativeDrag.press(
				assert(
					Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
						:FindFirstChild("Action", true)
				),
				pointerInput.object(engine, {
					UserInputType = E.UserInputType.MouseButton1,
					Position = V3.new(50, 10, 0),
				})
			)
			nativeDrag.move(ctx.config.userInputService, {
				UserInputType = E.UserInputType.MouseMovement,
				Position = V3.new(50, 98, 0),
			})
			for _ = 1, 10 do
				engine.heartbeat:Fire(1 / 60)
			end
			expect(node.CanvasPosition.Y > 0):toBe(autoscroll)
			stop()
			runtime:dispose()
		end
	end)

	scenario("keeps the moving preview in range while a row is copied into its own list", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local E, V3 = engine.types.Enum, engine.types.Vector3
		local slots: { number } = {}
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(10),
				key = key,
				itemSize = 20,
				reorderable = true,
				onReorder = function() end,
				collectionId = "copies",
				drag = function(items: { Record }, keys: { number }): FixtureEnvironmentTypes.DraggableSpec
					return {
						payload = { items = items, keys = keys, collection = "copies" },
						operations = typed<<{ "copy" | "move" | "apply" }>>({ "copy" }),
					}
				end,
				drop = {
					operation = "copy",
					onDrop = function(_: unknown, info: FixtureEnvironmentTypes.DropInfo): boolean
						table.insert(slots, assert(info.insertion).slot)
						return true
					end,
				},
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 200)
		)
		nativeDrag.measure(node, engine.environment)
		local press = pointerInput.object(engine, {
			UserInputType = E.UserInputType.MouseButton1,
			Position = V3.new(50, 10, 0),
		})
		nativeDrag.press(
			assert(Nodes.as(node:FindFirstChild("1", true), "Frame"):FindFirstChild("Action", true)),
			press
		)
		nativeDrag.move(ctx.config.userInputService, {
			UserInputType = E.UserInputType.MouseMovement,
			Position = V3.new(50, 198, 0),
		})
		engine.heartbeat:Fire(1 / 60)
		press.Position = V3.new(50, 198, 0)
		nativeDrag.finish(ctx.config.userInputService, press)
		expect(slots):toEqual({ 10 })
		stop()
		runtime:dispose()
	end)

	scenario("ends a pointer row drag whose release lands over the world without a detector end", function()
		local engine, runtime, UI, target = setup({ userInputService = {}, pointer = true })
		local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
		local reorders = 0
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(6),
				key = key,
				itemSize = 20,
				reorderable = true,
				onReorder = function()
					reorders += 1
				end,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(200, 120))
		local row = Nodes.as(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
				:FindFirstChild("Reorderable", true),
			"Frame"
		)
		local press =
			pointerInput.object(engine, { UserInputType = E.UserInputType.MouseButton1, Position = V3.new(50, 10, 0) })
		pointerInput.mouse(target, V2.new(50, 10))
		nativeDrag.press(
			assert(
				Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
					:FindFirstChild("Action", true)
			),
			press
		)
		nativeDrag.move(nil, { UserInputType = E.UserInputType.MouseMovement, Position = V3.new(50, 50, 0) })
		expect(row:GetAttribute("FacetDragging")):toBe(true)
		pointerInput.mouse(target, V2.new(700, 600))
		expect(row:GetAttribute("FacetDragging")):toBe(true)
		press.Position = V3.new(700, 600, 0)
		press.UserInputState = E.UserInputState.End
		for _ = 1, 120 do
			engine.heartbeat:Fire(1 / 60)
		end
		expect(row:GetAttribute("FacetDragging")):toBe(false)
		expect((node:FindFirstChild("DragImage", true))):toBeNil()
		expect(reorders):toBe(0)
		pointerInput.mouse(target, V2.new(50, 90))
		expect((node:FindFirstChild("DragImage", true))):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("hands edge autoscroll to the enclosing scroller once the list can travel no further", function()
		local engine, runtime, UI, _, _, ctx = setup({ userInputService = {} })
		local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
		local page = engine.new("ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(page), "AbsoluteWindowSize", V2.new(200, 110))
		engine.environment.poke(VerifyRoblox.assertInstance(page), "AbsoluteCanvasSize", V2.new(200, 600))
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				itemSize = 20,
				reorderable = true,
				onReorder = function() end,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, page, "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(200, 100))
		nativeDrag.press(
			assert(
				Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
					:FindFirstChild("Action", true)
			),
			pointerInput.object(engine, {
				UserInputType = E.UserInputType.MouseButton1,
				Position = V3.new(50, 10, 0),
			})
		)
		nativeDrag.move(ctx.config.userInputService, {
			UserInputType = E.UserInputType.MouseMovement,
			Position = V3.new(50, 98, 0),
		})
		engine.heartbeat:Fire(1 / 60)
		expect(node.CanvasPosition.Y > 0):toBe(true)
		expect(page.CanvasPosition.Y):toBe(0)
		node.CanvasPosition = V2.new(0, 300)
		engine.heartbeat:Fire(1 / 60)
		expect(node.CanvasPosition.Y):toBe(300)
		expect(page.CanvasPosition.Y > 0):toBe(true)
		stop()
		runtime:dispose()
	end)

	scenario("scrolls a horizontal rail by a mouse drag and keeps the press from activating a card", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {}, pointer = true })
		local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				direction = "horizontal",
				itemSize = 100,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(300, 100))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.new(300, 100))
		local press = engine.new("InputObject")
		press.UserInputType = E.UserInputType.MouseButton1
		local function down(x: number)
			press.UserInputState = E.UserInputState.Begin
			press.Position = V3.new(x, 50, 0)
			pointerInput.mouse(target, V2.new(x, 50))
			Nodes.fire(node.InputBegan, press)
		end
		local function move(x: number)
			pointerInput.mouse(target, V2.new(x, 50))
		end
		local function up(x: number)
			press.Position = V3.new(x, 50, 0)
			press.UserInputState = E.UserInputState.End
		end
		down(250)
		move(247)
		expect(node.CanvasPosition.X):toBe(0)
		move(150)
		expect(node.CanvasPosition.X):toBe(100)
		expect(Nodes.as(node:FindFirstChild("Items"), "Frame").Interactable):toBe(false)
		move(400)
		expect(node.CanvasPosition.X):toBe(0)
		up(400)
		engine.heartbeat:Fire(1 / 60)
		expect(Nodes.as(node:FindFirstChild("Items"), "Frame").Interactable):toBe(true)
		down(900)
		move(700)
		expect(node.CanvasPosition.X):toBe(0)
		stop()
		runtime:dispose()
	end)
end
