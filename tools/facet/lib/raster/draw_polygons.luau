--!strict
local ImageModule = require("./image")
local Numeric = require("./numeric")

export type Image = ImageModule.Image

export type Ink = { number }

local f32 = Numeric.f32
local trunc = Numeric.trunc

local function hline(image: Image, x0: number, y: number, x1: number, ink: Ink)
	if y < 0 or y >= image.height then
		return
	end
	if x0 < 0 then
		x0 = 0
	elseif x0 >= image.width then
		return
	end
	if x1 < 0 then
		return
	elseif x1 >= image.width then
		x1 = image.width - 1
	end
	if x0 > x1 then
		return
	end
	local channels = image.channels
	local data = image.data
	local row = y * image.width
	if channels == 1 then
		buffer.fill(data, row + x0, ink[1], x1 - x0 + 1)
	else
		for x = x0, x1 do
			local offset = (row + x) * channels
			for channel = 0, channels - 1 do
				buffer.writeu8(data, offset + channel, ink[channel + 1])
			end
		end
	end
end

local function point(image: Image, x: number, y: number, ink: Ink)
	if x >= 0 and x < image.width and y >= 0 and y < image.height then
		local channels = image.channels
		local offset = (y * image.width + x) * channels
		for channel = 0, channels - 1 do
			buffer.writeu8(image.data, offset + channel, ink[channel + 1])
		end
	end
end

local function thinLine(image: Image, x0: number, y0: number, x1: number, y1: number, ink: Ink)
	local dx = x1 - x0
	local xs = 1
	if dx < 0 then
		dx = -dx
		xs = -1
	end
	local dy = y1 - y0
	local ys = 1
	if dy < 0 then
		dy = -dy
		ys = -1
	end
	if dx == 0 then
		for _ = 1, dy do
			point(image, x0, y0, ink)
			y0 += ys
		end
	elseif dy == 0 then
		for _ = 1, dx do
			point(image, x0, y0, ink)
			x0 += xs
		end
	elseif dx > dy then
		local n = dx
		dy += dy
		local e = dy - dx
		dx += dx
		for _ = 1, n do
			point(image, x0, y0, ink)
			if e >= 0 then
				y0 += ys
				e -= dx
			end
			e += dy
			x0 += xs
		end
	else
		local n = dy
		dx += dx
		local e = dx - dy
		dy += dy
		for _ = 1, n do
			point(image, x0, y0, ink)
			if e >= 0 then
				x0 += xs
				e -= dy
			end
			e += dx
			y0 += ys
		end
	end
end

type Edge = {
	x0: number,
	y0: number,
	xmin: number,
	ymin: number,
	xmax: number,
	ymax: number,
	dx: number,
}

local function newEdge(x0: number, y0: number, x1: number, y1: number): Edge
	local edge: Edge = {
		x0 = x0,
		y0 = y0,
		xmin = math.min(x0, x1),
		xmax = math.max(x0, x1),
		ymin = math.min(y0, y1),
		ymax = math.max(y0, y1),
		dx = 0,
	}
	if y0 ~= y1 then
		edge.dx = f32(f32(x1 - x0) / f32(y1 - y0))
	end
	return edge
end

local function edgeX(edge: Edge, y: number): number
	return f32(f32((y - edge.y0) * edge.dx) + edge.x0)
end

local function fillEdges(image: Image, edges: { Edge }, ink: Ink)
	local count = #edges
	if count == 0 then
		return
	end
	local table_: { Edge } = {}
	local ymin = image.height - 1
	local ymax = 0
	for _, edge in edges do
		if ymin > edge.ymin then
			ymin = edge.ymin
		end
		if ymax < edge.ymax then
			ymax = edge.ymax
		end
		if edge.ymin == edge.ymax then
			hline(image, edge.xmin, edge.ymin, edge.xmax, ink)
		else
			table.insert(table_, edge)
		end
	end
	if ymin < 0 then
		ymin = 0
	end
	if ymax > image.height then
		ymax = image.height
	end
	local xs: { number } = {}
	for y = ymin, ymax do
		table.clear(xs)
		local j = 0
		for i, current in table_ do
			if y >= current.ymin and y <= current.ymax then
				j += 1
				xs[j] = edgeX(current, y)
				if y == current.ymax and y < ymax then
					j += 1
					xs[j] = xs[j - 1]
				elseif (y == current.ymin or y == current.ymax) and current.dx ~= 0 then
					for k = 1, i - 1 do
						local other = table_[k]
						if (y ~= other.ymin and y ~= other.ymax) or other.dx == 0 then
							continue
						end
						if Numeric.roundHalfAway(xs[j]) == Numeric.roundHalfAway(edgeX(other, y)) then
							local offset = if y == current.ymax then -1 else 1
							local adjacent = edgeX(current, y + offset)
							if y + offset >= other.ymin and y + offset <= other.ymax then
								local adjacentOther = edgeX(other, y + offset)
								if xs[j] > f32(adjacent + 1) and xs[j] > f32(adjacentOther + 1) then
									xs[j] = f32(Numeric.roundHalfAway(math.max(adjacent, adjacentOther)) + 1)
								elseif xs[j] < f32(adjacent - 1) and xs[j] < f32(adjacentOther - 1) then
									xs[j] = f32(Numeric.roundHalfAway(math.min(adjacent, adjacentOther)) - 1)
								end
								break
							end
						end
					end
				end
			end
		end
		if j > 1 then
			table.sort(xs)
		end
		for i = 2, j, 2 do
			hline(image, Numeric.roundUpF32(xs[i - 1]), y, Numeric.roundDownF32(xs[i]), ink)
		end
	end
end

local function wideLine(image: Image, x0: number, y0: number, x1: number, y1: number, ink: Ink, width: number)
	local dx = x1 - x0
	local dy = y1 - y0
	if dx == 0 and dy == 0 then
		point(image, x0, y0, ink)
		return
	end
	local big = math.sqrt(dx * dx + dy * dy)
	local small = (width - 1) / 2.0
	local ratioMax = Numeric.roundUp(small) / big
	local ratioMin = Numeric.roundDown(small) / big
	local dxmin = Numeric.roundDown(ratioMin * dy)
	local dxmax = Numeric.roundDown(ratioMax * dy)
	local dymin = Numeric.roundDown(ratioMin * dx)
	local dymax = Numeric.roundDown(ratioMax * dx)
	local ax, ay = x0 - dxmin, y0 + dymax
	local bx, by = x1 - dxmin, y1 + dymax
	local cx, cy = x1 + dxmax, y1 - dymin
	local ex, ey = x0 + dxmax, y0 - dymin
	fillEdges(image, {
		newEdge(ax, ay, bx, by),
		newEdge(bx, by, cx, cy),
		newEdge(cx, cy, ex, ey),
		newEdge(ex, ey, ax, ay),
	}, ink)
end

local function rectangle(
	image: Image,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	ink: Ink,
	fill: boolean,
	width: number
)
	if y0 > y1 then
		y0, y1 = y1, y0
	end
	if fill then
		if y0 < 0 then
			y0 = 0
		elseif y0 >= image.height then
			return
		end
		if y1 < 0 then
			return
		elseif y1 > image.height then
			y1 = image.height
		end
		for y = y0, y1 do
			hline(image, x0, y, x1, ink)
		end
	else
		if width == 0 then
			width = 1
		end
		for i = 0, width - 1 do
			hline(image, x0, y0 + i, x1, ink)
			hline(image, x0, y1 - i, x1, ink)
			thinLine(image, x1 - i, y0 + width, x1 - i, y1 - width + 1, ink)
			thinLine(image, x0 + i, y0 + width, x0 + i, y1 - width + 1, ink)
		end
	end
end

local function polygonFill(image: Image, xy: { number }, ink: Ink)
	local count = #xy // 2
	if count <= 0 then
		return
	end
	local edges: { Edge } = {}
	local i = 0
	while i < count - 1 do
		local x0 = xy[i * 2 + 1]
		local y0 = xy[i * 2 + 2]
		local x1 = xy[i * 2 + 3]
		local y1 = xy[i * 2 + 4]
		local merged = false
		if y0 == y1 and i ~= 0 and y0 == xy[i * 2] then
			local last = edges[#edges]
			if x1 > x0 and x0 > xy[i * 2 - 1] then
				last.xmax = x1
				merged = true
			elseif x1 < x0 and x0 < xy[i * 2 - 1] then
				last.xmin = x1
				merged = true
			end
		end
		if not merged then
			table.insert(edges, newEdge(x0, y0, x1, y1))
		end
		i += 1
	end
	if xy[i * 2 + 1] ~= xy[1] or xy[i * 2 + 2] ~= xy[2] then
		table.insert(edges, newEdge(xy[i * 2 + 1], xy[i * 2 + 2], xy[1], xy[2]))
	end
	fillEdges(image, edges, ink)
end

export type Quarter = {
	a: number,
	b: number,
	cx: number,
	cy: number,
	ex: number,
	ey: number,
	a2: number,
	b2: number,
	a2b2: number,
	finished: boolean,
}

local function quarterInit(a: number, b: number): Quarter
	if a < 0 or b < 0 then
		return { a = 0, b = 0, cx = 0, cy = 0, ex = 0, ey = 0, a2 = 0, b2 = 0, a2b2 = 0, finished = true }
	end
	return {
		a = a,
		b = b,
		cx = a,
		cy = b % 2,
		ex = a % 2,
		ey = b,
		a2 = a * a,
		b2 = b * b,
		a2b2 = a * a * b * b,
		finished = false,
	}
end

local function quarterDelta(state: Quarter, x: number, y: number): number
	return math.abs(state.a2 * y * y + state.b2 * x * x - state.a2b2)
end

local function quarterNext(state: Quarter): (boolean, number, number)
	if state.finished then
		return false, 0, 0
	end
	local x, y = state.cx, state.cy
	if state.cx == state.ex and state.cy == state.ey then
		state.finished = true
	else
		local nx = state.cx
		local ny = state.cy + 2
		local delta = quarterDelta(state, nx, ny)
		if nx > 1 then
			local candidate = quarterDelta(state, state.cx - 2, state.cy + 2)
			if delta > candidate then
				nx = state.cx - 2
				ny = state.cy + 2
				delta = candidate
			end
			candidate = quarterDelta(state, state.cx - 2, state.cy)
			if delta > candidate then
				nx = state.cx - 2
				ny = state.cy
			end
		end
		state.cx = nx
		state.cy = ny
	end
	return true, x, y
end

return {
	f32 = f32,
	hline = hline,
	point = point,
	polygonFill = polygonFill,
	quarterInit = quarterInit,
	quarterNext = quarterNext,
	rectangle = rectangle,
	thinLine = thinLine,
	trunc = trunc,
	wideLine = wideLine,
}
