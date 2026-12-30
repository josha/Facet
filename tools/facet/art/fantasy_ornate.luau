--!strict
local Common = require("./common")
local Raster = require("../lib/raster")
local Panels = require("./fantasy_ornate_panels")
type Image = Panels.Image
type Color = Panels.Color
type Generator = Panels.Generator

local Canvas = Panels.Canvas
local Field = Panels.Field
local Image = Panels.Image
local Numeric = Panels.Numeric
local DIRECTORY = Panels.DIRECTORY
local SEED = Panels.SEED
local rgb = Panels.rgb
local scale = Panels.scale
local VELVET_HI = Panels.VELVET_HI
local GOLD_SHADOW = Panels.GOLD_SHADOW
local GOLD_DARK = Panels.GOLD_DARK
local GOLD_LIGHT = Panels.GOLD_LIGHT
local GOLD_HI = Panels.GOLD_HI
local RUBY = Panels.RUBY
local RUBY_HI = Panels.RUBY_HI
local EMERALD = Panels.EMERALD
local EMERALD_HI = Panels.EMERALD_HI
local AMBER = Panels.AMBER
local AMBER_HI = Panels.AMBER_HI
local INK = Panels.INK
local ICON_WHITE = Panels.ICON_WHITE
local grad = Panels.grad
local ones = Panels.ones
local gild = Panels.gild
local velvetField = Panels.velvetField
local scrollPoints = Panels.scrollPoints
local uniformCenter = Panels.uniformCenter
local darken = Panels.darken
local panelFill = Panels.panelFill
local panelFrame = Panels.panelFrame
local cornerOrnament = Panels.cornerOrnament
local edgeRail = Panels.edgeRail
local plaque = Panels.plaque
local button = Panels.button
local selection = Panels.selection
local fieldPlate = Panels.fieldPlate

local function barTrack(): Image
	local w, h = 96, 28
	local c = Canvas.new(w, h)
	local outer = Common.mask(w, h)
	outer:rrect({ 0, 1, w - 1, h - 2 }, 9)
	gild(c, outer:arr(), 1.0, 1)
	local groove = Common.mask(w, h)
	groove:rrect({ 5, 6, w - 6, h - 7 }, 5)
	local grooveMask = groove:arr()
	Canvas.paint(
		c,
		grad(w, h, { { 0.0, rgb(14, 8, 12) }, { 0.6, rgb(26, 16, 24) }, { 1.0, rgb(34, 22, 30) } }),
		grooveMask
	)
	local high, low = Field.emboss(grooveMask, 1.3, 2)
	Canvas.paint(c, INK, scale(high, 0.95))
	Canvas.paint(c, GOLD_LIGHT, scale(low, 0.30))
	local rim = Common.mask(w, h)
	rim:rring({ 5, 6, w - 6, h - 7 }, 5, 1)
	Canvas.paint(c, GOLD_DARK, scale(rim:arr(), 0.8))
	return Canvas.image(c)
end

local function barFill(): Image
	local w, h = 96, 20
	local c = Canvas.new(w, h)
	local body = Common.mask(w, h)
	body:rrect({ 0, 0, w - 1, h - 1 }, 6)
	local bodyMask = body:arr()
	Canvas.paint(
		c,
		grad(w, h, {
			{ 0.00, rgb(255, 226, 150) },
			{ 0.22, AMBER },
			{ 0.55, rgb(226, 122, 26) },
			{ 0.80, rgb(168, 66, 16) },
			{ 1.00, rgb(120, 40, 12) },
		}),
		bodyMask
	)
	local gloss = Common.mask(w, h)
	gloss:rrect({ 0, 2, w - 1, 6 }, 2)
	Canvas.paint(c, AMBER_HI, scale(Field.product(Field.blur(gloss:arr(), 1.2), bodyMask), 0.55))
	local ring = Common.mask(w, h)
	ring:rring({ 0, 0, w - 1, h - 1 }, 6, 1)
	Canvas.paint(c, rgb(255, 246, 214), scale(ring:arr(), 0.45))
	uniformCenter(c, 8)
	return Canvas.image(c)
end

local function barCap(side: string): Image
	local w, h = 28, 36
	local c = Canvas.new(w, h)
	local m = Common.mask(w, h)
	m:poly({ 3, 18, 11, 3, 24, 8, 24, 28, 11, 33 })
	m:ellipse({ 12, 11, 26, 25 })
	m:stroke(scrollPoints(9, 18, 1.0, 1.1, 0.0, 4.2, nil, 1.6), 2.4)
	local mask = m:arr()
	Canvas.paint(c, GOLD_SHADOW, scale(Field.blur(mask, 1.8), 0.5))
	gild(c, mask, 0.9, 1, 0.2)
	local jewel = Common.mask(w, h)
	jewel:ellipse({ 15, 14, 23, 22 })
	Canvas.paint(c, RUBY, jewel:arr())
	local glint = Common.mask(w, h)
	glint:ellipse({ 16.2, 15.2, 19.4, 18.0 })
	Canvas.paint(c, RUBY_HI, scale(glint:arr(), 0.9))
	local image = Canvas.image(c)
	return if side == "start" then image else Image.flipLeftRight(image)
end

local function barCenter(): Image
	local w, h = 36, 28
	local c = Canvas.new(w, h)
	local m = Common.mask(w, h)
	m:poly({ 4, 22, 6, 8, 12, 15, 18, 4, 24, 15, 30, 8, 32, 22 })
	m:rect({ 4, 20, 32, 25 })
	local mask = m:arr()
	Canvas.paint(c, GOLD_SHADOW, scale(Field.blur(mask, 1.8), 0.5))
	gild(c, mask, 0.8, 1, 0.22)
	local gems: { { x: number, y: number, color: Color } } = {
		{ x = 6.5, y = 8.5, color = EMERALD },
		{ x = 18, y = 5.5, color = RUBY },
		{ x = 29.5, y = 8.5, color = EMERALD },
	}
	for _, gem in gems do
		local g = Common.mask(w, h)
		g:ellipse({ gem.x - 2.3, gem.y - 2.3, gem.x + 2.3, gem.y + 2.3 })
		Canvas.paint(c, gem.color, g:arr())
	end
	local band = Common.mask(w, h)
	band:rect({ 5, 21.5, 31, 23.5 })
	Canvas.paint(c, RUBY, scale(band:arr(), 0.75))
	return Canvas.image(c)
end

local function toggleTrack(state: string): Image
	local w, h = 72, 32
	local c = Canvas.new(w, h)
	local on = state == "on"
	local outer = Common.mask(w, h)
	outer:rrect({ 0, 1, w - 1, h - 2 }, 12)
	gild(c, outer:arr(), 1.0, 1, if on then 0.25 else 0.0)
	local channel = Common.mask(w, h)
	channel:rrect({ 4, 5, w - 5, h - 6 }, 9)
	local channelMask = channel:arr()
	if on then
		Canvas.paint(
			c,
			grad(w, h, { { 0.0, rgb(70, 178, 122) }, { 0.5, EMERALD }, { 1.0, rgb(14, 66, 46) } }),
			channelMask
		)
		Canvas.paint(c, EMERALD_HI, scale(Field.product(Field.blur(channelMask, 3.0), channelMask), 0.25))
	else
		Canvas.paint(
			c,
			grad(w, h, { { 0.0, rgb(20, 14, 20) }, { 0.5, rgb(34, 24, 32) }, { 1.0, rgb(46, 34, 42) } }),
			channelMask
		)
	end
	local high, low = Field.emboss(channelMask, 1.3, 2)
	Canvas.paint(c, INK, scale(high, if on then 0.7 else 0.95))
	Canvas.paint(c, GOLD_LIGHT, scale(low, 0.30))
	local rim = Common.mask(w, h)
	rim:rring({ 4, 5, w - 5, h - 6 }, 9, 1)
	Canvas.paint(c, if on then GOLD_LIGHT else GOLD_DARK, scale(rim:arr(), 0.75))
	return Canvas.image(c)
end

local function toggleKnob(state: string): Image
	local s = 28
	local c = Canvas.new(s, s)
	local default = state == "default"
	local ring = Common.mask(s, s)
	ring:ellipse({ 1, 1, s - 2, s - 2 })
	local ringMask = ring:arr()
	Canvas.paint(c, GOLD_SHADOW, scale(Field.blur(ringMask, 1.8), 0.55))
	gild(c, ringMask, 0.9, 1, if default then 0.3 else 0.0)
	local jewel = Common.mask(s, s)
	jewel:ellipse({ 6, 6, s - 7, s - 7 })
	local jewelMask = jewel:arr()
	local gradient = grad(s, s, { { 0.0, rgb(214, 74, 92) }, { 0.45, RUBY }, { 1.0, rgb(84, 14, 28) } })
	Canvas.paint(c, if default then gradient else scale(gradient, 0.62), jewelMask)
	local glint = Common.mask(s, s)
	glint:ellipse({ 9, 8.5, 14, 12.5 })
	Canvas.paint(c, RUBY_HI, scale(glint:arr(), if default then 0.95 else 0.45))
	if state == "pressed" then
		darken(c, 0.78)
		local shade = Common.mask(s, s)
		shade:ellipse({ 5, 5, s - 6, s - 6 })
		Canvas.paint(c, INK, scale(Field.blur(shade:arr(), 1.6), 0.28))
	end
	return Canvas.image(c)
end

local function stepperPlate(state: string): Image
	local w, h = 40, 40
	local c = Canvas.new(w, h)
	local outer = Common.mask(w, h)
	outer:rrect({ 1, 1, w - 2, h - 2 }, 6)
	gild(c, outer:arr(), 0.9, 1, if state == "default" then 0.15 else 0.0)
	local face = Common.mask(w, h)
	face:rrect({ 6, 6, w - 7, h - 7 }, 3)
	local faceMask = face:arr()
	if state == "default" then
		Canvas.paint(c, grad(w, h, { { 0.0, rgb(84, 42, 64) }, { 1.0, rgb(46, 22, 38) } }), faceMask)
		local high, low = Field.emboss(faceMask, 1.0, 1)
		Canvas.paint(c, GOLD_HI, scale(high, 0.28))
		Canvas.paint(c, INK, scale(low, 0.5))
	else
		Canvas.paint(c, grad(w, h, { { 0.0, rgb(26, 12, 22) }, { 1.0, rgb(42, 20, 34) } }), faceMask)
		local high, low = Field.emboss(faceMask, 1.2, 2)
		Canvas.paint(c, INK, scale(high, 0.9))
		Canvas.paint(c, GOLD_LIGHT, scale(low, 0.3))
		darken(c, 0.8)
	end
	return Canvas.image(c)
end

local function icon(name: string): Image
	local s = 32
	local m = Common.mask(s, s)
	local c = Canvas.new(s, s)
	if name == "chevron_right" then
		m:stroke({ 12, 7, 21, 16, 12, 25 }, 3.6)
	elseif name == "chevron_down" then
		m:stroke({ 7, 12, 16, 21, 25, 12 }, 3.6)
	elseif name == "plus" then
		m:rrect({ 14.2, 6, 17.8, 26 }, 1.6)
		m:rrect({ 6, 14.2, 26, 17.8 }, 1.6)
	elseif name == "minus" then
		m:rrect({ 6, 14.2, 26, 17.8 }, 1.6)
	elseif name == "check" then
		m:stroke({ 7, 17, 13.5, 23.5, 25, 9 }, 3.8)
	elseif name == "cross" then
		m:stroke({ 9, 9, 23, 23 }, 3.6)
		m:stroke({ 23, 9, 9, 23 }, 3.6)
	elseif name == "gear" then
		local cx, cy = 16.0, 16.0
		local outerRadius, innerRadius = 14.2, 10.2
		local count = 8
		local span = 2 * math.pi / count
		local points: { number } = {}
		for i = 0, count - 1 do
			local a0 = i * span - math.pi / 2
			for _, spec in
				{ { outerRadius, -0.20 }, { outerRadius, 0.20 }, { innerRadius, 0.30 }, { innerRadius, 0.70 } }
			do
				local radius, offset = spec[1], spec[2]
				local angle = if offset < 0 then a0 - span * 0.20 else a0 + span * offset
				table.insert(points, cx + radius * math.cos(angle))
				table.insert(points, cy + radius * math.sin(angle))
			end
		end
		m:poly(points)
		m:ellipse({ cx - 10.2, cy - 10.2, cx + 10.2, cy + 10.2 })
		local hole = Common.mask(s, s)
		hole:ellipse({ cx - 4.6, cy - 4.6, cx + 4.6, cy + 4.6 })
		Canvas.paint(c, ICON_WHITE, Field.difference(m:arr(), hole:arr()))
		return Canvas.image(c)
	else
		error(name, 2)
	end
	Canvas.paint(c, ICON_WHITE, m:arr())
	return Canvas.image(c)
end

local function velvetTile(random: Generator): Image
	local w, h = 64, 64
	local c = Canvas.new(w, h)
	local base = velvetField(random, w, h)
	local ax = Numeric.linspace(0, 2 * math.pi, w, false)
	local ay = Numeric.linspace(0, 2 * math.pi, h, false)
	for index = 1, w do
		ax[index] = math.cos(ax[index]) * 0.5 + 0.5
	end
	for index = 1, h do
		ay[index] = math.cos(ay[index]) * 0.5 + 0.5
	end
	local rolled = Field.roll(base, w // 2, h // 2)
	local blended = Field.generate(w, h, 3, function(x: number, y: number, channel: number): number
		local weight = ax[x + 1] * ay[y + 1]
		local value = Field.at(base, x, y, channel) * weight + Field.at(rolled, x, y, channel) * (1 - weight)
		return Numeric.clamp(value, 0, 1)
	end)
	Canvas.paint(c, blended, ones(w, h))
	local motif = Common.mask(w, h)
	local offsets = {
		{ 0, 0 },
		{ w, 0 },
		{ 0, h },
		{ w, h },
		{ w // 2, h // 2 },
		{ -w // 2, h // 2 },
		{ w // 2, -h // 2 },
		{ 3 * w // 2, h // 2 },
		{ w // 2, 3 * h // 2 },
	}
	for _, offset in offsets do
		local ox, oy = offset[1], offset[2]
		motif:poly({ ox, oy - 11, ox + 7, oy, ox, oy + 11, ox - 7, oy })
		motif:stroke(scrollPoints(ox, oy, 1.0, 1.0, 0.0, 3.4), 1.4)
	end
	Canvas.paint(c, VELVET_HI, scale(motif:arr(), 0.42))
	return Canvas.image(c)
end

local FantasyOrnate = {}

FantasyOrnate.name = "fantasy-ornate"
FantasyOrnate.summary = "fantasy-ornate theme package art"

function FantasyOrnate.generate(): { Common.Output }
	local function r(key: number): Generator
		return Raster.Random.new(SEED + key)
	end
	local items: { Common.Item } = {}
	local function add(name: string, image: Image, border: number?, previews: { { number } }?)
		table.insert(items, { name = name, image = image, border = border, previews = previews })
	end
	add("ornate_panel_fill.png", panelFill(r(1)), 32, { { 180, 110 }, { 320, 200 }, { 460, 130 } })
	add("ornate_panel_frame.png", panelFrame(), 40, { { 180, 140 }, { 330, 210 }, { 470, 150 } })
	local joined = Common.nineSlice(panelFill(r(1)), 32, 160, 160)
	Image.alphaComposite(joined, panelFrame())
	add("ornate_panel_tail.png", Common.panelTail(joined, 32, 12, 8))
	local topLeft = cornerOrnament()
	add("ornate_corner_tl.png", topLeft)
	add("ornate_corner_tr.png", Image.flipLeftRight(topLeft))
	add("ornate_corner_bl.png", Image.flipTopBottom(topLeft))
	add("ornate_corner_br.png", Image.rotate180(topLeft))
	add("ornate_edge_rail.png", edgeRail())
	add("ornate_plaque.png", plaque(r(5)), 20, { { 140, 56 }, { 240, 56 }, { 380, 56 } })
	for index, state in { "default", "hover", "pressed" } do
		add(`ornate_button_{state}.png`, button(r(9 + index), state), 16, { { 140, 44 } })
	end
	for index, state in { "default", "selected" } do
		add(`ornate_selection_{state}.png`, selection(r(19 + index), state), 16, { { 200, 44 } })
	end
	add("ornate_field.png", fieldPlate(), 16, { { 160, 44 }, { 280, 44 }, { 160, 64 } })
	add("ornate_bar_track.png", barTrack(), 12, { { 120, 28 }, { 240, 28 }, { 360, 28 } })
	add("ornate_bar_fill.png", barFill(), 8, { { 40, 20 }, { 140, 20 }, { 300, 20 } })
	add("ornate_bar_cap_start.png", barCap("start"))
	add("ornate_bar_cap_end.png", barCap("end"))
	add("ornate_bar_center.png", barCenter())
	for _, state in { "off", "on" } do
		add(`ornate_toggle_track_{state}.png`, toggleTrack(state), 14, { { 72, 32 }, { 96, 32 } })
	end
	for _, state in { "default", "pressed" } do
		add(`ornate_toggle_knob_{state}.png`, toggleKnob(state))
	end
	for _, state in { "default", "pressed" } do
		add(`ornate_stepper_plate_{state}.png`, stepperPlate(state), 12, { { 40, 40 }, { 64, 40 } })
	end
	add("ornate_velvet_tile.png", velvetTile(r(70)))
	local iconNames = { "chevron_right", "chevron_down", "plus", "minus", "check", "cross", "gear" }
	for _, name in iconNames do
		add(`ornate_icon_{name}.png`, icon(name))
	end
	local outputs, by = Common.outputs(DIRECTORY, items)

	local sheet = Common.sheet("fantasy-ornate — nine-slice stretch test + whole-image assets")
	local function row(label: string, names: { string }, sizes: { { number } }?)
		sheet:add(label, Common.stretch(by, names, sizes))
	end
	row("panel fill  (128x128 b32) stretched 180x110 / 320x200 / 460x130", { "ornate_panel_fill.png" })
	row("panel frame (160x160 b40) stretched — corners must stay crisp", { "ornate_panel_frame.png" })
	row(
		"corner ornaments tl / tr / bl / br (48x48 whole)",
		{ "ornate_corner_tl.png", "ornate_corner_tr.png", "ornate_corner_bl.png", "ornate_corner_br.png" }
	)
	local rail = by["ornate_edge_rail.png"].image
	local tiled = Image.new(384, 24, 4)
	for i = 0, 5 do
		Image.alphaComposite(tiled, rail, i * 64, 0)
	end
	sheet:add("edge rail 64x24 — TILED x6 (tile-only asset, period 64; seam must be invisible)", { tiled })
	row("plaque (176x56 b20) stretched — blank board, text is a live sub-slot", { "ornate_plaque.png" })
	row(
		"button default / hover / pressed @140x44 (same insets, different art)",
		{ "ornate_button_default.png", "ornate_button_hover.png", "ornate_button_pressed.png" }
	)
	row(
		"button default @ 80x44 / 240x44 / 140x88 — slice stress",
		{ "ornate_button_default.png" },
		{ { 80, 44 }, { 240, 44 }, { 140, 88 } }
	)
	row(
		"selection default / selected @200x44 — 'selected' is a new construction",
		{ "ornate_selection_default.png", "ornate_selection_selected.png" }
	)
	row("field (64x64 b16) stretched", { "ornate_field.png" })
	row("bar track (96x28 b12) stretched", { "ornate_bar_track.png" })
	row("bar fill (96x20 b8) stretched 40 / 140 / 300 px", { "ornate_bar_fill.png" })
	local track = by["ornate_bar_track.png"].image
	local fill = by["ornate_bar_fill.png"].image
	local capStart = by["ornate_bar_cap_start.png"].image
	local capEnd = by["ornate_bar_cap_end.png"].image
	local crown = by["ornate_bar_center.png"].image
	local assembled: { Image } = {}
	for _, pct in { 0.15, 0.55, 1.0 } do
		local bw, bh = 300, 36
		local comp = Image.new(bw, bh, 4)
		Image.alphaComposite(comp, Common.nineSlice(track, 12, bw - 24, 28), 12, 4)
		local full = Common.nineSlice(fill, 8, bw - 34, 20)
		Image.alphaComposite(comp, Common.clipped(full, math.max(1, Numeric.trunc((bw - 34) * pct)), 20), 17, 8)
		Image.alphaComposite(comp, capStart, 0, 0)
		Image.alphaComposite(comp, capEnd, bw - 28, 0)
		Image.alphaComposite(comp, crown, (bw - 36) // 2, 4)
		table.insert(assembled, comp)
	end
	sheet:add("assembled bar: track + window-clipped fill (15/55/100%) + caps + crown", assembled)
	row("toggle track off / on (72x32 b14) + knob default / pressed (28x28)", {
		"ornate_toggle_track_off.png",
		"ornate_toggle_track_on.png",
		"ornate_toggle_knob_default.png",
		"ornate_toggle_knob_pressed.png",
	})
	row(
		"stepper plate default / pressed (40x40 b12) at 40x40 and 64x40",
		{ "ornate_stepper_plate_default.png", "ornate_stepper_plate_pressed.png" }
	)
	local tile = by["ornate_velvet_tile.png"].image
	local tiled2 = Image.new(256, 128, 4)
	for yy = 0, 1 do
		for xx = 0, 3 do
			Image.alphaComposite(tiled2, tile, xx * 64, yy * 64)
		end
	end
	sheet:add("velvet damask tile 64x64 — TILED 4x2 (seam check)", { tiled2 })
	local icons: { Image } = {}
	for _, name in iconNames do
		table.insert(icons, by[`ornate_icon_{name}.png`].image)
	end
	sheet:add("icons 32x32 near-white on transparency (chevron_right/down, plus, minus, check, cross, gear)", icons)
	table.insert(outputs, { path = `{DIRECTORY}/source/preview/contact-sheet.png`, image = sheet:render() })
	return outputs
end

return FantasyOrnate :: Common.Target
