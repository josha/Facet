--!strict
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local activation = require("../src/ui/activation")
local context = require("../src/ui/context")
local arbitration = require("../src/ui/gesture_arbitration")
local multiTouch = require("../src/ui/multi_touch")
local outsidePress = require("../src/ui/outside_press")
local pointerFollow = require("../src/ui/pointer_follow")
local pointerService = require("../src/ui/pointer_service")
local SharedTypes = require("../src/ui/types")
local engineLib = require("./lib/native_engine")
local Nodes = require("./lib/nodes")

return function(harness: Verify.Harness)
	local expect = Verify.expect
	local E, V2, V3 = engineLib.types.Enum, engineLib.types.Vector2, engineLib.types.Vector3
	local UIT, UIS, KC = E.UserInputType, E.UserInputState, E.KeyCode
	local noop: (...unknown) -> () = function() end
	local function boom(): ()
		error("listener-boom")
	end

	type Options = { client: boolean?, inputParent: string? }

	local function world(options: Options?)
		local o: Options = options or {}
		local engine = engineLib.new()
		local runtime = Roblox.createRuntime(engine)
		local model, players, player = engine.new("DataModel"), engine.new("Players"), engine.new("Player")
		players.Parent, player.Parent = model, players
		if o.client ~= false then
			engine.environment.poke(players, "LocalPlayer", player)
		end
		local storage = engine.new("ReplicatedStorage")
		storage.Parent = model
		local gui, input = engine.new("GuiService"), engine.new("UserInputService")
		engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetGuiInset", function()
			return V2.new(0, 58), V2.zero
		end)
		engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetInsetArea", function()
			return engine.types.Rect.new(-47, -58, 800, 600)
		end)
		local config: SharedTypes.Config = {
			types = engine.types,
			guiService = gui,
			services = { GuiService = gui, UserInputService = input, Players = players, ReplicatedStorage = storage },
			motionLevel = "none",
		}
		if o.inputParent then
			local window = engine.new(o.inputParent)
			window.Parent = model
			config.inputParent = window
		end
		local ctx = context(Compose, runtime, config)
		local owner = Compose.createOwner()
		local function run<T>(body: () -> T): T
			return Compose.withOwner(owner, body)
		end
		local function action(name: string): InputAction
			local root = Nodes.as(storage:FindFirstChild("FacetInput"), "Folder")
			local pointer = root and root:FindFirstChild("FacetPointer")
			return Nodes.as(assert(pointer and pointer:FindFirstChild(name), name), "InputAction")
		end
		return {
			engine = engine,
			ctx = ctx,
			input = input,
			gui = gui,
			storage = storage,
			owner = owner,
			run = run,
			pointer = function()
				return run(function()
					return pointerService.pointerOf(ctx)
				end)
			end,
			action = action,
			fireAction = function(name: string, value: unknown)
				action(name):Fire(value)
			end,
			fire = function(name: string, ...: unknown)
				engine.environment.fire(input, name, ...)
			end,
			silence = function(value: InputObject)
				local quiet = engine.environment.newSignal()
				engine.environment.fakeOn(VerifyRoblox.assertInstance(value), "GetPropertyChangedSignal", function()
					return quiet
				end)
			end,
			event = function(kind: Enum.UserInputType, state: Enum.UserInputState, at: Vector2?)
				local value = engine.new("InputObject")
				value.UserInputType, value.UserInputState = kind, state
				local point = at or V2.zero
				value.Position = V3.new(point.X, point.Y, 0)
				return value
			end,
			stop = function()
				Compose.owner.dispose(owner)
				runtime:dispose()
			end,
		}
	end

	type W = typeof(world())

	local function case(name: string, body: (W) -> (), options: Options?)
		harness:case(name, function(t)
			local w = world(options)
			t:defer(w.stop)
			body(w)
		end)
	end

	local function failedOnce(body: () -> ()): string
		local ok, problem = pcall(body)
		local _, count = string.gsub(if ok then "" else tostring(problem), "listener%-boom", "")
		return `{ok} {count}`
	end

	local function followHandlers(log: { string })
		return {
			moved = function(at: Vector2)
				table.insert(log, `moved {at.X},{at.Y}`)
			end,
			ended = function(cancelled: boolean, at: Vector2)
				table.insert(log, `ended {cancelled} {at.X},{at.Y}`)
			end,
		}
	end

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
