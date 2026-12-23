--!strict
local function lookup(rule: StyleRule, property: string): unknown
	local transitions: { [string]: unknown } = rule:GetPropertyTransitions()
	local value = transitions[property]
	if type(value) ~= "string" then
		return value
	end
	local name = string.sub(value, 2)
	local at: Instance? = rule.Parent
	while at do
		local found = at:GetAttribute(name)
		if found ~= nil then
			return found
		end
		at = at.Parent
	end
	return nil
end

return function(rule: StyleRule, property: string): TweenInfo?
	local value = lookup(rule, property)
	assert(value == nil or typeof(value) == "TweenInfo", `{property} has no TweenInfo`)
	return value
end
