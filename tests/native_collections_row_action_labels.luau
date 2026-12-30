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
	local pointerInput = require("./lib/pointer_input")
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	scenario("measures localized row action labels and reveals truncated visible table values", function()
		local engine, runtime, UI, target = setup()
		local open: FixtureComposeTypes.Value<("leading" | "trailing")?>, editing =
			Compose.cell<<("leading" | "trailing")?>>("trailing"), Compose.cell(true)
		local stopActions, actions = Nodes.mount(runtime, function()
			return UI.RowActions {
				content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
				open = open,
				editing = editing,
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Remove",
						label = "Localized destructive action",
						role = "destructive",
					}),
				},
			}
		end, target, "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(actions), "AbsoluteSize", engine.types.Vector2.new(500, 40))
		engine.environment.poke(
			VerifyRoblox.assertInstance(actions:FindFirstChild("Remove", true)),
			"TextBounds",
			engine.types.Vector2.new(210.667, 20)
		)
		expect(Nodes.as(actions:FindFirstChild("trailing"), "Frame").Size.X.Offset):toBe(243)
		engine.environment.poke(
			VerifyRoblox.assertInstance(actions:FindFirstChild("Delete", true)),
			"TextBounds",
			engine.types.Vector2.new(190.667, 20)
		)
		expect(Nodes.as(actions:FindFirstChild("Content"), "Frame").Position.X.Offset):toBe(-20)
		engine.environment.poke(
			VerifyRoblox.assertInstance(actions:FindFirstChild("Remove", true)),
			"TextBounds",
			engine.types.Vector2.new(30, 20)
		)
		expect(Nodes.as(actions:FindFirstChild("trailing"), "Frame").Size.X.Offset):toBe(88)
		stopActions()
		local source = Compose.cell({ { id = 1, label = "Long value that should be disclosed" } })
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number, label: string }, number> = {
				from = source,
				key = key,
				columns = {
					{ id = "label", label = "Label", width = 180 },
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(250, 100)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		local row = Nodes.as(body:FindFirstChild("1", true), "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(row:FindFirstChild("Undisclosed", true)), "TextFits", true)
		expect((row:FindFirstChild("Details", true))):toBeNil()
		engine.environment.poke(VerifyRoblox.assertInstance(row:FindFirstChild("Undisclosed", true)), "TextFits", false)
		Nodes.fire(Nodes.as(row:FindFirstChild("Details", true), "TextButton").Activated)
		local expanded = Nodes.as(target:FindFirstChild("Popup", true), "Frame")
		expect(Nodes.as(expanded:FindFirstChild("FullValue", true), "TextLabel").Text):toBe(
			"Long value that should be disclosed"
		)
		source:set({ { id = 1, label = "Updated entire value" } })
		expect(Nodes.as(expanded:FindFirstChild("FullValue", true), "TextLabel").Text):toBe("Updated entire value")
		engine.environment.poke(VerifyRoblox.assertInstance(row:FindFirstChild("Undisclosed", true)), "TextFits", true)
		expect((target:FindFirstChild("Popup", true))):toBeNil()
		expect((body:FindFirstChild("1", true))):toBe(row)
		stop()
		runtime:dispose()
	end)

	scenario("keeps table disclosure while a truncated row scrolls out", function()
		local engine, runtime, UI, target = setup()
		local rows: { Record } = {}
		for index = 1, 60 do
			rows[index] = { id = index, label = "Value " .. index }
		end
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = rows,
				key = key,
				columns = {
					typed<<FixtureCollectionTypes.TableColumn<{ id: number, label: string }, number>>>({
						id = "label",
						label = "Label",
						width = 180,
					}),
				},
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = assert(VerifyRoblox.assertInstance(node):FindFirstChild("Body"))
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(250, 100)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		local function fitAll()
			for _, item in body:GetDescendants() do
				if item:IsA("TextLabel") and item.Name == "Undisclosed" and item.TextFits ~= true then
					engine.environment.poke(VerifyRoblox.assertInstance(item), "TextFits", true)
				end
			end
		end
		fitAll()
		local first = assert(body:FindFirstChild("1", true))
		expect((first:FindFirstChild("Details", true))):toBeNil()
		engine.environment.poke(
			VerifyRoblox.assertInstance(first:FindFirstChild("Undisclosed", true)),
			"TextFits",
			false
		)
		expect(first:FindFirstChild("Details", true) ~= nil):toBe(true)
		body.CanvasPosition = engine.types.Vector2.new(0, 2000)
		local function mounted(name: string): boolean
			for _, item in body:GetDescendants() do
				if item.Name == name and item:FindFirstChild("DisclosingRow", true) then
					return true
				end
			end
			return false
		end
		expect(mounted("1")):toBe(false)
		fitAll()
		local shown: VerifyRoblox.Instance? = nil
		for _, item in body:GetDescendants() do
			if item.Name == "DisclosingRow" then
				shown = item
				break
			end
		end
		expect(shown ~= nil):toBe(true)
		expect((assert(shown):FindFirstChild("Details", true)) ~= nil):toBe(true)
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(400, 100)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		expect((assert(shown):FindFirstChild("Details", true))):toBeNil()
		stop()
		runtime:dispose()
	end)

	scenario("keeps native reorder capture and keyboard drop alive across offscreen autoscroll", function()
		local engine, runtime, UI, target, gui, ctx = setup({ userInputService = {}, pointer = true })
		local requests: { { keys: { number }, slot: number } } = {}
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(100),
				key = key,
				itemSize = 20,
				overscan = 0,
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
			Nodes.as(Nodes.as(body:FindFirstChild("1", true), "Frame"):FindFirstChild("Move", true), "TextButton")
		local detector = assert(handle:FindFirstChildWhichIsA("UIDragDetector"))
		local input = pointerInput.object(engine, {
			UserInputType = engine.types.Enum.UserInputType.MouseButton1,
			Position = engine.types.Vector3.new(10, 10, 0),
		})
		pointerInput.mouse(target, engine.types.Vector2.new(10, 10))
		Nodes.fire(handle.InputBegan, input)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(10, 10))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(10, 99))
		for _ = 1, 40 do
			engine.heartbeat:Fire(1 / 60)
		end
		expect(body.CanvasPosition.Y > 200):toBe(true)
		expect((body:FindFirstChild("1", true))):toBeNil()
		pointerInput.mouse(target, engine.types.Vector2.new(10, 80))
		input.UserInputState = engine.types.Enum.UserInputState.End
		expect(#requests):toBe(1)
		expect(requests[1].keys):toEqual({ 1 })
		expect(requests[1].slot > 10):toBe(true)
		body.CanvasPosition = engine.types.Vector2.zero
		handle = Nodes.as(Nodes.as(body:FindFirstChild("1", true), "Frame"):FindFirstChild("Move", true), "TextButton")
		Nodes.fire(handle.Activated)
		expect(assert(gui.SelectedObject).Name):toBe("Drop")
		for _, part in Nodes.as(node:FindFirstChild("DragImage", true), "Frame"):GetDescendants() do
			if part:IsA("GuiObject") or part:IsA("Path2D") then
				expect(assert(gui.SelectedObject).ZIndex > part.ZIndex):toBe(true)
			end
		end
		local action = Nodes.as(
			Nodes.as(target:FindFirstChild("FacetReorderDown"), "InputContext"):FindFirstChild("ReorderDown"),
			"InputAction"
		)
		for _ = 1, 25 do
			Nodes.fire(action.Pressed)
		end
		expect((body:FindFirstChild("1", true))):toBeNil()
		expect(assert(gui.SelectedObject).Name):toBe("Drop")
		Nodes.fire(
			Nodes.as(
				Nodes.as(target:FindFirstChild("FacetReorderDrop"), "InputContext"):FindFirstChild("ReorderDrop"),
				"InputAction"
			).Pressed
		)
		expect(requests[2]):toEqual({ keys = { 1 }, slot = 25 })
		expect(body.CanvasPosition.Y):toBe(0)
		handle = Nodes.as(Nodes.as(body:FindFirstChild("1", true), "Frame"):FindFirstChild("Move", true), "TextButton")
		expect(gui.SelectedObject):toBe(handle)
		Nodes.fire(handle.Activated)
		for _ = 1, 25 do
			Nodes.fire(action.Pressed)
		end
		Nodes.fire(
			Nodes.as(
				Nodes.as(target:FindFirstChild("FacetReorderCancel"), "InputContext"):FindFirstChild("ReorderCancel"),
				"InputAction"
			).Pressed
		)
		expect(body.CanvasPosition.Y):toBe(0)
		handle = Nodes.as(Nodes.as(body:FindFirstChild("1", true), "Frame"):FindFirstChild("Move", true), "TextButton")
		expect(gui.SelectedObject):toBe(handle)
		detector = assert(handle:FindFirstChildWhichIsA("UIDragDetector"))
		input.UserInputState = engine.types.Enum.UserInputState.Begin
		Nodes.fire(handle.InputBegan, input)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(10, 10))
		engine.environment.poke(VerifyRoblox.assertInstance(ctx.config.userInputService), "MouseEnabled", false)
		expect((node:FindFirstChild("DropLine", true))):toBeNil()
		input.UserInputState = engine.types.Enum.UserInputState.End
		expect(#requests):toBe(2)
		stop()
		runtime:dispose()
	end)

	scenario("shares list selection and reorder policies and fails closed for protected rows", function()
		local engine, runtime, UI, target = setup()
		local selected, requests = Compose.cell({}), {}
		local source = Compose.cell(records(4))
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = source,
				key = key,
				itemSize = 20,
				overscan = 0,
				selection = selected,
				selectionMode = "multiple",
				selectable = function(item)
					if item.id == 2 then
						error("rejected")
					end
					return true
				end,
				movable = function(item)
					if item.id == 2 then
						error("rejected")
					end
					return true
				end,
				reorderable = true,
				onReorder = function(keys: { number }, slot: number)
					table.insert(requests, { keys = keys, slot = slot })
				end,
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
		Nodes.fire(
			Nodes.as(
				Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
					:FindFirstChild("RowHit", true),
				"TextButton"
			).Activated
		)
		Nodes.fire(
			Nodes.as(
				Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("2", true), "GuiObject")
					:FindFirstChild("RowHit", true),
				"TextButton"
			).Activated
		)
		expect((selected:peek())):toEqual({ [1] = true })
		expect(
			(
				Nodes.as(
					Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
						:FindFirstChild("RowHit", true),
					"TextButton"
				):GetAttribute("FacetSelected")
			)
		):toBe(true)
		expect(
			Nodes.as(
				Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("2", true), "GuiObject")
					:FindFirstChild("Move", true),
				"TextButton"
			).Interactable
		):toBe(false)
		local detector = assert(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject")
				:FindFirstChildWhichIsA("UIDragDetector", true)
		)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(10, 10))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(10, 90))
		Nodes.fire(detector.DragEnd)
		expect(#requests):toBe(0)
		local remaining = records(4)
		table.remove(remaining, 1)
		source:set(remaining)
		expect((selected:peek())):toEqual({})
		stop()
		runtime:dispose()
	end)
end
