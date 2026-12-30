--!strict
local Verify = require("@verify/src/core")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Luau = require("../lib/luau")
local Rule = require("../lib/rule")
local Selftest = require("../lib/selftest")
local Scan = require("./theme_drift_scan")
type Metrics = Scan.Metrics

local ALLOWLIST = Scan.ALLOWLIST
local THEME = Scan.THEME
local EXCLUDED = Scan.EXCLUDED
local STATUSES = Scan.STATUSES
local STATUS_LIST = Scan.STATUS_LIST
local FAMILIES = Scan.FAMILIES
local SECTIONS = Scan.SECTIONS
local metricValues = Scan.metricValues
local scanSource = Scan.scanSource

local function sources(context: Rule.Context): { string }
	local found: { string } = {}
	for _, relative in Files.walk(context.path("src")) do
		local path = "src/" .. relative
		if Files.extension(path) == ".luau" and path ~= THEME and string.sub(path, 1, #EXCLUDED) ~= EXCLUDED then
			table.insert(found, path)
		end
	end
	return found
end

local function nonEmpty(value: unknown): boolean
	return type(value) == "string" and string.find(value, "%S") ~= nil
end

local function words(text: string): number
	local count = 0
	for _ in string.gmatch(text, "%S+") do
		count += 1
	end
	return count
end

local function readAllowlist(context: Rule.Context): ({ Json.Object }?, { string })
	local path = context.path(ALLOWLIST)
	if not Files.isFile(path) then
		return nil, { ("[allowlist] cannot read %s: the file does not exist"):format(ALLOWLIST) }
	end
	local decoded, problem = Json.tryDecode(Files.read(path))
	if problem ~= nil then
		return nil, { ("[allowlist] cannot read %s: %s"):format(ALLOWLIST, problem) }
	end
	local entries = Json.arrayField(decoded, "entries")
	if Json.asObject(decoded) == nil or entries == nil then
		return nil, { ("[allowlist] %s must hold an 'entries' list"):format(ALLOWLIST) }
	end
	local problems: { string } = {}
	local objects: { Json.Object } = {}
	for index, entry in entries do
		local where = ("%s entries[%d]"):format(ALLOWLIST, index - 1)
		local object = Json.asObject(entry)
		if object == nil then
			table.insert(problems, ("[allowlist] %s is not an object"):format(where))
			continue
		end
		for _, field in { "path", "rule", "match", "reason", "status" } do
			if not nonEmpty(object[field]) then
				table.insert(problems, ("[allowlist] %s needs a non-empty '%s'"):format(where, field))
			end
		end
		local status = Json.asString(object.status)
		if status == nil or STATUSES[status] == nil then
			table.insert(problems, ("[allowlist] %s status must be one of %s"):format(where, STATUS_LIST))
		end
		local reason = Json.asString(object.reason)
		if reason ~= nil and words(reason) < 6 then
			table.insert(problems, ("[allowlist] %s reason is too short to justify an exception"):format(where))
		end
		table.insert(objects, object)
	end
	return objects, problems
end

local function show(value: unknown): string
	if type(value) == "string" then
		return value
	end
	return "None"
end

local function check(context: Rule.Context): { string }
	local problems: { string } = {}
	local themePath = context.path(THEME)
	if not Files.isFile(themePath) then
		return { ("[rule] cannot read %s: the file does not exist"):format(THEME) }
	end
	local theme, themeProblem = Luau.parse(Files.text(themePath))
	if theme == nil then
		return { ("[rule] cannot parse %s: %s"):format(THEME, string.match(themeProblem or "", "^[^\n]*") or "") }
	end
	local declared = metricValues(theme)
	local metrics: Metrics = {}
	for _, family in FAMILIES do
		local values = declared[family]
		if values == nil or next(values) == nil then
			table.insert(
				problems,
				("[rule] %s no longer declares the %s metrics the '%s' rule protects"):format(
					THEME,
					SECTIONS[family],
					family
				)
			)
		end
		metrics[family] = values or {}
	end
	local entries, allowlistProblems = readAllowlist(context)
	if entries == nil then
		return allowlistProblems
	end
	for _, problem in allowlistProblems do
		table.insert(problems, problem)
	end
	local used: { number } = table.create(#entries, 0)
	for _, relative in sources(context) do
		local source = Files.text(context.path(relative))
		local parsed, parseProblem = Luau.parse(source)
		if parsed == nil then
			table.insert(
				problems,
				("[parse] %s: cannot parse Luau: %s"):format(
					relative,
					string.match(parseProblem or "", "^[^\n]*") or ""
				)
			)
			continue
		end
		for _, finding in scanSource(relative, source, parsed, metrics) do
			local covered = false
			for position, entry in entries do
				local match = entry.match
				if
					entry.path == relative
					and entry.rule == finding.rule
					and type(match) == "string"
					and string.find(finding.text, match, 1, true) ~= nil
				then
					used[position] += 1
					covered = true
				end
			end
			if not covered then
				local hint = if finding.hint ~= "" then (" (%s; read it from the theme)"):format(finding.hint) else ""
				table.insert(
					problems,
					("[%s] %s:%d: %s%s"):format(finding.rule, finding.path, finding.line, finding.text, hint)
				)
			end
		end
	end
	for position, entry in entries do
		if used[position] == 0 then
			table.insert(
				problems,
				("[allowlist] stale entry %s %s '%s' matches nothing"):format(
					show(entry.path),
					show(entry.rule),
					show(entry.match)
				)
			)
		end
	end
	return problems
end

local THEME_SOURCE = table.concat({
	"--!strict",
	"local neutral = {",
	"\tradii = { control = 8, panel = 12, pill = 999, tab = 999 },",
	"\tstrokes = { hairline = 1 },",
	"}",
	"local typography = { caption = 12, label = 14, body = 16 }",
	"return { neutral = neutral, typography = typography }",
	"",
}, "\n")

local CONTROL_SOURCE = table.concat({
	"--!strict",
	"return function(ctx, Host, D)",
	"\treturn Host.Frame({",
	"\t\tBackgroundTransparency = 1,",
	"\t\tctx.corner(2),",
	'\t\tHost.TextLabel({ Text = "Color3.new(1, 0, 0) TextSize = 18" }),',
	"\t})",
	"end",
	"",
}, "\n")

local function allowlist(entries: { { [string]: string } }): string
	local encoded: { unknown } = {}
	for _, entry in entries do
		table.insert(encoded, entry)
	end
	return Json.encode({ entries = encoded })
end

local BASE_ENTRY: { [string]: string } = {
	path = "src/ui/inputs.luau",
	rule = "radius",
	match = "ctx.corner(2),",
	status = "structural",
	reason = "The activity dots are fixed 4x4 px circles; radius 2 is half the dot.",
}

local function fixture(control: string, entries: { { [string]: string } }): { [string]: string }
	return {
		[THEME] = THEME_SOURCE,
		["src/ui/inputs.luau"] = control,
		["src/vendor/compose/paint.luau"] = "return Color3.fromRGB(1, 2, 3)\n",
		[ALLOWLIST] = allowlist(entries),
	}
end

local function planted(text: string): string
	return "--!strict\nlocal planted = {\n\t\t\t" .. text .. "\n}\n" .. string.sub(CONTROL_SOURCE, #"--!strict\n" + 1)
end

type Plant = { name: string, text: string, rule: string, expected: string? }

local PLANTS: { Plant } = {
	{
		name = "a hardcoded paint color in a control",
		text = "BackgroundColor3 = Color3.fromRGB(40, 40, 40),",
		rule = "paint-color",
	},
	{ name = "a fractional opacity literal", text = "BackgroundTransparency = 0.35,", rule = "paint-opacity" },
	{
		name = "a literal text size",
		text = "TextSize = 18,",
		rule = "type-size",
		expected = "[type-size] src/ui/inputs.luau:3: TextSize = 18,",
	},
	{
		name = "a hardcoded font face",
		text = 'FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json"),',
		rule = "type-face",
	},
	{
		name = "a literal control corner radius",
		text = "Host.UICorner({ CornerRadius = D.new(0, 8) }),",
		rule = "radius",
		expected = "[radius] src/ui/inputs.luau:3: Host.UICorner({ CornerRadius = D.new(0, 8) }), (8 is the neutral radii.control; read it from the theme)",
	},
	{ name = "a literal radius through the corner helper", text = "ctx.corner(8),", rule = "radius" },
	{
		name = "a named corner table inside a reactive radius",
		text = "CornerRadius = function(use)\n\t\t\t\treturn D.new(0, ({ square = 0, rounded = 8 }).rounded)\n\t\t\tend,",
		rule = "radius",
		expected = "[radius] src/ui/inputs.luau:4: return D.new(0, ({ square = 0, rounded = 8 }).rounded) (8 is the neutral radii.control; read it from the theme)",
	},
	{
		name = "a literal stroke thickness",
		text = "Thickness = 2,",
		rule = "stroke",
	},
	{
		name = "a literal inside a reactive text size",
		text = "TextSize = function(use)\n\t\t\t\treturn 18\n\t\t\tend,",
		rule = "type-size",
		expected = "[type-size] src/ui/inputs.luau:4: return 18",
	},
	{
		name = "an enum font",
		text = "Font = Enum.Font.GothamBold,",
		rule = "type-face",
	},
	{
		name = "a pill radius names every matching metric",
		text = "ctx.corner(999),",
		rule = "radius",
		expected = "[radius] src/ui/inputs.luau:3: ctx.corner(999), (999 is the neutral radii.pill or radii.tab; read it from the theme)",
	},
}

local function register(harness: Verify.Harness, prefix: string): ()
	local case = Selftest.cases(harness, prefix)
	case("the unplanted fixture passes and vendor sources are skipped", function(test: Verify.Context)
		Rule.within(test, fixture(CONTROL_SOURCE, { BASE_ENTRY }), function(context)
			Verify.expect(check(context)):toEqual({})
		end)
	end)
	for _, plant in PLANTS do
		case("plant: " .. plant.name, function(test: Verify.Context)
			Rule.within(test, fixture(planted(plant.text), { BASE_ENTRY }), function(context)
				local findings = check(context)
				local prefix = ("[%s] src/ui/inputs.luau"):format(plant.rule)
				local bitten = false
				for _, finding in findings do
					if string.sub(finding, 1, #prefix) == prefix then
						bitten = true
					end
				end
				if not bitten then
					error("the plant stayed green: " .. Rule.describe(findings), 0)
				end
				local expected = plant.expected
				if expected ~= nil and table.find(findings, expected) == nil then
					error(("expected %q in %s"):format(expected, Rule.describe(findings)), 0)
				end
				return
			end)
		end)
	end
	case("a stale, short-reasoned or unknown-status allowlist entry bites", function(test: Verify.Context)
		local bad = {
			path = "src/ui/inputs.luau",
			rule = "radius",
			match = "ctx.corner(77)",
			reason = "short",
			status = "maybe",
		}
		Rule.within(test, fixture(CONTROL_SOURCE, { BASE_ENTRY, bad }), function(context)
			Verify.expect(check(context)):toEqual({
				"[allowlist] tools/theme_drift_allowlist.json entries[1] status must be one of ['authored', 'no-metric', 'structural']",
				"[allowlist] tools/theme_drift_allowlist.json entries[1] reason is too short to justify an exception",
				"[allowlist] stale entry src/ui/inputs.luau radius 'ctx.corner(77)' matches nothing",
			})
		end)
	end)
	case("an allowlist entry needs every field", function(test: Verify.Context)
		Rule.within(test, fixture(CONTROL_SOURCE, { BASE_ENTRY, { path = "src/ui/inputs.luau" } }), function(context)
			Verify.expect(check(context)):toEqual({
				"[allowlist] tools/theme_drift_allowlist.json entries[1] needs a non-empty 'rule'",
				"[allowlist] tools/theme_drift_allowlist.json entries[1] needs a non-empty 'match'",
				"[allowlist] tools/theme_drift_allowlist.json entries[1] needs a non-empty 'reason'",
				"[allowlist] tools/theme_drift_allowlist.json entries[1] needs a non-empty 'status'",
				"[allowlist] tools/theme_drift_allowlist.json entries[1] status must be one of ['authored', 'no-metric', 'structural']",
				"[allowlist] stale entry src/ui/inputs.luau None 'None' matches nothing",
			})
		end)
	end)
	case("a malformed allowlist and a theme without metrics are reported", function(test: Verify.Context)
		local files = fixture(CONTROL_SOURCE, {})
		files[ALLOWLIST] = '{"entries": {}}'
		Rule.within(test, files, function(context)
			Verify.expect(check(context)):toEqual({
				"[allowlist] tools/theme_drift_allowlist.json must hold an 'entries' list",
			})
			Files.write(context.path(ALLOWLIST), allowlist({ BASE_ENTRY }))
			Files.write(context.path(THEME), "--!strict\nreturn { radii = {} }\n")
			Verify.expect(check(context)):toEqual({
				"[rule] src/ui/themes.luau no longer declares the radii metrics the 'radius' rule protects",
				"[rule] src/ui/themes.luau no longer declares the strokes metrics the 'stroke' rule protects",
				"[rule] src/ui/themes.luau no longer declares the typography metrics the 'type-size' rule protects",
			})
		end)
	end)
	case("literals in strings, zero opacity and whole numbers in helpers stay clean", function(test: Verify.Context)
		local source = planted(
			'BackgroundTransparency = 0,\n\t\t\tTextTransparency = 1,\n\t\t\tctx.corner(1),\n\t\t\tName = "TextSize = 18",'
		)
		Rule.within(test, fixture(source, { BASE_ENTRY }), function(context)
			Verify.expect(check(context)):toEqual({})
		end)
	end)
end

local rule: Rule.Rule = {
	name = "theme-drift",
	summary = "Framework controls read paint, type and metric values from the theme, not literals.",
	check = check,
	register = register,
}

return rule
