--!strict
local ControlTypes = require("./control_types")
local policy = require("./collection_policy")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")
local gestureOf = require("./gesture_service")
local sessionOf = require("./drag_session")
local Env = require("./environment_types")
local reducedMotion = require("./motion").reduced
local DragLift = require("./drag_lift")
local Shapes = require("./collection_reorder_types")
local createSession = require("./collection_reorder_session")
local createSteps = require("./collection_reorder_steps")

local rawField = (rawget :: unknown) :: (unknown, unknown) -> unknown
export type Move<V, K> = Shapes.Move<V, K>
export type Gesture<V, K> = Shapes.Gesture<V, K>
export type Reorder<V, K> = Shapes.Reorder<V, K>
return function<V, K>(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	spec: CollectionTypes.ReorderShape<V, K>,
	source: ComposeTypes.Source<{ V }>,
	keyOf: (V, number) -> K,
	controls: ComposeTypes.OrderedCollectionControls<K>,
	bodyOf: () -> ScrollingFrame,
	selection: ComposeTypes.Value<CollectionTypes.Selection<K>>,
	sort: ComposeTypes.Value<CollectionTypes.Sort?>,
	editing: Types.ValueBoolean?,
	grid: boolean?,
	location: (({ K }, number) -> (boolean, number, K?))?,
	instantLayout: boolean?,
	reservedSlots: Types.Input<{ K }>?
): Reorder<V, K>
	local Compose = ctx.Compose
	local read = ctx.read
	local readSource = ctx.readSource
	local V2, E = ctx.types.Vector2, ctx.types.Enum
	local moving = Compose.cell<<Move<V, K>?>>(nil)
	local noPointer: Vector2? = nil
	local pointerPosition = Compose.cell(noPointer)
	local active = Compose.formula(function(use: ComposeTypes.Use): boolean
		return use(moving) ~= nil
	end)
	local keyboard = Compose.formula(function(use: ComposeTypes.Use): boolean
		local move = use(moving)
		return move ~= nil and move.keyboard
	end)
	local choosingDestination = Compose.cell(false)
	local incoming = Compose.cell<<Env.DropInsertion?>>(nil)
	local reorderable = spec.reorderable == true or spec.drag ~= nil
	local drag = sessionOf(ctx)
	local arbiter = gestureOf(ctx)
	local collectionId = spec.collectionId or source
	local rowNodes: { [K]: Frame } = {}
	local place: (boolean?) -> () = function() end
	local function placeRows(accepted: boolean?): ()
		place(accepted)
	end
	local deletable = spec.deletable == true
	local preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput>? = if ctx.config.userInputService
		then ctx.observe.PreferredInput(ctx.config.userInputService)
		else nil
	local controlsShown = Compose.formula(function(use: ComposeTypes.Use): boolean
		local kind = if preferred then use(preferred) else nil
		return kind == nil or read(editing, use) == true
	end)

	local mode = spec.selectionMode or (if spec.selection or spec.onSelectionChange then "single" else "none")
	local marked = spec.selectionIndicator ~= false and (mode == "multiple" or (mode ~= "none" and not deletable))
	local minusShown = deletable and not marked
	local markShown = Compose.formula(function(use: ComposeTypes.Use): boolean
		return marked
			and read(editing, use) == true
			and (preferred == nil or use(preferred) ~= E.PreferredInput.KeyboardAndMouse)
	end)
	local leading = Compose.formula(function(use: ComposeTypes.Use): number
		return if (minusShown and use(controlsShown)) or use(markShown) then 44 else 0
	end)
	local trailing = Compose.formula(function(use: ComposeTypes.Use): number
		return if reorderable and use(controlsShown) then 44 else 0
	end)
	local header = Compose.formula(function(use: ComposeTypes.Use): number
		local kind = if preferred then use(preferred) else nil
		local reserved = editing ~= nil
			and (marked or reorderable or deletable)
			and (kind == E.PreferredInput.Touch or kind == E.PreferredInput.Gamepad)
		return if grid then math.max(use(leading), use(trailing), if reserved then 44 else 0) else 0
	end)
	local motionReduced = reducedMotion(ctx)
	local horizontal = spec.direction == "horizontal"
	local function axis(position: Vector2): number
		return if horizontal then position.X else position.Y
	end

	local function crossAxis(position: Vector2): number
		return if horizontal then position.Y else position.X
	end

	local owner = assert(Compose.currentOwner())
	local unitSize: ComposeTypes.ReadOnlyValue<Vector2>? = nil
	local function scaleOf(body: ScrollingFrame): number
		if unitSize == nil then
			local candidate = body:FindFirstChild("LayoutUnit")
			if candidate and candidate:IsA("GuiObject") then
				unitSize = Compose.withOwner(owner, function()
					return ctx.observe.AbsoluteSize(candidate)
				end)
			end
		end
		local scale = if unitSize then unitSize:peek().X else 0
		return if scale > 0 then scale else 1
	end
	local function alongBody(body: ScrollingFrame, position: Vector2): number
		return (axis(position) - axis(body.AbsolutePosition)) / scaleOf(body)
	end
	local function canvasOffset(body: ScrollingFrame, value: number): ()
		body.CanvasPosition = if horizontal
			then V2.new(value, body.CanvasPosition.Y)
			else V2.new(body.CanvasPosition.X, value)
	end
	local input = ctx.config.userInputService
	local gesture: Gesture<V, K> = {
		captured = nil,
		lastTap = nil,
		pendingInput = nil,
		pickupPosition = nil,
		origin = nil,
		travel = 0,
		keyboardTarget = nil,
		touchKey = nil,
		touchOrigin = nil,
		pressTransfer = nil,
		releaseScrollers = nil,
		gestureOwner = nil,
	}
	local rowKeys: { [Instance]: K } = setmetatable({}, { __mode = "ks" })
	local gui = ctx.config.guiService
	local focus: ComposeTypes.ReadOnlyValue<GuiObject?> = if gui and gui.GetPropertyChangedSignal
		then ctx.selection.observe()
		else Compose.cell<<GuiObject?>>(nil)
	local function disarm()
		gesture.touchKey, gesture.touchOrigin = nil, nil
		if gesture.touchHold then
			gesture.touchHold()
			gesture.touchHold = nil
		end
	end
	Compose.cleanup(disarm)
	local lifts: { [K]: DragLift.Lift } = {}
	local liftScale = Compose.cell(1)
	local function movable(item: V): boolean
		return policy.allows(spec.movable, item) and not policy.disabled(spec.disabled, item)
	end
	local sourceIndex = if spec.selectionFrom ~= nil or reservedSlots ~= nil
		then Compose.formula(function(use: ComposeTypes.Use): { [K]: V }
			local result: { [K]: V } = {}
			for index, item in read(spec.selectionFrom or source, use) do
				result[keyOf(item, index)] = item
			end
			return result
		end)
		else nil
	local function itemOf(key: K): V?
		if sourceIndex then
			return sourceIndex:peek()[key]
		end
		local index = assert(controls.indexOfKey)(key)
		return if index then readSource(source)[index] else nil
	end
	local function recall(payload: unknown, use: ComposeTypes.Use?): K?
		if reservedSlots == nil or type(payload) ~= "table" then
			return nil
		end
		local keys = rawField(payload, "keys")
		local wanted = if type(keys) == "table" then rawField(keys, 1) else nil
		local key: K? = nil
		for _, candidate in read<<{ K }>>(reservedSlots, use) do
			if candidate == wanted then
				key = candidate
				break
			end
		end
		if key == nil then
			return nil
		end
		local session = if use then use(drag.state) else drag.state:peek()
		local live = if use then use(assert(sourceIndex)) else assert(sourceIndex):peek()
		return if live[key] == nil or (session ~= nil and session.source == bodyOf()) then key else nil
	end
	local function slotGap(payload: unknown, insertion: Env.DropInsertion, use: ComposeTypes.Use?): (number?, number?)
		if reservedSlots == nil then
			return nil, nil
		end
		local keys = if type(payload) == "table" then rawField(payload, "keys") else nil
		if type(keys) == "table" and #keys > 1 then
			return nil, nil
		end
		local live = if use then use(assert(sourceIndex)) else assert(sourceIndex):peek()
		local slots = read(reservedSlots, use)
		local before = insertion.beforeKey
		local target: number? = nil
		if before ~= nil then
			for _, key in slots do
				if key == before then
					target = assert(controls.indexOfKey)(key)
					break
				end
			end
		else
			local last = 0
			for index, key in slots do
				if live[key] ~= nil then
					last = index
				end
			end
			target = last + 1
		end
		if target == nil then
			return nil, nil
		end
		local empty: number? = nil
		for index, key in slots do
			if live[key] == nil and (empty == nil or math.abs(index - target) < math.abs(empty - target)) then
				empty = index
			end
		end
		return target, empty
	end
	local function remainingOf(rows: { V }, included: { [K]: boolean }): { K }
		local remaining: { K } = {}
		for index, item in rows do
			local key = keyOf(item, index)
			if not included[key] then
				table.insert(remaining, key)
			end
		end
		return remaining
	end
	local begin, carriedBy, lift, settle, cancel, leads = createSession(
		ctx,
		spec,
		source,
		keyOf,
		controls,
		bodyOf,
		selection,
		sort,
		reservedSlots,
		gesture,
		moving,
		pointerPosition,
		choosingDestination,
		rowNodes,
		lifts,
		liftScale,
		axis,
		scaleOf,
		canvasOffset,
		disarm,
		movable,
		itemOf,
		remainingOf,
		placeRows
	)
	local slotAt, commitLocal, commit, movePointer, setPointerSlot, step = createSteps(
		ctx,
		spec,
		source,
		keyOf,
		controls,
		bodyOf,
		grid,
		location,
		drag,
		moving,
		pointerPosition,
		axis,
		scaleOf,
		canvasOffset,
		movable,
		remainingOf,
		placeRows
	)
	local pluginGui = ctx.config.inputParent
	if pluginGui and not pluginGui:IsA("PluginGui") then
		pluginGui = nil
	end
	local function chosen(use: ComposeTypes.Use?, selectedOnly: boolean?, allSelected: boolean?): { K }
		local keys, selected = {}, readSource(selection, use)
		for index, item in read(if allSelected then spec.selectionFrom or source else source, use) do
			local key = keyOf(item, index)
			if selected[key] then
				table.insert(keys, key)
			end
		end
		if #keys == 0 and not selectedOnly and read(editing, use) == true then
			local body = bodyOf()
			local at: Instance? = if use then use(focus) else focus:peek()
			if at and not at:IsDescendantOf(body) then
				at = nil
			end
			while at and at ~= body and #keys == 0 do
				local key = rowKeys[at]
				if key == nil then
					for _, node in at:GetChildren() do
						key = rowKeys[node]
						if key ~= nil then
							break
						end
					end
				end
				if key ~= nil then
					table.insert(keys, key)
				end
				at = at.Parent
			end
		end
		return keys
	end
	local function deletes(selectedOnly: boolean?): (ComposeTypes.Use?) -> boolean
		return function(use: ComposeTypes.Use?): boolean
			if not selectedOnly then
				local at: Instance? = ctx.readSource(focus, use)
				while at do
					if at:GetAttribute("FacetSelectionOwner") == true then
						if at ~= bodyOf() then
							return false
						end
						break
					end
					at = at.Parent
				end
			end
			return deletable
				and (if use then use(moving) else moving:peek()) == nil
				and #chosen(use, selectedOnly, true) > 0
		end
	end
	local canDelete, canDeleteSelected = deletes(false), deletes(true)
	local function remove(selectedOnly: boolean?): ()
		local keys = {}
		for _, key in chosen(nil, selectedOnly, true) do
			for index, item in read(spec.selectionFrom or source) do
				if
					keyOf(item, index) == key
					and policy.allows(spec.rowDeletable, item)
					and not policy.disabled(spec.disabled, item)
				then
					table.insert(keys, key)
				end
			end
		end
		if #keys > 0 and spec.onDelete then
			spec.onDelete(keys)
		end
	end
	return {
		ctx = ctx,
		UI = UI,
		spec = spec,
		source = source,
		keyOf = keyOf,
		controls = controls,
		bodyOf = bodyOf,
		selection = selection,
		sort = sort,
		editing = editing,
		grid = grid,
		location = location,
		instantLayout = instantLayout,
		reservedSlots = reservedSlots,
		gesture = gesture,
		moving = moving,
		active = active,
		keyboard = keyboard,
		pointerPosition = pointerPosition,
		choosingDestination = choosingDestination,
		incoming = incoming,
		reorderable = reorderable,
		drag = drag,
		arbiter = arbiter,
		collectionId = collectionId,
		rowNodes = rowNodes,
		deletable = deletable,
		preferred = preferred,
		controlsShown = controlsShown,
		mode = mode,
		marked = marked,
		minusShown = minusShown,
		markShown = markShown,
		leading = leading,
		trailing = trailing,
		header = header,
		motionReduced = motionReduced,
		horizontal = horizontal,
		axis = axis,
		crossAxis = crossAxis,
		scaleOf = scaleOf,
		alongBody = alongBody,
		canvasOffset = canvasOffset,
		input = input,
		rowKeys = rowKeys,
		gui = gui,
		focus = focus,
		pluginGui = pluginGui,
		disarm = disarm,
		lifts = lifts,
		liftScale = liftScale,
		lift = lift,
		settle = settle,
		cancel = cancel,
		movable = movable,
		leads = leads,
		itemOf = itemOf,
		remainingOf = remainingOf,
		carriedBy = carriedBy,
		slotAt = slotAt,
		recall = recall,
		slotGap = slotGap,
		begin = begin,
		commitLocal = commitLocal,
		commit = commit,
		movePointer = movePointer,
		setPointerSlot = setPointerSlot,
		place = placeRows,
		setPlacement = function(layout)
			place = layout
		end,
		step = step,
		chosen = chosen,
		canDelete = canDelete,
		canDeleteSelected = canDeleteSelected,
		remove = remove,
	}
end
