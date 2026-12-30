--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local FixtureMediaTypes = require("../src/ui/media_types")
	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local Compose = require("./native_card_fixtures").Compose
	local UDim2 = require("./lib/native_engine").types.UDim2
	local case = Cases.bdd(it, "native_card::native Card::")

	case("keeps the rows of a Card collection after one extreme height and recovers from it", function()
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
	end)

	case("mirrors the seal to the top-left in rtl and shows true as a status dot", function()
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
			return Nodes.invoke(UI.badged, UI.Button { label = "Inbox" }, 1, { direction = "up" })
		end) ~= nil):toBe(true)
		expect(worlds.mountError(function(UI: FacetControls)
			return UI.badged(UI.Button { label = "Inbox" }, 1.5)
		end) ~= nil):toBe(true)
	end)

	case("paints the seal in the error status unless the author names a status", function()
		local status = Compose.cell<<FixtureMediaTypes.Status>>("accent")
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
			local stray = { tone = "accent" }
			return Nodes.invoke(UI.badged, UI.Button { label = "Inbox" }, true, stray)
		end) ~= nil):toBe(true)
	end)

	case("clamps a corner badge inward when it would clip past the viewport edge", function()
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
	end)

	case("puts an icon tab count on the icon corner and a text tab count in a trailing pill", function()
		local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
			return UI.TabView {
				selection = Compose.cell("inbox"),
				placement = "topBar",
				tabs = {
					typed<<FixtureNavigationTypes.Tab>>({
						id = "inbox",
						label = "Inbox",
						icon = "menu",
						badge = 3,
						content = function(): Instance
							return Host.Frame {}
						end,
					}),
					typed<<FixtureNavigationTypes.Tab>>({
						id = "sent",
						label = "Sent",
						badge = 2,
						content = function(): Instance
							return Host.Frame {}
						end,
					}),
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
					style = "segmented",
					selected = Compose.cell("a"),
					options = {
						{ value = "a", label = "Inbox", icon = "menu", badge = 3 },
						{ value = "b", label = "Sent", icon = "flag" },
					},
				},
				UI.Picker "Words" {
					style = "segmented",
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
	end)

	it("keeps primaryAction in flow below title and caption when the card has no body activation", function(_own, check)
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
	end)
end
