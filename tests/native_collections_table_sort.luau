--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records

	describe("Table sort scrolling", function()
		local scenario = Cases.bdd(it, "native_collections::Table sort scrolling::")
		scenario("extracts sort values once per row while preserving stable ties", function(_own, t)
			local engine, runtime, UI, target, _, ctx = setup()
			local fixtureTarget = VerifyRoblox.assertInstance(target)
			t:defer(function()
				runtime:dispose()
			end)
			type Row = { id: number, rank: number? }
			local rows: { Row } = {}
			for index = 1, 128 do
				rows[index] = { id = index, rank = if index % 4 == 0 then nil else index % 4 }
			end
			local source = Compose.cell(rows)
			local initialSort: FixtureCollectionTypes.Sort? = nil
			local sort = Compose.cell(initialSort)
			local controls: FixtureComposeTypes.OrderedCollectionControls<number> = {}
			local calls = 0
			local Host = ctx.Host
			local column: FixtureCollectionTypes.TableColumn<Row, number> = {
				id = "rank",
				value = function(item: Row): number?
					calls += 1
					return item.rank
				end,
				render = function(): Frame
					return Host.Frame {}
				end,
			}
			runtime.mount(function()
				local spec: FixtureCollectionProps.KeyedTableSpec<Row, number> = {
					from = source,
					key = function(item: Row): number
						return item.id
					end,
					columns = { column },
					Name = "MeasuredTable",
					itemSize = 20,
					sort = sort,
					controls = controls,
				}
				return UI.Table(spec)
			end, target)
			local tableNode = assert(fixtureTarget:FindFirstChild("MeasuredTable"))
			local body = assert(tableNode:FindFirstChild("Body"))
			engine.environment.poke(body, "AbsoluteWindowSize", engine.types.Vector2.new(200, 100))
			calls = 0
			sort:set({ column = "rank", direction = "ascending" })
			expect(calls):toBe(128)
			expect(assert(controls.indexOfKey)(4)):toBe(1)
			expect(assert(controls.indexOfKey)(8)):toBe(2)
			expect(assert(controls.indexOfKey)(1)):toBe(33)
			calls = 0
			sort:set({ column = "rank", direction = "descending" })
			expect(calls):toBe(0)
			expect(assert(controls.indexOfKey)(3)):toBe(1)
			expect(assert(controls.indexOfKey)(7)):toBe(2)
			expect(assert(controls.indexOfKey)(4)):toBe(97)
			local changed = table.clone(rows)
			changed[1] = { id = 1, rank = 9 }
			calls = 0
			source:set(changed)
			expect(calls):toBe(128)
			expect(assert(controls.indexOfKey)(1)):toBe(1)
			expect(assert(controls.indexOfKey)(3)):toBe(2)
		end)
		scenario("keeps row cells and row paint aligned with the horizontal scroll offset", function()
			local engine, runtime, UI, target = setup()
			local rows = Compose.cell(records(3))
			local stop, mounted = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
					from = rows,
					key = function(item: Record): number
						return item.id
					end,
					columns = {
						{ id = "id", width = 200 },
						{ id = "label", width = 200 },
					},
					itemSize = 20,
				}
				return UI.Table(tableSpec)
			end, target, "Frame")
			local node = Nodes.as(mounted, "Frame")
			local body = Nodes.as(assert(node:FindFirstChild("Body")), "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(body),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(150, 100)
			)
			body.CanvasPosition = engine.types.Vector2.new(60, 0)
			local function expectAligned(key: number)
				local item = assert(assert(body:FindFirstChild("Items")):FindFirstChild(tostring(key)))
				local cells = Nodes.as(assert(item:FindFirstChild("Row", true)), "Frame")
				local painted = Nodes.as(assert(cells.Parent), "Frame")
				expect(cells.Position.X.Offset):toBe(-60)
				expect(Nodes.as(painted, "Frame").Position.X.Offset):toBe(60)
			end
			expectAligned(1)
			expectAligned(3)
			local more = records(4)
			rows:set(more)
			expectAligned(4)
			stop()
		end)
		scenario("resets sorting and reveals a selected row without changing list anchoring", function()
			local engine, runtime, UI, target = setup()
			local rows = records(20)
			local sort = Compose.cell<<FixtureCollectionTypes.Sort?>>(nil)
			local selection = Compose.cell({})
			local controls: FixtureComposeTypes.OrderedCollectionControls<number> = {}
			local stop, mounted = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
					from = rows,
					key = function(item: { id: number, label: string }): number
						return item.id
					end,
					columns = { { id = "id" } },
					itemSize = 20,
					sort = sort,
					selection = selection,
					controls = controls,
				}
				return UI.Table(tableSpec)
			end, target, "Frame")
			local node = Nodes.as(mounted, "Frame")
			local body = Nodes.as(assert(node:FindFirstChild("Body")), "ScrollingFrame")
			local geometry = body
			selection:set({ [20] = true })
			sort:set({ column = "id", direction = "ascending" })
			engine.environment.poke(
				VerifyRoblox.assertInstance(geometry),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 95)
			)
			local last = assert(controls.placementOf)(20)
			expect(body.CanvasPosition.Y):toBe(last.offset + last.size - 95)
			selection:set({})
			local function expectTop(key: number)
				for _, height in { 96, 95 } do
					engine.environment.poke(
						VerifyRoblox.assertInstance(geometry),
						"AbsoluteWindowSize",
						engine.types.Vector2.new(200, height)
					)
					expect(body.CanvasPosition.Y):toBe(0)
					expect(assert(body:FindFirstChild("Items")):FindFirstChild(tostring(key)) ~= nil):toBe(true)
				end
			end
			sort:set({ column = "id", direction = "descending" })
			expect(body.CanvasPosition.Y):toBe(0)
			expectTop(20)
			local header = assert(node:FindFirstChild("Sort", true))
			local signal = Nodes.double(header)
			signal.Activated:Fire()
			expect(body.CanvasPosition.Y):toBe(0)
			expectTop(1)
			selection:set({ [1] = true })
			sort:set({ column = "id", direction = "descending" })
			local placement = assert(controls.placementOf)(assert(assert(controls.indexOfKey)(1)))
			expect(body.CanvasPosition.Y <= placement.offset):toBe(true)
			expect(body.CanvasPosition.Y + 95 >= placement.offset + placement.size):toBe(true)
			expect(body.CanvasPosition.Y):toBe(placement.offset + placement.size - 95)
			signal.Activated:Fire()
			expect(body.CanvasPosition.Y):toBe(0)
			selection:set({ [999] = true })
			sort:set({ column = "id", direction = "descending" })
			expect(body.CanvasPosition.Y):toBe(0)
			stop()
			local source = Compose.cell(rows)
			local stopList, mountedList = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, string> = {
					from = source,
					key = "id",
					itemSize = 20,
					render = function(): GuiObject
						return UI.Button { label = "Row" }
					end,
				}
				return UI.VirtualList(listSpec)
			end, target, "ScrollingFrame")
			local list = Nodes.as(mountedList, "ScrollingFrame")
			local listGeometry = list
			engine.environment.poke(
				VerifyRoblox.assertInstance(listGeometry),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 95)
			)
			local reversed = table.clone(rows)
			table.sort(reversed, function(a: Record, b: Record): boolean
				return a.id > b.id
			end)
			source:set(reversed)
			expect(list.CanvasPosition.Y):toBe(305)
			stopList()
			runtime:dispose()
		end)
		scenario("resets a list at the top through a permutation and later reflows", function()
			local engine, runtime, UI, target = setup()
			local rows = records(20)
			local source = Compose.cell(rows)
			local reset = Compose.cell("initial")
			local stop, mounted = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, string> = {
					from = source,
					key = "id",
					itemSize = 20,
					scrollReset = reset,
					render = function(): GuiObject
						return UI.Button { label = "Row" }
					end,
				}
				return UI.VirtualList(listSpec)
			end, target, "ScrollingFrame")
			local list = Nodes.as(mounted, "ScrollingFrame")
			local geometry = list
			engine.environment.poke(
				VerifyRoblox.assertInstance(geometry),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 95)
			)
			local reversed = table.clone(rows)
			table.sort(reversed, function(a: Record, b: Record): boolean
				return a.id > b.id
			end)
			runtime:batch(function()
				source:set(reversed)
				reset:set("reversed")
			end)
			expect(list.CanvasPosition.Y):toBe(0)
			for _, height in { 96, 95 } do
				engine.environment.poke(
					VerifyRoblox.assertInstance(geometry),
					"AbsoluteWindowSize",
					engine.types.Vector2.new(200, height)
				)
				expect(list.CanvasPosition.Y):toBe(0)
				expect(assert(list:FindFirstChild("Items")):FindFirstChild("20") ~= nil):toBe(true)
			end
			stop()
			runtime:dispose()
		end)
	end)

	describe("collection geometry publication", function()
		local scenario = Cases.bdd(it, "native_collections::collection geometry publication::")
		scenario("does not correct a native end scroll into the reserved Card lift gutter", function()
			local engine, runtime, UI, target = setup()
			local Host = require("../src").host(runtime)
			local status = Compose.cell<<FixtureComposeTypes.OrderedCollectionStatus?>>(nil)
			local corrections = 0
			local checking = false
			local stop, mounted = Nodes.mount(runtime, function()
				Compose.watch(function(use)
					local current = use(status)
					if checking and current and current.desiredOffset ~= nil then
						corrections += 1
					end
				end)
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, string> = {
					from = records(60),
					key = "id",
					columns = 4,
					itemSize = 268,
					gap = 16,
					status = status,
					render = function(): GuiObject
						return Host.Frame {
							Name = "Card",
							Size = engine.types.UDim2.fromScale(1, 1),
							Attributes = { FacetBody = "button" },
						}
					end,
				}
				return UI.VirtualGrid(listSpec)
			end, target, "ScrollingFrame")
			local grid = Nodes.as(mounted, "ScrollingFrame")
			local geometry = grid
			engine.environment.poke(
				VerifyRoblox.assertInstance(geometry),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(1242, 648)
			)
			checking = true
			grid.CanvasPosition = engine.types.Vector2.new(0, grid.CanvasSize.Y.Offset - 648)
			expect(corrections):toBe(0)
			stop()
		end)
		scenario("settles derived glyph and form geometry without property notifications", function()
			local engine, runtime, _, target = setup()
			local node = engine.new("TextLabel")
			local V2 = engine.types.Vector2
			local derived = { TextBounds = V2.new(97, 12), AbsoluteSize = V2.new(43, 20) }
			local observation = assert(runtime.host.observation)
			local readProperty = observation.readProperty
			observation.readProperty = function(instance, property)
				if instance == node and derived[property] then
					return derived[property]
				end
				return readProperty(instance, property)
			end

			local settled: FixtureComposeTypes.ReadOnlyValue<boolean>? = nil
			local glyphs: FixtureComposeTypes.ReadOnlyValue<unknown>? = nil
			local box: FixtureComposeTypes.ReadOnlyValue<unknown>? = nil
			local stop = runtime.mountFragment(function()
				glyphs = runtime.observe(node, "TextBounds")
				box = runtime.observe(node, "AbsoluteSize")
				settled = runtime.settled {
					sample = function(): string
						return `{observation.readProperty(node, "TextBounds")}:{observation.readProperty(
							node,
							"AbsoluteSize"
						)}`
					end,
				}
				return {}
			end, target)
			engine.heartbeat:Fire(0)
			derived.TextBounds = V2.new(87, 12)
			derived.AbsoluteSize = V2.new(40, 20)
			engine.heartbeat:Fire(0)
			expect(assert(settled):peek()):toBe(false)
			engine.heartbeat:Fire(0)
			expect(assert(settled):peek()):toBe(true)
			engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", derived.TextBounds)
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", derived.AbsoluteSize)
			expect(assert(glyphs):peek()):toBe(V2.new(87, 12))
			expect(assert(box):peek()):toBe(V2.new(40, 20))
			stop()
		end)
		scenario("publishes the complete native geometry snapshot before paint", function()
			local engine, runtime, _, target = setup()
			local node = engine.new("Frame")
			local V2 = engine.types.Vector2
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.new(390, 200))
			node.Parent = target

			local beforePaint = engine.heartbeat
			local size: FixtureComposeTypes.ReadOnlyValue<unknown>? = nil
			local stop = runtime.mountFragment(function()
				size = runtime.observe(node, "AbsoluteSize")
				return {}
			end, target)
			local observed = assert(size)
			expect(observed:peek()):toBe(V2.new(390, 200))
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.new(320, 160))
			expect(observed:peek()):toBe(V2.new(320, 160))
			beforePaint:Fire(0)
			expect(observed:peek()):toBe(V2.new(320, 160))
			stop()
		end)
	end)
end
