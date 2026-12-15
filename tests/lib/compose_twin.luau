--!strict
local Loader = require("./loader")

local twin = Loader.new()

return {
	core = twin.require("src/vendor/compose/src/core") :: typeof(require("../../src/vendor/compose/src/core")),
	roblox = twin.require("src/vendor/compose/src/roblox") :: typeof(require("../../src/vendor/compose/src/roblox")),
}
