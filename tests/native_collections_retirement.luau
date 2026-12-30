--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Use = FixtureComposeTypes.Use
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records

	describe("collection retirement", function()
		it("removes a painted deleted row when surviving rows need no replacement paint", {
			id = "native_collections::collection retirement::removes a painted deleted row when surviving rows need no replacement paint",
			run = function()
				type Row = { id: string, title: string }
				for _, kind in { "list", "grid", "table" } do
					local engine, runtime, UI, target = setup()
					local Host = Facet.host(runtime)
					local first: Row = { id = "A", title = "Alpha" }
					local second: Row = { id = "B", title = "Beta" }
					local rows = Compose.cell({ first, second })
					local stop, mountedRoot = Nodes.mount(runtime, function(): GuiObject
						local spec: FixtureCollectionProps.KeyedCollectionSpec<Row, string> = {
							from = rows,
							key = "id",
							mode = "all",
							itemSize = 44,
							render = function(current: FixtureComposeTypes.ReadOnlyValue<Row>): GuiObject
								return Host.TextLabel "Caption" { Text = current:peek().title }
							end,
						}
						if kind == "table" then
							local tableSpec: FixtureCollectionProps.KeyedTableSpec<Row, string> = {
								from = rows,
								key = "id",
								mode = "all",
								columns = { { id = "name", label = "Name", render = spec.render } },
							}
							return UI.Table(tableSpec)
						end
						return if kind == "grid" then UI.VirtualGrid(spec) else UI.VirtualList(spec)
					end, target, "GuiObject")
					local root = Nodes.as(mountedRoot, "GuiObject")
					local V2 = engine.types.Vector2
					for _, node in root:GetDescendants() do
						if node:IsA("GuiObject") then
							local geometry = node
							engine.environment.poke(
								VerifyRoblox.assertInstance(geometry),
								"AbsoluteSize",
								V2.new(100, 44)
							)
							if node:IsA("TextLabel") then
								engine.environment.poke(
									VerifyRoblox.assertInstance(geometry),
									"TextBounds",
									V2.new(60, 20)
								)
							end
						end
					end
					for _ = 1, 4 do
						engine.heartbeat:Fire(1 / 60)
					end
					local items = assert(root:FindFirstChild("Items", true))
					local kept = Nodes.as(items:FindFirstChild("B"), "Frame")
					expect(items:FindFirstChild("A") ~= nil):toBe(true)
					expect((Nodes.as(assert(kept:FindFirstChild("Content")), "CanvasGroup")).GroupTransparency):toBe(0)
					rows:set({ second })
					for frame = 0, 12 do
						expect(`{kind} frame {frame} deleted A {items:FindFirstChild("A") ~= nil}`):toBe(
							`{kind} frame {frame} deleted A false`
						)
						expect(items:FindFirstChild("B")):toBe(kept)
						expect((Nodes.as(assert(kept:FindFirstChild("Content")), "CanvasGroup")).GroupTransparency):toBe(
							0
						)
						engine.heartbeat:Fire(1 / 60)
					end
					stop()
					runtime:dispose()
				end
			end,
		})
	end)

	describe("collection retired content", function()
		it("rebinds a replaced row in place and keeps it reactive", {
			id = "native_collections::collection retired content::rebinds a replaced row in place and keeps it reactive",
			run = function()
				type Row = { id: string, title: string }
				for _, kind in { "list", "grid" } do
					local engine, runtime, UI, target = setup()
					local Host = Facet.host(runtime)
					local rows =
						Compose.cell<<{ Row }>>({ { id = "A", title = "Alpha" }, { id = "B", title = "Beta" } })
					local revision = Compose.cell(1)
					local stop, mountedRoot = Nodes.mount(runtime, function(): GuiObject
						local spec: FixtureCollectionProps.KeyedCollectionSpec<Row, string> = {
							from = rows,
							key = "id",
							mode = "all",
							itemSize = 44,
							render = function(current: FixtureComposeTypes.ReadOnlyValue<Row>): GuiObject
								return Host.TextLabel "Caption" {
									Text = function(use: FixtureComposeTypes.Use): string
										return `{use(current).title} {use(revision)}`
									end,
								}
							end,
						}
						return if kind == "grid" then UI.VirtualGrid(spec) else UI.VirtualList(spec)
					end, target, "ScrollingFrame")
					local root = Nodes.as(mountedRoot, "GuiObject")
					local V2 = engine.types.Vector2
					local function size()
						for _, node in root:GetDescendants() do
							if node:IsA("GuiObject") then
								local geometry = node
								engine.environment.poke(
									VerifyRoblox.assertInstance(geometry),
									"AbsoluteSize",
									V2.new(100, 44)
								)
								if node:IsA("TextLabel") then
									engine.environment.poke(
										VerifyRoblox.assertInstance(geometry),
										"TextBounds",
										V2.new(60, 20)
									)
								end
							end
						end
					end
					size()
					for _ = 1, 4 do
						engine.heartbeat:Fire(1 / 60)
					end
					local items = assert(root:FindFirstChild("Items", true))
					local slot = Nodes.as(items:FindFirstChild("A"), "Frame")
					local caption = Nodes.as(assert(slot:FindFirstChild("Caption", true)), "TextLabel")
					rows:set({ { id = "C", title = "Gamma" }, { id = "D", title = "Delta" } })
					revision:set(2)
					expect(caption.Text):toBe("Gamma 2")
					expect(slot.Name):toBe("C")
					for _ = 1, 12 do
						size()
						engine.heartbeat:Fire(1 / 60)
					end
					expect(items:FindFirstChild("A")):toBeNil()
					expect(items:FindFirstChild("C") ~= nil):toBe(true)
					stop()
					runtime:dispose()
				end
			end,
		})
	end)

	describe("collection cell paint readiness", function()
		for _, kind in { "list", "grid", "table" } do
			it(`keeps painted {kind} rows through filter Clear and late text`, {
				id = `native_collections::collection cell paint readiness::keeps painted {kind} rows through filter Clear and late text`,
				run = function()
					local engine, runtime, UI, target = setup()
					local Host = Facet.host(runtime)
					type Row = { id: string, title: string }
					local rows = Compose.cell<<{ Row }>>({ { id = "old", title = "Old" } })
					local stop, root = Nodes.mount(runtime, function()
						local props: FixtureCollectionProps.KeyedCollectionSpec<Row, string> = {
							from = rows,
							key = "id",
							mode = "all",
							render = function(current: FixtureComposeTypes.ReadOnlyValue<Row>)
								return Nodes.as(
									Host.TextLabel "Caption" {
										Text = function(use)
											return use(current).title
										end,
									},
									"GuiObject"
								)
							end,
						}
						if kind == "table" then
							local tableSpec: FixtureCollectionProps.KeyedTableSpec<Row, string> = {
								from = rows,
								key = "id",
								mode = "all",
								columns = { { id = "file", label = "File", render = props.render } },
							}
							return UI.Table(tableSpec)
						end
						return if kind == "grid" then UI.VirtualGrid(props) else UI.VirtualList(props)
					end, target, "GuiObject")
					local V2 = engine.types.Vector2
					local function layout(late: boolean)
						engine.environment.poke(VerifyRoblox.assertInstance(root), "AbsoluteSize", V2.new(390, 500))
						if root:IsA("ScrollingFrame") then
							engine.environment.poke(
								VerifyRoblox.assertInstance(root),
								"AbsoluteWindowSize",
								V2.new(390, 500)
							)
						end
						for _, node in root:GetDescendants() do
							if node:IsA("GuiObject") then
								local row = Nodes.as(node.Parent, "GuiObject")
								while row and not row:GetAttribute("FacetCollectionRow") do
									row = row.Parent
								end
								engine.environment.poke(
									VerifyRoblox.assertInstance(node),
									"AbsoluteSize",
									if late
											and node.Name == "Caption"
											and row ~= nil
											and Nodes.as(row.Parent, "Frame").Name == rows:peek()[1].id
										then V2.new(0, 44)
										else V2.new(100, 44)
								)
								if node:IsA("TextLabel") then
									engine.environment.poke(
										VerifyRoblox.assertInstance(node),
										"TextBounds",
										V2.new(60, 20)
									)
								end
							end
						end
					end
					local function painted(): number
						local count = 0
						for _, node in root:GetDescendants() do
							if node:GetAttribute("FacetCollectionRow") then
								local visible = not node:IsA("CanvasGroup") or node.GroupTransparency == 0
								if visible then
									local label = Nodes.as(node:FindFirstChild("Caption", true), "TextLabel")
									expect(`{label.Text} width {label.AbsoluteSize.X} bounds {label.TextBounds.X}`):toBe(
										`{label.Text} width 100 bounds 60`
									)
									count += 1
								end
							end
						end
						return count
					end
					layout(false)
					for _ = 1, 4 do
						engine.heartbeat:Fire(1 / 60)
					end
					expect(`painted {rows:peek()[1].id}: {painted()}`):toBe(`painted {rows:peek()[1].id}: 1`)
					for _, data in { { { id = "new", title = "New" } }, { { id = "old", title = "Old" } } } do
						rows:set(data)
						layout(true)
						for _ = 1, 4 do
							engine.heartbeat:Fire(1 / 60)
							for _, label in root:GetDescendants() do
								if label.Name == "Caption" then
									expect((Nodes.as(label, "TextLabel")).Text):toBe(data[1].title)
								end
							end
						end
						layout(false)
						for _ = 1, 4 do
							engine.heartbeat:Fire(1 / 60)
							expect(`painted {rows:peek()[1].id}: {painted()}`):toBe(`painted {rows:peek()[1].id}: 1`)
						end
					end
					rows:set({})
					engine.heartbeat:Fire(1 / 60)
					expect(painted()):toBe(0)
					stop()
					expect(#target:GetChildren()):toBe(0)
					runtime:dispose()
				end,
			})
		end
	end)

	describe("collection content boundary", function()
		local scenario = Cases.bdd(it, "native_collections::collection content boundary::")
		scenario("keeps a visible Close command in a desktop row menu without changing row data", function()
			local engine, runtime, UI, target = setup({ motionLevel = "none" })
			local Host = Facet.host(runtime)
			local actions = 0
			local stop, node = Nodes.mount(runtime, function()
				local spec: FixtureCollectionProps.RowActionsSpec = {
					content = Nodes.as(Host.Frame {}, "GuiObject"),
					trailing = {
						{
							id = "Delete",
							label = "Delete",
							onActivate = function()
								actions += 1
							end,
						},
					},
				}
				return UI.RowActions(spec)
			end, target, "Frame")
			Nodes.fire(
				Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton").TouchLongPress,
				{},
				engine.types.Enum.UserInputState.Begin
			)
			local command = Nodes.as(target:FindFirstChild("CloseCommand", true), "TextButton")
			expect(command ~= nil and command.Visible):toBe(true)
			expect(command:GetAttribute("label")):toBe("Close")
			Nodes.fire(command.Activated)
			expect(actions):toBe(0)
			expect(target:FindFirstChild("MenuPanel", true)):toBeNil()
			stop()
			runtime:dispose()
		end)

		scenario("does not open a row context menu from a touch hold behind a modal", function()
			local engine, runtime, UI, target, _, ctx = setup()
			local Host = Facet.host(runtime)
			local stop, node = Nodes.mount(runtime, function()
				local spec: FixtureCollectionProps.RowActionsSpec = {
					content = Nodes.as(Host.Frame {}, "GuiObject"),
					trailing = { { id = "Delete", label = "Delete", onActivate = function() end } },
				}
				return UI.RowActions(spec)
			end, target, "Frame")
			local modal = engine.new("Frame")
			modal.Parent = target
			ctx.modalScopes:set({ modal })
			Nodes.fire(
				Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton").TouchLongPress,
				{},
				engine.types.Enum.UserInputState.Begin
			)
			expect(target:FindFirstChild("MenuPanel", true)):toBeNil()
			ctx.modalScopes:set({})
			Nodes.fire(
				Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton").TouchLongPress,
				{},
				engine.types.Enum.UserInputState.Begin
			)
			expect(target:FindFirstChild("MenuPanel", true) ~= nil):toBe(true)
			stop()
			modal:Destroy()
			runtime:dispose()
		end)
		scenario("keeps nested row controls above the swipe grip and accepts its touch context gesture", function()
			local engine, runtime, UI, target = setup()
			local activated = 0
			local Host = Facet.host(runtime)
			local stop, node = Nodes.mount(runtime, function()
				local spec: FixtureCollectionProps.RowActionsSpec = {
					content = Nodes.as(
						Host.Frame {
							UI.Button "Details" {
								label = "Details",
								onActivate = function()
									activated += 1
								end,
							},
						},
						"GuiObject"
					),
					trailing = { { id = "Delete", label = "Delete", onActivate = function() end } },
				}
				return UI.RowActions(spec)
			end, target, "Frame")
			local grip, button =
				Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton"),
				Nodes.as(node:FindFirstChild("Details", true), "TextButton")
			expect(grip.ZIndex):toBeLessThan(button.ZIndex)
			Nodes.fire(button.Activated)
			expect(activated):toBe(1)
			Nodes.fire(grip.TouchLongPress, {}, engine.types.Enum.UserInputState.Begin)
			expect(target:FindFirstChild("MenuPanel", true) ~= nil):toBe(true)
			stop()
			runtime:dispose()
		end)

		scenario("clips oversized rendered content only when the cell policy requests it", function()
			local engine, runtime, UI, root = setup()
			local choice = Compose.cell<<"clip" | "visible">>("clip")
			local stop, grid = Nodes.mount(runtime, function()
				local gridSpec: FixtureCollectionProps.KeyedCollectionSpec<number, number> = {
					from = { 1, 2 },
					key = function(item)
						return item
					end,
					columns = 2,
					itemSize = 44,
					mode = "all",
					contentOverflow = choice,
					render = function(): GuiObject
						return Nodes.as(
							(UI.Button { label = "2W", Size = engine.types.UDim2.fromOffset(66, 66) }),
							"GuiObject"
						)
					end,
				}
				return UI.VirtualGrid(gridSpec)
			end, root, "ScrollingFrame")
			local cells = 0
			for _, node in grid:GetDescendants() do
				if node:GetAttribute("FacetCollectionRow") then
					cells += 1
					expect(Nodes.as(node, "CanvasGroup").ClipsDescendants):toBe(true)
				end
			end
			expect(cells):toBe(2)
			choice:set("visible")
			for _, node in grid:GetDescendants() do
				if node:GetAttribute("FacetCollectionRow") then
					expect(Nodes.as(node, "CanvasGroup").ClipsDescendants):toBe(false)
				end
			end
			stop()
			runtime:dispose()
		end)
		scenario("restores the grid initial offset after native canvas bounds arrive", function()
			local engine, runtime, UI, root = setup()
			local V2 = engine.types.Vector2
			local stop, grid = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, string> = {
					from = records(169),
					key = "id",
					columns = 13,
					itemSize = 46,
					mode = "all",
					CanvasPosition = V2.new(0, 200),
					render = function(): GuiObject
						return Nodes.as((UI.Button { label = "2W" }), "GuiObject")
					end,
				}
				return UI.VirtualGrid(listSpec)
			end, root, "ScrollingFrame")
			grid.CanvasPosition = V2.zero
			engine.environment.poke(VerifyRoblox.assertInstance(grid), "AbsoluteWindowSize", V2.new(624, 205))
			engine.environment.poke(VerifyRoblox.assertInstance(grid), "AbsoluteCanvasSize", V2.new(624, 598))
			expect(grid.CanvasPosition):toBe(V2.new(0, 200))
			stop()
			runtime:dispose()
		end)
	end)

	require("./lib/collection_reorder_regressions")(test, function()
		local engine, runtime, UI, target, gui, ctx = setup()
		return engine, runtime, UI, target, gui, ctx
	end, records)

	describe("Compose native collections", function()
		require("./native_collections_pickup_and_reorder")(verifyHarness)
		require("./native_collections_list_keys")(verifyHarness)
		require("./native_collections_card_lift")(verifyHarness)
		require("./native_collections_keyed_selection")(verifyHarness)
		require("./native_collections_card_rail")(verifyHarness)
		require("./native_collections_column_resize")(verifyHarness)
		require("./native_collections_rail_press")(verifyHarness)
		require("./native_collections_swipe_actions")(verifyHarness)
		require("./native_collections_move_detector")(verifyHarness)
		require("./native_collections_block_tables")(verifyHarness)
		require("./native_collections_row_action_labels")(verifyHarness)
		require("./native_collections_scroll_snapping")(verifyHarness)
		require("./native_collections_outline_paging")(verifyHarness)
	end)
end
