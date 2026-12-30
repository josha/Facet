--!strict
local Gate = require("../lib/gate")
local stringext = require("@std/stringext")
local luau = require("@lute/luau")
local Analyzer = require("../lib/analyzer")
local Cli = require("../lib/cli")
local ControlProps = require("../lib/control_props")
local Files = require("../lib/files")
local Generator = require("../lib/engine_generator")
local Json = require("../lib/json")
local Run = require("../lib/run")
local Analysis = require("./types_analysis")
local ProbesPart = require("./types_probes")
type Options = Analysis.Options

local USAGE = Analysis.USAGE
local ARTIFACTS = Analysis.ARTIFACTS
local LOCK = Analysis.LOCK
local PLUGIN_LOCK = Analysis.PLUGIN_LOCK
local fail = Analysis.fail
local decodeFile = Analysis.decodeFile
local uniqueName = Analysis.uniqueName
local prepareLuteTypes = Analysis.prepareLuteTypes
local definitions = Analysis.definitions
local analyze = Analysis.analyze
local projects = Analysis.projects
local withProbe = ProbesPart.withProbe
local selectTargets = ProbesPart.selectTargets
local check = ProbesPart.check

local function compileLute(files: { string }): { string }
	local problems: { string } = {}
	for _, file in files do
		local ok, problem = pcall(function()
			luau.load(luau.compile(Files.read(file)), file)
		end)
		if not ok then
			table.insert(problems, ("%s: %s"):format(file, tostring(problem)))
		end
	end
	return problems
end

local function compile(files: { string })
	local problems = compileLute(files)
	local log = Files.join(ARTIFACTS, "syntax.log")
	Files.write(log, if #problems > 0 then table.concat(problems, "\n") .. "\n" else "")
	if #problems > 0 then
		fail(("Pinned runtime compilation failed; see %s"):format(log))
	end
end

local function engineCheck(definitionsPath: string): (boolean, string)
	local source = Files.text(definitionsPath)
	local schema = Generator.schema(Json.decode(Files.read(Generator.SCHEMA)))
	local text = Generator.generate(source, schema)
	local formatted = Generator.format(text, Files.join(ARTIFACTS, uniqueName("engine_types_") .. ".luau"))
	return Files.text(Generator.OUTPUT) == formatted, formatted
end

local function engine(invocation: Cli.Invocation): number
	local definitionsPath = Cli.flag(invocation, "definitions") or definitions(LOCK)
	local creatorDocs = Cli.flag(invocation, "creator-docs")
	if creatorDocs ~= nil then
		local closure = Generator.closure(Generator.records(Files.text(definitionsPath)), Generator.CLASSES)
		Files.write(Generator.SCHEMA, Json.pretty(Generator.metadata(creatorDocs, closure)))
	end
	local matches, formatted = engineCheck(definitionsPath)
	if Cli.switch(invocation, "check") then
		if not matches then
			print("engine_types.luau differs; run lute run tools/facet types engine")
			return 1
		end
		print("native engine types match pinned declarations and writable metadata")
		return 0
	end
	Files.write(Generator.OUTPUT, formatted)
	print(("wrote %s"):format(Generator.OUTPUT))
	return 0
end

local function props(invocation: Cli.Invocation): number
	local stale, texts = ControlProps.stale(ARTIFACTS)
	if Cli.switch(invocation, "check") then
		if #stale > 0 then
			print(("control props differ; run lute run tools/facet types props: %s"):format(table.concat(stale, ", ")))
			return 1
		end
		print(("%d generated props modules match their option types"):format(#ControlProps.FAMILIES))
		return 0
	end
	while #stale > 0 do
		for _, output in stale do
			Files.write(output, texts[output])
			print(("wrote %s"):format(output))
		end
		stale, texts = ControlProps.stale(ARTIFACTS)
	end
	return 0
end

local function analyzerVersion()
	local reported = Run.capture({ "luau-lsp", "--version" })
	if not reported.ok then
		fail("Pinned luau-lsp is missing; run rokit install")
	end
	local expected = Json.stringField(decodeFile(LOCK), "analyzerVersion")
	if stringext.trim(reported.stdout) ~= expected then
		fail(
			("Analyzer %s differs from the pinned toolchain; run rokit install"):format(stringext.trim(reported.stdout))
		)
	end
end

local function pinned(tool: string): string
	local pin = string.match(Files.read("rokit.toml"), "\n" .. tool .. '%s*=%s*"[^"@]*@([^"]+)"')
	assert(pin)
	return pin
end

local function prepare(capture: typeof(Run.capture)?)
	local execute = capture or Run.capture
	for _, tool in { "rojo", "stylua" } do
		local pin = pinned(tool)
		local result = execute({ tool, "--version" })
		local version = string.match(result.stdout, "%d+%.%d+%.%d+")
		if not result.ok or version ~= pin then
			fail(`{tool} {tostring(version)} differs from pin {pin}; run rokit install`)
		end
		print(stringext.trim(result.stdout))
	end
	for _, tool in { "git", "bash" } do
		local result = execute({ tool, "--version" })
		if not result.ok then
			fail(`{tool} is missing from PATH: {result.stderr}`)
		end
	end
	analyzerVersion()
	prepareLuteTypes()
	definitions(LOCK)
	definitions(PLUGIN_LOCK)
	print("preflight: pinned tools, Lute typedefs and both Roblox definition locks are ready")
end

local function probeContext(
	file: string,
	contents: string,
	name: string,
	platform: Analyzer.Platform,
	flags: { string },
	line: number
): (boolean, string)
	local outcome = withProbe(file, contents, function(): { ok: boolean, log: string }
		local diagnostics, log = analyze({ file }, name, {}, platform, LOCK, flags)
		local own: { Analyzer.Diagnostic } = {}
		for _, diagnostic in diagnostics do
			if diagnostic.file == file then
				table.insert(own, diagnostic)
			end
		end
		return { ok = #own == 1 and own[1].line == line, log = log }
	end)
	return outcome.ok, outcome.log
end

local function liveSelftest(flags: { string }): number
	local solver = "new"
	local robloxOk, robloxLog = probeContext(
		Files.join(ARTIFACTS, uniqueName("_checker_") .. ".luau"),
		"--!strict\nlocal valid: UDim2 = UDim2.fromOffset(24, 24)\nlocal invalid: string = 42\nreturn valid, invalid\n",
		"selftest",
		"roblox",
		flags,
		3
	)
	print(
		("types selftest (%s solver): %s; valid native type accepted, wrong scalar rejected; %s"):format(
			solver,
			if robloxOk then "PASS" else "FAIL",
			robloxLog
		)
	)
	local luteOk, luteLog = probeContext(
		Files.join(ARTIFACTS, uniqueName("_checker_lute_") .. ".luau"),
		'--!strict\nlocal process = require("@std/process")\nlocal valid: { string } = process.args\nlocal invalid: string = 42\nreturn valid, invalid\n',
		"selftest-lute",
		"standard",
		flags,
		4
	)
	print(
		("types selftest lute (%s solver): %s; Lute standard library type accepted, wrong scalar rejected; %s"):format(
			solver,
			if luteOk then "PASS" else "FAIL",
			luteLog
		)
	)
	return if robloxOk and luteOk then 0 else 1
end

local function parseOptions(invocation: Cli.Invocation, offset: number): (Options?, string?)
	local solver: string = Cli.flag(invocation, "solver") or "new"
	if solver ~= "new" then
		return nil, "the current Luau solver is required"
	end
	local files: { string } = {}
	local given: { string } = invocation.repeated.files or {}
	for _, file in given do
		table.insert(files, file)
	end
	for index = offset, #invocation.positional do
		table.insert(files, invocation.positional[index])
	end
	if Cli.switch(invocation, "files") and #files == 0 then
		return nil, "--files needs at least one file"
	end
	local overrides: { string } = invocation.repeated.flag or {}
	for _, flag in overrides do
		if string.match(flag, "^LuauSolverV2=") and flag ~= "LuauSolverV2=true" then
			return nil, "the current Luau solver is required"
		end
	end
	local options: Options = {
		solver = solver,
		files = if #files > 0 then files else nil,
		flags = table.clone(overrides),
		sourceOnly = Cli.switch(invocation, "source-only"),
	}
	return options, nil
end

local function selftest(): number
	return Gate.selftest("tools/commands", "tools/commands::types::")
end

local function full(options: Options): number
	analyzerVersion()
	if options.files == nil then
		local matches = engineCheck(definitions(LOCK))
		if not matches then
			fail(
				"Native engine type generation differs: engine_types.luau differs; run lute run tools/facet types engine"
			)
		end
	end
	local targets = selectTargets(options)
	compile(targets)
	local _, luteFiles = Analyzer.partition(targets)
	local lute = if #luteFiles > 0 then prepareLuteTypes() else nil
	local projectList = if options.sourceOnly then nil else projects()
	return if check(options, targets, projectList, lute) then 0 else 1
end

local KNOWN = { "solver", "files", "flag", "source-only", "selftest", "check", "definitions", "creator-docs" }

local function run(invocation: Cli.Invocation): number
	local unknown = Cli.unknownFlags(invocation, KNOWN)
	if unknown ~= nil then
		print(("facet types: unknown option %s\n\n%s"):format(unknown, USAGE))
		return 2
	end
	local subcommand = invocation.positional[1]
	Files.makeDirectory(ARTIFACTS)
	local ok, code = pcall(function(): number
		if subcommand == "prepare" then
			if #invocation.positional ~= 1 or next(invocation.flags) ~= nil then
				print(USAGE)
				return 2
			end
			prepare()
			return 0
		end
		if subcommand == "engine" then
			return engine(invocation)
		end
		if subcommand == "props" then
			return props(invocation)
		end
		local offset = if subcommand == "selftest" then 2 else 1
		local options, problem = parseOptions(invocation, offset)
		if options == nil then
			print(("facet types: %s\n\n%s"):format(problem or "invalid options", USAGE))
			return 2
		end
		if subcommand == "selftest" or Cli.switch(invocation, "selftest") then
			if options.files ~= nil then
				print(("facet types: selftest takes no files\n\n%s"):format(USAGE))
				return 2
			end
			return selftest()
		end
		return full(options)
	end)
	if not ok then
		print(("types: FAIL; %s"):format(tostring(code)))
		return 1
	end
	return code
end

return { liveSelftest = liveSelftest, parseOptions = parseOptions, pinned = pinned, prepare = prepare, run = run }
