--!strict
local stringext = require("@std/stringext")
local path = require("@std/path")
local process = require("@std/process")
local system = require("@std/system")
local Analyzer = require("../lib/analyzer")
local Definitions = require("../lib/definitions")
local Files = require("../lib/files")
local Hash = require("../lib/hash")
local Json = require("../lib/json")
local Run = require("../lib/run")

local USAGE = [[usage: lute run tools/facet types [--solver new] [--flag KEY=VALUE]... [--source-only]
       lute run tools/facet types prepare
       lute run tools/facet types [--solver ...] --files FILE [FILE...]
       lute run tools/facet types selftest
       lute run tools/facet types engine [--check] [--definitions PATH] [--creator-docs PATH]
       lute run tools/facet types props [--check]
       lute run tools/facet types --selftest

The complete check type checks every tracked and untracked Luau file that Git does not
ignore, in each Rojo project context, in the Designer plugin context and in the Lute
context (tools/facet, tests/tools, tests/lute, tools/lute and the vendored Verify Lute runtime). It
requires strict directives, zero blocking diagnostics and the rejection of every public
negative probe. Analysis uses the current Luau solver.

--files checks only the named targets and records dependency diagnostics separately.
--source-only checks Facet-owned source without the public probes.
selftest selects the checker cases, then proves that the analyzer accepts a native UDim2
and a Lute standard library type and rejects an incompatible scalar in each context.
engine checks or regenerates src/ui/engine_types.luau from the pinned declarations
and tools/typecheck/engine_members.json; --creator-docs refreshes that metadata.
props checks or regenerates the flat control property types in src/ui/*_props.luau
from the option tables in src/ui/*_types.luau.
--selftest selects all checker and analyzer cases.]]

local ARTIFACTS = "artifacts/verify/types"
local LOCK = "tools/typecheck/roblox.lock.json"
local PLUGIN_LOCK = "tools/typecheck/roblox-plugin.lock.json"
local DEFAULT_FLAGS =
	{ "LuauTarjanChildLimit=100000", "LuauTypeInferIterationLimit=100000", "LuauSolverConstraintLimit=100000" }
local ANALYZER_TIMEOUT = 600
local ANALYZER_MEMORY_GIB = 2
local ARGUMENT_BUDGET = if system.win32 then 24000 else 1000000
local INVENTORY = { "ls-files", "--cached", "--others", "--exclude-standard", "-z", "--", "*.luau" }
local PROJECTS = { "ls-files", "--cached", "--others", "--exclude-standard", "-z", "--", "*project.json" }

export type Context = {
	run: Analyzer.Run,
	classified: Analyzer.Classified,
	log: string,
}

export type Options = {
	solver: string,
	files: { string }?,
	flags: { string },
	sourceOnly: boolean,
}

export type Probes = {
	count: number,
	missed: { string },
	unexpected: { Analyzer.Diagnostic },
	log: string,
}

export type Report = {
	ok: boolean,
	owned: { Analyzer.Diagnostic },
	external: { Analyzer.Diagnostic },
	document: Json.Object,
}

export type LuteTypes = { version: string, pin: string, typedefs: string }

local function fail(message: string): never
	error(message, 0)
end

local function home(): string
	return Files.normalize(path.format(process.homedir()))
end

local function decodeFile(file: string): Json.Object
	local value, problem = Json.tryDecode(Files.read(file))
	local object = Json.asObject(value)
	if problem ~= nil or object == nil then
		return fail(("%s is not a JSON object: %s"):format(file, problem or "wrong shape"))
	end
	return object
end

local function record(fields: { { string | unknown } }): Json.Object
	local object = Json.object()
	for _, pair in fields do
		local key = pair[1]
		assert(type(key) == "string")
		Json.set(object, key, if pair[2] == nil then Json.null else pair[2])
	end
	return object
end

local function encodeDiagnostic(diagnostic: Analyzer.Diagnostic): Json.Object
	return record({
		{ "file", diagnostic.file },
		{ "line", diagnostic.line },
		{ "column", diagnostic.column },
		{ "kind", diagnostic.kind },
		{ "message", diagnostic.message },
	})
end

local function encodeDiagnostics(list: { Analyzer.Diagnostic }): Json.Array
	local encoded = Json.array()
	for _, diagnostic in list do
		table.insert(encoded, encodeDiagnostic(diagnostic))
	end
	return encoded
end

local function flagsFor(overrides: { string }): { string }
	local flags = table.clone(DEFAULT_FLAGS)
	table.insert(flags, "LuauSolverV2=true")
	table.move(overrides, 1, #overrides, #flags + 1, flags)
	return flags
end

local function uniqueName(prefix: string): string
	return ("%s%d_%d"):format(prefix, process.pid(), math.random(1, 1000000000))
end

local EXTERNAL: { [string]: boolean } = {
	["pkg.lock.luau"] = true,
	[".github/library-benchmarks/check.luau"] = true,
}

local function repositoryFiles(): { string }
	local listed = Run.git(INVENTORY)
	if not listed.ok then
		fail("git ls-files failed: " .. stringext.trim(listed.stderr))
	end
	local files: { string } = {}
	for _, file in Analyzer.inventory(listed.stdout, Files.isFile) do
		if not EXTERNAL[file] then
			table.insert(files, file)
		end
	end
	return files
end

local function scratchDirectory(): string
	local directory = Files.join(ARTIFACTS, uniqueName("setup-"))
	Files.makeDirectory(directory)
	return directory
end

local function lutePin(rokit: string): (string?, string?)
	local pin = string.match(rokit, '\nlute%s*=%s*"[^"@]*@([^"]+)"')
	if pin == nil then
		return nil, nil
	end
	return pin, string.match(pin, "^(%d+%.%d+%.%d+)")
end

local function matchesLutePin(version: string, pin: string, base: string): boolean
	return version == pin or version == base
end

local function aliasProblem(luaurc: unknown, base: string): string?
	local aliases = Json.objectField(luaurc, "aliases")
	for _, alias in { "std", "lute" } do
		local value = Json.stringField(aliases, alias)
		local expected = ("/.lute/typedefs/%s/%s"):format(base, alias)
		if value == nil or string.sub(Files.normalize(value), -#expected) ~= expected then
			return (".luaurc aliases @%s to %s; expected ~%s"):format(alias, tostring(value), expected)
		end
	end
	return nil
end

local function prepareLuteTypes(): LuteTypes
	local pin, base = lutePin(Files.text("rokit.toml"))
	if pin == nil or base == nil then
		return fail("rokit.toml does not pin lute")
	end
	local reported = Run.capture({ Run.lute(), "--version" })
	local version = stringext.trim(reported.stdout)
	if not reported.ok or not matchesLutePin(version, pin, base) then
		fail(("Lute %s differs from the rokit.toml pin %s; run rokit install"):format(version, tostring(pin)))
	end
	local problem = aliasProblem(Json.decode(Files.read(".luaurc")), base)
	if problem ~= nil then
		fail(problem)
	end
	local scratch = scratchDirectory()
	local setup = Run.capture({ Run.lute(), "setup" }, { cwd = scratch, timeout = 120 })
	Files.remove(scratch)
	if not setup.ok then
		fail("lute setup failed: " .. stringext.trim(setup.stdout .. setup.stderr))
	end
	local typedefs = Files.join(home(), ".lute/typedefs", base)
	for _, library in { "std", "lute" } do
		if not Files.isDirectory(Files.join(typedefs, library)) then
			fail(("lute setup did not write %s/%s"):format(typedefs, library))
		end
	end
	return { version = version, pin = pin, typedefs = "~/.lute/typedefs/" .. base }
end

local function definitions(lockFile: string): string
	local file = Files.join(ARTIFACTS, if lockFile == PLUGIN_LOCK then "roblox-plugin.d.luau" else "roblox.d.luau")
	return Definitions.resolve(lockFile, file)
end

local function analyze(
	files: { string },
	name: string,
	extra: { string },
	platform: Analyzer.Platform,
	lockFile: string,
	flags: { string }
): ({ Analyzer.Diagnostic }, string)
	local base: { string } = { "luau-lsp", "analyze" }
	if platform == "roblox" then
		table.insert(base, "--platform")
		table.insert(base, "roblox")
		table.insert(base, "--definitions=" .. definitions(lockFile))
	else
		table.insert(base, "--platform=standard")
		table.insert(base, "--base-luaurc=.luaurc")
	end
	table.move(extra, 1, #extra, #base + 1, base)
	for _, flag in flags do
		table.insert(base, "--flag:" .. flag)
	end
	local fixed = 0
	for _, argument in base do
		fixed += #argument + 3
	end
	local log = Files.join(ARTIFACTS, name .. "-v2.log")
	local outputs: { string } = {}
	local diagnostics: { Analyzer.Diagnostic } = {}
	local root = Files.cwd()
	for _, chunk in Analyzer.chunks(files, ARGUMENT_BUDGET - fixed) do
		local argv = table.clone(base)
		table.move(chunk, 1, #chunk, #argv + 1, argv)
		local result = Run.capture(argv, { timeout = ANALYZER_TIMEOUT })
		local output = string.gsub(result.stdout .. result.stderr, "\r\n", "\n")
		table.insert(outputs, output)
		local found = Analyzer.parse(output, root)
		if result.timedOut then
			Files.write(log, table.concat(outputs))
			fail(("Analyzer timed out after %ds; see %s"):format(ANALYZER_TIMEOUT, log))
		end
		if (result.code ~= 0 and result.code ~= 1) or (result.code ~= 0 and #found == 0) then
			Files.write(log, table.concat(outputs))
			fail(
				("Analyzer failed without usable diagnostics (exit code %d, %d targets); see %s"):format(
					result.code,
					#chunk,
					log
				)
			)
		end
		table.move(found, 1, #found, #diagnostics + 1, diagnostics)
	end
	Files.write(log, table.concat(outputs))
	return Analyzer.dedupe(diagnostics), log
end

local function analyzerLimit(): number
	local asked = process.env.FACET_TEST_WORKERS
	local override = if asked ~= nil then tonumber(asked) else nil
	if override ~= nil and override >= 1 and override % 1 == 0 then
		return override
	end
	local memorySlots = math.floor(system.totalMemory() / 1024 / ANALYZER_MEMORY_GIB)
	return math.max(1, math.min(system.threadCount(), memorySlots))
end

local function projects(): { Analyzer.Project }
	local listed = Run.git(PROJECTS)
	if not listed.ok then
		fail("git ls-files failed: " .. stringext.trim(listed.stderr))
	end
	local names: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, project in string.split(listed.stdout, "\0") do
		if project ~= "" and not seen[project] and Files.isFile(project) then
			seen[project] = true
			table.insert(names, project)
		end
	end
	table.sort(names)
	local root = Files.cwd()
	local list: { Analyzer.Project } = {}
	for _, project in names do
		local name = "project-" .. string.sub(Hash.sha256(project), 1, 12)
		local sourcemap = Files.join(ARTIFACTS, name .. ".sourcemap.json")
		local built = Run.capture({ "rojo", "sourcemap", project, "--absolute", "-o", sourcemap }, { timeout = 300 })
		if not built.ok then
			fail(("rojo sourcemap %s failed: %s"):format(project, stringext.trim(built.stderr)))
		end
		local mapped: { string } = {}
		local verbatim = false
		local function visit(node: unknown)
			local filePaths: Json.Array = Json.arrayField(node, "filePaths") or {}
			for index, file in filePaths do
				if type(file) ~= "string" then
					continue
				end
				local plain = Analyzer.withoutVerbatimPrefix(file)
				if plain ~= file then
					filePaths[index] = plain
					verbatim = true
				end
				if string.sub(plain, -5) == ".luau" then
					table.insert(mapped, Analyzer.relative(plain, root))
				end
			end
			local children: Json.Array = Json.arrayField(node, "children") or {}
			for _, child in children do
				visit(child)
			end
		end
		local tree = Json.decode(Files.read(sourcemap))
		visit(tree)
		if verbatim then
			Files.write(sourcemap, Json.encode(tree))
		end
		table.insert(list, { project = project, name = name, sourcemap = sourcemap, mapped = mapped })
	end
	return list
end

return {
	ARTIFACTS = ARTIFACTS,
	INVENTORY = INVENTORY,
	LOCK = LOCK,
	PLUGIN_LOCK = PLUGIN_LOCK,
	USAGE = USAGE,
	aliasProblem = aliasProblem,
	analyze = analyze,
	analyzerLimit = analyzerLimit,
	decodeFile = decodeFile,
	definitions = definitions,
	encodeDiagnostics = encodeDiagnostics,
	fail = fail,
	flagsFor = flagsFor,
	lutePin = lutePin,
	matchesLutePin = matchesLutePin,
	prepareLuteTypes = prepareLuteTypes,
	projects = projects,
	record = record,
	repositoryFiles = repositoryFiles,
	uniqueName = uniqueName,
}
