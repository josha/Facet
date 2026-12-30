--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type DropInfo = typeof(require("@repo/tools/typecheck/aliases").DropInfo)
type DraggableSpec = typeof(require("@repo/tools/typecheck/aliases").DraggableSpec)
type DropTargetSpec = typeof(require("@repo/tools/typecheck/aliases").DropTargetSpec)
type RowActionsOptions = typeof(require("@repo/tools/typecheck/aliases").RowActionsOptions)
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type TableBuilder = typeof(require("@repo/tools/typecheck/aliases").TableBuilder)
type TableColumn = typeof(require("@repo/tools/typecheck/aliases").TableColumnOf<<File, string>>())
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type File = {
	id: string,
	name: string,
	color: string,
	size: number,
	kind: string,
	parent: string?,
	assetId: string?,
}
type Operation = "copy" | "move" | "apply"
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)

return function(ctx: ExampleContext)
	local transfersView = require("./file_transfers")(ctx)
	local store = transfersView.store
	local UI = store.UI
	local Host = store.Host
	local Compose = store.Compose
	local D2 = store.D2
	local rows = store.rows
	local selection = store.selection
	local expanded = store.expanded
	local dropOperation = store.dropOperation
	local gridSize = store.gridSize
	local short = store.short
	local editingEnabled = store.editingEnabled
	local coarse = store.coarse
	local editable = store.editable
	local choosing = store.choosing
	local refuse = store.refuse
	local focuses = store.focuses
	local query = store.query
	local sorts = store.sorts
	local payloads = store.payloads
	local palette = store.palette
	local children = store.children
	local openFolder = store.openFolder
	local draft = store.draft
	local validName = store.validName
	local targets = store.targets
	local change = store.change
	local remove = store.remove
	local visibleRows = transfersView.visibleRows
	local reorder = transfersView.reorder
	local dragFiles = transfersView.dragFiles
	local receiver = transfersView.receiver
	local receive = transfersView.receive
	local function nameOf(current: ReadOnlyValue<File>): (Use) -> string
		return function(use: Use): string
			return use(current).name
		end
	end
	local function kindOf(current: ReadOnlyValue<File>): (Use) -> string
		return function(use: Use): string
			return use(current).kind
		end
	end
	local function cell(
		current: ReadOnlyValue<File>,
		_placement: unknown,
		key: ReadOnlyValue<string>,
		icon: boolean,
		tableCell: boolean?
	): Frame
		local preview = UI.ZStack "FilePreview" {
			Size = function(use: Use): UDim2
				local side = if icon then math.floor(use(gridSize) * 0.4) else 28
				return D2.fromOffset(side, side)
			end,
			UI.Path "FolderIcon" {
				Size = D2.fromScale(1, 1),
				closed = true,
				thickness = 2,
				role = "accent",
				Visible = function(use: Use): boolean
					return use(current).kind == "Folder"
				end,
				points = {
					{ x = 0.08, y = 0.2, inX = 0, inY = 0, outX = 0, outY = 0 },
					{ x = 0.4, y = 0.2, inX = 0, inY = 0, outX = 0, outY = 0 },
					{ x = 0.5, y = 0.32, inX = 0, inY = 0, outX = 0, outY = 0 },
					{ x = 0.92, y = 0.32, inX = 0, inY = 0, outX = 0, outY = 0 },
					{ x = 0.92, y = 0.82, inX = 0, inY = 0, outX = 0, outY = 0 },
					{ x = 0.08, y = 0.82, inX = 0, inY = 0, outX = 0, outY = 0 },
				},
			},
			UI.Image {
				Visible = function(use: Use): boolean
					return use(current).kind ~= "Folder"
				end,
				image = function(use: Use): string
					return use(current).assetId or "rbxassetid://75342910516929"
				end,
				Size = function(use: Use): UDim2
					local side = if icon then math.floor(use(gridSize) * 0.4) else 28
					return D2.fromOffset(side, side)
				end,
				ImageColor3 = function(use: Use): Color3
					return palette[use(current).color]
				end,
			},
		}
		local editor = UI.CellEditor "Rename" {
			editLabel = "Rename",
			editor = "text",
			value = nameOf(current),
			enabled = editable,
			draft = draft(key:peek()),
			validate = validName,
			Size = D2.new(1, 0, 0, 0),
			if not icon then UI.fill() else nil,
			onChange = function(v: unknown)
				change(key:peek(), "name", if type(v) == "string" then v else nil)
			end,
		}
		local label = UI.HStack "ColorLabel" {
			Visible = function(use: Use): boolean
				return use(current).color ~= "None"
			end,
			align = "center",
			gap = "s",
			Host.Frame "Swatch" {
				Size = D2.fromOffset(12, 12),
				BackgroundColor3 = function(use: Use): Color3
					return palette[use(current).color]
				end,
				BorderSizePixel = 0,
				Visible = function(use: Use): boolean
					return use(current).color ~= "None"
				end,
				Host.UICorner { CornerRadius = ctx.types.UDim.new(1, 0) },
			},
			UI.Text {
				text = function(use: Use): string
					return if use(current).color == "None" then "No label" else use(current).color
				end,
				textRole = "caption",
				Visible = icon,
			},
		}
		local kind = UI.Text {
			text = kindOf(current),
			Visible = function(use: Use): boolean
				return not tableCell and (icon or not short(use))
			end,
			textRole = "caption",
		}
		local fileCell: StackProps = {
			Name = "FileCell",
			width = "fill",
			height = "hug",
			align = if icon then "start" else "center",
			gap = "s",
			padding = if icon then "m" else nil,
			preview,
			if icon then kind else editor,
			if icon then editor else kind,
			label,
		}
		return if icon then UI.VStack(fileCell) else UI.HStack(fileCell)
	end
	local function rowDrop(current: ReadOnlyValue<File>, key: string): DropTargetSpec
		local folderDrop = receiver("library", key)
		local function isFolder(): boolean
			return current:peek().kind == "Folder"
		end
		return {
			label = nameOf(current),
			operation = function(use: Use): Operation
				return if use(current).kind == "Folder" then dropOperation(use) else "apply"
			end,
			passThrough = function(value: unknown): boolean
				local payload = payloads[value]
				return payload == nil or (payload.kind == "files" and not isFolder())
			end,
			accepts = function(value: unknown, info: DropInfo): (boolean, string?)
				if isFolder() then
					return folderDrop.accepts(value, info)
				end
				local payload = payloads[value]
				return editingEnabled:peek()
					and not refuse:peek()
					and payload ~= nil
					and (payload.kind == "color" or payload.kind == "image"),
					"Enable editing to change this file"
			end,
			onDrop = function(value: unknown, info: DropInfo): boolean
				if isFolder() then
					return folderDrop.onDrop(value, info)
				end
				local payload = payloads[value]
				if payload == nil then
					return true
				end
				change(
					key,
					if payload.kind == "color" then "color" else "assetId",
					if payload.kind == "color" then payload.label else payload.assetId
				)
				return true
			end,
		}
	end

	local function view(kind: string, id: string, folder: string?): GuiObject
		local iconView = kind == "icons"
		local source = Compose.formula(function(use: Use): { File }
			return visibleRows(use(rows), folder, if id == "linked" then "" else string.lower(use(query)))
		end)
		local function drag(items, keys): DraggableSpec
			return dragFiles(items, keys, "library")
		end
		local drop = receive("library", folder)
		local function rowDeletable(): boolean
			return editingEnabled:peek()
		end
		local function movable(): boolean
			return editingEnabled:peek() and not refuse:peek()
		end
		local function onReorder(keys: { string }, slot: number, parentKey: string?)
			local siblings = if parentKey then children(parentKey, rows:peek()) else source:peek()
			reorder(keys, slot, Compose.cell(siblings))
		end
		local function onActivate(item: File)
			openFolder(item, id)
		end
		local function rowActions(_: ReadOnlyValue<File>, key: string): RowActionsOptions
			local trailing: { RowAction } = {
				{
					id = "delete",
					label = "Delete",
					role = "destructive",
					onActivate = function()
						remove(targets(key))
					end,
				},
			}
			return {
				swipeEnabled = coarse,
				enabled = editingEnabled,
				trailing = trailing,
			}
		end
		local function folderChildren(item: File): { File }?
			return if item.kind == "Folder" and (id == "linked" or query:peek() == "")
				then children(item.id, rows:peek())
				else nil
		end
		if kind == "details" then
			local columns: { TableColumn } = {
				{
					id = "name",
					label = "File",
					minWidth = 260,
					value = function(item: File): string
						return item.name
					end,
					render = function(current: ReadOnlyValue<File>, placement: unknown, key): GuiObject
						return cell(current, placement, key, false, true)
					end,
				},
				{
					id = "kind",
					label = "Kind",
					minWidth = 100,
					width = 120,
					priority = 1,
					value = function(item: File): string
						return item.kind
					end,
				},
				{
					id = "size",
					label = "KB",
					minWidth = 64,
					width = 80,
					align = "end",
					priority = 2,
					value = function(item: File): number
						return item.size
					end,
				},
			}
			local buildTable: TableBuilder = UI.Table
			return buildTable<<File, string>> {
				Name = id,
				collectionId = "library",
				drag = function(items, keys)
					return drag(items, keys)
				end,
				drop = drop,
				rowDrop = function(current, key)
					return rowDrop(current, key)
				end,
				from = source,
				key = "id",
				selection = selection,
				selectionFrom = rows,
				selectionMode = "multiple",
				focus = focuses[id],
				editing = choosing,
				deletable = true,
				rowDeletable = rowDeletable,
				reorderable = true,
				movable = movable,
				onReorder = function(keys, slot, parentKey)
					onReorder(keys, slot, parentKey)
				end,
				onDelete = function(keys)
					remove(keys)
				end,
				maxRetained = 120,
				Size = D2.fromScale(1, 1),
				onActivate = onActivate,
				rowActions = function(current, key)
					return rowActions(current, key)
				end,
				children = folderChildren,
				expanded = expanded,
				sort = sorts[id],
				columns = columns,
			}
		end
		if kind == "icons" then
			return UI.VirtualGrid {
				Name = id,
				collectionId = "library",
				drag = function(items, keys)
					return drag(items, keys)
				end,
				drop = drop,
				rowDrop = function(current, key)
					return rowDrop(current, key)
				end,
				from = source,
				key = "id",
				selection = selection,
				selectionFrom = rows,
				selectionMode = "multiple",
				focus = focuses[id],
				editing = choosing,
				deletable = true,
				rowDeletable = rowDeletable,
				reorderable = true,
				movable = movable,
				onReorder = function(keys, slot, parentKey)
					onReorder(keys, slot, parentKey)
				end,
				onDelete = function(keys)
					remove(keys)
				end,
				maxRetained = 120,
				Size = D2.fromScale(1, 1),
				onActivate = onActivate,
				rowActions = function(current, key)
					return rowActions(current, key)
				end,
				measure = true,
				itemSize = 200,
				gap = 8,
				render = function(current: ReadOnlyValue<File>, placement, key): GuiObject
					return cell(current, placement, key, iconView)
				end,
				minColumnWidth = gridSize,
			}
		end
		return UI.Outline {
			Name = id,
			collectionId = "library",
			drag = drag,
			drop = drop,
			rowDrop = rowDrop,
			from = source,
			key = "id",
			selection = selection,
			selectionFrom = rows,
			selectionMode = "multiple",
			focus = focuses[id],
			editing = choosing,
			deletable = true,
			rowDeletable = rowDeletable,
			reorderable = true,
			movable = movable,
			onReorder = onReorder,
			onDelete = remove,
			maxRetained = 120,
			Size = D2.fromScale(1, 1),
			onActivate = onActivate,
			rowActions = rowActions,
			children = folderChildren,
			expanded = expanded,
			measure = true,
			gap = 0,
			render = function(current: ReadOnlyValue<File>, placement, key): GuiObject
				return cell(current, placement, key, iconView)
			end,
		}
	end

	return {
		transfersView = transfersView,
		cell = cell,
		view = view,
	}
end
