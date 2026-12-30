--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local context = require("../src/ui/context")
local sessionOf = require("../src/ui/drag_session")
local engineLib = require("./lib/native_engine")
local ComposeTypes = require("../src/vendor/compose/src/core")
local function list(UI: Facet.Controls, props: Facet.KeyedCollectionSpec<string, string>, name: string?): ScrollingFrame
	return UI.VirtualList(props, name)
end

return function(harness: Verify.Harness)
	local liftRack = require("./container_transfer_fixtures").liftRack
	local gapRack = require("./container_transfer_fixtures").gapRack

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

	for _, kind in { "MouseButton1", "Touch" } do
		harness:case("a reorderable collection row lifts on " .. kind .. " press and settles on release", {
			id = "container_transfer::press lift::collection settles " .. kind,
			run = function(t)
				local w = liftRack(kind)
				t:defer(w.stop)
				if kind == "MouseButton1" then
					local detector = Nodes.as(assert(w.tile:FindFirstChild("FacetCollectionDrag")), "UIDragDetector")
					local started = detector.DragStart
					w.press()
					Nodes.fire(started, w.engine.types.Vector2.new(20, 20))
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
				local detector = Nodes.as(assert(w.tile:FindFirstChild("FacetCollectionDrag")), "UIDragDetector")
				local started = detector.DragStart
				w.press()
				if kind == "MouseButton1" then
					Nodes.fire(started, w.engine.types.Vector2.new(20, 20))
				end
				w.engine.environment.step(0.04)
				local lifted = w.scaler().Scale
				t:expect(lifted > 1 and lifted < 1.9):toBe(true)
				w.move(40)
				t:expect(w.starts()):toBe(1)
				local ghost = Nodes.as(assert(w.screen:FindFirstChild("DragGhost")), "GuiObject")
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
			local rack = Nodes.as(mounted, "ScrollingFrame")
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

	require("./container_transfer_tile_travel")(harness)
end
