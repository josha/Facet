--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local NavigationProps = require("../src/ui/navigation_props")
	local materialize = require("./lib/materialize")
	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local LIFT = require("./native_navigation_fixtures").LIFT
	local menuCommand = require("./native_navigation_fixtures").menuCommand
	local corner = require("./native_navigation_fixtures").corner
	local near = require("./native_navigation_fixtures").near
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("slides a sheet up over a fading scrim and releases input when its dismissal starts", function()
		local shown, detent = Compose.cell(false), Compose.cell("medium")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				UI.Button "Opener" { label = "Open" },
				UI.Sheet {
					isPresented = shown,
					detent = detent,
					title = "Sheet",
					content = Nodes.as(Host.Frame {}, "Instance"),
				},
			}
		end)
		world.gui.SelectedObject = Nodes.as(find(world.screen, "Opener"), "TextButton")
		shown:set(true)
		local panel = Nodes.as(find(world.screen, "SheetPanel"), "Frame")
		local fade = Nodes.as(find(world.screen, "ScrimFade"), "UIGradient")
		world.engine.environment.poke(
			assert(find(world.screen, "Modal")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(800, 720)
		)
		local hidden = panel.Position.Y.Offset
		expect(fade.Transparency.Keypoints[1].Value):toBe(1)
		world.engine.heartbeat:Fire(1 / 60)
		expect(panel.Position.Y.Offset):toBe(hidden)
		expect(fade.Transparency.Keypoints[1].Value):toBe(1)
		world.engine.heartbeat:Fire(1 / 60)
		expect(panel.Position.Y.Offset > 0):toBe(true)
		local previous = panel.Position.Y.Offset
		for _ = 1, 10 do
			world.engine.heartbeat:Fire(1 / 60)
			expect(panel.Position.Y.Offset < previous):toBe(true)
			previous = panel.Position.Y.Offset
		end
		world.settle()
		expect(panel.Position):toBe(world.engine.types.UDim2.fromScale(0.5, 1))
		expect(find(world.screen, "ScrimFade")):toBeNil()
		shown:set(false)
		local modal = Nodes.as(find(world.screen, "Modal"), "Frame")
		expect(modal.Interactable):toBe(false)
		expect(assert(world.gui.SelectedObject).Name):toBe("Opener")
		world.engine.heartbeat:Fire(0.1)
		expect(panel.Position.Y.Offset > 0):toBe(true)
		expect(Nodes.as(find(world.screen, "ScrimFade"), "UIGradient").Transparency.Keypoints[1].Value > 0):toBe(true)
		world.engine.heartbeat:Fire(0.11)
		expect((not world.engine.environment.isAlive(panel))):toBe(true)
		world.engine.environment.poke(VerifyRoblox.assertInstance(world.gui), "ReducedMotionEnabled", true)
		shown:set(true)
		panel = Nodes.as(find(world.screen, "SheetPanel"), "Frame")
		world.engine.environment.poke(
			assert(find(world.screen, "Modal")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(800, 720)
		)
		expect(panel.Position.Y.Offset > 0):toBe(true)
		world.engine.heartbeat:Fire(1 / 600)
		world.engine.heartbeat:Fire(1 / 600)
		expect(panel.Position):toBe(world.engine.types.UDim2.fromScale(0.5, 1))
		shown:set(false)
		expect((not world.engine.environment.isAlive(panel))):toBe(false)
		expect(panel.Position):toBe(world.engine.types.UDim2.fromScale(0.5, 1))
		world.engine.heartbeat:Fire(0.16)
		expect((not world.engine.environment.isAlive(panel))):toBe(true)
		world.stop()
	end)

	case("keeps alert layout fixed while its group fades and dismisses faster than it entered", function()
		local shown = Compose.cell(false)
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.AlertSpec<unknown> = {
				isPresented = shown,
				title = "Leave?",
				actions = {
					{ id = "stay", label = "Stay", role = "cancel" },
				},
			}
			return UI.Alert(controlProps)
		end)
		shown:set(true)
		local panel = Nodes.as(find(world.screen, "AlertPanel"), "Frame")
		local V = world.engine.types.Vector2
		world.engine.environment.poke(panel, "AbsoluteSize", V.new(440, 176))
		local layout = Nodes.as(find(panel, "AlertLayout"), "Frame")
		world.engine.environment.poke(
			assert(Nodes.as(find(panel, "AlertContent"), "Frame").Parent),
			"AbsoluteSize",
			V.new(300, 60)
		)
		world.engine.heartbeat:Fire(0)
		world.engine.heartbeat:Fire(0)
		local parent, size = layout.Parent, panel.Size
		expect(panel.AbsoluteSize):toBe(V.new(440, 176))
		expect(find(panel, "PresentationPaint")):toBeNil()
		expect(layout:IsDescendantOf(Nodes.as(panel:FindFirstChild("Fade"), "CanvasGroup"))):toBe(true)
		expect((fadeKit.of(panel))):toBe(1)
		world.engine.heartbeat:Fire(0.1)
		expect(panel.Size):toBe(size)
		expect(panel.AbsoluteSize):toBe(V.new(440, 176))
		expect(layout.Parent):toBe(parent)
		expect(fadeKit.of(panel) > 0 and fadeKit.of(panel) < 1):toBe(true)
		world.engine.heartbeat:Fire(0.1)
		expect(panel.Size.X.Scale):toBe(1)
		expect(panel.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.Y)
		expect((fadeKit.of(panel))):toBe(0)
		shown:set(false)
		world.engine.heartbeat:Fire(0.1)
		expect((not world.engine.environment.isAlive(panel))):toBe(false)
		expect(fadeKit.of(panel) > 0):toBe(true)
		world.engine.heartbeat:Fire(0.06)
		expect((not world.engine.environment.isAlive(panel))):toBe(true)
		world.stop()
	end)

	case("grows callouts and fades help and menus at their final anchor", function()
		local opened = Compose.cell(false)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local anchor = Host.TextButton "Anchor" {}
			local menuProps1: NavigationProps.MenuSpec<string> = {
				isPresented = opened,
				items = {
					menuCommand("Run", "Run"),
				},
			}
			return Host.Frame {
				anchor,
				UI.Button "Plus" { label = "+", help = "Adds one" },
				UI.Callout {
					anchor = Nodes.as(anchor, "GuiObject"),
					content = Nodes.as(Host.TextLabel "Tip" {}, "Instance"),
					onRetire = function() end,
				},
				UI.Menu(menuProps1),
			}
		end)
		local V = world.engine.types.Vector2
		world.engine.environment.poke(world.screen, "AbsoluteSize", V.new(960, 720))
		local anchor = Nodes.as(find(world.screen, "Anchor"), "TextButton")
		world.engine.environment.poke(anchor, "AbsolutePosition", V.new(160, 100))
		world.engine.environment.poke(anchor, "AbsoluteSize", V.new(240, 44))
		local callout = Nodes.as(find(world.screen, "CalloutPanel"), "Frame")
		world.engine.environment.poke(callout, "AbsoluteSize", V.new(280, 100))
		local scale = materialize.of(callout)
		world.engine.heartbeat:Fire(1 / 60)
		expect(scale.Scale):toBe(1)
		expect((fadeKit.of(callout))):toBe(1)
		expect(callout.Position.X.Offset):toBe(280)
		expect((near(callout.Position.Y.Offset, 152 + LIFT))):toBe(true)
		expect(callout.AnchorPoint):toBe(V.new(0.5, 0))
		world.engine.heartbeat:Fire(1 / 60)
		world.engine.heartbeat:Fire(0.075)
		expect(scale.Scale > 0.9 and scale.Scale < 1):toBe(true)
		world.engine.heartbeat:Fire(0.075)
		expect(scale.Scale):toBe(1)
		expect((fadeKit.of(callout))):toBe(0)
		local left, top = corner(callout)
		expect(left == 140 and near(top, 152 + LIFT)):toBe(true)
		local plus = Nodes.as(find(world.screen, "Plus"), "TextButton")
		world.engine.environment.poke(
			world.input,
			"PreferredInput",
			world.engine.types.Enum.PreferredInput.KeyboardAndMouse
		)
		world.engine.environment.poke(plus, "GuiState", world.engine.types.Enum.GuiState.Hover)
		world.engine.heartbeat:Fire(0.5)
		local help = Nodes.as(find(world.screen, "Help"), "Frame")
		expect(help.ClassName):toBe("Frame")
		world.engine.environment.poke(help, "AbsoluteSize", V.new(80, 30))
		local text = Nodes.as(find(help, "HelpText"), "TextLabel")
		world.engine.environment.poke(text, "AbsolutePosition", help.AbsolutePosition + V.new(8, 6))
		world.engine.environment.poke(text, "AbsoluteSize", V.new(64, 18))
		world.engine.environment.poke(text, "TextBounds", V.new(56, 16))
		world.engine.heartbeat:Fire(1 / 60)
		world.engine.heartbeat:Fire(1 / 60)
		expect(materialize.of(help).Scale):toBe(1)
		expect(fadeKit.of(help)):toBe(1)
		local position, anchorPoint = help.Position, help.AnchorPoint
		local restOrigin = text.AbsolutePosition - help.AbsolutePosition
		local previous, intermediate = 1, 0
		for _ = 1, 12 do
			world.engine.heartbeat:Fire(1 / 60)
			local alpha = fadeKit.of(help)
			expect(alpha <= previous):toBe(true)
			expect(materialize.of(help).Scale):toBe(1)
			expect(help.Position):toBe(position)
			expect(help.AnchorPoint):toBe(anchorPoint)
			expect(text.AbsolutePosition - help.AbsolutePosition):toBe(restOrigin)
			local fade = Nodes.as(find(help, "Fade"), "CanvasGroup")
			expect(text:IsDescendantOf(fade)):toBe(true)
			expect(math.abs(fade.GroupTransparency - alpha) < 1e-6):toBe(true)
			expect(text.TextTransparency):toBe(0)
			if alpha > 0 and alpha < 1 then
				intermediate += 1
			end
			previous = alpha
		end
		expect(intermediate > 0):toBe(true)
		world.settle()
		expect(materialize.of(help).Scale):toBe(1)
		expect((fadeKit.of(help))):toBe(0)
		world.engine.environment.poke(plus, "GuiState", world.engine.types.Enum.GuiState.Idle)
		world.engine.heartbeat:Fire(0.06)
		expect((not world.engine.environment.isAlive(help))):toBe(false)
		world.engine.heartbeat:Fire(0.06)
		expect((not world.engine.environment.isAlive(help))):toBe(true)
		opened:set(true)
		local menu = Nodes.as(find(world.screen, "MenuPanel"), "Frame")
		local group = Nodes.as(find(menu, "MenuGroup"), "Frame")
		expect((fadeKit.of(group))):toBe(1)
		expect(Nodes.as(find(menu, "PresentationFade"), "UIGradient").Transparency.Keypoints[1].Value):toBe(1)
		expect(materialize.of(menu).Scale):toBe(1)
		world.engine.environment.poke(menu, "AbsoluteSize", V.new(220, 60))
		world.engine.heartbeat:Fire(1 / 60)
		world.engine.heartbeat:Fire(1 / 60)
		local growing = materialize.of(menu).Scale
		expect(growing):toBe(1)
		expect(fadeKit.of(group) > 0):toBe(true)
		world.settle()
		expect((fadeKit.of(group))):toBe(0)
		expect(materialize.of(menu).Scale):toBe(1)
		Nodes.fire(Nodes.as(find(menu, "Run"), "TextButton").Activated)
		expect(Nodes.as(find(world.screen, "Modal"), "Frame").Interactable):toBe(false)
		world.engine.heartbeat:Fire(0.11)
		expect((not world.engine.environment.isAlive(menu))):toBe(true)
		world.stop()
	end)
end
