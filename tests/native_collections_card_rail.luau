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

	scenario("resolves a card rail to one card with a peek on compact touch and to whole cards elsewhere", function()
		local distance = Compose.cell("near")
		local engine, runtime, UI, target, _, ctx = setup({
			userInputService = {},
			environment = { viewingDistance = distance },
		})
		local E, V2 = engine.types.Enum, engine.types.Vector2
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			E.PreferredInput.KeyboardAndMouse
		)
		local distant: ((Use?) -> boolean)? = nil
		local stop, node = Nodes.mount(runtime, function()
			distant = ctx.tenFoot()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(20),
				key = key,
				direction = "horizontal",
				itemSize = "cards",
				gap = 8,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(1000, 200))
		expect(Nodes.as(Nodes.as(node, "ScrollingFrame"):FindFirstChild("1", true), "Frame").Size.X.Offset):toBe(244)
		distance:set("ten-foot")
		expect(assert(distant)()):toBe(true)
		expect(Nodes.as(Nodes.as(node, "ScrollingFrame"):FindFirstChild("1", true), "Frame").Size.X.Offset):toBe(244)
		expect(Nodes.as(Nodes.as(node, "ScrollingFrame"):FindFirstChild("2", true), "Frame").Position.X.Offset):toBe(
			252
		)
		distance:set("near")
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			E.PreferredInput.Touch
		)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(400, 200))
		expect(Nodes.as(Nodes.as(node, "ScrollingFrame"):FindFirstChild("1", true), "Frame").Size.X.Offset):toBe(352)
		expect(Nodes.as(Nodes.as(node, "ScrollingFrame"):FindFirstChild("2", true), "Frame").Position.X.Offset):toBe(
			360
		)
		stop()
		runtime:dispose()
		expect((pcall(function()
			runtime.mount(function()
				local build: (FixtureCollectionProps.KeyedCollectionSpec<Record, number>, string?) -> ScrollingFrame =
					UI.VirtualList
				return Nodes.invoke(build, { from = {}, render = button, cards = { perView = 2 } })
			end, target)
		end))):toBe(false)
	end)

	scenario("withholds a table row's destructive actions from every route when rowDeletable refuses it", function()
		local engine, runtime, UI, target = setup()
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(3),
				key = key,
				itemSize = 20,
				deletable = true,
				rowDeletable = function(item)
					return item.id ~= 1
				end,
				onDelete = function() end,
				columns = {
					{ id = "label", label = "Label", width = 100 },
				},
				rowActions = function(): FixtureCollectionProps.RowActionsOptions?
					return {
						trailing = {
							typed<<FixtureCollectionTypes.RowAction>>({
								id = "delete",
								label = "Delete",
								role = "destructive",
							}),
							typed<<FixtureCollectionTypes.RowAction>>({ id = "flag", label = "Flag" }),
						},
					}
				end,
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(300, 100)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		local first, second =
			Nodes.as(body:FindFirstChild("1", true), "Frame"), Nodes.as(body:FindFirstChild("2", true), "Frame")
		for _, row in { first, second } do
			local detector = assert(
				Nodes.as(row:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
			)
			Nodes.fire(detector.DragStart, engine.types.Vector2.new(250, 20))
			Nodes.fire(detector.DragContinue, engine.types.Vector2.new(200, 20))
			Nodes.fire(detector.DragEnd)
		end
		expect((Nodes.as(first:FindFirstChild("trailing", true), "Frame"):FindFirstChild("delete"))):toBeNil()
		expect(Nodes.as(first:FindFirstChild("trailing", true), "Frame"):FindFirstChild("flag") ~= nil):toBe(true)
		expect(Nodes.as(second:FindFirstChild("trailing", true), "Frame"):FindFirstChild("delete") ~= nil):toBe(true)
		stop()
		runtime:dispose()
	end)

	scenario("a bare modifier press does not flip a touch table to its pointer layout; a real key does", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local E = engine.types.Enum
		local input = assert(ctx.config.userInputService)
		local pressed = {}
		engine.environment.fakeOn(VerifyRoblox.assertInstance(input), "GetKeysPressed", function()
			return pressed
		end)
		engine.environment.fakeOn(VerifyRoblox.assertInstance(input), "GetMouseButtonsPressed", function()
			return {}
		end)
		engine.environment.poke(input, "PreferredInput", E.PreferredInput.Touch)
		engine.environment.poke(input, "TouchEnabled", true)
		engine.environment.poke(input, "MouseEnabled", true)
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(3),
				key = key,
				deletable = true,
				onDelete = function() end,
				columns = {
					{ id = "label", label = "Label", width = 100 },
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local function shown()
			return node:FindFirstChild("Toolbar") ~= nil
		end
		expect((shown())):toBe(true)
		for _, modifier in { E.KeyCode.LeftSuper, E.KeyCode.LeftControl, E.KeyCode.LeftShift } do
			pressed = { { KeyCode = modifier } }
			Nodes.fire(input.InputBegan, { UserInputType = E.UserInputType.Keyboard, KeyCode = modifier })
			engine.environment.poke(
				VerifyRoblox.assertInstance(input),
				"PreferredInput",
				E.PreferredInput.KeyboardAndMouse
			)
			expect((shown())):toBe(true)
			pressed = {}
			engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", E.PreferredInput.Touch)
		end
		pressed = { { KeyCode = E.KeyCode.LeftSuper } }
		engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", E.PreferredInput.KeyboardAndMouse)
		expect((shown())):toBe(true)
		pressed = { { KeyCode = E.KeyCode.LeftSuper }, { KeyCode = E.KeyCode.C } }
		Nodes.fire(input.InputBegan, { UserInputType = E.UserInputType.Keyboard, KeyCode = E.KeyCode.C })
		expect((shown())):toBe(false)
		pressed = {}
		engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", E.PreferredInput.Touch)
		expect((shown())):toBe(true)
		pressed = { { KeyCode = E.KeyCode.A } }
		engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", E.PreferredInput.KeyboardAndMouse)
		expect((shown())):toBe(false)
		pressed = {}
		engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", E.PreferredInput.Touch)
		pressed = { { KeyCode = E.KeyCode.LeftShift } }
		engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", E.PreferredInput.KeyboardAndMouse)
		expect((shown())):toBe(true)
		pressed = {}
		Nodes.fire(input.InputChanged, { UserInputType = E.UserInputType.MouseMovement })
		expect((shown())):toBe(false)
		stop()
		runtime:dispose()
	end)

	scenario("keeps a gap under its Edit toolbar and paints the header band across the persistent scrollbar", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local E = engine.types.Enum
		local input = assert(ctx.config.userInputService)
		engine.environment.poke(input, "PreferredInput", E.PreferredInput.Touch)
		engine.environment.poke(input, "MouseEnabled", false)
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(3),
				key = key,
				reorderable = true,
				onReorder = function() end,
				columns = {
					{ id = "label", label = "Label" },
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node:FindFirstChild("Body")),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(347, 240)
		)
		local toolbar, header, band =
			Nodes.as(node:FindFirstChild("Toolbar"), "Frame"),
			Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame"),
			Nodes.as(node:FindFirstChild("HeaderBand"), "Frame")
		expect(header.Position.Y.Offset - toolbar.Size.Y.Offset):toBe(8)
		expect(band.Position.Y.Offset):toBe(header.Position.Y.Offset)
		expect(band.Size.X.Scale):toBe(1)
		expect(band.Size.X.Offset):toBe(0)
		stop()
		runtime:dispose()
	end)

	scenario("holds a custom cell's content in the themed inset a text value uses", function()
		local engine, runtime, UI, target = setup()
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(1),
				key = key,
				columns = {
					{ id = "label", label = "Label" },
					{
						id = "mark",
						label = "Mark",
						width = 120,
						render = function(): GuiObject
							return (Facet.host(runtime).Frame)({ Name = "Mark" })
						end,
					},
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node:FindFirstChild("Body")),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(300, 200)
		)
		local mark = Nodes.as(node:FindFirstChild("Mark", true), "Frame")
		expect(Nodes.as(mark.Parent, "Frame").Name):toBe("Inset")
		expect((Nodes.as(mark.Parent, "Frame"):HasTag("facet-tablecellinset"))):toBe(true)
		expect((Nodes.as(Nodes.as(mark.Parent, "Frame").Parent, "Frame"):HasTag("facet-tablecell"))):toBe(true)
		stop()
		runtime:dispose()
	end)

	scenario(
		"sizes table rows by viewing distance: dense pointer, two-line touch, one large line at ten feet",
		function()
			local engine, runtime, UI, target, gui, ctx = setup({ userInputService = {} })
			local E = engine.types.Enum
			local input = assert(ctx.config.userInputService)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", E.PreferredInput.Gamepad)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "MouseEnabled", false)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", false)
			engine.environment.poke(VerifyRoblox.assertInstance(gui), "ViewportDisplaySize", E.DisplaySize.Large)
			local stop, node = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
					from = records(3),
					key = key,
					columns = {
						{ id = "label", label = "Label", width = 100 },
					},
				}
				return UI.Table(tableSpec)
			end, target, "Frame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node:FindFirstChild("Body")),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(300, 400)
			)
			local function height()
				return Nodes.as(node:FindFirstChild("1", true), "Frame").Size.Y.Offset
			end
			local function wraps()
				return Nodes.as(
					Nodes.as(node:FindFirstChild("1", true), "Frame"):FindFirstChild("Value", true),
					"TextLabel"
				).TextWrapped
			end
			for _, label in node:GetDescendants() do
				if label.Name == "LongestWord" then
					engine.environment.poke(VerifyRoblox.assertInstance(label), "TextFits", true)
				end
			end
			expect((height())):toBe(84)
			expect((wraps())):toBe(false)
			engine.environment.poke(VerifyRoblox.assertInstance(gui), "ViewportDisplaySize", E.DisplaySize.Medium)
			expect((height())):toBe(44)
			engine.environment.poke(input, "PreferredInput", E.PreferredInput.Touch)
			engine.environment.poke(input, "TouchEnabled", true)
			for _, label in node:GetDescendants() do
				if label.Name == "LongestWord" then
					engine.environment.poke(VerifyRoblox.assertInstance(label), "TextFits", true)
				end
			end
			expect((height())):toBe(60)
			expect((wraps())):toBe(true)
			engine.environment.poke(
				VerifyRoblox.assertInstance(input),
				"PreferredInput",
				E.PreferredInput.KeyboardAndMouse
			)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "MouseEnabled", true)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", false)
			expect((height())):toBe(44)
			expect((wraps())):toBe(false)
			stop()
			runtime:dispose()
		end
	)

	scenario("marks each row's selection in the leading gutter while a selectable table is editing", function()
		local engine, runtime, UI, target = setup()
		local editing, selection = Compose.cell(false), Compose.cell({ [2] = true })
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(3),
				key = key,
				editing = editing,
				selection = selection,
				selectionMode = "multiple",
				columns = {
					{ id = "label", label = "Label", width = 100 },
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node:FindFirstChild("Body")),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(300, 400)
		)
		local function mark(row: number)
			return Nodes.as(
				Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame"):FindFirstChild(tostring(row), true),
				"Frame"
			):FindFirstChild("SelectMark", true)
		end
		expect(mark(1) == nil or Nodes.as(mark(1), "GuiObject").Visible == false):toBe(true)
		editing:set(true)
		expect(Nodes.as(mark(1), "Frame").Visible):toBe(true)
		expect((Nodes.as(mark(1), "Frame"):HasTag("facet-radio-mark"))):toBe(true)
		expect(Nodes.as(mark(1), "Frame").Selectable):toBe(false)
		expect(Nodes.as(assert(Nodes.as(mark(1), "Frame"):FindFirstChild("Check")), "ImageLabel").Visible):toBe(false)
		expect(Nodes.as(assert(Nodes.as(mark(2), "Frame"):FindFirstChild("Check")), "ImageLabel").Visible):toBe(true)
		expect(Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame").Position.X.Offset):toBe(44)
		selection:set({ [1] = true })
		expect(Nodes.as(assert(Nodes.as(mark(1), "Frame"):FindFirstChild("Check")), "ImageLabel").Visible):toBe(true)
		expect(Nodes.as(assert(Nodes.as(mark(2), "Frame"):FindFirstChild("Check")), "ImageLabel").Visible):toBe(false)
		editing:set(false)
		expect(mark(1)):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("resizes and sorts a column from the keyboard or pad and releases the grip to its heading", function()
		local engine, runtime, UI, target, gui = setup()
		local sort, widths = Compose.cell<<FixtureCollectionTypes.Sort?>>(nil), Compose.cell({})
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(3),
				key = key,
				sort = sort,
				widths = widths,
				columns = {
					{ id = "label", label = "Name", width = 100, minWidth = 60 },
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local column =
			Nodes.as(Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame"):FindFirstChild("label"), "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(column), "AbsoluteSize", engine.types.Vector2.new(100, 40))
		local heading, grip =
			Nodes.as(column:FindFirstChild("Sort"), "TextButton"),
			Nodes.as(column:FindFirstChild("Resize"), "TextButton")
		local function press(name: string)
			for _, context in target:GetChildren() do
				if context.Name == "Facet" .. name and Nodes.as(context, "InputContext").Enabled then
					Nodes.fire(Nodes.as(context:FindFirstChild(name), "InputAction").Pressed)
					return true
				end
			end
			return false
		end
		Nodes.fire(heading.SelectionGained)
		expect((press("NarrowColumnKey"))):toBe(true)
		expect(widths:peek().label):toBe(92)
		Nodes.fire(heading.SelectionLost)
		Nodes.fire(grip.SelectionGained)
		expect((press("WidenColumnKey"))):toBe(true)
		expect(widths:peek().label):toBe(100)
		expect((press("SortColumn"))):toBe(true)
		expect((sort:peek())):toEqual({ column = "label", direction = "ascending" })
		gui.SelectedObject = grip
		expect((press("ReleaseColumn"))):toBe(true)
		expect(gui.SelectedObject):toBe(heading)
		stop()
		runtime:dispose()
	end)
end
