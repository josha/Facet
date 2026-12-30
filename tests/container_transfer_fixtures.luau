--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local context = require("../src/ui/context")
local registerDrag = require("../src/ui/drag")
local sessionOf = require("../src/ui/drag_session")
local gestureOf = require("../src/ui/gesture_service")
local engineLib = require("./lib/native_engine")
local pointerInput = require("./lib/pointer_input")
local ComposeTypes = require("../src/vendor/compose/src/core")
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
local function list(UI: Facet.Controls, props: Facet.KeyedCollectionSpec<string, string>, name: string?): ScrollingFrame
	return UI.VirtualList(props, name)
end
local function fixture(options: { pointer: boolean? }?)
	local engine = engineLib.new()
	local pointerHost = if options and options.pointer then pointerInput.parent(engine) else nil
	local runtime = Facet.Roblox.createRuntime(engine)
	local playerGui, screen = engine.new("PlayerGui"), engine.new("ScreenGui")
	screen.Parent = playerGui
	local source, target = engine.new("TextButton"), engine.new("TextButton")
	source.Parent, target.Parent = screen, screen
	engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsolutePosition", engine.types.Vector2.new(20, 50))
	engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsoluteSize", engine.types.Vector2.new(80, 60))
	engine.environment.poke(
		FixtureRoblox.assertInstance(target),
		"AbsolutePosition",
		engine.types.Vector2.new(240, 160)
	)
	engine.environment.poke(FixtureRoblox.assertInstance(target), "AbsoluteSize", engine.types.Vector2.new(60, 60))
	local hits = { target }
	engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
		return hits
	end)
	local input = engine.new("UserInputService")
	local ctx = context(Facet.Compose, runtime, {
		types = engine.types,
		userInputService = input,
		inputParent = pointerHost,
		services = { TweenService = engine.new("TweenService") },
	})
	local service = sessionOf(ctx)
	local owner = Facet.Compose.createRootOwner(function() end, runtime.reactor)
	Facet.Compose.withOwner(owner.owner, function()
		service.own(source)
	end)
	return {
		engine = engine,
		input = input,
		mouse = function(x: number, y: number)
			pointerInput.mouse(assert(pointerHost), engine.types.Vector2.new(x, y))
		end,
		bind = function(spec: Facet.DraggableSpec)
			Facet.Compose.withOwner(owner.owner, function()
				local UI = require("./lib/control_families").blank()
				registerDrag(ctx, UI)
				UI.draggable(source, spec)
			end)
		end,
		arbiter = gestureOf(ctx),
		useMeasuredHits = function(nodes: { GuiObject })
			engine.environment.fakeOn(
				playerGui,
				"GetGuiObjectsAtPosition",
				function(_playerGui: PlayerGui, x: number, y: number)
					local measured: { GuiObject } = {}
					for _, node in nodes do
						local at, size = node.AbsolutePosition, node.AbsoluteSize
						if x >= at.X and y >= at.Y and x < at.X + size.X and y < at.Y + size.Y then
							table.insert(measured, node)
						end
					end
					return measured
				end
			)
		end,
		registerAt = function(node: GuiObject, spec: Facet.DropTargetSpec)
			Facet.Compose.withOwner(owner.owner, function()
				Nodes.invoke(service.register, node, spec)
			end)
		end,
		runtime = runtime,
		service = service,
		source = source,
		target = target,
		screen = screen,
		register = function(spec: Facet.DropTargetSpec)
			Facet.Compose.withOwner(owner.owner, function()
				Nodes.invoke(service.register, target, spec)
			end)
		end,
		begin = function(spec: Facet.DraggableSpec?)
			Nodes.invoke(
				service.begin,
				source,
				(spec or { payload = "tile", returnTravel = true }),
				"pointer",
				nil,
				nil,
				{ position = engine.types.Vector2.new(28, 95), source = source }
			)
		end,
		stop = function()
			service.finish(false)
			owner.dispose()
			runtime:dispose()
		end,
	}
end
local function liftRack(kind: string)
	local engine = engineLib.new()
	local C, V2, V3, E = Facet.Compose, engine.types.Vector2, engine.types.Vector3, engine.types.Enum
	local runtime = Facet.Roblox.createRuntime(engine)
	local input = engine.new("UserInputService")
	local playerGui, screen = engine.new("PlayerGui"), engine.new("ScreenGui")
	screen.Parent = playerGui
	engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
		return {}
	end)
	local host = pointerInput.parent(engine)
	local UI = Facet.controls(runtime, { types = engine.types, userInputService = input, inputParent = host })
	local starts = 0
	local stop, mounted = Nodes.mount(runtime, function()
		return list(UI, {
			from = C.cell({ "A", "B", "C" }),
			key = function(item: string): string
				return item
			end,
			direction = "horizontal",
			mode = "all",
			itemSize = 40,
			reorderable = true,
			onReorder = function() end,
			drag = function(items: { string }, keys: { string }): Facet.DraggableSpec
				return {
					payload = { collection = "rack", items = items, keys = keys },
					previewScale = 1.9,
					touchPickup = "immediate",
					touchDragAxis = "XY",
					returnTravel = true,
					onStart = function()
						starts += 1
					end,
				}
			end,
			render = function(current: Facet.ReadOnlyValue<string>): GuiObject
				return UI.Button "Tile" { label = current:peek() }
			end,
		}, "Rack")
	end, screen, "ScrollingFrame")
	local body = Nodes.as(mounted, "ScrollingFrame")
	engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(200, 40))
	engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteSize", V2.new(200, 40))
	local cell = assert(body:FindFirstChild("A", true))
	local row = Nodes.as(assert(cell:FindFirstChild("Reorderable", true)), "Frame")
	engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V2.new(40, 40))
	local tile = Nodes.as(assert(row:FindFirstChild("Tile", true)), "GuiObject")
	engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsoluteSize", V2.new(40, 40))
	local pointer = inputObject(engine, {
		UserInputType = if kind == "Touch" then E.UserInputType.Touch else E.UserInputType.MouseButton1,
		UserInputState = E.UserInputState.Begin,
		Position = V3.new(20, 20, 0),
	})
	local began = tile.InputBegan
	return {
		engine = engine,
		input = input,
		screen = screen,
		tile = tile,
		pointer = pointer,
		starts = function(): number
			return starts
		end,
		scaler = function(): UIScale
			return Nodes.as(assert(tile:FindFirstChild("PressLift", true)), "UIScale")
		end,
		press = function()
			if kind ~= "Touch" then
				pointerInput.mouse(host, V2.new(20, 20))
			end
			Nodes.fire(began, pointer)
		end,
		move = function(x: number)
			pointer.UserInputState = E.UserInputState.Change
			pointer.Position = V3.new(x, 20, 0)
			if kind ~= "Touch" then
				pointerInput.mouse(host, V2.new(x, 20))
				local detector = Nodes.as(assert(tile:FindFirstChild("FacetCollectionDrag")), "UIDragDetector")
				local continued = detector.DragContinue
				Nodes.fire(continued, V2.new(x, 20))
			end
		end,
		release = function()
			pointer.UserInputState = E.UserInputState.End
		end,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end
local function gapRack(slotted: boolean, accepted: boolean)
	local engine = engineLib.new()
	local C, V2 = Facet.Compose, engine.types.Vector2
	local runtime = Facet.Roblox.createRuntime(engine)
	local screen, playerGui = engine.new("ScreenGui"), engine.new("PlayerGui")
	screen.Parent = playerGui
	local controls: ComposeTypes.OrderedCollectionControls<string> = {}
	local UI = table.clone(Facet.controls(runtime, { types = engine.types }))
	local ctx = context(C, runtime, { types = engine.types })
	require("../src/ui/collections")(ctx, UI)
	local proposals: { number } = {}
	local stop, mounted = Nodes.mount(runtime, function()
		return list(UI, {
			from = { "1", "2", "3" },
			key = function(item: string): string
				return item
			end,
			slots = if slotted then { "1", "2", "3", "4" } else nil,
			direction = "horizontal",
			mode = "all",
			itemSize = 40,
			controls = controls,
			reorderable = true,
			onReorder = function() end,
			drag = function(items: { string }, keys: { string }): Facet.DraggableSpec
				return {
					payload = { collection = "rack", items = items, keys = keys },
					previewScale = 1.9,
					touchPickup = "immediate",
					returnTravel = true,
				}
			end,
			drop = {
				travel = true,
				accepts = function(): (boolean, string?)
					return accepted, if accepted then nil else "Rack locked"
				end,
				onUpdate = function(_payload: unknown, info: Facet.DropInfo)
					if info.insertion then
						table.insert(proposals, info.insertion.slot)
					end
				end,
				onDrop = function(): boolean
					return true
				end,
			},
			render = function(current: Facet.ReadOnlyValue<string>): GuiObject
				return UI.Button { label = current:peek() }
			end,
		})
	end, screen, "ScrollingFrame")
	local rack = Nodes.as(mounted, "ScrollingFrame")
	engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteSize", V2.new(300, 40))
	engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteWindowSize", V2.new(300, 40))
	local function settle()
		for _ = 1, 240 do
			engine.heartbeat:Fire(1 / 60)
		end
	end
	settle()
	local source = engine.new("TextButton")
	source.Parent = screen
	engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsolutePosition", V2.new(400, 100))
	engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsoluteSize", V2.new(40, 40))
	local session = sessionOf(ctx)
	return {
		rack = rack,
		settle = settle,
		proposals = proposals,
		offset = function(key: string): number
			return (Nodes.as(assert(rack:FindFirstChild(key, true)), "GuiObject")).Position.X.Offset
		end,
		placement = function(index: number): number
			return assert(controls.placementOf)(index).offset
		end,
		enter = function(index: number)
			session.begin(
				source,
				{ payload = { collection = "board", keys = { "2" } } },
				"pointer",
				nil,
				nil,
				{ position = V2.new(420, 120), source = source }
			)
			engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
				return { rack }
			end)
			session.update(V2.new(assert(controls.placementOf)(index).offset + 1, 20))
			session.hover(rack, nil)
		end,
		leave = function()
			engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
				return {}
			end)
			session.update(V2.new(420, 120))
			session.hover(nil, nil)
		end,
		finish = function()
			session.finish(false)
		end,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end

return {
	fixture = fixture,
	liftRack = liftRack,
	gapRack = gapRack,
}
