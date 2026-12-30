--!strict
local typed = require("./lib/typed")
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local fadeKit = require("./lib/fade")
	local Facet = require("../src")
	local Types = require("../src/ui/types")
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local UserInputType = require("./lib/native_engine").types.Enum.UserInputType
	local FRAME = require("./native_presentation_motion_fixtures").FRAME
	local within = require("./native_presentation_motion_fixtures").within

	verifyHarness:suite("CollapsibleView in place", function()
		local case = Cases.harness(verifyHarness, "native_presentation_motion::CollapsibleView in place::")
		verifyHarness:case("keeps selection input available while its prepared panel reveals", function()
			local expanded = Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls)
				return UI.CollapsibleView "Tips" {
					expanded = expanded,
					content = function(): Instance
						return UI.VStack {
							UI.Button "First" { label = "First" },
							UI.Button "Second" { label = "Second" },
						}
					end,
				}
			end, nil, { runService = true, preRender = true, inputs = true })
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			expanded:set(true)
			local panel, first = w.get("Expanded", "Frame"), w.get("First", "TextButton")
			w.size(panel, 360, 200)
			w.size(w.get("ExpandedBody", "Frame"), 360, 200)
			w.size(first, 328, 44)
			Verify.expect(fadeKit.of(panel)):toBe(1)
			w.advance(1 / 60, 1)
			Verify.expect(fadeKit.of(panel)):toBe(1)
			for _ = 1, 6 do
				for _, node in panel:GetDescendants() do
					if node:IsA("GuiObject") then
						w.engine.environment.poke(node, "AbsolutePosition", node.AbsolutePosition + w.Vector2.new(0, 1))
					end
				end
				w.engine.environment.poke(panel, "AbsolutePosition", panel.AbsolutePosition + w.Vector2.new(0, 1))
				w.advance(1 / 60, 1)
			end
			w.gui.SelectedObject = first
			local at: Instance? = first
			while at and not at:IsA("LayerCollector") do
				if at:IsA("GuiObject") then
					Verify.expect(at.Interactable):toBe(true)
				end
				at = at.Parent
			end
			Nodes.fire(
				w.input.InputBegan,
				{ KeyCode = w.Enum.KeyCode.DPadDown, UserInputType = w.Enum.UserInputType.Gamepad1 }
			)
			Verify.expect(w.gui.SelectedObject):toBe(first)
			w.advance(1, 60)
			Verify.expect(fadeKit.of(panel)):toBe(0)
			Nodes.fire(w.get("Close", "TextButton").Activated)
			Verify.expect(expanded:peek()):toBe(false)
			w.stop()
		end)
		local function tipsWorld(
			options: Types.Config?,
			outsideDismiss: boolean | Compose.ReadOnlyValue<boolean>?,
			setup: overlay.Setup?
		)
			local expanded = Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, _, gui)
				local view = UI.CollapsibleView "Tips" {
					label = "Turn step sets the increment for Rotation and both Turn buttons.",
					expanded = expanded,
					outsideDismiss = outsideDismiss,
					content = function(): Instance
						return UI.Button "Detail" { label = "Detail" }
					end,
				}
				gui.SelectedObject = view
				return Host.Frame { view, UI.Button "Other" { label = "Other" } }
			end, options, setup)
			return w, expanded
		end

		case("takes the content fade's share of the reveal from the theme's motion tokens", function()
			local package = Facet.themes.neutralPackage()
			Verify.expect(package.metrics.motion.revealFadeShare):toBe(0.5)
			package.metrics.motion.revealFadeShare = 1
			local w, expanded = tipsWorld({ theme = package })
			expanded:set(true)
			local fade = w.get("Expanded", "Frame")
			w.engine.environment.poke(w.get("ExpandedBody", "Frame"), "AbsoluteSize", w.Vector2.new(360, 200))
			w.engine.environment.poke(fade, "AbsoluteSize", w.Vector2.new(360, 200))
			Verify.expect((fadeKit.of(fade))):toBe(1)
			w.advance(FRAME * 2, 2)
			w.advance(0.15, 9)
			Verify.expect(fadeKit.of(fade) > 0):toBe(true)
			w.advance(0.15, 9)
			Verify.expect((fadeKit.of(fade))):toBe(0)
			w.stop()
		end)

		case("expands from its trigger into a panel over the page, inside the safe area, without a page dim", function()
			local w, expanded = tipsWorld({ motionLevel = "none" }, nil, { lastInputType = UserInputType.Keyboard })
			local trigger = w.get("Tips", "TextButton")
			w.engine.environment.poke(
				FixtureRoblox.assertInstance(trigger),
				"AbsolutePosition",
				w.Vector2.new(700, 500)
			)
			w.engine.environment.poke(FixtureRoblox.assertInstance(trigger), "AbsoluteSize", w.Vector2.new(120, 44))
			Nodes.fire(trigger.Activated)
			Verify.expect((expanded:peek())):toBe(true)
			local plate = w.get("Expanded", "Frame")
			w.engine.environment.poke(w.get("ExpandedBody", "Frame"), "AbsoluteSize", w.Vector2.new(360, 200))
			Verify.expect((within(plate, trigger))):toBe(false)
			Verify.expect((within(w.get("Detail", "TextButton"), plate))):toBe(true)
			Verify.expect((within(Nodes.as(w.gui.SelectedObject, "TextButton"), plate))):toBe(true)
			Verify.expect((plate:HasTag("facet-panel"))):toBe(true)
			Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
			Verify.expect(plate.Position):toBe(w.engine.types.UDim2.fromOffset(800 - 8 - 360, 600 - 8 - 200))
			local backdrop = w.get("Scrim", "ScrollingFrame")
			Verify.expect(backdrop.BackgroundTransparency):toBe(1)
			Verify.expect((backdrop:HasTag("facet-scrim"))):toBe(false)
			Verify.expect(trigger:FindFirstChildWhichIsA("UICorner", true) ~= nil):toBe(true)
			w.stop()
		end)

		case("fades in at its open rectangle without travelling from the trigger", function()
			local w, expanded = tipsWorld(nil, nil, { lastInputType = UserInputType.Keyboard })
			local trigger = w.get("Tips", "TextButton")
			w.engine.environment.poke(
				FixtureRoblox.assertInstance(trigger),
				"AbsolutePosition",
				w.Vector2.new(700, 500)
			)
			w.engine.environment.poke(FixtureRoblox.assertInstance(trigger), "AbsoluteSize", w.Vector2.new(120, 44))
			expanded:set(true)
			local plate = w.get("Expanded", "Frame")
			w.engine.environment.poke(w.get("ExpandedBody", "Frame"), "AbsoluteSize", w.Vector2.new(360, 200))
			local open = w.engine.types.UDim2.fromOffset(800 - 8 - 360, 600 - 8 - 200)
			for _ = 1, 8 do
				w.advance(FRAME)
				Verify.expect(plate.Position):toBe(open)
			end
			w.advance(0.3, 18)
			Verify.expect(plate.Position):toBe(open)
			w.stop()
		end)

		case("collapses by an outside tap, Cancel and the trigger, and hands focus back", function()
			local w, expanded = tipsWorld({ motionLevel = "none" }, nil, { lastInputType = UserInputType.Keyboard })
			local trigger = w.get("Tips", "TextButton")
			Nodes.fire(trigger.Activated)
			Nodes.fire(w.get("DismissTarget", "TextButton").Activated)
			Verify.expect((expanded:peek())):toBe(false)
			Verify.expect((w.find("Expanded"))):toBeNil()
			Verify.expect(w.gui.SelectedObject):toBe(trigger)
			Nodes.fire(trigger.Activated)
			Verify.expect((within(Nodes.as(w.gui.SelectedObject, "TextButton"), w.get("Expanded", "Frame")))):toBe(true)
			Nodes.fire(w.action("ModalBack").Pressed)
			Verify.expect((expanded:peek())):toBe(false)
			Verify.expect(w.gui.SelectedObject):toBe(trigger)
			Nodes.fire(trigger.Activated)
			Verify.expect((expanded:peek())):toBe(true)
			Nodes.fire(w.get("Close", "TextButton").Activated)
			Verify.expect((expanded:peek())):toBe(false)
			w.stop()
		end)

		case("dismisses just outside the panel while keeping inside clicks open", function()
			for _, kind in { "MouseButton1", "Touch" } do
				local w, expanded = tipsWorld({ motionLevel = "none" })
				Nodes.fire(w.get("Tips", "TextButton").Activated)
				local plate = w.get("Expanded", "Frame")
				w.engine.environment.poke(plate, "AbsolutePosition", w.Vector2.new(100, 100))
				w.engine.environment.poke(plate, "AbsoluteSize", w.Vector2.new(360, 200))
				local catcher = w.get("DismissTarget", "TextButton")
				Nodes.fire(catcher.Activated, {
					UserInputType = assert(w.engine.types.Enum.UserInputType:FromName(kind)),
					Position = w.Vector2.new(450, 150),
				})
				Verify.expect(expanded:peek()):toBe(true)
				Nodes.fire(catcher.Activated, {
					UserInputType = assert(w.engine.types.Enum.UserInputType:FromName(kind)),
					Position = w.Vector2.new(461, 150),
				})
				Verify.expect(expanded:peek()):toBe(false)
				w.stop()
			end
		end)

		case("outside dismissal can change while open without disabling Close or Cancel", function()
			for _, value in typed<<{ boolean | Compose.Value<boolean> }>>({ false, Compose.cell(false) }) do
				local w, expanded = tipsWorld({ motionLevel = "none" }, value)
				local function outside()
					Nodes.fire(w.get("DismissTarget", "TextButton").Activated, {
						UserInputType = w.Enum.UserInputType.MouseButton1,
						Position = w.Vector2.new(10000, 10000),
					})
				end
				expanded:set(true)
				outside()
				Verify.expect(expanded:peek()):toBe(true)
				Nodes.fire(w.get("Close", "TextButton").Activated)
				Verify.expect(expanded:peek()):toBe(false)
				expanded:set(true)
				Nodes.fire(w.action("ModalBack").Pressed)
				Verify.expect(expanded:peek()):toBe(false)
				if type(value) == "table" then
					expanded:set(true)
					value:set(true)
					outside()
					Verify.expect(expanded:peek()):toBe(false)
				end
				w.stop()
			end
		end)

		case("the plate travels at its rest size; the content fades over the first half of it", function()
			local w, expanded = tipsWorld()
			local trigger = w.get("Tips", "TextButton")
			w.engine.environment.poke(
				FixtureRoblox.assertInstance(trigger),
				"AbsolutePosition",
				w.Vector2.new(100, 100)
			)
			w.engine.environment.poke(FixtureRoblox.assertInstance(trigger), "AbsoluteSize", w.Vector2.new(120, 44))
			expanded:set(true)
			local plate, fade = w.get("Expanded", "Frame"), w.get("ExpandedFade", "Frame")
			w.engine.environment.poke(w.get("ExpandedBody", "Frame"), "AbsoluteSize", w.Vector2.new(360, 200))
			w.engine.environment.poke(plate, "AbsoluteSize", w.Vector2.new(360, 200))
			Verify.expect(plate.ClipsDescendants):toBe(true)
			Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
			Verify.expect((fadeKit.of(plate))):toBe(1)
			w.advance(FRAME * 2, 2)
			Verify.expect(plate.Position):toBe(w.engine.types.UDim2.fromOffset(100, 100))
			Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
			Verify.expect(fade.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
			Verify.expect((fadeKit.of(plate))):toBe(1)
			w.advance(0.05, 3)
			Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
			Verify.expect(fadeKit.of(plate) > 0 and fadeKit.of(plate) < 1):toBe(true)
			w.advance(0.1, 6)
			Verify.expect((fadeKit.of(plate))):toBe(0)
			Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
			w.advance(0.15, 9)
			Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
			expanded:set(false)
			w.advance(0.05, 3)
			Verify.expect(fadeKit.of(plate) > 0 and fadeKit.of(plate) < 1):toBe(true)
			w.advance(0.05, 3)
			Verify.expect((Nodes.isDestroyed(plate))):toBe(false)
			Verify.expect((fadeKit.of(plate))):toBe(1)
			Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
			w.advance(0.2, 12)
			Verify.expect((Nodes.isDestroyed(plate))):toBe(true)
			w.stop()
		end)

		case("reduced motion expands and collapses at once", function()
			local w, expanded = tipsWorld({ motionLevel = "none" })
			expanded:set(true)
			local plate = w.get("Expanded", "Frame")
			w.engine.environment.poke(w.get("ExpandedBody", "Frame"), "AbsoluteSize", w.Vector2.new(360, 200))
			w.engine.environment.poke(plate, "AbsoluteSize", w.Vector2.new(360, 200))
			Verify.expect((fadeKit.of(plate))):toBe(1)
			w.advance(FRAME * 2, 2)
			Verify.expect((fadeKit.of(plate))):toBe(0)
			expanded:set(false)
			Verify.expect((Nodes.isDestroyed(plate))):toBe(true)
			w.stop()
		end)
	end)

	verifyHarness:suite("presentation motion: DisclosureGroup", function()
		local case = Cases.harness(verifyHarness, "native_presentation_motion::presentation motion: DisclosureGroup::")
		local function disclosureWorld(options: ControlOptions?)
			local expanded = Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls)
				return UI.DisclosureGroup "Settings" {
					label = "Appearance",
					expanded = expanded,
					content = function(): Instance
						return UI.Button "Palette" { label = "Palette" }
					end,
				}
			end, options)
			return w, expanded
		end

		case("reveals the height, fades the content in its first half and turns the chevron, frame by frame", function()
			local w, expanded = disclosureWorld()
			local caret = Nodes.as(Nodes.find(w.get("Header", "TextButton"), "LeadingIcon"), "ImageLabel")
			Verify.expect(caret.Rotation):toBe(0)
			expanded:set(true)
			local reveal, fade = Nodes.as(w.find("Reveal"), "Frame"), Nodes.as(w.find("RevealFade"), "Frame")
			Verify.expect(fade:FindFirstChild("FadeStroke")):toBeNil()
			w.engine.environment.poke(fade, "AbsoluteSize", Vector2.new(300, 120))
			Verify.expect(reveal.ClipsDescendants):toBe(true)
			Verify.expect(reveal.AutomaticSize):toBe(w.Enum.AutomaticSize.None)
			Verify.expect(reveal.Size.Y.Offset):toBe(0)
			Verify.expect((fadeKit.of(fade))):toBe(1)
			Verify.expect(caret.Rotation):toBe(-90)
			local height, rotation = 0, -90
			for _ = 1, 12 do
				w.advance(FRAME)
				Verify.expect(reveal.Size.Y.Offset >= height):toBe(true)
				Verify.expect(caret.Rotation > rotation):toBe(true)
				height, rotation = reveal.Size.Y.Offset, caret.Rotation
			end
			Verify.expect(height > 0 and height < 120):toBe(true)
			Verify.expect((fadeKit.of(fade))):toBe(0)
			w.advance(0.1, 6)
			Verify.expect(reveal.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			Verify.expect(reveal.Size.Y.Offset):toBe(0)
			Verify.expect((fadeKit.of(fade))):toBe(0)
			Verify.expect(caret.Rotation):toBe(0)
			w.stop()
		end)

		case("collapsing content leaves the selection ring at once and disposes after the motion", function()
			local w, expanded = disclosureWorld()
			expanded:set(true)
			w.advance(0.3, 18)
			local reveal, fade = w.get("Reveal", "Frame"), w.get("RevealFade", "Frame")
			w.engine.environment.poke(fade, "AbsoluteSize", Vector2.new(300, 120))
			local palette = w.get("Palette", "TextButton")
			w.gui.SelectedObject = palette
			expanded:set(false)
			Verify.expect(reveal.Interactable):toBe(false)
			Verify.expect(w.gui.SelectedObject):toBe(w.get("Header", "TextButton"))
			w.advance(FRAME)
			local height = reveal.Size.Y.Offset
			Verify.expect(height > 0 and height < 120):toBe(true)
			for _ = 1, 5 do
				w.advance(FRAME)
				Verify.expect(reveal.Size.Y.Offset <= height):toBe(true)
				height = reveal.Size.Y.Offset
			end
			Verify.expect((Nodes.isDestroyed(palette))):toBe(false)
			w.advance(0.2, 12)
			Verify.expect((Nodes.isDestroyed(palette))):toBe(true)
			Verify.expect((w.find("Reveal"))):toBeNil()
			Verify.expect(w.gui.SelectedObject):toBe(w.get("Header", "TextButton"))
			w.stop()
		end)
	end)
end
