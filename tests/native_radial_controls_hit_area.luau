--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local StandardIcons = require("../examples/standard_icons")
	local Radial = require("../src/ui/radial_types")
	local Compose = require("../src/vendor/compose/src/core")
	local engines = require("./lib/native_engine")
	local action = require("./native_radial_controls_fixtures").action
	type World = {
		engine: engines.Engine,
		gui: GuiService,
		input: UserInputService,
		screen: ScreenGui,
		opened: Compose.Value<boolean>,
		find: (string) -> Instance?,
		step: (number) -> (),
		stop: () -> (),
		layout: VerifyRoblox.UiLayoutController?,
		pointerHost: Instance?,
	}
	local setup = require("./native_radial_controls_fixtures").setup
	local pointer = require("./native_radial_controls_fixtures").pointer
	local lift = require("./native_radial_controls_fixtures").lift
	local function nested(): { Radial.RadialItem<string> }
		return {
			action({
				id = "gear",
				label = "Gear",
				children = { action({ id = "tool", label = "Tool", onSelect = function() end }) },
			}),
			action({ id = "wave", label = "Wave", onSelect = function() end }),
		}
	end
	local menuItem: (Radial.RadialItem<string>) -> Radial.RadialItem<string> = typed

	it("the 44 px hit area around the 32 px centre control does what the control does", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::the 44 px hit area around the 32 px centre control does what the control does",
		run = function()
			local world = setup({ items = nested() })
			Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
			Nodes.fire(Nodes.as(world.find("CenterHit"), "TextButton").Activated)
			expect(world.find("wave") ~= nil and world.opened:peek()):toBe(true)
			Nodes.fire(Nodes.as(world.find("CenterHit"), "TextButton").Activated)
			expect((world.opened:peek())):toBe(false)
			world.stop()
		end,
	})

	it("the ring's full-screen panel takes no panel padding, so a themed inset cannot shift the ring", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::the ring's full-screen panel takes no panel padding, so a themed inset cannot shift the ring",
		run = function()
			local world = setup({ items = nested() })
			world.engine.environment.poke(
				assert(world.find("Modal")),
				"AbsoluteSize",
				world.engine.types.Vector2.new(800, 600)
			)
			local panel = Nodes.as(world.find("RadialPanel"), "ScrollingFrame")
			expect((panel:GetAttribute("Presentation"))):toBe("radial")
			expect((panel:HasTag("facet-panel"))):toBe(false)
			world.stop()
		end,
	})

	it("the list fallback heads its opaque panel with the path, clear of the page below", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::the list fallback heads its opaque panel with the path, clear of the page below",
		run = function()
			local world = setup({ items = nested() })
			world.engine.environment.poke(
				assert(world.find("Modal")),
				"AbsoluteSize",
				world.engine.types.Vector2.new(180, 180)
			)
			local preview = Nodes.as(world.find("SelectionPreview"), "TextLabel")
			expect(preview.AnchorPoint):toBe(world.engine.types.Vector2.zero)
			expect(preview.Position.Y.Scale):toBe(0)
			expect(preview.TextXAlignment):toBe(world.engine.types.Enum.TextXAlignment.Left)
			expect((preview:IsDescendantOf(assert(world.find("RadialPanel"))))):toBe(true)
			local panel = Nodes.as(world.find("RadialPanel"), "ScrollingFrame")
			expect(preview.Position.Y.Offset <= panel.Position.Y.Offset):toBe(true)
			expect(panel.BackgroundTransparency):toBe(0)
			expect((panel:HasTag("facet-panel"))):toBe(true)
			world.stop()
		end,
	})

	it("closing a corner ring hands the selection back to its launcher", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::closing a corner ring hands the selection back to its launcher",
		run = function()
			local world = setup({
				isPresented = Compose.cell(false),
				preset = "bottom-left",
				items = nested(),
			}, true)
			local launcher = Nodes.as(world.find("Launcher"), "TextButton")
			world.gui.SelectedObject = launcher

			launcher:GetPropertyChangedSignal("Visible"):Connect(function()
				if not launcher.Visible and world.gui.SelectedObject == launcher then
					world.gui.SelectedObject = nil
				end
			end)
			world.opened:set(true)
			expect(launcher.Visible):toBe(false)
			expect(world.gui.SelectedObject ~= launcher):toBe(true)
			world.opened:set(false)
			world.step(0.5)
			expect((world.find("Center"))):toBeNil()
			expect(world.gui.SelectedObject):toBe(launcher)
			world.stop()
		end,
	})

	it("a corner control grows out of the launcher and back into it, crossfading the glyphs", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::a corner control grows out of the launcher and back into it, crossfading the glyphs",
		run = function()
			local world = setup({
				isPresented = Compose.cell(false),
				preset = "bottom-left",
				items = nested(),
			}, true)
			local V2 = world.engine.types.Vector2
			world.engine.environment.poke(world.screen, "AbsoluteSize", V2.new(640, 480))
			local launcher = Nodes.as(world.find("Launcher"), "TextButton")
			world.engine.environment.poke(launcher, "AbsolutePosition", V2.new(20, 420))
			world.engine.environment.poke(launcher, "AbsoluteSize", V2.new(40, 40))
			world.opened:set(true)
			local function state(): (number?, number?, number?, number?)
				local centre = Nodes.maybe(world.find("Center"), "TextButton")
				if not centre then
					return nil, nil, nil, nil
				end
				local back = Nodes.as(centre:FindFirstChild("LeadingIcon", true), "ImageLabel")
				local own = Nodes.as(centre:FindFirstChild("LauncherIcon", true), "ImageLabel")
				return centre.Size.X.Offset, centre.Size.Y.Offset, 1 - back.ImageTransparency, 1 - own.ImageTransparency
			end
			local w, h, back, own = state()
			expect(w == 40 and h == 40):toBe(true)
			expect(launcher.Visible):toBe(false)
			expect(back == 0 and own == 1):toBe(true)
			local glyph = Nodes.as(
				Nodes.as(world.find("Center"), "TextButton"):FindFirstChild("LauncherIcon", true),
				"ImageLabel"
			)
			expect(glyph.Image):toBe(StandardIcons.CONTENT.more)
			world.step(0.1)
			w, h, back, own = state()
			assert(w and back and own)
			expect(w > 32 and w < 40 and w == h):toBe(true)
			expect(math.abs(back + own - 1) < 0.001 and back > 0 and own > 0):toBe(true)
			world.step(0.3)
			w, h, back, own = state()
			expect(w == 32 and back == 1 and own == 0):toBe(true)
			world.opened:set(false)
			local frames, grew = 0, false
			for _ = 1, 30 do
				world.step(1 / 60)
				local size, _, b, o = state()
				if size == nil then
					break
				end
				assert(b and o)
				frames += 1
				grew = grew or size > 32
				expect(math.abs(b + o - 1) < 0.001):toBe(true)
			end
			expect(frames > 2 and grew):toBe(true)
			expect((world.find("Center"))):toBeNil()
			expect(launcher.Visible):toBe(true)
			world.stop()
		end,
	})

	it("a gamepad replacing a level lands on the new level's first item", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::a gamepad replacing a level lands on the new level's first item",
		run = function()
			local world = setup({ items = nested() })
			world.gui.SelectedObject = Nodes.as(world.find("gear"), "TextButton")
			Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
			expect(world.gui.SelectedObject):toBe(world.find("tool"))
			world.stop()
		end,
	})

	it("names an icon item only while a finger holds it, never on a tap or a level change", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::names an icon item only while a finger holds it, never on a tap or a level change",
		run = function()
			local function leaf(id: string, label: string): Radial.RadialItem<string>
				return {
					id = id,
					slot = "N",
					label = label,
					icon = "flag",
					labelStyle = "icon",
					onSelect = function() end,
				}
			end
			local world = setup({
				distribution = "compass",
				completion = "stay",
				items = {
					leaf("N", "Lantern"),
					menuItem({
						id = "E",
						slot = "E",
						label = "Tools",
						icon = "menu",
						labelStyle = "icon",
						children = typed<<{ Radial.RadialItem<string> }>>({ leaf("stow", "Stow") }),
					}),
				},
			})
			local preview, panel =
				Nodes.as(world.find("SelectionPreview"), "TextLabel"),
				Nodes.as(world.find("RadialPanel"), "ScrollingFrame")
			local north = Nodes.as(world.find("N"), "TextButton")
			local x, y = north.Position.X.Offset, north.Position.Y.Offset
			local tap = pointer(world, x, y)
			Nodes.fire(panel.InputBegan, tap)
			lift(world, tap)
			expect(preview.Text):toBe("")
			local hold = pointer(world, x, y)
			Nodes.fire(panel.InputBegan, hold)
			expect(preview.Text):toBe("")
			world.step(0.5)
			expect(preview.Text):toBe("Lantern")
			lift(world, hold)
			expect(preview.Text):toBe("")
			Nodes.fire(Nodes.as(world.find("E"), "TextButton").Activated)
			expect(world.find("stow") ~= nil):toBe(true)
			expect(preview.Text):toBe("")
			Nodes.fire(Nodes.as(world.find("stow"), "TextButton").MouseEnter)
			expect(preview.Text):toBe("")
			world.stop()
		end,
	})

	it("a submenu's ring unfolds along the ring from the chosen item, not out of the centre", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::a submenu's ring unfolds along the ring from the chosen item, not out of the centre",
		run = function()
			local function leaf(id: string): Radial.RadialItem<string>
				return { id = id, label = id, onSelect = function() end }
			end
			local world = setup({
				distribution = "compass",
				items = {
					menuItem({
						id = "gear",
						slot = "N",
						label = "Gear",
						children = typed<<{ Radial.RadialItem<string> }>>({
							leaf("a"),
							leaf("b"),
							leaf("c"),
							leaf("d"),
						}),
					}),
					menuItem({ id = "E", slot = "E", label = "E", onSelect = function() end }),
				},
			}, true)
			world.step(0.5)
			Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
			world.step(1 / 60)
			local function at(id: string)
				local node = Nodes.as(world.find(id), "TextButton")
				return world.engine.types.Vector2.new(node.Position.X.Offset, node.Position.Y.Offset)
			end
			local early = at("c")
			world.step(0.5)
			local final = { a = at("a"), b = at("b"), c = at("c"), d = at("d") }
			local centre = (final.a + final.b + final.c + final.d) / 4
			local ring = (final.c - centre).Magnitude
			local offset = early - centre
			expect(offset.Magnitude > 0.9 * ring):toBe(true)
			expect(offset.Y < 0):toBe(true)
			expect((final.c - centre).Y > 0):toBe(true)
			world.stop()
		end,
	})

	it("Back folds the submenu into its item and re-opens the parent ring around it", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::Back folds the submenu into its item and re-opens the parent ring around it",
		run = function()
			local function leaf(id: string): Radial.RadialItem<string>
				return { id = id, label = id, onSelect = function() end }
			end
			local function ring()
				return setup({
					distribution = "compass",
					items = {
						menuItem({
							id = "gear",
							slot = "N",
							label = "Gear",
							children = typed<<{ Radial.RadialItem<string> }>>({
								leaf("a"),
								leaf("b"),
								leaf("c"),
								leaf("d"),
							}),
						}),
						menuItem({
							id = "E",
							slot = "E",
							label = "E",
							onSelect = function() end,
						}),
					},
				}, true)
			end
			local world = ring()
			local function at(id: string, other: World?)
				local node = Nodes.as((other or world).find(id), "TextButton")
				return world.engine.types.Vector2.new(node.Position.X.Offset, node.Position.Y.Offset)
			end
			local function reopen(target: World)
				target.opened:set(false)
				target.step(0.5)
				target.opened:set(true)
				target.step(1 / 60)
				return at("E", target)
			end
			world.step(0.5)
			local gear, restE = at("gear"), at("E")
			Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
			world.step(0.5)
			local restC = at("c")
			local nav = world.find("$navigation")
			local centre = Nodes.as(world.find("Center"), "TextButton")
			Nodes.fire(Nodes.as(nav or centre, "TextButton").Activated)
			world.step(1 / 60)
			world.step(1 / 60)
			local child = Nodes.as(world.find("c"), "TextButton")
			expect(child ~= nil):toBe(true)
			expect((at("c") - gear).Magnitude < (restC - gear).Magnitude):toBe(true)
			expect((at("E") - gear).Magnitude < (restE - gear).Magnitude):toBe(true)
			world.step(0.5)
			expect((at("E") - restE).Magnitude < 0.5):toBe(true)
			expect((world.find("c"))):toBeNil()
			local plain = ring()
			plain.step(0.5)
			expect((reopen(world) - reopen(plain)).Magnitude < 0.5):toBe(true)
			plain.stop()
			world.stop()
		end,
	})

	it("Back re-opens the parent around the item's current place after the ring re-lays out", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::Back re-opens the parent around the item's current place after the ring re-lays out",
		run = function()
			local function leaf(id: string): Radial.RadialItem<string>
				return { id = id, label = id, onSelect = function() end }
			end
			local gear: Radial.RadialItem<string> = { id = "gear", label = "Gear", children = { leaf("x"), leaf("y") } }
			local children: { Radial.RadialItem<string> } = { leaf("a"), gear }
			local items = Compose.cell(children)
			local world = setup({ distribution = "even", items = items }, true)
			local function at(id: string)
				local node = Nodes.as(world.find(id), "TextButton")
				return world.engine.types.Vector2.new(node.Position.X.Offset, node.Position.Y.Offset)
			end
			world.step(0.5)
			local before = at("gear")
			Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
			world.step(0.5)
			items:set({ leaf("a"), gear, leaf("c"), leaf("d") })
			world.step(0.2)
			local nav = world.find("$navigation")
			local centre = Nodes.as(world.find("Center"), "TextButton")
			Nodes.fire(Nodes.as(nav or centre, "TextButton").Activated)
			world.step(1 / 60)
			local early = at("a")
			world.step(0.5)
			local after = at("gear")
			expect((after - before).Magnitude > 20):toBe(true)
			expect((early - after).Magnitude < (early - before).Magnitude):toBe(true)
			world.stop()
		end,
	})

	it("a long press names an item without acting; the release does nothing and a second tap acts", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::a long press names an item without acting; the release does nothing and a second tap acts",
		run = function()
			local picked = 0
			local world = setup({
				distribution = "compass",
				completion = "stay",
				items = {
					menuItem({
						id = "N",
						slot = "N",
						label = "Lantern",
						icon = "flag",
						labelStyle = "icon",
						onSelect = function()
							picked += 1
						end,
					}),
				},
			})
			local preview, panel, north =
				Nodes.as(world.find("SelectionPreview"), "TextLabel"),
				Nodes.as(world.find("RadialPanel"), "ScrollingFrame"),
				Nodes.as(world.find("N"), "TextButton")
			local x, y = north.Position.X.Offset, north.Position.Y.Offset
			local hold = pointer(world, x, y)
			Nodes.fire(north.InputBegan, hold)
			world.step(0.5)
			expect(preview.Text):toBe("Lantern")
			hold.UserInputState = world.engine.types.Enum.UserInputState.End
			lift(world, hold)
			Nodes.fire(north.Activated, hold)
			expect(picked):toBe(0)
			local tap = pointer(world, x, y)
			Nodes.fire(north.InputBegan, tap)
			tap.UserInputState = world.engine.types.Enum.UserInputState.End
			lift(world, tap)
			Nodes.fire(north.Activated, tap)
			expect(picked):toBe(1)
			local slide = pointer(world, x, y)
			Nodes.fire(panel.InputBegan, slide)
			slide.Position = world.engine.types.Vector3.new(x + 30, y, 0)
			slide.Position = world.engine.types.Vector3.new(x, y, 0)
			world.step(0.5)
			slide.UserInputState = world.engine.types.Enum.UserInputState.End
			lift(world, slide)
			expect(picked):toBe(2)
			world.stop()
		end,
	})
end
