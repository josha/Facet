--!strict
local Roblox = require("../vendor/compose/src/roblox")

export type RobloxModule = typeof(Roblox)

local bound: { [unknown]: RobloxModule } = {}
setmetatable(bound, { __mode = "ks" })

return table.freeze({
	set = function(core: unknown, roblox: RobloxModule)
		bound[core] = roblox
	end,
	get = function(core: unknown): RobloxModule
		return bound[core] or Roblox
	end,
})
