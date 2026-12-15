--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")

export type Limits = {
	read grow: Types.Input<number?>?,
	read minWidth: Types.ValueNumber?,
	read maxWidth: Types.ValueNumber?,
	read maxHeight: Types.ValueNumber?,
}

export type SizeLimits = {
	grow: (weight: Types.Input<number?>?) -> ComposeTypes.Child?,
	constraint: (limits: Limits) -> UISizeConstraint?,
	children: (limits: Limits) -> ({ ComposeTypes.Child }, UISizeConstraint?),
}

return function(ctx: Types.Context): SizeLimits
	local Compose, Host, read = ctx.Compose, ctx.Host, ctx.read
	local E, V2 = ctx.types.Enum, ctx.types.Vector2
	local function ratio(weight: unknown): number
		if weight == nil then
			return 0
		end
		assert(
			type(weight) == "number" and weight >= 0 and weight < math.huge,
			"Facet grow must be a finite number, 0 or more, or nil"
		)
		return weight
	end
	local function item(weight: number | (use: ComposeTypes.Use) -> number): UIFlexItem
		return Host.UIFlexItem {
			Name = "Grow",
			FlexMode = E.UIFlexMode.Custom,
			GrowRatio = weight,
			ShrinkRatio = weight,
		}
	end
	local function grow(weight: Types.Input<number?>?): ComposeTypes.Child?
		if weight == nil or not (Compose.isValue(weight) or type(weight) == "function") then
			local amount = ratio(read(weight))
			return if amount > 0 then item(amount) else nil
		end
		local function amount(use: ComposeTypes.Use): number
			return ratio(read(weight, use))
		end
		return Compose.show(function(use: ComposeTypes.Use): boolean
			return amount(use) > 0
		end, function()
			return item(amount)
		end)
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
	local function children(limits: Limits): ({ ComposeTypes.Child }, UISizeConstraint?)
		local made = constraint(limits)
		local list: { ComposeTypes.Child } = {}
		if made ~= nil then
			table.insert(list, made)
		end
		local flex = grow(limits.grow)
		if flex ~= nil then
			table.insert(list, flex)
		end
		return list, made
	end
	return {
		grow = grow,
		constraint = constraint,
		children = children,
	}
end
