--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local pointerInput = require("./lib/pointer_input")
	local cells = require("./lib/cells")

	local FixtureCollectionProps = require("../src/ui/collection_props")
	local FixtureEnvironmentTypes = require("../src/ui/environment_types")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	scenario("honors optional tap pickup on touch-only collection sources", function()
		for _, enabled in { false, true } do
			local engine, runtime, UI, target, _, ctx = setup({
				userInputService = {
					TouchEnabled = true,
					KeyboardEnabled = false,
					MouseEnabled = false,
					GamepadEnabled = false,
				},
			})
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = records(2),
					key = key,
					mode = "all",
					itemSize = 80,
					columns = 2,
					drag = function(items): FixtureEnvironmentTypes.DraggableSpec
						return { payload = items[1], armOnTap = enabled }
					end,
					render = function(): GuiObject
						return Facet.host(runtime).Frame({})
					end,
				}
				return UI.VirtualGrid(listSpec)
			end, target, "ScrollingFrame")
			local session = require("../src/ui/drag_session")(ctx)
			local tap = {
				UserInputType = engine.types.Enum.UserInputType.Touch,
				UserInputState = engine.types.Enum.UserInputState.End,
			}
			Nodes.fire(
				Nodes.as(Nodes.as(node:FindFirstChild("1", true), "Frame"):FindFirstChild("RowHit", true), "TextButton").Activated,
				tap,
				1
			)
			local state = session.state:peek()
			expect(state ~= nil):toBe(enabled)
			if enabled then
				assert(state)
				expect(state.mode):toBe("armed")
				expect((Nodes.fields(state.payload)).id):toBe(1)
				engine.environment.poke(
					VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
					"TouchEnabled",
					false
				)
				expect(session.state:peek()):toBe(nil)
			end
			stop()
			runtime:dispose()
		end
	end)

	scenario("paints list and grid selection on the cell owner and clears recycled state", function()
		for _, kind in { "VirtualList", "VirtualGrid" } do
			local engine, runtime, UI, target = setup()
			local selected = Compose.cell({})
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = Compose.cell(records(20)),
					key = key,
					selection = selected,
					selectionMode = "multiple",
					itemSize = 40,
					overscan = 0,
					render = function(): GuiObject
						return Facet.host(runtime).Frame({
							BackgroundTransparency = 1,
						})
					end,
				}
				return (if kind == "VirtualList" then UI.VirtualList else UI.VirtualGrid)(listSpec)
			end, target, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 80)
			)
			local hit = Nodes.as(
				Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
					:FindFirstChild("RowHit", true),
				"TextButton"
			)
			local painted = Nodes.as(hit.Parent, "CanvasGroup")
			expect((painted:HasTag("facet-tablerow"))):toBe(true)
			expect(painted.BackgroundTransparency):toBe(0)
			expect(hit.BackgroundTransparency):toBe(1)
			Nodes.fire(hit.Activated)
			expect((painted:HasTag("facet-selected"))):toBe(true)
			selected:set({ [2] = true })
			expect((painted:HasTag("facet-selected"))):toBe(false)
			expect(
				(
					Nodes.as(
						Nodes.as(
							Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("2", true), "GuiObject")
								:FindFirstChild("RowHit", true),
							"TextButton"
						).Parent,
						"CanvasGroup"
					):HasTag("facet-selected")
				)
			):toBe(true)
			node.CanvasPosition = engine.types.Vector2.new(0, 400)
			for _, child in node:GetDescendants() do
				expect((child:HasTag("facet-selected"))):toBe(false)
			end
			stop()
			runtime:dispose()
		end
	end)

	scenario("selects on click one and activates on click two for lists and grids", function()
		for _, sample in
			{
				{ kind = "VirtualList", button = false, activating = true },
				{ kind = "VirtualGrid", button = false, activating = true },
				{ kind = "VirtualGrid", button = true, activating = false },
				{ kind = "VirtualGrid", button = true, activating = true },
			}
		do
			local engine, runtime, UI, target = setup()
			local selected = Compose.cell<<{ [number]: boolean }>>({})
			local activated = 0
			local stop, list = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = records(2),
					key = key,
					mode = "all",
					selection = selected,
					columns = if sample.button then 2 else nil,
					itemSize = if sample.button then 56 else nil,
					selectionMode = if sample.button then "multiple" else nil,
					onActivate = if sample.activating
						then function()
							activated += 1
						end
						else nil,
					render = function(current): GuiObject
						return if sample.button
							then button(UI, current)
							else (Facet.host(runtime).Frame) {
								Size = engine.types.UDim2.fromScale(1, 1),
							}
					end,
				}
				return (if sample.kind == "VirtualList" then UI.VirtualList else UI.VirtualGrid)(listSpec)
			end, target, "ScrollingFrame")
			local hit =
				Nodes.as(Nodes.as(list:FindFirstChild("1", true), "Frame"):FindFirstChild("RowHit", true), "TextButton")
			local mouse = { UserInputType = engine.types.Enum.UserInputType.MouseButton1 }
			Nodes.fire(hit.Activated, mouse, 1)
			expect(selected:peek()[1]):toBe(true)
			expect(activated):toBe(0)
			Nodes.fire(hit.Activated, mouse, 2)
			expect(selected:peek()[1]):toBe(true)
			expect(activated):toBe(if sample.activating then 1 else 0)
			stop()
			runtime:dispose()
		end
	end)

	scenario("moves a handle across the next row with a nonzero top bar inset", function()
		local engine, runtime, UI, target, gui, ctx = setup({ userInputService = {} })
		local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
		engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetGuiInset", function()
			return V2.new(0, 58), V2.zero
		end)
		local moved = {}
		local stop, list = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(3),
				key = key,
				mode = "all",
				itemSize = 44,
				reorderable = true,
				editing = true,
				onReorder = function(keys: { number }, slot: number)
					table.insert(moved, { keys = keys, slot = slot })
				end,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(list), "AbsolutePosition", V2.new(20, 200))
		engine.environment.poke(VerifyRoblox.assertInstance(list), "AbsoluteWindowSize", V2.new(320, 264))
		engine.environment.poke(
			VerifyRoblox.assertInstance(list:FindFirstChild("LayoutUnit")),
			"AbsoluteSize",
			V2.new(1, 1)
		)
		local row =
			Nodes.as(Nodes.as(list:FindFirstChild("2", true), "Frame"):FindFirstChild("Reorderable", true), "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(row), "AbsolutePosition", V2.new(20, 244))
		engine.environment.poke(VerifyRoblox.assertInstance(row), "AbsoluteSize", V2.new(314, 44))
		local handle = Nodes.as(row:FindFirstChild("Move"), "TextButton")
		engine.environment.poke(VerifyRoblox.assertInstance(handle), "AbsolutePosition", V2.new(290, 244))
		engine.environment.poke(VerifyRoblox.assertInstance(handle), "AbsoluteSize", V2.new(44, 44))
		local input = assert(ctx.config.userInputService)
		local press = pointerInput.object(engine, {
			UserInputType = E.UserInputType.MouseButton1,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(312, 266, 0),
		})
		nativeDrag.press(handle, press)
		nativeDrag.move(input, {
			UserInputType = E.UserInputType.MouseMovement,
			Position = V3.new(312, 314, 0),
		})
		expect(row:GetAttribute("FacetDragging")):toBe(true)
		press.Position = V3.new(312, 314, 0)
		nativeDrag.finish(input, press)
		expect(moved):toEqual({ { keys = { 2 }, slot = 2 } })
		expect(row:GetAttribute("FacetDragging")):toBe(false)
		stop()
		runtime:dispose()
	end)

	scenario("uses native whole-row dragging in plugin windows without global mouse events", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local E, V2 = engine.types.Enum, engine.types.Vector2
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			E.PreferredInput.KeyboardAndMouse
		)
		local widget = engine.new("DockWidgetPluginGui")
		ctx.config.inputParent = Nodes.service(widget, "DockWidgetPluginGui")
		local reorders = {}
		local stop, list = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(3),
				key = key,
				mode = "all",
				itemSize = 40,
				reorderable = true,
				onReorder = function(keys: { number }, slot: number)
					table.insert(reorders, { keys = keys, slot = slot })
				end,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(list), "AbsoluteWindowSize", V2.new(200, 120))
		local row =
			Nodes.as(Nodes.as(list:FindFirstChild("1", true), "Frame"):FindFirstChild("Action", true), "TextButton")
		local V3 = engine.types.Vector3
		local press = pointerInput.object(engine, {
			UserInputType = E.UserInputType.MouseButton1,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(35, 0, 0),
		})
		Nodes.fire(row.MouseButton1Down, 97, 20)
		Nodes.fire(row.InputBegan, press)
		press.Position = V3.new(35, 2, 0)
		press.UserInputState = E.UserInputState.End
		Nodes.fire(row.InputEnded, press)
		expect(#reorders):toBe(0)
		press.Position = V3.new(35, 0, 0)
		press.UserInputState = E.UserInputState.Begin
		Nodes.fire(row.MouseButton1Down, 97, 20)
		Nodes.fire(row.InputBegan, press)
		press.Position = V3.new(35, 90, 0)
		press.UserInputState = E.UserInputState.End
		Nodes.fire(row.InputEnded, press)
		expect(reorders):toEqual({ { keys = { 1 }, slot = 2 } })
		press.Position = V3.new(35, 0, 0)
		press.UserInputState = E.UserInputState.Begin
		Nodes.fire(row.MouseButton1Down, 97, 20)
		Nodes.fire(row.InputBegan, press)
		Nodes.fire(list.MouseMoved, 97, 110)
		engine.environment.fire(widget, "WindowFocusReleased")
		press.UserInputState = E.UserInputState.End
		Nodes.fire(row.InputEnded, press)
		expect(#reorders):toBe(1)
		stop()
		runtime:dispose()
	end)

	scenario("in a plugin window a press released outside its row starts no drag on the next mouse move", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			E.PreferredInput.KeyboardAndMouse
		)
		local widget = engine.new("DockWidgetPluginGui")
		ctx.config.inputParent = Nodes.service(widget, "DockWidgetPluginGui")
		local reorders = {}
		local stop, list = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(3),
				key = key,
				mode = "all",
				itemSize = 40,
				reorderable = true,
				onReorder = function(keys: { number }, slot: number)
					table.insert(reorders, { keys = keys, slot = slot })
				end,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(list), "AbsoluteWindowSize", V2.new(200, 120))
		local row =
			Nodes.as(Nodes.as(list:FindFirstChild("1", true), "Frame"):FindFirstChild("Action", true), "TextButton")
		local function dragging(): boolean
			for _, node in list:GetDescendants() do
				if node:GetAttribute("FacetDragging") == true then
					return true
				end
			end
			return false
		end
		local press = pointerInput.object(engine, {
			UserInputType = E.UserInputType.MouseButton1,
			Position = V3.new(35, 0, 0),
		})
		Nodes.fire(row.MouseButton1Down, 97, 20)
		Nodes.fire(row.InputBegan, press)
		press.Position = V3.new(35, 300, 0)
		press.UserInputState = E.UserInputState.End
		Nodes.fire(list.MouseMoved, 97, 110)
		expect(dragging()):toBe(false)
		expect(#reorders):toBe(0)
		stop()
		runtime:dispose()
	end)

	scenario("reuses row containers, replaces reactive items and anchors native scrolling", function()
		local engine, runtime, UI, target, _, _, fixture = setup()
		local tracking = fixture.track()
		local rows = records(100)
		local source, status = Compose.cell(rows), cells.collectionStatus()
		local rendered, disposed = 0, 0
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = source,
				key = key,
				itemSize = 20,
				overscan = 0,
				status = status,
				render = function(current): GuiObject
					rendered += 1
					Compose.cleanup(function()
						disposed += 1
					end)
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		expect(status:peek().retained):toBe(5)
		local initialContainers = {}
		for _, row in assert(Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("Items"), "GuiObject"):GetChildren()) do
			initialContainers[row] = true
		end
		local original = Nodes.as(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject"):FindFirstChild("Action", true),
			"TextButton"
		)
		local changed = table.clone(rows)
		changed[1] = { id = 1, label = "Updated" }
		source:set(changed)
		expect(
			(
				assert(
					Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
						:FindFirstChild("Action", true)
				)
			)
		):toBe(original)
		expect(original.Text):toBe("Updated")
		node.CanvasPosition = engine.types.Vector2.new(0, 400)
		expect(status:peek().first):toBe(21)
		local before = node:FindFirstChild("21", true)
		local nextRows = table.clone(changed)
		table.remove(nextRows, 1)
		source:set(nextRows)
		expect(node.CanvasPosition.Y):toBe(380)
		expect(status:peek().first):toBe(20)
		expect((node:FindFirstChild("21", true))):toBe(before)
		node.CanvasPosition = engine.types.Vector2.new(0, 800)
		local reused = false
		for _, row in assert(Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("Items"), "GuiObject"):GetChildren()) do
			reused = reused or initialContainers[row] == true
		end
		expect(reused):toBe(true)
		for index = 1, 10 do
			node.CanvasPosition = engine.types.Vector2.new(0, index * 100)
		end
		stop()
		expect(disposed):toBe(rendered)
		for _, made in tracking.created do
			if
				VerifyRoblox.isInstance(made)
				and (
					(VerifyRoblox.assertInstance(made)).Name == "Content"
					or (VerifyRoblox.assertInstance(made)).Name == "Action"
				)
			then
				expect(engine.environment.isAlive(made)):toBe(false)
			end
		end
		tracking.stop()
		runtime:dispose()
	end)
end
