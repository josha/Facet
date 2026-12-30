--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local Compose = require("./native_collections_row_action_fixtures").Compose
	local stage = require("./native_collections_row_action_fixtures").stage
	local span = require("./native_collections_row_action_fixtures").span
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
	local function expectAligned(table_: Frame, key_: string, columns: { string })
		local header, body =
			Nodes.as(table_:FindFirstChild("Header"), "ScrollingFrame"),
			Nodes.as(table_:FindFirstChild("Body"), "ScrollingFrame")
		local rowNode = Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild(key_), "Frame")
		local row = Nodes.as(cellRow(rowNode), "Frame")
		local x, width = span(rowNode, row, body.CanvasPosition.X)
		expect(x):toBe(header.Position.X.Offset)
		expect(width):toBe(header.Size.X.Offset)
		expectSameColumns(header, row, columns)
	end

	describe("native parity weaker tables", function() end)

	describe("Table edit layout frames", function()
		for _, width in { 390, 320 } do
			it(`keeps header and body cell rectangles together through Edit and Done at {width}`, {
				id = `native_collections::Table edit layout frames::keeps header and body cell rectangles together through Edit and Done at {width}`,
				run = function()
					local editing = Compose.cell(false)
					local now = 0
					local w = stage(function(UI, Host)
						local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: string, name: string, artist: string }, string> =
							{
								from = { { id = "neon", name = "Neon Straightaway", artist = "Chrome Coyote" } },
								key = "id",
								editing = editing,
								selectionMode = "multiple",
								reorderable = true,
								deletable = true,
								onReorder = function() end,
								onDelete = function() end,
								columns = {
									{ id = "name", minWidth = 90, wrap = false },
									{ id = "artist", minWidth = 72, priority = 1, wrap = false },
									{ id = "rating", width = 144, priority = 2 },
								},
							}
						return UI.Table(tableSpec)
					end, { motionLevel = "normal" }, function()
						return now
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
						w.engine.types.Vector2.new(width, 240)
					)
					local row =
						Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild("neon"), "Frame")
					row.Size = w.engine.types.UDim2.fromOffset(width, 44)
					for _, label in row:GetDescendants() do
						if label.Name == "Undisclosed" then
							w.engine.environment.poke(VerifyRoblox.assertInstance(label), "TextFits", true)
						end
					end
					local function sample()
						expectAligned(w.node, "neon", { "name", "artist", "rating" })
						local header, cells =
							Nodes.as(w.node:FindFirstChild("Header"), "ScrollingFrame"), Nodes.as(cellRow(row), "Frame")
						local left, lane = span(row, cells, 0)
						local offset = 0
						for _, column in { "name", "artist", "rating" } do
							local top, value =
								Nodes.as(header:FindFirstChild(column), "Frame"),
								Nodes.as(cells:FindFirstChild(column), "Frame")
							if top.Visible then
								local topWidth = top.Size.X.Scale * header.Size.X.Offset + top.Size.X.Offset
								local cellWidth = value.Size.X.Scale * lane + value.Size.X.Offset
								expect(left + offset):toBe(header.Position.X.Offset + offset)
								expect(cellWidth):toBe(topWidth)
								offset += topWidth
							end
						end
						expect(offset <= lane):toBe(true)
						expect(left + lane <= width):toBe(true)
						local mark = Nodes.maybe(row:FindFirstChild("SelectMark", true), "Frame")
						if mark and mark.Visible then
							expect(left >= 44):toBe(true)
						end
					end
					for _, mode in { false, true, false } do
						editing:set(mode)
						sample()
						for _ = 1, 30 do
							now += 1 / 30
							w.engine.heartbeat:Fire(1 / 30)
							sample()
						end
					end
					w.stop()
				end,
			})
		end
	end)

	describe("Table narrow column policy", function()
		require("./native_collections_secondary_columns")(verifyHarness)
		require("./native_collections_measured_widths")(verifyHarness)
	end)
end
