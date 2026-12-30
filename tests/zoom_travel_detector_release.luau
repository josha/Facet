--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local Shared = require("../src/ui/types")
local engineLib = require("./lib/native_engine")

return function(harness: Verify.Harness)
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
		local began = tile.InputBegan
		Nodes.fire(began, pointer)
		Nodes.fire(input.InputBegan, pointer)
		local detector = Nodes.as(tile:FindFirstChild("FacetDragDetector"), "UIDragDetector")
		Nodes.fire(detector.DragStart, V2.new(180, 160))
		Nodes.fire(detector.DragContinue, V2.new(200, 180))
		for _ = 1, 120 do
			engine.heartbeat:Fire(1 / 60)
		end
		t:expect(view:GetAttribute("FacetZoom")):toBe(2)
		t:expect(assert(camera.fit)()):toBe(false)
		pointer.UserInputState = E.UserInputState.End
		Nodes.fire(detector.DragEnd, V2.new(200, 180))
		t:expect(fitted):toBe(true)
		local previous = 2
		for _ = 1, 125 do
			engine.heartbeat:Fire(1 / 60)
			local value = view:GetAttribute("FacetZoom")
			assert(type(value) == "number")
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
		local UI = require("./lib/control_families").blank()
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
		local scale = Nodes.as(view:FindFirstChild("ZoomScale", true), "UIScale")
		drag.begin(tile, {
			payload = "tile",
			onStart = function()
				t:expect(assert(controls.zoomTo)({ x = 400, y = 400, w = 200, h = 200 })):toBe(true)
				t:expect(assert(controls.fit)()):toBe(false)
			end,
		}, "pointer", nil, false, { position = engine.types.Vector2.new(20, 20), source = Nodes.as(tile, "GuiObject") })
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
		local detector = Nodes.as(view:FindFirstChild("ZoomPanDetector"), "UIDragDetector")
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(200, 200))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(250, 200))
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
		local UI = require("./lib/control_families").blank()
		require("../src/ui/zoom_view")(ctx, UI)
		local zoom = C.cell(0.4)
		local controls: Facet.ZoomControls = {}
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
		local scale = Nodes.as(view:FindFirstChild("ZoomScale", true), "UIScale")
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
		engine.environment.fakeOn(player, "GetGuiObjectsAtPosition", function(_player: PlayerGui, x: number, y: number)
			local hits: { GuiObject } = {}
			for _, node in { a, b } do
				local p, size = node.AbsolutePosition, node.AbsoluteSize
				if x >= p.X and x < p.X + size.X and y >= p.Y and y < p.Y + size.Y then
					table.insert(hits, node)
				end
			end
			return hits
		end)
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
		}, "pointer", nil, nil, { position = point, source = Nodes.as(tile, "GuiObject") })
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
		local row = Nodes.as(assert(rack:FindFirstChild("RackTile", true)), "GuiObject")
		native.environment.poke(FixtureRoblox.assertInstance(row), "AbsolutePosition", V2.new(20, 440))
		native.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V2.new(60, 60))
		local detector = assert(row:FindFirstChildWhichIsA("UIDragDetector"))
		local signals = detector
		native.heartbeat:Fire(1 / 60)
		Nodes.fire(signals.DragStart, V2.new(50, 470))
		Nodes.fire(signals.DragContinue, V2.new(80, 470))
		t:expect(started):toBe(true)
		t:expect(assert(camera.fit)()):toBe(false)
		local ghost = Nodes.as(assert(screen:FindFirstChild("DragGhost")), "GuiObject")
		local scale = Nodes.as(assert(view:FindFirstChild("ZoomScale", true)), "UIScale")
		for _ = 1, 60 do
			native.heartbeat:Fire(1 / 120)
			t:expect(ghost.Parent):toBe(screen)
			t:expect((V2.new(ghost.Position.X.Offset, ghost.Position.Y.Offset) - V2.new(80, 470)).Magnitude <= 1)
				:toBe(true)
		end
		t:expect(scale.Scale):toBe(2)
		Nodes.fire(signals.DragEnd, V2.new(80, 470))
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
		local scale = Nodes.as(view:FindFirstChild("ZoomScale", true), "UIScale")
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
end
