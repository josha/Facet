--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local setup = require("./native_collections_fixtures").setup
	local Compose = require("./native_collections_row_action_fixtures").Compose
	local stage = require("./native_collections_row_action_fixtures").stage
	local find = require("./native_collections_row_action_fixtures").find
	local cellRow = require("./native_collections_row_action_fixtures").cellRow
	local function expectSameColumns(header: ScrollingFrame, row: Instance, columns: { string })
		for _, column in columns do
			local top, cell =
				Nodes.as(header:FindFirstChild(column), "Frame"), Nodes.as(row:FindFirstChild(column), "Frame")
			expect(top.Size):toBe(cell.Size)
			expect(top.LayoutOrder):toBe(cell.LayoutOrder)
			expect(top.Visible):toBe(cell.Visible)
			expect(assert(top:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(
				assert(cell:FindFirstChildWhichIsA("UIFlexItem")).FlexMode
			)
			local topLimit, cellLimit =
				assert(top:FindFirstChildWhichIsA("UISizeConstraint")),
				assert(cell:FindFirstChildWhichIsA("UISizeConstraint"))
			expect(topLimit.MinSize):toBe(cellLimit.MinSize)
			expect(topLimit.MaxSize):toBe(cellLimit.MaxSize)
		end
	end
	local scenario = Cases.bdd(it, "native_collections::Table narrow column policy::")
	type NarrowRow = { id: string, name: string, artist: string, rating: string }

	scenario("keeps fitting secondary columns beside bounded primary text", function()
		for _, mode in { "fixed", "resized", "flexible" } do
			local widths = Compose.cell(if mode == "resized" then { name = 120 } else {})
			local w = stage(function(UI)
				local spec: FixtureCollectionProps.KeyedTableSpec<NarrowRow, string> = {
					from = {
						{
							id = "row",
							name = string.rep("Long name ", 200),
							artist = "Artist",
							rating = "Five",
						},
					},
					key = "id",
					widths = widths,
					columns = {
						{
							id = "name",
							width = if mode == "fixed" then 100 else nil,
							minWidth = 48,
							maxWidth = 160,
						},
						{ id = "artist", width = 100, priority = 1 },
						{ id = "rating", width = 100, priority = 1 },
					},
				}
				return UI.Table(spec)
			end)
			local body = Nodes.as(w.node:FindFirstChild("Body"), "ScrollingFrame")
			w.engine.environment.poke(
				VerifyRoblox.assertInstance(body),
				"AbsoluteWindowSize",
				w.engine.types.Vector2.new(1000, 240)
			)
			local cells = Nodes.as(
				cellRow(Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild("row"), "Frame")),
				"Frame"
			)
			w.engine.environment.poke(
				VerifyRoblox.assertInstance(
					Nodes.as(cells:FindFirstChild("name"), "Frame"):FindFirstChild("Undisclosed", true)
				),
				"TextBounds",
				w.engine.types.Vector2.new(2000, 16)
			)
			local header = Nodes.as(w.node:FindFirstChild("Header"), "ScrollingFrame")
			for _, id_ in { "name", "artist", "rating" } do
				expect(Nodes.as(header:FindFirstChild(id_), "Frame").Visible):toBe(true)
				expect(Nodes.as(cells:FindFirstChild(id_), "Frame").Visible):toBe(true)
			end
			expect(Nodes.as(cells:FindFirstChild("name"), "Frame").Size.X.Offset):toBe(
				if mode == "fixed" then 100 elseif mode == "resized" then 120 else 160
			)
			expectSameColumns(header, cells, { "name", "artist", "rating" })
			w.stop()
		end
	end)

	scenario("publishes collapsed columns only when membership changes during resizing", function()
		local createMetrics = require("../src/ui/collection_table_metrics")
		local createColumns = require("../src/ui/collection_table_columns")
		local engine, runtime, _, target, _, ctx = setup()
		local widths: FixtureComposeTypes.Value<{ [string]: number }> = Compose.cell({ name = 120 })
		local definitions: { FixtureCollectionTypes.TableColumn<string, string> } = {
			{ id = "name", minWidth = 80 },
			{ id = "artist", width = 100, priority = 1 },
			{ id = "rating", width = 100, priority = 2 },
		}
		local columns: FixtureComposeTypes.Value<{ FixtureCollectionTypes.TableColumn<string, string> }> =
			Compose.cell(definitions)
		local spec: FixtureCollectionProps.IdentityTableSpec<string> = { from = {}, columns = columns }
		local changes = 0
		local prepared: createColumns.Columns<string, string>? = nil
		local stop = runtime.mount(function()
			local unitScale = Compose.cell(1)
			assert(spec.rowActions == nil)
			local metrics = createMetrics(ctx, spec, false, unitScale, Compose.cell({}))
			local layout = createColumns(
				ctx,
				spec,
				widths,
				Compose.cell({}),
				metrics,
				Compose.cell({}),
				function(item: string)
					return item
				end,
				function()
					return nil
				end,
				unitScale
			)
			prepared = layout
			Compose.watch(function(use)
				use(layout.collapsed)
				changes += 1
			end)
			return metrics.textInsets
		end, target)
		local layout = assert(prepared)
		layout.viewportWidth:set(400)
		for _, width in { 160, 200 } do
			widths:set({ name = width })
			expect((next(layout.collapsed:peek()))):toBeNil()
			expect(changes):toBe(1)
		end
		widths:set({ name = 220 })
		local previous = layout.collapsed:peek()
		expect(previous.rating):toBe(true)
		expect(previous.artist):toBeNil()
		expect(changes):toBe(2)
		widths:set({ name = 230 })
		expect(changes):toBe(2)
		columns:set({
			{ id = "name", minWidth = 80 },
			{ id = "artist", width = 100, priority = 2 },
			{ id = "rating", width = 100, priority = 1 },
		})
		expect(layout.collapsed:peek().artist):toBe(true)
		expect(layout.collapsed:peek().rating):toBeNil()
		expect(changes):toBe(3)
		expect(previous.rating):toBe(true)
		expect(previous.artist):toBeNil()
		layout.viewportWidth:set(800)
		expect((next(layout.collapsed:peek()))):toBeNil()
		expect(changes):toBe(4)
		layout.viewportWidth:set(250)
		expect(layout.collapsed:peek().artist):toBe(true)
		expect(layout.collapsed:peek().rating):toBe(true)
		expect(changes):toBe(5)
		layout.viewportWidth:set(260)
		expect(changes):toBe(5)
		layout.viewportWidth:set(800)
		expect((next(layout.collapsed:peek()))):toBeNil()
		expect(changes):toBe(6)
		stop()
		runtime:dispose()
		expect(engine.census().connections):toBe(0)
	end)

	scenario("bounds fixed and controlled widths through reactive column limits", function()
		local widths = Compose.cell({})
		local definitions: { FixtureCollectionTypes.TableColumn<{ id: string, name: string }, string> } =
			{ { id = "name", width = 300, minWidth = 48, maxWidth = 160 } }
		local columns = Compose.cell(definitions)
		local w = stage(function(UI)
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: string, name: string }, string> = {
				from = { { id = "row", name = "Name" } },
				key = "id",
				widths = widths,
				columns = columns,
			}
			return UI.Table(tableSpec)
		end)
		local body = Nodes.as(w.node:FindFirstChild("Body"), "ScrollingFrame")
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			w.engine.types.Vector2.new(1000, 240)
		)
		local cells: Instance = Nodes.as(
			cellRow(Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild("row"), "Frame")),
			"Frame"
		)
		local header = Nodes.as(w.node:FindFirstChild("Header"), "ScrollingFrame")
		local function sample(expected: number)
			local rowsOfCells: { Instance } = { header, cells }
			for _, row_ in rowsOfCells do
				local cell = Nodes.as(row_:FindFirstChild("name"), "Frame")
				assert(cell and cell:IsA("GuiObject"))
				local constraint = assert(cell:FindFirstChildWhichIsA("UISizeConstraint"))
				assert(constraint)
				local maxWidth = columns:peek()[1].maxWidth
				assert(maxWidth)
				expect(cell.Size.X.Offset):toBe(expected)
				expect(constraint.MaxSize.X <= maxWidth):toBe(true)
				expect(constraint.MinSize.X):toBe(columns:peek()[1].minWidth)
			end
			expectSameColumns(header, Nodes.as(cells, "Frame"), { "name" })
		end
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			w.engine.types.Vector2.new(1000, 240)
		)
		sample(160)
		widths:set({ name = 600 })
		sample(160)
		columns:set({ { id = "name", width = 300, minWidth = 48, maxWidth = 96 } })
		sample(96)
		widths:set({ name = 20 })
		sample(48)
		columns:set({ { id = "name", width = 300, minWidth = 80, maxWidth = 96 } })
		sample(80)
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			w.engine.types.Vector2.new(0, 240)
		)
		sample(80)
		w.stop()
	end)

	scenario("protects primary text and retains a collapsed rendered cell while Details opens", function()
		local editing, builds, detailChanges = Compose.cell(true), 0, 0
		local w = stage(function(UI, Host)
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: string, name: string, artist: string }, string> =
				{
					from = { { id = "neon", name = "Neon Straightaway", artist = "Chrome Coyote" } },
					key = "id",
					editing = editing,
					selectionMode = "multiple",
					reorderable = true,
					onReorder = function() end,
					columns = {
						{ id = "name", minWidth = 90, wrap = false },
						{ id = "artist", minWidth = 72, priority = 1, wrap = false },
						{
							id = "rating",
							width = 144,
							priority = 2,
							detailRender = function()
								return UI.Button "DetailRating" {
									onActivate = function()
										detailChanges += 1
									end,
								}
							end,
							render = function()
								builds += 1
								return Host.TextBox { Name = "LocalRating", Text = "Local edit" }
							end,
						},
					},
				}
			return UI.Table(tableSpec)
		end)
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(w.input),
			"PreferredInput",
			w.engine.types.Enum.PreferredInput.Touch
		)
		local body = Nodes.as(w.node:FindFirstChild("Body"), "ScrollingFrame")
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			w.engine.types.Vector2.new(390, 240)
		)
		local row = Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild("neon"), "Frame")
		local cells, header =
			Nodes.as(cellRow(row), "GuiObject"), Nodes.as(w.node:FindFirstChild("Header"), "GuiObject")
		local primary = Nodes.as(cells:FindFirstChild("name"), "Frame")
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(assert(primary:FindFirstChild("Undisclosed", true))),
			"TextBounds",
			w.engine.types.Vector2.new(172, 16)
		)
		expect(Nodes.as(header:FindFirstChild("name"), "Frame").Visible):toBe(true)
		expect(Nodes.as(header:FindFirstChild("rating"), "Frame").Visible):toBe(false)
		expect(primary.Size.X.Offset >= 188):toBe(true)
		expect(Nodes.as(primary:FindFirstChild("Value", true), "TextLabel").TextWrapped):toBe(false)
		expect(
			Nodes.as(Nodes.as(cells:FindFirstChild("artist"), "Frame"):FindFirstChild("Value", true), "TextLabel").TextWrapped
		):toBe(false)
		local rating =
			Nodes.as(Nodes.as(cells:FindFirstChild("rating"), "Frame"):FindFirstChild("LocalRating", true), "TextBox")
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(rating),
			"AbsoluteSize",
			w.engine.types.Vector2.new(144, 100)
		)
		expect(row.Size.Y.Offset):toBe(44)
		Nodes.fire(Nodes.as(row:FindFirstChild("Details", true), "TextButton").Activated)
		expect(assert(Nodes.as(cells:FindFirstChild("rating"), "Frame"):FindFirstChild("LocalRating", true))):toBe(
			rating
		)
		expect(
			Nodes.as(Nodes.as(w.screen, "GuiBase2d"):FindFirstChild("Popup", true), "GuiBase2d")
				:FindFirstChild("rating", true) ~= nil
		):toBe(true)
		Nodes.fire(Nodes.as(find(w.screen, "DetailRating"), "TextButton").Activated)
		expect(detailChanges):toBe(1)
		expect(builds):toBe(1)
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			w.engine.types.Vector2.new(800, 240)
		)
		expect(assert(Nodes.as(cells:FindFirstChild("rating"), "Frame"):FindFirstChild("LocalRating", true))):toBe(
			rating
		)
		expect(rating.Text):toBe("Local edit")
		expect(builds):toBe(1)
		w.stop()
	end)

	scenario("includes native pseudo padding in primary text space", function()
		local w = stage(function(UI)
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: string, name: string, artist: string }, string> =
				{
					from = { { id = "neon", name = "Neon Straightaway", artist = "Chrome Coyote" } },
					key = "id",
					editing = true,
					selectionMode = "multiple",
					reorderable = true,
					onReorder = function() end,
					columns = {
						{ id = "name", minWidth = 90, wrap = false },
						{ id = "artist", minWidth = 72, priority = 1, wrap = false },
						{ id = "rating", width = 144, priority = 2 },
					},
				}
			return UI.Table(tableSpec)
		end)
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(w.input),
			"PreferredInput",
			w.engine.types.Enum.PreferredInput.Touch
		)
		local body = Nodes.as(w.node:FindFirstChild("Body"), "ScrollingFrame")
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			w.engine.types.Vector2.new(353, 240)
		)
		local cells = Nodes.as(
			cellRow(Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild("neon"), "Frame")),
			"Frame"
		)
		local primary = Nodes.as(cells:FindFirstChild("name"), "Frame")
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(primary:FindFirstChild("Undisclosed", true)),
			"TextBounds",
			w.engine.types.Vector2.new(116, 16)
		)
		local inset = assert(w.node:FindFirstChild("CellTextInsets"))
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(inset),
			"AbsoluteSize",
			w.engine.types.Vector2.new(24, 16)
		)
		expect(primary.Size.X.Offset >= 140):toBe(true)
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(inset),
			"AbsoluteSize",
			w.engine.types.Vector2.new(40, 16)
		)
		expect(primary.Size.X.Offset >= 156):toBe(true)
		expect(
			Nodes.as(Nodes.as(w.node:FindFirstChild("Header"), "ScrollingFrame"):FindFirstChild("artist"), "Frame").Visible
		):toBe(false)
		w.stop()
	end)

	scenario("retains a measured column width while its row is outside the viewport", function()
		local wide = { id = "wide", name = "A long name" }
		local short = { id = "short", name = "Short" }
		local rows = Compose.cell({ wide, short })
		local w = stage(function(UI)
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: string, name: string }, string> = {
				from = rows,
				key = "id",
				itemSize = 40,
				overscan = 0,
				columns = {
					{ id = "name", minWidth = 90 },
					{ id = "artist", minWidth = 72, priority = "always" },
				},
			}
			return UI.Table(tableSpec)
		end)
		local body = Nodes.as(w.node:FindFirstChild("Body"), "ScrollingFrame")
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			w.engine.types.Vector2.new(400, 40)
		)
		local items = Nodes.as(body:FindFirstChild("Items"), "Frame")
		local row = Nodes.as(items:FindFirstChild("wide"), "Frame")
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(
				Nodes.as(Nodes.as(cellRow(row), "Frame"):FindFirstChild("name"), "Frame")
					:FindFirstChild("Undisclosed", true)
			),
			"TextBounds",
			w.engine.types.Vector2.new(200, 16)
		)
		local header =
			Nodes.as(Nodes.as(w.node:FindFirstChild("Header"), "ScrollingFrame"):FindFirstChild("name"), "Frame")
		local widest = header.Size.X.Offset
		body.CanvasPosition = w.engine.types.Vector2.new(0, 40)
		expect(items:FindFirstChild("wide")):toBeNil()
		expect(header.Size.X.Offset):toBe(widest)
		rows:set({ short })
		expect(header.Size.X.Offset):toBeLessThan(widest)
		local recycled = Nodes.as(items:FindFirstChild("short"), "Frame")
		local label = Nodes.as(
			Nodes.as(Nodes.as(cellRow(recycled), "Frame"):FindFirstChild("name"), "Frame")
				:FindFirstChild("Undisclosed", true),
			"TextLabel"
		)
		expect(label.Text):toBe("Short")
		w.engine.environment.poke(VerifyRoblox.assertInstance(label), "TextBounds", w.engine.types.Vector2.new(100, 16))
		expect(header.Size.X.Offset):toBeLessThan(widest)
		rows:set({ wide, short })
		expect(header.Size.X.Offset):toBe(widest)
		w.stop()
	end)
end
