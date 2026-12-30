--!strict
local Types = require("./types")
local Drag = require("./drag_types")
local motion = require("./motion")
local travel = require("./drag_travel")
local Targets = require("./drag_session_targets")

return function(
	ctx: Types.Context,
	available: (Instance) -> boolean,
	returning: { [Instance]: () -> () },
	createScale: () -> UIScale
): Targets.GhostKit
	local Compose, V2, D2 = ctx.Compose, ctx.types.Vector2, ctx.types.UDim2
	local function motionReduced(): boolean
		local gui = ctx.config.guiService
		return motion.resolve(ctx.read(ctx.config.motionLevel), gui ~= nil and gui.ReducedMotionEnabled == true)
			~= "normal"
	end
	local function heldScale(ghost: GuiObject, value: number): (() -> (), UIScale)
		local scale = createScale()
		scale.Scale = value
		scale.Parent = ghost
		return function()
			scale:Destroy()
		end, scale
	end
	local function followLift(
		session: Drag.Session,
		ghost: GuiObject,
		transform: UIScale,
		scale: number,
		extent: Vector2,
		lift: Types.ReadOnlyValue<number>
	)
		session.stopLift = ctx.runtime.mountFragment(function()
			Compose.watch(function(use)
				local magnification = use(lift)
				transform.Scale = scale * magnification
				session.previewSize = extent * magnification
				session.liftScale = magnification
			end)
			return {}
		end, ghost)
	end
	local function nativeScale(node: Instance?): number
		local scaler = node and node:FindFirstChildWhichIsA("UIScale")
		return if scaler and scaler.Scale > 0 then scaler.Scale else 1
	end
	local function effectiveScale(node: Instance?, stop: Instance?): number
		local scale = 1
		while node and node ~= stop do
			scale *= nativeScale(node)
			node = node.Parent
		end
		return scale
	end
	local function frameOf(node: GuiObject): (Vector2, number)
		local layer = node.Parent
		local origin = if layer and layer:IsA("GuiBase2d") then layer.AbsolutePosition else V2.zero
		return origin, nativeScale(layer)
	end
	local function toLocal(origin: Vector2, scale: number, position: Vector2): UDim2
		return D2.fromOffset((position.X - origin.X) / scale, (position.Y - origin.Y) / scale)
	end
	local function localPoint(ghost: GuiObject, position: Vector2): UDim2
		local origin, scale = frameOf(ghost)
		return toLocal(origin, scale, position)
	end
	local function localExtent(ghost: GuiObject, extent: Vector2): UDim2
		local scale = nativeScale(ghost.Parent) * nativeScale(ghost)
		return D2.fromOffset(extent.X / scale, extent.Y / scale)
	end
	local function release(session: Drag.Session, accepted: boolean?, complete: () -> ())
		local waits = session.spec.returnTravel or session.travelled
		if not waits then
			complete()
		end
		local ghost = session.ghost
		if not ghost then
			if waits then
				complete()
			end
			return
		end
		local function destroy()
			if session.stopPreview then
				session.stopPreview()
			end
			ghost:Destroy()
			if waits then
				complete()
			end
		end
		if
			motionReduced()
			or (waits and session.travelled and accepted)
			or (not accepted and not available(session.source))
			or not ghost.Parent
		then
			destroy()
			return
		end
		local point = if session.spec.returnPosition
			then session.spec.returnPosition()
			elseif session.source:IsA("GuiObject") then session.source.AbsolutePosition
				+ session.source.AbsoluteSize / 2
			else session.origin
		point = (point or session.origin)
			- session.pickupSize / 2
			+ ghost.AnchorPoint
				* (assert(session.previewSize) / (session.liftScale or session.spec.previewScale or 1))
		local from, goal = ghost.Position, localPoint(ghost, point)
		local scale: UIScale?
		local stopScale: (() -> ())?
		local originalScale = 1
		if accepted or session.spec.previewScale ~= nil then
			scale = ghost:FindFirstChildWhichIsA("UIScale")
			if not scale then
				stopScale, scale = heldScale(ghost, 1)
			end
			originalScale = assert(scale).Scale
		end
		local stopMotion: (() -> ())?
		local stopped = false
		local function stop()
			if stopped then
				return
			end
			stopped = true
			returning[session.source] = nil
			if stopMotion then
				stopMotion()
			end
			if stopScale then
				stopScale()
			end
			destroy()
		end
		returning[session.source] = stop
		stopMotion = travel(ctx, assert(ghost.Parent), function(progress)
			if scale then
				scale.Scale = if accepted
					then originalScale * (1 - progress)
					else originalScale
						* (1 + (1 / (session.liftScale or session.spec.previewScale or 1) - 1) * progress)
				if not accepted then
					ghost.Position = from:Lerp(goal, progress)
				end
			else
				ghost.Position = from:Lerp(goal, progress)
			end
		end, stop)
	end
	local function lifted(session: Drag.Session, source: GuiObject, preview: GuiObject?, lift: number, size: Vector2)
		local spec = session.spec
		local layer = source:FindFirstAncestorWhichIsA("LayerCollector")
		if not layer then
			return
		end
		local liftedVisual = if lift ~= 1 and spec.liftVisual and spec.liftVisual.Visible then spec.liftVisual else nil
		local visual = liftedVisual or spec.preview or preview or source
		local ghost = visual:Clone()
		local nodes = ghost:GetDescendants()
		table.insert(nodes, ghost)
		for _, node in nodes do
			if node:IsA("GuiObject") then
				node.Interactable, node.Active, node.Selectable = false, false, false
			elseif node:IsA("UIDragDetector") then
				node.Enabled = false
			elseif node:IsA("InputContext") then
				node.Enabled = false
			end
		end
		ghost:RemoveTag("facet-drag-held")
		ghost:SetAttribute("FacetDragHeld", nil)
		ghost.Name, ghost.ZIndex, ghost.AnchorPoint = "DragGhost", 1000, session.pickupAnchor
		ghost:SetAttribute("FacetDragFeedback", true)
		ghost.Parent = layer
		assert(lift > 0 and lift < math.huge, "Facet drag previewScale must be positive and finite")
		local baseScale = effectiveScale(visual, layer) / (if liftedVisual then lift else 1)
		local capturedScale = baseScale * lift
		local scaler = ghost:FindFirstChildWhichIsA("UIScale")
		if scaler then
			scaler.Scale = capturedScale
		elseif capturedScale ~= 1 then
			session.stopPreview = heldScale(ghost, capturedScale)
		end
		local inherited = nativeScale(layer) * baseScale
		ghost.Size = D2.fromOffset(source.AbsoluteSize.X / inherited, source.AbsoluteSize.Y / inherited)
		session.previewSize = source.AbsoluteSize * lift
		ghost.Position = localPoint(ghost, session.position or session.origin)
		session.ghost = ghost
		if spec.liftValue and spec.liftCarry and session.mode ~= "armed" then
			spec.liftCarry()
		end
		local liftValue = spec.liftValue
		if liftValue then
			local transform = ghost:FindFirstChildWhichIsA("UIScale")
			if not transform then
				session.stopPreview, transform = heldScale(ghost, capturedScale)
			end
			followLift(session, ghost, assert(transform), baseScale, size, liftValue)
		end
	end
	local function land(
		session: Drag.Session,
		spec: Drag.RegisteredTarget,
		destination: Instance,
		proposal: Drag.Proposal,
		pend: (Drag.Session, Instance) -> (),
		arrive: () -> ()
	): boolean
		local ghost = assert(session.ghost)
		local reduced = motionReduced()
		local rect = if spec.landing
			then spec.landing(proposal)
			elseif destination:IsA("GuiObject") then {
				x = destination.AbsolutePosition.X,
				y = destination.AbsolutePosition.Y,
				w = destination.AbsoluteSize.X,
				h = destination.AbsoluteSize.Y,
			}
			else nil
		if not rect or reduced then
			return false
		end
		pend(session, destination)
		local from = ghost.Position
		local previewSize = session.previewSize or session.pickupSize
		local lift = session.spec.previewScale or 1
		local goalExtent = V2.new(
			rect.w * (if session.pickupSize.X > 0 then previewSize.X / session.pickupSize.X else 1),
			rect.h * (if session.pickupSize.Y > 0 then previewSize.Y / session.pickupSize.Y else 1)
		) / (session.liftScale or lift)
		local goal = localPoint(ghost, V2.new(rect.x, rect.y) + ghost.AnchorPoint * goalExtent)
		local scaler = ghost:FindFirstChildWhichIsA("UIScale")
		local capturedScale = nativeScale(ghost)
		local goalScale = if session.pickupSize.X > 0
				and session.pickupSize.Y > 0
				and rect.w > 0
				and rect.h > 0
			then capturedScale / (session.liftScale or lift) * math.min(
				rect.w / session.pickupSize.X,
				rect.h / session.pickupSize.Y
			)
			else capturedScale
		if not scaler then
			local stop, created = heldScale(ghost, capturedScale)
			scaler = created
			local previous = session.stopPreview
			session.stopPreview = function()
				if previous then
					previous()
				end
				stop()
			end
		end
		local movingScale = assert(scaler)
		session.stopTravel = travel(ctx, assert(ghost.Parent), function(progress)
			movingScale.Scale = capturedScale + (goalScale - capturedScale) * progress
			ghost.Position = from:Lerp(goal, progress)
			ghost.Size = localExtent(ghost, previewSize:Lerp(goalExtent, progress))
		end, arrive)
		return true
	end
	local function replace(session: Drag.Session, image: GuiObject, body: ScrollingFrame, frontSize: UDim2?)
		local layer = body:FindFirstAncestorWhichIsA("LayerCollector")
		if not layer then
			return
		end
		if session.ghost then
			if session.stopPreview then
				session.stopPreview()
				session.stopPreview = nil
			end
			session.ghost:Destroy()
		end
		if session.stopLift then
			session.stopLift()
			session.stopLift = nil
		end
		local ghost = image:Clone()
		local size = image.Size
		local unit = body:FindFirstChild("LayoutUnit")
		local scale = if unit and unit:IsA("GuiObject") and unit.AbsoluteSize.X > 0 then unit.AbsoluteSize.X else 1
		local lift = session.spec.previewScale or 1
		assert(lift > 0 and lift < math.huge, "Facet drag previewScale must be positive and finite")
		local extent = V2.new(
			size.X.Offset * scale + size.X.Scale * body.AbsoluteWindowSize.X,
			size.Y.Offset * scale + size.Y.Scale * body.AbsoluteWindowSize.Y
		)
		ghost.Size = D2.fromOffset(extent.X / scale, extent.Y / scale)
		local front = if frontSize
			then V2.new(
				frontSize.X.Offset * scale + frontSize.X.Scale * extent.X,
				frontSize.Y.Offset * scale + frontSize.Y.Scale * extent.Y
			)
			else extent
		ghost.Name, ghost.Visible = "DragGhost", true
		ghost.AnchorPoint = V2.new(
			if extent.X > 0 then session.pickupAnchor.X * front.X / extent.X else 0.5,
			if extent.Y > 0 then session.pickupAnchor.Y * front.Y / extent.Y else 0.5
		)
		ghost:SetAttribute("FacetDragFeedback", true)
		ghost.Parent = layer
		local liftValue = session.spec.liftValue
		if liftValue then
			local stopScale, transform = heldScale(ghost, scale * liftValue:peek())
			session.stopPreview = stopScale
			followLift(session, ghost, transform, scale, extent, liftValue)
		elseif scale * lift ~= 1 then
			session.stopPreview = heldScale(ghost, scale * lift)
		end
		session.previewSize = extent * (session.liftScale or lift)
		session.armedPreview = if session.mode == "armed" then image else nil
		ghost.Position = localPoint(ghost, session.position or session.origin)
		session.ghost = ghost
		if liftValue and session.spec.liftCarry and session.mode ~= "armed" then
			session.spec.liftCarry()
		end
	end
	return {
		frameOf = frameOf,
		toLocal = toLocal,
		localPoint = localPoint,
		release = release,
		lift = lifted,
		land = land,
		replace = replace,
	}
end
