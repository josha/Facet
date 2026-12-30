--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local Radial = require("../src/ui/radial_types")
	local Compose = require("../src/vendor/compose/src/core")
	type Item = Radial.RadialItem<string>
	local action = require("./native_radial_controls_fixtures").action
	local setup = require("./native_radial_controls_fixtures").setup
	local compass = require("./native_radial_controls_fixtures").compass
	local menuItem: (Radial.RadialItem<string>) -> Radial.RadialItem<string> = typed

	it("a corner ring keeps Close on its corner and names the item outside the ring", {
		id = "native_radial_controls::native radial interaction policies::a corner ring keeps Close on its corner and names the item outside the ring",
		run = function()
			local items: { Item } = {}
			for _, id in { "look", "pack", "wave" } do
				table.insert(items, action({ id = id, label = id, icon = "flag", onSelect = function() end }))
			end
			local world = setup({
				isPresented = Compose.cell(false),
				preset = "bottom-left",
				center = "empty",
				appearance = "buttons",
				items = items,
			})
			local V2 = world.engine.types.Vector2
			local launcher = Nodes.as(world.find("Launcher"), "TextButton")
			world.engine.environment.poke(launcher, "AbsolutePosition", V2.new(20, 420))
			world.engine.environment.poke(launcher, "AbsoluteSize", V2.new(40, 40))
			world.opened:set(true)
			expect((world.find("Sector-$navigation"))):toBeNil()
			local centre = Nodes.as(world.find("Center"), "TextButton")
			expect(centre.Position.X.Offset):toBe(40)
			expect(centre.Position.Y.Offset):toBe(440)
			expect(centre.Visible):toBe(true)
			world.engine.environment.fakeOn(world.input, "GetLastInputType", function()
				return world.engine.types.Enum.UserInputType.MouseMovement
			end)
			Nodes.fire(Nodes.as(world.find("pack"), "TextButton").MouseEnter)
			local preview = Nodes.as(world.find("SelectionPreview"), "TextLabel")
			expect(preview.Text):toBe("pack")
			local reach = 0
			for _, id in { "look", "pack", "wave" } do
				local at = Nodes.as(world.find(id), "TextButton").Position
				reach = math.max(reach, math.sqrt((at.X.Offset - 40) ^ 2 + (at.Y.Offset - 440) ^ 2))
			end
			expect(preview.Position.X.Offset > 40 + reach * 0.7):toBe(true)
			expect(preview.Position.Y.Offset < 440 - reach * 0.7):toBe(true)
			expect(preview.AnchorPoint):toBe(V2.new(0, 1))
			Nodes.fire(centre.Activated)
			expect((world.opened:peek())):toBe(false)
			world.stop()
		end,
	})

	it("blooms from its launcher on a measured screen instead of travelling in from a default one", {
		id = "native_radial_controls::native radial interaction policies::blooms from its launcher on a measured screen instead of travelling in from a default one",
		run = function()
			local world = setup({
				isPresented = Compose.cell(false),
				distribution = "compass",
				items = compass(function() end),
			}, true)
			local V2 = world.engine.types.Vector2
			world.engine.environment.poke(world.screen, "AbsoluteSize", V2.new(1600, 900))
			local launcher = Nodes.as(world.find("Launcher"), "TextButton")
			world.engine.environment.poke(launcher, "AbsolutePosition", V2.new(1380, 680))
			world.engine.environment.poke(launcher, "AbsoluteSize", V2.new(40, 40))
			world.opened:set(true)
			local function offset(name: string)
				local at = Nodes.as(world.find(name), "TextButton").Position
				return at.X.Offset - 1400, at.Y.Offset - 700
			end
			local _, early = offset("N")
			expect((select(1, offset("Center")))):toBe(0)
			world.step(0.4)
			expect((select(1, offset("Center")))):toBe(0)
			local _, settled = offset("N")
			expect(math.abs(early) < math.abs(settled) * 0.5):toBe(true)
			world.stop()
		end,
	})

	it("takes ringWidth as a theme width or pixels and grows a ring until each label fits", {
		id = "native_radial_controls::native radial interaction policies::takes ringWidth as a theme width or pixels and grows a ring until each label fits",
		run = function()
			local function band(width: "narrow" | "regular" | "wide" | number, label: string)
				local world = setup({
					ringWidth = width,
					items = {
						menuItem({ id = "a", label = label, onSelect = function() end }),
						menuItem({ id = "b", label = "B", onSelect = function() end }),
						menuItem({ id = "c", label = "C", onSelect = function() end }),
					},
				})
				local reach = 240 - Nodes.as(world.find("a"), "TextButton").Position.Y.Offset
				world.stop()
				return reach
			end
			expect((band("wide", "A"))):toBe(band(88, "A"))
			expect((band("narrow", "A"))):toBe(band(48, "A"))
			expect(band("wide", "A") > band("narrow", "A")):toBe(true)
			expect(band(48, "Wear the lantern") > band(48, "A")):toBe(true)
			local ok, message = pcall(Nodes.invoke, band, "huge", "A")
			expect(ok):toBe(false)
			expect(string.find(tostring(message), "ringWidth", 1, true) ~= nil):toBe(true)
		end,
	})

	it("shows either a glyph or a word on a ring item, never both over each other", {
		id = "native_radial_controls::native radial interaction policies::shows either a glyph or a word on a ring item, never both over each other",
		run = function()
			local world = setup({
				appearance = "buttons",
				items = {
					menuItem({
						id = "map",
						label = "Map",
						compactLabel = { icon = "flag" },
						onSelect = function() end,
					}),
					menuItem({
						id = "wave",
						label = "Wave",
						icon = "flag",
						onSelect = function() end,
					}),
				},
			})
			local function shown(button: Instance?)
				local words: string = Nodes.as(button, "TextButton").Text
				for _, node in assert(Nodes.as(button, "TextButton"):GetDescendants()) do
					if node:IsA("TextLabel") and node.Visible and node.TextTransparency < 1 then
						words ..= node.Text
					end
				end
				local icon =
					Nodes.as(assert(Nodes.as(button, "TextButton"):FindFirstChild("LeadingIcon", true)), "ImageLabel")
				assert(icon and icon:IsA("GuiObject"))
				return words .. "|" .. tostring(icon.Visible)
			end
			expect((shown(Nodes.as(world.find("map"), "TextButton")))):toBe("|true")
			expect((shown(Nodes.as(world.find("wave"), "TextButton")))):toBe("|true")
			world.stop()
		end,
	})

	it("puts the launcher over the object it is anchored to", {
		id = "native_radial_controls::native radial interaction policies::puts the launcher over the object it is anchored to",
		run = function()
			local made: Frame? = nil
			local world = setup(function(engine)
				local frame: Frame = engine.new("Frame")
				made = frame
				return {
					isPresented = Compose.cell(false),
					anchor = frame,
					distribution = "compass",
					items = compass(function() end),
				}
			end)
			local anchor = assert(made)
			local V2 = world.engine.types.Vector2
			world.engine.environment.poke(VerifyRoblox.assertInstance(anchor), "AbsolutePosition", V2.new(300, 200))
			world.engine.environment.poke(VerifyRoblox.assertInstance(anchor), "AbsoluteSize", V2.new(80, 120))
			world.engine.environment.poke(assert(world.find("RadialMenu")), "AbsolutePosition", V2.new(20, 400))
			local launcher = Nodes.as(world.find("Launcher"), "TextButton")
			expect(launcher.AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(launcher.Position.X.Offset):toBe(320)
			expect(launcher.Position.Y.Offset):toBe(-140)
			world.stop()
		end,
	})
end
