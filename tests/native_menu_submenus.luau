--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
	local materialize = require("./lib/materialize")
	local fadeKit = require("./lib/fade")
	local Facet = require("../src")
	local Compose = require("./native_menu_fixtures").Compose
	local themes = require("../src/ui/themes")(Compose)
	local UDim2 = require("./native_menu_fixtures").UDim2
	local Vector2 = require("./native_menu_fixtures").Vector2
	local FRAME = require("./native_menu_fixtures").FRAME
	local items = require("./native_menu_fixtures").items
	local NESTED = require("./native_menu_fixtures").NESTED
	local labelled = require("./native_menu_fixtures").labelled
	local lay = require("./native_menu_fixtures").lay
	local open = require("./native_menu_fixtures").open
	local scenario = Cases.harness(verifyHarness, "native_menu::native menu parity with main::")

	scenario("a pointer submenu and its parent keep their final anchor while fading", function()
		local world = labelled({ items = NESTED, presentation = "menu" }, {})
		local panel = Nodes.as(open(world), "Frame")
		lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 132))
		for _ = 1, 40 do
			world.engine.heartbeat:Fire(FRAME)
		end
		local adjust = world.get("adjust", "TextButton", panel)
		world.engine.environment.poke(
			adjust,
			"AbsolutePosition",
			Vector2.new(panel.AbsolutePosition.X, panel.AbsolutePosition.Y + 44)
		)
		Nodes.fire(adjust.Activated)
		for _ = 1, 3 do
			world.engine.heartbeat:Fire(FRAME)
		end
		local scale = materialize.of(panel)
		Verify.expect(scale.Scale):toBe(1)
		local shrink = 1 - scale.Scale
		Verify.expect(materialize.position(panel).X.Offset):toBeCloseTo(100 + 288, 1)
		Verify.expect(materialize.position(panel).Y.Offset):toBeCloseTo(144 + 44 * shrink, 1)
		for _ = 1, 40 do
			world.engine.heartbeat:Fire(FRAME)
		end
		Nodes.fire(world.action("MenuLeft").Pressed)
		Verify.expect(world.get("adjust", "TextButton", panel) ~= nil):toBe(true)
		for _ = 1, 3 do
			world.engine.heartbeat:Fire(FRAME)
		end
		Verify.expect(scale.Scale):toBe(1)
		shrink = 1 - scale.Scale
		Verify.expect(materialize.position(panel).X.Offset):toBeCloseTo(100 + 220 * shrink, 2)
		Verify.expect(materialize.position(panel).X.Offset):toBeCloseTo(100, 1)
		world.stop()
	end)

	scenario("each level keeps its final anchor through Back and the root departure", function()
		type Item = Facet.MenuItem<string>
		local function leaf(id: string): Item
			return { id = id, label = id, onSelect = function() end }
		end
		local inner: Item = { id = "b", label = "B", children = { leaf("p"), leaf("q") } }
		local deep: { Item } = {
			leaf("plain"),
			{ divider = true },
			{
				id = "Divider",
				label = "More",
				children = {
					leaf("x"),
					leaf("y"),
					inner,
				},
			},
		}
		local world = labelled({ items = deep, presentation = "menu" }, {})
		local panel = Nodes.as(open(world), "Frame")
		lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 132))
		local function settle()
			for _ = 1, 40 do
				world.engine.heartbeat:Fire(FRAME)
			end
		end
		settle()
		local scale = materialize.of(panel)
		local more = world.get("Divider", "Frame", panel)
		for _, node in panel:GetDescendants() do
			if node.Name == "Divider" and node:IsA("GuiButton") then
				more = node
			end
		end
		world.engine.environment.poke(
			more,
			"AbsolutePosition",
			Vector2.new(panel.AbsolutePosition.X, panel.AbsolutePosition.Y + 10)
		)
		Nodes.fire(more.Activated)
		settle()
		local b = world.get("b", "TextButton", panel)
		world.engine.environment.poke(
			b,
			"AbsolutePosition",
			Vector2.new(panel.AbsolutePosition.X, panel.AbsolutePosition.Y + 120)
		)
		Nodes.fire(b.Activated)
		settle()
		Nodes.fire(world.action("MenuLeft").Pressed)
		for _ = 1, 2 do
			world.engine.heartbeat:Fire(FRAME)
		end
		local shrink = 1 - scale.Scale
		Verify.expect(shrink):toBe(0)
		local top = materialize.position(panel).Y.Offset
		settle()
		Verify.expect(math.abs(top - (materialize.position(panel).Y.Offset + 120 * shrink)) < 1.5):toBe(true)
		Nodes.fire(world.action("MenuLeft").Pressed)
		for _ = 1, 3 do
			world.engine.heartbeat:Fire(FRAME)
		end
		shrink = 1 - scale.Scale
		Verify.expect(shrink):toBe(0)
		top = materialize.position(panel).Y.Offset
		settle()
		Verify.expect(math.abs(top - (materialize.position(panel).Y.Offset + 10 * shrink)) < 1.5):toBe(true)
		local rest = materialize.position(panel).X.Offset
		Nodes.fire(world.get("DismissTarget", "TextButton", world.screen.Parent).Activated)
		world.engine.heartbeat:Fire(FRAME)
		world.engine.heartbeat:Fire(FRAME)
		Verify.expect(scale.Scale):toBe(1)
		Verify.expect(materialize.position(panel).X.Offset):toBe(rest)
		world.stop()
	end)

	scenario("a level change during the exit does not re-measure or restart the fade", function()
		local list = Compose.cell(NESTED)
		local theme = themes.neutralPackage()
		theme.metrics.motion.menu = { enter = 0.15, exit = 0.1 }
		local world = labelled({ items = list, presentation = "menu" }, { theme = theme })
		local panel = Nodes.as(open(world), "Frame")
		lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 132))
		for _ = 1, 40 do
			world.engine.heartbeat:Fire(FRAME)
		end
		Nodes.fire(world.get("adjust", "TextButton", panel).Activated)
		for _ = 1, 40 do
			world.engine.heartbeat:Fire(FRAME)
		end
		local scale = materialize.of(panel)
		Nodes.fire(world.get("DismissTarget", "TextButton", world.screen.Parent).Activated)
		world.engine.heartbeat:Fire(FRAME)
		local group = world.get("MenuGroup", "Frame", panel)
		local leaving = fadeKit.of(group)
		local size, position = panel.Size, panel.Position
		Verify.expect(leaving > 0):toBe(true)
		list:set({ NESTED[1], NESTED[3] })
		world.engine.heartbeat:Fire(FRAME)
		Verify.expect(scale.Scale):toBe(1)
		Verify.expect(fadeKit.of(group) >= leaving and fadeKit.of(group) < 1):toBe(true)
		Verify.expect(panel.Size):toBe(size)
		Verify.expect(panel.Position):toBe(position)
		world.stop()
	end)

	scenario("bounds a sheet by the inset at the bottom and the sides", function()
		local world = labelled({ presentation = "sheet", items = items(3) })
		world.screen.IgnoreGuiInset = true
		world.engine.environment.fakeOn(world.gui, "GetGuiInset", function()
			return Vector2.new(40, 58), Vector2.new(24, 34)
		end)
		local panel = Nodes.as(open(world), "Frame")
		lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(736, 200))
		world.engine.heartbeat:Fire(FRAME)
		world.engine.heartbeat:Fire(FRAME)
		Verify.expect(panel.Size.X.Offset):toBe(-24 - 40 - 24)
		Verify.expect((materialize.position(panel))):toBe(UDim2.fromOffset(52, 600 - 34 - 200 - 12))
		world.stop()
	end)

	for _, reduced in { false, true } do
		verifyHarness:case(`slides sheet submenus forward on entry and backward on Back; reduced={reduced}`, {
			id = "native_menu::"
				.. "native menu parity with main"
				.. "::"
				.. `slides sheet submenus forward on entry and backward on Back; reduced={reduced}`,
			run = function()
				local world = labelled(
					{ presentation = "sheet", items = NESTED },
					{ motionLevel = if reduced then "none" else "normal" }
				)
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(776, 200))
				for _ = 1, 30 do
					world.engine.heartbeat:Fire(FRAME)
				end
				local rows = Nodes.as(panel:FindFirstChild("MenuRows", true), "Frame")
				Verify.expect(rows.Position.X.Offset):toBe(0)
				Nodes.fire(world.get("adjust", "TextButton", panel).Activated)
				world.engine.heartbeat:Fire(FRAME)
				world.engine.heartbeat:Fire(FRAME)
				local forward = rows.Position.X.Offset
				Verify.expect(if reduced then forward == 0 else forward > 0):toBe(true)
				world.engine.heartbeat:Fire(FRAME)
				Verify.expect(if reduced then true else rows.Position.X.Offset < forward):toBe(true)
				for _ = 1, 30 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Verify.expect(rows.Position.X.Offset):toBe(0)
				Nodes.fire(world.get("Back", "TextButton", panel).Activated)
				local backward = rows.Position.X.Offset
				Verify.expect(if reduced then backward == 0 else backward < 0):toBe(true)
				for _ = 1, 30 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Verify.expect(rows.Position.X.Offset):toBe(0)
				Verify.expect(world.get("adjust", "TextButton", panel) ~= nil):toBe(true)
				world.stop()
			end,
		})
	end
end
