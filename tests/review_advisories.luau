--!strict
local Verify = require("@verify/src/core")
local Facet = require("../src")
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
	harness:case("define advises when only one role carries the display family", function(t)
		local themes = require("../src").themes
		local ThemeTypes = require("../src/ui/theme_types")
		local function typography(roles: { string }): { [string]: ThemeTypes.TypographyPatch }
			local function role(name: string, size: number): ThemeTypes.TypographyPatch
				if table.find(roles, name) then
					return {
						size = size,
						font = { family = "rbxasset://fonts/families/Michroma.json", weight = "Bold" },
					}
				end
				return { size = size }
			end
			return {
				body = role("body", 18),
				caption = role("caption", 15),
				heading = role("heading", 24),
				numeral = role("numeral", 32),
				title = role("title", 32),
			}
		end
		local singleDefinition: Facet.ThemeDefinition =
			{ identity = { id = "single" }, metrics = { typography = typography({ "title" }) } }
		local _, single = themes.define(singleDefinition)
		local fields: { [string]: boolean } = {}
		for _, item in single.advice do
			fields[item.field] = true
		end
		t:expect(fields["metrics.typography.title"]):toBe(true)
		local carriedDefinition: Facet.ThemeDefinition = {
			identity = { id = "carried" },
			finish = { edge = { width = 0 }, depth = { lift = 0, glow = 0, sheen = 0 } },
			metrics = { typography = typography({ "title", "heading", "numeral" }) },
		}
		local _, carried = themes.define(carriedDefinition)
		t:expect(#carried.advice):toBe(0)
	end)

	harness:case("ranges, ratios, bullet lists and times are not joined facts", function(t)
		t:expect(#Rules.segments("Lap 2 / 3")):toBe(1)
		t:expect(#Rules.segments("HP 80 / 100")):toBe(1)
		t:expect(#Rules.segments("Level 5 – 10")):toBe(1)
		local add, snapshot = scene()
		add(nil, "TextLabel", 0, 0, 400, 60, { text = "• +10 speed\n• +5 grip\n• +2 boost" })
		add(nil, "TextLabel", 0, 80, 400, 20, { text = "00:00:00" })
		add(nil, "TextLabel", 0, 120, 400, 20, { text = "Lap 2 / 3" })
		local counts = rules(Rules.analyze(snapshot()))
		t:expect(counts["joined-facts"]):toBe(nil)
		t:expect(counts["zero-wall"]):toBe(nil)
	end)

	harness:case("parallel values in sibling groups are not competing peaks", function(t)
		local add, snapshot = scene()
		local card = add(nil, "Frame", 0, 0, 900, 300, { opaque = true, fill = PANEL })
		for column, name in { "Wins", "Losses", "Draws" } do
			local block = add(card, "Frame", column * 200, 20, 160, 120)
			local value = add(
				block,
				"TextLabel",
				column * 200,
				20,
				160,
				56,
				{ text = tostring(column * 3), size = 48, bold = true }
			)
			local _ = value
			add(block, "TextLabel", column * 200, 80, 160, 20, { text = name, size = 15 })
		end
		t:expect(rules(Rules.analyze(snapshot()))["competing-peaks"]):toBe(nil)
	end)

	harness:case("short choices stacked in a wide space are stacked choices", function(t)
		local add, snapshot = scene()
		local panel = add(nil, "Frame", 0, 0, 400, 700, { opaque = true, fill = PANEL })
		local stack = add(panel, "Frame", 20, 100, 360, 360)
		for row, name in { "Red", "Amber", "Green", "Cyan", "Blue", "Violet" } do
			add(stack, "TextButton", 20, 100 + (row - 1) * 56, 80, 48, { text = name, interactive = true })
		end
		t:expect(rules(Rules.analyze(snapshot()))["stacked-choices"]):toBe(1)
	end)

	harness:case("a wrapping row and a hugging menu column are not stacked choices", function(t)
		local add, snapshot = scene()
		local panel = add(nil, "Frame", 0, 0, 400, 700, { opaque = true, fill = PANEL })
		local row = add(panel, "Frame", 20, 100, 360, 110)
		for index, name in { "Red", "Amber", "Green", "Cyan", "Blue", "Violet" } do
			local column = (index - 1) % 3
			local line = (index - 1) // 3
			add(row, "TextButton", 20 + column * 116, 100 + line * 56, 108, 48, { text = name, interactive = true })
		end
		local menu = add(panel, "Frame", 120, 300, 160, 240)
		for index, name in { "Play", "Garage", "Shop", "Settings" } do
			add(menu, "TextButton", 120, 300 + (index - 1) * 60, 160, 52, { text = name, interactive = true })
		end
		t:expect(rules(Rules.analyze(snapshot()))["stacked-choices"]):toBe(nil)
	end)

	harness:case("a large card whose content fills one corner is a hollow plate", function(t)
		local add, snapshot = scene()
		local page = add(nil, "Frame", 0, 0, 1920, 1080)
		for row = 0, 2 do
			local card = add(page, "Frame", 40, 120 + row * 200, 1100, 180, { opaque = true, fill = PANEL })
			add(card, "TextLabel", 60, 140 + row * 200, 200, 30, { text = "Flux motor", size = 22, bold = true })
			add(card, "TextButton", 60, 190 + row * 200, 120, 44, { text = "Buy", interactive = true })
		end
		t:expect(rules(Rules.analyze(snapshot()))["hollow-plate"]):toBe(1)
	end)

	harness:case("a tile whose content spans it is not hollow", function(t)
		local add, snapshot = scene()
		local card = add(nil, "Frame", 40, 120, 320, 200, { opaque = true, fill = PANEL })
		add(card, "TextLabel", 56, 136, 200, 30, { text = "Flux motor", size = 22, bold = true })
		add(card, "TextLabel", 56, 180, 120, 44, { text = "+8", size = 40, bold = true })
		add(card, "TextButton", 56, 256, 288, 48, { text = "Buy 450", interactive = true })
		t:expect(rules(Rules.analyze(snapshot()))["hollow-plate"]):toBe(nil)
	end)

	harness:case("content on one side of a full-screen page is a lopsided page", function(t)
		local add, snapshot = scene()
		local root = add(nil, "Frame", 0, 0, 1920, 1080)
		add(root, "Frame", 0, 0, 1920, 1080, { opaque = true })
		local column = add(root, "Frame", 16, 100, 1100, 900)
		for row = 0, 4 do
			add(column, "TextLabel", 16, 100 + row * 120, 1100, 100, { text = "Part " .. row, size = 22 })
		end
		local counts = rules(Rules.analyze(snapshot()))
		t:expect(counts["lopsided-page"]):toBe(1)
	end)

	harness:case("HUD buttons with no plate on the world are floating buttons; a plated group is not", function(t)
		local add, snapshot = scene()
		local hud = add(nil, "Frame", 0, 0, 1920, 1080)
		local bar = add(hud, "Frame", 1700, 16, 200, 48)
		add(bar, "ImageButton", 1708, 20, 40, 40, { interactive = true })
		add(bar, "ImageButton", 1756, 20, 40, 40, { interactive = true })
		t:expect(rules(Rules.analyze(snapshot()))["floating-button"]):toBe(1)
		local add2, snapshot2 = scene()
		local hud2 = add2(nil, "Frame", 0, 0, 1920, 1080)
		local plate = add2(hud2, "Frame", 1700, 16, 200, 48, { opaque = true, fill = PANEL })
		add2(plate, "ImageButton", 1708, 20, 40, 40, { interactive = true })
		add2(plate, "ImageButton", 1756, 20, 40, 40, { interactive = true })
		t:expect(rules(Rules.analyze(snapshot2()))["floating-button"]):toBe(nil)
		local add3, snapshot3 = scene()
		local hud3 = add3(nil, "Frame", 0, 0, 1920, 1080)
		add3(hud3, "TextButton", 1708, 20, 120, 40, { interactive = true, opaque = true, fill = PANEL })
		t:expect(rules(Rules.analyze(snapshot3()))["floating-button"]):toBe(nil)
	end)

	harness:case("HUD texts straight on the world are floating text; a plated group is not", function(t)
		local add, snapshot = scene()
		local hud = add(nil, "Frame", 0, 0, 1920, 1080)
		add(hud, "TextLabel", 16, 16, 200, 40, { text = "ION", size = 36 })
		add(hud, "TextLabel", 16, 60, 200, 20, { text = "Level 7", size = 16 })
		add(hud, "TextLabel", 16, 84, 200, 20, { text = "Pit zone", size = 16 })
		t:expect(rules(Rules.analyze(snapshot()))["floating-text"]):toBe(1)
		local add2, snapshot2 = scene()
		local plate = add2(nil, "Frame", 8, 8, 240, 110, { opaque = true, fill = PANEL })
		add2(plate, "TextLabel", 16, 16, 200, 40, { text = "ION", size = 36 })
		add2(plate, "TextLabel", 16, 60, 200, 20, { text = "Level 7", size = 16 })
		add2(plate, "TextLabel", 16, 84, 200, 20, { text = "Pit zone", size = 16 })
		t:expect(rules(Rules.analyze(snapshot2()))["floating-text"]):toBe(nil)
	end)

	harness:case(
		"two texts drawn over each other are overlapping text; a card of a fan that backs one is not",
		function(t)
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			add(
				page,
				"TextLabel",
				100,
				100,
				200,
				30,
				{ text = "Bank", ink = { x = 100, y = 100, width = 200, height = 30 } }
			)
			add(
				page,
				"TextLabel",
				150,
				110,
				200,
				30,
				{ text = "Stake", ink = { x = 150, y = 110, width = 200, height = 30 } }
			)
			local report = Rules.analyze(snapshot())
			t:expect(rules(report)["overlapping-text"]):toBe(1)
			t:expect(report.findings[1].severity):toBe("high")
			local add2, snapshot2 = scene()
			local page2 = add2(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			local hand = add2(page2, "Frame", 100, 90, 400, 60, { fan = true })
			local first = add2(hand, "Frame", 100, 90, 220, 60, { opaque = true, fill = PANEL })
			add2(
				first,
				"TextLabel",
				100,
				100,
				200,
				30,
				{ text = "Ace", ink = { x = 100, y = 100, width = 200, height = 30 } }
			)
			local second = add2(hand, "Frame", 140, 90, 220, 60, { opaque = true, fill = PANEL })
			add2(
				second,
				"TextLabel",
				150,
				110,
				200,
				30,
				{ text = "King", ink = { x = 150, y = 110, width = 200, height = 30 } }
			)
			t:expect(rules(Rules.analyze(snapshot2()))["overlapping-text"]):toBe(nil)
			local add3, snapshot3 = scene()
			local page3 = add3(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			add3(
				page3,
				"TextLabel",
				100,
				100,
				200,
				30,
				{ text = "Ready", ink = { x = 100, y = 100, width = 200, height = 30 } }
			)
			add3(
				page3,
				"TextLabel",
				100,
				100,
				200,
				30,
				{ text = "Ready", ink = { x = 100, y = 100, width = 200, height = 30 } }
			)
			t:expect(rules(Rules.analyze(snapshot3()))["overlapping-text"]):toBe(nil)
		end
	)

	harness:case("a text under a plate from another part is covered text", function(t)
		local function build(options: { fan: boolean?, z: number?, turn: number?, labels: number? })
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			local row = add(page, "Frame", 80, 90, 400, 200, { fan = options.fan })
			local group = add(row, "Frame", 100, 100, 200, 160, { z = options.z })
			for index = 1, options.labels or 1 do
				local y = 100 + (index - 1) * 50
				add(group, "TextLabel", 100, y, 200, 30, {
					text = "Total " .. index,
					ink = { x = 100, y = y, width = 200, height = 30 },
				})
			end
			add(row, "Frame", 80, 90, 400, 200, { opaque = true, fill = PANEL, turn = options.turn })
			return rules(Rules.analyze(snapshot()))
		end
		t:expect(build({})["covered-text"]):toBe(1)
		t:expect(build({ fan = true })["covered-text"]):toBe(nil)
		t:expect(build({ z = 2 })["covered-text"]):toBe(nil)
		t:expect(build({ turn = 30 })["covered-text"]):toBe(nil)
		t:expect(build({ labels = 3 })["covered-text"]):toBe(nil)
	end)

	harness:case("a plate from another part over a part of a control is a covered control", function(t)
		type Case = {
			x: number?,
			y: number?,
			width: number?,
			height: number?,
			fan: boolean?,
			z: number?,
			modal: boolean?,
			sibling: boolean?,
			scrolls: boolean?,
		}
		local function build(options: Case)
			local add, snapshot = scene()
			local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
			local stack = add(page, "Frame", 0, 0, 1920, 1080, { fan = options.fan })
			local hud = add(stack, if options.scrolls then "ScrollingFrame" else "Frame", 0, 0, 1920, 1080)
			local row = add(hud, "Frame", 1000, 600, 400, 60)
			add(
				row,
				"TextButton",
				1000,
				600,
				160,
				60,
				{ interactive = true, opaque = true, fill = PANEL, text = "Pit" }
			)
			if options.modal then
				add(stack, "ScrollingFrame", 0, 0, 1920, 1080, { sink = true })
			end
			local layer = if options.sibling then row else add(stack, "Frame", 0, 0, 1920, 1080, { z = options.z })
			add(
				layer,
				"Frame",
				options.x or 600,
				options.y or 300,
				options.width or 440,
				options.height or 400,
				{ opaque = true, fill = PANEL }
			)
			return rules(Rules.analyze(snapshot()))
		end
		t:expect(build({})["covered-control"]):toBe(1)
		t:expect(build({ x = 1200 })["covered-control"]):toBe(nil)
		t:expect(build({ x = 560, width = 800 })["covered-control"]):toBe(nil)
		t:expect(build({ x = 1120, y = 580, width = 60, height = 50 })["covered-control"]):toBe(nil)
		t:expect(build({ fan = true })["covered-control"]):toBe(nil)
		t:expect(build({ z = 0 })["covered-control"]):toBe(nil)
		t:expect(build({ modal = true })["covered-control"]):toBe(nil)
		t:expect(build({ sibling = true })["covered-control"]):toBe(nil)
		t:expect(build({ scrolls = true })["covered-control"]):toBe(nil)
		local add, snapshot = scene()
		add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
		local play = add(nil, "Frame", 0, 0, 1920, 1080)
		add(play, "TextButton", 1000, 600, 160, 60, { interactive = true, opaque = true, fill = PANEL, text = "Pit" })
		local overlay = add(nil, "Frame", 0, 0, 1920, 1080)
		add(overlay, "Frame", 600, 300, 440, 400, { opaque = true, fill = PANEL })
		local report = Rules.analyze(snapshot())
		t:expect(rules(report)["covered-control"]):toBe(1)
		for _, finding in report.findings do
			if finding.rule == "covered-control" then
				t:expect(finding.severity):toBe("medium")
				t:expect(finding.detail):toBe('"Frame5" covers 40 by 60 pixels of "TextButton3"')
			end
		end
		local apart = snapshot()
		apart.elements[4].layer = "PlayerGui.Other"
		apart.elements[5].layer = "PlayerGui.Other"
		t:expect(rules(Rules.analyze(apart))["covered-control"]):toBe(nil)
	end)
end
