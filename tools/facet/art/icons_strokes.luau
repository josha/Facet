--!strict
local Raster = require("../lib/raster")

local Draw = Raster.Draw
local Image = Raster.Image
local Numeric = Raster.Numeric
local Resample = Raster.Resample

export type Image = Raster.Image

local SIZE = 128
local SS = 8
local INK = { 240, 240, 242, 255 }
local CLEAR = { 0, 0, 0, 0 }
local STROKE = 13
local DIRECTORY = "assets/icons"

local function canvas(): Image
	return Image.new(SIZE * SS, SIZE * SS, 4)
end

local function dot(image: Image, x: number, y: number, r: number, ink: { number }?)
	local cx, cy, cr = x * SS, y * SS, r * SS
	Draw.ellipse(image, { cx - cr, cy - cr, cx + cr, cy + cr }, ink or INK)
end

local function stroke(image: Image, points: { number }, width: number?)
	local w = width or STROKE
	local scaled = table.create(#points, 0)
	for index, value in points do
		scaled[index] = value * SS
	end
	Draw.line(image, scaled, INK, Numeric.trunc(w * SS))
	for index = 1, #points, 2 do
		dot(image, points[index], points[index + 1], w / 2)
	end
end

local function poly(image: Image, points: { number }, ink: { number }?)
	local scaled = table.create(#points, 0)
	for index, value in points do
		scaled[index] = value * SS
	end
	Draw.polygon(image, scaled, ink or INK)
end

local function ring(image: Image, cx: number, cy: number, r: number, width: number?)
	local w = width or STROKE
	Draw.ellipse(image, { (cx - r) * SS, (cy - r) * SS, (cx + r) * SS, (cy + r) * SS }, nil, INK, Numeric.trunc(w * SS))
end

local function outlineBox(image: Image, box: { number }, radius: number, width: number)
	Draw.roundedRectangle(
		image,
		{ box[1] * SS, box[2] * SS, box[3] * SS, box[4] * SS },
		radius * SS,
		nil,
		INK,
		width * SS
	)
end

local function solidBox(image: Image, box: { number }, radius: number, ink: { number }?)
	Draw.roundedRectangle(image, { box[1] * SS, box[2] * SS, box[3] * SS, box[4] * SS }, radius * SS, ink or INK)
end

local function arc(image: Image, cx: number, cy: number, r: number, from: number, to: number, width: number?)
	local w = width or STROKE
	local outer = r + w / 2
	Draw.arc(
		image,
		{ (cx - outer) * SS, (cy - outer) * SS, (cx + outer) * SS, (cy + outer) * SS },
		from,
		to,
		INK,
		Numeric.trunc(w * SS)
	)
	for _, angle in { from, to } do
		local radians = math.rad(angle)
		dot(image, cx + math.cos(radians) * r, cy + math.sin(radians) * r, w / 2)
	end
end

local CHEVRONS: { [string]: { number } } = {
	left = { 80, 26, 46, 64, 80, 102 },
	right = { 48, 26, 82, 64, 48, 102 },
	up = { 26, 80, 64, 46, 102, 80 },
	down = { 26, 48, 64, 82, 102, 48 },
}

local function chevron(direction: string): () -> Image
	return function(): Image
		local image = canvas()
		stroke(image, CHEVRONS[direction])
		return image
	end
end

local function check(): Image
	local image = canvas()
	stroke(image, { 28, 68, 52, 92, 100, 38 })
	return image
end

local function thumbUp(): Image
	local image = canvas()
	Draw.roundedRectangle(image, { 14 * SS, 58 * SS, 34 * SS, 110 * SS }, 6 * SS, INK)
	Draw.roundedRectangle(image, { 40 * SS, 56 * SS, 112 * SS, 110 * SS }, 14 * SS, INK)
	for _, gy in { 70, 83, 96 } do
		Draw.rectangle(image, { 80 * SS, (gy - 2.5) * SS, 112 * SS, (gy + 2.5) * SS }, CLEAR)
	end
	stroke(image, { 58, 64, 67, 32 }, 26)
	return image
end

return {
	CLEAR = CLEAR,
	DIRECTORY = DIRECTORY,
	Draw = Draw,
	INK = INK,
	Image = Image,
	Resample = Resample,
	SIZE = SIZE,
	SS = SS,
	STROKE = STROKE,
	arc = arc,
	canvas = canvas,
	check = check,
	chevron = chevron,
	dot = dot,
	outlineBox = outlineBox,
	poly = poly,
	ring = ring,
	solidBox = solidBox,
	stroke = stroke,
	thumbUp = thumbUp,
}
