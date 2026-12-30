--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local worlds = require("./lib/content_world")
local fade = require("./lib/fade")

return function(h: Verify.Harness)
	local play = require("./custom_transition_fixtures").play

	h:case("retains a custom sheet until its own exit finishes and reverses a dismissed sheet", function()
		local shown = Facet.Compose.cell(true)
		local calls = 0
		local w = worlds.new(function(UI: Facet.Controls)
			return UI.Sheet {
				isPresented = shown,
				transition = {
					seconds = 0.8,
					fade = false,
					apply = function(_node: GuiObject, _phase: Facet.TransitionContext)
						calls += 1
					end,
				},
				content = function(): Instance
					return UI.Button "Kept" { label = "Kept" }
				end,
			}
		end)
		w.engine.environment.poke(assert(w.find("Modal")), "AbsoluteSize", w.engine.types.Vector2.new(800, 720))
		for _ = 1, 90 do
			w.engine.heartbeat:Fire(1 / 60)
		end
		local content = w.find("Kept")
		Verify.expect(fade.of(Nodes.as(w.find("SheetTransition"), "Frame"))):toBe(0)
		shown:set(false)
		play(w.engine, 0.3)
		Verify.expect(w.find("Kept")):toBe(content)
		Verify.expect(fade.of(Nodes.as(w.find("SheetTransition"), "Frame"))):toBe(0)
		Verify.expect((Nodes.as(w.find("SheetTransition"), "GuiObject")).Interactable):toBe(false)
		shown:set(true)
		play(w.engine, 0.9)
		Verify.expect(w.find("Kept")):toBe(content)
		Verify.expect(calls):toBe(1)
		shown:set(false)
		play(w.engine, 0.9)
		Verify.expect(w.find("Kept")):toBe(nil)
		w.stop()
	end)
end
