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
	local RadialProps = require("../src/ui/radial_props")
	local pointerInput = require("./lib/pointer_input")
	type Item = Radial.RadialItem<string>
	local action = require("./native_radial_controls_fixtures").action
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

	it("a mouse press follows the pointer through FacetPointer and picks where it is released", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::a mouse press follows the pointer through FacetPointer and picks where it is released",
		run = function()
			local picks = {}
			local function item(slot: Radial.CompassSlot): Radial.RadialItem<string>
				return action({
					id = slot,
					slot = slot,
					label = slot,
					icon = "flag",
					labelStyle = "icon",
					onSelect = function()
						table.insert(picks, slot)
					end,
				})
			end
			local spec: RadialProps.RadialMenuSpec<string> = {
				distribution = "compass",
				completion = "stay",
				items = { item("N"), item("E") },
			}
			local world = setup(spec, nil, nil, nil, nil, true)
			local root = assert(world.pointerHost)
			local E, V2, V3 = world.engine.types.Enum, world.engine.types.Vector2, world.engine.types.Vector3
			local panel, north, east =
				Nodes.as(world.find("RadialPanel"), "ScrollingFrame"),
				Nodes.as(world.find("N"), "TextButton"),
				Nodes.as(world.find("E"), "TextButton")
			local n = V2.new(north.Position.X.Offset, north.Position.Y.Offset)
			local e = V2.new(east.Position.X.Offset, east.Position.Y.Offset)
			local press = pointerInput.object(world.engine, {
				UserInputType = E.UserInputType.MouseButton1,
				Position = V3.new(n.X, n.Y, 0),
			})
			Nodes.fire(panel.InputBegan, press)
			pointerInput.mouse(root, e)
			expect(`{east:HasTag("facet-radial-candidate")} {north:HasTag("facet-radial-candidate")}`):toBe(
				"true false"
			)
			press.Position = V3.new(e.X, e.Y, 0)
			press.UserInputState = E.UserInputState.End
			expect((table.concat(picks, ","))):toBe("E")
			press.Position = V3.new(n.X, n.Y, 0)
			press.UserInputState = E.UserInputState.Begin
			pointerInput.mouse(root, n)
			Nodes.fire(panel.InputBegan, press)
			press.UserInputState = E.UserInputState.End
			expect((table.concat(picks, ","))):toBe("E,N")
			world.stop()
		end,
	})

	it("where FacetPointer is inert the input service, or without one the panel, aims and releases", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::where FacetPointer is inert the input service, or without one the panel, aims and releases",
		run = function()
			for _, host in { "plugin", "bare" } do
				local picks = {}
				local function item(slot: Radial.CompassSlot): Radial.RadialItem<string>
					return action({
						id = slot,
						slot = slot,
						label = slot,
						icon = "flag",
						labelStyle = "icon",
						onSelect = function()
							table.insert(picks, slot)
						end,
					})
				end
				local spec: RadialProps.RadialMenuSpec<string> = {
					distribution = "compass",
					completion = "stay",
					items = { item("N"), item("E") },
				}
				local world = setup(spec, nil, nil, nil, nil, nil, host == "plugin", host == "bare")
				local E, V3 = world.engine.types.Enum, world.engine.types.Vector3
				local panel, north, east =
					Nodes.as(world.find("RadialPanel"), "ScrollingFrame"),
					Nodes.as(world.find("N"), "TextButton"),
					Nodes.as(world.find("E"), "TextButton")
				local n = V3.new(north.Position.X.Offset, north.Position.Y.Offset, 0)
				local e = V3.new(east.Position.X.Offset, east.Position.Y.Offset, 0)
				local press =
					pointerInput.object(world.engine, { UserInputType = E.UserInputType.MouseButton1, Position = n })
				Nodes.fire(panel.InputBegan, press)
				local movement =
					pointerInput.object(world.engine, { UserInputType = E.UserInputType.MouseMovement, Position = e })
				if host == "plugin" then
					Nodes.fire(world.input.InputChanged, movement, false)
				else
					Nodes.fire(panel.InputChanged, movement)
				end
				expect(`{host} {east:HasTag("facet-radial-candidate")} {north:HasTag("facet-radial-candidate")}`):toBe(
					`{host} true false`
				)
				press.Position = e
				if host == "bare" then
					Nodes.fire(panel.InputEnded, press)
					expect(`{host} {table.concat(picks, ",")}`):toBe(`{host} E`)
				end
				press.UserInputState = E.UserInputState.End
				expect(`{host} {table.concat(picks, ",")}`):toBe(`{host} E`)
				world.stop()
			end
		end,
	})

	it("a hold that then slides to another item picks the item under the finger on release", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::a hold that then slides to another item picks the item under the finger on release",
		run = function()
			local picks = {}
			local function item(id: Radial.CompassSlot): Radial.RadialItem<string>
				return {
					id = id,
					slot = id,
					label = id,
					icon = "flag",
					labelStyle = "icon",
					onSelect = function()
						table.insert(picks, id)
					end,
				}
			end
			local world = setup({
				distribution = "compass",
				completion = "stay",
				items = { item("N"), item("E") },
			})
			local panel, north, east =
				Nodes.as(world.find("RadialPanel"), "ScrollingFrame"),
				Nodes.as(world.find("N"), "TextButton"),
				Nodes.as(world.find("E"), "TextButton")
			local hold = pointer(world, north.Position.X.Offset, north.Position.Y.Offset)
			Nodes.fire(panel.InputBegan, hold)
			world.step(0.5)
			hold.Position = world.engine.types.Vector3.new(east.Position.X.Offset, east.Position.Y.Offset, 0)
			hold.UserInputState = world.engine.types.Enum.UserInputState.End
			lift(world, hold)
			expect((table.concat(picks, ","))):toBe("E")
			world.stop()
		end,
	})

	it("keeps a held item's name on the screen beside a ring near the edge of a phone", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::keeps a held item's name on the screen beside a ring near the edge of a phone",
		run = function()
			local world = setup({
				distribution = "compass",
				completion = "stay",
				items = {
					menuItem({
						id = "E",
						slot = "E",
						label = "Lantern",
						icon = "flag",
						labelStyle = "icon",
						onSelect = function() end,
					}),
				},
			})
			world.engine.environment.poke(
				assert(world.find("Modal")),
				"AbsoluteSize",
				world.engine.types.Vector2.new(390, 760)
			)
			local preview, east =
				Nodes.as(world.find("SelectionPreview"), "TextLabel"), Nodes.as(world.find("E"), "TextButton")
			local hold = pointer(world, east.Position.X.Offset, east.Position.Y.Offset)
			Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, hold)
			world.step(0.5)
			expect(preview.Text):toBe("Lantern")
			local width = Nodes.as(world.find("SelectionPlate"), "Frame").Size.X.Offset
			local left = preview.Position.X.Offset - preview.AnchorPoint.X * width
			expect(left >= 8 and left + width <= 382):toBe(true)
			lift(world, hold)
			world.stop()
		end,
	})

	it("keeps a nested level on the ring by replacing its parent before it falls back to a list", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::keeps a nested level on the ring by replacing its parent before it falls back to a list",
		run = function()
			local function leaf(id: string): Radial.RadialItem<string>
				return {
					id = id,
					label = id,
					icon = "flag",
					labelStyle = "icon",
					onSelect = function() end,
				}
			end
			local world = setup({
				items = {
					leaf("a"),
					leaf("b"),
					leaf("c"),
					menuItem({
						id = "gear",
						label = "Gear",
						icon = "menu",
						labelStyle = "icon",
						children = typed<<{ Radial.RadialItem<string> }>>({
							menuItem({
								id = "tools",
								label = "Tools",
								navigation = "expand",
								expansion = "fan",
								children = typed<<{ Radial.RadialItem<string> }>>({ leaf("x"), leaf("y"), leaf("z") }),
							}),
							menuItem({
								id = "wear",
								label = "Wear",
								children = typed<<{ Radial.RadialItem<string> }>>({ leaf("w") }),
							}),
						}),
					}),
				},
			})
			world.engine.environment.poke(
				assert(world.find("Modal")),
				"AbsoluteSize",
				world.engine.types.Vector2.new(360, 240)
			)
			Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
			Nodes.fire(Nodes.as(world.find("tools"), "TextButton").Activated)
			expect((Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation"))):toBe("radial")
			expect(world.find("x") ~= nil):toBe(true)
			world.stop()
		end,
	})

	it("fits an anchored ring inside the page space that holds its anchor, down to the touch floor", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::fits an anchored ring inside the page space that holds its anchor, down to the touch floor",
		run = function()
			local function leaf(id: string): Item
				return action({
					id = id,
					label = id,
					icon = "flag",
					labelStyle = "icon",
					onSelect = function() end,
				})
			end
			local madeScene: Frame?, madeAnchor: Frame? = nil, nil
			local world = setup(function(engine)
				local scene: Frame, anchor: Frame = engine.new("Frame"), engine.new("Frame")
				anchor.Parent = scene
				madeScene, madeAnchor = scene, anchor
				return {
					anchor = anchor,
					clearance = 82,
					ringWidth = "narrow",
					center = "empty",
					contentFit = "none",
					items = {
						leaf("wave"),
						leaf("look"),
						action({
							id = "gear",
							label = "Gear",
							icon = "menu",
							labelStyle = "icon",
							navigation = "replace",
							children = {
								action({
									id = "tools",
									label = "Tools",
									icon = "edit",
									labelStyle = "icon",
									navigation = "expand",
									expansion = "fan",
									children = { leaf("x"), leaf("y"), leaf("z") },
								}),
								leaf("wear"),
							},
						}),
					},
				}
			end)
			local scene, anchor = assert(madeScene), assert(madeAnchor)
			local V2 = world.engine.types.Vector2
			world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(390, 760))
			world.engine.environment.poke(VerifyRoblox.assertInstance(scene), "AbsolutePosition", V2.new(16, 200))
			world.engine.environment.poke(VerifyRoblox.assertInstance(scene), "AbsoluteSize", V2.new(358, 260))
			world.engine.environment.poke(VerifyRoblox.assertInstance(anchor), "AbsolutePosition", V2.new(157, 275))
			world.engine.environment.poke(VerifyRoblox.assertInstance(anchor), "AbsoluteSize", V2.new(76, 110))
			Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
			Nodes.fire(Nodes.as(world.find("tools"), "TextButton").Activated)
			expect((Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation"))):toBe("radial")
			local painted = 0
			for _, node in world.screen:GetDescendants() do
				if
					node.Name == "Paint"
					and Nodes.as(node, "Frame").Visible
					and Nodes.as(Nodes.as(Nodes.as(node, "Frame").Parent, "Frame").Parent, "Frame").Interactable
				then
					painted += 1
					local x, y = Nodes.as(node, "Frame").Position.X.Offset, Nodes.as(node, "Frame").Position.Y.Offset
					expect(x >= 16 and x + Nodes.as(node, "Frame").Size.X.Offset <= 374):toBe(true)
					expect(y >= 200 and y + Nodes.as(node, "Frame").Size.Y.Offset <= 460):toBe(true)
				end
			end
			expect(painted):toBe(4)
			world.stop()
		end,
	})

	it("shows an item's icon instead of a word that is wider than its fitted slot", {
		id = "native_radial_controls::RadialMenu centre and corner controls (restored from 0.11)::shows an item's icon instead of a word that is wider than its fitted slot",
		run = function()
			local world = setup({
				items = {
					menuItem({
						id = "lantern",
						label = "Lantern",
						compactLabel = { icon = "increment" },
						onSelect = function() end,
					}),
					menuItem({
						id = "stow",
						label = "Stow",
						icon = "flag",
						onSelect = function() end,
					}),
					menuItem({ id = "go", label = "Go", onSelect = function() end }),
				},
			})
			local V2 = world.engine.types.Vector2
			world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(390, 760))
			local function title(id: string)
				local button = Nodes.as(world.find(id), "TextButton")
				return button:FindFirstChild("Title", true) or button
			end
			for _, id in { "lantern", "stow", "go" } do
				world.engine.environment.poke(title(id), "TextBounds", V2.new(400, 16))
			end
			expect(Nodes.as(title("lantern"), "TextLabel").Text):toBe("")
			expect(
				Nodes.as(
					Nodes.as(world.find("lantern"), "TextButton"):FindFirstChild("LeadingIcon", true),
					"ImageLabel"
				).Visible
			):toBe(true)
			expect(Nodes.as(title("stow"), "TextLabel").Text):toBe("")
			expect(Nodes.as(title("go"), "TextButton").Text):toBe("Go")
			world.stop()
		end,
	})
end
