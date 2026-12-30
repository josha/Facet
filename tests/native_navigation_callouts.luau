--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local NavigationProps = require("../src/ui/navigation_props")
	local cells = require("./lib/cells")
	local materialize = require("./lib/materialize")
	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local controls = require("../src/ui")
	local Facet = require("../src")
	local engines = require("./lib/native_engine")
	local LIFT = require("./native_navigation_fixtures").LIFT
	local corner = require("./native_navigation_fixtures").corner
	local near = require("./native_navigation_fixtures").near
	local play = require("./native_navigation_fixtures").play
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("places a callout inside the overlay parent that receives it", function()
		local engine = engines.new()
		local gui = engine.new("GuiService")
		gui.GuiNavigationEnabled = true
		gui.AutoSelectGuiEnabled = true
		gui.TouchControlsEnabled = true
		engine.environment.fakeOn(gui, "GetInsetArea", function()
			return engine.types.Rect.new(0, 0, 1280, 720)
		end)
		engine.environment.fakeOn(gui, "GetGuiInset", function()
			return engine.types.Vector2.zero, engine.types.Vector2.zero
		end)
		local input = engine.new("UserInputService")
		engine.environment.fakeOn(input, "GetLastInputType", function()
			return engine.types.Enum.UserInputType.Keyboard
		end)
		for _, method in { "IsKeyDown", "IsGamepadButtonDown" } do
			engine.environment.fakeOn(input, method, function()
				return false
			end)
		end
		for _, method in { "GetNavigationGamepads", "GetKeysPressed", "GetMouseButtonsPressed", "GetGamepadState" } do
			engine.environment.fakeOn(input, method, function()
				return {}
			end)
		end
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local overlay = engine.new("Frame")
		local UI = controls(Compose, runtime, {
			types = engine.types,
			services = {
				GuiService = gui,
				UserInputService = input,
			},
			overlayParent = overlay,
		})
		local stop, screen = Nodes.mount(runtime, function()
			local anchor = UI.Button "Anchor" { label = "Anchor" }
			return Facet.host(runtime).ScreenGui({
				Facet.host(runtime).Frame({
					anchor,
					UI.Callout {
						anchor = Nodes.as(anchor, "GuiObject"),
						isPresented = Compose.cell(true),
						onRetire = function() end,
						content = function(): Instance
							return UI.Button { label = "Tip" }
						end,
					},
				}),
			})
		end, engine.new("Folder"), "ScreenGui")
		overlay.Parent = screen
		local V = engine.types.Vector2
		engine.environment.poke(screen, "AbsoluteSize", V.new(1920, 1080))
		engine.environment.poke(overlay, "AbsolutePosition", V.new(100, 50))
		engine.environment.poke(overlay, "AbsoluteSize", V.new(320, 400))
		local anchor, panel =
			Nodes.as(find(screen, "Anchor"), "TextButton"), Nodes.as(find(screen, "CalloutPanel"), "Frame")
		expect((panel:IsDescendantOf(overlay))):toBe(true)
		engine.environment.poke(anchor, "AbsolutePosition", V.new(380, 70))
		engine.environment.poke(anchor, "AbsoluteSize", V.new(32, 44))
		engine.environment.poke(panel, "AbsoluteSize", V.new(280, 100))
		for _ = 1, 60 do
			engine.heartbeat:Fire(1 / 60)
		end
		expect((near((corner(panel)), 32))):toBe(true)
		expect(panel.Size.X.Offset):toBe(280)
		engine.environment.poke(overlay, "AbsoluteSize", V.new(200, 400))
		for _ = 1, 60 do
			engine.heartbeat:Fire(1 / 60)
		end
		expect(panel.Size.X.Offset):toBe(184)
		stop()
		runtime:dispose()
	end)

	case("retargets native sheet motion and honors live reduced motion without losing content", function()
		local selected, shown = Compose.cell("medium"), Compose.cell(true)
		local world = setup(function(UI: FacetControls)
			return UI.Sheet {
				detent = selected,
				isPresented = shown,
				content = function(): Instance
					return UI.Button "KeptContent" { label = "Content" }
				end,
			}
		end)
		world.engine.environment.poke(
			assert(find(world.screen, "Modal")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(800, 720)
		)
		world.engine.heartbeat:Fire(1 / 600)
		world.engine.heartbeat:Fire(1 / 600)
		local panel, content = Nodes.as(find(world.screen, "SheetPanel"), "Frame"), find(world.screen, "KeptContent")
		local before = panel.Size.Y.Offset
		selected:set("large")
		expect(panel.Size.Y.Offset):toBe(before)
		world.engine.heartbeat:Fire(0.1)
		expect(panel.Size.Y.Offset > before):toBe(true)
		world.engine.environment.poke(VerifyRoblox.assertInstance(world.gui), "ReducedMotionEnabled", true)
		expect(panel.Size.Y.Offset):toBe(684)
		expect((find(world.screen, "KeptContent"))):toBe(content)
		world.stop()
	end)

	case("fades native tab layers with Compose and reveals an offscreen selected tab", function()
		local selected = Compose.cell("a")
		local world = setup(function(UI: FacetControls)
			return UI.TabView {
				selection = selected,
				placement = "topBar",
				transition = { seconds = 0.2 },
				tabs = {
					{
						id = "a",
						content = function(): Instance
							return UI.Button "AContent" { label = "A" }
						end,
					},
					{
						id = "b",
						content = function(): Instance
							return UI.Button "BContent" { label = "B" }
						end,
					},
				},
			}
		end)
		local bar = Nodes.as(find(world.screen, "Tabs"), "ScrollingFrame")
		expect(Nodes.as(find(world.screen, "Content"), "Frame").Position.Y.Offset > bar.Size.Y.Offset):toBe(true)
		world.engine.environment.poke(bar, "AbsoluteSize", world.engine.types.Vector2.new(100, 44))
		local b = Nodes.as(find(bar, "b"), "TextButton")
		world.engine.environment.poke(b, "AbsolutePosition", world.engine.types.Vector2.new(160, 0))
		world.engine.environment.poke(b, "AbsoluteSize", world.engine.types.Vector2.new(80, 44))
		selected:set("b")
		expect(bar.CanvasPosition.X):toBe(140)
		local panel = Nodes.as(fadeKit.layer(assert(find(world.screen, "BContent"))), "Frame")
		expect(panel.ClassName):toBe("Frame")
		play(world.engine, 0.2)
		expect((fadeKit.of(panel))):toBe(0)
		selected:set("a")
		expect(panel.Interactable):toBe(false)
		world.engine.environment.poke(VerifyRoblox.assertInstance(world.gui), "ReducedMotionEnabled", true)
		play(world.engine, 0.2)
		expect((fadeKit.of(Nodes.as(fadeKit.layer(assert(find(world.screen, "AContent"))), "Frame")))):toBe(0)
		world.stop()
	end)

	case("clears bound alert errors and turns native page animation off for reduced motion", function()
		local shown, errorValue: FixtureComposeTypes.Value<string?>, page =
			Compose.cell(true), cells.optionalString("Oops"), Compose.cell("a")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local alertProps1: NavigationProps.AlertSpec<unknown> = { isPresented = shown, error = errorValue }
			return Host.Frame {
				UI.Alert(alertProps1),
				UI.PageView {
					selection = page,
					pages = {
						{
							id = "a",
							content = function(): Instance
								return Host.Frame {}
							end,
						},
						{
							id = "b",
							content = function(): Instance
								return Host.Frame {}
							end,
						},
					},
				},
			}
		end)
		Nodes.fire(Nodes.as(find(world.screen, "ModalBack"), "InputAction").Pressed)
		expect((errorValue:peek())):toBe(nil)
		world.engine.environment.poke(VerifyRoblox.assertInstance(world.gui), "ReducedMotionEnabled", true)
		local pages = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
		local V2 = world.engine.types.Vector2
		world.engine.environment.poke(pages, "AbsoluteWindowSize", V2.new(320, 160))
		world.engine.environment.poke(pages, "AbsoluteCanvasSize", V2.new(640, 160))
		page:set("b")
		expect(pages.CanvasPosition.X):toBe(320)
		world.stop()
	end)

	case("lets one arrow from the anchor reach a callout plate and B dismiss it back to the anchor", function()
		local reasons: { "action" | "dismissed" | "featureUsed" | "seen" | "tapAway" } = {}
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local anchor = UI.Button "Anchor" { label = "Anchor" }
			return Host.Frame {
				anchor,
				UI.Callout {
					anchor = Nodes.as(anchor, "GuiObject"),
					edge = "bottom",
					title = "New",
					onRetire = function(reason)
						table.insert(reasons, reason)
					end,
				},
			}
		end)
		local V = world.engine.types.Vector2
		world.engine.environment.poke(world.screen, "AbsoluteSize", V.new(960, 720))
		local anchor, panel =
			Nodes.as(find(world.screen, "Anchor"), "TextButton"), Nodes.as(find(world.screen, "CalloutPanel"), "Frame")
		world.engine.environment.poke(anchor, "AbsolutePosition", V.new(100, 100))
		world.engine.environment.poke(anchor, "AbsoluteSize", V.new(200, 44))
		world.engine.environment.poke(panel, "AbsolutePosition", V.new(100, 160))
		world.engine.environment.poke(panel, "AbsoluteSize", V.new(280, 120))
		world.settle()
		local dismiss = Nodes.as(find(world.screen, "Dismiss"), "TextButton")
		world.gui.SelectedObject = anchor
		expect(anchor.NextSelectionDown):toBe(dismiss)
		world.gui.SelectedObject = dismiss
		local back
		for _, node in world.screen:GetDescendants() do
			if node:IsA("InputContext") and Nodes.as(node, "InputContext").Enabled then
				for _, action in Nodes.as(node, "InputContext"):GetChildren() do
					for _, binding in action:GetChildren() do
						if
							binding:IsA("InputBinding")
							and binding.KeyCode == world.engine.types.Enum.KeyCode.ButtonB
						then
							back = action
						end
					end
				end
			end
		end
		expect(back ~= nil):toBe(true)
		Nodes.fire(Nodes.as(back, "InputAction").Pressed)
		expect(reasons[1]):toBe("dismissed")
		world.settle()
		expect(world.gui.SelectedObject):toBe(anchor)
		expect(anchor.NextSelectionDown):toBe(nil)
		world.stop()
	end)

	case("restores only the anchor link the callout set and leaves an app's own link", function()
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local anchor = UI.Button "Anchor" { label = "Anchor" }
			return Host.Frame {
				anchor,
				UI.Button "Own" { label = "Own" },
				UI.Callout {
					anchor = Nodes.as(anchor, "GuiObject"),
					edge = "bottom",
					title = "New",
					onRetire = function() end,
				},
			}
		end)
		local V = world.engine.types.Vector2
		world.engine.environment.poke(world.screen, "AbsoluteSize", V.new(960, 720))
		local anchor, panel =
			Nodes.as(find(world.screen, "Anchor"), "TextButton"), Nodes.as(find(world.screen, "CalloutPanel"), "Frame")
		local own = Nodes.as(find(world.screen, "Own"), "TextButton")
		world.engine.environment.poke(anchor, "AbsolutePosition", V.new(100, 300))
		world.engine.environment.poke(anchor, "AbsoluteSize", V.new(200, 44))
		world.engine.environment.poke(panel, "AbsolutePosition", V.new(100, 360))
		world.engine.environment.poke(panel, "AbsoluteSize", V.new(280, 120))
		world.settle()
		expect(anchor.NextSelectionDown):toBe(find(world.screen, "Dismiss"))
		anchor.NextSelectionDown = own
		world.engine.environment.poke(panel, "AbsolutePosition", V.new(100, 160))
		world.settle()
		expect(anchor.NextSelectionDown):toBe(own)
		expect(anchor.NextSelectionUp):toBe(find(world.screen, "Dismiss"))
		local dismiss = Nodes.as(find(world.screen, "Dismiss"), "TextButton")
		local holder = dismiss.Parent
		dismiss.Parent = nil
		world.settle()
		expect(anchor.NextSelectionUp):toBe(nil)
		local fresh = world.engine.new("TextButton")
		fresh.Name = "Fresh"
		fresh.Parent = holder
		world.settle()
		expect(anchor.NextSelectionUp):toBe(fresh)
		world.stop()
		expect(anchor.NextSelectionDown):toBe(own)
		expect(anchor.NextSelectionUp):toBe(nil)
	end)

	case("keeps measured callout arrows outside automatic content bounds", function()
		local world = setup(function(UI: FacetControls, Host: RobloxHost, engine)
			local anchor = UI.Button "Anchor" { label = "Anchor" }
			return Host.Frame {
				anchor,
				UI.Callout {
					anchor = Nodes.as(anchor, "GuiObject"),
					edge = "top",
					onRetire = function() end,
					content = function(): Instance
						return Host.TextLabel "TipContent" {
							Text = "Start from a prompt, then edit it before you send.",
							TextWrapped = true,
							Size = engine.types.UDim2.new(1, 0, 0, 0),
							AutomaticSize = engine.types.Enum.AutomaticSize.Y,
						}
					end,
				},
			}
		end)
		local V = world.engine.types.Vector2
		world.engine.environment.poke(world.screen, "AbsoluteSize", V.new(960, 720))
		local anchor, panel, arrow =
			Nodes.as(find(world.screen, "Anchor"), "TextButton"),
			Nodes.as(find(world.screen, "CalloutPanel"), "Frame"),
			Nodes.as(find(world.screen, "Arrow"), "Frame")
		world.engine.environment.poke(anchor, "AbsolutePosition", V.new(160, 560))
		world.engine.environment.poke(anchor, "AbsoluteSize", V.new(240, 44))
		expect(panel.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.Y)
		expect(panel.Size.Y.Scale):toBe(0)
		expect(panel.Size.Y.Offset):toBe(0)
		expect((arrow:IsDescendantOf(panel))):toBe(false)
		expect(arrow.Parent):toBe(panel.Parent)
		expect((arrow:HasTag("facet-tail"))):toBe(true)
		expect(arrow.Rotation):toBe(45)
		expect(arrow.ZIndex < panel.ZIndex):toBe(true)
		expect((find(world.screen, "ArrowSeam"))):toBe(nil)
		local outline = Nodes.as(find(world.screen, "Outline"), "Path2D")
		expect(outline.ClassName):toBe("Path2D")
		expect(assert(outline.Parent).Name):toBe("OutlineBoundary")
		expect(Nodes.as(find(world.screen, "OutlineFade"), "Frame").Parent):toBe(panel.Parent)
		expect(outline.Closed):toBe(true)
		expect((outline:HasTag("facet-outline"))):toBe(true)
		expect((panel:HasTag("facet-outlined"))):toBe(true)
		world.settle()
		for _, height in { 96, 128, 96 } do
			world.engine.environment.poke(panel, "AbsoluteSize", V.new(280, height))
			local _, top = corner(panel)
			expect((near(top, 560 - height - 8 - LIFT))):toBe(true)
			expect((near(arrow.Position.Y.Offset, 560 - 8 - LIFT))):toBe(true)
			local points = outline:GetControlPoints()
			expect(#points):toBe(11)
			local lowest = 0
			for _, point in points do
				lowest = math.max(lowest, point.Position.Y.Scale * height)
			end
			expect((near(lowest, height + arrow.Size.X.Offset * math.sqrt(2) / 2))):toBe(true)
		end
		world.engine.environment.poke(panel, "AbsoluteSize", V.new(30, 96))
		local previous = math.huge
		for _, point in outline:GetControlPoints() do
			if point.Position.Y.Scale * 96 >= 96 - 0.01 then
				local x = point.Position.X.Scale * 30
				expect(`short side runs one way {x <= previous + 0.01} at {x}`):toBe(
					`short side runs one way true at {x}`
				)
				previous = x
			end
		end
		local first = outline:GetControlPoints()[1]
		expect(math.abs(first.Position.X.Scale * 30 - 12) < 0.01):toBe(true)
		world.engine.environment.poke(panel, "AbsoluteSize", V.new(280, 96))
		world.engine.environment.poke(anchor, "AbsolutePosition", V.new(0, 560))
		world.engine.environment.poke(anchor, "AbsoluteSize", V.new(8, 44))
		local points = outline:GetControlPoints()
		local radius = points[1].Position.X.Scale * 280
		local tip, depth = 0, 0
		for _, point in points do
			local y = point.Position.Y.Scale * 96
			if y > depth then
				depth, tip = y, point.Position.X.Scale * 280
			end
		end
		local half = depth - 96
		expect(`tail clears the corner arc by a tail width: {tip - radius - half >= half - 0.01}`):toBe(
			"tail clears the corner arc by a tail width: true"
		)
		anchor.Visible = false
		expect((find(world.screen, "Arrow"))):toBe(nil)
		expect((find(world.screen, "CalloutPanel"))):toBe(nil)
		world.stop()
	end)

	case("moves a top callout below its anchor when only the bottom has room", function()
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local anchor = UI.Button "Anchor" { label = "Anchor" }
			return Host.Frame {
				anchor,
				UI.Callout {
					anchor = Nodes.as(anchor, "GuiObject"),
					edge = "top",
					onRetire = function() end,
					content = function(): Instance
						return UI.Text { text = "Tip" }
					end,
				},
			}
		end)
		local V = world.engine.types.Vector2
		world.engine.environment.poke(world.screen, "AbsoluteSize", V.new(844, 311))
		local anchor, panel, arrow =
			Nodes.as(find(world.screen, "Anchor"), "TextButton"),
			Nodes.as(find(world.screen, "CalloutPanel"), "Frame"),
			Nodes.as(find(world.screen, "Arrow"), "Frame")
		world.engine.environment.poke(anchor, "AbsolutePosition", V.new(8, 18))
		world.engine.environment.poke(anchor, "AbsoluteSize", V.new(109, 44))
		world.engine.environment.poke(panel, "AbsoluteSize", V.new(280, 106))
		world.settle()
		expect(materialize.of(panel).Scale):toBe(1)
		expect((near(select(2, corner(panel)), 18 + 44 + 8 + LIFT))):toBe(true)
		expect((near(arrow.Position.Y.Offset, 18 + 44 + 8 + LIFT))):toBe(true)
		world.engine.environment.poke(anchor, "AbsolutePosition", V.new(8, 200))
		expect((near(select(2, corner(panel)), 200 - 106 - 8 - LIFT))):toBe(true)
		world.engine.environment.poke(anchor, "AbsolutePosition", V.new(8, 100))
		world.engine.environment.poke(panel, "AbsoluteSize", V.new(280, 250))
		expect((near(select(2, corner(panel)), 8))):toBe(true)
		world.stop()
	end)
end
