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
	local RadialProps = require("../src/ui/radial_props")
	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local controls = require("../src/ui")
	local engines = require("./lib/native_engine")
	local setup = require("./native_radial_controls_fixtures").setup
	local compass = require("./native_radial_controls_fixtures").compass
	local pointer = require("./native_radial_controls_fixtures").pointer
	local lift = require("./native_radial_controls_fixtures").lift
	local menuItem: (Radial.RadialItem<string>) -> Radial.RadialItem<string> = typed

	it("content fitting keeps the full button on its wedge", {
		id = "native_radial_controls::native radial interaction policies::content fitting keeps the full button on its wedge",
		run = function()
			local world = setup({ distribution = "compass", items = compass(function() end) })
			for _, id in { "N", "E", "S", "W" } do
				local button = Nodes.as(world.find(id), "TextButton")
				local title = button:FindFirstChild("Title", true) or button
				world.engine.environment.poke(title, "TextBounds", world.engine.types.Vector2.new(8, 16))
			end
			world.step(1)
			for _, id in { "N", "E", "S", "W" } do
				local button = Nodes.as(world.find(id), "TextButton")
				local paint = Nodes.as(Nodes.as(assert(button.Parent):FindFirstChild("Paint"), "Frame"), "Frame")
				local x = button.Position.X.Offset - button.Size.X.Offset / 2
				local y = button.Position.Y.Offset - button.Size.Y.Offset / 2
				expect(x >= paint.Position.X.Offset - 1):toBe(true)
				expect(y >= paint.Position.Y.Offset - 1):toBe(true)
				expect(x + button.Size.X.Offset <= paint.Position.X.Offset + paint.Size.X.Offset + 1):toBe(true)
				expect(y + button.Size.Y.Offset <= paint.Position.Y.Offset + paint.Size.Y.Offset + 1):toBe(true)
			end
			world.stop()
		end,
	})

	it("keeps the measured overlay origin while the opening touch freezes the center", {
		id = "native_radial_controls::native radial interaction policies::keeps the measured overlay origin while the opening touch freezes the center",
		run = function()
			local world = setup({ isPresented = Compose.cell(false), items = compass(function() end) }, true)
			local V2 = world.engine.types.Vector2
			world.engine.environment.poke(world.screen, "AbsolutePosition", V2.new(0, 60))
			world.engine.environment.poke(world.screen, "AbsoluteSize", V2.new(390, 780))
			local launcher = Nodes.as(world.find("Launcher"), "TextButton")
			world.engine.environment.poke(launcher, "AbsolutePosition", V2.new(24, 360))
			world.engine.environment.poke(launcher, "AbsoluteSize", V2.new(120, 44))
			local touch = pointer(world, 80, 380)
			Nodes.fire(launcher.InputBegan, touch)
			local center = Nodes.as(world.find("Center"), "TextButton")
			local original = center.Position
			expect(original.Y.Offset):toBe(322)
			local modal = assert(center.Parent)
			world.engine.environment.poke(modal, "AbsolutePosition", world.screen.AbsolutePosition)
			world.engine.environment.poke(modal, "AbsoluteSize", world.screen.AbsoluteSize)
			world.step(0.25)
			expect(center.Position):toBe(original)
			lift(world, touch)
			world.step(0.25)
			expect(center.Position):toBe(original)
			world.stop()
		end,
	})

	it("the ring's Back and Close are icon-only even when the level's items carry text labels", {
		id = "native_radial_controls::native radial interaction policies::the ring's Back and Close are icon-only even when the level's items carry text labels",
		run = function()
			local world = setup({
				center = "empty",
				items = {
					menuItem({
						id = "gear",
						label = "Gear",
						children = typed<<{ Radial.RadialItem<string> }>>({
							{ id = "wear", label = "Wear" },
							{ id = "tools", label = "Tools" },
						}),
					}),
					menuItem({ id = "wave", label = "Wave" }),
				},
			})
			world.step(0.5)
			local function navigation()
				local button = Nodes.as(world.find("$navigation"), "TextButton")
				return button.Text, Nodes.as(button:FindFirstChild("LeadingIcon", true), "ImageLabel").Visible
			end
			local text, glyph = navigation()
			expect(`{text}|{glyph}`):toBe("|true")
			Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
			world.step(0.5)
			text, glyph = navigation()
			expect(`{text}|{glyph}`):toBe("|true")
			expect(Nodes.as(world.find("$navigation"), "TextButton"):GetAttribute("label") or "Back"):toBe("Back")
			world.stop()
		end,
	})

	it("a pointer opening leaves the ring unhighlighted though a stale keyboard selection remains", {
		id = "native_radial_controls::native radial interaction policies::a pointer opening leaves the ring unhighlighted though a stale keyboard selection remains",
		run = function()
			for _, last in { "MouseButton1", "Keyboard" } do
				local world = setup(function()
					return {
						isPresented = Compose.cell(false),
						center = "empty",
						items = {
							menuItem({
								id = "gear",
								label = "Gear",
								icon = "menu",
								labelStyle = "icon",
							}),
							menuItem({
								id = "wave",
								label = "Wave",
								icon = "flag",
								labelStyle = "icon",
							}),
						},
					}
				end)
				local E = world.engine.types.Enum
				world.engine.environment.fakeOn(world.input, "GetLastInputType", function()
					return assert(E.UserInputType:FromName(last))
				end)
				world.gui.SelectedObject = Nodes.as(world.find("Launcher"), "TextButton")
				world.opened:set(true)
				world.step(0.5)
				local tagged =
					Nodes.as(Nodes.as(world.find("Sector-gear"), "Frame"):FindFirstChild("Sector", true), "Path2D")
						:HasTag("facet-radial-candidate")
				local inside = world.gui.SelectedObject ~= nil
					and world.gui.SelectedObject:IsDescendantOf(assert(world.find("RadialPanel")))
				expect(`{last}:{tagged}:{inside}`):toBe(
					if last == "Keyboard" then `{last}:true:true` else `{last}:false:false`
				)
				world.stop()
			end
		end,
	})

	it("draws icon-only items at the menu icon size inside their sector", {
		id = "native_radial_controls::native radial interaction policies::draws icon-only items at the menu icon size inside their sector",
		run = function()
			local world = setup({
				center = "empty",
				iconSize = 40,
				ringWidth = 96,
				items = {
					menuItem({
						id = "gear",
						label = "Gear",
						icon = "menu",
						labelStyle = "icon",
					}),
					menuItem({
						id = "wave",
						label = "Wave",
						icon = "flag",
						labelStyle = "icon",
					}),
				},
			}, true)
			world.step(1)
			local gear = Nodes.as(world.find("gear"), "TextButton")
			local glyph = Nodes.as(gear:FindFirstChild("LeadingIcon", true), "ImageLabel")
			local room = math.min(gear.Size.X.Offset, gear.Size.Y.Offset)
			expect(glyph.Size.X.Offset):toBe(40)
			expect(room >= 44):toBe(true)
			world.stop()
		end,
	})

	it("a level's wedges keep their shape while they fade out for the next level", {
		id = "native_radial_controls::native radial interaction policies::a level's wedges keep their shape while they fade out for the next level",
		run = function()
			local world = setup({
				center = "empty",
				contentFit = "radial",
				items = {
					menuItem({
						id = "gear",
						label = "Gear",
						icon = "menu",
						labelStyle = "icon",
						children = typed<<{ Radial.RadialItem<string> }>>({
							{ id = "wear", label = "Wear the lantern" },
							{ id = "tools", label = "Tools" },
						}),
					}),
					menuItem({
						id = "wave",
						label = "Wave",
						icon = "flag",
						labelStyle = "icon",
					}),
				},
			}, true)
			world.step(1)
			local wave = Nodes.as(world.find("Sector-wave"), "Frame")
			local paint = Nodes.as(wave:FindFirstChild("Paint", true), "Frame")
			local before = `{paint.Position.X.Offset},{paint.Position.Y.Offset},{Nodes.as(
				paint:FindFirstChild("Sector"),
				"Path2D"
			).Thickness}`
			Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
			world.step(1 / 60)
			expect(wave.Parent ~= nil):toBe(true)
			local after = `{paint.Position.X.Offset},{paint.Position.Y.Offset},{Nodes.as(
				paint:FindFirstChild("Sector"),
				"Path2D"
			).Thickness}`
			expect(after):toBe(before)
			local arriving = Nodes.as(world.find("Sector-wear"), "Frame")
			local fade = fadeKit.of(arriving)
			expect(fade > 0.5):toBe(true)
			world.step(0.5)
			expect(fadeKit.of(arriving)):toBe(0)
			world.stop()
		end,
	})

	it("a corner menu can leave an empty centre for its caller's toggle", {
		id = "native_radial_controls::native radial interaction policies::a corner menu can leave an empty centre for its caller's toggle",
		run = function()
			local world = setup({
				preset = "bottom-right",
				launcher = false,
				center = "empty",
				centerPassThrough = true,
				items = compass(function() end),
			})
			expect(Nodes.as(world.find("Center"), "TextButton").Visible):toBe(false)
			expect(Nodes.as(world.find("CenterHit"), "TextButton").Visible):toBe(false)
			expect(Nodes.as(world.find("Modal"), "Frame").Active):toBe(false)
			expect(Nodes.as(world.find("DismissTarget"), "TextButton").Visible):toBe(false)
			expect(Nodes.as(world.find("DismissTop"), "TextButton").Visible):toBe(true)
			Nodes.fire(Nodes.as(world.find("DismissTop"), "TextButton").Activated)
			expect(world.opened:peek()):toBe(false)
			world.stop()
		end,
	})

	it("an empty pass-through centre preserves only its anchor's input ownership", {
		id = "native_radial_controls::native radial interaction policies::an empty pass-through centre preserves only its anchor's input ownership",
		run = function()
			local engine = engines.new()
			local runtime: ComposeRuntime = Roblox.createRuntime(engine)
			local UI = controls(Compose, runtime, { types = engine.types, motionLevel = "none" })
			local opened = Compose.cell(false)
			local activations = 0
			local backgroundPresses = 0
			local stop, screen = Nodes.mount(runtime, function()
				local anchor = UI.Button "Toggle" {
					label = "Toggle actions",
					onActivate = function()
						activations += 1
						opened:set(not opened:peek())
					end,
				}
				local options: RadialProps.RadialMenuSpec<string> = {
					anchor = anchor,
					isPresented = opened,
					launcher = false,
					preset = "bottom-right",
					center = "empty",
					centerPassThrough = true,
					items = compass(function() end),
				}
				local RadialMenu: typeof(require("@repo/tools/typecheck/aliases").RadialMenuBuilder) = UI.RadialMenu
				return Facet.host(runtime).ScreenGui {
					runtime.constructors.ScrollingFrame "AnchorContainer" {
						Selectable = true,
						anchor,
					},
					UI.Button "Unrelated" {
						label = "Unrelated",
						onActivate = function()
							backgroundPresses += 1
						end,
					},
					RadialMenu<<string>>(options),
				}
			end, engine.new("Folder"), "ScreenGui")
			local screenGui = VerifyRoblox.assertInstance(screen)
			local anchor = Nodes.as(screenGui:FindFirstChild("Toggle", true), "TextButton")
			local unrelated = Nodes.as(screenGui:FindFirstChild("Unrelated", true), "TextButton")
			assert(anchor and anchor:IsA("TextButton") and unrelated and unrelated:IsA("TextButton"))
			local container = anchor.Parent
			assert(container and container:IsA("ScrollingFrame"))
			local function activate()
				engine.environment.fire(VerifyRoblox.assertInstance(anchor), "Activated")
			end
			for index = 1, 3 do
				activate()
				expect(opened:peek()):toBe(true)
				expect(anchor.Interactable):toBe(true)
				expect(container.Interactable):toBe(true)
				expect(unrelated.Interactable):toBe(true)
				engine.environment.fire(VerifyRoblox.assertInstance(unrelated), "Activated")
				expect(backgroundPresses):toBe(index - 1)
				activate()
				expect(opened:peek()):toBe(false)
				expect(unrelated.Interactable):toBe(true)
				engine.environment.fire(VerifyRoblox.assertInstance(unrelated), "Activated")
				expect(backgroundPresses):toBe(index)
			end
			expect(activations):toBe(6)
			stop()
			runtime:dispose()
		end,
	})

	it("a corner menu keeps its launcher's room while the launcher hides under the open ring", {
		id = "native_radial_controls::native radial interaction policies::a corner menu keeps its launcher's room while the launcher hides under the open ring",
		run = function()
			local world = setup({
				isPresented = Compose.cell(false),
				preset = "bottom-left",
				appearance = "buttons",
				items = { menuItem({ id = "look", label = "Look", icon = "facet:search" }) },
			})
			local launcher = Nodes.as(world.find("Launcher"), "TextButton")
			local root = Nodes.as(launcher.Parent, "Frame")
			world.engine.environment.poke(launcher, "AbsoluteSize", world.engine.types.Vector2.new(44, 44))
			world.engine.environment.poke(root, "AbsoluteSize", world.engine.types.Vector2.new(44, 44))
			world.opened:set(true)
			world.step(0.5)
			expect(launcher.Visible):toBe(false)
			expect(`{root.AutomaticSize.Name} {root.Size.X.Offset}x{root.Size.Y.Offset}`):toBe("None 44x44")
			world.opened:set(false)
			world.step(0.5)
			expect(launcher.Visible):toBe(true)
			expect(root.AutomaticSize.Name):toBe("XY")
			world.stop()
		end,
	})

	it("a corner menu holds its own room in layout units and hands back the caller's size", {
		id = "native_radial_controls::native radial interaction policies::a corner menu holds its own room in layout units and hands back the caller's size",
		run = function()
			local world = setup(function(engine)
				return {
					isPresented = Compose.cell(false),
					preset = "bottom-left",
					appearance = "buttons",
					Size = engine.types.UDim2.fromOffset(60, 0),
					AutomaticSize = engine.types.Enum.AutomaticSize.Y,
					items = {
						menuItem({ id = "look", label = "Look", icon = "facet:search" }),
					},
				}
			end)
			local V2 = world.engine.types.Vector2
			local launcher = Nodes.as(world.find("Launcher"), "TextButton")
			local root = Nodes.as(launcher.Parent, "Frame")
			world.engine.environment.poke(
				Nodes.as(root:FindFirstChild("LayoutUnit"), "Frame"),
				"AbsoluteSize",
				V2.new(62, 0.62)
			)
			world.engine.environment.poke(launcher, "AbsoluteSize", V2.new(27.28, 27.28))
			world.engine.environment.poke(root, "AbsoluteSize", V2.new(37.2, 27.28))
			world.opened:set(true)
			world.step(0.5)
			expect(`{root.AutomaticSize.Name} {root.Size.X.Offset}x{root.Size.Y.Offset}`):toBe("None 60x44")
			world.opened:set(false)
			world.step(0.5)
			expect(`{root.AutomaticSize.Name} {root.Size}`):toBe("Y {0, 60}, {0, 0}")
			world.stop()
		end,
	})

	it("a corner menu names the hovered button right beside it", {
		id = "native_radial_controls::native radial interaction policies::a corner menu names the hovered button right beside it",
		run = function()
			local world = setup({
				preset = "bottom-left",
				appearance = "buttons",
				items = {
					menuItem({ id = "look", label = "Look", icon = "facet:search" }),
					menuItem({ id = "pack", label = "Pack", icon = "menu" }),
					menuItem({ id = "wave", label = "Wave", icon = "flag" }),
				},
			})
			world.step(0.5)
			world.engine.environment.fakeOn(world.input, "GetLastInputType", function()
				return world.engine.types.Enum.UserInputType.MouseMovement
			end)
			for _, id in { "look", "wave" } do
				local button = Nodes.as(world.find(id), "TextButton")
				Nodes.fire(button.MouseEnter)
				local preview = Nodes.as(world.find("SelectionPreview"), "TextLabel")
				expect(preview.Text):toBe(if id == "look" then "Look" else "Wave")
				local dx = preview.Position.X.Offset - button.Position.X.Offset
				local dy = preview.Position.Y.Offset - button.Position.Y.Offset
				local gap = math.sqrt(dx * dx + dy * dy) - button.Size.X.Offset / 2
				expect(gap >= 0 and gap <= 8):toBe(true)
				Nodes.fire(button.MouseLeave)
			end
			world.stop()
		end,
	})

	it("a slim-band ring paints its wedges only once every label on it is measured", {
		id = "native_radial_controls::native radial interaction policies::a slim-band ring paints its wedges only once every label on it is measured",
		run = function()
			local world = setup({
				contentFit = "radial",
				items = {
					menuItem({ id = "wear", label = "Wear" }),
					menuItem({ id = "tools", label = "Tools" }),
				},
			})
			world.step(0.5)
			local function shown(id: string)
				return Nodes.as(Nodes.as(world.find("Sector-" .. id), "Frame"):FindFirstChild("Paint"), "Frame").Visible
			end
			expect(`{shown("wear")} {shown("tools")}`):toBe("false false")
			world.engine.environment.poke(
				assert(world.find("wear")),
				"TextBounds",
				world.engine.types.Vector2.new(34, 16)
			)
			expect(`{shown("wear")} {shown("tools")}`):toBe("false false")
			world.engine.environment.poke(
				assert(world.find("tools")),
				"TextBounds",
				world.engine.types.Vector2.new(38, 16)
			)
			expect(`{shown("wear")} {shown("tools")}`):toBe("true true")
			world.stop()
		end,
	})
end
