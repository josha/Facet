--!strict
local Gate = require("../lib/gate")
local Verify = require("@verify/src/core")
local Cli = require("../lib/cli")
local Paired = require("../lib/perf_paired")
local Inputs = require("../lib/perf_inputs")
local Run = require("../lib/run")
local Reports = require("./perf_reports")
local Pairs = require("./perf_pairs")
local Fixtures = require("./perf_fixtures")
local PairFixtures = require("./perf_pair_fixtures")
require("./perf_report_cases")
require("./perf_pair_cases")
require("./perf_ledger_cases")
export type SpecRow = Fixtures.SpecRow

local USAGE = Reports.USAGE
local budgets = Reports.budgets
local metrics = Reports.metrics
local memory = Reports.memory
local scenes = Reports.scenes
local footprint = Reports.footprint
local profile = Reports.profile
local place = Reports.place
local pairedReport = Pairs.pairedReport
local shardOf = Pairs.shardOf
local pairedRun = Pairs.pairedRun
local aggregate = Pairs.aggregate
local specTimings = Fixtures.specTimings
local REGISTRATIONS = PairFixtures.REGISTRATIONS

local ORDER = {
	"budgets",
	"metrics",
	"scenes",
	"place",
	"paired",
	"prove-retained-memory",
	"aggregate",
	"spec-timings",
	"footprint",
	"run",
	"affected",
	"publish",
}

local function registerAll(harness: Verify.Harness, prefix: string): ()
	harness:case(prefix .. "the memory gate rejects planted native and Compose leaks", {
		id = prefix .. "the memory gate rejects planted native and Compose leaks",
		run = function(test: Verify.Context): ()
			local PerfRun = require("../lib/perf_run")
			Verify.expect(PerfRun.proveMemoryGate()):toBe(0)
		end,
	})
	for _, name in ORDER do
		REGISTRATIONS[name](harness, prefix)
	end
end

local VALUES = { "out", "rounds", "scenes", "shard", "workspace", "devices", "tap", "summary" }

local KNOWN = {
	"selftest",
	"themes",
	"no-build",
	"out",
	"rounds",
	"scenes",
	"shard",
	"confirmation",
	"bench-cases",
	"skip-bench",
	"own-tools",
	"all",
	"layout",
	"workspace",
	"devices",
	"tap",
	"gate",
	"summary",
	"retained",
}

local function run(invocation: Cli.Invocation): number
	local subcommand = invocation.positional[1]
	if subcommand == nil or (REGISTRATIONS[subcommand] == nil and subcommand ~= "capture") then
		print(USAGE)
		return 2
	end
	local unknown = Cli.unknownFlags(invocation, KNOWN)
	if unknown ~= nil then
		print(("facet perf: unknown option %s\n\n%s"):format(unknown, USAGE))
		return 2
	end
	if subcommand == "capture" then
		return require("./perf_capture")(invocation)
	end
	if Cli.switch(invocation, "selftest") then
		return Gate.selftest("tools/commands", "tools/commands::perf::" .. subcommand .. "::")
	end
	if subcommand == "affected" then
		return Inputs.run(invocation.positional[2], Cli.switch(invocation, "retained"))
	elseif subcommand == "prove-retained-memory" then
		local argv = {
			Run.lute(),
			"run",
			"tools/engine/retained_memory_proof.luau",
			Cli.flag(invocation, "out") or "artifacts/perf-paired-retained-calibration",
		}
		local shard = Cli.flag(invocation, "shard")
		if shard ~= nil then
			local index, count = shardOf(shard)
			if index == nil or count == nil then
				print("prove-retained-memory: --shard needs index/count with 1 <= index <= count")
				return 2
			end
			table.insert(argv, table.concat(Paired.shard(index, count), ","))
		end
		return Run.inherit(argv).code
	end
	if
		subcommand == "run"
		or subcommand == "baseline"
		or subcommand == "prove-gate"
		or subcommand == "prove-memory-gate"
	then
		local PerfRun = require("../lib/perf_run")
		if subcommand == "run" then
			local timing = Run.env("FACET_PERF_TIMING")
			if timing ~= nil and timing ~= "true" and timing ~= "false" then
				print("perf: FACET_PERF_TIMING must be true or false")
				return 1
			end
			local code = PerfRun.run(invocation.positional[2] == "baseline", timing ~= "false")
			if invocation.positional[2] ~= "baseline" then
				print("perf budgets")
				local budgetCode = budgets()
				print("perf metrics")
				local metricsCode = metrics()
				if code == 1 or budgetCode == 1 or metricsCode == 1 then
					return 1
				end
				code = math.max(code, budgetCode, metricsCode)
			end
			return code
		elseif subcommand == "baseline" then
			return PerfRun.baselineScenes(table.move(invocation.positional, 2, #invocation.positional, 1, {}))
		elseif subcommand == "prove-memory-gate" then
			return PerfRun.proveMemoryGate()
		end
		return PerfRun.proveGate()
	end
	local ok, code = pcall(function(): number
		if subcommand == "budgets" then
			return budgets()
		elseif subcommand == "publish" then
			local positional = invocation.positional
			local directory, commit, date = positional[2], positional[3], positional[4]
			if directory == nil or commit == nil or date == nil or positional[5] == nil then
				print(USAGE)
				return 2
			end
			return require("../lib/perf_publish").run(
				directory,
				commit,
				date,
				table.move(positional, 5, #positional, 1, {})
			)
		elseif subcommand == "metrics" then
			return metrics()
		elseif subcommand == "memory" then
			return memory(invocation.positional[2])
		elseif subcommand == "footprint" then
			return footprint(invocation.positional[2])
		elseif subcommand == "profile" then
			return profile(invocation.positional[2], invocation.positional[3])
		elseif subcommand == "scenes" then
			if Cli.switch(invocation, "themes") then
				return scenes(true)
			end
			print("perf scenes")
			local code = scenes(false)
			print("perf scenes --themes")
			return math.max(code, scenes(true))
		elseif subcommand == "place" then
			return place(invocation)
		elseif subcommand == "paired" then
			local action = invocation.positional[2]
			if action == "run" then
				return pairedRun(invocation)
			elseif action == "report" then
				return pairedReport(invocation)
			end
			print(USAGE)
			return 2
		elseif subcommand == "aggregate" then
			return aggregate(invocation)
		end
		return specTimings(invocation)
	end)
	if not ok then
		print(("facet perf %s: FAIL - %s"):format(subcommand, tostring(code)))
		return if subcommand == "paired" then 2 else 1
	end
	return code :: number
end

local command: Cli.Command = {
	name = "perf",
	summary = "Check perf budgets, metrics, scenes and the place; run paired perf; read MicroProfiler dumps.",
	usage = USAGE,
	values = VALUES,
	register = registerAll,
	run = run,
}

return command
