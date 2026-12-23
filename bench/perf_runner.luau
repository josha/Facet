--!strict
local Facet = require("../src")
local Compose = Facet.Compose

local system = require("@std/system")
local Verify = require("@verify/src/core")
local Json = require("../tools/facet/lib/json")
local engineLib = require("../tests/lib/native_engine")
local perf_profiles = require("./perf_profiles")

type Profile = perf_profiles.Profile
export type Phases = { read [string]: number }
export type AsyncStats = { read dropped: number, read stale: number, read completed: number }
export type Probe = {
	read engine: engineLib.Engine?,
	read target: Instance?,
	read core: { read owner: Facet.Owner }?,
}
export type Extras = {
	read themeSwap: unknown?,
	read activationCount: number?,
	read activationText: string?,
}
export type Scene<S> = {
	read name: string,
	read requirement: string,
	read dataset: string?,
	read samples: number?,
	read warmup: number?,
	read memoryChurn: boolean?,
	read setup: (profile: Profile) -> S & Probe,
	read run: (state: S & Probe) -> Phases?,
	read afterRun: ((state: S & Probe) -> ())?,
	read asyncStats: ((state: S & Probe) -> AsyncStats)?,
	read extras: ((state: S & Probe) -> Extras)?,
	read teardown: ((state: S & Probe) -> ())?,
}
export type Options = {
	read warmup: number?,
	read samples: number?,
	read memory: boolean?,
	read timing: boolean?,
}
export type Census = { instances: number, connections: number, registrations: number }
export type Resources = {
	method: string,
	start: Census?,
	iterations: { Census },
	teardown: Census?,
	churn: boolean,
}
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

local ENGINE = "lute 1.0.1 (Luau)"
local QUALITY = "headless (no engine render; property writes only)"
local HEADLESS_NOTE = "Headless Lute timing is trend screening only — NOT an authoritative device result (§14.3). "
	.. "deviceMeasurement is the empty slot a real on-device capture fills."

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

type EvidenceClass = {
	id: string,
	level: string,
	instrument: string,
	proves: string,
	cannotProve: string,
	rows: number?,
}

local EVIDENCE_CLASSES: { EvidenceClass } = {
	{
		id = "lute",
		level = "E1",
		instrument = "headless Lute on the development host",
		proves = "deterministic regressions in Facet's own decision/commit cost",
		cannotProve = "engine frame work, GPU/paint cost, or any device performance claim",
	},
	{
		id = "studio-emulated",
		level = "E3",
		instrument = "Roblox Studio Play session with a simulated device profile",
		proves = "the integrated adapter's real Instance/connection cost and frame work ON THE HOST",
		cannotProve = "low-end CPU/GPU, memory pressure, thermal or battery behavior",
	},
	{
		id = "desktop-retail",
		level = "E4",
		instrument = "retail Roblox client on the development desktop",
		proves = "non-Studio client behavior and desktop frame work",
		cannotProve = "mobile or console hardware behavior",
	},
	{
		id = "phone-physical",
		level = "E4",
		instrument = "the weakest supported physical Android device",
		proves = "the supported device floor",
		cannotProve = "console/ten-foot behavior or subjective feel",
	},
	{
		id = "console-physical",
		level = "E4",
		instrument = "the supported physical console / ten-foot path",
		proves = "gamepad delivery, overscan and console frame work",
		cannotProve = "mobile device behavior or subjective feel",
	},
}

perf_runner.EVIDENCE_CLASSES = EVIDENCE_CLASSES

local noNumber: number? = nil

local DEVICE_CLASSES: { [string]: boolean } = {
	["desktop-retail"] = true,
	["phone-physical"] = true,
	["console-physical"] = true,
}
perf_runner.DEVICE_CLASSES = DEVICE_CLASSES

perf_runner.CLASS = "lute"
perf_runner.LEVEL = "E1"

local PHYSICAL_REQUIRED_METRICS = {
	{ "updateMs", "M2_updateMs" },
	{ "instances", "M3_instances" },
	{ "connections", "M4_connections" },
	{ "memoryKb", "M5_memory", "memory" },
	{ "inputToVisibleMs", "M6_inputToCommittedWrite" },
}

local function fields(value: unknown): Json.Object
	local empty: Json.Object = {}
	return Json.asObject(value) or empty
end

function perf_runner.provenanceProblems(value: unknown): { string }
	local problems: { string } = {}
	if type(value) ~= "table" then
		return { "row is not a table" }
	end
	local row = fields(value)
	if DEVICE_CLASSES[tostring(row.evidenceClass)] ~= true then
		return problems
	end
	if row.evidenceLevel ~= "E4" then
		table.insert(
			problems,
			`evidenceLevel is {tostring(row.evidenceLevel)}; every physical class is published as E4 and E3 is the Studio level`
		)
	end

	local provenance = Json.asObject(row.provenance)
	if provenance == nil then
		table.insert(
			problems,
			"carries no `provenance` block; a physical row has to say affirmatively what measured it"
		)
	else
		if provenance.isStudio ~= false then
			table.insert(problems, "provenance.isStudio must be the boolean false, stated, not absent")
		end
		if provenance.clientKind ~= "retail" then
			table.insert(problems, `provenance.clientKind is {tostring(provenance.clientKind)}; expected "retail"`)
		end
		for _, field in { "instrument", "deviceModel", "capturedAt", "attestedBy" } do
			local value = provenance[field]
			if type(value) ~= "string" or value == "" then
				table.insert(problems, `provenance.{field} is missing or empty`)
			end
		end
	end
	local identity = fields(row.identity)
	if identity.studioVersion ~= nil then
		table.insert(
			problems,
			`carries identity.studioVersion '{tostring(identity.studioVersion)}'; a retail client on real hardware has none`
		)
	end
	local device = fields(row.device)
	local live = fields(device.live)
	if live.deviceId ~= nil then
		table.insert(
			problems,
			`carries device.live.deviceId '{tostring(live.deviceId)}'; that is a Studio device-simulator preset id`
		)
	end
	if type(live.source) == "string" and string.find(live.source, "StudioDeviceSimulator", 1, true) ~= nil then
		table.insert(problems, `device.live.source names the Studio device simulator: '{live.source}'`)
	end

	if type(live.scalingMode) == "string" and string.find(live.scalingMode, "DeviceSimulator", 1, true) ~= nil then
		table.insert(problems, `device.live.scalingMode is a Studio simulator value: '{live.scalingMode}'`)
	end

	if
		provenance ~= nil
		and type(provenance.deviceModel) == "string"
		and provenance.deviceModel ~= ""
		and type(device.name) == "string"
		and device.name ~= ""
		and provenance.deviceModel ~= device.name
	then
		table.insert(
			problems,
			`provenance.deviceModel '{provenance.deviceModel}' disagrees with device.name '{device.name}'`
		)
	end
	local metrics = fields(row.metrics)
	local frameWork = fields(metrics.frameWorkMs or metrics.M1_frameWorkMs)
	if frameWork.measured ~= true then
		table.insert(problems, "carries no MEASURED frame-work metric (M1)")
	else
		local p95 = frameWork.p95_ms
		if type(p95) ~= "number" or p95 ~= p95 or p95 < 0 then
			table.insert(problems, `M1 p95_ms is {tostring(p95)}; a device row needs a finite, non-negative number`)
		end
	end
	for _, names in PHYSICAL_REQUIRED_METRICS do
		local found = false
		for _, name in names do
			if metrics[name] ~= nil then
				found = true
				break
			end
		end
		if not found then
			table.insert(problems, `metric {names[1]} is absent; an absent metric reads as a free one`)
		end
	end
	return problems
end

local DEFAULT_WARMUP = 60
local DEFAULT_SAMPLES = 240

local function blind(reason: string): Blind
	return { measured = false, reason = reason }
end
perf_runner.blind = blind

local function nowIso(): string
	return os.date("!%Y-%m-%dT%H:%M:%SZ") :: string
end

local function hostOs(): string
	return `{system.os}/{system.arch}`
end

local function slope(ys: { number }): number
	local n = #ys
	if n < 2 then
		return 0
	end
	local sx, sy, sxx, sxy = 0, 0, 0, 0
	for i = 1, n do
		local x = i
		sx += x
		sy += ys[i]
		sxx += x * x
		sxy += x * ys[i]
	end
	local denom = n * sxx - sx * sx
	if denom == 0 then
		return 0
	end
	return (n * sxy - sx * sy) / denom
end

function perf_runner.runScene<S>(scene: Scene<S>, profile: Profile, opts: Options?)
	local warmup = (opts and opts.warmup) or scene.warmup or DEFAULT_WARMUP
	local samples: number = (opts and opts.samples) or scene.samples or DEFAULT_SAMPLES
	local afterRun = scene.afterRun
	local asyncStats = scene.asyncStats
	local extrasOf = scene.extras
	local teardown = scene.teardown
	local auditing = opts ~= nil and opts.memory == true
	if auditing then
		Compose.inspect.start({ maxOwners = math.huge, maxNodes = math.huge })
	end

	local state = scene.setup(profile)

	for _ = 1, warmup do
		scene.run(state)
		if afterRun then
			afterRun(state)
		end
	end

	local phaseSamples: { [string]: { number } } = { total = table.create(samples, noNumber) }
	local heapSeries: { number } = table.create(samples, noNumber)
	local resourceSeries: { Census } = {}
	local engine, target = state.engine, state.target
	local function resources(): Census
		local native = assert(engine).census()
		local snapshot = Compose.inspect.snapshot()
		assert(snapshot.active and snapshot.droppedOwners == 0 and snapshot.droppedNodes == 0)
		local registrations = 0
		for _, roots in { snapshot.mounts, snapshot.detached } do
			for _, owner in roots do
				registrations += owner.totalHolding
			end
		end
		return { instances = native.live, connections = native.connections, registrations = registrations }
	end
	local resourceStart = if auditing then resources() else nil

	local heapFloorKb = gcinfo()

	local wallStart = os.clock()
	for i = 1, samples do
		local t0 = os.clock()
		local phases = scene.run(state)
		local total = os.clock() - t0
		phaseSamples.total[i] = total * 1000
		if phases ~= nil then
			for name, seconds in phases do
				local bucket = phaseSamples[name]
				if bucket == nil then
					bucket = table.create(samples, noNumber)
					phaseSamples[name] = bucket
				end
				table.insert(bucket, seconds * 1000)
			end
		end
		if afterRun then
			local settleStart = os.clock()
			afterRun(state)
			local bucket = phaseSamples.settle or {}
			phaseSamples.settle = bucket
			table.insert(bucket, (os.clock() - settleStart) * 1000)
		end
		heapSeries[i] = gcinfo()
		if auditing then
			table.insert(resourceSeries, resources())
		end
	end
	local wallSeconds = os.clock() - wallStart
	local allocGrowthKb = gcinfo() - heapFloorKb

	local registrations: number | Blind = blind("the scene exposes no Compose application owner")
	local core = state.core
	if core ~= nil then
		registrations = Compose.owner.size(core.owner)
	end
	local instances: number | Blind = blind("scene exposes no native engine boundary")
	local adapterHandlers = blind("native engine connection allocation requires engine capture")
	local liveConnections: number | Blind = registrations
	if engine and target then
		instances = #target:GetDescendants()
		local environment = engine.environment
		local connections = environment.connectionsOf(engine.heartbeat) + environment.connectionsOfInstance(target)
		for _, node in target:GetDescendants() do
			connections += environment.connectionsOfInstance(node)
		end
		liveConnections = connections
	end

	local async: AsyncStats = { dropped = 0, stale = 0, completed = 0 }
	if asyncStats ~= nil then
		async = asyncStats(state)
	end

	local extras = if extrasOf ~= nil then extrasOf(state) else nil

	if teardown ~= nil then
		teardown(state)
	end
	local resourceEnd = if auditing then resources() else nil
	if auditing then
		Compose.inspect.stop()
	end

	local phases: { [string]: Timing } = {}
	for name, bucket in phaseSamples do
		local summary = Verify.performance.summarize({
			samples = bucket,
			unit = "ms",
			context = { environment = "facet-lute", signal = name, timing = "observed" },
		})
		phases[name] = {
			p50_ms = summary.p50 or 0,
			p95_ms = summary.p95 or 0,
			p99_ms = summary.p99 or 0,
			samples = #bucket,
		}
	end

	local visible = phases.inputToVisible
	local inputToVisible = if visible ~= nil
		then {
			measured = true,
			p50_ms = visible.p50_ms,
			p95_ms = visible.p95_ms,
			p99_ms = visible.p99_ms,
			note = "action dispatch -> committed visible property write, one synchronous chain; "
				.. "no frame, no scan-out — an upper bound on Facet's share only",
		}
		else blind("scene drives no input")
	local measuredResources: Resources? = if auditing
		then {
			method = "instrumented pass with the scene warmup, sample count, workload and afterRun unchanged",
			start = resourceStart,
			iterations = resourceSeries,
			teardown = resourceEnd,
			churn = scene.memoryChurn == true,
		}
		else nil

	return {
		scene = scene.name,
		requirement = scene.requirement,
		dataset = scene.dataset,

		evidenceClass = perf_runner.CLASS,
		evidenceLevel = perf_runner.LEVEL,

		device = profile.name,
		deviceTitle = profile.title,
		viewport = table.clone(profile.viewport),
		preferredInput = profile.preferredInput,
		displaySize = profile.displaySize,
		frameTargetHz = profile.frameTargetHz,
		quality = QUALITY,

		engine = ENGINE,
		host = hostOs(),
		timestamp = nowIso(),

		warmup = warmup,
		samples = samples,
		samplingMs = wallSeconds * 1000,

		phases = phases,

		metrics = {
			frameWorkMs = blind("headless Lute renders no frame; M1 requires an engine session"),
			updateMs = {
				measured = true,
				instrumented = auditing,
				p50_ms = phases.total.p50_ms,
				p95_ms = phases.total.p95_ms,
				p99_ms = phases.total.p99_ms,
			},
			instances = instances,
			connections = {
				measured = false,
				reason = "Compose owns reactive registrations; native Engine connections require engine capture.",
				adapterHandlers = adapterHandlers,
				reactiveRegistrations = registrations,
				note = "Compose owns reactive registrations; engine connections require native capture.",
			},
			memoryKb = {
				measured = true,
				heapFloorKb = heapFloorKb,
				allocRateKbPerSec = if wallSeconds > 0 then allocGrowthKb / wallSeconds else 0,
				heapSlopeKbPerIter = slope(heapSeries),
			},
			inputToVisibleMs = inputToVisible,
			themeSwap = if extras ~= nil and extras.themeSwap ~= nil
				then extras.themeSwap
				else blind("scene swaps no theme"),
		},

		allocRateKbPerSec = if wallSeconds > 0 then allocGrowthKb / wallSeconds else 0,
		heapSlopeKbPerIter = slope(heapSeries),
		liveRegistry = { registrations = registrations },
		liveConnections = liveConnections,
		resources = measuredResources,
		async = async,
		extras = extras,

		deviceRun = false,
		authoritative = false,
		deviceMeasurement = {
			measured = false,
			note = "on-device capture goes here (phase/percentile numbers + build)",
			phases = nil,
		},
		note = HEADLESS_NOTE,
	}
end

function perf_runner.run<S>(scenes: { read [number]: Scene<S> }, profiles: { read [number]: Profile }, opts: Options?)
	local auditOnly = opts ~= nil and opts.timing == false
	assert(not auditOnly or (opts ~= nil and opts.memory == true), "an audit-only run requires resource measurements")
	local runs = {}
	for _, scene in scenes do
		for _, profile in profiles do
			local settings: Options = opts or {}
			local row = perf_runner.runScene(scene, profile, {
				warmup = settings.warmup,
				samples = settings.samples,
				timing = settings.timing,
				memory = if auditOnly then settings.memory else nil,
			})
			if settings.memory and not auditOnly then
				row.resources = perf_runner.runScene(scene, profile, {
					warmup = settings.warmup,
					samples = settings.samples,
					timing = settings.timing,
					memory = true,
				}).resources
			end
			table.insert(runs, row)
		end
	end

	local present: { [string]: number } = {}
	for _, r in runs do
		present[r.evidenceClass] = (present[r.evidenceClass] or 0) + 1
	end
	local classes = {}
	for _, c in perf_runner.EVIDENCE_CLASSES do
		local entry = table.clone(c)
		entry.rows = present[c.id] or 0
		table.insert(classes, entry)
	end
	return {
		schema = "facet-perf/2",
		environment = {
			engine = ENGINE,
			host = hostOs(),
			quality = QUALITY,
			timestamp = nowIso(),
			evidenceClass = perf_runner.CLASS,
			evidenceLevel = perf_runner.LEVEL,
			deviceRun = false,
			authoritative = false,
			note = HEADLESS_NOTE,
		},

		evidenceClasses = classes,
		referenceProfile = nil :: string?,
		runs = runs,
	}
end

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
