--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local State = require("./collection_reorder_state")
local activation = require("./activation")
return function<V, K>(shared: State.Reorder<V, K>, root: Frame, body: ScrollingFrame): ()
	local ctx, spec, gesture = shared.ctx, shared.spec, shared.gesture
	local E = ctx.types.Enum
	local moving, choosingDestination, drag, focus =
		shared.moving, shared.choosingDestination, shared.drag, shared.focus
	local rowNodes, gui, horizontal = shared.rowNodes, shared.gui, shared.horizontal
	local reorderable, deletable, begin, step = shared.reorderable, shared.deletable, shared.begin, shared.step
	local commit, chosen = shared.commit, shared.chosen
	local busy, keyboard = shared.active, shared.keyboard
	if reorderable and (shared.preferred == nil or (shared.editing ~= nil and shared.editing ~= false)) then
		local function focusedHandle(use: ComposeTypes.Use?): TextButton?
			local node = if use then use(focus) else focus:peek()
			local key = if node then shared.rowKeys[node] else nil
			return if node and key ~= nil and node.Parent == rowNodes[key] and node:IsA("TextButton") then node else nil
		end
		ctx.action(root, "ReorderHandlePickUp", { E.KeyCode.Return }, function(use)
			local handle = focusedHandle(use)
			return handle ~= nil and handle.Interactable
		end, function()
			local handle = focusedHandle(nil)
			if handle then
				activation.trigger(handle, nil, nil)
			end
		end, {
			priority = 5000,
			conditional = {
				binding = E.KeyCode.Space,
				when = function(use: ComposeTypes.Use): boolean
					local handle = focusedHandle(use)
					return handle ~= nil and ctx.spaceActivates(handle)(use)
				end,
			},
		})
	end
	local keyboardActive = ctx.Compose.formula(function(use: ComposeTypes.Use): boolean
		if not use(keyboard) then
			return false
		end
		local node = use(focus)
		return (spec.onReorder ~= nil or spec.drop ~= nil)
			and not use(choosingDestination)
			and (node == nil or node == gesture.keyboardTarget or node:IsDescendantOf(body))
	end)
	if spec.drag then
		local function focusedKey(use: ComposeTypes.Use?): K?
			local node = if use then use(focus) else focus:peek()
			if not node then
				return nil
			end
			for key, frame in rowNodes do
				if frame.Parent and node:IsDescendantOf(frame.Parent) then
					return key
				end
			end
			return nil
		end
		ctx.action(root, "CollectionPickUp", { E.KeyCode.Return, E.KeyCode.ButtonA }, function(use)
			return not use(busy) and use(drag.state) == nil and focusedKey(use) ~= nil
		end, function()
			local key = focusedKey(nil)
			if key ~= nil then
				begin(key)
			end
		end, { priority = 400 })
	end
	if spec.drag and (spec.onReorder or spec.drop) then
		ctx.action(root, "ChooseDropDestination", { E.KeyCode.ButtonY }, function(use)
			if not use(keyboard) then
				return false
			end
			local session = use(drag.state)
			return session ~= nil and not session.pending
		end, function()
			choosingDestination:set(not choosingDestination:peek())
			if gui then
				local move = moving:peek()
				local row = move and rowNodes[move.key]
				local hit = row and row.Parent and row.Parent:FindFirstChild("RowHit")
				ctx.selection.set(
					if choosingDestination:peek() and hit and hit:IsA("GuiObject") then hit else gesture.keyboardTarget
				)
			end
			local session = drag.state:peek()
			if session then
				session.spec.navigationHint = if choosingDestination:peek()
					then "Y: reorder here"
					else "Y: choose destination"
				drag.hover(drag.targetOf(focus:peek()), nil)
			end
		end, { priority = 400 })
	end
	local function stepAction(name: string, keys: { Enum.KeyCode }, delta: number, along: boolean?)
		ctx.action(root, name, keys, keyboardActive, function()
			step(delta, along)
		end, { priority = 400, capture = true })
	end
	local left, right = { E.KeyCode.Left, E.KeyCode.DPadLeft }, { E.KeyCode.Right, E.KeyCode.DPadRight }
	local up, down = { E.KeyCode.Up, E.KeyCode.DPadUp }, { E.KeyCode.Down, E.KeyCode.DPadDown }
	stepAction("ReorderUp", if horizontal then left else up, -1, true)
	stepAction("ReorderDown", if horizontal then right else down, 1, true)
	if shared.grid then
		stepAction("ReorderCrossEarlier", if horizontal then up else left, -1)
		stepAction("ReorderCrossLater", if horizontal then down else right, 1)
	end
	ctx.action(root, "ReorderCancel", { E.KeyCode.Escape, E.KeyCode.ButtonB }, busy, shared.cancel, { priority = 400 })
	ctx.action(root, "ReorderDrop", { E.KeyCode.Return, E.KeyCode.ButtonA }, function(use)
		return use(keyboard) and not use(choosingDestination) and (spec.onReorder ~= nil or spec.drop ~= nil)
	end, commit, { priority = 400 })
	if
		reorderable
		and (spec.selection ~= nil or shared.mode ~= "none" or (shared.editing ~= nil and shared.editing ~= false))
	then
		local ready = ctx.Compose.formula(function(use: ComposeTypes.Use): boolean
			return not use(busy) and #chosen(use) > 0
		end)
		local function nudgeAction(name: string, key: Enum.KeyCode, delta: number)
			ctx.action(root, name, { key }, ready, function()
				local keys = chosen()
				if #keys > 0 then
					begin(keys[1], nil, true)
					step(delta)
					commit()
				end
			end, { priority = 400 })
		end
		nudgeAction("MoveRowsEarlier", E.KeyCode.ButtonL1, -1)
		nudgeAction("MoveRowsLater", E.KeyCode.ButtonR1, 1)
	end
	if deletable then
		ctx.action(
			root,
			"DeleteRows",
			{ E.KeyCode.Delete, E.KeyCode.Backspace, E.KeyCode.ButtonX },
			shared.canDelete,
			function()
				shared.remove(false)
			end,
			{ priority = 400 }
		)
	end
end
