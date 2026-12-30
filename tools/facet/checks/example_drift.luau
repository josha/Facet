--!strict
local Verify = require("@verify/src/core")
local stringext = require("@std/stringext")
local Files = require("../lib/files")
local Luau = require("../lib/luau")
local Rule = require("../lib/rule")
local Selftest = require("../lib/selftest")
local Scan = require("./example_drift_scan")
type Message = Scan.Message
type Role = Scan.Role
export type Entry = Scan.Entry

local THEMES = Scan.THEMES
local ALLOWLIST = Scan.ALLOWLIST
local KINDS = Scan.KINDS
local RULES = Scan.RULES
local typeRoles = Scan.typeRoles
local files = Scan.files
local scan = Scan.scan
local allowedEntry = Scan.allowedEntry

local function inspect(context: Rule.Context, allowlist: { Entry }): ({ string }, number)
	local roles, problem = typeRoles(context)
	if roles == nil then
		return { problem or "cannot read TYPE_ROLES" }, 0
	end
	local roleNames: { string } = {}
	for role in roles do
		table.insert(roleNames, role)
	end
	table.sort(roleNames)
	local roleList = table.concat(roleNames, ", ")
	local violations: { string } = {}
	local used: { [Entry]: boolean } = {}
	local scanned = 0
	for _, file in files(context) do
		scanned += 1
		local source = Files.text(context.path(file))
		local parsed, parseProblem = Luau.parse(source)
		if parsed == nil then
			table.insert(violations, ("%s: cannot parse the example: %s"):format(file, parseProblem or ""))
			continue
		end
		local sourceLines = string.split(source, "\n")
		local hits = scan(parsed)
		local numbers: { number } = {}
		for number in hits do
			table.insert(numbers, number)
		end
		table.sort(numbers)
		for _, number in numbers do
			local hit = hits[number]
			local messages: { Message } = {}
			for _, kind in KINDS do
				local message = RULES[kind]
				if hit.kinds[kind] and message ~= nil then
					table.insert(messages, message)
				end
			end
			table.sort(hit.roles, function(left: Role, right: Role): boolean
				return left.column < right.column
			end)
			local unknownRole = false
			for _, found in hit.roles do
				if not roles[found.role] then
					unknownRole = true
					local message: Message = {
						code = "R2",
						what = ("an unknown textRole '%s'; the roles are %s"):format(found.role, roleList),
					}
					table.insert(messages, message)
				end
			end
			if #messages == 0 then
				continue
			end
			local text = sourceLines[number] or ""
			local entry = allowedEntry(file, text, allowlist)
			if entry ~= nil and not unknownRole then
				used[entry] = true
				continue
			end
			for _, message in messages do
				table.insert(
					violations,
					("%s:%d: [%s] %s: %s"):format(file, number, message.code, message.what, stringext.trim(text))
				)
			end
		end
	end
	for _, entry in allowlist do
		if not used[entry] then
			table.insert(violations, ("%s: allowlist entry '%s' matches nothing"):format(entry.file, entry.match))
		end
	end
	return violations, scanned
end

local function check(context: Rule.Context): { string }
	local violations = inspect(context, ALLOWLIST)
	return violations
end

local THEMES_FIXTURE =
	'local themes = {}\nthemes.TYPE_ROLES = table.freeze({ "caption", "label", "title" })\nreturn themes\n'

local function planted(test: Verify.Context, source: string, allowlist: { Entry }?): { string }
	local findings: { string } = {}
	Rule.within(test, {
		[THEMES] = THEMES_FIXTURE,
		["examples/gallery/examples/plant.luau"] = source,
		["examples/gallery/examples/words/skipped.luau"] = 'local s = Instance.new("Frame")\n',
		["examples/reference/plant.verify.luau"] = 'local s = Instance.new("Frame")\n',
	}, function(context)
		findings = inspect(context, allowlist or {})
		return
	end)
	return findings
end

local function fires(test: Verify.Context, source: string, fragment: string)
	Verify.expect(table.concat(planted(test, source), "\n")):toContain(fragment)
end

local function silent(test: Verify.Context, source: string, allowlist: { Entry }?): ()
	Verify.expect(planted(test, source, allowlist)):toEqual({})
end

local PLANT = "examples/gallery/examples/plant.luau"

local function register(harness: Verify.Harness, prefix: string): ()
	local case = Selftest.cases(harness, prefix)
	case("a literal TextSize is reported", function(test: Verify.Context)
		fires(test, "local a = { TextSize = 18 }\n", PLANT .. ":1: [R1] a literal TextSize")
	end)
	case("a literal paint colour and a literal font are reported", function(test: Verify.Context)
		fires(test, "local a = { TextColor3 = ctx.types.Color3.fromRGB(1, 2, 3) }\n", "[R1] a literal paint colour")
		fires(test, "frame.FontFace = Font.new('x')\n", "[R1] a literal font")
		fires(test, "local a = { Font = Enum.Font.Gotham }\n", "[R1] a literal font")
	end)
	case("an unknown textRole is reported", function(test: Verify.Context)
		fires(
			test,
			'local b = UI.Label { textRole = "banner" }\n',
			"[R2] an unknown textRole 'banner'; the roles are caption, label, title"
		)
	end)
	case("a raw colour is reported, even across lines", function(test: Verify.Context)
		fires(test, "local c = Color3.fromRGB(1, 2, 3)\n", PLANT .. ":1: [R3] a raw colour")
		fires(test, "local c = C3.fromHex('#fff')\n", "[R3] a raw colour")
		fires(test, "local c = Color3.new(\n\t-1,\n\t0,\n\t0\n)\n", PLANT .. ":1: [R3] a raw colour")
	end)
	case("an engine reach-around is reported", function(test: Verify.Context)
		fires(test, 'local d = Instance.new("Frame")\n', "[R4] an engine reach-around; use the Host")
		fires(test, 'local s = game:GetService("RunService")\n', "[R4] an engine reach-around; receive")
	end)
	case("computed values, comments and strings are not reported", function(test: Verify.Context)
		silent(
			test,
			'--!strict\n-- Instance.new("Frame")\nlocal a = { TextSize = size or 16, TextColor3 = Color3.new(r, g, b) }\nlocal t = "Instance.new(1)"\nlocal c = Color3.fromHSV(index / 7, 0.5, 0.8)\nreturn { a, t, c }\n'
		)
	end)
	case("an allowlisted line passes and its entry is used", function(test: Verify.Context)
		silent(test, "local e = Color3.new(1, 1, 1)\n", {
			{ file = PLANT, match = "Color3.new(1, 1, 1)", why = "test" },
		})
	end)
	case("an allowlist entry never reaches an unknown textRole on its line", function(test: Verify.Context)
		local findings = planted(test, 'local e = { TextSize = 12, textRole = "banner" }\n', {
			{ file = PLANT, match = "TextSize = 12", why = "test" },
		})
		Verify.expect(Rule.contains(findings, "[R1] a literal TextSize") and Rule.contains(findings, "[R2]"))
			:toBeTrueWith("expected both findings, got " .. Rule.describe(findings))
	end)
	case("a stale allowlist entry is reported", function(test: Verify.Context)
		local findings =
			planted(test, "return nil\n", { { file = PLANT, match = "Color3.new(1, 1, 1)", why = "test" } })
		Verify.expect(findings):toEqual({ PLANT .. ": allowlist entry 'Color3.new(1, 1, 1)' matches nothing" })
	end)
	case("a known textRole and CRLF line endings pass", function(test: Verify.Context)
		silent(test, 'local f = UI.Label {\r\n\ttextRole = "title",\r\n}\r\nreturn f\r\n')
	end)
	case("an example that does not parse and a missing TYPE_ROLES are reported", function(test: Verify.Context)
		fires(test, "local = 1\n", PLANT .. ": cannot parse the example")
		Rule.within(test, {
			[THEMES] = "return {}\n",
		}, function(context)
			Verify.expect(check(context)):toEqual({ "cannot read TYPE_ROLES from " .. THEMES })
		end)
	end)
end

local rule: Rule.Rule = {
	name = "example-drift",
	summary = "Examples use theme roles, Host constructors and context services, not literal paint or engine reach-arounds.",
	check = check,
	register = register,
}

return rule
