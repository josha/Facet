--!strict
--!native
local createTree = require("./collection_tree")
local ListTypes = require("./collections")
local layoutKit = require("./layout_kit")
local reorder = require("./collection_reorder")
local createMetrics = require("./collection_table_metrics")
local createColumns = require("./collection_table_columns")
local createHeader = require("./collection_table_header")
local createRows = require("./collection_table_rows")
local createToolbar = require("./collection_table_toolbar")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")
local tableEditors = require("./collection_table_editors")
local CollectionProps = require("./collection_props")
local ControlTypes = require("./control_types")
local preparePaint = require("./collection_paint")

local EMPTY_STATUS: ComposeTypes.OrderedCollectionStatus = {
	mode = "windowed",
	direction = "vertical",
	total = 0,
	retained = 0,
	first = 0,
	last = 0,
	firstRow = 0,
	lastRow = 0,
	rowCount = 0,
	extent = 0,
	following = false,
	measured = 0,
}

return function(ctx: Types.Context, UI: ControlTypes.Controls, buildList: ListTypes.BuildList): ()
	local lists = layoutKit.of(ctx)
	local editors = tableEditors(ctx, UI)
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local read = ctx.read
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local behavior = {
		"children",
		"expanded",
		"onExpansionChange",
		"indent",
		"from",
		"selectionFrom",
		"selectionIndicator",
		"focusPolicy",
		"restoreFocus",
		"initialFocus",
		"autoFocus",
		"wrapFocus",
		"maxRetained",
		"onReachEnd",
		"key",
		"columns",
		"itemSize",
		"gap",
		"overscan",
		"sort",
		"onSortChange",
		"widths",
		"onWidthsChange",
		"selection",
		"selectionMode",
		"onSelectionChange",
		"onActivate",
		"rowLabel",
		"rowActions",
		"headerHeight",
		"status",
		"controls",
		"focus",
		"disabled",
		"measure",
		"measured",
		"follow",
		"followThreshold",
		"reducedMotion",
		"reorderable",
		"collectionId",
		"drag",
		"drop",
		"rowDrop",
		"onReorder",
		"movable",
		"selectable",
		"editing",
		"scrolls",
		"mode",
		"snap",
		"recycle",
		"header",
		"dragLabel",
		"autoscroll",
		"direction",
		"onCellChange",
		"alternatingRows",
		"deletable",
		"rowDeletable",
		"onDelete",
	}
	local function create<V, K>(spec: CollectionTypes.TableShape<V, K>, keyOf: (V, number) -> K): Frame
		assert(spec.columns ~= nil, "Facet.Table requires columns")
		assert(spec.direction == nil or spec.direction == "vertical", "Facet.Table rows run vertically")
		local manageable = spec.reorderable == true or spec.deletable == true
		local ownsToggle = manageable and spec.editing == nil and spec.header ~= false
		local editing: Types.Input<boolean>? = if ownsToggle then Compose.cell(false) else spec.editing
		local rowPolicySpec = table.clone(spec)
		rowPolicySpec.editing = editing
		Compose.watch(function(use: ComposeTypes.Use)
			editors.check(read<<{ CollectionTypes.TableColumn<V, K> }>>(spec.columns, use), spec.onCellChange)
		end)
		local sort = spec.sort or Compose.cell<<CollectionTypes.Sort?>>(nil)
		local widths = spec.widths or Compose.cell<<{ [string]: number }>>({})
		local selection = spec.selection or Compose.cell<<CollectionTypes.Selection<K>>>({})
		local status = (
			spec.status or Compose.cell(EMPTY_STATUS)
		) :: ComposeTypes.Value<ComposeTypes.OrderedCollectionStatus>
		if status:peek() == nil then
			status:set(EMPTY_STATUS)
		end
		local contentExtent = Compose.formula(function(use: ComposeTypes.Use): number
			local current = use(status)
			return if current then current.extent else 0
		end)
		local coordinator: ComposeTypes.Value<{}?> = Compose.cell(nil :: {}?)
		local queries: ComposeTypes.OrderedCollectionControls<K> = spec.controls or {}
		local body: ScrollingFrame
		local unitScale = Compose.cell(1)
		local rowMeasures: ComposeTypes.Value<{ [K]: number }> = Compose.cell({})
		local actionGutters: ComposeTypes.Value<{ [K]: number }> = Compose.cell({})
		local headerMeasures: ComposeTypes.Value<{ [string]: number }> = Compose.cell({})
		local truncatedRows: ComposeTypes.Value<{ [K]: { [string]: boolean } }> = Compose.cell({})
		local mountedRows: { [K]: number } = {}
		local metrics = createMetrics(ctx, spec, ownsToggle, unitScale, headerMeasures)
		local minimumRow, toolbarHeight, headerHeight = metrics.minimumRow, metrics.toolbarHeight, metrics.headerHeight
		local topHeight, textInsets = metrics.topHeight, metrics.textInsets
		local function field(item: V, column: CollectionTypes.TableColumn<V, K>): unknown
			if column.value then
				return column.value(item)
			end
			if type(item) == "table" then
				return (item :: { [string]: unknown })[column.id]
			end
			return nil
		end
		local ascending: {
			rows: { V },
			column: CollectionTypes.TableColumn<V, K>,
			items: { V },
			values: { unknown },
		}? =
			nil
		local function sortRows(rows: { V }, use: ComposeTypes.Use): { V }
			local order = use(sort)
			if order == nil then
				return rows
			end
			local column: CollectionTypes.TableColumn<V, K>?
			for _, candidate in read<<{ CollectionTypes.TableColumn<V, K> }>>(spec.columns, use) do
				if candidate.id == order.column then
					column = candidate
					break
				end
			end
			if column == nil then
				return rows
			end
			local items: { V }, values: { unknown }
			local cached = ascending
			if cached ~= nil and cached.rows == rows and cached.column == column then
				items = cached.items
				values = cached.values
			else
				local count = #rows
				local order = table.create<<number>>(count)
				local rawValues = table.create<<unknown>>(count)
				local numValues = table.create<<number>>(count)
				local allNumbers = true
				for index = 1, count do
					order[index] = index
					local value = field(rows[index], column)
					rawValues[index] = value
					if type(value) == "number" then
						numValues[index] = value
					else
						allNumbers = false
					end
				end
				if allNumbers then
					table.sort(order, function(a: number, b: number): boolean
						local va, vb = numValues[a], numValues[b]
						if va == vb then
							return a < b
						end
						return va < vb
					end)
				else
					local texts: { [number]: string } = {}
					for index = 1, count do
						local value = rawValues[index]
						if value ~= nil and type(value) ~= "number" then
							texts[index] = if type(value) == "string" then value else tostring(value)
						end
					end
					table.sort(order, function(a: number, b: number): boolean
						local va, vb = rawValues[a], rawValues[b]
						if va == vb then
							return a < b
						end
						if va == nil then
							return true
						elseif vb == nil then
							return false
						end
						if type(va) == "number" and type(vb) == "number" then
							return va < vb
						end
						local la = texts[a] or tostring(va)
						local lb = texts[b] or tostring(vb)
						return la < lb
					end)
				end
				items = table.create<<V>>(count)
				values = table.create<<unknown>>(count)
				for index = 1, count do
					local src = order[index]
					items[index], values[index] = rows[src], rawValues[src]
				end
				ascending = { rows = rows, column = column, items = items, values = values }
			end
			if order.direction ~= "descending" then
				return table.clone(items)
			end
			local result: { V } = table.create(#items)
			local stop = #items
			while stop >= 1 do
				local first = stop
				while first > 1 and values[first - 1] == values[stop] do
					first -= 1
				end
				table.move(items, first, stop, #result + 1, result)
				stop = first - 1
			end
			return result
		end
		local tree = if spec.children then createTree(ctx, UI, spec, keyOf, sortRows) else nil
		if tree then
			tree.columnar = true
		end
		local ordered = if tree
			then tree.from
			else Compose.formula(function(use: ComposeTypes.Use): { V }
				return sortRows(read<<{ V }>>(spec.from, use), use)
			end)
		local layout = createColumns(ctx, spec, widths, truncatedRows, metrics, ordered, keyOf, field, unitScale)
		Compose.watch(function(use: ComposeTypes.Use)
			use(layout.viewportWidth)
			use(layout.fillWidth)
			use(layout.collapsed)
			use(widths)
			read(if tree then tree.all else spec.from, use)
			local kept, pruned = {}, false
			for key, cells in truncatedRows:peek() do
				if mountedRows[key] then
					kept[key] = cells
				else
					pruned = true
				end
			end
			if pruned then
				truncatedRows:set(kept)
			end
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			local rows = read(if tree then tree.all else spec.from, use)
			if next(rowMeasures:peek()) == nil then
				return
			end
			local valid: { [K]: boolean } = {}
			for index, item in rows do
				valid[keyOf(item, index)] = true
			end
			local sizes: { [K]: number } = {}
			local changed = false
			for key, height in rowMeasures:peek() do
				if valid[key] then
					sizes[key] = height
				else
					changed = true
				end
			end
			if changed then
				rowMeasures:set(sizes)
			end
		end)
		local viewportWidth, narrowest, disclosureWidth = layout.viewportWidth, layout.narrowest, layout.disclosureWidth
		local headerCells = createHeader(ctx, UI, spec, sort, widths, headerMeasures, metrics, layout)
		local editor: reorder.Editor<V, K>? = nil
		local function reorderGutter(use: ComposeTypes.Use): number
			return if editor then use(editor.leading) else 0
		end
		local function trailingGutter(use: ComposeTypes.Use): number
			local gutter = 0
			for _, width in use(actionGutters) do
				gutter = math.max(gutter, width)
			end
			return (if editor then use(editor.trailing) else 0) + gutter
		end
		local window = Compose.cell(V2.zero)
		local scrolledX = Compose.cell(0)
		local function laneWidth(use: ComposeTypes.Use): number?
			local width = use(layout.fillWidth)
			return if width > 0 then math.max(use(narrowest), width - use(disclosureWidth)) else nil
		end
		local headerLayout = lists.list({}, false)
		local headerProps: Types.ScrollingFrameProps = {
			Name = "Header",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Selectable = false,
			ScrollingDirection = E.ScrollingDirection.X,
			ScrollBarThickness = 0,
			CanvasSize = D2.fromOffset(0, 0),
			Visible = spec.header ~= false,
			Size = function(use: ComposeTypes.Use)
				return D2.new(1, 0, 0, use(headerHeight))
			end,
			headerLayout,
			headerCells,
		}
		local header = Host.ScrollingFrame(headerProps)
		local headerExtent = ctx.observe.AbsoluteContentSize(headerLayout)
		local selectable = (
			spec.selectionMode or (if spec.selection or spec.onSelectionChange then "single" else "none")
		) ~= "none"
		if spec.drag or spec.drop or manageable or (spec.editing ~= nil and selectable) then
			editor = reorder(ctx, UI, spec, ordered, keyOf, queries, function()
				return body
			end, selection, sort, editing, false, if tree then tree.location else nil, true)
		end
		local rows = createRows<<V, K>>(ctx, UI, {
			spec = spec,
			rowPolicySpec = rowPolicySpec,
			selection = selection,
			coordinator = coordinator,
			rowMeasures = rowMeasures,
			actionGutters = actionGutters,
			truncatedRows = truncatedRows,
			mountedRows = mountedRows,
			unitScale = unitScale,
			scrolledX = scrolledX,
			editors = editors,
			field = field,
			tree = tree,
			editor = editor,
			laneWidth = laneWidth,
			metrics = metrics,
			layout = layout,
		})
		local bodySpec: CollectionProps.KeyedCollectionSpec<V, K> = {
			Name = "Body",
			Position = function(use: ComposeTypes.Use)
				return D2.fromOffset(0, use(topHeight))
			end,
			Size = function(use: ComposeTypes.Use)
				return if spec.scrolls == false
					then D2.new(1, 0, 0, use(contentExtent))
					else D2.new(1, 0, 1, -use(topHeight))
			end,
			ScrollingEnabled = spec.scrolls ~= false,
			ClipsDescendants = spec.scrolls ~= false,
			mode = if spec.scrolls == false then "all" else spec.mode,
			ScrollingDirection = E.ScrollingDirection.XY,
			VerticalScrollBarInset = if spec.scrolls == false then E.ScrollBarInset.None else E.ScrollBarInset.Always,
			CanvasSize = function(use: ComposeTypes.Use)
				return D2.fromOffset(
					use(headerExtent).X / use(unitScale)
						+ reorderGutter(use)
						+ trailingGutter(use)
						+ use(disclosureWidth),
					use(contentExtent)
				)
			end,
			from = ordered,
			key = keyOf,
			itemSize = minimumRow,
			gap = spec.gap,
			overscan = spec.overscan,
			status = status,
			controls = queries,
			focus = spec.focus,
			focusPolicy = spec.focusPolicy,
			restoreFocus = spec.restoreFocus,
			initialFocus = spec.initialFocus,
			autoFocus = spec.autoFocus,
			wrapFocus = spec.wrapFocus,
			maxRetained = spec.maxRetained,
			onReachEnd = spec.onReachEnd,
			selectionFrom = spec.selectionFrom or (if tree then tree.all else nil),
			selectionIndicator = false,
			rowLabel = spec.rowLabel,
			rowDrop = spec.rowDrop,
			disabled = spec.disabled,
			measure = spec.measure,
			measured = function(use: ComposeTypes.Use)
				local result = table.clone(use(rowMeasures))
				for key, height in result do
					result[key] = math.max(height, use(minimumRow))
				end
				local external = read<<{ [K]: number }>>(spec.measured or {}, use)
				for key, height in external do
					result[key] = height
				end
				return result
			end,
			follow = spec.follow,
			snap = spec.snap,
			recycle = spec.recycle,
			reducedMotion = spec.reducedMotion,
			followThreshold = spec.followThreshold,
			selection = selection,
			selectionMode = spec.selectionMode,
			selectable = spec.selectable,
			onSelectionChange = spec.onSelectionChange,
			onActivate = function(item, key, input, clicks)
				if editor and spec.onActivate == nil and read(editing) ~= true and editor.pickUp(key, input) then
					return
				end
				if spec.onActivate then
					spec.onActivate(item, key, input, clicks)
				elseif tree then
					tree.toggle(key)
				end
			end,
			editing = editing,

			render = rows,
		}
		local previousSort = sort:peek()
		body = buildList(bodySpec, tree, true, function(use: ComposeTypes.Use, viewport): number?
			local rows = read<<{ V }>>(ordered, use)
			local order = use(sort)
			local indexOfKey = queries.indexOfKey
			if order == previousSort or indexOfKey == nil then
				return nil
			end
			for index, item in rows do
				if indexOfKey(keyOf(item, index)) ~= index then
					return nil
				end
			end
			previousSort = order
			local selected = selection:peek()
			for index, item in rows do
				if selected[keyOf(item, index)] then
					local at = assert(queries.placementOf)(index)
					if at.offset < viewport.offset then
						return assert(queries.offsetOf)(index, "start", viewport.size)
					elseif at.offset + at.size > viewport.offset + viewport.size then
						return assert(queries.offsetOf)(index, "end", viewport.size)
					end
					return viewport.offset
				end
			end
			return 0
		end, if spec.reorderable or spec.drag or spec.drop then editor else nil)
		local unit = Host.Frame {
			Name = "LayoutUnit",
			Size = D2.fromOffset(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
		}
		local position, rendered = ctx.observe.CanvasPosition(body), ctx.observe.AbsoluteWindowSize(body)
		local outerSize = ctx.observe.AbsoluteSize(body)
		local scrollBar = runtime.observe(body, "ScrollBarThickness") :: ComposeTypes.ReadOnlyValue<number>
		local unitSize = ctx.observe.AbsoluteSize(unit)
		Compose.watch(function(use: ComposeTypes.Use)
			local scale = use(unitSize).X
			unitScale:set(if scale > 0 then scale else 1)
			local size = use(rendered)
			local logical = if scale > 0 then size / scale else size
			local outer = use(outerSize).X
			if spec.scrolls ~= false and outer > 0 then
				logical = V2.new(math.min(logical.X, math.max(0, outer / use(unitScale) - use(scrollBar))), logical.Y)
			end
			window:set(logical)
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			use(position)
			viewportWidth:set(math.max(0, use(window).X - reorderGutter(use) - trailingGutter(use)))
			coordinator:set(nil)
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			layout.fillWidth:set(
				math.max(0, (use(rendered) / use(unitScale)).X - reorderGutter(use) - trailingGutter(use))
			)
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			scrolledX:set(use(position).X / use(unitScale))
		end)
		local headerCanvas = ctx.observe.AbsoluteCanvasSize(header)
		runtime.connect(header, "Changed", function(property: string)
			if property == "CanvasPosition" and header.CanvasPosition.X ~= body.CanvasPosition.X then
				body.CanvasPosition = V2.new(header.CanvasPosition.X, body.CanvasPosition.Y)
			end
		end)
		runtime.decorate(header, {
			Position = function(use: ComposeTypes.Use)
				return D2.fromOffset(reorderGutter(use), use(toolbarHeight))
			end,
			CanvasSize = function(use: ComposeTypes.Use)
				return D2.fromOffset(use(headerExtent).X / use(unitScale), use(headerHeight))
			end,
			CanvasPosition = function(use: ComposeTypes.Use)
				use(headerCanvas)
				return V2.new(use(position).X, 0)
			end,
			Size = function(use: ComposeTypes.Use)
				local width = (use(rendered) / use(unitScale)).X
				return if width > 0
					then D2.fromOffset(
						math.max(0, width - reorderGutter(use) - trailingGutter(use) - use(disclosureWidth)),
						use(headerHeight)
					)
					else D2.new(
						1,
						-reorderGutter(use) - trailingGutter(use) - use(disclosureWidth),
						0,
						use(headerHeight)
					)
			end,
		})
		local prepare = ctx.config.services.RunService ~= nil
		local ready = Compose.cell(not prepare)
		local props = ctx.props(spec, behavior, {
			Size = function(use: ComposeTypes.Use)
				return if spec.scrolls == false
					then D2.new(1, 0, 0, use(contentExtent) + use(topHeight))
					else D2.fromScale(1, 1)
			end,
			BackgroundTransparency = 1,
			ClipsDescendants = spec.scrolls ~= false,
			unit,
			textInsets,
			ctx.styled(
				Host.Frame {
					Name = "HeaderBand",
					Visible = spec.header ~= false,
					Position = function(use: ComposeTypes.Use)
						return D2.fromOffset(0, use(toolbarHeight))
					end,
					Size = function(use: ComposeTypes.Use)
						return D2.new(1, 0, 0, use(headerHeight))
					end,
				},
				"TableHead"
			),
			header,
			createToolbar(ctx, UI, spec, editing, editor, metrics),
			body,
			if editor then editor.overlay() else nil,
		})
		local fading = (props :: unknown) :: Types.CanvasGroupProps
		if prepare then
			fading.GroupTransparency = function(use: ComposeTypes.Use): number
				return if use(ready) then 0 else 1
			end
		end
		local root = ctx.styled(if prepare then ctx.fade(fading) else Host.Frame(props), "Table")
		local function seedWindow()
			if body.AbsoluteWindowSize.X > 0 and body.AbsoluteWindowSize.Y > 0 then
				return
			end
			local parent: Instance? = root.Parent
			local scale = 1
			local ancestor: Instance? = root
			while ancestor do
				local transform = ancestor:FindFirstChildWhichIsA("UIScale")
				if transform then
					scale *= transform.Scale
				end
				ancestor = ancestor.Parent
			end
			while parent do
				if parent:IsA("GuiObject") and parent.AbsoluteSize.X > 0 and parent.AbsoluteSize.Y > 0 then
					local bounds, authored = parent.AbsoluteSize / math.max(scale, 0.001), root.Size
					unitScale:set(scale)
					window:set(
						V2.new(
							bounds.X * authored.X.Scale + authored.X.Offset,
							math.max(0, bounds.Y * authored.Y.Scale + authored.Y.Offset - topHeight:peek())
						)
					)
					return
				end
				parent = parent.Parent
			end
		end
		runtime.connect(root, "AncestryChanged", seedWindow)
		seedWindow()
		if prepare then
			local painted = preparePaint(ctx, root, nil, true)
			Compose.watch(function(use: ComposeTypes.Use)
				ready:set(use(painted))
			end)
		end
		return root
	end
	local function constructor<V, K>(spec: CollectionProps.TableSpec<V, K>): Frame
		if spec.key == nil then
			return create((spec :: unknown) :: CollectionTypes.TableShape<V, V>, function(item: V, _index: number): V
				return item
			end)
		end
		local key: unknown = spec.key
		if type(key) == "string" then
			assert(key ~= "", "Facet UI.Table: key field must not be empty")
			local fieldSpec = (spec :: unknown) :: CollectionTypes.TableShape<V, string>
			return create(fieldSpec, function(item: V, _index: number): string
				return tostring(((item :: unknown) :: { [string]: unknown })[key])
			end)
		end
		assert(type(key) == "function", "Facet UI.Table: key must be a function or a field name")
		return create((spec :: unknown) :: CollectionTypes.TableShape<V, K>, key :: (V, number) -> K)
	end
	UI.Table = ctx.construct("Table", constructor)
end
