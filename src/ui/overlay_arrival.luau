--!strict
local ComposeTypes = require("../vendor/compose/src/core")

local readiness: { [unknown]: ComposeTypes.ReadOnlyValue<boolean> } = setmetatable({}, { __mode = "ks" })
local preparation: { [unknown]: ComposeTypes.ReadOnlyValue<boolean> } = setmetatable({}, { __mode = "ks" })

return {
	bind = function(phase: unknown, ready: ComposeTypes.ReadOnlyValue<boolean>)
		readiness[phase] = ready
	end,
	ready = function(phase: unknown): ComposeTypes.ReadOnlyValue<boolean>?
		return readiness[phase]
	end,
	prepare = function(phase: unknown, ready: ComposeTypes.ReadOnlyValue<boolean>)
		preparation[phase] = ready
	end,
	prepared = function(phase: unknown): ComposeTypes.ReadOnlyValue<boolean>?
		return preparation[phase]
	end,
}
