--!strict
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local Shared = require("../src/ui/types")
local engineLib = require("./lib/native_engine")

return function(harness: Verify.Harness)
	harness:case("retargets travel from its sampled position and hands off the same carrier", function(t)
		local engine, fixture = engineLib.new()
		local tracking = fixture.track()
		t:defer(tracking.stop)
		local C = Facet.Compose
		local runtime = Facet.Roblox.createRuntime(engine)
		local Host = Facet.host(runtime)
		local overlay = engine.new("Frame")
		local screen = engine.new("ScreenGui")
		screen.Parent = engine.new("Folder")
		overlay.Parent = screen
		engine.environment.poke(overlay, "AbsolutePosition", engine.types.Vector2.zero)
		engine.environment.poke(overlay, "AbsoluteSize", engine.types.Vector2.new(600, 400))
		local first, second = engine.new("Frame"), engine.new("Frame")
		first.Parent, second.Parent = overlay, overlay
		first.ClipsDescendants, second.ClipsDescendants = true, true
		engine.environment.poke(
			FixtureRoblox.assertInstance(first),
			"AbsolutePosition",
			engine.types.Vector2.new(20, 20)
		)
		engine.environment.poke(
			FixtureRoblox.assertInstance(second),
			"AbsolutePosition",
			engine.types.Vector2.new(420, 220)
		)
		engine.environment.poke(FixtureRoblox.assertInstance(first), "AbsoluteSize", engine.types.Vector2.new(60, 60))
		engine.environment.poke(FixtureRoblox.assertInstance(second), "AbsoluteSize", engine.types.Vector2.new(80, 80))
		local UI = Facet.controls(runtime, { types = engine.types, overlayParent = overlay })
		local destination: Facet.Value<GuiObject>
		local reduced: Facet.Value<Shared.MotionLevel>
		local content: Frame
		local wrapper: Frame
		local mounts = 0
		local landed = 0
		local stop = runtime.mount(function()
			destination = C.cell<<GuiObject>>(first)
			reduced = C.cell<<Shared.MotionLevel>>("normal")
			local controls =
				Facet.controls(runtime, { types = engine.types, overlayParent = overlay, motionLevel = reduced })
			wrapper = Host.Frame {
				controls.Travel {
					destination = destination,
					path = "arc",
					onLanded = function(_target: GuiObject)
						landed += 1
					end,
					content = function(): GuiObject
						mounts += 1
						content = Host.Frame { Name = "Travelling", Size = engine.types.UDim2.fromScale(1, 1) }
						return content
					end,
				},
			}
			return wrapper
		end, overlay)
		t:defer(function()
			stop()
			runtime:dispose()
		end)
		engine.heartbeat:Fire(0.016)
		local carrier = content
		t:expect(carrier.Parent == first):toBe(true)
		t:expect(landed):toBe(1)
		engine.environment.poke(FixtureRoblox.assertInstance(carrier), "AbsolutePosition", first.AbsolutePosition)
		engine.environment.poke(FixtureRoblox.assertInstance(carrier), "AbsoluteSize", first.AbsoluteSize)
		local count = #tracking.created
		destination:set(second)
		local previous = carrier.Position.X.Offset
		for _ = 1, 6 do
			engine.heartbeat:Fire(0.016)
			t:expect(carrier.Parent == overlay):toBe(true)
			t:expect(carrier.Position.X.Offset >= previous):toBe(true)
			previous = carrier.Position.X.Offset
		end
		local current = carrier.Position
		destination:set(first)
		t:expect(carrier.Position):toBe(current)
		for _ = 1, 30 do
			engine.heartbeat:Fire(0.016)
		end
		t:expect(content == carrier):toBe(true)
		t:expect(carrier.Parent == first):toBe(true)
		t:expect(carrier.Visible):toBe(true)
		t:expect(landed):toBe(2)
		t:expect(#tracking.created):toBe(count)
		reduced:set("limited")
		destination:set(second)
		t:expect(carrier.Parent == second):toBe(true)
		t:expect(landed):toBe(3)
		wrapper.Visible = false
		engine.heartbeat:Fire(0.016)
		wrapper.Visible = true
		engine.heartbeat:Fire(0.016)
		t:expect(mounts):toBe(1)
		t:expect(content == carrier):toBe(true)
		t:expect(carrier.Parent == second):toBe(true)
	end)
end
