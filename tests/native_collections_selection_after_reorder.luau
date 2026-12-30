--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local pointerInput = require("./lib/pointer_input")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key

	describe("Table selection after a pointer reorder", function()
		it("a plain click on another row after a drop selects only that row", {
			id = "native_collections::Table selection after a pointer reorder::a plain click on another row after a drop selects only that row",
			run = function()
				local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
				local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
				local rows =
					Compose.cell({ { id = 1, name = "Neon" }, { id = 2, name = "Drift" }, { id = 3, name = "Apex" } })
				local selection = Compose.cell({})
				local stop, node = Nodes.mount(runtime, function()
					local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, name: string }, number> = {
						from = rows,
						key = key,
						itemSize = 40,
						selection = selection,
						selectionMode = "multiple",
						reorderable = true,
						onReorder = function(keys, slot: number)
							local list = {}
							for _, item in rows:peek() do
								if item.id ~= keys[1] then
									table.insert(list, item)
								end
							end
							table.insert(list, slot + 1, { id = keys[1], name = "moved" })
							rows:set(list)
						end,
						columns = { { id = "name", label = "Name" } },
						rowActions = function(): FixtureCollectionProps.RowActionsOptions?
							return {
								trailing = {
									typed<<FixtureCollectionTypes.RowAction>>({
										id = "remove",
										label = "Remove",
										onActivate = function() end,
									}),
								},
							}
						end,
					}
					return UI.Table(tableSpec)
				end, target, "Frame")
				local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
				engine.environment.poke(VerifyRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(400, 200))
				engine.environment.poke(
					VerifyRoblox.assertInstance(body.Parent),
					"AbsoluteSize",
					body.AbsoluteWindowSize
				)
				local input = assert(ctx.config.userInputService)
				local function grip(rowKey: string)
					return Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild(rowKey), "Frame")
						:FindFirstChild("SwipeGrip", true)
				end
				local function click(rowKey: string, y: number)
					local press = pointerInput.object(engine, {
						UserInputType = E.UserInputType.MouseButton1,
						UserInputState = E.UserInputState.Begin,
						Position = V3.new(100, y, 0),
					})
					local g = Nodes.as(grip(rowKey), "TextButton")
					Nodes.fire(g.InputBegan, press)
					local detector = assert(g:FindFirstChildWhichIsA("UIDragDetector"))
					Nodes.fire(detector.DragStart, V2.new(100, y))
					Nodes.fire(detector.DragEnd)
					press.UserInputState = E.UserInputState.End
				end
				click("3", 100)
				expect((selection:peek())):toEqual({ [3] = true })
				local press = pointerInput.object(engine, {
					UserInputType = E.UserInputType.MouseButton1,
					UserInputState = E.UserInputState.Begin,
					Position = V3.new(100, 100, 0),
				})
				local g = Nodes.as(grip("3"), "TextButton")
				Nodes.fire(g.InputBegan, press)
				local detector = assert(g:FindFirstChildWhichIsA("UIDragDetector"))
				Nodes.fire(detector.DragStart, V2.new(100, 100))
				for y = 90, 10, -20 do
					Nodes.fire(detector.DragContinue, V2.new(100, y))
				end
				press.UserInputState = E.UserInputState.End
				press.Position = V3.new(100, 10, 0)
				Nodes.fire(detector.DragEnd)
				engine.heartbeat:Fire(1)
				expect(rows:peek()[1].id):toBe(3)
				click("2", 100)
				expect((selection:peek())):toEqual({ [2] = true })
				stop()
				runtime:dispose()
			end,
		})
	end)

	describe("live pointer reorder displacement", function()
		for _, layout in
			{
				"list",
				"table",
				"horizontal list",
				"variable list",
				"horizontal variable list",
				"grid",
				"horizontal grid",
				"slotted rack",
				"horizontal slotted rack",
				"slotted grid",
				"horizontal slotted grid",
			}
		do
			for _, cancel in { false, true } do
				local name =
					`displaces two neighbours in a {layout} and settles after {if cancel then "cancel" else "drop"}`
				it(name, {
					id = `native_collections::live pointer reorder displacement::{name}`,
					run = function()
						for _, motion in { "normal", "none", "collection" } do
							local engine, runtime, UI, target =
								setup({ motionLevel = if motion == "none" then "none" else "normal" })
							local reduced = motion ~= "normal"
							local V2 = engine.types.Vector2
							local source = Compose.cell(records(4))
							local slots = Compose.cell({ 1, 9, 2, 3, 4 })
							local horizontal = string.find(layout, "horizontal", 1, true) ~= nil
							local variable = string.find(layout, "variable", 1, true) ~= nil
							local grid = string.find(layout, "grid", 1, true) ~= nil
							local slotted = string.find(layout, "slotted", 1, true) ~= nil
							local calls, requestSlot = 0, -1
							local requestKeys: { number } = {}
							local mounted: GuiObject? = nil
							local stop = runtime.mount(function(): GuiObject
								local spec: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> =
									{
										from = source,
										key = function(item: { id: number, label: string }): number
											return item.id
										end,
										itemSize = 20,
										measured = if variable then { [1] = 20, [2] = 40, [3] = 20, [4] = 20 } else nil,
										columns = if grid then 2 else nil,
										direction = if horizontal then "horizontal" else "vertical",
										slots = if slotted then slots else nil,
										reorderable = true,
										reducedMotion = motion == "collection",
										onReorder = function(keys: { number }, slot: number)
											calls += 1
											requestSlot, requestKeys = slot, keys

											local rows = table.clone(source:peek())
											local held = assert(table.remove(rows, 1))
											table.insert(rows, slot + 1, held)
											source:set(rows)
											if slotted then
												slots:set({ 2, 9, 3, 1, 4 })
											end
										end,
										render = function(): GuiObject
											return UI.Button { label = "Row" }
										end,
									}
								local collection: GuiObject
								if layout == "table" then
									local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
										from = source,
										key = spec.key,
										itemSize = 20,
										columns = { { id = "label", label = "Track" } },
										reorderable = true,
										reducedMotion = spec.reducedMotion,
										onReorder = spec.onReorder,
									}
									collection = UI.Table(tableSpec)
								else
									collection = if grid then UI.VirtualGrid(spec) else UI.VirtualList(spec)
								end
								mounted = collection
								return collection
							end, target)
							local root = assert(mounted)
							local node = if layout == "table" then assert(root:FindFirstChild("Body")) else root
							assert(node:IsA("ScrollingFrame"))
							engine.environment.poke(
								VerifyRoblox.assertInstance(node),
								"AbsoluteWindowSize",
								V2.new(200, 200)
							)
							nativeDrag.measure(node, engine.environment)
							local first = assert(node:FindFirstChild("1", true))
							assert(first:IsA("GuiObject"))
							local second = assert(node:FindFirstChild("2", true))
							assert(second:IsA("GuiObject"))
							local third = assert(node:FindFirstChild("3", true))
							assert(third:IsA("GuiObject"))
							local fourth = assert(node:FindFirstChild("4", true))
							assert(fourth:IsA("GuiObject"))
							local firstRest, secondRest, thirdRest, fourthRest =
								first.Position, second.Position, third.Position, fourth.Position
							local thirdGoal = if variable
								then engine.types.UDim2.fromOffset(
									secondRest.X.Offset + (if horizontal then 20 else 0),
									secondRest.Y.Offset + (if horizontal then 0 else 20)
								)
								else secondRest
							local function point(position: UDim2): Vector2
								return V2.new(
									position.X.Offset + (if horizontal then 10 else if grid then 75 else 10),
									position.Y.Offset + (if horizontal and grid then 75 else 10)
								)
							end
							local detector = VerifyRoblox.assertInstance(
								assert(first:FindFirstChild("Move", true)):FindFirstChildWhichIsA("UIDragDetector")
							)
							engine.environment.fire(detector, "DragStart", point(firstRest))
							engine.environment.fire(detector, "DragContinue", point(secondRest))
							engine.environment.fire(detector, "DragContinue", point(thirdRest))
							expect(calls):toBe(0)
							expect(source:peek()[1].id):toBe(1)
							if reduced then
								expect(second.Position):toBe(firstRest)
								expect(third.Position):toBe(thirdGoal)
							else
								expect(second.Position):toBe(secondRest)
								expect(third.Position):toBe(thirdRest)
								engine.heartbeat:Fire(1 / 60)
								expect(second.Position ~= secondRest and second.Position ~= firstRest):toBe(true)
								expect(third.Position ~= thirdRest and third.Position ~= thirdGoal):toBe(true)
							end
							for _ = 1, 90 do
								engine.heartbeat:Fire(1 / 60)
							end
							expect(second.Position):toBe(firstRest)
							expect(third.Position):toBe(thirdGoal)
							expect(fourth.Position):toBe(fourthRest)
							if cancel then
								engine.environment.fire(
									VerifyRoblox.assertInstance(
										assert(target:FindFirstChild("FacetReorderCancel")):FindFirstChild(
											"ReorderCancel"
										)
									),
									"Pressed"
								)
							else
								engine.environment.fire(detector, "DragEnd")
							end
							if reduced then
								expect(second.Position):toBe(if cancel then secondRest else firstRest)
							elseif cancel then
								engine.heartbeat:Fire(1 / 60)
								expect(second.Position ~= firstRest and second.Position ~= secondRest):toBe(true)
							end
							for _ = 1, 90 do
								engine.heartbeat:Fire(1 / 60)
							end
							expect(calls):toBe(if cancel then 0 else 1)
							expect(requestSlot):toBe(if cancel then -1 else 2)
							expect(requestKeys):toEqual(if cancel then {} else { 1 })
							local order = {}
							for _, item in source:peek() do
								table.insert(order, item.id)
							end
							expect(order):toEqual(if cancel then { 1, 2, 3, 4 } else { 2, 3, 1, 4 })
							expect(first.Position):toBe(if cancel then firstRest else thirdRest)
							expect(second.Position):toBe(if cancel then secondRest else firstRest)
							expect(third.Position):toBe(if cancel then thirdRest else thirdGoal)
							expect(fourth.Position):toBe(fourthRest)
							stop()
							runtime:dispose()
						end
					end,
				})
			end
		end
	end)

	describe("Table keyed reorder motion", function()
		it("a Table glides its rows to a reversed order like VirtualList", {
			id = "native_collections::Table keyed reorder motion::a Table glides its rows to a reversed order like VirtualList",
			run = function()
				local engine, runtime, UI, target = setup({ motionLevel = "normal" })
				local rows = Compose.cell({ { id = 1, name = "A" }, { id = 2, name = "B" }, { id = 3, name = "C" } })
				local stop, node = Nodes.mount(runtime, function()
					local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, name: string }, number> = {
						from = rows,
						key = key,
						itemSize = 40,
						columns = { { id = "name", label = "Name" } },
					}
					return UI.Table(tableSpec)
				end, target, "Frame")
				local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
				engine.environment.poke(
					VerifyRoblox.assertInstance(body),
					"AbsoluteWindowSize",
					engine.types.Vector2.new(400, 300)
				)
				engine.environment.poke(
					VerifyRoblox.assertInstance(body.Parent),
					"AbsoluteSize",
					body.AbsoluteWindowSize
				)
				engine.heartbeat:Fire(1 / 60)
				local first = Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild("1"), "Frame")
				local before = first.Position.Y.Offset
				rows:set({ rows:peek()[3], rows:peek()[2], rows:peek()[1] })
				engine.heartbeat:Fire(0.05)
				local during = first.Position.Y.Offset
				for _ = 1, 30 do
					engine.heartbeat:Fire(1 / 60)
				end
				local after = first.Position.Y.Offset
				expect(after > before):toBe(true)
				expect(during > before and during < after):toBe(true)
				stop()
				runtime:dispose()
			end,
		})
	end)

	describe("Row action tray width", function()
		it("an icon action's tray fits its painted icon and keeps the label as its name", {
			id = "native_collections::Row action tray width::an icon action's tray fits its painted icon and keeps the label as its name",
			run = function()
				local engine, runtime, UI, target = setup()
				local stop, actions = Nodes.mount(runtime, function()
					return UI.RowActions {
						content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
						open = Compose.cell<<"leading" | "trailing" | nil>>("trailing"),
						trailing = {
							typed<<FixtureCollectionTypes.RowAction>>({
								id = "remove",
								label = "Remove",
								icon = "trash",
								role = "destructive",
							}),
						},
					}
				end, target, "Frame")
				engine.environment.poke(
					VerifyRoblox.assertInstance(actions),
					"AbsoluteSize",
					engine.types.Vector2.new(500, 40)
				)
				local remove = Nodes.as(actions:FindFirstChild("remove", true), "TextButton")
				expect((remove:GetAttribute("label"))):toBe("Remove")
				expect((remove:HasTag("facet-row-action"))):toBe(true)
				expect(Nodes.as(actions:FindFirstChild("trailing"), "Frame").Size.X.Offset):toBe(
					math.max(64, 32 + 20 + 8)
				)
				stop()
				runtime:dispose()
			end,
		})
	end)

	describe("editable collections: reorderable and deletable on every input", function()
		require("./native_collections_pointer_drag")(verifyHarness)
		require("./native_collections_narrow_columns")(verifyHarness)
	end)
end
