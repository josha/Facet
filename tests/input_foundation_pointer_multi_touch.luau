--!strict
local Verify = require("@verify/src/core")
local Compose = require("../src/vendor/compose/src/core")
local multiTouch = require("../src/ui/multi_touch")
local outsidePress = require("../src/ui/outside_press")

return function(harness: Verify.Harness)
	local expect = require("./input_foundation_pointer_fixtures").expect
	local V2 = require("./input_foundation_pointer_fixtures").V2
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

	harness:suite("multi touch fallback", function()
		case("multi-touch-contacts-touch-only", function(w)
			local log: { string } = {}
			local stop = multiTouch.contacts(w.ctx, function(event, processed, phase)
				table.insert(log, `{event.UserInputType.Name} {processed} {phase}`)
			end)
			local touch = w.event(UIT.Touch, UIS.Begin)
			w.fire("InputBegan", touch, true)
			w.fire("InputChanged", touch, false)
			w.fire("InputEnded", touch, false)
			w.fire("InputBegan", w.event(UIT.MouseButton1, UIS.Begin), false)
			stop()
			w.fire("InputBegan", touch, false)
			expect(table.concat(log, "|")):toBe("Touch true Begin|Touch false Change|Touch false End")
		end)

		case("multi-touch-skips-a-listener-removed-mid-dispatch", function(w)
			local log: { string } = {}
			local stopSecond, stopPan, stopPinch = noop, noop, noop
			local stopFirst = multiTouch.contacts(w.ctx, function()
				table.insert(log, "first")
				stopSecond()
			end)
			stopSecond = multiTouch.contacts(w.ctx, function()
				table.insert(log, "second")
			end)
			local stopPanFirst = multiTouch.pan(w.ctx, function()
				table.insert(log, "pan first")
				stopPan()
			end)
			stopPan = multiTouch.pan(w.ctx, function()
				table.insert(log, "pan second")
			end)
			local stopPinchFirst = multiTouch.pinch(w.ctx, function()
				table.insert(log, "pinch first")
				stopPinch()
			end)
			stopPinch = multiTouch.pinch(w.ctx, function()
				table.insert(log, "pinch second")
			end)
			w.fire("InputBegan", w.event(UIT.Touch, UIS.Begin), false)
			w.fire("TouchPan", {}, V2.zero, V2.zero, UIS.Begin, false)
			w.fire("TouchPinch", {}, 1, 0, UIS.Begin, false)
			expect(table.concat(log, "|")):toBe("first|pan first|pinch first")
			stopFirst()
			stopPanFirst()
			stopPinchFirst()
		end)

		case("multi-touch-a-failing-listener-does-not-stop-the-next", function(w)
			local log: { string } = {}
			local stops: { () -> () } = {
				multiTouch.contacts(w.ctx, boom),
				multiTouch.contacts(w.ctx, function(_, _, phase)
					table.insert(log, `contact {phase}`)
				end),
				multiTouch.pan(w.ctx, boom),
				multiTouch.pan(w.ctx, function()
					table.insert(log, "pan")
				end),
				multiTouch.pinch(w.ctx, boom),
				multiTouch.pinch(w.ctx, function()
					table.insert(log, "pinch")
				end),
			}
			expect(failedOnce(function()
				w.fire("InputBegan", w.event(UIT.Touch, UIS.Begin), false)
			end)):toBe("false 1")
			expect(failedOnce(function()
				w.fire("TouchPan", {}, V2.zero, V2.zero, UIS.Begin, false)
			end)):toBe("false 1")
			expect(failedOnce(function()
				w.fire("TouchPinch", {}, 1, 0, UIS.Begin, false)
			end)):toBe("false 1")
			expect(table.concat(log, "|")):toBe("contact Begin|pan|pinch")
			for _, stop in stops do
				stop()
			end
		end)

		case("multi-touch-track-a-failing-watcher-does-not-stop-the-next-tracker", function(w)
			local firstOwner, secondOwner = Compose.createOwner(), Compose.createOwner()
			Compose.withOwner(firstOwner, function()
				local fingers = multiTouch.track(w.ctx)
				Compose.watch(function(use: Compose.Use)
					if not use(fingers.free) or use(fingers.lifted) then
						boom()
					end
				end)
			end)
			local second = Compose.withOwner(secondOwner, function()
				return multiTouch.track(w.ctx)
			end)
			local one = w.event(UIT.Touch, UIS.Begin)
			expect(failedOnce(function()
				w.fire("TouchStarted", one, false)
			end)):toBe("false 1")
			expect(second.free:peek()):toBe(false)
			expect(failedOnce(function()
				w.fire("TouchEnded", one, false)
			end)):toBe("false 1")
			expect(second.free:peek()):toBe(true)
			expect(second.lifted:peek()):toBe(true)
			Compose.owner.dispose(firstOwner)
			Compose.owner.dispose(secondOwner)
		end)

		case("long-press-and-movement-a-failing-listener-does-not-stop-the-next", function(w)
			local log: { string } = {}
			local stops: { () -> () } = {
				multiTouch.longPress(w.ctx, boom),
				multiTouch.longPress(w.ctx, function(_, state)
					table.insert(log, `long {state.Name}`)
				end),
				outsidePress.movement(w.ctx, boom),
				outsidePress.movement(w.ctx, function(at: Vector2)
					table.insert(log, `moved {at.X},{at.Y}`)
				end),
			}
			expect(failedOnce(function()
				w.fire("TouchLongPress", { V2.zero }, UIS.Begin, false)
			end)):toBe("false 1")
			expect(failedOnce(function()
				w.fire("InputChanged", w.event(UIT.MouseMovement, UIS.Change, V2.new(7, 9)), false)
			end)):toBe("false 1")
			expect(table.concat(log, "|")):toBe("long Begin|moved 7,9")
			for _, stop in stops do
				stop()
			end
		end, { inputParent = "DockWidgetPluginGui" })

		case("multi-touch-track-skips-a-tracker-disposed-mid-dispatch", function(w)
			local secondOwner = Compose.createOwner()
			local first = w.run(function()
				local fingers = multiTouch.track(w.ctx)
				Compose.watch(function(use: Compose.Use)
					if not use(fingers.free) or use(fingers.lifted) then
						Compose.owner.dispose(secondOwner)
					end
				end)
				return fingers
			end)
			local second = Compose.withOwner(secondOwner, function()
				return multiTouch.track(w.ctx)
			end)
			local one = w.event(UIT.Touch, UIS.Begin)
			w.fire("TouchStarted", one, false)
			expect(first.free:peek()):toBe(false)
			expect(second.free:peek()):toBe(true)
			local thirdOwner, fourthOwner = Compose.createOwner(), Compose.createOwner()
			local third = Compose.withOwner(thirdOwner, function()
				local fingers = multiTouch.track(w.ctx)
				Compose.watch(function(use: Compose.Use)
					if use(fingers.lifted) then
						Compose.owner.dispose(fourthOwner)
					end
				end)
				return fingers
			end)
			local fourth = Compose.withOwner(fourthOwner, function()
				return multiTouch.track(w.ctx)
			end)
			w.fire("TouchEnded", one, false)
			expect(first.lifted:peek()):toBe(true)
			expect(third.lifted:peek()):toBe(true)
			expect(fourth.lifted:peek()):toBe(false)
			Compose.owner.dispose(thirdOwner)
		end)

		case("multi-touch-track-counts-fingers-and-lifts", function(w)
			local fingers = w.run(function()
				return multiTouch.track(w.ctx)
			end)
			expect(fingers.free:peek()):toBe(true)
			expect(fingers.lifted:peek()):toBe(false)
			local one, two = w.event(UIT.Touch, UIS.Begin), w.event(UIT.Touch, UIS.Begin)
			w.fire("TouchStarted", one, false)
			w.fire("TouchStarted", two, false)
			expect(fingers.free:peek()):toBe(false)
			expect(fingers.lifted:peek()):toBe(false)
			w.fire("TouchEnded", one, false)
			expect(fingers.free:peek()):toBe(false)
			expect(fingers.lifted:peek()):toBe(true)
			w.fire("InputEnded", two, false)
			expect(fingers.free:peek()):toBe(true)
			w.fire("InputEnded", w.event(UIT.MouseButton1, UIS.End), false)
			expect(fingers.free:peek()):toBe(true)
		end)

		case("multi-touch-track-scopes-are-independent", function(w)
			local base, early = w.engine.census().connections, w.event(UIT.Touch, UIS.Begin)
			local firstOwner, secondOwner = Compose.createOwner(), Compose.createOwner()
			local first = Compose.withOwner(firstOwner, function()
				return multiTouch.track(w.ctx)
			end)
			expect(w.engine.census().connections - base):toBe(3)
			w.fire("TouchStarted", early, false)
			local second = Compose.withOwner(secondOwner, function()
				return multiTouch.track(w.ctx)
			end)
			expect(w.engine.census().connections - base):toBe(3)
			expect(first.free:peek()):toBe(false)
			expect(second.free:peek()):toBe(true)
			expect(second.lifted:peek()):toBe(false)
			w.fire("TouchEnded", early, false)
			for _, scope in { first, second } do
				expect(scope.free:peek()):toBe(true)
				expect(scope.lifted:peek()):toBe(true)
			end
			local later = w.event(UIT.Touch, UIS.Begin)
			w.fire("TouchStarted", later, false)
			Compose.owner.dispose(firstOwner)
			expect(w.engine.census().connections - base):toBe(3)
			w.fire("InputEnded", later, false)
			expect(first.free:peek()):toBe(false)
			expect(second.free:peek()):toBe(true)
			Compose.owner.dispose(secondOwner)
			expect(w.engine.census().connections):toBe(base)
		end)

		case("multi-touch-pan-and-pinch-rebroadcast", function(w)
			local log: { string }, base = {}, w.engine.census().connections
			local stopPan = multiTouch.pan(w.ctx, function(points, translation, _velocity, state, processed)
				table.insert(log, `pan {#points} {translation.X} {state.Name} {processed}`)
			end)
			local stopPinch = multiTouch.pinch(w.ctx, function(points, scale, _velocity, state, processed)
				table.insert(log, `pinch {#points} {scale} {state.Name} {processed}`)
			end)
			local stopPinchTwo = multiTouch.pinch(w.ctx, noop)
			expect(w.engine.census().connections - base):toBe(2)
			w.fire("TouchPan", { V2.zero }, V2.new(4, 0), V2.zero, UIS.Change, false)
			w.fire("TouchPinch", { V2.zero, V2.one }, 1.5, 0, UIS.Begin, true)
			expect(table.concat(log, "|")):toBe("pan 1 4 Change false|pinch 2 1.5 Begin true")
			stopPan()
			stopPinch()
			stopPinchTwo()
			expect(w.engine.census().connections):toBe(base)
		end)

		case("multi-touch-long-press-rebroadcast", function(w)
			local log: { string }, base = {}, w.engine.census().connections
			local stopOne = multiTouch.longPress(w.ctx, function(points, state, processed)
				table.insert(log, `one {#points} {points[1].X} {state.Name} {processed}`)
			end)
			local stopTwo = multiTouch.longPress(w.ctx, function(_, state)
				table.insert(log, `two {state.Name}`)
			end)
			expect(w.engine.census().connections - base):toBe(1)
			w.fire("TouchLongPress", { V2.new(12, 0) }, UIS.Begin, true)
			stopTwo()
			w.fire("TouchLongPress", { V2.new(12, 0) }, UIS.End, false)
			expect(table.concat(log, "|")):toBe("one 1 12 Begin true|two Begin|one 1 12 End false")
			stopOne()
			expect(w.engine.census().connections):toBe(base)
		end)
	end)
end
