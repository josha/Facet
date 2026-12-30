--!strict
local Shared = require("./types")
local reservedKeys = require("./reserved_keys")

return function(ctx: Shared.Context)
	local Enum = ctx.types.Enum
	local namedKeys: { [string]: Enum.KeyCode } = {}
	local reservedNames: { [Enum.KeyCode]: string | false } = {}
	local function bindingKey(binding: Shared.ActionBinding): Enum.KeyCode?
		if type(binding) ~= "string" then
			return if typeof(binding) == "table" then ctx.read<<Enum.KeyCode?>>(binding.KeyCode) else binding
		end
		local known = namedKeys[binding]
		if known == nil then
			local found = assert(Enum.KeyCode:FromName(binding), `Facet action: unknown key '{binding}'`)
			namedKeys[binding] = found
			return found
		end
		return known
	end
	local function reservedName(code: Enum.KeyCode): string | false
		local known = reservedNames[code]
		if known == nil then
			local name = code.Name
			local reserved: string | false = if reservedKeys.KEYS[name] then name else false
			reservedNames[code] = reserved
			return reserved
		end
		return known
	end
	return { key = bindingKey, reserved = reservedName }
end
