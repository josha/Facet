--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

type Use = T.Use
type ReadOnlyValue<T> = T.ReadOnlyValue<T>
type Row = { id: string, name: string, laps: number }

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local UDim2 = helpers.native.UDim2
	local NONE = helpers.NONE
	local ART = helpers.ART
	local VIRTUAL_DEMOS = helpers.VIRTUAL_DEMOS
	local ROWS = helpers.ROWS
	local axis = helpers.axis
	local state = helpers.state
	local liveState = helpers.liveState
	local cellState = helpers.cellState
	local logState = helpers.logState
	local changeState = helpers.changeState
	local items = helpers.items
	local reorderRows = helpers.reorderRows
	local deleteRows = helpers.deleteRows
	local transferState = helpers.transferState
	local emptyStatus = helpers.emptyStatus
	local pages: { [string]: PageDefinition } = {
		Table = {
			family = "collections",
			demonstrates = {
				"selectionFrom",
				"selectionIndicator",
				"rowActions",
				"focusPolicy",
				"initialFocus",
				"autoFocus",
				"wrapFocus",
				"maxRetained",
				"onReachEnd",
			},
			cellWidth = 460,
			cellHeight = 260,
			alias = "(Facet) table",
			purpose = "Columns with sorting, resizing, selection, reorder, row actions, priority collapse and virtualization.",
			alternatives = "VirtualList for a single column.",
			scenarios = { "table_virtualized", "row_actions", "collections" },
			snippet = 'UI.Table { from = rows, key = "id", columns = { { id = "name", label = "Track", value = … } } }',
			base = function(c)
				return {
					from = c.cell("rows", ROWS),
					key = "id",
					columns = items {
						{
							id = "name",
							label = "Track",
							value = function(r)
								return r.name
							end,
						},
						{
							id = "laps",
							label = "Laps",
							width = 72,
							priority = 2,
							value = function(r)
								return r.laps
							end,
						},
					},
					Size = UDim2.fromScale(1, 1),
				}
			end,
			axes = { axis("selectionMode", { "none", "single", "multiple" }, false) },
			states = {
				state("no focus restore", { restoreFocus = false }),
				liveState("copy rows by dragging into this collection", transferState),
				liveState("custom cell render", function(c: Context)
					return {
						columns = items {
							{
								id = "name",
								label = "Track",
								render = function(current: ReadOnlyValue<Row>): GuiObject
									return c.UI.Text {
										text = function(use: Use)
											return `▸ {use(current).name}`
										end,
									}
								end,
							},
							{
								id = "laps",
								label = "Laps",
								width = 72,
								value = function(r)
									return r.laps
								end,
							},
						},
					}
				end),
				state("tall rows, header 56, gap 4", { itemSize = 56, headerHeight = 56, gap = 4 }),
				liveState("sorted (controlled)", function(c: Context)
					local sort = c.cell("sort", { column = "laps", direction = "descending" })
					return {
						sort = sort,
						onSortChange = function(s)
							sort:set(s)
							c.log("onSortChange")(s.column, s.direction)
						end,
					}
				end),
				changeState("widths (controlled)", "onWidthsChange", "widths", { name = 220, laps = 90 }, "widths", {
					columns = items {
						{
							id = "name",
							label = "Track",
							minWidth = 120,
							maxWidth = 320,
							value = function(r)
								return r.name
							end,
						},
						{
							id = "laps",
							label = "Laps",
							resizable = false,
							sortable = false,
							value = function(r)
								return r.laps
							end,
						},
					},
				}),
				state("page scrolls (all rows)", { scrolls = false, Size = UDim2.fromScale(1, 0) }),
				state("alternating rows", { alternatingRows = true }),
				liveState("reorderable (drag label)", function(c: Context)
					local rows = c.cell("rows", ROWS)
					return {
						reorderable = true,
						movable = function(r)
							return r.id ~= "1"
						end,
						onReorder = reorderRows(c, rows),
						dragLabel = function(r)
							return r.name
						end,
						from = rows,
					}
				end),
				liveState("reorder + delete (drag, Delete key; Edit on touch/pad)", function(c: Context)
					local rows = c.cell("editRows", ROWS)
					return {
						from = rows,
						selectionMode = "multiple",
						reorderable = true,
						onReorder = reorderRows(c, rows),
						deletable = true,
						rowDeletable = function(r)
							return r.id ~= "1"
						end,
						onDelete = deleteRows(c, rows),
					}
				end),
				liveState("activation + edit mode", function(c: Context)
					return {
						selectionMode = "single",
						onActivate = c.log("onActivate"),
						editing = c.cell("tableEditing", true),
					}
				end),
				liveState("row actions", function(c: Context)
					return {
						rowActions = function()
							return {
								trailing = {
									{
										id = "delete",
										label = "Delete",
										icon = "trash",
										role = "destructive",
										onActivate = c.log("delete"),
									},
								},
							}
						end,
					}
				end),
				changeState(
					"selection (controlled), row 3 unselectable, row 4 disabled",
					"onSelectionChange",
					"selected",
					{ ["2"] = true },
					"selection",
					{
						selectionMode = "multiple",
						selectable = function(r)
							return r.id ~= "3"
						end,
						disabled = function(r)
							return r.id == "4"
						end,
					}
				),
				state("no header", { header = false }),
				state("windowed, overscan 1", { mode = "windowed", overscan = 1 }),
				state("measured rows", { measure = true }),
				state("snap to rows", { snap = "item" }),
				state("follows the end", { follow = "end", followThreshold = 24, arrival = "rise" }),
				state("rebuilt rows", { recycle = false, arrival = "rise" }),
				liveState("status + controls + focus", function(c: Context)
					return { status = emptyStatus(c), controls = {}, focus = {} }
				end),
				state("measured map", { measured = { ["1"] = 72 } }),
				state("reduced motion", { reducedMotion = true }),
				liveState("editable cells", function(c: Context)
					local rows = c.cell("editRows", {
						{ id = "1", name = "Coastal Circuit", laps = 3, night = false, surface = "road" },
						{ id = "2", name = "Canyon Run", laps = 5, night = true, surface = "dirt" },
						{ id = "3", name = "City Loop", laps = 4, night = false, surface = "road" },
					})
					return {
						from = rows,
						columns = items {
							{ id = "name", label = "Track", editor = "text", editLabel = "Rename track" },
							{ id = "laps", label = "Laps", width = 96, editor = "number", min = 1, max = 9, step = 1 },
							{
								id = "night",
								label = "Night",
								width = 64,
								editor = "toggle",
								editable = function(item)
									return item.id ~= "2"
								end,
							},
							{
								id = "surface",
								label = "Surface",
								width = 110,
								editor = "menu",
								options = { { value = "road", label = "Road" }, { value = "dirt", label = "Dirt" } },
							},
						},
						onCellChange = function(key, column, value)
							local nextRows = {}
							for _, row in rows:peek() do
								if row.id == key then
									row = table.clone(row)
									row[column] = value
								end
								table.insert(nextRows, row)
							end
							rows:set(nextRows)
							c.log("onCellChange")(key, column, value)
						end,
					}
				end),
				cellState("empty", "from", "none", {}),
			},
		},
		VirtualList = {
			family = "collections",
			demonstrates = VIRTUAL_DEMOS,
			cellWidth = 280,
			cellHeight = 220,
			alias = "List",
			purpose = "Windowed rows for large data; selection, reorder, row focus and native scroll.",
			alternatives = "A plain VStack for a few rows.",
			scenarios = { "collection_demo", "card_rail", "collections" },
			snippet = 'UI.VirtualList { from = rows, key = "id", render = function(current) … end }',
			base = function(c)
				return {
					from = c.cell("rows", ROWS),
					key = "id",
					itemSize = 44,
					Size = UDim2.fromScale(1, 1),
					onActivate = function(r: Row)
						c.log("onActivate")(r.name)
					end,
					render = function(current: ReadOnlyValue<Row>): GuiObject
						return c.UI.Text {
							text = function(use: Use)
								return use(current).name
							end,
							Size = UDim2.new(1, 0, 0, 44),
						}
					end,
				}
			end,
			axes = {
				axis("selectionMode", { "none", "single", "multiple" }, false),
				axis("snap", { "none", "item" }, false),
				axis("mode", { "windowed", "all" }, false),
			},
			states = {
				state("no focus restore", { restoreFocus = false }),
				state("content clipped", { contentOverflow = "clip" }),
				state("content visible", { contentOverflow = "visible" }),
				state("at most 260 by 160 px", { maxWidth = 260, maxHeight = 160 }),
				state("grows with weight 1", { grow = 1 }),
				liveState("copy rows by dragging into this collection", transferState),
				state("no reorder autoscroll", { reorderable = true, autoscroll = false }),
				state("focus stays on the index", { focusPolicy = "index" }),
				state(
					"cards rail",
					{ direction = "horizontal", itemSize = "cards", cards = { perView = 2, peek = 24 } },
					false
				),
				state("horizontal", { direction = "horizontal", itemSize = 120 }),
				state("measured rows", { measure = true }),
				state("gap 8, overscan 3", { gap = 8, overscan = 3 }),
				state("follows the end", { follow = "end", followThreshold = 24, arrival = "rise" }),
				state("rebuilt rows", { recycle = false }),
				changeState("selection reported", "onSelectionChange", "selection", {}, "selection"),
				liveState("reorder (row 1 fixed)", function(c: Context)
					local rows = c.cell("rows", ROWS)
					return {
						from = rows,
						reorderable = true,
						onReorder = reorderRows(c, rows),
						movable = function(r)
							return r.id ~= "1"
						end,
						dragLabel = function(r)
							return r.name
						end,
					}
				end),
				liveState("reorder + delete (caller Edit)", function(c: Context)
					local rows = c.cell("listEditRows", ROWS)
					return {
						from = rows,
						selectionMode = "multiple",
						reorderable = true,
						onReorder = reorderRows(c, rows),
						deletable = true,
						editing = c.cell("listEditing", false),
						onDelete = deleteRows(c, rows),
					}
				end),
				liveState("row focus + wrap", function(_: Context): Properties
					return { focus = {}, initialFocus = "2", autoFocus = false, wrapFocus = true }
				end),
				state("row 3 unselectable, row 4 disabled", {
					selectionMode = "single",
					selectable = function(r)
						return r.id ~= "3"
					end,
					disabled = function(r)
						return r.id == "4"
					end,
				}),
				logState("reach end reported", { "onReachEnd" }),
				liveState("status + controls", function(c: Context)
					return { status = emptyStatus(c), controls = {}, maxRetained = 8 }
				end),
				state("measured map", { measured = { ["1"] = 72 } }),
				state("reduced motion", { reducedMotion = true }),
				state("cross gap 4", { crossGap = 4 }),
			},
		},
		VirtualGrid = {
			family = "collections",
			demonstrates = VIRTUAL_DEMOS,
			cellWidth = 460,
			cellHeight = 148,
			alias = "Grid (virtualized)",
			purpose = "Windowed grid of cells for large collections.",
			alternatives = "UI.Grid for a few cells.",
			scenarios = { "virtual_grid", "virtual_hgrid", "cards" },
			snippet = 'UI.VirtualGrid { from = games, key = "id", columns = 3, itemSize = 208, render = … }',
			base = function(c)
				return {
					from = c.cell("rows", ROWS),
					key = "id",
					columns = 3,
					itemSize = 64,
					gap = 8,
					Size = UDim2.fromScale(1, 1),
					onActivate = function(r: Row)
						c.log("onActivate")(r.name)
					end,
					render = function(current: ReadOnlyValue<Row>): GuiObject
						return c.UI.Button {
							label = function(use: Use)
								return use(current).name
							end,
							Size = UDim2.fromScale(1, 1),
						}
					end,
				}
			end,
			axes = { axis("columns", { 3, 2, 1 }), axis("snap", { "none", "item" }, false) },
			states = {
				state("no focus restore", { restoreFocus = false }),
				state("rebuilt rows", { recycle = false }),
				state("content clipped", { contentOverflow = "clip" }),
				state("content visible", { contentOverflow = "visible" }),
				state("at most 260 by 160 px", { maxWidth = 260, maxHeight = 160 }),
				state("grows with weight 1", { grow = 1 }),
				liveState("copy rows by dragging into this collection", transferState),
				state("horizontal", { direction = "horizontal", columns = 2, itemSize = 140 }, false),
				state("cross gap 16", { crossGap = 16 }),
				liveState("hug", require("./hug_state")(ROWS, NONE)),
				liveState("selected cards", require("./card_selection_state")(ART)),
				state("minColumns 2", { columns = NONE, minColumnWidth = 260, minColumns = 2 }, false),
			},
		},
	}
	return pages
end
