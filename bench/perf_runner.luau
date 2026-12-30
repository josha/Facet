--!strict
local Facet = require("../src")
local Compose = Facet.Compose

local system = require("@std/system")
local Verify = require("@verify/src/core")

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

local budgets = require("./perf_budgets")
local perf_runner = { ceilingMsFor = budgets.ceilingMsFor, checkBudgets = budgets.checkBudgets }
local evidence = require("./perf_evidence")
perf_runner.EVIDENCE_CLASSES = evidence.EVIDENCE_CLASSES
perf_runner.DEVICE_CLASSES = evidence.DEVICE_CLASSES
perf_runner.CLASS = evidence.CLASS
perf_runner.LEVEL = evidence.LEVEL
perf_runner.provenanceProblems = evidence.provenanceProblems
export type Violation = budgets.Violation
export type ViolationKind = budgets.ViolationKind
export type BudgetReport = budgets.BudgetReport
local ENGINE = "lute 1.0.1 (Luau)"
local QUALITY = "headless (no engine render; property writes only)"
local HEADLESS_NOTE = "Headless Lute timing is trend screening only — NOT an authoritative device result (§14.3). "
	.. "deviceMeasurement is the empty slot a real on-device capture fills."

local noNumber: number? = nil

local DEFAULT_WARMUP = 60
local DEFAULT_SAMPLES = 240

local function blind(reason: string): Blind
	return { measured = false, reason = reason }
end
perf_runner.blind = blind

local function nowIso(): string
	local stamp = os.date("!%Y-%m-%dT%H:%M:%SZ")
	assert(type(stamp) == "string")
	return stamp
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

local noProfile: string? = nil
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
		referenceProfile = noProfile,
		runs = runs,
	}
end

return perf_runner
