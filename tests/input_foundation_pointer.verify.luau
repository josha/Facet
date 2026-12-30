--!strict
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Compose = require("../src/vendor/compose/src/core")
local pointerFollow = require("../src/ui/pointer_follow")
local pointerService = require("../src/ui/pointer_service")
local engineLib = require("./lib/native_engine")
local Nodes = require("./lib/nodes")

return function(harness: Verify.Harness)
	local expect = require("./input_foundation_pointer_fixtures").expect
	local E = require("./input_foundation_pointer_fixtures").E
	local V2 = require("./input_foundation_pointer_fixtures").V2
	local V3 = require("./input_foundation_pointer_fixtures").V3
	local UIT = require("./input_foundation_pointer_fixtures").UIT
	local UIS = require("./input_foundation_pointer_fixtures").UIS
	local KC = require("./input_foundation_pointer_fixtures").KC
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
	local followHandlers = require("./input_foundation_pointer_fixtures").followHandlers

	harness:suite("FacetPointer", function()
		case("pointer-context-shape", function(w)
			w.pointer()
			local root = Nodes.as(w.storage:FindFirstChild("FacetInput"), "Folder")
			local found = Nodes.as(root:FindFirstChild("FacetPointer"), "InputContext")
			expect(found.ClassName):toBe("InputContext")
			expect(found.Priority):toBe(pointerService.INPUT_OBSERVER_PRIORITY)
			expect(pointerService.INPUT_OBSERVER_PRIORITY):toBe(1000000)
			expect(found.Sink):toBe(false)
			local expected = {
				MousePosition = { E.InputActionType.ViewportPosition, KC.MousePosition },
				MousePrimary = { E.InputActionType.Bool, KC.MouseLeftButton },
				MouseSecondary = { E.InputActionType.Bool, KC.MouseRightButton },
				TouchPosition = { E.InputActionType.ViewportPosition, KC.TouchPosition },
			}
			local count = 0
			for _, child in found:GetChildren() do
				local spec = expected[child.Name]
				expect(spec ~= nil):toBe(true)
				if spec then
					count += 1
					expect(Nodes.as(child, "InputAction").Type):toBe(spec[1])
					expect(assert(child:FindFirstChildWhichIsA("InputBinding")).KeyCode):toBe(spec[2])
				end
			end
			expect(count):toBe(4)
		end)

		case("pointer-mouse-gui-coordinates", function(w)
			local pointer = w.pointer()
			expect(pointer.mouse:peek()):toBeNil()
			expect(pointer.live:peek()):toBe(true)
			w.fireAction("MousePosition", V2.new(100, 158))
			expect(pointer.mouse:peek()):toBe(V2.new(100, 100))
		end)

		case("pointer-touch-m10a-conversion", function(w)
			local pointer = w.pointer()
			w.fireAction("TouchPosition", V2.new(300, 200))
			expect(pointer.touch:peek()):toBe(V2.new(253, 142))
			w.fireAction("TouchPosition", V2.new(-1, -1))
			expect(pointer.touch:peek()):toBeNil()
		end)

		case("pointer-press-move-release-contact", function(w)
			local pointer = w.pointer()
			local log: { string }, seen: { pointerService.Contact } = {}, {}
			pointer.pressed(function(c)
				table.insert(log, `pressed {c.button} {c.state} {c.origin.X},{c.origin.Y}`)
				table.insert(seen, c)
			end)
			pointer.moved(function(c)
				table.insert(log, `moved {c.state} {c.position.X},{c.position.Y}`)
				table.insert(seen, c)
			end)
			local stopReleased = pointer.released(function(c)
				table.insert(log, `released {c.state} {c.position.X},{c.position.Y}`)
				table.insert(seen, c)
			end)
			w.fireAction("MousePosition", V2.new(10, 68))
			expect(#log):toBe(0)
			w.fireAction("MousePrimary", true)
			expect(pointer.held("Primary")):toBe(seen[1])
			expect(pointer.held("Secondary")):toBeNil()
			w.fireAction("MousePosition", V2.new(30, 88))
			w.fireAction("MousePrimary", false)
			expect(pointer.held("Primary")):toBeNil()
			expect(table.concat(log, "|")):toBe("pressed Primary Begin 10,10|moved Change 30,30|released End 30,30")
			expect(seen[1]):toBe(seen[2])
			expect(seen[2]):toBe(seen[3])
			stopReleased()
			w.fireAction("MouseSecondary", true)
			w.fireAction("MouseSecondary", false)
			expect(#log):toBe(4)
			expect(log[4]):toBe("pressed Secondary Begin 30,30")
		end)

		case("pointer-has-no-wheel-route", function(w)
			w.pointer()
			local root = Nodes.as(w.storage:FindFirstChild("FacetInput"), "Folder")
			local found = Nodes.as(root:FindFirstChild("FacetPointer"), "InputContext")
			local wheelBound = false
			for _, node in found:GetDescendants() do
				if node:IsA("InputBinding") and node.KeyCode == KC.MouseWheel then
					wheelBound = true
				end
			end
			expect(wheelBound):toBe(false)
			expect(found:FindFirstChild("Wheel")):toBeNil()
		end)

		case("pointer-skips-a-listener-removed-mid-dispatch", function(w)
			local pointer = w.pointer()
			local log: { string }, stopSecond = {}, noop
			pointer.pressed(function()
				table.insert(log, "first")
				stopSecond()
			end)
			stopSecond = pointer.pressed(function()
				table.insert(log, "second")
			end)
			w.fireAction("MousePrimary", true)
			w.fireAction("MousePrimary", false)
			expect(table.concat(log, "|")):toBe("first")
		end)

		case("pointer-teardown-positions-raise-and-emit-nothing", function(w)
			local user = Compose.owner.createChild(w.owner)
			local pointer = Compose.withOwner(user, function()
				return pointerService.pointerOf(w.ctx)
			end)
			local log: { string } = {}
			pointer.pressed(function(c)
				table.insert(log, `pressed {c.state}`)
			end)
			pointer.moved(function(c)
				table.insert(log, `moved {c.position.X},{c.position.Y}`)
			end)
			pointer.released(function(c)
				table.insert(log, `released {c.state}`)
			end)
			local actions: { [string]: InputAction } = {}
			for _, name in { "MousePosition", "TouchPosition", "MousePrimary", "MouseSecondary" } do
				actions[name] = w.action(name)
			end
			actions.MousePosition:Fire(V2.new(10, 68))
			actions.MousePrimary:Fire(true)
			actions.MousePosition:Fire(V2.new(20, 78))
			actions.TouchPosition:Fire(V2.new(30, 40))
			local mouseBefore, touchBefore = pointer.mouse:peek(), pointer.touch:peek()
			local teardown: { string } = {}
			local fire = w.engine.environment.fire
			assert(actions.MousePosition.Parent).Destroying:Connect(function()
				for _, name in { "MousePosition", "TouchPosition" } do
					local ok, problem = pcall(function()
						fire(VerifyRoblox.assertInstance(actions[name]), "StateChanged", V2.new(-1, -1))
					end)
					table.insert(teardown, if ok then `{name} ok` else tostring(problem))
				end
			end)
			local settled = #log
			Compose.owner.dispose(user)
			expect(table.concat(teardown, "|")):toBe("MousePosition ok|TouchPosition ok")
			expect(table.concat(log, "|", settled + 1)):toBe("")
			local mouseAfter, touchAfter = pointer.mouse:peek(), pointer.touch:peek()
			expect(mouseAfter == nil or mouseAfter == mouseBefore):toBe(true)
			expect(touchAfter == nil or touchAfter == touchBefore):toBe(true)
			local ok, problem = pcall(function()
				fire(VerifyRoblox.assertInstance(actions.MousePosition), "StateChanged", V2.new(-1, -1))
				fire(VerifyRoblox.assertInstance(actions.TouchPosition), "StateChanged", V2.new(-1, -1))
				for _, pair in
					{
						{ "MousePrimary", "Released" },
						{ "MousePrimary", "Pressed" },
						{ "MouseSecondary", "Pressed" },
						{ "MouseSecondary", "Released" },
					}
				do
					fire(VerifyRoblox.assertInstance(actions[pair[1]]), pair[2])
				end
			end)
			expect(if ok then "ok" else tostring(problem)):toBe("ok")
			expect(#log):toBe(settled)
			expect(table.concat(log, "|", 1, 2)):toBe("pressed Begin|moved 20,20")
			expect(mouseBefore ~= nil and touchBefore ~= nil):toBe(true)
			expect(pointer.mouse:peek()):toBe(mouseAfter)
			expect(pointer.touch:peek()):toBe(touchAfter)
		end)

		case("pointer-a-failing-listener-does-not-stop-the-next", function(w)
			local pointer = w.pointer()
			local log: { string } = {}
			pointer.pressed(boom)
			pointer.pressed(function(c)
				table.insert(log, `second {c.state}`)
			end)
			w.fireAction("MousePosition", V2.new(10, 68))
			expect(failedOnce(function()
				w.fireAction("MousePrimary", true)
			end)):toBe("false 1")
			expect(table.concat(log, "|")):toBe("second Begin")
			w.fireAction("MousePrimary", false)
		end)

		case("pointer-no-context-parent-is-inert", function(w)
			local pointer = w.pointer()
			expect(w.storage:FindFirstChild("FacetInput")):toBeNil()
			expect(pointer.mouse:peek()):toBeNil()
			expect(pointer.touch:peek()):toBeNil()
			expect(pointer.live:peek()):toBe(false)
			expect(pointer.held("Primary")):toBeNil()
		end, { client = false })

		case("pointer-plugin-host-is-inert", function(w)
			local pointer = w.pointer()
			local window = w.ctx.config.inputParent
			expect(window and window:FindFirstChild("FacetPointer")):toBeNil()
			expect(w.storage:FindFirstChild("FacetInput")):toBeNil()
			expect(pointer.mouse:peek()):toBeNil()
			expect(pointer.live:peek()):toBe(false)
		end, { inputParent = "DockWidgetPluginGui" })

		harness:case("pointer-shared-per-context", function()
			local w = world()
			expect(w.pointer()):toBe(w.pointer())
			local root = Nodes.as(w.storage:FindFirstChild("FacetInput"), "Folder")
			local count = 0
			for _, child in root:GetChildren() do
				count += if child.Name == "FacetPointer" then 1 else 0
			end
			expect(count):toBe(1)
			w.stop()
			expect(root:FindFirstChild("FacetPointer")):toBeNil()
		end)
	end)

	harness:suite("pointer follow", function()
		case("follow-touch-moves-off-and-lifts", function(w)
			local touch = w.event(UIT.Touch, UIS.Begin, V2.new(5, 5))
			w.silence(touch)
			local log: { string } = {}
			local stop = pointerFollow.follow(w.ctx, touch, followHandlers(log))
			touch.UserInputState, touch.Position = UIS.Change, V3.new(500, 400, 0)
			w.fire("InputChanged", touch, true)
			touch.Position = V3.new(900, 700, 0)
			w.fire("InputChanged", touch, true)
			touch.UserInputState = UIS.End
			w.fire("InputEnded", touch, true)
			touch.Position = V3.new(1, 1, 0)
			w.fire("InputChanged", touch, true)
			stop()
			expect(table.concat(log, "|")):toBe("moved 500,400|moved 900,700|ended false 900,700")
		end)

		case("follow-touch-cancel", function(w)
			local touch = w.event(UIT.Touch, UIS.Begin)
			w.silence(touch)
			local result: boolean? = nil
			pointerFollow.follow(w.ctx, touch, {
				moved = noop,
				ended = function(cancelled: boolean)
					result = cancelled
				end,
			})
			touch.UserInputState = UIS.Cancel
			w.fire("InputEnded", touch, false)
			expect(result):toBe(true)
		end)

		case("follow-touch-both-sources-deliver-each-move-and-the-end-once", function(w)
			local touch = w.event(UIT.Touch, UIS.Begin, V2.new(5, 5))
			local other = w.event(UIT.Touch, UIS.Begin, V2.new(50, 50))
			local log: { string } = {}
			local stop = pointerFollow.follow(w.ctx, touch, followHandlers(log))
			touch.UserInputState, touch.Position = UIS.Change, V3.new(500, 400, 0)
			w.fire("InputChanged", touch, true)
			other.Position = V3.new(70, 70, 0)
			w.fire("InputChanged", other, false)
			other.UserInputState = UIS.End
			w.fire("InputEnded", other, false)
			w.fire("InputChanged", touch, true)
			touch.UserInputState = UIS.End
			w.fire("InputEnded", touch, true)
			stop()
			expect(table.concat(log, "|")):toBe("moved 500,400|ended false 500,400")
		end)

		case("follow-touch-property-signals-alone-deliver-the-move-and-the-end", function(w)
			local touch = w.event(UIT.Touch, UIS.Begin, V2.new(5, 5))
			local log: { string } = {}
			pointerFollow.follow(w.ctx, touch, followHandlers(log))
			touch.UserInputState, touch.Position = UIS.Change, V3.new(500, 400, 0)
			touch.UserInputState = UIS.Cancel
			expect(table.concat(log, "|")):toBe("moved 500,400|ended true 500,400")
		end)

		case("follow-touch-connections-live-only-while-following", function(w)
			local function counts(): string
				return `{engineLib.connections(w.input.InputBegan)},{engineLib.connections(w.input.InputChanged)},{engineLib.connections(
					w.input.InputEnded
				)}`
			end
			local base = counts()
			local stopMouse = w.run(function()
				return pointerFollow.follow(w.ctx, w.event(UIT.MouseButton1, UIS.Begin), { moved = noop, ended = noop })
			end)
			expect(counts()):toBe(base)
			stopMouse()
			local stopTouch = pointerFollow.follow(w.ctx, w.event(UIT.Touch, UIS.Begin), { moved = noop, ended = noop })
			expect(counts() ~= base):toBe(true)
			stopTouch()
			expect(counts()):toBe(base)
			local log: { string }, caller = {}, Compose.owner.createChild(w.owner)
			local second = w.event(UIT.Touch, UIS.Begin)
			Compose.withOwner(caller, function()
				pointerFollow.follow(w.ctx, second, {
					moved = function()
						table.insert(log, "moved")
					end,
					ended = function()
						table.insert(log, "ended")
					end,
				})
			end)
			Compose.owner.dispose(caller)
			second.Position = V3.new(9, 9, 0)
			w.fire("InputChanged", second, false)
			expect(counts()):toBe(base)
			expect(#log):toBe(0)
		end)

		case("follow-mouse-moves-through-pointer-and-ends-through-input", function(w)
			local press = w.event(UIT.MouseButton1, UIS.Begin, V2.new(5, 5))
			local log: { string } = {}
			local stop = pointerFollow.follow(w.ctx, press, followHandlers(log))
			local root = assert(w.storage:FindFirstChild("FacetInput"))
			assert(root:FindFirstChild("FacetPointer"))
			press.Position = V3.new(77, 77, 0)
			local position = w.action("MousePosition")
			position:Fire(V2.new(600, 458))
			position:Fire(V2.new(700, 558))
			press.Position, press.UserInputState = V3.new(700, 500, 0), UIS.End
			position:Fire(V2.new(10, 68))
			expect(table.concat(log, "|")):toBe("moved 600,400|moved 700,500|ended false 700,500")
			expect(root:FindFirstChild("FacetPointer")):toBeNil()
			stop()
		end)

		harness:case("follow-mouse-in-an-inert-host-moves-on-the-input-service-only-there", function()
			for _, host in { "plugin", "live" } do
				local w = world(if host == "plugin" then { inputParent = "DockWidgetPluginGui" } else nil)
				local press = w.event(UIT.MouseButton1, UIS.Begin, V2.new(5, 5))
				local log: { string }, changed = {}, engineLib.connections(w.input.InputChanged)
				local stop = pointerFollow.follow(w.ctx, press, followHandlers(log))
				local listening = engineLib.connections(w.input.InputChanged) - changed
				Nodes.fire(w.input.InputChanged, w.event(UIT.MouseMovement, UIS.Change, V2.new(40, 50)), false)
				Nodes.fire(w.input.InputChanged, w.event(UIT.MouseWheel, UIS.Change, V2.new(41, 50)), false)
				press.Position, press.UserInputState = V3.new(40, 50, 0), UIS.End
				Nodes.fire(w.input.InputChanged, w.event(UIT.MouseMovement, UIS.Change, V2.new(90, 90)), false)
				local expected = if host == "plugin" then "1 moved 40,50|ended false 40,50" else "0 ended false 40,50"
				expect(`{host} {listening} {table.concat(log, "|")}`):toBe(`{host} {expected}`)
				expect(engineLib.connections(w.input.InputChanged)):toBe(changed)
				stop()
				w.stop()
			end
		end)

		case("follow-stop-silences", function(w)
			local touch, calls = w.event(UIT.Touch, UIS.Begin), 0
			local bump = function()
				calls += 1
			end
			local stop = pointerFollow.follow(w.ctx, touch, { moved = bump, ended = bump })
			stop()
			touch.Position, touch.UserInputState = V3.new(9, 9, 0), UIS.End
			expect(calls):toBe(0)
		end)

		case("follow-already-ended", function(w)
			local log: { string } = {}
			pointerFollow.follow(w.ctx, w.event(UIT.MouseButton1, UIS.End, V2.new(3, 4)), {
				moved = noop,
				ended = function(cancelled: boolean, at: Vector2)
					table.insert(log, `{cancelled} {at.X},{at.Y}`)
				end,
			})
			expect(table.concat(log, "|")):toBe("false 3,4")
			local root = w.storage:FindFirstChild("FacetInput")
			expect(if root then root:FindFirstChild("FacetPointer") else nil):toBeNil()
		end)

		for _, kind in { "MouseButton1", "Touch" } do
			case(`follow-handlers-run-under-the-caller-owner-{kind}`, function(w)
				local holder = w.engine.new("Folder")
				local press = w.event(if kind == "Touch" then UIT.Touch else UIT.MouseButton1, UIS.Begin, V2.new(5, 5))
				local caller, log, owners = Compose.createOwner(), {}, {}
				Compose.withOwner(caller, function()
					pointerFollow.follow(w.ctx, press, {
						moved = function()
							table.insert(owners, tostring(Compose.currentOwner() == caller))
							if #log == 0 then
								Compose.cleanup(function()
									table.insert(log, "moved cleanup")
								end)
								w.ctx.Host.Folder { Name = "FromMove", Parent = holder }
							end
						end,
						ended = function()
							table.insert(owners, tostring(Compose.currentOwner() == caller))
							Compose.cleanup(function()
								table.insert(log, "ended cleanup")
							end)
							w.ctx.Host.Folder { Name = "FromEnd", Parent = holder }
						end,
					})
				end)
				if kind == "Touch" then
					press.Position = V3.new(50, 50, 0)
				else
					w.fireAction("MousePosition", V2.new(50, 108))
				end
				press.UserInputState = UIS.End
				expect(table.concat(owners, ",")):toBe("true,true")
				expect(#log):toBe(0)
				expect(holder:FindFirstChild("FromMove") ~= nil):toBe(true)
				expect(holder:FindFirstChild("FromEnd") ~= nil):toBe(true)
				Compose.owner.dispose(caller)
				table.sort(log)
				expect(table.concat(log, "|")):toBe("ended cleanup|moved cleanup")
				expect(holder:FindFirstChild("FromMove")):toBeNil()
				expect(holder:FindFirstChild("FromEnd")):toBeNil()
			end)
		end

		case("follow-touch-without-a-caller-owner-runs-handlers-without-one", function(w)
			local press, owners = w.event(UIT.Touch, UIS.Begin, V2.new(5, 5)), {}
			local check = function()
				table.insert(owners, tostring(Compose.currentOwner() == nil))
			end
			pointerFollow.follow(w.ctx, press, { moved = check, ended = check })
			press.Position, press.UserInputState = V3.new(50, 50, 0), UIS.End
			expect(table.concat(owners, ",")):toBe("true,true")
		end)

		case("follow-stops-when-the-caller-owner-ends", function(w)
			local touch, caller, calls = w.event(UIT.Touch, UIS.Begin, V2.new(5, 5)), Compose.createOwner(), 0
			local bump = function()
				calls += 1
			end
			Compose.withOwner(caller, function()
				pointerFollow.follow(w.ctx, touch, { moved = bump, ended = bump })
			end)
			Compose.owner.dispose(caller)
			touch.Position, touch.UserInputState = V3.new(9, 9, 0), UIS.End
			expect(calls):toBe(0)
		end)
	end)

	require("./input_foundation_pointer_consumption")(harness)

	require("./input_foundation_pointer_multi_touch")(harness)
end
