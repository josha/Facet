--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local fadeKit = require("./lib/fade")
	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local Compose = require("./native_card_fixtures").Compose
	local UDim2 = require("./lib/native_engine").types.UDim2
	local styleRules = require("./lib/style_rules")
	local cardSpec = require("./native_card_fixtures").cardSpec
	local mount = require("./native_card_fixtures").mount
	local plate = require("./native_card_fixtures").plate
	local hover = require("./native_card_fixtures").hover
	local geometryWorld = require("./native_card_fixtures").geometryWorld
	local case = Cases.bdd(it, "native_card::native Card::")

	case("takes the line and the shadow of a plate that the theme names", function()
		local definition: Facet.ThemeDefinition = {
			identity = { id = "plated-cards" },
			finish = { look = "hard", plates = { row = { edge = { width = 2 }, depth = { lift = 3 } } } },
		}
		local package = assert((Nodes.invoke(Facet.themes.define, definition)))
		local options: ControlOptions = { motionLevel = "none", theme = package }
		local function line(world: worlds.World, node: GuiObject, property: string)
			local _, sheet = Nodes.mount(world.runtime, function()
				return Facet.themes.createStyleSheet(world.runtime, package, { types = world.engine.types })
			end, world.engine.new("Folder"), "StyleSheet")
			return styleRules.resolve(sheet, node, property, "UIStroke")
		end
		local function drop(node: GuiObject): number?
			local shadow = Nodes.maybe(node:FindFirstChild("ChromeShadow"), "UIShadow")
			return if shadow then shadow.Offset.Y.Offset else nil
		end

		local still, stillCard = mount({ glyph = "star", title = "Taro Milk", layout = "row", plate = "row" }, options)
		local stillBody = Nodes.as(stillCard:FindFirstChild("Body"), "Frame")
		expect(line(still, stillBody, "Thickness")):toBe(2)
		expect(line(still, stillBody, "Transparency")):toBe(0)
		expect(drop(stillBody)):toBe(3)
		still.stop()

		local words, wordsCard = mount({ title = "Notes", plate = "row" }, options)
		expect(line(words, wordsCard, "Thickness")):toBe(2)
		expect(line(words, Nodes.as(wordsCard:FindFirstChild("Body"), "Frame"), "Transparency")):toBe(1)
		expect(drop(wordsCard)):toBe(3)
		local paddings = 0
		for _, child in wordsCard:GetChildren() do
			paddings += if child:IsA("UIPadding") then 1 else 0
		end
		expect(paddings):toBe(1)
		words.stop()

		local pressed, pressedCard = mount({
			glyph = "star",
			title = "Mango Pop",
			layout = "row",
			plate = "row",
			onActivate = function() end,
		}, options)
		local pressedBody = Nodes.as(pressedCard:FindFirstChild("Body"), "TextButton")
		expect(pressedBody.ClassName):toBe("TextButton")
		expect(line(pressed, pressedBody, "Thickness")):toBe(2)
		expect(line(pressed, pressedBody, "Transparency")):toBe(0)
		expect(drop(pressedBody)):toBe(3)
		pressed.stop()

		local off, offCard = mount({
			glyph = "star",
			title = "Sold out",
			layout = "row",
			plate = "row",
			enabled = false,
			onActivate = function() end,
		}, options)
		expect(line(off, Nodes.as(offCard:FindFirstChild("Body"), "TextButton"), "Transparency")):toBe(0.6)
		off.stop()

		local tap, tapCard = mount({ title = "Tap me", onActivate = function() end }, options)
		expect(line(tap, tapCard, "Thickness")):toBe(3)
		expect(line(tap, Nodes.as(tapCard:FindFirstChild("Body"), "TextButton"), "Transparency")):toBe(1)
		tap.stop()

		local plain, plainCard = mount({ glyph = "star", title = "Plain", layout = "row" }, options)
		local plainBody = Nodes.as(plainCard:FindFirstChild("Body"), "Frame")
		expect(line(plain, plainBody, "Thickness")):toBe(3)
		expect(drop(plainBody)):toBeNil()
		plain.stop()

		local ok, problem = pcall(function()
			mount({ title = "Wrong", plate = "card" }, options)
		end)
		expect(ok):toBe(false)
		expect(
			string.find(tostring(problem), "Facet UI.Card: the theme has no plate named card. It has: row", 1, true)
				~= nil
		):toBe(true)
	end)

	case("clears a reactive badge icon while its label stays visible", function()
		local initialIcon: string? = "rbxassetid://7"
		local icon = Compose.cell(initialIcon)
		local world = worlds.new(function(UI: FacetControls)
			return UI.Badge { label = "Owned", icon = icon }
		end)
		local image = assert(world.screen:FindFirstChildWhichIsA("ImageLabel", true))
		expect(image.Image ~= ""):toBe(true)
		icon:set(nil)
		expect(image.Image):toBe("")
		expect(world.get("Label", "TextLabel").Text):toBe("Owned")
		world.stop()
	end)

	it("text card overlays keep a backing plate while touch retains the in-flow paint", function(_own, check)
		local world = geometryWorld("automatic")
		check:defer(world.stop)
		local _, sheet = Nodes.mount(world.runtime, function()
			return Facet.themes.createStyleSheet(world.runtime, Facet.themes.neutralPackage(), {
				types = world.engine.types,
			})
		end, world.engine.new("Folder"), "StyleSheet")
		local plateLayer = world.get("Plate", "Frame")
		expect(styleRules.resolve(sheet, plateLayer, "BackgroundTransparency")):toBe(0)
		expect(
			styleRules.resolve(
				sheet,
				world.get("Body", "TextButton", world.get("Actions", "Frame")),
				"BackgroundTransparency"
			)
		):toBe(1)
		world.engine.environment.poke(world.input, "TouchEnabled", true)
		expect(styleRules.resolve(sheet, world.get("Plate", "Frame"), "BackgroundTransparency")):toBe(1)
		world.engine.environment.poke(world.input, "TouchEnabled", false)
		expect(styleRules.resolve(sheet, world.get("Plate", "Frame"), "BackgroundTransparency")):toBe(0)
	end)

	it("automatic actions overlay the bottom without adding measured height", function(_own, check)
		local world, controls = geometryWorld("automatic")
		check:defer(world.stop)
		local card, plain, reveal =
			world.get("Actions", "Frame"), world.get("Plain", "Frame"), world.get("Reveal", "Frame")
		local height = plain.AbsoluteSize.Y
		expect(height > 0):toBe(true)
		expect(card.AbsoluteSize.Y):toBe(height)
		expect(assert(reveal.Parent):IsA("Folder")):toBe(true)
		expect(reveal.AnchorPoint):toBe(world.V2(0, 1))
		expect(reveal.Position):toBe(UDim2.fromScale(0, 1))
		expect(reveal.ZIndex > world.get("Body", "TextButton", card).ZIndex):toBe(true)
		expect(reveal.AbsolutePosition.Y + reveal.AbsoluteSize.Y):toBe(card.AbsolutePosition.Y + height)
		expect(reveal.Interactable):toBe(false)
		expect(fadeKit.of(reveal)):toBe(1)
		hover(card, true)
		assert(world.layout).step()
		expect(reveal.Interactable):toBe(true)
		expect(fadeKit.of(reveal)):toBe(0)
		expect(card.AbsoluteSize.Y):toBe(height)
		hover(card, false)
		expect(assert(controls.enterActions)()):toBe(true)
		expect(world.gui.SelectedObject):toBe(world.get("Primary", "TextButton"))
		expect(reveal.Interactable):toBe(true)
	end)

	it("always actions keep their measured height in the layout", function(_own, check)
		local world = geometryWorld("always")
		check:defer(world.stop)
		local card, plain, reveal =
			world.get("Actions", "Frame"), world.get("Plain", "Frame"), world.get("Reveal", "Frame")
		expect(reveal.Parent):toBe(card)
		expect(reveal.AnchorPoint):toBe(world.V2(0, 0))
		expect(reveal.Interactable):toBe(true)
		expect(fadeKit.of(reveal)):toBe(0)
		expect(card.AbsoluteSize.Y > plain.AbsoluteSize.Y):toBe(true)
		expect(reveal.AbsolutePosition.Y >= world.get("Body", "TextButton", card).AbsoluteSize.Y):toBe(true)
	end)

	it("touch moves automatic actions into the layout and pointer restores the overlay", function(_own, check)
		local world = geometryWorld("automatic")
		check:defer(world.stop)
		local card, plain, reveal =
			world.get("Actions", "Frame"), world.get("Plain", "Frame"), world.get("Reveal", "Frame")
		for _, source in { "TouchEnabled", "PreferredInput" } do
			world.engine.environment.poke(
				world.input,
				source,
				if source == "TouchEnabled" then true else world.engine.types.Enum.PreferredInput.Touch
			)
			assert(world.layout).step()
			reveal = world.get("Reveal", "Frame")
			expect(reveal.Parent):toBe(card)
			expect(reveal.AnchorPoint):toBe(world.V2(0, 0))
			expect(reveal.Interactable):toBe(true)
			expect(fadeKit.of(reveal)):toBe(0)
			expect(card.AbsoluteSize.Y > plain.AbsoluteSize.Y):toBe(true)
			world.engine.environment.poke(
				world.input,
				source,
				if source == "TouchEnabled" then false else world.engine.types.Enum.PreferredInput.KeyboardAndMouse
			)
			assert(world.layout).step()
			reveal = world.get("Reveal", "Frame")
			expect(card.AbsoluteSize.Y):toBe(plain.AbsoluteSize.Y)
			expect(assert(reveal.Parent):IsA("Folder")):toBe(true)
			expect(reveal.Interactable):toBe(false)
		end
	end)

	it("repeated touch switches own one card layout and one reveal without leaks", function(_own, check)
		local world, card = mount(cardSpec({}))
		check:defer(function()
			world.stop()
			expect(world.engine.census().live):toBe(0)
			expect(world.engine.census().connections):toBe(0)
		end)
		local layout = assert(card:FindFirstChildWhichIsA("UIListLayout"))
		hover(card, true)
		hover(card, false)
		local pointerCensus = world.engine.census()
		local touchCensus: { live: number, connections: number }? = nil
		local previous = Nodes.as(plate(world), "Frame")
		for _ = 1, 5 do
			for _, touch in { true, false } do
				world.engine.environment.poke(world.input, "TouchEnabled", touch)
				local layouts = 0
				for _, child in card:GetChildren() do
					if child:IsA("UIListLayout") then
						layouts += 1
					end
				end
				expect(layouts):toBe(1)
				expect(card:FindFirstChildWhichIsA("UIListLayout")):toBe(layout)
				expect(#world.all("Reveal", "GuiObject", card)):toBe(1)
				local current = plate(world)
				expect(current ~= previous):toBe(true)
				expect(previous.Parent):toBe(nil)
				expect(current.Parent == card):toBe(touch)
				hover(card, true)
				expect(plate(world)):toBe(current)
				hover(card, false)
				previous = current
				local census = world.engine.census()
				if touch and touchCensus == nil then
					touchCensus = census
				end
				local expected = if touch then assert(touchCensus) else pointerCensus
				expect(census.live):toBe(expected.live)
				expect(census.connections):toBe(expected.connections)
			end
		end
	end)

	case("shows a text card with no art when image and artwork are absent", function()
		local world, card = mount({ title = "Sport Motor", caption = "250 Coins" })
		expect(world.get("Artwork", "ImageLabel").Visible):toBe(false)
		expect(world.get("Artwork", "ImageLabel").Size):toBe(UDim2.new(1, 0, 0, 0))
		expect(assert(world.get("Title", "TextLabel"):FindFirstChildWhichIsA("UIPadding")).PaddingTop.Offset > 0):toBe(
			true
		)
		expect(world.get("Caption", "TextLabel").Text):toBe("250 Coins")
		expect(table.find(card:GetTags(), "facet-card-text") ~= nil):toBe(true)
		expect(table.find(card:GetTags(), "facet-panel") ~= nil):toBe(true)
		expect(card:FindFirstChildWhichIsA("UIPadding") ~= nil):toBe(true)
		world.stop()
	end)

	case("draws a glyph large in the art frame: an emoji as scaled text and an icon name as a square icon", function()
		local world = mount({ title = "Potion", glyph = "\u{1F9EA}" })
		local art = world.get("Artwork", "ImageLabel")
		expect(art.Visible):toBe(true)
		local glyph = Nodes.as(art:FindFirstChild("Glyph"), "TextLabel")
		expect(glyph.ClassName):toBe("TextLabel")
		expect(glyph.TextScaled):toBe(true)
		expect(glyph.Size):toBe(UDim2.fromScale(1, 0.75))
		world.stop()
		local named = mount({ title = "Bag", glyph = "bag" })
		local frame = Nodes.as(named.get("Artwork", "ImageLabel"):FindFirstChild("Glyph"), "Frame")
		expect(frame.ClassName):toBe("Frame")
		expect(frame.Size):toBe(UDim2.fromScale(0.75, 0.75))
		expect(assert(frame:FindFirstChildWhichIsA("UIAspectRatioConstraint")).AspectRatio):toBe(1)
		expect(frame:FindFirstChild("Icon") ~= nil):toBe(true)
		named.stop()
		local pictured, card = mount({ title = "Coins", glyph = "bag", image = "rbxassetid://1" })
		expect(card:FindFirstChild("Glyph", true)):toBe(nil)
		pictured.stop()
		expect(function()
			mount({ title = "Coins", glyph = "rbxassetid://1" })
		end):toThrow("glyph must be an icon name or an emoji")
	end)

	case("lays a row card out as a short row: square art at the start, text beside it, one line each", function()
		local world, card = mount({ title = "Potion", caption = "x2", glyph = "\u{1F9EA}", layout = "row" })
		local art = world.get("Artwork", "ImageLabel")
		expect(assert(art.Parent).Name):toBe("Leading")
		expect(art.Visible):toBe(true)
		expect(art.Size.X.Scale):toBe(0)
		expect(art.Size.X.Offset > 0):toBe(true)
		expect(art.Size.X.Offset):toBe(art.Size.Y.Offset)
		expect(assert(art:FindFirstChildWhichIsA("UIAspectRatioConstraint")).AspectRatio):toBe(1)
		local glyph = Nodes.as(art:FindFirstChild("Glyph"), "TextLabel")
		expect(glyph.Size):toBe(UDim2.fromScale(1, 1))
		local title = world.get("Title", "TextLabel")
		local padding = assert(title:FindFirstChildWhichIsA("UIPadding"))
		expect(padding.PaddingLeft.Offset > art.Size.X.Offset):toBe(true)
		expect(padding.PaddingTop.Offset > 0):toBe(true)
		expect(world.get("RowFloor", "UISizeConstraint").MinSize.Y >= art.Size.Y.Offset):toBe(true)
		expect(table.find(card:GetTags(), "facet-card-text")):toBe(nil)
		world.stop()
		expect(function()
			Nodes.invoke(mount, { title = "Coins", layout = "side" })
		end):toThrow("layout must be stack or row")
	end)

	case("puts the always-shown action of a row card at the trailing end while the title has room", function()
		local world, card = mount({
			title = "Potion",
			caption = "x2",
			glyph = "\u{1F9EA}",
			layout = "row",
			reveal = "always",
			primaryAction = { label = "Buy", onActivate = function() end },
		})
		local action = world.get("Reveal", "Frame")
		expect(assert(action.Parent).Name):toBe("ActionBeside")
		expect(action.AnchorPoint.X):toBe(1)
		expect(world.get("Primary", "TextButton"):FindFirstChildWhichIsA("UIFlexItem")):toBe(nil)
		world.resize(action, 96, 44)
		world.resize(card, 420, 72)
		local padding = assert(world.get("Title", "TextLabel"):FindFirstChildWhichIsA("UIPadding"))
		expect(padding.PaddingRight.Offset > 96):toBe(true)
		local floor = world.get("RowFloor", "UISizeConstraint").MinSize.Y
		expect(assert(world.get("Reveal", "Frame").Parent).Name):toBe("ActionBeside")
		world.resize(card, 260, 72)
		local below = world.get("Reveal", "Frame")
		expect(below.Parent):toBe(card)
		expect(world.get("Primary", "TextButton"):FindFirstChildWhichIsA("UIFlexItem") ~= nil):toBe(true)
		expect(padding.PaddingRight.Offset < 96):toBe(true)
		expect(floor - world.get("RowFloor", "UISizeConstraint").MinSize.Y > 0):toBe(true)
		world.resize(card, 420, 72)
		expect(assert(world.get("Reveal", "Frame").Parent).Name):toBe("ActionBeside")
		world.stop()
	end)

	case("omits absent caption and action-cancel resources", function()
		local world, _, controls = mount({ image = "rbxassetid://1", title = "Course" })
		expect(world.find("Caption")):toBe(nil)
		expect(world.find("FacetCardCancel")):toBe(nil)
		expect(assert(controls.enterActions)()):toBe(false)
		world.stop()
		expect(world.engine.census().connections):toBe(0)
	end)

	case("leaves the reveal row out of a card with nothing to reveal so its plate ends at its body", function()
		local reveals: { "automatic" | "always" } = { "automatic", "always" }
		for _, reveal in reveals do
			local caption = Compose.cell("Friends playing")
			local world, root = mount({
				image = "rbxassetid://1",
				title = "Course",
				caption = caption,
				reveal = reveal,
			})
			local laidOut: { string } = {}
			for _, child in root:GetChildren() do
				if child:IsA("GuiObject") then
					table.insert(laidOut, child.Name)
				end
			end
			expect((table.concat(laidOut, ","))):toBe("Body")
			expect((world.find("Reveal"))):toBeNil()
			expect((world.find("Plate"))):toBeNil()
			expect((world.findAction("CardCancel"))):toBeNil()
			local titleInset = assert(Nodes.as(world.find("Title"), "TextLabel"):FindFirstChildWhichIsA("UIPadding"))
			local captionInset =
				assert(Nodes.as(world.find("Caption"), "TextLabel"):FindFirstChildWhichIsA("UIPadding"))
			expect(titleInset.PaddingBottom.Offset):toBe(0)
			expect(captionInset.PaddingBottom.Offset > 0):toBe(true)
			caption:set("")
			expect(titleInset.PaddingBottom.Offset):toBe(captionInset.PaddingBottom.Offset)
			caption:set("Friends playing")
			expect(titleInset.PaddingBottom.Offset):toBe(0)
			world.stop()
		end
		local acting = cardSpec({})
		acting.caption = nil
		local world, root = mount(acting)
		expect(assert(Nodes.as(plate(world), "Frame").Parent).Parent):toBe(root)
		expect(fadeKit.layer(Nodes.as(world.find("Plate"), "Frame"))):toBe(plate(world))
		local actingTitle = assert(assert(root:FindFirstChild("Title", true)):FindFirstChildWhichIsA("UIPadding"))
		expect(actingTitle.PaddingBottom.Offset > 0):toBe(true)
		world.stop()
	end)

	case("shows a price, then nothing once owned, then a named check icon once equipped", function()
		local owned, equipped = Compose.cell(false), Compose.cell(false)
		local world = mount({
			image = "rbxassetid://1",
			title = "Comet",
			badges = {
				trailing = {
					label = function(use: FixtureComposeTypes.Use): string?
						return if use(owned) then nil else "3,400"
					end,
					icon = function(use: FixtureComposeTypes.Use): string?
						return if use(equipped) then "checkmark" elseif use(owned) then nil else "coin"
					end,
					name = "Equipped",
					status = "neutral",
				},
			},
		})
		local trailing = world.get("Trailing", "Frame", world.get("Badges", "Frame"))
		local function pill(): GuiObject?
			return trailing:FindFirstChildWhichIsA("GuiObject")
		end
		local function words(): string
			local found = pill()
			local label = if found then found:FindFirstChildWhichIsA("TextLabel", true) else nil
			return if label and label.Visible then label.Text else ""
		end
		expect(pill() ~= nil):toBe(true)
		expect(words()):toBe("3,400")
		owned:set(true)
		expect(pill()):toBeNil()
		equipped:set(true)
		expect(pill() ~= nil):toBe(true)
		expect(words()):toBe("")
		local named = Nodes.as((Nodes.as(pill(), "GuiObject")):FindFirstChild("Label", true), "TextLabel")
		expect(named and named:GetAttribute("AccessibleLabel")):toBe("Equipped")
		world.stop()
	end)
end
