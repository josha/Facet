--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local StandardIcons = require("../examples/standard_icons")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local pointerInput = require("./lib/pointer_input")
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	scenario("swipes a Button row from a grip over the content and forwards a tap to the Button", function()
		local engine, runtime, UI, target = setup()
		local open: FixtureComposeTypes.Value<("leading" | "trailing")?>, activated =
			Compose.cell<<("leading" | "trailing")?>>(nil), 0
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				open = open,
				content = Nodes.as(
					UI.Button "Mail" {
						label = "Mail",
						onActivate = function()
							activated += 1
						end,
					},
					"GuiObject"
				),
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Delete",
						label = "Delete",
						onActivate = function() end,
					}),
				},
			}
		end, target, "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(300, 40))
		local content = Nodes.as(node:FindFirstChild("Content"), "Frame")
		local grip = Nodes.as(content:FindFirstChild("SwipeGrip"), "TextButton")
		local mail = Nodes.as(content:FindFirstChild("Mail", true), "TextButton")
		expect((grip:IsA("GuiButton"))):toBe(true)
		expect(grip.Selectable):toBe(false)
		expect(grip.Visible):toBe(true)
		expect(grip.BackgroundTransparency):toBe(1)
		expect(grip.Size):toEqual(engine.types.UDim2.fromScale(1, 1))
		expect(grip.ZIndex > mail.ZIndex):toBe(true)
		expect(mail.Selectable):toBe(true)
		local detector = assert(grip:FindFirstChildWhichIsA("UIDragDetector"))
		expect((node:FindFirstChildWhichIsA("UIDragDetector"))):toBeNil()
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(150, 20))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(153, 22))
		Nodes.fire(detector.DragEnd)
		expect(activated):toBe(1)
		expect((open:peek())):toBeNil()
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(200, 20))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(120, 20))
		Nodes.fire(detector.DragEnd)
		expect((open:peek())):toBe("trailing")
		expect(activated):toBe(1)
		open:set(nil)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(150, 20))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(150, 60))
		Nodes.fire(detector.DragEnd)
		expect(activated):toBe(1)
		expect((open:peek())):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("hands touch swipes to the native pan gesture so a vertical pan stays with the scroller", function()
		local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
		local E = engine.types.Enum
		local V2 = engine.types.Vector2
		local open: FixtureComposeTypes.Value<("leading" | "trailing")?>, activated =
			Compose.cell<<("leading" | "trailing")?>>(nil), 0
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				open = open,
				content = Nodes.as(
					UI.Button "Mail" {
						label = "Mail",
						onActivate = function()
							activated += 1
						end,
					},
					"GuiObject"
				),
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Delete",
						label = "Delete",
						onActivate = function() end,
					}),
				},
			}
		end, target, "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.new(300, 40))
		local grip = Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton")
		local detector = assert(grip:FindFirstChildWhichIsA("UIDragDetector"))
		expect(detector.Enabled):toBe(true)
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			E.PreferredInput.Touch
		)
		expect(detector.Enabled):toBe(false)
		local function pan(to: Vector2, state: Enum.UserInputState)
			Nodes.fire(grip.TouchPan, { to }, to - V2.new(200, 20), V2.zero, state)
		end
		pan(V2.new(190, 20), E.UserInputState.Begin)
		pan(V2.new(120, 20), E.UserInputState.Change)
		pan(V2.new(120, 20), E.UserInputState.End)
		Nodes.fire(grip.Activated)
		expect((open:peek())):toBe("trailing")
		expect(activated):toBe(0)
		open:set(nil)
		pan(V2.new(200, 10), E.UserInputState.Begin)
		pan(V2.new(200, -60), E.UserInputState.Change)
		pan(V2.new(200, -60), E.UserInputState.End)
		Nodes.fire(grip.Activated)
		expect((open:peek())):toBeNil()
		expect(activated):toBe(0)
		engine.heartbeat:Fire(1 / 60)
		Nodes.fire(grip.Activated)
		expect(activated):toBe(1)
		stop()
		runtime:dispose()
	end)

	scenario("commits a touch row action from the final pan distance or native release velocity", function()
		local samples: { { distance: number, speed: number, expected: number, fullSwipe: boolean?, cancel: boolean? } } =
			{
				{ distance = -220, speed = 0, expected = 1 },
				{ distance = -80, speed = -1400, expected = 1 },
				{ distance = -80, speed = 0, expected = 0 },
				{ distance = -80, speed = -1400, expected = 0, fullSwipe = false },
				{ distance = -220, speed = 0, expected = 0, cancel = true },
			}
		for _, sample in samples do
			local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
			local E, V2 = engine.types.Enum, engine.types.Vector2
			engine.environment.poke(
				VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
				"PreferredInput",
				E.PreferredInput.Touch
			)
			local open: FixtureComposeTypes.Value<("leading" | "trailing")?>, invoked =
				Compose.cell<<("leading" | "trailing")?>>(nil), 0
			local stop, node = Nodes.mount(runtime, function()
				return UI.RowActions {
					open = open,
					fullSwipe = sample.fullSwipe,
					content = Nodes.as(UI.Button { label = "Track" }, "GuiObject"),
					trailing = {
						typed<<FixtureCollectionTypes.RowAction>>({
							id = "remove",
							label = "Remove",
							role = "destructive",
							onActivate = function()
								invoked += 1
							end,
						}),
					},
				}
			end, target, "Frame")
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.new(300, 44))
			local grip = Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton")
			Nodes.fire(grip.TouchPan, { V2.new(280, 20) }, V2.new(-20, 0), V2.zero, E.UserInputState.Begin)
			Nodes.fire(grip.TouchPan, { V2.new(220, 20) }, V2.new(-80, 0), V2.zero, E.UserInputState.Change)
			Nodes.fire(
				grip.TouchPan,
				{},
				V2.new(sample.distance, 0),
				V2.new(sample.speed, 0),
				if sample.cancel then E.UserInputState.Cancel else E.UserInputState.End
			)
			expect(invoked):toBe(sample.expected)
			expect((open:peek())):toBe(if sample.expected == 1 or sample.cancel then nil else "trailing")
			Nodes.fire(grip.TouchPan, {}, V2.new(sample.distance, 0), V2.new(sample.speed, 0), E.UserInputState.End)
			expect(invoked):toBe(sample.expected)
			stop()
			runtime:dispose()
		end
	end)

	scenario(
		"a horizontal touch pan holds Facet's enclosing scrollers until release; a vertical one leaves them",
		function()
			local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
			local Host = Facet.host(runtime)
			local E = engine.types.Enum
			local V2 = engine.types.Vector2
			engine.environment.poke(
				VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
				"PreferredInput",
				E.PreferredInput.Touch
			)
			local open = Compose.cell<<("leading" | "trailing")?>>(nil)
			local stop, page = Nodes.mount(runtime, function()
				return Host.ScrollingFrame "Page" {
					Host.ScrollingFrame "Body" {
						UI.RowActions {
							Name = "Row",
							open = open,
							content = UI.Button "Mail" { label = "Mail" },
							trailing = {
								{ id = "Delete", label = "Delete", onActivate = function() end },
							},
						},
					},
				}
			end, target, "ScrollingFrame")
			local scrollLock = require("../src/ui/scroll_lock")
			local body = Nodes.as(page:FindFirstChild("Body"), "ScrollingFrame")
			scrollLock.own(body)
			local row = Nodes.as(body:FindFirstChild("Row"), "Frame")
			engine.environment.poke(VerifyRoblox.assertInstance(row), "AbsoluteSize", V2.new(300, 40))
			local grip = Nodes.as(row:FindFirstChild("SwipeGrip", true), "TextButton")
			local function pan(to: Vector2, from: Vector2, state: Enum.UserInputState)
				Nodes.fire(grip.TouchPan, { to }, to - from, V2.zero, state)
			end
			local function held(): string
				return `{page.ScrollingEnabled} {body.ScrollingEnabled}`
			end
			pan(V2.new(186, 22), V2.new(200, 20), E.UserInputState.Begin)
			expect((held())):toBe("true false")
			pan(V2.new(120, 24), V2.new(200, 20), E.UserInputState.Change)
			pan(V2.new(120, 24), V2.new(200, 20), E.UserInputState.End)
			expect((held())):toBe("true true")
			expect((open:peek())):toBe("trailing")
			pan(V2.new(186, 22), V2.new(200, 20), E.UserInputState.Begin)
			local release = scrollLock.holdAncestors(row)
			pan(V2.new(186, 22), V2.new(200, 20), E.UserInputState.End)
			expect((held())):toBe("false false")
			release()
			expect((held())):toBe("true true")
			open:set(nil)
			engine.heartbeat:Fire(1 / 60)
			pan(V2.new(202, 6), V2.new(200, 20), E.UserInputState.Begin)
			pan(V2.new(204, -60), V2.new(200, 20), E.UserInputState.Change)
			expect((held())):toBe("true true")
			pan(V2.new(204, -60), V2.new(200, 20), E.UserInputState.End)
			expect((open:peek())):toBeNil()
			pan(V2.new(186, 20), V2.new(200, 20), E.UserInputState.Begin)
			pan(V2.new(186, 20), V2.new(200, 20), E.UserInputState.Cancel)
			expect((held())):toBe("true true")
			stop()
			runtime:dispose()
		end
	)

	scenario("selects ranges across unmounted rows while honoring row capability policies", function()
		local engine, runtime, UI, target = setup({
			userInputService = {
				GetFocusedTextBox = function()
					return nil
				end,
			},
		})
		local selected = Compose.cell({})
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(100),
				key = key,
				selection = selected,
				selectionMode = "multiple",
				itemSize = 20,
				overscan = 0,
				selectable = function(item)
					return item.id ~= 4
				end,
				disabled = function(item)
					return item.id == 5
				end,
				columns = { { id = "label", label = "Label" } },
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 60)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		Nodes.fire(
			Nodes.as(Nodes.as(body:FindFirstChild("2", true), "Frame"):FindFirstChild("RowHit", true), "TextButton").Activated
		)
		local shifted: InputObject = engine.new("InputObject")
		shifted.UserInputType = engine.types.Enum.UserInputType.MouseButton1
		engine.environment.fakeOn(
			VerifyRoblox.assertInstance(shifted),
			"IsModifierKeyDown",
			function(_: unknown, modifier: Enum.ModifierKey): boolean
				return modifier.Name == "Shift"
			end
		)
		body.CanvasPosition = engine.types.Vector2.new(0, 180)
		Nodes.fire(
			Nodes.as(Nodes.as(body:FindFirstChild("10", true), "Frame"):FindFirstChild("RowHit", true), "TextButton").Activated,
			shifted
		)
		for index = 2, 10 do
			expect(selected:peek()[index] == true):toBe(index ~= 4 and index ~= 5)
		end
		expect(selected:peek()[1]):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("reorders selected blocks with native drag and cancels stale or keyboard moves", function()
		local engine, runtime, UI, target = setup({ icons = StandardIcons.CONTENT })
		local source, selected = Compose.cell(records(5)), Compose.cell({ [1] = true, [3] = true })
		local requests: { { keys: { number }, slot: number } } = {}
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = source,
				key = key,
				selection = selected,
				selectionMode = "multiple",
				itemSize = 20,
				reorderable = true,
				movable = function(item)
					return item.id ~= 4
				end,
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
			Nodes.as(Nodes.as(body:FindFirstChild("3", true), "Frame"):FindFirstChild("Move", true), "TextButton")
		local detector = assert(handle:FindFirstChildWhichIsA("UIDragDetector"))
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(10, 40))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(10, 35))
		expect(Nodes.as(node:FindFirstChild("DropLine", true), "Frame").Position.Y.Offset):toBe(100)
		expect(Nodes.as(node:FindFirstChild("DragLabel", true), "TextLabel").Text):toBe("2 selected")
		Nodes.fire(detector.DragEnd)
		expect(requests):toEqual({ { keys = { 1, 3 }, slot = 1 } })
		expect(
			Nodes.as(Nodes.as(body:FindFirstChild("4", true), "Frame"):FindFirstChild("Move", true), "TextButton").Interactable
		):toBe(false)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(10, 40))
		source:set(records(5))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(10, 100))
		Nodes.fire(detector.DragEnd)
		expect(#requests):toBe(1)
		Nodes.fire(handle.SelectionGained)
		Nodes.fire(handle.Activated)
		expect(Nodes.as(handle:FindFirstChild("ReorderIcon"), "ImageLabel").Image):toBe(StandardIcons.CONTENT.checkmark)
		local cancel
		for _, contextNode in target:GetChildren() do
			if contextNode.Name == "FacetReorderCancel" and Nodes.as(contextNode, "InputContext").Enabled then
				cancel = contextNode:FindFirstChild("ReorderCancel")
			end
		end
		assert(cancel)
		Nodes.fire(Nodes.as(cancel, "InputAction").Pressed)
		expect(handle.Text):toBe("")
		expect(Nodes.as(handle:FindFirstChild("ReorderIcon"), "ImageLabel").Image):toBe("rbxassetid://119066409501208")
		expect(Nodes.as(handle:FindFirstChild("ReorderIcon"), "ImageLabel").Position):toBe(
			engine.types.UDim2.fromScale(0.5, 0.5)
		)
		expect(#requests):toBe(1)
		Nodes.fire(handle.Activated)
		for _, contextNode in target:GetChildren() do
			if contextNode.Name == "FacetReorderDown" and Nodes.as(contextNode, "InputContext").Enabled then
				Nodes.fire(Nodes.as(contextNode:FindFirstChild("ReorderDown"), "InputAction").Pressed)
			end
		end
		Nodes.fire(handle.Activated)
		expect(requests[2]):toEqual({ keys = { 1, 3 }, slot = 1 })
		expect((node:FindFirstChild("DropLine", true))):toBeNil()
		local stationary =
			Nodes.as(Nodes.as(body:FindFirstChild("2", true), "Frame"):FindFirstChild("Move", true), "TextButton")
		Nodes.fire(stationary.Activated)
		Nodes.fire(stationary.Activated)
		expect(#requests):toBe(2)
		stop()
		runtime:dispose()
	end)

	scenario("keeps touch handle drags active with a focused handle and moves a non-adjacent selection", function()
		local engine, runtime, UI, target, gui, ctx = setup({ userInputService = {} })
		local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			E.PreferredInput.Touch
		)
		local selected, requests = Compose.cell({ [1] = true, [3] = true }), {}
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(5),
				key = key,
				itemSize = 20,
				selection = selected,
				selectionMode = "multiple",
				editing = true,
				reorderable = true,
				onReorder = function(keys, slot)
					table.insert(requests, { keys = keys, slot = slot })
				end,
				columns = { { id = "label", width = 100 } },
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
		engine.environment.poke(VerifyRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(200, 100))
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		body.ScrollingEnabled = true
		local handle =
			Nodes.as(Nodes.as(body:FindFirstChild("3", true), "Frame"):FindFirstChild("Move", true), "TextButton")
		gui.SelectedObject = handle
		local detector = assert(handle:FindFirstChildWhichIsA("UIDragDetector"))
		expect(detector.Enabled):toBe(true)
		local input = pointerInput.object(engine, {
			UserInputType = E.UserInputType.Touch,
			UserInputState = E.UserInputState.Begin,
			Position = V3.new(10, 40, 0),
		})
		Nodes.fire(detector.DragStart, V2.new(10, 40))
		Nodes.fire(handle.InputBegan, input)
		expect(body.ScrollingEnabled):toBe(false)
		Nodes.fire(detector.DragContinue, V2.new(10, 35))
		Nodes.fire(detector.DragEnd)
		expect(requests):toEqual({ { keys = { 1, 3 }, slot = 1 } })
		expect(body.ScrollingEnabled):toBe(true)
		expect((selected:peek())):toEqual({ [1] = true, [3] = true })
		stop()
	end)
end
