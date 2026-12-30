--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local Shared = require("../src/ui/types")
local ZoomTypes = require("../src/ui/zoom_travel_types")
local engineLib = require("./lib/native_engine")
local function inputWorld(
	content: ((Facet.Host, Facet.Controls) -> GuiObject)?,
	preferred: Shared.Input<GuiObject?>?,
	inert: boolean?
)
	local engine = engineLib.new({ lenientProperties = true })
	local C = Facet.Compose
	local runtime = Facet.Roblox.createRuntime(engine)
	local Host = Facet.host(runtime)
	local input, gui = engine.new("UserInputService"), engine.new("GuiService")
	local V2, E = engine.types.Vector2, engine.types.Enum
	local control = false
	engine.environment.fakeOn(gui, "GetGuiInset", function(): (Vector2, Vector2)
		return V2.new(0, 56), V2.zero
	end)
	local model = engine.new("DataModel")
	local host = engine.new("Folder")
	host.Name = "FacetPointerHost"
	host.Parent = model
	local UI = Facet.controls(runtime, {
		types = engine.types,
		userInputService = input,
		guiService = gui,
		inputParent = if inert then nil else host,
	})
	local view: ScrollingFrame
	local outer: ScrollingFrame
	local zoom = C.cell(2)
	local controls: ZoomTypes.ZoomControls = {}
	local enabled = C.cell(true)
	local player = engine.new("PlayerGui")
	player.Parent = model
	local stop = runtime.mount(function()
		view = UI.ZoomView {
			controls = controls,
			enabled = enabled,
			zoom = zoom,
			preferredSelection = preferred,
			doubleTapZoom = 2,
			contentSize = V2.new(1000, 1000),
			content = function(): GuiObject
				if content then
					return content(Host, UI)
				end
				return Host.Frame { Name = "Board" }
			end,
		}
		outer = Host.ScrollingFrame { view }
		return Host.ScreenGui { outer }
	end, player)
	engine.environment.fakeOn(player, "GetGuiObjectsAtPosition", function()
		return { view:FindFirstChild("ZoomContent"), view, outer }
	end)
	engine.environment.poke(FixtureRoblox.assertInstance(outer), "AbsolutePosition", V2.zero)
	engine.environment.poke(FixtureRoblox.assertInstance(outer), "AbsoluteSize", V2.new(600, 600))
	engine.environment.poke(FixtureRoblox.assertInstance(view), "AbsolutePosition", V2.new(20, 30))
	engine.environment.poke(FixtureRoblox.assertInstance(view), "AbsoluteWindowSize", V2.new(400, 400))
	view.ResetScrollVelocity = function(): nil
		return nil
	end
	outer.ResetScrollVelocity = function(): nil
		return nil
	end
	engine.heartbeat:Fire(0.016)
	local scale = Nodes.as(view:FindFirstChild("ZoomScale", true), "UIScale")
	local function event(kind: Enum.UserInputType, point: Vector2, state: Enum.UserInputState): InputObject
		local value = engine.new("InputObject")
		value.UserInputType, value.UserInputState = kind, state
		value.Position = engine.types.Vector3.new(point.X, point.Y, 0)
		return value
	end
	local function setMouse(point: Vector2)
		if inert then
			Nodes.fire(
				input.InputChanged,
				event(E.UserInputType.MouseMovement, point - V2.new(0, 56), E.UserInputState.Change),
				false
			)
			return
		end
		for _, node in host:GetDescendants() do
			if node:IsA("InputAction") and node.Name == "MousePosition" then
				node:Fire(point)
			end
		end
	end
	local function wheel(z: number, point: Vector2?): InputObject
		local at = point or V2.new(220, 180)
		local value = event(E.UserInputType.MouseWheel, at, E.UserInputState.Change)
		value.Position = engine.types.Vector3.new(at.X, at.Y, z)
		engine.environment.fakeOn(
			FixtureRoblox.assertInstance(value),
			"IsModifierKeyDown",
			function(_self: unknown, key: Enum.ModifierKey): boolean
				return control and key == E.ModifierKey.Ctrl
			end
		)
		engine.environment.fire(FixtureRoblox.assertInstance(view), "InputChanged", value)
		return value
	end
	local function press(value: InputObject)
		local at = value.Position
		local low, size = view.AbsolutePosition, view.AbsoluteWindowSize
		local within = at.X >= low.X and at.Y >= low.Y and at.X < low.X + size.X and at.Y < low.Y + size.Y
		for _, node in player:GetGuiObjectsAtPosition(at.X, at.Y) do
			if (node == view and within) or node:IsDescendantOf(view) then
				engine.environment.fire(FixtureRoblox.assertInstance(node), "InputBegan", value)
			end
		end
		Nodes.fire(input.InputBegan, value, true)
	end
	local function lift(value: InputObject)
		value.UserInputState = E.UserInputState.End
		if value.UserInputType == E.UserInputType.Touch then
			Nodes.fire(input.InputEnded, value, true)
		end
	end
	return {
		player = player,
		UI = UI,
		runtime = runtime,
		Host = Host,
		engine = engine,
		input = input,
		gui = gui,
		view = view,
		outer = outer,
		enabled = enabled,
		zoom = zoom,
		controls = controls,
		scale = scale,
		event = event,
		setMouse = setMouse,
		mouse = function(point: Vector2)
			setMouse(point + V2.new(0, 56))
		end,
		wheel = wheel,
		press = press,
		lift = lift,
		host = host,
		setControl = function(value: boolean)
			control = value
		end,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end

return function(harness: Verify.Harness)
	for _, inert in { false, true } do
		harness:case(
			"pans from separate native mouse movement objects before the next frame"
				.. (if inert then " where FacetPointer is inert" else ""),
			function(t)
				local w = inputWorld(nil, nil, inert)
				t:defer(w.stop)
				local V2, E = w.engine.types.Vector2, w.engine.types.Enum
				local button = w.event(E.UserInputType.MouseButton1, V2.new(220, 180), E.UserInputState.Begin)
				local nativeView = w.view
				Nodes.fire(nativeView.InputBegan, button)
				Nodes.fire(w.input.InputBegan, button, true)
				local before = w.view.CanvasPosition
				for index = 1, 5 do
					local at = V2.new(220 + index * 10, 180 + index * 4)
					w.setMouse(at + V2.new(0, 56))
					t:expect((w.view.CanvasPosition - (before - V2.new(index * 10, index * 4))).Magnitude < 0.001)
						:toBe(true)
				end
				t:expect(button.Position.X):toBe(220)
				local detector = Nodes.as(w.view:FindFirstChild("ZoomPanDetector"), "UIDragDetector")
				local atRest = w.view.CanvasPosition
				Nodes.fire(detector.DragStart, V2.new(270, 256))
				Nodes.fire(detector.DragContinue, V2.new(300, 256))
				t:expect(w.view.CanvasPosition):toBe(atRest)
				local endAt = w.view.CanvasPosition
				w.lift(button)
				w.setMouse(V2.new(300, 256))
				t:expect(w.view.CanvasPosition):toBe(endAt)
				w.engine.heartbeat:Fire(0.016)
				t:expect(w.view.CanvasPosition):toBe(endAt)
			end
		)
	end

	harness:case("accepts zero-scale pinch begin and preserves the inset-adjusted focus", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		local V2, E = w.engine.types.Vector2, w.engine.types.Enum
		local before = w.view.CanvasPosition
		local localAt = V2.new(200, 150)
		local point = (localAt + before) / w.scale.Scale
		Nodes.fire(w.input.TouchPinch, { V2.new(170, 186), V2.new(270, 286) }, 0, 0, E.UserInputState.Begin, true)
		t:expect(w.scale.Scale):toBe(2)
		for index = 1, 10 do
			local ratio = 1 + index / 20
			Nodes.fire(
				w.input.TouchPinch,
				{ V2.new(170, 186), V2.new(270, 286) },
				ratio,
				0,
				E.UserInputState.Change,
				true
			)
			t:expect(w.scale.Scale):toBe(2 * ratio)
			t:expect((point * w.scale.Scale - w.view.CanvasPosition - localAt).Magnitude < 0.001):toBe(true)
		end
		local last = w.scale.Scale
		Nodes.fire(w.input.TouchPinch, {}, 0, 0, E.UserInputState.End, true)
		t:expect(w.scale.Scale):toBe(last)
	end)

	harness:case("keeps Ctrl-wheel focus and plain wheel inside the board", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		local V2 = w.engine.types.Vector2
		w.mouse(V2.new(220, 180))
		local before = w.view.CanvasPosition
		local localAt = V2.new(200, 150)
		local point = (localAt + before) / w.scale.Scale
		local outer = w.outer.CanvasPosition
		w.setControl(true)
		w.wheel(1)
		if w.view.ScrollingEnabled then
			w.view.CanvasPosition += V2.new(0, -40)
		elseif w.outer.ScrollingEnabled then
			w.outer.CanvasPosition += V2.new(0, -40)
		end
		for _ = 1, 20 do
			w.engine.heartbeat:Fire(0.016)
			t:expect((point * w.scale.Scale - w.view.CanvasPosition - localAt).Magnitude < 0.001):toBe(true)
		end
		t:expect(w.outer.CanvasPosition):toBe(outer)
		w.setControl(false)
		before = w.view.CanvasPosition
		w.wheel(1)
		if w.view.ScrollingEnabled then
			w.view.CanvasPosition += V2.new(0, -40)
		elseif w.outer.ScrollingEnabled then
			w.outer.CanvasPosition += V2.new(0, -40)
		end
		t:expect(w.view.CanvasPosition.Y < before.Y):toBe(true)
		t:expect(w.outer.CanvasPosition):toBe(outer)
		w.setMouse(V2.new(700, 756))
		t:expect(w.outer.ScrollingEnabled):toBe(true)
	end)

	for _, className in { "Frame", "TextButton" } do
		harness:case("one wheel notch over a child " .. className .. " and the view pans the board once", function(t)
			local w = inputWorld()
			t:defer(w.stop)
			local V2, V3, E = w.engine.types.Vector2, w.engine.types.Vector3, w.engine.types.Enum
			local child = w.engine.new(className)
			assert(child:IsA("GuiObject"))
			child.Active = className == "TextButton"
			child.Parent = w.view:FindFirstChild("ZoomContent")
			w.mouse(V2.new(220, 180))
			local before = w.view.CanvasPosition
			local notch = w.event(E.UserInputType.MouseWheel, V2.new(220, 180), E.UserInputState.Begin)
			notch.Position = V3.new(220, 180, -1)
			local nativeChild = FixtureRoblox.assertInstance(child)
			local nativeView = FixtureRoblox.assertInstance(w.view)
			w.engine.environment.fire(nativeChild, "InputBegan", notch)
			w.engine.environment.fire(nativeView, "InputChanged", notch)
			local step = 48
			t:expect(w.view.CanvasPosition):toBe(before + V2.new(0, step))
			w.engine.environment.fire(nativeChild, "InputChanged", notch)
			w.engine.environment.fire(nativeView, "InputChanged", notch)
			t:expect(w.view.CanvasPosition):toBe(before + V2.new(0, 2 * step))
		end)
	end

	harness:case("Shift with the wheel pans the board sideways from the notch's own modifiers", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		local V2, V3, E = w.engine.types.Vector2, w.engine.types.Vector3, w.engine.types.Enum
		w.mouse(V2.new(220, 180))
		local before = w.view.CanvasPosition
		local notch = w.event(E.UserInputType.MouseWheel, V2.new(220, 180), E.UserInputState.Change)
		notch.Position = V3.new(220, 180, -1)
		w.engine.environment.fakeOn(
			FixtureRoblox.assertInstance(notch),
			"IsModifierKeyDown",
			function(_self: unknown, key: Enum.ModifierKey): boolean
				return key == E.ModifierKey.Shift
			end
		)
		w.engine.environment.fire(FixtureRoblox.assertInstance(w.view), "InputChanged", notch)
		local step = 48
		t:expect(w.view.CanvasPosition):toBe(before + V2.new(step, 0))
		t:expect(w.scale.Scale):toBe(2)
	end)

	harness:case("where FacetPointer is inert the view holds its page while the mouse is over it", function(t)
		local w = inputWorld(nil, nil, true)
		t:defer(w.stop)
		local V2 = w.engine.types.Vector2
		t:expect(w.outer.ScrollingEnabled):toBe(true)
		w.mouse(V2.new(220, 180))
		t:expect(w.outer.ScrollingEnabled):toBe(false)
		w.mouse(V2.new(700, 700))
		t:expect(w.outer.ScrollingEnabled):toBe(true)
		t:expect(w.host:FindFirstChild("FacetPointer", true)):toBeNil()
	end)

	harness:case("a mouse press over a child button ends when released over the page", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		local V2, E = w.engine.types.Vector2, w.engine.types.Enum
		local child = w.engine.new("TextButton")
		child.Parent = w.view:FindFirstChild("ZoomContent")
		w.engine.environment.fakeOn(w.player, "GetGuiObjectsAtPosition", function()
			return { child, w.view, w.outer }
		end)
		w.mouse(V2.new(220, 180))
		local press = w.event(E.UserInputType.MouseButton1, V2.new(220, 180), E.UserInputState.Begin)
		w.press(press)
		local before = w.view.CanvasPosition
		w.mouse(V2.new(260, 180))
		t:expect(w.view.CanvasPosition):toBe(before - V2.new(40, 0))
		w.mouse(V2.new(700, 700))
		w.lift(press)
		local after = w.view.CanvasPosition
		w.mouse(V2.new(220, 180))
		t:expect(w.view.CanvasPosition):toBe(after)
	end)

	harness:case("descendants add no press listeners and a node moved to another view presses there", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		local V2, E = w.engine.types.Vector2, w.engine.types.Enum
		local canvas = assert(w.view:FindFirstChild("ZoomContent"))
		local baseline = w.engine.census().connections
		local nodes: { Instance } = {}
		for index = 1, 40 do
			local node = w.engine.new("Frame")
			node.Name = "Added" .. index
			node.Parent = canvas
			table.insert(nodes, node)
		end
		t:expect(w.engine.census().connections):toBe(baseline)
		for _, node in nodes do
			node.Parent = nil
		end
		t:expect(w.engine.census().connections):toBe(baseline)
		local other: ScrollingFrame? = nil
		local stopOther = w.runtime.mount(function()
			other = w.UI.ZoomView {
				zoom = Facet.Compose.cell(2),
				contentSize = V2.new(1000, 1000),
				content = function(): GuiObject
					return w.Host.Frame { Name = "OtherBoard" }
				end,
			}
			return w.Host.ScreenGui { other }
		end, w.player)
		t:defer(stopOther)
		local second = assert(other)
		w.engine.environment.poke(FixtureRoblox.assertInstance(second), "AbsolutePosition", V2.new(20, 30))
		w.engine.environment.poke(FixtureRoblox.assertInstance(second), "AbsoluteWindowSize", V2.new(400, 400))
		second.ResetScrollVelocity = function(): nil
			return nil
		end
		w.engine.heartbeat:Fire(0.016)
		local moved = w.engine.new("TextButton")
		moved.Parent = canvas
		moved.Parent = assert(second:FindFirstChild("ZoomContent"))
		w.engine.environment.fakeOn(w.player, "GetGuiObjectsAtPosition", function()
			return { moved, second }
		end)
		w.mouse(V2.new(220, 180))
		local press = w.event(E.UserInputType.MouseButton1, V2.new(220, 180), E.UserInputState.Begin)
		w.engine.environment.fire(FixtureRoblox.assertInstance(moved), "InputBegan", press)
		Nodes.fire(w.input.InputBegan, press, true)
		local first, before = w.view.CanvasPosition, second.CanvasPosition
		w.mouse(V2.new(260, 180))
		t:expect(second.CanvasPosition):toBe(before - V2.new(40, 0))
		t:expect(w.view.CanvasPosition):toBe(first)
		w.lift(press)
	end)

	harness:case("wheel hands the scroll chain to the page only at the board edge", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		w.wheel(-100)
		t:expect(w.view.CanvasPosition.Y):toBe(1600)
		w.engine.heartbeat:Fire(1 / 60)
		t:expect(w.outer.ScrollingEnabled):toBe(true)
		w.wheel(-1)
		t:expect(w.outer.ScrollingEnabled):toBe(true)
		w.wheel(1)
		t:expect(w.view.CanvasPosition.Y < 1600):toBe(true)
		t:expect(w.outer.ScrollingEnabled):toBe(false)
	end)

	harness:case("releases wheel ownership for overlays focus loss disable and disposal", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		local V2 = w.engine.types.Vector2
		w.mouse(V2.new(220, 180))
		t:expect(w.outer.ScrollingEnabled):toBe(false)
		Nodes.fire(w.input.WindowFocusReleased)
		t:expect(w.outer.ScrollingEnabled):toBe(true)
		w.engine.heartbeat:Fire(0.016)
		t:expect(w.outer.ScrollingEnabled):toBe(true)
		Nodes.fire(w.input.WindowFocused)
		w.mouse(V2.new(221, 180))
		t:expect(w.outer.ScrollingEnabled):toBe(false)
		local blocker = w.engine.new("TextButton")
		w.engine.environment.fakeOn(w.player, "GetGuiObjectsAtPosition", function()
			return { blocker, w.view, w.outer }
		end)
		w.mouse(V2.new(220, 180))
		t:expect(w.outer.ScrollingEnabled):toBe(true)
		w.engine.environment.fakeOn(w.player, "GetGuiObjectsAtPosition", function()
			return { w.view, w.outer }
		end)
		w.view.Visible = false
		w.engine.heartbeat:Fire(0.016)
		t:expect(w.outer.ScrollingEnabled):toBe(true)
		w.view.Visible = true
		w.engine.heartbeat:Fire(0.016)
		t:expect(w.outer.ScrollingEnabled):toBe(false)
		w.enabled:set(false)
		w.engine.heartbeat:Fire(0.016)
		t:expect(w.outer.ScrollingEnabled):toBe(true)
		t:expect(w.view.ScrollingEnabled):toBe(false)
		w.enabled:set(true)
		w.engine.heartbeat:Fire(0.016)
		t:expect(w.outer.ScrollingEnabled):toBe(false)
		w.outer.ClipsDescendants = true
		w.engine.environment.poke(FixtureRoblox.assertInstance(w.outer), "AbsolutePosition", V2.zero)
		w.engine.environment.poke(FixtureRoblox.assertInstance(w.outer), "AbsoluteSize", V2.new(100, 100))
		w.engine.heartbeat:Fire(0.016)
		t:expect(w.outer.ScrollingEnabled):toBe(true)
		w.outer.ClipsDescendants = false
		w.engine.heartbeat:Fire(0.016)
		t:expect(w.outer.ScrollingEnabled):toBe(false)
		w.stop()
		t:expect(w.outer.ScrollingEnabled):toBe(true)
	end)

	harness:case("releases the mouse scroll hold for touch during an ownerless frame callback", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		w.mouse(w.engine.types.Vector2.new(220, 180))
		t:expect(w.view.ScrollingEnabled):toBe(false)
		w.engine.environment.poke(w.input, "PreferredInput", w.engine.types.Enum.PreferredInput.Touch)
		w.engine.heartbeat:Fire(0.016)
		t:expect(w.view.ScrollingEnabled):toBe(true)
		t:expect(w.outer.ScrollingEnabled):toBe(true)
	end)
end
