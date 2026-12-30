--!strict

type RowActions = typeof(require("@repo/tools/typecheck/aliases").RowActions)
type TableColumn = typeof(require("@repo/tools/typecheck/aliases").TableColumnOf<<Row, string>>())
type FrameProps = typeof(require("@repo/tools/typecheck/aliases").FrameProps)
type ExampleContext = typeof(require("@repo/examples/types").Context)
type RowActionsSpec = typeof(require("@repo/tools/typecheck/aliases").RowActionsSpec)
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

return function(ctx: ExampleContext, options: Options)
	local parts = require("./mail_model")(ctx, options)
	local Host = parts.Host
	local UI = parts.UI
	local Compose = parts.Compose
	local D = parts.D
	local D2 = parts.D2
	local E = parts.E
	local V2 = parts.V2
	local rows = parts.rows
	local selection = parts.selection
	local selected = parts.selected
	local columns = parts.columns
	local textOffset = parts.textOffset
	local variable = parts.variable
	local editing = parts.editing
	local moves = parts.moves
	local mounted = parts.mounted
	local built = parts.built
	local status = parts.status
	local controls = parts.controls
	local titleLine = parts.titleLine
	local bodyLine = parts.bodyLine
	local readRows = parts.readRows
	local flaggedRows = parts.flaggedRows
	local viewport = parts.viewport
	local markRead = parts.markRead
	local reorder = parts.reorder
	local edit = parts.edit
	local actions = parts.actions
	local observe = parts.observe
	local extents = parts.extents
	local mailBody = parts.mailBody
	local jump = parts.jump
	local reverse = parts.reverse
	local reset = parts.reset
	local selectRange = parts.selectRange
	local moveFar = parts.moveFar
	local onDelete = parts.onDelete
	local onActivate = parts.onActivate
	local rowActions = parts.rowActions
	local onCellChange = parts.onCellChange
	local mailColumns = parts.mailColumns
	local function page(): Frame
		local collection: GuiObject
		local side = Compose.cell(false)
		local function collectionSize(use: Use): UDim2
			return if use(side) then D2.new(0, 0, 1, 0) else D2.new(1, 0, 0, 0)
		end
		if options.table then
			local unsorted: { column: string, direction: "ascending" | "descending" }? = nil
			local sort: Value<{ column: string, direction: "ascending" | "descending" }?> = Compose.cell(unsorted)
			local noWidths: { [string]: number } = {}
			local widths: Value<{ [string]: number }> = Compose.cell(noWidths)
			local tableView = UI.Table<<Row, string>>({
				from = rows,
				key = "id",
				LayoutOrder = 2,
				Size = collectionSize,
				status = status,
				controls = controls,
				selection = selection,
				selectionMode = "multiple",
				sort = sort,
				widths = widths,
				reorderable = true,
				onReorder = reorder,
				deletable = true,
				onDelete = onDelete,
				onActivate = onActivate,
				itemSize = if options.mail then 76 else nil,
				rowActions = if options.actions then rowActions else nil,
				alternatingRows = if options.editable then true else nil,
				onCellChange = if options.editable then onCellChange else nil,
				columns = options.columns or mailColumns,
			}, "Collection")
			Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill }.Parent = tableView
			collection = tableView
			local found = tableView:FindFirstChild("Body", true)
			viewport.body = if found and found:IsA("ScrollingFrame") then found else nil
		else
			local itemSize: number | (Use) -> number = if options.horizontal
				then 160
				elseif options.mail then 76
				elseif options.measure then 76
				else function(use: Use): number
					return 64 + use(textOffset) * 2
				end
			local build = if options.grid then UI.VirtualGrid else UI.VirtualList
			local list = build "Collection" {
				from = rows,
				key = "id",
				LayoutOrder = 2,
				Size = collectionSize,
				status = status,
				controls = controls,
				render = function(current: ReadOnlyValue<Row>, placement, key): GuiObject
					mounted:set(mounted:peek() + 1)
					built:set(built:peek() + 1)
					Compose.cleanup(function()
						mounted:set(mounted:peek() - 1)
					end)
					if options.variable or options.measure then
						local post = Host.Frame "Post" {
							BackgroundTransparency = 1,
							Size = D2.new(1, 0, 0, 0),
							AutomaticSize = E.AutomaticSize.Y,
							Host.UIPadding {
								PaddingLeft = D.new(0, 10),
								PaddingRight = D.new(0, 10),
								PaddingTop = D.new(0, 10),
								PaddingBottom = D.new(0, 10),
							},
							Host.UIListLayout { Padding = D.new(0, 4), SortOrder = E.SortOrder.LayoutOrder },
							UI.Text "PostTitle" {
								LayoutOrder = 1,
								text = function(use: Use): string
									return use(current).label or ""
								end,
								TextSize = function(use: Use)
									return 15 + use(textOffset)
								end,
								TextWrapped = false,
								TextTruncate = E.TextTruncate.AtEnd,
								Size = D2.new(1, 0, 0, 0),
								AutomaticSize = E.AutomaticSize.Y,
								BackgroundTransparency = 1,
							},
							UI.Text "PostBody" {
								LayoutOrder = 2,
								text = function(use: Use): string
									return use(current).description or ""
								end,
								TextSize = function(use: Use)
									return 13 + use(textOffset)
								end,
								TextWrapped = options.measure == true,
								Size = D2.new(1, 0, 0, 0),
								AutomaticSize = E.AutomaticSize.Y,
								BackgroundTransparency = 1,
							},
						}
						Compose.watch(function(use: Use)
							post.Name = "Post_" .. tostring(use(key))
						end)
						return post
					end
					local button = if options.mail
						then UI.Button {
							Name = function(use: Use): string
								return "Item_" .. tostring(use(key))
							end,
							label = "",
							name = function(use: Use): string
								local item = use(current)
								return (item.subject or "") .. " from " .. (item.from or "")
							end,
							Size = D2.fromScale(1, 1),
							AutomaticSize = E.AutomaticSize.None,
							onActivate = function()
								selected:set(tostring(key:peek()))
								markRead(tostring(key:peek()))
							end,
							mailBody(current, key, true),
						}
						else UI.Button {
							Name = function(use: Use): string
								return "Item_" .. tostring(use(key))
							end,
							label = function(use: Use): string
								return use(current).label or ""
							end,
							TextSize = function(use: Use)
								return 16 + use(textOffset)
							end,
							TextWrapped = true,
							Size = D2.fromScale(1, 1),
							AutomaticSize = E.AutomaticSize.None,
							onActivate = function()
								selected:set(tostring(key:peek()))
							end,
						}
					if options.actions then
						local spec = actions(tostring(key:peek()))
						local rowSpec: RowActionsSpec = {
							Name = spec.Name,
							coordinator = spec.coordinator,
							editing = spec.editing,
							fullSwipe = spec.fullSwipe,
							leading = spec.leading,
							trailing = spec.trailing,
							Size = D2.fromScale(1, 1),
							content = button,
						}
						return UI.RowActions(rowSpec)
					end
					return button
				end,
				itemSize = itemSize,
				mode = if options.list then "all" else "windowed",
				gap = 8,
				columns = columns,
				direction = if options.horizontal then "horizontal" else "vertical",
				measure = options.measure,
				measured = if options.variable then extents else nil,
			}
			Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill }.Parent = list
			collection = list
			viewport.body = list
		end
		local scroller = assert(viewport.body)
		local nativePosition = observe(scroller, "CanvasPosition", function(): Vector2
			return scroller.CanvasPosition
		end)
		local buttons: FrameProps = {
			Name = "Actions",
			LayoutOrder = 2,
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}
		local count = 0
		local function command(
			name: string,
			label: string | (Use) -> string,
			callback: () -> (),
			visible: ((Use) -> boolean)?
		)
			count += 1
			buttons[#buttons + 1] = UI.Button {
				Name = name,
				label = label,
				onActivate = function()
					callback()
				end,
				LayoutOrder = count,
				Visible = visible,
			}
		end
		if options.entrants then
			command("Reveal", "Reveal #1500", function()
				jump(1500)
			end)
			command("Range", "Select 900–1100", selectRange)
			command("Move", "Move #1500 up", moveFar)
		else
			command("Jump", "Jump", function()
				jump(if options.mail then 4 else 50)
			end)
		end
		if options.mail and not options.table then
			local env = UI.environment()
			command(
				"Edit",
				function(use: Use)
					return if use(editing) then "Done" else "Edit"
				end,
				edit,
				function(use: Use)
					return use(env.effectiveInput) ~= "KeyboardAndMouse" or use(editing)
				end
			)
		end
		if options.grid then
			command("Reverse", "Reverse", reverse)
			command("Columns", "Change columns", function()
				columns:set(if columns:peek() == 4 then 2 else 4)
			end)
		end
		if options.variable then
			command("Mode", function(use: Use)
				return if use(variable) then "Variable heights" else "Uniform 84px"
			end, function()
				variable:set(not variable:peek())
			end)
		end
		if options.variable or options.measure then
			for _, offset in { 0, 4, 10, 14 } do
				command("TextOffset" .. offset, "Text +" .. offset, function()
					textOffset:set(offset)
				end)
			end
		elseif options.grid then
			command("TextSize", "Larger text", function()
				textOffset:set(if textOffset:peek() == 0 then 8 else 0)
			end)
		end
		command("Reset", "Reset", reset)
		buttons[#buttons + 1] = Host.UIListLayout {
			FillDirection = E.FillDirection.Horizontal,
			SortOrder = E.SortOrder.LayoutOrder,
			Padding = D.new(0, 8),
			Wraps = true,
		}
		local actionsFrame = Host.Frame(buttons)
		local titleProbe = UI.Text "TitleLineMeasure" {
			Visible = false,
			text = "Ag",
			TextSize = function(use: Use)
				return 15 + use(textOffset)
			end,
			AutomaticSize = E.AutomaticSize.XY,
			Size = D2.fromOffset(0, 0),
		}
		local bodyProbe = UI.Text "BodyLineMeasure" {
			Visible = false,
			text = "Ag",
			TextSize = function(use: Use)
				return 13 + use(textOffset)
			end,
			AutomaticSize = E.AutomaticSize.XY,
			Size = D2.fromOffset(0, 0),
		}
		local function textBounds(probe: GuiObject): Value<Vector2>
			return observe(probe, "TextBounds", function(): Vector2
				return if probe:IsA("TextLabel") then probe.TextBounds else Vector2.zero
			end)
		end
		local titleBounds, bodyBounds = textBounds(titleProbe), textBounds(bodyProbe)
		Compose.watch(function(use: Use)
			titleLine:set(use(titleBounds).Y)
			bodyLine:set(use(bodyBounds).Y)
		end)
		local root = Host.Frame(options.name)({
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.UIPadding {
				PaddingTop = D.new(0, 16),
				PaddingBottom = D.new(0, 16),
				PaddingLeft = D.new(0, 16),
				PaddingRight = D.new(0, 16),
			},
			Host.UIListLayout {
				SortOrder = E.SortOrder.LayoutOrder,
				Padding = D.new(0, 8),
				FillDirection = function(use: Use)
					return if use(side) then E.FillDirection.Horizontal else E.FillDirection.Vertical
				end,
			},
			Host.ScrollingFrame "ToolbarScroll" {
				LayoutOrder = 1,
				Size = function(use: Use)
					return if use(side) then D2.new(0.4, 0, 1, 0) else D2.new(1, 0, 0, 0)
				end,
				AutomaticSize = function(use: Use)
					return if use(side) then E.AutomaticSize.None else E.AutomaticSize.Y
				end,
				CanvasSize = D2.new(0, 0, 0, 0),
				AutomaticCanvasSize = E.AutomaticSize.Y,
				ScrollingDirection = E.ScrollingDirection.Y,
				ScrollBarThickness = function(use: Use)
					return if use(side) then 4 else 0
				end,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Host.Frame "Toolbar" {
					LayoutOrder = 1,
					Size = D2.new(1, 0, 0, 0),
					AutomaticSize = E.AutomaticSize.Y,
					BackgroundTransparency = 1,
					Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder, Padding = D.new(0, 8) },
					UI.Text "Title" {
						LayoutOrder = 1,
						Visible = function(use: Use): boolean
							local source = ctx.viewport
							local viewport = if source then use(source) else nil
							return viewport == nil or viewport.height <= 0 or viewport.height >= 480
						end,
						text = options.title or "",
						textRole = "title",
						TextWrapped = true,
						Size = D2.new(1, 0, 0, 0),
						AutomaticSize = E.AutomaticSize.Y,
						BackgroundTransparency = 1,
					},
					actionsFrame,
					UI.Text "Status" {
						LayoutOrder = 3,
						text = function(use: Use)
							local snapshot, count = use(status), 0
							for _, on in use(selection) do
								if on then
									count += 1
								end
							end
							local at = use(nativePosition)
							return `{#use(rows)} rows · {snapshot.retained} mounted · {use(built)} built · {count} selected · {use(
								moves
							)} moves\nwindow {snapshot.first}–{snapshot.last} · text +{use(textOffset)} · offset {math.floor(
								if options.horizontal then at.X else at.Y
							)}`
						end,
						TextWrapped = true,
						Size = D2.new(1, 0, 0, 0),
						AutomaticSize = E.AutomaticSize.Y,
						BackgroundTransparency = 1,
					},
				},
			},
			collection,
			titleProbe,
			bodyProbe,
		})
		local area = observe(root, "AbsoluteSize", function(): Vector2
			return root.AbsoluteSize
		end)
		Compose.watch(function(use: Use)
			local size = use(area)
			side:set(size.Y > 0 and size.Y < 360 and size.X >= 480)
		end)
		return root
	end
	return {
		screen = page,
		reset = reset,
		steps = { reverse = reverse, reset = reset },
		report = function()
			local selectedCount = 0
			for _, on in selection:peek() do
				if on then
					selectedCount += 1
				end
			end
			return {
				count = #rows:peek(),
				rows = rows:peek(),
				built = built:peek(),
				mounted = mounted:peek(),
				status = status:peek(),
				selected = selected:peek(),
				selection = selection:peek(),
				selectedCount = selectedCount,
				moves = moves:peek(),
				editing = editing:peek(),
				textOffset = textOffset:peek(),
				variable = variable:peek(),
				read = readRows:peek(),
				flagged = flaggedRows:peek(),
				offset = if viewport.body then viewport.body.CanvasPosition else V2.zero,
				extents = extents:peek(),
			}
		end,
	}
end
