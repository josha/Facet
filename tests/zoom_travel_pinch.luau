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
	harness:case("keeps pinch scroll ownership across a mouse to touch switch", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		local V2, E = w.engine.types.Vector2, w.engine.types.Enum
		w.mouse(V2.new(220, 180))
		t:expect(w.outer.ScrollingEnabled):toBe(false)
		w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Touch)
		Nodes.fire(w.input.TouchPinch, { V2.new(170, 186), V2.new(270, 286) }, 0, 0, E.UserInputState.Begin, true)
		Nodes.fire(w.input.TouchPinch, { V2.new(170, 186), V2.new(270, 286) }, 1.25, 0, E.UserInputState.Change, true)
		t:expect(w.view.ScrollingEnabled):toBe(false)
		t:expect(w.outer.ScrollingEnabled):toBe(false)
		Nodes.fire(w.input.TouchPinch, {}, 0, 0, E.UserInputState.End, true)
		t:expect(w.view.ScrollingEnabled):toBe(true)
		t:expect(w.outer.ScrollingEnabled):toBe(true)
	end)

	harness:case("a child-held touch released through UserInputService alone leaves the canvas free", function(t)
		local tile: TextButton? = nil
		local w = inputWorld(function(Host, _UI): GuiObject
			tile = Host.TextButton { Name = "Tile" }
			return assert(tile)
		end)
		t:defer(w.stop)
		local V2, V3, E = w.engine.types.Vector2, w.engine.types.Vector3, w.engine.types.Enum
		local child = assert(tile)
		w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Touch)
		w.engine.environment.fakeOn(w.player, "GetGuiObjectsAtPosition", function()
			return { child, w.view, w.outer }
		end)
		local owner = Facet.Compose.createRootOwner(function() end, w.runtime.reactor)
		t:defer(owner.dispose)
		local arbiter = Facet.Compose.withOwner(owner.owner, function()
			return w.UI.gestureArbiter(child)
		end)
		local silent = w.engine.new("BindableEvent")
		local value = w.event(E.UserInputType.Touch, V2.new(220, 236), E.UserInputState.Begin)
		w.engine.environment.fakeOn(
			FixtureRoblox.assertInstance(value),
			"GetPropertyChangedSignal",
			function(_self: unknown, _name: string)
				return silent.Event
			end
		)
		w.press(value)
		arbiter.begin(value, V2.new(220, 236), { pickup = "immediate" })
		value.Position = V3.new(220, 230, 0)
		Nodes.fire(w.input.InputChanged, value, true)
		w.lift(value)
		w.engine.heartbeat:Fire(0.016)
		local placed = w.view.CanvasPosition + V2.new(0, 40)
		w.view.CanvasPosition = placed
		w.engine.heartbeat:Fire(0.016)
		t:expect(w.view.CanvasPosition):toBe(placed)
	end)

	harness:case("touch movement and release come from UserInputService, not the touch's own signals", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		local V2, V3, E = w.engine.types.Vector2, w.engine.types.Vector3, w.engine.types.Enum
		w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Touch)
		local silent = w.engine.new("BindableEvent")
		local function touch(at: Vector2): InputObject
			local value = w.event(E.UserInputType.Touch, at, E.UserInputState.Begin)
			w.engine.environment.fakeOn(
				FixtureRoblox.assertInstance(value),
				"GetPropertyChangedSignal",
				function(_self: unknown, _name: string)
					return silent.Event
				end
			)
			return value
		end
		local before = w.scale.Scale
		local canvas = w.view.CanvasPosition
		for _ = 1, 2 do
			local value = touch(V2.new(220, 236))
			w.press(value)
			for step = 1, 5 do
				value.Position = V3.new(220, 236 - step * 20, 0)
				Nodes.fire(w.input.InputChanged, value, true)
			end
			w.lift(value)
		end
		for _ = 1, 40 do
			w.engine.heartbeat:Fire(0.016)
		end
		t:expect(w.scale.Scale):toBe(before)
		t:expect(w.view.CanvasPosition):toBe(canvas)
		for _ = 1, 2 do
			local value = touch(V2.new(220, 236))
			w.press(value)
			w.lift(value)
		end
		for _ = 1, 40 do
			w.engine.heartbeat:Fire(0.016)
		end
		t:expect(w.scale.Scale ~= before):toBe(true)
	end)

	harness:case("a touch drag that starts on a child button neither pans nor zooms the board", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		local V2, V3, E = w.engine.types.Vector2, w.engine.types.Vector3, w.engine.types.Enum
		w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Touch)
		local child = w.engine.new("TextButton")
		child.Parent = w.view:FindFirstChild("ZoomContent")
		w.engine.environment.fakeOn(w.player, "GetGuiObjectsAtPosition", function()
			return { child, w.view, w.outer }
		end)
		local before, canvas = w.scale.Scale, w.view.CanvasPosition
		for _ = 1, 2 do
			local value = w.event(E.UserInputType.Touch, V2.new(220, 236), E.UserInputState.Begin)
			w.press(value)
			value.Position = V3.new(220, 176, 0)
			Nodes.fire(w.input.InputChanged, value, true)
			w.lift(value)
		end
		for _ = 1, 40 do
			w.engine.heartbeat:Fire(0.016)
		end
		t:expect(w.scale.Scale):toBe(before)
		t:expect(w.view.CanvasPosition):toBe(canvas)
	end)

	harness:case("a touch double tap on board content toggles zoom only inside the viewport", function(t)
		local w = inputWorld()
		t:defer(w.stop)
		local V2, E = w.engine.types.Vector2, w.engine.types.Enum
		w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Touch)
		local before = w.scale.Scale
		for _ = 1, 2 do
			local touch = w.event(E.UserInputType.Touch, V2.new(220, 236), E.UserInputState.Begin)
			w.press(touch)
			w.lift(touch)
		end
		for _ = 1, 40 do
			w.engine.heartbeat:Fire(0.016)
		end
		t:expect(w.scale.Scale ~= before):toBe(true)
		local outside = w.scale.Scale
		for _ = 1, 2 do
			local touch = w.event(E.UserInputType.Touch, V2.new(560, 560), E.UserInputState.Begin)
			w.press(touch)
			w.lift(touch)
		end
		for _ = 1, 40 do
			w.engine.heartbeat:Fire(0.016)
		end
		t:expect(w.scale.Scale):toBe(outside)
	end)

	for _, touch in { false, true } do
		for _, native in { false, true } do
			harness:case(
				(if touch then "touch" else "mouse")
					.. " double taps over "
					.. (if native then "native" else "Facet")
					.. " child buttons preserve one activation and toggle anchored zoom and fit",
				function(t)
					local activations = 0
					local first: TextButton
					local second: TextButton
					local w = inputWorld(function(Host, UI): GuiObject
						local function activate()
							activations += 1
						end
						if native then
							first = Host.TextButton { Activated = activate, Active = true }
							second = Host.TextButton { Activated = activate, Active = true }
						else
							first = UI.Button { label = "First", onActivate = activate }
							second = UI.Button { label = "Second", onActivate = activate }
						end
						return Host.Frame { first, second }
					end)
					t:defer(w.stop)
					local V2, E = w.engine.types.Vector2, w.engine.types.Enum
					local point = V2.new(170, 180)
					w.setMouse(point + V2.new(0, 56))
					local hit = first
					w.engine.environment.fakeOn(w.player, "GetGuiObjectsAtPosition", function(): { GuiObject }
						return { hit, w.view }
					end)
					local function settle()
						for _ = 1, 40 do
							w.engine.heartbeat:Fire(0.016)
						end
					end
					local function tap(button: TextButton, beforeEnd: boolean, suppressed: boolean)
						hit = button
						local pointer = w.event(
							if touch then E.UserInputType.Touch else E.UserInputType.MouseButton1,
							point,
							E.UserInputState.Begin
						)
						w.press(pointer)
						w.engine.heartbeat:Fire(0)
						t:expect(first.Active):toBe(not suppressed)
						t:expect(second.Active):toBe(not suppressed)
						local function activate()
							if not native or button.Active then
								w.engine.environment.fire(FixtureRoblox.assertInstance(button), "Activated", pointer, 1)
							end
						end
						if beforeEnd then
							activate()
						end
						w.lift(pointer)
						if not beforeEnd then
							activate()
						end
					end
					assert(w.controls.fit)()
					settle()
					tap(first, true, false)
					t:expect(activations):toBe(1)
					t:expect(w.zoom:peek()):toBe(0.4)
					tap(second, false, true)
					t:expect(activations):toBe(1)
					t:expect(w.zoom:peek()):toBe(2)
					settle()
					t:expect(first.Active and second.Active):toBe(true)
					t:expect(math.abs(w.view.CanvasPosition.X - 600)):toBeLessThan(0.001)
					t:expect(math.abs(w.view.CanvasPosition.Y - 600)):toBeLessThan(0.001)
					tap(first, false, false)
					t:expect(activations):toBe(2)
					tap(second, true, true)
					t:expect(activations):toBe(2)
					settle()
					t:expect(w.scale.Scale):toBe(0.4)
					t:expect(w.view.CanvasPosition.Magnitude):toBe(0)
					tap(first, false, false)
					settle()
					t:expect(activations):toBe(3)
					t:expect(w.zoom:peek()):toBe(0.4)
				end
			)
		end
	end

	harness:case("text editing and active child surfaces keep rapid taps without camera movement", function(t)
		for _, className in { "TextBox", "Frame" } do
			for _, touch in { false, true } do
				local w = inputWorld()
				t:defer(w.stop)
				local V2, E = w.engine.types.Vector2, w.engine.types.Enum
				local child = Nodes.as(w.engine.new(className), "GuiObject")
				child.Active = true
				child.Parent = w.view:FindFirstChild("ZoomContent")
				local label = w.engine.new("TextLabel")
				label.Parent = child
				w.engine.environment.fakeOn(w.player, "GetGuiObjectsAtPosition", function()
					return { label, child, w.view }
				end)
				local before = w.view.CanvasPosition
				for _ = 1, 2 do
					local pointer = w.event(
						if touch then E.UserInputType.Touch else E.UserInputType.MouseButton1,
						V2.new(220, 180),
						E.UserInputState.Begin
					)
					w.press(pointer)
					w.lift(pointer)
				end
				for _ = 1, 40 do
					w.engine.heartbeat:Fire(0.016)
					t:expect(w.scale.Scale):toBe(2)
					t:expect((w.view.CanvasPosition - before).Magnitude < 0.001):toBe(true)
				end
				t:expect(assert(w.controls.zoomAt)(1.5)):toBe(true)
				t:expect(w.zoom:peek()):toBe(1.5)
			end
		end
	end)
end
