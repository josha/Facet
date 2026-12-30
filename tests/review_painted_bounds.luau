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
	harness:case("collect takes painted bounds from paintRect, then from the pixels in Studio", function(t)
		type Fake = { [string]: unknown }
		local reads = 0
		local function vector(x: number, y: number): Fake
			return { X = x, Y = y }
		end
		local function editable(
			width: number,
			height: number,
			left: number,
			top: number,
			right: number,
			bottom: number
		): Fake
			return {
				Size = vector(width, height),
				ReadPixelsBuffer = function(_: Fake, position: Fake, size: Fake): buffer
					local fromX, fromY = assert(position.X), assert(position.Y)
					local wide, tall = size.X, size.Y
					assert(type(wide) == "number" and type(tall) == "number")
					assert(type(fromX) == "number" and type(fromY) == "number")
					local pixels = buffer.create(wide * tall * 4)
					for y = 0, tall - 1 do
						for x = 0, wide - 1 do
							local sourceX, sourceY = fromX + x, fromY + y
							if sourceX >= left and sourceX < right and sourceY >= top and sourceY < bottom then
								buffer.writeu8(pixels, (y * wide + x) * 4 + 3, 255)
							end
						end
					end
					return pixels
				end,
				Destroy = function() end,
			}
		end
		local function world(studio: boolean): Fake
			local services: { [string]: Fake } = {
				Workspace = { CurrentCamera = { ViewportSize = vector(749, 389) } },
				RunService = {
					IsStudio = function(): boolean
						return studio
					end,
				},
				AssetService = {
					CreateEditableImageAsync = function(_: Fake, content: unknown): Fake
						reads += 1
						assert(content ~= "locked", "no permission to load asset")
						return editable(392, 182, 16, 16, 376, 166)
					end,
				},
			}
			return {
				GetService = function(_: Fake, name: string): Fake?
					return services[name]
				end,
			}
		end
		local function node(class: string, name: string, properties: Fake, kids: { Fake }?): Fake
			local made: Fake = table.clone(properties)
			made.ClassName, made.Name = class, name
			made.IsA = function(_: Fake, asked: string): boolean
				return asked == class or (asked == "GuiObject" and class ~= "ScreenGui")
			end
			made.GetChildren = function(): { Fake }
				return kids or {}
			end
			made.GetFullName = function(): string
				return "Gui." .. name
			end
			return made
		end
		local function image(name: string, uri: string, attributes: Fake?, crop: { Fake }?): Fake
			return node("ImageLabel", name, {
				AbsolutePosition = vector(258, 18),
				AbsoluteSize = vector(200, 62),
				Image = uri,
				ImageContent = if uri == "rbxassetid://locked" then "locked" else uri,
				ImageRectOffset = if crop then crop[1] else vector(0, 0),
				ImageRectSize = if crop then crop[2] else vector(0, 0),
				ScaleType = { Name = "Stretch" },
				GetAttribute = function(_: Fake, key: string): unknown
					return if attributes then attributes[key] else nil
				end,
			})
		end
		local function paintOf(game: Fake, child: Fake): Rules.ReviewRect?
			local screen = node("ScreenGui", "Screen", {
				FindFirstAncestorWhichIsA = function(): Fake
					return game
				end,
			}, { child })
			screen.IsA = function(_: Fake, asked: string): boolean
				return asked == "ScreenGui" or asked == "LayerCollector"
			end
			local review = require("../src/ui/review")
			local snapshot = Nodes.invoke(review.collect, { root = screen })
			return snapshot.elements[1].paint
		end
		local studio = world(true)
		local measured = paintOf(studio, image("Card", "rbxassetid://card"))
		t:expect(measured ~= nil):toBe(true)
		local paint = assert(measured)
		t:expect(math.abs(paint.x - (258 + 16 * 200 / 392)) < 0.01):toBe(true)
		t:expect(math.abs(paint.y - (18 + 16 * 62 / 182)) < 0.01):toBe(true)
		t:expect(math.abs(paint.width - 360 * 200 / 392) < 0.01):toBe(true)
		t:expect(math.abs(paint.height - 150 * 62 / 182) < 0.01):toBe(true)
		t:expect(reads):toBe(1)
		paintOf(studio, image("CardAgain", "rbxassetid://card"))
		t:expect(reads):toBe(1)
		t:expect(paintOf(studio, image("Locked", "rbxassetid://locked"))):toBe(nil)
		t:expect(paintOf(world(false), image("Live", "rbxassetid://live"))):toBe(nil)
		local declared = paintOf(
			world(false),
			image("Declared", "rbxassetid://locked", {
				FacetPaintRect = { Min = vector(98, 0), Max = vector(294, 182) },
				FacetSourceSize = vector(392, 182),
			})
		)
		t:expect(declared):toEqual({ x = 308, y = 18, width = 100, height = 62 })
		local declaredInStudio = paintOf(
			studio,
			image("DeclaredCard", "rbxassetid://card", {
				FacetPaintRect = { Min = vector(98, 0), Max = vector(294, 182) },
				FacetSourceSize = vector(392, 182),
			})
		)
		t:expect(declaredInStudio):toEqual(declared)
		local cropped =
			paintOf(studio, image("Cropped", "rbxassetid://sheet", nil, { vector(196, 91), vector(196, 91) }))
		t:expect(cropped ~= nil):toBe(true)
		local part = assert(cropped)
		t:expect(math.abs(part.x - 258) < 0.01):toBe(true)
		t:expect(math.abs(part.width - 180 * 200 / 196) < 0.01):toBe(true)
		t:expect(math.abs(part.y - 18) < 0.01):toBe(true)
		t:expect(math.abs(part.height - 75 * 62 / 91) < 0.01):toBe(true)
	end)

	harness:case("collect measures the parts from the top of the screen, past the engine GUI inset", function(t)
		type Fake = { [string]: unknown }
		local function vector(x: number, y: number): Fake
			return { X = x, Y = y }
		end
		local function node(class: string, name: string, properties: Fake, kids: { Fake }?): Fake
			local made: Fake = table.clone(properties)
			made.ClassName, made.Name = class, name
			made.IsA = function(_: Fake, asked: string): boolean
				return asked == class
					or (asked == "GuiObject" and class ~= "ScreenGui")
					or (asked == "LayerCollector" and class == "ScreenGui")
			end
			made.GetChildren = function(): { Fake }
				return kids or {}
			end
			made.GetFullName = function(): string
				return "Gui." .. name
			end
			return made
		end
		local function collect(inset: Fake?, glass: Fake?): Rules.ReviewSnapshot
			local services: { [string]: Fake } = {
				Workspace = { CurrentCamera = { ViewportSize = vector(749, 389) } },
			}
			if inset then
				services.GuiService = {
					GetGuiInset = function(): (Fake, Fake)
						return inset, vector(0, 0)
					end,
					GetInsetArea = if glass
						then function(): Fake
							return glass
						end
						else nil,
				}
			end
			local game: Fake = {
				GetService = function(_: Fake, name: string): Fake?
					return services[name]
				end,
			}
			local words = node("TextLabel", "Say", {
				AbsolutePosition = vector(46, 304),
				AbsoluteSize = vector(134, 24),
				Text = "Play with me? Pleeease?",
				TextSize = 18,
				TextBounds = vector(134, 24),
				BackgroundTransparency = 1,
			})
			local plate = node("Frame", "Words", {
				AbsolutePosition = vector(16, 294),
				AbsoluteSize = vector(194, 51),
				BackgroundTransparency = 0,
				BackgroundColor3 = { R = 1, G = 0.95, B = 0.88 },
			}, { words })
			local screen = node("ScreenGui", "Screen", {
				FindFirstAncestorWhichIsA = function(): Fake
					return game
				end,
			}, { plate })
			local review = require("../src/ui/review")
			return Nodes.invoke(review.collect, { root = screen })
		end
		local raised = collect(vector(0, 58))
		t:expect(raised.height):toBe(389)
		t:expect(raised.elements[1].rect.y):toBe(352)
		t:expect(raised.elements[2].rect.y):toBe(362)
		local findings = Rules.analyze(raised).findings
		local cut = 0
		for _, finding in findings do
			if finding.rule == "cut-at-edge" then
				cut += 1
			end
		end
		t:expect(cut):toBe(1)
		t:expect(collect(nil).elements[1].rect.y):toBe(294)
		local notched = collect(vector(0, 58), { Min = vector(-47, -58), Max = vector(796, 331) })
		t:expect(notched.width):toBe(843)
		t:expect(notched.height):toBe(389)
		t:expect(notched.elements[1].rect.x):toBe(63)
		t:expect(notched.elements[1].rect.y):toBe(352)
	end)

	harness:case("a text that runs past an outlined box is reported, also on a larger plate", function(t)
		local function escaped(snapshot: Rules.ReviewSnapshot): number
			local count = 0
			for _, finding in Rules.analyze(snapshot).findings do
				if finding.rule == "escaped-text" then
					count += 1
				end
			end
			return count
		end
		local add, snapshot = scene()
		local card = add(nil, "Frame", 400, 300, 300, 300, { opaque = true })
		local spot = add(card, "Frame", 500, 400, 40, 40)
		add(spot, "TextLabel", 488, 414, 64, 12, {
			text = "SPECTATOR ROW",
			size = 12,
			ink = { x = 488, y = 414, width = 64, height = 12 },
		})
		t:expect(escaped(snapshot())):toBe(0)
		local framed = snapshot()
		framed.elements[spot].outlined = true
		t:expect(escaped(framed)):toBe(1)
		local inside = snapshot()
		inside.elements[spot].outlined = true
		inside.elements[3].rect = { x = 502, y = 414, width = 36, height = 12 }
		local words = assert(inside.elements[3].text)
		words.ink = { x = 502, y = 414, width = 36, height = 12 }
		t:expect(escaped(inside)):toBe(0)
	end)

	harness:case("a HUD control over the Jump button on touch is reported", function(t)
		local add, snapshot = scene()
		add(nil, "TextButton", 1600, 880, 300, 80, { text = "Enter race", interactive = true })
		local touched = snapshot()
		touched.touch = true
		t:expect(rules(Rules.analyze(touched))["touch-control-overlap"]):toBe(1)
		t:expect(rules(Rules.analyze(snapshot()))["touch-control-overlap"]):toBe(nil)
	end)

	harness:case("a text with no width inside a visible holder is reported", function(t)
		local add, snapshot = scene()
		local button = add(nil, "TextButton", 100, 100, 130, 75, { interactive = true })
		local row = add(button, "Frame", 112, 100, 106, 75)
		local facts = add(row, "Frame", 218, 100, 0, 52)
		add(facts, "TextLabel", 218, 100, 0, 16, { text = "Pulse / 01" })
		add(row, "TextLabel", 112, 150, 90, 16, { text = "Shown" })
		local report = Rules.analyze(snapshot())
		t:expect(rules(report)["collapsed-text"]):toBe(1)
		t:expect(string.find(report.text, '"Pulse / 01" has no width', 1, true) ~= nil):toBe(true)
		t:expect(report.fixes["collapsed-text"] ~= nil):toBe(true)
		local scrolled = snapshot()
		scrolled.elements[row].clips = true
		t:expect(rules(Rules.analyze(scrolled))["collapsed-text"]):toBe(1)
		scrolled.elements[row].clips = nil
		local folded = snapshot()
		folded.elements[facts].clips = true
		t:expect(rules(Rules.analyze(folded))["collapsed-text"]):toBe(nil)
		folded.elements[facts].clips = nil
		local hidden = snapshot()
		hidden.elements[facts].visible = false
		t:expect(rules(Rules.analyze(hidden))["collapsed-text"]):toBe(nil)
	end)

	harness:case("a text or a control that crosses the edge of the screen is reported", function(t)
		local add, snapshot = scene()
		local plate = add(nil, "Frame", 1500, 500, 480, 90, { opaque = true })
		local title = add(plate, "TextLabel", 1520, 520, 440, 40, { text = "DEALER WINS" })
		add(nil, "TextLabel", 100, 100, 300, 30, { text = "Inside" })
		local report = Rules.analyze(snapshot())
		t:expect(rules(report)["cut-at-edge"]):toBe(1)
		t:expect(string.find(report.text, '"DEALER WINS" crosses the edge of the screen', 1, true) ~= nil):toBe(true)
		t:expect(report.fixes["cut-at-edge"] ~= nil):toBe(true)
		t:expect(rules(report)["offscreen-text"]):toBe(nil)
		local scrolled = snapshot()
		scrolled.elements[plate].clips = true
		t:expect(rules(Rules.analyze(scrolled))["cut-at-edge"]):toBe(nil)
		scrolled.elements[plate].clips = nil
		t:expect(rules(Rules.analyze(scrolled))["cut-at-edge"]):toBe(1)
		local nudged = snapshot()
		nudged.elements[title].rect.x = 1483
		t:expect(rules(Rules.analyze(nudged))["cut-at-edge"]):toBe(nil)
		local chip, chips = scene()
		chip(nil, "TextButton", -30, 500, 90, 90, { interactive = true })
		local cut = Rules.analyze(chips())
		t:expect(rules(cut)["cut-at-edge"]):toBe(1)
		for _, finding in cut.findings do
			if finding.rule == "cut-at-edge" then
				t:expect(finding.severity):toBe("medium")
			end
		end
		local wide, bleed = scene()
		wide(nil, "TextButton", -40, 0, 2000, 80, { interactive = true })
		t:expect(rules(Rules.analyze(bleed()))["cut-at-edge"]):toBe(nil)
	end)

	harness:case(
		"a plate that crosses the edge of the screen is reported while its text stays on the screen",
		function(t)
			local function cuts(report: Rules.ReviewReport): { Rules.ReviewFinding }
				local found: { Rules.ReviewFinding } = {}
				for _, finding in report.findings do
					if finding.rule == "cut-at-edge" then
						table.insert(found, finding)
					end
				end
				return found
			end
			local add, snapshot = scene()
			local bubble = add(nil, "Frame", 140, 1000, 440, 120, { opaque = true })
			add(bubble, "TextLabel", 170, 1030, 380, 40, { text = "Play with me?" })
			local found = cuts(Rules.analyze(snapshot()))
			t:expect(#found):toBe(1)
			t:expect(found[1].severity):toBe("medium")
			local docked, sheet = scene()
			local panel = docked(nil, "Frame", 560, 700, 800, 400, { opaque = true })
			docked(panel, "TextLabel", 600, 740, 300, 40, { text = "Inventory" })
			t:expect(#cuts(Rules.analyze(sheet()))):toBe(0)
			local band, bar = scene()
			local strip = band(nil, "Frame", 0, 1000, 1920, 100, { opaque = true })
			band(strip, "TextLabel", 40, 1010, 300, 40, { text = "Ready" })
			t:expect(#cuts(Rules.analyze(bar()))):toBe(0)
			local blob, decor = scene()
			blob(nil, "Frame", -40, -40, 200, 200, { opaque = true })
			t:expect(#cuts(Rules.analyze(decor()))):toBe(0)
			local clear, inside = scene()
			local whole = clear(nil, "Frame", 140, 900, 440, 120, { opaque = true })
			clear(whole, "TextLabel", 170, 930, 380, 40, { text = "Play with me?" })
			t:expect(#cuts(Rules.analyze(inside()))):toBe(0)
			local row, crowded = scene()
			for i = 0, 2 do
				local card = row(nil, "Frame", 1800, 100 + i * 200, 200, 120, { opaque = true })
				row(card, "TextLabel", 1810, 110 + i * 200, 80, 30, { text = "Card " .. i })
			end
			row(nil, "TextLabel", 1700, 900, 400, 40, { text = "Collect your reward now" })
			local mixed = cuts(Rules.analyze(crowded()))
			local high = 0
			for _, finding in mixed do
				if finding.severity == "high" then
					high += 1
				end
			end
			t:expect(high):toBe(1)
			t:expect(#mixed):toBe(4)
			local once, single = scene()
			local cut = once(nil, "Frame", 1800, 100, 200, 120, { opaque = true })
			once(cut, "TextLabel", 1810, 110, 160, 30, { text = "Daily reward" })
			t:expect(#cuts(Rules.analyze(single()))):toBe(1)
		end
	)
end
