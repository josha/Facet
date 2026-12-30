--!strict
local BrowserTypes = require("./browser_types")
type Page = BrowserTypes.Page
type Context = BrowserTypes.Context
type MountOpts = BrowserTypes.MountOpts
type Sides = typeof(require("@repo/tools/typecheck/aliases").Sides)

type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)
type ExampleContext = typeof(require("@repo/examples/types").Context)
local catalog = require("./catalog")
type Controls = typeof(require("@repo/tools/typecheck/aliases").Controls)
type TextInputCellProps = typeof(require("@repo/tools/typecheck/aliases").TextInputCellProps)
type OutlineEntry = {
	id: string,
	label: string,
	selected: (Use) -> boolean,
	matches: (string) -> boolean,
	pick: () -> (),
}
local dragDropDemo: (Context) -> Frame = require("./drag_drop_demo")
local pageKey = require("./page_key")

local function textInputProps(props: TextInputCellProps): TextInputCellProps
	return props
end

return function(opts: MountOpts)
	local pagesUI = require("./browser_pages")(opts)
	local session = pagesUI.examples.session
	local app = session.app
	local ctx = session.ctx
	local cat = session.cat
	local settings = session.settings
	local UI = session.UI
	local Compose = session.Compose
	local Host = session.Host
	local state = session.state
	local env = session.env
	local logical = session.logical
	local roomy = session.roomy
	local compact = session.compact
	local caption = session.caption
	local when = session.when
	local pageState = session.pageState
	local recordError = pagesUI.examples.recordError
	local Page = pagesUI.Page
	local StylePage = pagesUI.StylePage
	local SettingsPage = pagesUI.SettingsPage
	local function Detail(): GuiObject
		local current: ReadOnlyValue<{ { id: string, revision: number } }> = Compose.formula(function(use: Use)
			local top = use(state.top)
			local id = if top == "catalog" then use(state.selected) else "@" .. top
			local revision = if top == "catalog" then use(pageState(cat.pages[id]).revision) else 0
			return { { id = id, revision = revision } }
		end)
		local detail: StackProps = { Name = "Detail", width = "fill", height = "fill" }
		local pages = Compose.keyed({
			from = current,
			key = pageKey,
			render = function(item: ReadOnlyValue<{ id: string, revision: number }>): GuiObject
				local id = item:peek().id
				if id == "@style" then
					return StylePage()
				elseif id == "@settings" then
					return SettingsPage()
				elseif id == "@drag-drop" then
					return dragDropDemo(ctx)
				end
				local ok, node = pcall(Page, cat.pages[id])
				if ok then
					return node
				end
				recordError(id, "page", node)
				return caption(`Page failed: {node}`)
			end,
		})
		detail[#detail + 1] = UI.VStack "Body" { width = "fill", height = "fill", UI.fill(), pages }
		return UI.VStack(detail)
	end

	local function matches(page: Page, query: string): boolean
		if query == "" then
			return true
		end
		local hay = string.lower(page.title .. " " .. ((page.data and page.data.alias) or ""))
		return string.find(hay, string.lower(query), 1, true) ~= nil
	end

	local function pageRow(
		id: string,
		label: string,
		isSelected: (Use) -> boolean,
		pick: () -> (),
		shown: (Use) -> boolean
	)
		return UI.Button {
			Name = id,
			Visible = shown,
			label = label,

			appearance = "utility",
			controlSize = "compact",
			textSize = "body",
			selected = isSelected,
			onActivate = function()
				pick()
			end,
			Size = function(use: Use)
				local package = use(ctx.theme)
				local dense = math.max(32, package.metrics.targetSizes.pointer or 44)
				return UDim2.new(1, 0, 0, if use(env.interactionClasses).primary == "pointer" then dense else 44)
			end,
			AutomaticSize = Enum.AutomaticSize.None,
			TextXAlignment = Enum.TextXAlignment.Left,
		}
	end

	local function Outline(onPick: (() -> ())?): GuiObject
		local function group(id: string, label: string, entries: { OutlineEntry })
			local function any(use: Use): boolean
				local q = use(state.query)
				for _, e in entries do
					if e.matches(q) then
						return true
					end
				end
				return false
			end
			return UI.DisclosureGroup {
				Name = `G_{id}`,
				label = label,
				appearance = "outline",
				textSize = "body",
				indent = "m",
				expanded = state.expanded[id],
				Size = UDim2.fromScale(1, 0),
				Visible = any,
				content = function(): Instance
					local rows: StackProps = { Name = "Rows", width = "fill" }
					for _, e in entries do
						local row = pageRow(e.id, e.label, e.selected, function()
							e.pick()
							if onPick then
								onPick()
							end
						end, function(use: Use)
							return e.matches(use(state.query))
						end)
						rows[#rows + 1] = row
					end
					return UI.VStack(rows)
				end,
			}
		end
		local groups: StackProps = { Name = "Tree", width = "fill", gap = 0, padding = { bottom = "m" } }
		for _, family in cat.families do
			local entries = {}
			for _, page in family.pages do
				table.insert(entries, {
					id = `P_{page.id}`,
					label = page.title,
					selected = function(use: Use)
						return use(state.top) == "catalog" and use(state.selected) == page.id
					end,
					matches = function(q)
						return matches(page, q)
					end,
					pick = function()
						app.runtime:batch(function()
							state.top:set("catalog")
							state.selected:set(page.id)
						end)
					end,
				})
			end
			groups[#groups + 1] = group(family.id, family.label, entries)
		end
		local labEntries = {}
		for _, entry in { { id = "drag-drop", label = "Drag and drop demo" }, { id = "style", label = "Style" } } do
			table.insert(labEntries, {
				id = `L_{entry.id}`,
				label = entry.label,
				selected = function(use: Use)
					return use(state.top) == entry.id
				end,
				matches = function(q)
					return q == "" or string.find(string.lower(entry.label), string.lower(q), 1, true) ~= nil
				end,
				pick = function()
					state.top:set(entry.id)
					if onPick then
						onPick()
					end
				end,
			})
		end
		groups[#groups + 1] = group("lab", "Lab", labEntries)
		local search = UI.TextInput(textInputProps {
			Name = "Search",
			value = state.query,
			placeholder = "Search...",
			presentation = "search",
			clearButton = true,
			controlSize = "compact",
			Size = UDim2.fromScale(1, 0),
		})
		local padding: Sides = { top = "s", left = "s", right = "s" }
		return UI.VStack "OutlineList" {
			width = "fill",
			height = "fill",
			gap = "s",
			padding = padding,
			search,
			UI.Button "L_settings" {
				label = "Settings",
				icon = "settings",
				controlSize = "compact",
				selected = function(use: Use)
					return use(state.top) == "settings"
				end,
				onActivate = function()
					state.top:set("settings")
					if onPick then
						onPick()
					end
				end,
				Size = UDim2.fromScale(1, 0),
			},
			UI.ScrollView "Outline" {
				width = "fill",
				height = "fill",
				UI.fill(),
				UI.VStack(groups),
			},
		}
	end

	local function Catalog(): GuiObject
		return UI.VStack "Catalog" {
			width = "fill",
			height = "fill",
			when(roomy, function()
				local pane = UI.VStack "OutlinePane" {
					height = "fill",
					width = function(use: Use)
						return math.clamp(math.floor(use(logical).width * 0.22), 240, 305)
					end,
					Outline(),
				}
				pane:AddTag("facet-pane")

				UI.focusSection(pane)
				return UI.HStack "Split" {
					width = "fill",
					height = "fill",
					gap = 0,
					pane,
					UI.Divider "PaneDivider" { appearance = "strong" },
					UI.VStack "DetailPane" {
						width = "fill",
						height = "fill",
						UI.fill(),
						Detail(),
					},
				}
			end),
			when(compact, function()
				local function open()
					state.compactPath:set({ { id = "page" } })
				end
				return UI.NavigationStack({
					path = state.compactPath,
					backLabel = "Controls",
					Size = UDim2.fromScale(1, 1),
					root = {
						title = "Controls",
						content = function(): Instance
							local outline = Outline(open)

							UI.focusSection(outline, { focusOnAppear = `P_{state.selected:peek()}` })
							return outline
						end,
					},
					destinations = {
						page = {
							title = function(use: Use)
								local top = use(state.top)
								if top ~= "catalog" then
									return if top == "settings"
										then "Settings"
										elseif top == "drag-drop" then "Drag and drop demo"
										else "Style"
								end
								local page = cat.pages[use(state.selected)]
								return if page then page.title else ""
							end,
							content = function(): Instance
								return UI.VStack "Current" {
									width = "fill",
									height = "fill",
									Detail(),
								}
							end,
						},
					},
				}, "Browse")
			end),
		}
	end

	app.mount(function()
		local roomSize = Compose.cell<<Vector2?>>(nil)
		local device = Compose.formula(function(use: Use)
			local size = use(roomSize) or use(env.viewportSize)
			return settings.device(use, { width = math.max(size.X, 320), height = math.max(size.Y, 240) })
		end)
		Compose.watch(function(use: Use)
			local size = use(device).logical
			logical:set(size)
			settings.viewport:set(Vector2.new(size.width, size.height))
		end)
		local deviceProps: StackProps = {
			Size = function(use: Use)
				local d = use(device)
				return if d.simulated
					then UDim2.fromOffset(d.logical.width, d.logical.height)
					else UDim2.fromScale(1 / d.scale, 1 / d.scale)
			end,
			AutomaticSize = Enum.AutomaticSize.None,
			ClipsDescendants = true,

			padding = function(use: Use)
				local d = use(device)
				if use(settings.cells.platform) ~= "tv" then
					return 0
				end
				local w, h = d.logical.width, d.logical.height
				return {
					left = math.floor(w * 0.05),
					right = math.floor(w * 0.05),
					top = math.floor(h * 0.05),
					bottom = math.floor(h * 0.05),
				}
			end,

			Host.UIStroke {
				Name = "DeviceEdge",
				Color = Color3.fromRGB(128, 128, 128),
				Thickness = 1,
				Transparency = function(use: Use)
					return if use(device).simulated then 0.4 else 1
				end,
			},
			Host.UIScale {
				Name = "Preview",
				Scale = function(use: Use)
					return use(device).scale
				end,
			},
			Catalog(),
		}
		local frame = UI.VStack "Device"(deviceProps)
		frame:AddTag("facet-surface")
		Compose.watch(function(use)
			frame.BackgroundTransparency = if use(ctx.sceneVisible) then 1 else 0
		end)
		local stage = UI.ZStack "Stage" {
			width = "fill",
			height = "fill",
			alignH = "center",
			alignV = "center",
			frame,
		}
		local room = UI.environment(stage)
		Compose.watch(function(use: Use)
			roomSize:set(use(room.viewportSize))
		end)
		return ctx.preview((ctx :: unknown) :: ExampleContext, stage, frame)
	end)

	return {
		pagesUI = pagesUI,
		Outline = Outline,
	}
end
