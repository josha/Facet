--!strict
local fs = require("@std/fs")
local system = require("@std/system")
local Cli = require("../lib/cli")
local Evidence = require("../lib/perf_evidence")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Lute = require("@verify/src/lute")
local Memory = require("../checks/perf_memory")
local Footprint = require("../checks/perf_footprint")
local Paired = require("../lib/perf_paired")
local Place = require("../lib/perf_place")
local Run = require("../lib/run")

local USAGE = [[usage: lute run tools/facet perf <subcommand> [options]

subcommands:
  run [baseline]                run every scene on each profile and check the trend budgets (exit 2 on a
                                host timing failure); baseline rewrites bench/perf_budgets.json instead
  baseline SCENE...             rebaseline only the named scenes in bench/perf_budgets.json
  prove-gate                    inject a regression, prove that run fails, then rerun it clean
  budgets                       check bench/perf_budgets.json and the last perf run's skipped device budgets
  metrics                       check the metric rows of artifacts/phase-4/perf.json (exit 2 when it is absent)
  memory [REPORT.json]          gate exact teardown counts and report resource growth during churn
  footprint [REPORT.json]       measure control resources and check the committed ceilings
  capture --workspace DIR --out DIR [--devices a,b] [--tap TEXT]...
                                capture a built game in owned Studio sessions, without an agent
  profile SCENE [TRACE.json]    sample the unchanged scene with the Lute profiler
  prove-memory-gate             plant native and Compose leaks and prove that the teardown gate fails
  prove-retained-memory [--out DIR] [--shard K/N]
                                compare unchanged and retained-allocation controls for every paired scene, or one shard's scenes
  affected [--retained] BASE    run paired performance unless only documents changed; exit 3 when unchanged
                                --retained selects the retained heap proof from the files its entry points require
  scenes [--themes]             check that each production (or theme-swap) scene did its work
  place [--no-build]            build examples/performance.project.json and check the place
  paired run --out DIR [--rounds N] [--scenes a,b | --shard K/N] [--skip-bench] [--own-tools] [--gate] [--summary FILE] LABEL=WORKTREE...
                                run the paired scenes and the bench in each worktree, round by round
                                --gate requires two arms and six full rounds; pass after three or continue all measurements through six; invalid evidence exits 2, invalid CPU calibration exits 75
  paired report DIR FIRST SECOND --rounds N [--scenes a,b] [--skip-bench] [--gate] [--summary FILE]
                                require complete timing and retained heap measurements; invalid evidence exits 2; --gate exits 1 for a consistent latency or retained heap regression; --summary appends the summary and tables as Markdown
  aggregate [--all] [--layout] DUMP.html...
                                read a MicroProfiler HTML dump's aggregate timer table
  publish DIR COMMIT DATE PAIRED_DIR...
                                append the pr arm's paired scene and microbenchmark medians to DIR/results and render DIR/README.md
  spec-timings [OUTCOME.json] [OUTPUT.tsv]
                                write per-spec case timings from the last gate outcome

Every subcommand accepts --selftest to run its cases against fixture data.

aggregate reads a reader, not a check: it has no pass/fail. WINDOW=0 means the
MicroProfiler accumulator collected no frames, so the capture has no timings.
On a healthy Facet capture Facet/tick equals the frame window (tick==window).
--all prints every scope, not only Facet/* and LuauUI/*. --layout prints the
engine's Relayout/Update/Resize records from the name blob.]]

local AGGREGATE_USAGE = [[usage: lute run tools/facet perf aggregate <dump.html> [<dump.html> ...]
       lute run tools/facet perf aggregate --all <dump.html>     every scope, not just Facet/*
       lute run tools/facet perf aggregate --layout <dump.html>  the Relayout/Update/Resize records]]

local function failLines(errors: { string }): number
	for _, message in errors do
		print("FAIL " .. message)
	end
	return 1
end

local function readJson(path: string): unknown
	return Json.decode(Files.read(path))
end

local function deviceDocuments(directory: string): { unknown }
	local documents: { unknown } = {}
	for _, entry in Files.list(directory) do
		if string.sub(entry.name, -5) == ".json" then
			local ok, contents = pcall(Files.read, Files.join(directory, entry.name))
			if ok then
				local value, problem = Json.tryDecode(contents)
				if problem == nil then
					table.insert(documents, value)
				end
			end
		end
	end
	return documents
end

local function budgets(): number
	if not Files.isFile(Evidence.BUDGETS) then
		print(("perf budgets: FAIL - %s is missing"):format(Evidence.BUDGETS))
		return 1
	end
	if not Files.isFile(Evidence.PERF) then
		print(("perf budgets: FAIL - %s is missing; run lute run tools/facet perf run first"):format(Evidence.PERF))
		return 1
	end
	local outcome = Evidence.budgets(
		readJson(Evidence.BUDGETS),
		readJson(Evidence.PERF),
		Evidence.deviceRowCounter(deviceDocuments(Evidence.DEVICE_DIRECTORY))
	)
	if #outcome.errors > 0 then
		return failLines(outcome.errors)
	end
	print(outcome.summary)
	return 0
end

local function metrics(): number
	if not Files.isFile(Evidence.PERF) then
		print(
			("perf metrics: FAIL_ENVIRONMENT — recorded evidence %s is not in this checkout (git-ignored, produced by a run); its row carries the content-hash receipt that stands for it"):format(
				Evidence.PERF
			)
		)
		return 2
	end
	local outcome = Evidence.metrics(readJson(Evidence.PERF))
	for _, note in outcome.notes do
		print(note)
	end
	if #outcome.errors > 0 then
		return failLines(outcome.errors)
	end
	print(outcome.summary)
	return 0
end

local function memory(recorded: string?): number
	local path = recorded or Evidence.PERF
	if not Files.isFile(path) then
		print("perf memory: FAIL - run lute run tools/facet perf run first")
		return 1
	end
	local report = readJson(path)
	for _, trend in Memory.growth(report) do
		print("TREND " .. trend)
	end
	local errors = Memory.check(report)
	if #errors > 0 then
		return failLines(errors)
	end
	print("perf memory: PASS - exact resource counts return to zero after teardown; churn growth is a trend")
	return 0
end

local function scenes(themes: boolean): number
	if not Files.isFile(Evidence.PERF) then
		print(("perf scenes: FAIL - %s is missing; run lute run tools/facet perf run first"):format(Evidence.PERF))
		return 1
	end
	local outcome = Evidence.scenes(readJson(Evidence.PERF), themes)
	if #outcome.errors > 0 then
		failLines(outcome.errors)
		for _, note in outcome.notes do
			print(note)
		end
		return 1
	end
	print(outcome.summary)
	return 0
end

local function footprint(path: string?): number
	local output = path or "artifacts/perf-footprint.json"
	if Files.isFile(output) then
		Files.remove(output)
	end
	local result = Run.inherit({ Run.lute(), "run", "tools/engine/perf_footprint.luau", output })
	if not result.ok or not Files.isFile(output) then
		print("perf footprint: failed to produce a control census")
		return 1
	end
	local errors = Footprint.check(readJson(output), readJson("bench/footprint_budgets.json"))
	if #errors > 0 then
		return failLines(errors)
	end
	print("perf footprint: PASS - all control counts fit their ceilings and teardown counts are zero")
	return 0
end

local function profile(scene: string?, output: string?): number
	if scene == nil then
		print(USAGE)
		return 2
	end
	local trace = output or `artifacts/{scene}-profile.json`
	Files.makeDirectory(Files.parent(trace))
	return Run.inherit({
		Run.lute(),
		"run",
		"--profile",
		"--profile-output",
		trace,
		"tools/engine/perf_profile.luau",
		scene,
	}).code
end

local function toolEnvironment(extra: { string }, onlyExisting: boolean): { [string]: string }
	local environment = Run.environment()
	local key = "PATH"
	for name in environment do
		if string.upper(name) == "PATH" then
			key = name
			break
		end
	end
	local separator = if system.win32 then ";" else ":"
	local parts: { string } = {}
	for _, directory in extra do
		if not onlyExisting or Files.isDirectory(directory) then
			table.insert(parts, directory)
		end
	end
	local current = environment[key]
	if current ~= nil then
		table.insert(parts, 1, current)
	else
		table.insert(parts, "")
	end
	environment[key] = table.concat(parts, separator)
	return environment
end

local function home(): string
	return Run.env("HOME") or Run.env("USERPROFILE") or "~"
end

local function rokitDirectories(): { string }
	return { Files.join(home(), ".rokit", "bin"), "/opt/homebrew/bin", "/usr/local/bin" }
end

local function place(invocation: Cli.Invocation): number
	local build = not Cli.switch(invocation, "no-build")
	local problems: { string } = {}
	local notes: { string } = {}
	if not Files.isFile(Place.PROJECT) then
		print(("perf place: FAIL - missing %s"):format(Place.PROJECT))
		return 1
	end
	local environment = toolEnvironment(rokitDirectories(), true)
	local scratch = Files.temporaryDirectory("facet-perf-place-")
	local xmlPath = Files.join(scratch, "perflab.rbxlx")
	local tree: Place.Tree? = nil
	local order: { string } = {}
	local built, failure = pcall(function()
		if build then
			Files.makeDirectory(Files.parent(Place.BUILT))
			local binary = Run.capture({ "rojo", "build", Place.PROJECT, "-o", Place.BUILT }, { env = environment })
			if not binary.ok then
				table.insert(problems, ("rojo build (.rbxl) failed: %s"):format(Place.trim(binary.stderr)))
			end
		end
		local xml = Run.capture({ "rojo", "build", Place.PROJECT, "-o", xmlPath }, { env = environment })
		if not xml.ok then
			table.insert(problems, ("rojo build (.rbxlx) failed: %s"):format(Place.trim(xml.stderr)))
		else
			tree, order = Place.index(Lute.model.read(Files.read(xmlPath)))
		end
	end)
	Files.remove(scratch)
	if not built then
		print(("perf place: FAIL - %s"):format(tostring(failure)))
		return 1
	end
	if tree ~= nil then
		local found, foundNotes = Place.inspectTree(tree, order, function(module: string): string?
			local path = Files.join(Place.LAB, module .. ".luau")
			if not Files.isFile(path) then
				return nil
			end
			return Files.text(path)
		end)
		table.move(found, 1, #found, #problems + 1, problems)
		table.move(foundNotes, 1, #foundNotes, #notes + 1, notes)
	end
	local size: number? = nil
	local magic: string? = nil
	if Files.isFile(Place.BUILT) then
		size = Files.size(Place.BUILT)
		magic = string.sub(Files.read(Place.BUILT), 1, 8)
	end
	local builtProblems, builtNotes = Place.inspectBuilt(Place.BUILT, size, magic)
	table.move(builtProblems, 1, #builtProblems, #problems + 1, problems)
	table.move(builtNotes, 1, #builtNotes, #notes + 1, notes)
	local result = Json.object()
	Json.set(result, "schema", "facet-perf-place/2")
	Json.set(result, "status", if #problems == 0 then "PASS" else "FAIL")
	Json.set(result, "project", Place.PROJECT)
	Json.set(result, "built", Place.BUILT)
	Json.set(result, "rebuiltFromSource", build)
	Json.set(result, "requiredInstances", #Place.REQUIRED)
	Json.set(result, "versionMarkers", #Place.VERSION_MARKERS)
	Json.set(result, "problems", Json.array(problems))
	Json.set(result, "notes", Json.array(notes))
	Files.write(Place.ARTIFACT, Json.pretty(result))
	if #problems > 0 then
		print(("perf place: FAIL - %d problem(s)"):format(#problems))
		for _, problem in problems do
			print("  " .. problem)
		end
		return 1
	end
	print(
		("perf place: PASS - %d required instances, %d version markers, publish-safe -> %s"):format(
			#Place.REQUIRED,
			#Place.VERSION_MARKERS,
			Place.ARTIFACT
		)
	)
	return 0
end

local function append(path: string, text: string)
	Files.makeDirectory(Files.parent(path))
	local handle = fs.open(path, "a")
	fs.write(handle, text)
	fs.close(handle)
end

local function loadAverage(): string
	local values: { number } = {}
	if Files.isFile("/proc/loadavg") then
		for token in string.gmatch(Files.read("/proc/loadavg"), "%S+") do
			local value = tonumber(token)
			if value ~= nil and #values < 3 then
				table.insert(values, value)
			end
		end
	elseif not system.win32 then
		local output = Run.output({ "sysctl", "-n", "vm.loadavg" })
		if output ~= nil then
			for token in string.gmatch(output, "[%d%.]+") do
				local value = tonumber(token)
				if value ~= nil and #values < 3 then
					table.insert(values, value)
				end
			end
		end
	end
	if #values < 3 then
		return "unknown"
	end
	return ("%.2f %.2f %.2f"):format(values[1], values[2], values[3])
end

local function samePath(left: string, right: string): boolean
	local a = Files.absolute(left)
	local b = Files.absolute(right)
	if system.win32 then
		return string.lower(a) == string.lower(b)
	end
	return a == b
end

local function benchmarkCommand(shard: string?, cases: string?, ownTools: boolean?): { string }
	local argv = { Run.lute(), "run", if ownTools then "tools/facet" else Files.absolute("tools/facet"), "bench" }
	if shard ~= nil then
		table.insert(argv, "--shard")
		table.insert(argv, shard)
	end
	if cases ~= nil then
		table.insert(argv, "--cases")
		table.insert(argv, cases)
	end
	return argv
end

local function scenesOf(selected: string?): { string }
	if selected == "none" then
		return {}
	end
	return if selected ~= nil and selected ~= "" then string.split(selected, ",") else Paired.SCENES
end

local function benchesFor(out: string, label: string): { Paired.Bench }
	local benches: { Paired.Bench } = {}
	for _, entry in Files.list(out) do
		local round = Paired.benchRound(entry.name, label)
		if round ~= nil then
			local path = Files.join(out, entry.name)
			table.insert(
				benches,
				{ path = path, round = round, document = Json.asObject(readJson(path)) or Json.object() }
			)
		end
	end
	return benches
end

return {
	AGGREGATE_USAGE = AGGREGATE_USAGE,
	USAGE = USAGE,
	append = append,
	benchesFor = benchesFor,
	benchmarkCommand = benchmarkCommand,
	budgets = budgets,
	footprint = footprint,
	loadAverage = loadAverage,
	memory = memory,
	metrics = metrics,
	place = place,
	profile = profile,
	readJson = readJson,
	rokitDirectories = rokitDirectories,
	samePath = samePath,
	scenes = scenes,
	scenesOf = scenesOf,
	toolEnvironment = toolEnvironment,
}
