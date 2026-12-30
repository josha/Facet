--!strict
local Files = require("./files")
local Json = require("./json")
local Run = require("./run")
local Loader = require("../../../tests/lib/loader")
local Memory = require("../checks/perf_memory")
local PerfRun = {}

local perf_runner = (nil :: unknown) :: typeof(require("../../../bench/perf_runner"))
local perf_scenes = (nil :: unknown) :: typeof(require("../../../bench/perf_scenes"))
local perf_profiles = (nil :: unknown) :: typeof(require("../../../bench/perf_profiles"))
local loaded = false
local nativeApp = (nil :: unknown) :: typeof(require("../../../bench/native_app"))

local function loadBench()
	if loaded then
		return perf_runner, perf_scenes, perf_profiles, nativeApp
	end
	local loader = Loader.new()
	perf_runner = loader.require("bench/perf_runner.luau") :: typeof(require("../../../bench/perf_runner"))
	perf_scenes = loader.require("bench/perf_scenes.luau") :: typeof(require("../../../bench/perf_scenes"))
	perf_profiles = loader.require("bench/perf_profiles.luau") :: typeof(require("../../../bench/perf_profiles"))
	nativeApp = loader.require("bench/native_app.luau") :: typeof(require("../../../bench/native_app"))
	loaded = true
	return perf_runner, perf_scenes, perf_profiles, nativeApp
end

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

type Phases = { total: { p50_ms: number, p95_ms: number, p99_ms: number, samples: number? } }
export type Row = { scene: string, device: string, requirement: string, evidenceClass: string, phases: Phases }
export type SceneBudget = { total_p95_ms: number, ceilingMs: number?, [string]: unknown }
export type Budgets = {
	referenceProfile: string,
	multiplier: number,
	frameCeiling: unknown,
	scenes: { [string]: SceneBudget },
}
type Violation = {
	kind: string,
	requirement: string,
	scene: string,
	device: string,
	observedMs: number,
	budgetMs: number,
	hint: string,
}
export type Check = { ok: boolean, violations: { Violation }, skipped: { { class: string, reason: string } } }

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

return {
	ARTIFACT_PATH = ARTIFACT_PATH,
	BUDGETS_PATH = BUDGETS_PATH,
	FACTOR = FACTOR,
	PROOF_PATH = PROOF_PATH,
	REPEATS = REPEATS,
	ROW_PATH = ROW_PATH,
	RUN_COMMAND = RUN_COMMAND,
	TARGET_SCENE = TARGET_SCENE,
	loadBench = loadBench,
	readJson = readJson,
	run = PerfRun.run,
	sceneBudget = sceneBudget,
	writeJson = PerfRun.writeJson,
}
