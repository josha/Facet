--!strict
local fs = require("@std/fs")

local PARTS = "tools/studio/live/parts"

local LiveSource = {}

local function collect(source: string, found: { [string]: string }, order: { string })
	for name in string.gmatch(source, "FacetLive%.parts%.([%w_]+)") do
		if found[name] == nil then
			local part = fs.readFileToString(`{PARTS}/{name}.luau`)
			found[name] = part
			table.insert(order, name)
			collect(part, found, order)
		end
	end
end

function LiveSource.expression(path: string, instance: string): string
	local source = fs.readFileToString(path)
	local found: { [string]: string } = {}
	local order: { string } = {}
	collect(source, found, order)
	local lines = {
		"(function()",
		"local placedRequire, sources, loaded = require, {}, {}",
		"local function treeRequire(module)",
		"local source = typeof(module) == 'Instance' and module.Parent and module.Parent.Name == 'parts' and sources[module.Name]",
		"if not source then return placedRequire(module) end",
		"if not loaded[module.Name] then loaded[module.Name] = table.pack(source(module, treeRequire)) end",
		"return loaded[module.Name][1]",
		"end",
	}
	for _, name in order do
		table.insert(lines, `sources[{string.format("%q", name)}] = function(script, require)\n{found[name]}\nend`)
	end
	table.insert(lines, `return (function(script, require)\n{source}\nend)({instance}, treeRequire)`)
	table.insert(lines, "end)()")
	return table.concat(lines, "\n")
end

return table.freeze(LiveSource)
