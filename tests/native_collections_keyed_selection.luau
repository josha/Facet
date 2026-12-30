--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	scenario("defers keyed selection while its row is outside an ancestor clipping window", function()
		local engine, runtime, UI, target, gui = setup()
		local clip = engine.new("Frame")
		clip.Parent = target
		clip.ClipsDescendants = true
		engine.environment.poke(VerifyRoblox.assertInstance(clip), "AbsolutePosition", engine.types.Vector2.zero)
		engine.environment.poke(VerifyRoblox.assertInstance(clip), "AbsoluteSize", engine.types.Vector2.new(430, 874))
		local focus: FixtureCollectionTypes.FocusControls<number> = {}
		local stop, mounted = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(10),
				key = key,
				itemSize = 44,
				focus = focus,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, clip, "ScrollingFrame")
		local node = Nodes.as(mounted, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(280, 204)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(280, 204))
		assert(focus.focus)(2)
		local row = assert(gui.SelectedObject)
		assert(focus.clear)()
		gui.SelectedObject = nil
		engine.environment.poke(
			VerifyRoblox.assertInstance(row),
			"AbsolutePosition",
			engine.types.Vector2.new(-113, 5873.6)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(row), "AbsoluteSize", engine.types.Vector2.new(61, 44))
		assert(focus.focus)(2)
		expect(gui.SelectedObject):toBeNil()
		expect(assert(focus.current):peek()):toBe(2)
		engine.environment.poke(VerifyRoblox.assertInstance(row), "AbsolutePosition", engine.types.Vector2.new(32, 100))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.zero)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsolutePosition", engine.types.Vector2.new(16, 80))
		engine.heartbeat:Fire(1 / 60)
		expect(gui.SelectedObject):toBeNil()
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(280, 204))
		engine.heartbeat:Fire(1 / 60)
		expect(gui.SelectedObject):toBe(row)
		stop()
		runtime:dispose()
	end)

	scenario("restores the keyed native focus target when virtualization remounts it", function()
		local engine, runtime, UI, target, gui, _, fixture = setup()
		local tracking = fixture.track()
		local focus: FixtureCollectionTypes.FocusControls<number> = {}
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(100),
				key = key,
				itemSize = 20,
				overscan = 0,
				focus = focus,
				render = function(current): GuiObject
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
		assert(focus.focus)(50)
		expect(Nodes.as(assert(gui.SelectedObject), "TextButton").Text):toBe("50")
		expect(node.CanvasPosition.Y):toBe(900)
		local action
		for _, object in tracking.created do
			if not VerifyRoblox.isInstance(object) then
				continue
			end
			local native = VerifyRoblox.assertInstance(object)
			local parent = native.Parent
			if native.Name == "Activate" and engine.environment.isAlive(native) and parent and parent.Enabled then
				action = native
			end
		end
		expect(action ~= nil):toBe(true)
		node.CanvasPosition = engine.types.Vector2.new(0, 0)
		expect(gui.SelectedObject):toBeNil()
		local fifty = node:FindFirstChild("50", true)
		expect(fifty == nil or not fifty:IsAncestorOf(Nodes.as((assert(action)), "Instance"))):toBe(true)
		node.CanvasPosition = engine.types.Vector2.new(0, 900)
		expect(Nodes.as(assert(gui.SelectedObject), "TextButton").Text):toBe("50")
		stop()
		tracking.stop()
		expect(gui.SelectedObject):toBeNil()
		runtime:dispose()
	end)

	scenario("waits for a PlayerGui before it restores the keyed focus target", function()
		local engine, runtime, UI, target, gui = setup({ engine = { selectionNeedsPlayerGui = true } })
		local focus: FixtureCollectionTypes.FocusControls<number> = {}
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(100),
				key = key,
				itemSize = 20,
				overscan = 0,
				focus = focus,
				render = function(current): GuiObject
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
		expect((pcall(assert(focus.focus), 50))):toBe(true)
		expect(gui.SelectedObject):toBeNil()
		target.Parent = engine.new("PlayerGui")
		assert(focus.focus)(51)
		expect(Nodes.as(assert(gui.SelectedObject), "TextButton").Text):toBe("51")
		stop()
		runtime:dispose()
	end)

	scenario("keeps table cells alive across sort and native column resize and prunes selection", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local source = Compose.cell({ { id = 1, label = "Z" }, { id = 2, label = "A" } })
		local sort, widths, selection =
			Compose.cell<<{ column: string, direction: "ascending" | "descending" }?>>(nil),
			Compose.cell<<{ [string]: number }>>({}),
			Compose.cell({ [1] = true })
		local builds = 0
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, label: string }, number> = {
				from = source,
				key = key,
				sort = sort,
				widths = widths,
				selection = selection,
				columns = {
					{
						id = "label",
						label = "Name",
						width = 100,
						minWidth = 60,
						maxWidth = 160,
						render = function(current): GuiObject
							builds += 1
							return button(UI, current)
						end,
					},
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body, header =
			Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame"),
			Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		local original = assert(Nodes.as(body:FindFirstChild("1", true), "Frame"):FindFirstChild("Action", true))
		local column = Nodes.as(header:FindFirstChild("label"), "Frame")
		Nodes.fire(Nodes.as(column:FindFirstChild("Sort"), "TextButton").Activated)
		expect((sort:peek())):toEqual({ column = "label", direction = "ascending" })
		expect((assert(Nodes.as(body:FindFirstChild("1", true), "Frame"):FindFirstChild("Action", true)))):toBe(
			original
		)
		engine.environment.poke(VerifyRoblox.assertInstance(column), "AbsoluteSize", engine.types.Vector2.new(100, 40))
		local grip = Nodes.as(column:FindFirstChild("Resize"), "TextButton")
		expect(grip.AnchorPoint):toBe(engine.types.Vector2.new(0.5, 0))
		expect(grip.Position):toBe(engine.types.UDim2.fromScale(1, 0))
		expect(grip.Size.X.Offset):toBe(12)
		expect(header.Size.Y.Offset):toBe(40)
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			engine.types.Enum.PreferredInput.Touch
		)
		expect(grip.Size.X.Offset):toBe(44)
		expect(header.Size.Y.Offset):toBe(44)
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			engine.types.Enum.PreferredInput.KeyboardAndMouse
		)
		expect(grip.Size.X.Offset):toBe(12)
		expect(header.Size.Y.Offset):toBe(40)
		local detector = assert(column:FindFirstChildWhichIsA("UIDragDetector", true))
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(100, 10))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(180, 10))
		expect(widths:peek().label):toBe(160)
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(column:FindFirstChild("LayoutUnit"))),
			"AbsoluteSize",
			engine.types.Vector2.new(200, 2)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(column), "AbsoluteSize", engine.types.Vector2.new(200, 80))
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(100, 10))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(180, 10))
		expect(widths:peek().label):toBe(140)
		widths:set({ label = 160 })
		Nodes.fire(Nodes.as(column:FindFirstChild("Resize"), "TextButton").SelectionGained)
		Nodes.fire(
			Nodes.as(assert(target:FindFirstChild("FacetNarrowColumn")):FindFirstChild("NarrowColumn"), "InputAction").Pressed
		)
		expect(widths:peek().label):toBe(152)
		expect(builds):toBe(2)
		source:set({ { id = 2, label = "A" } })
		expect(selection:peek()[1]):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("glides the rows that follow a deleted row into place and snaps under reduced motion", function()
		for _, reduced in { false, true } do
			local engine, runtime, UI, target = setup({ motionLevel = if reduced then "none" else "normal" })
			local source = Compose.cell(records(5))
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = source,
					key = key,
					itemSize = 20,
					render = function(current): GuiObject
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
			local second = Nodes.as(node:FindFirstChild("2", true), "Frame")
			expect(second.Position.Y.Offset):toBe(20)
			local remaining = records(5)
			table.remove(remaining, 1)
			source:set(remaining)
			expect(second.Position.Y.Offset):toBe(if reduced then 0 else 20)
			for _ = 1, 30 do
				engine.heartbeat:Fire(1 / 60)
			end
			expect(second.Position.Y.Offset):toBe(0)
			stop()
			runtime:dispose()
		end
	end)

	scenario("snaps a moving reorder row when its layout changes without changing its target", function()
		local engine, runtime, UI, target = setup({ motionLevel = "normal" })
		local original = records(3)
		local source = Compose.cell(original)
		local itemSize = Compose.cell(20)
		local reduced = Compose.cell(false)
		local stop, mounted = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = source,
				key = key,
				itemSize = itemSize,
				reorderable = true,
				reducedMotion = reduced,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		local node = VerifyRoblox.assertInstance(mounted)
		engine.environment.poke(node, "AbsoluteWindowSize", engine.types.Vector2.new(200, 200))
		local row = Nodes.as((assert(node:FindFirstChild("2", true))), "GuiObject")
		expect(row.Position.Y.Offset):toBe(20)
		source:set({ original[2], original[1], original[3] })
		expect(row.Position.Y.Offset):toBe(20)
		engine.heartbeat:Fire(1 / 60)
		expect(row.Position.Y.Offset > 0 and row.Position.Y.Offset < 20):toBe(true)
		itemSize:set(30)
		expect(row.Position.Y.Offset):toBe(0)
		source:set(original)
		engine.heartbeat:Fire(1 / 60)
		expect(row.Position.Y.Offset > 0 and row.Position.Y.Offset < 30):toBe(true)
		reduced:set(true)
		expect(row.Position.Y.Offset):toBe(30)
		reduced:set(false)
		source:set({ original[2], original[1], original[3] })
		engine.heartbeat:Fire(1 / 60)
		expect(row.Position.Y.Offset > 0 and row.Position.Y.Offset < 30):toBe(true)
		stop()
		runtime:dispose()
		expect(engine.census().connections):toBe(0)
	end)

	scenario("raises a row whose key arrives after mount into place and shows mounted rows at once", function()
		for _, case in
			{
				{ reduced = false, recycle = false },
				{ reduced = false, recycle = true },
				{ reduced = true, recycle = false },
			}
		do
			local engine, runtime, UI, target = setup({ motionLevel = if case.reduced then "none" else "normal" })
			local source = Compose.cell(records(3))
			local stop, mounted = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = source,
					key = key,
					itemSize = 20,
					recycle = case.recycle,
					arrival = "rise",
					render = function(current): GuiObject
						return button(UI, current)
					end,
				}
				return UI.VirtualList(listSpec)
			end, target, "ScrollingFrame")
			local node = VerifyRoblox.assertInstance(mounted)
			local function row(name: string): GuiObject
				return Nodes.as((assert(node:FindFirstChild(name, true))), "GuiObject")
			end
			local function content(name: string): CanvasGroup
				return Nodes.as((assert(row(name):FindFirstChild("Content"))), "CanvasGroup")
			end
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 200)
			)
			local function paint()
				for _, painted in assert(node:FindFirstChild("Items")):GetDescendants() do
					if painted:IsA("GuiObject") then
						engine.environment.poke(
							VerifyRoblox.assertInstance(painted),
							"AbsoluteSize",
							engine.types.Vector2.new(200, 20)
						)
						if painted:IsA("TextLabel") or painted:IsA("TextButton") then
							engine.environment.poke(
								VerifyRoblox.assertInstance(painted),
								"TextBounds",
								engine.types.Vector2.new(40, 20)
							)
						end
					end
				end
				for _ = 1, 4 do
					engine.heartbeat:Fire(1 / 60)
				end
			end
			paint()
			local first = row("1")
			expect(first.Position.Y.Offset):toBe(0)
			expect(content("1").GroupTransparency):toBe(0)
			source:set(records(4))
			paint()
			local fourth = row("4")
			local rising = fourth.Position.Y.Offset
			expect(rising >= 60 and rising <= 72):toBe(true)
			if not case.reduced then
				expect(rising > 60):toBe(true)
				expect(content("4").GroupTransparency > 0):toBe(true)
			end
			for _ = 1, 30 do
				engine.heartbeat:Fire(1 / 60)
			end
			expect(fourth.Position.Y.Offset):toBe(60)
			expect(content("4").GroupTransparency):toBe(0)
			expect(first.Position.Y.Offset):toBe(0)
			stop()
			runtime:dispose()
		end
	end)

	scenario("lays rows out in layout units under a scaled ancestor, as in a ten-foot preview", function()
		local engine, runtime, UI, target = setup()
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				itemSize = 20,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node:FindFirstChild("LayoutUnit")),
			"AbsoluteSize",
			engine.types.Vector2.new(0.8, 0.8)
		)
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(160, 80)
		)
		expect(Nodes.as(Nodes.as(node, "ScrollingFrame"):FindFirstChild("1", true), "Frame").Size.X.Offset):toBe(200)
		expect(node:FindFirstChild("5", true) ~= nil):toBe(true)
		stop()
		runtime:dispose()
	end)
end
