--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local Shared = require("../src/ui/types")
local ZoomTypes = require("../src/ui/zoom_travel_types")
local ZoomTypesControls = require("../src/ui/control_types")
local engineLib = require("./lib/native_engine")
local geometry = require("../src/ui/zoom_geometry")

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
	local scale = view:FindFirstChild("ZoomScale", true) :: UIScale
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
	harness:suite("zoom and travel", function()
		harness:case("D-pad and A enter a board at its viewport centre or preferred visible target", {
			id = "zoom_travel::console board entry",
			run = function(t)
				local preferred = Facet.Compose.cell<<GuiObject?>>(nil)
				local world = inputWorld(function(Host, _UI)
					local children: { GuiObject } = {}
					for index = 1, 225 do
						children[index] = Host.TextButton { Name = "Cell" .. index, Selectable = true }
					end
					return Host.Frame("Board")(children)
				end, preferred)
				t:defer(world.stop)
				local V2, E = world.engine.types.Vector2, world.engine.types.Enum
				local board = assert(world.view:FindFirstChild("Board", true))
				local cells: { GuiObject } = {}
				for index = 1, 225 do
					local cell = assert(board:FindFirstChild("Cell" .. index))
					assert(cell:IsA("GuiObject"))
					cells[index] = cell
					world.engine.environment.poke(
						VerifyRoblox.assertInstance(cell),
						"AbsolutePosition",
						V2.new(20 + ((index - 1) % 15) * 24, 30 + math.floor((index - 1) / 15) * 24)
					)
					world.engine.environment.poke(VerifyRoblox.assertInstance(cell), "AbsoluteSize", V2.new(20, 20))
				end
				local action: Instance? = nil
				for _, node in world.host:GetDescendants() do
					if node:IsA("InputAction") and node.Name == "ZoomEnter" then
						action = node
					end
				end
				local enter = VerifyRoblox.assertInstance(assert(action))
				local enterAction = assert(action) :: InputAction
				local keys: { [Enum.KeyCode]: boolean } = {}
				for _, binding in enterAction:GetChildren() do
					if binding:IsA("InputBinding") then
						keys[binding.KeyCode] = true
					end
				end
				for _, key in
					{ E.KeyCode.DPadUp, E.KeyCode.DPadDown, E.KeyCode.DPadLeft, E.KeyCode.DPadRight, E.KeyCode.ButtonA }
				do
					t:expect(keys[key]):toBe(true)
				end
				world.gui.SelectedObject = world.view
				world.engine.environment.fire(enter, "Pressed")
				t:expect(world.gui.SelectedObject):toBe(cells[129])
				preferred:set(cells[1])
				world.gui.SelectedObject = world.view
				world.engine.environment.fire(enter, "Pressed")
				t:expect(world.gui.SelectedObject):toBe(cells[1])
				cells[1].Visible = false
				world.gui.SelectedObject = world.view
				world.engine.environment.fire(enter, "Pressed")
				t:expect(world.gui.SelectedObject):toBe(cells[129])
				cells[1].Visible = true
				world.engine.environment.poke(
					VerifyRoblox.assertInstance(cells[1]),
					"AbsolutePosition",
					V2.new(-1000, -1000)
				)
				world.gui.SelectedObject = world.view
				world.engine.environment.fire(enter, "Pressed")
				t:expect(world.gui.SelectedObject):toBe(cells[129])
				cells[129].Interactable = false
				world.gui.SelectedObject = world.view
				world.engine.environment.fire(enter, "Pressed")
				t:expect(world.gui.SelectedObject == cells[129]):toBe(false)
				preferred:set(world.outer)
				cells[129].Interactable = true
				world.gui.SelectedObject = world.view
				world.engine.environment.fire(enter, "Pressed")
				t:expect(world.gui.SelectedObject):toBe(cells[129])
				world.engine.environment.fire(enter, "Pressed")
				t:expect(world.gui.SelectedObject):toBe(cells[129])
				world.engine.environment.poke(VerifyRoblox.assertInstance(world.view), "AbsoluteWindowSize", V2.zero)
				world.gui.SelectedObject = world.view
				world.engine.environment.fire(enter, "Pressed")
				t:expect(world.gui.SelectedObject):toBe(world.view)
				world.engine.environment.poke(
					VerifyRoblox.assertInstance(world.view),
					"AbsoluteWindowSize",
					V2.new(400, 400)
				)
				world.enabled:set(false)
				world.gui.SelectedObject = world.view
				world.engine.environment.fire(enter, "Pressed")
				t:expect(world.gui.SelectedObject):toBe(world.view)
			end,
		})

		harness:case("rectangle focus retargets from the painted viewport at unchanged scale", function(t)
			local world = inputWorld()
			t:defer(world.stop)
			local before = world.view.CanvasPosition
			assert(world.controls.zoomTo)({ x = 700, y = 700, w = 200, h = 200 })
			world.engine.heartbeat:Fire(0)
			t:expect(math.floor((world.view.CanvasPosition - before).Magnitude * 1000)):toBe(0)
			for _ = 1, 4 do
				world.engine.heartbeat:Fire(0.016)
			end
			local partial = world.view.CanvasPosition
			t:expect(partial.X > before.X and partial.X < 1400):toBe(true)
			assert(world.controls.zoomTo)({ x = 0, y = 0, w = 200, h = 200 })
			world.engine.heartbeat:Fire(0)
			t:expect(math.floor((world.view.CanvasPosition - partial).Magnitude * 1000)):toBe(0)
			for _ = 1, 30 do
				world.engine.heartbeat:Fire(0.016)
			end
			t:expect(world.view.CanvasPosition.X):toBe(0)
			t:expect(world.view.CanvasPosition.Y):toBe(0)
			t:expect(world.scale.Scale):toBe(2)
		end)
		harness:case("fit starts from a panned viewport without a position jump", function(t)
			local world = inputWorld()
			t:defer(world.stop)
			world.view.CanvasPosition = world.engine.types.Vector2.new(1200, 300)
			local before = world.view.CanvasPosition
			assert(world.controls.fit)()
			world.engine.heartbeat:Fire(0)
			t:expect((world.view.CanvasPosition - before).Magnitude < 0.001):toBe(true)
			for _ = 1, 30 do
				world.engine.heartbeat:Fire(0.016)
			end
			t:expect(world.scale.Scale):toBe(0.4)
			t:expect(world.view.CanvasPosition.Magnitude):toBe(0)
		end)
		harness:case("fit and rectangle zoom wait for a measured viewport", function(t)
			local world = inputWorld()
			t:defer(world.stop)
			local V2 = world.engine.types.Vector2
			for _, bounds in { V2.zero, V2.new(0, 400), V2.new(400, 0) } do
				world.engine.environment.poke(FixtureRoblox.assertInstance(world.view), "AbsoluteWindowSize", bounds)
				t:expect(assert(world.controls.fit)()):toBe(false)
				t:expect(assert(world.controls.zoomTo)({ x = 400, y = 400, w = 200, h = 200 })):toBe(false)
				t:expect(world.zoom:peek()):toBe(2)
			end
			world.engine.environment.poke(
				FixtureRoblox.assertInstance(world.view),
				"AbsoluteWindowSize",
				V2.new(400, 400)
			)
			t:expect(assert(world.controls.fit)()):toBe(true)
			t:expect(world.zoom:peek()):toBe(0.4)
			t:expect(assert(world.controls.zoomTo)({ x = 400, y = 400, w = 200, h = 200 })):toBe(true)
			t:expect(world.zoom:peek()):toBe(2)
		end)
		harness:case("holds a focus point on every scale sample and clamps each edge", function(t)
			for index = 0, 120 do
				local scale = 0.5 + index / 120 * 2
				local offset, inset = geometry.axis(400, 1000, scale, 500, 200)
				t:expect(math.abs(500 * scale + inset - offset - 200) < 0.000001):toBe(true)
				t:expect(offset >= 0 and offset <= 1000 * scale - 400):toBe(true)
			end
			local low = geometry.axis(400, 1000, 2, -100, 200)
			local high = geometry.axis(400, 1000, 2, 2000, 200)
			t:expect(low):toBe(0)
			t:expect(high):toBe(1600)
			local offset, inset = geometry.axis(400, 100, 1, 50, 200)
			t:expect(offset):toBe(0)
			t:expect(inset):toBe(150)
			t:expect(geometry.point(1, offset, inset, 200)):toBe(50)
			t:expect(geometry.rectangle(400, 300, { x = 10, y = 10, w = 100, h = 100 })):toBe(3)
		end)

		harness:case("applies pinch and pointer pan in input callbacks and freezes child drag", function(t)
			local engine, fixture = engineLib.new({ lenientProperties = true })
			local tracking = fixture.track()
			t:defer(tracking.stop)
			local C = Facet.Compose
			local runtime = Facet.Roblox.createRuntime(engine)
			local Host = Facet.host(runtime)
			local input = engine.new("UserInputService")
			local gui = engine.new("GuiService")
			local UI = Facet.controls(runtime, { types = engine.types, userInputService = input, guiService = gui })
			local zoom: Facet.Value<number>
			local view: ScrollingFrame
			local tile: TextButton
			local controls: Facet.ZoomControls = {}
			local enabled: Facet.Value<boolean>
			local stop = runtime.mount(function()
				zoom = C.cell(1)
				enabled = C.cell(true)
				view = UI.ZoomView {
					contentSize = engine.types.Vector2.new(1000, 1000),
					zoom = zoom,
					controls = controls,
					enabled = enabled,
					content = function(): GuiObject
						tile = Host.TextButton { Name = "Tile", Size = engine.types.UDim2.fromOffset(60, 60) }
						return tile
					end,
				}
				return Host.ScreenGui { view }
			end, engine.new("Folder"))
			t:defer(function()
				stop()
				runtime:dispose()
			end)
			engine.environment.poke(
				FixtureRoblox.assertInstance(view),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(400, 400)
			)
			local resets = 0
			view.ResetScrollVelocity = function(): nil
				resets += 1
				return nil
			end
			engine.heartbeat:Fire(0.016)
			local count = #tracking.created
			local canvas = view:FindFirstChild("ZoomContent") :: Frame
			local scale = canvas:FindFirstChild("ZoomScale") :: UIScale
			assert(controls.zoomTo)({ x = 400, y = 400, w = 200, h = 200 })
			local previous = scale.Scale
			for _ = 1, 20 do
				engine.heartbeat:Fire(0.016)
				t:expect(scale.Scale >= previous):toBe(true)
				t:expect(math.abs(500 * scale.Scale - view.CanvasPosition.X - 200) < 0.001):toBe(true)
				previous = scale.Scale
			end
			t:expect(scale.Scale):toBe(2)
			t:expect(#tracking.created):toBe(count)
			local V2, E = engine.types.Vector2, engine.types.Enum
			Nodes.fire(input.TouchPinch, { V2.new(150, 150), V2.new(250, 250) }, 1, 0, E.UserInputState.Begin, false)
			Nodes.fire(
				input.TouchPinch,
				{ V2.new(150, 150), V2.new(250, 250) },
				1.25,
				0,
				E.UserInputState.Change,
				false
			)
			t:expect(scale.Scale):toBe(2.5)
			engine.heartbeat:Fire(0.016)
			t:expect(scale.Scale):toBe(2.5)
			t:expect(view.ScrollingEnabled):toBe(false)
			t:expect(math.abs(500 * scale.Scale - view.CanvasPosition.X - 200) < 0.001):toBe(true)
			Nodes.fire(input.TouchPinch, {}, 1.25, 0, E.UserInputState.End, false)
			t:expect(view.ScrollingEnabled):toBe(true)
			assert(controls.zoomTo)({ x = 400, y = 400, w = 200, h = 200 })
			for _ = 1, 20 do
				engine.heartbeat:Fire(0.016)
			end
			local pointer = engine.new("InputObject")
			pointer.UserInputType = engine.types.Enum.UserInputType.Touch
			pointer.UserInputState = engine.types.Enum.UserInputState.Begin
			pointer.Position = engine.types.Vector3.new(10, 10, 0)
			engine.environment.fire(FixtureRoblox.assertInstance(tile), "InputBegan", pointer)
			Nodes.fire(input.InputBegan, pointer, false)
			local owner = C.createRootOwner(function() end, runtime.reactor)
			local arbiter = C.withOwner(owner.owner, function()
				return UI.gestureArbiter(tile)
			end)
			t:defer(owner.dispose)
			arbiter.begin(pointer, engine.types.Vector2.new(10, 10), { pickup = "immediate" })
			zoom:set(3)
			for _ = 1, 20 do
				engine.heartbeat:Fire(0.016)
				t:expect(scale.Scale):toBe(2)
			end
			arbiter.move(pointer, engine.types.Vector2.new(100, 100))
			tile.Parent = nil
			for _ = 1, 10 do
				engine.heartbeat:Fire(0.016)
				t:expect(scale.Scale):toBe(2)
			end
			tile.Parent = canvas
			arbiter.finish(pointer)
			pointer.UserInputState = engine.types.Enum.UserInputState.End
			Nodes.fire(input.InputEnded, pointer, false)
			for _ = 1, 20 do
				engine.heartbeat:Fire(0.016)
			end
			t:expect(scale.Scale):toBe(3)
			t:expect(resets):toBe(2)
			t:expect(#tracking.created):toBe(count + 1)
			gui.SelectedObject = view
			for _, node in tracking.created do
				if node:IsA("InputAction") then
					local action = VerifyRoblox.assertInstance(node)
					if action.Name == "ZoomOut" then
						engine.environment.fire(action, "Pressed")
					end
				end
			end
			for _ = 1, 20 do
				engine.heartbeat:Fire(0.016)
			end
			t:expect(math.abs(scale.Scale - 2.4) < 0.001):toBe(true)
			local detector = Nodes.as(view:FindFirstChild("ZoomPanDetector"), "UIDragDetector")
			assert(detector)
			local before = view.CanvasPosition
			local native = (
				detector :: unknown
			) :: { DragStart: engineLib.Signal<Vector2>, DragContinue: engineLib.Signal<Vector2> }
			native.DragStart:Fire(V2.new(200, 200))
			native.DragContinue:Fire(V2.new(250, 200))
			t:expect(math.abs(view.CanvasPosition.X - before.X + 50) < 0.001):toBe(true)
			engine.heartbeat:Fire(0.016)
			t:expect(math.abs(view.CanvasPosition.X - before.X + 50) < 0.001):toBe(true)
			enabled:set(false)
			t:expect(view.ScrollingEnabled):toBe(false)
			t:expect(assert(controls.fit)()):toBe(false)
		end)

		for _, inert in { false, true } do
			harness:case(
				"pans from separate native mouse movement objects before the next frame"
					.. (if inert then " where FacetPointer is inert" else ""),
				function(t)
					local w = inputWorld(nil, nil, inert)
					t:defer(w.stop)
					local V2, E = w.engine.types.Vector2, w.engine.types.Enum
					local button = w.event(E.UserInputType.MouseButton1, V2.new(220, 180), E.UserInputState.Begin)
					local nativeView = (w.view :: unknown) :: { InputBegan: engineLib.Signal<InputObject> }
					nativeView.InputBegan:Fire(button)
					Nodes.fire(w.input.InputBegan, button, true)
					local before = w.view.CanvasPosition
					for index = 1, 5 do
						local at = V2.new(220 + index * 10, 180 + index * 4)
						w.setMouse(at + V2.new(0, 56))
						t:expect((w.view.CanvasPosition - (before - V2.new(index * 10, index * 4))).Magnitude < 0.001)
							:toBe(true)
					end
					t:expect(button.Position.X):toBe(220)
					local detector = (w.view:FindFirstChild("ZoomPanDetector") :: unknown) :: {
						DragStart: engineLib.Signal<Vector2>,
						DragContinue: engineLib.Signal<Vector2>,
					}
					local atRest = w.view.CanvasPosition
					detector.DragStart:Fire(V2.new(270, 256))
					detector.DragContinue:Fire(V2.new(300, 256))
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
			harness:case(
				"one wheel notch over a child " .. className .. " and the view pans the board once",
				function(t)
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
				end
			)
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

		harness:case("keeps pinch scroll ownership across a mouse to touch switch", function(t)
			local w = inputWorld()
			t:defer(w.stop)
			local V2, E = w.engine.types.Vector2, w.engine.types.Enum
			w.mouse(V2.new(220, 180))
			t:expect(w.outer.ScrollingEnabled):toBe(false)
			w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Touch)
			Nodes.fire(w.input.TouchPinch, { V2.new(170, 186), V2.new(270, 286) }, 0, 0, E.UserInputState.Begin, true)
			Nodes.fire(
				w.input.TouchPinch,
				{ V2.new(170, 186), V2.new(270, 286) },
				1.25,
				0,
				E.UserInputState.Change,
				true
			)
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
									w.engine.environment.fire(
										FixtureRoblox.assertInstance(button),
										"Activated",
										pointer,
										1
									)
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
					local child = w.engine.new(className) :: GuiObject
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

		harness:case("native detector release clears child capture before the camera end callback", function(t)
			local engine = engineLib.new({ lenientProperties = true })
			local C = Facet.Compose
			local runtime = Facet.Roblox.createRuntime(engine)
			local Host = Facet.host(runtime)
			local input = engine.new("UserInputService")
			local UI = Facet.controls(runtime, { types = engine.types, userInputService = input })
			local camera: Facet.ZoomControls = {}
			local tile: TextButton
			local view: ScrollingFrame
			local fitted = false
			local stop = runtime.mount(function()
				view = UI.ZoomView {
					zoom = C.cell(1),
					controls = camera,
					contentSize = engine.types.Vector2.new(900, 900),
					content = function(): GuiObject
						tile = Host.TextButton { Size = engine.types.UDim2.fromOffset(60, 60) }
						UI.draggable(tile, {
							payload = "A",
							touchPickup = "immediate",
							onStart = function()
								t:expect(assert(camera.zoomAt)(2)):toBe(true)
							end,
							onEnd = function()
								fitted = assert(camera.fit)()
							end,
						})
						return tile
					end,
				}
				return Host.ScreenGui { view }
			end, engine.new("Folder"))
			t:defer(function()
				stop()
				runtime:dispose()
			end)
			local V2, E = engine.types.Vector2, engine.types.Enum
			engine.environment.poke(FixtureRoblox.assertInstance(view), "AbsoluteWindowSize", V2.new(360, 320))
			view.ResetScrollVelocity = function(): nil
				return nil
			end
			engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsolutePosition", V2.new(150, 130))
			engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsoluteSize", V2.new(60, 60))
			engine.heartbeat:Fire(1 / 60)
			local pointer = engine.new("InputObject")
			pointer.UserInputType, pointer.UserInputState = E.UserInputType.MouseButton1, E.UserInputState.Begin
			pointer.Position = engine.types.Vector3.new(180, 160, 0)
			local began = (tile.InputBegan :: unknown) :: engineLib.Signal<InputObject>
			began:Fire(pointer)
			Nodes.fire(input.InputBegan, pointer)
			local detector = (tile:FindFirstChild("FacetDragDetector") :: unknown) :: {
				DragStart: engineLib.Signal<Vector2>,
				DragContinue: engineLib.Signal<Vector2>,
				DragEnd: engineLib.Signal<Vector2>,
			}
			detector.DragStart:Fire(V2.new(180, 160))
			detector.DragContinue:Fire(V2.new(200, 180))
			for _ = 1, 120 do
				engine.heartbeat:Fire(1 / 60)
			end
			t:expect(view:GetAttribute("FacetZoom")):toBe(2)
			t:expect(assert(camera.fit)()):toBe(false)
			pointer.UserInputState = E.UserInputState.End
			detector.DragEnd:Fire(V2.new(200, 180))
			t:expect(fitted):toBe(true)
			local previous = 2
			for _ = 1, 125 do
				engine.heartbeat:Fire(1 / 60)
				local value = view:GetAttribute("FacetZoom") :: number
				t:expect(value <= previous):toBe(true)
				previous = value
			end
			t:expect(math.abs(previous - 320 / 900) < 0.001):toBe(true)
			Nodes.fire(input.InputEnded, pointer)
		end)

		harness:case("permits one capture-time camera request and defers later zoom", function(t)
			local engine = engineLib.new({ lenientProperties = true })
			local C = Facet.Compose
			local runtime = Facet.Roblox.createRuntime(engine)
			local Host = Facet.host(runtime)
			local input = engine.new("UserInputService")
			local config: Shared.Config = { types = engine.types, userInputService = input }
			local ctx = require("../src/ui/context")(C, runtime, config)
			local drag = require("../src/ui/drag_session")(ctx)
			local UI = ({} :: unknown) :: ZoomTypesControls.Controls
			require("../src/ui/zoom_view")(ctx, UI)
			local zoom: Facet.Value<number>
			local view: ScrollingFrame
			local tile: TextButton
			local controls: Facet.ZoomControls = {}
			local stop = runtime.mount(function()
				zoom = C.cell(1)
				view = UI.ZoomView {
					zoom = zoom,
					controls = controls,
					contentSize = engine.types.Vector2.new(1000, 1000),
					content = function(): GuiObject
						tile = Host.TextButton { Size = engine.types.UDim2.fromOffset(60, 60) }
						drag.own(tile)
						return tile
					end,
				}
				return Host.ScreenGui { view }
			end, engine.new("Folder"))
			t:defer(function()
				stop()
				runtime:dispose()
			end)
			engine.environment.poke(
				FixtureRoblox.assertInstance(view),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(400, 400)
			)
			view.ResetScrollVelocity = function(): nil
				return nil
			end
			engine.heartbeat:Fire(0.016)
			local scale = view:FindFirstChild("ZoomScale", true) :: UIScale
			drag.begin(tile, {
				payload = "tile",
				onStart = function()
					t:expect(assert(controls.zoomTo)({ x = 400, y = 400, w = 200, h = 200 })):toBe(true)
					t:expect(assert(controls.fit)()):toBe(false)
				end,
			}, "pointer", nil, false, { position = engine.types.Vector2.new(20, 20), source = tile :: GuiObject })
			t:expect(assert(controls.fit)()):toBe(false)
			zoom:set(3)
			local previous = scale.Scale
			for _ = 1, 20 do
				engine.heartbeat:Fire(0.016)
				t:expect(scale.Scale >= previous and scale.Scale <= 2):toBe(true)
				t:expect(math.abs(500 * scale.Scale - view.CanvasPosition.X - 200) < 0.001):toBe(true)
				previous = scale.Scale
			end
			t:expect(scale.Scale):toBe(2)
			local before = view.CanvasPosition
			local detector = (view:FindFirstChild("ZoomPanDetector") :: unknown) :: {
				DragStart: engineLib.Signal<Vector2>,
				DragContinue: engineLib.Signal<Vector2>,
			}
			detector.DragStart:Fire(engine.types.Vector2.new(200, 200))
			detector.DragContinue:Fire(engine.types.Vector2.new(250, 200))
			t:expect(view.CanvasPosition):toBe(before)
			drag.finish(true)
			for _ = 1, 20 do
				engine.heartbeat:Fire(0.016)
			end
			t:expect(scale.Scale):toBe(3)
		end)

		harness:case("capture camera keeps overlay contact and releases onto the drawn target", function(t)
			local engine = engineLib.new()
			local C = Facet.Compose
			local runtime = Facet.Roblox.createRuntime(engine)
			local Host = Facet.host(runtime)
			local input, run = engine.new("UserInputService"), engine.new("RunService")
			local player, screen = engine.new("PlayerGui"), engine.new("ScreenGui")
			screen.Parent = player
			local config: Shared.Config =
				{ types = engine.types, userInputService = input, services = { RunService = run } }
			local ctx = require("../src/ui/context")(C, runtime, config)
			local drag = require("../src/ui/drag_session")(ctx)
			local UI = ({} :: unknown) :: ZoomTypesControls.Controls
			require("../src/ui/zoom_view")(ctx, UI)
			local zoom, controls = C.cell(0.4), {} :: Facet.ZoomControls
			local view: ScrollingFrame
			local tile: TextButton
			local a, b = engine.new("Frame"), engine.new("Frame")
			local placed: GuiObject? = nil
			local stop = runtime.mount(function()
				view = UI.ZoomView {
					zoom = zoom,
					controls = controls,
					contentSize = engine.types.Vector2.new(1000, 1000),
					content = function(): GuiObject
						tile = Host.TextButton {}
						drag.own(tile)
						return tile
					end,
				}
				drag.register(a, {
					onDrop = function()
						placed = a
					end,
				})
				drag.register(b, {
					onDrop = function()
						placed = b
					end,
				})
				return view
			end, screen)
			t:defer(function()
				stop()
				runtime:dispose()
			end)
			a.Parent, b.Parent = view, view
			engine.environment.poke(
				FixtureRoblox.assertInstance(view),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(400, 400)
			)
			view.ResetScrollVelocity = function(): nil
				return nil
			end
			Nodes.fire(run.PreRender, 0)
			local scale = view:FindFirstChild("ZoomScale", true) :: UIScale
			local V2 = engine.types.Vector2
			local function measure()
				engine.environment.poke(a, "AbsolutePosition", V2.new(600, 550) * scale.Scale - view.CanvasPosition)
				engine.environment.poke(b, "AbsolutePosition", V2.new(500, 550) * scale.Scale - view.CanvasPosition)
				engine.environment.poke(FixtureRoblox.assertInstance(a), "AbsoluteSize", V2.new(50, 50) * scale.Scale)
				engine.environment.poke(FixtureRoblox.assertInstance(b), "AbsoluteSize", V2.new(30, 50) * scale.Scale)
			end
			measure()
			view.Changed:Connect(function(property: string)
				if property == "CanvasPosition" then
					measure()
				end
			end)
			engine.environment.fakeOn(
				player,
				"GetGuiObjectsAtPosition",
				function(_player: PlayerGui, x: number, y: number)
					local hits: { GuiObject } = {}
					for _, node in { a, b } do
						local p, size = node.AbsolutePosition, node.AbsoluteSize
						if x >= p.X and x < p.X + size.X and y >= p.Y and y < p.Y + size.Y then
							table.insert(hits, node)
						end
					end
					return hits
				end
			)
			engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsolutePosition", V2.new(170, 200))
			engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsoluteSize", V2.new(44, 44))
			local point = V2.new(190, 220)
			drag.begin(tile, {
				payload = "tile",
				onStart = function()
					t:expect(assert(controls.zoomAt)(2)):toBe(true)
					t:expect(assert(controls.fit)()):toBe(false)
				end,
				onEnd = function()
					t:expect(assert(controls.fit)()):toBe(true)
				end,
			}, "pointer", nil, nil, { position = point, source = tile :: GuiObject })
			local held = assert(drag.state:peek())
			local ghost = assert(held.ghost)
			t:expect(ghost.Parent == screen):toBe(true)
			local duration = ctx.metric("motion.durations.zoom")
			local previous = scale.Scale
			for frame = 1, math.ceil(duration * 120) + 1 do
				if frame == 2 then
					point = V2.new(250, 230)
					drag.update(point)
				end
				engine.heartbeat:Fire(1 / 120)
				Nodes.fire(run.PreRender, 1 / 120)
				t:expect(scale.Scale >= previous):toBe(true)
				t:expect(math.abs(475 * scale.Scale - view.CanvasPosition.X - 190) < 0.001):toBe(true)
				local contact = V2.new(ghost.Position.X.Offset, ghost.Position.Y.Offset)
					+ (held.pickupAnchor - ghost.AnchorPoint) * held.pickupSize
				t:expect((contact - point).Magnitude <= 1):toBe(true)
				previous = scale.Scale
			end
			t:expect(scale.Scale):toBe(2)
			t:expect(assert(drag.state:peek()).target):toBe(b)
			drag.commit(nil)
			t:expect(placed):toBe(b)
			for _ = 1, math.ceil(duration * 120) + 2 do
				engine.heartbeat:Fire(1 / 120)
				Nodes.fire(run.PreRender, 1 / 120)
			end
			t:expect(scale.Scale):toBe(0.4)
		end)

		harness:case("F-028 external collection grants one pickup camera and holds it until release", function(t)
			local native = engineLib.new({ lenientProperties = true })
			local C = Facet.Compose
			local runtime = Facet.Roblox.createRuntime(native)
			local Host = Facet.host(runtime)
			local input = native.new("UserInputService")
			local V2 = native.types.Vector2
			local screen = native.new("ScreenGui")
			local UI = Facet.controls(runtime, { types = native.types, userInputService = input })
			local camera: Facet.ZoomControls = {}
			local view: ScrollingFrame
			local rack: ScrollingFrame
			local preview: Frame
			local started, ended = false, false
			local stop = runtime.mount(function()
				preview = Host.Frame { Name = "CarriedTile", Size = native.types.UDim2.fromOffset(60, 60) }
				view = UI.ZoomView {
					controls = camera,
					contentSize = V2.new(1000, 1000),
					content = function(): GuiObject
						return Host.Frame {}
					end,
				}
				local grid: Facet.KeyedCollectionSpec<number, number> = {
					from = { 1, 2 },
					key = function(id: number): number
						return id
					end,
					columns = 2,
					itemSize = 60,
					mode = "all",
					drag = function(_items: { number }, _keys: { number }): Facet.DraggableSpec
						return {
							payload = "collection tile",
							preview = preview,
							onStart = function()
								started = true
								t:expect(assert(camera.zoomAt)(2, V2.new(200, 200))):toBe(true)
								t:expect(assert(camera.fit)()):toBe(false)
							end,
							onEnd = function()
								ended = true
								t:expect(assert(camera.fit)()):toBe(true)
							end,
						}
					end,
					render = function(): GuiObject
						return Host.Frame { Name = "RackTile" }
					end,
				}
				rack = UI.VirtualGrid(grid)
				return Host.Frame { view, rack }
			end, screen)
			t:defer(function()
				stop()
				runtime:dispose()
			end)
			native.environment.poke(FixtureRoblox.assertInstance(view), "AbsoluteWindowSize", V2.new(400, 400))
			view.ResetScrollVelocity = function(): nil
				return nil
			end
			native.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteWindowSize", V2.new(400, 60))
			local row = assert(rack:FindFirstChild("RackTile", true)) :: GuiObject
			native.environment.poke(FixtureRoblox.assertInstance(row), "AbsolutePosition", V2.new(20, 440))
			native.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V2.new(60, 60))
			local detector = assert(row:FindFirstChildWhichIsA("UIDragDetector"))
			local signals = (detector :: unknown) :: {
				DragStart: engineLib.Signal<Vector2>,
				DragContinue: engineLib.Signal<Vector2>,
				DragEnd: engineLib.Signal<Vector2>,
			}
			native.heartbeat:Fire(1 / 60)
			signals.DragStart:Fire(V2.new(50, 470))
			signals.DragContinue:Fire(V2.new(80, 470))
			t:expect(started):toBe(true)
			t:expect(assert(camera.fit)()):toBe(false)
			local ghost = assert(screen:FindFirstChild("DragGhost")) :: GuiObject
			local scale = assert(view:FindFirstChild("ZoomScale", true)) :: UIScale
			for _ = 1, 60 do
				native.heartbeat:Fire(1 / 120)
				t:expect(ghost.Parent):toBe(screen)
				t:expect((V2.new(ghost.Position.X.Offset, ghost.Position.Y.Offset) - V2.new(80, 470)).Magnitude <= 1)
					:toBe(true)
			end
			t:expect(scale.Scale):toBe(2)
			signals.DragEnd:Fire(V2.new(80, 470))
			t:expect(ended):toBe(true)
			for _ = 1, 60 do
				native.heartbeat:Fire(1 / 120)
			end
			t:expect(scale.Scale):toBe(0.4)
		end)

		harness:case("measures the render sample before and after the Compose clock step", function(t)
			local engine = engineLib.new()
			local C = Facet.Compose
			local runtime = Facet.Roblox.createRuntime(engine)
			local Host = Facet.host(runtime)
			local run = engine.new("RunService")
			local UI = Facet.controls(runtime, { types = engine.types, services = { RunService = run } })
			local zoom: Facet.Value<number>
			local view: ScrollingFrame
			local stop = runtime.mount(function()
				zoom = C.cell(1)
				view = UI.ZoomView {
					zoom = zoom,
					contentSize = engine.types.Vector2.new(1000, 1000),
					content = function(): GuiObject
						return Host.Frame {}
					end,
				}
				return Host.ScreenGui { view }
			end, engine.new("Folder"))
			t:defer(function()
				stop()
				runtime:dispose()
			end)
			engine.environment.poke(
				FixtureRoblox.assertInstance(view),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(400, 400)
			)
			Nodes.fire(run.PreRender, 0)
			local scale = view:FindFirstChild("ZoomScale", true) :: UIScale
			zoom:set(2)
			Nodes.fire(run.PreRender, 1 / 60)
			t:expect(scale.Scale):toBe(1)
			engine.heartbeat:Fire(1 / 60)
			Nodes.fire(run.PreRender, 1 / 60)
			t:expect(scale.Scale > 1 and scale.Scale < 2):toBe(true)
			local previous = scale.Scale
			zoom:set(0.8)
			Nodes.fire(run.PreRender, 0)
			t:expect(scale.Scale):toBe(previous)
			for _ = 1, 20 do
				engine.heartbeat:Fire(1 / 60)
				Nodes.fire(run.PreRender, 1 / 60)
				t:expect(scale.Scale <= previous):toBe(true)
				previous = scale.Scale
			end
			t:expect(scale.Scale):toBe(0.8)
		end)

		harness:case("retargets travel from its sampled position and hands off the same carrier", function(t)
			local engine, fixture = engineLib.new()
			local tracking = fixture.track()
			t:defer(tracking.stop)
			local C = Facet.Compose
			local runtime = Facet.Roblox.createRuntime(engine)
			local Host = Facet.host(runtime)
			local overlay = engine.new("Frame")
			local screen = engine.new("ScreenGui")
			screen.Parent = engine.new("Folder")
			overlay.Parent = screen
			engine.environment.poke(overlay, "AbsolutePosition", engine.types.Vector2.zero)
			engine.environment.poke(overlay, "AbsoluteSize", engine.types.Vector2.new(600, 400))
			local first, second = engine.new("Frame"), engine.new("Frame")
			first.Parent, second.Parent = overlay, overlay
			first.ClipsDescendants, second.ClipsDescendants = true, true
			engine.environment.poke(
				FixtureRoblox.assertInstance(first),
				"AbsolutePosition",
				engine.types.Vector2.new(20, 20)
			)
			engine.environment.poke(
				FixtureRoblox.assertInstance(second),
				"AbsolutePosition",
				engine.types.Vector2.new(420, 220)
			)
			engine.environment.poke(
				FixtureRoblox.assertInstance(first),
				"AbsoluteSize",
				engine.types.Vector2.new(60, 60)
			)
			engine.environment.poke(
				FixtureRoblox.assertInstance(second),
				"AbsoluteSize",
				engine.types.Vector2.new(80, 80)
			)
			local UI = Facet.controls(runtime, { types = engine.types, overlayParent = overlay })
			local destination: Facet.Value<GuiObject>
			local reduced: Facet.Value<Shared.MotionLevel>
			local content: Frame
			local wrapper: Frame
			local mounts = 0
			local landed = 0
			local stop = runtime.mount(function()
				destination = C.cell(first :: GuiObject)
				reduced = C.cell("normal" :: Shared.MotionLevel)
				local controls =
					Facet.controls(runtime, { types = engine.types, overlayParent = overlay, motionLevel = reduced })
				wrapper = Host.Frame {
					controls.Travel {
						destination = destination,
						path = "arc" :: "arc",
						onLanded = function(_target: GuiObject)
							landed += 1
						end,
						content = function(): GuiObject
							mounts += 1
							content = Host.Frame { Name = "Travelling", Size = engine.types.UDim2.fromScale(1, 1) }
							return content
						end,
					},
				}
				return wrapper
			end, overlay)
			t:defer(function()
				stop()
				runtime:dispose()
			end)
			engine.heartbeat:Fire(0.016)
			local carrier = content
			t:expect(carrier.Parent == first):toBe(true)
			t:expect(landed):toBe(1)
			engine.environment.poke(FixtureRoblox.assertInstance(carrier), "AbsolutePosition", first.AbsolutePosition)
			engine.environment.poke(FixtureRoblox.assertInstance(carrier), "AbsoluteSize", first.AbsoluteSize)
			local count = #tracking.created
			destination:set(second)
			local previous = carrier.Position.X.Offset
			for _ = 1, 6 do
				engine.heartbeat:Fire(0.016)
				t:expect(carrier.Parent == overlay):toBe(true)
				t:expect(carrier.Position.X.Offset >= previous):toBe(true)
				previous = carrier.Position.X.Offset
			end
			local current = carrier.Position
			destination:set(first)
			t:expect(carrier.Position):toBe(current)
			for _ = 1, 30 do
				engine.heartbeat:Fire(0.016)
			end
			t:expect(content == carrier):toBe(true)
			t:expect(carrier.Parent == first):toBe(true)
			t:expect(carrier.Visible):toBe(true)
			t:expect(landed):toBe(2)
			t:expect(#tracking.created):toBe(count)
			reduced:set("limited")
			destination:set(second)
			t:expect(carrier.Parent == second):toBe(true)
			t:expect(landed):toBe(3)
			wrapper.Visible = false
			engine.heartbeat:Fire(0.016)
			wrapper.Visible = true
			engine.heartbeat:Fire(0.016)
			t:expect(mounts):toBe(1)
			t:expect(content == carrier):toBe(true)
			t:expect(carrier.Parent == second):toBe(true)
		end)
	end)
end
