--!strict
local Verify = require("@verify/src/core")
local Rules = require("../src/ui/review_rules")
type Element = Rules.ReviewElement
type Options = {
	text: string?,
	size: number?,
	bold: boolean?,
	font: string?,
	fill: Rules.ReviewColor?,
	opaque: boolean?,
	interactive: boolean?,
	image: boolean?,
	visible: boolean?,
	ink: Rules.ReviewRect?,
	clips: boolean?,
	fan: boolean?,
	z: number?,
	turn: number?,
	native: boolean?,
	paint: Rules.ReviewRect?,
	ground: boolean?,
	sink: boolean?,
	cut: boolean?,
}
local DARK = { r = 0.08, g = 0.09, b = 0.12 }
local PANEL = { r = 0.12, g = 0.14, b = 0.2 }
local WHITE = { r = 1, g = 1, b = 1 }
local function scene()
	local elements: { Element } = {}
	local function add(
		parent: number?,
		class: string,
		x: number,
		y: number,
		w: number,
		h: number,
		options: Options?
	): number
		local given: Options = options or {}
		local element: Element = {
			index = #elements + 1,
			parent = parent,
			class = class,
			path = ("Gui.%s%d"):format(class, #elements + 1),
			rect = { x = x, y = y, width = w, height = h },
			visible = given.visible ~= false,
			interactive = given.interactive == true,
			fill = given.fill or DARK,
			fillTransparency = if given.opaque then 0 else 1,
			image = given.image == true,
			clips = given.clips,
			fan = given.fan,
			z = given.z,
			turn = given.turn,
			paint = given.paint,
			ground = given.ground,
			sink = given.sink,
		}
		if given.text ~= nil then
			element.text = {
				content = given.text,
				size = given.size or 18,
				bold = given.bold == true,
				font = given.font or "BuilderSans",
				color = WHITE,
				transparency = 0,
				ink = given.ink,
				native = given.native,
				cut = given.cut,
			}
		end
		table.insert(elements, element)
		return element.index
	end
	local function snapshot(): Rules.ReviewSnapshot
		return { width = 1920, height = 1080, elements = elements }
	end
	return add, snapshot
end
local function rules(report: Rules.ReviewReport): { [string]: number }
	local counts: { [string]: number } = {}
	for _, finding in report.findings do
		counts[finding.rule] = (counts[finding.rule] or 0) + 1
	end
	return counts
end

return function(harness: Verify.Harness)
	harness:case(
		"the report measures the numeral, the controls and the strongest control against the screen",
		function(t)
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			local plate = add(page, "Frame", 60, 60, 600, 300, { opaque = true, fill = PANEL })
			add(plate, "TextLabel", 80, 80, 300, 140, { text = "02:41", size = 135, bold = true })
			add(plate, "TextLabel", 80, 240, 300, 24, { text = "Lap time, best of three", size = 18 })
			add(plate, "TextLabel", 80, 270, 300, 24, { text = "Sector two is yours", size = 18 })
			local row = add(page, "Frame", 1200, 900, 660, 120)
			for index = 1, 2 do
				local quiet = add(row, "TextButton", 1200 + (index - 1) * 130, 936, 120, 48, {
					interactive = true,
					opaque = true,
					fill = PANEL,
				})
				add(quiet, "TextLabel", 1200 + (index - 1) * 130, 936, 120, 48, { text = "Map " .. index, size = 18 })
			end
			local go = add(row, "TextButton", 1476, 900, 384, 120, { interactive = true, opaque = true, fill = WHITE })
			add(go, "TextLabel", 1476, 900, 384, 120, { text = "Race", size = 32, bold = true })
			local report = Rules.analyze(snapshot())
			local measures = report.measures
			t:expect(assert(measures.numeral).content):toBe("02:41")
			t:expect(assert(measures.numeral).share):toBe(0.125)
			t:expect(measures.body):toBe(18)
			t:expect(measures.plates):toBe(1)
			t:expect(assert(measures.control).height):toBe(48)
			local action = assert(measures.action)
			t:expect(action.label):toBe("Race")
			t:expect(math.floor(action.x * 100 + 0.5)):toBe(87)
			t:expect(math.floor(action.y * 100 + 0.5)):toBe(89)
			t:expect(action.width):toBe(0.2)
			t:expect(action.scale):toBe(8)
			t:expect(action.contrast > 10):toBe(true)
			t:expect(string.find(report.text, 'largest numeral: "02:41" 135 px, 12.5% of the height', 1, true) ~= nil)
				:toBe(true)
			t:expect(string.find(report.text, 'strongest control: "Race" at 87% across and 89% down', 1, true) ~= nil)
				:toBe(true)
			local add2, snapshot2 = scene()
			local page2 = add2(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			local wide =
				add2(page2, "TextButton", 100, 100, 448, 88, { interactive = true, opaque = true, fill = PANEL })
			add2(wide, "TextLabel", 100, 100, 448, 88, { text = "Skip help", size = 18 })
			local back =
				add2(page2, "TextButton", 100, 300, 216, 88, { interactive = true, opaque = true, fill = DARK })
			add2(back, "TextLabel", 100, 300, 216, 88, { text = "Back", size = 18 })
			local go = add2(page2, "TextButton", 332, 300, 216, 88, {
				interactive = true,
				opaque = true,
				fill = { r = 0.18, g = 0.39, b = 0.86 },
			})
			add2(go, "TextLabel", 332, 300, 216, 88, { text = "Next", size = 18 })
			t:expect(assert(Rules.analyze(snapshot2()).measures.action).label):toBe("Next")
			local empty = Rules.analyze({ width = 1920, height = 1080, elements = {} })
			t:expect(empty.measures.numeral):toBe(nil)
			t:expect(empty.measures.action):toBe(nil)
		end
	)

	harness:case("three native labels are native text", function(t)
		local function build(count: number)
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			for index = 1, count do
				add(page, "TextLabel", 40, 40 * index, 300, 24, { text = "Line " .. index, native = true })
			end
			return rules(Rules.analyze(snapshot()))
		end
		t:expect(build(3)["native-text"]):toBe(1)
		t:expect(build(2)["native-text"]):toBe(nil)
	end)

	harness:case("a ground image backs the texts that sit on it", function(t)
		local add, snapshot = scene()
		local hud = add(nil, "Frame", 0, 0, 1920, 1080)
		add(hud, "ImageLabel", 0, 0, 1920, 1080, { image = true })
		add(hud, "TextLabel", 16, 16, 200, 40, { text = "ION", size = 36 })
		add(hud, "TextLabel", 16, 60, 200, 20, { text = "Level 7", size = 16 })
		add(hud, "TextLabel", 16, 84, 200, 20, { text = "Pit zone", size = 16 })
		t:expect(rules(Rules.analyze(snapshot()))["floating-text"]):toBe(nil)
	end)

	harness:case("a text that runs past its plate or is cut by a clip is escaped text", function(t)
		local wide = { x = 120, y = 120, width = 220, height = 24 }
		local function build(options: {
			ink: Rules.ReviewRect?,
			clips: boolean?,
			class: string?,
			panel: boolean?,
			turn: number?,
		})
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			local holder = page
			if options.panel then
				holder = add(page, "Frame", 60, 60, 600, 300, { opaque = true, fill = PANEL })
			end
			local card = add(holder, options.class or "Frame", 100, 100, 200, 80, {
				opaque = not options.panel,
				image = options.panel,
				fill = PANEL,
				clips = options.clips,
			})
			add(card, "TextLabel", 120, 120, 160, 24, {
				text = "Secret word",
				size = 20,
				ink = options.ink or wide,
				turn = options.turn,
			})
			return Rules.analyze(snapshot())
		end
		local past = build({})
		t:expect(rules(past)["escaped-text"]):toBe(1)
		t:expect(string.find(past.text, "runs past the edge of", 1, true) ~= nil):toBe(true)
		t:expect(rules(build({ ink = { x = 120, y = 120, width = 160, height = 24 } }))["escaped-text"]):toBe(nil)
		local cut = build({ clips = true })
		t:expect(rules(cut)["escaped-text"]):toBe(1)
		t:expect(string.find(cut.text, "is cut by", 1, true) ~= nil):toBe(true)
		t:expect(rules(build({ clips = true, class = "ScrollingFrame" }))["escaped-text"]):toBe(nil)
		t:expect(rules(build({ panel = true }))["escaped-text"]):toBe(nil)
		t:expect(rules(build({ turn = 6 }))["escaped-text"]):toBe(nil)
	end)

	harness:case("escaped text counts an image only when it is built beside the text", function(t)
		local ink = { x = 120, y = 120, width = 220, height = 24 }
		local add, snapshot = scene()
		local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
		local note = add(page, "Frame", 100, 100, 200, 80)
		add(note, "ImageLabel", 100, 100, 200, 80, { image = true })
		local lines = add(note, "Frame", 100, 100, 200, 80)
		add(lines, "TextLabel", 120, 120, 160, 24, { text = "Guesses land here", size = 18, ink = ink })
		t:expect(rules(Rules.analyze(snapshot()))["escaped-text"]):toBe(1)
		local add2, snapshot2 = scene()
		local page2 = add2(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
		add2(page2, "ImageLabel", 100, 100, 200, 80, { image = true })
		local deep = page2
		for _ = 1, 4 do
			deep = add2(deep, "Frame", 100, 100, 300, 80)
		end
		add2(deep, "TextLabel", 120, 120, 160, 24, { text = "Guesses land here", size = 18, ink = ink })
		t:expect(rules(Rules.analyze(snapshot2()))["escaped-text"]):toBe(nil)
		local add3, snapshot3 = scene()
		local page3 = add3(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
		add3(page3, "TextButton", 100, 100, 120, 40, {
			opaque = true,
			fill = PANEL,
			interactive = true,
			text = "Deal again",
			size = 20,
			ink = { x = 80, y = 108, width = 160, height = 24 },
		})
		t:expect(rules(Rules.analyze(snapshot3()))["escaped-text"]):toBe(1)
	end)

	harness:case("an image covers a text only where its painted bounds reach", function(t)
		local function build(paint: Rules.ReviewRect?)
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			local row = add(page, "Frame", 200, 190, 1300, 700)
			local header = add(row, "Frame", 690, 198, 540, 54)
			add(header, "TextLabel", 690, 198, 540, 54, {
				text = "Choose your companion",
				size = 30,
				ink = { x = 814, y = 206, width = 292, height = 37 },
			})
			local choice = add(row, "Frame", 698, 195, 523, 687)
			add(choice, "ImageLabel", 698, 195, 523, 687, { image = true, paint = paint })
			return rules(Rules.analyze(snapshot()))
		end
		t:expect(build(nil)["covered-text"]):toBe(1)
		t:expect(build({ x = 730, y = 270, width = 459, height = 541 })["covered-text"]):toBe(nil)
		t:expect(build({ x = 730, y = 200, width = 459, height = 611 })["covered-text"]):toBe(1)
		t:expect(build({ x = 959, y = 538, width = 0, height = 0 })["covered-text"]):toBe(nil)
	end)

	harness:case("a text escapes an image at the edge of its painted bounds", function(t)
		local card = { x = 258, y = 18, width = 200, height = 62 }
		local cardPaint = { x = 267, y = 24, width = 184, height = 51 }
		local function build(ink: Rules.ReviewRect, paint: Rules.ReviewRect?)
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 749, 389, { opaque = true })
			local word = add(page, "Frame", card.x, card.y, card.width, card.height)
			add(word, "ImageLabel", card.x, card.y, card.width, card.height, { image = true, paint = paint })
			local lines = add(word, "Frame", card.x, card.y, card.width, card.height)
			add(
				lines,
				"TextLabel",
				ink.x,
				ink.y,
				ink.width,
				ink.height,
				{ text = "YOUR SECRET WORD", size = 14, ink = ink }
			)
			local taken = snapshot()
			taken.width, taken.height = 749, 389
			return Rules.analyze(taken)
		end
		local overTopEdge = { x = 302, y = 20, width = 113, height = 14 }
		t:expect(rules(build(overTopEdge, nil))["escaped-text"]):toBe(nil)
		local escaped = build(overTopEdge, cardPaint)
		t:expect(rules(escaped)["escaped-text"]):toBe(1)
		t:expect(string.find(escaped.text, "runs past the edge of", 1, true) ~= nil):toBe(true)
		local onThePaint = { x = 302, y = 30, width = 113, height = 14 }
		t:expect(rules(build(onThePaint, cardPaint))["escaped-text"]):toBe(nil)
		local cornerOfMargin = { x = 260, y = 19, width = 14, height = 12 }
		t:expect(rules(build(cornerOfMargin, cardPaint))["escaped-text"]):toBe(nil)
		local pastTheRectangle = { x = 250, y = 19, width = 40, height = 14 }
		t:expect(rules(build(pastTheRectangle, cardPaint))["escaped-text"]):toBe(1)
		t:expect(rules(build(pastTheRectangle, nil))["escaped-text"]):toBe(1)
	end)

	harness:case("a text of a stack escapes the paint of the ground of that stack at any share", function(t)
		local paint = { x = 108, y = 108, width = 134, height = 74 }
		local function build(ink: Rules.ReviewRect, ground: boolean, nested: boolean)
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			local card = add(page, "Frame", 100, 100, 150, 90)
			add(card, "ImageLabel", 100, 100, 150, 90, { image = true, paint = paint, ground = ground, z = 0 })
			local holder = card
			if nested then
				holder = add(card, "Frame", 108, 108, 134, 30, { opaque = true, fill = PANEL })
			end
			add(
				holder,
				"TextLabel",
				108,
				108,
				134,
				24,
				{ text = "A label that is far too long for this card", size = 24, ink = ink }
			)
			return rules(Rules.analyze(snapshot()))
		end
		local farPast = { x = 108, y = 108, width = 352, height = 24 }
		t:expect(build(farPast, false, false)["escaped-text"]):toBe(nil)
		t:expect(build(farPast, true, false)["escaped-text"]):toBe(1)
		local inside = { x = 110, y = 110, width = 120, height = 24 }
		t:expect(build(inside, true, false)["escaped-text"]):toBe(nil)
		local onTheMargin = { x = 101, y = 101, width = 30, height = 12 }
		t:expect(build(onTheMargin, false, false)["escaped-text"]):toBe(nil)
		t:expect(build(onTheMargin, true, false)["escaped-text"]):toBe(1)
		t:expect(build(inside, true, true)["escaped-text"]):toBe(nil)
	end)

	harness:case("a text on the paint of an image is not floating text", function(t)
		local function build(paint: Rules.ReviewRect?, above: boolean)
			local add, snapshot = scene()
			local hud = add(nil, "Frame", 0, 0, 1920, 1080)
			for row = 0, 2 do
				local y = 16 + row * 100
				local card = add(hud, "Frame", 16, y, 240, 80)
				add(card, "ImageLabel", 16, y, 240, 80, {
					image = true,
					paint = if paint ~= nil
						then { x = paint.x, y = y + paint.y, width = paint.width, height = paint.height }
						else nil,
					z = if above then 3 else 0,
				})
				add(card, "TextLabel", 32, y + 24, 200, 32, { text = "Quest " .. row, size = 24 })
			end
			return rules(Rules.analyze(snapshot()))
		end
		t:expect(build(nil, false)["floating-text"]):toBe(nil)
		t:expect(build({ x = 20, y = 4, width = 232, height = 72 }, false)["floating-text"]):toBe(nil)
		t:expect(build({ x = 20, y = 60, width = 232, height = 16 }, false)["floating-text"]):toBe(1)
		t:expect(build(nil, true)["floating-text"]):toBe(1)
	end)

	harness:case("an image separates two overlapping texts only where it is painted", function(t)
		local function build(paint: Rules.ReviewRect?)
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			add(page, "TextLabel", 100, 100, 200, 30, {
				text = "Pot",
				ink = { x = 100, y = 100, width = 200, height = 30 },
			})
			local card = add(page, "Frame", 80, 80, 400, 200)
			add(card, "ImageLabel", 80, 80, 400, 200, { image = true, paint = paint })
			add(card, "TextLabel", 150, 110, 200, 30, {
				text = "Stake",
				ink = { x = 150, y = 110, width = 200, height = 30 },
			})
			return rules(Rules.analyze(snapshot()))
		end
		t:expect(build(nil)["overlapping-text"]):toBe(nil)
		t:expect(build({ x = 90, y = 90, width = 380, height = 180 })["overlapping-text"]):toBe(nil)
		t:expect(build({ x = 320, y = 90, width = 150, height = 180 })["overlapping-text"]):toBe(1)
	end)

	harness:case("painted bounds come from the opaque pixels and follow the scale mode", function(t)
		local Paint = require("../src/ui/paint_bounds")
		local width, height = 200, 100
		local pixels = buffer.create(width * height * 4)
		local function fill(x0: number, y0: number, x1: number, y1: number, alpha: number)
			for y = y0, y1 - 1 do
				for x = x0, x1 - 1 do
					buffer.writeu8(pixels, (y * width + x) * 4 + 3, alpha)
				end
			end
		end
		fill(20, 10, 160, 60, 255)
		fill(20, 60, 160, 80, 140)
		fill(20, 80, 180, 95, 20)
		local box = Paint.measure(pixels, width, height)
		t:expect(box):toEqual({ x0 = 20, y0 = 10, x1 = 160, y1 = 80, width = 200, height = 100 })
		local empty = Paint.measure(buffer.create(16 * 4), 4, 4)
		t:expect(empty.x1 - empty.x0):toBe(0)
		local rect = { x = 100, y = 50, width = 400, height = 100 }
		t:expect(Paint.place(rect, box, "Stretch", nil, 0)):toEqual({ x = 140, y = 60, width = 280, height = 70 })
		t:expect(Paint.place(rect, box, "Fit", nil, 0)):toEqual({ x = 220, y = 60, width = 140, height = 70 })
		t:expect(Paint.place(rect, box, "Crop", nil, 0)):toEqual({ x = 140, y = 50, width = 280, height = 100 })
		t:expect(Paint.place(rect, box, "Tile", nil, 0)):toEqual(rect)
		t:expect(Paint.place(rect, empty, "Stretch", nil, 0).width):toBe(0)
		local slice = { x0 = 50, y0 = 30, x1 = 150, y1 = 70, scale = 1 }
		t:expect(Paint.place(rect, box, "Slice", slice, 0)):toEqual({ x = 120, y = 60, width = 340, height = 70 })
		local upright = { x = 100, y = 50, width = 200, height = 100 }
		t:expect(Paint.place(upright, box, "Stretch", nil, 1)):toEqual({ x = 170, y = 20, width = 70, height = 140 })
		t:expect(Paint.place(upright, box, "Stretch", nil, 2)):toEqual({ x = 140, y = 70, width = 140, height = 70 })
		t:expect(Paint.place(upright, box, "Stretch", nil, 3)):toEqual({ x = 160, y = 40, width = 70, height = 140 })
		t:expect(Paint.place(upright, box, "Stretch", nil, -1)):toEqual(Paint.place(upright, box, "Stretch", nil, 3))
	end)

	harness:case("a screen-size image stays out of the cover and backing checks whatever its paint", function(t)
		local banner = { x = 600, y = 270, width = 700, height = 400 }
		local function overlay(paint: Rules.ReviewRect?)
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			local hud = add(page, "Frame", 0, 0, 1920, 1080)
			add(hud, "TextLabel", 700, 300, 300, 40, {
				text = "Lap 2 of 3",
				size = 28,
				ink = { x = 700, y = 300, width = 160, height = 34 },
			})
			local layer = add(page, "Frame", 0, 0, 1920, 1080)
			add(layer, "ImageLabel", 0, 0, 1920, 1080, { image = true, paint = paint })
			return rules(Rules.analyze(snapshot()))
		end
		t:expect(overlay(nil)["covered-text"]):toBe(nil)
		t:expect(overlay(banner)["covered-text"]):toBe(nil)
		local function button(paint: Rules.ReviewRect?)
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080)
			add(page, "ImageLabel", 0, 0, 1920, 1080, { image = true, paint = paint })
			add(page, "TextButton", 800, 400, 120, 40, {
				opaque = true,
				fill = PANEL,
				interactive = true,
				text = "Deal again",
				size = 20,
				ink = { x = 790, y = 405, width = 160, height = 28 },
			})
			return rules(Rules.analyze(snapshot()))
		end
		t:expect(button(nil)["escaped-text"]):toBe(1)
		t:expect(button(banner)["escaped-text"]):toBe(1)
	end)
end
