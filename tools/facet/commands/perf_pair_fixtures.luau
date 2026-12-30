--!strict
local Verify = require("@verify/src/core")
local Cli = require("../lib/cli")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Packages = require("../lib/packages")
local Paired = require("../lib/perf_paired")
local Run = require("../lib/run")
local Reports = require("./perf_reports")
local Pairs = require("./perf_pairs")
local Fixtures = require("./perf_fixtures")

local benchesFor = Reports.benchesFor
local pairedRun = Pairs.pairedRun
local memoryFixture = Fixtures.memoryFixture
local pairedEntries = Fixtures.pairedEntries
local requiredBench = Fixtures.requiredBench

local function pairedRunFixture(test: Verify.Context, mode: string): ()
	local root = Files.temporaryDirectory("facet-paired-checkpoint-")
	test:defer(function()
		Files.remove(root)
	end)
	local out = Files.join(root, "out")
	local counts: { [string]: number } = { base = 0, cand = 0 }
	local arms: { string } = {}
	local calls: { string } = {}
	local summary = Files.join(root, "summary.md")
	local arguments = { "perf", "paired", "run", "--out", out, "--rounds", "6", "--summary", summary }
	if mode ~= "manual" then
		table.insert(arguments, "--gate")
	end
	for _, label in { "base", "cand" } do
		table.insert(arguments, label .. "=" .. Files.join(root, label))
	end
	local status = pairedRun(Cli.parse(arguments, { "out", "rounds", "summary" }), function(argv, options): Run.Result
		local tree = assert(options and options.cwd)
		local label = if tree == Files.join(root, "base") then "base" else "cand"
		local round = counts[label] + 1
		local output = ""
		if argv[3] == "bench/paired_scene.luau" then
			table.insert(calls, label .. ":" .. argv[4])
			local row = Json.object()
			Json.set(row, "scene", argv[4])
			Json.set(row, "status", "ok")
			local slower = label == "cand"
				and (mode == "fail" or (mode == "continue" and round <= 3) or (mode == "flaky" and round <= 6))
			Json.set(row, "p50", if slower then 2 else 1)
			Json.set(row, "p95", if slower then 4 else 2)
			local retained = label == "cand" and (mode == "memory" or (mode == "memory-continue" and round <= 3))
			Json.set(row, "memory", memoryFixture(if retained then 2000 else 1000, if retained then 1000 else 0))
			if mode == "memory-invalid" and label == "cand" and round == 3 then
				Json.set(row, "memory", nil)
			end
			if mode == "invalid" and label == "cand" and round == 3 then
				Json.set(row, "scene", "unselected-scene")
			end
			output = "@@" .. Json.encode(row)
		else
			table.insert(calls, label .. ":bench")
			counts[label] = round
			table.insert(arms, label)
			local document = requiredBench(round, label).document
			if mode == "calibration" then
				Json.set(document, "status", "FAIL")
				Json.set(document, "proofStatus", "unstable-cpu-rate")
				Json.set(document, "failureKind", "calibration")
				Json.set(document, "expectedMeasurements", 1)
				Json.set(document, "yardstickMedianDriftPct", 30)
			end
			Files.write(Files.join(tree, "artifacts/bench.json"), Json.encode(document))
		end
		local code = if mode == "calibration" and output == "" then 2 else 0
		return { ok = code == 0, code = code, stdout = output, stderr = "", timedOut = false }
	end)
	local rounds = if mode == "continue"
			or mode == "fail"
			or mode == "flaky"
			or mode == "manual"
			or mode == "memory"
			or mode == "memory-continue"
		then 6
		else 3
	if mode == "calibration" then
		Verify.expect(status):toBe(75)
		Verify.expect(#arms):toBe(1)
		return
	end
	local entries = pairedEntries(Files.lines(Files.read(Files.join(out, "scenes.jsonl"))))
	local six = "base,cand,cand,base,base,cand,cand,base,base,cand,cand,base"
	local three = "base,cand,cand,base,base,cand"
	local confirmation = if mode == "fail" or mode == "memory" then six elseif mode == "flaky" then three else nil
	local expected = if rounds == 6 then six else three
	local expectedCalls: { string } = {}
	local runs: { string } = { if rounds == 6 then six else three }
	if confirmation then
		table.insert(runs, confirmation)
	end
	for index, run in runs do
		local order = string.split(run, ",")
		for round = 1, #order // 2 do
			for _, scene in Paired.SCENES do
				for position = 1, 2 do
					table.insert(expectedCalls, order[(round - 1) * 2 + position] .. ":" .. scene)
				end
			end
			if index == 1 then
				for position = 1, 2 do
					table.insert(expectedCalls, order[(round - 1) * 2 + position] .. ":bench")
				end
			end
		end
	end
	local summaryCount = 0
	local summaryText = ""
	if Files.isFile(summary) then
		summaryText = Files.read(summary)
		for _ in string.gmatch(summaryText, "### Paired performance:") do
			summaryCount += 1
		end
	end
	local invalid = mode == "invalid" or mode == "memory-invalid"
	local failed = mode == "fail" or mode == "memory"
	local final = if failed or mode == "flaky" then "FAIL" else "PASS"
	Verify.expect(status):toBe(if invalid then 2 elseif failed then 1 else 0)
	for _, label in { "base", "cand" } do
		local measured = Files.join(root, label, "pkg.lock.luau")
		Verify.expect(Files.read(measured)):toBe(Files.read(Files.absolute("pkg.lock.luau")))
		Verify.expect(Files.isFile(Files.join(root, label, Packages.verify("."), "LICENSE"))):toBe(true)
	end
	Verify.expect(summaryCount):toBe(
		if mode == "manual" or invalid
			then 0
			elseif failed then 4
			elseif mode == "flaky" then 3
			elseif rounds == 6 then 2
			else 1
	)
	Verify.expect(table.concat(arms, ",")):toBe(expected)
	Verify.expect(calls):toEqual(expectedCalls)
	if summaryCount > 0 then
		Verify.expect(string.find(summaryText, `{final} ({rounds} rounds, final)`, 1, true) ~= nil):toBe(true)
	end
	if summaryCount == 2 then
		Verify.expect(string.find(summaryText, "FAIL (3 rounds, provisional; continuing)", 1, true) ~= nil):toBe(true)
	end
	Verify.expect(#entries):toBe(rounds * 2 * #Paired.SCENES)
	Verify.expect(#benchesFor(out, "base") + #benchesFor(out, "cand")):toBe(rounds * 2)
end

local function shardedConfirmationFixture(test: Verify.Context): ()
	local root = Files.temporaryDirectory("facet-paired-shard-")
	test:defer(function()
		Files.remove(root)
	end)
	local out = Files.join(root, "out")
	local counts: { [string]: number } = { base = 0, cand = 0 }
	local arguments = { "perf", "paired", "run", "--out", out, "--rounds", "6", "--shard", "1/3", "--gate" }
	for _, label in { "base", "cand" } do
		table.insert(arguments, label .. "=" .. Files.join(root, label))
	end
	local status = pairedRun(Cli.parse(arguments, { "out", "rounds", "shard" }), function(argv, options): Run.Result
		local tree = assert(options and options.cwd)
		local label = if tree == Files.join(root, "base") then "base" else "cand"
		local output = ""
		if argv[3] == "bench/paired_scene.luau" then
			local row = Json.object()
			Json.set(row, "scene", argv[4])
			Json.set(row, "status", "ok")
			Json.set(row, "p50", 1)
			Json.set(row, "p95", 2)
			local retained = label == "cand"
			Json.set(row, "memory", memoryFixture(if retained then 2000 else 1000, if retained then 1000 else 0))
			output = "@@" .. Json.encode(row)
		else
			counts[label] += 1
			Files.write(
				Files.join(tree, "artifacts/bench.json"),
				Json.encode(requiredBench(counts[label], label).document)
			)
		end
		return { ok = true, code = 0, stdout = output, stderr = "", timedOut = false }
	end)
	Verify.expect(status):toBe(1)
	local confirmed: { [string]: true } = {}
	for _, entry in pairedEntries(Files.lines(Files.read(Files.join(out .. "-confirm", "scenes.jsonl")))) do
		local row = Json.asObject(Json.field(entry, "row"))
		local scene = if row then Json.field(row, "scene") else nil
		if type(scene) == "string" then
			confirmed[scene] = true
		end
	end
	local share = Paired.shard(1, 3)
	for _, scene in Paired.SCENES do
		Verify.expect(`{scene} {confirmed[scene] == true}`):toBe(`{scene} {table.find(share, scene) ~= nil}`)
	end
	Verify.expect(counts.base):toBe(6)
	Verify.expect(counts.cand):toBe(6)
end

local REGISTRATIONS: { [string]: (Verify.Harness, string) -> () } = {}

return {
	REGISTRATIONS = REGISTRATIONS,
	pairedRunFixture = pairedRunFixture,
	shardedConfirmationFixture = shardedConfirmationFixture,
}
