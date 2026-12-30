--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local MenuRows = require("./nav_menu_rows")

return function<V>(
	ctx: Types.Context,
	menuRow: typeof(MenuRows(...)),
	source: ComposeTypes.ReadOnlyValue<MenuRows.AncestorLevel<V>>,
	rowState: MenuRows.RowState,
	place: (ComposeTypes.Use) -> (Vector2, Vector2),
	insets: (ComposeTypes.Use) -> (number, number, number, number),
	extent: ComposeTypes.ReadOnlyValue<Vector2>,
	padding: (ComposeTypes.Use) -> UDim
)
	local Host, Compose = ctx.Host, ctx.Compose
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local path = rowState.path
	local ancestorHeight = Compose.cell(0)
	local ancestor = ctx.styled(
		Host.ScrollingFrame "AncestorMenu" {
			ZIndex = 103,
			CanvasSize = D2.fromOffset(0, 0),
			AutomaticCanvasSize = E.AutomaticSize.Y,
			ScrollingDirection = E.ScrollingDirection.Y,
			ScrollBarThickness = 4,
			Selectable = false,
			BorderSizePixel = 0,
			Size = D2.fromOffset(280, 0),
			AutomaticSize = E.AutomaticSize.Y,
			Position = function(use: ComposeTypes.Use)
				local at = place(use)
				local _, insetTop, _, insetBottom = insets(use)
				local height = use(ancestorHeight)
				return D2.fromOffset(
					at.X - (#use(path) - use(source).depth + 1) * 288,
					math.clamp(at.Y, insetTop + 8, math.max(insetTop + 8, use(extent).Y - insetBottom - 8 - height))
				)
			end,
			Host.UISizeConstraint {
				MaxSize = function(use: ComposeTypes.Use)
					local _, top, _, bottom = insets(use)
					return V2.new(280, math.max(44, use(extent).Y - top - bottom - 16))
				end,
			},
			Host.UIListLayout {
				FillDirection = E.FillDirection.Vertical,
				SortOrder = E.SortOrder.LayoutOrder,
			},
			Host.UIPadding {
				PaddingTop = padding,
				PaddingBottom = padding,
				PaddingLeft = padding,
				PaddingRight = padding,
			},
			Compose.keyed({
				from = function(use: ComposeTypes.Use)
					return use(source).items
				end,
				key = function(item: Nav.MenuItem<V>, index: number)
					return item.id or index
				end,
				render = function(
					row: ComposeTypes.ReadOnlyValue<Nav.MenuItem<V>>,
					index: ComposeTypes.ReadOnlyValue<number>
				)
					return menuRow.ancestor(row, index, source, rowState)
				end,
			}),
		},
		"menu"
	)
	local ancestorSize = ctx.observe.AbsoluteSize(ancestor)
	Compose.watch(function(use: ComposeTypes.Use)
		ancestorHeight:set(use(ancestorSize).Y)
	end)
	return ancestor
end
