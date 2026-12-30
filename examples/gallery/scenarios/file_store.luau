--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type CellDraft = typeof(require("@repo/tools/typecheck/aliases").CellDraft)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type Focus = typeof(require("@repo/tools/typecheck/aliases").FocusControls)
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
type Entry = { id: string, value: string? }
type Removed = { index: number, item: File }
type Undo = { removed: { Removed }?, collections: { { File } }? }
type Payload = {
	kind: "files" | "color" | "image",
	collection: string?,
	items: { File }?,
	keys: { string }?,
	value: Color3?,
	label: string?,
	assetId: string?,
	name: string?,
}
type Selection = { [string]: boolean }
type Operation = "copy" | "move" | "apply"
type Sort = { column: string, direction: "ascending" | "descending" }

return function(ctx: ExampleContext)
	local UI, Host, Compose = ctx.UI, ctx.Host, ctx.Compose
	local D2, E, C3 = ctx.types.UDim2, ctx.types.Enum, ctx.types.Color3
	local noFiles: { File } = {}
	local noSelection: Selection = {}
	local noEntries: { Entry } = {}
	local rows: Value<{ File }> = Compose.cell(noFiles)
	local selection: Value<Selection> = Compose.cell(noSelection)
	local path: Value<{ Entry }> = Compose.cell(noEntries)
	local expanded: Value<Selection> = Compose.cell(noSelection)
	local linkedPath: Value<{ Entry }> = Compose.cell(noEntries)
	local paths: { [string]: Value<{ Entry }> } = { primary = path, linked = linkedPath }
	local creatingFolder = Compose.cell(false)
	local inbox: Value<{ File }> = Compose.cell(noFiles)
	local inboxSelection: Value<Selection> = Compose.cell(noSelection)
	local transfers = Compose.cell(false)
	local operation = Compose.cell("move")
	local function dropOperation(use: Use): Operation
		local chosen = use(operation)
		if chosen == "copy" then
			return "copy"
		elseif chosen == "apply" then
			return "apply"
		end
		return "move"
	end
	local env = UI.environment()
	local filtersOpen = Compose.cell(false)
	local filtersDetent = Compose.cell("large")
	local gridSize = Compose.cell(150)
	local function short(use: Use): boolean
		return use(env.heightClass) == "short" or use(env.sizeClass) == "compact"
	end
	local editingEnabled = Compose.cell(true)
	local editing, mode, linked = Compose.cell(false), Compose.cell("icons"), Compose.cell(false)
	local function coarse(use: Use): boolean
		return use(env.effectiveInput) ~= "KeyboardAndMouse"
	end
	local function editable(use: Use): boolean
		return use(editingEnabled)
	end
	local function choosing(use: Use): boolean
		return use(editingEnabled) and coarse(use) and use(editing)
	end

	local creating, newName, refuse = Compose.cell(false), Compose.cell(""), Compose.cell(false)
	local focuses: { [string]: Focus } = { primary = {}, linked = {} }
	local query, state, message = Compose.cell(""), Compose.cell("ready"), Compose.cell("")
	local noUndo: Undo? = nil
	local drafts: { [string]: Value<CellDraft?> } = {}
	local undo: Value<Undo?> = Compose.cell(noUndo)
	local counter = { serial = 0 }
	local unsorted: Sort? = nil
	local primarySort: Value<Sort?> = Compose.cell(unsorted)
	local linkedSort: Value<Sort?> = Compose.cell(unsorted)
	local sorts: { [string]: Value<Sort?> } = { primary = primarySort, linked = linkedSort }
	local payloads: { [unknown]: Payload } = {}
	setmetatable(payloads, { __mode = "k" })
	local function register(payload: Payload): Payload
		payloads[payload] = payload
		return payload
	end
	local colors: { StringPickerOption } = {
		{ value = "Red", label = "Red" },
		{ value = "Orange", label = "Orange" },
		{ value = "Yellow", label = "Yellow" },
		{ value = "Green", label = "Green" },
		{ value = "Blue", label = "Blue" },
		{ value = "Purple", label = "Purple" },
		{ value = "Gray", label = "Gray" },
		{ value = "None", label = "No label" },
	}
	local palette: { [string]: Color3 } = {
		Red = C3.fromRGB(245, 92, 97),
		Orange = C3.fromRGB(255, 166, 75),
		Yellow = C3.fromRGB(250, 211, 81),
		Green = C3.fromRGB(85, 194, 109),
		Blue = C3.fromRGB(76, 159, 245),
		Purple = C3.fromRGB(187, 88, 233),
		Gray = C3.fromRGB(154, 155, 162),
		None = C3.fromRGB(180, 180, 180),
	}

	local function children(parent: string?, all: { File }): { File }
		local result: { File } = {}
		for _, item in all do
			if item.parent == parent then
				table.insert(result, item)
			end
		end
		return result
	end
	local function folderNow(use: Use?): string?
		local entries = if use then use(path) else path:peek()
		return if #entries > 0 then entries[#entries].value else nil
	end
	local function subtree(keys: { string }, all: { File }): Selection
		local included: Selection = {}
		for _, key in keys do
			included[key] = true
		end
		local changed = true
		while changed do
			changed = false
			for _, item in all do
				if item.parent and included[item.parent] and not included[item.id] then
					included[item.id] = true
					changed = true
				end
			end
		end
		return included
	end
	local function openFolder(item: File, pane: string?)
		local navigation = paths[pane or "primary"]
		if item.kind ~= "Folder" then
			message:set(`Opened {item.name}.`)
			return
		end
		local lookup: { [string]: File } = {}
		local entries: { Entry } = {}
		for _, row in rows:peek() do
			lookup[row.id] = row
		end
		local current: File? = item
		while current do
			table.insert(entries, 1, { id = "folder", value = current.id })
			current = if current.parent then lookup[current.parent] else nil
		end
		selection:set({})
		query:set("")
		editing:set(false)
		navigation:set(entries)
	end
	Compose.watch(function(use: Use)
		local valid: Selection = {}
		for _, item in use(rows) do
			valid[item.id] = true
		end
		for _, navigation in paths do
			local entries = navigation:peek()
			for index, entry in entries do
				local value = entry.value
				if not (value and valid[value]) then
					local kept = table.clone(entries)
					for i = #kept, index, -1 do
						table.remove(kept, i)
					end
					navigation:set(kept)
					break
				end
			end
		end
	end)
	local PLACES = { "Coast", "Canyon", "Forest", "City" }
	local function seed(count: number)
		local nextRows: { File } = {}
		for i = 1, count do
			nextRows[i] = {
				id = tostring(i),
				name = PLACES[(i - 1) % 4 + 1] .. string.format(" %03d", i),
				color = if i == 1 then "Red" elseif i == 2 then "Blue" else "None",
				size = i * 17,
				kind = if i % 3 == 0 then "Material" else "Image",
			}
		end
		local folders: { File } = {
			{ id = "environments", name = "Environments", kind = "Folder", color = "None", size = 0 },
			{ id = "materials", name = "Materials", kind = "Folder", color = "None", size = 0 },
			{
				id = "archive",
				name = "Archive",
				parent = "environments",
				kind = "Folder",
				color = "None",
				size = 0,
			},
		}
		for _, folder in folders do
			table.insert(nextRows, folder)
		end
		for index = math.max(3, count - 7), count do
			nextRows[index].parent = if index > count - 2
				then "archive"
				elseif index % 3 == 0 then "materials"
				else "environments"
		end
		local ordered: { File } = {}
		for index = count + 1, #nextRows do
			table.insert(ordered, nextRows[index])
		end
		for index = 1, count do
			table.insert(ordered, nextRows[index])
		end
		nextRows = ordered
		path:set({})
		linkedPath:set({})
		expanded:set({})
		counter.serial = count
		drafts = {}
		selection:set({})
		rows:set(nextRows)
		undo:set(nil)
		query:set("")
		state:set("ready")
	end
	seed(24)
	local function draft(key: string): Value<CellDraft?>
		local existing = drafts[key]
		if existing then
			return existing
		end
		local empty: CellDraft? = nil
		local created: Value<CellDraft?> = Compose.cell(empty)
		drafts[key] = created
		return created
	end
	local function validName(value: unknown): string?
		return if type(value) ~= "string" or string.match(value, "^%s*$") then "Enter a file name." else nil
	end
	local function targets(key: string?): { string }
		if key and not selection:peek()[key] then
			return { key }
		end
		local keys: { string } = {}
		for _, item in rows:peek() do
			if selection:peek()[item.id] then
				table.insert(keys, item.id)
			end
		end
		return keys
	end
	local function change(key: string?, field: "name" | "color" | "assetId", value: string?)
		if not editingEnabled:peek() then
			return
		end
		if refuse:peek() then
			message:set("Save refused by the model. Turn off Refuse edits to retry.")
			return
		end
		if field == "name" and validName(value) then
			return
		end
		local keys: { string } = if field == "color" then targets(key) elseif key then { key } else {}
		local nextRows: { File } = table.clone(rows:peek())
		for i, item in nextRows do
			if table.find(keys, item.id) then
				local nextItem = table.clone(item)
				if field == "assetId" then
					nextItem.assetId = value
				elseif value ~= nil and field == "name" then
					nextItem.name = value
				elseif value ~= nil then
					nextItem.color = value
				end
				nextRows[i] = nextItem
			end
		end
		rows:set(nextRows)
		message:set(
			if field == "color" then `Label updated on {#keys} files.` else "Saved. Both views use the same files."
		)
	end
	local function remove(keys: { string })
		if not editingEnabled:peek() then
			return
		end
		local deleting = subtree(keys, rows:peek())
		local kept: { File }, removed: { Removed } = {}, {}
		local selected = table.clone(selection:peek())
		for i, item in rows:peek() do
			if deleting[item.id] then
				table.insert(removed, { index = i, item = item })
				selected[item.id] = nil
			else
				table.insert(kept, item)
			end
		end
		if #removed == 0 then
			return
		end
		undo:set({ removed = removed })
		selection:set(selected)
		rows:set(kept)
		for _, key in keys do
			drafts[key] = nil
		end
		message:set(`Deleted {#removed} files. Undo is available.`)
	end

	local function nextSerial(): number
		counter.serial += 1
		return counter.serial
	end

	return {
		UI = UI,
		Host = Host,
		Compose = Compose,
		D2 = D2,
		E = E,
		rows = rows,
		selection = selection,
		path = path,
		expanded = expanded,
		linkedPath = linkedPath,
		paths = paths,
		creatingFolder = creatingFolder,
		inbox = inbox,
		inboxSelection = inboxSelection,
		transfers = transfers,
		operation = operation,
		dropOperation = dropOperation,
		env = env,
		filtersOpen = filtersOpen,
		filtersDetent = filtersDetent,
		gridSize = gridSize,
		short = short,
		editingEnabled = editingEnabled,
		editing = editing,
		mode = mode,
		linked = linked,
		coarse = coarse,
		editable = editable,
		choosing = choosing,
		creating = creating,
		newName = newName,
		refuse = refuse,
		focuses = focuses,
		query = query,
		state = state,
		message = message,
		undo = undo,
		sorts = sorts,
		payloads = payloads,
		register = register,
		colors = colors,
		palette = palette,
		children = children,
		folderNow = folderNow,
		subtree = subtree,
		openFolder = openFolder,
		seed = seed,
		draft = draft,
		validName = validName,
		targets = targets,
		change = change,
		remove = remove,
		nextSerial = nextSerial,
	}
end
