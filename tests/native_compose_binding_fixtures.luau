--!strict
local twin = require("./lib/compose_twin")
local Core = twin.core
local Roblox = twin.roblox
local function find(node: Instance, name: string): Instance?
	for _, child in node:GetChildren() do
		if child.Name == name then
			return child
		end
		local found = find(child, name)
		if found then
			return found
		end
	end
	return nil
end
local function failure(body: () -> ()): string
	local ok, err = pcall(function(): boolean
		body()
		return true
	end)
	assert(not ok, "expected an error")
	return tostring(err)
end

return {
	Core = Core,
	Roblox = Roblox,
	find = find,
	failure = failure,
}
