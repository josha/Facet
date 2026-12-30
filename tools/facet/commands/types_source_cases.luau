--!strict
local Verify = require("@verify/src/core")
local Analyzer = require("../lib/analyzer")
local Cli = require("../lib/cli")
local ControlProps = require("../lib/control_props")
local DesignFields = require("../lib/design_fields")
local Json = require("../lib/json")
local Rule = require("../lib/rule")
local Analysis = require("./types_analysis")
local ProbesPart = require("./types_probes")
local Stages = require("./types_stages")
type Context = Analysis.Context
type Options = Analysis.Options
type Probes = Analysis.Probes
type Report = Analysis.Report

local INVENTORY = Analysis.INVENTORY
local record = Analysis.record
local flagsFor = Analysis.flagsFor
local assemble = ProbesPart.assemble
local parseOptions = Stages.parseOptions

local function diagnostic(file: string, line: number?): Analyzer.Diagnostic
	return { file = file, line = line or 2, column = 1, kind = "TypeError", message = "wrong value" }
end

local FIXTURE_FILES = {
	"src/a.luau",
	"src/vendor/dependency.luau",
	"tests/a.luau",
	"examples/a.luau",
	"bench/a.luau",
	"tools/design_playground/a.luau",
}

local FIXTURE_LOCKS: { [string]: unknown } = {
	game = record({ { "security", "None" } }),
	plugin = record({ { "security", "PluginSecurity" } }),
	lute = Json.null,
}

local function robloxRun(targets: { string }): Analyzer.Run
	return { targets = targets, name = "all", extra = {}, platform = "roblox", plugin = false, project = nil }
end

local function fixtureReport(
	diagnostics: { Analyzer.Diagnostic },
	files: { string }?,
	solver: string?,
	missingStrict: { string }?
): Report
	local options: Options = { solver = solver or "new", files = files, flags = {}, sourceOnly = false }
	local targets: { string } = files or FIXTURE_FILES
	local targetSet: { [string]: boolean } = {}
	for _, file in targets do
		targetSet[file] = true
	end
	local run = robloxRun(FIXTURE_FILES)
	local public = files == nil
	local context: Context = {
		run = run,
		classified = Analyzer.classify(run, diagnostics, public, targetSet),
		log = "all.log",
	}
	local probes: Probes? = if public then { count = 1, missed = {}, unexpected = {}, log = "negative.log" } else nil
	return assemble(options, targets, flagsFor({}), missingStrict or {}, { context }, probes, FIXTURE_LOCKS)
end

local function fileList(diagnostics: { Analyzer.Diagnostic }): { string }
	local list: { string } = {}
	for _, item in diagnostics do
		table.insert(list, ("%s:%d"):format(item.file, item.line))
	end
	return list
end

local function registerSources(harness: Verify.Harness, prefix: string, idPrefix: string): ()
	harness:case(prefix .. "design fields follow constructor declarations and arbitrary type aliases", {
		id = idPrefix .. "design fields follow constructor declarations and arbitrary type aliases",
		run = function(test: Verify.Context): ()
			local fixture = Rule.fixture(test, {
				["src/ui/control_types.luau"] = [[--!strict
local Props = require("./input_props")
type Constructor<P, N> = (P, string?) -> N
export type DirectConstructor = <T>(Props.DirectProps<T>, string?) -> {}
type ArbitraryName = <T>(Props.IndirectProps<T>, string?) -> {}
export type IndirectConstructor = ArbitraryName
export type Controls = {
	Direct: DirectConstructor,
	Indirect: IndirectConstructor,
	Plain: Constructor<Props.PlainProps, {}>,
}
return {}
]],
				["src/ui/input_props.luau"] = [[--!strict
export type DirectProps<T> = { value: T, caption: string }
export type IndirectProps<T> = { value: T, enabled: boolean }
export type PlainProps = { count: number }
return {}
]],
				["src/vendor/compose/src/core/init.luau"] = "--!strict\nreturn {}\n",
			})
			local generated = DesignFields.generate(fixture.root)
			local codes: { [string]: string } = {}
			local index = 0
			for line in string.gmatch(assert(string.match(generated, "local FIELDS = %[%[\n(.-)%]%]")), "[^\n]+") do
				index += 1
				codes[line] = tostring(index)
			end
			local text, boolean = assert(codes["string:::"]), assert(codes["boolean:::"])
			local number, value = assert(codes["number:::"]), assert(codes["value:::"])
			Verify.expect(generated):toContain(`\nDirect - {text}:caption {value}:value\n`)
			Verify.expect(generated):toContain(`\nIndirect - {boolean}:enabled {value}:value\n`)
			Verify.expect(generated):toContain(`\nPlain - {number}:count\n`)
		end,
	})
	harness:case(prefix .. "control option origins retain native hooks, binding variants and aliases", {
		id = idPrefix .. "control option origins retain native hooks, binding variants and aliases",
		run = function(test: Verify.Context): ()
			local origins = ControlProps.optionOrigins(".")
			Verify.expect(origins.ButtonProps.ref):toBe("TextButtonProps")
			Verify.expect(origins.ToggleCellProps.value):toBe("CellBinding")
			Verify.expect(origins.ToggleRequestProps.value):toBe("RequestBinding")
			Verify.expect(origins.SliderCellProps.range):toBe("SliderCellBinding")
			Verify.expect(origins.SliderRangeProps.range):toBe("SliderRangeBinding")
			Verify.expect(origins.CollectionSpec.from):toBe(origins.KeyedCollectionSpec.from)
			Verify.expect(origins.KeyedCollectionSpec.rowActions):toBe(nil)
		end,
	})
	harness:case(prefix .. "control props preserve explicit field access in flat and variant records", {
		id = idPrefix .. "control props preserve explicit field access in flat and variant records",
		run = function(test: Verify.Context): ()
			local fixture = Rule.fixture(test, {})
			local generated = ControlProps.generate({
				output = "access_props.luau",
				modules = { Nav = "./navigation_types" },
				recipes = {
					{
						name = "Flat",
						params = "P",
						native = "FrameProps",
						parts = { "Nav.AlertOptions<P>" },
					},
					{
						name = "Choice",
						params = "P",
						native = "FrameProps",
						variants = {
							{ name = "First", parts = { "Nav.AlertOptions<P>" } },
							{ name = "Second", parts = { "Nav.AlertOptions<P>" } },
						},
					},
				},
			}, fixture.root)
			Verify.expect(generated):toContain("read title: Nav.AlertText<P>?")
			Verify.expect(generated):toContain("read title: TitleField")
			Verify.expect(generated):toContain("\n\tName: Engine.ValueString?")
			local composed = ControlProps.generate({
				output = "access_props.luau",
				modules = { Inputs = "./input_types", Dates = "./date_time_picker_types" },
				recipes = {
					{ name = "FlatProps", native = "FrameProps", parts = { "Dates.DateTimePickerOptions" } },
					{
						name = "ChoiceProps",
						native = "TextButtonProps",
						variants = {
							{ name = "FirstProps", parts = { "Inputs.LevelCellBinding" } },
							{ name = "SecondProps", parts = { "Inputs.LevelReadOnlyBinding" } },
						},
					},
				},
			}, fixture.root)
			Verify.expect(composed)
				:toContain('Engine.Root<"FlatProps", Frame> & Engine.FrameFields & Dates.DateTimePickerOptions')
			Verify.expect(composed):toContain("read presets: { read [number]: Dates.Preset }?")
			Verify.expect(composed):toContain('export type FirstPropsInput = index<Forms, "FirstPropsInput">')
			Verify.expect(composed):toContain("export type ChoiceProps = FirstProps | SecondProps")
		end,
	})
	harness:case(prefix .. "Studio verification uses plugin definitions without widening game code", {
		id = idPrefix .. "Studio verification uses plugin definitions without widening game code",
		run = function(): ()
			Verify.expect(Analyzer.isPlugin("tools/studio/live/interactive.luau")):toBe(true)
			Verify.expect(Analyzer.isPlugin("tools/design_playground/init.luau")):toBe(true)
			Verify.expect(Analyzer.isPlugin("src/ui/input.luau")):toBe(false)
			Verify.expect(Analyzer.isPlugin("examples/gallery/client/init.luau")):toBe(false)
		end,
	})
	harness:case(prefix .. "inventory includes each repository area and untracked files", {
		id = idPrefix .. "inventory includes each repository area and untracked files",
		run = function(test: Verify.Context): ()
			local existing: { [string]: boolean } = {}
			for _, file in FIXTURE_FILES do
				existing[file] = true
			end
			existing["examples/new.luau"] = true
			local listing = table.concat(FIXTURE_FILES, "\0") .. "\0examples/new.luau\0src/deleted.luau\0src/a.luau\0"
			local expected = table.clone(FIXTURE_FILES)
			table.insert(expected, "examples/new.luau")
			table.sort(expected)
			Verify.expect(Analyzer.inventory(listing, function(file: string): boolean
				return existing[file] == true
			end)):toEqual(expected)
			Verify.expect(table.find(INVENTORY, "--others") ~= nil):toBeTrueWith("the inventory omits untracked files")
			Verify.expect(table.find(INVENTORY, "--cached") ~= nil):toBeTrueWith("the inventory omits tracked files")
		end,
	})
	harness:case(prefix .. "complete check blocks dependency errors", {
		id = idPrefix .. "complete check blocks dependency errors",
		run = function(test: Verify.Context): ()
			local report = fixtureReport({ diagnostic("src/vendor/dependency.luau") })
			Verify.expect(report.ok):toBe(false)
			Verify.expect(fileList(report.owned)):toEqual({ "src/vendor/dependency.luau:2" })
			Verify.expect(fileList(report.external)):toEqual({})
			Verify.expect(Json.strings(report.document.targets) or {}):toEqual(FIXTURE_FILES)
			Verify.expect(Json.field(report.document, "mode")):toBe("full")
		end,
	})
	harness:case(prefix .. "analyzer report keeps the type mismatch details", {
		id = idPrefix .. "analyzer report keeps the type mismatch details",
		run = function(test: Verify.Context): ()
			local output =
				"tests/a.luau(2,1): TypeError: Expected this to be\n\t'string'\nbut got\n\t'number'\ntests/a.luau(3,1): SyntaxError: missing end\n"
			local diagnostics = Analyzer.parse(output, "/repo")
			Verify.expect(#diagnostics):toBe(2)
			Verify.expect(
				diagnostics[1] ~= nil and string.find(diagnostics[1].message, "but got\n\t'number'", 1, true) ~= nil
			)
				:toBeTrueWith("the first message lost its detail")
			Verify.expect(diagnostics[2] and diagnostics[2].message):toBe("missing end")
			Verify.expect(diagnostics[1] and diagnostics[1].file):toBe("tests/a.luau")
		end,
	})
	harness:case(prefix .. "focused check records dependencies separately", {
		id = idPrefix .. "focused check records dependencies separately",
		run = function(test: Verify.Context): ()
			local report = fixtureReport({ diagnostic("src/vendor/dependency.luau") }, { "src/a.luau" })
			Verify.expect(report.ok):toBe(true)
			Verify.expect(fileList(report.external)):toEqual({ "src/vendor/dependency.luau:2" })
			Verify.expect(Json.field(report.document, "mode")):toBe("focused")
			Verify.expect(Json.isNull(report.document.publicProbes)):toBe(true)
		end,
	})
	harness:case(prefix .. "strict cannot be disabled later in a file", {
		id = idPrefix .. "strict cannot be disabled later in a file",
		run = function(test: Verify.Context): ()
			local report = fixtureReport({}, nil, nil, { "bench/a.luau" })
			Verify.expect(Analyzer.missingStrict("--!strict\n--!nocheck\nreturn {}\n")):toBe(true)
			Verify.expect(Analyzer.missingStrict("--!strict\n--!nonstrict\nreturn {}\n")):toBe(true)
			Verify.expect(Analyzer.missingStrict("--!nonstrict\nreturn {}\n")):toBe(true)
			Verify.expect(Analyzer.missingStrict("--!strict\r\nreturn {}\r\n")):toBe(false)
			Verify.expect(Analyzer.missingStrict("--!strict\n--!nocheckers\nreturn {}\n")):toBe(false)
			Verify.expect(Analyzer.missingStrict("--!strict")):toBe(true)
			Verify.expect(report.ok):toBe(false)
			Verify.expect(Json.strings(report.document.missingStrict) or {}):toEqual({ "bench/a.luau" })
		end,
	})
	harness:case(prefix .. "new solver has no diagnostic allowance", {
		id = idPrefix .. "new solver has no diagnostic allowance",
		run = function(test: Verify.Context): ()
			local report = fixtureReport({ diagnostic("tests/a.luau") }, nil, "new")
			Verify.expect(report.ok):toBe(false)
			Verify.expect(Json.strings(report.document.flags) or {}):toEqual({
				"LuauTarjanChildLimit=100000",
				"LuauTypeInferIterationLimit=100000",
				"LuauSolverConstraintLimit=100000",
				"LuauSolverV2=true",
			})
		end,
	})
	harness:case(prefix .. "the current solver is required", {
		id = idPrefix .. "the current solver is required",
		run = function(test: Verify.Context): ()
			local options = assert(parseOptions(Cli.parse({ "types" }), 1))
			Verify.expect(options.solver):toBe("new")
			for _, arguments in
				{
					{ "types", "--solver", "old" },
					{ "types", "--solver", "both" },
					{ "types", "--flag", "LuauSolverV2=false" },
				}
			do
				local refused, problem = parseOptions(Cli.parse(arguments, { "solver", "flag" }), 1)
				Verify.expect(refused):toBe(nil)
				Verify.expect(problem):toBe("the current Luau solver is required")
			end
		end,
	})
end

return {
	FIXTURE_FILES = FIXTURE_FILES,
	diagnostic = diagnostic,
	fileList = fileList,
	registerSources = registerSources,
	robloxRun = robloxRun,
}
