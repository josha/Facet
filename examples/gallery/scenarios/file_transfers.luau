--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type DropInfo = typeof(require("@repo/tools/typecheck/aliases").DropInfo)
type DraggableSpec = typeof(require("@repo/tools/typecheck/aliases").DraggableSpec)
type DropTargetSpec = typeof(require("@repo/tools/typecheck/aliases").DropTargetSpec)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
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
type Removed = { index: number, item: File }
type Undo = { removed: { Removed }?, collections: { { File } }? }
type Selection = { [string]: boolean }
type Operation = "copy" | "move" | "apply"
type Receiver = {
	operation: (Use) -> Operation,
	accepts: (unknown, DropInfo) -> (boolean, string?),
	onUpdate: (unknown, DropInfo, boolean, string?) -> (),
	onDrop: (unknown, DropInfo) -> boolean,
}
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)

return function(ctx: ExampleContext)
	local store = require("./file_store")(ctx)
	local UI = store.UI
	local Compose = store.Compose
	local D2 = store.D2
	local rows = store.rows
	local selection = store.selection
	local creatingFolder = store.creatingFolder
	local inbox = store.inbox
	local inboxSelection = store.inboxSelection
	local dropOperation = store.dropOperation
	local editingEnabled = store.editingEnabled
	local editing = store.editing
	local choosing = store.choosing
	local creating = store.creating
	local refuse = store.refuse
	local focuses = store.focuses
	local query = store.query
	local state = store.state
	local message = store.message
	local undo = store.undo
	local payloads = store.payloads
	local register = store.register
	local palette = store.palette
	local children = store.children
	local folderNow = store.folderNow
	local subtree = store.subtree
	local nextSerial = store.nextSerial
	local function restore()
		if not editingEnabled:peek() then
			return
		end
		local last = undo:peek()
		local collections = if last then last.collections else nil
		if collections then
			rows:set(collections[1])
			inbox:set(collections[2])
			undo:set(nil)
			message:set("Transfer undone.")
			return
		end
		local removed = if last then last.removed else nil
		if not removed then
			return
		end
		local restored: { File }, chosen: Selection = table.clone(rows:peek()), {}
		for _, entry in removed do
			table.insert(restored, math.min(entry.index, #restored + 1), entry.item)
			chosen[entry.item.id] = true
		end
		rows:set(restored)
		selection:set(chosen)
		undo:set(nil)
		message:set("Files restored.")
	end
	local function create(name: string?)
		if not editingEnabled:peek() then
			return
		end
		local serial = nextSerial()
		local key = tostring(serial)
		local nextRows: { File } = table.clone(rows:peek())
		table.insert(nextRows, 1, {
			id = key,
			name = name or `Untitled {serial}`,
			color = "None",
			size = 0,
			kind = if creatingFolder:peek() then "Folder" else "Image",
			parent = folderNow(),
		})
		query:set("")
		state:set("ready")
		rows:set(nextRows)
		selection:set({ [key] = true })
		editing:set(true)
		creating:set(false)
		local focus = focuses.primary.focus
		if focus then
			focus(key)
		end
		message:set(
			if creatingFolder:peek() then "Folder created." else "New file created. Edit its name in either view."
		)
	end
	local function visibleRows(all: { File }, parent: string?, filter: string): { File }
		local visible: { File } = {}
		for _, item in all do
			if (filter ~= "" or item.parent == parent) and string.find(string.lower(item.name), filter, 1, true) then
				table.insert(visible, item)
			end
		end
		return visible
	end
	local filtered = Compose.formula(function(use: Use): { File }
		return visibleRows(use(rows), folderNow(use), string.lower(use(query)))
	end)
	local function reorder(keys: { string }, slot: number, source: ReadOnlyValue<{ File }>)
		if not editingEnabled:peek() or refuse:peek() then
			return
		end
		local carried: { File }, remaining: { File }, visible: { string } = {}, {}, {}
		for _, item in rows:peek() do
			table.insert(if table.find(keys, item.id) then carried else remaining, item)
		end
		for _, item in source:peek() do
			if not table.find(keys, item.id) then
				table.insert(visible, item.id)
			end
		end
		local nextKey = visible[slot + 1]
		local previousKey = visible[slot]
		local insertion = #remaining + 1
		for i, item in remaining do
			if item.id == nextKey then
				insertion = i
				break
			elseif nextKey == nil and item.id == previousKey then
				insertion = i + 1
				break
			end
		end
		for i, item in carried do
			table.insert(remaining, insertion + i - 1, item)
		end
		rows:set(remaining)
		message:set(`Moved {#carried} files. Both views use the same order.`)
	end

	local allOperations: { Operation } = { "copy", "move", "apply" }
	local function dragFiles(items: { File }, keys: { string }, collection: string): DraggableSpec
		return {
			payload = register({ kind = "files", collection = collection, items = items, keys = keys }),
			operations = allOperations,
		}
	end
	local function receiver(collection: string, parent: string?): Receiver
		local target: Value<{ File }> = if collection == "library" then rows else inbox
		return {
			operation = dropOperation,
			accepts = function(value: unknown): (boolean, string?)
				if not editingEnabled:peek() or refuse:peek() then
					return false, "Editing is unavailable"
				end
				local payload = payloads[value]
				if payload == nil or (payload.kind ~= "files" and payload.kind ~= "image") then
					return false, "Drop files or an image here"
				end
				if
					payload.kind == "files"
					and payload.collection == collection
					and parent
					and subtree(payload.keys or {}, target:peek())[parent]
				then
					return false, "A folder cannot contain itself"
				end
				return true, nil
			end,
			onUpdate = function(_: unknown, _: DropInfo, accepted: boolean, reason: string?)
				if not accepted then
					message:set(reason or "Cannot drop here")
				end
			end,
			onDrop = function(value: unknown, info: DropInfo): boolean
				local payload = payloads[value]
				if payload == nil then
					return false
				end
				local oldRows, oldInbox = rows:peek(), inbox:peek()
				local origin: Value<{ File }>? = if payload.collection == "library"
					then rows
					elseif payload.collection == "inbox" then inbox
					else nil
				local included: Selection = if origin then subtree(payload.keys or {}, origin:peek()) else {}
				if parent and origin == target and included[parent] then
					return false
				end
				local kept: { File }, carried: { File }, remap: { [string]: string } = {}, {}, {}
				for _, item in target:peek() do
					if not (origin == target and info.operation == "move" and included[item.id]) then
						table.insert(kept, item)
					end
				end
				if payload.kind == "image" then
					local serial = nextSerial()
					table.insert(carried, {
						id = tostring(serial),
						name = payload.name or "",
						kind = "Image",
						assetId = payload.assetId,
						size = 0,
						color = "None",
						parent = parent,
					})
				elseif origin then
					for _, item in origin:peek() do
						if included[item.id] then
							local record = table.clone(item)
							if info.operation == "copy" then
								local serial = nextSerial()
								record.id = tostring(serial)
							end
							remap[item.id] = record.id
							table.insert(carried, record)
						end
					end
					for _, item in carried do
						item.parent = if item.parent and included[item.parent] then remap[item.parent] else parent
					end
				else
					return false
				end
				local insertion = #kept + 1
				local beforeKey = if info.insertion then info.insertion.beforeKey else nil
				if beforeKey then
					for index, item in kept do
						if item.id == beforeKey then
							insertion = index
							break
						end
					end
				end
				for index, item in carried do
					table.insert(kept, insertion + index - 1, item)
				end
				Compose.reactor.batch(ctx.runtime.reactor, function()
					undo:set({ collections = { oldRows, oldInbox } })
					if origin and origin ~= target and info.operation == "move" then
						local remaining: { File } = {}
						for _, item in origin:peek() do
							if not included[item.id] then
								table.insert(remaining, item)
							end
						end
						origin:set(remaining)
					end
					target:set(kept)
				end)
				message:set(
					`{#carried} items {if info.operation == "copy" then "copied" else "moved"}. Undo is available.`
				)
				return true
			end,
		}
	end
	local function receive(collection: string, parent: string?): DropTargetSpec
		local spec = receiver(collection, parent)
		return {
			operation = spec.operation,
			accepts = spec.accepts,
			onUpdate = spec.onUpdate,
			onDrop = spec.onDrop,
		}
	end
	local function inboxView(): ScrollingFrame
		return UI.Outline "Inbox" {
			from = function(use: Use): { File }
				return children(nil, use(inbox))
			end,
			selectionFrom = inbox,
			children = function(item: File): { File }?
				return if item.kind == "Folder" then children(item.id, inbox:peek()) else nil
			end,
			key = "id",
			collectionId = "inbox",
			selection = inboxSelection,
			selectionMode = "multiple",
			editing = choosing,
			itemSize = 64,
			measure = true,
			Size = D2.fromScale(1, 1),
			drag = function(items, keys): DraggableSpec
				return dragFiles(items, keys, "inbox")
			end,
			drop = receive("inbox"),
			movable = function()
				return editingEnabled:peek() and not refuse:peek()
			end,
			onReorder = function(keys, slot: number, parentKey)
				local kept: { File }, carried: { File } = {}, {}
				for _, item in inbox:peek() do
					table.insert(if table.find(keys, item.id) then carried else kept, item)
				end
				local siblings = children(parentKey, kept)
				local before = siblings[slot + 1]
				local insertion = #kept + 1
				if before then
					for index, item in kept do
						if item.id == before.id then
							insertion = index
							break
						end
					end
				end
				for index, item in carried do
					table.insert(kept, insertion + index - 1, item)
				end
				inbox:set(kept)
			end,
			render = function(current: ReadOnlyValue<File>): GuiObject
				return UI.VStack {
					width = "fill",
					padding = "s",
					UI.Text {
						text = function(use: Use): string
							return use(current).name
						end,
					},
					UI.Text {
						text = function(use: Use): string
							return use(current).kind
						end,
						textRole = "caption",
					},
				}
			end,
		}
	end
	local applyOnly: { Operation } = { "apply" }
	local function assets(): Frame
		local palettes: StackProps = {
			Name = "DragPalette",
			width = "fill",
			align = "center",
			gap = "s",
			wrap = true,
			UI.Text { text = "Drag to add or apply:", textRole = "caption" },
		}
		for _, color in { "Red", "Green", "Blue" } do
			local chip = UI.Button { Name = "Drag" .. color, label = color, BackgroundColor3 = palette[color] }
			UI.draggable(chip, {
				payload = register({ kind = "color", value = palette[color], label = color }),
				operations = applyOnly,
				armOnTap = true,
			})
			palettes[#palettes + 1] = chip
		end
		local chip = UI.Button "DragImageAsset" { label = "Portrait image", icon = "rbxassetid://75342910516929" }
		UI.draggable(chip, {
			payload = register({ kind = "image", assetId = "rbxassetid://75342910516929", name = "Portrait" }),
			operations = allOperations,
			armOnTap = true,
		})
		palettes[#palettes + 1] = chip
		return UI.HStack(palettes)
	end

	return {
		store = store,
		restore = restore,
		create = create,
		visibleRows = visibleRows,
		filtered = filtered,
		reorder = reorder,
		dragFiles = dragFiles,
		receiver = receiver,
		receive = receive,
		inboxView = inboxView,
		assets = assets,
	}
end
