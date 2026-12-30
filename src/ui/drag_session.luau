--!strict
local Types = require("./types")
local themeSupport = require("./theme_support")
local Drag = require("./drag_types")
local Env = require("./environment_types")
local activation = require("./activation")
local targetsOf = require("./drag_session_targets")
local gestureOf = require("./gesture_service")
local services: { [Types.Context]: Drag.Service } = setmetatable({}, { __mode = "kvs" })
local ghostModule: typeof(require("./drag_session_ghost"))? = nil
local statusModule: typeof(require("./drag_session_status"))? = nil
local worldModule: typeof(require("./drag_world_visual"))? = nil

local function payloadOf<T>(value: T, source: Env.DropDestination): unknown
	if type(value) == "function" then
		local ok, payload = pcall(value, source)
		if not ok then
			error(payload, 0)
		end
		return payload
	end
	return value
end

return function(ctx: Types.Context): Drag.Service
	if services[ctx] then
		return services[ctx]
	end
	local Compose, V2 = ctx.Compose, ctx.types.Vector2
	local current: Drag.Session? = nil
	local returning: { [Instance]: () -> () } = {}
	local initialState: Drag.Session? = nil
	local state = Compose.cell(initialState)
	local service = { state = state } :: Drag.Service
	services[ctx] = service
	local function active(): Drag.Session?
		return current
	end
	local targetSet = targetsOf(ctx, service, active)
	local targets, available, validate = targetSet.targets, targetSet.available, targetSet.validate
	local ghosts: targetsOf.GhostKit
	local status: targetsOf.StatusKit
	local prepared = false
	local createNode = ctx.runtime.host.render.createNode
	local function createScale(): UIScale
		return createNode("UIScale") :: UIScale
	end
	local function prepare()
		if prepared then
			return
		end
		local ghostFactory = ghostModule or require("./drag_session_ghost")
		local statusFactory = statusModule or require("./drag_session_status")
		ghostModule, statusModule = ghostFactory, statusFactory
		ghosts = ghostFactory(ctx, available, returning, createScale)
		status = statusFactory(ctx, service, targets, active, ghosts)
		prepared = true
	end
	local function info(target: Instance): Drag.Proposal
		local session = current :: Drag.Session
		return {
			source = session.source,
			target = (target :: unknown) :: Env.DropDestination,
			mode = session.mode,
			operation = ctx.read(targets[target].operation or "move") :: Env.DropOperation,
			position = session.position,
			hit = session.hit,
			placement = ctx.read<<Env.DropPlacement?>>(targets[target].placement),
			worldPlacement = ctx.read<<CFrame?>>(targets[target].worldPlacement),
			complete = function()
				return false
			end,
		}
	end
	local function clearDropState(target: Instance)
		target:SetAttribute("FacetDropState", nil)
		target:SetAttribute("FacetDropReason", nil)
	end
	local function markPending(session: Drag.Session, target: Instance)
		session.pending = true
		session.pendingTarget = target
		target:SetAttribute("FacetDropState", "pending")
		state:set(table.clone(session))
	end
	local function leave(session: Drag.Session)
		local target = session.target
		if target then
			clearDropState(target)
			local spec = targets[target]
			if spec and spec.feedback then
				((spec.feedback :: unknown) :: { Enabled: boolean }).Enabled = false
			end
			if spec and spec.onLeave then
				spec.onLeave(session.payload)
			end
		end
	end
	local owners = 0
	function service.own(source: Env.DropDestination)
		owners += 1
		targetSet.follow()
		Compose.cleanup(function()
			if returning[source] then
				returning[source]()
			end
			owners -= 1
			if owners == 0 and current == nil then
				if prepared then
					status.release()
				end
				targetSet.unfollow()
			end
		end)
	end
	function service.finish(accepted: boolean?, reason: string?)
		local session = current
		if not session then
			return
		end
		current = nil
		status.unschedule(session)
		if session.stopLift then
			session.stopLift()
			session.stopLift = nil
		end
		if session.stopTravel then
			session.stopTravel()
			session.stopTravel = nil
		end
		state:set(nil)
		if session.stop then
			session.stop()
		end
		leave(session)
		if session.pendingTarget and session.pendingTarget ~= session.target then
			clearDropState(session.pendingTarget)
		end
		if session.stopStatus then
			session.stopStatus()
		end
		local concluded = false
		local function conclude()
			if concluded then
				return
			end
			concluded = true
			returning[session.source] = nil
			session.source:RemoveTag("facet-drag-held")
			session.source:SetAttribute("FacetDragHeld", nil)
			if session.spec.onEnd then
				session.spec.onEnd(accepted == true, reason)
			end
		end
		if session.world then
			local stop = session.world.release(accepted == true, conclude)
			if not concluded then
				returning[session.source] = stop
			end
		elseif accepted or not session.spec.returnTravel then
			conclude()
		end
		if not session.world then
			ghosts.release(session, accepted, conclude)
		end
		if session.press and accepted == true then
			local stop: (() -> ())? = nil
			stop = assert(ctx.runtime.host.frames).onFrame(function()
				activation.release(session.press)
				if stop then
					stop()
				end
			end)
		end
		if owners == 0 and current == nil then
			targetSet.unfollow()
		end
	end
	function service.hover(target: Instance?, hit: RaycastResult?)
		if not current or current.pending then
			return
		end
		if current.target ~= target then
			leave(current)
			current.target = target
			local onEnter = target and targets[target].onEnter
			if onEnter then
				onEnter(current.payload)
			end
		end
		current.hit = hit
		current.accepted, current.reason, current.operation = false, nil, nil
		if target then
			local proposal = info(target)
			local accepted, reason = validate(target, proposal)
			current.accepted, current.reason, current.operation = accepted, reason, proposal.operation
			local dropState = if accepted then "accepted" else "rejected"
			if target:GetAttribute("FacetDropState") ~= dropState then
				target:SetAttribute("FacetDropState", dropState)
			end
			if target:GetAttribute("FacetDropReason") ~= reason then
				target:SetAttribute("FacetDropReason", reason)
			end
			local feedback = targets[target].feedback
			if feedback then
				local outline = (feedback :: unknown) :: { Enabled: boolean }
				if outline.Enabled ~= accepted then
					outline.Enabled = accepted
				end
				if feedback:IsA("UIStroke") then
					local shown = if accepted then "facet-drop-accepted" else "facet-drop-rejected"
					local hidden = if accepted then "facet-drop-rejected" else "facet-drop-accepted"
					if feedback:HasTag(hidden) then
						feedback:RemoveTag(hidden)
					end
					if not feedback:HasTag(shown) then
						themeSupport.setTag(ctx.runtime, feedback, shown, true)
					end
				end
			end
			local onUpdate = targets[target].onUpdate
			if onUpdate then
				onUpdate(current.payload, proposal, accepted, reason)
			end
		end
		if current.world then
			local spec = target and targets[target]
			local placement = spec and spec.worldPlacement
			current.world.move(
				current.position,
				if current.accepted and placement then ctx.read<<CFrame?>>(placement) else nil
			)
		end
		status.update(current)
		local shown = state:peek()
		if
			shown == nil
			or shown.source ~= current.source
			or shown.target ~= current.target
			or shown.hit ~= current.hit
			or shown.accepted ~= current.accepted
			or shown.reason ~= current.reason
			or shown.operation ~= current.operation
			or shown.pending ~= current.pending
			or shown.mode ~= current.mode
		then
			state:set(table.clone(current))
		else
			local snapshot = (shown :: unknown) :: { [string]: unknown }
			local live = (current :: unknown) :: { [string]: unknown }
			for key in snapshot do
				if live[key] == nil then
					snapshot[key] = nil
				end
			end
			for key, value in live do
				snapshot[key] = value
			end
		end
	end
	function service.update(position: Vector2)
		if not current or current.pending then
			return
		end
		current.position = position
		local ghost = current.ghost
		if ghost then
			local nextPosition = ghosts.localPoint(ghost, position)
			if ghost.Position ~= nextPosition then
				ghost.Position = nextPosition
			end
		end
		service.hover(targetSet.hitTest(position))
	end
	function service.commit(target: Instance?, position: Vector2?): boolean
		if not current or current.pending then
			return false
		end
		if position then
			current.position = position
		end
		if target == nil and current.mode == "pointer" and current.position then
			service.hover(targetSet.hitTest(current.position))
		end
		target = target or current.target
		if not target or not targets[target] then
			service.finish(false, "No destination")
			return false
		end
		local session, spec, destination = current, targets[target], target
		local proposal = info(destination)
		local accepted, reason = validate(destination, proposal)
		if not accepted then
			service.finish(false, reason)
			if spec.onReject then
				spec.onReject(session.payload, reason)
			end
			return false
		end
		local function arrive()
			if current ~= session then
				return
			end
			session.pending = false
			session.travelled = true
			service.commit(destination)
		end
		if session.world and not session.travelled then
			session.world.move(session.position, proposal.worldPlacement)
			markPending(session, destination)
			session.world.land(arrive)
			return true
		end
		if
			spec.travel
			and not session.travelled
			and session.ghost
			and ghosts.land(session, spec, destination, proposal, markPending, arrive)
		then
			return true
		end
		local completed = false
		proposal.complete = function(ok: boolean, why: string?): boolean
			if completed or current ~= session then
				return false
			end
			completed = true
			if ok then
				ok, why = validate(destination, proposal)
			end
			service.finish(ok, why)
			if not ok and spec.onReject then
				spec.onReject(session.payload, why)
			end
			return ok
		end
		session.pending = true
		session.pendingTarget = destination
		session.executing = true
		status.update(session)
		state:set(session)
		destination:SetAttribute("FacetDropState", "pending")
		local ok, result =
			pcall(spec.onDrop :: (unknown, Env.DropInfo) -> (boolean | "pending")?, session.payload, proposal)
		session.executing = false
		if not ok then
			proposal.complete(false, tostring(result))
			return false
		end
		if result ~= "pending" and not completed and current == session then
			completed = true
			service.finish(result ~= false, if result == false then "Drop rejected" else nil)
			if result == false and spec.onReject then
				spec.onReject(session.payload, "Drop rejected")
			end
		end
		return result ~= false
	end
	function service.begin(
		source: Env.DropDestination,
		spec: Drag.SourceSpec,
		mode: "pointer" | "armed",
		press: InputObject?,
		preview: (GuiObject | false)?,
		pickup: { position: Vector2, source: GuiObject }?,
		origin: Vector2?
	)
		if current then
			return
		end
		targetSet.follow()
		if returning[source] then
			returning[source]()
		end
		local payload = payloadOf(spec.payload, source)
		if payload == nil then
			return
		end
		prepare()
		local picked = if pickup then pickup.source else source
		local size = if picked:IsA("GuiObject") then picked.AbsoluteSize else V2.zero
		local offset = if pickup then pickup.position - pickup.source.AbsolutePosition else size / 2
		local lift = if spec.liftValue then spec.liftValue:peek() else spec.previewScale or 1
		local pressedLift = if spec.liftValue then lift else 1
		local anchor = V2.new(
			if size.X > 0 then math.clamp((offset.X / size.X + (pressedLift - 1) / 2) / pressedLift, 0, 1) else 0.5,
			if size.Y > 0 then math.clamp((offset.Y / size.Y + (pressedLift - 1) / 2) / pressedLift, 0, 1) else 0.5
		)
		local created: Drag.Session = {
			pickupSize = size,
			liftScale = lift,
			pickupAnchor = anchor,
			position = if mode == "pointer" and pickup
				then pickup.position
				elseif mode == "pointer" and press then V2.new(press.Position.X, press.Position.Y)
				elseif mode == "pointer" then origin
				else nil,
			source = source,
			spec = spec,
			mode = mode,
			payload = payload,
			press = press,
			origin = if spec.returnPosition
				then spec.returnPosition()
				elseif source:IsA("GuiObject") then source.AbsolutePosition + source.AbsoluteSize / 2
				else V2.zero,
		}
		current = created
		if not source:IsA("GuiObject") then
			local worldVisual = worldModule or require("./drag_world_visual")
			worldModule = worldVisual
			created.world = worldVisual(ctx, source, assert(spec.world), created.position)
		end
		status.attach(created)
		activation.consume(press)
		if preview ~= false and source:IsA("GuiObject") then
			ghosts.lift(created, source, preview or nil, lift, size)
			status.raise(created)
		end
		if spec.mark ~= false then
			themeSupport.setTag(ctx.runtime, source, "facet-drag-held", true)
			source:SetAttribute("FacetDragHeld", true)
		end
		state:set(table.clone(created))
		local onStart = spec.onStart
		if onStart then
			gestureOf(ctx).capture(source, function()
				onStart(payload, mode)
			end)
		end
		local session = current
		if not session then
			return
		end
		session.stop = assert(ctx.runtime.host.frames).onFrame(function(delta)
			if current ~= session then
				return
			end
			if spec.valid and not spec.valid() then
				service.finish(false, "The source changed")
				return
			end
			local destination = session.pendingTarget or session.target
			if destination and not available(destination) then
				service.finish(false, "The destination was removed")
				return
			end
			if session.mode == "armed" and not session.pending then
				service.hover(session.target, nil)
			elseif session.position and not session.pending then
				service.update(session.position)
			else
				status.update(session)
			end
			targetSet.autoscroll(session, delta)
		end)
	end
	function service.preview(image: GuiObject, body: ScrollingFrame, frontSize: UDim2?)
		local session = current
		if not session then
			return
		end
		ghosts.replace(session, image, body, frontSize)
		status.raise(session)
	end

	function service.register(target: Instance, spec: Drag.TargetSpec)
		local owned = (table.clone(spec) :: unknown) :: Drag.RegisteredTarget
		local feedback: (UIStroke | Highlight)? = if spec.feedback == false then nil else targetSet.outline(target)
		owned.feedback = feedback
		targetSet.add(target, owned, spec.focusTarget)
		Compose.cleanup(function()
			if current and not current.executing and current.target == target then
				service.finish(false, "The destination was removed")
			end
			targetSet.remove(target, spec.focusTarget)
		end)
	end
	service.targetOf = targetSet.ancestor
	return service
end
