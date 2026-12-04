--!strict

local Verify = require("@verify/src/core")
local Rule = require("../lib/rule")
local Register = require("@verify/src/checks/register-limit")
local Files = require("../lib/files")
local luau = require("@lute/luau")

local function check(context: Rule.Context): { string }
	local root = context.path("src")
	local files = {}
	for _, relative in Files.walk(root) do
		if string.match(relative, "%.luau?$") then
			table.insert(files, Files.join(root, relative))
		end
	end
	if #files == 0 then
		return { "No shipped modules found under " .. root }
	end
	local messages = {}
	local status = Register.check(files, Files.read, {
		label = "register-limit",
		roots = { root },
		include = { "%.luau?$" },
		exclude = {},
		compile = function(source)
			luau.load(luau.compile(source), "register-limit")
		end,
	}, function(message)
		table.insert(messages, message)
	end)
	table.remove(messages)
	return if status == 0 then {} else messages
end

local function register(harness: Verify.Harness, prefix: string)
	harness:case(prefix .. "rejects a shipped module with too many live locals", function(test)
		local declarations = {}
		for index = 1, 256 do
			table.insert(declarations, "local value" .. tostring(index) .. " = ...")
		end
		local source = table.concat(declarations, "\n")
		Rule.within(test, {
			["src/vendor/shipped.luau"] = source,
			["src/control.lua"] = "return true",
			["tests/unshipped.luau"] = source,
		}, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(1)
			Verify.expect(Rule.contains(findings, "src/vendor/shipped.luau")):toBe(true)
		end)
	end)
end

local rule: Rule.Rule = {
	name = "register-limit",
	summary = "Every shipped module compiles at optimization level zero.",
	check = check,
	register = register,
}

return rule
