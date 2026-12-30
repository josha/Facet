--!strict

local json = require("@std/json")
local process = require("@std/process")
local Lute = require("@verify/src/lute")
local Json = require("../tools/facet/lib/json")
local Retained = require("../tools/facet/lib/perf_retained")
local perf_runner = require("./perf_runner")
local perf_scenes = require("./perf_scenes")
local perf_profiles = require("./perf_profiles")

type Scene = {
	name: string,
	samples: number,
	warmup: number,
	timing: () -> unknown,
	setup: (profile: perf_profiles.Profile) -> perf_scenes.SceneState,
	run: (state: perf_scenes.SceneState) -> unknown,
	afterRun: (state: perf_scenes.SceneState) -> (),
	teardown: (state: perf_scenes.SceneState) -> (),
}

local function emit(fields: { [string]: json.Value })
	print("@@" .. json.serialize(fields))
end

local name = assert(process.args[2], "a paired scene name is required")
local memoryOnly = process.args[3] == "--memory-only"
local plantedBytes = tonumber(process.args[4] or "0")
local plantedOnlyWhileMounted = process.args[5] == "released"
assert(plantedBytes ~= nil and plantedBytes >= 0 and plantedBytes <= 16 * 1024 * 1024 and plantedBytes % 1 == 0)
assert(memoryOnly or plantedBytes == 0, "retained allocation controls require the memory-only diagnostic")

local SWEPT_GROWTH_KB = 8192
local SWEEP_ALLOCATION_BYTES = 1024
local SWEEP_ALLOCATION_LIMIT = 1000000

local function settleCollector()
	Lute.memory.settle({ cycles = Retained.CYCLES })
	local low = gcinfo()
	for _ = 1, SWEEP_ALLOCATION_LIMIT do
		buffer.create(SWEEP_ALLOCATION_BYTES)
		local heap = gcinfo()
		low = math.min(low, heap)
		if heap >= low + SWEPT_GROWTH_KB then
			return
		end
	end
	error("the collector did not finish its sweep before the paired timing pass")
end

local function findScene(sceneName: string, profile: perf_profiles.Profile): Scene?
	for _, candidate in perf_scenes do
		if candidate.name == sceneName then
			local samples, warmup = candidate.samples, candidate.warmup
			assert(
				type(samples) == "number" and type(warmup) == "number",
				"a paired scene needs declared sampling counts"
			)
			return {
				name = candidate.name,
				samples = samples,
				warmup = warmup,
				timing = function(): unknown
					local settled = table.clone(candidate)
					settled.setup = function(device: perf_profiles.Profile): perf_scenes.SceneState
						local state = candidate.setup(device)
						settleCollector()
						return state
					end
					return perf_runner.runScene(settled, profile)
				end,
				setup = candidate.setup,
				run = candidate.run,
				afterRun = candidate.afterRun,
				teardown = candidate.teardown,
			}
		end
	end
	return nil
end
local profile = perf_profiles.get(perf_profiles.REFERENCE)
local scene = findScene(name, profile)
if scene == nil then
	emit({ scene = name, status = "missing" })
	process.exit(0)
end
assert(scene ~= nil)
local chosen: Scene = scene
local fields: { [string]: json.Value } = { scene = name, status = "ok", profile = profile.name }

local ok, problem = pcall(function()
	local record = chosen.timing()
	local total = Json.field(Json.field(record, "phases"), "total")
	fields.p50 = assert(Json.numberField(total, "p50_ms"))
	fields.p95 = assert(Json.numberField(total, "p95_ms"))
	fields.p99 = assert(Json.numberField(total, "p99_ms"))
	fields.samples = assert(Json.numberField(total, "samples"))
	local planted: { buffer } = {}
	local memory = Lute.memory.measure({
		setup = function()
			local state = chosen.setup(profile)
			if plantedBytes > 0 then
				table.insert(planted, buffer.create(plantedBytes))
			end
			return state
		end,
		run = function(state: perf_scenes.SceneState)
			chosen.run(state)
		end,
		afterRun = function(state: perf_scenes.SceneState)
			chosen.afterRun(state)
		end,
		teardown = function(state: perf_scenes.SceneState)
			chosen.teardown(state)
			if plantedOnlyWhileMounted then
				table.clear(planted)
			end
		end,
		warmup = chosen.warmup,
		iterations = chosen.samples,
		rehearsals = 2,
	}, { cycles = Retained.CYCLES })
	for _, allocation in planted do
		assert(buffer.len(allocation) == plantedBytes)
	end
	fields.memory = {
		method = memory.method,
		cycles = memory.baseline.cycles,
		baselineHeapKb = memory.baseline.heapKb,
		mountedHeapKb = memory.mounted.heapKb,
		teardownHeapKb = memory.teardown.heapKb,
		mountedKb = memory.mountedKb,
		releasedKb = memory.releasedKb,
		teardownRetainedKb = memory.teardownRetainedKb,
		baselineAllocations = memory.baseline.allocations,
		mountedAllocations = memory.mounted.allocations,
		teardownAllocations = memory.teardown.allocations,
	}
	return true
end)
if not ok then
	emit({ scene = name, status = "failed", error = string.sub(tostring(problem), 1, 1000) })
	process.exit(0)
end
emit(fields)
process.exit(0)
