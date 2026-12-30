--!strict

local evidence = require("./perf_evidence")
local DEVICE_CLASSES = evidence.DEVICE_CLASSES
export type Blind = { measured: boolean, reason: string }
export type Timing = { p50_ms: number, p95_ms: number, p99_ms: number, samples: number }
export type SceneBudget = {
	read total_p95_ms: number,
	read requirement: string,
	read hint: string,
	read ceilingMs: number?,
	read frameTargetHz: number?,
}
export type DeviceBudget = { read measured: boolean?, read budgetMs: number, read requirement: string? }
export type Budgets = {
	read referenceProfile: string,
	read scenes: { read [string]: SceneBudget },
	read deviceBudgets: { read [string]: DeviceBudget }?,
}

local perf_runner = {}

type BudgetRow = {
	read evidenceClass: string?,
	read device: string?,
	read scene: string,
	read metrics: {
		read frameWorkMs: { read measured: boolean?, read p95_ms: number? }?,
		read updateMs: { read instrumented: boolean? }?,
	}?,
	read phases: { read total: { read p95_ms: number } }?,
}
export type BudgetReport = {
	read runs: { read [number]: BudgetRow },
	read environment: { read evidenceClass: string? }?,
}
export type ViolationKind =
	"foreign-reference-row"
	| "trend"
	| "frame-ceiling"
	| "class-mismatch"
	| "unmeasured-device-row"
	| "device"
export type Violation = {
	kind: ViolationKind,
	scene: string,
	device: string,
	requirement: string,
	observedMs: number,
	budgetMs: number,
	hint: string,
}

function perf_runner.ceilingMsFor(frameTargetHz: number, uiShare: number): number
	assert(frameTargetHz > 0, "frameTargetHz must be positive")
	return (1000 / frameTargetHz) * uiShare
end

function perf_runner.checkBudgets(report: BudgetReport, budgets: Budgets, referenceTiming: boolean?)
	local ref = budgets.referenceProfile
	local violations: { Violation } = {}
	local function violate(entry: Violation)
		table.insert(violations, entry)
	end
	local skipped: { { class: string, reason: string, budgetMs: number } } = {}

	local byScene: { [string]: BudgetRow } = {}
	local displaced: { { scene: string, evidenceClass: string? } } = {}
	for _, r in report.runs do
		if referenceTiming == false then
			continue
		end
		if r.device == ref then
			if DEVICE_CLASSES[tostring(r.evidenceClass)] == true then
				table.insert(displaced, { scene = r.scene, evidenceClass = r.evidenceClass })
			else
				assert(
					not (r.metrics and r.metrics.updateMs and r.metrics.updateMs.instrumented == true),
					"historical timing budgets require uninstrumented scene rows"
				)
				byScene[r.scene] = r
			end
		end
	end

	for _, d in displaced do
		violate({
			kind = "foreign-reference-row",
			scene = d.scene,
			device = ref,
			requirement = "UI-PERF-002",
			observedMs = -1,
			budgetMs = 0,
			hint = `a row of class '{tostring(d.evidenceClass)}' names the reference device '{ref}' for scene `
				.. `'{tostring(d.scene)}'. Only headless rows are the trend reference; a device row cannot stand in `
				.. `for the run it would displace.`,
		})
	end
	for scene, budget in budgets.scenes do
		if referenceTiming == false then
			continue
		end
		local run = byScene[scene]
		if run == nil then
			violate({
				kind = "trend",
				scene = scene,
				device = ref,
				requirement = budget.requirement,
				observedMs = -1,
				budgetMs = budget.total_p95_ms,
				hint = `no reference-device run recorded for scene '{scene}' — is it registered in bench/perf_scenes.luau?`,
			})
		else
			local observed = assert(run.phases).total.p95_ms
			if observed > budget.total_p95_ms then
				violate({
					kind = "trend",
					scene = scene,
					device = ref,
					requirement = budget.requirement,
					observedMs = observed,
					budgetMs = budget.total_p95_ms,
					hint = budget.hint,
				})
			end

			if budget.ceilingMs ~= nil and observed > budget.ceilingMs then
				violate({
					kind = "frame-ceiling",
					scene = scene,
					device = ref,
					requirement = budget.requirement,
					observedMs = observed,
					budgetMs = budget.ceilingMs,
					hint = `scene '{scene}' costs more than {budget.ceilingMs}ms — the share of a `
						.. `{budget.frameTargetHz}Hz frame Facet may occupy — on a host FASTER than every `
						.. `supported device, so it cannot hold the frame target anywhere. Fix the scene's `
						.. `hot path; re-baselining does not make this one go away.`,
				})
			end
		end
	end

	local deviceBudgets: { read [string]: DeviceBudget } = budgets.deviceBudgets or {}
	for className, budget in deviceBudgets do
		local rows: { BudgetRow } = {}
		for _, r in report.runs do
			if r.evidenceClass == className then
				table.insert(rows, r)
			end
		end
		if budget.measured ~= true then
			table.insert(skipped, {
				class = className,
				reason = "budget declared but not yet measured on that hardware (PENDING_PHYSICAL)",
				budgetMs = budget.budgetMs,
			})
		elseif #rows == 0 then
			violate({
				kind = "class-mismatch",
				scene = "*",
				device = className,
				requirement = budget.requirement or "UI-PERF-002",
				observedMs = -1,
				budgetMs = budget.budgetMs,

				hint = `device budget '{className}' cannot be enforced: this report contains no rows of `
					.. `that evidence class (it has {#report.runs} rows, class `
					.. `'{if report.environment ~= nil then tostring(report.environment.evidenceClass) else "unstated"}'). `
					.. `Emulator or headless data must never fill a physical row.`,
			})
		else
			for _, r in rows do
				local frameWork = r.metrics and r.metrics.frameWorkMs
				local observed = if type(frameWork) == "table" and frameWork.measured == true
					then frameWork.p95_ms
					else nil

				if type(observed) == "number" and (observed ~= observed or observed < 0) then
					observed = nil
				end
				if type(observed) ~= "number" then
					violate({
						kind = "unmeasured-device-row",
						scene = r.scene or "*",
						device = className,
						requirement = budget.requirement or "UI-PERF-002",
						observedMs = -1,
						budgetMs = budget.budgetMs,
						hint = `a row labelled '{className}' carries no usable measured frame work (absent, blind, `
							.. `negative or NaN), so it cannot satisfy `
							.. `that device's budget. A device budget is met by a NUMBER, not by an evidence-class `
							.. `string — relabelling a row has never been, and must never become, a way to pass.`,
					})
				elseif observed > budget.budgetMs then
					violate({
						kind = "device",
						scene = r.scene,
						device = className,
						requirement = budget.requirement or "UI-PERF-002",
						observedMs = observed,
						budgetMs = budget.budgetMs,
						hint = `scene '{r.scene}' exceeded the {className} frame budget`,
					})
				end
			end
		end
	end

	return { ok = #violations == 0, violations = violations, skipped = skipped }
end

return perf_runner
