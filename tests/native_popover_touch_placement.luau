--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Vector2 = require("./lib/native_engine").types.Vector2
	local corner = require("./native_popover_fixtures").corner
	local caller = require("./native_popover_fixtures").caller
	local mount = require("./native_popover_fixtures").mount
	local standard = require("./native_popover_fixtures").standard

	describe("touch popup placement", function()
		local scenario = Cases.bdd(it, "native_popover::touch popup placement::")
		scenario("prefers above on touch, flips near the top edge and follows input changes", function()
			local open, log, change = caller()
			local w = mount(standard(open, log, change, { compact = "popover" }), { motionLevel = "none" })
			local anchor = w.get("Open", "TextButton")
			w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 250))
			w.engine.environment.poke(anchor, "AbsoluteSize", Vector2.new(80, 44))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			open:set(true)
			local panel = w.get("Panel", "Frame")
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(200, 100))
			expect(select(2, corner(panel)) + 100 < 250):toBe(true)
			w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 8))
			expect(select(2, corner(panel)) > 52):toBe(true)
			w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 250))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
			expect(select(2, corner(panel)) > 294):toBe(true)
			w.stop()
		end)

		scenario("honors an explicit edge on touch", function()
			local open, log, change = caller()
			local w =
				mount(standard(open, log, change, { compact = "popover", edge = "bottom" }), { motionLevel = "none" })
			w.engine.environment.poke(w.get("Open", "TextButton"), "AbsolutePosition", Vector2.new(300, 250))
			w.engine.environment.poke(w.get("Open", "TextButton"), "AbsoluteSize", Vector2.new(80, 44))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			open:set(true)
			w.engine.environment.poke(w.get("Panel", "Frame"), "AbsoluteSize", Vector2.new(200, 100))
			expect(select(2, corner(w.get("Panel", "Frame"))) > 294):toBe(true)
			w.stop()
		end)
	end)
end
