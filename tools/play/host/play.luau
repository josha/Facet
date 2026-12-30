--!strict
local fs = require("@std/fs")
local process = require("@std/process")
local Core = require("@verify/src/core")
local Lute = require("@verify/src/lute")
local Options = require("./play_options")
local SessionPart = require("./play_session")
export type CaseBody = Options.CaseBody
export type Case = Options.Case
export type Session = Options.Session
export type Scenario = Options.Scenario
export type HostOptions = Options.HostOptions
export type DevicePerf = Options.DevicePerf
export type Host = Options.Host

local absolute = Options.absolute
local directoryOf = Options.directoryOf
local arguments = Options.arguments
local open = SessionPart.open

local function number(value: unknown, ...: string): number?
	local cursor = value
	for _, key in { ... } do
		if type(cursor) ~= "table" then
			return nil
		end
		cursor = (cursor :: { [string]: unknown })[key]
	end
	return if type(cursor) == "number" then cursor else nil
end

local function perfScores(perf: { [string]: DevicePerf }, scores: { [string]: number })
	for device, record in perf do
		local function put(name: string, value: number?)
			if value ~= nil then
				scores[("perf.%s.%s"):format(device, name)] = value
			end
		end
		put("mountSeconds", if record.mount and record.mount.timedOut == true then nil else record.mountSeconds)
		put("mountTimedOut", if record.mount and record.mount.timedOut == true then 1 else 0)
		put("idleFrameP50Ms", number(record.idle, "frames", "p50"))
		put("idleFrameP95Ms", number(record.idle, "frames", "p95"))
		for _, metric in { "frames", "p50", "p95" } do
			put("idle." .. metric, number(record.idle, "frames", metric))
		end
		put("baseGuiObjects", number(record.idle, "census", "gui"))
		put("baseComponents", number(record.idle, "census", "components"))
		put("baseInstances", number(record.idle, "census", "instances"))
		put("returned", if record.returned then 1 else 0)
		if record.returned then
			local finalMetrics: { [string]: string } = { finalHeapKb = "luaHeapKb", finalGuiMb = "guiMb" }
			for metric, property in finalMetrics do
				local value = number(record.final, "memory", property)
				if value ~= nil and value > 0 and value < math.huge then
					put(metric, value)
				end
			end
		end
		local returnMetrics: { [string]: string } = { heapReturnRatio = "luaHeapKb", guiReturnRatio = "guiMb" }
		for metric, property in returnMetrics do
			local before, after = number(record.idle, "memory", property), number(record.final, "memory", property)
			if before ~= nil and after ~= nil and before > 0 then
				put(metric, after / before)
			end
		end
		local peakGui, peakComponents, p50Sum, p50Count, p95Max = nil :: number?, nil :: number?, 0, 0, nil :: number?
		for name, screen in record.screens do
			for _, metric in { "frames", "p50", "p95" } do
				put(name .. "." .. metric, number(screen, "frames", metric))
			end
			local gui, components = number(screen, "census", "gui"), number(screen, "census", "components")
			local p50, p95 = number(screen, "frames", "p50"), number(screen, "frames", "p95")
			if gui ~= nil then
				peakGui = math.max(peakGui or 0, gui)
			end
			if components ~= nil then
				peakComponents = math.max(peakComponents or 0, components)
			end
			if p50 ~= nil then
				p50Sum += p50
				p50Count += 1
			end
			if p95 ~= nil then
				p95Max = math.max(p95Max or 0, p95)
			end
		end
		put("peakGuiObjects", peakGui)
		put("peakComponents", peakComponents)
		put("activeFrameP50Ms", if p50Count > 0 then p50Sum / p50Count else nil)
		put("activeFrameP95Ms", p95Max)
		local function delta(...: string): number?
			local before, after = number(record.idle, ...), number(record.final, ...)
			return if before ~= nil and after ~= nil then after - before else nil
		end
		put("heapDeltaKb", delta("memory", "luaHeapKb"))
		put("instanceDelta", delta("memory", "instances"))
		put("guiMbDelta", delta("memory", "guiMb"))
		put("guiObjectDelta", delta("census", "gui"))
	end
end

local function validateResults(expected: { [string]: boolean }, report: Core.Report)
	assert(next(expected) ~= nil, "harness error: no device play cases were selected")
	local seen: { [string]: boolean } = {}
	for _, result in report.results do
		if result.id == "workspace/builds" then
			continue
		end
		assert(expected[result.id], "harness error: unexpected play case " .. result.id)
		assert(not seen[result.id], "harness error: repeated play result " .. result.id)
		seen[result.id] = true
		for _, failure in result.failures do
			assert(string.find(failure.message, "harness error:", 1, true) == nil, failure.message)
		end
	end
	for id in expected do
		assert(seen[id], "harness error: no recorded result for " .. id)
	end
end

local function main(scenario: Scenario, entrySource: string, universal: Scenario?)
	local args = arguments()
	if args.scores ~= nil and fs.exists(args.scores) then
		fs.remove(args.scores)
	end
	local tiers: { [string]: string } = { ["workspace/builds"] = args.tier }
	if universal ~= nil and args.tier == "universal" then
		scenario = universal
	end
	local taskDirectory = absolute(directoryOf(entrySource) .. "/..")
	local taskName = string.match(taskDirectory, "([^/]+)$") or "task"
	local host = open({
		workspace = args.workspace,
		basePlace = args.place,
		outputs = args.outputs,
		captures = args.captures,
		keep = args.keep,
	})

	local harness = Core.createHarness({ now = os.clock })
	local expected: { [string]: boolean } = {}
	harness:suite(taskName, function()
		harness:case("workspace/builds", {
			id = "workspace/builds",
			timeoutSeconds = 300,
			run = function(context: Core.Context)
				local ok, problem = host.build()
				if not ok then
					context:expect(false):toBeTrueWith(tostring(problem))
				end
			end,
		})
		for _, entry in scenario.sessions do
			if args.devices ~= nil and not (args.devices :: { [string]: boolean })[entry.device] then
				continue
			end
			for _, case in entry.cases do
				local id = entry.device .. "/" .. case.id
				assert(not expected[id], "harness error: duplicate play case " .. id)
				expected[id] = true
				tiers[id] = case.tier or "spec"
				harness:case(id, {
					id = id,
					timeoutSeconds = case.timeoutSeconds or 240,
					run = function(context: Core.Context)
						host.log("case: " .. id .. " started")
						local qa = host.enter(entry.device)
						local screen = case.screen
						if screen == nil then
							case.run(qa, context)
							return
						end
						local ok, problem = pcall(function(): boolean
							host.measure(entry.device, screen, function()
								case.run(qa, context)
							end)
							return true
						end)
						if
							not ok and not fs.exists(("%s/dumps/%s/%s.json"):format(args.outputs, entry.device, screen))
						then
							pcall(function()
								qa:capture(case.shot or screen)
								qa:dump(screen)
							end)
						end
						if not ok then
							error(problem, 0)
						end
					end,
				})
			end
		end
	end)

	local report = harness:run({
		executor = "play",
		environment = { task = taskName, workspace = args.workspace },
	})
	host.close()
	Lute.gate.writeReport(args.report, args.run, report)
	host.log(Core.format(report))
	fs.writeStringToFile(args.outputs .. "/play.log", table.concat(host.lines, "\n") .. "\n")
	validateResults(expected, report)
	for id in expected do
		local device = string.match(id, "^([^/]+)/") :: string
		assert(host.perf[device] ~= nil, "harness error: device setup did not complete for " .. device)
	end
	local passed, total = 0, 0
	local byDevice: { [string]: { passed: number, total: number } } = {}
	local byTier: { [string]: { passed: number, total: number } } = {}
	for _, result in report.results do
		total += 1
		local device = string.match(result.id, "^([^/]+)/") or "workspace"
		local tier = tiers[result.id]
		assert(tier ~= nil, "every play case must declare a tier")
		for _, key in { tier, tier .. "." .. device } do
			local count = byTier[key] or { passed = 0, total = 0 }
			byTier[key] = count
			count.total += 1
			count.passed += if result.status == "passed" then 1 else 0
		end
		local tally = byDevice[device] or { passed = 0, total = 0 }
		byDevice[device] = tally
		tally.total += 1
		if result.status == "passed" then
			passed += 1
			tally.passed += 1
		end
	end
	local kept, blank, missing, needsReview, unusable = 0, 0, 0, 0, 0
	for _, shot in host.shots do
		if shot.path ~= nil then
			kept += 1
		elseif shot.classification == "needs-review" then
			needsReview += 1
		elseif shot.classification == "unusable" then
			unusable += 1
			blank += if shot.blank then 1 else 0
		else
			missing += 1
		end
	end
	if args.scores ~= nil then
		local scores: { [string]: number } = {
			casesPassed = passed,
			casesTotal = total,
			caseFraction = if total > 0 then passed / total else 0,
			capturesKept = kept,
			capturesBlank = blank,
			capturesMissing = missing,
			capturesNeedsReview = needsReview,
			capturesUnusable = unusable,
		}
		for device, tally in byDevice do
			if device ~= "workspace" then
				scores["fraction." .. device] = if tally.total > 0 then tally.passed / tally.total else 0
			end
		end
		for tier, tally in byTier do
			scores[tier .. ".passed"] = tally.passed
			scores[tier .. ".total"] = tally.total
			scores[tier .. ".fraction"] = tally.passed / tally.total
		end
		perfScores(host.perf, scores)
		fs.writeStringToFile(args.scores :: string, Lute.encode(scores))
	end
	fs.writeStringToFile(args.outputs .. "/captures.json", Lute.encode(host.shots))
	fs.writeStringToFile(args.outputs .. "/perf.json", Lute.encode(host.perf))
	fs.writeStringToFile(args.outputs .. "/tiers.json", Lute.encode(tiers))
	fs.writeStringToFile(args.outputs .. "/play.log", table.concat(host.lines, "\n") .. "\n")
	if passed ~= total then
		process.exit(1)
	end
end

return {
	main = main,
	open = open,
	validateResults = validateResults,
	perfScores = perfScores,
}
