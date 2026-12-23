--!strict
local Types = require("./types")
local arbitration = require("./gesture_arbitration")
local services: { [UserInputService]: arbitration.Arbiter } = setmetatable({}, { __mode = "ks" })
local fallbacks: { [Types.Context]: arbitration.Arbiter } = setmetatable({}, { __mode = "ks" })

return function(ctx: Types.Context): arbitration.Arbiter
	local input = ctx.config.userInputService
	if input then
		if not services[input] then
			services[input] = arbitration.new()
		end
		return services[input]
	end
	if not fallbacks[ctx] then
		fallbacks[ctx] = arbitration.new()
	end
	return fallbacks[ctx]
end
