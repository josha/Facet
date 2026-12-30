--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local NativeEngine = require("./lib/native_engine")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness, solve: typeof(require("../src/ui/overlay_placement").solve))
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local pointerInput = require("./lib/pointer_input")
	local placement = require("../src/ui/overlay_placement")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local corner = require("./native_callout_help_fixtures").corner
	local tip = require("./native_callout_help_fixtures").tip
	local mount = require("./native_callout_help_fixtures").mount

	describe("touch contextual text placement", function()
		local scenario = Cases.bdd(it, "native_callout_help::touch contextual text placement::")
		scenario("prefers above for default callouts, falls back and honors an explicit edge", function()
			for _, edge in typed<<{ "bottom" | "default" }>>({ "default", "bottom" }) do
				local w = mount(function(_, Host: RobloxHost, anchor: GuiObject)
					return {
						anchor = anchor,
						onRetire = function() end,
						content = tip(Host),
						edge = if edge == "default" then nil else edge,
					}
				end, { motionLevel = "none" })
				local anchor, panel = w.get("Plus", "TextButton"), w.get("CalloutPanel", "Frame")
				w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 250))
				w.engine.environment.poke(anchor, "AbsoluteSize", Vector2.new(80, 44))
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(280, 100))
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				local _, y = corner(panel)
				expect(if edge == "default" then y + 100 < 250 else y > 294):toBe(true)
				w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 8))
				expect(select(2, corner(panel)) > 52):toBe(true)
				w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 250))
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
				expect(select(2, corner(panel)) > 294):toBe(true)
				w.stop()
			end
		end)

		scenario("slides along its edge to clear what it is told to avoid, and stays when no place is clear", function()
			local request: placement.Request = {
				source = { x = 264.5, y = 16, w = 220, h = 44 },
				size = { w = 280, h = 228 },
				safe = { x = 8, y = 8, w = 733, h = 315 },
				edge = "top",
				gap = 19,
				tail = 16,
				tailInset = 12,
			}
			local plain = solve(request)
			expect(plain.edge):toBe("bottom")
			expect(plain.x):toBe(234.5)
			request.avoid = { { x = 493, y = 271, w = 240, h = 44 } }
			request.avoidGap = 8
			local clear = solve(request)
			expect(clear.x):toBe(205)
			expect(clear.y):toBe(plain.y)
			expect(clear.tailX):toBe(374.5)
			expect(clear.tailSuppressed):toBe(false)
			expect(clear.shift):toBe(-29.5)
			request.avoid = { { x = 493, y = 20, w = 240, h = 44 }, { x = 493, y = 400, w = 240, h = 44 } }
			expect(solve(request).x):toBe(234.5)
			request.avoid = { { x = 493, y = 271, w = 240, h = 44 }, { x = 16, y = 200, w = 200, h = 44 } }
			expect(solve(request).x):toBe(234.5)
			request.avoid = { { x = 300, y = 271, w = 400, h = 44 } }
			local far = solve(request)
			expect(far.x):toBe(12)
			expect(far.tailX):toBe(272)
			expect(far.tailSuppressed):toBe(false)
			request.avoid = { { x = 250, y = 271, w = 480, h = 44 } }
			expect(solve(request).x):toBe(234.5)
			request.avoid = { { x = 16, y = 200, w = 240, h = 44 } }
			expect(solve(request).x):toBe(264)
			local side = solve({
				source = { x = 40, y = 200, w = 44, h = 44 },
				size = { w = 200, h = 120 },
				safe = { x = 8, y = 8, w = 784, h = 584 },
				edge = "trailing",
				gap = 8,
				avoid = { { x = 150, y = 260, w = 120, h = 44 } },
				avoidGap = 8,
			})
			expect(side.x):toBe(92)
			expect(side.y):toBe(132)
		end)

		scenario("keeps long-press help above and flips it when the top has no room", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame { UI.Button "HelpAnchor" { label = "Help", help = "Full action name" } }
			end, { motionLevel = "none" })
			local anchor = w.get("HelpAnchor", "TextButton")
			w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 200))
			w.engine.environment.poke(anchor, "AbsoluteSize", Vector2.new(80, 44))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			Nodes.fire(anchor.TouchLongPress, { Vector2.new(320, 220) }, w.Enum.UserInputState.Begin)
			local panel = w.get("Help", "Frame")
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(160, 32))
			expect(select(2, corner(panel)) + 32 < 200):toBe(true)
			w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 8))
			local x, y = corner(panel)
			expect(x >= 320 + 44 or x + 160 <= 320 - 44 or y >= 28 + 44):toBe(true)
			w.stop()
		end)
	end)

	describe("help while using the pointer", function()
		local scenario = Cases.bdd(it, "native_callout_help::help while using the pointer::")
		scenario("waits for idle movement and all mouse buttons to be released, even over another row", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					UI.Button "First" { label = "First", help = "First help" },
					UI.Button "Second" { label = "Second", help = "Second help" },
				}
			end, { motionLevel = "none" }, { pointer = true })
			local E = w.Enum
			w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
			w.size(w.get("First", "TextButton"), 200, 40)
			w.size(w.get("Second", "TextButton"), 200, 40)
			w.engine.environment.poke(w.get("First", "TextButton"), "GuiState", E.GuiState.Hover)
			w.advance(0.3)
			for step = 1, 4 do
				pointerInput.mouse(assert(w.inputParent), Vector2.new(10 + step, 10))
				w.advance(0.3)
				expect((w.find("Help"))):toBeNil()
			end
			w.advance(0.2)
			expect(w.get("HelpText", "TextLabel").Text):toBe("First help")
			Nodes.fire(w.input.InputChanged, { UserInputType = E.UserInputType.MouseWheel })
			expect((w.find("Help"))):toBeNil()
			w.at(w.get("First", "TextButton"), 0, -100)
			w.advance(1)
			expect((w.find("Help"))):toBeNil()
			Nodes.fire(w.input.InputBegan, { UserInputType = E.UserInputType.MouseButton1 })
			w.engine.environment.poke(w.get("First", "TextButton"), "GuiState", E.GuiState.Idle)
			w.engine.environment.poke(w.get("Second", "TextButton"), "GuiState", E.GuiState.Hover)
			w.advance(1)
			expect((w.find("Help"))):toBeNil()
			Nodes.fire(w.input.InputBegan, { UserInputType = E.UserInputType.MouseButton2 })
			Nodes.fire(w.input.InputEnded, { UserInputType = E.UserInputType.MouseButton1 })
			w.advance(1)
			expect((w.find("Help"))):toBeNil()
			Nodes.fire(w.input.InputEnded, { UserInputType = E.UserInputType.MouseButton2 })
			w.advance(0.3)
			expect((w.find("Help"))):toBeNil()
			w.advance(0.2)
			expect(w.get("HelpText", "TextLabel").Text):toBe("Second help")
			w.stop()
			expect((NativeEngine.connections(w.input.InputChanged))):toBe(0)
		end)

		scenario(
			"hides under a dialog that opens from its own control, and shows again after the dialog closes",
			function()
				local open = Compose.cell(false)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						UI.Button "Shop" { label = "Shop", help = "Open the shop" },
						UI.Dialog "Offers" {
							isPresented = open,
							title = "Offers",
							content = function(): Instance
								return UI.Button "Buy" { label = "Buy", help = "Buy the offer" }
							end,
						},
					}
				end, { motionLevel = "none" }, { pointer = true })
				local E = w.Enum
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
				w.engine.environment.poke(w.get("Shop", "TextButton"), "GuiState", E.GuiState.Hover)
				w.advance(1)
				expect(w.get("HelpText", "TextLabel").Text):toBe("Open the shop")
				open:set(true)
				w.advance(1)
				expect((w.find("Help"))):toBeNil()
				w.engine.environment.poke(w.get("Buy", "TextButton"), "GuiState", E.GuiState.Hover)
				w.advance(1)
				expect(w.get("HelpText", "TextLabel").Text):toBe("Buy the offer")
				w.engine.environment.poke(w.get("Buy", "TextButton"), "GuiState", E.GuiState.Idle)
				open:set(false)
				w.advance(1)
				expect(w.get("HelpText", "TextLabel").Text):toBe("Open the shop")
				w.stop()
			end
		)

		scenario("shows for a control that joins an open dialog", function()
			local loaded = Compose.cell(false)
			local w = assert(overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					UI.Dialog "Offers" {
						isPresented = Compose.cell(true),
						title = "Offers",
						content = function(): Instance
							return Host.Frame "Stock" {
								Compose.show(loaded, function(): Instance
									return UI.Button "Buy" { label = "Buy", help = "Buy the offer" }
								end),
							}
						end,
					},
				}
			end, { motionLevel = "none" }, { pointer = true }))
			local E = w.Enum
			w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
			w.advance(1)
			loaded:set(true)
			w.advance(1)
			w.engine.environment.poke(assert(w.find("Buy")), "GuiState", E.GuiState.Hover)
			w.advance(1)
			expect(Nodes.as(w.find("HelpText"), "TextLabel").Text):toBe("Buy the offer")
			w.stop()
		end)

		scenario("a mouse button already held when help installs suppresses it until a button is released", function()
			local w = overlay.new(function(_: FacetControls, Host: RobloxHost)
				return Host.Frame {}
			end, { motionLevel = "none" })
			local E = w.Enum
			w.engine.environment.fakeOn(w.input, "GetMouseButtonsPressed", function()
				return { { UserInputType = E.UserInputType.MouseButton1 } }
			end)
			w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
			local stop = w.runtime.mount(function()
				return w.UI.Button "Late" { label = "Late", help = "Late help" }
			end, w.screen)
			w.engine.environment.poke(w.get("Late", "TextButton"), "GuiState", E.GuiState.Hover)
			w.advance(1)
			expect((w.find("Help"))):toBeNil()
			Nodes.fire(w.input.InputEnded, { UserInputType = E.UserInputType.MouseButton1 })
			w.advance(0.5)
			expect(w.get("HelpText", "TextLabel").Text):toBe("Late help")
			stop()
			w.stop()
		end)

		scenario("shares native GUI mouse activity when plugin input bypasses UserInputService", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					UI.Button "First" { label = "First", help = "First help" },
					UI.Button "Second" { label = "Second", help = "Second help" },
				}
			end, { motionLevel = "none" })
			local first, second, E = w.get("First", "TextButton"), w.get("Second", "TextButton"), w.Enum
			w.engine.environment.poke(first, "GuiState", E.GuiState.Hover)
			for _ = 1, 4 do
				Nodes.fire(first.MouseMoved, 10, 10)
				w.advance(0.3)
				expect((w.find("Help"))):toBeNil()
			end
			local button = { UserInputType = E.UserInputType.MouseButton1 }
			Nodes.fire(first.InputBegan, button)
			w.engine.environment.poke(first, "GuiState", E.GuiState.Idle)
			w.engine.environment.poke(second, "GuiState", E.GuiState.Hover)
			w.advance(1)
			expect((w.find("Help"))):toBeNil()
			Nodes.fire(first.InputEnded, button)
			w.advance(0.5)
			expect(w.get("HelpText", "TextLabel").Text):toBe("Second help")
			Nodes.fire(w.input.WindowFocusReleased)
			w.advance(1)
			expect((w.find("Help"))):toBeNil()
			Nodes.fire(w.input.WindowFocused)
			w.advance(0.3)
			expect((w.find("Help"))):toBeNil()
			w.advance(0.2)
			expect(w.get("HelpText", "TextLabel").Text):toBe("Second help")
			w.stop()
			expect((NativeEngine.connections(w.input.InputChanged))):toBe(0)
		end)

		scenario("carries a nested stylesheet to its overlay without restyling sibling content", function()
			local sheet: StyleSheet
			local link: StyleLink
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				sheet = Host.StyleSheet {}
				link = Host.StyleLink { StyleSheet = Compose.static(sheet) }
				return Host.Frame {
					sheet,
					link,
					UI.Button "Styled" { label = "Styled", help = "Styled help" },
				}
			end, { motionLevel = "none" })
			w.gui.SelectedObject = w.get("Styled", "TextButton")
			w.advance(0.5)
			local panel = w.get("Help", "Frame")
			local inherited = assert(assert(panel.Parent):FindFirstChildWhichIsA("StyleLink"))
			expect(inherited ~= nil):toBe(true)
			expect(inherited.StyleSheet):toBe(sheet)
			expect((w.screen:FindFirstChildWhichIsA("StyleLink"))):toBeNil()
			local replacement = w.engine.new("StyleSheet")
			link.StyleSheet = replacement
			expect(inherited.StyleSheet):toBe(replacement)
			w.gui.SelectedObject = nil
			expect((Nodes.isDestroyed(inherited))):toBe(true)
			expect((Nodes.isDestroyed(sheet))):toBe(false)
			w.stop()
		end)

		scenario("falls back to sibling Form2 when its Form1 anchor hides and scales width for ten-foot", function()
			local form1Visible = Compose.cell(false)
			local form2Visible = Compose.cell(true)
			local form2Node: Frame? = nil
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				local anchor = UI.Button "GarageBtn" { label = "Garage" }
				local form1 = Host.Frame "Form1" {
					Visible = form1Visible,
					Size = NativeEngine.types.UDim2.fromOffset(120, 44),
					anchor,
				}
				local form2 = Host.Frame "Form2" {
					Visible = form2Visible,
					Position = NativeEngine.types.UDim2.fromOffset(300, 12),
					Size = NativeEngine.types.UDim2.fromOffset(44, 44),
					UI.Button "MenuBtn" { name = "Menu", icon = "menu" },
				}
				form2Node = form2
				local region = Host.Frame "TopbarNav" {
					Size = NativeEngine.types.UDim2.fromOffset(360, 56),
					form1,
					form2,
				}
				local tip = UI.Callout "RegionTip" {
					anchor = anchor,
					title = "Inspect Your Garage",
					onRetire = function() end,
				}
				return Host.Frame { region, tip }
			end, { motionLevel = "none" })
			if form2Node then
				w.engine.environment.poke(form2Node, "AbsoluteSize", NativeEngine.types.Vector2.new(44, 44))
			end
			expect(w.get("CalloutPanel", "Frame") ~= nil):toBeTrueWith("Form2 fallback mounted CalloutPanel")
			local desktopWidth = w.get("CalloutPanel", "Frame").Size.X.Offset
			expect(desktopWidth):toBe(280)
			w.stop()

			local tenFoot = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				local anchor = UI.Button "ConsoleGarage" {
					label = "Garage",
					Position = NativeEngine.types.UDim2.fromOffset(800, 40),
				}
				local tip = UI.Callout "ConsoleTip" {
					anchor = anchor,
					title = "Inspect Your Garage",
					onRetire = function() end,
				}
				return Host.Frame { anchor, tip }
			end, {
				motionLevel = "none",
				screen = NativeEngine.types.Vector2.new(1920, 1080),
			})
			tenFoot.engine.environment.poke(
				tenFoot.gui,
				"ViewportDisplaySize",
				NativeEngine.types.Enum.DisplaySize.Large
			)
			tenFoot.engine.environment.poke(tenFoot.input, "MouseEnabled", false)
			local consolePanel = tenFoot.get("CalloutPanel", "Frame")
			expect(consolePanel ~= nil):toBeTrueWith("Console CalloutPanel mounted")
			expect(consolePanel.Size.X.Offset > 280):toBeTrueWith("Console CalloutPanel wider than 280px")
			tenFoot.stop()
		end)
	end)
end
