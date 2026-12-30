--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local segmentMetrics = require("./segment_metrics")
local reservations = require("./reservations")
local ControlTypes = require("./control_types")
local NavigationProps = require("./navigation_props")
local tabMetrics = require("./nav_tab_metrics")
local tabItem = require("./nav_tab_item")
local scrollLock = require("./scroll_lock")

local INSET = segmentMetrics.inset

local function strip(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces,
	spec: NavigationProps.TabViewSpec,
	root: Frame,
	view: tabItem.TabItemView,
	railTop: ComposeTypes.ReadOnlyValue<number>,
	aboveHeight: ComposeTypes.ReadOnlyValue<number>,
	stowOffset: (ComposeTypes.Use) -> UDim2
): (ScrollingFrame, Frame)
	local Host, Compose, runtime = ctx.Host, ctx.Compose, ctx.runtime
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local frame, metrics, tabMeasures, tabLinks = view.frame, view.metrics, view.tabMeasures, view.tabLinks
	local placement, footHeight, trailingWidth = frame.placement, frame.footHeight, frame.trailingWidth
	local floating, floatingSize, floatingPosition = metrics.floating, metrics.floatingSize, metrics.floatingPosition
	local segmentedTop, inset = metrics.segmentedTop, metrics.inset
	local band, railWidth, bottomInset = metrics.band, metrics.railWidth, metrics.bottomInset
	local barExtent, stripLayout, stripOverflows, stripContent =
		metrics.barExtent, metrics.stripLayout, metrics.stripOverflows, metrics.stripContent
	local bar = Host.ScrollingFrame "Tabs" {
		ZIndex = 2,
		Selectable = false,
		BackgroundTransparency = function(use: ComposeTypes.Use): number
			return if segmentedTop(use) then 0 else 1
		end,
		BorderSizePixel = 0,
		ScrollBarThickness = function(use: ComposeTypes.Use)
			return if use(placement) == "sidebar" then 2 else 0
		end,
		VerticalScrollBarInset = E.ScrollBarInset.ScrollBar,
		HorizontalScrollBarInset = E.ScrollBarInset.None,
		CanvasSize = D2.fromOffset(0, 0),
		AutomaticCanvasSize = function(use: ComposeTypes.Use)
			return if use(placement) == "sidebar" then E.AutomaticSize.Y else E.AutomaticSize.X
		end,
		ScrollingDirection = function(use: ComposeTypes.Use)
			return if use(placement) == "sidebar" then E.ScrollingDirection.Y else E.ScrollingDirection.X
		end,
		Size = function(use: ComposeTypes.Use)
			if segmentedTop(use) then
				return D2.fromOffset(0, band(use) + 2 * INSET)
			end
			return D2.fromScale(1, 1)
		end,
		AutomaticSize = function(use: ComposeTypes.Use): Enum.AutomaticSize
			return if segmentedTop(use) then E.AutomaticSize.X else E.AutomaticSize.None
		end,
		Host.UIFlexItem {
			FlexMode = function(use: ComposeTypes.Use): Enum.UIFlexMode
				return if segmentedTop(use) then E.UIFlexMode.Shrink else E.UIFlexMode.None
			end,
		},
		Host.Frame "Strip" {
			BackgroundTransparency = 1,
			Size = function(use: ComposeTypes.Use): UDim2
				return D2.fromScale(1, if use(placement) == "sidebar" then 0 else 1)
			end,
			AutomaticSize = function(use: ComposeTypes.Use): Enum.AutomaticSize
				return if use(placement) == "sidebar" then E.AutomaticSize.Y else E.AutomaticSize.X
			end,
			Host.UIPadding {
				PaddingLeft = inset,
				PaddingRight = inset,
				PaddingTop = inset,
				PaddingBottom = inset,
			},
			stripLayout,
			tabItem(ctx, UI, surfaces, spec, view),
		},
	}
	scrollLock.own(bar, ctx)
	local bandBox = Host.Frame "TabBand" {
		ZIndex = 2,
		BackgroundTransparency = 1,
		Size = function(use: ComposeTypes.Use): UDim2
			if floating(use) then
				return floatingSize(use)
			end
			if segmentedTop(use) then
				return D2.new(1, -use(trailingWidth), 0, band(use) + 2 * INSET)
			end
			return if use(placement) == "sidebar"
				then D2.new(0, railWidth(use) - 16, 1, -use(railTop) - use(footHeight))
				else D2.new(1, -use(trailingWidth), 0, band(use))
		end,
		Position = function(use: ComposeTypes.Use): UDim2
			if floating(use) then
				return floatingPosition(use) + stowOffset(use)
			end
			return (
				if use(placement) == "sidebar"
					then D2.fromOffset(8, use(railTop))
					elseif string.find(use(placement), "bottom") then D2.new(0, 0, 1, -band(use))
					else D2.fromOffset(0, 0)
			) + stowOffset(use)
		end,
		Host.UIListLayout {
			FillDirection = E.FillDirection.Horizontal,
			HorizontalAlignment = E.HorizontalAlignment.Center,
			VerticalAlignment = E.VerticalAlignment.Center,
		},
		bar,
	}
	Compose.watch(function(use: ComposeTypes.Use)
		if segmentedTop(use) then
			root:AddTag("facet-top-tabs")
			bandBox:AddTag("facet-top-tabs")
			bar:AddTag("facet-tab-plate")
			bar:AddTag("facet-segmented")
		else
			root:RemoveTag("facet-top-tabs")
			bandBox:RemoveTag("facet-top-tabs")
			bar:RemoveTag("facet-tab-plate")
			bar:RemoveTag("facet-segmented")
		end
	end)
	local ancestry, barAt, barSize = Compose.cell(0), ctx.observe.AbsolutePosition(bar), ctx.observe.AbsoluteSize(bar)
	local reserved: Instance? = nil
	runtime.connect(bar, "AncestryChanged", function()
		ancestry:set(ancestry:peek() + 1)
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		use(ancestry)
		local layer = bar:FindFirstAncestorWhichIsA("LayerCollector")
		if reserved and reserved ~= layer then
			reservations.clear(reserved, bar)
		end
		reserved = layer
		if layer and layer:IsA("GuiBase2d") then
			local band = string.find(use(placement), "bottom") ~= nil and use(barSize).Y > 0
			local top = use(barAt).Y - layer.AbsolutePosition.Y - use(aboveHeight)
			reservations.set(
				layer,
				bar,
				"bottom",
				if band then top else nil,
				if band then use(barSize).Y + use(aboveHeight) + bottomInset(use) else nil
			)
		end
	end)
	Compose.cleanup(function()
		if reserved then
			reservations.clear(reserved, bar)
		end
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		barExtent:set(use(barSize))
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		local room = use(barSize).X
		stripOverflows:set(
			use(placement) ~= "sidebar" and room > 0 and use(stripContent).X > room - 2 * inset(use).Offset + 0.5
		)
	end)
	local revealed: string? = nil
	Compose.watch(function(use: ComposeTypes.Use)
		use(ancestry)
		use(tabLinks)
		local selected = use(spec.selection)
		bar:SetAttribute("FacetEntry", selected)
		local measure = tabMeasures[selected]
		if not measure then
			return
		end
		local extent, origin, at, size = use(barSize), use(barAt), use(measure.position), use(measure.size)
		local vertical = use(placement) == "sidebar"
		local start = if vertical then at.Y - origin.Y else at.X - origin.X
		local length = if vertical then size.Y else size.X
		local visible = if vertical then extent.Y else extent.X
		local key = `{selected}:{visible}:{length}:{use(stripContent).X}:{use(stripOverflows)}`
		if visible <= 0 or length <= 0 or revealed == key then
			return
		end
		revealed = key
		local delta = if start < 0 then start elseif start + length > visible then start + length - visible else 0
		if delta ~= 0 then
			bar.CanvasPosition = if vertical
				then V2.new(bar.CanvasPosition.X, math.max(0, bar.CanvasPosition.Y + delta))
				else V2.new(math.max(0, bar.CanvasPosition.X + delta), bar.CanvasPosition.Y)
		end
	end)
	return bar, bandBox
end

local function track(
	ctx: Types.Context,
	surfaces: Nav.Surfaces,
	metrics: tabMetrics.TabMetrics,
	placement: ComposeTypes.ReadOnlyValue<string>,
	collapsed: ComposeTypes.ReadOnlyValue<boolean>,
	railTop: ComposeTypes.ReadOnlyValue<number>,
	footHeight: ComposeTypes.ReadOnlyValue<number>,
	stowOffset: (ComposeTypes.Use) -> UDim2
): Frame
	local Host, Compose = ctx.Host, ctx.Compose
	local D2, D = ctx.types.UDim2, ctx.types.UDim
	local floating, floatingSize, floatingPosition = metrics.floating, metrics.floatingSize, metrics.floatingPosition
	local segmentedTop, railWidth = metrics.segmentedTop, metrics.railWidth
	local track = Host.Frame "Track" {
		ZIndex = 1,
		BorderSizePixel = 0,
		Visible = function(use: ComposeTypes.Use)
			return (metrics.plated(use) or floating(use)) and not use(collapsed) and not segmentedTop(use)
		end,
		Size = function(use: ComposeTypes.Use)
			if floating(use) then
				return floatingSize(use)
			end
			if use(placement) == "sidebar" then
				return D2.new(0, railWidth(use) - 16, 1, -use(railTop) - use(footHeight))
			end
			return D2.fromOffset(0, 0)
		end,
		Position = function(use: ComposeTypes.Use)
			if floating(use) then
				return floatingPosition(use) + stowOffset(use)
			end
			if use(placement) == "sidebar" then
				return D2.fromOffset(8, use(railTop)) + stowOffset(use)
			end
			return D2.fromOffset(0, 0)
		end,
	}
	if not floating() then
		track:AddTag("facet-segmented")
	end
	track:AddTag("facet-tab-plate")
	surfaces.attach(track, {
		Compose.show(floating, function(): Instance
			return Host.UICorner {
				CornerRadius = function(use: ComposeTypes.Use): UDim
					return D.new(
						0,
						ctx.metric(
							if use(placement) == "sidebar"
								then "controls.tabRailTrack.radius"
								else "controls.tabBottomTrack.radius",
							use
						)
					)
				end,
			}
		end),
	})
	Compose.watch(function(use: ComposeTypes.Use)
		if floating(use) then
			track:RemoveTag("facet-segmented")
		else
			track:AddTag("facet-segmented")
		end
	end)
	return track
end

return { strip = strip, track = track }
