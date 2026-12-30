--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local Shared = require("../src/ui/types")
local ZoomTypes = require("../src/ui/zoom_travel_types")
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
				local enterAction = Nodes.as(assert(action), "InputAction")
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
			local canvas = Nodes.as(view:FindFirstChild("ZoomContent"), "Frame")
			local scale = Nodes.as(canvas:FindFirstChild("ZoomScale"), "UIScale")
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
			local native = detector
			Nodes.fire(native.DragStart, V2.new(200, 200))
			Nodes.fire(native.DragContinue, V2.new(250, 200))
			t:expect(math.abs(view.CanvasPosition.X - before.X + 50) < 0.001):toBe(true)
			engine.heartbeat:Fire(0.016)
			t:expect(math.abs(view.CanvasPosition.X - before.X + 50) < 0.001):toBe(true)
			enabled:set(false)
			t:expect(view.ScrollingEnabled):toBe(false)
			t:expect(assert(controls.fit)()):toBe(false)
		end)
		require("./zoom_travel_panning")(harness)
		require("./zoom_travel_pinch")(harness)
		require("./zoom_travel_detector_release")(harness)
		require("./zoom_travel_retargeting")(harness)
	end)
end
