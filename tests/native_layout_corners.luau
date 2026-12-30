--!strict
local Nodes = require("./lib/nodes")
type Sides = typeof(require("@repo/tools/typecheck/aliases").Sides)
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = Facet.Controls
	local Compose = require("./native_layout_fixtures").Compose
	local build = require("./native_layout_fixtures").build
	local child = require("./native_layout_fixtures").child
	local refusal = require("./native_layout_fixtures").refusal
	local mentions = require("./native_layout_fixtures").mentions

	describe("stack corners option", function()
		local scenario = Cases.bdd(it, "native_layout::stack corners option::")
		type Corners = number | "pill" | "square" | "control" | "panel"
		local function measure(root: Instance): string
			local found = Nodes.maybe(child(Nodes.as(root, "Frame"), "UICorner"), "UICorner")
			local padding = Nodes.maybe(child(Nodes.as(root, "Frame"), "UIPadding"), "UIPadding")
			local parts = { if found then `{found.CornerRadius.Scale},{found.CornerRadius.Offset}` else "theme" }
			for _, side in { "Top", "Right", "Bottom", "Left" } do
				table.insert(parts, if padding then tostring(Nodes.insets(padding)[side].Offset) else "-")
			end
			return table.concat(parts, " ")
		end
		local function shaped(make: (FacetControls) -> Instance): string
			local root, _, stop = build(nil, function(UI)
				return make(UI)
			end)
			local text = measure(root)
			stop()
			return text
		end

		scenario("rounds a pill plate and grows its long sides to half its short side", function()
			local root, engine, stop = build(nil, function(UI)
				local padding: Sides = { top = 4, bottom = 4, left = 8, right = 8 }
				return UI.HStack "Readout" {
					surface = "panel",
					corners = "pill",
					padding = padding,
				}
			end)
			local V2 = engine.types.Vector2
			expect(measure(root)):toBe("1,0 4 8 4 8")
			engine.environment.poke(root, "AbsoluteSize", V2.new(96, 28))
			expect(measure(root)):toBe("1,0 4 14 4 14")
			engine.environment.poke(root, "AbsoluteSize", V2.new(28, 96))
			expect(measure(root)):toBe("1,0 14 8 14 8")
			stop()
		end)

		scenario("keeps a pill plate as round as a pill Button when the theme has square pills", function()
			local square = Facet.themes.neutralPackage()
			square.metrics.radii.pill = 0
			local root, engine, stop = build({ theme = square }, function(UI)
				return UI.HStack "Row" {
					surface = "panel",
					corners = "pill",
					UI.Button "Boost" { label = "Boost", corners = "pill" },
				}
			end)
			local plate = Nodes.as(child(root, "UICorner"), "UICorner")
			local button = Nodes.as(child(assert(root:FindFirstChild("Boost")), "UICorner"), "UICorner")
			expect(plate.CornerRadius):toBe(engine.types.UDim.new(1, 0))
			expect(plate.CornerRadius):toBe(button.CornerRadius)
			stop()
		end)

		scenario("tags a pill plate so the buttons inside it hover in its shape", function()
			local corners = Compose.cell<<Corners>>("pill")
			local root, _, stop = build(nil, function(UI)
				return UI.HStack "Bar" {
					surface = "panel",
					corners = corners,
					UI.Button "Menu" { name = "Menu", icon = "menu", onActivate = function() end },
				}
			end)
			expect(root:HasTag("facet-stack-pill")):toBe(true)
			corners:set("panel")
			expect(root:HasTag("facet-stack-pill")):toBe(false)
			stop()
		end)

		scenario("takes a theme radius name or a pixel radius and clears content from it", function()
			expect(shaped(function(UI): Instance
				local padding: Sides = { top = 4, bottom = 4, left = 8, right = 8 }
				return UI.HStack "Wide" {
					surface = "surface",
					corners = "panel",
					padding = padding,
				}
			end)):toBe("0,12 4 12 4 12")
			expect(shaped(function(UI): Instance
				local padding: Sides = { top = 4, bottom = 4, left = 8, right = 8 }
				return UI.HStack "Tight" {
					surface = "panel",
					corners = "control",
					padding = padding,
				}
			end)):toBe("0,8 4 8 4 8")
			expect(shaped(function(UI): Instance
				return UI.HStack "Tile" { surface = "pane", corners = 10, padding = 4 }
			end)):toBe("0,10 4 10 4 10")
			expect(shaped(function(UI): Instance
				local padding: Sides = { top = 4, bottom = 4, left = 8, right = 8 }
				return UI.HStack "Flat" {
					surface = "panel",
					corners = "square",
					padding = padding,
				}
			end)):toBe("0,0 4 8 4 8")
			expect(shaped(function(UI): Instance
				return UI.VStack "Bare" { surface = "panel", corners = 6 }
			end)):toBe("0,6 - - - -")
		end)

		scenario("keeps the theme corner and padding of a stack without corners", function()
			local root, _, stop = build(nil, function(UI)
				local padding: Sides = { top = 4, bottom = 4, left = 8, right = 8 }
				return UI.HStack "Steps" {
					surface = "panel",
					padding = padding,
				}
			end)
			expect(measure(root)):toBe("theme 4 12 4 12")
			expect(root:FindFirstChild("CornerUnit")):toBe(nil)
			stop()
			expect(shaped(function(UI): Instance
				return UI.VStack "Pane" { surface = "pane", padding = 4 }
			end)):toBe("theme 4 4 4 4")
		end)

		scenario("follows a corners cell with the corner and the padding", function()
			local corners = Compose.cell<<Corners>>("panel")
			local root, engine, stop = build(nil, function(UI)
				local padding: Sides = { top = 4, bottom = 4, left = 8, right = 8 }
				return UI.HStack "Live" {
					surface = "panel",
					corners = corners,
					padding = padding,
				}
			end)
			expect(measure(root)):toBe("0,12 4 12 4 12")
			corners:set("square")
			expect(measure(root)):toBe("0,0 4 8 4 8")
			engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(96, 30))
			corners:set("pill")
			expect(measure(root)):toBe("1,0 4 15 4 15")
			stop()
		end)

		scenario("follows the theme radius of a corners name when the theme changes", function()
			local theme = Compose.cell(Facet.themes.neutralPackage())
			local root, _, stop = build({ theme = theme }, function(UI)
				local padding: Sides = { top = 4, bottom = 4, left = 8, right = 8 }
				return UI.HStack "Themed" {
					surface = "surface",
					corners = "panel",
					padding = padding,
				}
			end)
			expect(measure(root)):toBe("0,12 4 12 4 12")
			local rounder = Facet.themes.neutralPackage()
			rounder.metrics.radii.panel = 20
			theme:set(rounder)
			expect(measure(root)):toBe("0,20 4 20 4 20")
			expect(root:FindFirstChild("CornerUnit")):toBe(nil)
			stop()
		end)

		scenario("refuses corners without a surface and an unknown corner value", function()
			local bare = refusal(function(UI): Instance
				return UI.VStack "Bare" { corners = "pill" }
			end)
			expect(mentions(bare, "corners need a surface")):toBe(true)
			local odd = refusal(function(UI): Instance
				return Nodes.named(UI.VStack "Odd", { surface = "panel", corners = "round" })
			end)
			expect(mentions(odd, "corners must be pill, square, control, panel")):toBe(true)
			local negative = refusal(function(UI): Instance
				return UI.VStack "Negative" { surface = "panel", corners = -2 }
			end)
			expect(mentions(negative, "corners must be pill, square, control, panel")):toBe(true)
		end)

		scenario("rounds a Group mask and a ZStack with the same corner names", function()
			local theme = Compose.cell(Facet.themes.neutralPackage())
			local shape = Compose.cell<<Corners>>("pill")
			local root, _, stop = build({ theme = theme }, function(UI)
				return UI.VStack "Holder" {
					UI.Group "Mask" { corners = shape, width = 64, height = 64 },
					UI.ZStack "Portrait" { corners = "panel", width = 64, height = 64 },
					UI.ZStack "Plain" { width = 64, height = 64 },
				}
			end)
			local mask = assert(root:FindFirstChild("Mask"))
			local portrait = assert(root:FindFirstChild("Portrait"))
			expect(mask.ClassName):toBe("CanvasGroup")
			local maskCorner = Nodes.as(assert(mask:FindFirstChild("Corners")), "UICorner")
			local portraitCorner = Nodes.as(assert(portrait:FindFirstChild("Corners")), "UICorner")
			expect(tostring(maskCorner.CornerRadius)):toBe("1, 0")
			expect(tostring(portraitCorner.CornerRadius)):toBe("0, 12")
			shape:set("square")
			expect(tostring(maskCorner.CornerRadius)):toBe("0, 0")
			local rounder = Facet.themes.neutralPackage()
			rounder.metrics.radii.panel = 20
			theme:set(rounder)
			expect(tostring(portraitCorner.CornerRadius)):toBe("0, 20")
			expect(assert(root:FindFirstChild("Plain")):FindFirstChild("Corners")):toBe(nil)
			stop()
			local odd = refusal(function(UI): Instance
				return Nodes.named(UI.Group "Odd", { corners = "round" })
			end)
			expect(mentions(odd, "Facet Group: corners must be pill, square, control, panel")):toBe(true)
		end)
	end)

	describe("stack surface chrome and status", function()
		local scenario = Cases.bdd(it, "native_layout::stack surface chrome and status::")
		type Status = "neutral" | "info" | "success" | "warning" | "error" | "accent" | "voice" | "contrast"
		local styleRules = require("./lib/style_rules")

		scenario("gives a panel stack the theme's panel chrome, such as its shadow", function()
			local package = Facet.themes.neutralPackage()
			assert(package.chrome).panel = { kind = "native", shadow = "raised" }
			local panel, _, stop = build({ theme = package }, function(UI)
				return UI.VStack "Card" { surface = "panel", padding = "m", UI.Text { text = "A" } }
			end)
			expect(panel:FindFirstChildWhichIsA("UIShadow") ~= nil):toBe(true)
			stop()
			local plain, _, stopPlain = build({ theme = package }, function(UI)
				return UI.VStack "Plain" { padding = "m", UI.Text { text = "A" } }
			end)
			expect(plain:FindFirstChildWhichIsA("UIShadow")):toBe(nil)
			stopPlain()
			local bare, _, stopBare = build(nil, function(UI)
				return UI.VStack "Bare" { surface = "panel", padding = "m", UI.Text { text = "A" } }
			end)
			expect(bare:FindFirstChildWhichIsA("UIShadow")):toBe(nil)
			stopBare()
		end)

		scenario(
			"tints a status stack and the text, icons and progress inside it, and follows a status change",
			function()
				local status = Compose.cell<<Status?>>("warning")
				local root, engine, stop, runtime = build(nil, function(UI)
					return UI.VStack "Tag" {
						surface = "panel",
						status = status,
						padding = "s",
						UI.VStack "Inner" {
							UI.Text "Count" { text = "5 / 20" },
							UI.ProgressView "Bin" { value = 0.5 },
						},
					}
				end)
				local _, sheet = Nodes.mount(runtime, function()
					return Facet.themes.createStyleSheet(
						runtime,
						Facet.themes.neutralPackage(),
						{ types = engine.types }
					)
				end, engine.new("Folder"), "StyleSheet")
				local count = Nodes.as(root:FindFirstChild("Count", true), "TextLabel")
				local fill = Nodes.as(root:FindFirstChild("Fill1", true), "Frame")
				expect(root:HasTag("facet-status-surface")):toBe(true)
				expect(root:HasTag("facet-status-warning")):toBe(true)
				expect(styleRules.resolve(sheet, root, "BackgroundColor3")):toBe("$FacetColor_warning")
				expect(styleRules.resolve(sheet, count, "TextColor3")):toBe("$FacetColor_onWarning")
				expect(styleRules.resolve(sheet, fill, "BackgroundColor3")):toBe("$FacetColor_onWarning")
				status:set("success")
				expect(root:HasTag("facet-status-warning")):toBe(false)
				expect(styleRules.resolve(sheet, count, "TextColor3")):toBe("$FacetColor_onSuccess")
				status:set(nil)
				expect(root:HasTag("facet-status-surface")):toBe(false)
				expect(root:HasTag("facet-status-success")):toBe(false)
				expect(styleRules.resolve(sheet, count, "TextColor3")):toBe("$FacetColor_content")
				stop()
			end
		)
	end)

	describe("stack ground", function()
		local scenario = Cases.bdd(it, "native_layout::stack ground::")
		local cardPaint = { x0 = 16, y0 = 16, x1 = 376, y1 = 166, width = 392, height = 182 }
		local function sides(root: GuiObject): { number }
			local pad = Nodes.as(child(root, "UIPadding"), "UIPadding")
			return { pad.PaddingTop.Offset, pad.PaddingRight.Offset, pad.PaddingBottom.Offset, pad.PaddingLeft.Offset }
		end

		scenario("draws the art behind the stack and keeps it out of the list", function()
			local art: GuiObject? = nil
			local root, engine, stop = build(nil, function(UI)
				local made = UI.Image "CardArt" { image = "rbxassetid://1", scaleMode = "stretch" }
				art = made
				return UI.VStack "WordCard" { ground = made, UI.Text "Word" { text = "LIGHTHOUSE" } }
			end)
			local bed = Nodes.as(root:FindFirstChild("Ground", true), "Frame")
			local drawn = assert(art)
			expect(bed ~= nil):toBe(true)
			expect((bed:HasTag("facet-art-ground"))):toBe(true)
			expect(bed.ZIndex):toBe(0)
			expect(drawn.Parent):toBe(bed)
			expect(drawn.Size):toBe(engine.types.UDim2.fromScale(1, 1))
			drawn.Size = engine.types.UDim2.fromOffset(66, 66)
			expect(drawn.Size):toBe(engine.types.UDim2.fromScale(1, 1))
			expect(drawn.ZIndex):toBe(0)
			expect(assert(bed:FindFirstAncestorWhichIsA("Folder")).Parent):toBe(root)
			expect(root:FindFirstChild("Word") ~= nil):toBe(true)
			expect(root:FindFirstChild("CardArt")):toBe(nil)
			expect(sides(Nodes.as(root, "Frame"))):toEqual({ 0, 0, 0, 0 })
			stop()
			local refused = refusal(function(UI)
				return Nodes.invoke(UI.VStack, { ground = "rbxassetid://1" })
			end)
			expect((mentions(refused, "ground must be one GuiObject"))):toBe(true)
			local refusedLayers = refusal(function(UI)
				return Nodes.invoke(UI.ZStack, { ground = "rbxassetid://1" })
			end)
			expect((mentions(refusedLayers, "ground must be one GuiObject"))):toBe(true)
		end)

		scenario("starts the padding of a sized stack at the paint of a stretched ground", function()
			local root, engine, stop = build(nil, function(UI)
				return UI.VStack "WordCard" {
					width = 392,
					height = 182,
					padding = 8,
					ground = UI.Image {
						image = "rbxassetid://1",
						scaleMode = "stretch",
						paintRect = cardPaint,
					},
					UI.Text { text = "LIGHTHOUSE" },
				}
			end)
			local V2 = engine.types.Vector2
			engine.environment.poke(root, "AbsoluteSize", V2.new(392, 182))
			expect(sides(Nodes.as(root, "Frame"))):toEqual({ 24, 24, 24, 24 })
			engine.environment.poke(root, "AbsoluteSize", V2.new(196, 91))
			expect(sides(Nodes.as(root, "Frame"))):toEqual({ 16, 16, 16, 16 })
			stop()
		end)

		scenario("solves the padding of a hugging stack so that the ground keeps its margin share", function()
			local root, engine, stop = build(nil, function(UI)
				return UI.VStack "Note" {
					ground = UI.Image {
						image = "rbxassetid://1",
						scaleMode = "stretch",
						paintRect = { x0 = 20, y0 = 10, x1 = 180, y1 = 90, width = 200, height = 100 },
					},
					UI.Text { text = "Start drawing!" },
				}
			end)
			local V2 = engine.types.Vector2
			engine.environment.poke(root, "AbsoluteSize", V2.new(160, 80))
			expect(sides(Nodes.as(root, "Frame"))):toEqual({ 10, 20, 10, 20 })
			engine.environment.poke(root, "AbsoluteSize", V2.new(200, 100))
			expect(sides(Nodes.as(root, "Frame"))):toEqual({ 10, 20, 10, 20 })
			stop()
		end)

		scenario("keeps the margins of a sliced ground at every size and adds none without paintRect", function()
			local root, engine, stop = build(nil, function(UI)
				return UI.HStack "Note" {
					padding = "s",
					ground = UI.Image {
						image = "rbxassetid://1",
						scaleMode = "slice",
						sliceCenter = { x0 = 24, y0 = 24, x1 = 104, y1 = 104 },
						paintRect = { x0 = 4, y0 = 4, x1 = 120, y1 = 116, width = 128, height = 128 },
					},
					UI.Text { text = "Guesses land here" },
				}
			end)
			local V2 = engine.types.Vector2
			engine.environment.poke(root, "AbsoluteSize", V2.new(300, 90))
			expect(sides(Nodes.as(root, "Frame"))):toEqual({ 12, 16, 20, 12 })
			engine.environment.poke(root, "AbsoluteSize", V2.new(120, 60))
			expect(sides(Nodes.as(root, "Frame"))):toEqual({ 12, 16, 20, 12 })
			stop()
			local plain, plainEngine, stopPlain = build(nil, function(UI)
				return UI.ZStack "Stamp" {
					padding = 6,
					ground = UI.Image { image = "rbxassetid://1", scaleMode = "stretch" },
					UI.Text { text = "TIME UP" },
				}
			end)
			plainEngine.environment.poke(plain, "AbsoluteSize", plainEngine.types.Vector2.new(120, 60))
			expect(sides(Nodes.as(plain, "Frame"))):toEqual({ 6, 6, 6, 6 })
			stopPlain()
		end)

		scenario("pads a ZStack to the paint and the review reads the ground as built beside its texts", function()
			local root, engine, stop = build(nil, function(UI)
				return UI.ZStack "WordCard" {
					width = 392,
					height = 182,
					ground = UI.Image "CardArt" {
						image = "rbxassetid://1",
						scaleMode = "stretch",
						paintRect = cardPaint,
					},
					UI.Text "Word" { text = "LIGHTHOUSE" },
				}
			end)
			engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(392, 182))
			expect(sides(Nodes.as(root, "Frame"))):toEqual({ 16, 16, 16, 16 })
			local snapshot = Facet.review.collect({ root = root })
			local card, image, word
			for _, element in snapshot.elements do
				local leaf = string.match(element.path, "[^%.]+$")
				if leaf == "WordCard" then
					card = element
				elseif leaf == "CardArt" then
					image = element
				elseif leaf == "Word" then
					word = element
				end
			end
			expect(assert(image).parent):toBe(assert(card).index)
			expect(assert(word).parent):toBe(assert(card).index)
			expect(assert(image).z):toBe(0)
			stop()
		end)
	end)
end
