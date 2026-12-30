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

	scenario("follows a rail press that begins on a card and leaves the rail until it ends over the world", function()
		local engine, runtime, UI, target = setup({ userInputService = {}, pointer = true })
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
		local card =
			Nodes.as(Nodes.as(node:FindFirstChild("3", true), "Frame"):FindFirstChild("Action", true), "TextButton")
		local press =
			pointerInput.object(engine, { UserInputType = E.UserInputType.MouseButton1, Position = V3.new(250, 50, 0) })
		pointerInput.mouse(target, V2.new(250, 50))
		Nodes.fire(card.InputBegan, press)
		Nodes.fire(node.InputBegan, press)
		pointerInput.mouse(target, V2.new(150, 50))
		expect(node.CanvasPosition.X):toBe(100)
		pointerInput.mouse(target, V2.new(100, 400))
		expect(node.CanvasPosition.X):toBe(150)
		Nodes.fire(card.InputEnded, press)
		pointerInput.mouse(target, V2.new(50, 400))
		expect(node.CanvasPosition.X):toBe(200)
		press.Position = V3.new(50, 400, 0)
		press.UserInputState = E.UserInputState.End
		engine.heartbeat:Fire(1 / 60)
		expect(Nodes.as(node:FindFirstChild("Items"), "Frame").Interactable):toBe(true)
		local rest = node.CanvasPosition.X
		pointerInput.mouse(target, V2.new(0, 400))
		expect(node.CanvasPosition.X >= rest):toBe(true)
		for _ = 1, 600 do
			engine.heartbeat:Fire(1 / 60)
		end
		local settled = node.CanvasPosition.X
		pointerInput.mouse(target, V2.new(300, 400))
		expect(node.CanvasPosition.X):toBe(settled)
		stop()
		runtime:dispose()
	end)

	scenario("carries a released mouse drag on a horizontal rail with decaying momentum", function()
		local now = 0
		local engine, runtime, UI, target, _, ctx = setup({
			userInputService = {},
			pointer = true,
			clock = function()
				return now
			end,
		})
		local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(40),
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
		down(280)
		for x = 260, 180, -20 do
			now += 1 / 60
			move(x)
		end
		now += 1 / 120
		move(180)
		local released = node.CanvasPosition.X
		expect(released):toBe(100)
		up(180)
		local previous, step = released, 0
		for _ = 1, 20 do
			now += 1 / 60
			engine.heartbeat:Fire(1 / 60)
			local at = node.CanvasPosition.X
			expect(at >= previous):toBe(true)
			step, previous = at - previous, at
		end
		expect(previous > released + 100):toBe(true)
		for _ = 1, 600 do
			now += 1 / 60
			engine.heartbeat:Fire(1 / 60)
		end
		local rest = node.CanvasPosition.X
		now += 1 / 60
		engine.heartbeat:Fire(1 / 60)
		expect(node.CanvasPosition.X):toBe(rest)
		expect(step > 0):toBe(true)
		down(200)
		up(200)
		now += 1 / 60
		engine.heartbeat:Fire(1 / 60)
		expect(node.CanvasPosition.X):toBe(rest)
		stop()
		runtime:dispose()
	end)

	scenario(
		"places a dragged row and its image in layout units under a scaled ancestor, as in a ten-foot preview",
		function()
			local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
			local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
			local moved
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = records(20),
					key = key,
					itemSize = 20,
					reorderable = true,
					onReorder = function(keys: { number }, slot: number)
						moved = `{table.concat(keys, ",")}@{slot}`
					end,
					render = function(current): GuiObject
						return button(UI, current)
					end,
				}
				return UI.VirtualList(listSpec)
			end, target, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node:FindFirstChild("LayoutUnit")),
				"AbsoluteSize",
				V2.new(2, 2)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(400, 400))
			local input = assert(ctx.config.userInputService)
			local press = pointerInput.object(engine, {
				UserInputType = E.UserInputType.MouseButton1,
				Position = V3.new(50, 20, 0),
			})
			nativeDrag.press(
				assert(Nodes.as(node:FindFirstChild("1", true), "Frame"):FindFirstChild("Action", true)),
				press
			)

			nativeDrag.move(input, { UserInputType = E.UserInputType.MouseMovement, Position = V3.new(50, 130, 0) })
			expect(Nodes.as(node:FindFirstChild("DragImage", true), "Frame").Position.Y.Offset):toBe(65 - 10)
			press.Position = V3.new(50, 130, 0)
			nativeDrag.finish(input, press)
			expect(moved):toBe("1@2")
			stop()
			runtime:dispose()
		end
	)

	scenario("keeps grid drag cards at cell size and picks insertion slots across both axes", function()
		for _, horizontal in { false, true } do
			local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
			local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
			local requests = {}
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
					from = records(6),
					key = key,
					columns = 3,
					itemSize = 80,
					gap = 10,
					direction = if horizontal then "horizontal" else "vertical",
					selection = Compose.cell({ [1] = true, [4] = true }),
					selectionMode = "multiple",
					reorderable = true,
					onReorder = function(keys: { number }, slot: number)
						table.insert(requests, { keys = keys, slot = slot })
					end,
					render = function(current): GuiObject
						return button(UI, current)
					end,
				}
				return UI.VirtualGrid(listSpec)
			end, target, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteSize",
				if horizontal then V2.new(300, 330) else V2.new(330, 300)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", node.AbsoluteSize)
			local row = Nodes.as(node:FindFirstChild("1", true), "Frame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(assert(row:FindFirstChild("Reorderable", true))),
				"AbsoluteSize",
				if horizontal then V2.new(80, 100) else V2.new(100, 80)
			)
			local press = pointerInput.object(
				engine,
				{ UserInputType = E.UserInputType.MouseButton1, Position = V3.new(20, 20, 0) }
			)
			nativeDrag.press(assert(row:FindFirstChild("RowHit", true)), press)
			nativeDrag.move(ctx.config.userInputService, {
				UserInputType = E.UserInputType.MouseMovement,
				Position = if horizontal then V3.new(20, 300, 0) else V3.new(300, 20, 0),
			})
			local image = Nodes.as(node:FindFirstChild("DragImage", true), "Frame")
			expect(image.Size):toBe(
				if horizontal then engine.types.UDim2.fromOffset(86, 106) else engine.types.UDim2.fromOffset(106, 86)
			)
			local labels: { string } = {}
			for _, layer in assert(image:GetChildren()) do
				if layer.Name == "Reorderable" then
					local label = Nodes.as(Nodes.as(layer, "GuiObject"):FindFirstChild("Action", true), "GuiObject")
						:GetAttribute("label")
					assert(type(label) == "string")
					table.insert(labels, label)
					expect(Nodes.as(layer, "Frame").Size):toBe(
						if horizontal
							then engine.types.UDim2.fromOffset(80, 100)
							else engine.types.UDim2.fromOffset(100, 80)
					)
				end
			end
			table.sort(labels)
			expect(labels):toEqual({ "1", "4" })
			local marker = Nodes.as(node:FindFirstChild("DropLine", true), "Frame")
			expect(marker.Size):toBe(
				if horizontal then engine.types.UDim2.fromOffset(80, 2) else engine.types.UDim2.fromOffset(2, 80)
			)
			nativeDrag.finish(ctx.config.userInputService, press)
			expect(requests):toEqual({ { keys = { 1, 4 }, slot = 2 } })
			stop()
			runtime:dispose()
		end
	end)

	scenario(
		"drags an image of the row, stacked two or three deep for a selection, from a press anywhere on it",
		function()
			for _, count in { 1, 2, 4 } do
				local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
				local E, V3 = engine.types.Enum, engine.types.Vector3
				local chosen = {}
				for index = 1, count do
					chosen[index] = true
				end
				local stop, node = Nodes.mount(runtime, function()
					local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
						from = records(6),
						key = key,
						itemSize = 20,
						selection = Compose.cell(chosen),
						selectionMode = "multiple",
						reorderable = true,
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
					engine.types.Vector2.new(200, 120)
				)
				local row = Nodes.as(node:FindFirstChild("1", true), "Frame")
				local reorderable = Nodes.as(row:FindFirstChild("Reorderable", true), "Frame")
				engine.environment.poke(
					VerifyRoblox.assertInstance(reorderable),
					"AbsoluteSize",
					engine.types.Vector2.new(200, 20)
				)
				local press = pointerInput.object(
					engine,
					{ UserInputType = E.UserInputType.MouseButton1, Position = V3.new(50, 10, 0) }
				)
				nativeDrag.press(assert(row:FindFirstChild("Action", true)), press)
				nativeDrag.move(ctx.config.userInputService, {
					UserInputType = E.UserInputType.MouseMovement,
					Position = V3.new(50, 40, 0),
				})
				local image = Nodes.as(node:FindFirstChild("DragImage", true), "Frame")
				expect(image ~= nil):toBe(true)
				expect(image.Interactable):toBe(false)
				local layers = {}
				for _, child in assert(image:GetChildren()) do
					if child.Name == "Reorderable" then
						table.insert(layers, Nodes.as(child, "Frame").Position.X.Offset)
					end
				end
				table.sort(layers)
				expect((table.concat(layers, ","))):toBe(
					if count == 1 then "0" elseif count == 2 then "0,6" else "0,6,12"
				)
				expect(reorderable.Interactable):toBe(true)
				expect(Nodes.as(image:FindFirstChild("DragLabel"), "TextLabel").Visible):toBe(count > 1)
				local ghost = Nodes.as(target:FindFirstChild("DragGhost"), "Frame")
				local stack = math.min(count - 1, 2) * 6
				expect(math.abs(ghost.AnchorPoint.X * ghost.Size.X.Offset - (200 - stack) / 4) < 0.001):toBe(true)
				expect(math.abs(ghost.AnchorPoint.Y * ghost.Size.Y.Offset - 10) < 0.001):toBe(true)
				expect(ghost.Position):toBe(engine.types.UDim2.fromOffset(50, 40))
				stop()
				runtime:dispose()
			end
		end
	)

	scenario("draws icon actions at a fixed width and arms the first action past a 0.6 full swipe", function()
		local engine, runtime, UI, target = setup()
		local deleted = 0
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				fullSwipe = true,
				content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "delete",
						label = "Delete",
						icon = "trash",
						role = "destructive",
						onActivate = function()
							deleted += 1
						end,
					}),
					typed<<FixtureCollectionTypes.RowAction>>({ id = "flag", label = "Flag", icon = "flag" }),
				},
			}
		end, target, "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(300, 40))
		local detector = assert(
			Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
		)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(250, 20))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(200, 20))
		local tray = Nodes.as(node:FindFirstChild("trailing"), "Frame")
		local delete, flag =
			Nodes.as(tray:FindFirstChild("delete"), "TextButton"), Nodes.as(tray:FindFirstChild("flag"), "TextButton")
		expect((delete:GetAttribute("label"))):toBe("Delete")
		expect(delete:FindFirstChild("LeadingIcon", true) ~= nil):toBe(true)
		local caption = Nodes.maybe(delete:FindFirstChild("Title", true), "TextLabel")
		expect(caption == nil or caption.Visible == false or caption.Text == ""):toBe(true)
		expect(tray.Size.X.Offset):toBe(50)
		expect(`{delete.Size.X.Scale} {delete.Size.X.Offset}`):toBe("0 64")
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(170, 20))
		expect(`{delete.Size.X.Scale} {delete.Size.X.Offset}`):toBe("0 64")
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(100, 20))
		expect(tray.Size.X.Offset):toBe(150)
		expect(delete.Size.X.Offset + flag.Size.X.Offset):toBe(150)
		expect(flag.Size.X.Offset):toBe(64)
		expect(flag.Visible):toBe(true)
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(65, 20))
		expect(delete.Size):toEqual(engine.types.UDim2.fromScale(1, 1))
		expect(flag.Visible):toBe(false)
		expect(tray.Size.X.Offset):toBe(185)
		Nodes.fire(detector.DragEnd)
		expect(deleted):toBe(1)
		stop()
		runtime:dispose()
	end)

	scenario("uses native drag to reveal and invoke row actions with cancellation and coordination", function()
		local engine, runtime, UI, target = setup()
		local open: FixtureComposeTypes.Value<("leading" | "trailing")?>, coordinator =
			Compose.cell<<("leading" | "trailing")?>>(nil), Compose.cell<<{}?>>(nil)
		local invoked = 0
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				open = open,
				coordinator = coordinator,
				fullSwipe = true,
				content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Delete",
						label = "Delete",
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
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(200, 20))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(120, 20))
		Nodes.fire(detector.DragEnd)
		expect((open:peek())):toBe("trailing")
		coordinator:set({})
		expect((open:peek())):toBeNil()
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(250, 20))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(10, 20))
		Nodes.fire(detector.DragEnd)
		expect(invoked):toBe(1)
		expect((open:peek())):toBeNil()
		stop()
		runtime:dispose()
	end)
end
