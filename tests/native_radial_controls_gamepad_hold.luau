--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Compose = require("../src/vendor/compose/src/core")
	local engines = require("./lib/native_engine")
	local setup = require("./native_radial_controls_fixtures").setup
	local compass = require("./native_radial_controls_fixtures").compass

	it("NRAD-1 analog hold commits once and respects dead-zone hysteresis", {
		id = "native_radial_controls::native radial interaction policies::NRAD-1 analog hold commits once and respects dead-zone hysteresis",
		run = function()
			local engine, picked = engines.new(), {}
			local hold = engine.new("InputAction")
			local world = setup({
				isPresented = Compose.cell(false),
				holdAction = hold,
				distribution = "compass",
				items = compass(function(id)
					table.insert(picked, id)
				end),
			})
			Nodes.fire(hold.Pressed)
			local axis = Nodes.as(world.find("RadialAim"), "InputAction")
			expect(axis.Type):toBe(world.engine.types.Enum.InputActionType.Direction2D)
			Nodes.fire(axis.StateChanged, world.engine.types.Vector2.new(0, 0.3))
			Nodes.fire(hold.Released)
			expect(#picked):toBe(0)
			Nodes.fire(hold.Pressed)
			Nodes.fire(axis.StateChanged, world.engine.types.Vector2.new(0, 0.8))
			Nodes.fire(axis.StateChanged, world.engine.types.Vector2.new(0, 0.3))
			Nodes.fire(hold.Released)
			Nodes.fire(hold.Released)
			expect((table.concat(picked, ","))):toBe("N")
			world.stop()
			expect((engines.connections(hold.Pressed))):toBe(0)
			expect((engines.connections(hold.Released))):toBe(0)
		end,
	})

	it("NRAD-1b a gamepad commit works after the radial closes and opens again", {
		id = "native_radial_controls::native radial interaction policies::NRAD-1b a gamepad commit works after the radial closes and opens again",
		run = function()
			local picked = {}
			local open = Compose.cell(false)
			local world = setup({
				isPresented = open,
				distribution = "compass",
				items = compass(function(id)
					table.insert(picked, id)
				end),
			})
			for _ = 1, 2 do
				open:set(true)
				world.step(0.5)
				open:set(false)
				world.step(0.5)
			end
			open:set(true)
			world.step(0.5)
			Nodes.fire(
				Nodes.as(world.find("RadialAim"), "InputAction").StateChanged,
				world.engine.types.Vector2.new(0, 0.8)
			)
			Nodes.fire(Nodes.as(world.find("RadialCommit"), "InputAction").Pressed)
			expect((table.concat(picked, ","))):toBe("N")
			world.stop()
		end,
	})
end
