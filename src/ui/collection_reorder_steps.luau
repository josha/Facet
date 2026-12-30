--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local CollectionTypes = require("./collection_types")
local DragTypes = require("./drag_types")
local Shapes = require("./collection_reorder_types")
local Types = require("./types")

return function<V, K>(
	ctx: Types.Context,
	spec: CollectionTypes.ReorderShape<V, K>,
	source: ComposeTypes.Source<{ V }>,
	keyOf: (V, number) -> K,
	controls: ComposeTypes.OrderedCollectionControls<K>,
	bodyOf: () -> ScrollingFrame,
	grid: boolean?,
	location: (({ K }, number) -> (boolean, number, K?))?,
	drag: DragTypes.Service,
	moving: ComposeTypes.Value<Shapes.Move<V, K>?>,
	pointerPosition: ComposeTypes.Value<Vector2?>,
	axis: (Vector2) -> number,
	scaleOf: (ScrollingFrame) -> number,
	canvasOffset: (ScrollingFrame, number) -> (),
	movable: (V) -> boolean,
	remainingOf: ({ V }, { [K]: boolean }) -> { K },
	place: (boolean?) -> ()
): ((Shapes.Move<V, K>, number, ComposeTypes.Use?) -> (ComposeTypes.Placement, boolean), (
	{ K },
	number
) -> (), (...unknown) -> (), (Vector2) -> (), ((Vector2) -> number?) -> (), (number, boolean?) -> ())
	local readSource = ctx.readSource
	local pointerSlot: (Vector2) -> number? = function()
		return nil
	end
	local function slotAt(
		move: Shapes.Move<V, K>,
		slot: number,
		use: ComposeTypes.Use?
	): (ComposeTypes.Placement, boolean)
		local candidate = move.remaining[slot + 1]
		local index = if candidate then assert(controls.indexOfKey)(candidate) else #readSource(source, use)
		return assert(controls.placementOf)(index or 1), not candidate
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
	local function setPointerSlot(slotAt: (Vector2) -> number?): ()
		pointerSlot = slotAt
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
	return slotAt, commitLocal, commit, movePointer, setPointerSlot, step
end
