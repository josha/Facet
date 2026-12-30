--!strict
local Shared = require("./types")
local Types = require("./zoom_travel_types")
local geometry = require("./zoom_geometry")
local Motion = require("./motion")
local reducedMotion = Motion.reduced
local sessionOf = require("./drag_session")
local arbiterOf = require("./gesture_service")
local attachGestures = require("./zoom_view_gestures")
local targets = require("./zoom_view_targets")
local ControlTypes = require("./control_types")
local ZoomTravelProps = require("./zoom_travel_props")

local ZOOM_VIEW_KEYS = table.freeze({
	"contentSize",
	"content",
	"zoom",
	"focus",
	"preferredSelection",
	"minZoom",
	"maxZoom",
	"doubleTapZoom",
	"enabled",
	"controls",
	"followTransition",
})

return function(ctx: Shared.Context, UI: ControlTypes.Controls)
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	UI.ZoomView = ctx.construct("ZoomView", function(spec: ZoomTravelProps.ZoomViewProps): ScrollingFrame
		assert(type(spec.content) == "function", "Facet UI.ZoomView: content is required")
		local function positive(value: number): boolean
			return value > 0 and value < math.huge
		end
		local maximum = spec.maxZoom or 4
		assert(positive(maximum), "Facet UI.ZoomView: maxZoom must be positive and finite")
		assert(spec.minZoom == nil or positive(spec.minZoom), "Facet UI.ZoomView: minZoom must be positive and finite")
		assert(spec.minZoom == nil or spec.minZoom <= maximum, "Facet UI.ZoomView: minZoom exceeds maxZoom")
		assert(
			spec.doubleTapZoom == nil or positive(spec.doubleTapZoom),
			"Facet UI.ZoomView: doubleTapZoom must be positive and finite"
		)
		local zoom: Shared.Value<number> = spec.zoom or Compose.cell(1)
		assert(positive(zoom:peek()), "Facet UI.ZoomView: zoom must be positive and finite")
		local reduce = reducedMotion(ctx)
		local ramp = runtime.ramp(zoom:peek(), { ease = ctx.motionEase("zoom") })
		local translation = Motion.forValue(ctx, V2.zero).ramp(V2.zero, { ease = ctx.motionEase("zoom") })
		local drag = sessionOf(ctx)
		local arbiter = arbiterOf(ctx)
		local contacts: { [InputObject]: boolean } = {}
		local capturedContacts: { [InputObject]: boolean } = {}
		local capturedSource: Instance? = nil
		local root: ScrollingFrame
		local contentPoint, screenPoint = V2.zero, V2.zero
		local applied = zoom:peek()
		local deferred: number? = nil
		local frozen = false
		local frozenCanvas = V2.zero
		local measured = false
		local fittedArea: Vector2? = nil
		local proposing = false
		local applying = false
		local captureTarget: number? = nil
		local refresh: () -> (boolean, Vector2)
		local function extent(): Vector2
			local size = ctx.read<<Vector2>>(spec.contentSize)
			assert(
				positive(size.X) and positive(size.Y),
				"Facet UI.ZoomView: contentSize must have positive finite axes"
			)
			return size
		end
		extent()
		local content = spec.content()
		local scaler = Host.UIScale { Name = "ZoomScale", Scale = applied }
		local canvas = Host.Frame {
			Name = "ZoomContent",
			BackgroundTransparency = 1,
			Size = function(use: Shared.Use): UDim2
				local size = ctx.read<<Vector2>>(spec.contentSize, use)
				return D2.fromOffset(size.X, size.Y)
			end,
			scaler,
			content,
		}
		local props = ctx.props(spec, ZOOM_VIEW_KEYS, {
			Name = "ZoomView",
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutomaticCanvasSize = E.AutomaticSize.None,
			ScrollingDirection = E.ScrollingDirection.XY,
			ElasticBehavior = E.ElasticBehavior.Never,
			ScrollBarThickness = 0,
			Selectable = true,
			Active = true,
			ClipsDescendants = true,
		})
		props.ScrollingEnabled = function(use: Shared.Use): boolean
			return ctx.read(spec.enabled, use) ~= false and ctx.read(spec.ScrollingEnabled, use) ~= false
		end
		props[#props + 1] = canvas
		root = Host.ScrollingFrame(props)
		root:SetAttribute("FacetSelectionOwner", true)
		local unit = ctx.layoutUnit(root)
		local function window(): Vector2
			return root.AbsoluteWindowSize / math.max(unit:peek(), 0.001)
		end
		local function blocked(): boolean
			for pointer in contacts do
				local decision = arbiter.get(pointer)
				if decision and decision.owner ~= root and decision.owner:IsDescendantOf(root) then
					capturedContacts[pointer] = true
				end
				if
					decision
					and capturedContacts[pointer]
					and (decision.kind == "pending" or decision.kind == "drag")
				then
					return true
				end
			end
			local held = drag.state:peek()
			if held and (held.source == root or held.source:IsDescendantOf(root)) then
				capturedSource = held.source
			end
			if not held then
				capturedSource = nil
			end
			return held ~= nil and held.source == capturedSource
		end
		local function enabled(): boolean
			return ctx.read(spec.enabled) ~= false and root.Visible and not blocked()
		end
		local function bounds(): (number, number)
			local size, area = extent(), window()
			local minimum = spec.minZoom or geometry.fit(area.X, area.Y, size.X, size.Y)
			return math.min(minimum, maximum), maximum
		end
		local function clamp(value: number): number
			local minimum, max = bounds()
			return math.clamp(value, math.max(minimum, 0.001), max)
		end
		local function capture(point: Vector2?)
			translation.retarget(V2.zero, 0)
			local area, size = window(), extent()
			screenPoint = point or area / 2
			contentPoint = V2.new(
				geometry.point(
					applied,
					root.CanvasPosition.X,
					math.max(0, (area.X - size.X * applied) / 2),
					screenPoint.X
				),
				geometry.point(
					applied,
					root.CanvasPosition.Y,
					math.max(0, (area.Y - size.Y * applied) / 2),
					screenPoint.Y
				)
			)
		end
		local function focusAt(point: Vector2)
			local area, size = window(), extent()
			contentPoint, screenPoint = point, area / 2
			local x = geometry.axis(area.X, size.X, applied, contentPoint.X, screenPoint.X)
			local y = geometry.axis(area.Y, size.Y, applied, contentPoint.Y, screenPoint.Y)
			translation.retarget(V2.new(x, y) - root.CanvasPosition, 0)
		end
		local function allowRequest(): boolean
			if ctx.read(spec.enabled) == false or not root.Visible then
				return false
			end
			if arbiter.claimCamera(root) then
				local held = drag.state:peek()
				if held then
					capturedSource = held.source
				end
				return true
			end
			return not blocked()
		end
		local function request(value: number, direct: boolean?, allowed: boolean?, at: Vector2?): boolean
			assert(positive(value), "Facet UI.ZoomView: zoom must be positive and finite")
			if at then
				screenPoint = at
			end
			if not allowed and not allowRequest() then
				return false
			end
			local next = clamp(value)
			if blocked() then
				captureTarget = next
				frozen, deferred = false, nil
				root:ResetScrollVelocity()
			end
			proposing = true
			zoom:set(next)
			proposing = false
			ramp.retarget(next, if direct or reduce() then 0 else ctx.metric("motion.durations.zoom"))
			translation.retarget(V2.zero, if direct or reduce() then 0 else ctx.metric("motion.durations.zoom"))
			return true
		end
		local function fit(): boolean
			if not allowRequest() then
				return false
			end
			local area, size = window(), extent()
			if area.X <= 0 or area.Y <= 0 then
				return false
			end
			focusAt(size / 2)
			return request(geometry.fit(area.X, area.Y, size.X, size.Y), nil, true)
		end
		local function zoomTo(rect: Types.Rect): boolean
			if not allowRequest() then
				return false
			end
			local area = window()
			if area.X <= 0 or area.Y <= 0 then
				return false
			end
			local target = geometry.rectangle(area.X, area.Y, rect)
			focusAt(V2.new(rect.x + rect.w / 2, rect.y + rect.h / 2))
			return request(target, nil, true)
		end
		local function zoomAt(value: number, point: Vector2?): boolean
			if not allowRequest() then
				return false
			end
			local held = drag.state:peek()
			local focus = point
				or (
					held
					and (
						held.position
						or (
							if held.source:IsA("GuiObject")
								then held.source.AbsolutePosition + held.source.AbsoluteSize / 2
								else nil
						)
					)
				)
			capture(if focus then (focus - root.AbsolutePosition) / math.max(unit:peek(), 0.001) else nil)
			return request(value, nil, true)
		end
		local function pan(delta: Vector2)
			if not enabled() then
				return
			end
			capture()
			screenPoint -= delta
		end
		local function step(direction: number)
			if not allowRequest() then
				return
			end
			capture()
			request(zoom:peek() * ctx.metric("controls.zoom.stepRatio") ^ direction, nil, true)
		end
		local function presentation(): number
			if spec.followTransition ~= true then
				return 1
			end
			local factor = 1
			local at: Instance? = root.Parent
			while at do
				local value: unknown = at:GetAttribute("FacetTransitionZoom")
				if type(value) == "number" and value > 0 then
					factor *= value
				end
				at = at.Parent
			end
			return factor
		end
		local function render(delta: number)
			local pinchActive, stick = refresh()
			local function resume()
				local next = deferred
				deferred = nil
				if next then
					capture()
					request(next)
				end
			end
			if captureTarget and not blocked() then
				captureTarget = nil
				resume()
			end
			if blocked() and captureTarget == nil then
				if not frozen then
					frozen = true
					frozenCanvas = root.CanvasPosition
					deferred = zoom:peek()
					ramp.retarget(applied, 0)
					root:ResetScrollVelocity()
				end
				root.CanvasPosition = frozenCanvas
				return
			end
			if frozen then
				frozen = false
				resume()
			end
			if stick.Magnitude > 0 then
				pan(stick * ctx.metric("controls.zoom.panSpeed") * delta)
			end
			local value = clamp(ramp.value:peek())
			if reduce() then
				value = clamp(captureTarget or zoom:peek())
			end
			local area, size = window(), extent()
			if area.X <= 0 or area.Y <= 0 then
				return
			end
			if not measured then
				measured = true
				contentPoint, screenPoint = ctx.read<<Vector2?>>(spec.focus) or size / 2, area / 2
				local fitted = geometry.fit(area.X, area.Y, size.X, size.Y)
				if spec.zoom == nil or zoom:peek() <= fitted then
					value = clamp(fitted)
					request(value, true)
				end
			end
			local previous = fittedArea
			if previous and previous ~= area and not pinchActive then
				local before = math.min(geometry.fit(previous.X, previous.Y, size.X, size.Y), maximum)
				if zoom:peek() <= before * (1 + 1e-3) then
					contentPoint, screenPoint = size / 2, area / 2
					request(geometry.fit(area.X, area.Y, size.X, size.Y), true, true)
					value = clamp(ramp.value:peek())
				end
			end
			fittedArea = area
			local shown = value * presentation()
			local x, insetX = geometry.axis(area.X, size.X, shown, contentPoint.X, screenPoint.X)
			local y, insetY = geometry.axis(area.Y, size.Y, shown, contentPoint.Y, screenPoint.Y)
			local offset = if reduce() then V2.zero else translation.value:peek()
			applying = true
			scaler.Scale = shown
			canvas.Position = D2.fromOffset(insetX, insetY)
			root.CanvasSize = D2.fromOffset(math.max(area.X, size.X * shown), math.max(area.Y, size.Y * shown))
			root.CanvasPosition = V2.new(
				math.clamp(x - offset.X, 0, math.max(0, size.X * shown - area.X)),
				math.clamp(y - offset.Y, 0, math.max(0, size.Y * shown - area.Y))
			)
			applied = value
			root:SetAttribute("FacetZoom", value)
			applying = false
			local held = drag.state:peek()
			if held and held.mode == "pointer" and not held.pending and held.position then
				drag.update(held.position)
			end
		end
		runtime.connect(root, "Changed", function(property: string)
			if property == "CanvasPosition" and not applying and not frozen and not blocked() then
				capture()
			end
		end)
		local lastZoom = zoom:peek()
		local lastFocus = ctx.read<<Vector2?>>(spec.focus)
		Compose.watch(function(use: Shared.Use)
			local next = use(zoom)
			assert(positive(next), "Facet UI.ZoomView: zoom must be positive and finite")
			local focus = ctx.read<<Vector2?>>(spec.focus, use)
			if next ~= lastZoom or focus ~= lastFocus then
				if blocked() and not (proposing and captureTarget ~= nil) then
					deferred = next
				else
					if not proposing then
						capture()
					end
					if focus and (focus ~= lastFocus or not proposing) then
						focusAt(focus)
					end
					ramp.retarget(clamp(next), if reduce(use) then 0 else ctx.metric("motion.durations.zoom", use))
					translation.retarget(V2.zero, if reduce(use) then 0 else ctx.metric("motion.durations.zoom", use))
				end
				lastZoom = next
				lastFocus = focus
			end
		end)
		local function scale(): number
			return applied
		end
		local steer, rest
		refresh, steer, rest = attachGestures(ctx, {
			spec = spec,
			root = root,
			canvas = canvas,
			unit = unit,
			zoom = zoom,
			ramp = ramp,
			maximum = maximum,
			contacts = contacts,
			capturedContacts = capturedContacts,
			scale = scale,
			extent = extent,
			window = window,
			bounds = bounds,
			enabled = enabled,
			capture = capture,
			request = request,
			pan = pan,
			render = render,
		})
		targets.bindActions(ctx, spec, root, canvas, enabled, blocked, step, fit, pan, steer, rest)
		local run = ctx.config.services.RunService
		if run then
			runtime.connect(run, "PreRender", render)
		elseif runtime.host.frames then
			Compose.cleanup(runtime.host.frames.onFrame(render))
		end
		capture()
		if spec.focus then
			contentPoint = ctx.read<<Vector2?>>(spec.focus)
		end
		render(0)
		if spec.controls then
			spec.controls.fit, spec.controls.zoomTo, spec.controls.zoomAt = fit, zoomTo, zoomAt
			Compose.cleanup(function()
				if spec.controls then
					spec.controls.fit, spec.controls.zoomTo, spec.controls.zoomAt = nil, nil, nil
				end
			end)
		end
		return ctx.styled(root, "facet-zoom-view")
	end)
end
