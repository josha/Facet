--!strict
local Nodes = require("./lib/nodes")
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
	harness:case("a control whose edge or shadow reaches its neighbor is reported", function(t)
		local add, snapshot = scene()
		local board = add(nil, "Frame", 100, 100, 400, 300, { opaque = true })
		local key = add(board, "TextButton", 120, 120, 44, 44, { text = "+", interactive = true })
		local sell = add(board, "TextButton", 120, 172, 360, 76, { text = "Sell 1 jar", interactive = true })
		t:expect(rules(Rules.analyze(snapshot()))["touching-controls"]):toBe(nil)
		local inked = snapshot()
		inked.elements[key].outset = { left = 3, top = 3, right = 7, bottom = 9 }
		inked.elements[sell].outset = { left = 4, top = 4, right = 8, bottom = 10 }
		local report = Rules.analyze(inked)
		t:expect(rules(report)["touching-controls"]):toBe(1)
		t:expect(report.fixes["touching-controls"] ~= nil):toBe(true)
		local inside = snapshot()
		inside.elements[key].outset = { left = 0, top = 0, right = 4, bottom = 6 }
		inside.elements[sell].outset = nil
		t:expect(rules(Rules.analyze(inside))["touching-controls"]):toBe(nil)
		local tight = snapshot()
		tight.elements[key].outset = { left = 0, top = 0, right = 4, bottom = 6 }
		tight.elements[sell].rect.y = 168
		t:expect(rules(Rules.analyze(tight))["touching-controls"]):toBe(1)
		local nested, both = scene()
		local outer = nested(nil, "TextButton", 100, 100, 200, 80, { interactive = true })
		nested(outer, "TextButton", 150, 180, 40, 20, { interactive = true })
		local kin = both()
		kin.elements[outer].outset = { left = 4, top = 4, right = 4, bottom = 4 }
		t:expect(rules(Rules.analyze(kin))["touching-controls"]):toBe(nil)
	end)

	harness:case("a text that its row pushes off the screen is reported", function(t)
		local add, snapshot = scene()
		local row = add(nil, "Frame", 1624, 100, 276, 56)
		add(row, "TextLabel", 1684, 110, 252, 19, { text = "1. Driver" })
		local lap = add(row, "TextLabel", 1944, 110, 252, 15, { text = "Lap 1 / 2" })
		local report = Rules.analyze(snapshot())
		t:expect(rules(report)["offscreen-text"]):toBe(1)
		t:expect(string.find(report.text, '"Lap 1 / 2" is outside the screen', 1, true) ~= nil):toBe(true)
		t:expect(report.fixes["offscreen-text"] ~= nil):toBe(true)
		local hidden = snapshot()
		hidden.elements[lap].visible = false
		t:expect(rules(Rules.analyze(hidden))["offscreen-text"]):toBe(nil)
		hidden.elements[lap].visible = true
		local clipped = snapshot()
		clipped.elements[row].clips = true
		t:expect(rules(Rules.analyze(clipped))["offscreen-text"]):toBe(nil)
		local parked, parkedSnapshot = scene()
		local panel = parked(nil, "Frame", 1930, 100, 300, 400)
		parked(panel, "TextLabel", 1950, 110, 200, 19, { text = "Waiting panel" })
		t:expect(rules(Rules.analyze(parkedSnapshot()))["offscreen-text"]):toBe(nil)
	end)

	harness:case("a Composition that does not fit a phone is reported with its regions", function(t)
		local add, snapshot = scene()
		local hub = add(nil, "Frame", 0, 0, 1920, 1080)
		local fitting = snapshot()
		t:expect(rules(Rules.analyze(fitting))["composition-unfit"]):toBe(nil)
		local unfit = snapshot()
		unfit.elements[hub].unfit = "358 by 812: Destinations, Race"
		local report = Rules.analyze(unfit)
		t:expect(rules(report)["composition-unfit"]):toBe(1)
		t:expect(string.find(report.text, "Destinations, Race", 1, true) ~= nil):toBe(true)
	end)

	harness:case("a Composition whose parts are only too close is a medium finding", function(t)
		local add, snapshot = scene()
		local hub = add(nil, "Frame", 0, 0, 1920, 1080)
		local close = snapshot()
		close.elements[hub].unfit = "240 by 600 now: Actions, Go (Actions is 4 px too close to Go)"
		close.elements[hub].gapOnly = true
		local finding = Rules.analyze(close).findings[1]
		t:expect(finding.rule):toBe("composition-unfit")
		t:expect(finding.severity):toBe("medium")
	end)

	harness:case("a region that hides with no mark is reported, louder when it hides now", function(t)
		local add, snapshot = scene()
		local hub = add(nil, "Frame", 0, 0, 1920, 1080)
		for _, pair in { { "240 by 600 now", "medium" }, { "448 by 298", "low" } } do
			local gone = snapshot()
			gone.elements[hub].hidden = `{pair[1]}: Radio (300 by 90)`
			local report = Rules.analyze(gone)
			t:expect(rules(report)["region-hidden"]):toBe(1)
			t:expect(report.findings[1].severity):toBe(pair[2])
			t:expect(report.fixes["region-hidden"] ~= nil):toBe(true)
		end
	end)

	harness:case("a text that does not fit its box is reported", function(t)
		local add, snapshot = scene()
		local card = add(nil, "Frame", 100, 100, 300, 80, { opaque = true })
		local ink = { x = 120, y = 120, width = 160, height = 24 }
		add(card, "TextLabel", 120, 120, 160, 24, { text = "Short", ink = ink })
		t:expect(rules(Rules.analyze(snapshot()))["cut-text"]):toBe(nil)
		add(card, "TextLabel", 120, 150, 160, 24, {
			text = "Captain Longname",
			ink = { x = 120, y = 150, width = 160, height = 24 },
			cut = true,
		})
		t:expect(rules(Rules.analyze(snapshot()))["cut-text"]):toBe(1)
	end)

	harness:case("a HUD button that spells out a standard command is reported, a sheet button is not", function(t)
		local add, snapshot = scene()
		local hud = add(nil, "Frame", 0, 0, 1920, 1080)
		local region = add(hud, "Frame", 1700, 20, 200, 140)
		local shop = add(region, "TextButton", 1700, 20, 120, 44, { interactive = true })
		add(shop, "TextLabel", 1710, 30, 60, 24, { text = "Shop" })
		local stats = add(region, "TextButton", 1700, 70, 180, 44, { interactive = true })
		add(stats, "TextLabel", 1710, 80, 140, 24, { text = "Lifetime Stats" })
		local race = add(region, "TextButton", 1700, 120, 120, 44, { interactive = true })
		add(race, "TextLabel", 1710, 130, 60, 24, { text = "Race" })
		local sheet = add(nil, "Frame", 600, 300, 600, 400)
		local close = add(sheet, "TextButton", 620, 620, 120, 44, { interactive = true })
		add(close, "TextLabel", 630, 630, 60, 24, { text = "Settings" })
		t:expect(rules(Rules.analyze(snapshot()))["worded-command"]):toBe(nil)
		local placed = snapshot()
		placed.elements[region].region = true
		local report = Rules.analyze(placed)
		t:expect(rules(report)["worded-command"]):toBe(2)
		t:expect(string.find(report.text, 'icon = "bag"', 1, true) ~= nil):toBe(true)
		t:expect(string.find(report.text, 'icon = "trophy"', 1, true) ~= nil):toBe(true)
		t:expect(report.fixes["worded-command"] ~= nil):toBe(true)
	end)

	harness:case("a HUD whose top row moved below a corner is reported", function(t)
		local add, snapshot = scene()
		local hud = add(nil, "Frame", 0, 0, 389, 704)
		t:expect(rules(Rules.analyze(snapshot()))["top-row-stacked"]):toBe(nil)
		local stacked = snapshot()
		stacked.elements[hud].stacked = true
		local report = Rules.analyze(stacked)
		t:expect(rules(report)["top-row-stacked"]):toBe(1)
		t:expect(report.fixes["top-row-stacked"] ~= nil):toBe(true)
	end)

	harness:case("controls taller than their scroll area are one oversized target for each area", function(t)
		local add, snapshot = scene()
		local page = add(nil, "Frame", 0, 0, 749, 389)
		local list = add(page, "ScrollingFrame", 16, 148, 713, 167, { clips = true })
		add(list, "TextButton", 16, 148, 348, 290, { text = "Kart 1", interactive = true })
		add(list, "TextButton", 380, 148, 348, 290, { text = "Kart 2", interactive = true })
		local report = Rules.analyze(snapshot())
		local detail = "2 control(s) up to 290 px tall in a scroll area 167 px tall"
		t:expect(rules(report)["oversized-target"]):toBe(1)
		t:expect(string.find(report.text, "medium rule(s): each one names", 1, true) ~= nil):toBe(true)
		t:expect(string.find(report.text, detail, 1, true) ~= nil):toBe(true)
		t:expect(report.fixes["oversized-target"] ~= nil):toBe(true)
	end)

	harness:case("a control that fits its scroll area, or has none, is not an oversized target", function(t)
		local add, snapshot = scene()
		local page = add(nil, "Frame", 0, 0, 749, 389)
		local list = add(page, "ScrollingFrame", 16, 148, 713, 167, { clips = true })
		add(list, "TextButton", 16, 148, 348, 150, { text = "Kart 1", interactive = true })
		add(list, "TextButton", 16, 640, 348, 150, { text = "Kart 9", interactive = true })
		add(page, "TextButton", 16, 16, 348, 600, { text = "Poster", interactive = true })
		add(list, "TextButton", 16, 148, 348, 290, { text = "Hidden", interactive = true, visible = false })
		t:expect(rules(Rules.analyze(snapshot()))["oversized-target"]):toBe(nil)
	end)

	harness:case("a reveal mark that does not name its region is reported", function(t)
		local add, snapshot = scene()
		local hud = add(nil, "Frame", 0, 0, 1920, 1080)
		local mark = add(hud, "Frame", 20, 20, 28, 20)
		local zone = add(hud, "TextButton", 1800, 20, 44, 44, { interactive = true })
		t:expect(rules(Rules.analyze(snapshot()))["unnamed-reveal"]):toBe(nil)
		local unnamed = snapshot()
		unnamed.elements[mark].reveal = "Wallet"
		unnamed.elements[zone].reveal = "Identity, Hub"
		local report = Rules.analyze(unnamed)
		t:expect(rules(report)["unnamed-reveal"]):toBe(2)
		t:expect(string.find(report.text, "it holds Identity, Hub", 1, true) ~= nil):toBe(true)
		t:expect(report.fixes["unnamed-reveal"] ~= nil):toBe(true)
		unnamed.elements[mark].visible = false
		unnamed.elements[zone].visible = false
		t:expect(rules(Rules.analyze(unnamed))["unnamed-reveal"]):toBe(nil)
	end)

	harness:case("a subject image counts toward the used area of a surface", function(t)
		local add, snapshot = scene()
		local page = add(nil, "Frame", 0, 0, 1920, 1080, { opaque = true })
		add(page, "TextLabel", 40, 40, 300, 30, { text = "Pulse", size = 40, bold = true })
		add(page, "TextLabel", 40, 90, 300, 20, { text = "Grip", size = 16 })
		add(page, "ViewportFrame", 500, 100, 1300, 900, { image = true })
		t:expect(rules(Rules.analyze(snapshot()))["stranded-content"]):toBe(nil)
	end)

	harness:case("a parent cycle does not stop the analysis", function(t)
		local add, snapshot = scene()
		add(2, "Frame", 0, 0, 400, 400, { opaque = true })
		add(1, "TextLabel", 0, 0, 400, 20, { text = "Coins · 40" })
		t:expect(#Rules.analyze(snapshot()).findings >= 1):toBe(true)
	end)

	harness:case("a malformed snapshot is refused", function(t)
		local ok = pcall(function()
			Nodes.invoke(Rules.analyze, {})
		end)
		t:expect(ok):toBe(false)
	end)

	harness:case("collect reads styled text, role tags, fills and effective visibility from instances", function(t)
		local engineLib = require("./lib/native_engine")
		local Facet = require("../src")
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local UI = Facet.controls(runtime, { types = engine.types })
		local screen = engine.new("ScreenGui")
		local stop = runtime.mount(function()
			return UI.VStack "Card" {
				UI.Text "Value" { text = "1000", textRole = "numeral" },
				UI.Text "Label" { text = "Wins 0 · Losses 0", textRole = "caption" },
				UI.Text "Hidden" { text = "Hidden 0 · 0", Visible = false },
			}
		end, screen)
		local V2 = engine.types.Vector2
		local card = assert(screen:FindFirstChild("Card", true))
		for _, name in { "Value", "Label", "Hidden" } do
			local node = card:FindFirstChild(name)
			assert(node)
			engine.environment.poke(node, "AbsolutePosition", V2.new(10, 10))
			engine.environment.poke(node, "AbsoluteSize", V2.new(200, 40))
		end
		engine.environment.poke(card, "AbsolutePosition", V2.new(10, 10))
		engine.environment.poke(card, "AbsoluteSize", V2.new(200, 40))
		local review = require("../src/ui/review")
		local snapshot = review.collect({ root = screen })
		local byName: { [string]: Rules.ReviewElement } = {}
		for _, element in snapshot.elements do
			byName[string.match(element.path, "([^%.]+)$") or element.path] = element
		end
		t:expect(byName.Value ~= nil):toBe(true)
		t:expect((assert(byName.Value.text)).content):toBe("1000")
		t:expect((assert(byName.Value.text)).role):toBe("numeral")
		t:expect((assert(byName.Label.text)).role):toBe("caption")
		t:expect(byName.Hidden.visible):toBe(false)
		t:expect(byName.Value.parent):toBe(byName.Card.index)
		local report = review.analyze(snapshot)
		local joined = 0
		for _, finding in report.findings do
			if finding.rule == "joined-facts" then
				joined += 1
			end
		end
		t:expect(joined):toBe(1)
		stop()
		runtime:dispose()
	end)

	harness:case("collect counts the art of a skin as built in the part that wears the skin", function(t)
		local engineLib = require("./lib/native_engine")
		local engine = engineLib.new()
		local V2 = engine.types.Vector2
		local screen = engine.new("ScreenGui")
		local function part(class: string, name: string, parent: Instance): Instance
			local node = engine.new(class)
			node.Name = name
			node.Parent = parent
			engine.environment.poke(node, "AbsolutePosition", V2.new(0, 0))
			engine.environment.poke(node, "AbsoluteSize", V2.new(749, 331))
			return node
		end
		local panel = part("Frame", "Panel", screen)
		panel:AddTag("facet-skinned")
		local boundary = part("Frame", "SkinBoundary", part("CanvasGroup", "Fade", panel))
		local art = part("ImageLabel", "Art", part("Frame", "Skin", part("Frame", "SkinBounds", boundary)))
		local artImage = Nodes.as(art, "ImageLabel")
		artImage.Image = "rbxassetid://1"
		art:AddTag("facet-skin-art")
		local loose = part("ImageLabel", "Loose", part("Frame", "Holder", part("Frame", "Plain", screen)))
		local looseImage = Nodes.as(loose, "ImageLabel")
		looseImage.Image = "rbxassetid://1"
		loose:AddTag("facet-skin-art")
		local review = require("../src/ui/review")
		local snapshot = review.collect({ root = screen })
		local byName: { [string]: Rules.ReviewElement } = {}
		for _, element in snapshot.elements do
			byName[string.match(element.path, "([^%.]+)$") or element.path] = element
		end
		t:expect(byName.Art.parent):toBe(byName.Panel.index)
		t:expect(byName.Loose.parent):toBe(byName.Holder.index)
	end)

	harness:case("flags wrapped multi-word text crushed into a narrow vertical sliver as high", function(t)
		local clippedScroll: Rules.ReviewElement = {
			index = 1,
			parent = nil,
			class = "ScrollingFrame",
			path = "Sheet.Scroll",
			rect = { x = 100, y = 80, width = 500, height = 600 },
			visible = true,
			interactive = false,
			clips = true,
			fill = { r = 0.08, g = 0.1, b = 0.16 },
			fillTransparency = 0,
			image = false,
		}
		local crushedText: Rules.ReviewElement = {
			index = 2,
			parent = 1,
			class = "TextLabel",
			path = "Sheet.Scroll.Details.Description",
			rect = { x = 560, y = 120, width = 26, height = 210 },
			visible = true,
			interactive = false,
			fill = { r = 0, g = 0, b = 0 },
			fillTransparency = 1,
			image = false,
			text = {
				content = "Balanced neon street racer tuned for responsive cornering.",
				size = 14,
				bold = false,
				color = { r = 0.9, g = 0.95, b = 1 },
				transparency = 0,
			},
		}
		local normalText: Rules.ReviewElement = {
			index = 3,
			parent = 1,
			class = "TextLabel",
			path = "Sheet.Scroll.Details.Normal",
			rect = { x = 120, y = 120, width = 240, height = 60 },
			visible = true,
			interactive = false,
			fill = { r = 0, g = 0, b = 0 },
			fillTransparency = 1,
			image = false,
			text = {
				content = "Balanced neon street racer tuned for responsive cornering.",
				size = 14,
				bold = false,
				color = { r = 0.9, g = 0.95, b = 1 },
				transparency = 0,
			},
		}
		local report = Rules.analyze({
			width = 1920,
			height = 1080,
			elements = { clippedScroll, crushedText, normalText },
		})
		local found = false
		for _, finding in report.findings do
			if finding.rule == "crushed-text" then
				t:expect(finding.severity):toBe("high")
				t:expect(finding.path):toBe("Sheet.Scroll.Details.Description")
				found = true
			end
		end
		t:expect(found):toBe(true)
	end)
end
