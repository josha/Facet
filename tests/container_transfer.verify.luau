--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local context = require("../src/ui/context")
local Environment = require("../src/ui/environment_types")
local registerDrag = require("../src/ui/drag")
local activation = require("../src/ui/activation")
local DragTypes = require("../src/ui/drag_types")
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

local function grid(UI: Facet.Controls, props: Facet.KeyedCollectionSpec<{ id: number }, number>): ScrollingFrame
	return UI.VirtualGrid(props)
end

return function(harness: Verify.Harness)
	harness:case("a transfer list carries a separate visual instead of its empty logical slot", function()
		local worlds = require("./lib/content_world")
		local w = worlds.new(function(UI: Facet.Controls, _Host, engine)
			local held = Facet.Compose.cell(false)
			local visual = UI.Text "PaintedTile" {
				text = "E",
				Size = engine.types.UDim2.fromOffset(52, 52),
				Visible = function(use: Facet.Use): boolean
					return not use(held)
				end,
			}
			local rack: Facet.KeyedCollectionSpec<number, number> = {
				Name = "Rack",
				from = { 1 },
				key = function(value: number): number
					return value
				end,
				direction = "horizontal",
				mode = "all",
				itemSize = 52,
				reorderable = true,
				drag = function(): Facet.DraggableSpec
					return {
						payload = "E",
						preview = visual,
						touchPickup = "immediate",
						touchDragAxis = "XY",
						onStart = function()
							held:set(true)
						end,
						onEnd = function()
							held:set(false)
						end,
					}
				end,
				render = function(): GuiObject
					return UI.ZStack "EmptySlot" { width = "fill", height = "fill" }
				end,
			}
			return UI.ZStack {
				visual,
				UI.VirtualList(rack),
			}
		end)
		local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
		local source = w.get("EmptySlot", "Frame")
		w.engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsolutePosition", V2.new(20, 200))
		w.engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsoluteSize", V2.new(52, 52))
		local body = w.get("Rack", "ScrollingFrame")
		w.engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(390, 52))
		w.engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteSize", V2.new(390, 52))
		local pointer = w.engine.new("InputObject")
		local painted = w.get("PaintedTile", "TextLabel")
		pointer.UserInputType, pointer.UserInputState = E.UserInputType.Touch, E.UserInputState.Begin
		pointer.Position = V3.new(46, 226, 0)
		Nodes.fire(source.InputBegan, pointer)
		pointer.Position = V3.new(46, 206, 0)
		local ghost = assert(w.get("DragGhost", "Frame"))
		Verify.expect(painted.Visible):toBe(false)
		local painted: Instance? = Nodes.as(ghost:FindFirstChild("Reorderable", true), "TextLabel")
		local reorderable = assert(painted)
		assert(reorderable:IsA("GuiObject"))
		Verify.expect(reorderable.Visible):toBe(true)
		local readable = false
		for _, node in ghost:GetDescendants() do
			if node:IsA("TextLabel") and node.Text == "E" then
				readable = true
			end
		end
		Verify.expect(readable):toBe(true)
		Verify.expect(w.get("PaintedTile", "TextLabel").Parent ~= ghost):toBe(true)
		pointer.UserInputState = E.UserInputState.End
		Verify.expect(reorderable.Visible):toBe(true)
		w.stop()
	end)
	harness:case("a horizontal transfer list permits native pickup across its layout axis", function()
		local worlds = require("./lib/content_world")
		local started = 0
		local w = worlds.new(function(UI: Facet.Controls)
			local rack: Facet.KeyedCollectionSpec<number, number> = {
				Name = "Rack",
				from = { 1 },
				key = function(item: number): number
					return item
				end,
				direction = "horizontal",
				mode = "all",
				itemSize = 52,
				reorderable = true,
				drag = function(): Facet.DraggableSpec
					return {
						payload = "A",
						onStart = function()
							started += 1
						end,
					}
				end,
				render = function(): GuiObject
					return UI.Button "Tile" { label = "A" }
				end,
			}
			return UI.VirtualList(rack)
		end)
		local tile = w.get("Tile", "TextButton")
		local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
		w.engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsolutePosition", V2.new(20, 200))
		w.engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsoluteSize", V2.new(52, 52))
		local detector = assert(tile:FindFirstChildWhichIsA("UIDragDetector"))
		local pointer = w.engine.new("InputObject")
		pointer.UserInputType, pointer.UserInputState = E.UserInputType.MouseButton1, E.UserInputState.Begin
		pointer.Position = V3.new(46, 226, 0)
		Nodes.fire(tile.InputBegan, pointer)
		Nodes.fire(detector.DragStart, V2.new(46, 226))
		Nodes.fire(detector.DragContinue, V2.new(46, 206))
		Verify.expect(started):toBe(1)
		w.stop()
	end)

	local function fixture(options: { pointer: boolean? }?)
		local engine = engineLib.new()
		local pointerHost = if options and options.pointer then pointerInput.parent(engine) else nil
		local runtime = Facet.Roblox.createRuntime(engine)
		local playerGui, screen = engine.new("PlayerGui"), engine.new("ScreenGui")
		screen.Parent = playerGui
		local source, target = engine.new("TextButton"), engine.new("TextButton")
		source.Parent, target.Parent = screen, screen
		engine.environment.poke(
			FixtureRoblox.assertInstance(source),
			"AbsolutePosition",
			engine.types.Vector2.new(20, 50)
		)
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
					local UI = ({}) :: Environment.EnvironmentControls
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
					service.register(node, (spec) :: DragTypes.TargetSpec)
				end)
			end,
			runtime = runtime,
			service = service,
			source = source,
			target = target,
			screen = screen,
			register = function(spec: Facet.DropTargetSpec)
				Facet.Compose.withOwner(owner.owner, function()
					service.register(target, (spec) :: DragTypes.TargetSpec)
				end)
			end,
			begin = function(spec: Facet.DraggableSpec?)
				service.begin(
					source,
					(spec or { payload = "tile", returnTravel = true }) :: DragTypes.SourceSpec,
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
				mode = "all" :: "all",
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
		local body = mounted :: ScrollingFrame
		engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(200, 40))
		engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteSize", V2.new(200, 40))
		local cell = assert(body:FindFirstChild("A", true))
		local row = assert(cell:FindFirstChild("Reorderable", true)) :: Frame
		engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V2.new(40, 40))
		local tile = assert(row:FindFirstChild("Tile", true)) :: GuiObject
		engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsoluteSize", V2.new(40, 40))
		local pointer = inputObject(engine, {
			UserInputType = if kind == "Touch" then E.UserInputType.Touch else E.UserInputType.MouseButton1,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(20, 20, 0),
		})
		local began = (tile.InputBegan) :: { Fire: (unknown, InputObject) -> () }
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
				return assert(tile:FindFirstChild("PressLift", true)) :: UIScale
			end,
			press = function()
				if kind ~= "Touch" then
					pointerInput.mouse(host, V2.new(20, 20))
				end
				began:Fire(pointer)
			end,
			move = function(x: number)
				pointer.UserInputState = E.UserInputState.Change
				pointer.Position = V3.new(x, 20, 0)
				if kind ~= "Touch" then
					pointerInput.mouse(host, V2.new(x, 20))
					local detector = assert(tile:FindFirstChild("FacetCollectionDrag")) :: UIDragDetector
					local continued = (detector.DragContinue) :: { Fire: (unknown, Vector2) -> () }
					continued:Fire(V2.new(x, 20))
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
	for _, kind in { "MouseButton1", "Touch" } do
		harness:case("a reorderable collection row lifts on " .. kind .. " press and settles on release", {
			id = "container_transfer::press lift::collection settles " .. kind,
			run = function(t)
				local w = liftRack(kind)
				t:defer(w.stop)
				if kind == "MouseButton1" then
					local detector = assert(w.tile:FindFirstChild("FacetCollectionDrag")) :: UIDragDetector
					local started = (detector.DragStart) :: { Fire: (unknown, Vector2) -> () }
					w.press()
					started:Fire(w.engine.types.Vector2.new(20, 20))
				else
					w.press()
				end
				local scaler = w.scaler()
				t:expect(scaler.Scale):toBe(1)
				w.engine.environment.step(0.04)
				t:expect(scaler.Scale > 1 and scaler.Scale < 1.9):toBe(true)
				w.engine.environment.step(1)
				t:expect(scaler.Scale):toBe(1.9)
				t:expect(w.starts()):toBe(0)
				t:expect(w.screen:FindFirstChild("DragGhost")):toBeNil()
				w.release()
				w.engine.environment.step(0.04)
				t:expect(scaler.Scale > 1 and scaler.Scale < 1.9):toBe(true)
				w.engine.environment.step(1)
				t:expect(scaler.Scale):toBe(1)
				t:expect(w.starts()):toBe(0)
			end,
		})
		harness:case("a pressed collection row carries its lift into the drag ghost on " .. kind, {
			id = "container_transfer::press lift::collection handoff " .. kind,
			run = function(t)
				local w = liftRack(kind)
				t:defer(w.stop)
				local detector = assert(w.tile:FindFirstChild("FacetCollectionDrag")) :: UIDragDetector
				local started = (detector.DragStart) :: { Fire: (unknown, Vector2) -> () }
				w.press()
				if kind == "MouseButton1" then
					started:Fire(w.engine.types.Vector2.new(20, 20))
				end
				w.engine.environment.step(0.04)
				local lifted = w.scaler().Scale
				t:expect(lifted > 1 and lifted < 1.9):toBe(true)
				w.move(40)
				t:expect(w.starts()):toBe(1)
				local ghost = assert(w.screen:FindFirstChild("DragGhost")) :: GuiObject
				local transform = assert(ghost:FindFirstChildWhichIsA("UIScale"))
				t:expect(math.abs(transform.Scale - lifted) < 0.001):toBe(true)
				t:expect(w.scaler().Scale):toBe(1)
				w.engine.environment.step(1)
				t:expect(math.abs(transform.Scale - 1.9) < 0.001):toBe(true)
				t:expect(w.scaler().Scale):toBe(1)
				w.release()
			end,
		})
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
				mode = "all" :: "all",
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
		local rack = mounted :: ScrollingFrame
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
				return (assert(rack:FindFirstChild(key, true)) :: GuiObject).Position.X.Offset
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
	for _, slotted in { false, true } do
		local suffix = if slotted then " with reserved slots" else ""
		harness:case("an accepted external payload parts a reorderable collection at its insertion" .. suffix, {
			id = "container_transfer::drop gap::opens and closes" .. suffix,
			run = function(t)
				local w = gapRack(slotted, true)
				t:defer(w.stop)
				local first, second, third = w.offset("1"), w.offset("2"), w.offset("3")
				w.enter(2)
				t:expect(w.proposals[#w.proposals]):toBe(1)
				local moved = false
				for _ = 1, 30 do
					w.settle()
					moved = moved or w.offset("2") ~= second
				end
				t:expect(moved):toBe(true)
				t:expect(w.offset("1")):toBe(first)
				t:expect(math.abs(w.offset("2") - w.placement(3)) < 0.5):toBe(true)
				t:expect(math.abs(w.offset("3") - w.placement(4)) < 0.5):toBe(true)
				t:expect(w.rack:FindFirstChild("InsertionLine", true) ~= nil):toBe(true)
				w.leave()
				w.settle()
				t:expect(math.abs(w.offset("2") - second) < 0.001):toBe(true)
				t:expect(math.abs(w.offset("3") - third) < 0.001):toBe(true)
				t:expect(w.rack:FindFirstChild("InsertionLine", true)):toBeNil()
				w.finish()
			end,
		})
	end
	harness:case("a rejected external payload opens no gap in a reorderable collection", {
		id = "container_transfer::drop gap::rejected",
		run = function(t)
			local w = gapRack(false, false)
			t:defer(w.stop)
			local first, second, third = w.offset("1"), w.offset("2"), w.offset("3")
			w.enter(2)
			w.settle()
			t:expect(w.offset("1")):toBe(first)
			t:expect(w.offset("2")):toBe(second)
			t:expect(w.offset("3")):toBe(third)
			t:expect(w.rack:FindFirstChild("InsertionLine", true)):toBeNil()
			w.finish()
		end,
	})
	harness:case("a foreign payload parts reserved slots toward the empty slot and drops at its insertion", {
		id = "container_transfer::drop gap::reserved slots part toward the empty slot",
		run = function(t)
			local engine = engineLib.new()
			local C, V2 = Facet.Compose, engine.types.Vector2
			local runtime = Facet.Roblox.createRuntime(engine)
			t:defer(function()
				runtime:dispose()
			end)
			local screen, playerGui = engine.new("ScreenGui"), engine.new("PlayerGui")
			screen.Parent = playerGui
			local controls: ComposeTypes.OrderedCollectionControls<string> = {}
			local anchors: Facet.SlotControls<string> = {}
			local UI = table.clone(Facet.controls(runtime, { types = engine.types }))
			local ctx = context(C, runtime, { types = engine.types })
			require("../src/ui/collections")(ctx, UI)
			local dropped: { Facet.DropInsertion } = {}
			local stop, mounted = Nodes.mount(runtime, function()
				return list(UI, {
					from = { "1", "2", "4", "5" },
					key = function(item: string): string
						return item
					end,
					slots = { "1", "2", "3", "4", "5" },
					slotControls = anchors,
					collectionId = "rack-slots",
					direction = "horizontal",
					mode = "all" :: "all",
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
							return true, nil
						end,
						onDrop = function(_payload: unknown, info: Facet.DropInfo): boolean
							table.insert(dropped, assert(info.insertion))
							return true
						end,
					},
					render = function(current: Facet.ReadOnlyValue<string>): GuiObject
						return UI.ZStack("RackSlot" .. current:peek())({ width = "fill", height = "fill" })
					end,
				})
			end, screen, "ScrollingFrame")
			t:defer(stop)
			local rack = mounted :: ScrollingFrame
			engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteSize", V2.new(300, 40))
			engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteWindowSize", V2.new(300, 40))
			local function settle()
				for _ = 1, 240 do
					engine.heartbeat:Fire(1 / 60)
				end
			end
			local function anchor(key: string): number
				return assert(assert(anchors.nodeOfKey)(key)).Position.X.Offset
			end
			local function slot(index: number): number
				return assert(controls.placementOf)(index).offset
			end
			settle()
			local rest = { anchor("1"), anchor("2"), anchor("4"), anchor("5") }
			local source = engine.new("TextButton")
			source.Parent = screen
			engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsolutePosition", V2.new(400, 100))
			engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsoluteSize", V2.new(40, 40))
			local session = sessionOf(ctx)
			local function enter()
				session.begin(
					source,
					{ payload = { collection = "board", keys = { "tile:9" } } },
					"pointer",
					nil,
					nil,
					{ position = V2.new(420, 120), source = source }
				)
				engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
					return { rack }
				end)
				session.update(V2.new(slot(2) + 1, 20))
				session.hover(rack, nil)
			end
			enter()
			t:expect(assert(session.state:peek()).accepted):toBe(true)
			local moved = 0
			for _ = 1, 30 do
				engine.heartbeat:Fire(1 / 60)
				if anchor("2") ~= rest[2] then
					moved += 1
				end
			end
			t:expect(moved > 1):toBe(true)
			settle()
			t:expect(anchor("1")):toBe(rest[1])
			t:expect(math.abs(anchor("2") - slot(3)) < 0.5):toBe(true)
			t:expect(anchor("4")):toBe(rest[3])
			t:expect(anchor("5")):toBe(rest[4])
			engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
				return {}
			end)
			session.update(V2.new(420, 120))
			session.hover(nil, nil)
			settle()
			t:expect(math.abs(anchor("2") - rest[2]) < 0.001):toBe(true)
			session.finish(false)
			enter()
			settle()
			t:expect(session.commit(rack)):toBe(true)
			settle()
			t:expect(#dropped):toBe(1)
			t:expect(dropped[1].slot):toBe(1)
			t:expect(dropped[1].beforeKey):toBe("2")
			t:expect(dropped[1].afterKey):toBe("1")
		end,
	})
	harness:case("a tile shifted toward an empty reserved slot stays visible in place through the drop landing", {
		id = "container_transfer::drop gap::shifted tile stays visible through landing",
		run = function(t)
			local engine = engineLib.new()
			local C, V2 = Facet.Compose, engine.types.Vector2
			local runtime = Facet.Roblox.createRuntime(engine)
			t:defer(function()
				runtime:dispose()
			end)
			local screen, playerGui = engine.new("ScreenGui"), engine.new("PlayerGui")
			screen.Parent = playerGui
			local controls: ComposeTypes.OrderedCollectionControls<string> = {}
			local anchors: Facet.SlotControls<string> = {}
			local UI = table.clone(Facet.controls(runtime, { types = engine.types }))
			local ctx = context(C, runtime, { types = engine.types })
			require("../src/ui/collections")(ctx, UI)
			local order = C.cell({ "A", "B", "C", "F", "R", "T" })
			local held = C.cell({ C = true } :: { [string]: boolean })
			local rack = C.formula(function(use: Facet.Use): { string }
				local tiles: { string } = {}
				for _, id in use(order) do
					if not use(held)[id] then
						table.insert(tiles, id)
					end
				end
				return tiles
			end)
			local faces: { [string]: GuiObject } = {}
			local travels: { [string]: GuiObject } = {}
			local stop, mounted = Nodes.mount(runtime, function()
				local list = list(UI, {
					from = rack,
					key = function(id: string): string
						return tostring(assert(table.find(order:peek(), id)))
					end,
					slots = function(use: Facet.Use): { string }
						local keys: { string } = {}
						for index in use(order) do
							table.insert(keys, tostring(index))
						end
						return keys
					end,
					slotControls = anchors,
					collectionId = "rack-slots",
					recycle = false,
					direction = "horizontal",
					mode = "all" :: "all",
					itemSize = 40,
					controls = controls,
					reorderable = true,
					onReorder = function() end,
					drag = function(items: { string }): Facet.DraggableSpec
						return { payload = { collection = "rack", keys = items }, returnTravel = true }
					end,
					drop = {
						travel = true,
						accepts = function(): (boolean, string?)
							return true, nil
						end,
						onDrop = function(_payload: unknown, info: Facet.DropInfo): boolean
							local next = table.clone(order:peek())
							table.remove(next, assert(table.find(next, "C")))
							table.insert(next, assert(info.insertion).slot + 1, "C")
							order:set(next)
							held:set({})
							return true
						end,
					},
					render = function(current: Facet.ReadOnlyValue<string>): GuiObject
						return UI.ZStack("RackSlot" .. current:peek())({ width = "fill", height = "fill" })
					end,
				})
				return list
			end, screen, "ScrollingFrame")
			t:defer(stop)
			local body = mounted :: ScrollingFrame
			engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteSize", V2.new(300, 40))
			engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(300, 40))
			local function sync()
				for index in order:peek() do
					local node = assert(assert(anchors.nodeOfKey)(tostring(index)))
					local at = V2.new(node.Position.X.Offset, 0)
					if node.AbsolutePosition ~= at then
						engine.environment.poke(FixtureRoblox.assertInstance(node), "AbsolutePosition", at)
					end
					if node.AbsoluteSize ~= V2.new(40, 40) then
						engine.environment.poke(FixtureRoblox.assertInstance(node), "AbsoluteSize", V2.new(40, 40))
					end
				end
			end
			local function frame()
				sync()
				engine.heartbeat:Fire(1 / 60)
				sync()
			end
			local function settle()
				for _ = 1, 240 do
					frame()
				end
			end
			sync()
			local stopTravels = runtime.mount(function()
				for _, id in order:peek() do
					travels[id] = UI.Travel("Travel" .. id)({
						destination = function(use: Facet.Use): GuiObject
							return assert(assert(anchors.nodeOfKey)(tostring(assert(table.find(use(order), id)))))
						end,
						content = function(): GuiObject
							local face = UI.ZStack("Face" .. id)({ width = "fill", height = "fill" })
							faces[id] = face
							return face
						end,
						path = "arc",
						lift = true,
					})
				end
				return UI.ZStack "Faces" {
					width = "fill",
					height = "fill",
					travels.A,
					travels.B,
					travels.C,
					travels.F,
					travels.R,
					travels.T,
				}
			end, body)
			t:defer(stopTravels)
			local function slot(index: number): number
				return assert(controls.placementOf)(index).offset
			end
			local function shown(node: Instance?): boolean
				while node and node ~= screen do
					if node:IsA("GuiObject") and not node.Visible then
						return false
					end
					node = node.Parent
				end
				return node == screen
			end
			local function check(when: string)
				local face = faces.F
				local holder = assert(face.Parent)
				assert(shown(face), when .. ": F is hidden in " .. holder:GetFullName())
				assert(
					holder:GetAttribute("FacetReservedKey") ~= nil,
					when .. ": F left its slot node for " .. holder:GetFullName()
				)
				local origin = if holder:IsA("GuiObject") then holder.AbsolutePosition.X else 0
				local x = origin + face.Position.X.Offset
				assert(
					math.abs(x - slot(3)) < 0.5,
					when
						.. ": F is at "
						.. tostring(x)
						.. " in "
						.. holder:GetFullName()
						.. ", not "
						.. tostring(slot(3))
				)
			end
			settle()
			local source = engine.new("TextButton")
			source.Parent = screen
			engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsolutePosition", V2.new(400, 100))
			engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsoluteSize", V2.new(40, 40))
			local session = sessionOf(ctx)
			session.begin(
				source,
				{ payload = { collection = "board", keys = { "tile:C" } } },
				"pointer",
				nil,
				nil,
				{ position = V2.new(420, 120), source = source }
			)
			engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
				return { body }
			end)
			session.update(V2.new(slot(5) + 1, 20))
			session.hover(body, nil)
			settle()
			check("hover")
			t:expect(session.commit(body)):toBe(true)
			check("commit")
			for count = 1, 120 do
				frame()
				check("frame " .. count)
			end
			t:expect(session.state:peek()):toBeNil()
			t:expect(table.concat(order:peek(), "")):toBe("ABFCRT")
			settle()
			check("settled")
		end,
	})
	harness:suite("container travel", function()
		harness:case("hover opens a collection slot with sampled spring reflow and restores it on leave", function()
			local engine = engineLib.new()
			local C, V2 = Facet.Compose, engine.types.Vector2
			local runtime = Facet.Roblox.createRuntime(engine)
			local screen, playerGui = engine.new("ScreenGui"), engine.new("PlayerGui")
			screen.Parent = playerGui
			local rows = C.cell({ { id = 1 }, { id = 2 }, { id = 3 } })
			local controls: ComposeTypes.OrderedCollectionControls<number> = {}
			local UI = table.clone(Facet.controls(runtime, { types = engine.types }))
			local ctx = context(C, runtime, { types = engine.types })
			require("../src/ui/collections")(ctx, UI)
			local stop, mounted = Nodes.mount(runtime, function()
				return grid(UI, {
					from = rows,
					key = function(item: { id: number }): number
						return item.id
					end,
					mode = "all" :: "all",
					columns = 3,
					itemSize = 40,
					controls = controls,
					drop = {
						onDrop = function()
							return true
						end,
					},
					render = function(current: Facet.ReadOnlyValue<{ id: number }>): GuiObject
						return UI.Button { label = tostring(current:peek().id) }
					end,
				})
			end, screen, "ScrollingFrame")
			local rack = mounted :: ScrollingFrame
			engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteSize", V2.new(300, 80))
			engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteWindowSize", V2.new(300, 80))
			local second = assert(rack:FindFirstChild("2", true)) :: GuiObject
			for _ = 1, 240 do
				engine.heartbeat:Fire(1 / 60)
			end
			local initial = second.Position.X.Offset
			local source = engine.new("TextButton")
			source.Parent = screen
			engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsolutePosition", V2.new(400, 100))
			engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsoluteSize", V2.new(40, 40))
			engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
				return { rack }
			end)
			local session = sessionOf(ctx)
			session.begin(
				source,
				{ payload = { collection = "other", keys = { 9 } } },
				"pointer",
				nil,
				nil,
				{ position = V2.new(420, 120), source = source }
			)
			local at = assert(controls.placementOf)(2)
			session.update(V2.new(at.crossOffset + 1, at.offset + 1))
			session.hover(rack, nil)
			assert(assert(session.state:peek()).accepted == true, "hover target must accept")
			local moved = false
			local samples: { number } = {}
			for _ = 1, 30 do
				engine.heartbeat:Fire(1 / 60)
				table.insert(samples, second.Position.X.Offset)
				moved = moved or second.Position.X.Offset ~= initial
			end
			assert(moved, "hover neighbour did not move: " .. tostring(initial) .. " -> " .. tostring(samples[30]))
			assert(samples[1] ~= samples[30], "hover must move over multiple frames")
			Verify.expect(#rows:peek()):toBe(3)
			engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
				return {}
			end)
			session.update(V2.new(420, 120))
			session.hover(nil, nil)
			for _ = 1, 240 do
				engine.heartbeat:Fire(1 / 60)
			end
			assert(
				math.abs(second.Position.X.Offset - initial) < 0.001,
				"leave restores placement: " .. tostring(initial) .. " -> " .. tostring(second.Position.X.Offset)
			)
			stop()
			runtime:dispose()
		end)
		harness:case("unreserved collections retain dense output from sparse sources", {
			id = "container_transfer::unreserved collections retain dense output from sparse sources",
			run = function(t)
				local engine = engineLib.new()
				local C = Facet.Compose
				local runtime = Facet.Roblox.createRuntime(engine)
				t:defer(function()
					runtime:dispose()
				end)
				local Host = Facet.host(runtime)
				local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none" })
				type Row = { id: number, name: string }
				local initial: { Row } = { [1] = { id = 1, name = "First" }, [3] = { id = 3, name = "Third" } }
				local rows = C.cell(initial)
				local controls: ComposeTypes.OrderedCollectionControls<number> = {}
				local labels: { [number]: TextLabel } = {}
				local stop = runtime.mount(function()
					local spec: Facet.KeyedCollectionSpec<Row, number> = {
						from = rows,
						key = function(item: Row): number
							return item.id
						end,
						mode = "all",
						itemSize = 40,
						controls = controls,
						render = function(current, _placement, key)
							local label = Host.TextLabel {
								Text = function(use: Facet.Use): string
									return use(current).name
								end,
							}
							assert(label:IsA("TextLabel"))
							Facet.Compose.watch(function(use: Facet.Use)
								labels[use(key)] = label
							end)
							return label
						end,
					}
					return UI.VirtualList(spec)
				end, engine.new("ScreenGui"))
				t:expect(assert(controls.indexOfKey)(1)):toBe(1)
				t:expect(assert(controls.indexOfKey)(3)):toBe(2)
				t:expect(labels[3].Text):toBe("Third")
				rows:set({ [1] = { id = 3, name = "Changed" }, [4] = { id = 1, name = "First" } })
				t:expect(assert(controls.indexOfKey)(3)):toBe(1)
				t:expect(assert(controls.indexOfKey)(1)):toBe(2)
				t:expect(labels[3].Text):toBe("Changed")
				stop()
			end,
		})
		harness:case("reserved slots share item lookup and retain live row records", {
			id = "container_transfer::reserved slots share item lookup and retain live row records",
			run = function(t)
				local engine = engineLib.new()
				local C = Facet.Compose
				local runtime = Facet.Roblox.createRuntime(engine)
				t:defer(function()
					runtime:dispose()
				end)
				local Host = Facet.host(runtime)
				local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none" })
				type Row = { id: number, name: string }
				local initial: { Row } = {}
				local slots: { number } = {}
				for index = 1, 64 do
					initial[index] = { id = index, name = `Row {index}` }
					slots[index] = index
				end
				local rows = C.cell(initial)
				local labels: { [number]: TextLabel } = {}
				local calls, builds = 0, 0
				local anchors: Facet.SlotControls<number> = {}
				local stop = runtime.mount(function()
					local spec: Facet.KeyedCollectionSpec<Row, number> = {
						from = rows,
						key = function(item: Row): number
							calls += 1
							return item.id
						end,
						slots = slots,
						slotControls = anchors,
						mode = "all",
						itemSize = 40,
						render = function(current, _placement, key)
							builds += 1
							local label = Host.TextLabel {
								Text = function(use: Facet.Use): string
									return use(current).name
								end,
							}
							assert(label:IsA("TextLabel"))
							Facet.Compose.watch(function(use: Facet.Use)
								labels[use(key)] = label
							end)
							return label
						end,
					}
					return UI.VirtualList(spec)
				end, engine.new("ScreenGui"))
				local label = labels[64]
				local anchor = assert(anchors.nodeOfKey)(64)
				calls = 0
				local updated = table.clone(initial)
				updated[64] = { id = 64, name = "Changed" }
				rows:set(updated)
				t:expect(label.Text):toBe("Changed")
				t:expect(labels[64]):toBe(label)
				t:expect(builds):toBe(64)
				t:expect(calls < #initial * 10):toBe(true)
				table.remove(updated, 64)
				rows:set(table.clone(updated))
				local recess = Nodes.as(assert(anchor):FindFirstChild("ReservedSlot"), "Frame")
				assert(recess ~= nil and recess:IsA("Frame"))
				t:expect(recess.Visible):toBe(true)
				table.insert(updated, 1, { id = 64, name = "Recalled" })
				rows:set(table.clone(updated))
				t:expect(labels[64].Text):toBe("Recalled")
				t:expect(recess.Visible):toBe(false)
				t:expect(assert(anchors.nodeOfKey)(64)):toBe(anchor)
				t:expect(labels[1].Text):toBe("Row 1")
				stop()
				t:expect(anchors.nodeOfKey):toBe(nil)
			end,
		})
		harness:case("a growing slot list exposes new slot nodes to items rendered in the same settle", function()
			local engine = engineLib.new()
			local C = Facet.Compose
			local runtime = Facet.Roblox.createRuntime(engine)
			local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none" })
			type Model = { order: { number } }
			local model = C.cell({ order = { 11, 12, 13 } } :: Model)
			local anchors: Facet.SlotControls<string> = {}
			local missing: { string } = {}
			local stop = runtime.mount(function()
				local spec = {
					from = function(use: Facet.Use): { number }
						return use(model).order
					end,
					key = function(_id: number, index: number): string
						return tostring(index)
					end,
					slots = function(use: Facet.Use): { string }
						local keys: { string } = {}
						for index in use(model).order do
							table.insert(keys, tostring(index))
						end
						return keys
					end,
					slotControls = anchors,
					mode = "all" :: "all",
					direction = "horizontal" :: "horizontal",
					itemSize = 40,
					render = function(current: Facet.ReadOnlyValue<number>): GuiObject
						local id = current:peek()
						C.watch(function(use: Facet.Use)
							for index, entry in use(model).order do
								if entry == id and assert(anchors.nodeOfKey)(tostring(index)) == nil then
									table.insert(missing, tostring(index))
								end
							end
						end)
						return UI.Button { label = tostring(current:peek()) }
					end,
				}
				return UI.VirtualList((spec) :: Facet.KeyedCollectionSpec<number, string>)
			end, engine.new("ScreenGui"))
			model:set({ order = { 14, 15, 11, 16, 12, 17, 13 } })
			Verify.expect(missing):toEqual({})
			model:set({ order = { 12, 17, 13, 18, 19, 20, 21 } })
			Verify.expect(missing):toEqual({})
			stop()
		end)
		harness:case("F-026 reserved collection keys retain gaps, recall and release", function()
			local engine = engineLib.new()
			local C = Facet.Compose
			local runtime = Facet.Roblox.createRuntime(engine)
			local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none" })
			local rows = C.cell({ { id = 1 }, { id = 2 }, { id = 3 } })
			local slots = C.cell({ 1, 2, 3 })
			local anchors: Facet.SlotControls<number> = {}
			local controls: { indexOfKey: ((number) -> number?)?, placementOf: ((number) -> ComposeTypes.Placement)? } =
				{}
			local stop, rack = Nodes.mount(runtime, function()
				local spec = {
					from = rows,
					key = function(item: { id: number }): number
						return item.id
					end,
					slots = slots,
					slotControls = anchors,
					mode = "all" :: "all",
					columns = 3,
					itemSize = 40,
					controls = controls,
					render = function(current: Facet.ReadOnlyValue<{ id: number }>): GuiObject
						return UI.Button { label = tostring(current:peek().id) }
					end,
				}
				return UI.VirtualGrid((spec) :: Facet.KeyedCollectionSpec<{ id: number }, number>)
			end, engine.new("ScreenGui"), "ScrollingFrame")
			local body = rack :: ScrollingFrame
			local function recessFor(key: number): GuiObject
				for _, child in body:GetDescendants() do
					if child:GetAttribute("FacetReservedKey") == tostring(key) then
						local paint = Nodes.as(child:FindFirstChild("ReservedSlot"), "Frame")
						assert(paint and paint:IsA("GuiObject"))
						return paint
					end
				end
				error("missing reserved slot " .. key)
			end
			local original = assert(controls.placementOf)(3)
			rows:set({ { id = 1 }, { id = 3 } })
			Verify.expect(assert(controls.indexOfKey)(3)):toBe(3)
			Verify.expect(assert(controls.placementOf)(3).crossOffset):toBe(original.crossOffset)
			Verify.expect(recessFor(2).Visible):toBe(true)
			local anchor = assert((assert(anchors.nodeOfKey)(2)))
			Verify.expect(anchor):toBe(recessFor(2).Parent)
			Verify.expect(anchor.Visible):toBe(true)
			rows:set({ { id = 1 }, { id = 3 }, { id = 2 } })
			engine.heartbeat:Fire(0.016)
			Verify.expect(assert(controls.indexOfKey)(2)):toBe(2)
			Verify.expect(recessFor(2).Visible):toBe(false)
			Verify.expect(assert(anchors.nodeOfKey)(2)):toBe(anchor)
			Verify.expect(anchor.Visible):toBe(true)
			rows:set({ { id = 1 }, { id = 3 } })
			slots:set({ 1, 3 })
			Verify.expect(assert(controls.indexOfKey)(3)):toBe(2)
			Verify.expect(assert(controls.indexOfKey)(2)):toBe(nil)
			Verify.expect(assert(anchors.nodeOfKey)(2)):toBe(nil)
			stop()
			Verify.expect(anchors.nodeOfKey):toBe(nil)
			runtime:dispose()
		end)
		harness:case("Travel faces stay visible when landing in an occupied reserved slot under clipping", function()
			local engine = engineLib.new()
			local C, V2 = Facet.Compose, engine.types.Vector2
			local runtime = Facet.Roblox.createRuntime(engine)
			local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none" })
			local anchors: Facet.SlotControls<number> = {}
			local rows = C.cell({ { id = 1 } })
			local screen = engine.new("ScreenGui")
			local stop, rack = Nodes.mount(runtime, function()
				local spec: Facet.KeyedCollectionSpec<{ id: number }, number> = {
					from = rows,
					key = "id",
					slots = { 1 },
					slotControls = anchors,
					mode = "all",
					itemSize = 40,
					render = function(): GuiObject
						return UI.ZStack { width = "fill", height = "fill" }
					end,
				}
				return UI.VirtualList(spec)
			end, screen, "ScrollingFrame")
			local anchor = assert((assert(anchors.nodeOfKey)(1)))
			engine.environment.poke(FixtureRoblox.assertInstance(anchor), "AbsolutePosition", V2.new(20, 20))
			engine.environment.poke(FixtureRoblox.assertInstance(anchor), "AbsoluteSize", V2.new(40, 40))
			local stopTravel = runtime.mount(function()
				return UI.Travel {
					destination = anchor,
					content = function(): GuiObject
						return UI.Text "TravelFace" { text = "A" }
					end,
				}
			end, rack)
			engine.heartbeat:Fire(1)
			local face = assert(screen:FindFirstChild("TravelFace", true))
			assert(face.Parent == anchor, "The face must settle into its public slot anchor")
			local function visible()
				local at: Instance? = face
				while at do
					assert(not at:IsA("GuiObject") or at.Visible, "A slot anchor must not hide its Travel content")
					at = at.Parent
				end
			end
			visible()
			rows:set({})
			visible()
			rows:set({ { id = 1 } })
			visible()
			stopTravel()
			stop()
			runtime:dispose()
		end)
		harness:case("F-026 reserved slots reflow on frames and provide zoomed recall landing", function()
			local engine = engineLib.new()
			local C, V2 = Facet.Compose, engine.types.Vector2
			local runtime = Facet.Roblox.createRuntime(engine)
			local screen = engine.new("ScreenGui")
			local rows = C.cell({ { id = 1 }, { id = 3 } })
			local slots = C.cell({ 1, 2, 3 })
			local controls: ComposeTypes.OrderedCollectionControls<number> = {}
			local UI = table.clone(Facet.controls(runtime, { types = engine.types }))
			local ctx = context(C, runtime, { types = engine.types })
			require("../src/ui/collections")(ctx, UI)
			local commits = 0
			local stop, mounted = Nodes.mount(runtime, function()
				return grid(UI, {
					from = rows,
					key = function(item: { id: number }): number
						return item.id
					end,
					slots = slots,
					mode = "all" :: "all",
					columns = 3,
					itemSize = 40,
					controls = controls,
					drop = {
						travel = true,
						onDrop = function()
							commits += 1
							rows:set({ { id = 1 }, { id = 3 }, { id = 2 } })
							return true
						end,
					},
					render = function(current: Facet.ReadOnlyValue<{ id: number }>): GuiObject
						return UI.Button { label = tostring(current:peek().id) }
					end,
				})
			end, screen, "ScrollingFrame")
			local rack = mounted :: ScrollingFrame
			engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteSize", V2.new(300, 80))
			engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteWindowSize", V2.new(300, 80))
			local items = assert(rack:FindFirstChild("Items")) :: Frame
			engine.environment.poke(FixtureRoblox.assertInstance(items), "AbsolutePosition", V2.new(100, 200))
			local unit = assert(rack:FindFirstChild("LayoutUnit")) :: Frame
			engine.environment.poke(FixtureRoblox.assertInstance(unit), "AbsoluteSize", V2.new(2, 2))
			rack.CanvasPosition = V2.new(40, 20)
			local source: GuiObject = engine.new("TextButton")
			source.Parent = screen
			engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsolutePosition", V2.new(10, 10))
			engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsoluteSize", V2.new(40, 40))
			local session = sessionOf(ctx)
			session.begin(
				source,
				{ payload = { keys = { 2 } } },
				"pointer",
				nil,
				nil,
				{ position = V2.new(30, 30), source = source }
			)
			session.hover(rack, nil)
			Verify.expect(session.commit(rack)):toBe(true)
			Verify.expect(commits):toBe(0)
			local ghost = assert(assert(session.state:peek()).ghost)
			local start = ghost.Position.X.Offset
			local changed = 0
			for _ = 1, 90 do
				engine.heartbeat:Fire(1 / 60)
				if ghost.Position.X.Offset ~= start then
					changed += 1
				end
				Verify.expect(ghost.Position.X.Offset >= start):toBe(true)
			end
			assert(changed > 1, "return needs multiple position samples")
			Verify.expect(commits):toBe(1)
			Verify.expect(assert(controls.indexOfKey)(2)):toBe(2)
			assert(math.abs(ghost.Position.X.Offset - 250) < 1, "landing x " .. ghost.Position.X.Offset)
			local third = assert(rack:FindFirstChild("3", true)) :: Frame
			local before = third.Position.X.Offset
			rows:set({ { id = 1 }, { id = 3 } })
			slots:set({ 1, 3 })
			Verify.expect(third.Position.X.Offset):toBe(before)
			local samples = 0
			for _ = 1, 120 do
				engine.heartbeat:Fire(1 / 60)
				if third.Position.X.Offset < before then
					samples += 1
				end
			end
			assert(samples > 1, "release needs multiple reflow samples")
			Verify.expect(math.abs(third.Position.X.Offset - assert(controls.placementOf)(2).crossOffset) < 1)
				:toBe(true)
			stop()
			runtime:dispose()
		end)
		harness:case("F-026 windowed reservations keep extent without mounting absent item content", function()
			local engine = engineLib.new()
			local C = Facet.Compose
			local runtime = Facet.Roblox.createRuntime(engine)
			local UI = Facet.controls(runtime, { types = engine.types })
			local slots: { number } = {}
			for index = 1, 25 do
				table.insert(slots, index)
			end
			local rendered = 0
			local stop, mounted = Nodes.mount(runtime, function()
				local spec: Facet.KeyedCollectionSpec<{ id: number }, number> = {
					from = {},
					slots = slots,
					key = function(item: { id: number }): number
						return item.id
					end,
					itemSize = 40,
					overscan = 0,
					render = function(): GuiObject
						rendered += 1
						return UI.Button { label = "Item" }
					end,
				}
				return UI.VirtualList(spec)
			end, engine.new("ScreenGui"), "ScrollingFrame")
			local list = mounted :: ScrollingFrame
			engine.environment.poke(
				FixtureRoblox.assertInstance(list),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(100, 80)
			)
			engine.environment.poke(
				FixtureRoblox.assertInstance(list),
				"AbsoluteSize",
				engine.types.Vector2.new(100, 80)
			)
			Verify.expect(list.CanvasSize.Y.Offset):toBe(1000)
			Verify.expect(rendered):toBe(0)
			list.CanvasPosition = engine.types.Vector2.new(0, 800)
			Verify.expect(list:FindFirstChild("ReservedSlot", true) ~= nil):toBe(true)
			stop()
			runtime:dispose()
		end)
		harness:case("Lab reserved Recall starts Travel at the board before returning to its slot", function()
			local engine = engineLib.new()
			local C, V2, V3, E = Facet.Compose, engine.types.Vector2, engine.types.Vector3, engine.types.Enum
			local runtime = Facet.Roblox.createRuntime(engine)
			local input = engine.new("UserInputService")
			engine.environment.poke(input, "PreferredInput", E.PreferredInput.Touch)
			local playerGui, screen = engine.new("PlayerGui"), engine.new("ScreenGui")
			screen.Parent = playerGui
			screen.Enabled = true
			local hits: { GuiObject } = {}
			engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
				return hits
			end)
			local UI = Facet.controls(runtime, {
				types = engine.types,
				overlayParent = screen,
				userInputService = input,
				theme = Facet.themes.neutralPackage(),
				motionLevel = "normal",
			})
			local Host = Facet.host(runtime)
			local fs, Lute = require("@std/fs"), require("@verify/src/lute")
			local source = "examples/facet-lab/src/container_transfer_demo.luau"
			local demo = Lute.chunk.load(fs.readFileToString(source), { name = source })() :: (
				typeof(UI),
				typeof(Host),
				typeof(C),
				typeof(engine.types),
				{ reserveSlots: boolean, touchPickup: string }
			) -> GuiObject
			local stop, mounted = Nodes.mount(runtime, function()
				return demo(UI, Host, C, engine.types, { reserveSlots = true, touchPickup = "immediate" })
			end, screen, "Frame")
			local root = mounted :: GuiObject
			local board = assert(root:FindFirstChild("BoardSlot1", true)) :: GuiObject
			engine.environment.poke(FixtureRoblox.assertInstance(board), "AbsolutePosition", V2.new(240, 50))
			engine.environment.poke(FixtureRoblox.assertInstance(board), "AbsoluteSize", V2.new(52, 52))
			local rack = assert(root:FindFirstChild("TransferRack", true)) :: ScrollingFrame
			local tile = assert(rack:FindFirstChild("Reorderable", true)) :: Frame
			engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsoluteSize", V2.new(52, 52))
			local hit = assert(tile:FindFirstChildWhichIsA("TextButton", true)) :: GuiObject
			local pointer = inputObject(engine, {
				UserInputType = E.UserInputType.Touch,
				UserInputState = E.UserInputState.Begin,
				Position = V3.new(10, 10, 0),
			})
			local began = (hit.InputBegan) :: { Fire: (unknown, InputObject) -> () }
			began:Fire(pointer)
			pointer.Position = V3.new(18, 10, 0)
			hits = { board }
			pointer.Position = V3.new(260, 70, 0)
			pointer.UserInputState = E.UserInputState.End
			for _ = 1, 240 do
				engine.heartbeat:Fire(1 / 60)
			end
			local recess: GuiObject?
			local recall: TextButton?
			for _, node in root:GetDescendants() do
				if node:IsA("GuiObject") and node:GetAttribute("FacetReservedKey") == "1" then
					recess = node
				end
				if node:IsA("TextButton") and node:GetAttribute("label") == "Recall" then
					recall = node
				end
			end
			Verify.expect(board:GetAttribute("label")):toBe("A")
			Verify.expect(assert(recess).Visible):toBe(true)
			engine.environment.poke(FixtureRoblox.assertInstance(assert(recess)), "AbsolutePosition", V2.new(20, 200))
			engine.environment.poke(FixtureRoblox.assertInstance(assert(recess)), "AbsoluteSize", V2.new(52, 52))
			engine.heartbeat:Fire(1 / 60)
			local pressed = (assert(recall).Activated) :: { Fire: (unknown) -> () }
			pressed:Fire()
			for _, node in root:GetDescendants() do
				local ancestry = (node.AncestryChanged) :: { Fire: (unknown, Instance, Instance?) -> () }
				ancestry:Fire(node, node.Parent)
			end
			local travel: GuiObject?
			engine.heartbeat:Fire(1 / 60)
			for _, node in screen:GetDescendants() do
				if node:GetAttribute("FacetTravelMoving") ~= nil and node:IsA("GuiObject") then
					travel = node
				end
			end
			assert(
				travel,
				"Recall must mount Travel: board="
					.. tostring(board:GetAttribute("label"))
					.. "; recess="
					.. tostring(assert(recess).Visible)
			)
			local moving: GuiObject = assert(travel)
			assert(moving:GetAttribute("FacetTravelMoving") == true, "Recall must move Travel")
			for _ = 1, 240 do
				engine.heartbeat:Fire(1 / 60)
			end
			Verify.expect(assert(recess).Visible):toBe(true)
			local paint = Nodes.as(assert(recess):FindFirstChild("ReservedSlot"), "Frame")
			assert(paint and paint:IsA("GuiObject"))
			Verify.expect(paint.Visible):toBe(false)
			stop()
			runtime:dispose()
		end)
		harness:case("native mouse transfer continues after captured source paint hides", function()
			local engine = engineLib.new()
			local C, V2, V3, E = Facet.Compose, engine.types.Vector2, engine.types.Vector3, engine.types.Enum
			local runtime = Facet.Roblox.createRuntime(engine)
			local input = engine.new("UserInputService")
			engine.environment.poke(input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
			local playerGui, screen = engine.new("PlayerGui"), engine.new("ScreenGui")
			screen.Parent = playerGui
			local rack: ScrollingFrame?
			engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
				return { assert(rack) :: GuiObject }
			end)
			local host = pointerInput.parent(engine)
			local UI = Facet.controls(
				runtime,
				{ types = engine.types, userInputService = input, motionLevel = "none", inputParent = host }
			)
			local reorders, accepted = 0, 0
			local stop, mounted = Nodes.mount(runtime, function()
				return grid(UI, {
					from = { { id = 1 }, { id = 2 }, { id = 3 } },
					key = function(item: { id: number }): number
						return item.id
					end,
					mode = "all" :: "all",
					columns = 3,
					itemSize = 40,
					reorderable = true,
					onReorder = function(keys: { number }, slot: number)
						Verify.expect(keys[1]):toBe(2)
						Verify.expect(slot):toBe(0)
						reorders += 1
					end,
					drag = function(items: { { id: number } }, keys: { number }): Facet.DraggableSpec
						return {
							payload = { collection = "rack", keys = keys, items = items },
							onEnd = function(ok)
								if ok then
									accepted += 1
								end
							end,
						}
					end,
					collectionId = "rack",
					render = function(): GuiObject
						return UI.Button "Tile" { label = "Tile" }
					end,
				})
			end, screen, "ScrollingFrame")
			rack = mounted :: ScrollingFrame
			local body = assert(rack)
			engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteSize", V2.new(120, 60))
			engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(120, 60))
			local cell = assert(body:FindFirstChild("2", true))
			local row = assert(cell:FindFirstChild("Reorderable", true)) :: Frame
			engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsolutePosition", V2.new(40, 0))
			engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V2.new(40, 40))
			local tile = assert(row:FindFirstChild("Tile", true)) :: GuiObject
			local detector = assert(row:FindFirstChild("FacetCollectionDrag", true))
			local pointer = inputObject(engine, {
				UserInputType = E.UserInputType.MouseButton1,
				UserInputState = E.UserInputState.Begin,
				Position = V3.new(60, 20, 0),
			})
			pointerInput.mouse(host, V2.new(60, 20))
			local began = (tile.InputBegan) :: { Fire: (unknown, InputObject) -> () }
			began:Fire(pointer)
			local start = (detector) :: {
				DragStart: { Fire: (unknown, Vector2) -> () },
				DragContinue: { Fire: (unknown, Vector2) -> () },
				DragEnd: { Fire: (unknown) -> () },
			}
			start.DragStart:Fire(V2.new(60, 20))
			start.DragContinue:Fire(V2.new(68, 20))
			Verify.expect(row:GetAttribute("FacetDragging")):toBe(true)
			pointerInput.mouse(host, V2.new(2, 20))
			start.DragEnd:Fire()
			pointer.UserInputState = E.UserInputState.End
			Verify.expect(reorders):toBe(1)
			Verify.expect(accepted):toBe(1)
			stop()
			runtime:dispose()
		end)
		harness:case("collection transfer source removal during drop completes once without cancellation", function()
			local engine = engineLib.new()
			local C, V2, V3, E = Facet.Compose, engine.types.Vector2, engine.types.Vector3, engine.types.Enum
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
			local rows = C.cell({ { id = 1 }, { id = 2 } })
			local results: { boolean } = {}
			local drops = 0
			local stop, rack = Nodes.mount(runtime, function()
				return grid(UI, {
					from = rows,
					key = function(item: { id: number }): number
						return item.id
					end,
					mode = "all" :: "all",
					columns = 2,
					itemSize = 40,
					reorderable = true,
					onReorder = function() end,
					drag = function(): Facet.DraggableSpec
						return {
							payload = 1,
							touchPickup = "immediate",
							returnTravel = true,
							onEnd = function(accepted)
								table.insert(results, accepted)
							end,
						}
					end,
					render = function(): GuiObject
						return UI.Button "Tile" { label = "A" }
					end,
				})
			end, screen, "ScrollingFrame")
			local stopTarget, target = Nodes.mount(runtime, function()
				local node = UI.Button "Target" { label = "Place" }
				UI.dropTarget(node, {
					onDrop = function()
						drops += 1
						rows:set({ { id = 2 } })
						return true
					end,
				})
				return node
			end, screen, "TextButton")
			local body = rack :: ScrollingFrame
			local row = assert(body:FindFirstChild("Reorderable", true)) :: Frame
			engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V2.new(40, 40))
			local hit = assert(row:FindFirstChild("Tile", true)) :: GuiObject
			local pointer = inputObject(engine, {
				UserInputType = E.UserInputType.Touch,
				UserInputState = E.UserInputState.Begin,
				Position = V3.new(10, 10, 0),
			})
			local signal = (hit.InputBegan) :: { Fire: (unknown, InputObject) -> () }
			signal:Fire(pointer)
			pointer.Position = V3.new(18, 10, 0)
			hits = { target :: GuiObject }
			pointer.Position = V3.new(300, 200, 0)
			pointer.UserInputState = E.UserInputState.End
			Verify.expect(drops):toBe(1)
			Verify.expect(#results):toBe(1)
			Verify.expect(results[1]):toBe(true)
			Verify.expect(body.ScrollingEnabled):toBe(true)
			stopTarget()
			stop()
			runtime:dispose()
		end)
		harness:case("F-027 collection factory immediate touch starts the existing transfer at six pixels", function()
			local engine = engineLib.new()
			local C, V2, V3, E = Facet.Compose, engine.types.Vector2, engine.types.Vector3, engine.types.Enum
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
					mode = "all" :: "all",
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
			local body = rack :: ScrollingFrame
			engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(120, 80))
			engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteSize", V2.new(120, 80))
			local cell = assert(body:FindFirstChild("1", true))
			local row = assert(cell:FindFirstChild("Reorderable", true)) :: Frame
			engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V2.new(40, 40))
			local hit = assert(row:FindFirstChild("Tile", true)) :: GuiObject
			local pointer = inputObject(engine, {
				UserInputType = E.UserInputType.Touch,
				UserInputState = E.UserInputState.Begin,
				Position = V3.new(10, 10, 0),
			})
			local hitInput = (hit.InputBegan) :: { Fire: (unknown, InputObject) -> () }
			hitInput:Fire(pointer)
			pointer.Position = V3.new(15, 10, 0)
			Verify.expect(starts):toBe(0)
			local neighbor = assert(assert(body:FindFirstChild("2", true)):FindFirstChild("Tile", true)) :: GuiObject
			local neighborInput = (neighbor.InputBegan) :: { Fire: (unknown, InputObject) -> () }
			neighborInput:Fire(pointer)
			pointer.Position = V3.new(16, 10, 0)
			Verify.expect(starts):toBe(1)
			Verify.expect(carried):toBe(1)
			Verify.expect(body.ScrollingEnabled):toBe(false)
			Verify.expect((assert(row:FindFirstChild("Cells")) :: GuiObject).Visible):toBe(false)
			Verify.expect(body:FindFirstChild("DragImage", true) ~= nil):toBe(true)
			local ghost = assert(screen:FindFirstChild("DragGhost")) :: GuiObject
			local dropLine = assert(body:FindFirstChild("DropLine", true)) :: GuiObject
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
			hitInput:Fire(scrollPointer)
			scrollPointer.Position = V3.new(10, 18, 0)
			local longPress = (row.TouchLongPress) :: { Fire: (unknown, { Vector2 }, Enum.UserInputState) -> () }
			longPress:Fire({ V2.new(10, 18) }, E.UserInputState.Begin)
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
			hits = { target :: GuiObject }
			local dropPointer = inputObject(engine, {
				UserInputType = E.UserInputType.Touch,
				UserInputState = E.UserInputState.Begin,
				Position = V3.new(10, 10, 0),
			})
			hitInput:Fire(dropPointer)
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
			local ghost = assert(w.screen:FindFirstChild("DragGhost")) :: GuiObject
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
			ghost = assert(w.screen:FindFirstChild("DragGhost")) :: GuiObject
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
				w.bind({ payload = "tile", returnTravel = true, touchPickup = pickup :: "immediate" | "longPress" })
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
			local event = (w.source.InputBegan) :: { Fire: (unknown, InputObject) -> () }
			w.mouse(30, 70)
			event:Fire(pointer)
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
			local event = (w.source.InputBegan) :: { Fire: (unknown, InputObject) -> () }
			w.mouse(30, 70)
			event:Fire(pointer)
			activation.consume(pointer)
			pointer.UserInputState = E.UserInputState.End
			Verify.expect(w.service.state:peek()):toBeNil()
			pointer.UserInputState = E.UserInputState.Begin
			event:Fire(pointer)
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
	end)
end
