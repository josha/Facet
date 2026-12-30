--!strict
local Numeric = require("./numeric")
local Draw = {}
local Polygons = require("./draw_polygons")
local Ellipses = require("./draw_ellipses")
type Image = Polygons.Image
export type Ink = Polygons.Ink

local trunc = Polygons.trunc
local point = Polygons.point
local thinLine = Polygons.thinLine
local wideLine = Polygons.wideLine
local rectangle = Polygons.rectangle
local polygonFill = Polygons.polygonFill
local ellipse = Ellipses.ellipse
local arc = Ellipses.arc
local pieslice = Ellipses.pieslice

export type Box = { number }

local function box(xy: Box): (number, number, number, number)
	return trunc(xy[1]), trunc(xy[2]), trunc(xy[3]), trunc(xy[4])
end

local function distinct(outline: Ink, fill: Ink?): boolean
	if fill == nil then
		return true
	end
	if #outline ~= #fill then
		return true
	end
	for index, value in outline do
		if fill[index] ~= value then
			return true
		end
	end
	return false
end

function Draw.rectangle(image: Image, xy: Box, fill: Ink?, outline: Ink?, width: number?)
	local x0, y0, x1, y1 = box(xy)
	if fill ~= nil then
		rectangle(image, x0, y0, x1, y1, fill, true, 0)
	end
	local strokeWidth = width or 1
	if outline ~= nil and strokeWidth ~= 0 and distinct(outline, fill) then
		rectangle(image, x0, y0, x1, y1, outline, false, strokeWidth)
	end
end

function Draw.ellipse(image: Image, xy: Box, fill: Ink?, outline: Ink?, width: number?)
	local x0, y0, x1, y1 = box(xy)
	if fill ~= nil then
		ellipse(image, x0, y0, x1, y1, fill, true, 1)
	end
	local strokeWidth = width or 1
	if outline ~= nil and strokeWidth ~= 0 and distinct(outline, fill) then
		ellipse(image, x0, y0, x1, y1, outline, false, strokeWidth)
	end
end

function Draw.pieslice(image: Image, xy: Box, startAngle: number, endAngle: number, fill: Ink)
	local x0, y0, x1, y1 = box(xy)
	pieslice(image, x0, y0, x1, y1, startAngle, endAngle, fill)
end

function Draw.arc(image: Image, xy: Box, startAngle: number, endAngle: number, ink: Ink, width: number?)
	local strokeWidth = width or 1
	if strokeWidth ~= 0 then
		local x0, y0, x1, y1 = box(xy)
		arc(image, x0, y0, x1, y1, startAngle, endAngle, ink, strokeWidth)
	end
end

function Draw.polygon(image: Image, xy: { number }, fill: Ink)
	local points = table.create(#xy, 0)
	for index, value in xy do
		points[index] = trunc(value)
	end
	polygonFill(image, points, fill)
end

local function drawLines(image: Image, xy: { number }, ink: Ink, width: number)
	local count = #xy // 2
	if width == 1 then
		local lastX: number? = nil
		local lastY: number? = nil
		for index = 0, count - 2 do
			local x0 = trunc(xy[index * 2 + 1])
			local y0 = trunc(xy[index * 2 + 2])
			local x1 = trunc(xy[index * 2 + 3])
			local y1 = trunc(xy[index * 2 + 4])
			thinLine(image, x0, y0, x1, y1, ink)
			lastX, lastY = x1, y1
		end
		if lastX ~= nil and lastY ~= nil then
			point(image, lastX, lastY, ink)
		end
	else
		for index = 0, count - 2 do
			wideLine(
				image,
				trunc(xy[index * 2 + 1]),
				trunc(xy[index * 2 + 2]),
				trunc(xy[index * 2 + 3]),
				trunc(xy[index * 2 + 4]),
				ink,
				width
			)
		end
	end
end

local RADIANS = math.pi / 180.0
local DEGREES = 180.0 / math.pi

function Draw.line(image: Image, xy: { number }, ink: Ink, width: number?, joint: "curve"?)
	local strokeWidth = width or 1
	if strokeWidth == 0 then
		return
	end
	drawLines(image, xy, ink, strokeWidth)
	if joint ~= "curve" or strokeWidth <= 4 then
		return
	end
	local count = #xy // 2
	for index = 1, count - 2 do
		local px, py = xy[index * 2 + 1], xy[index * 2 + 2]
		local ax, ay = xy[index * 2 - 1], xy[index * 2]
		local bx, by = xy[index * 2 + 3], xy[index * 2 + 4]
		local angle0 = Numeric.floorMod(math.atan2(px - ax, ay - py) * DEGREES, 360)
		local angle1 = Numeric.floorMod(math.atan2(bx - px, py - by) * DEGREES, 360)
		if angle0 == angle1 then
			continue
		end
		local flipped = (angle1 > angle0 and angle1 - 180 > angle0) or (angle1 < angle0 and angle1 + 180 > angle0)
		local half = strokeWidth / 2
		local coords = { px - half + 1, py - half + 1, px + half - 1, py + half - 1 }
		local start, stop
		if flipped then
			start, stop = angle1 + 90, angle0 + 90
		else
			start, stop = angle0 - 90, angle1 - 90
		end
		Draw.pieslice(image, coords, start - 90, stop - 90, ink)
		if strokeWidth > 8 then
			local distance = strokeWidth / 2 - 1
			local function at(angle: number): (number, number)
				local turned = angle - 90
				local ox = distance * math.cos(turned * RADIANS)
				local oy = distance * math.sin(turned * RADIANS)
				return px + (if ox > 0 then math.floor(ox) else math.ceil(ox)),
					py + (if oy > 0 then math.floor(oy) else math.ceil(oy))
			end
			local gx0, gy0, gx1, gy1
			if flipped then
				gx0, gy0 = at(angle0 + 90)
				gx1, gy1 = at(angle1 + 90)
			else
				gx0, gy0 = at(angle0 - 90)
				gx1, gy1 = at(angle1 - 90)
			end
			Draw.line(image, { gx0, gy0, px, py, gx1, gy1 }, ink, 3)
		end
	end
end

local function pyRound(value: number): number
	return Numeric.roundHalfEven(value)
end

function Draw.roundedRectangle(image: Image, xy: Box, radius: number, fill: Ink?, outline: Ink?, width: number?)
	local strokeWidth = width or 1
	local fx0, fy0, fx1, fy1 = xy[1], xy[2], xy[3], xy[4]
	local d = math.min(fx1 - fx0, fy1 - fy0, radius * 2)
	local x0 = pyRound(fx0)
	local y0 = pyRound(fy0)
	local x1 = pyRound(fx1)
	local y1 = pyRound(fy1)
	local fullX = d >= x1 - x0 - 1
	if fullX then
		d = x1 - x0
	end
	local fullY = d >= y1 - y0 - 1
	if fullY then
		d = y1 - y0
	end
	if fullX and fullY then
		Draw.ellipse(image, xy, fill, outline, strokeWidth)
		return
	end
	if d == 0 then
		Draw.rectangle(image, xy, fill, outline, strokeWidth)
		return
	end
	local r = trunc(d // 2)
	local function corners(callback: (Box, number, number) -> ())
		if fullX then
			callback({ x0, y0, x0 + d, y0 + d }, 180, 360)
			callback({ x0, y1 - d, x0 + d, y1 }, 0, 180)
		elseif fullY then
			callback({ x0, y0, x0 + d, y0 + d }, 90, 270)
			callback({ x1 - d, y0, x1, y0 + d }, 270, 90)
		else
			callback({ x0, y0, x0 + d, y0 + d }, 180, 270)
			callback({ x1 - d, y0, x1, y0 + d }, 270, 360)
			callback({ x1 - d, y1 - d, x1, y1 }, 0, 90)
			callback({ x0, y1 - d, x0 + d, y1 }, 90, 180)
		end
	end
	if fill ~= nil then
		corners(function(part: Box, startAngle: number, endAngle: number)
			Draw.pieslice(image, part, startAngle, endAngle, fill)
		end)
		if fullX then
			rectangle(image, x0, y0 + r + 1, x1, y1 - r - 1, fill, true, 0)
		elseif x1 - r - 1 >= x0 + r + 1 then
			rectangle(image, x0 + r + 1, y0, x1 - r - 1, y1, fill, true, 0)
		end
		if not fullX and not fullY then
			rectangle(image, x0, y0 + r + 1, x0 + r, y1 - r - 1, fill, true, 0)
			rectangle(image, x1 - r, y0 + r + 1, x1, y1 - r - 1, fill, true, 0)
		end
	end
	if outline ~= nil and strokeWidth ~= 0 and distinct(outline, fill) then
		corners(function(part: Box, startAngle: number, endAngle: number)
			Draw.arc(image, part, startAngle, endAngle, outline, strokeWidth)
		end)
		if not fullX then
			rectangle(image, x0 + r + 1, y0, x1 - r - 1, y0 + strokeWidth - 1, outline, true, 0)
			rectangle(image, x0 + r + 1, y1 - strokeWidth + 1, x1 - r - 1, y1, outline, true, 0)
		end
		if not fullY then
			rectangle(image, x0, y0 + r + 1, x0 + strokeWidth - 1, y1 - r - 1, outline, true, 0)
			rectangle(image, x1 - strokeWidth + 1, y0 + r + 1, x1, y1 - r - 1, outline, true, 0)
		end
	end
end

return table.freeze(Draw)
