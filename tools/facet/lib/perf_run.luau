--!strict

local Files = require("./files")
local Json = require("./json")
local Run = require("./run")
local Loader = require("../../../tests/lib/loader")
local Memory = require("../checks/perf_memory")

local perf_runner = (nil :: unknown) :: typeof(require("../../../bench/perf_runner"))
local perf_scenes = (nil :: unknown) :: typeof(require("../../../bench/perf_scenes"))
local perf_profiles = (nil :: unknown) :: typeof(require("../../../bench/perf_profiles"))
local loaded = false
local nativeApp = (nil :: unknown) :: typeof(require("../../../bench/native_app"))

local function loadBench()
	if loaded then
		return
	end
	local loader = Loader.new()
	perf_runner = loader.require("bench/perf_runner.luau") :: typeof(require("../../../bench/perf_runner"))
	perf_scenes = loader.require("bench/perf_scenes.luau") :: typeof(require("../../../bench/perf_scenes"))
	perf_profiles = loader.require("bench/perf_profiles.luau") :: typeof(require("../../../bench/perf_profiles"))
	nativeApp = loader.require("bench/native_app.luau") :: typeof(require("../../../bench/native_app"))
	loaded = true
end

local PerfRun = {}

local ARTIFACT_PATH = "artifacts/phase-4/perf.json"
local BUDGETS_PATH = "bench/perf_budgets.json"
local DEVICE_CAPTURE_DIR = "artifacts/cross-platform-proof/device"
local ROW_PATH = "artifacts/cross-platform-proof/rows/xp-a6-regression-proof.json"
local PROOF_PATH = "artifacts/performance-stress-places/prove-perf-gate.json"
local RUN_COMMAND = "lute run tools/facet perf run"

local BUDGET_MULTIPLIER = 4.0
local BUDGET_FLOOR_MS = 0.10
local UI_FRAME_SHARE = 0.25
local REPEATS = 5

local TARGET_SCENE = "lab-dense-scroll"
local FACTOR = 8
local PLANT_MARGIN = 2

type Phases = { total: { p50_ms: number, p95_ms: number, p99_ms: number, samples: number? } }
type Row = { scene: string, device: string, requirement: string, evidenceClass: string, phases: Phases }
type SceneBudget = { total_p95_ms: number, ceilingMs: number?, [string]: unknown }
type Budgets =
	{ referenceProfile: string, multiplier: number, frameCeiling: unknown, scenes: { [string]: SceneBudget } }
type Violation = {
	kind: string,
	requirement: string,
	scene: string,
	device: string,
	observedMs: number,
	budgetMs: number,
	hint: string,
}
type Check = { ok: boolean, violations: { Violation }, skipped: { { class: string, reason: string } } }

PerfRun.ARTIFACT_PATH = ARTIFACT_PATH
PerfRun.BUDGETS_PATH = BUDGETS_PATH
PerfRun.RUN_COMMAND = RUN_COMMAND

function PerfRun.writeJson(path: string, value: unknown)
	Files.write(path, Json.encode(value, { indent = 2, sortKeys = true, ascii = false }) .. "\n")
end

local function record(fields: { [string]: unknown }): { [string]: unknown }
	return fields
end

local function readJson(path: string): unknown
	return Json.decode(Files.read(path))
end

local function profiles(): { unknown }
	local list: { unknown } = {}
	for _, name in perf_profiles.list() do
		list[#list + 1] = perf_profiles.get(name)
	end
	return list
end

local function injected(): ({ unknown }, string?, number)
	local injectScene = Run.env("FACET_PERF_INJECT_REGRESSION")
	local injectFactor = tonumber(Run.env("FACET_PERF_INJECT_FACTOR") or "") or 8
	if injectScene == nil then
		local all: { unknown } = {}
		for _, scene in perf_scenes do
			table.insert(all, scene)
		end
		return all, nil, injectFactor
	end
	local found = false
	local scenes: { unknown } = {}
	for _, scene in perf_scenes do
		if scene.name == injectScene then
			found = true
			local original = scene.run
			local clone = table.clone(scene)
			clone.run = function(state)
				local phases = original(state)
				for _ = 2, injectFactor do
					original(state)
				end
				return phases
			end
			table.insert(scenes, clone)
		else
			table.insert(scenes, scene)
		end
	end
	assert(found, `perf: FACET_PERF_INJECT_REGRESSION names no scene '{injectScene}'`)
	print(`perf: INJECTED REGRESSION — scene '{injectScene}' doing {injectFactor}x the work (falsification run)`)
	return scenes, injectScene, injectFactor
end

local function sceneBudget(
	row: Row,
	referenceProfile: { frameTargetHz: number },
	worst: number,
	best: number
): { [string]: unknown }
	local ceilingMs = perf_runner.ceilingMsFor(referenceProfile.frameTargetHz, UI_FRAME_SHARE)
	return {
		total_p95_ms = math.max(worst * BUDGET_MULTIPLIER, BUDGET_FLOOR_MS),
		requirement = row.requirement,
		observed_p95_ms = worst,
		baselineRepeats = REPEATS,
		observed_p95_min_ms = best,
		observed_p95_max_ms = worst,
		frameTargetHz = referenceProfile.frameTargetHz,
		frameBudgetMs = 1000 / referenceProfile.frameTargetHz,
		ceilingMs = ceilingMs,
	}
end

local function writeBaseline(report: { runs: { Row }, [string]: unknown }, scenes: { unknown }): number
	local referenceProfile = perf_profiles.get(perf_profiles.REFERENCE)
	local ceilingMs = perf_runner.ceilingMsFor(referenceProfile.frameTargetHz, UI_FRAME_SHARE)
	local worst: { [string]: number } = {}
	local best: { [string]: number } = {}
	for _, r in report.runs do
		if r.device == perf_profiles.REFERENCE then
			worst[r.scene] = r.phases.total.p95_ms
			best[r.scene] = r.phases.total.p95_ms
		end
	end
	for pass = 2, REPEATS do
		local extra = perf_runner.run(scenes, { referenceProfile })
		for _, r in extra.runs :: { Row } do
			worst[r.scene] = math.max(worst[r.scene] or 0, r.phases.total.p95_ms)
			best[r.scene] = math.min(best[r.scene] or math.huge, r.phases.total.p95_ms)
		end
		print(`perf: baseline repeat {pass}/{REPEATS}`)
	end
	local scenesBudget: { [string]: unknown } = {}
	for _, r in report.runs do
		if r.device == perf_profiles.REFERENCE then
			local budget: { [string]: unknown } = sceneBudget(r, referenceProfile, worst[r.scene], best[r.scene])
			budget.hint = `scene '{r.scene}' ({r.requirement}) exceeded its headless trend budget — `
				.. `profile the reactive/layout path it exercises; re-baseline with `
				.. `'{RUN_COMMAND} baseline' ONLY if the cost is intended`
			scenesBudget[r.scene] = budget
		end
	end
	local function device(hz: number, note: string): { [string]: unknown }
		return {
			frameTargetHz = hz,
			uiShare = UI_FRAME_SHARE,
			budgetMs = perf_runner.ceilingMsFor(hz, UI_FRAME_SHARE),
			measured = false,
			requirement = "UI-PERF-002",
			note = note,
		}
	end
	PerfRun.writeJson(BUDGETS_PATH, {
		schema = "facet-perf-budgets/2",
		evidenceClass = perf_runner.CLASS,
		evidenceLevel = perf_runner.LEVEL,
		referenceProfile = perf_profiles.REFERENCE,
		multiplier = BUDGET_MULTIPLIER,
		floorMs = BUDGET_FLOOR_MS,
		frameCeiling = {
			uiShare = UI_FRAME_SHARE,
			frameTargetHz = referenceProfile.frameTargetHz,
			ceilingMs = ceilingMs,
			directionality = "one-way",
			note = "Exceeding this proves the scene cannot hold the frame target on ANY supported device, "
				.. "because this host is faster than all of them. Passing it proves NOTHING about a device.",
		},
		note = "Headless trend budgets, floor-device (low-end Android) reference. observed_p95_ms is the WORST p95 over "
			.. "baselineRepeats runs, so the multiplier applies to a number that already contains the run-to-run jitter. "
			.. "total_p95_ms = max(worst_p95 × multiplier, floorMs). Trend-only; NOT a device SLA (§14.3).",
		scenes = scenesBudget,
		deviceBudgets = {
			["phone-physical"] = device(
				30,
				"the weakest supported physical Android device; PENDING_PHYSICAL (ledger XP-P1)"
			),
			["console-physical"] = device(60, "the supported console / ten-foot path; PENDING_PHYSICAL (ledger XP-P2)"),
			["desktop-retail"] = device(60, "the retail (non-Studio) desktop client; PENDING_PHYSICAL (ledger XP-P3)"),
		},
	})
	print(`perf: wrote {BUDGETS_PATH} from this baseline run ({#report.runs} runs)`)
	report.status = "BASELINE"
	report.budget = { checked = false }
	PerfRun.writeJson(ARTIFACT_PATH, report)
	print(`perf: wrote {ARTIFACT_PATH}`)
	return 0
end

local function ingest(report: { runs: { unknown }, [string]: unknown })
	local ingestedRows: { string } = {}
	local rejected: { { [string]: unknown } } = {}
	if Files.isDirectory(DEVICE_CAPTURE_DIR) then
		for _, entry in Files.list(DEVICE_CAPTURE_DIR) do
			if string.match(entry.name, "%.json$") == nil then
				continue
			end
			local ok, decoded = pcall(readJson, `{DEVICE_CAPTURE_DIR}/{entry.name}`)
			if not ok or type(decoded) ~= "table" then
				continue
			end
			local capture = decoded :: { evidenceClass: string, rows: { { [string]: unknown } }? }
			if perf_runner.DEVICE_CLASSES[capture.evidenceClass] ~= true then
				continue
			end
			local rows: { { [string]: unknown } } = capture.rows or {}
			for _, row in rows do
				local scene = row.scene or row.row
				if row.evidenceClass ~= capture.evidenceClass then
					table.insert(
						rejected,
						record({
							scene = scene,
							fileClass = capture.evidenceClass,
							rowClass = row.evidenceClass,
							reason = "the row's own evidence class disagrees with the file's; a relabelled file cannot "
								.. "relabel the rows inside it",
						})
					)
					continue
				end
				local problems = perf_runner.provenanceProblems(row)
				if #problems > 0 then
					table.insert(
						rejected,
						record({
							scene = scene,
							fileClass = capture.evidenceClass,
							rowClass = row.evidenceClass,
							reason = `the row claims '{tostring(row.evidenceClass)}' but does not carry what that class implies: `
								.. table.concat(problems, "; "),
							provenanceProblems = problems,
						})
					)
					continue
				end
				local merged = table.clone(row)
				merged.scene = scene
				local metrics = row.metrics :: { [string]: unknown }?
				if metrics ~= nil and metrics.frameWorkMs == nil then
					local copied = table.clone(metrics)
					copied.frameWorkMs = metrics.M1_frameWorkMs
					merged.metrics = copied
				end
				table.insert(report.runs, merged)
				table.insert(ingestedRows, `{capture.evidenceClass}:{tostring(scene)}`)
			end
		end
	end
	if #ingestedRows > 0 then
		print(`perf: ingested {#ingestedRows} device row(s) from {DEVICE_CAPTURE_DIR}`)
		report.ingestedDeviceRows = ingestedRows
	end
	if #rejected > 0 then
		print(`perf: REJECTED {#rejected} device row(s)`)
		for _, r in rejected do
			print(`  rejected {tostring(r.scene)}: {tostring(r.reason)}`)
		end
		report.rejectedDeviceRows = rejected
	end
end

function PerfRun.run(baseline: boolean, timing: boolean?): number
	loadBench()
	local checkTiming = timing ~= false or baseline
	local list = profiles()
	local scenes, injectScene, injectFactor = injected()
	print(`perf: {#scenes} scenes × {#list} profiles (reference = {perf_profiles.REFERENCE})`)
	local report = perf_runner.run(scenes, list, { memory = true, timing = checkTiming })
	report.referenceProfile = perf_profiles.REFERENCE
	if injectScene ~= nil then
		report.injectedRegression = {
			scene = injectScene,
			factor = injectFactor,
			note = "DELIBERATE falsification run (ledger XP-A6). This artifact is not a valid baseline.",
		}
	end
	if baseline then
		assert(
			injectScene == nil,
			"perf: refusing to write a baseline from an injected-regression run — that would bake the fault in"
		)
		return writeBaseline(report, scenes)
	end
	if not Files.isFile(BUDGETS_PATH) then
		print(`perf: missing {BUDGETS_PATH} (hint: run '{RUN_COMMAND} baseline' first)`)
		return 1
	end
	local budgets = readJson(BUDGETS_PATH) :: Budgets
	ingest(report)
	local present: { [string]: number } = {}
	for _, r in report.runs :: { Row } do
		present[r.evidenceClass] = (present[r.evidenceClass] or 0) + 1
	end
	for _, entry in report.evidenceClasses :: { { id: string, rows: number } } do
		entry.rows = present[entry.id] or 0
	end
	local result = perf_runner.checkBudgets(report, budgets, checkTiming) :: Check
	local memoryErrors = Memory.check(report)
	local memoryGrowth = Memory.growth(report)
	report.memory = { ok = #memoryErrors == 0, errors = memoryErrors, growth = memoryGrowth }
	report.status = if result.ok and #memoryErrors == 0 then "PASS" else "FAIL"
	report.budget = {
		checked = checkTiming,
		reason = if checkTiming
			then nil
			else "historical timing requires the reference host; physical-device budgets remain enforced",
		referenceProfile = budgets.referenceProfile,
		multiplier = budgets.multiplier,
		frameCeiling = budgets.frameCeiling,
		violations = result.violations,
		skippedDeviceBudgets = result.skipped,
	}
	PerfRun.writeJson(ARTIFACT_PATH, report)
	if not checkTiming then
		print("perf: historical timing unchecked; the full scene/profile resource and work audit is recorded")
	else
		local referenceProfile = perf_profiles.get(perf_profiles.REFERENCE)
		print("")
		print(
			string.format(
				"  %-28s %8s %10s %10s   %s",
				"scene",
				"p95(ms)",
				"trend(ms)",
				"ceil(ms)",
				`result   (reference: {perf_profiles.REFERENCE} @ {referenceProfile.frameTargetHz}Hz)`
			)
		)
		for _, r in report.runs :: { Row } do
			if r.device == perf_profiles.REFERENCE then
				local b = budgets.scenes[r.scene]
				local budgetMs = if b then b.total_p95_ms else math.huge
				local ceil = if b and b.ceilingMs then b.ceilingMs else math.huge
				local p95 = r.phases.total.p95_ms
				local verdict = if p95 > budgetMs then "OVER-TREND" elseif p95 > ceil then "OVER-CEILING" else "ok"
				print(string.format("  %-28s %8.4f %10.3f %10.3f   %s", r.scene, p95, budgetMs, ceil, verdict))
			end
		end
	end
	print("")
	for _, s in result.skipped do
		print(`  (device budget '{s.class}' not checked: {s.reason})`)
	end
	print("")
	for _, trend in memoryGrowth do
		print("  TREND [memory] " .. trend)
	end
	if #memoryGrowth > 0 then
		print(`  NOTE: {#memoryGrowth} exact count(s) grew during churn. Growth is a trend, not a gate.`)
		print("        Teardown must release every instance, connection and Compose registration.")
		print("")
	end
	for _, problem in memoryErrors do
		print("FAIL [memory] " .. problem)
	end
	if #memoryErrors > 0 then
		print(`perf: FAIL — {#memoryErrors} exact resource count violation(s)`)
		return 1
	end
	if not result.ok then
		print(
			`perf: {if checkTiming then "FAIL_ENVIRONMENT" else "FAIL"} — {#result.violations} budget violation(s) [artifact: {ARTIFACT_PATH}]`
		)
		for _, v in result.violations do
			print(
				string.format(
					"  FAIL [%s/%s] scene=%s device=%s: p95 %.4fms > budget %.3fms\n       hint: %s",
					v.kind,
					v.requirement,
					v.scene,
					v.device,
					v.observedMs,
					v.budgetMs,
					v.hint
				)
			)
		end
		return if checkTiming then 2 else 1
	end
	print(`perf: PASS ({#report.runs} runs, {#scenes} scenes) [artifact: {ARTIFACT_PATH}]`)
	print(
		if checkTiming
			then "perf: headless trend numbers only — device measurement is authoritative (§14.3)"
			else "perf: resource inspection timings are not a historical performance comparison"
	)
	return 0
end

function PerfRun.baselineScenes(names: { string }): number
	loadBench()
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

export type CleanArtifact = {
	injectedRegression: unknown?,
	status: string?,
	memory: { ok: boolean? }?,
	budget: { violations: { { scene: string, kind: string } }? }?,
}
export type CleanVerdict = "restored" | "restore" | "environment" | "failed"

function PerfRun.injectionFactor(hostP95Ms: number, budget: { total_p95_ms: number, ceilingMs: number? }): number
	local mustExceed = math.max(budget.total_p95_ms, budget.ceilingMs or 0) * PLANT_MARGIN
	local cost = math.max(hostP95Ms, 1e-6)
	return math.max(FACTOR, math.ceil(mustExceed / cost))
end

function PerfRun.cleanVerdict(
	passed: boolean,
	artifact: CleanArtifact?,
	referenceHost: boolean,
	scene: string
): CleanVerdict
	if artifact == nil or artifact.injectedRegression ~= nil then
		return "failed"
	end
	if artifact.memory ~= nil and artifact.memory.ok == false then
		return "failed"
	end
	if passed and artifact.status == "PASS" then
		return "restored"
	end
	local violations = if artifact.budget then artifact.budget.violations or {} else {}
	if #violations == 0 then
		return "failed"
	end
	if referenceHost then
		return "environment"
	end
	for _, violation in violations do
		if violation.scene == scene then
			return "environment"
		end
	end
	return "restore"
end

local function readArtifact(): CleanArtifact?
	return if Files.isFile(ARTIFACT_PATH) then readJson(ARTIFACT_PATH) :: CleanArtifact else nil
end

local function hostCost(scene: string): number
	local reference = perf_profiles.get(perf_profiles.REFERENCE)
	local found: unknown = nil
	for _, candidate in perf_scenes do
		if candidate.name == scene then
			found = candidate
		end
	end
	assert(found ~= nil, `perf prove-gate: no scene '{scene}'`)
	local report = perf_runner.run({ found }, { reference })
	local worst = 0
	for _, row in report.runs :: { Row } do
		worst = math.max(worst, row.phases.total.p95_ms)
	end
	return worst
end

function PerfRun.proveGate(): number
	loadBench()
	local referenceHost = Run.env("FACET_PERF_REFERENCE_HOST") == "true"
	local recorded = (readJson(BUDGETS_PATH) :: Budgets).scenes[TARGET_SCENE]
	assert(recorded ~= nil, `perf prove-gate: {BUDGETS_PATH} has no budget for '{TARGET_SCENE}'`)
	local hostP95 = hostCost(TARGET_SCENE)
	local factor = PerfRun.injectionFactor(hostP95, recorded)
	print(
		string.format(
			"perf prove-gate: '%s' costs %.4fms here against a %.3fms trend budget and a %.3fms ceiling; planting %dx",
			TARGET_SCENE,
			hostP95,
			recorded.total_p95_ms,
			recorded.ceilingMs or 0,
			factor
		)
	)
	print(`perf prove-gate: injecting a {factor}x regression into '{TARGET_SCENE}' and running the real gate…`)
	local injectedCode, injectedOut = gate({
		FACET_PERF_TIMING = "true",
		FACET_PERF_INJECT_REGRESSION = TARGET_SCENE,
		FACET_PERF_INJECT_FACTOR = tostring(factor),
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
	local cleanCode, cleanOut = gate({ FACET_PERF_TIMING = "true" })
	local cleanArtifact = readArtifact()
	local verdict = PerfRun.cleanVerdict(cleanCode == 0, cleanArtifact, referenceHost, TARGET_SCENE)
	local otherScenes: { string } = {}
	if verdict == "restore" and cleanArtifact ~= nil and cleanArtifact.budget ~= nil then
		for _, violation in cleanArtifact.budget.violations or {} do
			if table.find(otherScenes, violation.scene) == nil then
				table.insert(otherScenes, violation.scene)
			end
		end
		print(
			`perf prove-gate: away from the reference host, the clean run clears '{TARGET_SCENE}' and {#otherScenes} `
				.. "other scene(s) exceed budgets that were recorded on the reference host; "
				.. "restoring the artifact as the gate writes it on this host…"
		)
		local restoreCode, restoreOut = gate({ FACET_PERF_TIMING = "false" })
		cleanCode, cleanOut = restoreCode, cleanOut .. restoreOut
		verdict = PerfRun.cleanVerdict(restoreCode == 0, readArtifact(), referenceHost, TARGET_SCENE)
		if verdict ~= "restored" then
			verdict = "failed"
		end
	end
	local cleanPassed = verdict == "restored"
	local restoredArtifactClean = verdict == "restored"
	PerfRun.writeJson(PROOF_PATH, {
		schema = "facet-perf-gate-proof/1",
		scene = TARGET_SCENE,
		factor = factor,
		hostP95Ms = hostP95,
		referenceHost = referenceHost,
		cleanVerdict = verdict,
		otherScenesOverHostBudgets = otherScenes,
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
			method = `wrapped scene '{TARGET_SCENE}' run() to do {factor}x its own work, sized from this host's `
				.. `{string.format("%.4f", hostP95)}ms so that it exceeds the recorded trend budget and the frame ceiling; `
				.. `ran the shipped {RUN_COMMAND} unchanged`,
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
			verdict = verdict,
			referenceHost = referenceHost,
			otherScenesOverHostBudgets = otherScenes,
			note = "the falsification run must not leave a poisoned artifact; the clean rerun is part of the proof. "
				.. "On the reference host the clean rerun must pass every budget. Away from it the clean rerun must "
				.. "clear the planted scene, and the artifact is restored without the historical timing check.",
		},
		note = `Reproduce: FACET_PERF_INJECT_REGRESSION={TARGET_SCENE} FACET_PERF_INJECT_FACTOR={factor} {RUN_COMMAND} `
			.. `(expect exit 2), then {RUN_COMMAND} (expect exit 0 on the reference host).`,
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
	if verdict == "failed" then
		print("perf prove-gate: FAIL — the clean rerun did not restore a clean artifact")
		print(cleanOut)
		return 1
	end
	if not restored then
		print(
			"perf prove-gate: FAIL_ENVIRONMENT — the injected regression fired, but the clean rerun failed "
				.. (
					if referenceHost
						then "its timing budgets on the reference host"
						else `the budget of '{TARGET_SCENE}' itself, so this host cannot tell the plant from its own cost`
				)
		)
		print(`  cleanPassed={cleanPassed} restoredArtifactClean={restoredArtifactClean}`)
		print(cleanOut)
		return 2
	end
	print(`perf prove-gate: PASS — trend, ceiling and class-refusal all fire; clean rerun restored [{ROW_PATH}]`)
	return 0
end

function PerfRun.proveMemoryGate(): number
	loadBench()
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
