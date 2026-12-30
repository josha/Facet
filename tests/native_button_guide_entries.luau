--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ButtonGuideEntry = typeof(require("@repo/tools/typecheck/aliases").ButtonGuideEntry)
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local engines = require("./lib/native_engine")
	local guideWorld = require("./native_button_guide_fixtures").guideWorld

	verifyHarness:case("recomputed entries keep their hints when the commands are the same", {
		id = "native_button_guide::stable-keys",
		run = function()
			local tick = Compose.cell(0)
			local w = guideWorld(function(UI: FacetControls)
				return UI.ButtonGuide "Guide" {
					entries = function(use: Facet.Use): { Facet.ButtonGuideEntry }
						use(tick)
						return {
							{ keys = { { "E" } }, label = "Use" },
							{ keyCode = engines.types.Enum.KeyCode.ButtonY, label = "Map" },
						}
					end,
				}
			end)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			local guide = w.get("Guide", "Frame")
			local before: { Instance } = {}
			for _, node in guide:GetDescendants() do
				if node.Name == "Entry" then
					table.insert(before, node)
				end
			end
			Verify.expect(#before):toBe(2)
			tick:set(1)
			for _, node in before do
				Verify.expect(node:IsDescendantOf(guide)):toBe(true)
			end
			w.stop()
		end,
	})

	verifyHarness:case("a hidden Sheet guide gives its pinned room back to the body", {
		id = "native_button_guide::sheet-room",
		run = function()
			local shown = Compose.cell(true)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				local guideEntries: { ButtonGuideEntry } = { { keys = { { "LB" } }, label = "Tabs" } }
				return UI.Sheet "Shop" {
					isPresented = shown,
					detent = "medium",
					title = "Shop",
					content = function(): Instance
						return Host.TextLabel "Copy" { Text = "Pick a part." }
					end,
					guide = { entries = guideEntries },
				}
			end, { motionLevel = "none" })
			w.engine.environment.poke(assert(w.find("Modal")), "AbsoluteSize", w.Vector2.new(800, 600))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.advance(1 / 300, 2)
			local region, body = Nodes.as(w.find("Guide"), "GuiObject"), Nodes.as(w.find("SheetContent"), "GuiObject")
			w.size(assert(w.find("Header")), 500, 44)
			w.size(region, 500, 40)
			w.advance(1 / 60)
			local withGuide = body.Size.Y.Offset
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
			w.advance(1 / 60)
			Verify.expect(region.Visible):toBe(false)
			Verify.expect(body.Size.Y.Offset):toBe(withGuide + 40 + 8)
			w.stop()
		end,
	})
end
