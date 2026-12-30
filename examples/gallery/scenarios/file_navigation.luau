--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type NavigationEntry = typeof(require("@repo/tools/typecheck/aliases").NavigationEntry)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)

return function(ctx: ExampleContext)
	local views = require("./file_views")(ctx)
	local store = views.transfersView.store
	local UI = store.UI
	local Host = store.Host
	local Compose = store.Compose
	local D2 = store.D2
	local E = store.E
	local rows = store.rows
	local selection = store.selection
	local paths = store.paths
	local creatingFolder = store.creatingFolder
	local transfers = store.transfers
	local operation = store.operation
	local gridSize = store.gridSize
	local short = store.short
	local editingEnabled = store.editingEnabled
	local editing = store.editing
	local mode = store.mode
	local linked = store.linked
	local coarse = store.coarse
	local creating = store.creating
	local newName = store.newName
	local refuse = store.refuse
	local query = store.query
	local state = store.state
	local message = store.message
	local colors = store.colors
	local palette = store.palette
	local seed = store.seed
	local change = store.change
	local inboxView = views.transfersView.inboxView
	local assets = views.transfersView.assets
	local view = views.view
	local function button(
		name: string,
		label: string | (Use) -> string,
		action: () -> (),
		enabled: (boolean | ReadOnlyValue<boolean> | (Use) -> boolean)?,
		visible: (boolean | ReadOnlyValue<boolean> | (Use) -> boolean)?
	): TextButton
		return UI.Button {
			Name = name,
			label = label,
			onActivate = function()
				action()
			end,
			enabled = enabled,
			Visible = visible,
		}
	end
	local function wide(use: Use): boolean
		return not short(use)
	end
	local function createPrompt(folder: boolean)
		creatingFolder:set(folder)
		newName:set("")
		creating:set(true)
	end
	local function hasSelection(use: Use): boolean
		return use(editingEnabled) and next(use(selection)) ~= nil
	end
	local function labels(): ScrollingFrame
		local swatches: StackProps = {
			Name = "Palette",
			align = "center",
			gap = 0,
			wrap = true,
			width = "fill",
			UI.Text { text = "Label:", textRole = "body" },
		}
		for _, option in colors do
			local optionValue = if type(option.value) == "string" then option.value else "None"
			local optionLabel = if type(option.label) == "string" then option.label else optionValue
			swatches[#swatches + 1] = UI.Button {
				Name = "Label" .. optionValue,
				name = optionLabel,
				label = if optionValue == "None" then "×" else "",
				appearance = "utility",
				shape = "circle",
				Size = function(use: Use): UDim2
					local side = if coarse(use) then 44 else 32
					return D2.fromOffset(side, side)
				end,
				enabled = hasSelection,
				selected = function(use: Use): boolean
					local selected, found = use(selection), false
					for _, item in use(rows) do
						if selected[item.id] then
							if item.color ~= optionValue then
								return false
							end
							found = true
						end
					end
					return found
				end,
				onActivate = function()
					change(nil, "color", optionValue)
				end,
				if optionValue ~= "None"
					then Host.Frame "Swatch" {
						AnchorPoint = ctx.types.Vector2.new(0.5, 0.5),
						Position = D2.fromScale(0.5, 0.5),
						Size = function(use: Use): UDim2
							local side = if coarse(use) then 24 else 20
							return D2.fromOffset(side, side)
						end,
						BorderSizePixel = 0,
						BackgroundColor3 = palette[optionValue],
						BackgroundTransparency = function(use: Use): number
							return if hasSelection(use) then 0 else 0.65
						end,
						Host.UICorner { CornerRadius = ctx.types.UDim.new(1, 0) },
					}
					else nil,
			}
		end
		return UI.ScrollView "Labels" {
			axis = "x",
			width = "fill",
			height = "hug",
			UI.HStack(swatches),
		}
	end
	local sidebarColumn: "sidebar" | "detail" = "sidebar"
	local splitColumn: Value<"sidebar" | "detail"> = Compose.cell(sidebarColumn)
	local splitWidth = Compose.cell(360)
	local inboxColumn: Value<"sidebar" | "detail"> = Compose.cell(sidebarColumn)
	local inboxWidth = Compose.cell(360)
	Compose.watch(function(use: Use)
		if use(transfers) then
			splitWidth:set(math.max(splitWidth:peek(), 760))
		end
		if not use(transfers) then
			inboxColumn:set("sidebar")
		end
	end)
	Compose.watch(function(use: Use)
		if not use(linked) then
			splitColumn:set("sidebar")
		end
	end)
	local function folderNavigation(id: string): Frame
		local navigation = paths[id]
		local function content(folder: string?): GuiObject
			if id == "linked" then
				return view("details", id, folder)
			end
			local tabs: { Tab } = {
				{
					id = "icons",
					label = "Icons",
					content = function()
						return view("icons", id, folder)
					end,
				},
				{
					id = "list",
					label = "Outline",
					content = function()
						return view("list", id, folder)
					end,
				},
				{
					id = "details",
					label = "Details",
					content = function()
						return view("details", id, folder)
					end,
				},
			}
			return UI.TabView "PrimaryView" {
				Size = D2.fromScale(1, 1),
				UI.fill(),
				selection = mode,
				placement = "none",
				retention = "top",
				tabs = tabs,
			}
		end
		return UI.NavigationStack {
			Name = if id == "primary" then "Folders" else "LinkedFolders",
			Size = D2.fromScale(1, 1),
			UI.fill(),
			path = navigation,
			root = {
				title = "Files",
				content = function()
					return content(nil)
				end,
			},
			destinations = {
				folder = {
					title = function(use: Use): string
						local entries = use(navigation)
						local entry = entries[#entries]
						for _, item in use(rows) do
							if entry and item.id == entry.value then
								return item.name
							end
						end
						return "Folder"
					end,
					content = function(entry: NavigationEntry?): Instance
						local value = assert(entry).value
						return content(if type(value) == "string" then value else nil)
					end,
				},
			},
		}
	end
	local function folderViews(): Frame
		return UI.NavigationSplitView "Views" {
			alwaysShowResizeHandle = true,
			detailVisible = linked,
			preferredCompactColumn = splitColumn,
			sidebarWidth = splitWidth,
			maxSidebarWidth = 1000,
			minDetailWidth = 440,
			backLabel = "Back to Files",
			detailLabel = "Open linked view",
			sidebar = function()
				return UI.NavigationSplitView "PrimaryViews" {
					alwaysShowResizeHandle = true,
					detailVisible = transfers,
					preferredCompactColumn = inboxColumn,
					sidebarWidth = inboxWidth,
					backLabel = "Back to Files",
					detailLabel = "Open Inbox",
					sidebar = function()
						return folderNavigation("primary")
					end,
					detail = function()
						return UI.VStack "InboxView" {
							width = "fill",
							height = "fill",
							UI.fill(),
							UI.Text { text = "Inbox · drop files or images here", textRole = "caption" },
							inboxView(),
						}
					end,
				}
			end,
			detail = function()
				return UI.VStack "LinkedView" {
					width = "fill",
					height = "fill",
					UI.Text { text = "Linked view · independent sort", textRole = "caption" },
					folderNavigation("linked"),
				}
			end,
		}
	end

	local function editingToggle(visible: (Use) -> boolean): TextButton
		return UI.Toggle "EnableEditing" {
			Visible = visible,
			label = "Enable editing",
			value = editingEnabled,
			onChange = function(value: boolean)
				editingEnabled:set(value)
				message:set("")
				if not value then
					editing:set(false)
					creating:set(false)
				end
			end,
		}
	end
	local function gridSizeControl(): Frame
		local slider = UI.Slider "GridSize" {
			label = "Grid size",
			value = gridSize,
			min = 140,
			max = 300,
			step = 10,
			format = function(value: number)
				return `{math.round(value / 150 * 100)}%`
			end,
			Size = D2.new(1, 0, 0, 0),
			Visible = function(use: Use): boolean
				return use(mode) == "icons"
			end,
		}
		Host.UISizeConstraint { MaxSize = ctx.types.Vector2.new(400, math.huge) }.Parent = slider
		return slider
	end
	local operations: { StringPickerOption } =
		{ { value = "move", label = "Move" }, { value = "copy", label = "Copy" } }
	local modes: { StringPickerOption } = {
		{ value = "icons", label = "Icons", icon = "view.grid" },
		{ value = "list", label = "List", icon = "view.list" },
		{ value = "details", label = "Details", icon = "view.table" },
	}
	local demoItems: { MenuItem } = {
		{ id = "refuse", label = "Refuse edits", checked = refuse },
		{
			id = "large",
			label = "Load 1,000 files",
			onSelect = function()
				seed(1000)
			end,
		},
		{
			id = "reset",
			label = "Reset to 24 files",
			onSelect = function()
				seed(24)
			end,
		},
		{
			id = "ready",
			label = "Show files",
			onSelect = function()
				state:set("ready")
			end,
		},
		{
			id = "loading",
			label = "Show loading",
			onSelect = function()
				state:set("loading")
			end,
		},
		{
			id = "error",
			label = "Show load error",
			onSelect = function()
				state:set("error")
			end,
		},
	}
	local function fileOptions(): Frame
		return UI.VStack "FileOptions" {
			width = "fill",
			gap = "s",
			editingToggle(short),
			labels(),
			Compose.show(transfers, function()
				return UI.VStack {
					width = "fill",
					gap = "s",
					UI.Text {
						text = "Drag files between the library and Inbox. Choose Move or Copy. Drag the portrait into either collection to create a file.",
						wrap = true,
						Size = D2.fromScale(1, 0),
						AutomaticSize = E.AutomaticSize.Y,
						textRole = "caption",
					},
					assets(),
				}
			end),
			UI.HStack "Filters" {
				align = "center",
				width = "fill",
				gap = "s",
				wrap = true,
				UI.TextInput "FilterFiles" {
					placeholder = "Filter files",
					value = query,
					Size = D2.fromOffset(200, 36),
					onChange = function(v: string)
						query:set(v)
					end,
				},
				button("Clear", "Clear filter", function()
					query:set("")
				end),

				UI.Picker "TransferOperation" {
					Size = D2.fromOffset(0, 0),
					AutomaticSize = E.AutomaticSize.XY,
					sizing = "hug",
					selected = operation,
					Visible = transfers,
					options = operations,
				},
				UI.Menu "DemoOptions" {
					label = "Demo options",
					items = demoItems,
				},
			},
			Compose.show(short, gridSizeControl),
		}
	end

	return {
		views = views,
		button = button,
		wide = wide,
		createPrompt = createPrompt,
		hasSelection = hasSelection,
		folderViews = folderViews,
		editingToggle = editingToggle,
		gridSizeControl = gridSizeControl,
		modes = modes,
		fileOptions = fileOptions,
	}
end
