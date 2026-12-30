--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local materialize = require("./lib/materialize")
	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local FRAME = require("./native_motion_rest_fixtures").FRAME
	local worlds = require("./lib/content_world")
	local UDim2 = require("./native_motion_rest_fixtures").UDim2
	local NESTED = require("./native_motion_rest_fixtures").NESTED
	local function menu(spec: typeof(require("@repo/tools/typecheck/aliases").MenuSpec))
		spec.label = spec.label or "Options"
		return worlds.new(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame { Name = "S", Size = UDim2.fromOffset(800, 600), UI.Menu "M"(spec) }
		end, {})
	end
	local lay = require("./native_motion_rest_fixtures").lay

	verifyHarness:suite("present at rest: sheet", function()
		local case = Cases.harness(verifyHarness, "native_motion_rest::present at rest: sheet::")
		case("uses layout units for an adapted Popover", function()
			local w = assert(overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Popover {
					isPresented = Compose.cell(true),
					onPresentedChange = function() end,
					source = { rect = { x = 20, y = 30, w = 100, h = 40 } },
					content = function(): Instance
						return Host.TextLabel { Text = "Driver details" }
					end,
				}
			end, { motionLevel = "none" }))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			w.size(w.screen, 400 * 0.513, 800 * 0.513)
			local modal = w.get("Modal", "Frame")
			Verify.expect(modal:GetAttribute("FacetRoute")):toBe("sheet")
			w.size(modal, 400 * 0.513, 800 * 0.513)
			for _, probe in w.all("LayoutUnit", "GuiObject") do
				w.size(probe, 100 * 0.513, 0.513)
			end
			w.advance(0.5, 30)
			Verify.expect(Nodes.as(w.find("SheetPanel"), "GuiObject").Size.X.Offset):toBe(400)
			w.stop()
		end)
		case("uses the mounted viewport before the first layout pass", function()
			local shown = Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Sheet {
					isPresented = shown,
					detent = Compose.cell("medium"),
					content = function(): Instance
						return Host.Frame {}
					end,
				}
			end)
			shown:set(true)
			local panel = w.get("SheetPanel", "Frame")
			Verify.expect(panel.Size.X.Offset):toBe(560)
			Verify.expect(panel.Size.Y.Offset):toBe(300)
			w.stop()
		end)
		case("converts a scaled viewport to layout units", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Sheet {
					isPresented = Compose.cell(true),
					detent = Compose.cell("medium"),
					content = function(): Instance
						return Host.Frame {}
					end,
				}
			end, { motionLevel = "none" })
			w.size(w.get("Modal", "Frame"), 600 * 0.513, 800 * 0.513)
			for _, probe in w.all("LayoutUnit", "GuiObject") do
				w.size(probe, 100 * 0.513, 0.513)
			end
			w.advance(0.5, 30)
			local panel = Nodes.as(w.find("SheetPanel"), "GuiObject")
			Verify.expect(panel.Size.X.Offset):toBe(560)
			Verify.expect(panel.Size.Y.Offset):toBe(400)
			w.stop()
		end)
		case("waits for child layout positions to hold before entrance", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Sheet {
					isPresented = Compose.cell(true),
					detent = Compose.cell("medium"),
					content = function(): Instance
						return Host.Frame { Name = "LateLayout" }
					end,
				}
			end)
			local panel, content = w.get("SheetPanel", "Frame"), w.get("LateLayout", "Frame")
			w.size(w.get("Modal", "Frame"), 800, 600)
			w.size(panel, 400, 300)
			w.size(content, 200, 100)
			for step = 1, 5 do
				w.at(content, 16, 40 + step)
				w.advance(FRAME)
				Verify.expect(fadeKit.of(panel)):toBe(1)
			end
			w.advance(FRAME, 4)
			Verify.expect(fadeKit.of(panel) < 1):toBe(true)
			w.stop()
		end)
		case("keeps preparation transparent before normal motion starts", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Sheet {
					title = "Look summary",
					isPresented = Compose.cell(true),
					detent = Compose.cell("medium"),
					content = function(): Instance
						return Host.TextLabel { Text = "Appearance" }
					end,
				}
			end)
			local panel = w.get("SheetPanel", "Frame")
			Verify.expect(fadeKit.of(panel)):toBe(1)
			w.size(panel, 400, 300)
			w.advance(FRAME, 1)
			Verify.expect(fadeKit.of(panel)):toBe(1)
			w.advance(0.5, 30)
			Verify.expect(fadeKit.of(panel)):toBe(0)
			w.stop()
		end)
	end)

	verifyHarness:suite("rest tracker", function()
		local case = Cases.harness(verifyHarness, "native_motion_rest::rest tracker::")
		case("reduced motion also waits for the plate's size to hold, then shows it whole", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "Screen",
					UI.Button "Post" { label = "Post", help = "Posts it" },
				}
			end, { motionLevel = "none" })
			local post = w.get("Post", "TextButton")
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = post
			w.advance(0.5, 10)
			local panel = w.get("Help", "Frame")
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(120, 30))
			w.advance(FRAME)
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(130, 30))
			w.advance(FRAME)
			Verify.expect((fadeKit.of(panel))):toBe(1)
			w.advance(FRAME)
			w.advance(FRAME)
			Verify.expect((fadeKit.of(panel))):toBe(0)
			Verify.expect(materialize.of(panel).Scale):toBe(1)
			w.stop()
		end)

		case("reduced motion switched on during the wait fades the plate in at scale 1 once its size holds", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "Screen",
					UI.Button "Post" { label = "Post", help = "Posts it" },
				}
			end)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = w.get("Post", "TextButton")
			w.advance(0.5, 10)
			local panel = w.get("Help", "Frame")
			w.advance(FRAME)
			Verify.expect((fadeKit.of(panel))):toBe(1)
			w.engine.environment.poke(w.gui, "ReducedMotionEnabled", true)
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(120, 30))
			w.advance(FRAME, 3)
			Verify.expect(fadeKit.of(panel) < 1):toBe(true)
			Verify.expect(materialize.of(panel).Scale):toBe(1)
			w.advance(0.2, 12)
			Verify.expect((fadeKit.of(panel))):toBe(0)
			w.stop()
		end)

		case("rest waits for a size that holds for a frame, not merely a filled one", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "Screen",
					UI.Button "Post" { label = "Post", help = "Posts it" },
				}
			end)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = w.get("Post", "TextButton")
			w.advance(0.5, 10)
			local panel = w.get("Help", "Frame")
			local scale = materialize.of(panel)
			for index = 1, 5 do
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(100 + index, 30))
				w.advance(FRAME)
				Verify.expect(scale.Scale):toBe(1)
			end
			w.advance(FRAME)
			w.advance(FRAME)
			Verify.expect(scale.Scale):toBe(1)
			Verify.expect(fadeKit.of(panel) < 1):toBe(true)
			w.stop()
		end)

		case("a layout that never stops moving still enters after 0.25 seconds", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "Screen",
					UI.Button "Post" { label = "Post", help = "Posts it" },
				}
			end)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = w.get("Post", "TextButton")
			w.advance(0.5, 10)
			local panel = w.get("Help", "Frame")
			for index = 1, 20 do
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(100 + index, 30))
				w.advance(FRAME)
			end
			Verify.expect(fadeKit.of(panel) < 1):toBe(true)
			w.stop()
		end)
	end)

	verifyHarness:suite("present at rest: menu", function()
		local case = Cases.harness(verifyHarness, "native_motion_rest::present at rest: menu::")
		case("keeps the panel slot fixed while its paint appears", function()
			local world = menu({ items = NESTED, presentation = "menu" })
			Nodes.fire(world.get("Trigger", "TextButton").Activated)
			local panel = world.get("MenuPanel", "Frame", world.screen.Parent)
			lay(world, panel, Vector2.new(220, 200))
			for _ = 1, 3 do
				world.engine.heartbeat:Fire(FRAME)
			end
			Verify.expect(panel.Size.X.Offset):toBe(220)
			Verify.expect(panel.Size.Y.Offset):toBe(200)
			Verify.expect(materialize.of(panel).Scale):toBe(1)
			world.stop()
		end)
		case("waits for rest at scale 1 then fades at the final anchor", function()
			local world = menu({
				edge = "top",
				align = "end",
				items = NESTED,
				presentation = "menu",
			})
			Nodes.fire(world.get("Trigger", "TextButton").Activated)
			local panel = world.get("MenuPanel", "Frame", world.screen.Parent)
			lay(world, panel, Vector2.new(220, 200))
			local scale = materialize.of(panel)
			Verify.expect(scale.Scale):toBe(1)
			world.engine.heartbeat:Fire(FRAME)
			world.engine.heartbeat:Fire(FRAME)
			world.engine.heartbeat:Fire(FRAME)
			Verify.expect(scale.Scale):toBe(1)
			local shrink = 1 - scale.Scale
			world.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(220 * scale.Scale, 200 * scale.Scale))
			Verify.expect(materialize.position(panel).X.Offset):toBeCloseTo(280 + 220 * shrink, 1)
			Verify.expect(materialize.position(panel).Y.Offset):toBeCloseTo(96 + 200 * shrink, 2)
			world.stop()
		end)

		case("opens above a low trigger from its row height before the panel height is measured", function()
			local world = menu({ items = NESTED, presentation = "menu" })
			Nodes.fire(world.get("Trigger", "TextButton").Activated)
			local panel = world.get("MenuPanel", "Frame", world.screen.Parent)
			lay(world, panel, Vector2.new(220, 200))
			local trigger = world.get("Trigger", "TextButton")
			world.engine.environment.poke(
				FixtureRoblox.assertInstance(trigger),
				"AbsolutePosition",
				Vector2.new(300, 520)
			)
			world.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(220, 0))
			for _ = 1, 40 do
				world.engine.heartbeat:Fire(FRAME)
			end
			Verify.expect(panel.AnchorPoint.Y):toBe(1)
			Verify.expect(panel.Position.Y.Offset <= 520):toBe(true)
			world.stop()
		end)

		case("keeps the pinned point across fractional panel handoff", function()
			for _, height in { 52.0000076, 52.0000153 } do
				local world = menu({ edge = "top", align = "end", items = NESTED, presentation = "menu" })
				Nodes.fire(world.get("Trigger", "TextButton").Activated)
				local panel = world.get("MenuPanel", "Frame", world.screen.Parent)
				lay(world, panel, Vector2.new(220.00003, height))
				for _ = 1, 24 do
					world.engine.heartbeat:Fire(FRAME)
					Verify.expect(panel.Position.X.Offset):toBe(500)
					Verify.expect(panel.Position.Y.Offset):toBe(296)
				end
				world.stop()
			end
		end)

		case("a submenu is measured at rest before its level animates", function()
			local world = menu({ items = NESTED, presentation = "menu" })
			Nodes.fire(world.get("Trigger", "TextButton").Activated)
			local panel = world.get("MenuPanel", "Frame", world.screen.Parent)
			lay(world, panel, Vector2.new(220, 120))
			for _ = 1, 40 do
				world.engine.heartbeat:Fire(FRAME)
			end
			Nodes.fire(world.get("adjust", "TextButton", panel).Activated)
			local scale = materialize.of(panel)
			Verify.expect(scale.Scale):toBe(1)
			Verify.expect((fadeKit.of(world.get("MenuGroup", "Frame", panel)))):toBe(1)
			world.engine.environment.poke(world.get("MenuRows", "Frame", panel), "AbsoluteSize", Vector2.new(220, 90))
			world.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(220, 90))
			world.engine.heartbeat:Fire(FRAME)
			world.engine.heartbeat:Fire(FRAME)
			world.engine.heartbeat:Fire(FRAME)
			Verify.expect(scale.Scale):toBe(1)
			Verify.expect(panel.Size.Y.Offset):toBe(90)
			Verify.expect(panel:FindFirstChild("PresentationPaint", true)):toBeNil()
			world.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(220 * scale.Scale, 90 * scale.Scale))
			world.engine.environment.poke(
				world.get("MenuRows", "Frame", panel),
				"AbsoluteSize",
				Vector2.new(220 * scale.Scale, 90 * scale.Scale)
			)
			Verify.expect(panel.Size.Y.Offset):toBe(90)
			Verify.expect(panel:FindFirstChild("PresentationPaint", true)):toBeNil()
			world.stop()
		end)
	end)

	verifyHarness:suite("present at rest: mobile controls", function()
		verifyHarness:case("keeps the colour panel transparent while its swatches reflow", {
			id = "native_motion_rest::present at rest: mobile controls::keeps the colour panel transparent while its swatches reflow",
			run = function()
				local w = overlay.new(function(UI: FacetControls)
					return UI.ColorPicker "Colour" {
						value = Compose.cell(require("./lib/native_engine").types.Color3.new(1, 0, 0)),
						onChange = function() end,
					}
				end, nil, { runService = true })
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				w.size(w.screen, 390, 844)
				Nodes.fire(w.get("Well", "TextButton").Activated)
				local panel, technique = w.get("Panel", "Frame"), w.get("Technique", "Frame")
				w.size(technique, 350, 220)
				Verify.expect((fadeKit.of(panel))):toBe(1)
				w.advance(FRAME)
				w.size(technique, 330, 264)
				w.advance(FRAME)
				Verify.expect((fadeKit.of(panel))):toBe(1)
				w.advance(FRAME)
				Verify.expect((fadeKit.of(panel))):toBe(0)
				Verify.expect(w.get("Scrim", "ScrollingFrame").BorderSizePixel):toBe(0)
				w.stop()
			end,
		})
	end)
end
