--!strict
local geometry = require("./nav_radial_geometry")
local Types = require("./types")
local Radial = require("./radial_types")
local Navigation = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local MenuTypes = require("./nav_radial_menu")
local ArrangementTypes = require("./nav_radial_layout")

export type RingFits = { [string]: { ring: number, inner: number, outer: number } }
export type Shared<V> = {
	playback: Types.Playback,
	spread: (ComposeTypes.Use) -> number,
	transparency: (ComposeTypes.Use) -> number,
	buttons: { [string]: TextButton },
	fittedWidths: ComposeTypes.Value<{ [string]: number }>,
	iconSide: (ComposeTypes.Use) -> number,
	iconic: (ComposeTypes.Use, Radial.Sector<V>) -> boolean,
	focus: ComposeTypes.FocusScope<string>,
}

local PATH_THICKNESS_LIMIT = 100
local STROKE_SEAM_OVERLAP = 1
local function setTag(node: Instance, name: string, active: boolean)
	if active then
		node:AddTag(name)
	else
		node:RemoveTag(name)
	end
end
local function remember(widths: ComposeTypes.Value<{ [string]: number }>, key: string, width: number)
	if widths:peek()[key] ~= width then
		local nextWidths = table.clone(widths:peek())
		nextWidths[key] = width
		widths:set(nextWidths)
	end
end

local function paintSector<V>(
	ctx: Types.Context,
	surfaces: Navigation.Surfaces,
	menu: MenuTypes.Menu<V>,
	arrangement: ArrangementTypes.Arrangement<V>,
	shared: Shared<V>,
	ringFits: ComposeTypes.Value<RingFits>,
	wrapper: Frame,
	sector: Radial.Sector<V>,
	branched: boolean,
	currentSector: (ComposeTypes.Use?) -> Radial.Sector<V>,
	present: ComposeTypes.ReadOnlyValue<Radial.Sector<V>?>,
	measured: ComposeTypes.ReadOnlyValue<Vector2>,
	fittedShape: ComposeTypes.Value<Radial.SectorShape?>,
	chosen: (ComposeTypes.Use) -> boolean,
	moving: (ComposeTypes.Use, Radial.Sector<V>) -> boolean,
	unfold: (ComposeTypes.Use, Radial.SectorShape) -> Radial.SectorShape,
	travel: (ComposeTypes.Use, Radial.Sector<V>) -> (number, number)
): ()
	local Host, Compose, read = ctx.Host, ctx.Compose, ctx.read
	local D2 = ctx.types.UDim2
	local appearance = menu.appearance
	local contentFit: Radial.ContentFit = menu.contentFit
	local center, sectors, captionPadding = arrangement.center, arrangement.sectors, arrangement.captionPadding
	local spread, iconic, iconSide, fittedWidths = shared.spread, shared.iconic, shared.iconSide, shared.fittedWidths
	local paint = Host.Path2D "Sector" {
		Thickness = sector.outer - sector.inner,
		Closed = false,
		ZIndex = 102,
	}
	ctx.styled(paint, "radial-sector")

	local strokeOwner = Compose.currentOwner()
	local extraStrokes: { Path2D } = {}
	local candidate = Compose.cell(false)
	local function extraStroke(index: number): Path2D
		local existing = extraStrokes[index]
		if existing then
			return existing
		end
		local stroke = Compose.withOwner(assert(strokeOwner), function(): Path2D
			local made = Host.Path2D("SectorBand" .. tostring(index + 1))({
				Thickness = paint.Thickness,
				Closed = false,
				ZIndex = 102,
			})
			ctx.styled(made, "radial-sector")
			if candidate:peek() then
				made:AddTag("facet-radial-candidate")
			end
			return made
		end)
		extraStrokes[index] = stroke
		return stroke
	end
	Compose.watch(function(use: ComposeTypes.Use)
		local on = chosen(use)
		candidate:set(on)
		for _, stroke in { paint, table.unpack(extraStrokes) } do
			setTag(stroke, "facet-radial-candidate", on)
		end
	end)
	local shaped = Compose.cell(false)
	local shape = Host.Frame "Paint" {
		BackgroundTransparency = 1,
		Visible = function(use: ComposeTypes.Use)
			return appearance == "wedges" and not currentSector(use).list and use(shaped)
		end,
		paint,
	}
	surfaces.attach(wrapper, { shape })
	local placed = Compose.cell<<{ x: number, y: number }?>>(nil)
	Compose.watch(function(use: ComposeTypes.Use)
		if use(present) == nil then
			return
		end
		local live = currentSector(use)
		local text = use(measured)
		local label = geometry.labelBounds(live, 40)
		local iconOnly = iconic(use, live)
		local iconSize = iconSide(use) + 8
		local fitted = geometry.fitContent(
			live,
			if iconOnly then iconSize elseif text.X > 0 then text.X + captionPadding(use) else label.w,
			if iconOnly
				then iconSize
				elseif text.Y > 0 then math.max(text.Y, ctx.controlSize(nil, "height", use))
				else label.h,
			6,
			contentFit
		)
		local ready = iconOnly or text.X > 0 or (read(live.item.label, use) or "") == ""
		local complete = ready
		if contentFit == "radial" then
			local own = ringFits:peek()[live.key]
			if
				ready
				and (not own or own.ring ~= live.inner or own.inner ~= fitted.inner or own.outer ~= fitted.outer)
			then
				local nextFits = table.clone(ringFits:peek())
				nextFits[live.key] = { ring = live.inner, inner = fitted.inner, outer = fitted.outer }
				ringFits:set(nextFits)
			end
			local fits = use(ringFits)
			for _, entry in use(sectors) do
				local fit = fits[entry.key]
				if entry.inner == live.inner and (fit == nil or fit.ring ~= live.inner) then
					complete = false
				end
				if fit and fit.ring == live.inner then
					fitted.inner = math.min(fitted.inner, fit.inner)
					fitted.outer = math.max(fitted.outer, fit.outer)
				end
			end
		end
		if complete and not shaped:peek() then
			shaped:set(true)
		end
		fittedShape:set(fitted)
		remember(fittedWidths, live.key, geometry.labelBounds(fitted, 40).w)
		local painted = if branched and moving(use, live) then unfold(use, fitted) else fitted
		local bounds = geometry.paint(painted)
		placed:set({ x = bounds.x, y = bounds.y })
		shape.Size = D2.fromOffset(bounds.w, bounds.h)
		local band = math.max(1, fitted.outer - fitted.inner)
		local strokes = math.max(1, math.ceil(band / (PATH_THICKNESS_LIMIT - STROKE_SEAM_OVERLAP) - 1e-6))
		local function strokePoints(part: Radial.Paint): { Path2DControlPoint }
			local points: { Path2DControlPoint } = {}
			for _, point in part.points do
				local sx, sy = part.w / bounds.w, part.h / bounds.h
				table.insert(
					points,
					ctx.types.Path2DControlPoint.new(
						D2.fromScale(
							(point.x * part.w + part.x - bounds.x) / bounds.w,
							(point.y * part.h + part.y - bounds.y) / bounds.h
						),
						D2.fromScale(point.inX * sx, point.inY * sy),
						D2.fromScale(point.outX * sx, point.outY * sy)
					)
				)
			end
			return points
		end
		if strokes == 1 then
			paint.Thickness = band
			paint:SetControlPoints(strokePoints(bounds))
		end
		local step = (painted.outer - painted.inner) / strokes
		for index = 1, math.max(strokes, #extraStrokes + 1) do
			local stroke = if index == 1 then paint else extraStroke(index - 1)
			if index > strokes then
				stroke.Visible = false
			elseif strokes > 1 then
				local below = if index > 1 then STROKE_SEAM_OVERLAP / 2 else 0
				local above = if index < strokes then STROKE_SEAM_OVERLAP / 2 else 0
				local part = table.clone(painted)
				part.inner = painted.inner + (index - 1) * step - below
				part.outer = painted.inner + index * step + above
				stroke.Visible = true
				stroke.Thickness = band / strokes + below + above
				stroke:SetControlPoints(strokePoints(geometry.paint(part)))
				if index > 1 and stroke.Parent ~= shape then
					stroke.Parent = shape
				end
			end
		end
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		local bounds = use(placed)
		if bounds == nil then
			return
		end
		local live, at = currentSector(use), use(center)
		local dx, dy = 0, 0
		if not branched then
			dx, dy = travel(use, live)
		end
		local lag = spread(use) - 1
		shape.Position = D2.fromOffset(at.X + bounds.x + dx + lag * live.x, at.Y + bounds.y + dy + lag * live.y)
	end)
end

return { paint = paintSector, setTag = setTag, remember = remember }
