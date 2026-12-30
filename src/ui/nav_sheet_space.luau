--!strict
local ThemeTypes = require("./theme_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local NavigationProps = require("./navigation_props")
local sheetDetents = require("./nav_sheet_detents")
local keyboardInset = require("./keyboard_inset")
local glass = require("./glass")

export type Detent = sheetDetents.Detent
export type Space = {
	edge: string,
	handle: number,
	reserved: { [string]: string },
	unit: ComposeTypes.Value<number>,
	keyboard: (ComposeTypes.Use) -> number,
	extent: ComposeTypes.Value<Vector2>,
	placed: ComposeTypes.Value<string>,
	across: (ComposeTypes.Use?) -> number,
	from: (ComposeTypes.Use?) -> string,
	showGrabber: (ComposeTypes.Use?) -> boolean,
	outset: (string, ComposeTypes.Use?) -> number,
	reserve: (string, ComposeTypes.Use?) -> number,
	pad: (string, ComposeTypes.Use?) -> number,
	reached: ComposeTypes.Value<glass.Reach?>?,
	hugHeight: ComposeTypes.Value<number?>,
	available: (ComposeTypes.Use?) -> number,
	minimum: (ComposeTypes.Use?) -> number,
	heightOf: (Detent, ComposeTypes.Use?) -> number,
	ordered: () -> { Detent },
	selected: (ComposeTypes.Use?) -> Detent,
	lowest: (ComposeTypes.Use?) -> number,
	followSafeArea: ((ComposeTypes.Use?) -> number) -> (),
}

local HANDLE = 20
local SHORT = 600
local FLUSH: { [string]: number } = { left = 0, right = 0, bottom = 0 }
local BASE: { [string]: number } = { top = 12, bottom = 12, left = 16, right = 16 }
local RESERVED: { [string]: string } = { bottom = "top", right = "left", left = "right" }

return function(
	ctx: Types.Context,
	surfaces: Nav.Surfaces,
	spec: NavigationProps.SheetSpec,
	detent: ComposeTypes.Value<string>,
	prepared: sheetDetents.Prepared,
	anchor: GuiObject?,
	input: UserInputService?
): Space
	local Compose = ctx.Compose
	local readSource = ctx.readSource
	local readInsets = readSource<<{ [string]: number }>>
	local E, V2 = ctx.types.Enum, ctx.types.Vector2
	local detents, byId = prepared.detents, prepared.byId
	local declared = spec.placement or "automatic"
	local edge = spec.edge or "right"
	local unit = Compose.cell(1)
	local keyboardPixels = keyboardInset.reader(ctx, input)
	local function keyboard(use: ComposeTypes.Use): number
		return keyboardPixels(use) / use(unit)
	end
	local layer = if anchor then surfaces.parent(anchor) else ctx.config.overlayParent
	local initial = if layer and layer:IsA("GuiBase2d") then layer.AbsoluteSize else V2.zero
	local extent = Compose.cell(if initial.Y > 0 then initial else V2.new(0, 720))
	local pointer: (ComposeTypes.Use) -> boolean = function()
		return false
	end
	if declared == "adaptive" and input and input.GetPropertyChangedSignal then
		local mouse, touch = ctx.observe.MouseEnabled(input), ctx.observe.TouchEnabled(input)
		pointer = function(use: ComposeTypes.Use): boolean
			return use(mouse) == true and use(touch) ~= true
		end
	end
	local tenFoot = ctx.tenFoot()
	local placed = Compose.formula(function(use: ComposeTypes.Use): string
		if (declared == "automatic" or declared == "adaptive") and tenFoot(use) then
			return "center"
		end
		if declared == "adaptive" then
			return if use(extent).X >= 600 and pointer(use) then "side" else "bottom"
		end
		return if declared == "automatic" then "bottom" else declared
	end)

	local function sheetMetric(name: string, use: ComposeTypes.Use?): number?
		local package = ctx.read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
		local controls = if package then package.metrics.controls else nil
		local family = if controls then controls.sheet else nil
		local value = if family then family[name] else nil
		return if type(value) == "number" and value >= 0 then value else nil
	end
	local function edgeMargin(use: ComposeTypes.Use?): number
		return sheetMetric("edgeMargin", use) or ctx.metric("space.m", use)
	end
	local function gutter(use: ComposeTypes.Use?): number
		return if ctx.readSource(placed, use) == "center" then edgeMargin(use) else 0
	end
	local function rim(use: ComposeTypes.Use?): number
		if ctx.readSource(placed, use) ~= "center" then
			return 0
		end
		if ctx.readSource(extent, use).Y >= SHORT then
			return edgeMargin(use)
		end
		local short = sheetMetric("shortEdgeMargin", use)
		if short then
			return short
		end
		local authored = sheetMetric("edgeMargin", use)
		local compact = ctx.metric("space.s", use)
		return if authored then math.min(authored, compact) else compact
	end
	local function across(use: ComposeTypes.Use?): number
		return math.max(0, ctx.readSource(extent, use).X - 2 * gutter(use))
	end
	local function from(use: ComposeTypes.Use?): string
		return if ctx.readSource(placed, use) == "side" then edge else "bottom"
	end
	local indicator = spec.dragIndicator or "automatic"
	local function showGrabber(use: ComposeTypes.Use?): boolean
		return ctx.readSource(placed, use) ~= "center"
			and indicator ~= "hidden"
			and (spec.closeButton == nil or spec.closeButton == false)
	end
	local safeInsets: ComposeTypes.ReadOnlyValue<{ [string]: number }>?
	local reached: ComposeTypes.Value<glass.Reach?>? = nil
	local outsets: ComposeTypes.ReadOnlyValue<{ [string]: number }>? = nil
	if ctx.config.guiService then
		local measured: ComposeTypes.Value<glass.Reach?> = Compose.cell<<glass.Reach?>>(nil)
		reached = measured
		outsets = Compose.formula(function(use: ComposeTypes.Use): { [string]: number }
			local value = use(measured)
			if value == nil or use(placed) ~= "bottom" or keyboard(use) > 0 then
				return FLUSH
			end
			local scale = math.max(use(unit), 0.001)
			local spans = parts.width(ctx, spec.width, use) >= use(extent).X
			local left = if spans then math.ceil(value.glass.left / scale) else 0
			local right = if spans then math.ceil(value.glass.right / scale) else 0
			local uneven = (right - left) % 2
			local bottom = math.ceil(value.glass.bottom / scale)
			return {
				left = left + (if left < right then uneven else 0),
				right = right + (if left < right then 0 else uneven),
				bottom = if bottom > 0 then bottom + ctx.metric("radii.panel", use) else 0,
			}
		end)
	end
	local function outset(side: string, use: ComposeTypes.Use?): number
		return if outsets then readSource(outsets, use)[side] or 0 else 0
	end
	local function reserve(side: string, use: ComposeTypes.Use?): number
		return BASE[side] + (if showGrabber(use) and RESERVED[from(use)] == side then HANDLE + 8 else 0)
	end
	local function pad(side: string, use: ComposeTypes.Use?): number
		local insets = safeInsets
		local safe = if insets then readInsets(insets, use)[side] or 0 else 0
		local band = if side == "bottom" then 0 else outset(side, use)
		return surfaces.inset(0, side, nil, use) + reserve(side, use) + safe + band
	end
	local function available(use: ComposeTypes.Use?): number
		local get: ComposeTypes.Use = use
			or function<T>(source: ComposeTypes.ReadOnlyValue<T>): T
				return source:peek()
			end
		return math.max(1, get(extent).Y - keyboard(get) - 2 * rim(use))
	end
	local function minimum(use: ComposeTypes.Use?): number
		return ctx.metric("targetSizes.minimum", use) * 4 + ctx.metric("space.m", use) * 2
	end
	local hugHeight: ComposeTypes.Value<number?> = Compose.cell<<number?>>(nil)
	local function heightOf(d: Detent, use: ComposeTypes.Use?): number
		local room = available(use)
		local want = if d.hug
			then readSource(hugHeight, use) or minimum(use)
			elseif d.fraction then room * d.fraction
			else assert(d.height)
		if ctx.readSource(placed, use) == "center" and spec.detents == nil and d.id == "large" then
			local viewHeight = ctx.readSource(extent, use).Y
			if viewHeight >= 900 then
				want = math.min(want, 780)
			end
		end
		return math.min(room, math.max(minimum(use), want))
	end
	local function ordered(): { Detent }
		local out = table.clone(detents)
		table.sort(out, function(a: Detent, b: Detent): boolean
			local ha, hb = heightOf(a), heightOf(b)
			if ha ~= hb then
				return ha < hb
			end
			return a.index < b.index
		end)
		return out
	end
	local lastValid = if byId[detent:peek()] then detent:peek() else detents[1].id
	local function selected(use: ComposeTypes.Use?): Detent
		local id = readSource(detent, use)
		local found = byId[id]
		if found then
			lastValid = id
			return found
		end
		return byId[lastValid]
	end
	local function lowest(use: ComposeTypes.Use?): number
		local out = math.huge
		for _, d in detents do
			out = math.min(out, heightOf(d, use))
		end
		return out
	end
	local function followSafeArea(standing: (ComposeTypes.Use?) -> number): ()
		local gui = ctx.config.guiService
		if gui and gui.GetInsetArea and layer and layer:IsA("ScreenGui") then
			local screen = layer
			local band = ctx.observe.TopbarInset(gui)
			safeInsets = Compose.formula(function(use: ComposeTypes.Use): { [string]: number }
				use(band)
				local size, scale, placement = use(extent), math.max(use(unit), 0.001), use(placed)
				local ok, container, safe = pcall(function(): (Rect, Rect)
					return gui:GetInsetArea(screen.ScreenInsets), gui:GetInsetArea(E.ScreenInsets.CoreUISafeInsets)
				end)
				if not ok then
					return {}
				end
				local near, far = (safe.Min - container.Min) / scale, (container.Max - safe.Max) / scale
				local height = standing(use)
				local width = math.min(parts.width(ctx, spec.width, use), across(use))
				local top = if placement == "side"
					then 0
					elseif placement == "center" then (size.Y - height) / 2
					else size.Y - height
				local left = if placement == "side"
					then (if edge == "left" then 0 else size.X - width)
					else (size.X - width) / 2
				local keyboardHeight = keyboard(use) * (if placement == "center" then 0.5 else 1)
				return {
					top = math.max(0, near.Y - top + keyboardHeight),
					bottom = math.max(0, far.Y - (size.Y - top - height) - keyboardHeight),
					left = math.max(0, near.X - left),
					right = math.max(0, far.X - (size.X - left - width)),
				}
			end)
		end
	end
	return {
		edge = edge,
		handle = HANDLE,
		reserved = RESERVED,
		unit = unit,
		keyboard = keyboard,
		extent = extent,
		placed = placed,
		across = across,
		from = from,
		showGrabber = showGrabber,
		outset = outset,
		reserve = reserve,
		pad = pad,
		reached = reached,
		hugHeight = hugHeight,
		available = available,
		minimum = minimum,
		heightOf = heightOf,
		ordered = ordered,
		selected = selected,
		lowest = lowest,
		followSafeArea = followSafeArea,
	}
end
