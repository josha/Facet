--!strict
local tagTracker = require("./tag_tracker")

return function<N>(node: N & Instance, role: string): N & Instance
	local name = "facet-" .. string.lower(role)
	node:AddTag(name)
	if game == nil then
		tagTracker.noteActiveTag(name)
	end
	return node
end
