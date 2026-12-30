--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local pointerInput = require("./lib/pointer_input")
	local Compose = require("../src/vendor/compose/src/core")
	local scenario =
		Cases.bdd(it, "native_collections::editable collections: reorderable and deletable on every input::")
	local editableWorld = require("./native_collections_editing_fixtures").editableWorld

	scenario("a pointer drags a row (or the selected rows) to reorder with no handle on show", function()
		for _, list in { false, true } do
			local w = editableWorld("KeyboardAndMouse", { reorderable = true }, list)
			local V2 = w.engine.types.Vector2
			expect((Nodes.as(w.row(2), "Frame"):FindFirstChild("Move", true))):toBeNil()
			expect(
				Nodes.as(assert(Nodes.as(w.row(2), "Frame"):FindFirstChild("Cells", true)), "Frame").Position.X.Offset
			):toBe(0)
			local hit = Nodes.as(assert(Nodes.as(w.row(2), "Frame"):FindFirstChild("RowHit", true)), "TextButton")
			local press = pointerInput.object(w.engine, {
				UserInputType = w.engine.types.Enum.UserInputType.MouseButton1,
				Position = w.engine.types.Vector3.new(10, 50, 0),
			})
			nativeDrag.press(hit, press)
			nativeDrag.move(w.service, {
				UserInputType = w.engine.types.Enum.UserInputType.MouseMovement,
				UserInputState = w.engine.types.Enum.UserInputState.Change,
				Position = V2.new(10, 52),
			})
			expect((w.node:FindFirstChild("DropLine", true))):toBeNil()
			nativeDrag.move(w.service, {
				UserInputType = w.engine.types.Enum.UserInputType.MouseMovement,
				UserInputState = w.engine.types.Enum.UserInputState.Change,
				Position = V2.new(10, 150),
			})
			expect(w.node:FindFirstChild("DropLine", true) ~= nil):toBe(true)
			local image = Nodes.as(w.node:FindFirstChild("DragImage", true), "Frame")
			local copy = Nodes.as(image:FindFirstChild("Reorderable"), "Frame")
			expect(copy ~= nil):toBe(true)
			local original = Nodes.as(assert(Nodes.as(w.row(2), "Frame"):FindFirstChild("Reorderable", true)), "Frame")
			for _, part in copy:GetDescendants() do
				if part:IsA("GuiObject") then
					expect(part.ZIndex > original.ZIndex):toBe(true)
					expect(part.Interactable or part.Active or part.Selectable):toBe(false)
				end
			end
			expect(
				Nodes.as(w.node:FindFirstChild("ReorderFeedback", true), "Frame").ZIndex
					> Nodes.as(w.row(2), "Frame").ZIndex
			):toBe(true)
			if list then
				expect(Nodes.as(copy:FindFirstChild("Action", true), "TextButton").Text):toBe("2")
				expect((Nodes.as(copy:FindFirstChild("Action", true), "TextButton"):HasTag("facet-button"))):toBe(true)
			end
			nativeDrag.finish(w.service, press)
			expect(#w.reorders):toBe(1)
			expect(w.reorders[1].keys):toEqual({ 2 })
			w.stop()
		end
	end)

	scenario("completes a fast native row drag without an intermediate drag event", function()
		local w = editableWorld("KeyboardAndMouse", { reorderable = true }, true)
		local V2 = w.engine.types.Vector2
		local detector =
			Nodes.as(assert(Nodes.as(w.row(2), "Frame"):FindFirstChild("FacetCollectionDrag", true)), "UIDragDetector")
		Nodes.fire(detector.DragStart, V2.new(10, 50))
		Nodes.fire(detector.DragEnd, V2.new(10, 150))
		expect(#w.reorders):toBe(1)
		expect(w.reorders[1].keys):toEqual({ 2 })
		w.stop()
	end)

	scenario("a row dragged away and back to its own slot keeps the selection and activates nothing", function()
		local w =
			editableWorld("KeyboardAndMouse", { reorderable = true, selected = { [1] = true, [2] = true } }, false)
		local V2, E = w.engine.types.Vector2, w.engine.types.Enum
		local hit = Nodes.as(assert(Nodes.as(w.row(2), "Frame"):FindFirstChild("RowHit", true)), "TextButton")
		local press = pointerInput.object(
			w.engine,
			{ UserInputType = E.UserInputType.MouseButton1, Position = w.engine.types.Vector3.new(10, 50, 0) }
		)
		nativeDrag.press(hit, press)
		for _, y in { 150, 50 } do
			nativeDrag.move(w.service, {
				UserInputType = E.UserInputType.MouseMovement,
				UserInputState = E.UserInputState.Change,
				Position = V2.new(10, y),
			})
		end
		nativeDrag.finish(w.service, press)
		Nodes.fire(hit.Activated, press, 0)
		expect((w.selection:peek())):toEqual({ [1] = true, [2] = true })
		nativeDrag.press(w.service, press)
		Nodes.fire(hit.Activated, press, 0)
		expect((w.selection:peek())):toEqual({ [2] = true })
		w.stop()
	end)

	scenario("Delete, Backspace and the X button remove the selected deletable rows through onDelete", function()
		for _, list in { false, true } do
			local w =
				editableWorld("KeyboardAndMouse", { deletable = true, selected = { [3] = true, [1] = true } }, list)
			w.pressed("DeleteRows")
			expect(w.deletes):toEqual({ { 1, 3 } })
			w.stop()
			local fixed = editableWorld("KeyboardAndMouse", { selected = { [2] = true } }, list)
			local engine = fixed.engine
			expect((Nodes.as(Nodes.as(fixed.node, "GuiBase2d").Parent, "GuiBase2d"):FindFirstChild("FacetDeleteRows"))):toBeNil()
			fixed.stop()
			local _ = engine
		end
	end)

	scenario("in edit mode X deletes the row that holds the pad selection when nothing is selected", function()
		for _, list in { false, true } do
			local w = editableWorld("Gamepad", { deletable = true, editing = Compose.cell(true) }, list)
			local hit = Nodes.as(w.row(2), "Frame"):FindFirstChild("RowHit", true) or w.row(2)
			local target = if Nodes.as(hit, "TextButton").Selectable
				then hit
				else hit:FindFirstChildWhichIsA("GuiButton", true)
			w.gui.SelectedObject = Nodes.as(target, "TextButton")
			expect(w.gui.SelectedObject ~= nil):toBe(true)
			w.pressed("DeleteRows")
			expect(w.deletes):toEqual({ { 2 } })
			w.stop()
		end
	end)

	scenario("touch and gamepad multi-select in Edit: marks, a tap or A toggles a row, Delete removes them", function()
		for _, input in { "Touch", "Gamepad" } do
			local activated = {}
			local w = editableWorld(input, {
				reorderable = true,
				deletable = true,
				onActivate = function(_, rowKey)
					table.insert(activated, rowKey)
				end,
			}, false)
			local E = w.engine.types.Enum
			local press = if input == "Touch"
				then { UserInputType = E.UserInputType.Touch }
				else { UserInputType = E.UserInputType.Gamepad1, KeyCode = E.KeyCode.ButtonA }
			local edit = Nodes.as(w.node:FindFirstChild("Edit", true), "TextButton")
			expect(edit ~= nil and edit.Text == "Edit"):toBe(true)
			expect((edit:HasTag("facet-appearance-utility"))):toBe(false)
			expect((Nodes.as(w.row(1), "Frame"):FindFirstChild("Move", true))):toBeNil()
			expect((Nodes.as(w.row(1), "Frame"):FindFirstChild("Minus", true))):toBeNil()
			expect((Nodes.as(w.row(1), "Frame"):FindFirstChild("SelectMark", true))):toBeNil()
			Nodes.fire(edit.Activated)
			expect(edit.Text):toBe("Done")
			local move, mark =
				Nodes.as(assert(Nodes.as(w.row(1), "Frame"):FindFirstChild("Move", true)), "TextButton"),
				Nodes.as(assert(Nodes.as(w.row(1), "Frame"):FindFirstChild("SelectMark", true)), "Frame")
			expect(move.Visible and move.AnchorPoint.X == 1 and move.Position.X.Scale == 1):toBe(true)
			expect(mark.Visible and mark.Position.X.Scale == 0):toBe(true)
			local cells = Nodes.as(assert(Nodes.as(w.row(1), "Frame"):FindFirstChild("Cells", true)), "Frame")
			expect(cells.Position.X.Offset):toBe(44)
			expect(cells.Size.X.Offset):toBe(-88)
			expect((Nodes.as(cells.Parent, "Frame"):HasTag("facet-tablerow"))):toBe(true)
			local delete = Nodes.as(w.node:FindFirstChild("DeleteSelected", true), "TextButton")
			expect(delete.Visible):toBe(input == "Touch")
			expect(Nodes.as(w.node:FindFirstChild("PadHints", true), "TextLabel").Visible):toBe(input == "Gamepad")
			expect(delete.Interactable):toBe(false)
			Nodes.fire(
				Nodes.as(assert(Nodes.as(w.row(1), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
				press,
				1
			)
			Nodes.fire(
				Nodes.as(assert(Nodes.as(w.row(3), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
				press,
				1
			)
			expect((w.selection:peek())):toEqual({ [1] = true, [3] = true })
			expect(Nodes.as(mark:FindFirstChild("Check"), "ImageLabel").Visible):toBe(true)
			Nodes.fire(
				Nodes.as(assert(Nodes.as(w.row(3), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
				press,
				1
			)
			Nodes.fire(
				Nodes.as(assert(Nodes.as(w.row(4), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
				press,
				1
			)
			expect((w.selection:peek())):toEqual({ [1] = true, [4] = true })
			expect(activated):toEqual({})
			if input == "Touch" then
				expect(delete.Interactable):toBe(true)
				Nodes.fire(delete.Activated, press)
			else
				w.pressed("DeleteRows")
			end
			expect(w.deletes):toEqual({ { 1, 4 } })
			Nodes.fire(edit.Activated)
			expect(mark.Parent):toBeNil()
			Nodes.fire(
				Nodes.as(assert(Nodes.as(w.row(2), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
				press,
				1
			)
			expect(activated):toEqual({ 2 })
			w.stop()
		end
		local pointer = editableWorld("KeyboardAndMouse", { reorderable = true, deletable = true }, false)
		expect((pointer.node:FindFirstChild("Edit", true))):toBeNil()
		pointer.stop()
	end)

	scenario("a List in edit mode marks its rows and a tap toggles one without activating it", function()
		local activated, editing = {}, Compose.cell(true)
		local w = editableWorld("Touch", {
			deletable = true,
			editing = editing,
			onActivate = function(_, rowKey)
				table.insert(activated, rowKey)
			end,
		}, true)
		local touch = { UserInputType = w.engine.types.Enum.UserInputType.Touch }
		expect(Nodes.as(assert(Nodes.as(w.row(2), "Frame"):FindFirstChild("SelectMark", true)), "Frame").Visible):toBe(
			true
		)
		expect((Nodes.as(w.row(2), "Frame"):FindFirstChild("Minus", true))):toBeNil()
		Nodes.fire(
			Nodes.as(assert(Nodes.as(w.row(2), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
			touch,
			1
		)
		Nodes.fire(
			Nodes.as(assert(Nodes.as(w.row(3), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
			touch,
			1
		)
		expect((w.selection:peek())):toEqual({ [2] = true, [3] = true })
		expect(activated):toEqual({})
		w.pressed("DeleteRows")
		expect(w.deletes):toEqual({ { 2, 3 } })
		editing:set(false)
		Nodes.fire(
			Nodes.as(assert(Nodes.as(w.row(1), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
			touch,
			1
		)
		expect(activated):toEqual({ 1 })
		w.stop()
	end)

	scenario("the focused-row fallback for Delete looks only inside its own collection", function()
		local w = editableWorld("KeyboardAndMouse", { deletable = true, editing = Compose.cell(true) }, false)
		local crowd = w.engine.new("Frame")
		local outside = w.engine.new("TextButton")
		outside.Parent = crowd
		crowd.Parent = w.node.Parent
		w.gui.SelectedObject = outside
		w.pressed("DeleteRows")
		expect(w.deletes):toEqual({})
		w.gui.SelectedObject = Nodes.as(w.row(2), "Frame"):FindFirstChildWhichIsA("GuiButton", true)
			or Nodes.as(w.row(2), "GuiObject")
		w.pressed("DeleteRows")
		expect(w.deletes):toEqual({ { 2 } })
		w.stop()
	end)

	scenario("the toolbar Delete acts on the selection only; the focused-row fallback belongs to the key", function()
		local w = editableWorld("Touch", { reorderable = true, deletable = true }, false)
		Nodes.fire(Nodes.as(w.node:FindFirstChild("Edit", true), "TextButton").Activated)
		local delete = Nodes.as(w.node:FindFirstChild("DeleteSelected", true), "TextButton")
		local hit = Nodes.as(w.row(2), "Frame"):FindFirstChild("RowHit", true) or w.row(2)
		w.gui.SelectedObject = if Nodes.as(hit, "TextButton").Selectable
			then Nodes.as(hit, "TextButton")
			else hit:FindFirstChildWhichIsA("GuiButton", true)
		expect(w.gui.SelectedObject):toBeNil()
		expect(delete.Interactable):toBe(false)
		Nodes.fire(delete.Activated, { UserInputType = w.engine.types.Enum.UserInputType.Touch })
		expect(w.deletes):toEqual({})
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(w.service),
			"PreferredInput",
			w.engine.types.Enum.PreferredInput.KeyboardAndMouse
		)
		w.gui.SelectedObject = if Nodes.as(hit, "TextButton").Selectable
			then Nodes.as(hit, "TextButton")
			else hit:FindFirstChildWhichIsA("GuiButton", true)
		expect(w.gui.SelectedObject ~= nil):toBe(true)
		expect(delete.Interactable):toBe(false)
		w.pressed("DeleteRows")
		expect(w.deletes):toEqual({ { 2 } })
		w.stop()
	end)

	scenario("a single-selection List in edit mode toggles its one row: a tap on the chosen row clears it", function()
		local activated = {}
		local w = editableWorld("Touch", {
			selectionMode = "single",
			editing = Compose.cell(true),
			onActivate = function(_, rowKey)
				table.insert(activated, rowKey)
			end,
		}, true)
		local touch = { UserInputType = w.engine.types.Enum.UserInputType.Touch }
		Nodes.fire(
			Nodes.as(assert(Nodes.as(w.row(2), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
			touch,
			1
		)
		expect((w.selection:peek())):toEqual({ [2] = true })
		Nodes.fire(
			Nodes.as(assert(Nodes.as(w.row(3), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
			touch,
			1
		)
		expect((w.selection:peek())):toEqual({ [3] = true })
		Nodes.fire(
			Nodes.as(assert(Nodes.as(w.row(3), "Frame"):FindFirstChild("RowHit", true)), "TextButton").Activated,
			touch,
			1
		)
		expect((w.selection:peek())):toEqual({})
		expect(activated):toEqual({})
		w.stop()
	end)

	scenario(
		"a handle drag always drops on DragEnd, even when the detector starts before the handle's press",
		function()
			local w = editableWorld("Touch", { reorderable = true, editing = Compose.cell(true) }, false)
			local E, V2, V3 = w.engine.types.Enum, w.engine.types.Vector2, w.engine.types.Vector3
			local function drag(rowKey: number, from: number, to: number, pressFirst: boolean)
				local handle =
					Nodes.as(assert(Nodes.as(w.row(rowKey), "Frame"):FindFirstChild("Move", true)), "TextButton")
				local detector = assert(handle:FindFirstChildWhichIsA("UIDragDetector"))
				local touch = pointerInput.object(w.engine, {
					UserInputType = E.UserInputType.Touch,
					UserInputState = E.UserInputState.Begin,
					Position = V3.new(280, from, 0),
				})
				if pressFirst then
					Nodes.fire(handle.InputBegan, touch)
				end
				Nodes.fire(detector.DragStart, V2.new(280, from))
				if not pressFirst then
					Nodes.fire(handle.InputBegan, touch)
				end
				Nodes.fire(detector.DragContinue, V2.new(280, to))
				Nodes.fire(detector.DragEnd)
				touch.UserInputState = E.UserInputState.End
			end
			drag(1, 20, 100, true)
			expect(#w.reorders):toBe(1)
			drag(4, 140, 20, false)
			expect(#w.reorders):toBe(2)
			expect((w.node:FindFirstChild("DragImage", true))):toBeNil()
			expect(
				(
					Nodes.as(assert(Nodes.as(w.row(4), "Frame"):FindFirstChild("Reorderable", true)), "Frame")
						:GetAttribute("FacetDragging")
				)
			):toBe(false)
			w.stop()
		end
	)

	scenario("the drag image stays over the rows, never over the Edit toolbar or the header", function()
		local w = editableWorld("Touch", { reorderable = true }, false)
		local V2 = w.engine.types.Vector2
		Nodes.fire(Nodes.as(w.node:FindFirstChild("Edit", true), "TextButton").Activated)
		local detector = assert(
			Nodes.as(assert(Nodes.as(w.row(3), "Frame"):FindFirstChild("Move", true)), "TextButton")
				:FindFirstChildWhichIsA("UIDragDetector")
		)
		Nodes.fire(detector.DragStart, V2.new(280, 100))
		Nodes.fire(detector.DragContinue, V2.new(280, -200))
		local image = Nodes.as(w.node:FindFirstChild("DragImage", true), "Frame")
		local top = Nodes.as(w.body, "ScrollingFrame").Position.Y.Offset
		expect(top > 0):toBe(true)
		expect(image.Position.Y.Offset):toBe(top)
		Nodes.fire(detector.DragContinue, V2.new(280, 900))
		expect(image.Position.Y.Offset):toBe(top + 200 - 40)
		Nodes.fire(detector.DragEnd)
		w.stop()
	end)

	scenario("a held finger on a Table row that has an Edit mode scrolls instead of picking the row up", function()
		local w = editableWorld("Touch", { reorderable = true }, false)
		local E, V3 = w.engine.types.Enum, w.engine.types.Vector3
		local hit = Nodes.as(w.row(2), "Frame"):FindFirstChild("RowHit", true) or w.row(2)
		Nodes.fire(
			Nodes.as(hit, "TextButton").InputBegan,
			pointerInput.object(w.engine, { UserInputType = E.UserInputType.Touch, Position = V3.new(50, 60, 0) })
		)
		for _ = 1, 30 do
			w.engine.heartbeat:Fire(1 / 60)
		end
		expect((w.node:FindFirstChild("DragImage", true))):toBeNil()
		expect(Nodes.as(w.body, "ScrollingFrame").ScrollingEnabled):toBe(true)
		w.stop()
	end)

	scenario("a list handed editing = false keeps touch hold-to-reorder", function()
		local w = editableWorld("Touch", { reorderable = true, editing = false }, true)
		local E, V3 = w.engine.types.Enum, w.engine.types.Vector3
		local hit = Nodes.as(w.row(2), "Frame"):FindFirstChild("RowHit", true) or w.row(2)
		Nodes.fire(
			Nodes.as(hit, "TextButton").InputBegan,
			pointerInput.object(w.engine, { UserInputType = E.UserInputType.Touch, Position = V3.new(50, 60, 0) })
		)
		for _ = 1, 30 do
			w.engine.heartbeat:Fire(1 / 60)
		end
		Nodes.fire(
			Nodes.as(assert(Nodes.as(w.row(2), "Frame"):FindFirstChild("Reorderable", true)), "Frame").TouchLongPress,
			{ w.engine.types.Vector2.new(50, 60) },
			E.UserInputState.Begin
		)
		expect(w.node:FindFirstChild("DragImage", true) ~= nil):toBe(true)
		w.stop()
	end)
end
