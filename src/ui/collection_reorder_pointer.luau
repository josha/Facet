--!strict
local activation = require("./activation")
local ComposeTypes = require("../vendor/compose/src/core")
local DragTypes = require("./drag_types")
local pointerOf = require("./drag_pointer")
local pointerFollow = require("./pointer_follow")
local multiTouch = require("./multi_touch")
local pointerService = require("./pointer_service")
local State = require("./collection_reorder_state")
local SLOP = 10
export type Pointer<K> = {
	mouseDown: (Vector2) -> (),
	press: (K, InputObject) -> (),
	finish: (InputObject) -> (),
	listen: (ScrollingFrame) -> (),
	track: (InputObject) -> (),
}
return function<V, K>(shared: State.Reorder<V, K>): Pointer<K>
	local ctx, spec, gesture = shared.ctx, shared.spec, shared.gesture
	local read = ctx.read
	local readSource = ctx.readSource
	local V2, E = ctx.types.Vector2, ctx.types.Enum
	local moving, source = shared.moving, shared.source
	local reorderable, arbiter = shared.reorderable, shared.arbiter
	local grid, pluginGui, editing = shared.grid, shared.pluginGui, shared.editing
	local disarm, begin, axis, movePointer = shared.disarm, shared.begin, shared.axis, shared.movePointer
	local cancel, commit, input = shared.cancel, shared.commit, shared.input
	local pressed: K? = nil
	local pressOrigin: Vector2? = nil
	local nativeOrigin: Vector2? = nil
	local pointerOffset = V2.new()
	local function mouseKind(value: InputObject): boolean
		return value.UserInputType == E.UserInputType.MouseButton1
	end
	local function follows(value: InputObject): boolean
		local captured = gesture.captured
		return captured ~= nil and (value == captured or (mouseKind(captured) and mouseKind(value)))
	end
	local function moved(value: InputObject, position: Vector2)
		if mouseKind(value) and gesture.pendingInput then
			arbiter.move(gesture.pendingInput, position)
		end
		if gesture.touchOrigin and value == gesture.pendingInput and value.UserInputType == E.UserInputType.Touch then
			local kind = arbiter.move(value, position)
			if kind == "drag" and gesture.touchKey ~= nil then
				local key = gesture.touchKey
				disarm()
				begin(key, position)
				movePointer(position)
				return
			end
			if kind == "scroll" or kind == "pan" or (position - gesture.touchOrigin).Magnitude > SLOP then
				disarm()
				shared.settle()
			end
			return
		end
		if follows(value) then
			if value.UserInputState == E.UserInputState.Cancel then
				cancel()
			else
				if gesture.origin then
					gesture.travel = math.max(gesture.travel, (position - gesture.origin).Magnitude)
				end
				movePointer(position)
			end
		end
	end
	local function ended(value: InputObject, cancelled: boolean)
		if gesture.gestureOwner then
			arbiter.finish(value, gesture.gestureOwner, cancelled)
		end
		if mouseKind(value) then
			pressed, pressOrigin = nil, nil
		end
		if gesture.touchOrigin and value == gesture.pendingInput then
			disarm()
		end
		if moving:peek() == nil and (value == gesture.pendingInput or mouseKind(value)) then
			shared.settle()
		end
		if follows(value) then
			if cancelled then
				cancel()
			else
				commit()
			end
		end
	end
	local following: { [InputObject]: () -> () } = {}
	local movedInOwner = ctx.Compose.bindOwner(moved)
	local finishMouse: (InputObject) -> () = function() end
	local finishedByFollow: { [InputObject]: boolean } = setmetatable({}, { __mode = "ks" })
	local endedInOwner = ctx.Compose.bindOwner(function(value: InputObject, cancelled: boolean)
		following[value] = nil
		if pluginGui and mouseKind(value) then
			finishMouse(value)
			finishedByFollow[value] = true
		end
		ended(value, cancelled)
	end)
	local function track(value: InputObject)
		if following[value] then
			return
		end
		finishedByFollow[value] = nil
		local placeholder = function() end
		following[value] = placeholder
		local stop = pointerFollow.follow(ctx, value, {
			moved = function(position: Vector2)
				if not pluginGui then
					movedInOwner(value, position)
				end
			end,
			ended = function(cancelled: boolean, _: Vector2)
				endedInOwner(value, cancelled)
			end,
		})
		if following[value] == placeholder then
			following[value] = stop
		end
	end
	pointerService.pointerOf(ctx)
	ctx.Compose.cleanup(function()
		local stops = following
		following = {}
		for _, stop in stops do
			stop()
		end
	end)
	local function mouseDown(position: Vector2)
		if pluginGui then
			nativeOrigin = position
			gesture.pickupPosition = position
			if gesture.pendingInput then
				pressOrigin = position
				pointerOffset = position - V2.new(gesture.pendingInput.Position.X, gesture.pendingInput.Position.Y)
			end
		end
	end
	local function press(key: K, value: InputObject): ()
		local at: Vector3? = value.Position
		if not reorderable or at == nil or moving:peek() ~= nil then
			return
		end
		if gesture.touchOrigin then
			return
		end
		local row = shared.rowNodes[key]
		local touch = value.UserInputType == E.UserInputType.Touch
		local options: DragTypes.SourceSpec? = nil
		if (touch or value.UserInputType == E.UserInputType.MouseButton1) and spec.drag then
			local items, keys = {}, {}
			local selected = readSource(shared.selection)
			for index, item in read(spec.selectionFrom or source) do
				local candidate = shared.keyOf(item, index)
				if shared.movable(item) and (candidate == key or (selected[key] and selected[candidate])) then
					table.insert(items, item)
					table.insert(keys, candidate)
				end
			end
			if #keys > 0 then
				options = table.clone(spec.drag(items, keys)) :: DragTypes.SourceSpec
				gesture.pressTransfer = {
					key = key,
					pointer = value,
					options = options :: DragTypes.SourceSpec,
					keys = keys,
					items = items,
				}
			elseif touch then
				return
			end
		end
		local touchOptions = if touch then options else nil
		if
			row
			and (value.UserInputType == E.UserInputType.MouseButton1 or value.UserInputType == E.UserInputType.Touch)
		then
			if
				not arbiter.begin(value, row, V2.new(at.X, at.Y), {
					pickup = if touch then (touchOptions and touchOptions.touchPickup) or "longPress" else "immediate",
					axis = (touchOptions and touchOptions.touchDragAxis)
						or (if grid then "XY" elseif shared.horizontal then "X" else "Y"),
					scroll = true,
				})
			then
				return
			end
			gesture.gestureOwner = row
		end
		if value.UserInputType == E.UserInputType.MouseButton1 then
			if pluginGui then
				activation.release(value)
			end
			pressed, pressOrigin, gesture.pendingInput = key, V2.new(at.X, at.Y), value
			track(value)
			if pluginGui and nativeOrigin then
				pressOrigin = nativeOrigin
				pointerOffset = nativeOrigin - V2.new(at.X, at.Y)
			end
			gesture.pickupPosition = pressOrigin
		elseif touch and (editing == nil or editing == false) then
			disarm()
			gesture.touchKey, gesture.touchOrigin, gesture.pendingInput = key, V2.new(at.X, at.Y), value
			track(value)
			gesture.pickupPosition = gesture.touchOrigin
			if row then
				local function hold(positions: { Vector2 }, state: Enum.UserInputState)
					if state ~= E.UserInputState.Begin or gesture.touchKey ~= key or moving:peek() ~= nil then
						return
					end
					local position = if gesture.pendingInput
						then V2.new(gesture.pendingInput.Position.X, gesture.pendingInput.Position.Y)
						elseif positions[1] then pointerOf(ctx, positions[1])
						else gesture.touchOrigin
					shared.disarm()
					if position then
						begin(key, position)
					end
				end
				local own = row.TouchLongPress:Connect(hold)
				local stopScreen = multiTouch.longPress(ctx, hold)
				gesture.touchHold = function()
					own:Disconnect()
					stopScreen()
				end
			end
		else
			return
		end
		if input and options then
			shared.lift(key, options.previewScale)
		end
	end
	local function moveMouse(position: Vector2)
		if pressed ~= nil and pressOrigin ~= nil and gesture.captured == nil then
			if
				(if grid then (position - pressOrigin).Magnitude else math.abs(axis(position) - axis(pressOrigin))) >= 6
			then
				local key = pressed
				pressed, pressOrigin = nil, nil
				begin(key, position)
				activation.consume(gesture.pendingInput)
			end
		end
		local move = moving:peek()
		if move and move.pointer and not move.keyboard then
			movePointer(position)
		end
	end
	finishMouse = function(value: InputObject)
		if value.UserInputType ~= E.UserInputType.MouseButton1 then
			return
		end
		if finishedByFollow[value] then
			finishedByFollow[value] = nil
			if pressed == nil and moving:peek() == nil then
				return
			end
		end
		if pluginGui and value == gesture.pendingInput and value.UserInputState ~= E.UserInputState.Cancel then
			moveMouse(V2.new(value.Position.X, value.Position.Y) + pointerOffset)
		end
		pressed, pressOrigin, nativeOrigin = nil, nil, nil
		pointerOffset = V2.new()
		local move = moving:peek()
		if move == nil then
			shared.settle()
		end
		if move and move.pointer and not move.keyboard then
			if value.UserInputState == E.UserInputState.Cancel then
				cancel()
			else
				commit()
			end
		end
	end
	local function listen(body: ScrollingFrame): ()
		if pluginGui then
			ctx.runtime.connect(body, "MouseMoved", function(x: number, y: number)
				moveMouse(V2.new(x, y))
			end)
			ctx.runtime.connect(pluginGui, "WindowFocusReleased", function()
				pressed, pressOrigin = nil, nil
				cancel()
			end)
		end
		if input then
			ctx.runtime.connect(input, "WindowFocusReleased", cancel)
			local touch, mouse, keyboard, gamepad =
				ctx.observe.TouchEnabled(input),
				ctx.observe.MouseEnabled(input),
				ctx.observe.KeyboardEnabled(input),
				ctx.observe.GamepadEnabled(input)
			ctx.Compose.watch(function(use: ComposeTypes.Use)
				local move = use(moving)
				if
					move
					and (
						(
							gesture.captured
							and gesture.captured.UserInputType == E.UserInputType.Touch
							and use(touch) == false
						)
						or (gesture.captured and gesture.captured.UserInputType == E.UserInputType.MouseButton1 and use(
							mouse
						) == false)
						or (
							move.keyboard
							and use(keyboard) == false
							and use(gamepad) == false
							and (not move.tap or use(touch) == false)
						)
					)
				then
					cancel()
				end
			end)
		end
	end
	return { mouseDown = mouseDown, press = press, finish = finishMouse, listen = listen, track = track }
end
