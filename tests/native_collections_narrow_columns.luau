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
	local scenario =
		Cases.bdd(it, "native_collections::editable collections: reorderable and deletable on every input::")
	local editableWorld = require("./native_collections_editing_fixtures").editableWorld

	scenario("columns that cannot fit beside the edit controls scroll inside a pinned lane, never clip", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local V2 = engine.types.Vector2
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			engine.types.Enum.PreferredInput.Touch
		)
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(3),
				key = key,
				itemSize = 44,
				reorderable = true,
				deletable = true,
				onReorder = function() end,
				onDelete = function() end,
				columns = {
					{ id = "name", label = "Name", minWidth = 90 },
					{ id = "artist", label = "Artist", minWidth = 72 },
					{ id = "rating", label = "Rating", width = 144 },
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(359, 200))
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		local header = Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame")
		for _, label in node:GetDescendants() do
			if label.Name == "Undisclosed" then
				engine.environment.poke(VerifyRoblox.assertInstance(label), "TextFits", true)
			end
		end
		expect(header.Size.X.Offset):toBe(359)
		Nodes.fire(Nodes.as(node:FindFirstChild("Edit", true), "TextButton").Activated)
		expect(header.Size.X.Offset):toBe(271)
		expect(
			assert(Nodes.as(header:FindFirstChild("name"), "Frame"):FindFirstChildWhichIsA("UISizeConstraint")).MinSize.X
		):toBe(90)
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			engine.types.Enum.PreferredInput.KeyboardAndMouse
		)
		expect(header.Size.X.Offset):toBe(271)
		engine.environment.poke(
			VerifyRoblox.assertInstance(header:FindFirstChildWhichIsA("UIListLayout")),
			"AbsoluteContentSize",
			V2.new(306, 44)
		)
		expect(header.CanvasSize.X.Offset):toBe(306)
		expect(body.CanvasSize.X.Offset):toBe(306 + 88)
		local lane = Nodes.as(Nodes.as(body:FindFirstChild("1", true), "Frame"):FindFirstChild("Row", true), "Frame")
		local painted: Instance = assert(lane:FindFirstAncestorWhichIsA("Frame"))
		while not painted:HasTag("facet-tablerow") do
			painted = assert(painted.Parent)
		end
		expect(lane.Size.X.Offset):toBe(306)
		body.CanvasPosition = V2.new(35, 0)
		expect(header.CanvasPosition.X):toBe(35)
		expect(lane.Position.X.Offset):toBe(-35)
		expect(Nodes.as(painted, "Frame").Position.X.Offset):toBe(35)
		expect(Nodes.as(lane.Parent, "Frame").ClipsDescendants):toBe(true)
		stop()
		runtime:dispose()
	end)

	scenario("a touch cell wraps only at word boundaries and truncates when one word cannot fit", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			engine.types.Enum.PreferredInput.Touch
		)
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, name: string }, number> = {
				from = { { id = 1, name = "Neon Straightaway MMMM illlllll" } },
				key = key,
				columns = { { id = "name", label = "Name" } },
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(300, 200)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		local cell = Nodes.as(Nodes.as(body:FindFirstChild("1", true), "Frame"):FindFirstChild("name", true), "Frame")
		local value, word =
			Nodes.as(cell:FindFirstChild("Value"), "TextLabel"),
			Nodes.as(cell:FindFirstChild("LongestWord"), "TextLabel")
		expect(word.Text):toBe("Neon\nStraightaway\nMMMM\nilllllll")
		expect(word.TextWrapped):toBe(false)
		expect(word.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
		expect(value.TextTruncate):toBe(engine.types.Enum.TextTruncate.AtEnd)
		engine.environment.poke(VerifyRoblox.assertInstance(word), "TextFits", true)
		expect(value.TextWrapped):toBe(true)
		engine.environment.poke(VerifyRoblox.assertInstance(word), "TextFits", false)
		expect(value.TextWrapped):toBe(false)
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			engine.types.Enum.PreferredInput.KeyboardAndMouse
		)
		engine.environment.poke(VerifyRoblox.assertInstance(word), "TextFits", true)
		expect(value.TextWrapped):toBe(false)
		stop()
		runtime:dispose()
	end)

	scenario(
		"touch flexible columns keep their column minimum and scroll sideways instead of shrinking to nothing",
		function()
			local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
			local V2 = engine.types.Vector2
			engine.environment.poke(
				VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
				"PreferredInput",
				engine.types.Enum.PreferredInput.Touch
			)
			local columns: { FixtureCollectionTypes.TableColumn<Record, number> } = {}
			for index = 1, 6 do
				table.insert(columns, { id = `c{index}`, label = `Column {index}` })
			end
			local stop, node = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> =
					{ from = records(3), key = key, itemSize = 44, columns = columns }
				return UI.Table(tableSpec)
			end, target, "Frame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node:FindFirstChild("Body")),
				"AbsoluteWindowSize",
				V2.new(200, 200)
			)
			local header = Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame")
			for _, label in node:GetDescendants() do
				if label.Name == "Undisclosed" then
					engine.environment.poke(VerifyRoblox.assertInstance(label), "TextFits", true)
				end
			end
			expect(header.Size.X.Offset):toBe(200)
			engine.environment.poke(
				VerifyRoblox.assertInstance(header:FindFirstChildWhichIsA("UIListLayout")),
				"AbsoluteContentSize",
				V2.new(6 * 48, 44)
			)
			expect(header.CanvasSize.X.Offset):toBe(6 * 48)
			for index = 1, 6 do
				expect(
					assert(
						Nodes.as(header:FindFirstChild(`c{index}`), "Frame"):FindFirstChildWhichIsA("UISizeConstraint")
					).MinSize.X
				):toBe(48)
			end
			stop()
			runtime:dispose()
		end
	)

	scenario("the shoulder buttons move the selected rows by one slot", function()
		local w = editableWorld("Gamepad", { reorderable = true, selected = { [2] = true } }, false)
		w.pressed("MoveRowsLater")
		expect(w.reorders):toEqual({ { keys = { 2 }, slot = 2 } })
		w.pressed("MoveRowsEarlier")
		expect(w.reorders[2]):toEqual({ keys = { 2 }, slot = 0 })
		w.stop()
	end)

	scenario("a shoulder move in edit mode keeps the pad selection on the moved row", function()
		for _, list in { false, true } do
			local w = editableWorld("Gamepad", { reorderable = true, editing = Compose.cell(true) }, list)
			local hit = Nodes.as(w.row(2), "Frame"):FindFirstChild("RowHit", true) or w.row(2)
			local target = if Nodes.as(hit, "TextButton").Selectable
				then hit
				else hit:FindFirstChildWhichIsA("GuiButton", true)
			w.gui.SelectedObject = Nodes.as(target, "TextButton")
			w.pressed("MoveRowsLater")
			expect(#w.reorders):toBe(1)
			expect(w.gui.SelectedObject):toBe(target)
			w.stop()
		end
	end)
end
