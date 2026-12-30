--!strict
local Numeric = require("./numeric")
local Polygons = require("./draw_polygons")
type Image = Polygons.Image
type Ink = Polygons.Ink
type Quarter = Polygons.Quarter

local f32 = Polygons.f32
local trunc = Polygons.trunc
local hline = Polygons.hline
local quarterInit = Polygons.quarterInit
local quarterNext = Polygons.quarterNext

type EllipseState = {
	outer: Quarter,
	inner: Quarter,
	py: number,
	pl: number,
	pr: number,
	segments: { number },
	finished: boolean,
	leftmost: number,
}

local function ellipseInit(a: number, b: number, w: number): EllipseState
	local state: EllipseState = {
		outer = quarterInit(a, b),
		inner = quarterInit(0, 0),
		py = 0,
		pl = 0,
		pr = 0,
		segments = {},
		finished = false,
		leftmost = a % 2,
	}
	local ok, x, y = false, 0, 0
	if w >= 1 then
		ok, x, y = quarterNext(state.outer)
	end
	if w < 1 or not ok then
		state.finished = true
	else
		state.pr = x
		state.py = y
		state.inner = quarterInit(a - 2 * (w - 1), b - 2 * (w - 1))
		state.pl = state.leftmost
	end
	return state
end

local function ellipseNext(state: EllipseState): (boolean, number, number, number)
	local segments = state.segments
	if #segments == 0 then
		if state.finished then
			return false, 0, 0, 0
		end
		local y = state.py
		local l = state.pl
		local r = state.pr
		local cx, cy = 0, 0
		local ok
		repeat
			ok, cx, cy = quarterNext(state.outer)
		until not ok or cy > y
		if not ok then
			state.finished = true
		else
			state.pr = cx
			state.py = cy
		end
		while true do
			ok, cx, cy = quarterNext(state.inner)
			if not ok or cy > y then
				break
			end
			l = cx
		end
		state.pl = if not ok then state.leftmost else cx
		if (l > 0 or l < r) and y > 0 then
			table.insert(segments, if l == 0 then 2 else l)
			table.insert(segments, y)
			table.insert(segments, r)
		end
		if y > 0 then
			table.insert(segments, -r)
			table.insert(segments, y)
			table.insert(segments, -l)
		end
		if l > 0 or l < r then
			table.insert(segments, if l == 0 then 2 else l)
			table.insert(segments, -y)
			table.insert(segments, r)
		end
		table.insert(segments, -r)
		table.insert(segments, -y)
		table.insert(segments, -l)
	end
	local n = #segments
	local x0, y, x1 = segments[n - 2], segments[n - 1], segments[n]
	segments[n] = nil
	segments[n - 1] = nil
	segments[n - 2] = nil
	return true, x0, y, x1
end

type ClipNode = {
	kind: "and" | "or" | "clip",
	a: number,
	b: number,
	c: number,
	l: ClipNode?,
	r: ClipNode?,
}

local function clipNode(a: number, b: number, c: number): ClipNode
	return { kind = "clip", a = a, b = b, c = c }
end

local function combine(kind: "and" | "or", l: ClipNode, r: ClipNode): ClipNode
	return { kind = kind, a = 0, b = 0, c = 0, l = l, r = r }
end

local function transposeTree(root: ClipNode?)
	if root ~= nil then
		if root.kind == "clip" then
			root.a, root.b = root.b, root.a
		end
		transposeTree(root.l)
		transposeTree(root.r)
	end
end

local function clipSegment(root: ClipNode?, x0: number, y: number, x1: number): { number }
	if root == nil then
		return { x0, 1, x1, -1 }
	end
	if root.kind == "clip" then
		local eps = 1e-9
		local A, B, C = root.a, root.b, root.c
		if math.abs(A) < eps then
			if B * y + C < -eps then
				x0 = 1
				x1 = 0
			end
		else
			local ix = -(B * y + C) / A
			if A * x0 + B * y + C < eps then
				x0 = Numeric.roundHalfAway(math.max(x0, ix))
			end
			if A * x1 + B * y + C < eps then
				x1 = Numeric.roundHalfAway(math.min(x1, ix))
			end
		end
		if x0 <= x1 then
			return { x0, 1, x1, -1 }
		end
		return {}
	end
	local left = clipSegment(root.l, x0, y, x1)
	local right = clipSegment(root.r, x0, y, x1)
	local out: { number } = {}
	local i1, i2 = 1, 1
	local k1, k2 = 0, 0
	local tail = 0
	local isOr = root.kind == "or"
	while i1 <= #left or i2 <= #right do
		local x, kind
		if
			i2 > #right
			or (i1 <= #left and (left[i1] < right[i2] or (left[i1] == right[i2] and left[i1 + 1] > right[i2 + 1])))
		then
			x, kind = left[i1], left[i1 + 1]
			k1 += kind
			i1 += 2
		else
			x, kind = right[i2], right[i2 + 1]
			k2 += kind
			i2 += 2
		end
		local keep
		if isOr then
			keep = (kind == 1 and (tail == 0 or tail == -1)) or (kind == -1 and k1 == 0 and k2 == 0)
		else
			keep = (kind == 1 and (tail == 0 or tail == -1) and k1 > 0 and k2 > 0)
				or (kind == -1 and tail == 1 and (k1 == 0 or k2 == 0))
		end
		if keep then
			table.insert(out, x)
			table.insert(out, kind)
			tail = kind
		end
	end
	return out
end

local function normalizeAngles(al: number, ar: number): (number, number)
	if f32(ar - al) >= 360 then
		return 0, 360
	end
	local start = f32(math.fmod(if al < 0 then 360 - math.fmod(-al, 360) else al, 360))
	local span = if ar < start then 360 - math.fmod(f32(start - ar), 360) else f32(ar - start)
	return start, f32(start + math.fmod(span, 360))
end

local function arcTree(a: number, b: number, al: number, ar: number): ClipNode?
	if a < b then
		local root = arcTree(b, a, f32(90 - ar), f32(90 - al))
		transposeTree(root)
		return root
	end
	al, ar = normalizeAngles(al, ar)
	if ar == f32(al + 360) then
		return nil
	end
	local lc = clipNode(
		-a * math.sin(al * math.pi / 180.0),
		b * math.cos(al * math.pi / 180.0),
		(a * a - b * b) * math.sin(al * math.pi / 90.0) / 2.0
	)
	local rc = clipNode(
		a * math.sin(ar * math.pi / 180.0),
		-b * math.cos(ar * math.pi / 180.0),
		(b * b - a * a) * math.sin(ar * math.pi / 90.0) / 2.0
	)
	if math.fmod(al, 180) == 0 or math.fmod(ar, 180) == 0 then
		return combine(if f32(ar - al) < 180 then "and" else "or", lc, rc)
	end
	local halfL = trunc(f32(al / 180))
	local halfR = trunc(f32(ar / 180))
	if (halfL + halfR) % 2 == 1 then
		return combine(
			"or",
			combine("and", clipNode(0, if halfL % 2 == 0 then 1 else -1, 0), lc),
			combine("and", clipNode(0, if halfR % 2 == 0 then 1 else -1, 0), rc)
		)
	end
	local kind: "and" | "or" = if f32(ar - al) < 180 then "and" else "or"
	return combine(kind, combine(kind, lc, rc), clipNode(0, if ar < 180 or ar > 540 then 1 else -1, 0))
end

local function pieTree(a: number, b: number, al: number, ar: number): ClipNode
	local xl = a * math.cos(al * math.pi / 180.0)
	local xr = a * math.cos(ar * math.pi / 180.0)
	local yl = b * math.sin(al * math.pi / 180.0)
	local yr = b * math.sin(ar * math.pi / 180.0)
	local root = combine(if f32(ar - al) < 180 then "and" else "or", clipNode(-yl, xl, 0), clipNode(yr, -xr, 0))
	if f32(ar - al) < 90 then
		root = combine("and", root, clipNode((xl + xr) / 2.0, (yl + yr) / 2.0, 0))
	end
	return root
end

local function ellipseSpans(
	image: Image,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	ink: Ink,
	width: number,
	tree: ClipNode?,
	clipped: boolean
)
	local a = x1 - x0
	local b = y1 - y0
	if a < 0 or b < 0 then
		return
	end
	local state = ellipseInit(a, b, width)
	while true do
		local ok, sx0, sy, sx1 = ellipseNext(state)
		if not ok then
			break
		end
		if clipped then
			local events = clipSegment(tree, sx0, sy, sx1)
			for index = 1, #events, 4 do
				hline(image, x0 + (events[index] + a) // 2, y0 + (sy + b) // 2, x0 + (events[index + 2] + a) // 2, ink)
			end
		else
			hline(image, x0 + (sx0 + a) // 2, y0 + (sy + b) // 2, x0 + (sx1 + a) // 2, ink)
		end
	end
end

local function ellipse(
	image: Image,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	ink: Ink,
	fill: boolean,
	width: number
)
	local a = x1 - x0
	local b = y1 - y0
	if a < 0 or b < 0 then
		return
	end
	ellipseSpans(image, x0, y0, x1, y1, ink, if fill then a + b else width, nil, false)
end

local function arc(
	image: Image,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	startAngle: number,
	endAngle: number,
	ink: Ink,
	width: number
)
	local start, stop = normalizeAngles(f32(startAngle), f32(endAngle))
	if f32(start + 360) == stop then
		ellipse(image, x0, y0, x1, y1, ink, false, width)
		return
	end
	if start == stop then
		return
	end
	ellipseSpans(image, x0, y0, x1, y1, ink, width, arcTree(x1 - x0, y1 - y0, start, stop), true)
end

local function pieslice(
	image: Image,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	startAngle: number,
	endAngle: number,
	ink: Ink
)
	local start, stop = normalizeAngles(f32(startAngle), f32(endAngle))
	if f32(start + 360) == stop then
		ellipse(image, x0, y0, x1, y1, ink, true, 0)
		return
	end
	if start == stop then
		return
	end
	local a = x1 - x0
	local b = y1 - y0
	if a < 0 or b < 0 then
		return
	end
	ellipseSpans(image, x0, y0, x1, y1, ink, x1 + y1 - x0 - y0, pieTree(a, b, start, stop), true)
end

return { arc = arc, ellipse = ellipse, pieslice = pieslice }
