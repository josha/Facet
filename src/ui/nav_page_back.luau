--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")

type Route = { enabled: (ComposeTypes.Use) -> boolean, pop: () -> () }

local routes: { [GuiObject]: Route } = {}

local function offer(ctx: Types.Context, stack: GuiObject, enabled: (ComposeTypes.Use) -> boolean, pop: () -> ())
	local route = { enabled = enabled, pop = pop }
	routes[stack] = route
	ctx.Compose.cleanup(function()
		if routes[stack] == route then
			routes[stack] = nil
		end
	end)
end

local function take(ctx: Types.Context, modal: GuiObject): boolean
	local selected = ctx.selection.get()
	local function holdsSelection(stack: GuiObject): boolean
		return selected ~= nil and selected:IsDescendantOf(stack)
	end
	local chosen: GuiObject? = nil
	for stack, route in routes do
		if
			stack:IsDescendantOf(modal)
			and ctx.available(stack)
			and ctx.read<<boolean>>(route.enabled)
			and (
				chosen == nil
				or stack:IsDescendantOf(chosen)
				or (holdsSelection(stack) and not holdsSelection(chosen))
			)
		then
			chosen = stack
		end
	end
	if chosen == nil then
		return false
	end
	routes[chosen].pop()
	return true
end

return table.freeze({ offer = offer, take = take })
