--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local Overlay = require("./overlay_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local placement = require("./overlay_placement")
local OverlayProps = require("./overlay_props")

local MARGIN = 8
local PADDING = 8
local SCROLL_BAR = 4

return function(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: ControlTypes.SheetSurfaces)
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	return function(
		spec: OverlayProps.PopoverSpec,
		root: GuiObject,
		name: string,
		phase: Nav.PresencePhase?,
		popoverTiming: Nav.MotionTiming,
		preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput>?,
		liveNode: GuiObject?,
		liveRect: Overlay.Rect?,
		propose: (boolean, Overlay.PopoverDismissReason) -> boolean
	): Frame
		local chrome = spec.modal == false
		local settled = Compose.cell(false)
		local presence = surfaces.appearance(phase, popoverTiming, settled)
		local layer = assert(surfaces.parent(root))
		local extent = ctx.observe.AbsoluteSize(layer)
		local origin = ctx.observe.AbsolutePosition(layer)
		local sourceAt: ComposeTypes.ReadOnlyValue<Vector2>, sourceSize: ComposeTypes.ReadOnlyValue<Vector2>
		local anchorNode = liveNode or spec.trigger
		if anchorNode then
			sourceAt, sourceSize = ctx.observe.AbsolutePosition(anchorNode), ctx.observe.AbsoluteSize(anchorNode)
		else
			sourceAt, sourceSize = Compose.cell(V2.zero), Compose.cell(V2.zero)
		end
		local function safe(use: ComposeTypes.Use): Overlay.Rect
			local size = use(extent)
			return {
				x = MARGIN,
				y = MARGIN,
				w = math.max(0, size.X - 2 * MARGIN),
				h = math.max(0, size.Y - 2 * MARGIN),
			}
		end
		local content: Instance
		local contentScope = Compose.createRootOwner(function()
			content = parts.hosted(ctx, "PopoverContentHost", spec.content())
		end, runtime.reactor)
		Compose.cleanup(contentScope.dispose)
		local function cap(use: ComposeTypes.Use): Vector2
			local box = safe(use)
			local width = math.min(spec.maxWidth or math.huge, box.w)
			local height = math.min(spec.maxHeight or math.huge, box.h)
			return V2.new(math.max(0, width - 2 * PADDING), math.max(0, height - 2 * PADDING))
		end
		local limit = Host.UISizeConstraint {
			MaxSize = function(use: ComposeTypes.Use): Vector2
				return cap(use) + V2.new(SCROLL_BAR, 0)
			end,
		}
		local fills = parts.instance(content)
			and content:IsA("GuiObject")
			and content.Size.X.Scale > 0
			and content.AutomaticSize ~= E.AutomaticSize.X
			and content.AutomaticSize ~= E.AutomaticSize.XY
		local proposed = Host.UISizeConstraint {
			MaxSize = function(use: ComposeTypes.Use): Vector2
				return V2.new(cap(use).X, math.huge)
			end,
			MinSize = function(use: ComposeTypes.Use)
				if not fills then
					return V2.zero
				end
				return V2.new(math.min(ctx.metric("controls.popup.panelWidth", use) - 2 * PADDING, cap(use).X), 0)
			end,
		}
		local list = Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder }
		local laidOut = Compose.cell(0)
		local closeUnit = ctx.layoutUnit(layer)
		local closeContentSize: ComposeTypes.ReadOnlyValue<Vector2> = if content:IsA("GuiObject")
			then ctx.observe.AbsoluteSize(content)
			else Compose.cell(V2.zero)
		local wide = Compose.formula(function(use: ComposeTypes.Use): number
			if fills then
				return 0
			end
			local natural = use(closeContentSize).X / use(closeUnit)
			return if natural > cap(use).X + 0.5 then math.ceil(natural) else 0
		end)
		local bodyProps: Types.ScrollingFrameProps = {
			Name = "Body",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = function(use: ComposeTypes.Use)
				local limit = cap(use)
				return D2.fromOffset(if use(wide) > 0 then limit.X + SCROLL_BAR else 0, math.min(use(laidOut), limit.Y))
			end,
			AutomaticSize = function(use: ComposeTypes.Use): Enum.AutomaticSize
				return if use(wide) > 0 then E.AutomaticSize.None else E.AutomaticSize.X
			end,
			ScrollingDirection = function(use: ComposeTypes.Use): Enum.ScrollingDirection
				return if use(wide) > 0 then E.ScrollingDirection.XY else E.ScrollingDirection.Y
			end,
			ScrollBarThickness = SCROLL_BAR,
			VerticalScrollBarInset = E.ScrollBarInset.ScrollBar,
			Selectable = false,
		}
		bodyProps[#bodyProps + 1] = limit
		local children: { Types.Child } = { list, proposed, content }
		local closes = spec.cancelPolicy ~= "none"
			and spec.closeButton ~= false
			and (not chrome or spec.closeButton == true)
		if closes or spec.title ~= nil then
			if content:IsA("GuiObject") then
				runtime.decorate(content, { LayoutOrder = 1 })
			end
			local header: { Types.Child } = {
				Host.UIListLayout {
					FillDirection = E.FillDirection.Horizontal,
					HorizontalAlignment = E.HorizontalAlignment.Right,
					VerticalAlignment = E.VerticalAlignment.Center,
					SortOrder = E.SortOrder.LayoutOrder,
					Padding = ctx.types.UDim.new(0, PADDING),
				},
			}
			if spec.title ~= nil then
				table.insert(
					header,
					ctx.text({
						Name = "Title",
						LayoutOrder = 1,
						Text = parts.words(ctx, spec.title),
						TextWrapped = true,
						Size = D2.new(1, 0, 0, 0),
						AutomaticSize = E.AutomaticSize.Y,
						Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
					}, nil, "heading")
				)
			end
			if closes then
				table.insert(
					header,
					UI.Button "CloseCommand" {
						LayoutOrder = 2,
						Visible = function(use: ComposeTypes.Use)
							if spec.closeButton ~= nil then
								return spec.closeButton
							end
							local box = safe(use)
							local size = use(closeContentSize)
							local unit = use(closeUnit)
							return box.w / unit < 600
								or box.w * box.h > 0
									and (size.X + 2 * PADDING * unit) * (size.Y + 2 * PADDING * unit) >= box.w * box.h * 0.75
						end,
						name = "Close",
						icon = "close",
						appearance = "utility",
						shape = "circle",
						onActivate = function()
							propose(false, "cancel")
						end,
					}
				)
			end
			local row: Types.FrameProps = {
				Name = "CloseHeader",
				BackgroundTransparency = 1,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
				LayoutOrder = 0,
			}
			for _, child in header do
				row[#row + 1] = child
			end
			table.insert(children, Host.Frame(row))
		end
		local body, _, _, extent, bodyRested = parts.scroller(ctx, bodyProps, children, {
			hug = true,
			rest = true,
			limit = function(use: ComposeTypes.Use): number
				return cap(use).Y
			end,
			bound = {
				wide = wide,
				limit = function(use: ComposeTypes.Use): number
					return cap(use).X
				end,
			},
		})
		Compose.watch(function(use: ComposeTypes.Use)
			local height = use(extent)
			if not use(bodyRested) or presence.travel(use) >= 1 then
				laidOut:set(height)
			end
		end)
		local margin = ctx.padding(PADDING, PADDING)
		margin.PaddingRight = ctx.types.UDim.new(0, PADDING - SCROLL_BAR)
		local panel = ctx.styled(
			ctx.fade({
				Name = "Panel",
				GroupTransparency = function(use: ComposeTypes.Use)
					return 1 - presence.opacity(use)
				end,
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				Size = D2.fromOffset(0, 0),
				AutomaticSize = E.AutomaticSize.XY,
				ZIndex = 2,
				body,
				margin,
			}),
			"popover"
		)
		ctx.styled(panel, "panel")
		ctx.styled(panel, "floating")
		surfaces.skin(panel, "panel")
		local sizes, rested = surfaces.atRest(presence.travel, settled, { panel })
		local measured = sizes[1]
		local tailed = liveRect == nil and spec.tail ~= false
		local solved = Compose.formula(function(use: ComposeTypes.Use): placement.Placement
			local offset = use(origin)
			local source: Overlay.Rect = if liveRect
				then liveRect
				else {
					x = use(assert(sourceAt)).X - offset.X,
					y = use(assert(sourceAt)).Y - offset.Y,
					w = use(assert(sourceSize)).X,
					h = use(assert(sourceSize)).Y,
				}
			local size = use(measured)
			return placement.solve({
				source = source,
				size = { w = size.X, h = size.Y },
				safe = safe(use),
				edge = spec.edge or (if preferred and use(preferred) == E.PreferredInput.Touch then "top" else nil),
				align = spec.align,
				gap = (spec.gap or 8) + (if tailed then parts.tailDepth(ctx, use) else 0),
				crossOffset = spec.crossOffset,
				tail = if tailed then parts.tailWidth(ctx, use) else 0,
				tailInset = 8,
			})
		end)
		local scale = surfaces.popover(panel, presence.travel, function(use: ComposeTypes.Use): (Vector2, Vector2)
			local at = use(solved)
			local size = use(measured)
			local origin = parts.facing(ctx, at.edge, (at.tailX or at.x) - at.x, (at.tailY or at.y) - at.y, size)
			return V2.new(at.x, at.y), origin
		end, {
			pinned = true,
			rested = rested,
			size = measured,
			geometry = { Size = D2.fromOffset(0, 0), AutomaticSize = E.AutomaticSize.XY },
		})
		local children: { Types.Child } = { panel }
		if tailed then
			local tail = parts.tail(
				ctx,
				"Tail",
				function(use: ComposeTypes.Use): (Vector2?, string)
					return parts.tailPoint(ctx, use(solved))
				end,
				presence.opacity,
				function(): number
					return 2
				end,
				{
					node = panel,
					scale = scale,
					corner = function(use: ComposeTypes.Use): Vector2
						local at = use(solved)
						return V2.new(at.x, at.y)
					end,
					size = measured,
					radius = function(use: ComposeTypes.Use): number
						return ctx.metric("radii.panel", use)
					end,
					role = "floating",
				}
			)
			for _, part in tail do
				table.insert(children, part)
			end
		end
		if chrome then
			return Host.Frame "Popup" {
				BackgroundTransparency = 1,
				Active = false,
				Size = D2.fromScale(1, 1),
				ZIndex = 95,
				table.unpack(children),
			}
		end
		local modal = surfaces.modal(function()
			return Host.Frame "Popup" {
				BackgroundTransparency = 1,
				Size = D2.fromScale(1, 1),
				table.unpack(children),
			}
		end, function()
			propose(false, "cancel")
		end, {
			Name = name .. "Modal",
			backgroundTransparency = 1,
			onOutside = function()
				propose(false, "outside")
			end,
			exiting = if phase then phase.exiting else nil,
			appearance = presence.opacity,
			canDismiss = spec.cancelPolicy ~= "none",
		})
		modal:SetAttribute("FacetRoute", "popover")
		Compose.cleanup(contentScope.dispose)
		return modal
	end
end
