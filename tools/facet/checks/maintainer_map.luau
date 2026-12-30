--!strict
local Verify = require("@verify/src/core")
local Cli = require("../lib/cli")
local Files = require("../lib/files")
local Rule = require("../lib/rule")
local Selftest = require("../lib/selftest")
local Source = require("./maintainer_map_source")
local Inspect = require("./maintainer_map_inspect")
type Row = Source.Row
type Ownership = Source.Ownership
export type Counts = Source.Counts
export type Coverage = Source.Coverage

local MAP = Source.MAP
local TESTS = Source.TESTS
local SCENARIO_DIRECTORY = Source.SCENARIO_DIRECTORY
local SCENARIO_INDEX = Source.SCENARIO_INDEX
local IGNORE_FILE = Source.IGNORE_FILE
local SURFACE = Source.SURFACE
local COMMAND_REGISTRY = Source.COMMAND_REGISTRY
local RULE_REGISTRY = Source.RULE_REGISTRY
local EM_DASH = Source.EM_DASH
local AREA_MARKER = Source.AREA_MARKER
local PROOF_MARKER = Source.PROOF_MARKER
local TREE_MARKER = Source.TREE_MARKER
local QUICK_MARKER = Source.QUICK_MARKER
local OBLIGATIONS = Source.OBLIGATIONS
local backticked = Source.backticked
local areaName = Source.areaName
local tableAfter = Source.tableAfter
local requiredModules = Source.requiredModules
local ownerOf = Source.ownerOf
local inspect = Inspect.inspect
local check = Inspect.check

local function coverage(context: Rule.Context): { Coverage }
	local ordered: { Coverage } = {}
	local mapPath = context.path(MAP)
	if not Files.isFile(mapPath) then
		return ordered
	end
	local ownership: Ownership = { files = {}, directories = {} }
	local index: { [string]: Coverage } = {}
	local areaRows: { Row } = tableAfter(string.split(Files.text(mapPath), "\n"), AREA_MARKER) or {}
	for _, row in areaRows do
		if #row.cells < 2 then
			continue
		end
		local area = areaName(row.cells[1])
		local entry: Coverage = { area = area, specs = 0 }
		table.insert(ordered, entry)
		index[area] = entry
		for _, token in backticked(row.cells[2]) do
			if string.sub(token, -1) == "/" then
				ownership.directories[token] = area
			else
				ownership.files[token] = area
			end
		end
	end
	for _, relative in Files.walk(context.path(TESTS)) do
		if string.sub(relative, -12) ~= ".verify.luau" then
			continue
		end
		local hit: { [string]: boolean } = {}
		for _, file in requiredModules(context, TESTS .. "/" .. relative) do
			local area = ownerOf(ownership, file)
			if area ~= nil and not hit[area] and index[area] ~= nil then
				hit[area] = true
				index[area].specs += 1
			end
		end
	end
	return ordered
end

local function printCoverage(context: Rule.Context, _invocation: Cli.Invocation): number
	if not Files.isFile(context.path(MAP)) then
		print(("maintainer-map: %s is missing"):format(MAP))
		return 1
	end
	print("covering specs per area (one require hop out of each spec file):")
	for _, row in coverage(context) do
		print(("  %s: %d spec files"):format(row.area, row.specs))
	end
	return 0
end

local function printObligations(_context: Rule.Context, _invocation: Cli.Invocation): number
	print("maintainer-map enforces:")
	for index, obligation in OBLIGATIONS do
		print(("  %d. %s"):format(index, obligation))
	end
	return 0
end

local MAP_FIXTURE = table.concat({
	"# Map",
	"",
	AREA_MARKER,
	"",
	"| Area | Owns | Responsibility | Public seam |",
	"|---|---|---|---|",
	"| **root** | `src/init.luau`, `src/ui/` | Exports the table. | `Facet.controls` |",
	"| **themes** | `src/themes.luau` | Theme packages. | `Facet.themes` |",
	"",
	PROOF_MARKER,
	"",
	"| Area | Tests | Studio scenario | Extend via |",
	"|---|---|---|---|",
	"| **root** | `tests/root.verify.luau` | `all_controls` | [Adding a control](extending/new-control.md) |",
	"| **themes** | `tests/themes.verify.luau` | None "
		.. EM_DASH
		.. " a live suite covers it. | [Adding a control](extending/new-control.md) |",
	"",
	TREE_MARKER,
	"",
	"| Directory | Holds | Check |",
	"|---|---|---|",
	"| `src/` | The library. | `lute run tools/facet check doc-style maintainer-map` |",
	"| `tests/` | The specs. | `lute run tools/facet check maintainer-map --counts` |",
	"| `docs/` | The guide. | `lute run tools/facet check doc-style --warnings --root .` |",
	"| `examples/` | The gallery. | `lute run tools/facet version` |",
	"| `tools/` | The tools. | `lute run tools/facet check <rule> --selftest` and `tools/facet/init.luau` |",
	"",
	QUICK_MARKER,
	"",
	"| Question | Answer | Read |",
	"|---|---|---|",
	"| Where does a control go? | In its family. | [Adding a control](extending/new-control.md#steps) |",
	"",
}, "\n")

local function command(name: string, values: string?): string
	return ('local command = { name = "%s", values = { %s } }\nreturn command\n'):format(name, values or "")
end

local function fixture(): { [string]: string }
	return {
		[MAP] = MAP_FIXTURE,
		["src/init.luau"] = "return {}\n",
		["src/ui/button.luau"] = "return {}\n",
		["src/themes.luau"] = "return {}\n",
		["tests/root.verify.luau"] = 'local Facet = require("../src")\nreturn Facet\n',
		["tests/themes.verify.luau"] = "local themes = require('../src/themes')\nreturn themes\n",
		[SCENARIO_INDEX] = 'return { "all_controls" }\n',
		[SCENARIO_DIRECTORY .. "/all_controls.luau"] = "return {}\n",
		[SCENARIO_DIRECTORY .. "/unlisted.luau"] = "return {}\n",
		["docs/extending/new-control.md"] = "# Adding a control\n\n## Steps\n",
		[SURFACE] = "VERSION 1.0.0\nVERSION : string\ncontrols : function\nthemes : table\n  themes.define : function\ncontrols(runtime).Button : function\ntype Theme\n",
		[IGNORE_FILE] = "build/\n",
		["build/output.txt"] = "",
		["tools/facet/init.luau"] = "return nil\n",
		[COMMAND_REGISTRY] = 'local commands = { require("@self/version"), require("@self/check") }\nreturn commands\n',
		["tools/facet/commands/version.luau"] = command("version"),
		["tools/facet/commands/check.luau"] = command("check", '"root"'),
		[RULE_REGISTRY] = 'local rules = { require("@self/doc_style"), require("@self/maintainer_map") }\nreturn rules\n',
		["tools/facet/checks/doc_style.luau"] = 'local rule\nrule = { name = "doc-style", actions = { warnings = {} } }\nreturn rule\n',
		["tools/facet/checks/maintainer_map.luau"] = 'return { name = "maintainer-map", actions = { counts = {}, ["rules"] = {} } }\n',
	}
end

local function replaceOnce(text: string, find: string, replacement: string): string
	local start, finish = string.find(text, find, 1, true)
	if start == nil or finish == nil then
		error(("the fixture map does not contain '%s'"):format(find))
	end
	return string.sub(text, 1, start - 1) .. replacement .. string.sub(text, finish + 1)
end

local function dropLine(text: string, needle: string): string
	local kept: { string } = {}
	local dropped = false
	for _, line in string.split(text, "\n") do
		if not dropped and string.find(line, needle, 1, true) ~= nil then
			dropped = true
			continue
		end
		table.insert(kept, line)
	end
	if not dropped then
		error(("no fixture line contains '%s'"):format(needle))
	end
	return table.concat(kept, "\n")
end

local function planted(
	test: Verify.Context,
	edit: ((string) -> string)?,
	extra: { [string]: string }?,
	expected: string
)
	local files = fixture()
	if edit then
		files[MAP] = edit(files[MAP])
	end
	for path, contents in extra or {} do
		files[path] = contents
	end
	Rule.within(test, files, function(context)
		Selftest.expectContains(check(context), expected)
	end)
end

local function register(harness: Verify.Harness, prefix: string)
	local function plantedReplacement(test: Verify.Context, find: string, to: string, expectText: string)
		planted(test, function(t)
			return replaceOnce(t, find, to)
		end, nil, expectText)
	end
	local case = Selftest.cases(harness, prefix)
	case("the clean fixture passes and counts each table", function(test)
		Rule.within(test, fixture(), function(context)
			local findings, counts = inspect(context)
			Verify.expect(findings):toEqual({})
			Verify.expect(counts.areas):toBe(2)
			Verify.expect(counts.srcModules):toBe(3)
			Verify.expect(counts.treeEntries):toBe(5)
			Verify.expect(counts.seams):toBe(2)
			Verify.expect(counts.commands):toBe(5)
			Verify.expect(counts.playbooks):toBe(1)
		end)
	end)
	case("an unowned module is reported", function(test)
		planted(test, nil, { ["src/extra.luau"] = "return {}\n" }, "src/extra.luau is not owned by any area row")
	end)
	case("an unmapped top-level directory is reported and an ignored one is not", function(test)
		planted(
			test,
			nil,
			{ ["bench/scene.luau"] = "return {}\n" },
			"bench/ is a top-level directory that the tree table does not claim"
		)
		planted(test, function(t)
			return dropLine(t, "| `examples/` |")
		end, nil, "examples/ is a top-level directory")
	end)
	case("an unlinked playbook is reported", function(test)
		planted(
			test,
			nil,
			{ ["docs/extending/new-theme.md"] = "# Adding a theme\n" },
			"docs/extending/new-theme.md is an extension playbook that the map does not link"
		)
	end)
	case("tables out of order are reported", function(test)
		planted(test, function(t)
			return dropLine(t, "| **root** | `tests/")
		end, nil, "the area table has 2 rows and the proof table has 1")
	end)
	case("a missing marker, map or surface file is reported", function(test)
		plantedReplacement(test, QUICK_MARKER, "", "a table marker is missing")
		planted(test, nil, { [SURFACE] = "" }, "advertises the seam 'Facet.controls'")
		Rule.within(test, { ["src/init.luau"] = "return {}\n" }, function(context)
			Selftest.expectContains(check(context), "the maintainer map is missing")
		end)
	end)
	case("CRLF line endings in the map pass like LF", function(test)
		local files = fixture()
		files[MAP] = string.gsub(files[MAP], "\n", "\r\n")
		Rule.within(test, files, function(context)
			Verify.expect(check(context)):toEqual({})
		end)
	end)
	case("the counts action reports the covering specs of each area", function(test)
		Rule.within(test, fixture(), function(context)
			local shown: { string } = {}
			for _, row in coverage(context) do
				table.insert(shown, `{row.area}={row.specs}`)
			end
			Verify.expect(shown):toEqual({ "root=1", "themes=1" })
		end)
	end)
	local replacements: { { name: string, edits: { { string } } } } = {
		{
			name = "an owned module that does not exist is reported",
			edits = {
				{
					"`src/themes.luau`",
					"`src/no_such_module.luau`",
					"the 'themes' row owns 'src/no_such_module.luau', which does not exist",
				},
			},
		},
		{
			name = "a module with two owners is reported",
			edits = {
				{
					"`src/init.luau`, ",
					"`src/init.luau`, `src/themes.luau`, ",
					"'src/themes.luau' is owned by both 'root' and 'themes'",
				},
			},
		},
		{
			name = "a module owned directly and through its directory is reported",
			edits = {
				{
					"`src/themes.luau`",
					"`src/themes.luau`, `src/ui/button.luau`",
					"'src/ui/button.luau' is owned directly and through 'src/ui/'",
				},
			},
		},
		{
			name = "a missing repository path is reported",
			edits = {
				{
					"`tools/facet/init.luau`",
					"`tools/no_such_check.luau --check`",
					"names the path 'tools/no_such_check.luau'",
				},
			},
		},
		{
			name = "an unregistered facet command, rule or action is reported",
			edits = {
				{ "facet version", "facet versions", "names the facet command 'versions'" },
				{ "check doc-style maintainer-map", "check doc-style no-such-rule", "names the rule 'no-such-rule'" },
				{
					"maintainer-map --counts",
					"doc-style --counts",
					"passes '--counts' to `check`, which no named rule takes",
				},
			},
		},
		{
			name = "a spec named under an area it does not cover is reported",
			edits = {
				{
					"`tests/root.verify.luau`",
					"`tests/themes.verify.luau`",
					"the 'root' row names 'tests/themes.verify.luau', which requires no module of that area",
				},
			},
		},
		{
			name = "a missing, unregistered or unexplained scenario is reported",
			edits = {
				{ "`all_controls`", "`no_such_scenario`", "is not a module in examples/gallery/scenarios" },
				{ "`all_controls`", "`unlisted`", "the scenario 'unlisted' is not registered" },
				{
					`None {EM_DASH} a live suite covers it.`,
					"Nothing yet.",
					"the 'themes' row names no Studio scenario and gives no reason",
				},
			},
		},
		{
			name = "a public seam the library does not export is reported",
			edits = {
				{
					"`Facet.themes`",
					"`Facet.themez`",
					"advertises the seam 'Facet.themez', which the library does not export",
				},
				{ "`Facet.themes`", "`Facet.define`", "seam 'Facet.define'" },
			},
		},
		{
			name = "a broken link or anchor is reported",
			edits = {
				{
					"(extending/new-control.md)",
					"(extending/no-such-page.md)",
					"resolves to 'docs/extending/no-such-page.md' and does not exist",
				},
				{ "new-control.md#steps", "new-control.md#nowhere", "has no heading with that anchor" },
			},
		},
		{
			name = "a quick answer without a link is reported",
			edits = {
				{
					"[Adding a control](extending/new-control.md#steps)",
					"The playbook.",
					"quick answer 1 does not link the page",
				},
			},
		},
	}
	for _, spec in replacements do
		case(spec.name, function(test)
			for _, e in spec.edits do
				plantedReplacement(test, e[1], e[2], e[3])
			end
		end)
	end
end

local rule: Rule.Rule = {
	name = "maintainer-map",
	summary = "docs/MAINTAINERS.md agrees with the tree: owners, proof, directories, paths, commands and links.",
	check = check,
	register = register,
	actions = {
		counts = {
			summary = "Print the number of covering specs for each area.",
			run = printCoverage,
		},
		rules = {
			summary = "Print each obligation that the rule enforces.",
			run = printObligations,
		},
	},
}

return rule
