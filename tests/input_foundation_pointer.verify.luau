--!strict
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")

return function(harness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local Compose = require("../src/vendor/compose/core")
	local Roblox = require("../src/vendor/compose/roblox")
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
				local root = storage:FindFirstChild("FacetInput")
				local pointer = root and root:FindFirstChild("FacetPointer")
				return assert(pointer and pointer:FindFirstChild(name), name)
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

	harness:suite("FacetPointer", function()
		harness:case("pointer-context-shape", function()
			local w = world()
			w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local E = w.engine.types.Enum
			local root = w.storage:FindFirstChild("FacetInput")
			local found = root:FindFirstChild("FacetPointer")
			expect(found.ClassName):toBe("InputContext")
			expect(found.Priority):toBe(pointerService.INPUT_OBSERVER_PRIORITY)
			expect(pointerService.INPUT_OBSERVER_PRIORITY):toBe(1000000)
			expect(found.Sink):toBe(false)
			local expected = {
				MousePosition = { E.InputActionType.ViewportPosition, E.KeyCode.MousePosition },
				MousePrimary = { E.InputActionType.Bool, E.KeyCode.MouseLeftButton },
				MouseSecondary = { E.InputActionType.Bool, E.KeyCode.MouseRightButton },
				Wheel = { E.InputActionType.Direction1D, E.KeyCode.MouseWheel },
				TouchPosition = { E.InputActionType.ViewportPosition, E.KeyCode.TouchPosition },
				TouchPrimary = { E.InputActionType.Bool, E.KeyCode.TouchPosition },
			}
			local count = 0
			for _, child in found:GetChildren() do
				local spec = expected[child.Name]
				expect(spec ~= nil):toBe(true)
				if spec then
					count += 1
					expect(child.Type):toBe(spec[1])
					local binding = child:FindFirstChildWhichIsA("InputBinding")
					expect(binding and binding.KeyCode):toBe(spec[2])
				end
			end
			expect(count):toBe(6)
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
			w.action("MousePosition"):Fire(V2.new(100, 158))
			expect(pointer.mouse:peek()):toBe(V2.new(100, 100))
			w.stop()
		end)

		harness:case("pointer-touch-m10a-conversion", function()
			local w = world()
			local V2 = w.engine.types.Vector2
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			w.action("TouchPosition"):Fire(V2.new(300, 200))
			expect(pointer.touch:peek()):toBe(V2.new(253, 142))
			w.action("TouchPosition"):Fire(V2.new(-1, -1))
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
			w.action("MousePosition"):Fire(V2.new(10, 68))
			expect(#log):toBe(0)
			w.action("MousePrimary"):Fire(true)
			expect(pointer.held("Primary")):toBe(seen[1])
			expect(pointer.held("Secondary")):toBeNil()
			w.action("MousePosition"):Fire(V2.new(30, 88))
			w.action("MousePrimary"):Fire(false)
			expect(pointer.held("Primary")):toBeNil()
			expect(table.concat(log, "|")):toBe("pressed Primary Begin 10,10|moved Change 30,30|released End 30,30")
			expect(seen[1]):toBe(seen[2])
			expect(seen[2]):toBe(seen[3])
			stopReleased()
			w.action("MouseSecondary"):Fire(true)
			w.action("MouseSecondary"):Fire(false)
			expect(#log):toBe(4)
			expect(log[4]):toBe("pressed Secondary Begin 30,30")
			w.stop()
		end)

		harness:case("pointer-touch-press-move-release-contact", function()
			local w = world()
			local E, V2 = w.engine.types.Enum, w.engine.types.Vector2
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local log: { string } = {}
			local seen: { pointerService.Contact } = {}
			local function record(name: string)
				return function(contact: pointerService.Contact)
					table.insert(
						log,
						`{name} {contact.kind} {contact.button} {contact.state} {contact.position.X},{contact.position.Y}`
					)
					table.insert(seen, contact)
				end
			end
			pointer.pressed(record("pressed"))
			pointer.moved(record("moved"))
			pointer.released(record("released"))
			w.action("TouchPrimary"):Fire(true)
			expect(#log):toBe(0)
			w.action("TouchPosition"):Fire(V2.new(100, 100))
			w.action("TouchPosition"):Fire(V2.new(120, 100))
			expect(pointer.held("Primary")):toBeNil()
			w.input.InputEnded:Fire(w.event(E.UserInputType.Touch, E.UserInputState.End, V2.new(73, 42)), false)
			w.action("TouchPosition"):Fire(V2.new(-1, -1))
			w.action("TouchPrimary"):Fire(false)
			expect(table.concat(log, "|")):toBe(
				"pressed Touch nil Begin 53,42|moved Touch nil Change 73,42|released Touch nil End 73,42"
			)
			expect(seen[1]):toBe(seen[3])
			w.action("TouchPosition"):Fire(V2.new(200, 200))
			w.action("TouchPrimary"):Fire(true)
			expect(log[4]):toBe("pressed Touch nil Begin 153,142")
			expect(seen[4] ~= seen[1]):toBe(true)
			w.stop()
		end)

		harness:case("pointer-touch-second-finger-cancels-and-the-remaining-finger-is-a-new-contact", function()
			local w = world()
			local V2 = w.engine.types.Vector2
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local log: { string } = {}
			local seen: { pointerService.Contact } = {}
			local function record(name: string)
				return function(contact: pointerService.Contact)
					table.insert(log, `{name} {contact.state} {contact.position.X},{contact.position.Y}`)
					table.insert(seen, contact)
				end
			end
			pointer.pressed(record("pressed"))
			pointer.moved(record("moved"))
			pointer.released(record("released"))
			w.action("TouchPosition"):Fire(V2.new(100, 100))
			w.action("TouchPrimary"):Fire(true)
			w.action("TouchPosition"):Fire(V2.new(-1, -1))
			w.action("TouchPrimary"):Fire(false)
			expect(table.concat(log, "|")):toBe("pressed Begin 53,42")
			w.engine.heartbeat:Fire(1 / 60)
			expect(table.concat(log, "|")):toBe("pressed Begin 53,42|released Cancel 53,42")
			w.action("TouchPosition"):Fire(V2.new(110, 100))
			w.action("TouchPrimary"):Fire(true)
			expect(log[3]):toBe("pressed Begin 63,42")
			expect(seen[3] ~= seen[1]):toBe(true)
			w.engine.heartbeat:Fire(1 / 60)
			expect(#log):toBe(3)
			w.stop()
		end)

		harness:case("pointer-touch-leaves-mouse-contacts-alone", function()
			local w = world()
			local V2 = w.engine.types.Vector2
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local mouse: { string } = {}
			local function record(name: string)
				return function(contact: pointerService.Contact)
					if contact.kind == "Mouse" then
						table.insert(mouse, `{name} {contact.button} {contact.state}`)
					end
				end
			end
			pointer.pressed(record("pressed"))
			pointer.released(record("released"))
			w.action("MousePosition"):Fire(V2.new(10, 68))
			w.action("MousePrimary"):Fire(true)
			local held = pointer.held("Primary")
			w.action("TouchPosition"):Fire(V2.new(100, 100))
			w.action("TouchPrimary"):Fire(true)
			w.action("TouchPrimary"):Fire(false)
			w.engine.heartbeat:Fire(1 / 60)
			expect(pointer.held("Primary")):toBe(held)
			expect(pointer.mouse:peek()):toBe(V2.new(10, 10))
			w.action("MousePrimary"):Fire(false)
			expect(table.concat(mouse, "|")):toBe("pressed Primary Begin|released Primary End")
			w.stop()
		end)

		harness:case("pointer-touch-inert-in-a-plugin-host", function()
			local w = world({ inputParent = "DockWidgetPluginGui" })
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local count = 0
			pointer.pressed(function()
				count += 1
			end)
			local window = w.ctx.config.inputParent
			expect(window and window:FindFirstChild("TouchPrimary", true)):toBeNil()
			expect(pointer.touch:peek()):toBeNil()
			expect(count):toBe(0)
			w.stop()
		end)

		harness:case("pointer-wheel-notches-from-frame-step", function()
			local w = world()
			local V2 = w.engine.types.Vector2
			local pointer = w.run(function()
				return pointerService.pointerOf(w.ctx)
			end)
			local got: { string } = {}
			local stop = pointer.wheel(function(notches: number, at: Vector2)
				table.insert(got, `{notches}@{at.X},{at.Y}`)
			end)
			w.action("MousePosition"):Fire(V2.new(40, 98))
			w.engine.heartbeat:Fire(0.0166)
			w.action("Wheel"):Fire(1 / 0.0166 * 0.998)
			w.action("Wheel"):Fire(0)
			w.engine.heartbeat:Fire(0.033)
			w.action("Wheel"):Fire(-2 / 0.033)
			w.action("Wheel"):Fire(0)
			w.action("Wheel"):Fire(1)
			expect(table.concat(got, "|")):toBe("1@40,40|-2@40,40|1@40,40")
			stop()
			w.action("Wheel"):Fire(0)
			w.action("Wheel"):Fire(60)
			expect(#got):toBe(3)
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
			w.action("MousePrimary"):Fire(true)
			w.action("MousePrimary"):Fire(false)
			expect(table.concat(log, "|")):toBe("first")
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
			local root = w.storage:FindFirstChild("FacetInput")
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
			touch.Position = V3.new(900, 700, 0)
			touch.UserInputState = E.UserInputState.End
			touch.Position = V3.new(1, 1, 0)
			stop()
			expect(table.concat(log, "|")):toBe("moved 500,400|moved 900,700|ended false 900,700")
			w.stop()
		end)

		harness:case("follow-touch-cancel", function()
			local w = world()
			local E = w.engine.types.Enum
			local touch = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			local result: boolean? = nil
			pointerFollow.follow(w.ctx, touch, {
				moved = function() end,
				ended = function(cancelled: boolean)
					result = cancelled
				end,
			})
			touch.UserInputState = E.UserInputState.Cancel
			expect(result):toBe(true)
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
			local position = w.action("MousePosition")
			position:Fire(V2.new(600, 458))
			w.action("MousePosition"):Fire(V2.new(700, 558))
			press.Position = V3.new(700, 500, 0)
			press.UserInputState = E.UserInputState.End
			position:Fire(V2.new(10, 68))
			expect(table.concat(log, "|")):toBe("moved 600,400|moved 700,500|ended false 700,500")
			expect(root:FindFirstChild("FacetPointer")):toBeNil()
			stop()
			w.stop()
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
					w.action("MousePosition"):Fire(V2.new(50, 108))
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

		harness:case("multi-touch-free-counts-fingers", function()
			local w = world()
			local E = w.engine.types.Enum
			local free = w.run(function()
				return multiTouch.free(w.ctx)
			end)
			expect(free:peek()):toBe(true)
			local one = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			local two = w.event(E.UserInputType.Touch, E.UserInputState.Begin)
			w.engine.environment.fire(w.input, "TouchStarted", one, false)
			w.engine.environment.fire(w.input, "TouchStarted", two, false)
			expect(free:peek()):toBe(false)
			w.engine.environment.fire(w.input, "TouchEnded", one, false)
			expect(free:peek()):toBe(false)
			w.engine.environment.fire(w.input, "InputEnded", two, false)
			expect(free:peek()):toBe(true)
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
	end)
end
