--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local Overlay = require("./overlay_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local OverlayProps = require("./overlay_props")
local keyboardInset = require("./keyboard_inset")
local adaptive = require("./adaptive")

type Surface = {
	panel: GuiObject,
	shown: Nav.Presence,
	content: GuiObject,
}

return function(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: Nav.Surfaces)
	local readText = ctx.read<<string?>>
	local Compose, Host, runtime, read = ctx.Compose, ctx.Host, ctx.runtime, ctx.read
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2

	local function blank(value: unknown): boolean
		return type(value) ~= "string" or string.match(value, "%S") == nil
	end

	local input = surfaces.service("UserInputService")
	return function(
		spec: OverlayProps.DialogSpec,
		layer: GuiBase2d,
		closeButton: boolean,
		canDismissDialog: boolean,
		actionsInput: Types.Input<{ read [number]: Overlay.Action }?>?,
		requestedHeight: (ComposeTypes.Use?) -> Overlay.DialogBodyHeight?,
		requestedWidth: (ComposeTypes.Use?) -> Overlay.DialogWidth,
		requestedAlign: (ComposeTypes.Use?) -> Overlay.Align,
		press: (Overlay.Action) -> (),
		propose: (boolean, Overlay.DialogDismissReason) -> boolean
	): (Nav.PresencePhase?) -> Surface
		local unit = ctx.layoutUnit(layer)
		local extent = ctx.layoutSize(layer, unit)
		local metricScale = if spec.bodyHeight ~= nil or (spec.width ~= nil and type(spec.width) ~= "string")
			then UI.environment(layer).metricScale
			else Compose.cell(1)
		local function inset(use: ComposeTypes.Use): boolean
			local policy = ctx.read<<Overlay.DialogPresentation?>>(spec.presentation, use) or "automatic"
			assert(policy == "automatic" or policy == "inset", "Facet UI.Dialog: invalid presentation")
			return policy == "inset"
		end
		local keyboardPixels = keyboardInset.reader(ctx, input)
		local function keyboard(use: ComposeTypes.Use): number
			return keyboardPixels(use) / use(unit)
		end
		local function margin(use: ComposeTypes.Use?): number
			return ctx.metric("space.m", use)
		end
		local function widthPx(use: ComposeTypes.Use): number
			local limit = math.max(0, use(extent).X - 2 * margin(use))
			local width = requestedWidth(use)
			if type(width) == "number" then
				return math.min(width * use(metricScale), limit)
			end
			local preset: Overlay.WidthPreset = width
			if
				spec.bodyHeight ~= nil
				and preset == "automatic"
				and adaptive.sizeClass(use(extent).X / use(metricScale)) == "wide"
			then
				preset = "wide"
			end
			return math.min(parts.width(ctx, preset, use), limit)
		end
		local covering = Compose.cell(false)
		local function available(use: ComposeTypes.Use): number
			return math.max(0, use(extent).Y - keyboard(use))
		end
		local function panelInset(side: "top" | "bottom" | "left" | "right", use: ComposeTypes.Use): number
			return surfaces.inset(16, side, "panel", use)
		end
		local function padded(use: ComposeTypes.Use): number
			return panelInset("top", use) + panelInset("bottom", use)
		end
		local function roomPx(use: ComposeTypes.Use): number
			if inset(use) or (spec.bodyHeight ~= nil and not use(covering)) then
				return math.max(0, available(use) - padded(use) - 2 * margin(use))
			end
			local minimum = math.min(ctx.metric("targetSizes.minimum", use), math.max(0, available(use) - 32))
			local chrome = if use(covering) then padded(use) else 4 * margin(use)
			return math.max(minimum, available(use) - chrome)
		end
		local regions: { GuiObject } = {}
		if spec.hero then
			table.insert(regions, parts.media(ctx, spec.hero, "Hero"))
		end
		local header: { Types.Child } = {}
		local plaqued = Compose.cell(false)
		if spec.title ~= nil then
			local title = spec.title
			local heading = ctx.text({
				Name = "Title",
				Text = parts.words(ctx, title),
				TextWrapped = true,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
				Visible = function(use: ComposeTypes.Use)
					return not blank(readText(title, use)) and not use(plaqued)
				end,
				if closeButton then Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill } else nil,
			})
			ctx.textRole(heading, "heading")
			table.insert(header, heading)
		end
		if canDismissDialog and (closeButton or spec.title ~= nil) then
			table.insert(
				header,
				UI.ShortcutHint "DismissHint" {
					gamepad = E.KeyCode.ButtonB,
					controlSize = "compact",
					LayoutOrder = 2,
				}
			)
		end
		if closeButton then
			table.insert(
				header,
				UI.Button "Close" {
					name = "Close",
					icon = "close",
					LayoutOrder = 3,
					Size = parts.closeTarget(ctx),
					AutomaticSize = E.AutomaticSize.None,
					onActivate = function()
						propose(false, "close")
					end,
				}
			)
		end
		if #header > 0 then
			local row =
				ctx.row(header, { Name = "Header", Size = D2.new(1, 0, 0, 0), AutomaticSize = E.AutomaticSize.Y })
			local layout = row:FindFirstChildWhichIsA("UIListLayout")
			if layout then
				layout.VerticalAlignment = E.VerticalAlignment.Center
			end
			table.insert(regions, row)
		end
		local body: ScrollingFrame? = nil
		local bodyContent: Frame? = nil
		local bodyLimit = Compose.cell(math.huge)
		if spec.content then
			local scroller: ScrollingFrame
			local flow: Frame
			if spec.bodyHeight ~= nil then
				flow = Host.Frame "Content" {
					BackgroundTransparency = 1,
					Size = D2.fromScale(1, 1),
					parts.child(ctx, spec.content()),
				}
				scroller = Host.ScrollingFrame "Body" {
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					CanvasSize = D2.fromOffset(0, 0),
					ScrollBarThickness = 0,
					Selectable = false,
					flow,
				}
			else
				scroller, flow = parts.scroller(ctx, {
					Name = "Body",
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 4,
					ScrollingDirection = E.ScrollingDirection.Y,
					Selectable = false,
				}, {
					Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder },
					parts.child(ctx, spec.content()),
				}, {
					name = "Content",
					limit = function(use: ComposeTypes.Use): number
						return use(bodyLimit)
					end,
				})
			end
			bodyContent = flow
			body = scroller
			table.insert(regions, assert(body))
		end
		if spec.actionLabel ~= nil then
			local label = spec.actionLabel
			table.insert(
				regions,
				ctx.styled(
					ctx.text({
						Name = "ActionLabel",
						Text = parts.words(ctx, label),
						TextWrapped = true,
						Size = D2.new(1, 0, 0, 0),
						AutomaticSize = E.AutomaticSize.Y,
						Visible = function(use: ComposeTypes.Use)
							return not blank(readText(label, use))
						end,
					}),
					"secondary"
				)
			)
		end
		local group: parts.ActionGroup? = nil
		if actionsInput ~= nil then
			group = parts.actions(ctx, UI, actionsInput, spec.actionLayout, function(use: ComposeTypes.Use)
				return math.max(0, widthPx(use) - panelInset("left", use) - panelInset("right", use))
			end, press, nil, "UI.Dialog", math.huge, true)
			table.insert(regions, assert(group).frame)
		end
		local naturalSize: ComposeTypes.ReadOnlyValue<Vector2> = if bodyContent and spec.bodyHeight == nil
			then ctx.layoutSize(bodyContent, unit)
			else Compose.cell(V2.zero)
		local function horizontalInset(use: ComposeTypes.Use, side: "left" | "right"): UDim
			local base = panelInset(side, use)
			local spare = if use(covering) then math.max(0, use(extent).X - widthPx(use)) else 0
			local half = math.floor(spare / 2)
			return ctx.types.UDim.new(0, base + (if side == "left" then half else spare - half))
		end
		local room = parts.room(
			ctx,
			regions,
			body,
			function(use: ComposeTypes.Use): number
				local height = requestedHeight(use)
				if height ~= nil then
					return if height == "fill" then roomPx(use) else height * use(metricScale)
				end
				return use(naturalSize).Y
			end,
			roomPx,
			Compose.formula(function(use: ComposeTypes.Use): boolean
				return use(covering) or requestedHeight(use) == "fill"
			end),
			unit,
			{
				padding = Host.UIPadding {
					PaddingTop = function(use: ComposeTypes.Use)
						return ctx.types.UDim.new(0, panelInset("top", use))
					end,
					PaddingBottom = function(use: ComposeTypes.Use)
						return ctx.types.UDim.new(0, panelInset("bottom", use))
					end,
					PaddingLeft = function(use: ComposeTypes.Use)
						return horizontalInset(use, "left")
					end,
					PaddingRight = function(use: ComposeTypes.Use)
						return horizontalInset(use, "right")
					end,
				},
				verticalInset = padded,
			}
		)
		Compose.watch(function(use: ComposeTypes.Use)
			bodyLimit:set(if use(room.overflowing) then 0 else math.huge)
		end)
		if body and spec.bodyHeight ~= nil then
			runtime.decorate(body, {
				CanvasSize = function(use: ComposeTypes.Use)
					return D2.fromOffset(0, use(room.bodyHeight))
				end,
			})
		end
		Compose.watch(function(use: ComposeTypes.Use)
			if inset(use) then
				covering:set(false)
				return
			end
			local height = requestedHeight(use)
			local natural = if height == "fill"
				then 0
				elseif height ~= nil then height * use(metricScale)
				else use(naturalSize).Y
			local need = use(room.pinned) + natural + padded(use)
			covering:set(need + 2 * ctx.metric("space.xl", use) > available(use))
		end)
		if body and spec.bodyHeight == nil and spec.contentSelectable ~= false then
			local scroller = body
			runtime.decorate(scroller, { Selectable = room.overflowing })
			scroller:SetAttribute("FacetSelectionOwner", true)
			local gui = surfaces.service("GuiService")
			local selected: ComposeTypes.ReadOnlyValue<GuiObject?> = if gui
				then ctx.selection.observe()
				else Compose.cell<<GuiObject?>>(nil)
			local function step(direction: number)
				local box = scroller.AbsoluteWindowSize.Y
				local limit = math.max(0, scroller.AbsoluteCanvasSize.Y - box)
				local at = scroller.CanvasPosition
				local target = math.clamp(at.Y + direction * math.max(1, box * 0.8), 0, limit)
				scroller.CanvasPosition = V2.new(at.X, target)
			end
			surfaces.attach(scroller, {
				Compose.show(room.overflowing, function()
					local canvas = ctx.observe.CanvasPosition(scroller)
					local window = ctx.observe.AbsoluteWindowSize(scroller)
					local content = ctx.observe.AbsoluteSize(assert(bodyContent))
					local function bind(name: string, direction: number, keys: { Enum.KeyCode })
						ctx.action(scroller, name, keys, function(use: ComposeTypes.Use)
							if use(selected) ~= scroller or not use(room.overflowing) then
								return false
							end
							local y = use(canvas).Y
							local limit = math.max(0, use(content).Y - use(window).Y)
							return if direction > 0 then y < limit - 0.5 else y > 0.5
						end, function()
							step(direction)
						end, { priority = 3000, capture = true })
					end
					bind("DialogBodyDown", 1, { E.KeyCode.Down, E.KeyCode.DPadDown })
					bind("DialogBodyUp", -1, { E.KeyCode.Up, E.KeyCode.DPadUp })
					return Compose.fragment(function(): { Instance }
						return {}
					end)
				end),
			})
		end
		local function side(use: ComposeTypes.Use): Overlay.Align
			local align = requestedAlign(use)
			return if use(covering) then "center" else align
		end
		local function offset(use: ComposeTypes.Use): number
			local spare = (use(extent).X - widthPx(use)) / 2
			local shift = math.max(0, spare - ctx.metric("space.xl", use))
			return if side(use) == "start" then -shift else shift
		end
		return function(phase: Nav.PresencePhase?): Surface
			local settled = Compose.cell(false)
			local shown = surfaces.appearance(phase, ctx.motionTiming("dialog"), settled)
			local sizes: { ComposeTypes.ReadOnlyValue<Vector2> } = {}
			local held = Compose.formula(function(use: ComposeTypes.Use): Vector2?
				return if use(settled) and shown.travel(use) < 1 then use(sizes[1]) / use(unit) else nil
			end)
			local panelProps: Types.CanvasGroupProps = {
				Name = "Panel",
				AnchorPoint = function(use: ComposeTypes.Use)
					return V2.new(0.5, if side(use) == "center" then 0.5 else 0)
				end,
				Position = function(use: ComposeTypes.Use)
					if side(use) == "center" then
						return D2.new(0.5, 0, 0.5, -keyboard(use) / 2)
					end
					return D2.new(0.5, offset(use), 0, margin(use))
				end,
				Size = function(use: ComposeTypes.Use)
					if use(covering) then
						return D2.fromOffset(use(extent).X, available(use))
					end
					local box = use(held)
					return D2.fromOffset(widthPx(use), if box then math.ceil(box.Y) else 0)
				end,
				AutomaticSize = function(use: ComposeTypes.Use)
					return if use(held) or use(covering) then E.AutomaticSize.None else E.AutomaticSize.Y
				end,
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				GroupTransparency = function(use: ComposeTypes.Use)
					return 1 - shown.opacity(use)
				end,
				room.frame,
				ctx.corner(),
			}
			local panel = ctx.styled(ctx.fade(panelProps, true), "dialog")
			ctx.styled(panel, "panel")
			sizes = surfaces.atRest(shown.travel, settled, { panel })
			surfaces.skin(panel, "panel", {
				fullPanelArtFade = true,
				padding = false,
				title = spec.title,
				onCaption = function(on: boolean)
					plaqued:set(on)
				end,
			})
			return { panel = panel, shown = shown, content = room.frame }
		end
	end
end
