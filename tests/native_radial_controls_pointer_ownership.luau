--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local Radial = require("../src/ui/radial_types")
	local Compose = require("../src/vendor/compose/src/core")
	local engines = require("./lib/native_engine")
	local setup = require("./native_radial_controls_fixtures").setup
	local foundationEnded = require("./native_radial_controls_fixtures").foundationEnded
	local compass = require("./native_radial_controls_fixtures").compass
	local pointer = require("./native_radial_controls_fixtures").pointer
	local lift = require("./native_radial_controls_fixtures").lift
	local menuItem: (Radial.RadialItem<string>) -> Radial.RadialItem<string> = typed

	it("NRAD-2 ignores foreign touch release and cancels captured touch", {
		id = "native_radial_controls::native radial interaction policies::NRAD-2 ignores foreign touch release and cancels captured touch",
		run = function()
			local count = 0
			local world = setup({
				distribution = "compass",
				items = compass(function()
					count += 1
				end),
			})
			local panel, touch = Nodes.as(world.find("RadialPanel"), "ScrollingFrame"), pointer(world, 320, 110)
			Nodes.fire(panel.InputBegan, touch)
			lift(world, pointer(world, 320, 110))
			expect(count):toBe(0)
			touch.UserInputState = world.engine.types.Enum.UserInputState.Cancel
			lift(world, touch)
			expect(count):toBe(0)
			world.stop()
		end,
	})

	it("NRAD-3 suppresses the native activation echo after gesture commit", {
		id = "native_radial_controls::native radial interaction policies::NRAD-3 suppresses the native activation echo after gesture commit",
		run = function()
			local count = 0
			local world = setup({
				distribution = "compass",
				items = compass(function()
					count += 1
				end),
			})
			local touch = pointer(world, 320, 110)
			Nodes.fire(Nodes.as(world.find("N"), "TextButton").InputBegan, touch)
			lift(world, touch)
			Nodes.fire(Nodes.as(world.find("N"), "TextButton").Activated, touch)
			expect(count):toBe(1)
			Nodes.fire(Nodes.as(world.find("N"), "TextButton").InputBegan, touch)
			lift(world, touch)
			expect(count):toBe(2)
			world.stop()
		end,
	})

	it("NRAD-4 direction gestures work outside paint while bounded gestures cancel", {
		id = "native_radial_controls::native radial interaction policies::NRAD-4 direction gestures work outside paint while bounded gestures cancel",
		run = function()
			for _, mode in typed<<{ "bounded" | "direction" }>>({ "direction", "bounded" }) do
				local count = 0
				local world = setup({
					distribution = "compass",
					gestureSelection = mode,
					items = compass(function()
						count += 1
					end),
				})
				local touch = pointer(world, 320, 110)
				Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, touch)
				touch.Position = world.engine.types.Vector3.new(320, -600, 0)
				lift(world, touch)
				expect(count):toBe(if mode == "direction" then 1 else 0)
				world.stop()
			end
		end,
	})

	it("NRAD-5 freezes idle-follow anchor during capture then resumes", {
		id = "native_radial_controls::native radial interaction policies::NRAD-5 freezes idle-follow anchor during capture then resumes",
		run = function()
			local start: Radial.Anchor = { x = 320, y = 240 }
			local anchor = Compose.cell(start)
			local world = setup({ anchor = anchor, distribution = "compass", items = compass(function() end) })
			local north = Nodes.as(world.find("N"), "TextButton").Position
			local touch = pointer(world, north.X.Offset, north.Y.Offset)
			Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, touch)
			anchor:set({ x = 400, y = 240 })
			expect(Nodes.as(world.find("N"), "TextButton").Position.X.Offset):toBe(320)
			lift(world, touch)
			expect(Nodes.as(world.find("N"), "TextButton").Position.X.Offset):toBe(400)
			anchor:set({ x = 400, y = 240, visible = false })
			expect((world.opened:peek())):toBe(false)
			world.stop()
		end,
	})

	it("reopened idle-follow ring freezes its current anchor for touch", {
		id = "native_radial_controls::native radial interaction policies::reopened idle-follow ring freezes its current anchor for touch",
		run = function()
			local anchor = Compose.cell<<Radial.Anchor>>({ x = 320, y = 240 })
			local selected = ""
			local world = setup({
				anchor = anchor,
				distribution = "compass",
				items = compass(function(value)
					selected = value
				end),
			})
			for _, x in { 400, 260 } do
				world.opened:set(false)
				anchor:set({ x = x, y = 240 })
				world.opened:set(true)
				local north = Nodes.as(world.find("N"), "TextButton")
				local position = north.Position
				expect(position.X.Offset):toBe(x)
				local touch = pointer(world, position.X.Offset, position.Y.Offset)
				Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, touch)
				expect(north.Position.X.Offset):toBe(x)
				anchor:set({ x = x + 20, y = 240 })
				expect(north.Position.X.Offset):toBe(x)
				lift(world, touch)
				expect(selected):toBe("N")
				expect(north.Position.X.Offset):toBe(x + 20)
				selected = ""
			end
			world.stop()
		end,
	})

	it("NRAD-6 adapts into native scrolling list without losing a branch", {
		id = "native_radial_controls::native radial interaction policies::NRAD-6 adapts into native scrolling list without losing a branch",
		run = function()
			local count = 0
			local world = setup({
				items = {
					menuItem({
						id = "Branch",
						label = "Branch",
						children = typed<<{ Radial.RadialItem<string> }>>({
							{
								id = "Child",
								label = "Child",
								onSelect = function()
									count += 1
								end,
							},
						}),
					}),
				},
			})
			Nodes.fire(Nodes.as(world.find("Branch"), "TextButton").Activated)
			world.engine.environment.poke(
				assert(world.find("Modal")),
				"AbsoluteSize",
				world.engine.types.Vector2.new(180, 180)
			)
			local panel = Nodes.as(world.find("RadialPanel"), "ScrollingFrame")
			expect((panel:GetAttribute("Presentation"))):toBe("list")
			expect(panel.ScrollingEnabled):toBe(true)
			expect(panel:FindFirstChildWhichIsA("UIListLayout") ~= nil):toBe(true)
			expect(Nodes.as(world.find("Child"), "TextButton").Size.Y.Offset):toBe(44)

			expect(Nodes.as(world.find("SelectionPreview"), "TextLabel").Text):toBe("Branch")
			Nodes.fire(Nodes.as(world.find("Child"), "TextButton").Activated)
			expect(count):toBe(1)
			world.stop()
		end,
	})

	it("list fallback bounds short commands and grows for measured labels within narrow room", {
		id = "native_radial_controls::native radial interaction policies::list fallback bounds short commands and grows for measured labels within narrow room",
		run = function()
			local selected = ""
			local world = setup({
				anchor = { x = 80, y = 60 },
				clearance = 160,
				label = "Crew commands: inspect the route, confirm the crossing and wait for the rest of the team before moving",
				items = compass(function(id)
					selected = id
				end),
			})
			local V2 = world.engine.types.Vector2
			world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(1600, 300))
			local panel = Nodes.as(world.find("RadialPanel"), "ScrollingFrame")
			expect(panel:GetAttribute("Presentation")):toBe("list")
			expect(panel.Size.X.Scale):toBe(0)
			expect(panel.Size.X.Offset < 800):toBe(true)
			expect(panel.Position.X.Offset + panel.Size.X.Offset / 2):toBe(0)
			expect(panel.ScrollingEnabled):toBe(true)
			local title = Nodes.as(world.find("SelectionPreview"), "TextLabel")
			expect(title.AnchorPoint.Y):toBe(0)
			expect(title.Position.Y.Offset >= 0):toBe(true)
			expect(title.Parent):toBe(world.find("ListHeader"))
			world.engine.environment.poke(title, "AbsoluteSize", V2.new(312, 96))
			expect(Nodes.as(world.find("ListHeader"), "Frame").Size.Y.Offset):toBe(104)
			expect(panel.Position.Y.Offset):toBe(16)
			expect(panel.Size.Y.Offset):toBe(268)
			world.engine.environment.poke(title, "AbsoluteSize", V2.new(312, 59.6))
			expect(Nodes.as(world.find("ListHeader"), "Frame").Size.Y.Offset):toBe(68)
			expect(panel.Size.Y.Offset):toBe(268)
			world.engine.environment.poke(title, "AbsoluteSize", V2.new(312, 24))
			expect(Nodes.as(world.find("ListHeader"), "Frame").Size.Y.Offset):toBe(44)
			expect(panel.Size.Y.Offset):toBe(252)
			local previous = panel.Size.X.Offset
			local measure =
				Nodes.as(Nodes.as(world.find("N"), "TextButton"):FindFirstChild("CaptionMeasure", true), "TextLabel")
			world.engine.environment.poke(measure, "TextBounds", V2.new(620, 20))
			expect(panel.Size.X.Offset > previous):toBe(true)
			expect(panel.Size.X.Offset >= 620):toBe(true)
			world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(240, 300))
			expect(panel.Size.X.Offset <= 208):toBe(true)
			expect(Nodes.as(world.find("SelectionPreview"), "TextLabel").Size.X.Offset < panel.Size.X.Offset):toBe(true)
			Nodes.fire(Nodes.as(world.find("N"), "TextButton").Activated)
			expect(selected):toBe("N")
			expect(world.opened:peek()):toBe(true)
			Nodes.fire(Nodes.as(world.find("CenterHit"), "TextButton").Activated)
			expect(world.opened:peek()):toBe(false)
			world.stop()
		end,
	})

	it("fits a landscape fallback around its header and options", {
		id = "native_radial_controls::native radial interaction policies::fits a landscape fallback around its header and options",
		run = function()
			local roots: { VerifyRoblox.Instance } = {}
			local world = setup({ label = "Tools", clearance = 200, items = compass(function() end) }, false, nil, {
				layout = {
					roots = function()
						return roots
					end,
					viewport = function()
						return { X = 844, Y = 390 }
					end,
				},
			})
			table.insert(roots, VerifyRoblox.assertInstance(world.screen))
			local layout = assert(world.layout)
			for _ = 1, 3 do
				layout.step()
			end
			local panel, title, close, last =
				Nodes.as(world.find("RadialPanel"), "ScrollingFrame"),
				Nodes.as(world.find("SelectionPreview"), "TextLabel"),
				Nodes.as(world.find("CenterHit"), "TextButton"),
				Nodes.as(world.find("W"), "TextButton")
			expect(panel:GetAttribute("Presentation")):toBe("list")
			expect(title.Text):toBe("Tools")
			local shown: { GuiObject } = { title, close, last }
			for _, child in shown do
				expect(child:IsDescendantOf(panel)):toBe(true)
				expect(child.AbsoluteSize.X > 0 and child.AbsoluteSize.Y > 0):toBe(true)
				expect(child.AbsolutePosition.X >= panel.AbsolutePosition.X):toBe(true)
				expect(child.AbsolutePosition.Y >= panel.AbsolutePosition.Y):toBe(true)
				expect(
					child.AbsolutePosition.X + child.AbsoluteSize.X
						<= panel.AbsolutePosition.X + panel.AbsoluteSize.X + 0.1
				):toBe(true)
				expect(
					child.AbsolutePosition.Y + child.AbsoluteSize.Y
						<= panel.AbsolutePosition.Y + panel.AbsoluteSize.Y + 0.1
				):toBe(true)
			end
			expect(title.AbsolutePosition.X + title.AbsoluteSize.X <= close.AbsolutePosition.X):toBe(true)
			expect(last.AbsolutePosition.Y + last.AbsoluteSize.Y + 8):toBeFloat32(
				panel.AbsolutePosition.Y + panel.AbsoluteSize.Y
			)
			world.stop()
		end,
	})

	it("NRAD-7 state items stay open and completion precedes callbacks", {
		id = "native_radial_controls::native radial interaction policies::NRAD-7 state items stay open and completion precedes callbacks",
		run = function()
			local checked, selected, count, during = Compose.cell(false), Compose.cell("a"), 0, nil
			local opened = Compose.cell(true)
			local world = setup({
				isPresented = opened,
				items = {
					menuItem({ id = "Check", label = "Check", checked = checked }),
					menuItem({
						id = "Radio",
						label = "Radio",
						selected = selected,
						value = "b",
						onChange = function()
							count += 1
						end,
					}),
					menuItem({
						id = "Done",
						label = "Done",
						onSelect = function()
							during = opened:peek()
						end,
					}),
				},
			})
			Nodes.fire(Nodes.as(world.find("Check"), "TextButton").Activated)
			expect((checked:peek())):toBe(true)
			expect((opened:peek())):toBe(true)
			Nodes.fire(Nodes.as(world.find("Radio"), "TextButton").Activated)
			Nodes.fire(Nodes.as(world.find("Radio"), "TextButton").Activated)
			expect(count):toBe(1)
			Nodes.fire(Nodes.as(world.find("Done"), "TextButton").Activated)
			expect(during):toBe(false)
			world.stop()
		end,
	})

	it("NRAD-8 nested expansion preserves parents and completion back returns", {
		id = "native_radial_controls::native radial interaction policies::NRAD-8 nested expansion preserves parents and completion back returns",
		run = function()
			local world = setup({
				navigation = "replace",
				gestureSelection = "direction",
				items = {
					menuItem({
						id = "Branch",
						label = "Branch",
						navigation = "expand",
						expansion = "fan",
						children = typed<<{ Radial.RadialItem<string> }>>({
							{ id = "Child", label = "Child", completion = "back" },
						}),
					}),
				},
			})
			Nodes.fire(Nodes.as(world.find("Branch"), "TextButton").Activated)
			expect(world.find("Branch") ~= nil):toBe(true)
			expect(world.find("Child") ~= nil):toBe(true)
			Nodes.fire(Nodes.as(world.find("Child"), "TextButton").Activated)
			expect(world.find("Branch") ~= nil):toBe(true)
			expect((world.find("Child"))):toBe(nil)
			world.stop()
		end,
	})

	it("NRAD-9 Compose exit presence releases native ownership after animation", {
		id = "native_radial_controls::native radial interaction policies::NRAD-9 Compose exit presence releases native ownership after animation",
		run = function()
			local world = setup({ items = compass(function() end) }, true)
			world.step(0.3)
			local panel = Nodes.as(world.find("RadialPanel"), "ScrollingFrame")
			local modal = Nodes.as(world.find("Modal"), "Frame")
			world.opened:set(false)
			expect((world.find("RadialPanel"))):toBe(panel)
			expect(panel.Interactable):toBe(false)
			world.step(0.3)
			expect((world.find("RadialPanel"))):toBe(nil)
			expect(world.engine.environment.isAlive(modal)):toBe(false)
			expect(panel.Parent):toBe(nil)
			world.opened:set(true)
			expect(world.find("RadialPanel")):toBe(panel)
			world.stop()
			expect(world.engine.environment.isAlive(panel)):toBe(false)
		end,
	})

	it("opening and closing without a press sets up no pointer input; a press follows and lets go", {
		id = "native_radial_controls::native radial interaction policies::opening and closing without a press sets up no pointer input; a press follows and lets go",
		run = function()
			local count = 0
			local world = setup({
				isPresented = Compose.cell(false),
				items = compass(function()
					count += 1
				end),
			})
			local made: { Instance } = {}
			local watching = world.engine.environment.onCreate(function(node)
				if typeof(node) == "Instance" and node:IsA("InputContext") then
					table.insert(made, node)
				end
			end)
			local function pointerContexts(): number
				local total = 0
				for _, node in made do
					if node.Name == "FacetPointer" then
						total += 1
					end
				end
				return total
			end
			local function uis(): number
				return engines.connections(world.input.InputBegan)
					+ engines.connections(world.input.InputChanged)
					+ engines.connections(world.input.InputEnded)
			end
			local closed = uis()
			for _ = 1, 3 do
				world.opened:set(true)
				world.step(1 / 60)
				world.opened:set(false)
				world.step(1 / 60)
			end
			expect(`{pointerContexts()} {uis()}`):toBe(`0 {closed}`)
			world.opened:set(true)
			local north = Nodes.as(world.find("N"), "TextButton")
			local touch = pointer(world, north.Position.X.Offset, north.Position.Y.Offset)
			Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, touch)
			expect(engines.connections(touch:GetPropertyChangedSignal("UserInputState")) > 0):toBe(true)
			lift(world, touch)
			expect((engines.connections(touch:GetPropertyChangedSignal("UserInputState")))):toBe(0)
			expect(`{pointerContexts()} {count}`):toBe("0 1")
			world.opened:set(false)
			world.step(1 / 60)
			expect((uis())):toBe(closed)
			watching:Disconnect()
			world.stop()
		end,
	})

	it("NRAD-10 reduced motion closes immediately and releases listeners", {
		id = "native_radial_controls::native radial interaction policies::NRAD-10 reduced motion closes immediately and releases listeners",
		run = function()
			local count = 0
			local world = setup({
				items = compass(function()
					count += 1
				end),
				isPresented = Compose.cell(false),
			})
			local closed = engines.connections(world.input.InputEnded)
			expect(closed):toBe(foundationEnded())
			world.opened:set(true)
			local north = Nodes.as(world.find("N"), "TextButton")
			local touch = pointer(world, north.Position.X.Offset, north.Position.Y.Offset)
			local function following(): number
				return engines.connections(touch:GetPropertyChangedSignal("Position"))
					+ engines.connections(touch:GetPropertyChangedSignal("UserInputState"))
			end
			Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, touch)
			expect(following() > 0):toBe(true)
			world.opened:set(false)
			expect((world.find("RadialPanel"))):toBe(nil)
			expect((following())):toBe(0)
			touch.Position = world.engine.types.Vector3.new(north.Position.X.Offset + 4, north.Position.Y.Offset, 0)
			lift(world, touch)
			expect(count):toBe(0)
			expect((engines.connections(world.input.InputEnded))):toBe(closed)
			world.stop()
			expect((engines.connections(world.input.InputEnded))):toBe(0)
		end,
	})
end
