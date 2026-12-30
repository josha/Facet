--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local pointerInput = require("./lib/pointer_input")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local key = require("./native_collections_fixtures").key

	describe("Table compact width", function()
		local scenario = Cases.bdd(it, "native_collections::Table compact width::")
		scenario("prepares shared column geometry before the first table paint", function()
			local engine, runtime, UI, target, _, ctx = setup()
			ctx.config.services.RunService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService")
			local stop, mounted = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: string, name: string }, string> = {
					from = { { id = "a", name = "Alpha" } },
					key = "id",
					columns = { { id = "name", label = "Name" } },
				}
				return UI.Table(tableSpec)
			end, target, "Frame")
			local node = Nodes.as(mounted, "Frame")
			local geometry = node
			engine.environment.poke(
				VerifyRoblox.assertInstance(geometry),
				"AbsoluteSize",
				engine.types.Vector2.new(300, 200)
			)
			local header = Nodes.as(assert(node:FindFirstChild("Header", true)), "ScrollingFrame")
			for _, child in node:GetDescendants() do
				if child:IsA("GuiObject") then
					local box = child
					engine.environment.poke(
						VerifyRoblox.assertInstance(box),
						"AbsoluteSize",
						engine.types.Vector2.new(100, 20)
					)
					if child:IsA("TextLabel") or child:IsA("TextButton") then
						engine.environment.poke(
							VerifyRoblox.assertInstance(box),
							"TextBounds",
							engine.types.Vector2.new(50, 16)
						)
					end
				end
			end
			engine.heartbeat:Fire(1 / 60)
			expect(node:FindFirstChild("FadePaint") ~= nil):toBe(true)
			local columns = header
			engine.environment.poke(
				VerifyRoblox.assertInstance(columns),
				"AbsoluteSize",
				engine.types.Vector2.new(200, 20)
			)
			engine.heartbeat:Fire(1 / 60)
			expect(node:FindFirstChild("FadePaint") ~= nil):toBe(true)
			for _ = 1, 8 do
				engine.heartbeat:Fire(1 / 60)
			end
			expect(node:FindFirstChild("FadePaint") == nil):toBe(true)
			stop()
			runtime:dispose()
			expect(engine.census().connections):toBe(0)
		end)
		scenario("keeps every column in a narrow table and paints the header band across its columns", function()
			local engine, runtime, UI, target = setup()
			local stop, node = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<
					{ id: number, name: string, artist: string, rating: number },
					number
				> =
					{
						from = { { id = 1, name = "Neon Straightaway", artist = "Chrome Coyote", rating = 4 } },
						key = key,
						reorderable = true,
						onReorder = function() end,
						columns = {
							{ id = "name", label = "Name", minWidth = 90 },
							{ id = "artist", label = "Artist", minWidth = 72 },
							{ id = "rating", label = "Rating", width = 144, resizable = false },
						},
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
			local row = Nodes.as(body:FindFirstChild("1", true), "Frame")
			for _, id in { "name", "artist", "rating" } do
				expect(Nodes.as(row:FindFirstChild(id, true), "Frame").Visible):toBe(true)
				expect(
					Nodes.as(Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame"):FindFirstChild(id), "Frame").Visible
				):toBe(true)
			end
			local band = Nodes.as(node:FindFirstChild("HeaderBand"), "Frame")
			local gutter = Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame").Position.X.Offset
			expect(band.Position.X.Offset):toBe(gutter)
			expect(band.Size):toBe(
				engine.types.UDim2.new(1, 0, 0, Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame").Size.Y.Offset)
			)
			expect((band:HasTag("facet-tablehead"))):toBe(true)
			expect(Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame").BackgroundTransparency):toBe(1)
			engine.environment.poke(
				VerifyRoblox.assertInstance(row:FindFirstChild("Undisclosed", true)),
				"TextFits",
				false
			)
			local more = Nodes.as(row:FindFirstChild("Details", true), "TextButton")
			expect(
				more:FindFirstChild("Title", true) == nil
					or not Nodes.as(more:FindFirstChild("Title", true), "GuiObject").Visible
			):toBe(true)
			expect(more:FindFirstChild("LeadingIcon", true) ~= nil):toBe(true)
			expect((more:GetAttribute("label"))):toBe("Show details")
			expect((more:HasTag("facet-appearance-utility"))):toBe(true)
			stop()
			runtime:dispose()
		end)
		scenario("widens the disclosure probe only for columns that give width to the disclosure", function()
			local engine, runtime, UI, target = setup()
			local stop, node = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, name: string, kind: string }, number> =
					{
						from = { { id = 1, name = "Environments", kind = "Material" } },
						key = key,
						columns = {
							{ id = "name", label = "File", minWidth = 90 },
							{ id = "kind", label = "Kind", width = 120 },
						},
					}
				return UI.Table(tableSpec)
			end, target, "Frame")
			local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(body),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(400, 200)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
			local row = Nodes.as(body:FindFirstChild("1", true), "Frame")
			local kindProbe = Nodes.as(
				Nodes.as(row:FindFirstChild("kind", true), "Frame"):FindFirstChild("Undisclosed", true),
				"TextLabel"
			)
			local nameProbe = Nodes.as(
				Nodes.as(row:FindFirstChild("name", true), "Frame"):FindFirstChild("Undisclosed", true),
				"TextLabel"
			)
			engine.environment.poke(VerifyRoblox.assertInstance(kindProbe), "TextFits", false)
			expect((row:FindFirstChild("Details", true)) ~= nil):toBe(true)
			expect(kindProbe.Size.X.Offset):toBe(0)
			expect(nameProbe.Size.X.Offset):toBe(48)
			stop()
			runtime:dispose()
		end)
	end)

	describe("Table under a scaled ancestor", function()
		local scenario = Cases.bdd(it, "native_collections::Table under a scaled ancestor::")
		scenario("sizes its header in layout units when a UIScale shrinks the rendered window", function()
			local engine, runtime, UI, target = setup()
			local stop, node = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, name: string }, number> = {
					from = { { id = 1, name = "Neon" } },
					key = key,
					columns = {
						{ id = "name", label = "Name" },
						{ id = "rating", label = "Rating", width = 144 },
					},
				}
				return UI.Table(tableSpec)
			end, target, "Frame")
			local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
			local unit = Nodes.as(node:FindFirstChild("LayoutUnit"), "Frame")
			expect(unit ~= nil):toBe(true)
			engine.environment.poke(
				VerifyRoblox.assertInstance(unit),
				"AbsoluteSize",
				engine.types.Vector2.new(0.8, 0.8)
			)
			engine.environment.poke(
				VerifyRoblox.assertInstance(body),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(800, 200)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
			for _, label in node:GetDescendants() do
				if label.Name == "Undisclosed" then
					engine.environment.poke(VerifyRoblox.assertInstance(label), "TextFits", true)
				end
			end
			expect(Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame").Size.X.Offset):toBe(1000)
			stop()
			runtime:dispose()
		end)
		scenario("matches the header to the body scroll window while no vertical scrollbar shows", function()
			local engine, runtime, UI, target = setup()
			local stop, mounted = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, name: string }, number> = {
					from = { { id = 1, name = "Neon" } },
					key = key,
					columns = {
						{ id = "name", label = "Name", width = 260 },
						{ id = "rating", label = "Rating", width = 140 },
					},
				}
				return UI.Table(tableSpec)
			end, target, "Frame")
			local node = Nodes.as(mounted, "Instance")
			type Probe = {
				ScrollBarThickness: number,
				AbsoluteSize: Vector2,
				AbsoluteWindowSize: Vector2,
				Parent: { AbsoluteSize: Vector2 },
			}
			local body = Nodes.as((assert(node:FindFirstChild("Body"))), "ScrollingFrame")
			local header = Nodes.as(assert(node:FindFirstChild("Header")), "GuiObject")
			body.ScrollBarThickness = 6
			engine.environment.poke(
				VerifyRoblox.assertInstance(body),
				"AbsoluteSize",
				engine.types.Vector2.new(180, 200)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(body), "AbsoluteWindowSize", body.AbsoluteSize)
			engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteSize)
			for _, label in node:GetDescendants() do
				if label.Name == "Undisclosed" then
					engine.environment.poke(VerifyRoblox.assertInstance(label), "TextFits", true)
				end
			end
			expect(header.Size.X.Offset):toBe(180)
			engine.environment.poke(
				VerifyRoblox.assertInstance(body),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(174, 200)
			)
			expect(header.Size.X.Offset):toBe(174)
			stop()
			runtime:dispose()
		end)
	end)

	describe("Table row tap", function()
		it("a tap on a swipeable reorderable row selects it with a band and never starts a move", {
			id = "native_collections::Table row tap::a tap on a swipeable reorderable row selects it with a band and never starts a move",
			run = function()
				local engine, runtime, UI, target = setup()
				local E = engine.types.Enum
				local selection = Compose.cell({})
				local rating = 0
				local stop, node = Nodes.mount(runtime, function()
					local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, name: string }, number> = {
						from = { { id = 1, name = "Neon" }, { id = 2, name = "Drift" } },
						key = key,
						selection = selection,
						selectionMode = "multiple",
						reorderable = true,
						onReorder = function() end,
						columns = {
							{ id = "name", label = "Name" },
							{
								id = "rating",
								label = "Rating",
								width = 100,
								render = function(): GuiObject
									return UI.Button "Star" {
										label = "*",
										onActivate = function()
											rating += 1
										end,
									}
								end,
							},
						},
						rowActions = function(): FixtureCollectionProps.RowActionsOptions?
							return {
								trailing = {
									typed<<FixtureCollectionTypes.RowAction>>({
										id = "remove",
										label = "Remove",
										onActivate = function() end,
									}),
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
					engine.types.Vector2.new(400, 200)
				)
				engine.environment.poke(
					VerifyRoblox.assertInstance(body.Parent),
					"AbsoluteSize",
					body.AbsoluteWindowSize
				)
				local function tap(rowKey: string, input: InputObject?)
					local rowNode =
						Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild(rowKey), "Frame")
					local grip = Nodes.as(rowNode:FindFirstChild("SwipeGrip", true), "TextButton")
					if input then
						Nodes.fire(grip.InputBegan, input)
					end
					local detector = assert(grip:FindFirstChildWhichIsA("UIDragDetector"))
					Nodes.fire(detector.DragStart, engine.types.Vector2.new(150, 20))
					Nodes.fire(detector.DragEnd)
					return rowNode
				end
				local mouse = pointerInput.object(
					engine,
					{ UserInputType = E.UserInputType.MouseButton1, UserInputState = E.UserInputState.Begin }
				)
				local first = tap("1", mouse)
				expect((selection:peek())):toEqual({ [1] = true })
				expect(rating):toBe(0)
				expect((node:FindFirstChild("DropFeedback", true))):toBeNil()
				expect((Nodes.as(first:FindFirstChild("Reorderable", true), "Frame"):HasTag("facet-selected"))):toBe(
					true
				)
				local second = tap("2", mouse)
				expect((selection:peek())):toEqual({ [2] = true })
				expect((Nodes.as(first:FindFirstChild("Reorderable", true), "Frame"):HasTag("facet-selected"))):toBe(
					false
				)
				expect((Nodes.as(second:FindFirstChild("Reorderable", true), "Frame"):HasTag("facet-selected"))):toBe(
					true
				)
				stop()
				runtime:dispose()
			end,
		})
	end)

	describe("Row actions under a reorder drag", function()
		local scenario = Cases.bdd(it, "native_collections::Row actions under a reorder drag::")
		scenario("keeps horizontal swipes separate from reorder and disables the grip with owned Edit", function()
			local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
			local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
			local stop, node = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, name: string }, number> = {
					from = { { id = 1, name = "Neon" }, { id = 2, name = "Drift" } },
					key = key,
					itemSize = 40,
					reorderable = true,
					onReorder = function() end,
					columns = { { id = "name", label = "Name" } },
					rowActions = function(): FixtureCollectionProps.RowActionsOptions
						return { trailing = { { id = "remove", label = "Remove" } } }
					end,
				}
				return UI.Table(tableSpec)
			end, target, "Frame")
			local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
			engine.environment.poke(VerifyRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(400, 200))
			engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
			local row = Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild("1"), "Frame")
			local grip = Nodes.as(row:FindFirstChild("SwipeGrip", true), "TextButton")
			engine.environment.poke(
				VerifyRoblox.assertInstance(Nodes.as(grip.Parent, "Frame").Parent),
				"AbsoluteSize",
				V2.new(400, 40)
			)
			engine.heartbeat:Fire(1)
			local press = pointerInput.object(
				engine,
				{ UserInputType = E.UserInputType.MouseButton1, Position = V3.new(100, 20, 0) }
			)
			nativeDrag.press(grip, press)
			local activation = require("../src/ui/activation")
			activation.drag(grip, "start", V2.new(100, 20))
			expect(activation.drag(grip, "move", V2.new(50, 22))):toBe(false)
			expect(node:FindFirstChild("DragImage", true)):toBeNil()
			nativeDrag.move(
				assert(ctx.config.userInputService),
				{ UserInputType = E.UserInputType.MouseMovement, Position = V3.new(50, 22, 0) }
			)
			expect(node:FindFirstChild("DragImage", true)):toBeNil()
			nativeDrag.finish(assert(ctx.config.userInputService), press)
			engine.environment.poke(
				VerifyRoblox.assertInstance(ctx.config.userInputService),
				"PreferredInput",
				E.PreferredInput.Touch
			)
			local edit = Nodes.as(node:FindFirstChild("Edit", true), "TextButton")
			Nodes.fire(edit.Activated)
			expect((row:FindFirstChild("SwipeGrip", true))):toBeNil()
			Nodes.fire(edit.Activated)
			expect(Nodes.as(row:FindFirstChild("SwipeGrip", true), "TextButton").Visible):toBe(true)
			stop()
			runtime:dispose()
		end)
		scenario("the drag image carries the row content without its open action tray", function()
			local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
			local E, V3 = engine.types.Enum, engine.types.Vector3
			local opened = Compose.cell<<("leading" | "trailing")?>>(nil)
			local stop, node = Nodes.mount(runtime, function()
				local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, name: string }, number> = {
					from = { { id = 1, name = "Neon" }, { id = 2, name = "Drift" }, { id = 3, name = "Apex" } },
					key = key,
					itemSize = 40,
					reorderable = true,
					onReorder = function() end,
					columns = { { id = "name", label = "Name" } },
					rowActions = function(_, rowKey): FixtureCollectionProps.RowActionsOptions?
						return {
							open = if rowKey == 1 then opened else nil,
							trailing = {
								typed<<FixtureCollectionTypes.RowAction>>({
									id = "remove",
									label = "Remove",
									onActivate = function() end,
								}),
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
				engine.types.Vector2.new(400, 200)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
			local rowNode = Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild("1"), "Frame")
			local grip = Nodes.as(rowNode:FindFirstChild("SwipeGrip", true), "TextButton")
			local content = Nodes.as(grip.Parent, "Frame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(content.Parent),
				"AbsoluteSize",
				engine.types.Vector2.new(400, 40)
			)
			engine.heartbeat:Fire(1)
			opened:set("trailing")
			engine.heartbeat:Fire(1)
			expect(Nodes.as(Nodes.as(content.Parent, "Frame"):FindFirstChild("trailing"), "Frame").Visible):toBe(true)
			expect(content.Position.X.Offset < 0):toBe(true)
			local press = pointerInput.object(
				engine,
				{ UserInputType = E.UserInputType.MouseButton1, Position = V3.new(100, 20, 0) }
			)
			local dismiss = Nodes.as(content:FindFirstChild("DismissTray"), "TextButton")
			expect(dismiss.Visible):toBe(true)
			nativeDrag.press(dismiss, press)
			expect((opened:peek())):toBeNil()
			local input = assert(ctx.config.userInputService)
			nativeDrag.move(input, { UserInputType = E.UserInputType.MouseMovement, Position = V3.new(100, 60, 0) })
			local image = Nodes.as(node:FindFirstChild("DragImage", true), "Frame")
			expect(image ~= nil):toBe(true)
			local ghost = Nodes.as(Nodes.as(image:FindFirstChild("SwipeGrip", true), "TextButton").Parent, "Frame")
			expect((Nodes.as(ghost.Parent, "Frame"):FindFirstChild("trailing"))):toBeNil()
			expect(ghost.Position.X.Offset):toBe(0)
			stop()
			runtime:dispose()
		end)
	end)
end
