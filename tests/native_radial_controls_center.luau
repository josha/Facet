--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local Facet = require("../src")
	local Radial = require("../src/ui/radial_types")
	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local controls = require("../src/ui")
	local engines = require("./lib/native_engine")
	type Context = typeof(require("@repo/examples/types").Context)
	type Item = Radial.RadialItem<string>
	local action = require("./native_radial_controls_fixtures").action
	local setup = require("./native_radial_controls_fixtures").setup
	local compass = require("./native_radial_controls_fixtures").compass
	local pointer = require("./native_radial_controls_fixtures").pointer
	local lift = require("./native_radial_controls_fixtures").lift
	local menuItem: (Radial.RadialItem<string>) -> Radial.RadialItem<string> = typed

	it("NRAD-12 empty center keeps ring Back and full-label preview", {
		id = "native_radial_controls::native radial interaction policies::NRAD-12 empty center keeps ring Back and full-label preview",
		run = function()
			local world = setup({
				center = "empty",
				items = {
					menuItem({
						id = "Branch",
						label = "Branch",
						children = typed<<{ Radial.RadialItem<string> }>>({
							{
								id = "Action",
								label = "Long readable action",
								compactLabel = { icon = "menu", prefer = true },
							},
						}),
					}),
				},
			})
			Nodes.fire(Nodes.as(world.find("Branch"), "TextButton").Activated)
			world.engine.environment.fakeOn(world.input, "GetLastInputType", function()
				return world.engine.types.Enum.UserInputType.MouseMovement
			end)
			Nodes.fire(Nodes.as(world.find("Action"), "TextButton").MouseEnter)
			expect(Nodes.as(world.find("SelectionPreview"), "TextLabel").Text):toBe("Long readable action")
			Nodes.fire(Nodes.as(world.find("$navigation"), "TextButton").Activated)
			expect(world.find("Branch") ~= nil):toBe(true)
			world.stop()
		end,
	})

	it("NRAD-13 gallery nearby item uses native owned scene and real actions", {
		id = "native_radial_controls::native radial interaction policies::NRAD-13 gallery nearby item uses native owned scene and real actions",
		run = function()
			local engine = engines.new()
			local runtime: ComposeRuntime = Roblox.createRuntime(engine)
			local gui = Nodes.as((engine.new("GuiService")), "GuiService")
			gui.GuiNavigationEnabled = true
			gui.AutoSelectGuiEnabled = true
			gui.TouchControlsEnabled = true
			engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetGuiInset", function()
				return engine.types.Vector2.zero, engine.types.Vector2.zero
			end)
			engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetInsetArea", function()
				return engine.types.Rect.new(0, 0, 1280, 720)
			end)
			local ctx: Context = {
				Facet = Facet,
				Compose = Compose,
				runtime = runtime,
				Host = Facet.host(runtime),
				types = engine.types,
				viewport = Compose.cell({ width = 1280, height = 720 }),
				buildStamp = nil,
				environment = nil,
				guiService = gui,
				UI = controls(Compose, runtime, {
					types = engine.types,
					services = { GuiService = gui },
					motionLevel = "none",
				}),
			}
			local radialScenario = require("../examples/gallery/scenarios/radial_menu")
			local built: typeof(radialScenario.build(ctx))? = nil
			local stop, screen = Nodes.mount(runtime, function()
				local scenario = radialScenario.build(ctx)
				built = scenario
				return Facet.host(runtime).ScreenGui({ scenario.screen() })
			end, engine.new("Folder"), "ScreenGui")
			assert(built).steps.world()
			local stage = Nodes.as(screen:FindFirstChild("TrailPack", true), "ViewportFrame")
			expect((stage:IsA("ViewportFrame"))):toBe(true)
			Nodes.fire(Nodes.as(screen:FindFirstChild("Launcher", true), "TextButton").Activated)
			Nodes.fire(Nodes.as(screen:FindFirstChild("inspect", true), "TextButton").Activated)
			expect(assert(assert(built).report().world).angle):toBe(45)
			Nodes.fire(Nodes.as(screen:FindFirstChild("resize", true), "TextButton").Activated)
			expect(assert(assert(built).report().world).unpacked):toBe(true)
			Nodes.fire(Nodes.as(screen:FindFirstChild("take", true), "TextButton").Activated)
			expect(assert(assert(built).report().world).taken):toBe(true)
			expect(stage.Visible):toBe(false)
			stop()
			expect((not engine.environment.isAlive(stage))):toBe(true)
			runtime:dispose()
		end,
	})

	it("a launcher tap leaves the menu open when its ring places an action under the finger", {
		id = "native_radial_controls::native radial interaction policies::a launcher tap leaves the menu open when its ring places an action under the finger",
		run = function()
			local count = 0
			local world = setup({
				isPresented = Compose.cell(false),
				distribution = "compass",
				items = compass(function()
					count += 1
				end),
			})
			local launcher, touch = Nodes.as(world.find("Launcher"), "TextButton"), pointer(world, 320, 110)
			world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Touch)
			Nodes.fire(launcher.InputBegan, touch)
			local function unselected()
				for _, node in world.screen:GetDescendants() do
					expect((node:HasTag("facet-radial-candidate"))):toBe(false)
				end
				expect(Nodes.as(world.find("SelectionPlate"), "Frame").Visible):toBe(false)
			end
			unselected()
			touch.Position = world.engine.types.Vector3.new(321, 111, 0)
			world.step(0.6)
			unselected()
			touch.Position = world.engine.types.Vector3.new(322, 112, 0)
			unselected()
			touch.UserInputState = world.engine.types.Enum.UserInputState.End
			lift(world, touch)
			Nodes.fire(launcher.Activated, touch)
			expect(count):toBe(0)
			expect((world.opened:peek())):toBe(true)
			Nodes.fire(Nodes.as(world.find("N"), "TextButton").MouseEnter)
			unselected()
			Nodes.fire(Nodes.as(world.find("N"), "TextButton").Activated, pointer(world, 320, 110))
			expect(count):toBe(1)
			world.stop()
		end,
	})

	it("NRAD-14 launcher press slide releases directly into an action", {
		id = "native_radial_controls::native radial interaction policies::NRAD-14 launcher press slide releases directly into an action",
		run = function()
			local count = 0
			local world = setup({
				isPresented = Compose.cell(false),
				distribution = "compass",
				items = compass(function()
					count += 1
				end),
			})
			local launcher, touch = Nodes.as(world.find("Launcher"), "TextButton"), pointer(world, 0, 0)
			Nodes.fire(launcher.InputBegan, touch)
			expect((world.opened:peek())):toBe(true)
			touch.Position = world.engine.types.Vector3.new(320, 110, 0)
			lift(world, touch)
			Nodes.fire(launcher.Activated, touch)
			expect(count):toBe(1)
			expect((world.opened:peek())):toBe(true)
			world.stop()
		end,
	})

	it("NRAD-15 branch replacement retains fading geometry and reclaims interrupted presence", {
		id = "native_radial_controls::native radial interaction policies::NRAD-15 branch replacement retains fading geometry and reclaims interrupted presence",
		run = function()
			for _, animated in { true, false } do
				local world = setup({
					items = {
						menuItem({
							id = "Branch",
							label = "Branch",
							children = typed<<{ Radial.RadialItem<string> }>>({
								{ id = "Leaf", label = "Leaf", onSelect = function() end },
							}),
						}),
					},
				}, animated)
				world.step(0.3)
				local parent = Nodes.as(world.find("Sector-Branch"), "Frame")
				local position = Nodes.as(parent:FindFirstChild("Paint", true), "Frame").Position
				Nodes.fire(Nodes.as(world.find("Branch"), "TextButton").Activated)
				local child = Nodes.as(world.find("Sector-Leaf"), "Frame")
				expect(child ~= nil):toBe(true)
				if animated then
					expect((not world.engine.environment.isAlive(parent))):toBe(false)
					expect(Nodes.as(parent.Parent, "Frame").Interactable):toBe(false)
					world.step(0.04)
					expect(fadeKit.of(parent) > 0 and fadeKit.of(parent) < 1):toBe(true)
					expect(Nodes.as(parent:FindFirstChild("Paint", true), "Frame").Position):toBe(position)
					Nodes.fire(Nodes.as(world.find("Center"), "TextButton").Activated)
					expect((world.find("Sector-Branch"))):toBe(parent)
					Nodes.fire(Nodes.as(world.find("Branch"), "TextButton").Activated)
					world.step(0.3)
				end
				expect((not world.engine.environment.isAlive(parent))):toBe(true)
				world.stop()
				expect((not world.engine.environment.isAlive(child))):toBe(true)
			end
		end,
	})

	it("NRAD-16 keeps round button swatches circular and expands the same targets into compact rows", {
		id = "native_radial_controls::native radial interaction policies::NRAD-16 keeps round button swatches circular and expands the same targets into compact rows",
		run = function()
			local selected = Compose.cell("sage")
			local world = setup({
				appearance = "buttons",
				items = {
					menuItem({
						id = "sage",
						label = "Sage",
						selected = selected,
						value = "sage",
					}),
					menuItem({
						id = "clay",
						label = "Clay",
						selected = selected,
						value = "clay",
					}),
					menuItem({
						id = "iris",
						label = "Iris",
						selected = selected,
						value = "iris",
					}),
				},
			})
			local modal, panel =
				Nodes.as(world.find("Modal"), "Frame"), Nodes.as(world.find("RadialPanel"), "ScrollingFrame")
			world.engine.environment.poke(modal, "AbsoluteSize", world.engine.types.Vector2.new(920, 640))
			local button = Nodes.as(world.find("iris"), "TextButton")
			local corner = assert(button:FindFirstChildWhichIsA("UICorner"))
			expect((panel:GetAttribute("Presentation"))):toBe("radial")
			expect(button.Size.X.Scale):toBe(0)
			expect(button.Size.Y.Scale):toBe(0)
			expect(button.Size.X.Offset):toBe(button.Size.Y.Offset)
			expect(button.Size.X.Offset >= 44):toBe(true)
			expect(corner.CornerRadius.Scale):toBe(1)
			expect(corner.CornerRadius.Offset):toBe(0)
			expect(Nodes.as(Nodes.as(world.find("Sector-iris"), "Frame"):FindFirstChild("Paint"), "Frame").Visible):toBe(
				false
			)
			world.engine.environment.poke(modal, "AbsoluteSize", world.engine.types.Vector2.new(180, 180))
			expect((world.find("iris"))):toBe(button)
			expect((panel:GetAttribute("Presentation"))):toBe("list")
			expect(button.Size.X.Scale):toBe(1)
			expect(button.Size.X.Offset):toBe(-8)
			expect(button.Size.Y.Offset):toBe(44)
			expect((button:FindFirstChildWhichIsA("UIAspectRatioConstraint"))):toBe(nil)
			Nodes.fire(button.Activated)
			expect((selected:peek())):toBe("iris")
			world.engine.environment.poke(modal, "AbsoluteSize", world.engine.types.Vector2.new(920, 640))
			expect((world.find("iris"))):toBe(button)
			expect(button.Size.X.Offset):toBe(button.Size.Y.Offset)
			expect((button:FindFirstChildWhichIsA("UICorner"))):toBe(corner)
			world.stop()
		end,
	})

	it("presents on the modal layer over a dimmed page and a still tap outside the ring closes it", {
		id = "native_radial_controls::native radial interaction policies::presents on the modal layer over a dimmed page and a still tap outside the ring closes it",
		run = function()
			local world = setup({
				distribution = "compass",
				scrim = "dark",
				items = compass(function() end),
			})
			local modal = Nodes.as(world.find("Modal"), "Frame")
			expect(modal.Parent):toBe(world.screen)
			expect(modal.ZIndex >= 100):toBe(true)
			expect((Nodes.as(world.find("Scrim"), "ScrollingFrame"):HasTag("facet-scrim"))):toBe(true)
			local near = pointer(world, 330, 250)
			Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, near)
			lift(world, near)
			expect((world.opened:peek())):toBe(true)
			local slide = pointer(world, 630, 10)
			Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, slide)
			slide.Position = world.engine.types.Vector3.new(600, 40, 0)
			lift(world, slide)
			expect((world.opened:peek())):toBe(true)
			local outside = pointer(world, 630, 10)
			Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, outside)
			lift(world, outside)
			expect((world.opened:peek())):toBe(false)
			world.stop()
		end,
	})

	it("opens centred on its measured launcher and pulls the ring inside the safe area", {
		id = "native_radial_controls::native radial interaction policies::opens centred on its measured launcher and pulls the ring inside the safe area",
		run = function()
			local world = setup({
				isPresented = Compose.cell(false),
				clearance = 60,
				ringWidth = 48,
				distribution = "compass",
				items = compass(function() end),
			})
			local V2 = world.engine.types.Vector2
			local launcher = Nodes.as(world.find("Launcher"), "TextButton")
			local function centre(x: number, y: number)
				world.engine.environment.poke(launcher, "AbsolutePosition", V2.new(x, y))
				world.engine.environment.poke(launcher, "AbsoluteSize", V2.new(40, 40))
				world.opened:set(true)
				local at = Nodes.as(world.find("Center"), "TextButton").Position
				world.opened:set(false)
				return at.X.Offset, at.Y.Offset
			end
			local x, y = centre(140, 200)
			expect(x):toBe(160)
			expect(y):toBe(220)
			x, y = centre(600, 440)
			expect(x):toBe(640 - 120)
			expect(y):toBe(480 - 128)
			world.stop()
		end,
	})

	it("sizes the default ring band from its measured captions, never from a painted label reading", {
		id = "native_radial_controls::native radial interaction policies::sizes the default ring band from its measured captions, never from a painted label reading",
		run = function()
			local items: { Item } = {}
			for index = 1, 4 do
				table.insert(
					items,
					action({ id = "item" .. index, label = "Item " .. index, onSelect = function() end })
				)
			end
			local world = setup({ items = items })
			local V2 = world.engine.types.Vector2
			local wide = 60
			for index = 1, 4 do
				world.engine.environment.poke(
					Nodes.as(
						Nodes.as(world.find("item" .. index), "TextButton"):FindFirstChild("CaptionMeasure"),
						"TextLabel"
					),
					"TextBounds",
					V2.new(wide, 16)
				)
			end
			local expected = 40 + (wide + 2 * 12 + 2 * 8) / 2
			local function reach()
				return 240 - Nodes.as(world.find("item1"), "TextButton").Position.Y.Offset
			end
			expect(math.abs(reach() - expected) <= 1):toBeTrueWith(`reach {reach()} expected {expected}`)
			for round = 1, 3 do
				for _, node in world.screen:GetDescendants() do
					if (node:IsA("TextLabel") or node:IsA("TextButton")) and node.Name ~= "CaptionMeasure" then
						world.engine.environment.poke(node, "TextBounds", V2.new(40 * round, 10 * round))
					end
				end
				expect(math.abs(reach() - expected) <= 1):toBeTrueWith(`reach {reach()} expected {expected}`)
			end
			world.stop()
		end,
	})

	it(
		"scrim sets the ring's dim: clear by default as in 0.11, dark or the theme scrim when asked, and refuses other words",
		{
			id = "native_radial_controls::native radial interaction policies::scrim sets the ring's dim: clear by default as in 0.11, dark or the theme scrim when asked, and refuses other words",
			run = function()
				for _, case in
					typed<<{ { scrim: ("dark" | "light" | "none")?, base: boolean, ring: boolean } }>>({
						{ scrim = nil, base = false, ring = false },
						{ scrim = "dark", base = true, ring = true },
						{ scrim = "light", base = true, ring = false },
						{ scrim = "none", base = false, ring = false },
					})
				do
					local world = setup({
						distribution = "compass",
						scrim = case.scrim,
						items = compass(function() end),
					})
					local scrim = Nodes.as(world.find("Scrim"), "ScrollingFrame")
					expect(`{case.scrim}:{scrim:HasTag("facet-scrim")}:{scrim:HasTag("facet-radial-scrim")}`):toBe(
						`{case.scrim}:{case.base}:{case.ring}`
					)
					expect(scrim.Visible):toBe(true)
					if case.scrim == "none" or case.scrim == nil then
						expect(scrim.BackgroundTransparency):toBe(1)
					end
					world.stop()
				end
				local ok, message = pcall(function()
					return Nodes.invoke(setup, { scrim = "heavy", items = compass(function() end) })
				end)
				expect(ok):toBe(false)
				expect(string.find(tostring(message), "scrim", 1, true) ~= nil):toBe(true)
			end,
		}
	)

	it("puts a small plate-less close in the hole over a full dark scrim and names no labelled wedge", {
		id = "native_radial_controls::native radial interaction policies::puts a small plate-less close in the hole over a full dark scrim and names no labelled wedge",
		run = function()
			for _, label in typed<<{ false | string }>>({ false, "Leave the wheel" }) do
				local world = setup({
					distribution = "compass",
					scrim = "dark",
					centerLabel = if type(label) == "string" then label else nil,
					items = compass(function() end),
				})
				local scrim = Nodes.as(world.find("Scrim"), "ScrollingFrame")
				expect(scrim:HasTag("facet-scrim") and scrim:HasTag("facet-radial-scrim") and scrim.Visible):toBe(true)
				expect(scrim.Position.X.Offset < 0 and scrim.Position.Y.Offset < 0):toBe(true)
				expect(scrim.Size.X.Scale >= 1 and scrim.Size.X.Offset >= -2 * scrim.Position.X.Offset):toBe(true)
				expect(scrim.Size.Y.Scale >= 1 and scrim.Size.Y.Offset >= -2 * scrim.Position.Y.Offset):toBe(true)
				local centre = Nodes.as(world.find("Center"), "TextButton")
				local w: number, h: number = centre.Size.X.Offset, centre.Size.Y.Offset
				expect(w):toBe(h)
				expect(w):toBe(32)
				expect(centre.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
				expect((centre:HasTag("facet-appearance-utility"))):toBe(true)
				local hit = Nodes.as(world.find("CenterHit"), "TextButton")
				expect(hit.Size.X.Offset == 44 and hit.Size.Y.Offset == 44):toBe(true)
				expect(hit.Selectable):toBe(false)
				expect(hit.AnchorPoint):toBe(world.engine.types.Vector2.new(0.5, 0.5))
				expect(hit.Position):toBe(centre.Position)
				expect(centre.Position.X.Offset):toBe(320)
				local function inside(x: number, y: number)
					return (x - 320) ^ 2 + (y - 240) ^ 2 <= 40 * 40 + 0.5
				end
				for _, dx in { -w / 2, w / 2 } do
					for _, dy in { -h / 2, h / 2 } do
						expect((inside(centre.Position.X.Offset + dx * 0.71, centre.Position.Y.Offset + dy * 0.71))):toBe(
							true
						)
					end
				end
				expect(centre.Text):toBe("")
				expect(centre:FindFirstChild("LeadingIcon", true) ~= nil):toBe(true)
				expect((centre:GetAttribute("label"))):toBe(if label then label else "Close")
				local preview = Nodes.as(world.find("SelectionPreview"), "TextLabel")
				world.engine.environment.fakeOn(world.input, "GetLastInputType", function()
					return world.engine.types.Enum.UserInputType.MouseMovement
				end)
				Nodes.fire(Nodes.as(world.find("N"), "TextButton").MouseEnter)
				expect(preview.Text):toBe("")
				world.stop()
			end
		end,
	})

	it("opens with nothing highlighted until the player points, steps or aims", {
		id = "native_radial_controls::native radial interaction policies::opens with nothing highlighted until the player points, steps or aims",
		run = function()
			local world = setup({ distribution = "compass", items = compass(function() end) })
			for _, node in world.screen:GetDescendants() do
				expect((node:HasTag("facet-radial-candidate"))):toBe(false)
				if node:IsA("TextButton") and node.Name ~= "Center" then
					expect(
						Nodes.as(Nodes.as(node, "GuiObject").Parent, "GuiObject").Name
							.. ":"
							.. tostring(node.Selected == true)
					):toBe(Nodes.as(Nodes.as(node, "GuiObject").Parent, "GuiObject").Name .. ":false")
				end
			end
			Nodes.fire(Nodes.as(world.find("E"), "TextButton").MouseEnter)
			expect(
				(
					Nodes.as(Nodes.as(world.find("Sector-E"), "Frame"):FindFirstChild("Sector", true), "Path2D")
						:HasTag("facet-radial-candidate")
				)
			):toBe(true)
			world.stop()
		end,
	})
end
