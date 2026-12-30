--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local cells = require("./lib/cells")

	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Use = FixtureComposeTypes.Use
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	scenario("accepts a field name as the collection key", function()
		local engine, runtime, UI, target = setup()
		local source = Compose.cell({ { id = 7, label = "Seven" }, { id = 9, label = "Nine" } })
		local keys: { string } = {}
		local stopList, list = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, string> = {
				from = source,
				key = "id",
				itemSize = 20,
				render = function(current, _placement, rowKey): GuiObject
					table.insert(keys, rowKey:peek())
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(list),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		expect(list:FindFirstChild("7", true) ~= nil):toBe(true)
		expect(keys[1]):toBe("7")
		stopList()
		local stopTable, tableNode = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, label: string }, string> = {
				from = source,
				key = "id",
				columns = {
					{
						id = "label",
						label = "Name",
						render = function(current): GuiObject
							return button(UI, current)
						end,
					},
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(tableNode:FindFirstChild("Body")),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		expect(
			Nodes.as(Nodes.as(tableNode, "GuiObject"):FindFirstChild("Body"), "GuiObject"):FindFirstChild("9", true)
				~= nil
		):toBe(true)
		stopTable()
		local ok, message = pcall(function()
			local stopBad = runtime.mount(function()
				local build: (FixtureCollectionProps.KeyedCollectionSpec<Record, number>, string?) -> ScrollingFrame =
					UI.VirtualList
				return Nodes.invoke(build, {
					from = source,
					key = 3,
					render = function(current): GuiObject
						return button(UI, current)
					end,
				})
			end, target)
			stopBad()
		end)
		expect(ok):toBe(false)
		expect(string.find(tostring(message), "key must be a function or a field name", 1, true) ~= nil):toBe(true)
		runtime:dispose()
	end)

	scenario("defers initial offscreen focus until native geometry and suppresses navigation while editing", function()
		local engine, runtime, UI, target, gui = setup()
		local focus: FixtureCollectionTypes.FocusControls<number> = {}
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(100),
				key = key,
				itemSize = 20,
				overscan = 0,
				focus = focus,
				initialFocus = 50,
				disabled = function(item)
					return item.id == 51
				end,
				render = function(current): GuiObject
					return Facet.host(runtime).TextBox({
						Text = function(use: Use)
							return use(current).label
						end,
						Selectable = true,
					}, "Editor")
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		expect(gui.SelectedObject):toBeNil()
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		expect(Nodes.as(assert(gui.SelectedObject), "TextBox").Text):toBe("50")
		local down = Nodes.as(
			assert(target:FindFirstChild("FacetCollectionDown")):FindFirstChild("CollectionDown"),
			"InputAction"
		)
		local focusedBox = Nodes.as(assert(gui.SelectedObject), "TextBox")
		focusedBox:CaptureFocus()
		Nodes.fire(down.Pressed)
		expect((assert(focus.current):peek())):toBe(50)
		focusedBox:ReleaseFocus()
		Nodes.fire(down.Pressed)
		expect((assert(focus.current):peek())):toBe(52)
		expect(Nodes.as(assert(gui.SelectedObject), "TextBox").Text):toBe("52")
		stop()
		runtime:dispose()
	end)

	scenario("wraps arrow and D-pad focus at both ends when wrapFocus is set", function()
		for _, wrap in { true, false } do
			local engine, runtime, UI, target, gui = setup()
			local focus: FixtureCollectionTypes.FocusControls<number> = {}
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = records(5),
					key = key,
					itemSize = 20,
					focus = focus,
					wrapFocus = wrap,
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
			assert(focus.focus)(5)
			expect(Nodes.as(assert(gui.SelectedObject), "TextButton").Text):toBe("5")
			Nodes.fire(
				Nodes.as(
					assert(target:FindFirstChild("FacetCollectionDown")):FindFirstChild("CollectionDown"),
					"InputAction"
				).Pressed
			)
			expect((assert(focus.current):peek())):toBe(if wrap then 1 else 5)
			assert(focus.focus)(1)
			Nodes.fire(
				Nodes.as(
					assert(target:FindFirstChild("FacetCollectionUp")):FindFirstChild("CollectionUp"),
					"InputAction"
				).Pressed
			)
			expect((assert(focus.current):peek())):toBe(if wrap then 5 else 1)
			Nodes.fire(
				Nodes.as(
					assert(target:FindFirstChild("FacetCollectionRight")):FindFirstChild("CollectionRight"),
					"InputAction"
				).Pressed
			)
			expect((assert(focus.current):peek())):toBe(if wrap then 5 else 1)
			stop()
			runtime:dispose()
		end
	end)

	scenario("uses measured extents and column placements for both scroll directions", function()
		for _, direction in typed<<{ "horizontal" | "vertical" }>>({ "vertical", "horizontal" }) do
			local engine, runtime, UI, target = setup()
			local measured, columns, gap = Compose.cell({ [1] = 60 }), Compose.cell(2), Compose.cell(5)
			local controls: FixtureComposeTypes.OrderedCollectionControls<number>, status = {}, cells.collectionStatus()
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = records(10),
					key = key,
					columns = columns,
					direction = direction,
					measured = measured,
					itemSize = 20,
					gap = gap,
					crossGap = 10,
					overscan = 0,
					status = status,
					controls = controls,
					render = function(current): GuiObject
						return button(UI, current)
					end,
				}
				return UI.VirtualGrid(listSpec)
			end, target, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(200, 100)
			)
			expect(assert(controls.placementOf)(3).offset):toBe(65)
			expect(status:peek().extent):toBe(160)
			measured:set({ [1] = 40 })
			expect(assert(controls.placementOf)(3).offset):toBe(45)
			columns:set(1)
			expect(assert(controls.placementOf)(2).offset):toBe(45)
			local second = Nodes.as(node:FindFirstChild("2", true), "Frame")
			expect(if direction == "horizontal" then second.Position.X.Offset else second.Position.Y.Offset):toBe(45)
			gap:set(9)
			expect(assert(controls.placementOf)(2).offset):toBe(49)
			expect((node:FindFirstChild("2", true))):toBe(second)
			stop()
			runtime:dispose()
		end
	end)

	scenario("observes automatic row sizes without overwriting content geometry", function()
		local engine, runtime, UI, target = setup()
		local status = cells.collectionStatus()
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(5),
				key = key,
				itemSize = 20,
				measure = true,
				status = status,
				render = function(): GuiObject
					return (Facet.host(runtime).Frame)({
						AutomaticSize = engine.types.Enum.AutomaticSize.Y,
						Size = engine.types.UDim2.new(1, 0, 0, 0),
					}, "Measured")
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		local content = Nodes.as(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
				:FindFirstChild("Measured", true),
			"Frame"
		)
		engine.environment.poke(VerifyRoblox.assertInstance(content), "AbsoluteSize", engine.types.Vector2.new(200, 60))
		expect(status:peek().extent):toBe(140)
		expect(content.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
		expect(content.Size.Y.Offset):toBe(0)
		stop()
		runtime:dispose()
	end)

	scenario("measures original content through action and selection wrappers", function()
		local engine, runtime, UI, target = setup()
		local status = Compose.cell(typed<<Compose.OrderedCollectionStatus>>({
			mode = "windowed",
			direction = "vertical",
			total = 0,
			retained = 0,
			first = 0,
			last = 0,
			firstRow = 0,
			lastRow = 0,
			rowCount = 0,
			extent = 0,
			following = false,
			measured = 0,
		}))
		local stop, node = Nodes.mount(runtime, function()
			local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
				from = records(5),
				key = key,
				itemSize = 20,
				measure = true,
				selectionMode = "multiple",
				editing = true,
				rowActions = function(): FixtureCollectionProps.RowActionsOptions
					return { trailing = { { id = "open", label = "Open", onActivate = function() end } } }
				end,
				status = status,
				render = function(): GuiObject
					return Facet.host(runtime).Frame({
						AutomaticSize = engine.types.Enum.AutomaticSize.Y,
						Size = engine.types.UDim2.new(1, 0, 0, 0),
					}, "Measured")
				end,
			}
			return UI.VirtualList(props)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		local content = Nodes.as(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
				:FindFirstChild("Measured", true),
			"Frame"
		)
		engine.environment.poke(VerifyRoblox.assertInstance(content), "AbsoluteSize", engine.types.Vector2.new(200, 60))
		expect(status:peek().extent):toBe(140)
		expect(content.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
		expect(content.Size.Y.Offset):toBe(0)
		stop()
		runtime:dispose()
	end)

	scenario("measures a row at its unscaled size while a lift scale grows it", function()
		local engine, runtime, UI, target = setup()
		local status = cells.collectionStatus()
		local lift = Compose.cell(1)
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(5),
				key = key,
				itemSize = 20,
				measure = true,
				status = status,
				render = function(): GuiObject
					return (Facet.host(runtime).Frame)({
						AutomaticSize = engine.types.Enum.AutomaticSize.Y,
						Size = engine.types.UDim2.new(1, 0, 0, 0),
						Facet.host(runtime).UIScale({
							Name = "Lift",
							Scale = lift,
						}),
					}, "Measured")
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		local slot = Nodes.as(node:FindFirstChild("1", true), "Frame")
		local content = assert(slot:FindFirstChild("Measured", true))
		engine.environment.poke(VerifyRoblox.assertInstance(content), "AbsoluteSize", engine.types.Vector2.new(200, 60))
		engine.environment.poke(VerifyRoblox.assertInstance(slot), "AbsoluteSize", engine.types.Vector2.new(200, 60))
		expect(status:peek().extent):toBe(140)
		lift:set(1.5)
		engine.environment.poke(VerifyRoblox.assertInstance(content), "AbsoluteSize", engine.types.Vector2.new(300, 90))
		expect(status:peek().extent):toBe(140)
		expect(slot.Size.Y.Offset):toBe(60)
		engine.environment.poke(
			VerifyRoblox.assertInstance(content),
			"AbsoluteSize",
			engine.types.Vector2.new(300, 90.6)
		)
		expect(slot.Size.Y.Offset):toBe(60)
		engine.environment.poke(
			VerifyRoblox.assertInstance(content),
			"AbsoluteSize",
			engine.types.Vector2.new(300, 135)
		)
		expect(slot.Size.Y.Offset):toBe(90)
		expect(status:peek().extent):toBe(170)
		engine.environment.poke(VerifyRoblox.assertInstance(content), "AbsoluteSize", engine.types.Vector2.new(300, 90))
		expect(slot.Size.Y.Offset):toBe(60)
		engine.environment.poke(VerifyRoblox.assertInstance(slot), "AbsoluteSize", engine.types.Vector2.new(200, 60))
		expect(status:peek().extent):toBe(140)
		lift:set(1)
		engine.environment.poke(VerifyRoblox.assertInstance(content), "AbsoluteSize", engine.types.Vector2.new(200, 60))
		expect(slot.Size.Y.Offset):toBe(60)
		expect(status:peek().extent):toBe(140)
		stop()
		runtime:dispose()
	end)
end
