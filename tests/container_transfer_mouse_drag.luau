--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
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

return function(harness: Verify.Harness)
	local fixture = require("./container_transfer_fixtures").fixture
	local case = Cases.harness(harness, "container_transfer::")

	harness:case(
		"a mouse drag that leaves the source follows the pointer and ends on a release over the world",
		function()
			local w = fixture({ pointer = true })
			local E, V3 = w.engine.types.Enum, w.engine.types.Vector3
			local results: { string } = {}
			w.bind({
				payload = "tile",
				hitArea = w.source,
				onEnd = function(accepted, reason)
					table.insert(results, `{accepted} {reason}`)
				end,
			})
			local drops = 0
			w.register({
				onDrop = function()
					drops += 1
					return true
				end,
			})
			w.useMeasuredHits({ w.target })
			local pointer = inputObject(w.engine, {
				UserInputType = E.UserInputType.MouseButton1,
				UserInputState = E.UserInputState.Begin,
				Position = V3.new(30, 70, 0),
			})
			w.mouse(30, 70)
			Nodes.fire(w.source.InputBegan, pointer)
			w.mouse(42, 70)
			local session = assert(w.service.state:peek())
			Verify.expect(session.source):toBe(w.source)
			w.mouse(600, 500)
			local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
			Verify.expect(ghost.Position.X.Offset):toBe(600)
			Verify.expect(ghost.Position.Y.Offset):toBe(500)
			Verify.expect(assert(w.service.state:peek()).target):toBeNil()
			pointer.Position = V3.new(600, 500, 0)
			pointer.UserInputState = E.UserInputState.End
			for _ = 1, 240 do
				w.engine.heartbeat:Fire(1 / 60)
			end
			Verify.expect(w.service.state:peek()):toBeNil()
			Verify.expect(drops):toBe(0)
			Verify.expect(#results):toBe(1)
			Verify.expect(string.sub(results[1], 1, 5)):toBe("false")
			w.mouse(240, 180)
			Verify.expect(w.service.state:peek()):toBeNil()
			w.stop()
		end
	)

	harness:case("a touch drag keeps following its finger after the source's own InputEnded", function()
		local w = fixture()
		local E, V3 = w.engine.types.Enum, w.engine.types.Vector3
		w.bind({ payload = "tile", touchPickup = "immediate" })
		local drops = 0
		w.register({
			onDrop = function()
				drops += 1
				return true
			end,
		})
		w.useMeasuredHits({ w.target })
		local touch = inputObject(w.engine, {
			UserInputType = E.UserInputType.Touch,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(28, 95, 0),
		})
		Nodes.fire(w.source.InputBegan, touch)
		touch.Position = V3.new(40, 95, 0)
		Verify.expect(assert(w.service.state:peek()).source):toBe(w.source)
		Nodes.fire(w.source.InputEnded, touch)
		touch.Position = V3.new(260, 180, 0)
		Verify.expect(assert(w.service.state:peek()).target):toBe(w.target)
		touch.UserInputState = E.UserInputState.End
		for _ = 1, 240 do
			w.engine.heartbeat:Fire(1 / 60)
		end
		Verify.expect(drops):toBe(1)
		Verify.expect(w.service.state:peek()):toBeNil()
		w.stop()
	end)

	harness:case("window focus loss ends a followed drag once and stops following the press", function()
		local w = fixture({ pointer = true })
		local E, V3 = w.engine.types.Enum, w.engine.types.Vector3
		local results: { string } = {}
		w.bind({
			payload = "tile",
			hitArea = w.source,
			onEnd = function(accepted, reason)
				table.insert(results, `{accepted} {reason}`)
			end,
		})
		local pointer = inputObject(w.engine, {
			UserInputType = E.UserInputType.MouseButton1,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(30, 70, 0),
		})
		w.mouse(30, 70)
		Nodes.fire(w.source.InputBegan, pointer)
		w.mouse(42, 70)
		Verify.expect(w.service.state:peek() ~= nil):toBe(true)
		Nodes.fire(w.input.WindowFocusReleased)
		Verify.expect(w.service.state:peek()):toBeNil()
		Verify.expect(table.concat(results, ";")):toBe("false Window lost focus")
		w.mouse(200, 200)
		pointer.UserInputState = E.UserInputState.End
		Verify.expect(w.service.state:peek()):toBeNil()
		Verify.expect(#results):toBe(1)
		w.stop()
	end)

	harness:case("a second source cannot replace the captured tile", function()
		local w = fixture()
		w.begin()
		local first = assert(w.service.state:peek())
		w.service.begin(w.target, { payload = "neighbour" }, "pointer", nil, nil)
		Verify.expect(assert(w.service.state:peek()).source):toBe(first.source)
		Verify.expect(assert(w.service.state:peek()).payload):toBe("tile")
		w.stop()
	end)

	harness:case("cancel returns along a sampled path and holds the recess until arrival", function()
		local w = fixture()
		w.begin()
		w.service.update(w.engine.types.Vector2.new(200, 120))
		local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
		w.service.finish(false, "Cancelled")
		Verify.expect(w.source:GetAttribute("FacetDragHeld")):toBe(true)
		local previous = ghost.Position.X.Offset
		local moved = false
		for frame = 1, 60 do
			w.engine.heartbeat:Fire(1 / 120)
			if w.screen:FindFirstChild("DragGhost") then
				Verify.expect(ghost.Position.X.Offset <= previous):toBe(true)
				Verify.expect(ghost.Position.X.Offset >= 28):toBe(true)
				moved = moved or ghost.Position.X.Offset < previous
				previous = ghost.Position.X.Offset
				Verify.expect(w.source:GetAttribute("FacetDragHeld")):toBe(true)
			end
		end
		Verify.expect(moved):toBe(true)
		Verify.expect(w.screen:FindFirstChild("DragGhost")):toBeNil()
		Verify.expect(w.source:GetAttribute("FacetDragHeld")):toBeNil()
		w.stop()
	end)

	harness:case("scaled screen coordinates remain exact while a scroll parent moves", function()
		local w = fixture()
		local scale = w.engine.new("UIScale")
		scale.Scale, scale.Parent = 0.75, w.screen
		w.engine.environment.poke(w.screen, "AbsolutePosition", w.engine.types.Vector2.new(4, 18))
		local scroll = w.engine.new("ScrollingFrame")
		scroll.Parent, w.source.Parent = w.screen, scroll
		w.begin()
		local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
		for frame = 1, 120 do
			local point = w.engine.types.Vector2.new(30 + frame, 95 + frame * 0.5)
			scroll.CanvasPosition = w.engine.types.Vector2.new(frame, frame * 2)
			w.service.update(point)
			w.engine.heartbeat:Fire(1 / 60)
			local contact = w.screen.AbsolutePosition
				+ w.engine.types.Vector2.new(ghost.Position.X.Offset, ghost.Position.Y.Offset) * 0.75
			Verify.expect((contact - point).Magnitude <= 1):toBe(true)
		end
		w.stop()
	end)

	harness:case("landing fits the whole preview to the destination in proportion on every sample", function()
		local w = fixture()
		local zoom = w.engine.new("Frame")
		zoom.Parent, w.source.Parent = w.screen, zoom
		local sourceScale = w.engine.new("UIScale")
		sourceScale.Scale, sourceScale.Parent = 3, zoom
		w.engine.environment.poke(w.source, "AbsoluteSize", w.engine.types.Vector2.new(240, 180))
		local commits = 0
		w.register({
			travel = true,
			onDrop = function()
				commits += 1
			end,
		})
		w.begin()
		w.service.update(w.engine.types.Vector2.new(200, 120))
		local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
		local candidate: Instance? = assert(ghost:FindFirstChildWhichIsA("UIScale"))
		local scale = assert(candidate)
		assert(scale:IsA("UIScale"))
		Verify.expect(scale.Scale):toBe(3)
		local landingScale = 3 * math.min(w.target.AbsoluteSize.X / 240, w.target.AbsoluteSize.Y / 180)
		w.service.commit(w.target)
		local previous = scale.Scale
		for frame = 1, 60 do
			w.engine.heartbeat:Fire(1 / 120)
			if w.service.state:peek() then
				Verify.expect(scale.Scale <= previous and scale.Scale >= landingScale - 0.001):toBe(true)
				Verify.expect(ghost.Size.X.Offset * scale.Scale >= 59):toBe(true)
				Verify.expect(ghost.Size.X.Offset * scale.Scale <= 240):toBe(true)
				Verify.expect(ghost.Size.Y.Offset * scale.Scale >= 59):toBe(true)
				Verify.expect(ghost.Size.Y.Offset * scale.Scale <= 180):toBe(true)
				previous = scale.Scale
			end
		end
		Verify.expect(math.abs(scale.Scale - landingScale) < 0.001):toBe(true)
		Verify.expect(commits):toBe(1)
		w.stop()
	end)

	harness:case("cancellation during travel prevents a model commit", function()
		local w = fixture()
		local commits = 0
		w.register({
			travel = true,
			onDrop = function()
				commits += 1
			end,
		})
		w.begin()
		w.service.commit(w.target)
		w.engine.heartbeat:Fire(1 / 60)
		w.service.finish(false, "Cancelled")
		for frame = 1, 60 do
			w.engine.heartbeat:Fire(1 / 60)
		end
		Verify.expect(commits):toBe(0)
		Verify.expect(w.service.state:peek()):toBeNil()
		w.stop()
	end)
end
