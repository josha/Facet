--!strict
local Types = require("./types")
local Engine = require("./engine_types")
local ComposeTypes = require("../vendor/compose/src/core")
local pathShapes = require("./nav_path_shapes")
local MediaProps = require("./media_props")

return function(
	ctx: Types.Context,
	spec: MediaProps.ProgressViewProps,
	presentation: string,
	sweep: number,
	indeterminate: boolean,
	progress: (ComposeTypes.Use) -> number,
	readout: TextLabel?
): GuiObject
	local Host, runtime, Compose, read = ctx.Host, ctx.runtime, ctx.Compose, ctx.read
	local types, metric, controlSize = ctx.types, ctx.metric, ctx.controlSize
	local E, D2, V2 = types.Enum, types.UDim2, types.Vector2
	local diameter = function(use: ComposeTypes.Use)
		return read<<number?>>(spec.diameter, use)
			or (
				if spec.controlSize
					then controlSize(spec.controlSize, "height", use)
					else metric("controls.progress.circularSize", use)
			)
	end
	local native: Engine.FrameProps = {
		Name = "Indicator",
		Size = function(use: ComposeTypes.Use)
			local pixels = diameter(use)
			return D2.fromOffset(pixels, pixels)
		end,
		BackgroundTransparency = 1,
	}
	if presentation == "spinner" then
		local count = 8
		for index = 1, count do
			local angle = (index - 1) / count * math.pi * 2 - math.pi / 2
			native[#native + 1] = ctx.styled(
				Host.Frame("Segment" .. index)({
					AnchorPoint = V2.new(0.5, 0.5),
					BorderSizePixel = 0,
					Position = D2.fromScale(0.5 + math.cos(angle) * 0.4, 0.5 + math.sin(angle) * 0.4),
					Size = function(use: ComposeTypes.Use)
						local thickness = read<<number?>>(spec.thickness, use)
							or metric("controls.progress.spinnerDotSize", use)
						return D2.fromOffset(thickness, thickness)
					end,
					BackgroundTransparency = function(use: ComposeTypes.Use)
						local value = progress(use)
						if not indeterminate then
							return if index / count <= value then 0 else 0.85
						end
						return ((index / count - value) % 1) * 0.85
					end,
					Host.UICorner { CornerRadius = ctx.round },
				}),
				"fill"
			)
		end
	else
		local thickness = function(use: ComposeTypes.Use)
			return read<<number?>>(spec.thickness, use)
				or math.max(metric("controls.progress.circularThickness", use), math.round(diameter(use) * 0.08))
		end
		local gauge = presentation == "gauge"
		for _, isTrack in { true, false } do
			local path = ctx.styled(
				Host.Path2D {
					Name = if gauge
						then (if isTrack then "GaugeTrack" else "GaugeFill")
						elseif isTrack then "RingTrack"
						else "RingFill",
					Thickness = thickness,
					Closed = false,
					ZIndex = if isTrack then 1 else 2,
					Visible = function(use: ComposeTypes.Use)
						return isTrack or indeterminate or progress(use) > 0
					end,
				},
				if isTrack then "progress-ring-track" else "progress-ring-fill"
			)
			Compose.watch(function(use: ComposeTypes.Use)
				local pixels = diameter(use)
				assert(pixels > 0, "Facet ProgressView diameter must be positive")
				local radius = math.max(0, 1 - thickness(use) / pixels)
				local points: { pathShapes.PathPoint } = if gauge
					then pathShapes.arc(
						-sweep / 2,
						if isTrack then sweep else math.max(progress(use) * sweep, 0.5),
						{ radius = radius }
					)
					elseif isTrack then pathShapes.ring({ radius = radius })
					else pathShapes.arc(
						if indeterminate then progress(use) * 360 else 0,
						if indeterminate then 90 else progress(use) * 360,
						{ radius = radius }
					)
				path:SetControlPoints(ctx.pathPoints(points))
			end)
			native[#native + 1] = path
		end
		if gauge and spec.needle ~= false then
			local needle = ctx.styled(
				Host.Path2D {
					Name = "GaugeNeedle",
					Thickness = thickness,
					Closed = false,
					ZIndex = 3,
				},
				"progress-gauge-needle"
			)
			Compose.watch(function(use: ComposeTypes.Use)
				local pixels = diameter(use)
				local reach = math.max(0, 1 - 2.5 * thickness(use) / pixels)
				needle:SetControlPoints(
					ctx.pathPoints(pathShapes.needle(-sweep / 2 + progress(use) * sweep, { radius = reach }))
				)
			end)
			native[#native + 1] = needle
			native[#native + 1] = ctx.styled(
				Host.Frame "GaugeHub" {
					AnchorPoint = V2.new(0.5, 0.5),
					Position = D2.fromScale(0.5, 0.5),
					BorderSizePixel = 0,
					ZIndex = 4,
					Size = function(use: ComposeTypes.Use)
						local hub = math.max(6, math.round(thickness(use) * 1.6))
						return D2.fromOffset(hub, hub)
					end,
					Host.UICorner { CornerRadius = ctx.round },
				},
				"progress-gauge-hub"
			)
		end
	end
	local content: GuiObject = Host.Frame(native)
	if readout and (presentation == "circular" or presentation == "gauge") then
		local bounds = ctx.observe.TextBounds(readout)
		local centered = Compose.formula(function(use: ComposeTypes.Use)
			local measured, innerDiameter = use(bounds), diameter(use) * 0.6
			return measured.X <= innerDiameter and measured.Y <= innerDiameter
		end)
		runtime.decorate(content, { AnchorPoint = V2.new(0.5, 0), Position = D2.fromScale(0.5, 0) })
		runtime.decorate(readout, {
			AutomaticSize = E.AutomaticSize.XY,
			TextWrapped = false,
			TextXAlignment = E.TextXAlignment.Center,
			AnchorPoint = function(use: ComposeTypes.Use)
				return V2.new(0.5, if use(centered) then 0.5 else 0)
			end,
			Position = function(use: ComposeTypes.Use)
				return D2.new(0.5, 0, 0, if use(centered) then diameter(use) / 2 else diameter(use) + 8)
			end,
		})
		content = Host.Frame "Gauge" {
			BackgroundTransparency = 1,
			ClipsDescendants = false,
			Size = function(use: ComposeTypes.Use)
				local pixels, measured = diameter(use), use(bounds)
				return D2.fromOffset(
					math.max(pixels, measured.X),
					pixels + (if use(centered) then 0 else measured.Y + 8)
				)
			end,
			content,
			readout,
		}
	end
	return content
end
