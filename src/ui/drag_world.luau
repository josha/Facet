--!strict
local Types = require("./types")
local Env = require("./environment_types")
local Drag = require("./drag_types")
local gestureOf = require("./gesture_service")
local activation = require("./activation")
local multiTouch = require("./multi_touch")
local outsidePress = require("./outside_press")
local pointerFollow = require("./pointer_follow")
local pointerService = require("./pointer_service")

return function(ctx: Types.Context, source: BasePart | Model, spec: Env.DraggableSpec, service: Drag.Service)
	local options = assert(spec.world, "Facet world draggable needs world.plane")
	assert(options.focusTarget, "Facet world draggable needs world.focusTarget")
	assert(
		options.lift == nil or (options.lift >= 0 and options.lift < math.huge),
		"Facet world lift must be finite and nonnegative"
	)
	local function anchored(part: BasePart)
		assert(part.Anchored, "Facet world draggable parts must be anchored")
	end
	if source:IsA("BasePart") then
		anchored(source)
	end
	for _, part in source:GetDescendants() do
		if part:IsA("BasePart") then
			anchored(part)
		end
	end
	local Compose, E, V2 = ctx.Compose, ctx.types.Enum, ctx.types.Vector2
	local input, gui = ctx.config.userInputService, ctx.config.guiService
	local arbiter = gestureOf(ctx)
	local pointer = pointerService.pointerOf(ctx)
	type Press = { key: unknown, object: InputObject?, contact: pointerService.Contact?, touch: boolean }
	local press: Press? = nil
	local detected = false
	local heldMouse: InputObject? = nil
	local hits: { [InputObject]: () -> () } = {}
	local function release()
		press = nil
	end
	local function held(): boolean
		local session = service.state:peek()
		return session ~= nil and session.source == source
	end
	local function dragging(): boolean
		local session = service.state:peek()
		return session ~= nil and session.source == source and session.mode == "pointer"
	end
	Compose.watch(function(use)
		local session = use(service.state)
		if session == nil or session.source ~= source then
			arbiter.cancelOwner(source)
		end
	end)
	local function enabled(use: Types.Use?): boolean
		return (spec.enabled == nil or ctx.read(spec.enabled, use)) and (spec.valid == nil or spec.valid())
	end
	local owned: Drag.SourceSpec = {
		payload = spec.payload,
		world = options,
		enabled = spec.enabled,
		statusLabels = spec.statusLabels,
		operations = spec.operations,
		onStart = spec.onStart,
	}
	owned.valid = function()
		return source.Parent ~= nil and enabled(nil)
	end
	owned.onEnd = function(accepted, reason)
		arbiter.cancelOwner(source)
		release()
		if spec.onEnd then
			spec.onEnd(accepted, reason)
		end
	end
	service.own(source)
	local function positionOf(value: InputObject): Vector2
		return V2.new(value.Position.X, value.Position.Y)
	end
	local function at(value: Press): Vector2
		local contact = value.contact
		return if contact then contact.origin else positionOf(assert(value.object))
	end
	local function fromInput(value: InputObject): Press
		return { key = value, object = value, touch = value.UserInputType == E.UserInputType.Touch }
	end
	local function cancelled(value: Press): boolean
		local contact = value.contact
		if contact then
			return contact.state == "Cancel"
		end
		return assert(value.object).UserInputState == E.UserInputState.Cancel
	end
	local function begin(mode: "pointer" | "armed", value: Press?)
		if service.state:peek() or not enabled(nil) then
			return
		end
		if value and value.contact then
			service.begin(source, owned, mode, nil, false, nil, at(value))
		else
			service.begin(source, owned, mode, if value then value.object else nil, false)
		end
	end
	local function pointerHit(position: Vector2): boolean
		local players = ctx.config.services.Players
		local player = players and players.LocalPlayer
		local playerGui = player and player:FindFirstChildWhichIsA("PlayerGui")
		if playerGui then
			for _, node in playerGui:GetGuiObjectsAtPosition(position.X, position.Y) do
				local transparency = node:GetStyled("BackgroundTransparency")
				if
					node:GetAttribute("FacetDropPassThrough") ~= true
					and (
						node.Active
						or node:IsA("GuiButton")
						or node:IsA("TextBox")
						or (type(transparency) == "number" and transparency < 1)
					)
				then
					return false
				end
			end
		end
		local world = ctx.config.services.Workspace
		local camera = world and world.CurrentCamera
		if not camera then
			return false
		end
		local ray = camera:ScreenPointToRay(position.X, position.Y)
		local hit = assert(world):Raycast(ray.Origin, ray.Direction * 10000)
		return hit ~= nil and (rawequal(hit.Instance, source) or hit.Instance:IsDescendantOf(source))
	end
	local function embodied(): boolean
		local players = ctx.config.services.Players
		local player = players and players.LocalPlayer
		return player ~= nil and player.Character ~= nil
	end
	local function claim(value: Press): boolean
		local position = at(value)
		if not pointerHit(position) then
			return false
		end
		if
			not arbiter.begin(value.key, source, position, { pickup = "immediate" })
			or not arbiter.claim(value.key, source, "drag")
		then
			return false
		end
		press = value
		activation.consume(value.key)
		return true
	end
	local function began(value: Press, processed: boolean)
		local session = service.state:peek()
		local current = press
		if
			session
			and session.source == source
			and session.mode == "pointer"
			and value.touch
			and current ~= nil
			and not current.touch
		then
			press = value
			return
		end
		if (not processed or detected) and enabled(nil) and service.state:peek() == nil and pointerHit(at(value)) then
			press = value
			if (detected or not embodied()) and claim(value) then
				begin("pointer", value)
			end
		end
	end
	local function changed(value: Press, position: Vector2)
		if
			options.hitArea
			and not held()
			and service.state:peek() == nil
			and enabled(nil)
			and arbiter.move(value.key, position) == "drag"
		then
			activation.consume(value.key)
			begin("pointer", value)
		end
		if dragging() then
			service.update(position)
		end
	end
	local function ended(value: Press, position: Vector2, cancel: boolean)
		if dragging() then
			if cancel then
				service.finish(false, "Cancelled")
			else
				if value.touch then
					service.update(position)
				end
				service.commit(nil)
			end
		end
		arbiter.cancelOwner(source)
		release()
		detected = false
	end
	local function hitMouse(): boolean
		for value in hits do
			if value.UserInputType == E.UserInputType.MouseButton1 then
				return true
			end
		end
		return false
	end
	local detector = ctx.Host.DragDetector {
		Name = "FacetWorldDragDetector",
		RunLocally = true,
		DragStyle = E.DragDetectorDragStyle.TranslatePlane,
		ResponseStyle = E.DragDetectorResponseStyle.Custom,
		PermissionPolicy = E.DragDetectorPermissionPolicy.Everybody,
		Axis = options.plane.UpVector,
		MaxActivationDistance = options.maxActivationDistance,
		Enabled = function(use)
			local session = use(service.state)
			return enabled(use)
				and (session == nil or (session.source == source and session.mode == "pointer" and not session.pending))
		end,
		DragStart = function()
			if service.state:peek() then
				return
			end
			detected = true
			if not press then
				local contact = pointer.held("Primary")
				local mouse = heldMouse
				if contact then
					claim({ key = contact, contact = contact, touch = false })
				elseif mouse and mouse.UserInputState == E.UserInputState.Begin then
					claim(fromInput(mouse))
				end
			end
			local current = press
			if current and claim(current) then
				begin("pointer", current)
			end
		end,
		DragEnd = function()
			detected = false
			if held() then
				local current = press
				if current and cancelled(current) then
					service.finish(false, "Cancelled")
				else
					service.commit(nil)
				end
			end
			arbiter.cancelOwner(source)
			release()
		end,
	}
	detector.Parent = source
	local area = options.hitArea
	if area then
		local moved = Compose.bindOwner(function(value: InputObject, position: Vector2)
			local current = press
			if value.UserInputType == E.UserInputType.Touch and current and current.object == value then
				changed(current, position)
			end
		end)
		local finished = Compose.bindOwner(function(value: InputObject, cancel: boolean, position: Vector2)
			hits[value] = nil
			local current = press
			if current and current.object == value then
				ended(current, position, cancel)
			end
		end)
		ctx.runtime.connect(
			area,
			"InputBegan",
			Compose.bindOwner(function(value: InputObject)
				if
					value.UserInputType ~= E.UserInputType.MouseButton1
					and value.UserInputType ~= E.UserInputType.Touch
				then
					return
				end
				local previous = hits[value]
				if previous then
					previous()
				end
				hits[value] = function() end
				if
					service.state:peek() == nil
					and enabled(nil)
					and arbiter.begin(value, source, positionOf(value), { pickup = "immediate" })
				then
					press = fromInput(value)
				end
				local stop = pointerFollow.follow(ctx, value, {
					moved = function(position: Vector2)
						moved(value, position)
					end,
					ended = function(cancel: boolean, position: Vector2)
						finished(value, cancel, position)
					end,
				})
				if hits[value] then
					hits[value] = stop
				end
			end)
		)
		Compose.cleanup(function()
			local stops = hits
			hits = {}
			for _, stop in stops do
				stop()
			end
		end)
	end
	Compose.cleanup(pointer.pressed(function(contact: pointerService.Contact)
		if contact.button == "Primary" and not hitMouse() then
			began({ key = contact, contact = contact, touch = false }, false)
		end
	end))
	Compose.cleanup(pointer.released(function(contact: pointerService.Contact)
		local current = press
		if current and current.key == contact then
			ended(current, contact.position, contact.state == "Cancel")
		end
	end))
	local function hovered(position: Vector2)
		local current = press
		if current and not current.touch then
			changed(current, position)
		end
	end
	local lastMouse = pointer.mouse:peek()
	Compose.watch(function(use)
		local position = use(pointer.mouse)
		if position and position ~= lastMouse then
			lastMouse = position
			hovered(position)
		end
	end)
	Compose.watch(function(use)
		if use(pointer.live) then
			return
		end
		Compose.cleanup(outsidePress.movement(ctx, hovered))
	end)
	Compose.cleanup(outsidePress.observe(ctx, function(value: InputObject, processed: boolean, phase)
		if value.UserInputType ~= E.UserInputType.MouseButton1 or hits[value] then
			return
		end
		if phase == "Begin" then
			if processed or not pointer.live:peek() then
				heldMouse = value
				began(fromInput(value), processed)
			end
			return
		end
		if heldMouse == value then
			heldMouse = nil
		end
		local current = press
		if current and current.object == value then
			ended(current, positionOf(value), value.UserInputState == E.UserInputState.Cancel)
		end
	end))
	Compose.cleanup(multiTouch.contacts(ctx, function(value: InputObject, processed: boolean, phase)
		local current = press
		if hits[value] then
			return
		elseif phase == "Begin" then
			began(fromInput(value), processed)
		elseif current and current.object == value then
			if phase == "Change" then
				changed(current, positionOf(value))
			else
				ended(current, positionOf(value), value.UserInputState == E.UserInputState.Cancel)
			end
		end
	end))
	if input then
		ctx.runtime.connect(input, "WindowFocusReleased", function()
			arbiter.cancelOwner(source)
			release()
			detected = false
			if held() then
				service.finish(false, "Window lost focus")
			end
		end)
	end
	local focus = options.focusTarget
	local selected = if gui then ctx.selection.observe() else nil
	if focus then
		local function pickUp(): boolean
			begin("armed", nil)
			return held()
		end
		Compose.cleanup(activation.intercept(focus, pickUp))
		ctx.action(focus, "WorldDragPickUp", { E.KeyCode.Return, E.KeyCode.ButtonA }, function(use)
			return use(service.state) == nil and enabled(use) and selected ~= nil and use(selected) == focus
		end, function()
			pickUp()
		end, { priority = 250 })
	end
	if selected then
		Compose.watch(function(use)
			local target = use(selected)
			local session = service.state:peek()
			if session and session.source == source and session.mode == "armed" then
				service.hover(service.targetOf(target), nil)
			end
		end)
	end
	ctx.action(focus or source, "WorldDragCancel", { E.KeyCode.Escape, E.KeyCode.ButtonB }, function(use)
		local session = use(service.state)
		return session ~= nil and session.source == source
	end, function()
		service.finish(false, "Cancelled")
	end, { priority = 250 })
	Compose.cleanup(function()
		arbiter.cancelOwner(source)
		if held() then
			service.finish(false, "The source was removed")
		end
	end)
end
