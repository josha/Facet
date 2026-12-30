--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")
local context = require("../src/ui/context")
local sessionOf = require("../src/ui/drag_session")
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
	local case = Cases.harness(harness, "container_transfer::")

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
				mode = "all",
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
		local rack = Nodes.as(mounted, "ScrollingFrame")
		engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteSize", V2.new(300, 80))
		engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteWindowSize", V2.new(300, 80))
		local items = Nodes.as(assert(rack:FindFirstChild("Items")), "Frame")
		engine.environment.poke(FixtureRoblox.assertInstance(items), "AbsolutePosition", V2.new(100, 200))
		local unit = Nodes.as(assert(rack:FindFirstChild("LayoutUnit")), "Frame")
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
		local third = Nodes.as(assert(rack:FindFirstChild("3", true)), "Frame")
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
		Verify.expect(math.abs(third.Position.X.Offset - assert(controls.placementOf)(2).crossOffset) < 1):toBe(true)
		stop()
		runtime:dispose()
	end)

	harness:case("F-026 windowed reservations keep extent without mounting absent item content", function()
		local engine = engineLib.new()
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
		local list = Nodes.as(mounted, "ScrollingFrame")
		engine.environment.poke(
			FixtureRoblox.assertInstance(list),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(100, 80)
		)
		engine.environment.poke(FixtureRoblox.assertInstance(list), "AbsoluteSize", engine.types.Vector2.new(100, 80))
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
		local demo =
			Nodes.method({ build = Lute.chunk.load(fs.readFileToString(source), { name = source })() }, "build")
		local stop, mounted = Nodes.mount(runtime, function()
			return demo(UI, Host, C, engine.types, { reserveSlots = true, touchPickup = "immediate" })
		end, screen, "Frame")
		local root = Nodes.as(mounted, "GuiObject")
		local board = Nodes.as(assert(root:FindFirstChild("BoardSlot1", true)), "GuiObject")
		engine.environment.poke(FixtureRoblox.assertInstance(board), "AbsolutePosition", V2.new(240, 50))
		engine.environment.poke(FixtureRoblox.assertInstance(board), "AbsoluteSize", V2.new(52, 52))
		local rack = Nodes.as(assert(root:FindFirstChild("TransferRack", true)), "ScrollingFrame")
		local tile = Nodes.as(assert(rack:FindFirstChild("Reorderable", true)), "Frame")
		engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsoluteSize", V2.new(52, 52))
		local hit = Nodes.as(assert(tile:FindFirstChildWhichIsA("TextButton", true)), "GuiObject")
		local pointer = inputObject(engine, {
			UserInputType = E.UserInputType.Touch,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(10, 10, 0),
		})
		local began = hit.InputBegan
		Nodes.fire(began, pointer)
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
		local pressed = assert(recall).Activated
		Nodes.fire(pressed)
		for _, node in root:GetDescendants() do
			local ancestry = node.AncestryChanged
			Nodes.fire(ancestry, node, node.Parent)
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
		local V2, V3, E = engine.types.Vector2, engine.types.Vector3, engine.types.Enum
		local runtime = Facet.Roblox.createRuntime(engine)
		local input = engine.new("UserInputService")
		engine.environment.poke(input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
		local playerGui, screen = engine.new("PlayerGui"), engine.new("ScreenGui")
		screen.Parent = playerGui
		local rack: ScrollingFrame?
		engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
			return { Nodes.as(assert(rack), "GuiObject") }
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
				mode = "all",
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
		rack = Nodes.as(mounted, "ScrollingFrame")
		local body = assert(rack)
		engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteSize", V2.new(120, 60))
		engine.environment.poke(FixtureRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(120, 60))
		local cell = assert(body:FindFirstChild("2", true))
		local row = Nodes.as(assert(cell:FindFirstChild("Reorderable", true)), "Frame")
		engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsolutePosition", V2.new(40, 0))
		engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V2.new(40, 40))
		local tile = Nodes.as(assert(row:FindFirstChild("Tile", true)), "GuiObject")
		local detector = assert(row:FindFirstChild("FacetCollectionDrag", true))
		local pointer = inputObject(engine, {
			UserInputType = E.UserInputType.MouseButton1,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(60, 20, 0),
		})
		pointerInput.mouse(host, V2.new(60, 20))
		local began = tile.InputBegan
		Nodes.fire(began, pointer)
		local start = Nodes.as(detector, "UIDragDetector")
		Nodes.fire(start.DragStart, V2.new(60, 20))
		Nodes.fire(start.DragContinue, V2.new(68, 20))
		Verify.expect(row:GetAttribute("FacetDragging")):toBe(true)
		pointerInput.mouse(host, V2.new(2, 20))
		Nodes.fire(start.DragEnd)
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
				mode = "all",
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
		local body = Nodes.as(rack, "ScrollingFrame")
		local row = Nodes.as(assert(body:FindFirstChild("Reorderable", true)), "Frame")
		engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V2.new(40, 40))
		local hit = Nodes.as(assert(row:FindFirstChild("Tile", true)), "GuiObject")
		local pointer = inputObject(engine, {
			UserInputType = E.UserInputType.Touch,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(10, 10, 0),
		})
		local signal = hit.InputBegan
		Nodes.fire(signal, pointer)
		pointer.Position = V3.new(18, 10, 0)
		hits = { Nodes.as(target, "GuiObject") }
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
end
