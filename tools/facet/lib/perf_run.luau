--!strict
local Files = require("./files")
local Run = require("./run")
local Memory = require("../checks/perf_memory")
local PerfRun = {}
local Scenes = require("./perf_run_scenes")
type Row = Scenes.Row
type SceneBudget = Scenes.SceneBudget
type Budgets = Scenes.Budgets
type Check = Scenes.Check

PerfRun.ARTIFACT_PATH = Scenes.ARTIFACT_PATH
PerfRun.BUDGETS_PATH = Scenes.BUDGETS_PATH
PerfRun.RUN_COMMAND = Scenes.RUN_COMMAND
PerfRun.run = Scenes.run
PerfRun.writeJson = Scenes.writeJson

local loadBench = Scenes.loadBench
local ARTIFACT_PATH = Scenes.ARTIFACT_PATH
local BUDGETS_PATH = Scenes.BUDGETS_PATH
local ROW_PATH = Scenes.ROW_PATH
local PROOF_PATH = Scenes.PROOF_PATH
local RUN_COMMAND = Scenes.RUN_COMMAND
local REPEATS = Scenes.REPEATS
local TARGET_SCENE = Scenes.TARGET_SCENE
local FACTOR = Scenes.FACTOR
local readJson = Scenes.readJson
local sceneBudget = Scenes.sceneBudget

function PerfRun.baselineScenes(names: { string }): number
	local perf_runner, perf_scenes, perf_profiles = loadBench()
	if #names == 0 then
		print("usage: lute run tools/facet perf baseline <scene> [<scene> ...]")
		return 2
	end
	local wanted: { [string]: boolean } = {}
	for _, name in names do
		wanted[name] = true
	end
	local selected: { unknown } = {}
	for _, scene in perf_scenes do
		if wanted[scene.name] then
			table.insert(selected, scene)
		end
	end
	if #selected ~= #names then
		print(`perf baseline: {#selected} of {#names} named scene(s) exist in bench/perf_scenes.luau`)
		return 1
	end
	if not Files.isFile(BUDGETS_PATH) then
		print(`perf baseline: missing {BUDGETS_PATH}`)
		return 1
	end
	local budgets = readJson(BUDGETS_PATH) :: Budgets
	local referenceProfile = perf_profiles.get(perf_profiles.REFERENCE)
	if budgets.referenceProfile ~= perf_profiles.REFERENCE then
		print(
			`perf baseline: the budgets file was recorded against '{budgets.referenceProfile}' but the current `
				.. `reference is '{perf_profiles.REFERENCE}'; a scoped baseline must not mix reference profiles`
		)
		return 1
	end
	local worst: { [string]: number } = {}
	local best: { [string]: number } = {}
	local rows: { [string]: Row } = {}
	for pass = 1, REPEATS do
		local report = perf_runner.run(selected, { referenceProfile })
		for _, r in report.runs :: { Row } do
			local p95 = r.phases.total.p95_ms
			worst[r.scene] = math.max(worst[r.scene] or 0, p95)
			best[r.scene] = math.min(best[r.scene] or math.huge, p95)
			rows[r.scene] = r
		end
		print(`perf baseline: repeat {pass}/{REPEATS}`)
	end
	for _, name in names do
		local budget: { [string]: unknown } = sceneBudget(rows[name], referenceProfile, worst[name], best[name])
		budget.scopedBaseline = true
		budget.hint = `scene '{name}' ({rows[name].requirement}) exceeded its headless trend budget — profile the reactive/layout `
			.. `path it exercises; re-baseline with 'lute run tools/facet perf baseline {name}' ONLY if the cost `
			.. `is intended`
		budgets.scenes[name] = (budget :: unknown) :: SceneBudget
		print(
			string.format(
				"perf baseline: %s worst p95 %.4fms (min %.4f) -> budget %.3fms, ceiling %.3fms",
				name,
				worst[name],
				best[name],
				budgets.scenes[name].total_p95_ms,
				budgets.scenes[name].ceilingMs or math.huge
			)
		)
	end
	PerfRun.writeJson(BUDGETS_PATH, budgets)
	print(`perf baseline: wrote {#names} scene budget(s) into {BUDGETS_PATH}; every other entry is untouched`)
	return 0
end

local function gate(extra: { [string]: string }?): (number, string)
	local environment = Run.environment()
	local additions: { [string]: string } = extra or {}
	for key, value in additions do
		environment[key] = value
	end
	local result = Run.capture(
		{ Run.lute(), "run", "tools/facet", "perf", "run" },
		{ env = environment, timeout = 3600 }
	)
	return (if result.ok then 0 else 1), result.stdout .. result.stderr
end

local function syntheticReport(scene: string, p95: number): { [string]: unknown }
	local perf_runner = loadBench()
	return {
		schema = "facet-perf/2",
		environment = { evidenceClass = perf_runner.CLASS },
		runs = {
			{
				scene = scene,
				device = "floorAndroid",
				evidenceClass = perf_runner.CLASS,
				requirement = "UI-PERF-001",
				phases = { total = { p50_ms = p95 / 2, p95_ms = p95, p99_ms = p95 * 7 / 6 } },
			},
		},
	}
end

function PerfRun.proveGate(): number
	local perf_runner = loadBench()
	print(`perf prove-gate: injecting a {FACTOR}x regression into '{TARGET_SCENE}' and running the real gate…`)
	local injectedCode, injectedOut = gate({
		FACET_PERF_INJECT_REGRESSION = TARGET_SCENE,
		FACET_PERF_INJECT_FACTOR = tostring(FACTOR),
	})
	local trendFailed = injectedCode ~= 0
	local namedScene = string.find(injectedOut, TARGET_SCENE, 1, true) ~= nil
	local namedTrend = string.find(injectedOut, "trend/", 1, true) ~= nil
	local namedHint = string.find(injectedOut, "hint:", 1, true) ~= nil
	local violationLine: string? = nil
	for line in string.gmatch(injectedOut, "[^\n]+") do
		if string.find(line, "FAIL [", 1, true) ~= nil and string.find(line, TARGET_SCENE, 1, true) ~= nil then
			violationLine = (string.gsub(line, "^%s+", ""))
		end
	end
	print(`perf prove-gate: injected run exit={injectedCode} (expected nonzero)`)
	local injectedViolations: { { scene: string, kind: string } } = {}
	local stampedAsInjected = false
	if Files.isFile(ARTIFACT_PATH) then
		local artifact = readJson(ARTIFACT_PATH) :: {
			injectedRegression: { scene: string }?,
			budget: { violations: { { scene: string, kind: string } }? }?,
		}
		stampedAsInjected = artifact.injectedRegression ~= nil and artifact.injectedRegression.scene == TARGET_SCENE
		injectedViolations = if artifact.budget then artifact.budget.violations or {} else {}
	end
	local sceneKinds: { [string]: boolean } = {}
	for _, v in injectedViolations do
		if v.scene == TARGET_SCENE then
			sceneKinds[v.kind] = true
		end
	end
	local ceilingResult = perf_runner.checkBudgets(syntheticReport("synthetic-heavy", 12.0), {
		referenceProfile = "floorAndroid",
		scenes = {
			["synthetic-heavy"] = {
				total_p95_ms = 1000,
				requirement = "UI-PERF-001",
				frameTargetHz = 30,
				ceilingMs = perf_runner.ceilingMsFor(30, 0.25),
				hint = "x",
			},
		},
	}) :: Check
	local ceilingFired = false
	for _, v in ceilingResult.violations do
		if v.kind == "frame-ceiling" then
			ceilingFired = true
		end
	end
	local refusalResult = perf_runner.checkBudgets(syntheticReport("synthetic", 0.1), {
		referenceProfile = "floorAndroid",
		scenes = {},
		deviceBudgets = {
			["phone-physical"] = { budgetMs = 8.33, measured = true, requirement = "UI-PERF-002" },
		},
	}) :: Check
	local refusalFired = false
	for _, v in refusalResult.violations do
		if v.kind == "class-mismatch" then
			refusalFired = true
		end
	end
	print("perf prove-gate: rerunning the gate clean to restore the artifact…")
	local cleanCode, cleanOut = gate()
	local cleanPassed = cleanCode == 0
	local restoredArtifactClean = false
	if Files.isFile(ARTIFACT_PATH) then
		local committed = readJson(ARTIFACT_PATH) :: { injectedRegression: unknown?, status: string? }
		restoredArtifactClean = committed.injectedRegression == nil and committed.status == "PASS"
	end
	PerfRun.writeJson(PROOF_PATH, {
		schema = "facet-perf-gate-proof/1",
		scene = TARGET_SCENE,
		factor = FACTOR,
		injectedExitCode = injectedCode,
		namedTheScene = namedScene,
		artifactStampedAsInjected = stampedAsInjected,
		violations = injectedViolations,
		cleanRunPassed = cleanPassed,
		committedArtifactIsClean = restoredArtifactClean,
	})
	local ok = trendFailed
		and sceneKinds.trend == true
		and sceneKinds["frame-ceiling"] == true
		and stampedAsInjected
		and namedScene
		and namedTrend
		and namedHint
		and ceilingFired
		and refusalFired
	local restored = cleanPassed and restoredArtifactClean
	PerfRun.writeJson(ROW_PATH, {
		schema = "facet-perf-falsification/1",
		row = "XP-A6",
		requirement = "UI-PERF-002",
		evidenceClass = perf_runner.CLASS,
		evidenceLevel = "E1",
		gateFailedAsExpected = ok and restored,
		trend = {
			method = `wrapped scene '{TARGET_SCENE}' run() to do {FACTOR}x its own work; ran the shipped {RUN_COMMAND} unchanged`,
			exitCode = injectedCode,
			failed = trendFailed,
			namedTheScene = namedScene,
			classifiedAsTrend = namedTrend,
			gaveAnActionableHint = namedHint,
			violationLine = violationLine,
		},
		frameCeiling = {
			method = "a 12.0ms p95 against a 30Hz frame with a 0.25 UI share (8.33ms ceiling) and a deliberately generous trend budget",
			firedIndependentlyOfTrend = ceilingFired,
			violations = ceilingResult.violations,
		},
		classRefusal = {
			method = `a measured phone-physical budget checked against a report containing only {perf_runner.CLASS} rows`,
			refused = refusalFired,
			violations = refusalResult.violations,
		},
		restore = {
			cleanRunPassed = cleanPassed,
			committedArtifactIsClean = restoredArtifactClean,
			note = "the falsification run must not leave a poisoned artifact; the clean rerun is part of the proof",
		},
		note = `Reproduce: FACET_PERF_INJECT_REGRESSION={TARGET_SCENE} FACET_PERF_INJECT_FACTOR={FACTOR} {RUN_COMMAND} `
			.. `(expect exit 2), then {RUN_COMMAND} (expect exit 0).`,
	})
	if not ok then
		print("perf prove-gate: FAIL — the gate did not behave as a gate")
		print(`  trendFailed={trendFailed} namedScene={namedScene} namedTrend={namedTrend} namedHint={namedHint}`)
		print(`  ceilingFired={ceilingFired} refusalFired={refusalFired} stampedAsInjected={stampedAsInjected}`)
		print(`  sceneTrend={sceneKinds.trend == true} sceneCeiling={sceneKinds["frame-ceiling"] == true}`)
		print(`  cleanPassed={cleanPassed} restoredArtifactClean={restoredArtifactClean}`)
		print(cleanOut)
		return 1
	end
	if not restored then
		print(
			"perf prove-gate: FAIL_ENVIRONMENT — the injected regression fired, but the clean rerun failed its host timing budgets"
		)
		print(`  cleanPassed={cleanPassed} restoredArtifactClean={restoredArtifactClean}`)
		print(cleanOut)
		return 2
	end
	print(`perf prove-gate: PASS — trend, ceiling and class-refusal all fire; clean rerun restored [{ROW_PATH}]`)
	return 0
end

function PerfRun.proveMemoryGate(): number
	local perf_runner, perf_scenes, perf_profiles, nativeApp = loadBench()
	local proofs: { unknown } = {}
	for _, kind in { "clean", "instances", "connections", "registrations" } do
		local cleanup: { () -> () } = {}
		local scene = {
			name = "planted-" .. kind,
			requirement = "UI-LIFE-002",
			dataset = "one mount and unmount per iteration",
			memoryChurn = true,
			warmup = 0,
			samples = 3,
			setup = function()
				return nativeApp()
			end,
			run = function(state: typeof(nativeApp()))
				local stop = state.runtime.mount(function()
					return state.Host.Frame({})
				end, state.target)
				stop()
				if kind == "instances" then
					local detached = state.engine.new("Folder")
					table.insert(cleanup, function()
						detached:Destroy()
					end)
				elseif kind == "connections" then
					local connection = state.engine.heartbeat:Connect(function() end)
					table.insert(cleanup, function()
						connection:Disconnect()
					end)
				elseif kind == "registrations" then
					local owner = state.Compose.createRootOwner(function()
						state.Compose.cleanup(function() end)
					end)
					table.insert(cleanup, owner.dispose)
				end
			end,
			teardown = function(state: typeof(nativeApp()))
				state.dispose()
			end,
		}
		local row = perf_runner.runScene(scene, perf_profiles.get(perf_profiles.REFERENCE), { memory = true })
		local errors = Memory.check({ runs = { row } })
		local growth = Memory.growth({ runs = { row } })
		for _, stop in cleanup do
			stop()
		end
		local path = `artifacts/performance-stress-places/memory-{kind}.json`
		PerfRun.writeJson(path, { runs = { row } })
		local command = Run.capture({ Run.lute(), "run", "tools/facet", "perf", "memory", path })
		local teardown, reported = false, false
		for _, problem in errors do
			teardown = teardown
				or string.find(problem, "teardown retains", 1, true) ~= nil
					and string.find(problem, ` {kind};`, 1, true) ~= nil
		end
		for _, trend in growth do
			reported = reported or string.find(trend, "grows " .. kind, 1, true) ~= nil
		end
		local passed = if kind == "clean"
			then #errors == 0 and #growth == 0 and command.ok
			else teardown and reported and not command.ok
		table.insert(proofs, {
			kind = kind,
			passed = passed,
			errors = errors,
			growth = growth,
			resources = row.resources,
			exitCode = command.code,
		})
		print(`perf prove-memory-gate: {kind} {if passed then "PASS" else "FAIL"}`)
		if not passed then
			for _, problem in errors do
				print(problem)
			end
			for _, trend in growth do
				print(trend)
			end
			return 1
		end
	end
	PerfRun.writeJson("artifacts/performance-stress-places/prove-memory-gate.json", { proofs = proofs })
	return 0
end

return table.freeze(PerfRun)
