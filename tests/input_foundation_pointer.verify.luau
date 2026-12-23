--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")

return function(harness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local SharedTypes = require("../src/ui/types")
	local context = require("../src/ui/context")
	local activation = require("../src/ui/activation")
	local arbitration = require("../src/ui/gesture_arbitration")
	local pointerService = require("../src/ui/pointer_service")
	local pointerFollow = require("../src/ui/pointer_follow")
	local outsidePress = require("../src/ui/outside_press")
	local multiTouch = require("../src/ui/multi_touch")
	local engineLib = require("./lib/native_engine")
	local expect = Verify.expect

	type Options = { client: boolean?, inputParent: string? }

	local function world(options: Options?)
		local o: Options = options or {}
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local E, V2 = engine.types.Enum, engine.types.Vector2
		local model = engine.new("DataModel")
		local players = engine.new("Players")
		players.Parent = model
		local player = engine.new("Player")
		player.Parent = players
		if o.client ~= false then
			engine.environment.poke(players, "LocalPlayer", player)
		end
		local storage = engine.new("ReplicatedStorage")
		storage.Parent = model
		local gui = engine.new("GuiService")
		engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetGuiInset", function()
			return V2.new(0, 58), V2.zero
		end)
		engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetInsetArea", function()
			return engine.types.Rect.new(-47, -58, 800, 600)
		end)
		local input = engine.new("UserInputService")
		local config: SharedTypes.Config = {
			types = engine.types,
			guiService = gui,
			services = {
				GuiService = gui,
				UserInputService = input,
				Players = players,
				ReplicatedStorage = storage,
			},
			motionLevel = "none",
		}
		if o.inputParent then
			local window = engine.new(o.inputParent)
			window.Parent = model
			config.inputParent = window
		end
		local ctx = context(Compose, runtime, config)
		local owner = Compose.createOwner()
		local w = {
			engine = engine,
			ctx = ctx,
			input = input,
			gui = gui,
			storage = storage,
			owner = owner,
			run = function<T>(body: () -> T): T
				return Compose.withOwner(owner, body)
			end,
			action = function(name: string)
				local root = Nodes.as(storage:FindFirstChild("FacetInput"), "Folder")
				local pointer = root and root:FindFirstChild("FacetPointer")
				return assert(pointer and pointer:FindFirstChild(name), name)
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
				value.Position = engine.types.Vector3.new(point.X, point.Y, 0)
				return value
			end,
			stop = function()
				Compose.owner.dispose(owner)
				runtime:dispose()
			end,
		}
		local _ = E
		return w
	end

	local function failedOnce(body: () -> ()): string
		local ok, problem = pcall(body)
		local text = if ok then "" else tostring(problem)
		local _, count = string.gsub(text, "listener%-boom", "")
		return `{ok} {count}`
	end

	harness:suite("FacetPointer", function()
		harness:case("pointer-context-shape", function()
			local w = world()
			w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local E = w.engine.types.Enum
			local root = Nodes.as(w.storage:FindFirstChild("FacetInput"), "Folder")
			local found = Nodes.as(root:FindFirstChild("FacetPointer"), "InputContext")
			expect(found.ClassName):toBe("InputContext")
			expect(found.Priority):toBe(pointerService.INPUT_OBSERVER_PRIORITY)
			expect(pointerService.INPUT_OBSERVER_PRIORITY):toBe(1000000)
			expect(found.Sink):toBe(false)
			local expected = {
				MousePosition = { E.InputActionType.ViewportPosition, E.KeyCode.MousePosition },
				MousePrimary = { E.InputActionType.Bool, E.KeyCode.MouseLeftButton },
				MouseSecondary = { E.InputActionType.Bool, E.KeyCode.MouseRightButton },
				TouchPosition = { E.InputActionType.ViewportPosition, E.KeyCode.TouchPosition },
			}
			local count = 0
			for _, child in found:GetChildren() do
				local spec = expected[child.Name]
				expect(spec ~= nil):toBe(true)
				if spec then
					count += 1
					expect(Nodes.as(child, "InputAction").Type):toBe(spec[1])
					local binding = assert(child:FindFirstChildWhichIsA("InputBinding"))
					expect(binding and binding.KeyCode):toBe(spec[2])
				end
			end
			expect(count):toBe(4)
			w.stop()
		end)

		harness:case("pointer-mouse-gui-coordinates", function()
			local w = world()
			local V2 = w.engine.types.Vector2
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			expect(pointer.mouse:peek()):toBeNil()
			expect(pointer.live:peek()):toBe(true)
			Nodes.as(w.action("MousePosition"), "InputAction"):Fire(V2.new(100, 158))
			expect(pointer.mouse:peek()):toBe(V2.new(100, 100))
			w.stop()
		end)

		harness:case("pointer-touch-m10a-conversion", function()
			local w = world()
			local V2 = w.engine.types.Vector2
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			Nodes.as(w.action("TouchPosition"), "InputAction"):Fire(V2.new(300, 200))
			expect(pointer.touch:peek()):toBe(V2.new(253, 142))
			Nodes.as(w.action("TouchPosition"), "InputAction"):Fire(V2.new(-1, -1))
			expect(pointer.touch:peek()):toBeNil()
			w.stop()
		end)

		harness:case("pointer-press-move-release-contact", function()
			local w = world()
			local V2 = w.engine.types.Vector2
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local log: { string } = {}
			local seen: { pointerService.Contact } = {}
			pointer.pressed(function(contact)
				table.insert(log, `pressed {contact.button} {contact.state} {contact.origin.X},{contact.origin.Y}`)
				table.insert(seen, contact)
			end)
			pointer.moved(function(contact)
				table.insert(log, `moved {contact.state} {contact.position.X},{contact.position.Y}`)
				table.insert(seen, contact)
			end)
			local stopReleased = pointer.released(function(contact)
				table.insert(log, `released {contact.state} {contact.position.X},{contact.position.Y}`)
				table.insert(seen, contact)
			end)
			Nodes.as(w.action("MousePosition"), "InputAction"):Fire(V2.new(10, 68))
			expect(#log):toBe(0)
			Nodes.as(w.action("MousePrimary"), "InputAction"):Fire(true)
			expect(pointer.held("Primary")):toBe(seen[1])
			expect(pointer.held("Secondary")):toBeNil()
			Nodes.as(w.action("MousePosition"), "InputAction"):Fire(V2.new(30, 88))
			Nodes.as(w.action("MousePrimary"), "InputAction"):Fire(false)
			expect(pointer.held("Primary")):toBeNil()
			expect(table.concat(log, "|")):toBe("pressed Primary Begin 10,10|moved Change 30,30|released End 30,30")
			expect(seen[1]):toBe(seen[2])
			expect(seen[2]):toBe(seen[3])
			stopReleased()
			Nodes.as(w.action("MouseSecondary"), "InputAction"):Fire(true)
			Nodes.as(w.action("MouseSecondary"), "InputAction"):Fire(false)
			expect(#log):toBe(4)
			expect(log[4]):toBe("pressed Secondary Begin 30,30")
			w.stop()
		end)

		harness:case("pointer-has-no-wheel-route", function()
			local w = world()
			w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local E = w.engine.types.Enum
			local root = Nodes.as(w.storage:FindFirstChild("FacetInput"), "Folder")
			local found = Nodes.as(root:FindFirstChild("FacetPointer"), "InputContext")
			local wheelBound = false
			for _, node in found:GetDescendants() do
				if node:IsA("InputBinding") and node.KeyCode == E.KeyCode.MouseWheel then
					wheelBound = true
				end
			end
			expect(wheelBound):toBe(false)
			expect(found:FindFirstChild("Wheel")):toBeNil()
			w.stop()
		end)

		harness:case("pointer-skips-a-listener-removed-mid-dispatch", function()
			local w = world()
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local log: { string } = {}
			local stopSecond: () -> () = function() end
			pointer.pressed(function()
				table.insert(log, "first")
				stopSecond()
			end)
			stopSecond = pointer.pressed(function()
				table.insert(log, "second")
			end)
			Nodes.as(w.action("MousePrimary"), "InputAction"):Fire(true)
			Nodes.as(w.action("MousePrimary"), "InputAction"):Fire(false)
			expect(table.concat(log, "|")):toBe("first")
			w.stop()
		end)

		harness:case("pointer-teardown-positions-raise-and-emit-nothing", function()
			local w = world()
			local V2 = w.engine.types.Vector2
			local user = Compose.owner.createChild(w.owner)
			local pointer = Compose.withOwner(user, function()
				return pointerService.pointerOf(w.ctx)
			end)
			local log: { string } = {}
			pointer.pressed(function(contact)
				table.insert(log, `pressed {contact.state}`)
			end)
			pointer.moved(function(contact)
				table.insert(log, `moved {contact.position.X},{contact.position.Y}`)
			end)
			pointer.released(function(contact)
				table.insert(log, `released {contact.state}`)
			end)
			local actions = {}
			for _, name in { "MousePosition", "TouchPosition", "MousePrimary", "MouseSecondary" } do
				actions[name] = w.action(name)
			end
			actions.MousePosition:Fire(V2.new(10, 68))
			actions.MousePrimary:Fire(true)
			actions.MousePosition:Fire(V2.new(20, 78))
			actions.TouchPosition:Fire(V2.new(30, 40))
			local mouseBefore, touchBefore = pointer.mouse:peek(), pointer.touch:peek()
			local teardown: { string } = {}
			local pointerContext = assert(actions.MousePosition.Parent)
			pointerContext.Destroying:Connect(function()
				for _, name in { "MousePosition", "TouchPosition" } do
					local ok, problem = pcall(function()
						w.engine.environment.fire(
							VerifyRoblox.assertInstance(actions[name]),
							"StateChanged",
							V2.new(-1, -1)
						)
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
				local fire = w.engine.environment.fire
				fire(VerifyRoblox.assertInstance(actions.MousePosition), "StateChanged", V2.new(-1, -1))
				fire(VerifyRoblox.assertInstance(actions.TouchPosition), "StateChanged", V2.new(-1, -1))
				fire(VerifyRoblox.assertInstance(actions.MousePrimary), "Released")
				fire(VerifyRoblox.assertInstance(actions.MousePrimary), "Pressed")
				fire(VerifyRoblox.assertInstance(actions.MouseSecondary), "Pressed")
				fire(VerifyRoblox.assertInstance(actions.MouseSecondary), "Released")
			end)
			expect(if ok then "ok" else tostring(problem)):toBe("ok")
			expect(#log):toBe(settled)
			expect(table.concat(log, "|", 1, 2)):toBe("pressed Begin|moved 20,20")
			expect(mouseBefore ~= nil and touchBefore ~= nil):toBe(true)
			expect(pointer.mouse:peek()):toBe(mouseAfter)
			expect(pointer.touch:peek()):toBe(touchAfter)
			w.stop()
		end)

		harness:case("pointer-a-failing-listener-does-not-stop-the-next", function()
			local w = world()
			local V2 = w.engine.types.Vector2
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local log: { string } = {}
			pointer.pressed(function()
				error("listener-boom")
			end)
			pointer.pressed(function(contact)
				table.insert(log, `second {contact.state}`)
			end)
			Nodes.as(w.action("MousePosition"), "InputAction"):Fire(V2.new(10, 68))
			expect(failedOnce(function()
				Nodes.as(w.action("MousePrimary"), "InputAction"):Fire(true)
			end)):toBe("false 1")
			expect(table.concat(log, "|")):toBe("second Begin")
			Nodes.as(w.action("MousePrimary"), "InputAction"):Fire(false)
			w.stop()
		end)

		harness:case("pointer-no-context-parent-is-inert", function()
			local w = world({ client = false })
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			expect(w.storage:FindFirstChild("FacetInput")):toBeNil()
			expect(pointer.mouse:peek()):toBeNil()
			expect(pointer.touch:peek()):toBeNil()
			expect(pointer.live:peek()):toBe(false)
			expect(pointer.held("Primary")):toBeNil()
			w.stop()
		end)

		harness:case("pointer-plugin-host-is-inert", function()
			local w = world({ inputParent = "DockWidgetPluginGui" })
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local window = w.ctx.config.inputParent
			expect(window and window:FindFirstChild("FacetPointer")):toBeNil()
			expect(w.storage:FindFirstChild("FacetInput")):toBeNil()
			expect(pointer.mouse:peek()):toBeNil()
			expect(pointer.live:peek()):toBe(false)
			w.stop()
		end)

		harness:case("pointer-shared-per-context", function()
			local w = world()
			local first = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local second = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			expect(first):toBe(second)
			local root = Nodes.as(w.storage:FindFirstChild("FacetInput"), "Folder")
			local count = 0
			for _, child in root:GetChildren() do
				if child.Name == "FacetPointer" then
					count += 1
				end
			end
			expect(count):toBe(1)
			w.stop()
			expect(root:FindFirstChild("FacetPointer")):toBeNil()
		end)
	end)

	harness:suite("pointer follow", function()
		harness:case("follow-touch-moves-off-and-lifts", function()
			local w = world()
			local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
			local touch = w.event(E.UserInputType.Touch, E.UserInputState.Begin, V2.new(5, 5))
			w.silence(touch)
			local log: { string } = {}
			local stop = pointerFollow.follow(w.ctx, touch, {
				moved = function(at: Vector2)
					table.insert(log, `moved {at.X},{at.Y}`)
				end,
				ended = function(cancelled: boolean, at: Vector2)
					table.insert(log, `ended {cancelled} {at.X},{at.Y}`)
				end,
			})
			touch.UserInputState = E.UserInputState.Change
			touch.Position = V3.new(500, 400, 0)
			w.engine.environment.fire(w.input, "InputChanged", touch, true)
			touch.Position = V3.new(900, 700, 0)
			w.engine.environment.fire(w.input, "InputChanged", touch, true)
			touch.UserInputState = E.UserInputState.End
			w.engine.environment.fire(w.input, "InputEnded", touch, true)
			touch.Position = V3.new(1, 1, 0)
			w.engine.environment.fire(w.input, "InputChanged", touch, true)
			stop()
			expect(table.concat(log, "|")):toBe("moved 500,400|moved 900,700|ended false 900,700")
			w.stop()
		end)

		harness:case("follow-touch-cancel", function()
			local w = world()
			local E = w.engine.types.Enum
			local touch = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			w.silence(touch)
			local result: boolean? = nil
			pointerFollow.follow(w.ctx, touch, {
				moved = function() end,
				ended = function(cancelled: boolean)
					result = cancelled
				end,
			})
			touch.UserInputState = E.UserInputState.Cancel
			w.engine.environment.fire(w.input, "InputEnded", touch, false)
			expect(result):toBe(true)
			w.stop()
		end)

		harness:case("follow-touch-both-sources-deliver-each-move-and-the-end-once", function()
			local w = world()
			local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
			local touch = w.event(E.UserInputType.Touch, E.UserInputState.Begin, V2.new(5, 5))
			local other = w.event(E.UserInputType.Touch, E.UserInputState.Begin, V2.new(50, 50))
			local log: { string } = {}
			local stop = pointerFollow.follow(w.ctx, touch, {
				moved = function(at: Vector2)
					table.insert(log, `moved {at.X},{at.Y}`)
				end,
				ended = function(cancelled: boolean, at: Vector2)
					table.insert(log, `ended {cancelled} {at.X},{at.Y}`)
				end,
			})
			touch.UserInputState = E.UserInputState.Change
			touch.Position = V3.new(500, 400, 0)
			w.engine.environment.fire(w.input, "InputChanged", touch, true)
			other.Position = V3.new(70, 70, 0)
			w.engine.environment.fire(w.input, "InputChanged", other, false)
			other.UserInputState = E.UserInputState.End
			w.engine.environment.fire(w.input, "InputEnded", other, false)
			w.engine.environment.fire(w.input, "InputChanged", touch, true)
			touch.UserInputState = E.UserInputState.End
			w.engine.environment.fire(w.input, "InputEnded", touch, true)
			stop()
			expect(table.concat(log, "|")):toBe("moved 500,400|ended false 500,400")
			w.stop()
		end)

		harness:case("follow-touch-property-signals-alone-deliver-the-move-and-the-end", function()
			local w = world()
			local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
			local touch = w.event(E.UserInputType.Touch, E.UserInputState.Begin, V2.new(5, 5))
			local log: { string } = {}
			pointerFollow.follow(w.ctx, touch, {
				moved = function(at: Vector2)
					table.insert(log, `moved {at.X},{at.Y}`)
				end,
				ended = function(cancelled: boolean, at: Vector2)
					table.insert(log, `ended {cancelled} {at.X},{at.Y}`)
				end,
			})
			touch.UserInputState = E.UserInputState.Change
			touch.Position = V3.new(500, 400, 0)
			touch.UserInputState = E.UserInputState.Cancel
			expect(table.concat(log, "|")):toBe("moved 500,400|ended true 500,400")
			w.stop()
		end)

		harness:case("follow-touch-connections-live-only-while-following", function()
			local w = world()
			local E = w.engine.types.Enum
			local function counts(): string
				return `{engineLib.connections(w.input.InputBegan)},{engineLib.connections(w.input.InputChanged)},{engineLib.connections(
					w.input.InputEnded
				)}`
			end
			local base = counts()
			local mouse = w.event(E.UserInputType.MouseButton1, E.UserInputState.Begin)
			local stopMouse = w.run(function()
				return pointerFollow.follow(w.ctx, mouse, { moved = function() end, ended = function() end })
			end)
			expect(counts()):toBe(base)
			stopMouse()
			local touch = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			local stopTouch = pointerFollow.follow(w.ctx, touch, { moved = function() end, ended = function() end })
			expect(counts() ~= base):toBe(true)
			stopTouch()
			expect(counts()):toBe(base)
			local log: { string } = {}
			local caller = Compose.owner.createChild(w.owner)
			local second = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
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
			second.Position = w.engine.types.Vector3.new(9, 9, 0)
			w.engine.environment.fire(w.input, "InputChanged", second, false)
			expect(counts()):toBe(base)
			expect(#log):toBe(0)
			w.stop()
		end)

		harness:case("follow-mouse-moves-through-pointer-and-ends-through-input", function()
			local w = world()
			local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
			local press = w.event(E.UserInputType.MouseButton1, E.UserInputState.Begin, V2.new(5, 5))
			local log: { string } = {}
			local stop = pointerFollow.follow(w.ctx, press, {
				moved = function(at: Vector2)
					table.insert(log, `moved {at.X},{at.Y}`)
				end,
				ended = function(cancelled: boolean, at: Vector2)
					table.insert(log, `ended {cancelled} {at.X},{at.Y}`)
				end,
			})
			local root = assert(w.storage:FindFirstChild("FacetInput"))
			assert(root:FindFirstChild("FacetPointer"))
			press.Position = V3.new(77, 77, 0)
			local position = Nodes.as(w.action("MousePosition"), "InputAction")
			position:Fire(V2.new(600, 458))
			Nodes.as(w.action("MousePosition"), "InputAction"):Fire(V2.new(700, 558))
			press.Position = V3.new(700, 500, 0)
			press.UserInputState = E.UserInputState.End
			position:Fire(V2.new(10, 68))
			expect(table.concat(log, "|")):toBe("moved 600,400|moved 700,500|ended false 700,500")
			expect(root:FindFirstChild("FacetPointer")):toBeNil()
			stop()
			w.stop()
		end)

		harness:case("follow-mouse-in-an-inert-host-moves-on-the-input-service-only-there", function()
			for _, host in { "plugin", "live" } do
				local w = world(if host == "plugin" then { inputParent = "DockWidgetPluginGui" } else nil)
				local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
				local press = w.event(E.UserInputType.MouseButton1, E.UserInputState.Begin, V2.new(5, 5))
				local log: { string } = {}
				local changed = engineLib.connections(w.input.InputChanged)
				local stop = pointerFollow.follow(w.ctx, press, {
					moved = function(at: Vector2)
						table.insert(log, `moved {at.X},{at.Y}`)
					end,
					ended = function(cancelled: boolean, at: Vector2)
						table.insert(log, `ended {cancelled} {at.X},{at.Y}`)
					end,
				})
				local listening = engineLib.connections(w.input.InputChanged) - changed
				Nodes.fire(
					w.input.InputChanged,
					w.event(E.UserInputType.MouseMovement, E.UserInputState.Change, V2.new(40, 50)),
					false
				)
				Nodes.fire(
					w.input.InputChanged,
					w.event(E.UserInputType.MouseWheel, E.UserInputState.Change, V2.new(41, 50)),
					false
				)
				press.Position = V3.new(40, 50, 0)
				press.UserInputState = E.UserInputState.End
				Nodes.fire(
					w.input.InputChanged,
					w.event(E.UserInputType.MouseMovement, E.UserInputState.Change, V2.new(90, 90)),
					false
				)
				if host == "plugin" then
					expect(`{host} {listening} {table.concat(log, "|")}`):toBe(`{host} 1 moved 40,50|ended false 40,50`)
				else
					expect(`{host} {listening} {table.concat(log, "|")}`):toBe(`{host} 0 ended false 40,50`)
				end
				expect(engineLib.connections(w.input.InputChanged)):toBe(changed)
				stop()
				w.stop()
			end
		end)

		harness:case("follow-stop-silences", function()
			local w = world()
			local E, V3 = w.engine.types.Enum, w.engine.types.Vector3
			local touch = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			local calls = 0
			local stop = pointerFollow.follow(w.ctx, touch, {
				moved = function()
					calls += 1
				end,
				ended = function()
					calls += 1
				end,
			})
			stop()
			touch.Position = V3.new(9, 9, 0)
			touch.UserInputState = E.UserInputState.End
			expect(calls):toBe(0)
			w.stop()
		end)

		harness:case("follow-already-ended", function()
			local w = world()
			local E, V2 = w.engine.types.Enum, w.engine.types.Vector2
			local press = w.event(E.UserInputType.MouseButton1, E.UserInputState.End, V2.new(3, 4))
			local log: { string } = {}
			pointerFollow.follow(w.ctx, press, {
				moved = function() end,
				ended = function(cancelled: boolean, at: Vector2)
					table.insert(log, `{cancelled} {at.X},{at.Y}`)
				end,
			})
			expect(table.concat(log, "|")):toBe("false 3,4")
			local root = w.storage:FindFirstChild("FacetInput")
			expect(if root then root:FindFirstChild("FacetPointer") else nil):toBeNil()
			w.stop()
		end)

		for _, kind in { "MouseButton1", "Touch" } do
			harness:case(`follow-handlers-run-under-the-caller-owner-{kind}`, function()
				local w = world()
				local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
				local holder = w.engine.new("Folder")
				local press = w.event(
					if kind == "Touch" then E.UserInputType.Touch else E.UserInputType.MouseButton1,
					E.UserInputState.Begin,
					V2.new(5, 5)
				)
				local caller = Compose.createOwner()
				local log: { string } = {}
				local owners: { string } = {}
				Compose.withOwner(caller, function()
					pointerFollow.follow(w.ctx, press, {
						moved = function()
							table.insert(owners, tostring(Compose.currentOwner() == caller))
							if #log == 0 then
								Compose.cleanup(function()
									table.insert(log, "moved cleanup")
								end)
								w.ctx.Host.Folder({ Name = "FromMove", Parent = holder })
							end
						end,
						ended = function()
							table.insert(owners, tostring(Compose.currentOwner() == caller))
							Compose.cleanup(function()
								table.insert(log, "ended cleanup")
							end)
							w.ctx.Host.Folder({ Name = "FromEnd", Parent = holder })
						end,
					})
				end)
				if kind == "Touch" then
					press.Position = V3.new(50, 50, 0)
				else
					Nodes.as(w.action("MousePosition"), "InputAction"):Fire(V2.new(50, 108))
				end
				press.UserInputState = E.UserInputState.End
				expect(table.concat(owners, ",")):toBe("true,true")
				expect(#log):toBe(0)
				expect(holder:FindFirstChild("FromMove") ~= nil):toBe(true)
				expect(holder:FindFirstChild("FromEnd") ~= nil):toBe(true)
				Compose.owner.dispose(caller)
				table.sort(log)
				expect(table.concat(log, "|")):toBe("ended cleanup|moved cleanup")
				expect(holder:FindFirstChild("FromMove")):toBeNil()
				expect(holder:FindFirstChild("FromEnd")):toBeNil()
				w.stop()
			end)
		end

		harness:case("follow-touch-without-a-caller-owner-runs-handlers-without-one", function()
			local w = world()
			local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
			local press = w.event(E.UserInputType.Touch, E.UserInputState.Begin, V2.new(5, 5))
			local owners: { string } = {}
			pointerFollow.follow(w.ctx, press, {
				moved = function()
					table.insert(owners, tostring(Compose.currentOwner() == nil))
				end,
				ended = function()
					table.insert(owners, tostring(Compose.currentOwner() == nil))
				end,
			})
			press.Position = V3.new(50, 50, 0)
			press.UserInputState = E.UserInputState.End
			expect(table.concat(owners, ",")):toBe("true,true")
			w.stop()
		end)

		harness:case("follow-stops-when-the-caller-owner-ends", function()
			local w = world()
			local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
			local touch = w.event(E.UserInputType.Touch, E.UserInputState.Begin, V2.new(5, 5))
			local caller = Compose.createOwner()
			local calls = 0
			Compose.withOwner(caller, function()
				pointerFollow.follow(w.ctx, touch, {
					moved = function()
						calls += 1
					end,
					ended = function()
						calls += 1
					end,
				})
			end)
			Compose.owner.dispose(caller)
			touch.Position = V3.new(9, 9, 0)
			touch.UserInputState = E.UserInputState.End
			expect(calls):toBe(0)
			w.stop()
		end)
	end)

	harness:suite("activation consumption lifecycle", function()
		harness:case("consume-clears-at-the-next-begin-and-not-before", function()
			local w = world()
			local E = w.engine.types.Enum
			local press = w.event(E.UserInputType.MouseButton1, E.UserInputState.Begin)
			activation.consume(press)
			expect(activation.consumed(press)):toBe(true)
			press.UserInputState = E.UserInputState.End
			expect(activation.consumed(press)):toBe(true)
			press.UserInputState = E.UserInputState.Begin
			expect(activation.consumed(press)):toBe(false)
			press.UserInputState = E.UserInputState.End
			expect(activation.consumed(press)):toBe(false)
			w.stop()
		end)

		harness:case("consume-touch-change-then-lift", function()
			local w = world()
			local E = w.engine.types.Enum
			local touch = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			touch.UserInputState = E.UserInputState.Change
			activation.consume(touch)
			touch.UserInputState = E.UserInputState.End
			expect(activation.consumed(touch)):toBe(true)
			w.stop()
		end)

		harness:case("consume-after-release-clears-at-next-begin", function()
			local w = world()
			local E = w.engine.types.Enum
			local press = w.event(E.UserInputType.MouseButton1, E.UserInputState.End)
			activation.consume(press)
			expect(activation.consumed(press)):toBe(true)
			press.UserInputState = E.UserInputState.Begin
			expect(activation.consumed(press)):toBe(false)
			w.stop()
		end)

		harness:case("consume-coexists-with-uis-release", function()
			local w = world()
			local E = w.engine.types.Enum
			local press = w.event(E.UserInputType.MouseButton1, E.UserInputState.Begin)
			local releases = 0
			local connection = w.input.InputBegan:Connect(function(event: InputObject)
				releases += 1
				activation.release(event)
			end)
			activation.consume(press)
			press.UserInputState = E.UserInputState.End
			w.engine.environment.fire(w.input, "InputBegan", press)
			expect(releases):toBe(1)
			expect(activation.consumed(press)):toBe(false)
			press.UserInputState = E.UserInputState.Begin
			expect(activation.consumed(press)):toBe(false)
			activation.consume(press)
			press.UserInputState = E.UserInputState.End
			press.UserInputState = E.UserInputState.Begin
			expect(activation.consumed(press)):toBe(false)
			w.engine.environment.fire(w.input, "InputBegan", press)
			expect(activation.consumed(press)):toBe(false)
			activation.consume(press)
			activation.release(press)
			expect(activation.consumed(press)):toBe(false)
			connection:Disconnect()
			w.stop()
		end)

		harness:case("consume-keeps-one-connection-per-input", function()
			local w = world()
			local E = w.engine.types.Enum
			local press = w.event(E.UserInputType.MouseButton1, E.UserInputState.End)
			activation.consume(press)
			local before = w.engine.census().connections
			for _ = 1, 50 do
				press.UserInputState = E.UserInputState.Begin
				activation.consume(press)
				press.UserInputState = E.UserInputState.End
				expect(activation.consumed(press)):toBe(true)
			end
			expect(w.engine.census().connections):toBe(before)
			press.UserInputState = E.UserInputState.Begin
			expect(activation.consumed(press)):toBe(false)
			expect(w.engine.census().connections):toBe(before - 1)
			activation.consume(press)
			activation.consume(press)
			expect(w.engine.census().connections):toBe(before)
			activation.release(press)
			expect(w.engine.census().connections):toBe(before - 1)
			w.stop()
		end)

		harness:case("consume-plain-values-clear-only-by-release", function()
			local w = world()
			local E = w.engine.types.Enum
			local value = { UserInputType = E.UserInputType.MouseButton1, UserInputState = E.UserInputState.Begin }
			activation.consume(value)
			value.UserInputState = E.UserInputState.End
			value.UserInputState = E.UserInputState.Begin
			expect(activation.consumed(value)):toBe(true)
			activation.release(value)
			expect(activation.consumed(value)):toBe(false)
			activation.consume(nil)
			expect(activation.consumed(nil)):toBe(false)
			w.stop()
		end)
	end)

	harness:suite("arbiter contacts", function()
		harness:case("arbiter-shares-input-objects-and-pointer-contacts", function()
			local w = world()
			local E, V2 = w.engine.types.Enum, w.engine.types.Vector2
			local surface = w.engine.new("Frame")
			local part = w.engine.new("Part")
			local press = w.event(E.UserInputType.MouseButton1, E.UserInputState.Begin)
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
			w.stop()
		end)
	end)

	harness:suite("outside press fallback", function()
		harness:case("outside-observe-pointer-presses-only", function()
			local w = world()
			local E = w.engine.types.Enum
			local log: { string } = {}
			local stop = outsidePress.observe(w.ctx, function(event, processed, phase)
				table.insert(log, `{event.UserInputType.Name} {processed} {phase}`)
			end)
			local function fire(name: string, kind: Enum.UserInputType, processed: boolean)
				w.engine.environment.fire(w.input, name, w.event(kind, E.UserInputState.Begin), processed)
			end
			fire("InputBegan", E.UserInputType.MouseButton1, true)
			fire("InputEnded", E.UserInputType.MouseButton1, false)
			fire("InputBegan", E.UserInputType.Touch, false)
			fire("InputBegan", E.UserInputType.MouseButton3, false)
			fire("InputBegan", E.UserInputType.Keyboard, false)
			fire("InputBegan", E.UserInputType.MouseMovement, false)
			stop()
			fire("InputBegan", E.UserInputType.MouseButton2, false)
			expect(table.concat(log, "|")):toBe(
				"MouseButton1 true Begin|MouseButton1 false End|Touch false Begin|MouseButton3 false Begin"
			)
			w.stop()
		end)

		harness:case("outside-skips-an-observer-removed-mid-dispatch", function()
			local w = world()
			local E = w.engine.types.Enum
			local log: { string } = {}
			local stopSecond: () -> () = function() end
			local stopStart: () -> () = function() end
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
			w.engine.environment.fire(
				w.input,
				"InputBegan",
				w.event(E.UserInputType.MouseButton1, E.UserInputState.Begin),
				false
			)
			w.engine.environment.fire(
				w.input,
				"InputBegan",
				w.event(E.UserInputType.Keyboard, E.UserInputState.Begin),
				false
			)
			expect(table.concat(log, "|")):toBe("began MouseButton1|first|began Keyboard")
			stopFirst()
			stopEarly()
			w.stop()
		end)

		harness:case("outside-a-failing-listener-does-not-stop-the-next", function()
			local w = world()
			local E = w.engine.types.Enum
			local log: { string } = {}
			local stops: { () -> () } = {
				outsidePress.began(w.ctx, function()
					error("listener-boom")
				end),
				outsidePress.began(w.ctx, function()
					table.insert(log, "began")
				end),
				outsidePress.observe(w.ctx, function()
					error("listener-boom")
				end),
				outsidePress.observe(w.ctx, function(_, _, phase)
					table.insert(log, `observe {phase}`)
				end),
				outsidePress.wheel(w.ctx, function()
					error("listener-boom")
				end),
				outsidePress.wheel(w.ctx, function()
					table.insert(log, "wheel")
				end),
			}
			local press = w.event(E.UserInputType.MouseButton1, E.UserInputState.Begin)
			expect(failedOnce(function()
				w.engine.environment.fire(w.input, "InputBegan", press, false)
			end)):toBe("false 2")
			expect(failedOnce(function()
				w.engine.environment.fire(w.input, "InputEnded", press, false)
			end)):toBe("false 1")
			expect(failedOnce(function()
				w.engine.environment.fire(
					w.input,
					"InputChanged",
					w.event(E.UserInputType.MouseWheel, E.UserInputState.Change),
					false
				)
			end)):toBe("false 1")
			expect(table.concat(log, "|")):toBe("began|observe Begin|observe End|wheel")
			for _, stop in stops do
				stop()
			end
			w.stop()
		end)

		harness:case("outside-held-seeds-and-tracks-buttons", function()
			local w = world()
			local E = w.engine.types.Enum
			local seeded = w.event(E.UserInputType.MouseButton2, E.UserInputState.Begin)
			w.engine.environment.fakeOn(VerifyRoblox.assertInstance(w.input), "GetMouseButtonsPressed", function()
				return { seeded }
			end)
			local held = w.run(function()
				return outsidePress.held(w.ctx)
			end)
			expect(held:peek()):toBe(true)
			local first = w.event(E.UserInputType.MouseButton1, E.UserInputState.Begin)
			w.engine.environment.fire(w.input, "InputBegan", first, false)
			w.engine.environment.fire(w.input, "InputEnded", seeded, false)
			expect(held:peek()):toBe(true)
			w.engine.environment.fire(w.input, "InputEnded", first, true)
			expect(held:peek()):toBe(false)
			w.engine.environment.fire(w.input, "InputBegan", w.event(E.UserInputType.Touch, E.UserInputState.Begin))
			expect(held:peek()):toBe(false)
			w.stop()
		end)

		harness:case("outside-wheel-passes-the-event-and-processed-flag", function()
			local w = world()
			local E = w.engine.types.Enum
			local got: { string } = {}
			local stop = outsidePress.wheel(w.ctx, function(event, processed)
				table.insert(got, `{event.Position.Z} {processed}`)
			end)
			local notch = w.event(E.UserInputType.MouseWheel, E.UserInputState.Change)
			notch.Position = w.engine.types.Vector3.new(4, 5, -0.25)
			w.engine.environment.fire(w.input, "InputChanged", notch, true)
			notch.Position = w.engine.types.Vector3.new(4, 5, 1)
			w.engine.environment.fire(w.input, "InputChanged", notch, false)
			expect(table.concat(got, "|")):toBe("-0.25 true|1 false")
			stop()
			w.stop()
		end)

		harness:case("outside-wheel-and-one-connection-set", function()
			local w = world()
			local E = w.engine.types.Enum
			local otherConfig: SharedTypes.Config =
				{ types = w.engine.types, services = { UserInputService = w.input } }
			local other = context(Compose, Roblox.createRuntime(w.engine), otherConfig)
			local base = w.engine.census().connections
			local wheels = 0
			local stopWheel = outsidePress.wheel(w.ctx, function()
				wheels += 1
			end)
			local withOne = w.engine.census().connections
			expect(withOne - base):toBe(3)
			local stopObserve = outsidePress.observe(w.ctx, function() end)
			local stopOther = outsidePress.observe(other, function() end)
			expect(w.engine.census().connections):toBe(withOne)
			w.engine.environment.fire(
				w.input,
				"InputChanged",
				w.event(E.UserInputType.MouseWheel, E.UserInputState.Change)
			)
			w.engine.environment.fire(
				w.input,
				"InputChanged",
				w.event(E.UserInputType.MouseMovement, E.UserInputState.Change)
			)
			expect(wheels):toBe(1)
			stopWheel()
			stopObserve()
			stopOther()
			stopOther()
			expect(w.engine.census().connections):toBe(base)
			w.stop()
		end)
	end)

	harness:suite("multi touch fallback", function()
		harness:case("multi-touch-contacts-touch-only", function()
			local w = world()
			local E = w.engine.types.Enum
			local log: { string } = {}
			local stop = multiTouch.contacts(w.ctx, function(event, processed, phase)
				table.insert(log, `{event.UserInputType.Name} {processed} {phase}`)
			end)
			local touch = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			w.engine.environment.fire(w.input, "InputBegan", touch, true)
			w.engine.environment.fire(w.input, "InputChanged", touch, false)
			w.engine.environment.fire(w.input, "InputEnded", touch, false)
			w.engine.environment.fire(
				w.input,
				"InputBegan",
				w.event(E.UserInputType.MouseButton1, E.UserInputState.Begin),
				false
			)
			stop()
			w.engine.environment.fire(w.input, "InputBegan", touch, false)
			expect(table.concat(log, "|")):toBe("Touch true Begin|Touch false Change|Touch false End")
			w.stop()
		end)

		harness:case("multi-touch-skips-a-listener-removed-mid-dispatch", function()
			local w = world()
			local E = w.engine.types.Enum
			local log: { string } = {}
			local stopSecond: () -> () = function() end
			local stopFirst = multiTouch.contacts(w.ctx, function()
				table.insert(log, "first")
				stopSecond()
			end)
			stopSecond = multiTouch.contacts(w.ctx, function()
				table.insert(log, "second")
			end)
			local stopPan: () -> () = function() end
			local stopPanFirst = multiTouch.pan(w.ctx, function()
				table.insert(log, "pan first")
				stopPan()
			end)
			stopPan = multiTouch.pan(w.ctx, function()
				table.insert(log, "pan second")
			end)
			local stopPinch: () -> () = function() end
			local stopPinchFirst = multiTouch.pinch(w.ctx, function()
				table.insert(log, "pinch first")
				stopPinch()
			end)
			stopPinch = multiTouch.pinch(w.ctx, function()
				table.insert(log, "pinch second")
			end)
			w.engine.environment.fire(
				w.input,
				"InputBegan",
				w.event(E.UserInputType.Touch, E.UserInputState.Begin),
				false
			)
			w.engine.environment.fire(
				w.input,
				"TouchPan",
				{},
				w.engine.types.Vector2.zero,
				w.engine.types.Vector2.zero,
				E.UserInputState.Begin,
				false
			)
			w.engine.environment.fire(w.input, "TouchPinch", {}, 1, 0, E.UserInputState.Begin, false)
			expect(table.concat(log, "|")):toBe("first|pan first|pinch first")
			stopFirst()
			stopPanFirst()
			stopPinchFirst()
			w.stop()
		end)

		harness:case("multi-touch-a-failing-listener-does-not-stop-the-next", function()
			local w = world()
			local E = w.engine.types.Enum
			local log: { string } = {}
			local stops: { () -> () } = {
				multiTouch.contacts(w.ctx, function()
					error("listener-boom")
				end),
				multiTouch.contacts(w.ctx, function(_, _, phase)
					table.insert(log, `contact {phase}`)
				end),
				multiTouch.pan(w.ctx, function()
					error("listener-boom")
				end),
				multiTouch.pan(w.ctx, function()
					table.insert(log, "pan")
				end),
				multiTouch.pinch(w.ctx, function()
					error("listener-boom")
				end),
				multiTouch.pinch(w.ctx, function()
					table.insert(log, "pinch")
				end),
			}
			local zero = w.engine.types.Vector2.zero
			expect(failedOnce(function()
				w.engine.environment.fire(
					w.input,
					"InputBegan",
					w.event(E.UserInputType.Touch, E.UserInputState.Begin),
					false
				)
			end)):toBe("false 1")
			expect(failedOnce(function()
				w.engine.environment.fire(w.input, "TouchPan", {}, zero, zero, E.UserInputState.Begin, false)
			end)):toBe("false 1")
			expect(failedOnce(function()
				w.engine.environment.fire(w.input, "TouchPinch", {}, 1, 0, E.UserInputState.Begin, false)
			end)):toBe("false 1")
			expect(table.concat(log, "|")):toBe("contact Begin|pan|pinch")
			for _, stop in stops do
				stop()
			end
			w.stop()
		end)

		harness:case("multi-touch-track-a-failing-watcher-does-not-stop-the-next-tracker", function()
			local w = world()
			local E = w.engine.types.Enum
			local firstOwner = Compose.createOwner()
			local secondOwner = Compose.createOwner()
			Compose.withOwner(firstOwner, function()
				local fingers = multiTouch.track(w.ctx)
				Compose.watch(function(use: Compose.Use)
					if not use(fingers.free) or use(fingers.lifted) then
						error("listener-boom")
					end
				end)
			end)
			local second = Compose.withOwner(secondOwner, function()
				return multiTouch.track(w.ctx)
			end)
			local one = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			expect(failedOnce(function()
				w.engine.environment.fire(w.input, "TouchStarted", one, false)
			end)):toBe("false 1")
			expect(second.free:peek()):toBe(false)
			expect(failedOnce(function()
				w.engine.environment.fire(w.input, "TouchEnded", one, false)
			end)):toBe("false 1")
			expect(second.free:peek()):toBe(true)
			expect(second.lifted:peek()):toBe(true)
			Compose.owner.dispose(firstOwner)
			Compose.owner.dispose(secondOwner)
			w.stop()
		end)
		harness:case("long-press-and-movement-a-failing-listener-does-not-stop-the-next", function()
			local w = world({ inputParent = "DockWidgetPluginGui" })
			local E, V2 = w.engine.types.Enum, w.engine.types.Vector2
			local log: { string } = {}
			local stops: { () -> () } = {
				multiTouch.longPress(w.ctx, function()
					error("listener-boom")
				end),
				multiTouch.longPress(w.ctx, function(_, state)
					table.insert(log, `long {state.Name}`)
				end),
				outsidePress.movement(w.ctx, function()
					error("listener-boom")
				end),
				outsidePress.movement(w.ctx, function(at: Vector2)
					table.insert(log, `moved {at.X},{at.Y}`)
				end),
			}
			expect(failedOnce(function()
				w.engine.environment.fire(w.input, "TouchLongPress", { V2.zero }, E.UserInputState.Begin, false)
			end)):toBe("false 1")
			expect(failedOnce(function()
				w.engine.environment.fire(
					w.input,
					"InputChanged",
					w.event(E.UserInputType.MouseMovement, E.UserInputState.Change, V2.new(7, 9)),
					false
				)
			end)):toBe("false 1")
			expect(table.concat(log, "|")):toBe("long Begin|moved 7,9")
			for _, stop in stops do
				stop()
			end
			w.stop()
		end)

		harness:case("multi-touch-track-skips-a-tracker-disposed-mid-dispatch", function()
			local w = world()
			local E = w.engine.types.Enum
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
			local one = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			w.engine.environment.fire(w.input, "TouchStarted", one, false)
			expect(first.free:peek()):toBe(false)
			expect(second.free:peek()):toBe(true)
			local thirdOwner = Compose.createOwner()
			local fourthOwner = Compose.createOwner()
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
			w.engine.environment.fire(w.input, "TouchEnded", one, false)
			expect(first.lifted:peek()):toBe(true)
			expect(third.lifted:peek()):toBe(true)
			expect(fourth.lifted:peek()):toBe(false)
			Compose.owner.dispose(thirdOwner)
			w.stop()
		end)

		harness:case("multi-touch-track-counts-fingers-and-lifts", function()
			local w = world()
			local E = w.engine.types.Enum
			local fingers = w.run(function()
				return multiTouch.track(w.ctx)
			end)
			expect(fingers.free:peek()):toBe(true)
			expect(fingers.lifted:peek()):toBe(false)
			local one = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			local two = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			w.engine.environment.fire(w.input, "TouchStarted", one, false)
			w.engine.environment.fire(w.input, "TouchStarted", two, false)
			expect(fingers.free:peek()):toBe(false)
			expect(fingers.lifted:peek()):toBe(false)
			w.engine.environment.fire(w.input, "TouchEnded", one, false)
			expect(fingers.free:peek()):toBe(false)
			expect(fingers.lifted:peek()):toBe(true)
			w.engine.environment.fire(w.input, "InputEnded", two, false)
			expect(fingers.free:peek()):toBe(true)
			w.engine.environment.fire(
				w.input,
				"InputEnded",
				w.event(E.UserInputType.MouseButton1, E.UserInputState.End),
				false
			)
			expect(fingers.free:peek()):toBe(true)
			w.stop()
		end)

		harness:case("multi-touch-track-scopes-are-independent", function()
			local w = world()
			local E = w.engine.types.Enum
			local base = w.engine.census().connections
			local early = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			local firstOwner = Compose.createOwner()
			local first = Compose.withOwner(firstOwner, function()
				return multiTouch.track(w.ctx)
			end)
			expect(w.engine.census().connections - base):toBe(3)
			w.engine.environment.fire(w.input, "TouchStarted", early, false)
			local secondOwner = Compose.createOwner()
			local second = Compose.withOwner(secondOwner, function()
				return multiTouch.track(w.ctx)
			end)
			expect(w.engine.census().connections - base):toBe(3)
			expect(first.free:peek()):toBe(false)
			expect(second.free:peek()):toBe(true)
			expect(second.lifted:peek()):toBe(false)
			w.engine.environment.fire(w.input, "TouchEnded", early, false)
			expect(first.free:peek()):toBe(true)
			expect(first.lifted:peek()):toBe(true)
			expect(second.free:peek()):toBe(true)
			expect(second.lifted:peek()):toBe(true)
			local later = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			w.engine.environment.fire(w.input, "TouchStarted", later, false)
			Compose.owner.dispose(firstOwner)
			expect(w.engine.census().connections - base):toBe(3)
			w.engine.environment.fire(w.input, "InputEnded", later, false)
			expect(first.free:peek()):toBe(false)
			expect(second.free:peek()):toBe(true)
			Compose.owner.dispose(secondOwner)
			expect(w.engine.census().connections):toBe(base)
			w.stop()
		end)

		harness:case("multi-touch-pan-and-pinch-rebroadcast", function()
			local w = world()
			local E, V2 = w.engine.types.Enum, w.engine.types.Vector2
			local log: { string } = {}
			local base = w.engine.census().connections
			local stopPan = multiTouch.pan(w.ctx, function(points, translation, _velocity, state, processed)
				table.insert(log, `pan {#points} {translation.X} {state.Name} {processed}`)
			end)
			local stopPinch = multiTouch.pinch(w.ctx, function(points, scale, _velocity, state, processed)
				table.insert(log, `pinch {#points} {scale} {state.Name} {processed}`)
			end)
			local stopPinchTwo = multiTouch.pinch(w.ctx, function() end)
			expect(w.engine.census().connections - base):toBe(2)
			w.engine.environment.fire(
				w.input,
				"TouchPan",
				{ V2.zero },
				V2.new(4, 0),
				V2.zero,
				E.UserInputState.Change,
				false
			)
			w.engine.environment.fire(w.input, "TouchPinch", { V2.zero, V2.one }, 1.5, 0, E.UserInputState.Begin, true)
			expect(table.concat(log, "|")):toBe("pan 1 4 Change false|pinch 2 1.5 Begin true")
			stopPan()
			stopPinch()
			stopPinchTwo()
			expect(w.engine.census().connections):toBe(base)
			w.stop()
		end)

		harness:case("multi-touch-long-press-rebroadcast", function()
			local w = world()
			local E, V2 = w.engine.types.Enum, w.engine.types.Vector2
			local log: { string } = {}
			local base = w.engine.census().connections
			local stopOne = multiTouch.longPress(w.ctx, function(points, state, processed)
				table.insert(log, `one {#points} {points[1].X} {state.Name} {processed}`)
			end)
			local stopTwo = multiTouch.longPress(w.ctx, function(_, state)
				table.insert(log, `two {state.Name}`)
			end)
			expect(w.engine.census().connections - base):toBe(1)
			w.engine.environment.fire(w.input, "TouchLongPress", { V2.new(12, 0) }, E.UserInputState.Begin, true)
			stopTwo()
			w.engine.environment.fire(w.input, "TouchLongPress", { V2.new(12, 0) }, E.UserInputState.End, false)
			expect(table.concat(log, "|")):toBe("one 1 12 Begin true|two Begin|one 1 12 End false")
			stopOne()
			expect(w.engine.census().connections):toBe(base)
			w.stop()
		end)
	end)
end
