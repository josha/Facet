--!strict
local Lute = require("@verify/src/lute")
local Verify = require("@verify/src/core")
local Gate = require("@verify/src/gate")
local Files = require("../facet/lib/files")
local Run = require("../facet/lib/run")
local gate = require("../facet/lib/gate")

local harness = Verify.createHarness({ source = "facet-verify-integration", now = os.clock })
local directory = `artifacts/verify/integration-{os.time()}-{math.random(1, 1e9)}`
assert(not Files.isDirectory(directory), "the integration scratch directory already exists: " .. directory)
Files.makeDirectory(directory)
local VERIFY = "@verify/src"
local LUTE = Run.lute()

local function source(name: string, text: string): string
	Files.write(`{directory}/{name}.luau`, text)
	return `{directory}/{name}.luau`
end

local function worker(name: string, body: string): string
	local path = `{directory}/{name}-worker.luau`
	Files.write(
		path,
		table.concat({
			'local fs = require("@std/fs")',
			'local process = require("@std/process")',
			`local Lute = require("{VERIFY}/lute")`,
			`local Verify = require("{VERIFY}/core")`,
			"local batch = Lute.decodeBatch(fs.readFileToString(process.args[2]))",
			"local output = process.args[3]",
			"local harness = Verify.createHarness({ now = os.clock, source = batch.units[1].locator, prefixIds = false })",
			'harness:case("ok", { id = "ok", run = function() end })',
			'local report = harness:run({ executor = "fixture", environment = { runtime = "lute" }, capabilities = { "local-luau" } })',
			body,
		}, "\n")
	)
	return path
end

local function tests(id: string, locators: { string }, cases: { string }?, custom: string?): gate.Entry
	return {
		id = id,
		tier = "fast",
		why = "an integration fixture",
		producer = {
			id = id,
			kind = "tests",
			worker = custom or "tests/worker.luau",
			locators = locators,
			cases = cases,
			isolate = true,
			workers = 4,
			deadlineSeconds = 60,
		},
	}
end

local function exiting(code: number): { string }
	local path = source(`exit-{code}`, `local process = require("@std/process")\nprocess.exit({code})`)
	return { LUTE, "run", path }
end

local function command(id: string, code: number, environment: string?, tier: string?): gate.Entry
	return {
		id = id,
		tier = tier or "fast",
		why = "an integration fixture",
		environment = environment,
		producer = { id = id, kind = "command", argv = exiting(code) },
	}
end

local function descendant(name: string, marker: string): string
	local child = source(
		`{name}-child`,
		table.concat({
			'local fs = require("@std/fs")',
			'local task = require("@std/task")',
			"task.wait(3)",
			`fs.writeStringToFile("{marker}", "survived")`,
		}, "\n")
	)
	return table.concat({
		'local process = require("@std/process")',
		'local task = require("@std/task")',
		`task.spawn(function() process.run(\{ "{LUTE}", "run", "{child}" }) end)`,
		"task.wait(30)",
	}, "\n")
end

local function reporter(id: string, mode: string, expectation: Gate.ReportExpectation?): gate.Entry
	local path = `{directory}/reporter.luau`
	Files.write(
		path,
		table.concat({
			'local fs = require("@std/fs")',
			'local process = require("@std/process")',
			`local Lute = require("{VERIFY}/lute")`,
			`local Verify = require("{VERIFY}/core")`,
			"local mode, path, run = process.args[2], process.args[3], process.args[4]",
			'local harness = Verify.createHarness({ now = os.clock, source = "reporter", prefixIds = false })',
			'harness:case("one", { id = "one", requires = if mode == "unsupported" then { "native-hook" } else nil, run = function(context) context:expect(mode ~= "failing"):toBe(true) end })',
			'local report = harness:run({ executor = "fixture", environment = { runtime = "lute" } })',
			'if mode == "empty" then fs.writeStringToFile(path, "")',
			'elseif mode == "malformed" then fs.writeStringToFile(path, "{ not json")',
			'elseif mode == "stale" then Lute.gate.writeReport(path, "another-run", report)',
			'elseif mode ~= "missing" then Lute.gate.writeReport(path, run, report) end',
			'process.exit(if mode == "contradicts" then 1 else 0)',
		}, "\n")
	)
	return {
		id = id,
		tier = "fast",
		why = "an integration fixture",
		producer = {
			id = id,
			kind = "command",
			argv = { LUTE, "run", path, mode, "{report}", "{run}" },
			report = expectation or { minimum = 1 },
		},
	}
end

local function widen<T>(list: { T }): { unknown }
	local out: { unknown } = {}
	for _, item in list do
		table.insert(out, item)
	end
	return out
end

local sequence = 0

local function runGate(
	entries: { gate.Entry },
	options: { referenceHost: boolean?, tier: string?, rerun: string? }?
): Gate.Outcome
	sequence += 1
	local settings: { referenceHost: boolean?, tier: string?, rerun: string? } = options or {}
	local definition = Gate.define(gate.define(entries, settings.referenceHost == true, `fixture-{sequence}`))
	local tiers = gate.tiers[settings.tier or "release"]
	local chosen: Gate.Selection? = if #tiers > 0 then { tiers = tiers } else nil
	local rerun = settings.rerun
	if rerun then
		local rerunSelection: Gate.Selection = if #tiers > 0
			then { ids = { rerun }, tiers = tiers }
			else { ids = { rerun } }
		chosen = rerunSelection
	end
	return Lute.gate.run(definition, { directory = `{directory}/gate`, selection = chosen })
end

local function completeTier(outcome: Gate.Outcome): boolean
	return #outcome.scope.ids == 0 and #outcome.scope.notSelected == #outcome.scope.skippedByTier
end

local function record(outcome: Gate.Outcome, id: string): Gate.Record
	for _, entry in outcome.producers do
		if entry.id == id then
			return entry
		end
	end
	error("no producer record: " .. id)
end

local function status(outcome: Gate.Outcome, id: string): string
	return record(outcome, id).status
end

local function case(outcome: Gate.Outcome, id: string): Verify.CaseResult
	for _, result in outcome.execution.report.results do
		if result.id == id then
			return result
		end
	end
	error("no case result: " .. id)
end

return {
	LUTE = LUTE,
	case = case,
	command = command,
	completeTier = completeTier,
	descendant = descendant,
	directory = directory,
	harness = harness,
	record = record,
	reporter = reporter,
	runGate = runGate,
	source = source,
	status = status,
	tests = tests,
	widen = widen,
	worker = worker,
}
