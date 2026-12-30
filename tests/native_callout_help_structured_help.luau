--!strict

local InputTypes = require("../src/ui/input_types")
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local OverlayTypes = require("../src/ui/overlay_types")
local NavigationProps = require("../src/ui/navigation_props")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local materialize = require("./lib/materialize")
	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local themes = require("../src/ui/themes")(Compose)
	local overlay = require("./lib/overlay_world")
	local placement = require("../src/ui/overlay_placement")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local LIFT = require("./native_callout_help_fixtures").LIFT
	local corner = require("./native_callout_help_fixtures").corner
	local near = require("./native_callout_help_fixtures").near
	local edgeCell = require("./native_callout_help_fixtures").edgeCell
	local tip = require("./native_callout_help_fixtures").tip
	local mount = require("./native_callout_help_fixtures").mount

	describe("native help: the structured form and the live plate", function()
		local scenario = Cases.bdd(it, "native_callout_help::native help: the structured form and the live plate::")
		local function helped(value: InputTypes.HelpSpec | string)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame { Name = "Screen", UI.Button "Post" { label = "Post", help = value } }
			end, { motionLevel = "none" })
			local post = w.get("Post", "TextButton")
			w.engine.environment.poke(post, "AbsolutePosition", Vector2.new(300, 200))
			w.engine.environment.poke(post, "AbsoluteSize", Vector2.new(80, 44))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = post
			w.advance(0.5)
			return w
		end

		scenario("a title, a body and a display-only shortcut paint in one plate", function()
			local before = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "Screen",
					UI.Button "Post" { label = "Post", help = "Posts it" },
				}
			end)
			local post = before.get("Post", "TextButton")
			before.engine.environment.poke(before.input, "PreferredInput", before.Enum.PreferredInput.Gamepad)
			before.gui.SelectedObject = post
			before.advance(0.5)
			local contexts = 0
			for _, node in before.screen:GetDescendants() do
				if node:IsA("InputContext") then
					contexts += 1
				end
			end
			before.stop()
			local w = helped({ title = "Post", body = "Posts this avatar", shortcut = { { "Ctrl", "P" }, { "F2" } } })
			expect(w.get("HelpTitle", "TextLabel").Text):toBe("Post")
			expect(w.get("HelpText", "TextLabel").Text):toBe("Posts this avatar")
			expect(w.get("HelpShortcut", "TextLabel").Text):toBe("Ctrl+P or F2")
			local after = 0
			for _, node in w.screen:GetDescendants() do
				if node:IsA("InputContext") then
					after += 1
				end
			end
			expect(after):toBe(contexts)
			w.stop()
		end)

		scenario("edge and align place the plate", function()
			local w = helped({ body = "Posts it", edge = "trailing", align = "end" })
			local panel = w.get("Help", "Frame")
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(120, 30))
			local expected = placement.solve({
				source = { x = 300, y = 200, w = 80, h = 44 },
				size = { w = 120, h = 30 },
				safe = { x = 8, y = 8, w = 800 - 16, h = 600 - 16 },
				edge = "trailing",
				align = "end",
				gap = 6 + LIFT,
			})
			local x, y = corner(panel)
			expect((near(x, expected.x))):toBe(true)
			expect((near(x, 300 + 80 + 6 + LIFT))):toBe(true)
			expect((near(y, 200 + 44 - 30))):toBe(true)
			w.stop()
		end)

		scenario("the string form paints exactly as before: no title node", function()
			local w = helped("Posts this avatar")
			expect((w.find("HelpTitle"))):toBeNil()
			expect((w.find("HelpShortcut"))):toBeNil()
			expect(w.get("HelpText", "TextLabel").Text):toBe("Posts this avatar")
			local panel = w.get("Help", "Frame")
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(100, 30))
			local x, y = corner(panel)
			expect((near(y, 200 - 30 - 6 - LIFT))):toBe(true)
			expect((near(x, 300 + 40 - 50))):toBe(true)
			expect(
				w.get("HelpTail", "Frame") ~= nil
					and w.find("HelpTailSeam") == nil
					and w.get("Outline", "Path2D") ~= nil
			):toBe(true)
			expect(w.get("HelpTail", "Frame").Size.X.Offset):toBe(16)
			expect((near(w.get("HelpTail", "Frame").Position.Y.Offset, 200 - 6 - LIFT))):toBe(true)
			expect((w.get("HelpTail", "Frame"):HasTag("facet-tail"))):toBe(true)
			w.stop()
		end)

		scenario("malformed tables are refused by name at construction", function()
			for index, bad in
				{
					{ title = "T" },
					{ body = "" },
					{ body = "Posts", extra = true },
					{ body = "Posts", shortcut = { "Ctrl" } },
					{ body = "Posts", shortcut = { {} } },
					{ body = "Posts", edge = "overlap" },
					{ body = "Posts", align = "middle" },
					{ body = 4 },
				}
			do
				local ok, failure = pcall(function()
					Nodes.invoke(helped, bad).stop()
				end)
				expect(`case {index}: {ok}`):toBe(`case {index}: false`)
				expect(string.find(tostring(failure), "help", 1, true) ~= nil):toBe(true)
			end
			helped({ title = "Post", body = "" }).stop()
		end)

		scenario("safe insets that grow under a live plate keep it inside the new safe box", function()
			local w = helped({ body = "Posts it", edge = "trailing" })
			local panel = w.get("Help", "Frame")
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(200, 30))
			expect((near((corner(panel)), 386 + LIFT))):toBe(true)
			w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(500, 600))
			expect((corner(panel)) + 200 <= 500 - 8 + 0.5):toBe(true)
			w.stop()
		end)
	end)

	describe("native help: the plate arrives as one unit", function()
		local scenario = Cases.bdd(it, "native_callout_help::native help: the plate arrives as one unit::")
		local function hovered(options: ControlOptions?)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "Screen",
					UI.Button "Post" {
						label = "Post",
						help = {
							title = "Save",
							body = "Saves your setup",
							shortcut = { { "Ctrl", "S" } },
							edge = "top",
						},
					},
				}
			end, options)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = w.get("Post", "TextButton")
			w.advance(0.45)
			return w
		end

		scenario("the whole plate fades once at rest over the theme's normal motion duration", function()
			local themes = require("../src/ui/themes")(Compose)
			for _, duration in { 0.2, 0.4 } do
				local package = themes.neutralPackage()
				package.metrics.motion.normal = duration
				local fadeShare = if duration == 0.2 then 0.6 else 1
				package.metrics.motion.presentFadeIn = fadeShare
				assert(package.metrics.motion.easing).present = if duration == 0.2 then "outCubic" else "outQuad"
				local defined = themes.define(package)
				local w = hovered({ theme = assert(defined) })
				local panel = w.get("Help", "Frame")
				w.engine.environment.poke(panel, "AbsoluteSize", w.Vector2.new(120, 60))
				local labels: { TextLabel } = {
					w.get("HelpTitle", "TextLabel"),
					w.get("HelpText", "TextLabel"),
					w.get("HelpShortcut", "TextLabel"),
				}
				for index, label in labels do
					w.engine.environment.poke(label, "AbsolutePosition", w.Vector2.new(8, 6 + (index - 1) * 16))
					w.engine.environment.poke(label, "AbsoluteSize", w.Vector2.new(104, 16))
					w.engine.environment.poke(label, "TextBounds", w.Vector2.new(80, 16))
				end
				w.advance(0, 2)
				expect(fadeKit.of(panel)):toBe(1)
				local position, anchor = panel.Position, panel.AnchorPoint
				local previous = 1
				local easing = if duration == 0.2 then Compose.easing.outCubic else Compose.easing.outQuad
				for frame = 1, 24 do
					w.advance(duration / 24)
					local alpha = fadeKit.of(panel)
					expect(math.abs(alpha - (1 - math.clamp(easing(frame / 24) / easing(fadeShare), 0, 1))) < 1e-6):toBe(
						true
					)
					expect(alpha <= previous):toBe(true)
					expect(materialize.of(panel).Scale):toBe(1)
					expect(panel.Position):toBe(position)
					expect(panel.AnchorPoint):toBe(anchor)
					expect(panel:FindFirstChild("PresentationContent", true)):toBe(nil)
					local group = Nodes.as(panel:FindFirstChild("Fade"), "CanvasGroup")
					expect(math.abs(group.GroupTransparency - alpha) < 1e-6):toBe(true)
					for index, label in labels do
						expect(label:IsDescendantOf(group)):toBe(true)
						expect(label.TextTransparency):toBe(0)
						expect(label.AbsolutePosition - panel.AbsolutePosition):toBe(
							w.Vector2.new(8, 6 + (index - 1) * 16)
						)
					end
					previous = alpha
				end
				expect(fadeKit.of(panel)):toBe(0)
				w.advance(duration, 24)
				expect(fadeKit.of(panel)):toBe(0)
				expect(panel.Position):toBe(position)
				w.stop()
			end
		end)

		scenario("reduced motion shows the plate whole once its size has held", function()
			local w = hovered({ motionLevel = "none" })
			local panel = w.get("Help", "Frame")
			w.engine.environment.poke(panel, "AbsoluteSize", w.Vector2.new(120, 40))
			w.advance(1 / 60, 2)
			expect((fadeKit.of(panel))):toBe(0)
			expect(materialize.of(panel).Scale):toBe(1)
			w.stop()
		end)
	end)

	describe("native Callout: the plate and its tail arrive together", function()
		local scenario = Cases.bdd(it, "native_callout_help::native Callout: the plate and its tail arrive together::")
		it("uses theme arrow artwork on every edge and restores native paint on theme switches", {
			id = "native_callout_help::skinned-tail-outline-theme-switch",
			run = function()
				local neutral = themes.neutralPackage()
				local ornate = assert((require("../examples/themes/fantasy_ornate").build(themes)))
				local ornateDefinition = require("../examples/themes/fantasy_ornate").definition(themes)
				local withoutArrow = Nodes.fields(ornateDefinition)
				local chrome: { [string]: unknown } = {}
				for slot, layer in Nodes.fields(assert(withoutArrow.chrome)) do
					if slot ~= "panelTail" then
						chrome[slot] = layer
					end
				end
				withoutArrow.chrome = chrome
				local defined = Nodes.invoke(themes.define, withoutArrow)
				local framed = assert(defined)
				local selected = Compose.cell(neutral)
				local edge = edgeCell("bottom")
				local w = mount(function(_, _, anchor: GuiObject)
					local fields: NavigationProps.CalloutSpec =
						{ anchor = anchor, onRetire = function() end, title = "Start here", edge = edge }
					return fields
				end, { theme = selected, motionLevel = "none" })
				w.engine.environment.poke(w.get("Plus", "TextButton"), "AbsolutePosition", w.Vector2.new(320, 240))
				w.engine.environment.poke(w.get("Plus", "TextButton"), "AbsoluteSize", w.Vector2.new(80, 44))
				w.engine.environment.poke(w.get("CalloutPanel", "Frame"), "AbsoluteSize", w.Vector2.new(280, 120))
				local outline: Path2D = w.get("Outline", "Path2D")
				local sides: { OverlayTypes.Edge } = { "bottom", "top", "leading", "trailing" }
				for _, side in sides do
					edge:set(side)
					expect(outline.Closed):toBe(true)
					expect(#outline:GetControlPoints()):toBe(11)
					selected:set(ornate)
					expect(outline.Closed):toBe(false)
					expect(#outline:GetControlPoints()):toBe(0)
					expect(outline.Visible):toBe(false)
					local arrow = w.get("Arrow", "Frame")
					local content: GuiObject = w.get("CalloutContent", "Frame")
					local artwork: GuiObject = w.get("ArrowArtwork", "Frame")
					expect(artwork:IsDescendantOf(w.get("CalloutPanel", "Frame"))):toBe(true)
					expect(artwork.ZIndex < content.ZIndex):toBe(true)
					expect(arrow.Size.X.Offset):toBe(32)
					expect(arrow.Size.Y.Offset):toBe(20)
					expect(arrow.Rotation):toBe(({ bottom = 0, top = 180, leading = 90, trailing = -90 })[side])
					expect(assert(w.get("ArrowArtwork", "Frame"):FindFirstChildWhichIsA("ImageLabel", true)).Image):toBe(
						"rbxassetid://70885878191900"
					)
					selected:set(framed)
					expect(outline.Visible):toBe(true)
					expect(outline.Closed):toBe(false)
					expect(#outline:GetControlPoints()):toBe(3)
					selected:set(neutral)
					expect(outline.Visible):toBe(true)
					expect(arrow.Rotation):toBe(45)
				end
				expect(outline.Closed):toBe(true)
				expect(#outline:GetControlPoints()):toBe(11)
				w.stop()
			end,
		})
		scenario(
			"the panel and the tail both wait for the first styled frame and fade over the short duration",
			function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					local anchor = UI.Button "Plus" { label = "+" }
					return Host.Frame {
						Name = "Editor",
						Host.Frame { Name = "Bar", anchor },
						UI.Callout "Tip" {
							anchor = Nodes.as(anchor, "GuiObject"),
							isPresented = true,
							content = tip(Host),
							onRetire = function() end,
						},
					}
				end, nil, { runService = true })
				local panel, arrow = w.get("CalloutPanel", "Frame"), w.get("Arrow", "Frame")
				local content = w.get("CalloutContent", "Frame")
				local contentSize, contentAutomatic = content.Size, content.AutomaticSize
				expect(panel.Visible):toBe(false)
				expect(arrow.Visible):toBe(false)
				w.engine.environment.poke(panel, "AbsoluteSize", w.Vector2.new(280, 120))
				w.advance(1 / 60, 2)
				expect(fadeKit.of(panel)):toBe(1)
				expect(panel.Visible):toBe(true)
				expect(arrow.Visible):toBe(true)
				local previous, intermediate = 1, 0
				for _ = 1, math.ceil(themes.neutralPackage().metrics.motion.fast * 60) + 1 do
					w.advance(1 / 60)
					local alpha = fadeKit.of(panel)
					expect(content.Size):toBe(contentSize)
					expect(content.AutomaticSize):toBe(contentAutomatic)
					expect(alpha <= previous):toBe(true)
					expect(panel.Visible):toBe(arrow.Visible)
					if alpha > 0 and alpha < 1 then
						intermediate += 1
					end
					previous = alpha
				end
				expect(intermediate > 0):toBe(true)
				expect((fadeKit.of(panel))):toBe(0)
				w.stop()
			end
		)
		scenario(
			"the plate's own paint waits for its fade group's first drawn frame, so text and panel appear as one",
			function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					local anchor = UI.Button "Plus" { label = "+" }
					return Host.Frame {
						Name = "Editor",
						Host.Frame { Name = "Bar", anchor },
						UI.Callout "Tip" {
							anchor = Nodes.as(anchor, "GuiObject"),
							isPresented = true,
							content = tip(Host),
							onRetire = function() end,
						},
					}
				end, nil, { runService = true })
				local panel = w.get("CalloutPanel", "Frame")
				expect(panel.Visible):toBe(false)
				w.engine.environment.poke(panel, "AbsoluteSize", w.Vector2.new(280, 120))
				w.advance(0.01)
				local group = Nodes.as(panel:FindFirstChild("Fade"), "CanvasGroup")
				expect(group ~= nil and group:IsA("CanvasGroup")):toBe(true)
				expect((fadeKit.of(panel))):toBe(1)
				expect(group.GroupTransparency > 0.98):toBe(true)
				w.advance(1 / 60, 2)
				w.advance(0.01)
				expect(fadeKit.of(panel) < 1):toBe(true)
				expect(math.abs(group.GroupTransparency - fadeKit.of(panel)) < 1e-6):toBe(true)
				w.advance(0.2)
				expect((panel:FindFirstChild("Fade"))):toBeNil()
				expect((fadeKit.of(panel))):toBe(0)
				w.stop()
			end
		)
	end)
end
