--!strict
local Verify = require("@verify/src/core")
local Checks = require("@verify/src/checks")
local luau = require("@lute/luau")

local Files = require("../lib/files")
local Rule = require("../lib/rule")
local Run = require("../lib/run")
local Selftest = require("../lib/selftest")

local POLICY = "tools/bloat.policy"

local function sources(context: Rule.Context): { string }
	if not Files.exists(context.path(".git")) then
		return Files.walk(context.root)
	end
	local listed = Run.git({ "ls-files", "-z", "--cached", "--others", "--exclude-standard" }, context.root)
	assert(listed.ok, "could not list the repository files: " .. listed.stderr)
	local paths: { string } = {}
	for path in string.gmatch(listed.stdout, "[^%z]+") do
		if Files.isFile(context.path(path)) then
			table.insert(paths, path)
		end
	end
	return paths
end

local function check(context: Rule.Context): { string }
	local file = context.path(POLICY)
	if not Files.isFile(file) then
		return { POLICY .. ": the policy file is missing" }
	end
	local loaded, policy = pcall(function()
		local value: unknown = luau.load(luau.compile(Files.read(file)), "@" .. POLICY, {})()
		return Checks.bloat.policy(value)
	end)
	if not loaded then
		return { ("%s: %s"):format(POLICY, tostring(policy)) }
	end
	local report = Checks.bloat.audit(policy, sources(context), function(path: string): string
		return Files.read(context.path(path))
	end)
	local findings: { string } = {}
	for _, finding in report.findings do
		table.insert(findings, ("%s:%d: %s %s"):format(finding.path, finding.line, finding.rule, finding.detail))
	end
	return findings
end

local function policyWith(ratchets: string): string
	return `return \{ exclude = \{ "vendor/" }, files = \{ \{ match = "**/*.luau", lines = 3 } }, ratchets = {ratchets} }\n`
end

local function register(harness: Verify.Harness, prefix: string): ()
	local case = Selftest.cases(harness, prefix)
	local four = string.rep("local value = 1\n", 4)
	case("a file at the ceiling passes and one line over it fails", function(test: Verify.Context)
		Rule.within(test, {
			[POLICY] = policyWith("{}"),
			["src/at.luau"] = string.rep("local value = 1\n", 3),
			["tools/over.luau"] = four,
			["vendor/copied.luau"] = four,
			["docs/long.txt"] = four,
		}, function(context)
			Verify.expect(check(context)):toEqual({
				"tools/over.luau:1: file-ceiling 4 lines exceed 3; split or shorten the file",
			})
		end)
	end)
	case("a ratchet holds one file at its recorded size and expires when the file fits", function(test: Verify.Context)
		Rule.within(test, {
			[POLICY] = policyWith(
				'{ ["src/held.luau"] = 4, ["src/grown.luau"] = 4, ["src/fits.luau"] = 4, ["src/gone.luau"] = 4 }'
			),
			["src/held.luau"] = four,
			["src/grown.luau"] = four .. "return value\n",
			["src/fits.luau"] = "return 1\n",
		}, function(context)
			Verify.expect(check(context)):toEqual({
				"src/fits.luau:1: ratchet-stale 1 lines fit the ceiling of 3; delete the ratchet",
				"src/grown.luau:1: ratchet-growth 5 lines exceed the recorded 4; remove 1",
				"src/gone.luau:1: ratchet-stale no checked file has this path; delete the ratchet",
			})
		end)
	end)
	case("a missing policy and an unknown policy field are findings", function(test: Verify.Context)
		Rule.within(test, { ["src/value.luau"] = "return 1\n" }, function(context)
			Verify.expect(check(context)):toEqual({ "tools/bloat.policy: the policy file is missing" })
			Files.write(context.path(POLICY), "return { maxFileLines = 500 }\n")
			Selftest.expectContains(check(context), "policy has unknown field maxFileLines")
		end)
	end)
end

local rule: Rule.Rule = {
	name = "bloat",
	summary = "Each Luau, Markdown and workflow file stays within the line ceilings of tools/bloat.policy.",
	check = check,
	register = register,
}

return rule
