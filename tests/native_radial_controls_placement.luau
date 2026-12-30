--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Shared = require("../src/ui/types")
	local Radial = require("../src/ui/radial_types")
	local Compose = require("../src/vendor/compose/src/core")
	local engines = require("./lib/native_engine")
	type Item = Radial.RadialItem<string>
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
	local menuItem: (Radial.RadialItem<string>) -> Radial.RadialItem<string> = typed

	describe("RadialMenu navigation placement (restored from 0.11)", function()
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
		local function visibleCenter(world: World)
			local centre = Nodes.as(world.find("Center"), "TextButton")
			return if centre and centre.Visible then centre else nil
		end

		it("a back centre uses only the centre control, which goes back and closes at the root", {
			id = "native_radial_controls::RadialMenu navigation placement (restored from 0.11)::a back centre uses only the centre control, which goes back and closes at the root",
			run = function()
				local world = setup({ items = nested() })
				expect((world.find("$navigation"))):toBeNil()
				local centre = Nodes.as(visibleCenter(world), "TextButton")
				expect((centre:GetAttribute("label"))):toBe("Close")
				Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
				expect((Nodes.as(visibleCenter(world), "TextButton"):GetAttribute("label"))):toBe("Back")
				Nodes.fire(Nodes.as(visibleCenter(world), "TextButton").Activated)
				expect(world.find("wave") ~= nil):toBe(true)
				expect((world.opened:peek())):toBe(true)
				Nodes.fire(Nodes.as(visibleCenter(world), "TextButton").Activated)
				expect((world.opened:peek())):toBe(false)
				world.stop()
			end,
		})

		it("a full compass with an empty centre uses the external control at the centre", {
			id = "native_radial_controls::RadialMenu navigation placement (restored from 0.11)::a full compass with an empty centre uses the external control at the centre",
			run = function()
				local items: { Item } = {}
				local slots: { Radial.CompassSlot } = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
				for _, slot in slots do
					table.insert(items, action({ id = slot, slot = slot, label = slot, onSelect = function() end }))
				end
				local world = setup({ center = "empty", distribution = "compass", items = items })
				expect((world.find("$navigation"))):toBeNil()
				local centre = Nodes.as(visibleCenter(world), "TextButton")
				expect(centre ~= nil):toBe(true)
				expect(centre.Position.X.Offset):toBe(320)
				expect((centre:GetAttribute("label"))):toBe("Close")
				Nodes.fire(centre.Activated)
				expect((world.opened:peek())):toBe(false)
				world.stop()
			end,
		})

		it("a corner ring puts Back/Close on the corner whatever the centre, and never on the ring", {
			id = "native_radial_controls::RadialMenu navigation placement (restored from 0.11)::a corner ring puts Back/Close on the corner whatever the centre, and never on the ring",
			run = function()
				for _, center in { "back", "root", "close", "empty", "content" } do
					local world = setup({
						isPresented = Compose.cell(false),
						preset = "bottom-left",
						center = center,
						centerLabel = "Home base",
						items = nested(),
					})
					local V2 = world.engine.types.Vector2
					local launcher = Nodes.as(world.find("Launcher"), "TextButton")
					world.engine.environment.poke(launcher, "AbsolutePosition", V2.new(20, 420))
					world.engine.environment.poke(launcher, "AbsoluteSize", V2.new(40, 40))
					world.opened:set(true)
					expect((world.find("$navigation"))):toBeNil()
					local centre = Nodes.as(visibleCenter(world), "TextButton")
					expect(`{center}: {centre.Position.X.Offset},{centre.Position.Y.Offset}`):toBe(`{center}: 40,440`)
					expect(`{center}: {centre:GetAttribute("label")}`):toBe(`{center}: Close`)
					Nodes.fire(Nodes.as(world.find("gear"), "TextButton").Activated)
					expect(`{center}: {Nodes.as(visibleCenter(world), "TextButton"):GetAttribute("label")}`):toBe(
						`{center}: Back`
					)
					Nodes.fire(Nodes.as(visibleCenter(world), "TextButton").Activated)
					expect(`{center}: {world.find("wave") ~= nil and world.opened:peek()}`):toBe(`{center}: true`)
					Nodes.fire(Nodes.as(visibleCenter(world), "TextButton").Activated)
					expect(`{center}: {world.opened:peek()}`):toBe(`{center}: false`)
					world.stop()
				end
			end,
		})

		it("the list fallback has one round Back/Close at the top right for every centre policy", {
			id = "native_radial_controls::RadialMenu navigation placement (restored from 0.11)::the list fallback has one round Back/Close at the top right for every centre policy",
			run = function()
				for _, center in { "empty", "back", "root", "close", "content" } do
					local world = setup({ center = center, items = nested() })
					world.engine.environment.poke(
						assert(world.find("Modal")),
						"AbsoluteSize",
						world.engine.types.Vector2.new(180, 180)
					)
					expect((Nodes.as(world.find("RadialPanel"), "ScrollingFrame"):GetAttribute("Presentation"))):toBe(
						"list"
					)
					expect(`{center}: {world.find("$navigation") == nil}`):toBe(`{center}: true`)
					local centre = Nodes.as(visibleCenter(world), "TextButton")
					expect(`{center}: {centre ~= nil}`):toBe(`{center}: true`)
					expect(centre.Parent):toBe(world.find("ListHeader"))
					expect(centre.Position.X.Scale):toBe(1)
					expect(centre.Position.X.Offset + centre.Size.X.Offset * (1 - centre.AnchorPoint.X) <= 0):toBe(true)
					expect(centre.Position.Y.Scale):toBe(0)
					expect(centre.Size.X.Offset):toBe(centre.Size.Y.Offset)
					expect(`{center}: {centre:GetAttribute("label")}`):toBe(`{center}: Close`)
					Nodes.fire(centre.Activated)
					expect(`{center}: {world.opened:peek()}`):toBe(`{center}: false`)
					world.stop()
				end
			end,
		})
	end)

	describe("RadialMenu centre and corner controls (restored from 0.11)", function()
		require("./native_radial_controls_hit_area")(verifyHarness)
		require("./native_radial_controls_pointer_tracking")(verifyHarness)
	end)

	describe("touch radial label placement", function()
		it("follows a captured touch outside the wedge, wraps its name in tooltip paint and clears on cancel", {
			id = "native_radial_controls::touch radial label placement::follows a captured touch outside the wedge, wraps its name in tooltip paint and clears on cancel",
			run = function()
				local world = setup({
					gestureSelection = "direction",
					distribution = "compass",
					items = {
						menuItem({
							id = "S",
							slot = "S",
							label = "Workshop",
							description = "Restore power",
							icon = "settings",
							labelStyle = "icon",
						}),
					},
				})
				local V2, V3, E = world.engine.types.Vector2, world.engine.types.Vector3, world.engine.types.Enum
				local modal = Nodes.as(world.find("Modal"), "Frame")
				world.engine.environment.poke(modal, "AbsoluteSize", V2.new(390, 760))
				world.engine.environment.poke(modal, "AbsolutePosition", V2.new(50, 80))
				local item, preview, plate =
					Nodes.as(world.find("S"), "TextButton"),
					Nodes.as(world.find("SelectionPreview"), "TextLabel"),
					Nodes.as(world.find("SelectionPlate"), "Frame")
				expect(plate.Visible):toBe(false)
				local held = pointer(world, 50 + item.Position.X.Offset, 80 + item.Position.Y.Offset)
				Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, held)
				world.step(0.5)
				world.engine.environment.poke(preview, "AbsoluteSize", V2.new(236, 60))
				expect(preview.Text):toBe("Workshop · Restore power")
				expect(plate:HasTag("facet-tooltip") and plate.Visible):toBe(true)
				expect(plate.Parent == preview.Parent and plate.ZIndex < preview.ZIndex):toBe(true)
				expect(preview.TextWrapped):toBe(true)
				expect(plate.Size):toBe(world.engine.types.UDim2.fromOffset(236, 60))
				expect(preview.AutomaticSize):toBe(E.AutomaticSize.XY)
				for _, y in { 680, 720 } do
					held.Position = V3.new(245, y, 0)
					local bottom = preview.Position.Y.Offset
					expect(bottom <= y - 80 - 44):toBe(true)
					expect(bottom >= Nodes.as(world.find("SelectionPlate"), "Frame").Size.Y.Offset + 8):toBe(true)
					expect(plate.Position):toBe(preview.Position)
				end
				held.UserInputState = E.UserInputState.Cancel
				lift(world, held)
				expect(plate.Visible):toBe(false)
				world.stop()
			end,
		})

		it("keeps held labels above lower and side items, with the pointer layout unchanged", {
			id = "native_radial_controls::touch radial label placement::keeps held labels above lower and side items, with the pointer layout unchanged",
			run = function()
				for _, slot in { "E", "SE", "S", "SW", "W" } do
					local world = setup({
						distribution = "compass",
						items = {
							menuItem({
								id = slot,
								slot = slot,
								label = "Workshop",
								icon = "settings",
								labelStyle = "icon",
								onSelect = function() end,
							}),
						},
					})
					local V2 = world.engine.types.Vector2
					world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(390, 760))
					world.engine.environment.poke(
						world.input,
						"PreferredInput",
						world.engine.types.Enum.PreferredInput.Touch
					)
					local item, preview =
						Nodes.as(world.find(slot), "TextButton"), Nodes.as(world.find("SelectionPreview"), "TextLabel")
					local x, y = item.Position.X.Offset, item.Position.Y.Offset
					local held = pointer(world, x, y)
					Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, held)
					world.step(0.5)
					expect(preview.Text):toBe("Workshop")
					local bottom = preview.Position.Y.Offset
						+ (1 - preview.AnchorPoint.Y)
							* Nodes.as(world.find("SelectionPlate"), "Frame").Size.Y.Offset
					expect(bottom < y - 22):toBe(true)
					local left = preview.Position.X.Offset
						- preview.AnchorPoint.X * Nodes.as(world.find("SelectionPlate"), "Frame").Size.X.Offset
					expect(left >= 8 and left + Nodes.as(world.find("SelectionPlate"), "Frame").Size.X.Offset <= 382):toBe(
						true
					)
					lift(world, held)
					world.engine.environment.poke(
						world.input,
						"PreferredInput",
						world.engine.types.Enum.PreferredInput.KeyboardAndMouse
					)
					world.engine.environment.fakeOn(world.input, "GetLastInputType", function()
						return world.engine.types.Enum.UserInputType.MouseMovement
					end)
					Nodes.fire(item.MouseEnter)
					if slot == "S" then
						expect(preview.Position.Y.Offset > y):toBe(true)
					end
					world.stop()
				end
			end,
		})
	end)

	describe("touch radial label bounds", function()
		it("chooses a caption-safe form before phone-edge text measurement", {
			id = "native_radial_controls::touch radial label bounds::chooses a caption-safe form before phone-edge text measurement",
			run = function()
				local world = setup({
					anchor = { x = 96, y = 260 },
					items = {
						action({ id = "gear", label = "Gear" }),
						action({ id = "edit", label = "Edit" }),
						action({ id = "flag", label = "Flag" }),
						action({ id = "trash", label = "Trash" }),
					},
				}, false, typed<<Shared.EnvironmentPreview>>({ preferredInput = "Touch" }))
				local V2 = world.engine.types.Vector2
				world.engine.environment.poke(world.screen, "AbsoluteSize", V2.new(390, 740))
				world.engine.environment.poke(assert(world.find("Modal")), "AbsoluteSize", V2.new(390, 740))
				expect(Nodes.as(world.find("gear"), "TextButton").Size.X.Scale):toBe(1)
				local before = Nodes.as(world.find("Center"), "TextButton").Position
				for _, id in { "gear", "edit", "flag", "trash" } do
					world.engine.environment.poke(
						Nodes.as(Nodes.as(world.find(id), "TextButton"):FindFirstChild("CaptionMeasure"), "TextLabel"),
						"TextBounds",
						V2.new(60, 16)
					)
					expect(Nodes.as(world.find("gear"), "TextButton").Size.X.Scale):toBe(1)
					expect(Nodes.as(world.find("Center"), "TextButton").Position):toBe(before)
				end
				world.stop()
			end,
		})
		it("falls back below a top-edge item when its label cannot fit above", {
			id = "native_radial_controls::touch radial label bounds::falls back below a top-edge item when its label cannot fit above",
			run = function()
				local world = setup({
					anchor = { x = 195, y = 8 },
					gestureSelection = "direction",
					distribution = "compass",
					items = {
						menuItem({
							id = "N",
							slot = "N",
							label = "Beacon",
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
				world.engine.environment.poke(
					world.input,
					"PreferredInput",
					world.engine.types.Enum.PreferredInput.Touch
				)
				local item, preview =
					Nodes.as(world.find("N"), "TextButton"), Nodes.as(world.find("SelectionPreview"), "TextLabel")
				local held = pointer(world, item.Position.X.Offset, item.Position.Y.Offset)
				Nodes.fire(Nodes.as(world.find("RadialPanel"), "ScrollingFrame").InputBegan, held)
				world.step(0.5)
				expect(preview.Text):toBe("Beacon")
				local top = preview.Position.Y.Offset
					- preview.AnchorPoint.Y * Nodes.as(world.find("SelectionPlate"), "Frame").Size.Y.Offset
				expect(top > item.Position.Y.Offset):toBe(true)
				expect(top >= 8 and top + Nodes.as(world.find("SelectionPlate"), "Frame").Size.Y.Offset <= 752):toBe(
					true
				)
				world.stop()
			end,
		})
	end)

	return nil
end
