--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")
local activation = require("../src/ui/activation")
local engineLib = require("./lib/native_engine")
local function inputObject(
	engine: engineLib.Engine,
	props: {
		UserInputType: Enum.UserInputType,
		UserInputState: Enum.UserInputState?,
		Position: Vector3,
	}
): InputObject
	local object = engine.new("InputObject")
	object.UserInputType, object.UserInputState, object.Position =
		props.UserInputType, props.UserInputState or engine.types.Enum.UserInputState.Change, props.Position
	return object
end
local function grid(UI: Facet.Controls, props: Facet.KeyedCollectionSpec<{ id: number }, number>): ScrollingFrame
	return UI.VirtualGrid(props)
end

return function(harness: Verify.Harness)
	local fixture = require("./container_transfer_fixtures").fixture
	local case = Cases.harness(harness, "container_transfer::")

	harness:case("F-027 collection factory immediate touch starts the existing transfer at six pixels", function()
		local engine = engineLib.new()
		local V2, V3, E = engine.types.Vector2, engine.types.Vector3, engine.types.Enum
		local runtime = Facet.Roblox.createRuntime(engine)
		local input = engine.new("UserInputService")
		engine.environment.poke(input, "PreferredInput", E.PreferredInput.Touch)
		local playerGui, screen = engine.new("PlayerGui"), engine.new("ScreenGui")
		screen.Parent = playerGui
		local hits: { GuiObject } = {}
		engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
			return hits
		end)
		local UI = Facet.controls(runtime, { types = engine.types, userInputService = input, motionLevel = "none" })
		local starts, ends, factories, drops = 0, 0, 0, 0
		local touchAxis: "X" | "Y" | "XY" = "XY"
		local function axis(): "X" | "Y" | "XY"
			return touchAxis
		end
		local carried: unknown = nil
		local stop, rack = Nodes.mount(runtime, function()
			return grid(UI, {
				from = { { id = 1 }, { id = 2 }, { id = 3 } },
				key = function(item: { id: number }): number
					return item.id
				end,
				mode = "all",
				columns = 3,
				itemSize = 40,
				reorderable = true,
				onReorder = function() end,
				drag = function(items: { { id: number } }, _keys: { number }): Facet.DraggableSpec
					factories += 1
					return {
						payload = items[1].id,
						touchPickup = "immediate",
						touchDragAxis = axis(),
						onStart = function(value)
							starts += 1
							carried = value
						end,
						onEnd = function()
							ends += 1
						end,
					}
				end,
				render = function(current: Facet.ReadOnlyValue<{ id: number }>): GuiObject
					return UI.Button "Tile" {
						label = function(use: Facet.Use)
							return tostring(use(current).id)
						end,
					}
				end,
			})
		end, screen, "ScrollingFrame")
		local body = Nodes.as(rack, "ScrollingFrame")
		engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(120, 80))
		engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteSize", V2.new(120, 80))
		local cell = assert(body:FindFirstChild("1", true))
		local row = Nodes.as(assert(cell:FindFirstChild("Reorderable", true)), "Frame")
		engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V2.new(40, 40))
		local hit = Nodes.as(assert(row:FindFirstChild("Tile", true)), "GuiObject")
		local pointer = inputObject(engine, {
			UserInputType = E.UserInputType.Touch,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(10, 10, 0),
		})
		local hitInput = hit.InputBegan
		Nodes.fire(hitInput, pointer)
		pointer.Position = V3.new(15, 10, 0)
		Verify.expect(starts):toBe(0)
		local neighbor =
			Nodes.as(assert(assert(body:FindFirstChild("2", true)):FindFirstChild("Tile", true)), "GuiObject")
		local neighborInput = neighbor.InputBegan
		Nodes.fire(neighborInput, pointer)
		pointer.Position = V3.new(16, 10, 0)
		Verify.expect(starts):toBe(1)
		Verify.expect(carried):toBe(1)
		Verify.expect(body.ScrollingEnabled):toBe(false)
		Verify.expect((Nodes.as(assert(row:FindFirstChild("Cells")), "GuiObject")).Visible):toBe(false)
		Verify.expect(body:FindFirstChild("DragImage", true) ~= nil):toBe(true)
		local ghost = Nodes.as(assert(screen:FindFirstChild("DragGhost")), "GuiObject")
		local dropLine = Nodes.as(assert(body:FindFirstChild("DropLine", true)), "GuiObject")
		local initialSlot = dropLine.Position
		for frame = 1, 30 do
			pointer.Position = V3.new(18 + frame * 2, 10, 0)
			Verify.expect(math.abs(ghost.Position.X.Offset - pointer.Position.X) <= 1):toBe(true)
			engine.heartbeat:Fire(1 / 120)
			Verify.expect(math.abs(ghost.Position.X.Offset - pointer.Position.X) <= 1):toBe(true)
		end
		Verify.expect(dropLine.Position ~= initialSlot):toBe(true)
		pointer.UserInputState = E.UserInputState.Cancel
		Verify.expect(ends):toBe(1)
		Verify.expect(body.ScrollingEnabled):toBe(true)
		Verify.expect(factories):toBe(1)
		touchAxis = "X"
		local scrollPointer = inputObject(engine, {
			UserInputType = E.UserInputType.Touch,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(10, 10, 0),
		})
		Nodes.fire(hitInput, scrollPointer)
		scrollPointer.Position = V3.new(10, 18, 0)
		local longPress = row.TouchLongPress
		Nodes.fire(longPress, { V2.new(10, 18) }, E.UserInputState.Begin)
		Verify.expect(starts):toBe(1)
		Verify.expect(body.ScrollingEnabled):toBe(true)
		scrollPointer.Position = V3.new(50, 18, 0)
		Verify.expect(starts):toBe(1)
		scrollPointer.UserInputState = E.UserInputState.End
		touchAxis = "XY"
		local stopTarget, target = Nodes.mount(runtime, function()
			local target = UI.Button "Destination" { label = "Place here" }
			UI.dropTarget(target, {
				onDrop = function(value)
					Verify.expect(value):toBe(1)
					drops += 1
				end,
			})
			return target
		end, screen, "TextButton")
		hits = { Nodes.as(target, "GuiObject") }
		local dropPointer = inputObject(engine, {
			UserInputType = E.UserInputType.Touch,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(10, 10, 0),
		})
		Nodes.fire(hitInput, dropPointer)
		dropPointer.Position = V3.new(18, 10, 0)
		dropPointer.Position = V3.new(300, 200, 0)
		dropPointer.UserInputState = E.UserInputState.End
		Verify.expect(starts):toBe(2)
		Verify.expect(ends):toBe(2)
		Verify.expect(drops):toBe(1)
		Verify.expect(factories):toBe(3)
		Verify.expect(body.ScrollingEnabled):toBe(true)
		stopTarget()
		stop()
		runtime:dispose()
	end)

	harness:case("default return and accepted shrink sample the shared engine without native tweens", function()
		local w = fixture()
		w.begin({ payload = "tile" })
		w.service.update(w.engine.types.Vector2.new(300, 400))
		local ghost = Nodes.as(assert(w.screen:FindFirstChild("DragGhost")), "GuiObject")
		w.service.finish(false)
		Verify.expect(w.service.state:peek()):toBeNil()
		local previous = ghost.Position
		for _ = 1, 60 do
			w.engine.heartbeat:Fire(1 / 120)
			Verify.expect(ghost.Position.X.Offset <= previous.X.Offset):toBe(true)
			Verify.expect(ghost.Position.Y.Offset <= previous.Y.Offset):toBe(true)
			previous = ghost.Position
		end
		Verify.expect(ghost.Position):toBe(w.engine.types.UDim2.fromOffset(28, 95))
		Verify.expect(w.screen:FindFirstChild("DragGhost")):toBeNil()
		local commits = 0
		w.register({
			onDrop = function()
				commits += 1
			end,
		})
		w.begin({ payload = "tile" })
		ghost = Nodes.as(assert(w.screen:FindFirstChild("DragGhost")), "GuiObject")
		w.service.commit(w.target)
		Verify.expect(commits):toBe(1)
		local candidate: Instance? = assert(ghost:FindFirstChildWhichIsA("UIScale"))
		local scale = assert(candidate)
		assert(scale:IsA("UIScale"))
		local previousScale = scale.Scale
		for _ = 1, 60 do
			w.engine.heartbeat:Fire(1 / 120)
			Verify.expect(scale.Scale >= 0 and scale.Scale <= previousScale):toBe(true)
			previousScale = scale.Scale
		end
		Verify.expect(scale.Scale):toBe(0)
		Verify.expect(w.screen:FindFirstChild("DragGhost")):toBeNil()
		w.stop()
	end)

	harness:case("capture scope and each frame refresh targets through a moving camera", function()
		local w = fixture()
		local V2 = w.engine.types.Vector2
		local second: GuiObject = w.engine.new("TextButton")
		second.Parent = w.screen
		w.engine.environment.poke(FixtureRoblox.assertInstance(second), "AbsoluteSize", V2.new(60, 60))
		w.engine.environment.poke(FixtureRoblox.assertInstance(second), "AbsolutePosition", V2.new(400, 160))
		local placed: Instance? = nil
		w.register({
			onDrop = function()
				placed = w.target
			end,
		})
		w.registerAt(second, {
			onDrop = function()
				placed = second
			end,
		})
		w.useMeasuredHits({ w.target, second })
		w.begin({
			payload = "tile",
			onStart = function()
				Verify.expect(w.arbiter.claimCamera(second)):toBe(true)
				Verify.expect(w.arbiter.claimCamera(second)):toBe(false)
				Verify.expect(w.arbiter.claimCamera(w.source)):toBe(true)
			end,
		})
		w.service.update(V2.new(270, 180))
		for frame = 1, 60 do
			w.engine.environment.poke(w.target, "AbsolutePosition", V2.new(240 - frame, 160))
			w.engine.environment.poke(
				FixtureRoblox.assertInstance(second),
				"AbsolutePosition",
				V2.new(380 - frame * 2, 160)
			)
			w.engine.heartbeat:Fire(1 / 120)
			local expected = if frame < 30 then w.target elseif frame < 55 then nil else second
			Verify.expect(assert(w.service.state:peek()).target):toBe(expected)
			Verify.expect(w.arbiter.claimCamera(w.source)):toBe(false)
		end
		w.engine.environment.poke(FixtureRoblox.assertInstance(second), "AbsolutePosition", V2.new(400, 160))
		w.engine.environment.poke(w.target, "AbsolutePosition", V2.new(240, 160))
		w.service.commit(nil)
		Verify.expect(placed):toBe(w.target)
		w.stop()
	end)

	harness:case("writes contact before every frame without a tween or layout settle", function()
		local w = fixture()
		w.register({ onDrop = function() end })
		w.begin()
		local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
		for frame = 1, 120 do
			local point = w.engine.types.Vector2.new(30 + frame * 1.3, 100 + math.sin(frame) * 10)
			w.service.update(point)
			Verify.expect(math.abs(ghost.Position.X.Offset - point.X) <= 1):toBe(true)
			Verify.expect(math.abs(ghost.Position.Y.Offset - point.Y) <= 1):toBe(true)
			w.engine.heartbeat:Fire(1 / 60)
			Verify.expect(math.abs(ghost.Position.X.Offset - point.X) <= 1):toBe(true)
			Verify.expect(ghost.AnchorPoint):toEqual(w.engine.types.Vector2.new(0.1, 0.75))
		end
		w.stop()
	end)

	harness:case("travels continuously and commits only at arrival", function()
		local w = fixture()
		local commits = 0
		w.register({
			travel = true,
			onDrop = function()
				commits += 1
				return true
			end,
		})
		w.begin()
		w.service.update(w.engine.types.Vector2.new(200, 120))
		local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
		Verify.expect(w.service.commit(w.target)):toBe(true)
		Verify.expect(commits):toBe(0)
		local previous = ghost.Position.X.Offset
		local moved = false
		for frame = 1, 60 do
			w.engine.heartbeat:Fire(1 / 120)
			if w.service.state:peek() then
				Verify.expect(ghost.Position.X.Offset >= previous):toBe(true)
				Verify.expect(ghost.Position.X.Offset <= 246):toBe(true)
				moved = moved or ghost.Position.X.Offset > previous
				previous = ghost.Position.X.Offset
				Verify.expect(commits):toBe(0)
			end
		end
		Verify.expect(moved):toBe(true)
		Verify.expect(commits):toBe(1)
		Verify.expect(w.screen:FindFirstChild("DragGhost")):toBeNil()
		w.stop()
	end)

	harness:case("touch pickup locks all scroll ancestors and rejects late long press", function()
		for _, pickup in { "immediate", "longPress" } do
			local w = fixture()
			local outer, inner = w.engine.new("ScrollingFrame"), w.engine.new("ScrollingFrame")
			outer.Parent, inner.Parent, w.source.Parent = w.screen, outer, inner
			outer.ScrollingEnabled, inner.ScrollingEnabled = true, false
			w.bind({ payload = "tile", returnTravel = true, touchPickup = pickup })
			local event = inputObject(w.engine, {
				Position = w.engine.types.Vector3.new(28, 95, 0),
				UserInputType = w.engine.types.Enum.UserInputType.Touch,
				UserInputState = w.engine.types.Enum.UserInputState.Begin,
			})
			Nodes.fire(w.source.InputBegan, event)
			event.Position = w.engine.types.Vector3.new(36, 95, 0)
			if pickup == "immediate" then
				Verify.expect(assert(w.service.state:peek()).source):toBe(w.source)
				Verify.expect(outer.ScrollingEnabled):toBe(false)
				Verify.expect(inner.ScrollingEnabled):toBe(false)
			else
				Nodes.fire(
					w.source.TouchLongPress,
					{ w.engine.types.Vector2.new(36, 95) },
					w.engine.types.Enum.UserInputState.Begin
				)
				Verify.expect(w.service.state:peek()):toBeNil()
				Verify.expect(outer.ScrollingEnabled):toBe(true)
			end
			w.stop()
			Verify.expect(outer.ScrollingEnabled):toBe(true)
			Verify.expect(inner.ScrollingEnabled):toBe(false)
		end
	end)

	harness:case("a source with mark false keeps its own content visible while held", function()
		for _, mark in { true, false } do
			local w = fixture()
			w.bind({ payload = "tile", mark = mark, touchPickup = "immediate" })
			local event = inputObject(w.engine, {
				Position = w.engine.types.Vector3.new(28, 95, 0),
				UserInputType = w.engine.types.Enum.UserInputType.Touch,
				UserInputState = w.engine.types.Enum.UserInputState.Begin,
			})
			Nodes.fire(w.source.InputBegan, event)
			event.Position = w.engine.types.Vector3.new(36, 95, 0)
			Verify.expect(assert(w.service.state:peek()).source):toBe(w.source)
			Verify.expect(w.source:HasTag("facet-drag-held")):toBe(mark)
			w.stop()
		end
	end)

	harness:case("paint outside a bounded hit area cannot start a native mouse drag", function()
		local w = fixture()
		local hit = w.engine.new("Frame")
		hit.Parent = w.source
		w.engine.environment.poke(hit, "AbsolutePosition", w.engine.types.Vector2.new(20, 50))
		w.engine.environment.poke(hit, "AbsoluteSize", w.engine.types.Vector2.new(40, 60))
		w.bind({ payload = "tile", hitArea = hit })
		local at = w.engine.types.Vector2.new(60, 95)
		Nodes.fire(w.source.InputBegan, {
			Position = w.engine.types.Vector3.new(at.X, at.Y, 0),
			UserInputType = w.engine.types.Enum.UserInputType.MouseButton1,
			UserInputState = w.engine.types.Enum.UserInputState.Begin,
		})
		local detector = assert(w.source:FindFirstChildWhichIsA("UIDragDetector"))
		Nodes.fire(detector.DragStart, at)
		Nodes.fire(detector.DragContinue, at + w.engine.types.Vector2.new(30, 0))
		Verify.expect(w.service.state:peek()):toBeNil()
		w.stop()
	end)

	harness:case("scaled scroll parent mouse capture does not require native detector continuation", function()
		local w = fixture({ pointer = true })
		local E, V3 = w.engine.types.Enum, w.engine.types.Vector3
		local ended = 0
		w.bind({
			payload = "tile",
			hitArea = w.source,
			onEnd = function(accepted)
				if accepted then
					ended += 1
				end
			end,
		})
		w.register({
			onDrop = function()
				return true
			end,
		})
		local pointer = inputObject(w.engine, {
			UserInputType = E.UserInputType.MouseButton1,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(30, 70, 0),
		})
		local event = w.source.InputBegan
		w.mouse(30, 70)
		Nodes.fire(event, pointer)
		w.mouse(40, 70)
		Verify.expect(w.service.state:peek() ~= nil):toBe(true)
		w.mouse(260, 180)
		pointer.UserInputState = E.UserInputState.End
		for _ = 1, 240 do
			w.engine.heartbeat:Fire(1 / 60)
		end
		Verify.expect(ended):toBe(1)
		w.stop()
	end)

	harness:case("a consumed mouse tap does not block the next press on the reused input from dragging", function()
		local w = fixture({ pointer = true })
		local E, V3 = w.engine.types.Enum, w.engine.types.Vector3
		w.bind({ payload = "tile", hitArea = w.source })
		local pointer = inputObject(w.engine, {
			UserInputType = E.UserInputType.MouseButton1,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(30, 70, 0),
		})
		local event = w.source.InputBegan
		w.mouse(30, 70)
		Nodes.fire(event, pointer)
		activation.consume(pointer)
		pointer.UserInputState = E.UserInputState.End
		Verify.expect(w.service.state:peek()):toBeNil()
		pointer.UserInputState = E.UserInputState.Begin
		Nodes.fire(event, pointer)
		w.mouse(60, 70)
		Verify.expect(w.service.state:peek() ~= nil):toBe(true)
		w.stop()
	end)

	harness:case("a mouse tap calls the source press once without a drag", function()
		local w = fixture()
		local presses = 0
		local disconnect = activation.provide(w.source, function()
			presses += 1
		end)
		w.bind({ payload = "tile" })
		local at = w.engine.types.Vector2.new(28, 95)
		Nodes.fire(
			w.source.InputBegan,
			inputObject(w.engine, {
				Position = w.engine.types.Vector3.new(at.X, at.Y, 0),
				UserInputType = w.engine.types.Enum.UserInputType.MouseButton1,
				UserInputState = w.engine.types.Enum.UserInputState.Begin,
			})
		)
		local detector = assert(w.source:FindFirstChildWhichIsA("UIDragDetector"))
		Nodes.fire(detector.DragStart, at)
		Nodes.fire(detector.DragEnd, at)
		Verify.expect(presses):toBe(1)
		Verify.expect(w.service.state:peek()):toBeNil()
		disconnect()
		w.stop()
	end)
end
