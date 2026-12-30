--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local NavigationProps = require("./navigation_props")
local MenuRows = require("./nav_menu_rows")

return function(
	ctx: Types.Context,
	surfaces: Nav.Surfaces,
	resolveWidth: (Nav.MenuWidth, number, number, ComposeTypes.Use?) -> number
)
	local Compose, runtime, read = ctx.Compose, ctx.runtime, ctx.read
	local readWidth = read<<Nav.MenuWidth?>>
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	return function<V>(
		spec: NavigationProps.MenuSpec<V>,
		phase: Nav.PresencePhase?,
		pointer: ComposeTypes.ReadOnlyValue<Vector2?>?,
		anchor: GuiObject,
		modal: Frame,
		panel: Frame,
		rowState: MenuRows.RowState,
		sheeted: ComposeTypes.Value<boolean>,
		branchYs: ComposeTypes.ReadOnlyValue<{ number }>,
		levelDirection: ComposeTypes.ReadOnlyValue<number>,
		rowExtent: ComposeTypes.ReadOnlyValue<Vector2>,
		measured: ComposeTypes.ReadOnlyValue<Vector2>,
		rested: ComposeTypes.ReadOnlyValue<boolean>,
		shown: Nav.Presence?,
		timing: Nav.MotionTiming
	): (
		(ComposeTypes.Use) -> (Vector2, Vector2),
		(ComposeTypes.Use) -> (number, number, number, number),
		ComposeTypes.ReadOnlyValue<boolean>,
		ComposeTypes.ReadOnlyValue<Vector2>,
		ComposeTypes.ReadOnlyValue<Instance?>
	)
		local path, widths = rowState.path, rowState.widths
		local popoverTiming, sheetTiming = ctx.motionTiming("menu"), ctx.motionTiming("sheet")
		local materialize = ctx.metric("motion.materialize.menu")
		local room = Compose.cell(0)
		local function panelWidth(use: ComposeTypes.Use): number
			local widest = 0
			for _, width in use(widths) do
				widest = math.max(widest, width)
			end
			local natural = math.clamp(widest + 48, 220, 400)
			local authored = readWidth(spec.width, use)
			local space = use(room)
			if authored == nil then
				return if space > 0 then math.min(natural, space) else natural
			end
			local resolved = resolveWidth(authored, natural, space, use)
			return if space > 0 then math.min(resolved, space) else resolved
		end
		local position = ctx.observe.AbsolutePosition(anchor)
		local size = ctx.observe.AbsoluteSize(anchor)
		local function anchorBounds(use: ComposeTypes.Use): (Vector2, Vector2)
			local point = if pointer then use(pointer) else nil
			return if point then point else use(position), if point then V2.zero else use(size)
		end
		local extent = ctx.observe.AbsoluteSize(modal)
		local origin = ctx.observe.AbsolutePosition(modal)
		local input = surfaces.service("UserInputService")
		local preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput?> = if input
			then ctx.observe.PreferredInput(input)
			else Compose.cell(nil)
		local surface = ctx.observe.Parent(modal)
		local asSheet = Compose.formula(function(use: ComposeTypes.Use)
			local presentation = read(spec.presentation, use)
			if presentation and presentation ~= "automatic" then
				return presentation == "sheet"
			end
			local layer = use(surface)
			if layer and layer:IsA("SurfaceGui") then
				return false
			end
			return (use(extent).X > 0 and use(extent).X < math.max(600, #use(path) * 288 + panelWidth(use) + 16))
				or use(preferred) == E.PreferredInput.Touch
				or use(preferred) == E.PreferredInput.Gamepad
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			local sheet = use(asSheet)
			sheeted:set(sheet)
			timing.enter = if sheet then sheetTiming.enter else popoverTiming.enter
			timing.exit = if sheet then sheetTiming.exit else popoverTiming.exit
		end)
		local gui = surfaces.service("GuiService")
		local function originOf(use: ComposeTypes.Use): Vector2
			use(origin)
			use(surface)
			use(extent)
			use(position)
			return modal.AbsolutePosition
		end
		local function insets(use: ComposeTypes.Use): (number, number, number, number)
			local guiService = gui
			use(surface)
			use(extent)
			local layer = modal:FindFirstAncestorWhichIsA("ScreenGui")
			if guiService == nil or layer == nil or not layer:IsA("ScreenGui") then
				return 0, 0, 0, 0
			end
			local screen = layer
			local measured, container, safe = pcall(function(): (Rect, Rect)
				return guiService:GetInsetArea(screen.ScreenInsets),
					guiService:GetInsetArea(E.ScreenInsets.CoreUISafeInsets)
			end)
			if measured then
				local near, far = safe.Min - container.Min, container.Max - safe.Max
				return math.max(0, near.X), math.max(0, near.Y), math.max(0, far.X), math.max(0, far.Y)
			end
			if not (screen.IgnoreGuiInset == true or screen.ScreenInsets == E.ScreenInsets.None) then
				return 0, 0, 0, 0
			end
			local ok, topLeft, bottomRight = pcall(function(): (Vector2, Vector2)
				return guiService:GetGuiInset()
			end)
			if ok and typeof(topLeft) == "Vector2" and typeof(bottomRight) == "Vector2" then
				return topLeft.X, topLeft.Y, bottomRight.X, bottomRight.Y
			end
			return 0, 0, 0, 0
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local left, _, right = insets(use)
			room:set(math.max(0, use(extent).X - left - right - 16))
		end)
		local function designed(use: ComposeTypes.Use): (number, number)
			local function carve(side: string): number
				return surfaces.inset(0, side, nil, use)
			end
			local _, insetTop, _, insetBottom = insets(use)
			local height = math.min(
				use(rowExtent).Y + carve("top") + carve("bottom"),
				math.max(44, use(extent).Y - 24 - insetTop - insetBottom),
				if spec.maxHeight then math.max(60, spec.maxHeight) else math.huge
			)
			return panelWidth(use) + carve("left") + carve("right"), height
		end
		local presented = Compose.formula(function(use: ComposeTypes.Use): Vector2
			local box = use(measured)
			local width, height = designed(use)
			if box.X > 0 and box.Y <= 0 and width > 0 and not use(asSheet) then
				return V2.new(box.X, height * box.X / width)
			end
			return box
		end)
		local presentedPlace: Vector2? = nil
		local presentedPivot = V2.zero
		local function place(use: ComposeTypes.Use): (Vector2, Vector2)
			if phase and use(phase.exiting) and presentedPlace then
				return presentedPlace, presentedPivot
			end
			local at, bounds = anchorBounds(use)
			local offer, panelSize, offset = use(extent), use(presented), originOf(use)
			local insetLeft, insetTop, insetRight, insetBottom = insets(use)
			local low, high =
				V2.new(insetLeft + 8, insetTop + 8), V2.new(offer.X - insetRight - 8, offer.Y - insetBottom - 8)
			if use(asSheet) then
				local at = V2.new(12 + insetLeft, math.max(12 + insetTop, offer.Y - insetBottom - panelSize.Y - 12))
				presentedPlace, presentedPivot = at, V2.zero
				return at, V2.zero
			end
			local x, y = at.X - offset.X, at.Y - offset.Y
			local depth = #use(path)
			local gap = if pointer and use(pointer) then 0 else 4
			local left, top = x + depth * 288, y + bounds.Y + gap
			local above, after = false, true
			local edge, align = spec.edge or "bottom", spec.align or "start"
			local function along(start: number, extentAcross: number, extentAlong: number): number
				return if align == "center"
					then start + (extentAcross - extentAlong) / 2
					elseif align == "end" then start + extentAcross - extentAlong
					else start
			end
			local vertical = depth > 0 or edge == "top" or edge == "bottom"
			if depth > 0 or (edge == "bottom" and align == "start") then
				if offer.Y > 0 and top + panelSize.Y > high.Y then
					top = y - panelSize.Y - gap
					above = true
				end
			elseif vertical then
				left = along(x, bounds.X, panelSize.X)
				local below, over = y + bounds.Y + gap, y - panelSize.Y - gap
				above = edge == "top"
				if edge == "bottom" and offer.Y > 0 and below + panelSize.Y > high.Y and over >= low.Y then
					above = true
				elseif edge == "top" and over < low.Y and (offer.Y <= 0 or below + panelSize.Y <= high.Y) then
					above = false
				end
				top = if above then over else below
			else
				top = along(y, bounds.Y, panelSize.Y)
				local beyond, before = x + bounds.X + 4, x - panelSize.X - 4
				after = edge == "trailing"
				if edge == "trailing" and offer.X > 0 and beyond + panelSize.X > high.X and before >= low.X then
					after = false
				elseif edge == "leading" and before < low.X and (offer.X <= 0 or beyond + panelSize.X <= high.X) then
					after = true
				end
				left = if after then beyond else before
				if offer.Y > 0 then
					top = math.clamp(top, low.Y, math.max(low.Y, high.Y - panelSize.Y))
				end
			end
			if offer.X > 0 then
				left = if depth > 0
					then math.clamp(x, low.X, math.max(low.X, high.X - panelSize.X - depth * 288)) + depth * 288
					else math.clamp(left, low.X, math.max(low.X, high.X - panelSize.X))
			end
			if offer.Y > 0 then
				top = math.clamp(top, low.Y, math.max(low.Y, high.Y - panelSize.Y))
			end
			top = math.max(low.Y, top)
			local pivot: Vector2
			local leaving = if phase then use(phase.exiting) else false
			if vertical and (depth > 0 or use(levelDirection) < 0) and not (leaving and depth == 0) then
				local back = use(levelDirection) < 0
				local y = use(branchYs)[if back then depth + 1 else depth] or 0
				pivot = V2.new(if back then panelSize.X else 0, math.clamp(y, 0, panelSize.Y))
			elseif vertical then
				local reach = if depth > 0 or align == "start"
					then x + depth * 288
					elseif align == "end" then x + bounds.X
					else x + bounds.X / 2
				pivot = V2.new(math.clamp(reach - left, 0, panelSize.X), if above then panelSize.Y else 0)
			else
				local reach = if align == "start" then y elseif align == "end" then y + bounds.Y else y + bounds.Y / 2
				pivot = V2.new(if after then 0 else panelSize.X, math.clamp(reach - top, 0, panelSize.Y))
			end
			local at = V2.new(left, top)
			presentedPlace, presentedPivot = at, pivot
			return at, pivot
		end
		local panelGeometry: Types.FrameNativeProps = {
			Size = function(use: ComposeTypes.Use)
				local width, height = designed(use)
				if use(asSheet) then
					local insetLeft, _, insetRight = insets(use)
					return D2.new(1, -24 - insetLeft - insetRight, 0, height)
				end
				return D2.fromOffset(width, height)
			end,
		}
		runtime.decorate(panel, panelGeometry)
		if shown then
			surfaces.popover(panel, shown.travel, place, {
				pinned = true,
				from = materialize,
				rested = rested,
				size = presented,
				geometry = { Size = panelGeometry.Size, AutomaticSize = panelGeometry.AutomaticSize },
				rise = function(use: ComposeTypes.Use): number?
					if not use(asSheet) then
						return nil
					end
					local _, _, _, insetBottom = insets(use)
					return use(measured).Y + 12 + insetBottom
				end,
			})
		else
			runtime.decorate(panel, {
				Position = function(use: ComposeTypes.Use)
					local at = place(use)
					return D2.fromOffset(at.X, at.Y)
				end,
			})
		end
		return place, insets, asSheet, extent, surface
	end
end
