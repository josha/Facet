--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local FixtureEnvironmentTypes = require("../src/ui/environment_types")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button

	describe("spatial grid reordering", function()
		local scenario = Cases.bdd(it, "native_collections::spatial grid reordering::")
		scenario("moves across cells and between rows for both grid directions, including a short last row", function()
			for _, horizontal in { false, true } do
				local engine, runtime, UI, target, _, ctx = setup()
				local requests = {}
				local stop, node = Nodes.mount(runtime, function()
					local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
						from = records(8),
						key = key,
						mode = "all",
						columns = 3,
						itemSize = 40,
						direction = if horizontal then "horizontal" else "vertical",
						reorderable = true,
						collectionId = "spatial-test",
						drag = function(
							_: { { id: number, label: string } },
							keys: { number }
						): FixtureEnvironmentTypes.DraggableSpec
							return {
								payload = { collection = "spatial-test", keys = keys },
								operations = typed<<{ "copy" | "move" | "apply" }>>({ "move" }),
							}
						end,
						onReorder = function(keys: { number }, slot: number)
							table.insert(requests, { keys = keys, slot = slot })
						end,
						render = function(current): GuiObject
							return button(UI, current)
						end,
					}
					return UI.VirtualGrid(props)
				end, target, "ScrollingFrame")
				engine.environment.poke(
					VerifyRoblox.assertInstance(node),
					"AbsoluteWindowSize",
					engine.types.Vector2.new(300, 300)
				)
				engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", node.AbsoluteWindowSize)
				local function press(name: string)
					local action = Nodes.as(target:FindFirstChild("Facet" .. name), "InputContext")
					expect(action.Enabled):toBe(true)
					Nodes.fire(Nodes.as(action:FindFirstChild(name), "InputAction").Pressed)
				end
				local handle = Nodes.as(
					Nodes.as(node:FindFirstChild("1", true), "Frame"):FindFirstChild("Move", true),
					"TextButton"
				)
				engine.environment.poke(
					VerifyRoblox.assertInstance(handle.Parent),
					"AbsoluteSize",
					engine.types.Vector2.new(100, 40)
				)
				Nodes.fire(handle.Activated)
				expect(assert(require("../src/ui/drag_session")(ctx).state:peek()).pickupSize):toBe(
					Nodes.as(handle.Parent, "Frame").AbsoluteSize
				)
				press("ChooseDropDestination")
				expect(Nodes.as(target:FindFirstChild("Drop", true), "TextButton").Visible):toBe(false)
				expect(Nodes.as(target:FindFirstChild("FacetReorderCrossLater"), "InputContext").Enabled):toBe(false)
				press("ChooseDropDestination")
				expect(Nodes.as(target:FindFirstChild("FacetReorderCrossLater"), "InputContext").Enabled):toBe(true)
				press("ReorderCrossLater")
				press("ReorderDown")
				press("ReorderDown")
				press("ReorderDown")
				press("ReorderUp")
				press("ReorderDrop")
				expect(requests):toEqual({ { keys = { 1 }, slot = 4 } })
				Nodes.fire(handle.Activated)
				press("ReorderCrossEarlier")
				press("ReorderUp")
				press("ReorderCancel")
				expect(#requests):toBe(1)
				stop()
				runtime:dispose()
			end
		end)
		scenario(
			"uses the current column count for selected blocks and permits cancelling an all-selected grid",
			function()
				local engine, runtime, UI, target = setup()
				local columns = Compose.cell(3)
				local selection = Compose.cell({ [1] = true, [2] = true })
				local requests = {}
				local stop, node = Nodes.mount(runtime, function()
					local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
						from = records(8),
						key = key,
						mode = "all",
						columns = columns,
						itemSize = 40,
						selection = selection,
						selectionMode = "multiple",
						reorderable = true,
						onReorder = function(keys: { number }, slot: number)
							table.insert(requests, { keys = keys, slot = slot })
						end,
						render = function(current): GuiObject
							return button(UI, current)
						end,
					}
					return UI.VirtualGrid(props)
				end, target, "ScrollingFrame")
				engine.environment.poke(
					VerifyRoblox.assertInstance(node),
					"AbsoluteWindowSize",
					engine.types.Vector2.new(300, 300)
				)
				engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", node.AbsoluteWindowSize)
				local function press(name: string)
					Nodes.fire(
						Nodes.as(
							Nodes.as(target:FindFirstChild("Facet" .. name), "InputContext"):FindFirstChild(name),
							"InputAction"
						).Pressed
					)
				end
				Nodes.fire(
					Nodes.as(
						Nodes.as(node:FindFirstChild("1", true), "Frame"):FindFirstChild("Move", true),
						"TextButton"
					).Activated
				)
				columns:set(2)
				press("ReorderDown")
				press("ReorderDrop")
				expect(requests):toEqual({ { keys = { 1, 2 }, slot = 2 } })
				selection:set({
					[1] = true,
					[2] = true,
					[3] = true,
					[4] = true,
					[5] = true,
					[6] = true,
					[7] = true,
					[8] = true,
				})
				Nodes.fire(
					Nodes.as(
						Nodes.as(node:FindFirstChild("1", true), "Frame"):FindFirstChild("Move", true),
						"TextButton"
					).Activated
				)
				press("ReorderDown")
				press("ReorderCrossLater")
				press("ReorderCancel")
				expect(#requests):toBe(1)
				stop()
				runtime:dispose()
			end
		)
	end)

	describe("collection transfer sessions", function()
		local scenario = Cases.bdd(it, "native_collections::collection transfer sessions::")
		scenario("keyboard pickup carries selected hidden items and calls the source lifecycle once", function()
			local engine, runtime, UI, target, _, ctx = setup()
			local all = records(3)
			local carried, starts, ends = nil, 0, 0
			local stop, node = Nodes.mount(runtime, function()
				local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
					from = { all[1], all[3] },
					selectionFrom = all,
					key = key,
					selection = Compose.cell({ [1] = true, [2] = true }),
					selectionMode = "multiple",
					itemSize = 40,
					columns = 2,
					drag = function(
						items: { { id: number, label: string } },
						keys: { number }
					): FixtureEnvironmentTypes.DraggableSpec
						carried = keys
						return {
							payload = items,
							onStart = function(_: unknown, mode: "armed" | "pointer")
								starts += 1
								expect(mode):toBe("armed")
							end,
							onEnd = function()
								ends += 1
							end,
						}
					end,
					render = function(current): GuiObject
						return button(UI, current)
					end,
				}
				return UI.VirtualGrid(props)
			end, target, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 100)
			)
			local hit = Nodes.as(
				Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
					:FindFirstChild("RowHit", true),
				"TextButton"
			)
			Nodes.fire(hit.Activated, {
				UserInputType = engine.types.Enum.UserInputType.Keyboard,
				KeyCode = engine.types.Enum.KeyCode.Return,
			})
			expect(carried):toEqual({ 1, 2 })
			expect((node:FindFirstChild("FacetDropOutline"))):toBe(nil)
			expect(Nodes.as(Nodes.as(node, "ScrollingFrame"):FindFirstChild("DropLine", true), "Frame").Visible):toBe(
				false
			)
			expect(starts):toBe(1)
			require("../src/ui/drag_session")(ctx).finish(false)
			expect(ends):toBe(1)
			stop()
			runtime:dispose()
		end)

		scenario("bounds placement queries while dragging through ten thousand rows", function()
			local engine, runtime, UI, target, _, ctx = setup()
			local rows = Compose.cell(records(10000))
			local controls: FixtureComposeTypes.OrderedCollectionControls<number> = {}
			local insertion: FixtureEnvironmentTypes.DropInsertion? = nil
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = rows,
					key = key,
					controls = controls,
					itemSize = 40,
					drop = {
						operation = "copy",
						onDrop = function(_: unknown, info: FixtureEnvironmentTypes.DropInfo): boolean
							insertion = info.insertion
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
			local queries = 0
			local placement = assert(controls.placementOf)
			controls.placementOf = function(index)
				queries += 1
				return placement(index)
			end
			local session = require("../src/ui/drag_session")(ctx)
			local source = engine.new("TextButton")
			source.Parent = target
			session.begin(source, { payload = "new", operations = { "copy" } }, "pointer", nil, false)
			for _, y in { 45, 85, 125 } do
				queries = 0
				session.update(engine.types.Vector2.new(100, y))
				expect(queries > 0 and queries < 100):toBe(true)
			end
			local changed = records(10000)
			table.insert(changed, 1, { id = 10001, label = "New" })
			rows:set(changed)
			node.CanvasPosition = engine.types.Vector2.zero
			session.update(engine.types.Vector2.new(100, 45))
			session.commit(node)
			expect(assert(insertion).beforeKey):toBe(1)
			stop()
			runtime:dispose()
		end)

		scenario("rebases pending insertion against surviving neighbors and rejects removed neighbors", function()
			local engine, runtime, UI, target, _, ctx = setup()
			local rows = Compose.cell(records(3))
			local pending: FixtureEnvironmentTypes.DropInfo? = nil
			local stop, node = Nodes.mount(runtime, function()
				local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
					from = rows,
					key = key,
					itemSize = 40,
					drop = {
						operation = "copy",
						onDrop = function(_: unknown, info: FixtureEnvironmentTypes.DropInfo): "pending"
							pending = info
							return "pending"
						end,
					},
					render = function(current): GuiObject
						return button(UI, current)
					end,
				}
				return UI.VirtualList(props)
			end, target, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 200)
			)
			nativeDrag.measure(node, engine.environment)
			local session = require("../src/ui/drag_session")(ctx)
			local source = engine.new("TextButton")
			source.Parent = target
			local function drop(): FixtureEnvironmentTypes.DropInfo
				session.begin(source, { payload = "new", operations = { "copy" } }, "pointer", nil, false)
				session.update(engine.types.Vector2.new(100, 45))
				session.commit(node)
				return assert(pending)
			end
			local delivered = drop()
			expect(assert(delivered.insertion).beforeKey):toBe(2)
			local changed = records(3)
			table.insert(changed, 1, { id = 4, label = "New" })
			rows:set(changed)
			expect((delivered.complete(true))):toBe(true)
			expect(assert(delivered.insertion).slot):toBe(2)
			expect((delivered.complete(true))):toBe(false)
			rows:set(records(3))
			delivered = drop()
			rows:set({ { id = 3, label = "Only survivor" } })
			expect((delivered.complete(true))):toBe(false)
			stop()
			runtime:dispose()
		end)
	end)
end
