--!strict
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
local Facet = require("../../src")
local Compose: ComposeModule = Facet.Compose
type Use = <T>(Facet.ReadOnlyValue<T>) -> T

return function(UI: Facet.Controls, nothing: () -> ())
	local function guiContent(): GuiObject
		return UI.Text { text = "Content" }
	end
	type Row = { id: string, title: string }
	local amber: Row = { id = "a", title = "Amber" }
	local rows: Facet.Value<{ Row }> = Compose.cell({ amber })
	local listSpec: Facet.KeyedCollectionSpec<Row, string> = {
		from = rows,
		key = function(row: Row): string
			return row.id
		end,
		render = function(current: Facet.ReadOnlyValue<Row>): GuiObject
			return UI.Text {
				text = function(use: Use): string
					return use(current).title
				end,
			}
		end,
	}
	local list: ScrollingFrame = UI.VirtualList(listSpec)
	local history: (string) -> (Facet.KeyedCollectionSpec<Row, string>) -> ScrollingFrame = UI.VirtualList
	local historyList: ScrollingFrame = history "History"(listSpec)
	local historyGrid: (Facet.KeyedCollectionSpec<Row, string>) -> ScrollingFrame = UI.VirtualGrid "HistoryGrid"
	local directHistoryList: ScrollingFrame = UI.VirtualList "DirectHistory" {
		from = rows,
		key = function(row: Row): string
			return row.id
		end,
		render = function(current: Facet.ReadOnlyValue<Row>): GuiObject
			return UI.Text { text = current:peek().title }
		end,
	}
	local names: Facet.Value<{ string }> = Compose.cell({ "Amber" })
	local gridSpec: Facet.IdentityCollectionSpec<string> = { from = names, render = guiContent, columns = 2 }
	local grid: ScrollingFrame = UI.VirtualGrid(gridSpec)
	local tableSpec: Facet.KeyedTableSpec<Row, string> = {
		from = rows,
		key = function(row: Row): string
			return row.id
		end,
		columns = {
			{
				id = "title",
				label = "Title",
				value = function(row: Row): string
					return row.title
				end,
			},
		},
	}
	local tableView: GuiObject = UI.Table(tableSpec)
	type TreeRow = { id: string, title: string, children: { TreeRow }? }
	local treeRows: Facet.Value<{ TreeRow }> = Compose.cell({})
	local openKeys: Facet.Value<{ [string]: boolean }> = Compose.cell({})
	local outlineSpec: Facet.KeyedOutlineSpec<TreeRow, string> = {
		from = treeRows,
		key = "id",
		children = "children",
		expanded = openKeys,
		onExpansionChange = function(value: { [string]: boolean })
			openKeys:set(value)
		end,
		onReorder = function(_keys: { string }, _slot: number, _parent: string?) end,
		render = guiContent,
	}
	local outline: ScrollingFrame = UI.Outline(outlineSpec)
	local namedOutlineSpec: Facet.KeyedOutlineSpec<TreeRow, string> = {
		from = treeRows,
		key = function(item: TreeRow): string
			return item.id
		end,
		children = function(item: TreeRow): { TreeRow }?
			return item.children
		end,
		render = guiContent,
	}
	local namedOutline: ScrollingFrame = UI.Outline "Hierarchy"(namedOutlineSpec)
	local fieldListSpec: Facet.KeyedCollectionSpec<Row, string> = { from = rows, key = "id", render = guiContent }
	local fieldList: ScrollingFrame = UI.VirtualList(fieldListSpec)
	local fieldTableSpec: Facet.KeyedTableSpec<Row, string> = {
		from = rows,
		key = "id",
		columns = {
			{
				id = "title",
				label = "Title",
				value = function(row: Row): string
					return row.title
				end,
			},
		},
	}
	local fieldTable: GuiObject = UI.Table(fieldTableSpec)
	local actions: GuiObject = UI.RowActions {
		actionPlacement = "bottom",
		content = guiContent,
		trailing = { { id = "save", label = "Save", onActivate = nothing } },
	}
	return {
		list = list,
		grid = grid,
		fieldList = fieldList,
		fieldTable = fieldTable,
		outline = outline,
		namedOutline = namedOutline,
		tableView = tableView,
		actions = actions,
	}
end
