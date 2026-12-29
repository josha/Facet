--!strict
local ControlTypes = require("./control_types")
local policy = require("./collection_policy")
local activation = require("./activation")
local scrollLock = require("./scroll_lock")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")
local gestureOf = require("./gesture_service")
local arbitration = require("./gesture_arbitration")
local sessionOf = require("./drag_session")
local DragTypes = require("./drag_types")
local Env = require("./environment_types")
local reducedMotion = require("./motion").reduced
local DragLift = require("./drag_lift")

local rawField = (rawget :: unknown) :: (unknown, unknown) -> unknown
local cloneSource: (Env.DraggableSpec) -> DragTypes.SourceSpec = table.clone
export type Move<V, K> = {
	preview: GuiObject?,
	key: K,
	keys: { K },
	included: { [K]: boolean },
	remaining: { K },
	slot: ComposeTypes.Value<number>,
	pointer: boolean,
	keyboard: boolean,
	tap: boolean,
	navigationCross: number?,
}
export type Gesture<V, K> = {
	captured: InputObject?,
	lastTap: { key: K, position: Vector2, at: number }?,
	pendingInput: InputObject?,
	pickupPosition: Vector2?,
	origin: Vector2?,
	travel: number,
	keyboardTarget: TextButton?,
	touchKey: K?,
	touchOrigin: Vector2?,
	touchHold: (() -> ())?,
	pressTransfer: { key: K, pointer: InputObject, options: DragTypes.SourceSpec, keys: { K }, items: { V } }?,
	releaseScrollers: (() -> ())?,
	gestureOwner: GuiObject?,
}
export type Reorder<V, K> = {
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
	reservedSlots: Types.Input<{ K }>?,
	gesture: Gesture<V, K>,
	moving: ComposeTypes.Value<Move<V, K>?>,
	active: ComposeTypes.ReadOnlyValue<boolean>,
	keyboard: ComposeTypes.ReadOnlyValue<boolean>,
	pointerPosition: ComposeTypes.Value<Vector2?>,
	choosingDestination: ComposeTypes.Value<boolean>,
	incoming: ComposeTypes.Value<Env.DropInsertion?>,
	reorderable: boolean,
	drag: DragTypes.Service,
	arbiter: arbitration.Arbiter,
	collectionId: unknown,
	rowNodes: { [K]: Frame },
	deletable: boolean,
	preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput>?,
	controlsShown: ComposeTypes.Value<boolean>,
	mode: string,
	marked: boolean,
	minusShown: boolean,
	markShown: ComposeTypes.Value<boolean>,
	leading: ComposeTypes.Value<number>,
	trailing: ComposeTypes.Value<number>,
	header: ComposeTypes.Value<number>,
	motionReduced: (ComposeTypes.Use?) -> boolean,
	horizontal: boolean,
	axis: (Vector2) -> number,
	crossAxis: (Vector2) -> number,
	scaleOf: (ScrollingFrame) -> number,
	alongBody: (ScrollingFrame, Vector2) -> number,
	canvasOffset: (ScrollingFrame, number) -> (),
	input: UserInputService?,
	rowKeys: { [Instance]: K },
	gui: GuiService?,
	focus: ComposeTypes.ReadOnlyValue<GuiObject?>,
	pluginGui: Instance?,
	disarm: () -> (),
	lifts: { [K]: DragLift.Lift },
	liftScale: ComposeTypes.Value<number>,
	lift: (K, number?) -> (),
	settle: () -> (),
	cancel: () -> (),
	movable: (V) -> boolean,
	leads: (K) -> ComposeTypes.ReadOnlyValue<boolean>,
	itemOf: (K) -> V?,
	remainingOf: ({ V }, { [K]: boolean }) -> { K },
	carriedBy: (K) -> ({ K }, { V }),
	slotAt: (Move<V, K>, number, ComposeTypes.Use?) -> (ComposeTypes.Placement, boolean),
	recall: (unknown, ComposeTypes.Use?) -> K?,
	slotGap: (unknown, Env.DropInsertion, ComposeTypes.Use?) -> (number?, number?),
	begin: (K, Vector2?, boolean?, boolean?) -> (),
	commitLocal: ({ K }, number) -> (),
	commit: (...unknown) -> (),
	movePointer: (Vector2) -> (),
	setPointerSlot: ((Vector2) -> number?) -> (),
	place: (boolean?) -> (),
	setPlacement: ((boolean?) -> ()) -> (),
	step: (number, boolean?) -> (),
	chosen: (ComposeTypes.Use?, boolean?, boolean?) -> { K },
	canDelete: (ComposeTypes.Use?) -> boolean,
	canDeleteSelected: (ComposeTypes.Use?) -> boolean,
	remove: (boolean?) -> (),
}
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
	local movingRows: { V }? = nil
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
	local stopLocal: () -> () = function() end
	local pointerSlot: (Vector2) -> number? = function()
		return nil
	end
	local place: (boolean?) -> () = function() end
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
	local lifted: K? = nil
	local function settle()
		local key = lifted
		lifted = nil
		local raised = if key ~= nil then lifts[key] else nil
		if raised then
			raised.release()
		end
	end
	local function lift(key: K, scale: number?)
		settle()
		local raised = lifts[key]
		if raised == nil or scale == nil or scale == 1 then
			return
		end
		liftScale:set(scale)
		lifted = key
		raised.press()
	end
	local function clearMove()
		if gesture.gestureOwner then
			arbiter.cancelOwner(gesture.gestureOwner)
			gesture.gestureOwner = nil
		end
		local move, selected = moving:peek(), gui and ctx.selection.get()
		local restore = move ~= nil and move.keyboard and selected == gesture.keyboardTarget
		gesture.captured = nil
		gesture.pressTransfer = nil
		disarm()
		settle()
		if gesture.releaseScrollers then
			gesture.releaseScrollers()
			gesture.releaseScrollers = nil
		end
		if restore and move and gui then
			ctx.selection.set(nil)
			local index = assert(controls.indexOfKey)(move.key)
			if index then
				local body = bodyOf()
				canvasOffset(
					body,
					assert(controls.offsetOf)(index, "center", axis(body.AbsoluteWindowSize) / scaleOf(body))
				)
			end
		end
		moving:set(nil)
		movingRows = nil
		place(false)
		pointerPosition:set(nil)
		if move and move.preview then
			move.preview:Destroy()
		end
		if restore and move and gui then
			local row = rowNodes[move.key]
			local handle = row and row:FindFirstChild("Move")
			if handle and handle:IsA("GuiObject") and handle.Visible then
				ctx.selection.set(handle)
			end
		end
	end
	stopLocal = clearMove
	local function cancel()
		local session = drag.state:peek()
		if session and session.executing then
			return
		end
		if session and session.source == bodyOf() then
			drag.finish(false, "Cancelled")
		end
		clearMove()
	end
	Compose.cleanup(cancel)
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
	local function slotAt(move: Move<V, K>, slot: number, use: ComposeTypes.Use?): (ComposeTypes.Placement, boolean)
		local candidate = move.remaining[slot + 1]
		local index = if candidate then assert(controls.indexOfKey)(candidate) else #readSource(source, use)
		return assert(controls.placementOf)(index or 1), not candidate
	end
	local function carriedBy(key: K): ({ K }, { V })
		local keys: { K }, items: { V } = {}, {}
		local selected = readSource(selection)
		for index, item in read(spec.selectionFrom or source) do
			local candidate = keyOf(item, index)
			if movable(item) and (candidate == key or (selected[key] and selected[candidate])) then
				table.insert(keys, candidate)
				table.insert(items, item)
				if not selected[key] then
					break
				end
			end
		end
		return keys, items
	end
	local function begin(key: K, position: Vector2?, quiet: boolean?, tap: boolean?): ()
		gesture.lastTap = nil
		local session = drag.state:peek()
		if session and session.source ~= bodyOf() then
			return
		end
		if
			not reorderable
			or readSource(sort) ~= nil
			or (not spec.onReorder and not spec.drag)
			or (position ~= nil and gesture.captured ~= nil and moving:peek() ~= nil)
		then
			return
		end
		if position and gesture.pendingInput then
			local node = rowNodes[key]
			local decision = arbiter.get(gesture.pendingInput)
			if decision and (decision.owner ~= node or (decision.kind ~= "pending" and decision.kind ~= "drag")) then
				return
			end
			if node then
				if not decision then
					arbiter.begin(
						gesture.pendingInput,
						node,
						gesture.pickupPosition or position,
						{ pickup = "immediate" }
					)
				end
				if not arbiter.claim(gesture.pendingInput, node, "drag") then
					return
				end
				gesture.gestureOwner = node
			end
		end
		local rows = readSource(source)
		for index, item in rows do
			if keyOf(item, index) == key then
				if not movable(item) then
					return
				end
				break
			end
		end
		local keys: { K }, items: { V } = carriedBy(key)
		local prepared = if position ~= nil or tap then gesture.pressTransfer else nil
		if prepared and (prepared.key ~= key or prepared.pointer ~= gesture.pendingInput) then
			prepared = nil
		end
		if prepared then
			keys = table.clone(prepared.keys)
			items = table.clone(prepared.items)
		end
		local indices: { [K]: boolean } = {}
		for _, carried in keys do
			indices[carried] = true
		end
		local remaining: { K } = {}
		local before, started = 0, false
		for index, item in rows do
			local candidate = keyOf(item, index)
			if indices[candidate] then
				started = true
			else
				table.insert(remaining, candidate)
				if not started then
					before += 1
				end
			end
		end
		if #keys > 0 then
			local supplied: Env.DraggableSpec = if prepared
				then prepared.options
				elseif spec.drag then spec.drag(items, keys)
				else {
					payload = { collection = collectionId, keys = keys, items = items },
					operations = { "move" },
				}
			if tap and not supplied.armOnTap then
				return
			end
			local live = gesture.pendingInput ~= nil
				and gesture.pendingInput.UserInputState ~= E.UserInputState.End
				and gesture.pendingInput.UserInputState ~= E.UserInputState.Cancel
			gesture.captured = if position and live then gesture.pendingInput else nil
			local row = rowNodes[key]
			if
				gesture.captured
				and gesture.captured.UserInputType == E.UserInputType.Touch
				and row
				and not gesture.releaseScrollers
			then
				gesture.releaseScrollers = scrollLock.holdAncestors(row)
			end
			activation.consume(gesture.captured)
			local nextMove: Move<V, K> = {
				preview = if supplied.preview then supplied.preview:Clone() else nil,
				key = key,
				keys = keys,
				included = indices,
				remaining = remaining,
				slot = Compose.cell(before),
				pointer = position ~= nil,
				keyboard = position == nil,
				tap = tap == true,
			}
			local valid, ended = supplied.valid, supplied.onEnd
			local options = cloneSource(supplied)
			options.mark = false
			local raised = if lifted == key then lifts[key] else nil
			if raised then
				options.liftValue = raised.value
				options.liftCarry = raised.carry
			end
			choosingDestination:set(false)
			if spec.drag and (spec.onReorder or spec.drop) then
				options.navigationHint = "Y: choose destination"
			end
			local original = rowNodes[key]
			local origin = if original then original.AbsolutePosition + original.AbsoluteSize / 2 else position
			options.returnPosition = function()
				local row = rowNodes[key]
				return if row and row.Parent then row.AbsolutePosition + row.AbsoluteSize / 2 else origin or V2.zero
			end
			options.valid = function()
				if valid and not valid() then
					return false
				end
				for _, key in keys do
					local item = itemOf(key)
					if item == nil or not movable(item) then
						return false
					end
				end
				return true
			end
			options.onEnd = function(accepted, reason)
				stopLocal()
				if ended then
					ended(accepted, reason)
				end
			end
			drag.begin(
				bodyOf(),
				options,
				if position then "pointer" else "armed",
				gesture.captured,
				false,
				if original
					then {
						position = if position
							then gesture.pickupPosition or position
							else original.AbsolutePosition + original.AbsoluteSize / 2,
						source = original,
					}
					else nil
			)
			pointerPosition:set(position)
			movingRows = rows
			moving:set(nextMove)
			if position then
				drag.update(position)
			end
			local destination = drag.state:peek()
			place(destination ~= nil and destination.target == bodyOf() and destination.accepted == true)
			if
				position == nil
				and not quiet
				and gesture.keyboardTarget
				and gesture.keyboardTarget.Visible
				and ctx.config.guiService
			then
				ctx.selection.set(gesture.keyboardTarget)
			end
		end
	end
	local function commitLocal(keys: { K }, slot: number)
		if location then
			local accepted, siblingSlot, parentKey = location(keys, slot)
			if accepted then
				assert(spec.onReorder)(keys, siblingSlot, parentKey)
			end
			return
		end
		local rows = readSource(source)
		local included: { [K]: boolean } = {}
		for _, key in keys do
			included[key] = true
		end
		local reordered = remainingOf(rows, included)
		local count = 0
		for index, item in rows do
			local key = keyOf(item, index)
			if included[key] then
				count += 1
				table.insert(reordered, slot + count, key)
			end
		end
		for index, item in rows do
			if not movable(item) and keyOf(item, index) ~= reordered[index] then
				return
			end
		end
		for index, item in rows do
			if keyOf(item, index) ~= reordered[index] then
				assert(spec.onReorder)(keys, slot)
				return
			end
		end
	end
	local function commit()
		local move = moving:peek()
		if move == nil then
			return
		end
		local session = drag.state:peek()
		if move.keyboard and (session == nil or session.target == nil) then
			drag.commit(bodyOf())
		else
			drag.commit(nil)
		end
	end
	local function movePointer(position: Vector2): ()
		local move = moving:peek()
		if move == nil then
			return
		end
		pointerPosition:set(position)
		if not move.pointer then
			local nextMove = table.clone(move)
			nextMove.pointer = true
			moving:set(nextMove)
		end
		drag.update(position)
		local session, live = drag.state:peek(), moving:peek()
		if session and session.target ~= bodyOf() and live then
			local slot = pointerSlot(position)
			if slot then
				live.slot:set(slot)
				place(nil)
			end
		end
	end
	local function step(delta: number, along: boolean?): ()
		local current = moving:peek()
		local session = drag.state:peek()
		if current and not (session and session.pending) then
			local before = current.slot:peek()
			local target = math.clamp(before + delta, 0, #current.remaining)
			if grid and along then
				local function point(slot: number): (number, number)
					local at, atEnd = slotAt(current, slot)
					return at.offset, at.crossOffset + (if atEnd then at.crossSize else 0)
				end
				local origin, across = point(before)
				across = current.navigationCross or across
				local nearest, distance = math.huge, math.huge
				target, current.navigationCross = before, across
				for slot = 0, #current.remaining do
					local offset, cross = point(slot)
					local forward, side = (offset - origin) * delta, math.abs(cross - across)
					if forward > 0 and (forward < nearest or (forward == nearest and side < distance)) then
						nearest, distance, target = forward, side, slot
					end
				end
			else
				current.navigationCross = nil
			end
			current.slot:set(target)
			local body = bodyOf()
			local at: K? = current.remaining[target + 1] or current.remaining[target]
			local index = if at then assert(controls.indexOfKey)(at) else nil
			if index then
				canvasOffset(
					body,
					assert(controls.offsetOf)(index, "center", axis(body.AbsoluteWindowSize) / scaleOf(body))
				)
			end
			if current.keyboard then
				drag.hover(body, nil)
			end
		end
	end
	Compose.watch(function(use: ComposeTypes.Use)
		local rows, order = readSource(source, use), readSource(sort, use)
		if reservedSlots then
			read(reservedSlots, use)
		end
		local move = moving:peek()
		if move then
			local found = 0
			for index, item in read(spec.selectionFrom or source, use) do
				if move.included[keyOf(item, index)] and movable(item) then
					found += 1
				end
			end
			if order ~= nil or found ~= #move.keys then
				cancel()
			elseif rows ~= movingRows then
				move = table.clone(move)
				movingRows, move.remaining = rows, remainingOf(rows, move.included)
				move.slot:set(math.min(move.slot:peek(), #move.remaining))
				moving:set(move)
			end
		end
		place(nil)
	end)
	local leadCells: { [K]: ComposeTypes.Value<boolean> } = {}
	setmetatable(leadCells, { __mode = "vs" })
	local function leads(key: K): ComposeTypes.ReadOnlyValue<boolean>
		local entry = leadCells[key]
		if entry == nil then
			local move = moving:peek()
			local made = Compose.cell(move ~= nil and move.key == key)
			leadCells[key], entry = made, made
		end
		return entry
	end
	local carried = Compose.formula(function(use: ComposeTypes.Use): { [K]: boolean }?
		local move = use(moving)
		return if move then move.included else nil
	end)
	local publishedIncluded: { [K]: boolean }? = nil
	local publishedLead: K? = nil
	local function carry(key: K, held: boolean)
		local row = rowNodes[key]
		if row then
			row:SetAttribute("FacetDragging", held)
			local cells = row:FindFirstChild("Cells")
			if cells and cells:IsA("GuiObject") then
				cells.Visible = not held
			end
		end
	end
	Compose.watch(function(use: ComposeTypes.Use)
		local included = use(carried)
		local move = moving:peek()
		local lead = if move then move.key else nil
		if lead ~= publishedLead then
			local before = if publishedLead ~= nil then leadCells[publishedLead] else nil
			local after = if lead ~= nil then leadCells[lead] else nil
			publishedLead = lead
			if before then
				before:set(false)
			end
			if after then
				after:set(true)
			end
		end
		local previous = publishedIncluded
		if included == previous then
			return
		end
		publishedIncluded = included
		if previous then
			for key in previous do
				if not (included and included[key]) then
					carry(key, false)
				end
			end
		end
		if included then
			for key, on in included do
				if on then
					carry(key, true)
				end
			end
		end
	end)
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
		setPointerSlot = function(slotAt: (Vector2) -> number?)
			pointerSlot = slotAt
		end,
		place = function(accepted)
			place(accepted)
		end,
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
