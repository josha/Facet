--!strict
local pointerDragOf = require("./pointer_drag")
local Shared = require("./types")
local Env = require("./environment_types")
local activation = require("./activation")
local DragTypes = require("./drag_types")
local sessionOf = require("./drag_session")
local gestureOf = require("./gesture_service")
local Gesture = require("./gesture_arbitration")
local scrollLock = require("./scroll_lock")
local pointerOf = require("./drag_pointer")
local pointerFollow = require("./pointer_follow")
local outsidePress = require("./outside_press")
local pointerService = require("./pointer_service")
local liftOf = require("./drag_lift")
local worldOf = require("./drag_world")

return function(ctx: Shared.Context, UI: Env.EnvironmentControls)
	local Compose, Host, E = ctx.Compose, ctx.Host, ctx.types.Enum
	local service = sessionOf(ctx)
	local arbiter = gestureOf(ctx)
	UI.gestureArbiter = function(surface: Instance): Gesture.Binding
		assert(Compose.currentOwner() ~= nil, "Facet UI.gestureArbiter must run inside a Compose owner")
		Compose.cleanup(function()
			arbiter.cancelOwner(surface)
		end)
		return {
			begin = function(pointer, position, options)
				return arbiter.begin(pointer, surface, position, options)
			end,
			move = arbiter.move,
			claim = function(pointer, kind)
				return arbiter.claim(pointer, surface, kind)
			end,
			get = arbiter.get,
			finish = function(pointer, cancelled)
				return arbiter.finish(pointer, surface, cancelled)
			end,
		}
	end
	local input, gui = ctx.config.userInputService, ctx.config.guiService
	local function keyActivation(node: GuiObject, callback: () -> boolean): boolean
		if not activation.marked(node) then
			return false
		end
		Compose.cleanup(activation.intercept(node, function(value: unknown): boolean
			local kind = if value then (value :: InputObject).UserInputType else nil
			if kind == E.UserInputType.MouseButton1 or kind == E.UserInputType.Touch then
				return false
			end
			return callback()
		end))
		return true
	end
	UI.draggable = function(source: Env.DropDestination, spec: Env.DraggableSpec)
		assert(Compose.currentOwner() ~= nil, "Facet UI.draggable must run inside a component or Compose owner")
		assert(spec.payload ~= nil, "Facet UI.draggable needs a payload")
		if not source:IsA("GuiObject") then
			worldOf(ctx, source, spec, service)
			return
		end
		assert(
			spec.previewScale == nil or (spec.previewScale > 0 and spec.previewScale < math.huge),
			"Facet UI.draggable previewScale must be positive and finite"
		)
		assert(
			spec.touchPickup == nil or spec.touchPickup == "longPress" or spec.touchPickup == "immediate",
			"Facet UI.draggable touchPickup must be longPress or immediate"
		)
		assert(
			spec.touchDragAxis == nil
				or spec.touchDragAxis == "X"
				or spec.touchDragAxis == "Y"
				or spec.touchDragAxis == "XY",
			"Facet UI.draggable touchDragAxis must be X, Y or XY"
		)
		service.own(source)
		pointerService.pointerOf(ctx)
		local pressed: InputObject? = nil
		local origin: Vector2? = nil
		local active, dragged = false, false
		local scrolling = false
		local eligible: boolean? = nil
		local releaseScrollers: (() -> ())? = nil
		local lift = if spec.previewScale and spec.previewScale ~= 1
			then liftOf(ctx, spec.preview or source, spec.previewScale)
			else nil
		local function held(): boolean
			local current = service.state:peek()
			return current ~= nil and current.source == source
		end
		local function activateTap(): boolean
			local target: Instance? = source
			while target and target:IsA("GuiObject") do
				if activation.trigger(target, pressed, 1) then
					return true
				end
				if target:IsA("GuiButton") then
					return false
				end
				target = target.Parent
			end
			return false
		end
		local function enabled(use: Shared.Use?): boolean
			return spec.enabled == nil or ctx.read(spec.enabled, use) == true
		end
		local function unlock()
			if releaseScrollers then
				releaseScrollers()
				releaseScrollers = nil
			end
		end
		local ownedSpec: DragTypes.SourceSpec = {
			payload = spec.payload,
			enabled = spec.enabled,
			armOnTap = spec.armOnTap,
			touchPickup = spec.touchPickup,
			touchDragAxis = spec.touchDragAxis,
			statusLabels = spec.statusLabels,
			previewScale = spec.previewScale,
			preview = spec.preview,
			hitArea = spec.hitArea,
			returnTravel = spec.returnTravel,
			mark = spec.mark,
			operations = spec.operations,
			onStart = spec.onStart,
		}
		if lift then
			ownedSpec.liftValue = lift.value
			ownedSpec.liftVisual = lift.visual
			ownedSpec.liftCarry = lift.carry
		end
		ownedSpec.valid = function()
			return enabled(nil) and (spec.valid == nil or spec.valid())
		end
		ownedSpec.onEnd = function(accepted, reason)
			active = false
			if lift then
				lift.release()
			end
			unlock()
			if spec.onEnd then
				spec.onEnd(accepted, reason)
			end
		end
		local function begin(mode: "pointer" | "armed")
			service.begin(
				source,
				ownedSpec,
				mode,
				pressed,
				nil,
				if origin then { position = origin, source = source } else nil
			)
			active = held()
			if not active then
				unlock()
			end
			dragged = true
		end
		local function lock()
			if not releaseScrollers then
				releaseScrollers = scrollLock.holdAncestors(source)
			end
		end
		local function contact(position: Vector2): Vector2
			return if pressed and pressed.UserInputType == E.UserInputType.Touch
				then ctx.types.Vector2.new(pressed.Position.X, pressed.Position.Y)
				else position
		end
		local pointerInput = pointerDragOf(ctx)
		local detector = Host.UIDragDetector {
			Name = "FacetDragDetector",
			Archivable = false,
			DragStyle = E.UIDragDetectorDragStyle.TranslatePlane,
			ResponseStyle = E.UIDragDetectorResponseStyle.CustomOffset,
			Enabled = function(use)
				return enabled(use) and pointerInput(use) and ctx.effectiveInput()(use) ~= "Touch"
			end,
			DragStart = function(position)
				origin = if eligible == false then nil else pointerOf(ctx, position)
			end,
			DragContinue = function(position)
				position = pointerOf(ctx, position)
				if not active and origin and (position - origin).Magnitude >= 6 and enabled(nil) then
					local touch = pressed ~= nil and pressed.UserInputType == E.UserInputType.Touch

					if not touch and (pressed == nil or arbiter.move(pressed, position) == "drag") then
						lock()
						begin("pointer")
					end
				end
				if active then
					service.update(position)
				end
			end,
			DragEnd = function(position)
				if pressed then
					arbiter.finish(pressed, source, pressed.UserInputState == E.UserInputState.Cancel)
				end
				position = pointerOf(ctx, position)
				local tap = origin ~= nil and not dragged and (position - origin).Magnitude < 6
				origin = nil
				if active then
					service.update(position)
					service.commit(nil)
				elseif tap and enabled(nil) then
					if activateTap() then
						activation.consume(pressed)
					end
				end
			end,
		}
		detector.Parent = source
		local function moved(position: Vector2)
			local value = pressed
			if value == nil then
				return
			end
			local kind = arbiter.move(value, position)
			if not active and kind == "drag" and enabled(nil) then
				lock()
				begin("pointer")
			elseif kind == "scroll" or kind == "pan" then
				scrolling = true
				if lift then
					lift.release()
				end
			end
			if active then
				service.update(position)
			end
		end
		local armPending: InputObject? = nil
		local left: { [InputObject]: boolean } = setmetatable({}, { __mode = "k" })
		local function arm(value: InputObject)
			if
				eligible == true
				and enabled(nil)
				and not activation.consumed(value)
				and not dragged
				and not scrolling
				and not active
				and service.state:peek() == nil
			then
				begin("armed")
			end
		end
		local frames = ctx.runtime.host.frames
		local stopFallback: (() -> ())? = nil
		local stopRelease: (() -> ())? = nil
		local function cancelFallback()
			local stop, release = stopFallback, stopRelease
			stopFallback, stopRelease = nil, nil
			if stop then
				stop()
			end
			if release then
				release()
			end
		end
		Compose.cleanup(cancelFallback)
		local function armNow(value: InputObject)
			armPending = nil
			cancelFallback()
			arm(value)
			if not held() and lift then
				lift.release()
			end
		end
		local fallbackInOwner = Compose.bindOwner(function(value: InputObject)
			if armPending == value then
				armNow(value)
			else
				cancelFallback()
			end
		end)
		local function finished(value: InputObject, cancelled: boolean, at: Vector2)
			if value ~= pressed then
				return
			end
			arbiter.finish(value, source, cancelled)
			if cancelled then
				origin, eligible = nil, false
				dragged, scrolling = true, true
				activation.consume(value)
				if held() then
					service.finish(false, "Cancelled")
				end
			end
			if active then
				if value.UserInputType == E.UserInputType.Touch then
					service.update(at)
				end
				service.commit(nil)
			end
			if spec.armOnTap and not cancelled and value.UserInputType == E.UserInputType.Touch then
				if left[value] then
					arm(value)
				else
					armPending = value
					cancelFallback()
					stopRelease = outsidePress.observe(ctx, function(event: InputObject, _: boolean, phase)
						if phase == "End" and event == value then
							fallbackInOwner(value)
						end
					end)
					if frames then
						stopFallback = frames.onFrame(function()
							fallbackInOwner(value)
						end)
					end
				end
			end
			if armPending ~= value and not held() and lift then
				lift.release()
			end
		end
		local movedInOwner = Compose.bindOwner(moved)
		local stopFollow: (() -> ())? = nil
		local finishedInOwner = Compose.bindOwner(function(value: InputObject, cancelled: boolean, at: Vector2)
			stopFollow = nil
			finished(value, cancelled, at)
		end)
		local function unfollow()
			local stop = stopFollow
			stopFollow = nil
			if stop then
				stop()
			end
		end
		local function follow(value: InputObject)
			unfollow()
			local stop = pointerFollow.follow(ctx, value, {
				moved = movedInOwner,
				ended = function(cancelled: boolean, at: Vector2)
					finishedInOwner(value, cancelled, at)
				end,
			})
			if
				pressed == value
				and value.UserInputState ~= E.UserInputState.End
				and value.UserInputState ~= E.UserInputState.Cancel
			then
				stopFollow = stop
			end
		end
		Compose.cleanup(unfollow)
		ctx.runtime.connect(source, "InputEnded", function(value: InputObject)
			if armPending == value then
				armNow(value)
			elseif value.UserInputType == E.UserInputType.Touch and value == pressed then
				left[value] = true
			end
		end)
		ctx.runtime.connect(source, "InputBegan", function(value: InputObject)
			if value.UserInputType == E.UserInputType.MouseButton1 or value.UserInputType == E.UserInputType.Touch then
				eligible = false
				armPending = nil
				cancelFallback()
				left[value] = nil
				activation.renew(value)
				if active or activation.consumed(value) then
					return
				end
				local at = ctx.types.Vector2.new(value.Position.X, value.Position.Y)
				local hit = spec.hitArea or source
				local offset, size = at - hit.AbsolutePosition, hit.AbsoluteSize
				if spec.hitArea and (offset.X < 0 or offset.Y < 0 or offset.X >= size.X or offset.Y >= size.Y) then
					return
				end
				if
					not enabled(nil)
					or not arbiter.begin(value, source, at, {
						pickup = if value.UserInputType == E.UserInputType.Touch
							then spec.touchPickup or "longPress"
							else "immediate",
						axis = spec.touchDragAxis or "XY",
						scroll = source:FindFirstAncestorWhichIsA("ScrollingFrame") ~= nil,
					})
				then
					return
				end
				eligible = true
				activation.release(value)
				pressed, dragged, scrolling = value, false, false
				origin = at
				if lift then
					lift.press()
				end
				follow(value)
			end
		end)
		ctx.runtime.connect(source, "TouchLongPress", function(positions: { Vector2 }, phase: Enum.UserInputState)
			if phase ~= E.UserInputState.Begin or not enabled(nil) or active or spec.touchPickup == "immediate" then
				return
			end
			if not pressed or not arbiter.claim(pressed, source, "drag") then
				return
			end
			lock()
			begin("pointer")
			if positions[1] then
				service.update(contact(pointerOf(ctx, positions[1])))
			end
		end)
		if input then
			ctx.runtime.connect(input, "WindowFocusReleased", function()
				unfollow()
				arbiter.cancelOwner(source)
				pressed = nil
				if lift then
					lift.release()
				end
				if held() then
					service.finish(false, "Window lost focus")
				end
			end)
		end
		local selected = if gui then ctx.selection.observe() else nil
		if selected then
			Compose.watch(function(use)
				local target = use(selected)
				local current = service.state:peek()
				if current and current.source == source and current.mode == "armed" then
					service.hover(service.targetOf(target), nil)
				end
			end)
		end
		local function pickUp(): boolean
			if service.state:peek() ~= nil or not enabled(nil) then
				return false
			end
			if lift then
				lift.press()
			end
			begin("armed")
			if not held() and lift then
				lift.release()
			end
			return true
		end
		if not keyActivation(source, pickUp) then
			ctx.action(source, "DragPickUp", { E.KeyCode.Return, E.KeyCode.ButtonA }, function(use)
				local node = if selected then use(selected) else nil
				return use(service.state) == nil
					and enabled(use)
					and node ~= nil
					and (node == source or node:IsDescendantOf(source))
			end, function()
				pickUp()
			end, { priority = 250 })
		end
		ctx.action(source, "DragCancel", { E.KeyCode.Escape, E.KeyCode.ButtonB }, function(use)
			local current = use(service.state)
			return current ~= nil and current.source == source
		end, function()
			service.finish(false, "Cancelled")
		end, { priority = 250 })
		Compose.cleanup(function()
			arbiter.cancelOwner(source)
			if held() then
				service.finish(false, "The source was removed")
			end
			unlock()
		end)
	end
	UI.dropTarget = function(target: Env.DropDestination, spec: Env.DropTargetSpec)
		assert(Compose.currentOwner() ~= nil, "Facet UI.dropTarget must run inside a component or Compose owner")
		assert(type(spec.onDrop) == "function", "Facet UI.dropTarget needs onDrop")
		service.register(target, (spec :: unknown) :: DragTypes.TargetSpec)
		local focusTarget = spec.focusTarget or (if target:IsA("GuiObject") then target else nil)
		if not focusTarget then
			return
		end
		local function drop(position: Vector2?): boolean
			local current = service.state:peek()
			if not current or current.mode ~= "armed" then
				return false
			end
			service.commit(target, position)
			return true
		end
		ctx.runtime.connect(focusTarget, "InputBegan", function(value: InputObject)
			if value.UserInputType == E.UserInputType.MouseButton1 or value.UserInputType == E.UserInputType.Touch then
				if drop(if value.Position then ctx.types.Vector2.new(value.Position.X, value.Position.Y) else nil) then
					activation.consume(value)
				end
			end
		end)
		local function dropAtFocus(): boolean
			return drop(nil)
		end
		if not keyActivation(focusTarget, dropAtFocus) then
			local selected = if gui then ctx.selection.observe() else nil
			ctx.action(focusTarget, "DragDrop", { E.KeyCode.Return, E.KeyCode.ButtonA }, function(use)
				local current = use(service.state)
				return current ~= nil and current.mode == "armed" and selected ~= nil and use(selected) == focusTarget
			end, function()
				drop(nil)
			end, { priority = 250 })
		end
	end
end
