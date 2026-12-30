--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
type DialogAction = typeof(require("@repo/tools/typecheck/aliases").DialogAction)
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

return {
	title = "File library",
	build = function(ctx: ExampleContext)
		local navigation = require("./file_navigation")(ctx)
		local transferViews = navigation.views.transfersView
		local store = transferViews.store
		local UI = store.UI
		local Host = store.Host
		local Compose = store.Compose
		local D2 = store.D2
		local E = store.E
		local rows = store.rows
		local selection = store.selection
		local path = store.path
		local expanded = store.expanded
		local paths = store.paths
		local creatingFolder = store.creatingFolder
		local inbox = store.inbox
		local transfers = store.transfers
		local operation = store.operation
		local env = store.env
		local filtersOpen = store.filtersOpen
		local filtersDetent = store.filtersDetent
		local gridSize = store.gridSize
		local short = store.short
		local editingEnabled = store.editingEnabled
		local editing = store.editing
		local mode = store.mode
		local linked = store.linked
		local coarse = store.coarse
		local creating = store.creating
		local newName = store.newName
		local query = store.query
		local state = store.state
		local message = store.message
		local undo = store.undo
		local openFolder = store.openFolder
		local seed = store.seed
		local draft = store.draft
		local validName = store.validName
		local targets = store.targets
		local change = store.change
		local remove = store.remove
		local restore = transferViews.restore
		local create = transferViews.create
		local filtered = transferViews.filtered
		local reorder = transferViews.reorder
		local receive = transferViews.receive
		local button = navigation.button
		local wide = navigation.wide
		local createPrompt = navigation.createPrompt
		local hasSelection = navigation.hasSelection
		local folderViews = navigation.folderViews
		local editingToggle = navigation.editingToggle
		local gridSizeControl = navigation.gridSizeControl
		local modes = navigation.modes
		local fileOptions = navigation.fileOptions
		local createActions: { DialogAction } = {
			{
				id = "cancel",
				label = "Cancel",
				role = "cancel",
				onActivate = function()
					creating:set(false)
				end,
			},
			{
				id = "create",
				label = "Create",
				role = "default",
				enabled = function(use: Use): boolean
					return validName(use(newName)) == nil
				end,
				onActivate = function()
					create(newName:peek())
				end,
			},
		}
		local viewItems: { MenuItem } = {
			{ id = "linked", label = "Linked view", checked = linked, dismiss = true },
			{ id = "inbox", label = "Show Inbox", checked = transfers, dismiss = true },
		}
		local actionItems: { MenuItem } = {
			{
				id = "newFile",
				label = "New file",
				enabled = editingEnabled,
				onSelect = function()
					createPrompt(false)
				end,
			},
			{
				id = "newFolder",
				label = "New folder",
				enabled = editingEnabled,
				onSelect = function()
					createPrompt(true)
				end,
			},
			{
				id = "delete",
				label = "Delete selected",
				role = "destructive",
				enabled = hasSelection,
				onSelect = function()
					remove(targets(nil))
				end,
			},
			{
				id = "undo",
				label = "Undo",
				enabled = function(use: Use): boolean
					return use(editingEnabled) and use(undo) ~= nil
				end,
				onSelect = restore,
			},
		}
		local optionDetents: { SheetDetent } = { "large" }
		local function filesPage(): ScrollingFrame
			local page = UI.VStack "CollectionWorkbench" {
				UI.fill(),
				UI.Dialog {
					isPresented = creating,
					title = function(use: Use): string
						return if use(creatingFolder) then "New folder" else "New file"
					end,
					content = function(): Instance
						return UI.TextInput "NewFileName" {
							label = "Name",
							value = newName,
							onChange = function(v: string)
								newName:set(v)
							end,
							onCommit = function(v: string, reason: "focusLost" | "submit")
								if reason == "submit" and not validName(v) then
									create(v)
								end
							end,
						}
					end,
					actions = createActions,
				},
				width = "fill",
				height = "fill",
				gap = "s",
				padding = "m",
				UI.Text {
					text = "File library",
					textRole = "title",
					Visible = function(use: Use): boolean
						return not short(use)
					end,
				},
				UI.Text {
					text = function(use: Use): string
						if not use(editingEnabled) then
							return "Read-only. Enable editing to rename, label, reorder, create or delete files."
						end
						if use(message) ~= "" then
							return use(message)
						end
						if coarse(use) and use(editing) then
							return "Select files for group actions. Choose Rename for one file; Enter saves and Escape cancels."
						end
						return if use(env.effectiveInput) == "Gamepad"
							then "A opens folders; B goes back. Left/Right expands lists. X opens item actions to rename. Edit selects a group; use a move handle to drag."
							elseif
								coarse(use)
							then "Tap a folder to open it. Use Back to leave it. Use the item’s … menu to rename. Edit selects several items."
							else "Double-click a folder to open it. Click a selected name or press F2 to rename. Command/Ctrl-click adds to selection; Shift-click selects a range."
					end,
					Visible = function(use: Use): boolean
						return not short(use)
					end,
					Size = D2.new(1, 0, 0, 0),
					AutomaticSize = E.AutomaticSize.Y,
					wrap = true,
					textRole = "caption",
				},
				UI.HStack "Toolbar" {
					align = "center",
					width = "fill",
					gap = "s",
					wrap = true,
					UI.Picker "ViewMode" {
						Size = D2.fromOffset(0, 0),
						AutomaticSize = E.AutomaticSize.XY,
						style = "segmented",
						sizing = "hug",
						controlSize = "regular",
						iconOnly = true,
						selected = mode,
						options = modes,
					},
					UI.Menu "ViewOptions" {
						label = "Views",
						items = viewItems,
					},
					editingToggle(wide),
					button("Edit", function(use: Use): string
						return if use(editing) then "Done" else "Edit"
					end, function()
						editing:set(not editing:peek())
					end, editingEnabled, coarse),
					button("Create", "New file", function()
						createPrompt(false)
					end, editingEnabled, wide),
					button("CreateFolder", "New folder", function()
						createPrompt(true)
					end, editingEnabled, wide),

					button("Delete", "Delete selected", function()
						remove(targets(nil))
					end, function(use: Use): boolean
						return use(editingEnabled) and next(use(selection)) ~= nil
					end, wide),
					button("Undo", "Undo", restore, function(use: Use): boolean
						return use(editingEnabled) and use(undo) ~= nil
					end, wide),
					UI.Menu "FileActions" {
						label = "Actions",
						Visible = short,
						items = actionItems,
					},
					button("ShowFilters", "Search & options", function()
						filtersOpen:set(not filtersOpen:peek())
					end, nil, short),
				},
				Compose.show(wide, fileOptions),
				UI.Sheet "FileOptionsSheet" {
					title = "Search & options",
					isPresented = filtersOpen,
					detent = filtersDetent,
					detents = optionDetents,
					content = function(): Instance
						return UI.VStack "FileOptionsBody" {
							width = "fill",
							gap = "m",
							fileOptions(),
							button("CloseFileOptions", "Done", function()
								filtersOpen:set(false)
							end),
						}
					end,
				},
				UI.Text {
					text = function(use: Use): string
						local count = 0
						for _, on in use(selection) do
							if on then
								count += 1
							end
						end
						return `{#use(filtered)} of {#use(rows)} items · {count} selected`
					end,
					textRole = "caption",
				},
				Compose.show(function(use: Use): boolean
					return use(state) == "ready" and #use(rows) > 0 and #use(filtered) == 0
				end, function(): Instance
					return UI.Text "NoMatches" {
						text = "No matching files. Clear the filter to see all files.",
						wrap = true,
					}
				end),
				UI.VStack "Contents" {
					Host.UISizeConstraint { MinSize = ctx.types.Vector2.new(0, 320) },
					width = "fill",
					height = "fill",
					UI.fill(),
					Compose.show(function(use: Use): boolean
						return use(state) == "ready"
					end, function(): Instance
						return folderViews()
					end, function(): Instance
						return UI.VStack {
							width = "fill",
							gap = "m",
							UI.Text {
								text = function(use: Use): string
									return if use(state) == "loading"
										then "Loading files…"
										elseif use(state) == "error" then "Could not load files. Try again."
										elseif #use(rows) == 0 then "No files yet. Create your first file."
										else "No matching files. Clear the filter to see all files."
								end,
								wrap = true,
								Size = D2.new(1, 0, 0, 0),
								AutomaticSize = E.AutomaticSize.Y,
							},
							button("Recover", "Show files", function()
								state:set("ready")
								query:set("")
							end),
						}
					end),
				},
				Compose.show(wide, gridSizeControl),
			}
			return UI.ScrollView "FileViewport" { width = "fill", height = "fill", page }
		end

		return {
			screen = filesPage,
			reset = function()
				seed(24)
			end,
			steps = {
				create = create,
				undo = restore,
				large = function()
					seed(1000)
				end,
			},
			model = {
				rows = rows,
				path = path,
				linkedPath = paths.linked,
				expanded = expanded,
				openFolder = openFolder,
				receive = receive,
				inbox = inbox,
				transfers = transfers,
				operation = operation,
				selection = selection,
				query = query,
				editing = editing,
				editingEnabled = editingEnabled,
				mode = mode,
				gridSize = gridSize,
				linked = linked,
				state = state,
				draft = draft,
				change = change,
				remove = remove,
				reorder = function(keys: { string }, slot: number)
					reorder(keys, slot, filtered)
				end,
			},
			report = function()
				local order: { string } = {}
				for _, item in rows:peek() do
					table.insert(order, item.id)
				end
				return {
					order = order,
					count = #rows:peek(),
					selection = selection:peek(),
					mode = mode:peek(),
					gridSize = gridSize:peek(),
					editing = editing:peek(),
					editingEnabled = editingEnabled:peek(),
					linked = linked:peek(),
					message = message:peek(),
				}
			end,
		}
	end,
}
