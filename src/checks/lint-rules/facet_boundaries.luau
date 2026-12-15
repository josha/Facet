--!strict

local ERROR: "error" = "error"
local NAME = "facet_boundaries"
local path = require("@std/path")
local syntax = require("@std/syntax")
local visitor = require("@std/syntax/visitor")

type Finding = {
	lintname: string,
	category: string,
	sourcepath: path.Path?,
	location: syntax.Span,
	message: string,
	severity: "error",
}

local function nameOf(expr: syntax.CstExpr): string?
	if expr.tag == "global" then
		return expr.name.text
	elseif expr.tag == "local" then
		return expr.token.text
	elseif expr.tag == "indexname" then
		return expr.index.text
	elseif expr.tag == "index" and expr.index.tag == "string" then
		return expr.index.value.text
	elseif expr.tag == "group" then
		return nameOf(expr.expression)
	end
	return nil
end

local function lint(root: syntax.CstStatBlock, file: path.Path?): { Finding }
	local findings: { Finding } = {}
	local function report(location: syntax.Span, category: string, message: string)
		table.insert(findings, {
			lintname = NAME,
			category = category,
			sourcepath = file,
			location = location,
			message = message,
			severity = ERROR,
		})
	end
	local walk = visitor.create()
	walk.visitTypeTypeof = function()
		return false
	end
	local aliases: { [syntax.CstLocal]: boolean } = {}
	local function facet(expr: syntax.CstExpr): boolean
		local name = nameOf(expr)
		if name == "Facet" or (expr.tag == "local" and aliases[expr["local"]]) then
			return true
		end
		if expr.tag == "call" and nameOf(expr.func) == "require" then
			local arg = expr.arguments[1]
			if arg and arg.tag == "string" then
				local target = arg.value.text:lower()
				return target == "@facet" or target:match("/facet$") ~= nil
			end
		end
		return false
	end
	local function declaration(node: syntax.CstStatLocal | syntax.CstStatConst): boolean
		for i, binding in node.variables do
			local value = node.values[i]
			if value and facet(value) then
				aliases[binding] = true
			end
		end
		return true
	end
	walk.visitStatLocalDeclaration = declaration
	walk.visitStatConstDeclaration = declaration
	walk.visitExprCall = function(call: syntax.CstExprCall): boolean
		local func = call.func
		if func.tag == "indexname" or func.tag == "index" then
			local key = nameOf(func)
			if facet(func.expression) then
				if key == "bind" or key == "app" or (key == "controls" and call.arguments[2] ~= nil) then
					report(
						call.location,
						"facet-" .. key,
						"Share Facet.bind and Facet.app at the root. Use app.UI or inherit Facet.controls(runtime)."
					)
				end
			elseif key == "SetSelectionParent" or key == "AddSelectionParent" or key == "AddSelectionTuple" then
				report(call.location, "focus", "Let UI.Composition or UI.Dialog own focus and gamepad navigation.")
			end
		end
		return true
	end
	walk.visitStatAssign = function(stat: syntax.CstStatAssign): boolean
		for _, target in stat.variables do
			if target.tag == "indexname" or target.tag == "index" then
				local key = nameOf(target)
				if key == "SelectedObject" or (key and key:match("^NextSelection")) then
					report(
						target.location,
						"focus",
						"Use UI.Dialog or UI.NavigationStack for focus entry, return and Back."
					)
				end
			end
		end
		return true
	end
	visitor.visitBlock(root, walk)
	return findings
end

return table.freeze({ name = NAME, lint = lint })
