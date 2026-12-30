--!strict
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type DatasetModule = typeof(require("./dataset"))

type Context = typeof(require("@repo/examples/performance/lab/workload_types").Context)
type TextValue = typeof(require("@repo/tools/typecheck/aliases").TextPropsText)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)

type Row = typeof(require("@repo/examples/performance/lab/workload_types").Row)
return function(ctx: Context, name: string, dataset: DatasetModule)
	local setup = require("./workload_state")(ctx, name, dataset)
	local runtime, Host, UI, types = ctx.runtime, ctx.Host, ctx.UI, ctx.types
	local Compose = setup.Compose
	local D2 = setup.D2
	local E = setup.E
	local C3 = setup.C3
	local Table = setup.Table
	local Picker = setup.Picker
	local Toggle = setup.Toggle
	local state = setup.state
	local readText = setup.readText
	local stack = setup.stack
	local bindCell = setup.bindCell
	local viewport = setup.viewport
	local list = setup.list
	local transient = setup.transient
	function state.build(): GuiObject
		if name == "virtual-list-scroll" or name == "lab-dense-scroll" then
			return list(2000)
		elseif name == "lab-collection-churn" then
			return list(800)
		elseif name == "hud-binding-storm" then
			state.speed = bindCell(0)
			return stack({
				readText(function(use: Use)
					return `{use(assert(state.speed))} sps`
				end),
				UI.Button {
					label = "Boost",
				},
			})
		elseif name == "settings-churn" or name == "screen-lifecycle-churn" or name == "async-image-grid" then
			state.anchor = Host.Frame {
				Size = D2.fromScale(1, 1),
				if name ~= "async-image-grid" then readText("HUD") else nil,
			}
			return assert(state.anchor)
		elseif name == "collection-mutation" then
			local items: { Row } = {}
			for index = 1, ctx.rowCount or 8 do
				items[index] = { id = `r{index}`, name = `Racer {index}` }
			end
			local initialSelection: { [string]: boolean } = {}
			state.rows, state.collectionSelection = Compose.cell(items), Compose.cell(initialSelection)
			state.selected = state.collectionSelection
			local function cell(current: ReadOnlyValue<Row>): GuiObject
				return Host.TextLabel {
					Text = function(use: Use)
						return use(current).name
					end,
					TextSize = 14,
					BackgroundTransparency = 1,
					Size = D2.fromScale(1, 1),
				}
			end
			local node = Table {
				from = state.rows,
				key = function(item: Row): string
					return item.id
				end,
				columns = {
					{ id = "name", minWidth = 80, render = cell },
					{ id = "n", width = 48, render = cell },
				},
				itemSize = 40,
				header = false,
				selection = state.collectionSelection,
				selectionMode = "multiple",
				status = state.status,
			}
			for _, child in node:GetChildren() do
				if child.Name == "Body" then
					viewport(child)
				end
			end
			return node
		elseif name == "async-image-burst" then
			state.images, state.inflight = {}, {}
			state.async = { completed = 0, stale = 0, dropped = 0 }
			local children: { Instance } = {}
			for index = 1, 12 do
				local image = Compose.cell("rbxassetid://0")
				state.images[index] = image
				table.insert(
					children,
					Host.ImageLabel { Name = `Img{index}`, Image = image, Size = D2.fromOffset(64, 64) }
				)
			end
			return stack(children)
		elseif name == "animation-interruption" then
			state.value, state.current = bindCell(0), 0
			return Host.TextLabel "Meter" {
				Text = function(use: Use)
					return string.format("%.1f%%", use(assert(state.value)) * 100)
				end,
				TextSize = 20,
				BackgroundTransparency = 1,
				Size = D2.fromScale(1, 1),
			}
		elseif name == "locale-textsize-change" or name == "picker-segmented-textsize" then
			local expanded, textSize = bindCell(false), bindCell(1)
			state.expanded, state.textSize = expanded, textSize
			state.locale = Compose.cell("en-us")
			local children: { Instance } = {}
			local function label(text: TextValue, size: number)
				return Host.TextLabel {
					Text = text,
					TextSize = function(use: Use)
						return size * use(textSize)
					end,
					Size = D2.new(1, 0, 0, 30),
					BackgroundTransparency = 1,
					TextColor3 = C3.fromRGB(230, 232, 238),
					TextXAlignment = E.TextXAlignment.Left,
					Host.UIPadding { PaddingLeft = types.UDim.new(0, 12) },
				}
			end
			if name == "locale-textsize-change" then
				for index = 1, 8 do
					table.insert(children, label(`Menu item {index}`, 16))
				end
			else
				local selected = Compose.cell("normal")
				state.selected = selected
				table.insert(children, label("Race setup", 18))
				table.insert(
					children,
					Picker {
						label = "Difficulty",
						style = "segmented",
						selected = selected,
						textSize = function(use: Use)
							return 16 * use(textSize)
						end,
						options = {
							{ value = "easy", label = "Easy" },
							{ value = "normal", label = "Normal" },
							{ value = "hard", label = "Hard" },
						},
					}
				)
				table.insert(children, label("Affects rival speed and damage.", 14))
			end
			return stack(children)
		elseif
			name == "alert-present-dismiss"
			or name == "picker-menu-open-close"
			or name == "radial-menu-open-close"
		then
			return stack({
				UI.Button {
					label = "Open",
					onActivate = function()
						state.presented:set(true)
					end,
				},
				transient(
					if name == "alert-present-dismiss"
						then "alert"
						elseif name == "radial-menu-open-close" then "radial"
						else "picker"
				),
			})
		elseif name == "scroll-focus-traversal" or name == "native-scroll-drag" then
			local children: typeof(require("@repo/tools/typecheck/aliases").ScrollingFrameProps) =
				{ CanvasSize = D2.fromOffset(0, 1500), Size = D2.fromScale(1, 1), Host.UIListLayout {} }
			for index = 1, if name == "scroll-focus-traversal" then 16 else 30 do
				local node = UI.Button {
					Name = `Row{index}`,
					label = `Row {index}`,
					Size = if name == "native-scroll-drag" then D2.new(1, 0, 0, 48) else nil,
				}
				table.insert(state.nodes, node)
				if name == "native-scroll-drag" then
					local drag = Host.UIDragDetector {
						DragStart = function(position)
							state.dragActive = true
							state.lastDrag = position
						end,
						DragContinue = function(position)
							assert(state.dragActive, "drag move has no native session")
							state.lastDrag = position
							state.dragMoves = (state.dragMoves or 0) + 1
						end,
						DragEnd = function(position)
							assert(state.dragActive, "drag end has no native session")
							state.dragActive = false
							if position.X >= 0 and position.X <= 400 and position.Y >= 0 and position.Y <= 200 then
								state.dropTarget = if position.X < 200 then "SlotA" else "SlotB"
								state.drops = (state.drops or 0) + 1
							end
						end,
					}
					runtime.mount(function()
						return drag
					end, node)
					table.insert(state.controls, drag)
				end
				children[#children + 1] = node
			end
			state.list = viewport(Host.ScrollingFrame(children))
			return state.list
		elseif name == "adaptive-navigation-images" or name == "navigation-customization" then
			local selected = Compose.cell("garage")
			state.selected = selected
			local placement: "topBar" | "sidebar" = "topBar"
			state.placement = Compose.cell(placement)
			state.contentBuilds = 0
			local tabs: { Tab } = {
				{
					id = "garage",
					label = "Garage",
					content = function(): Instance
						state.contentBuilds = assert(state.contentBuilds) + 1
						local children: typeof(require("@repo/tools/typecheck/aliases").ScrollingFrameProps) = {
							Name = "Cars",
							Size = D2.fromScale(1, 1),
							AutomaticCanvasSize = E.AutomaticSize.Y,
							Host.UIGridLayout { CellSize = D2.fromOffset(180, 180) },
						}
						for index = 1, 24 do
							local card = UI.Button {
								Name = `Car{index}`,
								label = `Race car {index}`,
								subtitle = "Ready to race",
								image = dataset.IMAGE_KEYS[(index - 1) % #dataset.IMAGE_KEYS + 1],
								imageFraming = "crop",
								onActivate = function() end,
							}
							table.insert(state.nodes, card)
							children[#children + 1] = card
						end
						return Host.ScrollingFrame(children)
					end,
				},
				{
					id = "race",
					label = "Race",
					content = function(): Instance
						return readText("Race")
					end,
				},
				{
					id = "settings",
					label = "Settings",
					content = function(): Instance
						return readText("Settings")
					end,
				},
			}
			state.tabs = tabs
			local initialOrder: { order: { string }?, hidden: { string }? } =
				{ order = { "garage", "race", "settings" } }
			state.customization = Compose.cell(initialOrder)
			state.afterRun = function()
				if ctx.frame then
					for _ = 1, 60 do
						assert(ctx.frame)()
					end
				end
			end
			return UI.TabView {
				tabs = tabs,
				selection = selected,
				customization = state.customization,
				placement = state.placement,
				style = "sidebarAdaptable",
			}
		elseif string.sub(name, 1, 11) == "theme-swap-" then
			state.packages = assert(ctx.themePackages, "theme workload requires original package fixtures")
			state.palette = Compose.cell(assert(state.packages)[1])
			local themeName: string? = if ctx.themeNames then ctx.themeNames[1] else nil
			state.themeName = if themeName then Compose.cell(themeName) else nil
			local themed = ctx.Facet.controls(runtime, { types = types, theme = state.palette })
			local sheet = ctx.Facet.themes.createStyleSheet(runtime, state.palette, {
				types = types,
				theme = state.themeName,
			})
			local themeControls = {
				themed.Text "Head" { text = "Garage", TextSize = 20 },
				themed.Button "Go" { label = "Go", onActivate = function() end },
				themed.Toggle "Flag" { label = "Flag", value = Compose.cell(true) },
				themed.ProgressView "Bar" { value = 0.6 },
			}
			state.themeControls = themeControls
			state.themeSheet = sheet
			return stack({
				sheet,
				Host.StyleLink { StyleSheet = Compose.static(sheet) },
				themeControls[1],
				Host.Frame {
					Size = D2.new(1, 0, 0, 0),
					AutomaticSize = E.AutomaticSize.Y,
					BackgroundTransparency = 1,
					Host.UIListLayout { FillDirection = E.FillDirection.Horizontal, Padding = types.UDim.new(0, 8) },
					themeControls[2],
					themeControls[3],
				},
				themeControls[4],
			})
		else
			local children: { Instance } = {}
			local count = if name == "shadow-storm" then 100 elseif name == "stylesheet-state-churn" then 40 else 8
			for index = 1, count do
				if name == "shadow-storm" then
					local value = bindCell(0)
					table.insert(
						children,
						Host.Frame {
							BackgroundTransparency = value,
							Size = D2.fromOffset(30, 30),
							Host.UICorner {},
							Host.UIStroke { Thickness = 2 },
							Host.UIShadow {
								Transparency = value,
								BlurRadius = types.UDim.new(0, 8),
							},
						}
					)
				elseif name == "stylesheet-state-churn" then
					local value = bindCell(index == 1)
					local control = Toggle { label = `Option {index}`, value = value }
					table.insert(state.nodes, control)
					table.insert(children, control)
				else
					local value = bindCell(0)
					table.insert(
						children,
						readText(function(use: Use)
							return tostring(use(value))
						end, index)
					)
				end
			end
			if name == "dense-hud" then
				state.progress = Compose.cell(0)
				state.boosts = Compose.cell(0)
				state.activate = function()
					assert(state.boosts):set(assert(state.boosts):peek() + 1)
				end
				state.boostText = readText(function(use: Use)
					return `Boost x{use(assert(state.boosts))}`
				end, "Boosts")
				table.insert(children, assert(state.boostText))
				table.insert(
					children,
					UI.ProgressView {
						value = state.progress,
					}
				)
				local markers = {}
				for index = 1, 12 do
					markers[index] = { id = `m{index}`, x = index * 7 }
				end
				state.markers = Compose.cell(markers)
				table.insert(
					children,
					Host.Frame "Markers" {
						BackgroundTransparency = 1,
						Size = D2.new(1, 0, 0, 6),
						Compose.keyed({
							from = assert(state.markers),
							key = function(item: { id: string, x: number }): string
								return item.id
							end,
							render = function(current: ReadOnlyValue<{ id: string, x: number }>): GuiObject
								return Host.Frame { Name = `Dot-{current:peek().id}`, Size = D2.fromOffset(6, 6) }
							end,
						}),
					}
				)
				for index = 1, 4 do
					local button = UI.Button {
						label = `Action {index}`,
						onActivate = function()
							assert(state.activate)()
						end,
					}
					table.insert(state.nodes, button)
					table.insert(children, button)
				end
			end
			return stack(children)
		end
	end

	return {
		setup = setup,
	}
end
