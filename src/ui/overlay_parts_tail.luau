--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local ThemeTypes = require("./theme_types")
local decoration = require("./native_decoration")
local Checks = require("./overlay_parts_checks")

type Metric = (Types.Context, ComposeTypes.Use?) -> number

local tail = {}

local ARC = 0.5523

function tail.outlinePoints(
	w: number,
	h: number,
	r: number,
	edge: string?,
	t: number,
	d: number,
	tailOnly: boolean?
): { { x: number, y: number, inX: number, inY: number, outX: number, outY: number } }
	local out = {}
	local function add(x: number, y: number, inX: number?, inY: number?, outX: number?, outY: number?)
		table.insert(out, { x = x, y = y, inX = inX or 0, inY = inY or 0, outX = outX or 0, outY = outY or 0 })
	end
	local k = ARC * r
	local tailStart = 0
	local function notch(side: string, a: number, b: number, c: number, e: number, f: number, g: number)
		if edge == side then
			tailStart = #out + 1
			add(a, b)
			add(c, e)
			add(f, g)
		end
	end
	add(r, 0, -k, 0, 0, 0)
	notch("bottom", t - d, 0, t, -d, t + d, 0)
	add(w - r, 0, 0, 0, k, 0)
	add(w, r, 0, -k, 0, 0)
	notch("left", w, t - d, w + d, t, w, t + d)
	add(w, h - r, 0, 0, 0, k)
	add(w - r, h, k, 0, 0, 0)
	notch("top", t + d, h, t, h + d, t - d, h)
	add(r, h, 0, 0, -k, 0)
	add(0, h - r, 0, k, 0, 0)
	notch("right", 0, t + d, -d, t, 0, t - d)
	add(0, r, 0, 0, 0, -k)
	if tailOnly then
		return if tailStart > 0 then { out[tailStart], out[tailStart + 1], out[tailStart + 2] } else {}
	end
	return out
end

function tail.build(
	ctx: Types.Context,
	name: string,
	at: (ComposeTypes.Use) -> (Vector2?, string),
	amount: (ComposeTypes.Use) -> number,
	z: (ComposeTypes.Use) -> number,
	panel: Checks.TailPanel,
	tailArt: (Types.Context, ComposeTypes.Use?) -> ThemeTypes.SkinLayer?,
	tailWidth: Metric,
	tailSize: Metric
): { Frame }
	local Compose, Host, D2, V2 = ctx.Compose, ctx.Host, ctx.types.UDim2, ctx.types.Vector2
	local anchor = ctx.observe.AnchorPoint(panel.node)
	local plated = panel.role == "floating" or panel.role == "panel"
	local function art(use: ComposeTypes.Use): ThemeTypes.SkinLayer?
		return if plated then tailArt(ctx, use) else nil
	end
	local function skinned(use: ComposeTypes.Use): boolean
		local package = ctx.read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
		local recipe = package and package.chrome and package.chrome.panel
		return plated and recipe ~= nil and recipe.kind ~= "native" and recipe.kind ~= "none"
	end
	local function geometry(use: ComposeTypes.Use): (Vector2?, string, number, number, number)
		local box = use(panel.size)
		local point, edge = at(use)
		local r = math.min(panel.radius(use), box.X / 2, box.Y / 2)
		local d = (if art(use) then tailWidth(ctx, use) else tailSize(ctx, use) * math.sqrt(2)) / 2
		if point == nil then
			return nil, edge, r, d, 0
		end
		local corner = panel.corner(use)
		local across = edge == "left" or edge == "right"
		local along = if across then box.Y else box.X
		local t = if across then point.Y - corner.Y else point.X - corner.X
		local recipe = art(use)
		local clearance = if recipe then math.max(r, recipe.margin or 0) else r
		d = math.min(d, math.max(0, along / 2 - clearance))
		local reach = if recipe then clearance + d else r + d + math.min(d, math.max(0, along / 2 - r - d))
		t = math.clamp(t, reach, math.max(reach, along - reach))
		local placed = if across then V2.new(point.X, corner.Y + t) else V2.new(corner.X + t, point.Y)
		return placed, edge, r, d, t
	end
	local function transparency(use: ComposeTypes.Use): number
		return 1 - amount(use)
	end
	local function rotation(use: ComposeTypes.Use): number
		local _, edge = geometry(use)
		return if not art(use)
			then 45
			elseif edge == "bottom" then 0
			elseif edge == "left" then 90
			elseif edge == "top" then 180
			else -90
	end
	local wedge = ctx.styled(
		ctx.fade({
			Name = name,
			Size = function(use: ComposeTypes.Use)
				local point, _, _, d = geometry(use)
				local recipe = art(use)
				if recipe and type(recipe.size) == "table" then
					local scale = if point and d > 0 then panel.scale(use) else 0
					return D2.fromOffset(d * 2 * scale, recipe.size.h * scale)
				end
				local side = if point then d * math.sqrt(2) * panel.scale(use) else 0
				return D2.fromOffset(side, side)
			end,
			AnchorPoint = V2.new(0.5, 0.5),
			Rotation = rotation,
			BorderSizePixel = 0,
			ZIndex = function(use: ComposeTypes.Use)
				return z(use) - 1
			end,
			BackgroundTransparency = function(use: ComposeTypes.Use)
				return if art(use) then 1 else 0
			end,
			Position = function(use: ComposeTypes.Use): UDim2
				local position, edge = geometry(use)
				local point = position or V2.zero
				local recipe = art(use)
				if recipe and type(recipe.size) == "table" then
					local inward = recipe.size.h / 2 - (recipe.overhang or 0)
					point += if edge == "bottom"
						then V2.new(0, inward)
						elseif edge == "left" then V2.new(-inward, 0)
						elseif edge == "top" then V2.new(0, -inward)
						else V2.new(inward, 0)
				end
				local corner = panel.corner(use)
				local box = use(panel.size)
				local at = use(anchor)
				local pivot = corner + V2.new(box.X * at.X, box.Y * at.Y)
				local placed = pivot + (point - pivot) * panel.scale(use)
				return D2.fromOffset(placed.X, placed.Y)
			end,
			GroupTransparency = transparency,
		}),
		"tail"
	)
	ctx.styled(wedge, "tail-" .. panel.role)
	local edgeTag: string? = nil
	Compose.watch(function(use: ComposeTypes.Use)
		local _, edge = geometry(use)
		local next = "facet-tail-edge-" .. edge
		if edgeTag ~= next then
			if edgeTag then
				wedge:RemoveTag(edgeTag)
			end
			wedge:AddTag(next)
			edgeTag = next
		end
	end)
	if plated then
		local listed = panel.node:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
		local shown = ctx.observe.Visible(wedge)
		ctx.runtime.mountFragment(function()
			return {
				Compose.show(function(use: ComposeTypes.Use): boolean
					return art(use) ~= nil
				end, function()
					local graphic = ctx.fade {
						Name = name .. "Artwork",
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						ZIndex = 0,
						AnchorPoint = V2.new(0.5, 0.5),
						Visible = function(use: ComposeTypes.Use)
							local point, _, _, d = geometry(use)
							return use(shown) and point ~= nil and d > 0
						end,
						Size = function(use: ComposeTypes.Use)
							local _, _, _, d = geometry(use)
							local recipe = art(use)
							return if recipe and type(recipe.size) == "table"
								then D2.fromOffset(d * 2, recipe.size.h)
								else D2.fromOffset(0, 0)
						end,
						Position = function(use: ComposeTypes.Use)
							local _, edge, _, _, t = geometry(use)
							local recipe = art(use)
							local box = use(panel.size)
							local inward = if recipe and type(recipe.size) == "table"
								then recipe.size.h / 2 - (recipe.overhang or 0)
								else 0
							return if edge == "bottom"
								then D2.fromOffset(t, inward)
								elseif edge == "top" then D2.fromOffset(t, box.Y - inward)
								elseif edge == "left" then D2.fromOffset(box.X - inward, t)
								else D2.fromOffset(inward, t)
						end,
						Rotation = rotation,
						GroupTransparency = transparency,
					}
					ctx.skin(graphic, "panelTail")
					local chrome = Host.Frame(name .. "Chrome")({
						Size = D2.fromScale(1, 1),
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						ZIndex = 0,
						graphic,
					})
					local boundary = decoration(Compose, ctx.runtime, ctx.types, panel.node, chrome)
					boundary:AddTag("facet-independent-fade")
					return if listed then Host.Folder(name .. "ChromeBounds") { boundary } else boundary
				end),
			}
		end, panel.node)
	end
	panel.node:AddTag("facet-outlined")
	local outline = ctx.styled(
		Host.Path2D "Outline" {
			Closed = function(use: ComposeTypes.Use): boolean
				return not skinned(use)
			end,
			Visible = function(use: ComposeTypes.Use): boolean
				return not (skinned(use) and art(use) ~= nil)
			end,
			ZIndex = z,
		},
		"outline"
	)
	ctx.styled(outline, "outline-" .. panel.role)
	Compose.watch(function(use: ComposeTypes.Use)
		local box = use(panel.size)
		if box.X <= 0 or box.Y <= 0 then
			return
		end
		local point, edge, r, d, t = geometry(use)
		local native: { Path2DControlPoint } = {}
		for _, p in
			tail.outlinePoints(box.X, box.Y, r, if point and not art(use) then edge else nil, t, d, skinned(use))
		do
			table.insert(
				native,
				ctx.types.Path2DControlPoint.new(
					D2.fromScale(p.x / box.X, p.y / box.Y),
					D2.fromScale(p.inX / box.X, p.inY / box.Y),
					D2.fromScale(p.outX / box.X, p.outY / box.Y)
				)
			)
		end
		outline:SetControlPoints(native)
	end)
	local function inset(use: ComposeTypes.Use): number
		return math.ceil(tailSize(ctx, use) * math.sqrt(2))
	end
	local border = Host.Frame "OutlineBoundary" {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = z,
		AnchorPoint = anchor,
		Position = function(use: ComposeTypes.Use)
			local box, pivot, pad = use(panel.size), use(anchor), inset(use)
			return D2.fromOffset(pad + box.X * pivot.X, pad + box.Y * pivot.Y)
		end,
		Size = function(use: ComposeTypes.Use)
			local box = use(panel.size) * panel.scale(use)
			return D2.fromOffset(box.X, box.Y)
		end,
		outline,
	}
	local fade = ctx.fade {
		Name = "OutlineFade",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = z,
		Position = function(use: ComposeTypes.Use)
			local corner, pad = panel.corner(use), inset(use)
			return D2.fromOffset(corner.X - pad, corner.Y - pad)
		end,
		Size = function(use: ComposeTypes.Use)
			local box, pad = use(panel.size), inset(use)
			return D2.fromOffset(box.X + pad * 2, box.Y + pad * 2)
		end,
		GroupTransparency = transparency,
		border,
	}
	return { wedge, fade }
end

return tail
