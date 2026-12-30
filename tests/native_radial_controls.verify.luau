--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Radial = require("../src/ui/radial_types")
	local RadialProps = require("../src/ui/radial_props")
	local Compose = require("../src/vendor/compose/src/core")
	local engines = require("./lib/native_engine")
	local Facet = require("../src")
	type Item = Facet.RadialItem<string>
	local action = require("./native_radial_controls_fixtures").action
	local choice = require("./native_radial_controls_fixtures").choice
	type World = {
		engine: engines.Engine,
		gui: GuiService,
		input: UserInputService,
		screen: ScreenGui,
		opened: Compose.Value<boolean>,
		find: (string) -> Instance?,
		step: (number) -> (),
		stop: () -> (),
		layout: VerifyRoblox.UiLayoutController?,
		pointerHost: Instance?,
	}
	local setup = require("./native_radial_controls_fixtures").setup
	local menuItem: (Radial.RadialItem<string>) -> Radial.RadialItem<string> = typed

	describe("radial label fit", function()
		it("keeps opaque skins behind button content", {
			id = "native_radial_controls::radial label fit::keeps opaque skins behind button content",
			run = function()
				local world = setup({
					appearance = "buttons",
					buttonSurface = "none",
					items = {
						action({ id = "look", label = "Look", icon = "facet:search", onSelect = function() end }),
					},
					skin = {
						item = { default = "rbxassetid://1" },
						center = { default = "rbxassetid://2" },
						launcher = { default = "rbxassetid://3" },
					},
				})
				for _, name in { "look", "Center", "Launcher" } do
					local button = Nodes.as(world.find(name), "TextButton")
					local skin = Nodes.as(button:FindFirstChild("RadialSkin"), "ImageLabel")
					local content = Nodes.as(button:FindFirstChild("Content"), "Frame")
					expect(skin.ZIndex < content.ZIndex):toBe(true)
				end
				world.stop()
			end,
		})
		it("keeps selected tool surfaces visible in the native list fallback", {
			id = "native_radial_controls::radial label fit::keeps selected tool surfaces visible in the native list fallback",
			run = function()
				local selected = Compose.cell("plant")
				local world = setup({
					items = {
						choice({ id = "plow", label = "Plow", selected = selected, value = "plow" }),
						choice({ id = "plant", label = "Plant", selected = selected, value = "plant" }),
						choice({ id = "harvest", label = "Harvest", selected = selected, value = "harvest" }),
					},
				})
				world.engine.environment.poke(
					assert(world.find("Modal")),
					"AbsoluteSize",
					world.engine.types.Vector2.new(180, 180)
				)
				expect(Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation")):toBe("list")
				for _, name in { "plow", "plant", "harvest" } do
					expect(Nodes.as(world.find(name), "TextButton").BackgroundTransparency):toBe(0)
					expect(Nodes.as(world.find(name), "TextButton"):HasTag("facet-radial-row")):toBe(true)
				end
				Nodes.fire(Nodes.as(world.find("plow"), "TextButton").Activated)
				expect(selected:peek()):toBe("plow")
				for _ = 1, 10 do
					world.step(1 / 60)
					expect(Nodes.as(world.find("plow"), "TextButton").BackgroundTransparency):toBe(0)
				end
				world.engine.environment.poke(
					assert(world.find("Modal")),
					"AbsoluteSize",
					world.engine.types.Vector2.new(1280, 720)
				)
				expect(Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation")):toBe(
					"radial"
				)
				expect(Nodes.as(world.find("plow"), "TextButton").BackgroundTransparency):toBe(1)
				expect(Nodes.as(world.find("plow"), "TextButton"):HasTag("facet-radial-row")):toBe(false)
				world.stop()
			end,
		})
		it("shows the native list fallback only once its labels are measured", {
			id = "native_radial_controls::radial label fit::shows the native list fallback only once its labels are measured",
			run = function()
				local selected = Compose.cell("plant")
				local function open(measure: boolean): World
					local world = setup(
						{
							items = {
								choice({ id = "plow", label = "Plow", selected = selected, value = "plow" }),
								choice({ id = "plant", label = "Plant", selected = selected, value = "plant" }),
								choice({ id = "harvest", label = "Harvest", selected = selected, value = "harvest" }),
							},
						},
						nil,
						nil,
						if measure
							then {
								measureText = function(node: engines.TextNode)
									local text = node.Text or ""
									return engines.types.Vector2.new(#text * 9, if #text > 0 then 18 else 0)
								end,
							}
							else nil,
						true
					)
					world.engine.environment.poke(
						assert(world.find("Modal")),
						"AbsoluteSize",
						world.engine.types.Vector2.new(180, 180)
					)
					return world
				end
				local measured = open(true)
				local panel = Nodes.as(measured.find("RadialPanel"), "ScrollingFrame")
				expect(panel:GetAttribute("Presentation")):toBe("list")
				expect(panel.Visible):toBe(true)
				measured.stop()
				local unmeasured = open(false)
				panel = Nodes.as(unmeasured.find("RadialPanel"), "ScrollingFrame")
				expect(panel:GetAttribute("Presentation")):toBe("list")
				expect(panel.Visible):toBe(false)
				for _ = 1, 10 do
					unmeasured.step(1 / 60)
				end
				expect(panel.Visible):toBe(true)
				unmeasured.stop()
			end,
		})
		it("captions name icon buttons below each target", {
			id = "native_radial_controls::radial label fit::captions name icon buttons below each target",
			run = function()
				for _, captions in { true, false } do
					local look: Radial.RadialAction<string> =
						{ id = "look", label = "Look", icon = "facet:search", onSelect = function() end }
					local spec: RadialProps.RadialMenuSpec<string> = {
						appearance = "buttons",
						captions = captions,
						items = { look },
					}
					local w = setup(spec)
					local caption =
						Nodes.maybe(Nodes.as(w.find("look"), "TextButton"):FindFirstChild("ItemCaption"), "Frame")
					if captions then
						assert(caption)
						expect(Nodes.as(caption:FindFirstChild("Text"), "TextLabel").Text):toBe("Look")
						expect(caption.Visible):toBe(true)
						expect(caption.Position.Y.Scale):toBe(1)
					else
						expect(caption):toBeNil()
					end
					w.stop()
				end
			end,
		})
		it("places captions at the top leading corner when asked", {
			id = "native_radial_controls::radial label fit::places captions at the top leading corner when asked",
			run = function()
				local look: Radial.RadialAction<string> =
					{ id = "look", label = "Look", icon = "facet:search", onSelect = function() end }
				local spec: RadialProps.RadialMenuSpec<string> = {
					appearance = "buttons",
					captions = true,
					captionPlacement = "topLeading",
					items = { look },
				}
				local w = setup(spec)
				local caption = Nodes.as(Nodes.as(w.find("look"), "TextButton"):FindFirstChild("ItemCaption"), "Frame")
				expect(caption.AnchorPoint.X):toBe(1)
				expect(caption.AnchorPoint.Y):toBe(1)
				expect(caption.Position.X.Scale):toBe(0)
				expect(caption.Position.Y.Scale):toBe(0)
				w.stop()
			end,
		})
		it("uses the list form when a named round button cannot fit the room", {
			id = "native_radial_controls::radial label fit::uses the list form when a named round button cannot fit the room",
			run = function()
				local function names(icons: { string }?): RadialProps.RadialMenuSpec<string>
					local items: { Item } = {}
					for index, label in { "Pass and play", "Daily puzzle", "Leaderboard", "How to play" } do
						table.insert(
							items,
							action({
								id = "item" .. index,
								label = label,
								icon = if icons then icons[index] else nil,
								onSelect = function() end,
							})
						)
					end
					return { appearance = "buttons", items = items }
				end
				local world = setup(names())
				local V2 = world.engine.types.Vector2
				world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(320, 568))
				expect(Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation")):toBe("list")
				world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(1280, 720))
				expect(Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation")):toBe(
					"radial"
				)
				world.stop()
				local iconic = setup(names({ "flag", "menu", "settings", "star" }))
				iconic.engine.environment.poke(assert(iconic.find("Modal")), "AbsoluteSize", V2.new(320, 568))
				expect(Nodes.as(iconic.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation")):toBe(
					"radial"
				)
				iconic.stop()
			end,
		})
		it("keeps each caption inside the viewport", {
			id = "native_radial_controls::radial label fit::keeps each caption inside the viewport",
			run = function()
				local items: { Item } = {}
				for index, icon in { "flag", "menu", "settings", "star", "edit", "increment" } do
					table.insert(
						items,
						action({ id = "item" .. index, label = "Settings menu", icon = icon, onSelect = function() end })
					)
				end
				local WORDS = 230
				local world = setup({ appearance = "buttons", captions = true, items = items })
				local V2 = world.engine.types.Vector2
				local function edges(): (number, number, number)
					local least: number, most: number, moved: number = math.huge, -math.huge, 0
					for index = 1, #items do
						local button = Nodes.as(world.find("item" .. index), "TextButton")
						local caption = Nodes.as(button:FindFirstChild("ItemCaption"), "Frame")
						world.engine.environment.poke(
							Nodes.as(caption:FindFirstChild("Text"), "TextLabel"),
							"TextBounds",
							V2.new(WORDS, 12)
						)
					end
					for index = 1, #items do
						local button = Nodes.as(world.find("item" .. index), "TextButton")
						local caption = Nodes.as(button:FindFirstChild("ItemCaption"), "Frame")
						local width = button.Size.X.Offset
						local left: number = button.Position.X.Offset
							+ (caption.Position.X.Scale - 0.5) * width
							+ caption.Position.X.Offset
							- caption.AnchorPoint.X * (WORDS + 16)
						local right: number = left + WORDS + 16
						local shift: number = math.abs(caption.Position.X.Offset)
						least = math.min(least, left)
						most = math.max(most, right)
						moved = math.max(moved, shift)
					end
					return least, most, moved
				end
				world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(320, 568))
				expect(Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation")):toBe(
					"radial"
				)
				local least, most, moved = edges()
				expect(least >= 0):toBeTrueWith(`a caption starts at {least}`)
				expect(most <= 320):toBeTrueWith(`a caption ends at {most}`)
				expect(moved > 0):toBeTrueWith("no caption moved at 320 pixels wide")
				world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(1280, 720))
				local _, _, wide = edges()
				expect(wide):toBe(0)
				world.stop()
			end,
		})
		it("keeps short names on one line inside round item targets", {
			id = "native_radial_controls::radial label fit::keeps short names on one line inside round item targets",
			run = function()
				local spec: RadialProps.RadialMenuSpec<string> = {
					appearance = typed<<Radial.Appearance>>("buttons"),
					items = {
						menuItem({ id = "sage", label = "Sage", onSelect = function() end }),
						menuItem({ id = "clay", label = "Clay", onSelect = function() end }),
					},
				}
				local w = setup(spec)
				for _, name in { "sage", "clay" } do
					local button = Nodes.as(w.find(name), "TextButton")
					w.engine.environment.poke(
						Nodes.as(button:FindFirstChild("CaptionMeasure"), "TextLabel"),
						"TextBounds",
						w.engine.types.Vector2.new(36, 16)
					)
					expect(button.TextWrapped):toBe(false)
					expect(button.Size.X.Offset >= 36 + 24):toBe(true)
					expect(button.TextScaled):toBe(false)
					expect(button:HasTag("facet-radial-label")):toBe(true)
				end
				w.stop()
			end,
		})
	end)

	require("./native_radial_controls_captions")(verifyHarness)

	require("./native_radial_controls_placement")(verifyHarness)
end
