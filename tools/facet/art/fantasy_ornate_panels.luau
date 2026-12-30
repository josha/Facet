--!strict
local Common = require("./common")
local Raster = require("../lib/raster")

local Canvas = Raster.Canvas
local Field = Raster.Field
local Image = Raster.Image
local Numeric = Raster.Numeric

export type Image = Raster.Image
type Field = Raster.Field
export type Color = Raster.Color
type Canvas = Raster.Canvas
export type Generator = Raster.Generator
type Mask = Common.Mask

local DIRECTORY = "assets/themes/fantasy-ornate"
local SEED = 0x60D1
local rgb = Common.rgb
local times = Common.times
local scale = Field.scale

local VELVET_DEEP = rgb(26, 14, 24)
local VELVET = rgb(56, 26, 44)
local VELVET_HI = rgb(84, 40, 62)
local GOLD_SHADOW = rgb(70, 48, 16)
local GOLD_DARK = rgb(120, 88, 30)
local GOLD = rgb(178, 140, 60)
local GOLD_LIGHT = rgb(226, 196, 116)
local GOLD_HI = rgb(252, 240, 198)
local RUBY = rgb(158, 30, 44)
local RUBY_HI = rgb(238, 108, 108)
local EMERALD = rgb(30, 118, 78)
local EMERALD_HI = rgb(126, 216, 158)
local AMBER = rgb(255, 176, 62)
local AMBER_HI = rgb(255, 236, 176)
local INK = rgb(16, 10, 14)
local ICON_WHITE = rgb(240, 240, 242)

local function grad(width: number, height: number, entries: { { number | Color } }): Field
	return Field.vgrad(width, height, Common.stops(entries))
end

local function ones(width: number, height: number): Field
	return Field.new(width, height, 1, 1.0)
end

local function gild(canvas: Canvas, mask: Field, blurRadius: number, distance: number, warm: number?)
	local w, h = mask.width, mask.height
	local warmth = warm or 0.0
	local angles = Numeric.linspace(0, math.pi, h)
	local bands = table.create(h, 0)
	for y = 1, h do
		bands[y] = math.cos(angles[y]) * 0.5 + 0.5
	end
	local body = Field.generate(w, h, 3, function(_x: number, y: number, channel: number): number
		local band = bands[y + 1]
		local value = GOLD[channel] * (0.86 + 0.30 * band) + GOLD_LIGHT[channel] * (0.10 * band)
		if warmth ~= 0 then
			value = value * (1 - warmth) + GOLD_HI[channel] * warmth
		end
		return Numeric.clamp(value, 0, 1)
	end)
	Canvas.paint(canvas, body, mask)
	local high, low = Field.emboss(mask, blurRadius, distance)
	Canvas.paint(canvas, GOLD_HI, scale(high, 0.85))
	Canvas.paint(canvas, GOLD_SHADOW, scale(low, 0.80))
end

local function velvetField(random: Generator, w: number, h: number, tone: Color?, deep: Color?): Field
	local toneColor = tone or VELVET
	local deepColor = deep or VELVET_DEEP
	local n = Common.fbm(random, w, h, 5, 3, 2)
	local fine = Common.fbm(random, w, h, 6, 3, 2)
	return Field.generate(w, h, 3, function(x: number, y: number, channel: number): number
		local t = Numeric.clamp(0.42 * Field.at(n, x, y) + 0.28 * Field.at(fine, x, y) + 0.15, 0, 1)
		return deepColor[channel] * (1 - t) + toneColor[channel] * t
	end)
end

local function edgeVignette(w: number, h: number, border: number, strength: number, power: number): Field
	local distance = Common.edgeDistance(w, h)
	return Field.generate(w, h, 1, function(x: number, y: number): number
		return Numeric.clamp(1.0 - distance(x, y) / math.max(1.0, border), 0, 1) ^ power * strength
	end)
end

local function scrollPoints(
	cx: number,
	cy: number,
	a: number,
	b: number,
	t0: number,
	t1: number,
	count: number?,
	rotation: number?
): { number }
	local n = count or 90
	local rot = rotation or 0.0
	local ts = Numeric.linspace(t0, t1, n)
	local points = table.create(n * 2, 0)
	for index = 1, n do
		local r = a + b * ts[index]
		points[index * 2 - 1] = cx + r * math.cos(ts[index] + rot)
		points[index * 2] = cy + r * math.sin(ts[index] + rot)
	end
	return points
end

local function uniformCenter(c: Canvas, border: number)
	local middle = c.width // 2
	for y = 0, c.height - 1 do
		for x = border, c.width - border - 1 do
			for channel = 1, 3 do
				Field.set(c.rgb, x, y, Field.at(c.rgb, middle, y, channel), channel)
			end
			Field.set(c.alpha, x, y, Field.at(c.alpha, middle, y))
		end
	end
end

local function darken(c: Canvas, factor: number)
	c.rgb = scale(c.rgb, factor)
end

local function panelFill(random: Generator): Image
	local w, h = 128, 128
	local c = Canvas.new(w, h)
	Canvas.paint(c, velvetField(random, w, h), ones(w, h))
	Canvas.paint(c, VELVET_DEEP, edgeVignette(w, h, 32, 0.72, 1.4))
	local m = Common.mask(w, h)
	m:rring({ 9, 9, w - 10, h - 10 }, 4, 1)
	Canvas.paint(c, GOLD_DARK, scale(m:arr(), 0.55))
	return Canvas.image(c)
end

local function panelFrame(): Image
	local w, h = 160, 160
	local c = Canvas.new(w, h)
	local band = Common.mask(w, h)
	band:rring({ 2, 2, w - 3, h - 3 }, 8, 5)
	band:rring({ 10, 10, w - 11, h - 11 }, 5, 2)
	band:rring({ 15, 15, w - 16, h - 16 }, 4, 7)
	band:rring({ 26, 26, w - 27, h - 27 }, 3, 2)
	local bandMask = band:arr()
	gild(c, bandMask, 0.9, 1)

	local beads = Common.mask(w, h)
	local step, r = 10, 2.2
	for i = 0, w // step - 1 do
		local x = step / 2 + i * step
		beads:ellipse({ x - r, 18.5 - r, x + r, 18.5 + r })
		beads:ellipse({ x - r, h - 18.5 - r, x + r, h - 18.5 + r })
	end
	for i = 0, h // step - 1 do
		local y = step / 2 + i * step
		beads:ellipse({ 18.5 - r, y - r, 18.5 + r, y + r })
		beads:ellipse({ w - 18.5 - r, y - r, w - 18.5 + r, y + r })
	end
	local beadMask = Field.product(beads:arr(), bandMask)
	local high, low = Field.emboss(beadMask, 0.7, 1)
	Canvas.paint(c, GOLD_HI, scale(high, 0.9))
	Canvas.paint(c, GOLD_SHADOW, scale(low, 0.7))

	local corner = Common.mask(40, 40)
	corner:poly({ 28, 39, 39, 28, 39, 39 })
	corner:stroke({ 39, 24, 32, 28, 28, 32, 24, 39 }, 3.4)
	corner:stroke(scrollPoints(30.0, 30.0, 1.8, 1.75, 0.0, 5.9, nil, 2.2), 3.0)
	for _, spec in { { 0.60, 20.0 }, { 1.06, 16.5 }, { 0.14, 16.5 } } do
		local a, length = spec[1], spec[2]
		local x0, y0 = 30.0, 30.0
		local points: { number } = {}
		for _, t in { 0.0, 0.55, 1.0 } do
			table.insert(points, x0 - length * math.cos(a) * t)
			table.insert(points, y0 - length * math.sin(a) * t)
		end
		corner:stroke(points, 2.8)
		local ex, ey = points[5], points[6]
		corner:ellipse({ ex - 2.3, ey - 2.3, ex + 2.3, ey + 2.3 })
	end
	corner:ellipse({ 26.6, 26.6, 33.4, 33.4 })
	local topLeft = Field.flip(corner:arr(), true, true)
	local quarters: { { x: number, y: number, mask: Field } } = {
		{ x = 0, y = 0, mask = topLeft },
		{ x = w - 40, y = 0, mask = Field.flip(topLeft, true, false) },
		{ x = 0, y = h - 40, mask = Field.flip(topLeft, false, true) },
		{ x = w - 40, y = h - 40, mask = Field.flip(topLeft, true, true) },
	}
	local seat = Field.new(w, h, 1)
	for _, quarter in quarters do
		Field.maximumInto(seat, quarter.mask, quarter.x, quarter.y)
	end
	Canvas.paint(c, GOLD_SHADOW, scale(Field.blur(seat, 1.6), 0.75))
	local full = Field.new(w, h, 1)
	for _, quarter in quarters do
		Field.maximumInto(full, quarter.mask, quarter.x, quarter.y)
	end
	gild(c, full, 0.8, 1, 0.10)

	local hole = Common.mask(w, h)
	hole:rrect({ 30, 30, w - 31, h - 31 }, 4)
	local keep = Field.map(hole:arr(), function(value: number): number
		return 1.0 - value
	end)
	c.alpha = Field.product(c.alpha, keep)
	return Canvas.image(c)
end

local function cornerOrnament(): Image
	local s = 48
	local c = Canvas.new(s, s)
	local m = Common.mask(s, s)
	m:poly({ 2, 2, 44, 2, 44, 7, 9, 7, 9, 44, 2, 44 })
	m:poly({ 2, 2, 18, 2, 2, 18 })
	m:stroke({ 44, 4.5, 46, 6.5 }, 2.0)
	m:stroke({ 14, 12, 36, 12 }, 2.2)
	m:stroke({ 12, 14, 12, 36 }, 2.2)
	m:stroke(scrollPoints(35.0, 15.0, 1.0, 1.05, 0.0, 4.6, nil, 4.4), 2.0)
	m:stroke(scrollPoints(15.0, 35.0, 1.0, 1.05, 0.0, 4.6, nil, 2.9), 2.0)
	m:stroke(scrollPoints(17.5, 17.5, 1.6, 1.9, 0.0, 5.8, nil, 0.8), 3.0)
	for _, spec in { { 0.30, 20.0 }, { 0.78, 17.0 }, { 1.26, 20.0 } } do
		local a, length = spec[1], spec[2]
		local x0, y0 = 17.0, 17.0
		local points: { number } = {}
		for _, t in { 0.0, 0.55, 1.0 } do
			table.insert(points, x0 + length * math.cos(a) * t)
			table.insert(points, y0 + length * math.sin(a) * t)
		end
		m:stroke(points, 2.4)
		local ex, ey = points[5], points[6]
		m:ellipse({ ex - 2.1, ey - 2.1, ex + 2.1, ey + 2.1 })
	end
	m:ellipse({ 13.0, 13.0, 22.0, 22.0 })
	local mask = m:arr()
	Canvas.paint(c, GOLD_SHADOW, scale(Field.blur(mask, 1.8), 0.55))
	gild(c, mask, 0.8, 1, 0.12)
	local jewel = Common.mask(s, s)
	jewel:ellipse({ 14.4, 14.4, 20.6, 20.6 })
	Canvas.paint(c, RUBY, jewel:arr())
	local glint = Common.mask(s, s)
	glint:ellipse({ 15.6, 15.4, 18.4, 18.0 })
	Canvas.paint(c, RUBY_HI, scale(glint:arr(), 0.9))
	return Canvas.image(c)
end

local function edgeRail(): Image
	local w, h = 64, 24
	local c = Canvas.new(w, h)
	local body = Common.mask(w, h)
	body:rrect({ 0, 5, w - 1, h - 6 }, 3)
	local bodyMask = body:arr()
	gild(c, bodyMask, 0.8, 1)
	local rib = Common.mask(w, h)
	local period = 16
	for _, phase in { 0.0, math.pi } do
		local points: { number } = {}
		for x = 0, (w + 1) * 2 - 1 do
			local xx = x / 2.0
			table.insert(points, xx)
			table.insert(points, h / 2 + 3.1 * math.sin(2 * math.pi * xx / period + phase))
		end
		rib:stroke(points, 1.6, false)
	end
	local ribMask = Field.product(rib:arr(), bodyMask)
	local high, low = Field.emboss(ribMask, 0.6, 1)
	Canvas.paint(c, GOLD_HI, scale(high, 0.85))
	Canvas.paint(c, GOLD_SHADOW, scale(low, 0.75))
	local studs = Common.mask(w, h)
	for i = 0, w // period - 1 do
		local x = period / 2 + i * period
		studs:ellipse({ x - 2.6, h / 2 - 2.6, x + 2.6, h / 2 + 2.6 })
	end
	Canvas.paint(c, RUBY, Field.product(studs:arr(), bodyMask))
	local shine = Common.mask(w, h)
	for i = 0, w // period - 1 do
		local x = period / 2 + i * period
		shine:ellipse({ x - 1.5, h / 2 - 1.7, x + 0.2, h / 2 - 0.1 })
	end
	Canvas.paint(c, RUBY_HI, scale(shine:arr(), 0.9))
	return Canvas.image(c)
end

local function plaque(random: Generator): Image
	local w, h = 176, 56
	local c = Canvas.new(w, h)
	local outer = Common.mask(w, h)
	outer:rrect({ 2, 4, w - 3, h - 5 }, 8)
	local outerMask = outer:arr()
	Canvas.paint(c, GOLD_SHADOW, scale(Field.blur(outerMask, 2.0), 0.5))
	gild(c, outerMask, 1.1, 1)
	local face = Common.mask(w, h)
	face:rrect({ 9, 11, w - 10, h - 12 }, 5)
	local faceMask = face:arr()
	Canvas.paint(c, velvetField(random, w, h, rgb(64, 30, 50)), faceMask)
	local high, low = Field.emboss(faceMask, 1.0, 1)
	Canvas.paint(c, INK, scale(high, 0.75))
	Canvas.paint(c, GOLD_LIGHT, scale(low, 0.35))
	local rim = Common.mask(w, h)
	rim:rring({ 9, 11, w - 10, h - 12 }, 5, 1)
	Canvas.paint(c, GOLD_LIGHT, scale(rim:arr(), 0.8))
	return Canvas.image(c)
end

type ButtonStyle = { faceLow: Color, faceHigh: Color, warm: number, inset: boolean, rimGold: boolean }

local function buttonCommon(random: Generator, size: number, style: ButtonStyle): Canvas
	local w, h = size, size
	local c = Canvas.new(w, h)
	local outer = Common.mask(w, h)
	outer:rrect({ 1, 1, w - 2, h - 2 }, 7)
	gild(c, outer:arr(), 1.0, 1, style.warm)
	local step = Common.mask(w, h)
	step:rring({ 5, 5, w - 6, h - 6 }, 5, 2)
	Canvas.paint(c, if style.rimGold then GOLD_HI else GOLD_SHADOW, scale(step:arr(), 0.6))
	local face = Common.mask(w, h)
	face:rrect({ 8, 8, w - 9, h - 9 }, 4)
	local faceMask = face:arr()
	local gradient =
		grad(w, h, { { 0.0, style.faceHigh }, { 0.55, style.faceLow }, { 1.0, times(style.faceLow, 0.82) } })
	local texture = velvetField(random, w, h, rgb(70, 34, 54))
	local mixed = Field.zip(gradient, texture, function(g: number, t: number): number
		return Numeric.clamp(g * 0.72 + t * 0.28, 0, 1)
	end)
	Canvas.paint(c, mixed, faceMask)
	local high, low = Field.emboss(faceMask, 1.0, 1)
	if style.inset then
		Canvas.paint(c, INK, scale(high, 0.85))
		Canvas.paint(c, GOLD_LIGHT, scale(low, 0.30))
	else
		Canvas.paint(c, GOLD_HI, scale(high, 0.30))
		Canvas.paint(c, INK, scale(low, 0.55))
	end
	return c
end

local BUTTONS: { [string]: ButtonStyle } = {
	default = { faceLow = rgb(52, 26, 42), faceHigh = rgb(86, 44, 66), warm = 0.0, inset = false, rimGold = false },
	hover = { faceLow = rgb(78, 40, 60), faceHigh = rgb(116, 62, 88), warm = 0.26, inset = false, rimGold = true },
	pressed = { faceLow = rgb(30, 14, 25), faceHigh = rgb(44, 22, 36), warm = 0.0, inset = true, rimGold = false },
}

local function button(random: Generator, state: string): Image
	local c = buttonCommon(random, 64, BUTTONS[state])
	local w, h = 64, 64
	if state == "pressed" then
		darken(c, 0.72)
		local shade = Common.mask(w, h)
		shade:rrect({ 8, 8, w - 9, 20 }, 4)
		Canvas.paint(c, INK, scale(Field.blur(shade:arr(), 2.2), 0.45))
	end
	if state == "hover" then
		local glow = Common.mask(w, h)
		glow:rring({ 1, 1, w - 2, h - 2 }, 7, 2)
		Canvas.paint(c, GOLD_HI, scale(Field.blur(glow:arr(), 1.4), 0.55))
	end
	return Canvas.image(c)
end

local function selection(random: Generator, state: string): Image
	local w, h = 64, 64
	local c = Canvas.new(w, h)
	if state == "default" then
		local plate = Common.mask(w, h)
		plate:rrect({ 2, 2, w - 3, h - 3 }, 6)
		local plateMask = plate:arr()
		Canvas.paint(c, scale(velvetField(random, w, h, rgb(48, 24, 38)), 0.8), scale(plateMask, 0.92))
		local rim = Common.mask(w, h)
		rim:rring({ 2, 2, w - 3, h - 3 }, 6, 1)
		Canvas.paint(c, GOLD_DARK, scale(rim:arr(), 0.65))
		return Canvas.image(c)
	end
	local outer = Common.mask(w, h)
	outer:rrect({ 0, 0, w - 1, h - 1 }, 7)
	gild(c, outer:arr(), 1.0, 1, 0.28)
	local inner = Common.mask(w, h)
	inner:rring({ 4, 4, w - 5, h - 5 }, 5, 2)
	Canvas.paint(c, GOLD_HI, scale(inner:arr(), 0.8))
	local face = Common.mask(w, h)
	face:rrect({ 8, 8, w - 9, h - 9 }, 4)
	local faceMask = face:arr()
	Canvas.paint(
		c,
		grad(w, h, { { 0.0, rgb(24, 66, 52) }, { 0.5, rgb(16, 46, 38) }, { 1.0, rgb(10, 30, 26) } }),
		faceMask
	)
	local glow = Field.product(Field.blur(faceMask, 3.0), faceMask)
	Canvas.paint(c, EMERALD_HI, scale(glow, 0.22))
	local high, low = Field.emboss(faceMask, 1.0, 1)
	Canvas.paint(c, INK, scale(high, 0.6))
	Canvas.paint(c, EMERALD_HI, scale(low, 0.35))
	for _, centre in { { 8, 8 }, { w - 9, 8 }, { 8, h - 9 }, { w - 9, h - 9 } } do
		local cx, cy = centre[1], centre[2]
		local gem = Common.mask(w, h)
		gem:ellipse({ cx - 4.2, cy - 4.2, cx + 4.2, cy + 4.2 })
		gild(c, gem:arr(), 0.6, 1, 0.5)
		local stone = Common.mask(w, h)
		stone:ellipse({ cx - 2.8, cy - 2.8, cx + 2.8, cy + 2.8 })
		Canvas.paint(c, RUBY, stone:arr())
		local glint = Common.mask(w, h)
		glint:ellipse({ cx - 1.9, cy - 1.9, cx - 0.1, cy - 0.3 })
		Canvas.paint(c, RUBY_HI, scale(glint:arr(), 0.95))
	end
	return Canvas.image(c)
end

local function fieldPlate(): Image
	local w, h = 64, 64
	local c = Canvas.new(w, h)
	local outer = Common.mask(w, h)
	outer:rrect({ 1, 1, w - 2, h - 2 }, 6)
	gild(c, outer:arr(), 1.0, 1)
	local well = Common.mask(w, h)
	well:rrect({ 6, 6, w - 7, h - 7 }, 4)
	local wellMask = well:arr()
	Canvas.paint(
		c,
		grad(w, h, { { 0.0, rgb(18, 12, 16) }, { 0.45, rgb(30, 20, 28) }, { 1.0, rgb(38, 26, 34) } }),
		wellMask
	)
	local high, low = Field.emboss(wellMask, 1.4, 2)
	Canvas.paint(c, INK, scale(high, 0.95))
	Canvas.paint(c, GOLD_LIGHT, scale(low, 0.28))
	local rim = Common.mask(w, h)
	rim:rring({ 6, 6, w - 7, h - 7 }, 4, 1)
	Canvas.paint(c, GOLD_DARK, scale(rim:arr(), 0.7))
	return Canvas.image(c)
end

return {
	AMBER = AMBER,
	AMBER_HI = AMBER_HI,
	Canvas = Canvas,
	DIRECTORY = DIRECTORY,
	EMERALD = EMERALD,
	EMERALD_HI = EMERALD_HI,
	Field = Field,
	GOLD_DARK = GOLD_DARK,
	GOLD_HI = GOLD_HI,
	GOLD_LIGHT = GOLD_LIGHT,
	GOLD_SHADOW = GOLD_SHADOW,
	ICON_WHITE = ICON_WHITE,
	INK = INK,
	Image = Image,
	Numeric = Numeric,
	RUBY = RUBY,
	RUBY_HI = RUBY_HI,
	SEED = SEED,
	VELVET_HI = VELVET_HI,
	button = button,
	cornerOrnament = cornerOrnament,
	darken = darken,
	edgeRail = edgeRail,
	fieldPlate = fieldPlate,
	gild = gild,
	grad = grad,
	ones = ones,
	panelFill = panelFill,
	panelFrame = panelFrame,
	plaque = plaque,
	rgb = rgb,
	scale = scale,
	scrollPoints = scrollPoints,
	selection = selection,
	uniformCenter = uniformCenter,
	velvetField = velvetField,
}
