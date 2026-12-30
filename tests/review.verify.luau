--!strict
local Nodes = require("./lib/nodes")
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
	harness:case("segments split spaced separators and keep compact values whole", function(t)
		t:expect(#Rules.segments("Wins 0 · Losses 0 · Draws 0")):toBe(3)
		t:expect(#Rules.segments("Ion Motor • 500 credits")):toBe(2)
		t:expect(#Rules.segments("Motors / +8 top speed")):toBe(2)
		t:expect(#Rules.segments("XP 0/300")):toBe(1)
		t:expect(#Rules.segments("Rock-solid grip")):toBe(1)
	end)

	harness:case("the rank card reports joined facts, competing peaks and a zero wall", function(t)
		local add, snapshot = scene()
		local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true, fill = DARK })
		local card = add(page, "Frame", 32, 300, 800, 280, { opaque = true, fill = PANEL })
		add(card, "TextLabel", 60, 330, 200, 40, { text = "Quick", size = 32, bold = true })
		add(card, "TextLabel", 60, 380, 300, 40, { text = "Spark · 1000", size = 32, bold = true })
		add(card, "TextLabel", 60, 440, 400, 20, { text = "Wins 0 · Losses 0 · Draws 0", size = 18 })
		add(card, "TextLabel", 60, 480, 400, 20, { text = "Provisional · 0 of 10 ranked games", size = 18 })
		local counts = rules(Rules.analyze(snapshot()))
		t:expect(counts["joined-facts"]):toBe(3)
		t:expect(counts["competing-peaks"]):toBe(1)
		t:expect(counts["zero-wall"]):toBe(1)
	end)

	harness:case("a separated stat block reports no joined facts and no zero wall", function(t)
		local add, snapshot = scene()
		local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
		add(page, "TextLabel", 60, 60, 300, 20, { text = "QUICK", size = 15, bold = true })
		add(page, "TextLabel", 60, 90, 300, 64, { text = "1000", size = 56, bold = true })
		add(page, "TextLabel", 60, 160, 300, 20, { text = "Spark tier", size = 18 })
		add(page, "TextLabel", 60, 200, 300, 20, { text = "Play 10 ranked games to get your rank", size = 18 })
		add(page, "TextLabel", 60, 240, 300, 20, { text = "Best streak", size = 15 })
		add(page, "TextLabel", 60, 260, 300, 28, { text = "4", size = 28, bold = true })
		local counts = rules(Rules.analyze(snapshot()))
		t:expect(counts["joined-facts"]):toBe(nil)
		t:expect(counts["zero-wall"]):toBe(nil)
		t:expect(counts["flat-hierarchy"]):toBe(nil)
		t:expect(counts["numbers-unemphasized"]):toBe(nil)
	end)

	harness:case("a joined line that leads a HUD region is high", function(t)
		local add, snapshot = scene()
		local race = add(nil, "Frame", 600, 20, 420, 40, { opaque = true, fill = PANEL })
		local line = add(race, "TextLabel", 612, 30, 300, 20, { text = "P4 / 4 • LAP 1 / 2 • 0 km/h", size = 17 })
		local identity = add(nil, "Frame", 20, 20, 280, 60, { opaque = true, fill = PANEL })
		add(identity, "TextLabel", 32, 26, 200, 24, { text = "ION RUN", size = 23, bold = true })
		add(identity, "TextLabel", 32, 54, 200, 16, { text = "LV 1 • 0 RACES", size = 14 })
		local function severities(shot: Rules.ReviewSnapshot): { [string]: number }
			local counts: { [string]: number } = {}
			for _, finding in Rules.analyze(shot).findings do
				if finding.rule == "joined-facts" then
					counts[finding.severity] = (counts[finding.severity] or 0) + 1
				end
			end
			return counts
		end
		t:expect(severities(snapshot())):toEqual({ medium = 2 })
		local hud = snapshot()
		hud.elements[race].region = true
		hud.elements[identity].region = true
		t:expect(severities(hud)):toEqual({ high = 1, medium = 1 })
		local report = Rules.analyze(hud)
		t:expect(string.find(report.text, "leads a HUD region", 1, true) ~= nil):toBe(true)
		add(race, "TextLabel", 612, 30, 100, 34, { text = "4th", size = 30, bold = true })
		hud.elements[line].rect.y = 44
		t:expect(severities(snapshot())):toEqual({ medium = 2 })
	end)

	harness:case("phrases without numbers are low and short hints pass", function(t)
		local add, snapshot = scene()
		add(nil, "TextLabel", 0, 0, 400, 20, { text = "Drag to explore · Pinch to zoom" })
		add(nil, "TextLabel", 0, 40, 400, 20, { text = "Common · Balanced · Light" })
		local report = Rules.analyze(snapshot())
		t:expect(#report.findings):toBe(1)
		t:expect(report.findings[1].rule):toBe("joined-facts")
		t:expect(report.findings[1].severity):toBe("low")
	end)

	harness:case("numbers at body size without weight are unemphasized", function(t)
		local add, snapshot = scene()
		add(nil, "TextLabel", 0, 0, 400, 40, { text = "Parts lab", size = 40, bold = true })
		for row = 1, 4 do
			add(nil, "TextLabel", 0, 60 * row, 400, 20, { text = ("%d credits"):format(row * 100), size = 18 })
		end
		t:expect(rules(Rules.analyze(snapshot()))["numbers-unemphasized"]):toBe(1)
	end)

	harness:case("flat type reports one flat hierarchy at the largest text", function(t)
		local add, snapshot = scene()
		add(nil, "TextLabel", 0, 0, 400, 20, { text = "Garage", size = 20, bold = true })
		for row = 1, 5 do
			add(nil, "TextLabel", 0, 40 * row, 400, 20, { text = "Row " .. row, size = 18 })
		end
		local report = Rules.analyze(snapshot())
		local found: Rules.ReviewFinding? = nil
		for _, finding in report.findings do
			if finding.rule == "flat-hierarchy" then
				found = finding
			end
		end
		t:expect(found ~= nil):toBe(true)
		t:expect((assert(found)).path):toBe("Gui.TextLabel1")
	end)

	harness:case("repeated records without a visual are reported and art removes the finding", function(t)
		local function rows(image: boolean, plated: boolean): { [string]: number }
			local add, snapshot = scene()
			local list = add(nil, "Frame", 0, 0, 1000, 600)
			for row = 1, 4 do
				local record = add(
					list,
					if plated then "TextButton" else "Frame",
					0,
					row * 70,
					1000,
					64,
					{ opaque = plated, fill = PANEL, interactive = plated }
				)
				add(record, "TextLabel", 10, row * 70 + 10, 300, 20, { text = "Part " .. row })
				add(record, "TextLabel", 10, row * 70 + 34, 300, 20, { text = "+8 speed" })
				if image then
					add(record, "ImageLabel", 900, row * 70 + 8, 48, 48, { image = true })
				end
			end
			return rules(Rules.analyze(snapshot()))
		end
		t:expect(rows(false, true)["record-without-visual"]):toBe(1)
		t:expect(rows(false, false)["record-without-visual"]):toBe(nil)
		t:expect(rows(true, true)["record-without-visual"]):toBe(nil)
	end)

	harness:case("a row of one-word buttons is not a set of records", function(t)
		local add, snapshot = scene()
		local bar = add(nil, "Frame", 0, 0, 600, 44)
		for column = 1, 4 do
			local button = add(bar, "TextButton", column * 150, 0, 140, 44, { opaque = true, interactive = true })
			add(button, "TextLabel", column * 150 + 10, 10, 100, 20, { text = "Tab " .. column })
		end
		t:expect(rules(Rules.analyze(snapshot()))["record-without-visual"]):toBe(nil)
	end)

	harness:case("a plate in a plate of nearly the same color is a nested surface", function(t)
		local add, snapshot = scene()
		local outer = add(nil, "Frame", 0, 0, 800, 600, { opaque = true, fill = PANEL })
		local inner = add(outer, "Frame", 20, 20, 760, 200, { opaque = true, fill = { r = 0.14, g = 0.16, b = 0.22 } })
		add(inner, "TextLabel", 40, 40, 300, 20, { text = "Word language" })
		t:expect(rules(Rules.analyze(snapshot()))["nested-surface"]):toBe(1)
	end)

	harness:case("hidden and transparent text is ignored", function(t)
		local add, snapshot = scene()
		local hidden = add(nil, "Frame", 0, 0, 400, 400, { visible = false })
		add(hidden, "TextLabel", 0, 0, 400, 20, { text = "Wins 0 · Losses 0", visible = false })
		t:expect(#Rules.analyze(snapshot()).findings):toBe(0)
	end)

	harness:case("the report lists prominence, sizes and only the fixes it uses", function(t)
		local add, snapshot = scene()
		add(nil, "TextLabel", 0, 0, 400, 20, { text = "Ion Motor • 500 credits", size = 18 })
		add(nil, "TextLabel", 0, 40, 400, 40, { text = "Parts lab", size = 40, bold = true })
		local report = Rules.analyze(snapshot())
		t:expect(report.prominence[1].content):toBe("Parts lab")
		t:expect(#report.sizes):toBe(2)
		t:expect(report.fixes["joined-facts"] ~= nil):toBe(true)
		t:expect(report.fixes["record-without-visual"]):toBe(nil)
		t:expect(string.find(report.text, "joined-facts", 1, true) ~= nil):toBe(true)
	end)

	harness:case("define reports a flat type scale as advice and stays valid", function(t)
		local themes = require("../src").themes
		local flatDefinition: Facet.ThemeDefinition = { identity = { id = "flat" } }
		local flat, flatReport = themes.define(flatDefinition)
		t:expect(flat ~= nil and flatReport.ok):toBe(true)
		local fields: { [string]: boolean } = {}
		for _, item in flatReport.advice do
			fields[item.field] = true
		end
		t:expect(fields["metrics.typography.numeral"]):toBe(true)
		t:expect(fields["finish"]):toBe(true)
		local ThemeTypes = require("../src/ui/theme_types")
		local tuned: ThemeTypes.ThemeDefinition = {
			identity = { id = "tuned" },
			finish = { edge = { width = 0 }, depth = { lift = 0, glow = 0, sheen = 0 } },
			metrics = {
				typography = {
					body = { size = 18 },
					caption = { size = 15 },
					heading = { size = 24 },
					title = { size = 32 },
					numeral = { size = 32 },
				},
			},
		}
		local _, tunedReport = themes.define(tuned)
		t:expect(tunedReport.ok):toBe(true)
		t:expect(#tunedReport.advice):toBe(0)
		local refusedPackage, refused = Nodes.invoke(themes.define, 5)
		t:expect(refusedPackage == nil and not refused.ok):toBe(true)
		t:expect(#refused.advice):toBe(0)
	end)

	harness:case("define draws the stated finish with the theme's own tables", function(t)
		local themes = require("../src").themes
		type Bag = { [string | number]: unknown }
		local function at(value: unknown, ...: string | number): unknown
			local current = value
			for _, key in { ... } do
				if type(current) ~= "table" then
					return nil
				end
				current = rawget(Nodes.bag(current), key)
			end
			return current
		end
		local function count(value: unknown): number
			return if type(value) == "table" then #value else 0
		end
		local flat: Facet.ThemeDefinition = {
			identity = { id = "quiet" },
			finish = { edge = { width = 0 }, depth = { lift = 0, glow = 0, sheen = 0 } },
		}
		local bare: Facet.ThemeDefinition = { identity = { id = "plain" } }
		local quiet, quietReport = themes.define(flat)
		local plain = themes.define(bare)
		t:expect(quietReport.ok and quiet ~= nil and plain ~= nil):toBe(true)
		t:expect(count(at(quiet, "rules"))):toBe(count(at(plain, "rules")))
		t:expect(at(quiet, "chrome", "panel")):toEqual(at(plain, "chrome", "panel"))
		local lit: Facet.ThemeDefinition = {
			identity = { id = "lit" },
			metrics = { radii = { panel = 0 } },
			finish = {
				edge = { width = 2, role = "accent", transparency = 0.2 },
				depth = { lift = 0, glow = 18, sheen = 0.25, strength = 0.6 },
			},
		}
		local neon, neonReport = themes.define(lit)
		t:expect(neonReport.ok and neon ~= nil):toBe(true)
		local last = count(at(plain, "rules")) + 1
		t:expect(count(at(neon, "rules"))):toBe(last + 4)
		t:expect(at(neon, "rules", last + 1, "selector")):toBe(".facet-outline-floating")
		t:expect(at(neon, "rules", last + 1, "properties", "Thickness")):toBe(2)
		t:expect(at(neon, "rules", last + 2, "selector")):toBe(".facet-outlined::UIStroke")
		t:expect(at(neon, "rules", last + 3, "selector")):toBe(".facet-sheet >> .facet-panel::UIStroke")
		t:expect(at(neon, "rules", last + 4, "selector")):toBe(".facet-sheet >> .facet-panel::UIShadow")
		t:expect(at(neon, "rules", last, "selector")):toBe(".facet-panel::UIStroke, .facet-sheet::UIStroke")
		t:expect(at(neon, "rules", last, "properties", "Thickness")):toBe(2)
		t:expect(at(neon, "rules", last, "properties", "BorderStrokePosition")):toBe("Inner")
		local inking: Facet.ThemeDefinition = {
			identity = { id = "inked" },
			finish = { edge = { width = 3, controls = true }, depth = { lift = 0, glow = 0, sheen = 0 } },
		}
		local inked, inkedReport = themes.define(inking)
		t:expect(inkedReport.ok and inked ~= nil):toBe(true)
		t:expect(count(at(inked, "rules"))):toBe(count(at(plain, "rules")) + 6)
		t:expect(at(inked, "rules", count(at(plain, "rules")) + 4, "selector"))
			:toBe(".facet-button::UIStroke, .facet-stepper-button::UIStroke")
		t:expect(at(neon, "rules", last, "properties", "LineJoinMode")):toBe("Miter")
		t:expect(at(neon, "chrome", "panel", "shadow")):toBe("finish")
		t:expect(at(neon, "chrome", "control")):toEqual(at(plain, "chrome", "control"))
		t:expect(at(neon, "style", "shadows", "finish", "color"))
			:toEqual(at(neon, "style", "themes", 1, "colors", "accent"))
		t:expect(at(neon, "style", "shadows", "finish", "blurRadius")):toEqual({ offset = 18 })
		local faint = at(neon, "style", "shadows", "finish", "transparency")
		t:expect(type(faint) == "number" and math.abs(faint - 0.4) < 0.001):toBe(true)
		local function faintGlow(definition: Facet.ThemeDefinition): number
			local theme, report = Nodes.invoke(themes.define, definition)
			t:expect(report.ok and theme ~= nil):toBe(true)
			local found = 0
			for _, item in report.advice do
				if item.field == "finish.depth.glow" then
					found += 1
				end
			end
			return found
		end
		t:expect(faintGlow(lit)):toBe(0)
		local dims: { Facet.ThemeFinish } = {
			{ edge = { width = 1 }, depth = { lift = 0, glow = 5, sheen = 0, strength = 0.22 } },
			{ edge = { width = 1 }, depth = { lift = 0, glow = 24, sheen = 0, strength = 0.2 } },
			{ edge = { width = 1 }, depth = { lift = 0, glow = 4, sheen = 0 } },
		}
		for _, finish in dims do
			t:expect(faintGlow({ identity = { id = "dim" }, finish = finish })):toBe(1)
		end
		local function equalEdges(definition: Facet.ThemeDefinition): number
			local theme, report = Nodes.invoke(themes.define, definition)
			t:expect(report.ok and theme ~= nil):toBe(true)
			local found = 0
			for _, item in report.advice do
				if item.field == "finish.edge.controls" then
					found += 1
				end
			end
			return found
		end
		t:expect(equalEdges(inking)):toBe(1)
		t:expect(equalEdges(lit)):toBe(0)
		t:expect(equalEdges({
			identity = { id = "hair" },
			finish = { edge = { width = 1, controls = true }, depth = { lift = 0, glow = 0, sheen = 0 } },
		})):toBe(0)
		local quiet: Facet.ThemeDefinition = {
			identity = { id = "quiet" },
			finish = {
				edge = { width = 3, role = "accent", controls = { width = 1, role = "hairline", transparency = 0.5 } },
				depth = { lift = 0, glow = 0, sheen = 0 },
			},
		}
		t:expect(equalEdges(quiet)):toBe(0)
		local quieted = themes.define(quiet)
		local base = count(at(plain, "rules"))
		t:expect(at(quieted, "rules", base + 1, "properties", "Thickness")):toBe(3)
		t:expect(at(quieted, "rules", base + 4, "selector")):toBe(".facet-sheet >> .facet-panel::UIStroke")
		t:expect(at(quieted, "rules", base + 5, "selector"))
			:toBe(".facet-button::UIStroke, .facet-stepper-button::UIStroke")
		t:expect(at(quieted, "rules", base + 5, "properties", "Thickness")):toBe(1)
		t:expect(at(quieted, "rules", base + 5, "properties", "Transparency")):toBe(0.5)
		t:expect(at(quieted, "rules", base + 5, "properties", "Color")):toEqual({ role = "hairline" })
		local controlsOnly: Facet.ThemeDefinition = {
			identity = { id = "controls-only" },
			finish = { edge = { width = 0, controls = { width = 2 } }, depth = { lift = 0, glow = 0, sheen = 0 } },
		}
		local bare = themes.define(controlsOnly)
		t:expect(at(bare, "rules", base + 1, "selector"))
			:toBe(".facet-button::UIStroke, .facet-stepper-button::UIStroke")
		local unknownRole: Facet.ThemeDefinition = {
			identity = { id = "wrong" },
			finish = {
				edge = { width = 2, controls = { role = "nope" } },
				depth = { lift = 0, glow = 0, sheen = 0 },
			},
		}
		local _, wrong = themes.define(unknownRole)
		t:expect(wrong.ok):toBe(false)
		t:expect(at(neon, "style", "themes", 1, "extra", "chromeGradient", "panel", "alpha", 1, "v")):toBe(0.25)
		local raised: Facet.ThemeDefinition = {
			identity = { id = "raised" },
			finish = {
				edge = { width = 3, role = "content" },
				depth = {
					lift = 4,
					side = 4,
					blur = 0,
					glow = 0,
					sheen = 0,
					role = "content",
					strength = 1,
					controls = true,
				},
			},
		}
		local block = themes.define(raised)
		t:expect(at(block, "style", "shadows", "finish", "offset")):toEqual({ x = { offset = 4 }, y = { offset = 4 } })
		t:expect(at(block, "style", "shadows", "finish", "blurRadius")):toEqual({ offset = 0 })
		t:expect(at(block, "style", "shadows", "finish", "transparency")):toBe(0)
		t:expect(at(block, "chrome", "control", "shadow")):toBe("finish")
		local function refused(finish: unknown): { [string]: boolean }
			local definition = { identity = { id = "bad" }, finish = finish }
			local package, report = Nodes.invoke(themes.define, definition)
			local fields: { [string]: boolean } = { accepted = package ~= nil }
			for _, item in report.errors do
				fields[item.field] = true
			end
			return fields
		end
		t:expect(refused({ edge = { width = 1 } })):toEqual({ accepted = false, ["finish.depth"] = true })
		t:expect(refused({ edge = {}, depth = { lift = 0, glow = 0 } })):toEqual({
			accepted = false,
			["finish.edge.width"] = true,
			["finish.depth.sheen"] = true,
		})
		t:expect(refused({ edge = { width = 1, role = "plasma" }, depth = { lift = 0, glow = 2, sheen = 0 } }))
			:toEqual({
				accepted = false,
				["finish.edge.role"] = true,
			})
		t:expect(refused({ edge = { width = 0 }, depth = { lift = 2, glow = 2, sheen = 0 } })):toEqual({
			accepted = false,
			["finish.depth"] = true,
		})
	end)

	require("./review_advisories")(harness)

	require("./review_numerals")(harness)

	require("./review_painted_bounds")(harness)

	require("./review_edges")(harness)
end
