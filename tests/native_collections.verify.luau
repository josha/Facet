--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup =
		require("./native_collections_fixtures").bind(require("../src/ui/nav_menu"), require("../src/ui/nav_radial"))
	local records = require("./native_collections_fixtures").records

	require("./lib/collection_resources")(verifyHarness)

	it("rows recycle across keys as the list scrolls", {
		id = "native_collections::rows recycle across keys as the list scrolls",
		run = function()
			local engine, runtime, UI, target = setup()
			local selection: FixtureComposeTypes.Value<{ [string]: boolean }> = Compose.cell({})
			local renders = 0
			local activated = nil
			local stop, mounted = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, string> = {
					from = records(100),
					key = "id",
					itemSize = 20,
					overscan = 0,
					selection = selection,
					selectionMode = "single",
					onActivate = function(_item, key)
						activated = key
					end,
					render = function(current: Compose.ReadOnlyValue<Record>): GuiObject
						renders += 1
						return UI.Button {
							Name = "Label",
							label = function(use)
								return use(current).label
							end,
						}
					end,
				}
				return UI.VirtualList(listSpec)
			end, target, "ScrollingFrame")
			local list = Nodes.as(mounted, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(list),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 95)
			)
			local before = renders
			expect(before > 0):toBe(true)
			list.CanvasPosition = engine.types.Vector2.new(0, 1000)
			expect(renders):toBe(before)
			local row: Instance? = nil
			for _, node in list:GetDescendants() do
				if node.Name == "51" and node:FindFirstChild("Content") then
					row = node
				end
			end
			expect(row ~= nil):toBe(true)
			local shown = false
			for _, node in assert(row):GetDescendants() do
				shown = shown or (node.Name == "Label" and node:IsA("TextButton") and node.Text == "51")
			end
			expect(shown):toBe(true)
			engine.environment.fire(
				VerifyRoblox.assertInstance(assert(assert(row):FindFirstChild("RowHit", true))),
				"Activated"
			)
			expect(activated):toBe("51")
			expect(selection:peek()["51"]):toBe(true)
			stop()
			runtime:dispose()
		end,
	})

	it("selection indicators keep sole, multiple and recycled row state", {
		id = "native_collections::selection indicators keep sole, multiple and recycled row state",
		run = function(_own, t)
			local createHighlight = require("../src/ui/collection_highlight")
			local owner = Compose.createOwner()
			t:defer(function()
				Compose.owner.dispose(owner)
			end)
			local selected = Compose.cell<<FixtureCollectionTypes.Selection<string>>>({ a = true })
			local states: { string } = {}
			local calls = { 0, 0, 0 }
			local highlight = Compose.withOwner(owner, function()
				return createHighlight(Compose, selected, true, function(row: { index: number }, state: string)
					states[row.index] = state
					calls[row.index] += 1
				end)
			end)
			local keys = { Compose.cell("a"), Compose.cell("b"), Compose.cell("c") }
			local rowOwners: { FixtureComposeTypes.Owner } = {}
			for index, key in keys do
				local rowOwner = Compose.owner.createChild(owner)
				rowOwners[index] = rowOwner
				Compose.withOwner(rowOwner, function()
					highlight.bind(key, { index = index })
				end)
			end
			expect(states):toEqual({ "only", "none", "none" })
			selected:set({ b = true, c = false })
			expect(states):toEqual({ "none", "only", "none" })
			expect(calls[3]):toBe(1)
			selected:set({ a = true, b = true })
			expect(states):toEqual({ "selected", "selected", "none" })
			keys[3]:set("a")
			expect(states):toEqual({ "selected", "selected", "selected" })
			Compose.owner.dispose(rowOwners[1])
			local stopped = calls[1]
			selected:set({})
			expect(states):toEqual({ "selected", "none", "none" })
			expect(calls[1]):toBe(stopped)
			selected:set({ a = true })
			expect(states):toEqual({ "selected", "none", "only" })
			local offscreen: FixtureCollectionTypes.Selection<string> = { a = true }
			for index = 1, 10000 do
				offscreen[tostring(index)] = true
			end
			selected:set(offscreen)
			expect(states):toEqual({ "selected", "none", "selected" })
			selected:set({ absent = true })
			expect(states):toEqual({ "selected", "none", "none" })
			keys[3]:set("absent")
			expect(states):toEqual({ "selected", "none", "only" })
		end,
	})

	it("a failing selection painter does not skip another changed row", {
		id = "native_collections::a failing selection painter does not skip another changed row",
		run = function(_own, t)
			local createHighlight = require("../src/ui/collection_highlight")
			local owner = Compose.createOwner()
			t:defer(function()
				Compose.owner.dispose(owner)
			end)
			local selected = Compose.cell<<FixtureCollectionTypes.Selection<string>>>({ a = true })
			local failing = false
			local state = "none"
			Compose.withOwner(owner, function()
				local highlight = createHighlight(
					Compose,
					selected,
					true,
					function(row: { name: string }, nextState: string)
						if row.name == "a" and failing and nextState == "none" then
							error("highlight failed", 0)
						elseif row.name == "b" then
							state = nextState
						end
					end
				)
				highlight.bind(Compose.cell("a"), { name = "a" })
				highlight.bind(Compose.cell("b"), { name = "b" })
			end)
			failing = true
			expect(function()
				selected:set({ b = true })
			end):toThrow("highlight failed")
			expect(state):toBe("only")
		end,
	})

	it("selection changes reuse membership until its reactive source changes", {
		id = "native_collections::selection changes reuse membership until its reactive source changes",
		run = function(_own, t)
			local createSelection = require("../src/ui/collection_selection")
			local engine, runtime, _, target, _, ctx = setup()
			t:defer(function()
				runtime:dispose()
			end)
			type Row = { id: number }
			local initial: { Row } = {}
			for index = 1, 128 do
				initial[index] = { id = index }
			end
			local all = Compose.cell(initial, function(): boolean
				return false
			end)
			local visible = Compose.cell({ initial[1] })
			local selected: FixtureComposeTypes.Value<FixtureCollectionTypes.Selection<number>> =
				Compose.cell({ [2] = true })
			local calls = 0
			local stop = runtime.mount(function()
				local spec: FixtureCollectionTypes.SelectionOptions<Row, number> = { selectionFrom = all }
				local controls: FixtureComposeTypes.OrderedCollectionControls<number> = {}
				createSelection(ctx, spec, visible, function(item: Row): number
					calls += 1
					return item.id
				end, controls, selected, "multiple")
				return ctx.Host.Frame {}
			end, target)
			calls = 0
			selected:set({ [3] = true, [128] = true })
			expect(selected:peek()):toEqual({ [3] = true, [128] = true })
			expect(calls):toBe(0)
			all:set({ initial[1], initial[128] })
			expect(selected:peek()):toEqual({ [128] = true })
			expect(calls):toBe(2)
			calls = 0
			selected:set({ [128] = true, [99] = false })
			expect(selected:peek()):toEqual({ [128] = true })
			expect(calls):toBe(0)
			local same = all:peek()
			table.remove(same, 2)
			all:set(same)
			expect(selected:peek()):toEqual({})
			expect(calls):toBe(1)
			stop()
			calls = 0
			all:set({ initial[5] })
			selected:set({ [5] = true })
			expect(calls):toBe(0)
		end,
	})

	it("multiple selection keeps distinct equal table keys", {
		id = "native_collections::multiple selection keeps distinct equal table keys",
		run = function(_own, t)
			local createSelection = require("../src/ui/collection_selection")
			local shift = false
			local _, runtime, _, target, _, ctx = setup({
				userInputService = {
					IsKeyDown = function(_service: unknown, key: unknown): boolean
						return shift and tostring(key) == "Enum.KeyCode.LeftShift"
					end,
				},
			})
			t:defer(function()
				runtime:dispose()
			end)
			local equality = {
				__eq = function(_left: unknown, _right: unknown): boolean
					return true
				end,
			}
			type Key = typeof(setmetatable({}, equality))
			local keys: { Key } = { setmetatable({}, equality), setmetatable({}, equality) }
			local selected: FixtureComposeTypes.Value<FixtureCollectionTypes.Selection<Key>> =
				Compose.cell({ [keys[1]] = true, [keys[2]] = true })
			local editing = Compose.cell(true)
			local choose: ((Key, Key, InputObject?) -> ())? = nil
			local extend: ((Key?, Key) -> ())? = nil
			local stop = runtime.mount(function()
				local controls: FixtureComposeTypes.OrderedCollectionControls<Key> = {
					indexOfKey = function(key: Key): number?
						return if rawequal(key, keys[1]) then 1 elseif rawequal(key, keys[2]) then 2 else nil
					end,
				}
				choose, extend = createSelection(ctx, { editing = editing }, keys, function(key: Key): Key
					return key
				end, controls, selected, "multiple")
				return ctx.Host.Frame {}
			end, target)
			assert(choose)(keys[2], keys[2], nil)
			expect(selected:peek()[keys[1]]):toBe(true)
			expect(selected:peek()[keys[2]]):toBe(nil)
			editing:set(false)
			shift = true
			assert(extend)(keys[1], keys[2])
			expect(selected:peek()[keys[1]]):toBe(true)
			expect(selected:peek()[keys[2]]):toBe(true)
			stop()
		end,
	})

	it("Table data updates skip key validation for an empty height cache", {
		id = "native_collections::Table data updates skip key validation for an empty height cache",
		run = function(_own, t)
			local engine, runtime, UI, target, _, ctx = setup()
			local fixtureTarget = VerifyRoblox.assertInstance(target)
			t:defer(function()
				runtime:dispose()
			end)
			type Row = { id: number, label: string }
			local rows = records(128)
			local source = Compose.cell(rows)
			local calls = 0
			local controls: FixtureComposeTypes.OrderedCollectionControls<number> = {}
			local Host = ctx.Host
			local column: FixtureCollectionTypes.TableColumn<Row, number> = {
				id = "label",
				render = function(_current, _placement, key): Frame
					return Host.Frame { Name = `HeightProbe{key:peek()}`, Size = engine.types.UDim2.fromOffset(100, 0) }
				end,
			}
			runtime.mount(function()
				local spec: FixtureCollectionProps.KeyedTableSpec<Row, number> = {
					from = source,
					key = function(item: Row): number
						calls += 1
						return item.id
					end,
					columns = { column },
					Name = "MeasuredTable",
					itemSize = 20,
					controls = controls,
				}
				return UI.Table(spec)
			end, target)
			local tableNode = assert(fixtureTarget:FindFirstChild("MeasuredTable"))
			local body = assert(tableNode:FindFirstChild("Body"))
			engine.environment.poke(body, "AbsoluteWindowSize", engine.types.Vector2.new(200, 100))
			calls = 0
			source:set(table.clone(rows))
			expect(calls):toBe(256)
			engine.environment.poke(
				assert(tableNode:FindFirstChild("HeightProbe1", true)),
				"AbsoluteSize",
				engine.types.Vector2.new(100, 60)
			)
			expect(assert(controls.placementOf)(2).offset):toBe(76)
			local remaining = table.clone(rows)
			table.remove(remaining, 1)
			source:set(remaining)
			source:set(rows)
			expect(assert(controls.placementOf)(2).offset):toBe(20)
		end,
	})

	require("./native_collections_table_sort")(verifyHarness)

	require("./native_collections_viewport")(verifyHarness)

	require("./native_collections_first_layout")(verifyHarness)

	require("./native_collections_retirement")(verifyHarness)

	require("./native_collections_compact_width")(verifyHarness)

	require("./native_collections_selection_after_reorder")(verifyHarness)

	require("./native_collections_shared_editing")(verifyHarness)

	require("./native_collections_spatial_reorder")(verifyHarness)

	require("./native_collections_detector_taps")(verifyHarness)

	require("./native_collections_outlines")(verifyHarness)
end
