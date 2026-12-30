--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local reducedMotion = require("./motion").reduced
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local NavigationProps = require("./navigation_props")
local MenuItems = require("./nav_menu_items")
local MenuRows = require("./nav_menu_rows")
local MenuPlacement = require("./nav_menu_placement")
local MenuFocus = require("./nav_menu_focus")
local arrival = require("./overlay_arrival")

local ancestorModule: typeof(require("./nav_menu_ancestors"))? = nil

type MenuEntry<V> = MenuItems.MenuEntry<V>

local function branch<V>(items: { Nav.MenuItem<V> }, id: string): Nav.MenuAction<V>?
	for _, item in items do
		if item.divider ~= true and item.id == id then
			return item
		end
	end
	return nil
end

return function(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: Nav.Surfaces)
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local readSource = ctx.readSource
	local readText = read<<string?>>
	local E, D2, D = ctx.types.Enum, ctx.types.UDim2, ctx.types.UDim
	local itemModel = MenuItems(ctx)
	local actionItem, menuItems = itemModel.actionItem, itemModel.menuItems
	local menuRow = MenuRows(ctx, UI, surfaces)
	local placePanel = MenuPlacement(ctx, surfaces, itemModel.resolveWidth)
	local focus = MenuFocus(ctx, surfaces)
	local function padding(use: ComposeTypes.Use): UDim
		return D.new(0, ctx.metric("space.xs", use))
	end
	local function menuPanel<V>(
		spec: NavigationProps.MenuSpec<V>,
		close: () -> (),
		anchor: GuiObject,
		nonmodal: boolean?,
		phase: Nav.PresencePhase?,
		motion: Nav.MotionTiming?,
		pointer: ComposeTypes.ReadOnlyValue<Vector2?>?,
		closeCommand: (boolean | "automatic")?
	): Frame
		local readItems = read<<{ Nav.MenuItem<V> }>>
		local actionItem = actionItem<<V>>
		local menuItems = menuItems<<V>>
		local popoverTiming = ctx.motionTiming("menu")
		local timing: Nav.MotionTiming = motion or { enter = popoverTiming.enter, exit = popoverTiming.exit }
		local present = ctx.motionEase("present")
		local slide = ctx.metric("motion.distances.menuSlide")
		local entered = Compose.cell(false)
		if phase then
			arrival.prepare(phase, entered)
		end
		local appearance = if phase then surfaces.appearance(phase, timing, entered) else nil
		local hitFloor = ctx.hitFloor()
		local path: ComposeTypes.Value<{ string }> = Compose.cell({})
		local branchYs: ComposeTypes.Value<{ number }> = Compose.cell({})
		local rowNodes: { [string]: GuiObject } = {}
		local enter: (string, GuiObject?, { string }?) -> ()
		local pendingFocus: string?
		local sheeted = Compose.cell(false)
		local reduce = reducedMotion(ctx)
		local levelClock = runtime.timeline({ duration = popoverTiming.enter, autoplay = false })
		local levelDirection = Compose.cell(0)
		local levelReady = Compose.cell(true)
		local pendingLevel = false
		local depthSeen = 0
		Compose.watch(function(use: ComposeTypes.Use)
			local depth = #use(path)
			if depth ~= depthSeen then
				levelDirection:set(if depth > depthSeen then 1 else -1)
				depthSeen = depth
				pendingLevel = true
			end
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			if use(levelReady) and pendingLevel then
				pendingLevel = false
				levelClock:restart()
			end
		end)
		local presentedLevel = 1
		local function level(use: ComposeTypes.Use?): number
			if phase and readSource(phase.exiting, use) then
				return presentedLevel
			end
			local direction: number = if use then use(levelDirection) else levelDirection:peek()
			if direction == 0 or reduce(use) then
				presentedLevel = 1
				return 1
			end
			if not readSource(levelReady, use) then
				presentedLevel = 0
				return 0
			end
			presentedLevel = present(readSource(levelClock.progress, use))
			return presentedLevel
		end
		local shown: Nav.Presence? = if appearance
			then {
				opacity = function(use: ComposeTypes.Use?): number
					return appearance.opacity(use) * (if readSource(sheeted, use) then 1 else level(use))
				end,
				travel = function(use: ComposeTypes.Use?): number
					return appearance.travel(use) * (if readSource(sheeted, use) then 1 else level(use))
				end,
			}
			else nil
		local rootItems = Compose.formula(function(use: ComposeTypes.Use): { Nav.MenuItem<V> }
			return menuItems(readItems(spec.items, use), use)
		end)
		local current = Compose.formula(function(use: ComposeTypes.Use): { Nav.MenuItem<V> }
			local items = use(rootItems)
			for _, id in use(path) do
				local found = branch(items, id)
				if not found or not found.children then
					break
				end
				items = readItems(found.children, use)
			end
			return items
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			local items, valid = use(rootItems), {}
			for _, id in path:peek() do
				local found = branch(items, id)
				if not found or not found.children then
					break
				end
				table.insert(valid, id)
				items = readItems(found.children, use)
			end
			if #valid ~= #path:peek() then
				path:set(valid)
			end
		end)
		local function back()
			local previous = table.clone(path:peek())
			if #previous == 0 then
				close()
			else
				pendingFocus = table.remove(previous)
				path:set(previous)
			end
		end
		local widths: ComposeTypes.Value<{ [string]: number }> = Compose.cell({})
		local entries = Compose.formula(function(use: ComposeTypes.Use): { MenuEntry<V> }
			local out: { MenuEntry<V> } = {}
			local afterRow = false
			for index, item in use(current) do
				local key = tostring(item.id or index)
				if item.divider ~= true then
					local heading = readText(actionItem(item).sectionTitle, use)
					if heading ~= nil and heading ~= "" then
						table.insert(out, { key = "Section:" .. key, heading = heading })
						afterRow = false
					end
				end
				table.insert(out, { key = key, item = item, ruled = afterRow and item.divider ~= true })
				afterRow = item.divider ~= true
			end
			return out
		end)
		local rowState: MenuRows.RowState = {
			hitFloor = hitFloor,
			sheeted = sheeted,
			path = path,
			rowNodes = rowNodes,
			widths = widths,
			enter = function(id: string, node: GuiObject?, prefix: { string }?)
				enter(id, node, prefix)
			end,
			close = close,
		}
		local function rowPadding(use: ComposeTypes.Use): UDim
			return if use(sheeted) then D.new(0, 8) else padding(use)
		end
		local rows = Host.Frame "MenuRows" {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			Host.UIListLayout {
				FillDirection = E.FillDirection.Vertical,
				SortOrder = E.SortOrder.LayoutOrder,
				Padding = function(use: ComposeTypes.Use)
					return D.new(0, if use(sheeted) then 8 else 0)
				end,
			},
			Compose.show(function()
				return spec.query ~= nil
			end, function()
				return UI.TextInput "Search" {
					value = assert(spec.query),
					placeholder = "Search",
					LayoutOrder = -2,
				}
			end),
			Compose.show(function(use: ComposeTypes.Use)
				return #use(path) > 0 and use(sheeted)
			end, function()
				return parts.back(ctx, UI, spec.backLabel, back, {
					LayoutOrder = -1,
					Size = D2.new(1, 0, 0, 44),
				})
			end),
			Compose.keyed({
				from = entries,
				key = function(entry: MenuEntry<V>)
					local item = entry.item
					return (if item and item.divider ~= true and item.description ~= nil then "D:" else "P:")
						.. entry.key
				end,
				render = function(
					entrySource: ComposeTypes.ReadOnlyValue<MenuEntry<V>>,
					index: ComposeTypes.ReadOnlyValue<number>
				)
					return menuRow.entry(entrySource, index, rowState)
				end,
			}),
			Host.UIPadding {
				PaddingTop = rowPadding,
				PaddingBottom = rowPadding,
				PaddingLeft = rowPadding,
				PaddingRight = rowPadding,
			},
		}
		if closeCommand ~= nil and closeCommand ~= false then
			surfaces.attach(rows, {
				Compose.show(function(use: ComposeTypes.Use)
					return closeCommand == true or use(sheeted)
				end, function()
					return UI.Button "CloseCommand" {
						name = "Close",
						icon = "close",
						LayoutOrder = 2147483647,
						Size = parts.closeRow(ctx),
						AutomaticSize = E.AutomaticSize.None,
						onActivate = function(_input: InputObject?, _count: number?)
							close()
						end,
					}
				end),
			})
		end
		runtime.decorate(rows, {
			Position = function(use: ComposeTypes.Use)
				local direction = use(levelDirection)
				if not use(sheeted) or direction == 0 or reduce(use) then
					return D2.fromOffset(0, 0)
				end
				return D2.fromOffset(direction * slide * (1 - level(use)), 0)
			end,
		})
		local scroller = Host.ScrollingFrame "MenuScroll" {
			Selectable = false,
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 1),
			BorderSizePixel = 0,
			AutomaticCanvasSize = E.AutomaticSize.Y,
			CanvasSize = D2.fromOffset(0, 0),
			ScrollingDirection = E.ScrollingDirection.Y,
			ScrollBarThickness = 4,
			VerticalScrollBarInset = E.ScrollBarInset.ScrollBar,
			rows,
		}
		local levelFade = ctx.fade({
			Name = "MenuLevel",
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 1),
			scroller,
		}, nil, false)
		ctx.fadeTo(levelFade, function(use: ComposeTypes.Use): number
			if not use(sheeted) then
				return 0
			end
			return 1 - level(use)
		end)
		local panel = Host.Frame "MenuPanel" {
			Size = D2.fromOffset(280, 0),
			BorderSizePixel = 0,
			if shown
				then ctx.styled(
					ctx.fade({
						Name = "MenuGroup",
						BackgroundTransparency = 1,
						Size = D2.fromScale(1, 1),
						GroupTransparency = function(use: ComposeTypes.Use)
							return 1 - shown.opacity(use)
						end,
						levelFade,
					}, true, false),
					"menu-group"
				)
				else levelFade,
		}
		if shown then
			surfaces.attach(panel, {
				Host.UIGradient "PresentationFade" {
					Transparency = function(use: ComposeTypes.Use)
						return ctx.types.NumberSequence.new(1 - shown.opacity(use))
					end,
				},
			})
		end
		ctx.styled(panel, "menu")
		surfaces.skin(panel, nil, {
			reserve = function(): number
				return 0
			end,
		})
		local restKey = ""
		local sizes, rested = surfaces.atRest(
			if shown
				then shown.travel
				else function(): number
					return 1
				end,
			entered,
			{ panel, rows },
			function(use: ComposeTypes.Use): string
				local key = table.concat(use(path), "/")
				if phase and use(phase.exiting) then
					return restKey
				end
				restKey = key
				return key
			end
		)
		local measured, rowSize = sizes[1], sizes[2]
		local rowExtent = Compose.cell(rowSize:peek())
		local rowRest = ctx.runtime.settled {
			sample = function(): string
				return tostring(rowSize:peek())
			end,
			ready = function(): boolean
				local size = rowSize:peek()
				return size.X > 0 and size.Y > 0
			end,
			restart = function(use: ComposeTypes.Use): string
				return tostring(use(rowSize))
			end,
		}
		Compose.watch(function(use: ComposeTypes.Use)
			local size = use(rowSize)
			if not use(rested) or use(rowRest) then
				rowExtent:set(size)
			end
		end)
		enter = function(id: string, node: GuiObject?, prefix: { string }?)
			local nextPath = table.clone(prefix or path:peek())
			table.insert(nextPath, id)
			local row = node or rowNodes[id]
			local ys = table.clone(branchYs:peek())
			ys[#nextPath] = if row then row.AbsolutePosition.Y - panel.AbsolutePosition.Y else 0
			branchYs:set(ys)
			pendingFocus = nil
			path:set(nextPath)
		end
		Compose.watch(function(use: ComposeTypes.Use)
			levelReady:set(use(rested))
		end)
		local modal = if nonmodal
			then Host.Frame "SuggestionsOverlay" {
				BackgroundTransparency = 1,
				Size = D2.fromScale(1, 1),
				ZIndex = 100,
				panel,
			}
			else surfaces.modal(
				function()
					return panel
				end,
				back,
				{
					backgroundTransparency = function(use: ComposeTypes.Use): number
						return if use(sheeted) then 0.5 else 1
					end,
					appearance = if shown then shown.opacity else nil,
					onOutside = close,
					exiting = if phase then phase.exiting else nil,
					initialFocus = focus.landing(current:peek()),
				}
			)
		if nonmodal then
			ctx.modalPortal(modal, anchor)
			runtime.decorate(panel, { ZIndex = 101 })
		end
		local place, insets, asSheet, extent, surface = placePanel(
			spec,
			phase,
			pointer,
			anchor,
			modal,
			panel,
			rowState,
			sheeted,
			branchYs,
			levelDirection,
			rowExtent,
			measured,
			rested,
			shown,
			timing
		)
		focus.bind(modal, panel, rows, scroller, rowSize, surface, current, rowState, back, nonmodal, function()
			return pendingFocus
		end)
		surfaces.attach(modal, {
			Compose.keyed({
				from = function(use: ComposeTypes.Use): { MenuRows.AncestorLevel<V> }
					if use(asSheet) then
						return {}
					end
					local levels: { MenuRows.AncestorLevel<V> } = {}
					local items = use(rootItems)
					local prefix: { string } = {}
					for depth, selectedId in use(path) do
						table.insert(levels, {
							id = table.concat(prefix, "/"),
							items = items,
							prefix = table.clone(prefix),
							depth = depth,
						})
						local found = branch(items, selectedId)
						if not found or not found.children then
							break
						end
						items = readItems(found.children, use)
						table.insert(prefix, selectedId)
					end
					return levels
				end,
				key = function(level: MenuRows.AncestorLevel<V>)
					return level.id
				end,
				render = function(source: ComposeTypes.ReadOnlyValue<MenuRows.AncestorLevel<V>>)
					local ancestor = ancestorModule or require("./nav_menu_ancestors")
					ancestorModule = ancestor
					return ancestor(ctx, menuRow, source, rowState, place, insets, extent, padding)
				end,
			}),
		})
		return modal
	end
	return menuPanel
end
