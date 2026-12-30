--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local motion = require("./motion")
local ControlTypes = require("./control_types")
local NavigationProps = require("./navigation_props")
local segmentMetrics = require("./segment_metrics")
local pageLayers = require("./nav_page_layers")
local tabMetrics = require("./nav_tab_metrics")
local tabModel = require("./nav_tab_model")
local tabPages = require("./nav_tab_pages")
local tabStrip = require("./nav_tab_strip")
local tabLinksOf = require("./nav_tab_links")
local tabAccessories = require("./nav_tab_accessories")
local presentationReadiness = require("./presentation_readiness")
local layoutKit = require("./layout_kit")
local preparation = require("./preparation")

local TAB_VIEW_KEYS = table.freeze({
	"selection",
	"tabs",
	"sections",
	"customization",
	"accessories",
	"railWidth",
	"transition",
	"retention",
	"placement",
	"style",
	"sidebarPreference",
	"sidebarExpanded",
	"restoreScroll",
	"shoulderNavigation",
	"restoreFocus",
	"indicator",
	"track",
	"indicatorPlacement",
	"iconOnly",
	"textSize",
	"labelPlacement",
	"enabled",
	"onChange",
	"controlSize",
})

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces,
	layers: pageLayers.PageLayers
): ()
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local E, D2 = ctx.types.Enum, ctx.types.UDim2
	local readTabs = read<<{ Nav.Tab }>>
	local checkedSelection = layers.checkedSelection
	local nesting: tabPages.Nesting = { depth = 0 }
	UI.TabView = ctx.construct("TabView", function(spec: NavigationProps.TabViewSpec): Frame
		local retention = spec.retention
		assert(
			retention == nil or retention == "all" or retention == "top",
			"TabView.retention uses Compose all or top"
		)
		local depth = nesting.depth
		local tabLevel = motion.level(ctx)
		local nested = Compose.cell(depth > 0)
		local fit = spec.textSize == nil or spec.textSize == "fit"
		local sectionLabels = tabModel.check(ctx, spec)
		local byId = checkedSelection(spec.selection, readTabs(spec.tabs), "TabView")
		local tabMap, visibleTabs = tabModel.tabs(ctx, spec, sectionLabels)
		local properties =
			ctx.props(spec, TAB_VIEW_KEYS, { Name = "TabView", BackgroundTransparency = 1, Size = D2.fromScale(1, 1) })
		local frames = ctx.config.services.RunService
		local preparing = frames ~= nil and frames.PreRender ~= nil and runtime.host.frames ~= nil
		local root = if preparing
			then ctx.fade((properties :: unknown) :: Types.CanvasGroupProps, false, false)
			else Host.Frame(properties)
		if preparing then
			ctx.fadeTo(root, 1)
		end
		local layoutUnit = ctx.layoutUnit(root)
		local dimensions = ctx.layoutSize(root, layoutUnit)
		local function locate()
			local at: Instance? = root.Parent
			local inside = depth > 0
			while at and not inside do
				inside = at:GetAttribute("FacetTabPage") == true
				at = at.Parent
			end
			if nested:peek() ~= inside then
				nested:set(inside)
			end
		end
		runtime.connect(root, "AncestryChanged", locate)
		locate()
		local input = surfaces.service("UserInputService")
		local tenFoot = ctx.tenFoot()
		local placement, stowed, stow, collapsed =
			tabModel.place(ctx, spec, nested, dimensions, input, tenFoot, tabLevel)
		local function indicatorOf(use: ComposeTypes.Use): Nav.TabSelectionIndicator?
			local chosen = read<<Nav.TabSelectionIndicator?>>(spec.indicator, use)
			if (chosen == nil or chosen == "automatic") and spec.style == "sidebarAdaptable" then
				return "pill"
			end
			return chosen
		end

		local headHeight, footHeight, trailingWidth, aboveHeight =
			Compose.cell(0), Compose.cell(0), Compose.cell(0), Compose.cell(0)
		local underTopbar = Compose.cell(0)
		layoutKit.of(ctx).underTopbar(root, underTopbar)
		local railTop = Compose.formula(function(use: ComposeTypes.Use): number
			return use(headHeight) + use(underTopbar)
		end)
		local tabButtons: { [string]: TextButton } = {}
		local tabLinks = Compose.cell(0)
		local tabMeasures: { [string]: { position: ComposeTypes.ReadOnlyValue<Vector2>, size: ComposeTypes.ReadOnlyValue<Vector2> } } =
			{}
		local gui = surfaces.service("GuiService")
		local selectedObject = if gui then ctx.selection.observe() else Compose.cell<<GuiObject?>>(nil)
		local function tabEnabled(id: string, use: ComposeTypes.Use?): boolean
			local tab = ctx.readSource(tabMap, use)[id]
			return tab ~= nil and read(tab.enabled, use) ~= false
		end
		local buildPages = tabPages(
			ctx,
			surfaces,
			layers,
			spec,
			nesting,
			byId,
			tabMap,
			visibleTabs,
			tabButtons,
			gui,
			selectedObject,
			tabLevel
		)
		local isCurrent = Compose.selector(spec.selection)
		local function select(id: string): ()
			if read(spec.enabled) == false or id == spec.selection:peek() or not tabEnabled(id) then
				return
			end
			spec.selection:set(id)
			if spec.onChange then
				spec.onChange(id)
			end
		end
		local frame: tabMetrics.TabFrame = {
			fit = fit,
			placement = placement,
			visibleTabs = visibleTabs,
			dimensions = dimensions,
			layoutUnit = layoutUnit,
			headHeight = headHeight,
			footHeight = footHeight,
			trailingWidth = trailingWidth,
			indicatorOf = indicatorOf,
		}
		local metrics = tabMetrics(ctx, spec, frame)
		local band, railWidth, bottomInset = metrics.band, metrics.railWidth, metrics.bottomInset
		local function stowOffset(use: ComposeTypes.Use): UDim2
			local amount = use(stow)
			if amount <= 0 then
				return D2.fromOffset(0, 0)
			end
			local place = use(placement)
			if place == "sidebar" then
				return D2.fromOffset(-amount * railWidth(use), 0)
			elseif string.find(place, "bottom") then
				return D2.fromOffset(0, amount * (band(use) + bottomInset(use) + 2 * segmentMetrics.inset))
			elseif place == "topBar" then
				return D2.fromOffset(0, -amount * (band(use) + 2 * segmentMetrics.inset))
			end
			return D2.fromOffset(0, 0)
		end
		local bar, bandBox = tabStrip.strip(ctx, UI, surfaces, spec, root, {
			isCurrent = isCurrent,
			frame = frame,
			select = select,
			sectionLabels = sectionLabels,
			tabButtons = tabButtons,
			tabMeasures = tabMeasures,
			tabLinks = tabLinks,
			metrics = metrics,
		}, railTop, aboveHeight, stowOffset)
		local pages = buildPages(isCurrent, metrics, placement, stowed, stow, aboveHeight)
		local track = tabStrip.track(ctx, surfaces, metrics, placement, collapsed, railTop, footHeight, stowOffset)
		surfaces.attach(root, { track, bandBox, pages })
		local canvas, window = ctx.observe.AbsoluteCanvasSize(bar), ctx.observe.AbsoluteWindowSize(bar)
		runtime.decorate(bar, {
			Visible = function(use: ComposeTypes.Use)
				return not use(collapsed) and use(placement) ~= "none"
			end,
			ClipsDescendants = function(use: ComposeTypes.Use): boolean
				local content, room = use(canvas), use(window)
				return content.X > room.X + 0.5 or content.Y > room.Y + 0.5
			end,
		})
		surfaces.attach(root, {
			Compose.show(collapsed, function()
				return UI.Menu "TabsMenu" {
					Size = function(use: ComposeTypes.Use)
						return D2.fromOffset(0, band(use))
					end,
					AutomaticSize = E.AutomaticSize.X,
					disclosure = true,
					label = function(use: ComposeTypes.Use)
						local tab = use(tabMap)[use(spec.selection)]
						return read<<string?>>(tab.label, use) or tab.id
					end,
					items = function(use: ComposeTypes.Use)
						local items: { Nav.MenuItem<string> } = {}
						for _, tab in use(visibleTabs) do
							local item: Nav.MenuCommand = {
								id = tab.id,
								label = tab.label or tab.id,
								icon = tab.icon,
								enabled = tab.enabled,
								marked = function(use: ComposeTypes.Use)
									return use(isCurrent(tab.id))
								end,
								onSelect = function()
									select(tab.id)
								end,
							}
							items[#items + 1] = item
						end
						return items
					end,
				}
			end),
		})
		local targets = tabAccessories(ctx, surfaces, spec, root, {
			frame = frame,
			aboveHeight = aboveHeight,
			metrics = metrics,
		})
		tabLinksOf(
			ctx,
			surfaces,
			spec,
			root,
			bar,
			depth,
			placement,
			visibleTabs,
			tabButtons,
			tabLinks,
			targets,
			gui,
			selectedObject,
			tenFoot,
			tabEnabled,
			select
		)
		if preparing then
			preparation.begin(ctx, root)
			local ready = presentationReadiness(ctx, { root })
			Compose.watch(function(use: ComposeTypes.Use)
				if use(ready) then
					ctx.fadeTo(root, 0)
					preparation.finish(ctx, root)
				end
			end)
		end
		return root
	end)
end
