--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local InputTypes = require("./input_types")
local inputKit = require("./input_kit")

type Spec = InputTypes.SliderImplementationProps
type Range = InputTypes.SliderRange
type Thumb = InputTypes.SliderThumb

local KNOB = 24

local function unrotate(track: GuiObject, position: Vector2 | Vector3, degrees: number): (number, number)
	local size, at = track.AbsoluteSize, track.AbsolutePosition
	local cx, cy = at.X + size.X / 2, at.Y + size.Y / 2
	local dx, dy = position.X - cx, position.Y - cy
	if degrees % 360 ~= 0 then
		local a = -math.rad(degrees)
		dx, dy = dx * math.cos(a) - dy * math.sin(a), dx * math.sin(a) + dy * math.cos(a)
	end
	return dx + size.X / 2, dy + size.Y / 2
end
local function travelAt(
	track: GuiObject,
	position: Vector2 | Vector3,
	vertical: boolean,
	degrees: number
): (number, number)
	local size = track.AbsoluteSize
	local x, y = unrotate(track, position, degrees)
	if vertical then
		return size.Y - y, size.Y
	end
	return x, size.X
end
local function fractionAt(point: number, length: number, side: number): number?
	local travel = length - side
	if length <= 0 then
		return nil
	end
	return if travel > 0 then (point - side / 2) / travel else 0.5
end
local function inset(fraction: number, side: number): number
	return math.round((0.5 - fraction) * side)
end

return function(ctx: Shared.Context, kit: inputKit.Kit)
	local Host, Compose = ctx.Host, ctx.Compose
	local D, D2, V2, E = ctx.types.UDim, ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local dynamic = kit.dynamic
	local function derive<T>(compute: (ComposeTypes.Use?) -> T, ...: unknown): Shared.Input<T>
		for index = 1, select("#", ...) do
			if dynamic((select(index, ...))) then
				return compute
			end
		end
		return compute(nil)
	end
	local function knob(
		spec: Spec,
		name: string,
		thumb: Thumb,
		value: (ComposeTypes.Use?) -> number,
		fraction: (ComposeTypes.Use?) -> number,
		dragging: ComposeTypes.ReadOnlyValue<boolean>,
		shown: (ComposeTypes.Use) -> boolean,
		vertical: boolean,
		target: boolean,
		extent: ComposeTypes.Value<number>
	): Frame
		local knobSize = function(use: ComposeTypes.Use?): number
			if spec.controlSize == nil then
				return KNOB
			end
			local icon = ctx.controlSize(spec.controlSize, "iconSize", use)
			return math.max(8, KNOB + icon - ctx.controlSize("regular", "iconSize", use))
		end
		local mode = spec.thumb or "always"
		local sizeSources = if spec.controlSize == nil then nil else ctx.config.theme
		local knobBox = derive(function(use: ComposeTypes.Use?): UDim2
			local side = knobSize(use)
			return D2.fromOffset(side, side)
		end, spec.controlSize, sizeSources)
		local knobFloor = derive(function(use: ComposeTypes.Use?): Vector2
			local side = knobSize(use)
			return V2.new(side, side)
		end, spec.controlSize, sizeSources)
		local visible: Shared.Input<boolean>? = if mode == "always" then nil elseif mode == "none" then false else shown
		local markName = if name == "ThumbStop" then "Thumb" else "Knob"
		local position = function(use: ComposeTypes.Use)
			local f, side = fraction(use), use(extent)
			local shift = inset(f, side)
			return if vertical then D2.new(0.5, 0, 1 - f, -shift) else D2.new(f, shift, 0.5, 0)
		end
		local function painted(partName: string, at: Shared.Input<UDim2>, zIndex: number?): Frame
			return kit.paintedPart({
				Name = partName,
				AnchorPoint = V2.new(0.5, 0.5),
				Position = at,
				Size = knobBox,
				Visible = visible,
				ZIndex = zIndex,
				Host.UICorner { CornerRadius = ctx.round },
			}, spec.thumbImage, "slider-thumb", "sliderThumb")
		end
		local function measure(art: GuiObject): ()
			if spec.thumb == "none" then
				return
			end
			local measured = ctx.observe.AbsoluteSize(art)
			Compose.watch(function(use: ComposeTypes.Use)
				local box: Vector2 = use(measured)
				local side = if vertical then box.Y else box.X
				extent:set(if side > 0 then side else knobSize(use))
			end)
		end
		local content = spec.thumbContent
		if not target and not content then
			local part = painted(name, position, 3)
			measure(part)
			return part
		end
		local mark: GuiObject
		if content then
			local built = content({
				thumb = thumb,
				value = Compose.formula(value),
				fraction = Compose.formula(fraction),
				dragging = dragging,
				enabled = Compose.formula(function(use: ComposeTypes.Use)
					return kit.enabled(spec, use)
				end),
			})
			mark = Host.Frame(markName)({
				BackgroundTransparency = 1,
				AnchorPoint = V2.new(0.5, 0.5),
				Position = D2.fromScale(0.5, 0.5),
				Size = D2.fromOffset(0, 0),
				AutomaticSize = E.AutomaticSize.XY,
				Visible = visible,
				Host.UISizeConstraint { MinSize = knobFloor },
				Host.UIListLayout {
					HorizontalAlignment = E.HorizontalAlignment.Center,
					VerticalAlignment = E.VerticalAlignment.Center,
				},
				built,
			})
		else
			mark = painted(markName, D2.fromScale(0.5, 0.5))
		end
		measure(if content then mark:FindFirstChildWhichIsA("GuiObject") or mark else mark)
		local holder: Shared.FrameProps = {
			Name = name,
			AnchorPoint = V2.new(0.5, 0.5),
			Position = position,
			Size = if target then D2.fromOffset(44, 44) else D2.fromOffset(0, 0),
			AutomaticSize = if target then nil else E.AutomaticSize.XY,
			ZIndex = 3,
			BackgroundTransparency = 1,
			if target then mark else Host.UISizeConstraint { MinSize = knobFloor },
			if target then Host.UICorner { CornerRadius = D.new(0.5, 0) } else mark,
		}
		return Host.Frame(holder)
	end
	local function trackParts(
		spec: Spec,
		trackChildren: { ComposeTypes.Child },
		isRange: boolean,
		vertical: boolean,
		contained: boolean,
		thin: (ComposeTypes.Use?) -> number,
		railCorner: () -> UICorner,
		pair: (ComposeTypes.Use?) -> Range,
		single: (ComposeTypes.Use?) -> number,
		extentOf: (Thumb) -> ComposeTypes.Value<number>,
		fraction: (number) -> number
	)
		if spec.trackContent then
			local content = spec.trackContent()
			table.insert(
				trackChildren,
				Host.Frame "TrackContent" {
					BackgroundTransparency = 1,
					AnchorPoint = V2.new(0.5, 0.5),
					Position = D2.fromScale(0.5, 0.5),
					Size = D2.fromScale(1, 1),
					Host.UIListLayout {
						HorizontalAlignment = E.HorizontalAlignment.Center,
						VerticalAlignment = E.VerticalAlignment.Center,
					},
					content,
				}
			)
		else
			table.insert(
				trackChildren,
				kit.paintedPart({
					Name = "Rail",
					Size = derive(function(use: ComposeTypes.Use?)
						return if vertical then D2.new(0, thin(use), 1, 0) else D2.new(1, 0, 0, thin(use))
					end, spec.controlSize, if contained then thin else nil),
					Position = D2.fromScale(if vertical then 0.5 else 0, 0.5),
					AnchorPoint = V2.new(if vertical then 0.5 else 0, 0.5),
					railCorner(),
				}, spec.trackImage, "slider-rail", "sliderTrack")
			)
			local fill = ctx.styled(
				Host.Frame "Fill" {
					Size = function(use: ComposeTypes.Use)
						local low, high = 0, 0
						local lowShift, highShift = 0, 0
						if isRange then
							local current = pair(use)
							low = fraction(current.lower)
							high = fraction(current.upper)
							lowShift = inset(low, use(extentOf("lower")))
							highShift = inset(high, use(extentOf("upper")))
						else
							high = fraction(single(use))
							highShift = inset(high, use(extentOf("value")))
						end
						return if vertical
							then D2.new(0, thin(use), high - low, highShift - lowShift)
							else D2.new(high - low, highShift - lowShift, 0, thin(use))
					end,
					Position = function(use: ComposeTypes.Use)
						local low = if isRange then fraction(pair(use).lower) else 0
						local shift = if isRange then inset(low, use(extentOf("lower"))) else 0
						return if vertical then D2.new(0.5, 0, 1 - low, -shift) else D2.new(low, shift, 0.5, 0)
					end,
					AnchorPoint = V2.new(if vertical then 0.5 else 0, if vertical then 1 else 0.5),
					railCorner(),
				},
				"slider-fill"
			)
			ctx.skin(fill, "barFill")
			table.insert(trackChildren, fill)
		end
	end
	return { KNOB = KNOB, travelAt = travelAt, fractionAt = fractionAt, knob = knob, trackParts = trackParts }
end
