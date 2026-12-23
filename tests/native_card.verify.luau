--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local FixtureRoblox = require("@verify/src/roblox")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local FixtureMediaTypes = require("../src/ui/media_types")
	local FixtureContentTypes = require("../src/ui/content_types")
	local FixtureContentProps = require("../src/ui/content_props")

	local fadeKit = require("./lib/fade")
	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local Compose: ComposeModule = Facet.Compose
	local UDim2 = require("./lib/native_engine").types.UDim2
	local styleRules = require("./lib/style_rules")

	local function cardSpec(log: { string }): FixtureContentProps.CardSpec
		local command: FixtureNavigationTypes.MenuCommand = {
			id = "hide",
			label = "Not interested",
			onSelect = function()
				table.insert(log, "hide")
			end,
		}
		local spec: FixtureContentProps.CardSpec = {
			image = "rbxassetid://1",
			title = "Nebula Racers",
			caption = "Friends playing",
			onActivate = function()
				table.insert(log, "body")
			end,
			primaryAction = {
				label = "Play",
				onActivate = function()
					table.insert(log, "primary")
				end,
			},
			menu = {
				items = {
					command,
				},
			},
		}
		return spec
	end

	local function mount(
		spec: FixtureContentProps.CardSpec,
		options: ControlOptions?,
		touch: boolean?
	): (worlds.World, Frame, FixtureContentTypes.CardControls)
		local controls: FixtureContentTypes.CardControls = {}
		spec.controls = controls
		local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				Name = "Row",
				UI.Card "C"(spec),
				UI.Button { Name = "Next", label = "Next" },
			}
		end, options or { motionLevel = "none" })
		if touch then
			world.engine.environment.poke(world.input, "TouchEnabled", true)
		end
		return world, world.get("C", "Frame"), controls
	end

	local function attr(root: Frame, name: string)
		return root:GetAttribute("Facet" .. name)
	end

	local function plate(world: worlds.World)
		return world.get("Reveal", "Frame")
	end

	local function primary(world: worlds.World)
		return world.get("Primary", "TextButton")
	end

	local function more(world: worlds.World)
		return world.get("More", "TextButton")
	end

	local function hover(root: Frame, inside: boolean)
		Nodes.fire(if inside then root.MouseEnter else root.MouseLeave)
	end

	local function settle(world: worlds.World, seconds: number)
		for _ = 1, math.ceil(seconds * 60) do
			world.engine.heartbeat:Fire(1 / 60)
		end
	end

	local function lift(root: Frame): string
		local scale = Nodes.as(root:FindFirstChild("Lift"), "UIScale").Scale
		local shadow = Nodes.as(root:FindFirstChild("LiftShadow", true), "UIShadow")
		return `scale {math.floor(scale * 1000 + 0.5) / 1000} shadow {shadow ~= nil and shadow.Enabled == true}`
	end

	type CardRecord = { id: string, title: string }
	local function gridWorld(count: number, twoGrids: boolean?, reduced: boolean?)
		local log: { string } = {}
		local controlsByGrid: { [string]: { [string]: FixtureContentTypes.CardControls } } = { A = {}, B = {} }
		local cardsByGrid: { [string]: { [string]: Frame } } = { A = {}, B = {} }
		local sources: { [string]: FixtureComposeTypes.Value<{ CardRecord }> } = {
			A = Compose.cell((function()
				local out: { CardRecord } = {}
				for index = 1, count do
					out[index] = { id = `i{index}`, title = `Game {index}` }
				end
				return out
			end)()),
			B = Compose.cell({ { id = "i1", title = "Other 1" }, { id = "i2", title = "Other 2" } }),
		}
		local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
			local function grid(name: string)
				local controls, cards = controlsByGrid[name], cardsByGrid[name]
				local spec: Facet.KeyedCollectionSpec<CardRecord, string> = {
					Name = name,
					from = sources[name],
					key = "id",
					columns = 3,
					itemSize = 280,
					gap = 16,
					onActivate = function(_item: CardRecord, key: string)
						local entry = controls[key]
						if entry then
							assert(entry.enterActions)()
						end
					end,
					render = function(
						current: FixtureComposeTypes.ReadOnlyValue<CardRecord>,
						_placement: FixtureComposeTypes.ReadOnlyValue<FixtureComposeTypes.Placement>,
						key: FixtureComposeTypes.ReadOnlyValue<string>
					): GuiObject
						local entry: FixtureContentTypes.CardControls = {}
						local command: FixtureNavigationTypes.MenuCommand = {
							id = "hide",
							label = "Not interested",
							onSelect = function()
								table.insert(log, `hide:{key:peek()}`)
							end,
						}
						local card: Frame = UI.Card {
							Name = "Card",
							image = "rbxassetid://1",
							title = function(use: FixtureComposeTypes.Use)
								return use(current).title
							end,
							controls = entry,
							browseTarget = function()
								local node = cards[key:peek()]
								local content = if node then node.Parent else nil
								local hit = if content then content:FindFirstChild("RowHit") else nil
								return if hit and hit:IsA("GuiObject") then hit else nil
							end,
							primaryAction = {
								label = "Play",
								onActivate = function()
									table.insert(log, `play:{key:peek()}`)
								end,
							},
							menu = {
								items = {
									command,
								},
							},
						}
						local held: string? = nil
						local function forget()
							if held ~= nil and cards[held] == card then
								cards[held], controls[held] = nil, nil
							end
						end
						Compose.watch(function(use: FixtureComposeTypes.Use)
							forget()
							local now = use(key)
							held = now
							cards[now], controls[now] = card, entry
						end)
						Compose.cleanup(forget)
						return card
					end,
				}
				return UI.VirtualGrid(spec)
			end
			local children: { Facet.Child } = { grid("A") }
			if twoGrids then
				table.insert(children, grid("B"))
			end
			return Host.Frame { Name = "Page", table.unpack(children) }
		end, { motionLevel = if reduced ~= false then "none" else "normal" })
		for _, name in (if twoGrids then { "A", "B" } else { "A" }) :: { string } do
			local node = world.get(name, "ScrollingFrame")
			world.engine.environment.poke(node, "AbsoluteWindowSize", world.V2(900, 600))
		end
		return {
			world = world,
			log = log,
			sources = sources,
			controls = controlsByGrid,
			cards = cardsByGrid,
			hit = function(key: string, name: string?)
				local card = cardsByGrid[name or "A"][key]
				return card and card.Parent and card.Parent:FindFirstChild("RowHit")
			end,
			card = function(key: string, name: string?)
				return cardsByGrid[name or "A"][key]
			end,
		}
	end

	local function geometryWorld(reveal: "automatic" | "always"): (worlds.World, FixtureContentTypes.CardControls)
		local roots: { VerifyRoblox.Instance } = {}
		local controls: FixtureContentTypes.CardControls = {}
		local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				Size = UDim2.fromOffset(320, 800),
				UI.Card "Plain" {
					title = "Course",
					caption = "Friends playing",
					onActivate = function() end,
				},
				UI.Card "Actions" {
					title = "Course",
					caption = "Friends playing",
					onActivate = function() end,
					reveal = reveal,
					controls = controls,
					primaryAction = { label = "Play", onActivate = function() end },
				},
			}
		end, { motionLevel = "none" }, {
			layout = {
				roots = function()
					return roots
				end,
				viewport = function()
					return { X = 800, Y = 600 }
				end,
			},
		})
		table.insert(roots, FixtureRoblox.assertInstance(world.screen))
		assert(world.layout).step()
		return world, controls
	end

	describe("native Card", function()
		it("takes the line and the shadow of a plate that the theme names", {
			id = "native_card::native Card::takes the line and the shadow of a plate that the theme names",
			run = function()
				local definition: Facet.ThemeDefinition = {
					identity = { id = "plated-cards" },
					finish = { look = "hard", plates = { row = { edge = { width = 2 }, depth = { lift = 3 } } } },
				}
				local package = assert((Facet.themes.define(definition)))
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

				local still, stillCard =
					mount({ glyph = "star", title = "Taro Milk", layout = "row", plate = "row" }, options)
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
					string.find(
						tostring(problem),
						"Facet UI.Card: the theme has no plate named card. It has: row",
						1,
						true
					) ~= nil
				):toBe(true)
			end,
		})

		it("clears a reactive badge icon while its label stays visible", {
			id = "native_card::native Card::clears a reactive badge icon while its label stays visible",
			run = function()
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
			end,
		})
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

		it("shows a text card with no art when image and artwork are absent", {
			id = "native_card::native Card::shows a text card with no art when image and artwork are absent",
			run = function()
				local world, card = mount({ title = "Sport Motor", caption = "250 Coins" })
				expect(world.get("Artwork", "ImageLabel").Visible):toBe(false)
				expect(world.get("Artwork", "ImageLabel").Size):toBe(UDim2.new(1, 0, 0, 0))
				expect(
					assert(world.get("Title", "TextLabel"):FindFirstChildWhichIsA("UIPadding")).PaddingTop.Offset > 0
				):toBe(true)
				expect(world.get("Caption", "TextLabel").Text):toBe("250 Coins")
				expect(table.find(card:GetTags(), "facet-card-text") ~= nil):toBe(true)
				expect(table.find(card:GetTags(), "facet-panel") ~= nil):toBe(true)
				expect(card:FindFirstChildWhichIsA("UIPadding") ~= nil):toBe(true)
				world.stop()
			end,
		})

		it("draws a glyph large in the art frame: an emoji as scaled text and an icon name as a square icon", {
			id = "native_card::native Card::draws a glyph large in the art frame: an emoji as scaled text and an icon name as a square icon",
			run = function()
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
			end,
		})

		it("lays a row card out as a short row: square art at the start, text beside it, one line each", {
			id = "native_card::native Card::lays a row card out as a short row: square art at the start, text beside it, one line each",
			run = function()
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
					mount({ title = "Coins", layout = "side" :: never })
				end):toThrow("layout must be stack or row")
			end,
		})

		it("puts the always-shown action of a row card at the trailing end while the title has room", {
			id = "native_card::native Card::puts the always-shown action of a row card at the trailing end while the title has room",
			run = function()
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
			end,
		})

		it("omits absent caption and action-cancel resources", {
			id = "native_card::native Card::omits absent caption and action-cancel resources",
			run = function()
				local world, _, controls = mount({ image = "rbxassetid://1", title = "Course" })
				expect(world.find("Caption")):toBe(nil)
				expect(world.find("FacetCardCancel")):toBe(nil)
				expect(assert(controls.enterActions)()):toBe(false)
				world.stop()
				expect(world.engine.census().connections):toBe(0)
			end,
		})

		it("leaves the reveal row out of a card with nothing to reveal so its plate ends at its body", {
			id = "native_card::native Card::leaves the reveal row out of a card with nothing to reveal so its plate ends at its body",
			run = function()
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
					local titleInset =
						assert(Nodes.as(world.find("Title"), "TextLabel"):FindFirstChildWhichIsA("UIPadding"))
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
				local actingTitle =
					assert(assert(root:FindFirstChild("Title", true)):FindFirstChildWhichIsA("UIPadding"))
				expect(actingTitle.PaddingBottom.Offset > 0):toBe(true)
				world.stop()
			end,
		})

		it("shows a price, then nothing once owned, then a named check icon once equipped", {
			id = "native_card::native Card::shows a price, then nothing once owned, then a named check icon once equipped",
			run = function()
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
				local named = Nodes.as((pill() :: GuiObject):FindFirstChild("Label", true), "TextLabel")
				expect(named and named:GetAttribute("AccessibleLabel")):toBe("Equipped")
				world.stop()
			end,
		})

		it("moves the leading badge to the front of the caption when both badges do not fit, once", {
			id = "native_card::native Card::moves the leading badge to the front of the caption when both badges do not fit, once",
			run = function()
				local caption = Compose.cell("Spd 82")
				local world = mount({
					image = "rbxassetid://1",
					title = "Comet",
					caption = caption,
					badges = { leading = { label = "Rare", status = "accent" }, trailing = { label = "Owned" } },
				})
				local layer = world.get("Badges", "Frame")
				local poke = world.engine.environment.poke
				poke(
					assert(world.get("Leading", "Frame", layer):FindFirstChildWhichIsA("GuiObject")),
					"AbsoluteSize",
					world.V2(80, 24)
				)
				poke(
					assert(world.get("Trailing", "Frame", layer):FindFirstChildWhichIsA("GuiObject")),
					"AbsoluteSize",
					world.V2(90, 24)
				)
				poke(layer, "AbsoluteSize", world.V2(300, 160))
				local label = world.get("Caption", "TextLabel")
				expect(label.Text):toBe("Spd 82")
				poke(layer, "AbsoluteSize", world.V2(180, 100))
				expect(label.Text):toBe("Rare · Spd 82")
				caption:set("Rare Spd 82")
				expect(label.Text):toBe("Rare Spd 82")
				local leadPill = assert(world.get("Leading", "Frame", layer):FindFirstChildWhichIsA("GuiObject"))
				local trailPill = assert(world.get("Trailing", "Frame", layer):FindFirstChildWhichIsA("GuiObject"))
				poke(trailPill, "AbsoluteSize", world.V2(200, 24))
				expect(trailPill.Visible):toBe(false)
				expect(leadPill.Visible):toBe(true)
				expect(label.Text):toBe("Owned · Rare Spd 82")
				world.stop()
			end,
		})

		it("puts badges over the top corners of the art at theme spacing and follows their labels", {
			id = "native_card::native Card::puts badges over the top corners of the art at theme spacing and follows their labels",
			run = function()
				local function shown(holder: Instance): string
					local words: { string } = {}
					for _, node in holder:GetDescendants() do
						if node:IsA("TextLabel") and (node :: TextLabel).Text ~= "" then
							table.insert(words, (node :: TextLabel).Text)
						end
					end
					return table.concat(words, ",")
				end
				local label = Compose.cell("Owned" :: string?)
				local initialStatus: FixtureMediaTypes.Status = "success"
				local status = Compose.cell(initialStatus)
				local world = mount({
					image = "rbxassetid://1",
					title = "Course",
					badges = {
						leading = { label = "Rare", status = "accent" },
						trailing = { label = label, status = status, icon = "checkmark" },
					},
				})
				local layer = world.get("Badges", "Frame")
				expect(layer.Parent):toBe(world.get("Artwork", "ImageLabel"))
				expect(layer.Size):toBe(UDim2.fromScale(1, 1))
				expect(layer.ZIndex):toBe(2)
				local inset = assert(layer:FindFirstChildWhichIsA("UIPadding"))
				local gap = inset.PaddingTop.Offset
				expect(gap > 0):toBe(true)
				for _, side in { "Left", "Right", "Bottom" } do
					expect(Nodes.insets(inset)[side].Offset):toBe(gap)
				end
				local leading, trailing = world.get("Leading", "Frame", layer), world.get("Trailing", "Frame", layer)
				expect(leading.AnchorPoint):toBe(world.V2(0, 0))
				expect(leading.Position):toBe(UDim2.fromScale(0, 0))
				expect(trailing.AnchorPoint):toBe(world.V2(1, 0))
				expect(trailing.Position):toBe(UDim2.fromScale(1, 0))
				local poke = world.engine.environment.poke
				local leadPill = assert(leading:FindFirstChildWhichIsA("GuiObject"))
				local trailPill = assert(trailing:FindFirstChildWhichIsA("GuiObject"))
				poke(layer, "AbsoluteSize", world.V2(300, 160))
				poke(leadPill, "AbsoluteSize", world.V2(80, 24))
				poke(trailPill, "AbsoluteSize", world.V2(90, 24))
				local caption = world.get("Caption", "TextLabel")
				expect(leadPill.Visible):toBe(true)
				expect(caption.Visible):toBe(false)
				poke(layer, "AbsoluteSize", world.V2(180, 100))
				expect(leadPill.Visible):toBe(false)
				expect(caption.Visible):toBe(true)
				expect(caption.Text):toBe("Rare")
				poke(layer, "AbsoluteSize", world.V2(300, 160))
				expect(leadPill.Visible):toBe(true)
				expect(caption.Visible):toBe(false)
				expect((shown(leading))):toBe("Rare")
				expect((shown(trailing))):toBe("Owned")
				expect((assert(leading:FindFirstChildWhichIsA("GuiObject")):HasTag("facet-status-accent"))):toBe(true)
				expect((assert(leading:FindFirstChildWhichIsA("GuiObject")):HasTag("facet-badge-on-media"))):toBe(true)
				local pill = assert(trailing:FindFirstChildWhichIsA("GuiObject"))
				expect((pill:HasTag("facet-status-success"))):toBe(true)
				status:set("warning")
				expect((pill:HasTag("facet-status-warning"))):toBe(true)
				label:set(nil)
				expect((shown(trailing))):toBe("")
				expect((shown(leading))):toBe("Rare")
				label:set("Sold")
				expect((shown(trailing))):toBe("Sold")
				world.stop()
				local plain = mount({ image = "rbxassetid://1", title = "Course" })
				expect((plain.find("Badges"))):toBeNil()
				plain.stop()
				expect(function()
					mount({ title = "Coins", badges = { leading = { label = "New" } } })
				end):toThrow("badges need image, artwork or glyph")
				expect(function()
					mount({ image = "rbxassetid://1", title = "Coins", badges = { top = { label = "New" } } })
				end):toThrow("badges has the unknown field 'top'")
				expect(function()
					mount({ image = "rbxassetid://1", title = "Coins", badges = { leading = { text = "New" } } })
				end):toThrow("badges.leading has the unknown field 'text'")
				expect(function()
					mount({ image = "rbxassetid://1", title = "Coins", badges = { leading = { status = "accent" } } })
				end):toThrow("badges.leading needs a label, or an icon and a name")
				expect(function()
					mount({ image = "rbxassetid://1", title = "Coins", badges = { trailing = { icon = "checkmark" } } })
				end):toThrow("badges.trailing needs a label, or an icon and a name")
				local marked = mount({
					image = "rbxassetid://1",
					title = "Coins",
					badges = { trailing = { icon = "checkmark", name = "Verified" } },
				})
				local mark = assert(marked.get("Trailing", "Frame"):FindFirstChildWhichIsA("GuiObject"))
				expect(mark ~= nil and mark.Visible):toBe(true)
				marked.stop()
			end,
		})

		it("paints a collection selection on the card's own plate, not on a plate under it", {
			id = "native_card::native Card::paints a collection selection on the card's own plate, not on a plate under it",
			run = function()
				local selection = Compose.cell({ art = true } :: { [string]: boolean })
				local world = worlds.new(function(UI)
					local spec: Facet.KeyedCollectionSpec<{ id: string }, string> = {
						Name = "Grid",
						from = { { id = "art" }, { id = "plain" } },
						key = "id",
						columns = 2,
						itemSize = 200,
						selection = selection,
						render = function(_current, _placement, key)
							return UI.Card {
								Name = "Card",
								image = if key:peek() == "art" then "rbxassetid://1" else nil,
								title = key,
							}
						end,
					}
					return UI.VirtualGrid(spec)
				end, { motionLevel = "none" })
				world.engine.environment.poke(
					world.get("Grid", "ScrollingFrame"),
					"AbsoluteWindowSize",
					world.V2(600, 400)
				)
				local _, sheet = Nodes.mount(world.runtime, function()
					return Facet.themes.createStyleSheet(world.runtime, Facet.themes.neutralPackage(), {
						types = world.engine.types,
					})
				end, world.engine.new("Folder"), "StyleSheet")
				local function paint(node: Instance): unknown
					return styleRules.resolve(sheet, node, "BackgroundColor3")
				end
				local items = Nodes.as(world.get("Grid", "ScrollingFrame"):FindFirstChild("Items"), "Frame")
				local art: Frame = world.get("Card", "Frame", items:FindFirstChild("art"))
				local plain: Frame = world.get("Card", "Frame", items:FindFirstChild("plain"))
				for _, card in { art, plain } do
					local surface = card.Parent
					assert(surface and surface:IsA("Frame"))
					expect(surface.Name):toBe("Surface")
					expect((surface:HasTag("facet-tablerow"))):toBe(false)
					expect((surface:HasTag("facet-skinned"))):toBe(false)
					expect(surface.BackgroundTransparency):toBe(1)
					expect((card:FindFirstChild("Reveal"))):toBeNil()
				end
				local artSurface = art.Parent
				assert(artSurface and artSurface:IsA("Frame"))
				local artBody = Nodes.as(art:FindFirstChild("Body"), "Frame")
				assert(artBody)
				expect((artSurface:HasTag("facet-selected"))):toBe(true)
				local chosen = paint(artSurface)
				expect(chosen ~= nil):toBe(true)
				expect(paint(artBody)):toBe(chosen)
				expect(paint(plain) == chosen):toBe(false)
				selection:set({ plain = true })
				expect((artSurface:HasTag("facet-selected"))):toBe(false)
				expect(paint(plain)):toBe(chosen)
				expect(paint(artBody) == chosen):toBe(false)
				world.stop()
			end,
		})

		it("keeps body, primary and More as sibling targets so one press runs one intent", {
			id = "native_card::native Card::keeps body, primary and More as sibling targets so one press runs one intent",
			run = function()
				local log: { string } = {}
				local world, root = mount(cardSpec(log))
				expect(world.get("Body", "TextButton").Parent):toBe(root)
				expect(
					assert(
						Nodes.as(fadeKit.layer(assert(Nodes.as(primary(world), "TextButton").Parent)), "Frame").Parent
					).Parent
				):toBe(root)
				expect((root:IsA("GuiButton"))):toBe(false)
				Nodes.fire(world.get("Body", "TextButton").Activated)
				expect((table.concat(log, ","))):toBe("body")
				hover(root, true)
				Nodes.fire(Nodes.as(primary(world), "TextButton").Activated)
				expect((table.concat(log, ","))):toBe("body,primary")
				Nodes.fire(Nodes.as(more(world), "TextButton").Activated)
				expect((attr(root, "MenuOpen"))):toBe(true)
				expect((table.concat(log, ","))):toBe("body,primary")
				world.stop()
			end,
		})

		it("draws live artwork in the artwork frame and forwards the activating input to the body", {
			id = "native_card::native Card::draws live artwork in the artwork frame and forwards the activating input to the body",
			run = function()
				local inputs: { InputObject | string } = {}
				local released = 0
				local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.Card "C" {
						title = "Afterlight",
						artwork = function(): GuiObject
							Compose.cleanup(function()
								released += 1
							end)
							return Host.ViewportFrame { Name = "Preview" }
						end,
						onActivate = function(input: InputObject?)
							table.insert(inputs, if input then input else "none")
						end,
					}
				end, { motionLevel = "none" })
				local artwork = world.get("Artwork", "ImageLabel")
				local live = Nodes.as(artwork:FindFirstChild("Preview"), "ViewportFrame")
				expect(artwork.Image):toBe("")
				expect(live ~= nil):toBe(true)
				expect(live.Size):toBe(UDim2.fromScale(1, 1))
				world.engine.environment.poke(world.get("C", "Frame"), "AbsoluteSize", world.V2(320, 260))
				expect(artwork.Size):toBe(UDim2.new(1, 0, 0, 100000))
				local press = { UserInputType = "MouseButton1" }
				Nodes.fire(world.get("Body", "TextButton").Activated, press)
				Nodes.fire(world.get("Body", "TextButton").Activated)
				expect(inputs[1]):toBe(press)
				expect(inputs[2]):toBe("none")
				expect((world.get("C", "Frame"):GetAttribute("FacetBody"))):toBe("button")
				world.stop()
				expect(released):toBe(1)
			end,
		})

		it("lets its action row wrap so a narrow card keeps the primary label whole", {
			id = "native_card::native Card::lets its action row wrap so a narrow card keeps the primary label whole",
			run = function()
				local share: FixtureNavigationTypes.MenuCommand = {
					id = "share",
					label = "Share",
					onSelect = function() end,
				}
				local spec: FixtureContentProps.CardSpec = {
					title = "Coastal Circuit",
					primaryAction = { label = "Play", onActivate = function() end },
					menu = { items = { share } },
				}
				local world = worlds.new(function(UI: FacetControls)
					return UI.Card "C"(spec)
				end, { motionLevel = "none" })
				local primary = world.get("Primary", "TextButton")
				local row = assert(primary.Parent)
				local list = assert(row:FindFirstChildWhichIsA("UIListLayout"))
				expect(list ~= nil):toBe(true)
				expect(list.FillDirection):toBe(world.engine.types.Enum.FillDirection.Horizontal)
				expect(list.Wraps):toBe(true)
				world.stop()
			end,
		})

		it("resolves artwork aspect in native layout before its first measured width", {
			id = "native_card::native Card::resolves artwork aspect in native layout before its first measured width",
			run = function()
				for _, ratio in { 16 / 9, 1, 2 } do
					local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
						return UI.Card "C" {
							title = "Afterlight",
							imageAspectRatio = ratio,
							artwork = function(): GuiObject
								return Host.ViewportFrame { Name = "Preview" }
							end,
						}
					end, { motionLevel = "none" })
					local artwork = world.get("Artwork", "ImageLabel")
					local inset = assert(world.get("Body", "Frame"):FindFirstChildWhichIsA("UIPadding"))
					local _, sheet = Nodes.mount(world.runtime, function()
						return Facet.themes.createStyleSheet(world.runtime, Facet.themes.neutralPackage(), {
							types = world.engine.types,
						})
					end, world.engine.new("Folder"), "StyleSheet")
					expect(world.get("Body", "Frame"):HasTag("facet-card-body")):toBe(true)
					expect(inset ~= nil):toBe(true)
					for _, side in { "Left", "Right", "Top", "Bottom" } do
						expect(Nodes.insets(inset)[side].Offset):toBe(0)
						expect(Nodes.insets(inset)[side].Scale):toBe(0)
						local styled = styleRules.resolve(sheet, inset, "Padding" .. side)
						assert(typeof(styled) == "UDim")
						expect(styled.Offset):toBe(0)
					end
					local constraint = assert(artwork:FindFirstChildWhichIsA("UIAspectRatioConstraint"))
					expect(constraint ~= nil):toBe(true)
					expect(constraint.AspectRatio):toBe(ratio)
					expect(constraint.DominantAxis):toBe(world.engine.types.Enum.DominantAxis.Width)
					expect(constraint.AspectType):toBe(world.engine.types.Enum.AspectType.FitWithinMaxSize)
					expect(artwork.Size.X.Scale):toBe(1)
					expect(artwork.Size.Y.Offset > 0):toBe(true)
					expect(world.get("Preview", "ViewportFrame").Size):toBe(UDim2.fromScale(1, 1))
					local authored = artwork.Size
					world.engine.environment.poke(world.get("C", "Frame"), "AbsoluteSize", world.V2(340, 320))
					expect(artwork.Size):toBe(authored)
					world.engine.environment.poke(world.get("C", "Frame"), "AbsoluteSize", world.V2(321.25, 320))
					expect(artwork.Size):toBe(authored)
					expect(artwork:FindFirstChildWhichIsA("UIAspectRatioConstraint")):toBe(constraint)
					world.stop()
				end
			end,
		})

		it("gives an informational body no activation target and keeps its actions at rest", {
			id = "native_card::native Card::gives an informational body no activation target and keeps its actions at rest",
			run = function()
				local log: { string } = {}
				local spec = cardSpec(log)
				spec.onActivate = nil
				local world, root = mount(spec)
				expect((attr(root, "Body"))):toBe("informational")
				expect((world.get("Body", "Frame"):IsA("GuiButton"))):toBe(false)
				expect(world.get("Title", "TextLabel").Text):toBe("Nebula Racers")
				expect((attr(root, "Revealed"))):toBe(true)
				expect(Nodes.as(plate(world), "Frame").Interactable):toBe(true)
				world.gui.SelectedObject = primary(world)
				Nodes.fire(world.action("Activate").Pressed)
				expect((table.concat(log, ","))):toBe("primary")
				world.stop()
			end,
		})

		it("keeps the semantics of disabled cards and busy actions", {
			id = "native_card::native Card::keeps the semantics of disabled cards and busy actions",
			run = function()
				local log: { string } = {}
				local enabled = Compose.cell(false)
				local busy = Compose.cell(true)
				local spec = cardSpec(log)
				spec.enabled = enabled
				local action = assert(spec.primaryAction)
				spec.primaryAction = {
					label = action.label,
					icon = action.icon,
					onActivate = action.onActivate,
					enabled = action.enabled,
					busy = busy,
				}
				spec.menu = nil
				local world, _, controls = mount(spec)
				Nodes.fire(world.get("Body", "TextButton").Activated)
				expect(#log):toBe(0)
				expect((assert(controls.enterActions)())):toBe(false)
				enabled:set(true)
				expect((assert(controls.enterActions)())):toBe(false)
				busy:set(false)
				expect((assert(controls.enterActions)())):toBe(true)
				expect(world.gui.SelectedObject):toBe(primary(world))
				world.stop()
			end,
		})

		it("leaves nothing behind when a callback removes its own card", {
			id = "native_card::native Card::leaves nothing behind when a callback removes its own card",
			run = function()
				local show = Compose.cell(true)
				local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						Name = "Row",
						Compose.show(show, function()
							local spec = cardSpec({})
							spec.onActivate = function()
								show:set(false)
							end
							return UI.Card "C"(spec)
						end),
						UI.Button { Name = "Next", label = "Next" },
					}
				end)
				local body = world.get("Body", "TextButton")
				world.gui.SelectedObject = body
				Nodes.fire(body.Activated)
				expect((world.find("C"))):toBeNil()
				expect((world.find("CardCancel"))):toBeNil()
				world.stop()
			end,
		})

		it("keeps hidden actions out of reach at rest and lets a selected body reveal them", {
			id = "native_card::native Card::keeps hidden actions out of reach at rest and lets a selected body reveal them",
			run = function()
				local log: { string } = {}
				local world, root = mount(cardSpec(log))
				Nodes.fire(Nodes.as(primary(world), "TextButton").Activated)
				expect(#log):toBe(0)
				expect(Nodes.as(plate(world), "Frame").Interactable):toBe(false)
				world.gui.SelectedObject = world.get("Body", "TextButton")
				expect((attr(root, "FocusWithin"))):toBe(true)
				expect(Nodes.as(plate(world), "Frame").Interactable):toBe(true)
				Nodes.fire(Nodes.as(primary(world), "TextButton").Activated)
				expect((table.concat(log, ","))):toBe("primary")
				world.stop()
			end,
		})

		it("reveals on focus within, keeps it when the pointer leaves and ends it when focus leaves", {
			id = "native_card::native Card::reveals on focus within, keeps it when the pointer leaves and ends it when focus leaves",
			run = function()
				local world, root = mount(cardSpec({}))
				hover(root, true)
				world.gui.SelectedObject = world.get("Body", "TextButton")
				hover(root, false)
				expect((attr(root, "Revealed"))):toBe(true)
				world.gui.SelectedObject = primary(world)
				expect((attr(root, "Revealed"))):toBe(true)
				world.gui.SelectedObject = world.get("Next", "TextButton")
				expect((attr(root, "Revealed"))):toBe(false)
				world.stop()
			end,
		})

		it("holds the reveal while its menu is open and releases it when the menu closes", {
			id = "native_card::native Card::holds the reveal while its menu is open and releases it when the menu closes",
			run = function()
				local world, root = mount(cardSpec({}))
				hover(root, true)
				Nodes.fire(Nodes.as(more(world), "TextButton").Activated)
				hover(root, false)
				expect((attr(root, "MenuOpen"))):toBe(true)
				expect((attr(root, "Revealed"))):toBe(true)
				Nodes.fire(world.action("ModalBack").Pressed)
				expect((attr(root, "MenuOpen"))):toBe(false)
				expect((attr(root, "Revealed"))):toBe(false)
				world.stop()
			end,
		})

		it("keeps the reveal while a press is held on an action after the pointer leaves", {
			id = "native_card::native Card::keeps the reveal while a press is held on an action after the pointer leaves",
			run = function()
				local world, root = mount(cardSpec({}))
				hover(root, true)
				world.engine.environment.poke(primary(world), "GuiState", world.engine.types.Enum.GuiState.Press)
				hover(root, false)
				expect((attr(root, "Pressing"))):toBe(true)
				expect((attr(root, "Revealed"))):toBe(true)
				world.engine.environment.poke(primary(world), "GuiState", world.engine.types.Enum.GuiState.Idle)
				expect((attr(root, "Revealed"))):toBe(false)
				world.stop()
				local held, heldRoot = mount(cardSpec({}))
				local Enum = held.engine.types.Enum
				local button = Nodes.as(primary(held), "TextButton")
				hover(heldRoot, true)
				Nodes.fire(button.InputBegan, { UserInputType = Enum.UserInputType.MouseButton1 })
				held.engine.environment.poke(button, "GuiState", Enum.GuiState.Press)
				hover(heldRoot, false)
				held.engine.environment.poke(button, "GuiState", Enum.GuiState.Idle)
				expect((attr(heldRoot, "Revealed"))):toBe(true)
				Nodes.fire(button.InputEnded, { UserInputType = Enum.UserInputType.MouseButton1 })
				expect((attr(heldRoot, "Revealed"))):toBe(false)
				held.stop()
			end,
		})

		it("keeps the actions at rest while touch is present and runs the body on the first tap", {
			id = "native_card::native Card::keeps the actions at rest while touch is present and runs the body on the first tap",
			run = function()
				local log: { string } = {}
				local world, root = mount(cardSpec(log), nil, true)
				expect((attr(root, "Revealed"))):toBe(true)
				Nodes.fire(world.get("Body", "TextButton").Activated)
				expect((table.concat(log, ","))):toBe("body")
				world.engine.environment.poke(
					world.input,
					"PreferredInput",
					world.engine.types.Enum.PreferredInput.KeyboardAndMouse
				)
				expect((attr(root, "Revealed"))):toBe(true)
				world.engine.environment.poke(world.input, "TouchEnabled", false)
				expect((attr(root, "Revealed"))):toBe(false)
				world.stop()
			end,
		})

		it("takes no tap on hidden actions and never fires a press cut off by disabling", {
			id = "native_card::native Card::takes no tap on hidden actions and never fires a press cut off by disabling",
			run = function()
				local log: { string } = {}
				local enabled = Compose.cell(true)
				local spec = cardSpec(log)
				spec.enabled = enabled
				local world, root = mount(spec)
				Nodes.fire(Nodes.as(primary(world), "TextButton").Activated)
				expect(#log):toBe(0)
				hover(root, true)
				world.engine.environment.poke(primary(world), "GuiState", world.engine.types.Enum.GuiState.Press)
				enabled:set(false)
				world.engine.environment.poke(primary(world), "GuiState", world.engine.types.Enum.GuiState.Idle)
				Nodes.fire(Nodes.as(primary(world), "TextButton").Activated)
				expect(#log):toBe(0)
				world.stop()
			end,
		})

		it("grows a lifted card evenly around its centre", {
			id = "native_card::native Card::grows a lifted card evenly around its centre",
			run = function()
				local world, root = mount(cardSpec({}), { motionLevel = "normal" })
				world.engine.environment.poke(
					VerifyRoblox.assertInstance(root),
					"AbsoluteSize",
					world.engine.types.Vector2.new(300, 200)
				)
				expect(root.Position):toBe(world.engine.types.UDim2.fromOffset(0, 0))
				hover(root, true)
				settle(world, 1)
				world.engine.environment.poke(
					VerifyRoblox.assertInstance(root),
					"AbsoluteSize",
					world.engine.types.Vector2.new(312, 208)
				)
				expect(root.Position):toBe(world.engine.types.UDim2.fromOffset(0, 0))
				expect(root.AnchorPoint.X * root.AbsoluteSize.X):toBeCloseTo(6, 0.00001)
				expect(root.AnchorPoint.Y * root.AbsoluteSize.Y):toBeCloseTo(4, 0.00001)
				world.stop()
				local position = UDim2.fromOffset(30, 40)
				local positionedSpec = cardSpec({})
				positionedSpec.Position = position
				positionedSpec.AnchorPoint = world.V2(0.5, 0.5)
				local explicit, positioned = mount(positionedSpec, { motionLevel = "normal" })
				hover(positioned, true)
				settle(explicit, 1)
				expect(positioned.Position):toBe(position)
				expect(positioned.AnchorPoint):toBe(explicit.V2(0.5, 0.5))
				explicit.stop()
				local plain = cardSpec({})
				plain.primaryAction = nil
				plain.menu = nil
				local empty, emptyRoot = mount(plain, { motionLevel = "normal" })
				expect((empty.find("Plate"))):toBeNil()
				hover(emptyRoot, true)
				settle(empty, 1)
				expect((empty.find("Reveal"))):toBeNil()
				empty.stop()
			end,
		})

		it("lifts the card with a raised shadow for hover, selection and a held press and lands it after", {
			id = "native_card::native Card::lifts the card with a raised shadow for hover, selection and a held press and lands it after",
			run = function()
				local world, root = mount(cardSpec({}), { motionLevel = "normal" })
				expect((lift(root))):toBe("scale 1 shadow false")
				hover(root, true)
				settle(world, 1)
				expect((lift(root))):toBe("scale 1.04 shadow true")
				hover(root, false)
				settle(world, 1)
				expect((lift(root))):toBe("scale 1 shadow false")
				world.gui.SelectedObject = world.get("Body", "TextButton")
				settle(world, 1)
				expect((lift(root))):toBe("scale 1.04 shadow true")
				world.gui.SelectedObject = nil
				settle(world, 1)
				local body = world.get("Body", "TextButton")
				Nodes.fire(body.InputBegan, { UserInputType = world.engine.types.Enum.UserInputType.Touch })
				settle(world, 1)
				expect((lift(root))):toBe("scale 1.04 shadow true")
				Nodes.fire(body.InputEnded, { UserInputType = world.engine.types.Enum.UserInputType.Touch })
				settle(world, 1)
				expect((lift(root))):toBe("scale 1 shadow false")
				world.stop()
			end,
		})

		local function stacked(
			reduced: FixtureComposeTypes.Value<boolean>,
			container: string?,
			keepActivate: boolean?
		): worlds.World
			local spec = cardSpec({})
			spec.image = nil
			if not keepActivate then
				spec.onActivate = nil
			end
			local world = assert(worlds.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "Stack",
					Host.UIListLayout {},
					UI.Card "C"(spec),
				}
			end, {
				motionLevel = Compose.formula(function(use: FixtureComposeTypes.Use): "none" | "normal"
					return if use(reduced) then "none" else "normal"
				end),
			}))
			if container then
				Nodes.as(world.find("Stack"), "Frame"):AddTag(container)
			end
			world.engine.environment.poke(world.get("C", "Frame"), "AbsoluteSize", world.V2(230, 137))
			return world
		end

		it("gives a laid-out card its hug height back when its lift is cut off in motion", {
			id = "native_card::native Card::gives a laid-out card its hug height back when its lift is cut off in motion",
			run = function()
				local reduced = Compose.cell(false)
				local world = stacked(reduced)
				local root = world.get("C", "Frame")
				local Enum = world.engine.types.Enum
				expect(root.AutomaticSize):toBe(Enum.AutomaticSize.Y)
				hover(root, true)
				settle(world, 0.1)
				expect(root.AutomaticSize):toBe(Enum.AutomaticSize.None)
				reduced:set(true)
				expect(root.AutomaticSize):toBe(Enum.AutomaticSize.Y)
				expect(root.Size.Y.Offset):toBe(0)
				reduced:set(false)
				hover(root, false)
				settle(world, 1)
				hover(root, true)
				settle(world, 0.1)
				hover(root, false)
				settle(world, 1)
				expect(root.AutomaticSize):toBe(Enum.AutomaticSize.Y)
				expect(root.Size.Y.Offset):toBe(0)
				world.stop()
			end,
		})

		it("keeps a laid-out card at its rest height while its lift paint is empty or not yet measured", {
			id = "native_card::native Card::keeps a laid-out card at its rest height while its lift paint is empty or not yet measured",
			run = function()
				local world = stacked(Compose.cell(false))
				local root = world.get("C", "Frame")
				hover(root, true)
				world.engine.heartbeat:Fire(1 / 60)
				local paint = world.get("FeedbackPaint", "TextLabel")
				expect(paint ~= nil):toBe(true)
				world.engine.environment.poke(paint, "AbsoluteSize", world.V2(230, 12))
				expect(root.Size.Y.Offset):toBe(137)
				settle(world, 0.05)
				expect(paint.Visible):toBe(true)
				world.engine.environment.poke(paint, "AbsoluteSize", world.V2(230, 12))
				expect(root.Size.Y.Offset):toBe(137)
				world.engine.environment.poke(paint, "AbsoluteSize", world.V2(230, 160))
				expect(root.Size.Y.Offset):toBe(160)
				world.stop()
			end,
		})

		it("floors the lift paint at the rest box of the card so a card in a taller cell keeps its plate", {
			id = "native_card::native Card::floors the lift paint at the rest box of the card so a card in a taller cell keeps its plate",
			run = function()
				local world = stacked(Compose.cell(false))
				local root = world.get("C", "Frame")
				hover(root, true)
				settle(world, 0.1)
				local paint = world.get("FeedbackPaint", "TextLabel")
				local floor = Nodes.as(paint:FindFirstChild("FeedbackFloor"), "UISizeConstraint")
				expect(floor ~= nil):toBeTrueWith("the lift paint has no size floor")
				expect(floor.MinSize.Y):toBe(137)
				expect(floor.MinSize.X):toBe(0)
				expect(paint.AnchorPoint):toEqual(world.V2(0.5, 0.5))
				world.stop()
			end,
		})

		it("keeps fractional rest bounds and their measurement probe outside the lifted paint", {
			id = "native_card::native Card::keeps fractional rest bounds and their measurement probe outside the lifted paint",
			run = function()
				local world = stacked(Compose.cell(false))
				local root = world.get("C", "Frame")
				world.engine.environment.poke(root, "AbsoluteSize", world.V2(230, 137.4))
				hover(root, true)
				settle(world, 0.1)
				expect(root.Size.Y.Offset >= 137.4):toBe(true)
				expect(root:FindFirstChild("FeedbackUnit") ~= nil):toBe(true)
				expect(world.get("FeedbackPaint", "TextLabel"):FindFirstChild("FeedbackUnit", true)):toBe(nil)
				world.stop()
			end,
		})

		it("keeps a lifted text card's panel and its color on its paint and clears only the parts inside it", {
			id = "native_card::native Card::keeps a lifted text card's panel and its color on its paint and clears only the parts inside it",
			run = function()
				for _, container in { "", "facet-sheet", "facet-panel" } do
					local world = assert(stacked(Compose.cell(false), if container == "" then nil else container, true))
					local _, sheet = Nodes.mount(world.runtime, function()
						return Facet.themes.createStyleSheet(world.runtime, Facet.themes.neutralPackage(), {
							types = world.engine.types,
						})
					end, world.engine.new("Folder"), "StyleSheet")
					local root = world.get("C", "Frame")
					local rest = styleRules.resolve(sheet, root, "BackgroundColor3")
					hover(root, true)
					settle(world, 0.1)
					local paint = world.get("FeedbackPaint", "TextLabel")
					expect(paint ~= nil and paint.Visible):toBe(true)
					expect(paint:HasTag("facet-card-text")):toBe(true)
					expect(styleRules.resolve(sheet, paint, "BackgroundTransparency")):toBe(0)
					expect(styleRules.resolve(sheet, paint, "BackgroundColor3")):toBe(rest)
					expect(styleRules.resolve(sheet, world.get("Body", "TextButton"), "BackgroundTransparency")):toBe(1)
					expect(styleRules.resolve(sheet, world.get("Plate", "Frame"), "BackgroundTransparency")):toBe(0)
					expect(world.get("ActionOverlay", "Folder").Parent):toBe(world.get("Body", "TextButton").Parent)
					expect(world.get("Body", "TextButton").Parent):toBe(paint)
					expect(root:FindFirstChild("FeedbackMask") ~= nil):toBe(true)
					expect(paint:FindFirstChild("FeedbackMask", true)):toBe(nil)
					for _ = 1, 3 do
						world.engine.environment.poke(world.input, "TouchEnabled", true)
						expect(world.get("Reveal", "Frame").Parent):toBe(paint)
						expect(#world.all("Reveal", "GuiObject", root)):toBe(1)
						world.engine.environment.poke(world.input, "TouchEnabled", false)
						expect(Nodes.as(world.find("ActionOverlay"), "Folder").Parent):toBe(paint)
						expect(#world.all("Reveal", "GuiObject", root)):toBe(1)
					end
					hover(root, false)
					settle(world, 1)
					expect(Nodes.as(world.find("ActionOverlay"), "Folder").Parent):toBe(root)
					world.stop()
				end
			end,
		})

		it("does not lift for touch presses or its menu, and lifts again for gamepad selection", {
			id = "native_card::native Card::does not lift for touch presses or its menu, and lifts again for gamepad selection",
			run = function()
				local world, root, controls = mount(cardSpec({}), { motionLevel = "normal" }, true)
				local Enum = world.engine.types.Enum
				world.engine.environment.poke(world.input, "PreferredInput", Enum.PreferredInput.Touch)
				local body = world.get("Body", "TextButton")
				Nodes.fire(body.InputBegan, { UserInputType = Enum.UserInputType.Touch })
				settle(world, 1)
				expect((lift(root))):toBe("scale 1 shadow false")
				Nodes.fire(body.InputEnded, { UserInputType = Enum.UserInputType.Touch })
				hover(root, true)
				settle(world, 1)
				expect((lift(root))):toBe("scale 1 shadow false")
				world.engine.environment.poke(primary(world), "GuiState", Enum.GuiState.Press)
				settle(world, 1)
				expect((lift(root))):toBe("scale 1 shadow false")
				world.engine.environment.poke(primary(world), "GuiState", Enum.GuiState.Idle)
				world.engine.environment.poke(more(world), "GuiState", Enum.GuiState.Press)
				settle(world, 1)
				expect((lift(root))):toBe("scale 1 shadow false")
				expect((assert(controls.engaged):peek())):toBe(true)
				expect((assert(controls.revealed):peek())):toBe(true)
				world.engine.environment.poke(more(world), "GuiState", Enum.GuiState.Idle)
				hover(root, false)
				world.engine.environment.poke(world.input, "PreferredInput", Enum.PreferredInput.Gamepad)
				world.gui.SelectedObject = body
				settle(world, 1)
				expect((lift(root))):toBe("scale 1.04 shadow true")
				world.stop()
			end,
		})

		it("puts the card lift on its grid browse stop so the selection ring marks the lifted card", {
			id = "native_card::native Card::puts the card lift on its grid browse stop so the selection ring marks the lifted card",
			run = function()
				local g = gridWorld(12, false, false)
				local hit = Nodes.as(g.hit("i1"), "TextButton")
				g.world.gui.SelectedObject = hit
				settle(g.world, 1)
				expect(Nodes.as(assert(hit:FindFirstChild("CardLift")), "UIScale").Scale):toBe(1.04)
				g.world.stop()
			end,
		})

		it("reveals only the card whose grid browse stop is selected and moves with the selection", {
			id = "native_card::native Card::reveals only the card whose grid browse stop is selected and moves with the selection",
			run = function()
				local g = assert(gridWorld(12))
				g.world.gui.SelectedObject = Nodes.as(g.hit("i1"), "TextButton")
				expect((attr(g.card("i1"), "Browsing"))):toBe(true)
				expect((attr(g.card("i1"), "Revealed"))):toBe(true)
				expect((attr(g.card("i2"), "Revealed"))):toBe(false)
				expect(assert(assert(assert(g.card("i1")):FindFirstChild("Reveal", true)).Parent).Parent):toBe(
					g.card("i1")
				)
				g.world.gui.SelectedObject = Nodes.as(g.hit("i2"), "TextButton")
				expect((attr(g.card("i1"), "Revealed"))):toBe(false)
				expect((attr(g.card("i2"), "Revealed"))):toBe(true)
				g.world.stop()
			end,
		})

		it("enters the actions at the first action, traps the selection and restores the stop on Cancel", {
			id = "native_card::native Card::enters the actions at the first action, traps the selection and restores the stop on Cancel",
			run = function()
				local g = assert(gridWorld(12))
				local card = g.card("i2")
				g.world.gui.SelectedObject = Nodes.as(g.hit("i2"), "TextButton")
				Nodes.fire(Nodes.as(g.hit("i2"), "TextButton").Activated)
				expect(g.world.gui.SelectedObject):toBe(card:FindFirstChild("Primary", true))
				expect((attr(card, "Entered"))):toBe(true)
				expect(#g.log):toBe(0)
				local row = Nodes.as(card:FindFirstChild("Row", true), "Frame")
				expect(row.SelectionGroup):toBe(true)
				for _, side in { "Up", "Down", "Left", "Right" } do
					expect(Nodes.selectionBehavior(row)[side].Name):toBe("Stop")
				end
				local trigger = Nodes.as(card:FindFirstChild("More", true), "TextButton")
				g.world.gui.SelectedObject = trigger
				Nodes.fire(trigger.Activated)
				expect((attr(card, "MenuOpen"))):toBe(true)
				expect((g.world.findAction("CardCancel"))):toBeNil()
				Nodes.fire(g.world.action("ModalBack").Pressed)
				expect((attr(card, "MenuOpen"))):toBe(false)
				g.world.gui.SelectedObject = trigger
				Nodes.fire(g.world.action("CardCancel").Pressed)
				expect(g.world.gui.SelectedObject):toBe(g.hit("i2"))
				expect((attr(card, "Entered"))):toBe(false)
				expect(row.SelectionBehaviorRight.Name):toBe("Escape")
				expect((attr(card, "Revealed"))):toBe(true)
				expect(#g.log):toBe(0)
				g.world.stop()
			end,
		})

		it("leaves entered actions on a primary press outside the card and keeps them otherwise", {
			id = "native_card::native Card::leaves entered actions on a primary press outside the card and keeps them otherwise",
			run = function()
				local g = assert(gridWorld(12))
				local world = g.world
				local Enum = world.engine.types.Enum
				local card = g.card("i2")
				world.gui.SelectedObject = Nodes.as(g.hit("i2"), "TextButton")
				Nodes.fire(Nodes.as(g.hit("i2"), "TextButton").Activated)
				expect((attr(card, "Entered"))):toBe(true)
				world.engine.environment.poke(card, "AbsolutePosition", world.V2(100, 100))
				world.engine.environment.poke(card, "AbsoluteSize", world.V2(200, 200))
				local function press(kind: Enum.UserInputType, x: number, y: number)
					world.engine.environment.fire(world.input, "InputBegan", {
						UserInputType = kind,
						UserInputState = Enum.UserInputState.Begin,
						Position = world.V2(x, y),
					}, false)
				end
				press(Enum.UserInputType.MouseButton1, 150, 150)
				expect((attr(card, "Entered"))):toBe(true)
				press(Enum.UserInputType.MouseButton2, 600, 600)
				expect((attr(card, "Entered"))):toBe(true)
				local trigger = Nodes.as(card:FindFirstChild("More", true), "TextButton")
				world.gui.SelectedObject = trigger
				Nodes.fire(trigger.Activated)
				expect((attr(card, "MenuOpen"))):toBe(true)
				press(Enum.UserInputType.MouseButton1, 600, 600)
				expect((attr(card, "Entered"))):toBe(true)
				expect((attr(card, "MenuOpen"))):toBe(true)
				Nodes.fire(world.action("ModalBack").Pressed)
				expect((attr(card, "MenuOpen"))):toBe(false)
				world.gui.SelectedObject = trigger
				expect((attr(card, "Entered"))):toBe(true)
				press(Enum.UserInputType.MouseButton1, 600, 600)
				expect((attr(card, "Entered"))):toBe(false)
				expect(world.gui.SelectedObject):toBe(g.hit("i2"))
				world.stop()
			end,
		})

		it("leaves no trap, menu or controls behind when an entered card is removed or replaced", {
			id = "native_card::native Card::leaves no trap, menu or controls behind when an entered card is removed or replaced",
			run = function()
				local g = assert(gridWorld(12))
				g.world.gui.SelectedObject = Nodes.as(g.hit("i1"), "TextButton")
				Nodes.fire(Nodes.as(g.hit("i1"), "TextButton").Activated)
				local trigger = Nodes.as(g.card("i1"):FindFirstChild("More", true), "TextButton")
				g.world.gui.SelectedObject = trigger
				Nodes.fire(trigger.Activated)
				expect((attr(g.card("i1"), "MenuOpen"))):toBe(true)
				local rest = table.clone(g.sources.A:peek())
				table.remove(rest, 1)
				g.sources.A:set(rest)
				expect(g.controls.A.i1):toBeNil()
				expect((g.world.findAction("CardCancel"))):toBeNil()
				local selected = g.world.gui.SelectedObject
				expect(selected == nil or g.world.engine.environment.isAlive(selected)):toBe(true)
				local again = table.clone(rest)
				table.insert(again, 1, { id = "i1", title = "Back" })
				g.sources.A:set(again)
				expect((attr(g.card("i1"), "Entered"))):toBe(false)
				expect((attr(g.card("i1"), "MenuOpen"))):toBe(false)
				g.world.stop()
			end,
		})

		it("recycles an entered card scrolled out of the window without stranding its trap", {
			id = "native_card::native Card::recycles an entered card scrolled out of the window without stranding its trap",
			run = function()
				local g = assert(gridWorld(60))
				g.world.gui.SelectedObject = Nodes.as(g.hit("i1"), "TextButton")
				Nodes.fire(Nodes.as(g.hit("i1"), "TextButton").Activated)
				expect((attr(g.card("i1"), "Entered"))):toBe(true)
				g.world.get("A", "ScrollingFrame").CanvasPosition = g.world.V2(0, 4000)
				expect(g.controls.A.i1):toBeNil()
				local selected = g.world.gui.SelectedObject
				expect(selected == nil or g.world.engine.environment.isAlive(selected)):toBe(true)
				g.world.stop()
			end,
		})

		it("keeps separate cards and entries in two grids with identical keys", {
			id = "native_card::native Card::keeps separate cards and entries in two grids with identical keys",
			run = function()
				local g = assert(gridWorld(6, true))
				g.world.gui.SelectedObject = Nodes.as(g.hit("i1", "B"), "TextButton")
				Nodes.fire(Nodes.as(g.hit("i1", "B"), "TextButton").Activated)
				expect(g.world.gui.SelectedObject):toBe(g.card("i1", "B"):FindFirstChild("Primary", true))
				expect((attr(g.card("i1", "B"), "Entered"))):toBe(true)
				expect((attr(g.card("i1", "A"), "Entered"))):toBe(false)
				expect((attr(g.card("i1", "A"), "Revealed"))):toBe(false)
				g.world.stop()
			end,
		})

		it("reserves authored gutters and the themed lift at the outer edges of a Card grid", {
			id = "native_card::native Card::reserves authored gutters and the themed lift at the outer edges of a Card grid",
			run = function()
				local build, take = Nodes.capture(require("../examples/gallery/scenarios/cards").build)
				local world = assert(worlds.new(function(UI: FacetControls, Host: RobloxHost, engine)
					local built = build(Nodes.context {
						UI = UI,
						Compose = Compose,
						Host = Host,
						types = engine.types,
						viewport = Compose.cell({ width = 1280, height = 720 }),
					})
					return built.screen()
				end, { motionLevel = "none" }))
				local built = take()
				local grid = world.get("Games", "ScrollingFrame")
				world.engine.environment.poke(grid, "AbsoluteWindowSize", world.V2(1248, 640))
				local columns, crossGap, gap =
					4, math.max(16, math.ceil(312 * 1.04) - 312), math.max(16, math.ceil(320 * 1.04) - 320)
				local padding =
					assert(Nodes.as(grid:FindFirstChild("Items"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
				local crossEdge = math.max(math.ceil(crossGap / 2), math.ceil(1248 / columns * (1.04 - 1)))
				local mainEdge = math.max(math.ceil(gap / 2), math.ceil(320 * (1.04 - 1)))
				expect(padding.PaddingLeft.Offset):toBe(crossEdge)
				expect(padding.PaddingRight.Offset):toBe(crossEdge)
				expect(padding.PaddingTop.Offset):toBe(mainEdge)
				local first = Nodes.as(Nodes.as(grid:FindFirstChild("Items"), "Frame"):FindFirstChild("g1"), "Frame")
				local width = first.Size.X.Offset
				expect(width):toBe(math.floor((1248 - 2 * crossEdge - crossGap * (columns - 1)) / columns))
				local grown = width * 1.04 - width
				expect(padding.PaddingLeft.Offset >= grown / 2):toBe(true)
				expect(crossGap >= grown):toBe(true)
				expect(padding.PaddingTop.Offset >= (320 * 1.04 - 320) / 2):toBe(true)
				local hit = Nodes.as(first:FindFirstChild("RowHit", true), "TextButton")
				expect(hit.AnchorPoint):toBe(world.V2(0.5, 0.5))
				expect(hit.Position.X.Scale):toBe(0.5)
				expect(hit.Position.Y.Scale):toBe(0.5)
				expect((built.steps.enter("g1"))):toBe(true)
				expect(assert(world.gui.SelectedObject).Name):toBe("Primary")
				Nodes.fire(world.action("Activate").Pressed)
				expect(built.report().last):toBe("Last action: play g1")
				local extent = grid.CanvasSize.Y.Offset
				expect(extent):toBe(15 * 320 + 14 * gap + 2 * mainEdge)
				grid.CanvasPosition = world.V2(0, 100000)
				expect(grid.CanvasPosition.Y):toBe(extent - 640)
				grid.CanvasPosition = world.V2(0, 0)
				expect(grid.CanvasPosition.Y):toBe(0)
				world.stop()
			end,
		})

		it("keeps the rows of a Card collection after one extreme height and recovers from it", {
			id = "native_card::native Card::keeps the rows of a Card collection after one extreme height and recovers from it",
			run = function()
				for _, kind in { "VirtualList", "VirtualGrid" } do
					local world = worlds.new(function(UI: FacetControls)
						local spec: Facet.KeyedCollectionSpec<{ id: string }, string> = {
							Name = "Cards",
							from = { { id = "a" }, { id = "b" }, { id = "c" }, { id = "d" } },
							key = "id",
							itemSize = 100,
							measure = true,
							render = function(current): GuiObject
								return UI.Card { Name = "Card", title = current:peek().id }
							end,
						}
						return if kind == "VirtualGrid" then UI.VirtualGrid(spec) else UI.VirtualList(spec)
					end, { motionLevel = "none" })
					local collection = world.get("Cards", "ScrollingFrame")
					world.engine.environment.poke(collection, "AbsoluteWindowSize", world.V2(360, 420))
					local function rows()
						return assert(collection:FindFirstChild("Items"), "the rows are gone")
					end
					local function measure(key: string, height: number)
						local card = assert(assert(assert(rows()):FindFirstChild(key)):FindFirstChild("Card", true))
						world.engine.environment.poke(card, "AbsoluteSize", world.V2(360, height))
					end
					local function edge(): number
						return assert(assert(rows()):FindFirstChildWhichIsA("UIPadding")).PaddingTop.Offset
					end
					for _, key in { "a", "b", "c", "d" } do
						measure(key, 100)
					end
					local rest, canvas = edge(), collection.CanvasSize
					measure("a", 20000)
					expect(edge()):toBe(math.max(rest, math.ceil(420 * (1.04 - 1))))
					measure("a", 100)
					expect(edge()):toBe(rest)
					expect(collection.CanvasSize):toBe(canvas)
					expect(rows():FindFirstChild("d") ~= nil):toBe(true)
					world.stop()
				end
			end,
		})

		it("mirrors the seal to the top-left in rtl and shows true as a status dot", {
			id = "native_card::native Card::mirrors the seal to the top-left in rtl and shows true as a status dot",
			run = function()
				local world = assert(worlds.new(function(UI: FacetControls)
					return UI.badged(UI.Button { Name = "Inbox", label = "Inbox" }, true, { direction = "rtl" })
				end))
				local wrapper = world.get("Inbox+badge", "Frame")
				expect(world.get("Corner", "Frame", wrapper).Position):toBe(UDim2.fromScale(0, 0))
				expect(world.get("CornerDot", "TextLabel", wrapper).AnchorPoint):toBe(world.V2(0.5, 0.5))
				expect(world.get("CornerDot", "TextLabel", wrapper).Text):toBe("")
				expect(world.find("CornerBadge", wrapper)):toBeNil()
				expect(assert(world.get("Corner", "Frame", wrapper).Parent):IsA("Folder")):toBe(true)
				expect(wrapper:FindFirstChildWhichIsA("UIListLayout") ~= nil):toBe(true)
				world.stop()
				expect(worlds.mountError(function(UI: FacetControls)
					return UI.badged(UI.Button { label = "Inbox" }, 1, { direction = "up" :: never })
				end) ~= nil):toBe(true)
				expect(worlds.mountError(function(UI: FacetControls)
					return UI.badged(UI.Button { label = "Inbox" }, 1.5)
				end) ~= nil):toBe(true)
			end,
		})

		it("paints the seal in the error status unless the author names a status", {
			id = "native_card::native Card::paints the seal in the error status unless the author names a status",
			run = function()
				local status = Compose.cell("accent" :: FixtureMediaTypes.Status)
				local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						UI.badged(UI.Button { Name = "Daily", label = "Daily" }, true),
						UI.badged(UI.Button { Name = "Shop", label = "Shop" }, true, { status = status }),
						UI.badged(UI.Button { Name = "Inbox", label = "Inbox" }, 3),
						UI.badged(UI.Button { Name = "Mail", label = "Mail" }, 3, { status = "warning" }),
					}
				end)
				local daily = world.get("CornerDot", "TextLabel", world.get("Daily+badge", "Frame"))
				local shop = world.get("CornerDot", "TextLabel", world.get("Shop+badge", "Frame"))
				expect((daily:HasTag("facet-status-error"))):toBe(true)
				expect((daily:HasTag("facet-status-neutral"))):toBe(false)
				expect((shop:HasTag("facet-status-accent"))):toBe(true)
				status:set("success")
				expect((shop:HasTag("facet-status-accent"))):toBe(false)
				expect((shop:HasTag("facet-status-success"))):toBe(true)
				local plain = world.get("CornerBadge", "TextLabel", world.get("Inbox+badge", "Frame"))
				expect(plain.Text):toBe("3")
				expect((plain:HasTag("facet-status-error"))):toBe(true)
				expect((plain:HasTag("facet-status-neutral"))):toBe(false)
				local mail = world.get("CornerBadge", "TextLabel", world.get("Mail+badge", "Frame"))
				expect((mail:HasTag("facet-status-warning"))):toBe(true)
				world.stop()
				expect(worlds.mountError(function(UI: FacetControls)
					local stray = ({ tone = "accent" } :: unknown) :: FixtureContentTypes.BadgedOptions
					return UI.badged(UI.Button { label = "Inbox" }, true, stray)
				end) ~= nil):toBe(true)
			end,
		})

		it("clamps a corner badge inward when it would clip past the viewport edge", {
			id = "native_card::native Card::clamps a corner badge inward when it would clip past the viewport edge",
			run = function()
				local world = worlds.new(function(UI: FacetControls)
					return UI.badged(UI.Button { Name = "Rewards", label = "Rewards" }, 1)
				end)
				local wrapper = world.get("Rewards+badge", "Frame")
				local corner = world.get("Corner", "Frame", wrapper)
				local badge = world.get("CornerBadge", "TextLabel", wrapper)
				local env = world.engine.environment
				env.poke(world.screen, "AbsolutePosition", world.V2(0, 0))
				env.poke(world.screen, "AbsoluteSize", world.V2(1920, 1080))
				env.poke(corner, "AbsolutePosition", world.V2(1912, 12))
				env.poke(badge, "AbsoluteSize", world.V2(22, 24))
				env.step(1 / 60)
				expect(badge.Position.X.Offset):toBe(-5)
				expect(badge.Position.Y.Offset):toBe(2)
				world.stop()
			end,
		})

		it("puts an icon tab count on the icon corner and a text tab count in a trailing pill", {
			id = "native_card::native Card::puts an icon tab count on the icon corner and a text tab count in a trailing pill",
			run = function()
				local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.TabView {
						selection = Compose.cell("inbox"),
						placement = "topBar" :: "topBar",
						tabs = {
							{
								id = "inbox",
								label = "Inbox",
								icon = "menu",
								badge = 3,
								content = function(): Instance
									return Host.Frame {}
								end,
							} :: FixtureNavigationTypes.Tab,
							{
								id = "sent",
								label = "Sent",
								badge = 2,
								content = function(): Instance
									return Host.Frame {}
								end,
							} :: FixtureNavigationTypes.Tab,
						},
					}
				end)
				local tabs = world.get("Tabs", "ScrollingFrame")
				local inbox = world.get("inbox", "TextButton", tabs)
				local seal = Nodes.as(inbox:FindFirstChild("CornerBadge", true), "TextLabel")
				expect(seal ~= nil and seal.Text == "3"):toBe(true)
				expect((seal:HasTag("facet-status-error"))):toBe(true)
				expect(seal:FindFirstAncestorWhichIsA("ImageLabel") ~= nil):toBe(true)
				local sent = world.get("sent", "TextButton", tabs)
				expect((sent:FindFirstChild("CornerBadge", true))):toBeNil()
				expect(Nodes.as(sent:FindFirstChild("Count", true), "TextLabel").Text):toBe("2")
				expect((sent:GetAttribute("label"))):toBe("Sent (2)")
				world.stop()
				local pickers = worlds.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						UI.Picker "Icons" {
							style = "segmented" :: "segmented",
							selected = Compose.cell("a"),
							options = {
								{ value = "a", label = "Inbox", icon = "menu", badge = 3 },
								{ value = "b", label = "Sent", icon = "flag" },
							},
						},
						UI.Picker "Words" {
							style = "segmented" :: "segmented",
							selected = Compose.cell("a"),
							options = {
								{ value = "a", label = "Inbox", badge = 3 },
								{ value = "b", label = "Sent" },
							},
						},
					}
				end)
				local icons = pickers.get("Icons", "ScrollingFrame")
				local iconSeal =
					Nodes.as(pickers.get("a", "TextButton", icons):FindFirstChild("CornerBadge", true), "TextLabel")
				expect(iconSeal ~= nil and iconSeal.Text == "3"):toBe(true)
				expect(iconSeal:FindFirstAncestorWhichIsA("ImageLabel") ~= nil):toBe(true)
				local segment = pickers.get("a", "TextButton", icons)
				expect(segment.AutomaticSize.Name):toBe("X")
				expect(assert(segment:FindFirstChildWhichIsA("UISizeConstraint")).MinSize.X <= 44):toBe(true)
				local shown = {}
				for _, node in pickers.get("a", "TextButton", icons):GetDescendants() do
					if
						(node:IsA("TextLabel") or node:IsA("TextButton"))
						and node.Visible
						and node.TextTransparency < 1
						and node.Name ~= "CornerBadge"
						and node.Text ~= ""
					then
						table.insert(shown, node.Text)
					end
				end
				expect((table.concat(shown, ","))):toBe("Inbox")
				expect((pickers.get("b", "TextButton", icons):FindFirstChild("CornerBadge", true))):toBeNil()
				local words = pickers.get("a", "TextButton", pickers.get("Words", "ScrollingFrame"))
				expect((words:FindFirstChild("CornerBadge", true))):toBeNil()
				expect(Nodes.as(words:FindFirstChild("Count", true), "TextLabel").Text):toBe("3")
				expect((words:GetAttribute("label"))):toBe("Inbox (3)")
				pickers.stop()
			end,
		})

		it(
			"keeps primaryAction in flow below title and caption when the card has no body activation",
			function(_own, check)
				local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						Size = UDim2.fromOffset(320, 800),
						UI.Card "ShopPart" {
							title = "Flux Coil V2",
							caption = "+5 SPD induction motor",
							glyph = "wrench",
							primaryAction = { label = "Buy Part", onActivate = function() end },
						},
					}
				end, { motionLevel = "none" })
				check:defer(world.stop)
				local card = world.get("ShopPart", "Frame")
				local reveal = world.get("Reveal", "Frame", card)
				expect(reveal.Parent):toBe(card)
				expect(reveal.AnchorPoint):toBe(world.V2(0, 0))
				expect(reveal.Interactable):toBe(true)
			end
		)
	end)

	return nil
end
