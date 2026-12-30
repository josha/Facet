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
	local pointerInput = require("./lib/pointer_input")
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button

	describe("native collection detector taps", function()
		local scenario = Cases.bdd(it, "native_collections::native collection detector taps::")
		scenario("selects a frame-backed card before and after a drag without selecting on the drop", function()
			for _, kind in { "VirtualGrid", "VirtualList" } do
				local now = 0
				local engine, runtime, UI, target, _, ctx = setup({
					userInputService = {},
					clock = function()
						return now
					end,
				})
				local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
				local selection = Compose.cell({})
				local opened = {}
				local stop, list = Nodes.mount(runtime, function()
					local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
						from = records(3),
						key = key,
						mode = "all",
						selection = selection,
						reorderable = true,
						onReorder = function() end,
						onActivate = function(_, id)
							table.insert(opened, id)
						end,
						render = function(): GuiObject
							return Facet.host(runtime).Frame { Name = "Card" }
						end,
					}
					return (if kind == "VirtualList" then UI.VirtualList else UI.VirtualGrid)(listSpec)
				end, target, "ScrollingFrame")
				local input = assert(ctx.config.userInputService)
				local press = Nodes.as(
					pointerInput.object(
						engine,
						{ UserInputType = E.UserInputType.MouseButton1, Position = V3.new(20, 20, 0) }
					),
					"InputObject"
				)
				local function tap(id: number, cancelled: boolean?)
					press.UserInputState = E.UserInputState.Begin
					local card = Nodes.as(
						Nodes.as(list:FindFirstChild(tostring(id), true), "Frame"):FindFirstChild("Card", true),
						"Frame"
					)
					Nodes.fire(card.InputBegan, press)
					local detector = Nodes.as(card:FindFirstChild("FacetCollectionDrag"), "UIDragDetector")
					Nodes.fire(detector.DragStart, V2.new(20, 20))
					press.UserInputState = if cancelled then E.UserInputState.Cancel else E.UserInputState.End
					Nodes.fire(detector.DragEnd)
				end
				tap(1)
				expect((selection:peek())):toEqual({ [1] = true })
				expect(#opened):toBe(0)
				tap(1)
				expect(opened):toEqual({ 1 })
				local card = Nodes.as(
					Nodes.as(Nodes.as(list, "GuiObject"):FindFirstChild("1", true), "GuiObject")
						:FindFirstChild("Card", true),
					"Frame"
				)
				press.UserInputState = E.UserInputState.Begin
				Nodes.fire(card.InputBegan, press)
				local detector = Nodes.as(card:FindFirstChild("FacetCollectionDrag"), "UIDragDetector")
				engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", E.PreferredInput.Gamepad)
				expect(detector.Enabled):toBe(false)
				engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", E.PreferredInput.Touch)
				expect(detector.Enabled):toBe(false)
				engine.environment.poke(
					VerifyRoblox.assertInstance(input),
					"PreferredInput",
					E.PreferredInput.KeyboardAndMouse
				)
				expect(detector.Enabled):toBe(true)
				Nodes.fire(detector.DragStart, V2.new(20, 20))
				Nodes.fire(detector.DragContinue, V2.new(20, 140))
				press.UserInputState = E.UserInputState.End
				Nodes.fire(detector.DragEnd)
				expect((selection:peek())):toEqual({ [1] = true })
				tap(2)
				expect((selection:peek())):toEqual({ [2] = true })
				expect(opened):toEqual({ 1 })
				now += 0.6
				engine.heartbeat:Fire(0.6)
				tap(2)
				expect(opened):toEqual({ 1 })
				tap(3, true)
				expect((selection:peek())):toEqual({ [2] = true })
				stop()
				runtime:dispose()
			end
		end)

		scenario("activates a Button row once on a detector tap and not after a drag", function()
			for _, editing in { false, true } do
				local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
				local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
				local activated, reorders = {}, 0
				local stop, list = Nodes.mount(runtime, function()
					local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
						from = records(4),
						key = key,
						itemSize = 20,
						editing = editing,
						reorderable = true,
						onReorder = function()
							reorders += 1
						end,
						render = function(current): GuiObject
							return UI.Button "Action" {
								label = "Row",
								onActivate = function()
									table.insert(activated, current:peek().id)
								end,
							}
						end,
					}
					return UI.VirtualList(listSpec)
				end, target, "ScrollingFrame")
				engine.environment.poke(VerifyRoblox.assertInstance(list), "AbsoluteWindowSize", V2.new(200, 100))
				local input = assert(ctx.config.userInputService)
				local row = Nodes.as(
					Nodes.as(Nodes.as(list, "GuiObject"):FindFirstChild("2", true), "GuiObject")
						:FindFirstChild("Action", true),
					"TextButton"
				)
				local detector = Nodes.as(row:FindFirstChild("FacetCollectionDrag"), "UIDragDetector")
				expect(detector.Enabled):toBe(true)
				local press = pointerInput.object(
					engine,
					{ UserInputType = E.UserInputType.MouseButton1, Position = V3.new(20, 30, 0) }
				)
				local function gesture(to: number?)
					press.UserInputState = E.UserInputState.Begin
					Nodes.fire(detector.DragStart, V2.new(20, 30))
					Nodes.fire(row.InputBegan, press)
					if to then
						Nodes.fire(detector.DragContinue, V2.new(20, to))
					end
					press.UserInputState = E.UserInputState.End
					Nodes.fire(detector.DragEnd)
				end
				gesture()
				expect(activated):toEqual({ 2 })
				expect(reorders):toBe(0)
				gesture(75)
				expect(activated):toEqual({ 2 })
				expect(reorders):toBe(1)
				gesture()
				expect(activated):toEqual({ 2, 2 })
				stop()
				runtime:dispose()
			end
		end)

		scenario("continues a mouse drag from a selected Move handle with the captured pointer", function()
			local engine, runtime, UI, target, gui, ctx = setup({ userInputService = {}, pointer = true })
			local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
			local requests = {}
			local stop, list = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
					from = records(5),
					key = key,
					itemSize = 20,
					editing = true,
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
			engine.environment.poke(VerifyRoblox.assertInstance(list), "AbsoluteWindowSize", V2.new(200, 100))
			local input = assert(ctx.config.userInputService)
			local handle = Nodes.as(
				Nodes.as(Nodes.as(list, "GuiObject"):FindFirstChild("2", true), "GuiObject")
					:FindFirstChild("Move", true),
				"TextButton"
			)
			local detector = assert(handle:FindFirstChildWhichIsA("UIDragDetector"))
			local reorderable = Nodes.as(handle.Parent, "Frame")
			local press = pointerInput.object(
				engine,
				{ UserInputType = E.UserInputType.MouseButton1, Position = V3.new(10, 30, 0) }
			)
			local function tap()
				press.UserInputState = E.UserInputState.Begin
				Nodes.fire(detector.DragStart, V2.new(10, 30))
				Nodes.fire(handle.InputBegan, press)
				press.UserInputState = E.UserInputState.End
				Nodes.fire(detector.DragEnd)
			end
			tap()
			expect((reorderable:GetAttribute("FacetDragging"))):toBe(true)
			expect(assert(gui.SelectedObject).Name):toBe("Drop")
			tap()
			expect((reorderable:GetAttribute("FacetDragging"))):toBe(false)
			expect(gui.SelectedObject):toBe(handle)
			expect(detector.Enabled):toBe(true)
			expect(#requests):toBe(0)
			press.UserInputState = E.UserInputState.Begin
			pointerInput.mouse(target, V2.new(10, 30))
			Nodes.fire(detector.DragStart, V2.new(10, 30))
			Nodes.fire(handle.InputBegan, press)
			pointerInput.mouse(target, V2.new(10, 75))
			expect((reorderable:GetAttribute("FacetDragging"))):toBe(true)
			expect(list:FindFirstChild("DragImage", true) ~= nil):toBe(true)
			press.UserInputState = E.UserInputState.End
			Nodes.fire(detector.DragEnd)
			expect(requests):toEqual({ { keys = { 2 }, slot = 3 } })
			expect((reorderable:GetAttribute("FacetDragging"))):toBe(false)
			expect(gui.SelectedObject):toBe(handle)
			stop()
			runtime:dispose()
		end)
	end)

	describe("independent cell editing", function()
		local scenario = Cases.bdd(it, "native_collections::independent cell editing::")
		scenario(
			"keeps table field permissions separate from collection editing and rechecks changed records",
			function()
				local engine, runtime, UI, target = setup({ userInputService = {} })
				local rows = Compose.cell({ { id = 1, name = "Alpha", checked = false, locked = false } })
				local editing, changes = Compose.cell(false), {}
				local stop, node = Nodes.mount(runtime, function()
					local props: FixtureCollectionProps.KeyedTableSpec<
						{ id: number, name: string, checked: boolean, locked: boolean },
						number
					> =
						{
							from = rows,
							key = "id",
							editing = editing,
							columns = {
								{
									id = "name",
									editor = "text",
									editLabel = "Edit title",
									editable = function()
										return false
									end,
								},
								{
									id = "checked",
									editor = "toggle",
									editable = function(item)
										return not item.locked
									end,
								},
							},
							onCellChange = function(_: number, column: string, value: unknown)
								table.insert(changes, { column = column, value = value })
							end,
						}
					return UI.Table(props)
				end, target, "Frame")
				local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
				engine.environment.poke(
					VerifyRoblox.assertInstance(body),
					"AbsoluteWindowSize",
					engine.types.Vector2.new(400, 200)
				)
				local row = Nodes.as(node:FindFirstChild("1", true), "Frame")
				local name = Nodes.as(row:FindFirstChild("name", true), "Frame")
				local toggle = Nodes.as(
					Nodes.as(row:FindFirstChild("checked", true), "Frame"):FindFirstChild("Editor", true),
					"TextButton"
				)
				local edits = require("../src/ui/activation").edits(row)
				expect(edits[1].label):toBe("Edit title")
				expect((edits[1].enabled())):toBe(false)
				edits[1].onActivate()
				expect((name:FindFirstChildWhichIsA("TextBox", true))):toBe(nil)
				Nodes.fire(toggle.Activated)
				expect(#changes):toBe(1)
				editing:set(true)
				expect((edits[1].enabled())):toBe(false)
				edits[1].onActivate()
				expect((name:FindFirstChildWhichIsA("TextBox", true))):toBe(nil)
				rows:set({ { id = 1, name = "Alpha", checked = false, locked = true } })
				Nodes.fire(toggle.Activated)
				expect(#changes):toBe(1)
				editing:set(false)
				Nodes.fire(toggle.Activated)
				expect(#changes):toBe(1)
				stop()
			end
		)

		scenario("selects before mouse rename and exposes the same field action on nested outline rows", function()
			for _, kind in { "VirtualList", "VirtualGrid", "Outline", "Table" } do
				local engine, runtime, UI, target, gui, ctx = setup({ userInputService = {} })
				local E = engine.types.Enum
				local selected, editing, allowed = Compose.cell({}), Compose.cell(false), Compose.cell(true)
				local values = Compose.cell("Child")
				local stop, node = Nodes.mount(runtime, function()
					local render = function(_current: unknown, _placement: unknown, key: Compose.ReadOnlyValue<string>)
						local fieldEditing: FixtureComposeTypes.Value<boolean> = if key:peek() == "parent"
							then Compose.cell(false)
							else editing
						return UI.CellEditor {
							editor = "text",
							value = values,
							editing = fieldEditing,
							enabled = allowed,
							editLabel = "Edit title",
							onChange = function(v: unknown)
								assert(type(v) == "string")
								values:set(v)
							end,
						}
					end
					local spec: { [string]: unknown } = {
						from = { { id = "child" } },
						key = "id",
						selection = selected,
						selectionMode = "multiple",
						render = render,
						mode = "all",
					}
					if kind == "Outline" then
						spec.from = { { id = "parent", children = { { id = "child" } } } }
						spec.children, spec.expanded = "children", Compose.cell({ parent = true })
					elseif kind == "Table" then
						spec.render = nil
						spec.columns = { { id = "name", render = render } }
					end
					return Nodes.method(UI, kind)(spec)
				end, target, "GuiObject")
				local body = Nodes.as(if kind == "Table" then node:FindFirstChild("Body") else node, "ScrollingFrame")
				engine.environment.poke(
					VerifyRoblox.assertInstance(body),
					"AbsoluteSize",
					engine.types.Vector2.new(400, 300)
				)
				engine.environment.poke(
					VerifyRoblox.assertInstance(body),
					"AbsoluteWindowSize",
					engine.types.Vector2.new(400, 300)
				)
				local row = Nodes.as(node:FindFirstChild("child", true), "Frame")
				local actionButtons = 0
				for _, child in row:GetDescendants() do
					if child.Name == "CellActions" then
						actionButtons += 1
					end
				end
				expect(actionButtons):toBe(1)
				local hit = Nodes.as(row:FindFirstChild("EditLabel", true), "TextButton")
				local function click(inputType, modifier: string?)
					Nodes.fire(hit.Activated, {
						UserInputType = inputType,
						IsModifierKeyDown = function(_: unknown, held: Enum.ModifierKey): boolean
							return held.Name == modifier
						end,
					})
				end
				click(E.UserInputType.MouseButton1)
				expect((selected:peek())):toEqual({ child = true })
				expect((editing:peek())):toBe(false)
				click(E.UserInputType.Touch)
				expect((editing:peek())):toBe(false)
				click(E.UserInputType.MouseButton1)
				expect((editing:peek())):toBe(true)
				editing:set(false)
				click(E.UserInputType.MouseButton1, "Ctrl")
				expect((editing:peek())):toBe(false)
				selected:set({ child = true })
				gui.SelectedObject = Nodes.as(row:FindFirstChild("RowHit", true), "TextButton")
				local rename = Nodes.as(target:FindFirstChild("RenameCell", true), "InputAction")
				expect(Nodes.as(rename.Parent, "InputContext").Enabled):toBe(true)
				Nodes.fire(rename.Pressed)
				expect((editing:peek())):toBe(true)
				editing:set(false)
				local edits = require("../src/ui/activation").edits(row)
				expect(edits[1].label):toBe("Edit title")
				edits[1].onActivate()
				expect((editing:peek())):toBe(true)
				editing:set(false)
				engine.environment.poke(
					VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
					"PreferredInput",
					E.PreferredInput.Gamepad
				)
				gui.SelectedObject = Nodes.as(row:FindFirstChild("RowHit", true), "TextButton")
				edits[1].onActivate()
				local field = assert(row:FindFirstChildWhichIsA("TextBox", true))
				expect(gui.SelectedObject):toBe(field)
				Nodes.fire(field.FocusLost, false, { KeyCode = E.KeyCode.ButtonB })
				expect((editing:peek())):toBe(false)
				expect(gui.SelectedObject):toBe(row:FindFirstChild("RowHit", true))
				engine.environment.poke(
					VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
					"PreferredInput",
					E.PreferredInput.Touch
				)
				local assigned = 0
				engine.onWrite(function(node, property, value)
					if node == gui and property == "SelectedObject" and value ~= nil then
						assigned += 1
					end
				end)
				edits[1].onActivate()
				expect(assigned):toBe(0)
				expect((editing:peek())):toBe(true)
				expect(field:IsFocused()):toBe(true)
				expect(gui.SelectedObject):toBeNil()
				Nodes.fire(field.FocusLost, false, { KeyCode = E.KeyCode.ButtonB })
				expect((editing:peek())):toBe(false)
				expect(gui.SelectedObject):toBeNil()
				allowed:set(false)
				edits[1].onActivate()
				expect((editing:peek())):toBe(false)
				engine.environment.poke(
					VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
					"PreferredInput",
					E.PreferredInput.Touch
				)
				expect(Nodes.as(row:FindFirstChild("CellActions", true), "TextButton").Visible):toBe(true)
				local actions = Nodes.as(row:FindFirstChild("CellActions", true), "TextButton")
				engine.environment.poke(
					VerifyRoblox.assertInstance(actions),
					"AbsoluteSize",
					engine.types.Vector2.new(70, 46)
				)
				expect(Nodes.as(Nodes.as(actions.Parent, "Frame"):FindFirstChild("Content"), "Frame").Size.X.Offset):toBe(
					if kind == "VirtualGrid" then 0 else -70
				)
				expect(Nodes.as(Nodes.as(actions.Parent, "Frame"):FindFirstChild("Content"), "Frame").Size.Y.Offset):toBe(
					if kind == "VirtualGrid" then -46 else 0
				)
				expect(actions.AnchorPoint.Y):toBe(if kind == "VirtualGrid" then 1 else 0.5)

				expect((row:FindFirstChild("SwipeGrip", true))):toBeNil()
				engine.environment.poke(
					VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
					"PreferredInput",
					E.PreferredInput.KeyboardAndMouse
				)
				expect((row:FindFirstChild("CellActions", true))):toBeNil()
				stop()
			end
		end)
	end)
end
