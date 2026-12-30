--!strict
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local activation = require("../src/ui/activation")
local context = require("../src/ui/context")
local arbitration = require("../src/ui/gesture_arbitration")
local outsidePress = require("../src/ui/outside_press")
local pointerService = require("../src/ui/pointer_service")

return function(harness: Verify.Harness)
	local expect = require("./input_foundation_pointer_fixtures").expect
	local V2 = require("./input_foundation_pointer_fixtures").V2
	local V3 = require("./input_foundation_pointer_fixtures").V3
	local UIT = require("./input_foundation_pointer_fixtures").UIT
	local UIS = require("./input_foundation_pointer_fixtures").UIS
	local noop = require("./input_foundation_pointer_fixtures").noop
	local boom = require("./input_foundation_pointer_fixtures").boom
	type Options = { client: boolean?, inputParent: string? }
	local world = require("./input_foundation_pointer_fixtures").world
	type W = typeof(world())
	local function case(name: string, body: (W) -> (), options: Options?)
		harness:case(name, function(t)
			local w = world(options)
			t:defer(w.stop)
			body(w)
		end)
	end
	local failedOnce = require("./input_foundation_pointer_fixtures").failedOnce

	harness:suite("activation consumption lifecycle", function()
		case("consume-clears-at-the-next-begin-and-not-before", function(w)
			local press = w.event(UIT.MouseButton1, UIS.Begin)
			activation.consume(press)
			expect(activation.consumed(press)):toBe(true)
			press.UserInputState = UIS.End
			expect(activation.consumed(press)):toBe(true)
			press.UserInputState = UIS.Begin
			expect(activation.consumed(press)):toBe(false)
			press.UserInputState = UIS.End
			expect(activation.consumed(press)):toBe(false)
		end)

		case("consume-touch-change-then-lift", function(w)
			local touch = w.event(UIT.Touch, UIS.Begin)
			touch.UserInputState = UIS.Change
			activation.consume(touch)
			touch.UserInputState = UIS.End
			expect(activation.consumed(touch)):toBe(true)
		end)

		case("consume-after-release-clears-at-next-begin", function(w)
			local press = w.event(UIT.MouseButton1, UIS.End)
			activation.consume(press)
			expect(activation.consumed(press)):toBe(true)
			press.UserInputState = UIS.Begin
			expect(activation.consumed(press)):toBe(false)
		end)

		case("consume-coexists-with-uis-release", function(w)
			local press, releases = w.event(UIT.MouseButton1, UIS.Begin), 0
			local connection = w.input.InputBegan:Connect(function(event: InputObject)
				releases += 1
				activation.release(event)
			end)
			activation.consume(press)
			press.UserInputState = UIS.End
			w.fire("InputBegan", press)
			expect(releases):toBe(1)
			expect(activation.consumed(press)):toBe(false)
			press.UserInputState = UIS.Begin
			expect(activation.consumed(press)):toBe(false)
			activation.consume(press)
			press.UserInputState = UIS.End
			press.UserInputState = UIS.Begin
			expect(activation.consumed(press)):toBe(false)
			w.fire("InputBegan", press)
			expect(activation.consumed(press)):toBe(false)
			activation.consume(press)
			activation.release(press)
			expect(activation.consumed(press)):toBe(false)
			connection:Disconnect()
		end)

		case("consume-keeps-one-connection-per-input", function(w)
			local press = w.event(UIT.MouseButton1, UIS.End)
			activation.consume(press)
			local before = w.engine.census().connections
			for _ = 1, 50 do
				press.UserInputState = UIS.Begin
				activation.consume(press)
				press.UserInputState = UIS.End
				expect(activation.consumed(press)):toBe(true)
			end
			expect(w.engine.census().connections):toBe(before)
			press.UserInputState = UIS.Begin
			expect(activation.consumed(press)):toBe(false)
			expect(w.engine.census().connections):toBe(before - 1)
			activation.consume(press)
			activation.consume(press)
			expect(w.engine.census().connections):toBe(before)
			activation.release(press)
			expect(w.engine.census().connections):toBe(before - 1)
		end)

		case("consume-plain-values-clear-only-by-release", function()
			local value = { UserInputType = UIT.MouseButton1, UserInputState = UIS.Begin }
			activation.consume(value)
			value.UserInputState = UIS.End
			value.UserInputState = UIS.Begin
			expect(activation.consumed(value)):toBe(true)
			activation.release(value)
			expect(activation.consumed(value)):toBe(false)
			activation.consume(nil)
			expect(activation.consumed(nil)):toBe(false)
		end)
	end)

	harness:suite("arbiter contacts", function()
		case("arbiter-shares-input-objects-and-pointer-contacts", function(w)
			local surface, part = w.engine.new("Frame"), w.engine.new("Part")
			local press = w.event(UIT.MouseButton1, UIS.Begin)
			local contact: pointerService.Contact =
				{ kind = "Mouse", button = "Primary", origin = V2.zero, position = V2.zero, state = "Begin" }
			local arbiter = arbitration.new()
			expect(arbiter.begin(press, surface, V2.zero, { pickup = "immediate" })):toBe(true)
			expect(arbiter.begin(contact, part, V2.zero, {})):toBe(true)
			expect(arbiter.begin(contact, surface, V2.zero, {})):toBe(false)
			expect(arbiter.move(contact, V2.new(10, 0))):toBe("pan")
			expect(arbiter.move(press, V2.new(10, 0))):toBe("drag")
			expect(assert(arbiter.get(contact)).owner):toBe(part)
			expect(arbiter.finish(contact, part)):toBe("pan")
			expect(arbiter.busy()):toBe(true)
			expect(arbiter.finish(press, surface)):toBe("drag")
			expect(arbiter.busy()):toBe(false)
		end)
	end)

	harness:suite("outside press fallback", function()
		case("outside-observe-pointer-presses-only", function(w)
			local log: { string } = {}
			local stop = outsidePress.observe(w.ctx, function(event, processed, phase)
				table.insert(log, `{event.UserInputType.Name} {processed} {phase}`)
			end)
			local events: { { ev: string, kind: Enum.UserInputType, proc: boolean } } = {
				{ ev = "InputBegan", kind = UIT.MouseButton1, proc = true },
				{ ev = "InputEnded", kind = UIT.MouseButton1, proc = false },
				{ ev = "InputBegan", kind = UIT.Touch, proc = false },
				{ ev = "InputBegan", kind = UIT.MouseButton3, proc = false },
				{ ev = "InputBegan", kind = UIT.Keyboard, proc = false },
				{ ev = "InputBegan", kind = UIT.MouseMovement, proc = false },
			}
			for _, item in events do
				w.fire(item.ev, w.event(item.kind, UIS.Begin), item.proc)
			end
			stop()
			w.fire("InputBegan", w.event(UIT.MouseButton2, UIS.Begin), false)
			expect(table.concat(log, "|")):toBe(
				"MouseButton1 true Begin|MouseButton1 false End|Touch false Begin|MouseButton3 false Begin"
			)
		end)

		case("outside-skips-an-observer-removed-mid-dispatch", function(w)
			local log: { string }, stopSecond, stopStart = {}, noop, noop
			local stopFirst = outsidePress.observe(w.ctx, function()
				table.insert(log, "first")
				stopSecond()
			end)
			stopSecond = outsidePress.observe(w.ctx, function()
				table.insert(log, "second")
			end)
			local stopEarly = outsidePress.began(w.ctx, function(event)
				table.insert(log, `began {event.UserInputType.Name}`)
				stopStart()
			end)
			stopStart = outsidePress.began(w.ctx, function()
				table.insert(log, "late start")
			end)
			w.fire("InputBegan", w.event(UIT.MouseButton1, UIS.Begin), false)
			w.fire("InputBegan", w.event(UIT.Keyboard, UIS.Begin), false)
			expect(table.concat(log, "|")):toBe("began MouseButton1|first|began Keyboard")
			stopFirst()
			stopEarly()
		end)

		case("outside-a-failing-listener-does-not-stop-the-next", function(w)
			local log: { string } = {}
			local stops: { () -> () } = {
				outsidePress.began(w.ctx, boom),
				outsidePress.began(w.ctx, function()
					table.insert(log, "began")
				end),
				outsidePress.observe(w.ctx, boom),
				outsidePress.observe(w.ctx, function(_, _, phase)
					table.insert(log, `observe {phase}`)
				end),
				outsidePress.wheel(w.ctx, boom),
				outsidePress.wheel(w.ctx, function()
					table.insert(log, "wheel")
				end),
			}
			local press = w.event(UIT.MouseButton1, UIS.Begin)
			expect(failedOnce(function()
				w.fire("InputBegan", press, false)
			end)):toBe("false 2")
			expect(failedOnce(function()
				w.fire("InputEnded", press, false)
			end)):toBe("false 1")
			expect(failedOnce(function()
				w.fire("InputChanged", w.event(UIT.MouseWheel, UIS.Change), false)
			end)):toBe("false 1")
			expect(table.concat(log, "|")):toBe("began|observe Begin|observe End|wheel")
			for _, stop in stops do
				stop()
			end
		end)

		case("outside-held-seeds-and-tracks-buttons", function(w)
			local seeded = w.event(UIT.MouseButton2, UIS.Begin)
			w.engine.environment.fakeOn(VerifyRoblox.assertInstance(w.input), "GetMouseButtonsPressed", function()
				return { seeded }
			end)
			local held = w.run(function()
				return outsidePress.held(w.ctx)
			end)
			expect(held:peek()):toBe(true)
			local first = w.event(UIT.MouseButton1, UIS.Begin)
			w.fire("InputBegan", first, false)
			w.fire("InputEnded", seeded, false)
			expect(held:peek()):toBe(true)
			w.fire("InputEnded", first, true)
			expect(held:peek()):toBe(false)
			w.fire("InputBegan", w.event(UIT.Touch, UIS.Begin))
			expect(held:peek()):toBe(false)
		end)

		case("outside-wheel-passes-the-event-and-processed-flag", function(w)
			local got: { string } = {}
			local stop = outsidePress.wheel(w.ctx, function(event, processed)
				table.insert(got, `{event.Position.Z} {processed}`)
			end)
			local notch = w.event(UIT.MouseWheel, UIS.Change)
			notch.Position = V3.new(4, 5, -0.25)
			w.fire("InputChanged", notch, true)
			notch.Position = V3.new(4, 5, 1)
			w.fire("InputChanged", notch, false)
			expect(table.concat(got, "|")):toBe("-0.25 true|1 false")
			stop()
		end)

		case("outside-wheel-and-one-connection-set", function(w)
			local other = context(Compose, Roblox.createRuntime(w.engine), {
				types = w.engine.types,
				services = { UserInputService = w.input },
			})
			local base, wheels = w.engine.census().connections, 0
			local stopWheel = outsidePress.wheel(w.ctx, function()
				wheels += 1
			end)
			local withOne = w.engine.census().connections
			expect(withOne - base):toBe(3)
			local stopObserve, stopOther = outsidePress.observe(w.ctx, noop), outsidePress.observe(other, noop)
			expect(w.engine.census().connections):toBe(withOne)
			w.fire("InputChanged", w.event(UIT.MouseWheel, UIS.Change))
			w.fire("InputChanged", w.event(UIT.MouseMovement, UIS.Change))
			expect(wheels):toBe(1)
			stopWheel()
			stopObserve()
			stopOther()
			stopOther()
			expect(w.engine.census().connections):toBe(base)
		end)
	end)
end
