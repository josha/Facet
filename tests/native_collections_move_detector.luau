--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	scenario("arms a move on a detector tap and commits it on the next tap", function()
		local engine, runtime, UI, target = setup()
		local source = Compose.cell(records(5))
		local requests = {}
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = source,
				key = key,
				itemSize = 20,
				reorderable = true,
				onReorder = function(keys: { number }, slot: number)
					table.insert(requests, { keys = keys, slot = slot })
				end,
				columns = {
					{ id = "label", label = "Label", width = 100 },
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		local handle =
			Nodes.as(Nodes.as(body:FindFirstChild("2", true), "Frame"):FindFirstChild("Move", true), "TextButton")
		local detector = assert(handle:FindFirstChildWhichIsA("UIDragDetector"))
		local reorderable = Nodes.as(handle.Parent, "Frame")
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(10, 30))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(10, 31))
		Nodes.fire(detector.DragEnd)
		Nodes.fire(handle.Activated, { UserInputType = engine.types.Enum.UserInputType.MouseButton1 })
		expect((reorderable:GetAttribute("FacetDragging"))):toBe(true)
		expect(#requests):toBe(0)
		for _, contextNode in target:GetChildren() do
			if contextNode.Name == "FacetReorderDown" and Nodes.as(contextNode, "InputContext").Enabled then
				Nodes.fire(Nodes.as(contextNode:FindFirstChild("ReorderDown"), "InputAction").Pressed)
			end
		end
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(10, 30))
		Nodes.fire(detector.DragEnd)
		Nodes.fire(handle.Activated, { UserInputType = engine.types.Enum.UserInputType.MouseButton1 })
		expect((reorderable:GetAttribute("FacetDragging"))):toBe(false)
		expect(requests):toEqual({ { keys = { 2 }, slot = 2 } })
		stop()
		runtime:dispose()
	end)

	scenario("hides departing row content before collapsing its layout extent", function()
		local edges: { FixtureCollectionTypes.RowEdge } = { "leading", "trailing" }
		for _, edge in edges do
			local engine, runtime, UI, target, _, ctx = setup({ motionLevel = "normal" })
			local invoked = 0
			local open = Compose.cell<<FixtureCollectionTypes.RowEdge?>>(edge)
			local action: FixtureCollectionTypes.RowAction = {
				id = "Delete",
				label = "Delete",
				role = "destructive",
				onActivate = function()
					invoked += 1
				end,
			}
			local stop, node = Nodes.mount(runtime, function()
				return UI.RowActions {
					open = open,
					Size = engine.types.UDim2.fromOffset(300, 40),
					content = Nodes.as(UI.Button "Body" { label = "Row" }, "GuiObject"),
					leading = if edge == "leading" then { action } else nil,
					trailing = if edge == "trailing" then { action } else nil,
				}
			end, target, "Frame")
			local root = Nodes.as(node, "Frame")
			local geometry = root
			engine.environment.poke(
				VerifyRoblox.assertInstance(geometry),
				"AbsoluteSize",
				engine.types.Vector2.new(300, 40)
			)
			local content = Nodes.as(assert(root:FindFirstChild("Content")), "Frame")
			local button = assert(root:FindFirstChild("Delete", true))
			local signal = Nodes.double(button)
			local duration = ctx.metric("motion.durations.rowDeparture")
			engine.heartbeat:Fire(duration)
			signal.Activated:Fire()
			engine.heartbeat:Fire(duration * 0.6)
			expect(content.Visible):toBe(true)
			expect(root.Size.Y.Offset):toBe(40)
			engine.heartbeat:Fire(duration * 0.15)
			expect(root.Size.Y.Offset < 40):toBe(true)
			expect(content.Visible):toBe(false)
			expect(invoked):toBe(0)
			engine.heartbeat:Fire(duration)
			expect(invoked):toBe(1)
			open:set(edge)
			expect(content.Visible):toBe(true)
			stop()
			runtime:dispose()
		end
	end)

	scenario("commits a destructive action once after Compose departure and cancels on disposal", function()
		local engine, runtime, UI, target = setup({ motionLevel = "normal" })
		local invoked = 0
		local function mount()
			return Nodes.mount(runtime, function()
				return UI.RowActions {
					open = Compose.cell("trailing"),
					content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
					trailing = {
						typed<<FixtureCollectionTypes.RowAction>>({
							id = "Delete",
							label = "Delete",
							role = "destructive",
							onActivate = function()
								invoked += 1
							end,
						}),
					},
				}
			end, target, "Frame")
		end
		local stop, node = mount()
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(300, 40))
		engine.heartbeat:Fire(0.3)
		local action = Nodes.as(node:FindFirstChild("Delete", true), "TextButton")
		Nodes.fire(action.Activated)
		Nodes.fire(action.Activated)
		expect(invoked):toBe(0)
		engine.heartbeat:Fire(0.3)
		expect(invoked):toBe(1)
		expect(node.Size.Y.Offset):toBe(0)
		Nodes.fire(action.Activated)
		expect(invoked):toBe(1)
		stop()
		local cancel, pending = mount()
		engine.environment.poke(VerifyRoblox.assertInstance(pending), "AbsoluteSize", engine.types.Vector2.new(300, 40))
		engine.heartbeat:Fire(0.3)
		Nodes.fire(Nodes.as(pending:FindFirstChild("Delete", true), "TextButton").Activated)
		cancel()
		engine.heartbeat:Fire(1)
		expect(invoked):toBe(1)
		runtime:dispose()
	end)

	scenario("never commits or opens a full swipe on an unmeasured row", function()
		local engine, runtime, UI, target = setup()
		local invoked, open: FixtureComposeTypes.Value<("leading" | "trailing")?> =
			0, Compose.cell<<("leading" | "trailing")?>>(nil)
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				open = open,
				content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Archive",
						label = "Archive",
						onActivate = function()
							invoked += 1
						end,
					}),
				},
			}
		end, target, "Frame")
		local detector = assert(
			Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
		)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(100, 0))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(85, 0))
		Nodes.fire(detector.DragEnd)
		expect(invoked):toBe(0)
		expect((open:peek())):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("restores a kept row after a destructive action so it can commit again", function()
		local engine, runtime, UI, target = setup()
		local invoked, open: FixtureComposeTypes.Value<("leading" | "trailing")?> =
			0, Compose.cell<<("leading" | "trailing")?>>("trailing")
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				open = open,
				reducedMotion = true,
				content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Delete",
						label = "Delete",
						role = "destructive",
						onActivate = function()
							invoked += 1
						end,
					}),
				},
			}
		end, target, "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(300, 40))
		local detector = assert(
			Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
		)
		Nodes.fire(Nodes.as(node:FindFirstChild("Delete", true), "TextButton").Activated)
		expect(invoked):toBe(1)
		expect(node.Size.Y.Offset):toBe(0)
		expect(detector.Enabled):toBe(false)
		open:set("trailing")
		expect(node.Size.Y.Offset):toBe(44)
		expect(detector.Enabled):toBe(true)
		expect(Nodes.as(node:FindFirstChild("trailing"), "Frame").Visible):toBe(true)
		Nodes.fire(Nodes.as(node:FindFirstChild("Delete", true), "TextButton").Activated)
		expect(invoked):toBe(2)
		stop()
		runtime:dispose()
	end)

	scenario("respects edge full-swipe policy, edit affordances and focused destructive input", function()
		local engine, runtime, UI, target, gui = setup()
		local editing, open: FixtureComposeTypes.Value<("leading" | "trailing")?> =
			Compose.cell(false), Compose.cell<<("leading" | "trailing")?>>(nil)
		local invoked = 0
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
				editing = editing,
				open = open,
				fullSwipe = { trailing = false },
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Erase",
						label = "Delete",
						role = "destructive",
						onActivate = function()
							invoked += 1
						end,
					}),
				},
			}
		end, target, "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(300, 40))
		local detector = assert(
			Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
		)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(280, 0))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(0, 0))
		Nodes.fire(detector.DragEnd)
		expect(invoked):toBe(0)
		expect((open:peek())):toBe("trailing")
		open:set(nil)
		expect((node:FindFirstChild("Delete"))):toBeNil()
		editing:set(true)
		expect(detector.Enabled):toBe(false)
		editing:set(false)
		expect(detector.Enabled):toBe(true)
		editing:set(true)
		expect(node:FindFirstChild("Delete") ~= nil):toBe(true)
		gui.SelectedObject = Nodes.as(node:FindFirstChild("Action", true), "TextButton")
		local contextNode = Nodes.as(target:FindFirstChild("FacetRowActionsDelete"), "InputContext")
		expect(contextNode.Enabled):toBe(true)
		Nodes.fire(Nodes.as(contextNode:FindFirstChild("RowActionsDelete"), "InputAction").Pressed)
		expect(invoked):toBe(1)
		Nodes.fire(Nodes.as(node:FindFirstChild("Delete"), "TextButton").Activated)
		expect(invoked):toBe(1)
		stop()
		runtime:dispose()
	end)

	scenario("builds the action trays on the first swipe or open, not at mount", function()
		local engine, runtime, UI, target = setup()
		local open = Compose.cell<<("leading" | "trailing")?>>(nil)
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
				open = open,
				leading = { typed<<FixtureCollectionTypes.RowAction>>({ id = "read", label = "Read" }) },
				trailing = { typed<<FixtureCollectionTypes.RowAction>>({ id = "erase", label = "Erase" }) },
			}
		end, target, "Frame")
		expect((node:FindFirstChild("leading"))):toBeNil()
		expect((node:FindFirstChild("trailing"))):toBeNil()
		expect((node:FindFirstChild("DismissTray", true))):toBeNil()
		open:set("trailing")
		expect(Nodes.as(node:FindFirstChild("trailing"), "Frame"):FindFirstChild("erase") ~= nil):toBe(true)
		expect(Nodes.as(node:FindFirstChild("leading"), "Frame"):FindFirstChild("read") ~= nil):toBe(true)
		open:set(nil)
		expect(Nodes.as(node:FindFirstChild("trailing"), "Frame"):FindFirstChild("erase") ~= nil):toBe(true)
		stop()
	end)

	scenario("creates the row key actions only while selection is inside the row", function()
		local engine, runtime, UI, target, gui = setup()
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Erase",
						label = "Delete",
						role = "destructive",
						onActivate = function() end,
					}),
				},
			}
		end, target, "Frame")
		expect(target:FindFirstChild("FacetRowActionsDelete")):toBeNil()
		expect(target:FindFirstChild("FacetRowActionsReveal")):toBeNil()
		gui.SelectedObject = Nodes.as(node:FindFirstChild("Action", true), "TextButton")
		expect(target:FindFirstChild("FacetRowActionsDelete") ~= nil):toBe(true)
		expect(target:FindFirstChild("FacetRowActionsReveal") ~= nil):toBe(true)
		gui.SelectedObject = nil
		expect(target:FindFirstChild("FacetRowActionsDelete")):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("uses the shared native menu for all actions and restores focus after cancellation", function()
		local engine, runtime, UI, target, gui = setup()
		local invoked = 0
		local stop, node = Nodes.mount(runtime, function()
			local spec: FixtureCollectionProps.RowActionsSpec = {
				content = UI.Button "Action" { label = "Row" },
				leading = {
					{
						id = "Read",
						label = "Read",
						onActivate = function()
							invoked += 1
						end,
					},
				},
				trailing = {
					{
						id = "Save",
						label = "Save",
						onActivate = function()
							invoked += 1
						end,
					},
				},
			}
			return UI.RowActions(spec)
		end, target, "Frame")
		local original = Nodes.as(node:FindFirstChild("Action", true), "TextButton")
		gui.SelectedObject = original
		Nodes.fire(node.InputBegan, {
			UserInputType = engine.types.Enum.UserInputType.MouseButton2,
			Position = engine.types.Vector3.new(50, 50, 0),
		})
		local panel = Nodes.as(target:FindFirstChild("MenuPanel", true), "Frame")
		expect(panel ~= nil):toBe(true)
		expect(Nodes.as(panel.Parent, "Frame").SelectionBehaviorDown):toBe(engine.types.Enum.SelectionBehavior.Stop)
		expect(target:FindFirstChild("leading:Read", true) ~= nil):toBe(true)
		expect(target:FindFirstChild("trailing:Save", true) ~= nil):toBe(true)
		Nodes.fire(
			Nodes.as(
				Nodes.as(target:FindFirstChild("FacetModalBack"), "InputContext"):FindFirstChild("ModalBack"),
				"InputAction"
			).Pressed
		)
		expect((target:FindFirstChild("MenuPanel", true))):toBeNil()
		expect(gui.SelectedObject):toBe(original)
		expect(invoked):toBe(0)
		Nodes.fire(node.InputBegan, {
			UserInputType = engine.types.Enum.UserInputType.MouseButton2,
			Position = engine.types.Vector3.new(70, 80, 0),
		})
		Nodes.fire(Nodes.as(target:FindFirstChild("leading:Read", true), "TextButton").Activated)
		expect(invoked):toBe(1)
		expect((target:FindFirstChild("MenuPanel", true))):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("lets domain callbacks reject table selection, sorting and resize requests", function()
		local engine, runtime, UI, target = setup()
		local selection, sort, widths =
			Compose.cell({}), Compose.cell<<FixtureCollectionTypes.Sort?>>(nil), Compose.cell({})
		local requests = 0
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(5),
				key = key,
				selection = selection,
				sort = sort,
				widths = widths,
				onSelectionChange = function()
					requests += 1
				end,
				onSortChange = function()
					requests += 1
				end,
				onWidthsChange = function()
					requests += 1
				end,
				columns = {
					{ id = "label", label = "Label", width = 100 },
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		Nodes.fire(
			Nodes.as(Nodes.as(body:FindFirstChild("1", true), "Frame"):FindFirstChild("RowHit", true), "TextButton").Activated
		)
		Nodes.fire(Nodes.as(node:FindFirstChild("Sort", true), "TextButton").Activated)
		local resize =
			assert(Nodes.as(node:FindFirstChild("Resize", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector"))
		Nodes.fire(resize.DragStart, engine.types.Vector2.new(10, 10))
		Nodes.fire(resize.DragContinue, engine.types.Vector2.new(50, 10))
		expect(requests):toBe(3)
		expect((selection:peek())):toEqual({})
		expect((sort:peek())):toBeNil()
		expect((widths:peek())):toEqual({})
		stop()
		runtime:dispose()
	end)
end
