--!strict
type OrderedControls = typeof(require("@repo/tools/typecheck/aliases").OrderedControls)
type RowActions = typeof(require("@repo/tools/typecheck/aliases").RowActions)
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type TableColumn = typeof(require("@repo/tools/typecheck/aliases").TableColumnOf<<Row, string>>())
type CollectionStatus = typeof(require("@repo/tools/typecheck/aliases").CollectionStatus)
type ExampleContext = typeof(require("@repo/examples/types").Context)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
export type Row = {
	id: string,
	label: string?,
	lines: number?,
	description: string?,
	from: string?,
	subject: string?,
	preview: string?,
	read: boolean?,
	flagged: boolean?,
	n: number?,
	team: string?,
	best: string?,
}
export type Options = {
	name: string,
	title: string?,
	count: number?,
	rows: { Row }?,
	measure: boolean?,
	variable: boolean?,
	grid: boolean?,
	horizontal: boolean?,
	table: boolean?,
	mail: boolean?,
	actions: boolean?,
	list: boolean?,
	editable: boolean?,
	entrants: boolean?,
	columns: { TableColumn }?,
}
type Flags = { [string]: boolean }

return function(ctx: ExampleContext, options: Options)
	local Host, UI, Compose = ctx.Host, ctx.UI, ctx.Compose
	local D, D2, E, V2 = ctx.types.UDim, ctx.types.UDim2, ctx.types.Enum, ctx.types.Vector2
	local initial: { Row } = options.rows or {}
	for index = 1, if options.rows then 0 else options.count or 0 do
		initial[index] = {
			id = tostring(index),
			label = (if options.variable or options.measure then "Post " else "Item ") .. index,
			lines = (index - 1) % 4 + 1,
			description = if options.variable
				then string.rep(`A line from post {index}.\n`, (index - 1) % 4) .. `The final line of post {index}.`
				else string.rep(`A sentence about post {index}. `, (index * 3) % 7 + 1),
		}
	end
	local noSelection: Flags = {}
	local nothing: string? = nil
	local rows: Value<{ Row }> = Compose.cell(initial)
	local selection: Value<Flags> = Compose.cell(noSelection)
	local selected: Value<string?> = Compose.cell(nothing)
	local columns, textOffset, variable = Compose.cell(4), Compose.cell(0), Compose.cell(true)
	local editing, moves = Compose.cell(false), Compose.cell(0)
	local mounted, built = Compose.cell(0), Compose.cell(0)
	local idle: CollectionStatus = {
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
	local status: Value<CollectionStatus> = Compose.cell(idle)
	local controls: OrderedControls = {}
	local noToken: {}? = nil
	local coordinator: Value<{}?> = Compose.cell(noToken)
	local titleLine, bodyLine = Compose.cell(21), Compose.cell(18)
	local noFlags: Flags = {}
	local readRows: Value<Flags> = Compose.cell(noFlags)
	local flaggedRows: Value<Flags> = Compose.cell(noFlags)
	local viewport: { body: ScrollingFrame? } = {}
	local function seedFlags()
		local reads: Flags, flags: Flags = {}, {}
		for _, item in initial do
			reads[item.id], flags[item.id] = item.read == true, item.flagged == true
		end
		readRows:set(reads)
		flaggedRows:set(flags)
	end
	seedFlags()
	local function markRead(key: string)
		local value = table.clone(readRows:peek())
		value[key] = true
		readRows:set(value)
	end
	local function flag(key: string)
		local value = table.clone(flaggedRows:peek())
		value[key] = not value[key]
		flaggedRows:set(value)
	end
	local function remove(key: string)
		local nextRows: { Row } = {}
		for _, item in rows:peek() do
			if item.id ~= key then
				table.insert(nextRows, item)
			end
		end
		rows:set(nextRows)
	end
	local function reorder(keys: { string }, slot: number)
		local carried: { Row } = {}
		local remaining: { Row } = {}
		for _, item in rows:peek() do
			table.insert(if table.find(keys, item.id) then carried else remaining, item)
		end
		for index, item in carried do
			table.insert(remaining, slot + index, item)
		end
		rows:set(remaining)
		moves:set(moves:peek() + 1)
	end
	local function edit()
		editing:set(not editing:peek())
	end
	local function actions(key: string): RowActions
		local leading: { RowAction } = {
			{
				id = "read",
				label = "Mark read",
				icon = "checkmark",
				onActivate = function()
					markRead(tostring(key))
				end,
			},
		}
		local trailing: { RowAction } = {
			{
				id = "delete",
				label = "Delete",
				icon = "trash",
				role = "destructive",
				onActivate = function()
					remove(key)
				end,
			},
			{
				id = "flag",
				label = "Flag",
				icon = "flag",
				onActivate = function()
					flag(key)
				end,
			},
		}
		return {
			Name = "Row_" .. key,
			coordinator = coordinator,
			editing = editing,
			fullSwipe = true,
			leading = leading,
			trailing = trailing,
		}
	end
	local function observe(node: Instance, property: string, read: () -> Vector2): Value<Vector2>
		local value: Value<Vector2> = Compose.cell(read())
		local connection = node:GetPropertyChangedSignal(property):Connect(function()
			value:set(read())
		end)
		Compose.cleanup(function()
			connection:Disconnect()
		end)
		return value
	end
	local extents = Compose.formula(function(use: Use): { [string]: number }
		local result: { [string]: number } = {}
		if options.variable then
			local titleHeight = math.max(use(titleLine), math.ceil((15 + use(textOffset)) * 1.35))
			local bodyHeight = math.max(use(bodyLine), math.ceil((13 + use(textOffset)) * 1.35))
			for _, item in use(rows) do
				result[item.id] = if use(variable) then 24 + titleHeight + bodyHeight * (item.lines or 1) else 84
			end
		end
		return result
	end)
	local function mailBody(current: ReadOnlyValue<Row>, key: ReadOnlyValue<unknown>, sender: boolean): GuiObject
		local function words(read: (Row) -> string?): (Use) -> string
			return function(use: Use): string
				return read(use(current)) or ""
			end
		end
		return Host.Frame "Mail" {
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.UIPadding { PaddingLeft = D.new(0, 4), PaddingRight = D.new(0, 4) },
			Host.UIListLayout {
				FillDirection = E.FillDirection.Horizontal,
				VerticalAlignment = E.VerticalAlignment.Center,
				SortOrder = E.SortOrder.LayoutOrder,
				Padding = D.new(0, 8),
			},
			UI.StatusIndicator "Unread" {
				LayoutOrder = 1,
				form = "dot",
				status = "accent",
				name = "Unread",
				Visible = function(use: Use)
					return not use(readRows)[tostring(use(key))]
				end,
			},
			Host.Frame "Text" {
				LayoutOrder = 2,
				BackgroundTransparency = 1,
				Size = D2.fromScale(0, 1),
				Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
				Host.UIListLayout {
					SortOrder = E.SortOrder.LayoutOrder,
					VerticalAlignment = E.VerticalAlignment.Center,
					Padding = D.new(0, 2),
				},
				UI.Text "From" {
					LayoutOrder = 1,
					Visible = sender,
					text = words(function(item: Row): string?
						return item.from
					end),
					textRole = "body",
					truncate = "end",
				},
				UI.Text "Subject" {
					LayoutOrder = 2,
					text = words(function(item: Row): string?
						return item.subject
					end),
					textRole = "label",
					truncate = "end",
				},
				UI.Text "Preview" {
					LayoutOrder = 3,
					text = words(function(item: Row): string?
						return item.preview
					end),
					textRole = "caption",
					role = "secondary",
					truncate = "end",
				},
			},
			UI.Image "Flag" {
				LayoutOrder = 3,
				Size = D2.fromOffset(16, 16),
				tint = ctx.types.Color3.fromRGB(214, 64, 56),
				image = function(use: Use): string
					local theme = ctx.theme
					local package = if theme then use(theme) else ctx.Facet.themes.neutralPackage()
					local icon = ctx.Facet.themes.resolveIcon(package, "flag")
					return if type(icon) == "string" then icon else ""
				end,
				Visible = function(use: Use)
					return use(flaggedRows)[tostring(use(key))] == true
				end,
			},
		}
	end
	local function jump(index: number?)
		local offsetOf = controls.offsetOf
		local frame = viewport.body
		if not frame or not offsetOf then
			return
		end
		local extent = if options.horizontal then frame.AbsoluteWindowSize.X else frame.AbsoluteWindowSize.Y
		local offset = offsetOf(math.clamp(index or 50, 1, #rows:peek()), "start", extent)
		frame.CanvasPosition = if options.horizontal then V2.new(offset, 0) else V2.new(0, offset)
	end
	local function reverse()
		local value = table.clone(rows:peek())
		for i = 1, math.floor(#value / 2) do
			value[i], value[#value - i + 1] = value[#value - i + 1], value[i]
		end
		rows:set(value)
	end
	local function reset()
		rows:set(initial)
		selection:set({})
		selected:set(nil)
		editing:set(false)
		moves:set(0)
		seedFlags()
		if viewport.body then
			viewport.body.CanvasPosition = V2.zero
		end
	end
	local function selectRange()
		local value: Flags = {}
		for _, item in rows:peek() do
			local n = item.n or 0
			if n >= 900 and n <= 1100 then
				value[item.id] = true
			end
		end
		selection:set(value)
	end
	local function moveFar()
		local index
		for at, item in rows:peek() do
			if item.id == "e1500" then
				index = at
				break
			end
		end
		if index and index > 1 then
			reorder({ "e1500" }, index - 2)
		end
	end
	local function itemKey(item: Row): string
		return item.id
	end
	local function onDelete(keys: { read [number]: unknown })
		for _, key in keys do
			remove(tostring(key))
		end
	end
	local function onActivate(_: Row, key)
		selected:set(tostring(key))
		if options.mail then
			markRead(tostring(key))
		end
	end
	local function rowActions(_: ReadOnlyValue<Row>, key): RowActions
		return actions(tostring(key))
	end
	local function onCellChange(key, column: string, value: unknown)
		local nextRows: { Row } = table.clone(rows:peek())
		for index, item in nextRows do
			if item.id == tostring(key) then
				local nextItem = table.clone(item)
				local text = if type(value) == "string" then value else nil
				if column == "team" then
					nextItem.team = text
				elseif column == "best" then
					nextItem.best = text
				elseif column == "label" then
					nextItem.label = text
				end
				nextRows[index] = nextItem
			end
		end
		rows:set(nextRows)
	end
	local mailColumns: { TableColumn } = {
		{
			id = "from",
			label = "From",
			width = 170,
			minWidth = 100,
			value = function(item: Row): string?
				return item.from
			end,
		},
		{
			id = "subject",
			label = "Subject",
			minWidth = 160,
			render = function(current: ReadOnlyValue<Row>, _: unknown, key: ReadOnlyValue<string>): GuiObject
				return mailBody(current, key, false)
			end,
		},
	}

	return {
		Host = Host,
		UI = UI,
		Compose = Compose,
		D = D,
		D2 = D2,
		E = E,
		V2 = V2,
		rows = rows,
		selection = selection,
		selected = selected,
		columns = columns,
		textOffset = textOffset,
		variable = variable,
		editing = editing,
		moves = moves,
		mounted = mounted,
		built = built,
		status = status,
		controls = controls,
		coordinator = coordinator,
		titleLine = titleLine,
		bodyLine = bodyLine,
		readRows = readRows,
		flaggedRows = flaggedRows,
		viewport = viewport,
		markRead = markRead,
		reorder = reorder,
		edit = edit,
		actions = actions,
		observe = observe,
		extents = extents,
		mailBody = mailBody,
		jump = jump,
		reverse = reverse,
		reset = reset,
		selectRange = selectRange,
		moveFar = moveFar,
		onDelete = onDelete,
		onActivate = onActivate,
		rowActions = rowActions,
		onCellChange = onCellChange,
		mailColumns = mailColumns,
	}
end
