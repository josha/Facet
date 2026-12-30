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
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local FixtureEngineTypes = require("../src/ui/engine_types")
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button
	local scenario = Cases.bdd(it, "native_collections::container presentation and shared cells::")

	scenario("reflows minimum-width tiles as the viewport and bound size change", function()
		local engine, runtime, UI, target = setup()
		local controls: Compose.OrderedCollectionControls<number> = {}
		local minimum = Compose.cell(150)
		local stop, grid = Nodes.mount(runtime, function()
			local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
				from = records(10),
				key = key,
				minColumnWidth = minimum,
				gap = 10,
				itemSize = 80,
				controls = controls,
				render = function(): GuiObject
					return Facet.host(runtime).Frame({})
				end,
			}
			return UI.VirtualGrid(props)
		end, target, "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(grid), "AbsoluteSize", engine.types.Vector2.new(500, 300))
		engine.environment.poke(
			VerifyRoblox.assertInstance(grid),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(500, 300)
		)
		expect(assert(controls.placementOf)(3).offset):toBe(0)
		expect(assert(controls.placementOf)(4).offset > 0):toBe(true)
		engine.environment.poke(VerifyRoblox.assertInstance(grid), "AbsoluteSize", engine.types.Vector2.new(320, 300))
		engine.environment.poke(
			VerifyRoblox.assertInstance(grid),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(320, 300)
		)
		expect(assert(controls.placementOf)(3).offset > 0):toBe(true)
		expect(assert(controls.placementOf)(2).offset):toBe(0)
		minimum:set(240)
		expect(assert(controls.placementOf)(2).offset > 0):toBe(true)
		minimum:set(150)
		expect(assert(controls.placementOf)(2).offset):toBe(0)
		stop()
	end)

	scenario("hug sizes an all-rows grid to its rows, so it lays out in a panel without measuring", function()
		local engine, runtime, UI, target = setup()
		local D2, V2 = engine.types.UDim2, engine.types.Vector2
		local stop = runtime.mount(function()
			local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
				from = records(6),
				key = key,
				mode = "all",
				hug = true,
				minColumnWidth = 150,
				gap = 10,
				itemSize = 80,
				Name = "Hugged",
				render = function(): GuiObject
					return Facet.host(runtime).Frame({})
				end,
			}
			return UI.VirtualGrid(props)
		end, target)
		local grid = Nodes.as(target:FindFirstChild("Hugged", true), "ScrollingFrame")
		engine.environment.poke(grid, "AbsoluteSize", V2.new(500, 300))
		engine.environment.poke(grid, "AbsoluteWindowSize", V2.new(500, 300))
		local wide = grid.CanvasSize.Y.Offset
		expect(wide > 0):toBe(true)
		expect(grid.Size):toBe(D2.new(1, 0, 0, wide))
		engine.environment.poke(grid, "AbsoluteSize", V2.new(320, 300))
		engine.environment.poke(grid, "AbsoluteWindowSize", V2.new(320, 300))
		local narrow = grid.CanvasSize.Y.Offset
		expect(narrow > wide):toBe(true)
		expect(grid.Size):toBe(D2.new(1, 0, 0, narrow))
		stop()
	end)

	scenario("hug leaves no empty columns: a few peer items share the whole width", function()
		local engine, runtime, UI, target = setup()
		local V2 = engine.types.Vector2
		local stops = {}
		local function grid(hug: boolean): (number) -> FixtureComposeTypes.Placement
			local controls: FixtureComposeTypes.OrderedCollectionControls<number> = {}
			local name = if hug then "Fitted" else "Filled"
			local stop = runtime.mount(function()
				local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
					from = records(3),
					key = key,
					mode = "all",
					hug = hug,
					minColumnWidth = 150,
					itemSize = 80,
					controls = controls,
					Name = name,
					render = function(): GuiObject
						return Facet.host(runtime).Frame({})
					end,
				}
				return UI.VirtualGrid(props)
			end, target)
			table.insert(stops, assert(stop))
			local node = Nodes.as(target:FindFirstChild(name, true), "ScrollingFrame")
			engine.environment.poke(node, "AbsoluteSize", V2.new(800, 300))
			engine.environment.poke(node, "AbsoluteWindowSize", V2.new(800, 300))
			return assert(controls.placementOf)
		end
		local fitted, filled = grid(true), grid(false)
		expect(fitted(3).offset):toBe(0)
		expect(fitted(1).crossSize > 250):toBe(true)
		expect(filled(1).crossSize < 170):toBe(true)
		for _, stop in stops do
			stop()
		end
	end)

	scenario("minColumns keeps two even columns on a phone where minColumnWidth alone fits one", function()
		local engine, runtime, UI, target = setup()
		local V2 = engine.types.Vector2
		local stops = {}
		local function grid(name: string, width: number, least: number?)
			local controls: FixtureComposeTypes.OrderedCollectionControls<number> = {}
			local stop = runtime.mount(function()
				local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
					from = records(6),
					key = key,
					minColumnWidth = 180,
					minColumns = least,
					gap = 10,
					itemSize = 80,
					controls = controls,
					Name = name,
					render = function(): GuiObject
						return Facet.host(runtime).Frame({})
					end,
				}
				return UI.VirtualGrid(props)
			end, target)
			table.insert(stops, assert(stop))
			local node = Nodes.as(target:FindFirstChild(name, true), "ScrollingFrame")
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.new(width, 300))
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(width, 300))
			return assert(controls.placementOf)
		end
		local single, paired = grid("Single", 360, nil), grid("Paired", 360, 2)
		expect(single(2).offset > 0):toBe(true)
		expect(single(1).crossSize):toBe(350)
		expect(paired(2).offset):toBe(0)
		expect(paired(3).offset > 0):toBe(true)
		expect(paired(1).crossSize):toBe(170)
		expect(paired(2).crossSize):toBe(170)
		expect(paired(2).crossOffset):toBe(180)
		local wide, floored = grid("Wide", 800, nil), grid("Floored", 800, 2)
		for index = 1, 6 do
			expect(floored(index)):toEqual(wide(index))
		end
		expect(floored(4).offset):toBe(0)
		expect(floored(5).offset > 0):toBe(true)
		expect(floored(1).crossSize):toBe(190)
		for _, stop in stops do
			stop()
		end
	end)

	scenario("minColumns follows a bound count, and hug still makes no more columns than items", function()
		local engine, runtime, UI, target = setup()
		local V2 = engine.types.Vector2
		local stops = {}
		local function grid(name: string, count: number, hug: boolean, least: FixtureEngineTypes.ValueNumber)
			local controls: FixtureComposeTypes.OrderedCollectionControls<number> = {}
			local stop = runtime.mount(function()
				local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
					from = records(count),
					key = key,
					mode = "all",
					hug = hug,
					minColumnWidth = 180,
					minColumns = least,
					gap = 10,
					itemSize = 80,
					controls = controls,
					Name = name,
					render = function(): GuiObject
						return Facet.host(runtime).Frame({})
					end,
				}
				return UI.VirtualGrid(props)
			end, target)
			table.insert(stops, assert(stop))
			local node = Nodes.as(target:FindFirstChild(name, true), "ScrollingFrame")
			engine.environment.poke(node, "AbsoluteSize", V2.new(360, 300))
			engine.environment.poke(node, "AbsoluteWindowSize", V2.new(360, 300))
			return assert(controls.placementOf)
		end
		local least = Compose.cell(2)
		local bound = grid("Bound", 6, false, least)
		expect(bound(2).offset):toBe(0)
		expect(bound(3).offset > 0):toBe(true)
		least:set(3)
		expect(bound(3).offset):toBe(0)
		expect(bound(4).offset > 0):toBe(true)
		expect(bound(1).crossSize):toBe(110)
		least:set(1)
		expect(bound(2).offset > 0):toBe(true)
		expect(bound(1).crossSize):toBe(350)
		local alone, three = grid("Alone", 1, true, 2), grid("Three", 3, true, 2)
		expect(alone(1).crossSize):toBe(350)
		expect(three(2).offset):toBe(0)
		expect(three(3).offset > 0):toBe(true)
		expect(three(1).crossSize):toBe(170)
		for _, stop in stops do
			stop()
		end
	end)

	scenario("minColumns needs minColumnWidth, a positive whole number and no columns", function()
		local function refused(columns: number?, minColumnWidth: number?, least: number): boolean
			local _, runtime, UI, target = setup()
			local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
				from = records(3),
				key = key,
				mode = "all",
				columns = columns,
				minColumnWidth = minColumnWidth,
				minColumns = least,
				itemSize = 40,
				render = function(): GuiObject
					return Facet.host(runtime).Frame({})
				end,
			}
			local ok, problem = pcall(function()
				local stop = runtime.mount(function()
					return UI.VirtualGrid(props)
				end, target)
				stop()
			end)
			local message = tostring(problem)
			return not ok and string.find(message, "Facet minColumns needs minColumnWidth", 1, true) ~= nil
		end
		expect(refused(2, nil, 2)):toBe(true)
		expect(refused(2, 150, 2)):toBe(true)
		expect(refused(nil, nil, 2)):toBe(true)
		expect(refused(nil, 150, 0)):toBe(true)
		expect(refused(nil, 150, 1.5)):toBe(true)
		expect(refused(nil, 150, 2)):toBe(false)
	end)

	scenario("grid focus wraps by the columns that minColumnWidth and minColumns fit", function()
		local closers = {}
		local function grid(width: number, columns: number?, minimum: number?, least: number?)
			local engine, runtime, UI, target = setup()
			local focus: FixtureCollectionTypes.FocusControls<number> = {}
			local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
				from = records(6),
				key = key,
				columns = columns,
				minColumnWidth = minimum,
				minColumns = least,
				gap = 10,
				itemSize = 40,
				focus = focus,
				wrapFocus = true,
				Name = "Wrapped",
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			local stop = runtime.mount(function()
				return UI.VirtualGrid(props)
			end, target)
			engine.environment.poke(
				VerifyRoblox.assertInstance((target:FindFirstChild("Wrapped", true))),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(width, 300)
			)
			table.insert(closers, function()
				stop()
				runtime:dispose()
			end)
			return function(from: number, direction: string): number?
				assert(focus.focus)(from)
				local context = Nodes.as(target:FindFirstChild("FacetCollection" .. direction), "InputContext")
				Nodes.fire(Nodes.as(context:FindFirstChild("Collection" .. direction), "InputAction").Pressed)
				return assert(focus.current):peek()
			end
		end
		local fitted = grid(800, nil, 180, nil)
		expect(fitted(4, "Right")):toBe(1)
		expect(fitted(5, "Left")):toBe(6)
		expect(fitted(1, "Up")):toBe(5)
		expect(fitted(6, "Down")):toBe(2)
		local paired = grid(360, nil, 180, 2)
		expect(paired(2, "Right")):toBe(1)
		expect(paired(3, "Left")):toBe(4)
		expect(paired(1, "Up")):toBe(5)
		expect(paired(6, "Down")):toBe(2)
		local single = grid(360, nil, 180, nil)
		expect(single(2, "Right")):toBe(2)
		expect(single(6, "Down")):toBe(1)
		local fixed = grid(800, 3, nil, nil)
		expect(fixed(3, "Right")):toBe(1)
		expect(fixed(6, "Down")):toBe(3)
		for _, close in closers do
			close()
		end
	end)

	scenario("hug needs every row: a windowed collection rejects it", function()
		local _, runtime, UI, target = setup()
		local ok, problem = pcall(function()
			local stop = runtime.mount(function()
				local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
					from = records(3),
					key = key,
					hug = true,
					itemSize = 40,
					render = function(): GuiObject
						return Facet.host(runtime).Frame({})
					end,
				}
				return UI.VirtualList(props)
			end, target)
			stop()
		end)
		expect(ok):toBe(false)
		expect(string.find(tostring(problem), "hug needs mode", 1, true) ~= nil):toBe(true)
	end)

	scenario("keeps grid edit controls above full-width content and measures their height", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local E, V2, D2 = engine.types.Enum, engine.types.Vector2, engine.types.UDim2
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			E.PreferredInput.Touch
		)
		local editing = Compose.cell(true)
		local controls: Compose.OrderedCollectionControls<number> = {}
		local stop, grid = Nodes.mount(runtime, function()
			local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
				from = records(4),
				key = key,
				mode = "all",
				columns = 2,
				itemSize = 80,
				measure = true,
				controls = controls,
				editing = editing,
				selectionMode = "multiple",
				reorderable = true,
				onReorder = function() end,
				render = function(): GuiObject
					return Facet.host(runtime).Frame { Name = "Tile" }
				end,
			}
			return UI.VirtualGrid(props)
		end, target, "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(grid), "AbsoluteSize", V2.new(320, 300))
		engine.environment.poke(VerifyRoblox.assertInstance(grid), "AbsoluteWindowSize", V2.new(320, 300))
		local row = Nodes.as(grid:FindFirstChild("1", true), "Frame")
		local tile = Nodes.as(row:FindFirstChild("Tile", true), "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(tile), "AbsoluteSize", V2.new(160, 80))
		local cells = Nodes.as(row:FindFirstChild("Cells", true), "Frame")
		expect(cells.Position):toBe(D2.fromOffset(0, 44))
		expect(cells.Size):toBe(D2.new(1, 0, 1, -44))
		expect(assert(controls.placementOf)(1).size):toBe(124)
		local handle = Nodes.as(row:FindFirstChild("Move", true), "TextButton")
		expect(handle.Size):toBe(D2.fromOffset(44, 44))
		expect(assert(handle:FindFirstChildWhichIsA("UIDragDetector")).DragStyle):toBe(
			E.UIDragDetectorDragStyle.TranslatePlane
		)
		expect(Nodes.as(row:FindFirstChild("SelectMark", true), "Frame").Position):toBe(D2.fromOffset(22, 22))
		editing:set(false)
		expect(cells.Position):toBe(D2.fromOffset(0, 44))
		expect(cells.Size):toBe(D2.new(1, 0, 1, -44))
		expect(assert(controls.placementOf)(1).size):toBe(124)
		expect((row:FindFirstChild("Move", true))):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("shares one draft between two native fields without duplicate proposals", function()
		local _, runtime, UI, target = setup()
		local value, draft, commits = Compose.cell("Alpha"), Compose.cell<<FixtureCollectionTypes.CellDraft?>>(nil), 0
		local fields: { TextBox } = {}
		local stops: { () -> () } = {}
		for _ = 1, 2 do
			local stop, node = Nodes.mount(runtime, function()
				return UI.CellEditor {
					editor = "text",
					value = value,
					draft = draft,
					onChange = function(v: unknown)
						assert(type(v) == "string")
						commits += 1
						value:set(v)
					end,
				}
			end, target, "Frame")
			table.insert(stops, assert(stop))
			require("../src/ui/activation").edits(node)[1].onActivate()
			local field = assert(node:FindFirstChildWhichIsA("TextBox", true))
			assert(field ~= nil)
			fields[#fields + 1] = field
		end
		Nodes.fire(fields[1].Focused)
		fields[1].Text = "Shared"
		expect(fields[2].Text):toBe("Shared")
		expect((value:peek())):toBe("Alpha")
		Nodes.fire(fields[1].FocusLost, true)
		expect(commits):toBe(1)
		expect((value:peek())):toBe("Shared")
		expect((draft:peek())):toBe(nil)
		for _, stop in stops do
			stop()
		end
	end)
end
