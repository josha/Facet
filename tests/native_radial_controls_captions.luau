--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Radial = require("../src/ui/radial_types")
	local Compose = require("../src/vendor/compose/src/core")
	type Item = Radial.RadialItem<string>
	local action = require("./native_radial_controls_fixtures").action
	local setup = require("./native_radial_controls_fixtures").setup

	describe("radial full caption fit", function()
		it("holds the launcher slot while Close replaces its caption", {
			id = "native_radial_controls::radial full caption fit::holds the launcher slot while Close replaces its caption",
			run = function()
				for _, label in { "Quick accent", "Tools" } do
					local world = setup({
						label = label,
						isPresented = Compose.cell(false),
						items = { action({ id = "sage", label = "Sage", onSelect = function() end }) },
					})
					local launcher = Nodes.as(world.find("Launcher"), "TextButton")
					local root = Nodes.as(launcher.Parent, "Frame")
					world.engine.environment.poke(root, "AbsoluteSize", world.engine.types.Vector2.new(140, 44))
					local size, automatic = root.Size, root.AutomaticSize
					for _ = 1, 3 do
						Nodes.fire(launcher.Activated)
						expect(world.opened:peek()):toBe(true)
						expect(launcher.Visible):toBe(false)
						expect(root.Size):toBe(world.engine.types.UDim2.fromOffset(140, 44))
						expect(root.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
						Nodes.fire(Nodes.as(world.find("Center"), "TextButton").Activated)
						expect(world.opened:peek()):toBe(false)
						expect(launcher.Visible):toBe(true)
						expect(root.Size):toBe(size)
						expect(root.AutomaticSize):toBe(automatic)
					end
					world.stop()
				end
			end,
		})

		it("fits iconless tool captions and button padding inside the default wedges", {
			id = "native_radial_controls::radial full caption fit::fits iconless tool captions and button padding inside the default wedges",
			run = function()
				local world = setup({
					items = {
						action({ id = "plant", label = "Plant", onSelect = function() end }),
						action({ id = "harvest", label = "Harvest", onSelect = function() end }),
						action({ id = "plow", label = "Plow", onSelect = function() end }),
					},
				})
				for _, id in { "plant", "harvest", "plow" } do
					world.engine.environment.poke(
						Nodes.as(Nodes.as(world.find(id), "TextButton"):FindFirstChild("CaptionMeasure"), "TextLabel"),
						"TextBounds",
						world.engine.types.Vector2.new(36, 16)
					)
				end
				world.step(1)
				for _, id in { "plant", "harvest", "plow" } do
					local button = Nodes.as(world.find(id), "TextButton")
					expect(button.Size.X.Offset >= 36 + 24):toBe(true)
					expect(button.TextWrapped):toBe(false)
				end
				world.stop()
			end,
		})

		it("keeps complete iconless captions when a phone launcher bounds the ring", {
			id = "native_radial_controls::radial full caption fit::keeps complete iconless captions when a phone launcher bounds the ring",
			run = function()
				local world = setup({
					label = "Tools",
					items = {
						action({ id = "plant", label = "Plant", onSelect = function() end }),
						action({ id = "harvest", label = "Harvest", onSelect = function() end }),
						action({ id = "plow", label = "Plow", onSelect = function() end }),
					},
				})
				local V2 = world.engine.types.Vector2
				world.engine.environment.poke(world.screen, "AbsoluteSize", V2.new(390, 844))
				local launcher = Nodes.as(world.find("Launcher"), "TextButton")
				world.engine.environment.poke(launcher, "AbsolutePosition", V2.new(16, 350))
				world.engine.environment.poke(launcher, "AbsoluteSize", V2.new(50, 44))
				for _, id in { "plant", "harvest", "plow" } do
					world.engine.environment.poke(
						Nodes.as(Nodes.as(world.find(id), "TextButton"):FindFirstChild("CaptionMeasure"), "TextLabel"),
						"TextBounds",
						V2.new(60, 16)
					)
				end
				world.step(1)
				for _, id in { "plant", "harvest", "plow" } do
					local button = Nodes.as(world.find(id), "TextButton")
					expect(button.Size.X.Scale == 1 or button.Size.X.Offset >= 60 + 24):toBeTrueWith(id)
					expect(button.Text):toBe(
						if id == "plant" then "Plant" elseif id == "harvest" then "Harvest" else "Plow"
					)
					expect(button.TextWrapped):toBe(false)
				end
				world.stop()
			end,
		})

		it("uses the styled caption padding when choosing text over a compact icon", {
			id = "native_radial_controls::radial full caption fit::uses the styled caption padding when choosing text over a compact icon",
			run = function()
				local items: { Item } = {}
				local slots: { Radial.CompassSlot } = { "N", "E", "S", "W" }
				for _, slot in slots do
					table.insert(items, action({ id = slot, label = slot, icon = "flag", slot = slot }))
				end
				local world = setup({ distribution = "compass", items = items })
				for _, id in { "N", "E", "S", "W" } do
					local button = Nodes.as(world.find(id), "TextButton")
					local padding = button:FindFirstChildWhichIsA("UIPadding", true) or world.engine.new("UIPadding")
					padding.Parent = button
					padding.PaddingLeft, padding.PaddingRight =
						world.engine.types.UDim.new(0, 0), world.engine.types.UDim.new(0, 0)
					world.engine.environment.poke(
						Nodes.as(button:FindFirstChild("CaptionMeasure"), "TextLabel"),
						"TextBounds",
						world.engine.types.Vector2.new(12, 16)
					)
				end
				world.step(1)
				for _, id in { "N", "E", "S", "W" } do
					local button = Nodes.as(world.find(id), "TextButton")
					local title = Nodes.maybe(button:FindFirstChild("Title", true), "TextLabel")
					expect(if title then title.Text else Nodes.as(button, "TextButton").Text):toBe(id)
					expect(Nodes.as(button:FindFirstChild("LeadingIcon", true), "ImageLabel").Visible):toBe(false)
				end
				world.stop()
			end,
		})

		it("eight short measured captions keep the ring on a wide screen", {
			id = "native_radial_controls::radial full caption fit::eight short measured captions keep the ring on a wide screen",
			run = function()
				local labels = { "GL", "Nice!", "Go!", "Thanks", "Bend!", "Drift!", "Again?", "GG" }
				local items: { Item } = {}
				for index, label in labels do
					table.insert(items, action({ id = "m" .. index, label = label, onSelect = function() end }))
				end
				local world = setup({ items = items, launcher = false })
				world.engine.environment.poke(
					assert(world.find("Modal")),
					"AbsoluteSize",
					world.engine.types.Vector2.new(1542, 969)
				)
				for index, label in labels do
					world.engine.environment.poke(
						Nodes.as(
							Nodes.as(world.find("m" .. index), "TextButton"):FindFirstChild("CaptionMeasure"),
							"TextLabel"
						),
						"TextBounds",
						world.engine.types.Vector2.new(9 * #label, 16)
					)
				end
				world.step(1)
				expect(Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation")):toBe(
					"radial"
				)
				world.stop()
			end,
		})

		it("a ring never shows a caption wider than its wedge", {
			id = "native_radial_controls::radial full caption fit::a ring never shows a caption wider than its wedge",
			run = function()
				local labels = {
					"Good luck!",
					"Nice racing!",
					"Let's go!",
					"Thanks!",
					"Watch the bend!",
					"Great drift!",
					"One more race?",
					"Well played!",
				}
				for _, perCharacter in { 9, 12 } do
					local items: { Item } = {}
					for index, label in labels do
						table.insert(items, action({ id = "m" .. index, label = label, onSelect = function() end }))
					end
					local world = setup({ items = items, launcher = false })
					local V2 = world.engine.types.Vector2
					world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(1542, 969))
					for index, label in labels do
						world.engine.environment.poke(
							Nodes.as(
								Nodes.as(world.find("m" .. index), "TextButton"):FindFirstChild("CaptionMeasure"),
								"TextLabel"
							),
							"TextBounds",
							V2.new(perCharacter * #label, 16)
						)
					end
					world.step(1)
					if
						Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation") == "radial"
					then
						for index, label in labels do
							local button = Nodes.as(world.find("m" .. index), "GuiObject")
							expect(button.Size.X.Offset >= perCharacter * #label):toBeTrueWith(
								`{label}: a {button.Size.X.Offset} px box for a {perCharacter * #label} px caption`
							)
						end
					end
					world.stop()
				end
			end,
		})

		it("paints a band wider than the Path2D thickness limit with adjacent strokes", {
			id = "native_radial_controls::radial full caption fit::paints a band wider than the Path2D thickness limit with adjacent strokes",
			run = function()
				local labels = {
					"Good luck!",
					"Nice racing!",
					"Let's go!",
					"Thanks!",
					"Watch the bend!",
					"Great drift!",
					"One more race?",
					"Well played!",
				}
				local icons = { "flag", "star", "bolt", "heart", "status.warning", "trophy", "timer", "crown" }
				local items: { Item } = {}
				for index, label in labels do
					table.insert(
						items,
						action({ id = "m" .. index, label = label, icon = icons[index], onSelect = function() end })
					)
				end
				local world = setup({ items = items, launcher = false })
				local V2 = world.engine.types.Vector2
				world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(1542, 969))
				for index, label in labels do
					world.engine.environment.poke(
						Nodes.as(
							Nodes.as(world.find("m" .. index), "TextButton"):FindFirstChild("CaptionMeasure"),
							"TextLabel"
						),
						"TextBounds",
						V2.new(9 * #label, 16)
					)
				end
				world.step(1)
				local widest, extra = 0, 0
				for _, node in world.screen:GetDescendants() do
					if node:IsA("Path2D") and string.find(node.Name, "^Sector") then
						widest = math.max(widest, node.Thickness)
						if node.Name ~= "Sector" and node.Visible then
							extra += 1
						end
					end
				end
				expect(widest <= 100):toBeTrueWith(`a {widest} px stroke`)
				expect(extra > 0):toBeTrueWith("no adjacent stroke for a band wider than 100")
				world.stop()
			end,
		})

		it("an icon that every item shares never replaces a label that does not fit", {
			id = "native_radial_controls::radial full caption fit::an icon that every item shares never replaces a label that does not fit",
			run = function()
				local labels = {
					"Good luck!",
					"Nice racing!",
					"Let's go!",
					"Thanks!",
					"Watch the bend!",
					"Great drift!",
					"One more race?",
					"Well played!",
				}
				local items: { Item } = {}
				for index, label in labels do
					table.insert(
						items,
						action({ id = "m" .. index, label = label, icon = "star", onSelect = function() end })
					)
				end
				local world = setup({ items = items })
				world.engine.environment.poke(
					assert(world.find("Modal")),
					"AbsoluteSize",
					world.engine.types.Vector2.new(390, 760)
				)
				for index, label in labels do
					world.engine.environment.poke(
						Nodes.as(
							Nodes.as(world.find("m" .. index), "TextButton"):FindFirstChild("CaptionMeasure"),
							"TextLabel"
						),
						"TextBounds",
						world.engine.types.Vector2.new(9 * #label, 16)
					)
				end
				world.step(1)
				local list = Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation")
					== "list"
				for index in labels do
					local button = Nodes.as(world.find("m" .. index), "TextButton")
					local glyph = Nodes.as(button:FindFirstChild("LeadingIcon", true), "ImageLabel")
					local iconOnly = not list and glyph ~= nil and glyph.Visible
					expect(iconOnly):toBe(false)
				end
				world.stop()
			end,
		})

		it("uses the full caption and button padding before choosing a glyph", {
			id = "native_radial_controls::radial full caption fit::uses the full caption and button padding before choosing a glyph",
			run = function()
				local items: { Item } = {}
				for _, id in { "settings", "edit", "flag", "trash", "person", "calendar" } do
					table.insert(items, action({ id = id, label = id, icon = id, onSelect = function() end }))
				end
				local world = setup({ items = items })
				world.engine.environment.poke(
					assert(world.find("Modal")),
					"AbsoluteSize",
					world.engine.types.Vector2.new(390, 760)
				)
				local button = Nodes.as(world.find("settings"), "TextButton")
				local title = button:FindFirstChild("Title", true) or button
				world.engine.environment.poke(title, "TextBounds", world.engine.types.Vector2.new(32, 16))
				local measure = Nodes.as(button:FindFirstChild("CaptionMeasure"), "TextLabel")
				local points = Nodes.as(title, "TextLabel").TextSize
				Nodes.as(title, "TextLabel").TextSize = points + 2
				expect(measure.TextSize):toBe(points + 2)
				Nodes.as(title, "TextLabel").TextSize = points
				world.engine.environment.poke(measure, "TextBounds", world.engine.types.Vector2.new(48, 16))
				expect(measure.Text):toBe("settings")
				expect(measure.TextTruncate.Name):toBe("None")
				expect(measure.TextTransparency):toBe(1)
				expect(measure.Interactable):toBe(false)
				expect(Nodes.as(title, "TextLabel").Text):toBe("settings")
				expect(button.Size.X.Offset >= 48 + 24):toBe(true)
				world.engine.environment.poke(measure, "TextBounds", world.engine.types.Vector2.new(104, 16))
				expect(Nodes.as(title, "TextLabel").Text):toBe("")
				expect(Nodes.as(button:FindFirstChild("LeadingIcon", true), "ImageLabel").Visible):toBe(true)
				world.step(1)
				expect(measure.Text):toBe("settings")
				expect(Nodes.as(title, "TextLabel").Text):toBe("")
				local person = Nodes.as(world.find("person"), "TextButton")
				local personTitle = person:FindFirstChild("Title", true) or person
				world.engine.environment.poke(personTitle, "TextBounds", world.engine.types.Vector2.new(36, 16))
				world.engine.environment.poke(
					Nodes.as(person:FindFirstChild("CaptionMeasure"), "TextLabel"),
					"TextBounds",
					world.engine.types.Vector2.new(43, 16)
				)
				expect(Nodes.as(personTitle, "TextLabel").Text == "" or person.Size.X.Offset >= 43):toBe(true)
				world.stop()
			end,
		})
	end)

	describe("native radial interaction policies", function()
		require("./native_radial_controls_content_fit")(verifyHarness)
		require("./native_radial_controls_gamepad_hold")(verifyHarness)
		require("./native_radial_controls_pointer_ownership")(verifyHarness)
		require("./native_radial_controls_center")(verifyHarness)
		require("./native_radial_controls_corner_ring")(verifyHarness)
	end)
end
