--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local ZoomTravelProps = require("./zoom_travel_props")
local arbiterOf = require("./gesture_service")
local scrollLock = require("./scroll_lock")
local activation = require("./activation")
local multiTouch = require("./multi_touch")
local outsidePress = require("./outside_press")
local pointerFollow = require("./pointer_follow")
local pointerService = require("./pointer_service")
local targets = require("./zoom_view_targets")

export type View = {
	spec: ZoomTravelProps.ZoomViewProps,
	root: ScrollingFrame,
	canvas: Frame,
	unit: ComposeTypes.ReadOnlyValue<number>,
	zoom: Shared.Value<number>,
	ramp: ComposeTypes.Ramp<number>,
	maximum: number,
	contacts: { [InputObject]: boolean },
	capturedContacts: { [InputObject]: boolean },
	scale: () -> number,
	extent: () -> Vector2,
	window: () -> Vector2,
	bounds: () -> (number, number),
	enabled: () -> boolean,
	capture: (Vector2?) -> (),
	request: (number, boolean?, boolean?, Vector2?) -> boolean,
	pan: (Vector2) -> (),
	render: (number) -> (),
}

return function(ctx: Shared.Context, view: View): (() -> (boolean, Vector2), (Vector2) -> (), () -> ())
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local V2, E = ctx.types.Vector2, ctx.types.Enum
	local input, gui = ctx.config.userInputService, ctx.config.guiService
	local spec, root, canvas, unit = view.spec, view.root, view.canvas, view.unit
	local zoom, ramp, maximum = view.zoom, view.ramp, view.maximum
	local contacts, capturedContacts = view.contacts, view.capturedContacts
	local scale, extent, window, bounds = view.scale, view.extent, view.window, view.bounds
	local enabled, capture, request = view.enabled, view.capture, view.request
	local pan, render = view.pan, view.render
	local arbiter = arbiterOf(ctx)
	local effectiveInput = ctx.effectiveInput()
	local pointer = pointerService.pointerOf(ctx)
	local mouseAt: Vector2? = pointer.mouse:peek()
	local stick = V2.zero
	local function positive(value: number): boolean
		return value > 0 and value < math.huge
	end
	local press: InputObject? = nil
	local mouseOrigin, mouseCanvas = V2.zero, V2.zero
	local mousePanning = false
	local function moveMouse(position: Vector2)
		if not enabled() then
			return
		end
		local delta = (position - mouseOrigin) / math.max(unit:peek(), 0.001)
		if not mousePanning and delta.Magnitude < 6 then
			return
		end
		mousePanning = true
		local applied = scale()
		ramp.retarget(applied, 0)
		local size, area = extent() * applied, window()
		local next = mouseCanvas - delta
		root.CanvasPosition = V2.new(
			math.clamp(next.X, 0, math.max(0, size.X - area.X)),
			math.clamp(next.Y, 0, math.max(0, size.Y - area.Y))
		)
		capture()
	end
	local detector = Host.UIDragDetector {
		Name = "ZoomPanDetector",
		DragStyle = E.UIDragDetectorDragStyle.TranslatePlane,
		ResponseStyle = E.UIDragDetectorResponseStyle.CustomOffset,
		Enabled = function(use: Shared.Use): boolean
			return ctx.read(spec.enabled, use) ~= false and effectiveInput(use) == "KeyboardAndMouse"
		end,
		DragStart = function(position: Vector2)
			if press == nil then
				mouseOrigin, mouseCanvas, mousePanning = position, root.CanvasPosition, false
			end
		end,
		DragContinue = function(position: Vector2)
			if press == nil then
				moveMouse(position)
			end
		end,
		DragEnd = function()
			mousePanning = false
		end,
	}
	detector.Parent = root
	local function inset(): Vector2
		return if gui then (gui:GetGuiInset()) else V2.zero
	end
	local releaseMouseScrollers: (() -> ())? = nil
	local wheelDirection: Vector2? = nil
	local focused = true
	local function releaseScrollers(release: () -> ())
		release()
		if ctx.read(spec.enabled) == false or ctx.read(spec.ScrollingEnabled) == false then
			root.ScrollingEnabled = false
		end
	end
	local function releaseMouse()
		local release = releaseMouseScrollers
		releaseMouseScrollers = nil
		if release then
			releaseScrollers(release)
		end
	end
	Compose.cleanup(releaseMouse)
	local pinchActive = false
	local releasePinchScrollers: (() -> ())? = nil
	local function releasePinch()
		local release = releasePinchScrollers
		releasePinchScrollers = nil
		if release then
			releaseScrollers(release)
		end
	end
	Compose.cleanup(releasePinch)
	local suppressed: { [GuiButton]: boolean } = {}
	local suppressing = false
	local restorePending = false
	local function restoreButtons()
		suppressing, restorePending = false, false
		for button in suppressed do
			button.Active = true
		end
		table.clear(suppressed)
	end
	local function suppressButton(node: Instance)
		if suppressing and node:IsA("GuiButton") and node.Active then
			suppressed[node] = true
			node.Active = false
		end
	end
	runtime.connect(root, "DescendantAdded", suppressButton)
	runtime.connect(root, "DescendantRemoving", function(node: Instance)
		if node:IsA("GuiButton") and suppressed[node] then
			suppressed[node] = nil
			node.Active = true
		end
	end)
	Compose.cleanup(restoreButtons)
	local pinchStart = 1
	local lastTap: { at: number, point: Vector2 }? = nil
	local pressPoint = V2.zero
	local moved = false
	local boardTap = false
	local function localPoint(point: Vector2): Vector2
		return (point - root.AbsolutePosition) / math.max(unit:peek(), 0.001)
	end
	local function inside(point: Vector2): boolean
		local localAt = localPoint(point)
		local area = window()
		return localAt.X >= 0 and localAt.Y >= 0 and localAt.X < area.X and localAt.Y < area.Y
	end
	local function overPoint(point: Vector2): boolean
		if pinchActive then
			return false
		end
		if not focused or not input or ctx.read(spec.enabled) == false or not root.Visible or not root.Interactable then
			return false
		end
		if not inside(point) then
			return false
		end
		return targets.exposes(root, point)
	end
	local function overMouse(point: Vector2?): boolean
		local at = point or mouseAt
		return effectiveInput() == "KeyboardAndMouse" and at ~= nil and overPoint(at)
	end
	local function canWheelPan(delta: Vector2): boolean
		local size, area, position = extent() * scale(), window(), root.CanvasPosition
		local limit = V2.new(math.max(0, size.X - area.X), math.max(0, size.Y - area.Y))
		return (delta.X < 0 and position.X > 0.5)
			or (delta.X > 0 and position.X < limit.X - 0.5)
			or (delta.Y < 0 and position.Y > 0.5)
			or (delta.Y > 0 and position.Y < limit.Y - 0.5)
	end
	local function refreshMouse()
		if overMouse(nil) and (wheelDirection == nil or canWheelPan(wheelDirection)) then
			if not releaseMouseScrollers then
				releaseMouseScrollers = scrollLock.holdAncestors(canvas)
				root:ResetScrollVelocity()
			end
		else
			releaseMouse()
		end
	end
	local function now(): number
		local frames = runtime.host.frames
		return if frames then frames.now() else os.clock()
	end
	local function repeatsTap(at: number): boolean
		local prior = lastTap
		return prior ~= nil
			and at - prior.at <= ctx.metric("controls.zoom.doubleTapSeconds")
			and (pressPoint - prior.point).Magnitude <= ctx.metric("controls.zoom.doubleTapDistance")
	end
	local function beginPointer(event: InputObject)
		if event.UserInputType == E.UserInputType.Touch or event.UserInputType == E.UserInputType.MouseButton1 then
			if event == press then
				return
			end
			if restorePending then
				restoreButtons()
			end
			press, pressPoint, moved = event, V2.new(event.Position.X, event.Position.Y), false
			boardTap = targets.ownsPoint(root, pressPoint, true)
			if boardTap and enabled() and repeatsTap(now()) then
				activation.consume(event)
				suppressing, restorePending = true, false
				for _, node in root:GetDescendants() do
					suppressButton(node)
				end
			end
			contacts[event] = true
			arbiter.begin(event, root, pressPoint, { scroll = event.UserInputType == E.UserInputType.Touch })
			if event.UserInputType == E.UserInputType.MouseButton1 then
				mouseOrigin, mouseCanvas, mousePanning = pressPoint, root.CanvasPosition, false
			end
		end
	end
	local function finishPress(event: InputObject, cancelled: boolean, at: Vector2)
		contacts[event] = nil
		capturedContacts[event] = nil
		if event ~= press then
			return
		end
		press, mousePanning = nil, false
		restorePending = suppressing
		local decision = arbiter.get(event)
		local kind = arbiter.finish(event, root, cancelled)
		if decision and decision.owner ~= root then
			lastTap = nil
			return
		end
		if
			moved
			or not boardTap
			or not inside(at)
			or kind == "scroll"
			or kind == "pan"
			or cancelled
			or not enabled()
		then
			lastTap = nil
			return
		end
		local moment = now()
		if repeatsTap(moment) then
			capture(localPoint(pressPoint))
			local minimum = bounds()
			request(if scale() > minimum + 0.001 then minimum else spec.doubleTapZoom or math.min(maximum, minimum * 2))
			lastTap = nil
		else
			lastTap = { at = moment, point = pressPoint }
		end
	end
	local function touchMoved(event: InputObject, at: Vector2)
		if event == press and (at - pressPoint).Magnitude >= 6 then
			arbiter.move(event, at)
			moved, lastTap = true, nil
		end
	end
	local function mouseMoved(point: Vector2)
		mouseAt = point
		wheelDirection = nil
		refreshMouse()
		local current = press
		if current and current.UserInputType == E.UserInputType.MouseButton1 then
			local kind = arbiter.move(current, point)
			local decision = arbiter.get(current)
			if kind == "pan" and decision and decision.owner == root then
				moved, lastTap = true, nil
				moveMouse(point)
			end
		end
	end
	local function wheeled(event: InputObject)
		local point = V2.new(event.Position.X, event.Position.Y)
		mouseAt = point
		local control = ctx.modifiers.of(event, "Control")
		local distance = -event.Position.Z * ctx.metric("controls.zoom.panStep")
		local horizontal = ctx.modifiers.of(event, "Shift")
		wheelDirection = if control then nil else (if horizontal then V2.new(distance, 0) else V2.new(0, distance))
		refreshMouse()
		if overMouse(point) and enabled() then
			if control then
				capture(localPoint(point))
				request(zoom:peek() * ctx.metric("controls.zoom.stepRatio") ^ event.Position.Z)
			elseif wheelDirection and canWheelPan(wheelDirection) then
				ramp.retarget(scale(), 0)
				pan(wheelDirection)
				render(0)
			end
		end
	end
	local follows: { [InputObject]: () -> () } = {}
	local finished = Compose.bindOwner(function(event: InputObject, cancelled: boolean, at: Vector2)
		follows[event] = nil
		finishPress(event, cancelled, at)
	end)
	local followed = Compose.bindOwner(function(event: InputObject, at: Vector2)
		if event.UserInputType == E.UserInputType.Touch then
			touchMoved(event, at)
		end
	end)
	local function track(event: InputObject)
		contacts[event] = true
		if follows[event] then
			return
		end
		follows[event] = function() end
		local stop = pointerFollow.follow(ctx, event, {
			moved = function(at: Vector2)
				followed(event, at)
			end,
			ended = function(cancelled: boolean, at: Vector2)
				finished(event, cancelled, at)
			end,
		})
		if follows[event] then
			follows[event] = stop
		end
	end
	Compose.cleanup(function()
		local stops = follows
		follows = {}
		for _, stop in stops do
			stop()
		end
	end)
	local pressedOn = Compose.bindOwner(function(node: GuiObject?, event: InputObject)
		if event.UserInputType ~= E.UserInputType.Touch and event.UserInputType ~= E.UserInputType.MouseButton1 then
			return
		end
		track(event)
		if node == root or overPoint(V2.new(event.Position.X, event.Position.Y)) then
			beginPointer(event)
		end
	end)
	runtime.connect(
		root,
		"InputBegan",
		Compose.bindOwner(function(event: InputObject)
			if event.UserInputType == E.UserInputType.MouseWheel then
				wheeled(event)
			else
				pressedOn(root, event)
			end
		end)
	)
	runtime.connect(
		root,
		"InputChanged",
		Compose.bindOwner(function(event: InputObject)
			if event.UserInputType == E.UserInputType.MouseWheel then
				wheeled(event)
			end
		end)
	)
	Compose.cleanup(
		outsidePress.observe(
			ctx,
			Compose.bindOwner(function(event: InputObject, _processed: boolean, phase: outsidePress.Phase)
				local kind = event.UserInputType
				if phase ~= "Begin" or (kind ~= E.UserInputType.Touch and kind ~= E.UserInputType.MouseButton1) then
					return
				end
				if not inside(V2.new(event.Position.X, event.Position.Y)) then
					return
				end
				pressedOn(nil, event)
				if event == press and suppressing then
					activation.consume(event)
				end
			end)
		)
	)
	local lastMouse = mouseAt
	Compose.watch(function(use: Shared.Use)
		local at = use(pointer.mouse)
		if at and at ~= lastMouse then
			lastMouse = at
			mouseMoved(at)
		end
	end)
	Compose.watch(function(use: Shared.Use)
		if use(pointer.live) then
			return
		end
		Compose.cleanup(outsidePress.movement(ctx, mouseMoved))
	end)
	Compose.cleanup(
		multiTouch.pinch(
			ctx,
			function(points: { Vector2 }, ratio: number, _velocity: number, state: Enum.UserInputState)
				if not enabled() or #points < 2 then
					pinchActive = false
					releasePinch()
					return
				end
				local centre = (points[1] + points[2]) / 2 - inset()
				if state == E.UserInputState.Begin then
					pinchActive = inside(points[1] - inset()) and inside(points[2] - inset())
					pinchStart = scale()
					capture(localPoint(centre))
					if pinchActive then
						releaseMouse()
						if not releasePinchScrollers then
							releasePinchScrollers = scrollLock.holdAncestors(canvas)
						end
						root:ResetScrollVelocity()
					end
					return
				end
				if pinchActive and positive(ratio) then
					if request(pinchStart * ratio, true, nil, localPoint(centre)) then
						render(0)
					end
					moved = true
					lastTap = nil
				end
				if state == E.UserInputState.End or state == E.UserInputState.Cancel then
					pinchActive = false
					releasePinch()
				end
			end
		)
	)
	if input then
		runtime.connect(input, "WindowFocused", function()
			focused = true
		end)
		runtime.connect(input, "WindowFocusReleased", function()
			focused = false
			restoreButtons()
			releaseMouse()
			releasePinch()
			arbiter.cancelOwner(root)
			table.clear(contacts)
			table.clear(capturedContacts)
			press, lastTap, pinchActive, stick = nil, nil, false, V2.zero
		end)
	end
	Compose.cleanup(function()
		arbiter.cancelOwner(root)
	end)
	return function(): (boolean, Vector2)
		if restorePending then
			restoreButtons()
		end
		refreshMouse()
		if ctx.read(spec.enabled) == false then
			pinchActive = false
			releasePinch()
		end
		return pinchActive, stick
	end, function(value: Vector2)
		stick = V2.new(value.X, -value.Y)
	end, function()
		stick = V2.zero
	end
end
