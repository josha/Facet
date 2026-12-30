--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local Icons = require("../src/ui/icons")
local ThemeTypes = require("../src/ui/theme_types")
local MediaTypes = require("../src/ui/media_types")
local context = require("../src/ui/context")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local StandardIcons = require("../examples/standard_icons")
local Nodes = require("./lib/nodes")
local World = require("./lib/world")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local fresh = require("./native_themes_media_fixtures").fresh
	local sheetOf = require("./native_themes_media_fixtures").sheetOf
	local style = require("./native_themes_media_fixtures").style

	describe("sound icon catalog", function()
		local case = Cases.bdd(it, "native_themes_media::sound icon catalog::")
		case("provides bundled sound placeholders and preserves theme overrides", function()
			for _, name in { "speaker", "volume", "mute" } do
				local entry = assert(Icons.resolve(name))
				expect(
					string.find(assert(entry.contentId), "rbxasset://textures/ui/VoiceChat/SpeakerLight/", 1, true) == 1
				):toBe(true)
				expect(Facet.themes.resolveIcon({}, name)):toBe(entry.contentId)
			end
			local catalog: { [string]: ThemeTypes.IconEntry } = { mute = "rbxassetid://123" }
			local override: ThemeTypes.IconRegistry = { icons = catalog }
			expect(Facet.themes.resolveIcon(override, "mute")):toBe("rbxassetid://123")
		end)
	end)

	describe("game glyph catalog", function()
		local case = Cases.bdd(it, "native_themes_media::game glyph catalog::")
		case("registers game glyphs as standard art below theme icons", function()
			local names = {
				"star",
				"heart",
				"chat",
				"gift",
				"coin",
				"gem",
				"bag",
				"trophy",
				"crown",
				"lock",
				"bolt",
				"wrench",
				"timer",
				"car",
			}
			for _, name in names do
				local art = assert(Icons.ART[name], name)
				expect(art.assetName):toBe("facet_icon_" .. name)
				expect(art.tintRole):toBe("content")
				expect(art.contentId):toBe(StandardIcons.CONTENT[name])
				expect(Facet.themes.resolveIcon({}, name)):toBe(StandardIcons.CONTENT[name])
				local standard = StandardIcons.apply(Facet.themes.neutralPackage())
				expect(Facet.themes.resolveIcon(standard, name)):toBe(StandardIcons.CONTENT[name])
				expect(Facet.themes.resolveIcon(standard, name .. ".fill")):toBe(StandardIcons.CONTENT[name])
				local catalog: { [string]: ThemeTypes.IconEntry } = { [name] = "rbxassetid://7" }
				local themed: ThemeTypes.IconRegistry = { icons = catalog }
				expect(Facet.themes.resolveIcon(themed, name)):toBe("rbxassetid://7")
			end
			expect(Facet.themes.resolveIcon(StandardIcons.apply(Facet.themes.neutralPackage()), "person")):toBe(
				StandardIcons.CONTENT.person
			)
			expect(Facet.themes.resolveIcon({}, "kart")):toBe(nil)
		end)
	end)

	describe("native themes and media", function()
		require("./native_themes_media_button_chrome")(verifyHarness)
		require("./native_themes_media_depth_and_motion")(verifyHarness)
		require("./native_themes_media_metrics")(verifyHarness)
		require("./native_themes_media_artwork")(verifyHarness)
		require("./native_themes_media_validation")(verifyHarness)
		require("./native_themes_media_visibility")(verifyHarness)
		require("./native_themes_media_progress_arcs")(verifyHarness)
	end)

	describe("native Avatar and AvatarGroup per-input rules", function()
		local case = Cases.bdd(it, "native_themes_media::native Avatar and AvatarGroup per-input rules::")
		local function roster(count: number): { MediaTypes.AvatarMember }
			local items: { MediaTypes.AvatarMember } = {}
			for i = 1, count do
				items[i] = { id = `p{i}`, name = `Player {i}` }
			end
			return items
		end
		local function inputWorld(own: (() -> ()) -> (), touch: boolean): World.World
			return fresh(own, { touchEnabled = touch, mouseEnabled = not touch })
		end

		case("lights only the avatar under the pointer and leaves passive faces out of input", function(own)
			local w = World.mount(function(UI: Facet.Controls, Host: Facet.Host)
				return Host.Frame {
					UI.Avatar "Passive" { name = "Pat Lane" },
					UI.Avatar "Ada" { name = "Ada Quill", onActivate = function() end },
					UI.Avatar "Bo" { name = "Bo Lane", onActivate = function() end },
				}
			end, { touchEnabled = false, mouseEnabled = true })
			own(w.stop)
			local passive, ada, bo =
				w.get("Passive", "TextButton"), w.get("Ada", "TextButton"), w.get("Bo", "TextButton")
			expect(passive.Interactable):toBe(false)
			expect(ada.Interactable):toBe(true)
			local adaRing, boRing = Nodes.get(ada, "HoverRing", "UIStroke"), Nodes.get(bo, "HoverRing", "UIStroke")
			expect(adaRing:HasTag("facet-avatar-hover")):toBe(true)
			expect(adaRing.Transparency):toBe(1)
			w.poke(ada, "GuiState", w.E.GuiState.Hover)
			expect(adaRing.Transparency):toBe(0)
			expect(boRing.Transparency):toBe(1)
			expect(adaRing.BorderStrokePosition):toBe(w.E.BorderStrokePosition.Inner)
			expect(w.find("HoverRing", passive)):toBe(nil)
		end)

		case("keeps the touch overflow chip its own whole target clear of the stacked faces", function(own)
			local w = inputWorld(own, true)
			local stop, group = Nodes.mount(w.runtime, function()
				return w.UI.AvatarGroup "Team" {
					items = roster(6),
					max = 3,
					controlSize = "compact",
					onOverflow = function() end,
				}
			end, w.screen, "Frame")
			w.track(stop)
			local chip, gap = Nodes.get(group, "Overflow", "TextButton"), Nodes.get(group, "OverflowGap", "Frame")
			local pad = assert(group:FindFirstChildWhichIsA("UIListLayout")).Padding.Offset
			expect(pad < 0):toBe(true)
			expect(Nodes.get(group, "p1", "TextButton").Interactable):toBe(false)
			expect(
				gap.LayoutOrder < chip.LayoutOrder
					and gap.LayoutOrder > Nodes.get(group, "p3", "TextButton").LayoutOrder
			):toBe(true)
			expect(gap.Size.X.Offset + 2 * pad > 0):toBe(true)
			expect(assert(chip:FindFirstChildWhichIsA("UISizeConstraint")).MinSize):toBe(w.V2.new(44, 44))
		end)

		case("keeps a display-only touch overflow chip at the face size", function(own)
			local w = inputWorld(own, true)
			local stop, group = Nodes.mount(w.runtime, function()
				return w.UI.AvatarGroup "Friends" { items = roster(4), max = 3, diameter = 28 }
			end, w.screen, "Frame")
			w.track(stop)
			local chip = Nodes.get(group, "Overflow", "TextButton")
			expect(chip.Selectable):toBe(false)
			expect(assert(chip:FindFirstChildWhichIsA("UISizeConstraint")).MinSize):toBe(w.V2.new(0, 0))
		end)

		case("lets gamepad B pass through a selected overflow chip", function(own)
			local calls = 0
			local w = World.mount(function(UI: Facet.Controls)
				return UI.AvatarGroup "Team" {
					items = roster(3),
					max = 1,
					onOverflow = function()
						calls += 1
					end,
				}
			end, { touchEnabled = false, mouseEnabled = true })
			own(w.stop)
			local chip = w.get("Overflow", "TextButton")
			w.gui.SelectedObject = chip
			for _, node in w.screen:GetDescendants() do
				if node:IsA("InputBinding") then
					expect(node.KeyCode == w.E.KeyCode.ButtonB):toBe(false)
				end
			end
			Nodes.fire(chip.Activated)
			expect(calls):toBe(1)
		end)
	end)

	it("keeps every shipped typography scale readable on every device", {
		id = "native_themes_media::typography::readable shipped scales",
		run = function()
			local packages = { themes.neutralPackage() }
			for _, descriptor in
				{
					require("../examples/themes/classic_desktop"),
					require("../examples/themes/compact_pointer"),
					require("../examples/themes/fantasy_ornate"),
					require("../examples/themes/fantasy_parchment"),
					require("../examples/themes/glossy_mobile"),
					require("../examples/themes/glossy_touch"),
					require("../examples/themes/pixel_quest"),
					require("../examples/themes/scifi_hud"),
				}
			do
				table.insert(packages, assert((descriptor.build(themes))))
			end
			table.insert(packages, assert((require("../examples/facet-lab/themes/foundation").build(themes))))
			for _, pkg in packages do
				for _, device in { "desktop", "phone-portrait", "phone-landscape", "tablet", "console" } do
					local scaled = themes.forDistance(pkg, if device == "console" then "ten-foot" else "near")
					local w = World.create()
					local pref = Compose.cell("Medium")
					context(Compose, w.runtime, { types = w.types, environment = { preferredTextSize = pref } })
					local sheet = sheetOf(w, scaled)
					for _, role in themes.TYPE_ROLES do
						expect(scaled.metrics.typography[role].size >= 14):toBe(true)
						for _, size in { "Medium", "Large", "Larger", "Largest" } do
							pref:set(size)
							expect(style(sheet, ".facet-type-" .. role).TextSize >= 14):toBe(true)
						end
					end
					w.stop()
				end
			end
			local def = themes.neutralPackage()
			def.metrics.typography.caption.size = 12
			def.metrics.typography.body.size = 15
			local resolved = assert((themes.define(def)))
			expect(resolved.metrics.typography.caption.size):toBe(16)
			expect(resolved.metrics.typography.body.size):toBe(17)
			expect(def.metrics.typography.caption.size):toBe(12)
			local compact = themes.neutralPackage()
			compact.metrics.typography.caption.size = 12
			compact.metrics.controls.typography.minimumSize = 14
			expect(assert((themes.define(compact))).metrics.typography.caption.size):toBe(14)
			local tiny = themes.neutralPackage()
			tiny.metrics.typography.caption.size = 10
			tiny.metrics.controls.typography.minimumSize = 8
			expect(assert((themes.define(tiny))).metrics.typography.caption.size):toBe(14)
		end,
	})

	require("./native_themes_media_paint")(verifyHarness)
end
