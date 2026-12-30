--!strict

local fs = require("@std/fs")
local process = require("@std/process")
local Lute = require("@verify/src/lute")
local Headless = require("../../comparisons/ui-components/headless")
local Parity = require("../../comparisons/ui-components/parity")
local Settings = require("../../comparisons/memory-settings")
local Shards = require("../../comparisons/ui-components/shards")
local Types = require("../../comparisons/ui-components/types")
local Workloads = require("../../comparisons/ui-components/workloads")

local SCRIPT = ".scratch/ci/check.luau"
local WEIGHTS = "comparisons/ui-components/ci-weights.json"
local USAGE =
	[[usage: lute run .scratch/ci/check.luau gate --base SRC --candidate SRC --package PATH [--shard INDEX/COUNT] [--out DIR]
       lute run .scratch/ci/check.luau parity|measure --ids ID,... [--samples COUNT] [--file PATH]
       lute run .scratch/ci/check.luau list [--shard INDEX/COUNT] ]]
local FIRST = { rounds = 3, samples = 3 }
local CONFIRM = { rounds = 5, samples = 5 }
local WARMUP = 1
local HEAP_SAMPLES = 1
local TIME_TOLERANCE = 1.10
local HEAP_TOLERANCE = 1.05
local KIB_SLACK = 16

type Sample = { world: Headless.Headless, scene: Types.Scene }
type Gathered = { time: { number }, mounted: { number }, teardown: { number } }
type Pass = { rounds: number, samples: number }
type Trees = { base: string, candidate: string, package: string, out: string }

local function median(values: { number }): number
	local sorted = table.clone(values)
	table.sort(sorted)
	local middle = #sorted // 2
	return if #sorted % 2 == 1 then sorted[middle + 1] else (sorted[middle] + sorted[middle + 1]) / 2
end

local function options(): { [string]: string }
	local values: { [string]: string } = {}
	for index = 3, #process.args, 2 do
		local name = string.match(process.args[index], "^%-%-(%l+)$")
		values[assert(name, USAGE)] = assert(process.args[index + 1], USAGE)
	end
	return values
end

local function selected(shard: string?): { string }
	local ids: { string } = {}
	for _, workload in Workloads.all do
		table.insert(ids, workload.id)
	end
	if shard == nil then
		return ids
	end
	local chosen = Shards.pick(ids, Shards.readWeights(WEIGHTS), Shards.parse(shard))
	local picked: { string } = {}
	for _, id in ids do
		if chosen[id] then
			table.insert(picked, id)
		end
	end
	return picked
end

local function find(id: string): Types.Workload
	for _, workload in Workloads.all do
		if workload.id == id then
			return workload
		end
	end
	error("unknown ui-components workload " .. id, 0)
end

local function prepare(workload: Types.Workload, lane: Types.Lane): Sample
	local native = workload.nativeSelection == true
	local world = Headless.create({ native = native, gamepad = native, lane = lane })
	local scene = workload.prepare(world, lane)
	for _ = 1, Headless.SETTLE_FRAMES do
		world.frame()
	end
	return { world = world, scene = scene }
end

local function exercise(workload: Types.Workload, sample: Sample)
	for index = 1, workload.iterations do
		sample.scene.step(index)
	end
end

local function sampleTime(workload: Types.Workload, lane: Types.Lane): number
	local sample = prepare(workload, lane)
	Lute.memory.settle({ cycles = 2 })
	local started = os.clock()
	exercise(workload, sample)
	local elapsed = os.clock() - started
	sample.scene.stop()
	sample.world.dispose()
	return elapsed
end

local function relativeTime(workload: Types.Workload, samples: number): number
	local times: { [Types.Lane]: { number } } = { plain = {}, facet = {} }
	for index = 1, samples + WARMUP do
		local order: { Types.Lane } = if index % 2 == 0 then { "plain", "facet" } else { "facet", "plain" }
		for _, lane in order do
			local elapsed = sampleTime(workload, lane)
			if index > WARMUP then
				table.insert(times[lane], elapsed)
			end
		end
	end
	return median(times.facet) / math.max(median(times.plain), 1e-7)
end

local function heap(workload: Types.Workload): (number, number)
	local mounted: { number }, teardown: { number } = {}, {}
	for _ = 1, HEAP_SAMPLES do
		local worlds: { Headless.Headless } = {}
		local measured = Lute.memory.measure({
			setup = function(): Sample
				local sample = prepare(workload, "facet")
				table.insert(worlds, sample.world)
				return sample
			end,
			run = function(sample: Sample)
				exercise(workload, sample)
			end,
			teardown = function(sample: Sample)
				sample.scene.stop()
			end,
			iterations = 1,
		}, { cycles = Settings.cycles, maxAllocations = Settings.maxAllocations, deadlineSeconds = 60 })
		for _, world in worlds do
			world.dispose()
		end
		table.insert(mounted, measured.mountedKb)
		table.insert(teardown, measured.teardownRetainedKb)
	end
	return median(mounted), median(teardown)
end

local function parity(ids: { string }): number
	local failures = 0
	for _, id in ids do
		local ok, problem = pcall(Parity, find(id))
		if not ok then
			failures += 1
			print(("  %s: %s"):format(id, tostring(problem)))
		end
	end
	print(("library-benchmarks parity: %d workloads, %d failures"):format(#ids, failures))
	return if failures == 0 and #ids > 0 then 0 else 1
end

local function measure(ids: { string }, samples: number, file: string): number
	local lines: { string } = {}
	for _, id in ids do
		local workload = find(id)
		local time = relativeTime(workload, samples)
		local mounted, teardown = heap(workload)
		table.insert(lines, ("%s %.6f %d %d"):format(id, time, mounted, teardown))
	end
	fs.writeStringToFile(file, table.concat(lines, "\n") .. "\n")
	return 0
end

local function gather(files: { string }): { [string]: Gathered }
	local gathered: { [string]: Gathered } = {}
	for _, path in files do
		for _, line in string.split(fs.readFileToString(path), "\n") do
			local id, time, mounted, teardown = string.match(line, "^(%S+) (%S+) (%S+) (%S+)$")
			if id ~= nil and time ~= nil and mounted ~= nil and teardown ~= nil then
				local entry = gathered[id] or { time = {}, mounted = {}, teardown = {} }
				gathered[id] = entry
				table.insert(entry.time, assert(tonumber(time)))
				table.insert(entry.mounted, assert(tonumber(mounted)))
				table.insert(entry.teardown, assert(tonumber(teardown)))
			end
		end
	end
	return gathered
end

local function grew(before: { number }, now: { number }, tolerance: number, slack: number): boolean
	return median(now) > median(before) * tolerance + slack and median(now) > math.max(table.unpack(before))
end

local function compare(ids: { string }, baseFiles: { string }, candidateFiles: { string }): { string }
	local base, candidate = gather(baseFiles), gather(candidateFiles)
	local regressed: { string } = {}
	for _, id in ids do
		local before = assert(base[id], id .. ": the base has no measurement")
		local now = assert(candidate[id], id .. ": the candidate has no measurement")
		local reasons: { string } = {}
		if grew(before.time, now.time, TIME_TOLERANCE, 0) then
			table.insert(reasons, "time")
		end
		if grew(before.mounted, now.mounted, HEAP_TOLERANCE, KIB_SLACK) then
			table.insert(reasons, "mounted heap")
		end
		if grew(before.teardown, now.teardown, HEAP_TOLERANCE, KIB_SLACK) then
			table.insert(reasons, "teardown heap")
		end
		print(
			("%-26s %.3fx -> %.3fx plain time, %d -> %d KiB mounted, %d -> %d KiB after teardown%s"):format(
				id,
				median(before.time),
				median(now.time),
				median(before.mounted),
				median(now.mounted),
				median(before.teardown),
				median(now.teardown),
				if #reasons > 0 then "  SLOWER OR LARGER: " .. table.concat(reasons, ", ") else ""
			)
		)
		if #reasons > 0 then
			table.insert(regressed, id)
		end
	end
	return regressed
end

local function child(arguments: { string }): boolean
	local command = { "lute", "run", SCRIPT }
	table.move(arguments, 1, #arguments, #command + 1, command)
	local result = process.run(command, { stdio = "inherit" })
	return result.ok
end

local function link(source: string, package: string)
	local result = process.run({ "ln", "-sfn", source, package })
	assert(result.ok, "could not link " .. source .. ": " .. result.stderr)
end

local function paired(trees: Trees, ids: { string }, pass: Pass, name: string): { string }
	local started = os.clock()
	local files: { [string]: { string } } = { base = {}, candidate = {} }
	for round = 1, pass.rounds do
		local order = if round % 2 == 1 then { "base", "candidate" } else { "candidate", "base" }
		for _, tree in order do
			link(if tree == "base" then trees.base else trees.candidate, trees.package)
			local file = ("%s/%s-%s-%d.txt"):format(trees.out, name, tree, round)
			local ran = child({
				"measure",
				"--ids",
				table.concat(ids, ","),
				"--samples",
				tostring(pass.samples),
				"--file",
				file,
			})
			assert(ran, ("the %s measurement of round %d failed"):format(tree, round))
			table.insert(files[tree], file)
		end
	end
	local regressed = compare(ids, files.base, files.candidate)
	print(
		("library-benchmarks %s: %d workloads, %d regressions, %.0f s"):format(
			name,
			#ids,
			#regressed,
			os.clock() - started
		)
	)
	return regressed
end

local function gate(values: { [string]: string }): number
	local ids = selected(values.shard)
	assert(#ids > 0, "the shard has no workload")
	local trees: Trees = {
		base = assert(values.base, USAGE),
		candidate = assert(values.candidate, USAGE),
		package = assert(values.package, USAGE),
		out = values.out or "build/library-benchmarks",
	}
	fs.createDirectory(trees.out, { makeParents = true })
	print(("library-benchmarks: %d of %d workloads: %s"):format(#ids, #Workloads.all, table.concat(ids, ", ")))
	link(trees.candidate, trees.package)
	if not child({ "parity", "--ids", table.concat(ids, ",") }) then
		return 1
	end
	local suspects = paired(trees, ids, FIRST, "regression")
	if #suspects > 0 then
		suspects = paired(trees, suspects, CONFIRM, "confirmation")
	end
	for _, id in suspects do
		print(("library-benchmarks: %s regressed in both comparisons"):format(id))
	end
	return if #suspects == 0 then 0 else 1
end

local command, values = process.args[2], options()
local listed: string? = values.ids
local ids = if listed ~= nil then string.split(listed, ",") else selected(values.shard)
if command == "gate" then
	process.exit(gate(values))
elseif command == "parity" then
	process.exit(parity(ids))
elseif command == "measure" then
	process.exit(measure(ids, tonumber(values.samples) or FIRST.samples, assert(values.file, USAGE)))
elseif command == "list" then
	print(table.concat(ids, "\n"))
else
	error(USAGE, 0)
end
