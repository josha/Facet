--!strict
local path = require("@std/path")
local process = require("@std/process")
local syntax = require("@std/syntax")
local rule = require("@verify/src/checks/lint-rules/type_boundaries")
local limits = require("../../typecheck/boundary_limits")

local function lint(root: syntax.CstStatBlock, file: path.Path?)
	local findings = rule.lint(root, file)
	local relative = string.gsub(string.sub(tostring(file), #tostring(process.cwd()) + 2), "\\", "/")
	local limit = limits[relative] or 0
	local excess = findings[limit + 1]
	if excess then
		excess.message = ("Found %d type boundaries (limit %d). %s"):format(#findings, limit, excess.message)
		return { excess }
	end
	return {}
end

return { name = rule.name, lint = lint }
