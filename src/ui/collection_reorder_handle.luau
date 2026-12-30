--!strict
local activation = require("./activation")
local scrollLock = require("./scroll_lock")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local pointerOf = require("./drag_pointer")
local State = require("./collection_reorder_state")
local Pointer = require("./collection_reorder_pointer")
local TAP = 3
export type Access<V> = {
	current: ComposeTypes.ReadOnlyValue<V>,
	detector: UIDragDetector?,
	handleDetector: UIDragDetector?,
	handle: TextButton?,
	enabled: boolean?,
	rowEnabled: boolean?,
	handleEnabled: boolean?,
}
return function<V, K>(
	shared: State.Reorder<V, K>,
	pointer: Pointer.Pointer<K>,
	refresh: (Access<V>, V?) -> ()
): (
	K,
	ComposeTypes.ReadOnlyValue<V>,
	Access<V>,
	ComposeTypes.Value<boolean>?,
	boolean
) -> TextButton
	local ctx, gesture = shared.ctx, shared.gesture
	local Compose, Host = ctx.Compose, ctx.Host
	local read = ctx.read
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local moving, sort, grid = shared.moving, shared.sort, shared.grid
	local controlsShown, movable, rowKeys = shared.controlsShown, shared.movable, shared.rowKeys
	local begin, commit, movePointer = shared.begin, shared.commit, shared.movePointer
	return function(
		key: K,
		current: ComposeTypes.ReadOnlyValue<V>,
		entry: Access<V>,
		confirming: ComposeTypes.Value<boolean>?,
		unsorted: boolean
	): TextButton
		local armed = false
		local function toggle()
			if moving:peek() then
				commit()
			else
				begin(key)
			end
		end
		local lead = shared.leads(key)
		local handleDetector = Host.UIDragDetector {
			Archivable = false,
			DragStyle = if grid
				then E.UIDragDetectorDragStyle.TranslatePlane
				else E.UIDragDetectorDragStyle.TranslateLine,
			DragAxis = if shared.horizontal then V2.new(1, 0) else V2.new(0, 1),
			ResponseStyle = E.UIDragDetectorResponseStyle.CustomOffset,
			Enabled = false,
			DragStart = function(position)
				position = pointerOf(ctx, position)
				local current = moving:peek()
				gesture.origin, gesture.travel = position, 0
				gesture.pickupPosition = position
				armed = current ~= nil and current.keyboard
				if not armed then
					begin(key, position)
				end
			end,
			DragContinue = function(position)
				position = pointerOf(ctx, position)
				if gesture.origin then
					gesture.travel = math.max(gesture.travel, (position - gesture.origin).Magnitude)
				end
				if not armed or gesture.travel >= TAP then
					movePointer(position)
				end
			end,
			DragEnd = function()
				local tapped = gesture.origin ~= nil and gesture.travel < TAP
				gesture.origin = nil
				if armed then
					armed = false
					commit()
					return
				end
				if tapped then
					shared.cancel()
					toggle()
				else
					commit()
				end
			end,
		}
		local handle: TextButton
		local function activate(input: InputObject?, clicks: number?)
			if
				activation.consumed(input)
				or activation.intercepted(handle, input)
				or not movable(current:peek())
				or read(sort) ~= nil
				or not ctx.available(handle)
			then
				return
			end
			if
				input == nil
				or (
					input.UserInputType ~= E.UserInputType.MouseButton1
					and input.UserInputType ~= E.UserInputType.Touch
				)
			then
				toggle()
			end
			activation.notify(handle, input, clicks)
		end
		local handleProps: Types.TextButtonProps = {
			Name = "Move",
			Archivable = false,
			Visible = if shared.editing == nil and confirming == nil
				then true
				else function(use: ComposeTypes.Use)
					return use(controlsShown) and (confirming == nil or not use(confirming))
				end,
			AnchorPoint = V2.new(1, 0),
			Position = D2.fromScale(1, 0),
			Size = if grid then D2.fromOffset(44, 44) else D2.new(0, 44, 1, 0),
			AutomaticSize = E.AutomaticSize.None,
			Text = "",
			AutoButtonColor = false,
			Selectable = unsorted and movable(current:peek()),
			Interactable = unsorted and movable(current:peek()),
			Attributes = {
				appearance = "utility",
				controlSize = "regular",
				role = "default",
				label = "",
				selected = false,
				busy = false,
			},
			ctx.icon(function(use: ComposeTypes.Use)
				return if use(lead) then "checkmark" elseif grid then "view.grid" else "menu"
			end, {
				Name = "ReorderIcon",
				AnchorPoint = V2.new(0.5, 0.5),
				Position = D2.fromScale(0.5, 0.5),
			}),
			Activated = activate,
			handleDetector,
		}
		handle = ctx.styled(Host.TextButton(handleProps), "button")
		handle:AddTag("facet-appearance-utility")
		local effect = ctx.haptic(nil)
		if effect then
			handle.PressHapticEffect = effect
		end
		Compose.cleanup(activation.mark(handle))
		Compose.cleanup(activation.provide(handle, activate))
		rowKeys[handle] = key
		entry.handle, entry.handleDetector = handle, handleDetector
		entry.enabled, entry.handleEnabled = nil, nil
		refresh(entry)
		Compose.cleanup(function()
			if entry.handle == handle then
				entry.handle, entry.handleDetector = nil, nil
			end
		end)
		ctx.runtime.connect(handle, "InputBegan", function(value: InputObject)
			local touch = value.UserInputType == E.UserInputType.Touch
			if touch or value.UserInputType == E.UserInputType.MouseButton1 then
				gesture.pendingInput = value
				pointer.track(value)
				local move = moving:peek()
				if move and move.pointer and gesture.captured == nil then
					gesture.captured = value
					activation.consume(value)
					if touch and not gesture.releaseScrollers then
						gesture.releaseScrollers = scrollLock.holdAncestors(handle)
					end
				end
			end
		end)
		return handle
	end
end
