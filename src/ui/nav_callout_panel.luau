--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local anchoredPlacement = require("./overlay_placement")
local neighbors = require("./composition_neighbors")
local Overlay = require("./overlay_types")
local NavigationProps = require("./navigation_props")
local surfaceParts = require("./nav_surface_parts")
local outsidePress = require("./outside_press")

return function(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: Nav.Surfaces, kit: surfaceParts.SurfaceParts)
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local body = kit.body
	return function(
		spec: NavigationProps.CalloutSpec,
		dynamicActions: boolean,
		presence: Nav.Presence,
		settled: ComposeTypes.Value<boolean>,
		position: ComposeTypes.ReadOnlyValue<Vector2>,
		size: ComposeTypes.ReadOnlyValue<Vector2>,
		activeAnchor: ComposeTypes.ReadOnlyValue<GuiObject>,
		preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput>?,
		retire: (Nav.CalloutRetirement) -> (),
		dismissed: (InputObject?, number?) -> ()
	): (GuiObject, { Frame }?, { [string]: GuiObject })
		local where, steps = "UI.Callout", spec.steps
		local beside = neighbors.of(ctx, activeAnchor:peek())
		local rows: { Types.Child } = {}
		if spec.title ~= nil or spec.closeButton == true then
			local header: { Types.Child } = {}
			if spec.title ~= nil then
				local title = spec.title
				local heading = ctx.text({
					Name = "Title",
					Text = parts.words(ctx, title),
					TextWrapped = true,
					Size = D2.new(1, 0, 0, 0),
					AutomaticSize = E.AutomaticSize.Y,
					Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
				})
				ctx.textRole(heading, "heading")
				table.insert(header, heading)
			end
			if spec.closeButton == true then
				table.insert(
					header,
					UI.Button "Close" {
						name = "Close",
						icon = "close",
						Size = parts.closeTarget(ctx),
						AutomaticSize = E.AutomaticSize.None,
						onActivate = dismissed,
					}
				)
			end
			local row =
				ctx.row(header, { Name = "Header", Size = D2.new(1, 0, 0, 0), AutomaticSize = E.AutomaticSize.Y })
			table.insert(rows, row)
		end
		if spec.media then
			table.insert(rows, parts.media(ctx, spec.media))
		end
		if spec.content ~= nil then
			table.insert(rows, body(spec.content))
		end
		if steps then
			local progress = steps
			table.insert(
				rows,
				ctx.styled(
					ctx.text({
						Name = "Steps",
						Text = function(use: ComposeTypes.Use): string
							return ctx.phrase(
								"Facet.IndexOf",
								"{current} of {count}",
								{ current = progress.index, count = progress.count },
								use
							)
						end,
						AutomaticSize = E.AutomaticSize.XY,
					}),
					"secondary"
				)
			)
		end
		local actionButtons: { [string]: GuiObject } = {}
		local function activate(action: Overlay.Action)
			parts.call(action.onActivate, function()
				retire("action")
			end)
		end
		local liveActions = if dynamicActions
			then Compose.formula(function(use: ComposeTypes.Use): { Overlay.Action }
				return parts.readActions(ctx, where, spec.actions, 2, use)
			end)
			else nil
		local actions = if liveActions then {} else parts.readActions(ctx, where, spec.actions, 2)
		if liveActions or #actions > 0 then
			local buttons: Types.FrameProps = {
				Name = "Actions",
				BackgroundTransparency = 1,
				Visible = if liveActions
					then function(use: ComposeTypes.Use): boolean
						return #use(liveActions) > 0
					end
					else nil,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
				Host.UIListLayout {
					FillDirection = E.FillDirection.Horizontal,
					HorizontalFlex = E.UIFlexAlignment.Fill,
					SortOrder = E.SortOrder.LayoutOrder,
					Padding = ctx.types.UDim.new(0, 8),
				},
			}
			if liveActions then
				buttons[#buttons + 1] = Compose.keyed({
					from = liveActions,
					key = function(action: Overlay.Action): string
						return action.id
					end,
					render = function(
						item: ComposeTypes.ReadOnlyValue<Overlay.Action>,
						indexCell: ComposeTypes.ReadOnlyValue<number>,
						id: string
					): TextButton
						local fields = parts.liveAction(ctx, id, item)
						fields.LayoutOrder = indexCell
						fields.onActivate = function()
							activate(item:peek())
						end
						local button = UI.Button(fields)
						actionButtons[id] = button
						Compose.cleanup(function()
							actionButtons[id] = nil
						end)
						return button
					end,
				})
			end
			for index, action in actions do
				local button = UI.Button {
					Name = action.id,
					label = action.label,
					role = action.role,
					appearance = if action.role == "default" then "emphasis" else nil,
					enabled = action.enabled,
					busy = action.busy,
					LayoutOrder = index,
					onActivate = function()
						activate(action)
					end,
				}
				buttons[#buttons + 1] = button
				actionButtons[action.id] = button
			end
			table.insert(rows, Host.Frame(buttons))
		end
		if #actions == 0 then
			table.insert(
				rows,
				UI.Button "Dismiss" {
					Visible = if liveActions
						then function(use: ComposeTypes.Use): boolean
							return #use(liveActions) == 0
						end
						else nil,
					label = spec.dismissLabel or "Got it",
					onActivate = dismissed,
				}
			)
		end
		table.insert(rows, ctx.padding(12, 12))
		local content = ctx.column(rows, {
			Name = "CalloutContent",
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
		})
		assert(content:FindFirstChildWhichIsA("UIListLayout")).HorizontalFlex = E.UIFlexAlignment.Fill
		local body = Host.ScrollingFrame {
			Name = "CalloutBody",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = D2.new(1, 0, 0, 0),
			CanvasSize = D2.new(),
			AutomaticCanvasSize = E.AutomaticSize.Y,
			ScrollingDirection = E.ScrollingDirection.Y,
			ScrollBarThickness = 4,
			VerticalScrollBarInset = E.ScrollBarInset.None,
			Selectable = false,
			content,
		}
		local panel = ctx.styled(
			ctx.fade {
				Name = "CalloutPanel",
				GroupTransparency = function(use: ComposeTypes.Use)
					return 1 - presence.opacity(use)
				end,
				Size = D2.fromOffset(280, 0),
				AutomaticSize = E.AutomaticSize.Y,
				ctx.corner(),
				body,
			},
			"callout"
		)
		ctx.modalPortal(panel, spec.anchor)
		ctx.styled(panel, "panel")
		ctx.styled(panel, "floating")
		surfaces.skin(panel)
		local layer = assert(surfaces.parent(spec.anchor))
		local metricScale = UI.environment(layer).metricScale
		local extent = ctx.observe.AbsoluteSize(layer)
		local origin = ctx.observe.AbsolutePosition(layer)
		local sizes, rested = surfaces.atRest(presence.travel, settled, { panel, content })
		local measured, natural = sizes[1], sizes[2]
		local function held(use: ComposeTypes.Use): Vector2?
			return if use(rested) and presence.travel(use) < 1 then use(measured) else nil
		end
		local tailed = spec.tail ~= false and spec.tail ~= "none"
		local function lift(use: ComposeTypes.Use): number
			return 8 + (if tailed then parts.tailDepth(ctx, use) else 0)
		end
		runtime.decorate(body, {
			Size = function(use: ComposeTypes.Use)
				local gutter = ctx.metric("space.s", use)
				local top = use(position).Y - use(origin).Y
				local bottom = top + use(size).Y
				local gap = lift(use)
				local edge = read(spec.edge, use)
				local room = if edge == "leading" or edge == "trailing"
					then use(extent).Y - gutter * 2
					else math.max(top - gap - gutter, use(extent).Y - bottom - gap - gutter)
				local pad = ctx.metric("space.m", use)
				local chrome = surfaces.inset(pad, "top", nil, use) + surfaces.inset(pad, "bottom", nil, use)
				return D2.new(1, 0, 0, math.max(0, math.min(use(natural).Y, room - chrome)))
			end,
		})
		local function safeArea(use: ComposeTypes.Use): anchoredPlacement.Rect
			local gutter, offer = ctx.metric("space.s", use), use(extent)
			return {
				x = gutter,
				y = gutter,
				w = math.max(0, offer.X - gutter * 2),
				h = math.max(0, offer.Y - gutter * 2),
			}
		end
		local function above(use: ComposeTypes.Use, floor: number): number
			use(position)
			local outermost = 0
			local at: Instance? = spec.anchor
			while at and at ~= layer do
				if at:IsA("GuiObject") then
					outermost = at.ZIndex
				end
				at = at.Parent
			end
			return math.max(floor, outermost + floor - 93)
		end
		local placement = Compose.formula(function(use: ComposeTypes.Use)
			local at, bounds, offset, box = use(position), use(size), use(origin), use(measured)
			local x = at.X - offset.X
			local y = at.Y - offset.Y
			local align = read<<("leading" | "center" | "trailing")?>>(spec.align, use) or "center"
			local edge = read<<("top" | "bottom" | "leading" | "trailing")?>>(spec.edge, use)
				or (if preferred and use(preferred) == E.PreferredInput.Touch then "top" else "bottom")
			local gutter = ctx.metric("space.s", use)
			return anchoredPlacement.solve({
				source = { x = x, y = y, w = bounds.X, h = bounds.Y },
				size = { w = box.X, h = box.Y },
				safe = safeArea(use),
				edge = edge,
				align = if align == "leading" then "start" elseif align == "trailing" then "end" else "center",
				gap = lift(use),
				tail = if tailed then parts.tailWidth(ctx, use) else 0,
				tailInset = ctx.metric("radii.panel", use),
				avoid = neighbors.rects(beside, offset, use),
				avoidGap = gutter,
			})
		end)
		local panelGeometry: Types.FrameNativeProps = {
			AutomaticSize = function(use: ComposeTypes.Use)
				return if held(use) then E.AutomaticSize.None else E.AutomaticSize.Y
			end,
			Size = function(use: ComposeTypes.Use)
				local box = held(use)
				local at, bounds, offset = use(position), use(size), use(origin)
				local scale = use(metricScale)
				local targetWidth = math.round((if scale > 1 then 340 else 280) * scale)
				local width = anchoredPlacement.width(
					{ x = at.X - offset.X, y = at.Y - offset.Y, w = bounds.X, h = bounds.Y },
					{ w = targetWidth, h = use(measured).Y },
					safeArea(use),
					lift(use)
				)
				return D2.fromOffset(width, if box then math.ceil(box.Y) else 0)
			end,
			ZIndex = function(use: ComposeTypes.Use): number
				return above(use, 95)
			end,
		}
		runtime.decorate(panel, panelGeometry)
		local scale = surfaces.popover(panel, presence.travel, function(use: ComposeTypes.Use): (Vector2, Vector2)
			local at, anchorAt, anchorSize, offset, box =
				use(placement), use(position), use(size), use(origin), use(measured)
			local centerX = anchorAt.X - offset.X + anchorSize.X / 2 - at.x
			local centerY = anchorAt.Y - offset.Y + anchorSize.Y / 2 - at.y
			return V2.new(at.x, at.y), parts.facing(ctx, at.edge, centerX, centerY, box)
		end, {
			pinned = true,
			rested = rested,
			size = measured,
			geometry = { Size = panelGeometry.Size, AutomaticSize = panelGeometry.AutomaticSize },
		})
		local arrow: { Frame }? = if tailed
			then parts.tail(
				ctx,
				"Arrow",
				function(use: ComposeTypes.Use): (Vector2?, string)
					return parts.tailPoint(ctx, use(placement))
				end,
				presence.opacity,
				function(use: ComposeTypes.Use): number
					return above(use, 95)
				end,
				{
					node = panel,
					scale = scale,
					corner = function(use: ComposeTypes.Use): Vector2
						local place = use(placement)
						return V2.new(place.x, place.y)
					end,
					size = measured,
					radius = function(use: ComposeTypes.Use): number
						return ctx.metric("radii.panel", use)
					end,
					role = "floating",
				}
			)
			else nil
		if surfaces.service("UserInputService") then
			Compose.cleanup(
				outsidePress.observe(ctx, function(event: InputObject, processed: boolean, phase: "Begin" | "End")
					if
						phase ~= "Begin"
						or processed
						or (
							event.UserInputType ~= E.UserInputType.MouseButton1
							and event.UserInputType ~= E.UserInputType.Touch
						)
					then
						return
					end
					local function hit(node: GuiObject): boolean
						local point, at, bounds = event.Position, node.AbsolutePosition, node.AbsoluteSize
						return point.X >= at.X
							and point.X <= at.X + bounds.X
							and point.Y >= at.Y
							and point.Y <= at.Y + bounds.Y
					end
					if not hit(panel) and not hit(activeAnchor:peek()) then
						retire("tapAway")
					end
				end)
			)
		end
		return panel, arrow, actionButtons
	end
end
