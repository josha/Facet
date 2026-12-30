--!strict
local activation = require("./activation")
local scrollLock = require("./scroll_lock")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")
local gestureOf = require("./gesture_service")
local sessionOf = require("./drag_session")
local DragTypes = require("./drag_types")
local Env = require("./environment_types")
local DragLift = require("./drag_lift")
local Shapes = require("./collection_reorder_types")

local cloneSource: (Env.DraggableSpec) -> DragTypes.SourceSpec = table.clone

return function<V, K>(
	ctx: Types.Context,
	spec: CollectionTypes.ReorderShape<V, K>,
	source: ComposeTypes.Source<{ V }>,
	keyOf: (V, number) -> K,
	controls: ComposeTypes.OrderedCollectionControls<K>,
	bodyOf: () -> ScrollingFrame,
	selection: ComposeTypes.Value<CollectionTypes.Selection<K>>,
	sort: ComposeTypes.Value<CollectionTypes.Sort?>,
	reservedSlots: Types.Input<{ K }>?,
	gesture: Shapes.Gesture<V, K>,
	moving: ComposeTypes.Value<Shapes.Move<V, K>?>,
	pointerPosition: ComposeTypes.Value<Vector2?>,
	choosingDestination: ComposeTypes.Value<boolean>,
	rowNodes: { [K]: Frame },
	lifts: { [K]: DragLift.Lift },
	liftScale: ComposeTypes.Value<number>,
	axis: (Vector2) -> number,
	scaleOf: (ScrollingFrame) -> number,
	canvasOffset: (ScrollingFrame, number) -> (),
	disarm: () -> (),
	movable: (V) -> boolean,
	itemOf: (K) -> V?,
	remainingOf: ({ V }, { [K]: boolean }) -> { K },
	place: (boolean?) -> ()
): ((K, Vector2?, boolean?, boolean?) -> (), (K) -> ({ K }, { V }), (K, number?) -> (), () -> (), (
) -> (), (K) -> ComposeTypes.ReadOnlyValue<boolean>)
	local Compose, read, readSource = ctx.Compose, ctx.read, ctx.readSource
	local V2, E = ctx.types.Vector2, ctx.types.Enum
	local gui = ctx.config.guiService
	local drag, arbiter = sessionOf(ctx), gestureOf(ctx)
	local collectionId = spec.collectionId or source
	local reorderable = spec.reorderable == true or spec.drag ~= nil
	local movingRows: { V }? = nil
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
			local nextMove: Shapes.Move<V, K> = {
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
				clearMove()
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
	return begin, carriedBy, lift, settle, cancel, leads
end
