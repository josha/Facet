--!strict
local Shared = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local EngineTypes = require("./engine_types")
local InputProps = require("./input_props")
local inputKit = require("./input_kit")

return function(ctx: Shared.Context, kit: inputKit.Kit)
	local Host, read, dynamic = ctx.Host, ctx.read, kit.dynamic
	local D, D2, E = ctx.types.UDim, ctx.types.UDim2, ctx.types.Enum
	local function widthSet(size: UDim2): boolean
		return size.X.Scale > 0 or size.X.Offset > 0
	end
	local function bound(spec: InputProps.ButtonProps, defaults: Shared.TextButtonProps, rich: boolean): boolean
		local authored = spec.Size
		local liveWidth = spec.AutomaticSize == nil and dynamic(authored)
		local bounded = (
			spec.AutomaticSize == E.AutomaticSize.None
			or spec.AutomaticSize == E.AutomaticSize.Y
			or liveWidth
			or dynamic(spec.AutomaticSize)
			or (spec.AutomaticSize == nil and typeof(authored) == "UDim2" and widthSet(authored))
		)
			and spec.image == nil
			and spec.row == nil
		if bounded and spec.AutomaticSize == nil then
			local wraps = not rich
				and spec.disclose ~= true
				and (spec.TextTruncate == nil or spec.TextTruncate == E.TextTruncate.None)
			if liveWidth then
				defaults.AutomaticSize = function(use: ComposeTypes.Use): Enum.AutomaticSize
					local size: UDim2 = read<<UDim2>>(assert(authored), use)
					return if widthSet(size) then E.AutomaticSize.Y else E.AutomaticSize.XY
				end
				if wraps then
					defaults.TextWrapped = function(use: ComposeTypes.Use): boolean
						local size: UDim2 = read<<UDim2>>(assert(authored), use)
						return widthSet(size)
					end
				end
			else
				defaults.AutomaticSize = E.AutomaticSize.Y
				if not rich then
					defaults.TextWrapped = wraps
				end
			end
		end
		return bounded
	end
	local function shape(spec: InputProps.ButtonProps, p: Shared.TextButtonProps)
		local function cornerRadius(use: ComposeTypes.Use?): UDim
			local corners = read(spec.corners, use)
			assert(corners == "pill" or corners == "square", "Facet.Button: corners must be pill or square")
			return D.new(if corners == "pill" then 1 else 0, 0)
		end
		if spec.corners ~= nil then
			cornerRadius()
		end
		if spec.Size ~= nil and spec.shape ~= "circle" then
			local given = spec.Size
			local sizing = spec.AutomaticSize
			local function floored(use: ComposeTypes.Use?): UDim2
				local size: UDim2 = read<<UDim2>>(given, use)
				local automatic = if sizing == nil then E.AutomaticSize.Y else read(sizing, use)
				local grows = automatic == E.AutomaticSize.Y or automatic == E.AutomaticSize.XY
				if grows and size.Y.Scale == 0 and size.Y.Offset == 0 then
					return D2.new(size.X.Scale, size.X.Offset, 0, ctx.controlSize(spec.controlSize, "height", use))
				end
				return size
			end
			p.Size = if dynamic(given)
					or dynamic(sizing)
					or dynamic(spec.controlSize)
					or dynamic(ctx.config.theme)
				then floored
				else floored()
		end
		if spec.shape == "circle" then
			if spec.Size == nil then
				p.Size = function(use: ComposeTypes.Use)
					local diameter = ctx.controlSize(spec.controlSize, "height", use)
					return D2.fromOffset(diameter, diameter)
				end
			end
			p.AutomaticSize = E.AutomaticSize.None
			local aspect: EngineTypes.UIAspectRatioConstraintProps = { AspectRatio = 1 }
			local authored = spec.Size
			if authored ~= nil and not dynamic(authored) then
				local size: UDim2 = read<<UDim2>>(authored)
				local wide = size.X.Scale ~= 0 or size.X.Offset ~= 0
				local tall = size.Y.Scale ~= 0 or size.Y.Offset ~= 0
				if wide ~= tall then
					aspect.AspectType = E.AspectType.ScaleWithParentSize
					aspect.DominantAxis = if wide then E.DominantAxis.Width else E.DominantAxis.Height
				end
			end
			p[#p + 1] = Host.UIAspectRatioConstraint(aspect)
			p[#p + 1] = Host.UICorner { CornerRadius = ctx.round }
		elseif spec.corners then
			p[#p + 1] = Host.UICorner { CornerRadius = if dynamic(spec.corners) then cornerRadius else cornerRadius() }
		end
	end
	return { bound = bound, shape = shape }
end
