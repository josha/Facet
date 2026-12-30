--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	scenario("pages an outline through its visible children", function()
		local engine, runtime, UI, target, gui = setup()
		local kids = {}
		for index = 1, 10 do
			table.insert(kids, { id = 100 + index, label = `{100 + index}` })
		end
		local roots = { { id = 1, label = "1" }, { id = 2, label = "2" }, { id = 3, label = "3" } }
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedOutlineSpec<{ id: number, label: string }, number> = {
				from = roots,
				key = key,
				itemSize = 20,
				overscan = 0,
				expanded = Compose.cell({ [1] = true }),
				children = function(item)
					return if item.id == 1 then kids else nil
				end,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.Outline(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		local first = Nodes.as(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject"):FindFirstChild("Action", true),
			"TextButton"
		)
		gui.SelectedObject = first
		Nodes.fire(first.SelectionGained)
		local function press(name: string)
			Nodes.fire(
				Nodes.as(assert(target:FindFirstChild("Facet" .. name)):FindFirstChild(name), "InputAction").Pressed
			)
		end
		local function selected(): string
			return Nodes.as(assert(gui.SelectedObject), "TextButton").Text
		end
		press("CollectionPageDown")
		expect(selected()):toBe("104")
		press("CollectionPageDown")
		expect(selected()):toBe("108")
		press("CollectionPageDown")
		expect(selected()):toBe("3")
		press("CollectionPageUp")
		expect(selected()):toBe("108")
		stop()
		runtime:dispose()
	end)

	scenario("pages a grid within its column and reaches a short last row", function()
		local engine, runtime, UI, target, gui = setup()
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				columns = 3,
				itemSize = 20,
				overscan = 0,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualGrid(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(60, 60)
		)
		local third = Nodes.as(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("3", true), "GuiObject"):FindFirstChild("Action", true),
			"TextButton"
		)
		gui.SelectedObject = third
		Nodes.fire(third.SelectionGained)
		local function press(name: string)
			Nodes.fire(
				Nodes.as(assert(target:FindFirstChild("Facet" .. name)):FindFirstChild(name), "InputAction").Pressed
			)
		end
		local function selected(): string
			return Nodes.as(assert(gui.SelectedObject), "TextButton").Text
		end
		press("CollectionPageDown")
		expect(selected()):toBe("9")
		press("CollectionPageDown")
		expect(selected()):toBe("15")
		press("CollectionPageDown")
		expect(selected()):toBe("18")
		press("CollectionPageDown")
		expect(selected()):toBe("20")
		press("CollectionPageUp")
		expect(selected()):toBe("14")
		stop()
		runtime:dispose()
	end)
end
