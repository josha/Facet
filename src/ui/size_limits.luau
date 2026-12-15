--!strict
local ComposeTypes = require("../vendor/compose/core")
local Types = require("./types")

export type Limits = {
	read grow: number?,
	read minWidth: Types.ValueNumber?,
	read maxWidth: Types.ValueNumber?,
	read maxHeight: Types.ValueNumber?,
}

export type SizeLimits = {
	grow: (weight: unknown) -> UIFlexItem,
	constraint: (limits: Limits) -> UISizeConstraint?,
	children: (limits: Limits) -> ({ Instance }, UISizeConstraint?),
}

return function(ctx: Types.Context): SizeLimits
	local Host, read = ctx.Host, ctx.read
	local E, V2 = ctx.types.Enum, ctx.types.Vector2
	local function grow(weight: unknown): UIFlexItem
		assert(
			type(weight) == "number" and weight > 0 and weight < math.huge,
			"Facet grow must be a positive finite number"
		)
		return Host.UIFlexItem {
			Name = "Grow",
			FlexMode = E.UIFlexMode.Custom,
			GrowRatio = weight,
			ShrinkRatio = weight,
		}
	end
	local function pixels(value: Types.ValueNumber?, name: string, fallback: number, use: ComposeTypes.Use): number
		if value == nil then
			return fallback
		end
		local amount = read(value, use)
		assert(
			type(amount) == "number" and amount >= 0 and amount < math.huge,
			`Facet {name} must be a finite number of pixels, 0 or more`
		)
		return amount
	end
	local function constraint(limits: Limits): UISizeConstraint?
		if limits.minWidth == nil and limits.maxWidth == nil and limits.maxHeight == nil then
			return nil
		end
		local function floor(use: ComposeTypes.Use): number
			return pixels(limits.minWidth, "minWidth", 0, use)
		end
		return Host.UISizeConstraint {
			Name = "SizeLimits",
			MinSize = if limits.minWidth ~= nil
				then function(use: ComposeTypes.Use): Vector2
					return V2.new(floor(use), 0)
				end
				else nil,
			MaxSize = function(use: ComposeTypes.Use): Vector2
				return V2.new(
					math.max(pixels(limits.maxWidth, "maxWidth", math.huge, use), floor(use)),
					pixels(limits.maxHeight, "maxHeight", math.huge, use)
				)
			end,
		}
	end
	local function children(limits: Limits): ({ Instance }, UISizeConstraint?)
		local made = constraint(limits)
		local list: { Instance } = {}
		if made ~= nil then
			table.insert(list, made)
		end
		if limits.grow ~= nil then
			table.insert(list, grow(limits.grow))
		end
		return list, made
	end
	return {
		grow = grow,
		constraint = constraint,
		children = children,
	}
end
