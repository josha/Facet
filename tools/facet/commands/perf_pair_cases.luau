--!strict
local Verify = require("@verify/src/core")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Paired = require("../lib/perf_paired")
local Retained = require("../lib/perf_retained")
local Run = require("../lib/run")
local Reports = require("./perf_reports")
local Pairs = require("./perf_pairs")
local Fixtures = require("./perf_fixtures")
local PairFixtures = require("./perf_pair_fixtures")

local benchmarkCommand = Reports.benchmarkCommand
local sceneEntries = Pairs.sceneEntries
local contains = Fixtures.contains
local expectContains = Fixtures.expectContains
local memoryFixture = Fixtures.memoryFixture
local pairedEntries = Fixtures.pairedEntries
local benchDocument = Fixtures.benchDocument
local requiredBench = Fixtures.requiredBench
local requiredPairs = Fixtures.requiredPairs
local pairedRunFixture = PairFixtures.pairedRunFixture
local shardedConfirmationFixture = PairFixtures.shardedConfirmationFixture
local REGISTRATIONS = PairFixtures.REGISTRATIONS

REGISTRATIONS.paired = function(harness: Verify.Harness, prefix: string): ()
	local idPrefix = prefix
	prefix ..= "paired::"
	harness:case(prefix .. "shards cover every scene once and balance the measured scene seconds", function(test)
		local total, heaviest = 0, 0
		for _, scene in Paired.SCENES do
			local seconds = Paired.SCENE_SECONDS[scene]
			test:expect(type(seconds) == "number" and seconds > 0):toBeTrueWith(scene)
			total += seconds or 0
			heaviest = math.max(heaviest, seconds or 0)
		end
		for count = 1, 10 do
			local seen: { [string]: number } = {}
			local loads: { number } = {}
			for index = 1, count do
				local share = Paired.shard(index, count)
				test:expect(#share > 0):toBeTrueWith(`{index}/{count} is empty`)
				test:expect(Paired.shard(index, count)):toEqual(share)
				loads[index] = 0
				for _, scene in share do
					seen[scene] = (seen[scene] or 0) + 1
					loads[index] += Paired.SCENE_SECONDS[scene]
				end
			end
			for _, scene in Paired.SCENES do
				test:expect(seen[scene] == 1):toBeTrueWith(`{scene} in {count} shards`)
			end
			local slowest = math.max(table.unpack(loads))
			test:expect(slowest <= math.max(heaviest, total / count) * 1.25)
				:toBeTrueWith(`{count} shards: slowest {slowest}s of {total}s`)
		end
	end)
	for _, mode in { "memory", "memory-continue", "memory-invalid" } do
		harness:case(prefix .. "retained memory checkpoint " .. mode, function(test)
			pairedRunFixture(test, mode)
		end)
	end
	harness:case(prefix .. "retained memory requires both growth bounds and every paired round", function(test)
		local function readings(mounted: number, teardown: number): { Retained.Reading }
			return {
				{ mounted = mounted, teardown = teardown },
				{ mounted = mounted, teardown = teardown },
				{ mounted = mounted, teardown = teardown },
			}
		end
		test:expect(Retained.compare(readings(1000, 0), readings(1064, 64))[1].regressed):toBe(false)
		test:expect(Retained.compare(readings(1000, 0), readings(1065, 65))[1].regressed):toBe(true)
		test:expect(Retained.compare(readings(10000, 0), readings(10065, 1))[1].regressed):toBe(false)
		test:expect(Retained.compare(readings(1000, 0), readings(1000, 65))[2].regressed):toBe(true)
		local noisy = readings(1100, 100)
		noisy[3] = { mounted = 1040, teardown = 40 }
		test:expect(Retained.compare(readings(1000, 0), noisy)[1].regressed):toBe(false)
		test:expect(Retained.compare(readings(1000, 0), noisy)[2].regressed):toBe(false)
	end)
	harness:case(prefix .. "retained memory rejects missing malformed and contradictory measurements", function(test)
		for _, key in
			{
				"method",
				"cycles",
				"baselineHeapKb",
				"mountedHeapKb",
				"teardownHeapKb",
				"mountedKb",
				"releasedKb",
				"teardownRetainedKb",
				"baselineAllocations",
				"mountedAllocations",
				"teardownAllocations",
			}
		do
			local value = memoryFixture()
			Json.set(value, key, nil)
			local reading = Retained.read(value)
			test:expect(reading):toBe(nil)
		end
		for _, bad in { -1, math.huge, math.huge - math.huge } do
			local value = memoryFixture()
			Json.set(value, "mountedHeapKb", bad)
			test:expect((Retained.read(value))):toBe(nil)
		end
		local mismatched = memoryFixture()
		Json.set(mismatched, "mountedKb", 2000)
		test:expect((Retained.read(mismatched))):toBe(nil)
		local scope, entries, first, second = requiredPairs()
		Json.set(assert(Json.asObject(Json.field(entries[1], "row"))), "memory", nil)
		test:expect(#Paired.validate(scope, entries, first, second, "base", "cand") > 0):toBe(true)
	end)
	harness:case(prefix .. "paired: a valid full-scope pass ends after three rounds", {
		id = idPrefix .. "paired: a valid full-scope pass ends after three rounds",
		run = function(test: Verify.Context): ()
			pairedRunFixture(test, "pass")
		end,
	})
	harness:case(prefix .. "paired: a statistical slowdown retains all six counterbalanced rounds", {
		id = idPrefix .. "paired: a statistical slowdown retains all six counterbalanced rounds",
		run = function(test: Verify.Context): ()
			pairedRunFixture(test, "continue")
		end,
	})
	harness:case(prefix .. "paired: invalid checkpoint evidence cannot pass or continue", {
		id = idPrefix .. "paired: invalid checkpoint evidence cannot pass or continue",
		run = function(test: Verify.Context): ()
			pairedRunFixture(test, "invalid")
		end,
	})
	harness:case(prefix .. "paired: a persistent slowdown fails after every six-round measurement", {
		id = idPrefix .. "paired: a persistent slowdown fails after every six-round measurement",
		run = function(test: Verify.Context): ()
			pairedRunFixture(test, "fail")
		end,
	})
	harness:case(prefix .. "paired: a slowdown that does not repeat in the confirmation run passes", {
		id = idPrefix .. "paired: a slowdown that does not repeat in the confirmation run passes",
		run = function(test: Verify.Context): ()
			pairedRunFixture(test, "flaky")
		end,
	})
	harness:case(prefix .. "paired: a report without scenes reads only the bench", {
		id = idPrefix .. "paired: a report without scenes reads only the bench",
		run = function(test: Verify.Context): ()
			local out = Files.temporaryDirectory("facet-paired-bench-only-")
			local empty = #sceneEntries(out, "none")
			local missing = pcall(sceneEntries, out, nil)
			Files.remove(out)
			Verify.expect(empty):toBe(0)
			Verify.expect(missing):toBe(false)
		end,
	})
	harness:case(prefix .. "paired: a sharded gate confirms only the flagged scenes", {
		id = idPrefix .. "paired: a sharded gate confirms only the flagged scenes",
		run = function(test: Verify.Context): ()
			shardedConfirmationFixture(test)
		end,
	})
	harness:case(prefix .. "paired: invalid calibration stops before the checkpoint", {
		id = idPrefix .. "paired: invalid calibration stops before the checkpoint",
		run = function(test: Verify.Context): ()
			pairedRunFixture(test, "calibration")
		end,
	})
	harness:case(prefix .. "paired: an ungated manual run keeps its requested six rounds", {
		id = idPrefix .. "paired: an ungated manual run keeps its requested six rounds",
		run = function(test: Verify.Context): ()
			pairedRunFixture(test, "manual")
		end,
	})
	harness:case(prefix .. "paired: consecutive rounds counterbalance every arm without dropping measurements", {
		id = idPrefix .. "paired: consecutive rounds counterbalance every arm without dropping measurements",
		run = function(test: Verify.Context): ()
			local sequence = {}
			for round = 1, 6 do
				for position = 1, 2 do
					table.insert(sequence, tostring(Paired.armIndex(round, position, 2)))
				end
			end
			Verify.expect(table.concat(sequence) == "122112211221")
				:toBeTrueWith("paired arms must alternate AB/BA for all six rounds")
		end,
	})
	harness:case(prefix .. "paired: only complete calibration failures permit an infrastructure retry", {
		id = idPrefix .. "paired: only complete calibration failures permit an infrastructure retry",
		run = function(test: Verify.Context): ()
			local document = requiredBench(1, "base").document
			Json.set(document, "status", "FAIL")
			Json.set(document, "proofStatus", "unstable-cpu-rate")
			Json.set(document, "failureKind", "calibration")
			Json.set(document, "expectedMeasurements", 1)
			Json.set(document, "yardstickMedianDriftPct", 26)
			local errors, retry = Paired.benchOutcome(2, document)
			local _, crashed = Paired.benchOutcome(1, document)
			Json.set(document, "failureKind", "execution")
			local _, execution = Paired.benchOutcome(2, document)
			Json.set(document, "failureKind", "regression")
			local _, regression = Paired.benchOutcome(2, document)
			Json.set(document, "failureKind", "calibration")
			Json.set(document, "expectedMeasurements", 2)
			local _, incomplete = Paired.benchOutcome(2, document)
			Json.set(document, "expectedMeasurements", 1)
			local rows = assert(Json.arrayField(document, "results"))
			Json.set(assert(Json.asObject(rows[1])), "p95_ms", 0)
			local _, malformed = Paired.benchOutcome(2, document)
			Verify.expect(#errors > 0 and retry):toBeTrueWith("calibration failure must remain invalid and retryable")
			Verify.expect(not crashed and not execution and not regression)
				:toBeTrueWith("non-calibration failure retried")
			Verify.expect(not incomplete and not malformed):toBeTrueWith("invalid measurements retried")
		end,
	})
	harness:case(prefix .. "paired: one benchmark command loads each tree's own source", {
		id = idPrefix .. "paired: one benchmark command loads each tree's own source",
		run = function(test: Verify.Context): ()
			local root = Files.temporaryDirectory("facet-paired-source-")
			test:defer(function()
				Files.remove(root)
			end)
			local command = benchmarkCommand()
			for _, label in { "base", "candidate" } do
				local tree = Files.join(root, label)
				Files.write(Files.join(tree, "src/init.luau"), `return "{label}"`)
				Files.write(Files.join(tree, "tools/facet/init.luau"), "return nil")
				Files.write(
					Files.join(tree, "bench/scenarios.luau"),
					[[
local source = require("../src")
local function setup() return {} end
local function run()
	local total = 0
	for index = 1, 10000 do total += index % 17 end
	assert(total > 0)
end
return {
	{ name = "source-" .. source, requirement = "source", samples = 3, warmup = 0, setup = setup, run = run },
	{ name = "zz-yardstick-cpu", requirement = "source", samples = 8, warmup = 0, setup = setup, run = run },
}
]]
				)
				local result = Run.capture(command, { cwd = tree, timeout = 30 })
				local artifact = Files.join(tree, "artifacts/bench.json")
				if not Files.isFile(artifact) then
					error("benchmark did not load " .. label .. ": " .. result.stdout .. result.stderr, 0)
				end
				local document = Json.decode(Files.read(artifact))
				local rows = assert(Json.arrayField(document, "results"))
				Verify.expect(Json.stringField(rows[1], "name")):toBe("source-" .. label)
				Verify.expect(Json.numberField(document, "yardstickMedianDriftPct") ~= nil)
					:toBeTrueWith("target ran its own harness")
				Verify.expect(result.code == 0 or result.code == 2):toBeTrueWith("benchmark execution failed")
			end
		end,
	})
	harness:case(prefix .. "paired: --own-tools runs each tree's own benchmark tool", {
		id = idPrefix .. "paired: --own-tools runs each tree's own benchmark tool",
		run = function(): ()
			Verify.expect(benchmarkCommand(nil, nil, true)[3]):toBe("tools/facet")
			Verify.expect(benchmarkCommand()[3]):toBe(Files.absolute("tools/facet"))
		end,
	})
	harness:case(prefix .. "paired: CPU median drift rejects invalid calibration without hiding workload tails", {
		id = idPrefix .. "paired: CPU median drift rejects invalid calibration without hiding workload tails",
		run = function(test: Verify.Context): ()
			local old = requiredBench(1, "base").document
			Json.set(old, "yardstickMedianDriftPct", nil)
			local boundary = requiredBench(1, "base").document
			Json.set(boundary, "yardstickMedianDriftPct", 25)
			local drifted = requiredBench(1, "base").document
			Json.set(drifted, "yardstickMedianDriftPct", 25.01)
			local first, second = {}, {}
			for round = 1, 3 do
				local base, candidate = requiredBench(round, "base"), requiredBench(round, "cand")
				for _, bench in { base, candidate } do
					Json.set(bench.document, "yardstickDriftPct", 80)
				end
				local row = assert(Json.asObject(assert(Json.arrayField(candidate.document, "results"))[1]))
				Json.set(row, "p95_ms", 2.12)
				table.insert(first, base)
				table.insert(second, candidate)
			end
			local lines = Paired.benchTables(first, second, "base", "cand")
			Verify.expect(#Paired.benchOutcome(0, old) > 0):toBeTrueWith("missing median calibration accepted")
			Verify.expect((Paired.benchOutcome(0, boundary))):toEqual({})
			Verify.expect(#Paired.benchOutcome(0, drifted) > 0):toBeTrueWith("median drift above 25% accepted")
			Verify.expect((Paired.benchOutcome(0, second[1].document))):toEqual({})
			expectContains(
				lines,
				"| table-resize-drag | 1.0000 | 1.0000 | 1.000 | 1.00-1.00 | 2.0000 | 2.1200 | 1.060 | cand slower (p95) |"
			)
			Verify.expect(Paired.summary(lines, "base", "cand")[1]):toBe("### Paired performance: FAIL")
		end,
	})
	harness:case(prefix .. "paired: complete expected rounds and measurements pass without changing thresholds", {
		id = idPrefix .. "paired: complete expected rounds and measurements pass without changing thresholds",
		run = function(test: Verify.Context): ()
			local scope, entries, first, second = requiredPairs()
			Verify.expect(Paired.validate(scope, entries, first, second, "base", "cand")):toEqual({})
			Verify.expect((Paired.benchOutcome(0, first[1].document))):toEqual({})
		end,
	})
	harness:case(prefix .. "paired: failed commands and missing or unstable benchmark reports cannot pass", {
		id = idPrefix .. "paired: failed commands and missing or unstable benchmark reports cannot pass",
		run = function(test: Verify.Context): ()
			local successful = requiredBench(1, "base").document
			local failed = requiredBench(1, "base").document
			Json.set(failed, "status", "FAIL")
			local unstable = requiredBench(1, "base").document
			Json.set(unstable, "proofStatus", "unstable-cpu-rate")
			local drifted = requiredBench(1, "base").document
			Json.set(drifted, "yardstickMedianDriftPct", 26)
			Verify.expect(#Paired.benchOutcome(1, successful) > 0)
				:toBeTrueWith("failed command accepted a leftover report")
			Verify.expect(#Paired.benchOutcome(2, successful) > 0):toBeTrueWith("environment failure accepted")
			Verify.expect(#Paired.benchOutcome(0, nil) > 0):toBeTrueWith("missing report accepted")
			Verify.expect(#Paired.benchOutcome(0, failed) > 0):toBeTrueWith("failed report accepted")
			Verify.expect(#Paired.benchOutcome(0, unstable) > 0):toBeTrueWith("unstable report accepted")
			Verify.expect(#Paired.benchOutcome(0, drifted) > 0):toBeTrueWith("invalid yardstick accepted")
		end,
	})
	harness:case(
		prefix .. "paired: missing final rounds and individual benchmark measurements cannot disappear from coverage",
		{
			id = idPrefix
				.. "paired: missing final rounds and individual benchmark measurements cannot disappear from coverage",
			run = function(test: Verify.Context): ()
				local scope, entries, first, second = requiredPairs()
				local missing = Paired.validate(scope, entries, { first[1] }, { second[1] }, "base", "cand")
				Json.set(second[2].document, "results", Json.array())
				local empty = Paired.validate(scope, entries, first, second, "base", "cand")
				second[2] = requiredBench(2, "cand")
				local row = assert(Json.arrayField(second[2].document, "results"))[1]
				Json.set(assert(Json.asObject(row)), "name", "other-workload")
				expectContains(missing, "base benchmark round 2 is missing")
				expectContains(missing, "cand benchmark round 2 is missing")
				Verify.expect(#empty > 0):toBeTrueWith("empty measurements accepted")
				Verify.expect(#Paired.validate(scope, entries, first, second, "base", "cand") > 0)
					:toBeTrueWith("mismatched measurements accepted")
			end,
		}
	)
	harness:case(prefix .. "paired: nonempty incomplete and malformed measurements cannot masquerade as a faster run", {
		id = idPrefix .. "paired: nonempty incomplete and malformed measurements cannot masquerade as a faster run",
		run = function(test: Verify.Context): ()
			local scope, entries, first, second = requiredPairs()
			for _, benches in { first, second } do
				for _, bench in benches do
					local rows = assert(Json.arrayField(bench.document, "results"))
					local extra = table.clone(assert(Json.asObject(rows[1])))
					Json.set(extra, "name", "other-workload")
					table.insert(rows, extra)
				end
			end
			table.remove(assert(Json.arrayField(second[2].document, "results")), 1)
			local incomplete = Paired.validate(scope, entries, first, second, "base", "cand")
			local malformed = requiredBench(1, "base").document
			local row = assert(Json.asObject(assert(Json.arrayField(malformed, "results"))[1]))
			Json.set(row, "p95_ms", 0)
			expectContains(incomplete, "cand round 2: benchmark table-resize-drag is missing")
			Verify.expect(#Paired.benchOutcome(0, malformed) > 0):toBeTrueWith("invalid percentile accepted")
		end,
	})
	harness:case(
		prefix .. "paired: unavailable and missing scene rounds are failures even without statistical slowdowns",
		{
			id = idPrefix
				.. "paired: unavailable and missing scene rounds are failures even without statistical slowdowns",
			run = function(test: Verify.Context): ()
				local scope, entries, first, second = requiredPairs()
				local row = assert(Json.asObject(Json.field(entries[1], "row")))
				Json.set(row, "status", "missing")
				local unavailable = Paired.validate(scope, entries, first, second, "base", "cand")
				table.remove(entries, 4)
				table.remove(entries, 3)
				local missing = Paired.validate(scope, entries, first, second, "base", "cand")
				Verify.expect(#unavailable > 0):toBeTrueWith("unavailable scene accepted")
				expectContains(missing, "base round 2 scene dense-hud is missing")
				expectContains(missing, "cand round 2 scene dense-hud is missing")
			end,
		}
	)
	harness:case(
		prefix
			.. "paired: within-tolerance rounds cannot confirm a noisy tail, while a stable six-percent slowdown fails",
		{
			id = idPrefix
				.. "paired: within-tolerance rounds cannot confirm a noisy tail, while a stable six-percent slowdown fails",
			run = function(test: Verify.Context): ()
				Verify.expect(
					Paired.consistentSlower(1.087, { 1.028123, 1.385600, 1.016810, 1.031591, 1.141473, 1.071815 })
				)
					:toBe(false)
				Verify.expect(Paired.consistentSlower(1.06, { 1.06, 1.06, 1.06, 1.06, 1.06, 1.06 })):toBe(true)
				Verify.expect(Paired.consistentSlower(1.2, { 1.05, 1.3 })):toBe(false)
			end,
		}
	)
	harness:case(prefix .. "paired: medians, formatting and the consistent-slower rule", {
		id = idPrefix .. "paired: medians, formatting and the consistent-slower rule",
		run = function(test: Verify.Context): ()
			Verify.expect(Paired.median({ 3, 1, 2 })):toBe(2)
			Verify.expect(Paired.median({ 4, 1, 3, 2 })):toBe(2.5)
			Verify.expect(Paired.median({})):toBe(nil)
			Verify.expect(Paired.number(nil)):toBe("n/a")
			Verify.expect(Paired.number(1 / 3, 3)):toBe("0.333")
			Verify.expect(Paired.consistentSlower(1.2, { 1.1, 1.3 })):toBe(true)
			Verify.expect(Paired.consistentSlower(1.2, { 0.9, 1.3 })):toBe(false)
			Verify.expect(Paired.consistentSlower(1.04, { 1.1 })):toBe(false)
			Verify.expect(Paired.consistentSlower(1.2, {})):toBe(false)
		end,
	})
	harness:case(prefix .. "paired: the scene runner's marked row is read from its output", {
		id = idPrefix .. "paired: the scene runner's marked row is read from its output",
		run = function(test: Verify.Context): ()
			local row = Paired.sceneRow('loading\r\n@@{"scene": "dense-hud", "status": "ok", "p50": 0.5}\r\n')
			Verify.expect(row and Json.field(row, "status")):toBe("ok")
			Verify.expect(Paired.sceneRow("no marker\n")):toBe(nil)
			Verify.expect(Paired.benchRound("bench-base-12.json", "base")):toBe(12)
			Verify.expect(Paired.benchRound("bench-cand-1.json", "base")):toBe(nil)
			Verify.expect(Paired.benchRound("bench-base-1.log", "base")):toBe(nil)
		end,
	})
	harness:case(prefix .. "paired: the scene table flags consistent slowdowns and unavailable trees", {
		id = idPrefix .. "paired: the scene table flags consistent slowdowns and unavailable trees",
		run = function(test: Verify.Context): ()
			local entries = pairedEntries({
				[[{"label": "base", "round": 1, "row": {"scene": "dense-hud", "status": "ok", "p50": 1.0, "p95": 2.0}}]],
				[[{"label": "cand", "round": 1, "row": {"scene": "dense-hud", "status": "ok", "p50": 1.5, "p95": 2.0}}]],
				[[{"label": "base", "round": 2, "row": {"scene": "dense-hud", "status": "ok", "p50": 1.0, "p95": 2.2}}]],
				[[{"label": "cand", "round": 2, "row": {"scene": "dense-hud", "status": "ok", "p50": 1.25, "p95": 2.2}}]],
				[[{"label": "base", "round": 1, "row": {"scene": "shadow-storm", "status": "missing"}}]],
				[[{"label": "base", "round": 2, "row": {"scene": "shadow-storm", "status": "crashed"}}]],
				[[{"label": "cand", "round": 1, "row": {"scene": "shadow-storm", "status": "ok", "p50": 1, "p95": 1}}]],
			})
			local lines = Paired.sceneTable(entries, "base", "cand")
			Verify.expect(#lines):toBe(4)
			Verify.expect(lines[3]):toBe(
				"| dense-hud | 1.0000 | 1.3750 | 1.375 | 1.25-1.50 | 2.1000 | 2.1000 | 1.000 | 1.00-1.00 | 2.0000-2.2000 | 2.0000-2.2000 | cand slower (p50) |"
			)
			Verify.expect(lines[4]):toBe(
				"| shadow-storm | n/a | 1.0000 | n/a | n/a | n/a | 1.0000 | n/a | n/a | n/a | 1.0000-1.0000 | base unavailable (crashed/missing) |"
			)
		end,
	})
	harness:case(prefix .. "paired: the summary states the verdict and lists slower scenes as percent changes", {
		id = idPrefix .. "paired: the summary states the verdict and lists slower scenes as percent changes",
		run = function(test: Verify.Context): ()
			local lines = {
				"| Scene | base p50 | cand p50 | p50 ratio | p50 paired range | base p95 | cand p95 | p95 ratio | p95 paired range | base p95 spread | cand p95 spread | Flag |",
				"|---|---:|---:|---:|---|---:|---:|---:|---|---|---|---|",
				"| dense-hud | 1.0000 | 1.3750 | 1.375 | 1.25-1.50 | 2.1000 | 2.1000 | 1.000 | 1.00-1.00 | 2.0000-2.2000 | 2.0000-2.2000 | cand slower (p50) |",
				"| calm | 1.0000 | 0.9000 | 0.900 | 0.85-0.95 | 2.0000 | 1.9000 | 0.950 | 0.90-1.00 | 2.0000-2.0000 | 1.9000-1.9000 |  |",
				"| shadow-storm | n/a | 1.0000 | n/a | n/a | n/a | 1.0000 | n/a | n/a | n/a | 1.0000-1.0000 | base unavailable (crashed) |",
			}
			local failing = Paired.summary(lines, "base", "cand")
			local passing = Paired.summary({ lines[1], lines[2], lines[4] }, "base", "cand")
			Verify.expect(failing[1]):toBe("### Paired performance: FAIL")
			Verify.expect(failing[3]):toBe("cand is consistently slower than base in 1 of 3 scenes.")
			Verify.expect(failing[7]):toBe("| dense-hud | +37.5% | +0.0% | p50 |")
			Verify.expect(failing[9]):toBe("1 measurements were unavailable; see the full table.")
			Verify.expect(passing[1]):toBe("### Paired performance: PASS")
			Verify.expect(passing[3]):toBe("cand is not consistently slower than base in any of 1 scenes.")
		end,
	})
	harness:case(prefix .. "paired: the microbenchmark table skips the yardstick flag and lists each bench run", {
		id = idPrefix .. "paired: the microbenchmark table skips the yardstick flag and lists each bench run",
		run = function(test: Verify.Context): ()
			local lines = Paired.benchTables(
				{ benchDocument(2, "base", 1, 2), benchDocument(1, "base", 1, 2) },
				{ benchDocument(1, "cand", 2, 4), benchDocument(2, "cand", 2, 4) },
				"base",
				"cand"
			)
			expectContains(
				lines,
				"| row-build | 1.0000 | 2.0000 | 2.000 | 2.00-2.00 | 2.0000 | 4.0000 | 2.000 | cand slower (p50, p95) |"
			)
			expectContains(
				lines,
				"| zz-yardstick-cpu | 1.0000 | 2.0000 | 2.000 | 2.00-2.00 | 2.0000 | 4.0000 | 2.000 |  |"
			)
			Verify.expect(not contains(lines, "| skipped |")):toBeTrueWith("a result without p50_ms was tabled")
			Verify.expect(lines[#lines - 3]):toBe("| base-1 | 0.5000 | 1.3 | 0.4 |")
			Verify.expect(lines[#lines]):toBe("| cand-2 | 0.5000 | 1.3 | 0.4 |")
			Verify.expect(Paired.benchTables({}, {}, "base", "cand")):toEqual({})
		end,
	})
end

return {}
