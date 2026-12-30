--!strict
local Cli = require("../lib/cli")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Microprofiler = require("../lib/microprofiler")
local Packages = require("../lib/packages")
local Paired = require("../lib/perf_paired")
local Run = require("../lib/run")
local Reports = require("./perf_reports")

local USAGE = Reports.USAGE
local AGGREGATE_USAGE = Reports.AGGREGATE_USAGE
local toolEnvironment = Reports.toolEnvironment
local rokitDirectories = Reports.rokitDirectories
local append = Reports.append
local loadAverage = Reports.loadAverage
local samePath = Reports.samePath
local benchmarkCommand = Reports.benchmarkCommand
local scenesOf = Reports.scenesOf
local benchesFor = Reports.benchesFor

local lastFlagged: { string } = {}

local function sceneEntries(out: string, scenes: string?): { Json.Object }
	local entries: { Json.Object } = {}
	local path = Files.join(out, "scenes.jsonl")
	if scenes == "none" and not Files.isFile(path) then
		return entries
	end
	for _, line in Files.lines(Files.read(path)) do
		if string.find(line, "%S") ~= nil then
			table.insert(entries, Json.asObject(Json.decode(line)) or Json.object())
		end
	end
	return entries
end

local function pairedReport(invocation: Cli.Invocation, canContinue: boolean?): number
	local out, first, second = invocation.positional[3], invocation.positional[4], invocation.positional[5]
	local rounds = tonumber(Cli.flag(invocation, "rounds") or "")
	if
		out == nil
		or first == nil
		or second == nil
		or first == second
		or rounds == nil
		or rounds < 1
		or rounds == math.huge
		or rounds % 1 ~= 0
	then
		print(USAGE)
		return 2
	end
	local valid, loaded = pcall(function()
		local entries = sceneEntries(out, Cli.flag(invocation, "scenes"))
		return { entries = entries, first = benchesFor(out, first), second = benchesFor(out, second) }
	end)
	if not valid then
		print("paired report: evidence is unreadable: " .. tostring(loaded))
		return 2
	end
	local sceneList = scenesOf(Cli.flag(invocation, "scenes"))
	local scope: Paired.Scope =
		{ rounds = rounds, scenes = sceneList, bench = not Cli.switch(invocation, "skip-bench") }
	local errors = Paired.validate(scope, loaded.entries, loaded.first, loaded.second, first, second)
	print(
		`paired scope: {rounds} rounds, {#sceneList} scenes; microbenchmarks {if scope.bench
			then "required"
			else "unselected"}`
	)
	if #errors > 0 then
		for _, detail in errors do
			print("paired report: invalid evidence: " .. detail)
		end
		return 2
	end
	local entries = loaded.entries
	local lines = Paired.sceneTable(entries, first, second)
	for _, line in Paired.benchTables(loaded.first, loaded.second, first, second) do
		table.insert(lines, line)
	end
	local slower: { string } = {}
	for _, line in lines do
		if string.find(line, second .. " slower (", 1, true) then
			table.insert(slower, (string.match(line, "^| ([^|]+) |") or line))
		end
	end
	local summary = Paired.summary(lines, first, second)
	local memoryLines, memoryFlags = Paired.memoryTable(entries, first, second)
	if #memoryFlags > 0 then
		summary[1] = "### Paired performance: FAIL"
	end
	table.insert(summary, "")
	table.insert(
		summary,
		`Retained Luau heap: {if #memoryFlags == 0 then "PASS" else "FAIL"}. Growth must exceed 5% and 64 KiB in the median and every paired round, for mounted or teardown retention.`
	)
	for _, flag in memoryFlags do
		table.insert(summary, "- " .. flag)
	end
	table.move(memoryLines, 1, #memoryLines, #lines + 1, lines)
	table.move(memoryFlags, 1, #memoryFlags, #slower + 1, slower)
	summary[1] ..= ` ({rounds} rounds{if canContinue == true
			and Cli.switch(invocation, "gate")
			and #slower > 0
		then ", provisional; continuing"
		elseif canContinue ~= nil then ", final"
		else ""})`
	for _, line in summary do
		print(line)
	end
	print("")
	for _, line in lines do
		print(line)
	end
	local target = Cli.flag(invocation, "summary")
	if target ~= nil then
		local page = table.clone(summary)
		table.insert(page, "")
		table.insert(page, "<details><summary>Full paired tables</summary>")
		table.insert(page, "")
		table.move(lines, 1, #lines, #page + 1, page)
		table.insert(page, "")
		table.insert(page, "</details>")
		table.insert(page, "")
		local existing = if Files.isFile(target) then Files.read(target) else ""
		Files.write(target, existing .. table.concat(page, "\n") .. "\n")
	end
	lastFlagged = slower
	if Cli.switch(invocation, "gate") and #slower > 0 then
		print(("paired gate: FAIL - %s regresses in %s"):format(second, table.concat(slower, ", ")))
		return 1
	end
	return 0
end

local function shardOf(value: string): (number?, number?)
	local position, total = string.match(value, "^(%d+)/(%d+)$")
	local index, count = tonumber(position), tonumber(total)
	if index == nil or count == nil or index < 1 or index > count then
		return nil, nil
	end
	return index, count
end

local pairedRun: (invocation: Cli.Invocation, capture: typeof(Run.capture)?) -> number

function pairedRun(invocation: Cli.Invocation, capture: typeof(Run.capture)?): number
	local out = Cli.flag(invocation, "out")
	local trees: { { label: string, tree: string } } = {}
	for index = 3, #invocation.positional do
		local pair = invocation.positional[index]
		local label, tree = string.match(pair, "^([^=]*)=(.*)$")
		table.insert(trees, { label = label or pair, tree = Files.absolute(tree or "") })
	end
	local rounds = tonumber(Cli.flag(invocation, "rounds") or "5")
	if out == nil or #trees < 2 or rounds == nil or rounds < 1 or rounds == math.huge or rounds % 1 ~= 0 then
		print(USAGE)
		return 2
	end
	local shard = Cli.flag(invocation, "shard")
	local shardIndex: number? = nil
	local shardCount: number? = nil
	if shard ~= nil then
		shardIndex, shardCount = shardOf(shard)
		if shardIndex == nil or shardCount == nil then
			print("paired run: --shard needs index/count with 1 <= index <= count")
			return 2
		end
		if Cli.flag(invocation, "scenes") ~= nil or Cli.switch(invocation, "skip-bench") then
			print("paired run: --shard chooses the scenes and the bench; omit --scenes and --skip-bench")
			return 2
		end
		invocation.flags.scenes = table.concat(Paired.shard(shardIndex :: number, shardCount :: number), ",")
	end
	local selected = Cli.flag(invocation, "scenes")
	local sceneList = scenesOf(selected)
	local skipBench = Cli.switch(invocation, "skip-bench")
	local gate = Cli.switch(invocation, "gate")
	local partial = shard == nil and not Cli.switch(invocation, "confirmation") and (selected ~= nil or skipBench)
	if gate and (#trees ~= 2 or trees[1].label == trees[2].label or rounds ~= 6 or partial) then
		print("paired run: --gate requires two distinct arms, --rounds 6, and every scene and the bench or one --shard")
		return 2
	end
	local execute = capture or Run.capture
	local environment = toolEnvironment(rokitDirectories(), false)
	environment.FACET_PAIRED_ARM = "1"
	local ownTools = Cli.switch(invocation, "own-tools")
	local benchCommand = benchmarkCommand(shard, Cli.flag(invocation, "bench-cases"), ownTools)
	local log = Files.join(out, "log.txt")
	local rows = Files.join(out, "scenes.jsonl")
	if Files.isDirectory(out) and #Files.list(out) > 0 then
		print("paired run: output directory must be empty")
		return 2
	end
	Files.makeDirectory(out)
	for _, entry in trees do
		for _, path in { "bench/paired_scene.luau", "bench/paired_workload.luau" } do
			local source = Files.absolute(path)
			local target = Files.join(entry.tree, path)
			if not samePath(target, source) then
				Files.write(target, Files.read(source))
			end
		end
		for _, path in { "pkg.luau", "pkg.lock.luau", ".luaurc" } do
			local source = Files.absolute(path)
			local target = Files.join(entry.tree, path)
			if not samePath(target, source) then
				Files.write(target, Files.read(source))
			end
		end
		local installed = Packages.verify(".")
		local verify = Files.absolute(installed)
		local measured = Files.join(entry.tree, installed)
		if not samePath(measured, verify) then
			Files.remove(measured)
			Files.copyTree(verify, measured)
		end
	end
	for round = 1, rounds do
		append(log, ("round %d start %s load %s\n"):format(round, os.date("%H:%M:%S"), loadAverage()))
		for _, scene in sceneList do
			for position = 1, #trees do
				local entry = trees[Paired.armIndex(round, position, #trees)]
				local result = execute(
					{ Run.lute(), "run", "bench/paired_scene.luau", scene },
					{ cwd = entry.tree, env = environment }
				)
				local row = Paired.sceneRow(result.stdout)
				if row == nil then
					local crashed = Json.object()
					Json.set(crashed, "scene", scene)
					Json.set(crashed, "status", "crashed")
					row = crashed
				end
				local record = Json.object()
				Json.set(record, "label", entry.label)
				Json.set(record, "round", round)
				Json.set(record, "row", row)
				append(rows, Json.encode(record) .. "\n")
				if not result.ok or Json.field(row, "status") ~= "ok" then
					print(`paired run: {entry.label} scene {scene} failed or was unavailable`)
					return 2
				end
			end
		end
		if not skipBench then
			for position = 1, #trees do
				local entry = trees[Paired.armIndex(round, position, #trees)]
				append(log, ("round %d %s bench start %s\n"):format(round, entry.label, os.date("%H:%M:%S")))
				local artifact = Files.join(entry.tree, "artifacts", "bench.json")
				if Files.isFile(artifact) then
					Files.remove(artifact)
				end
				local bench = execute(benchCommand, { cwd = entry.tree, env = environment })
				Files.write(
					Files.join(out, ("bench-%s-%d.log"):format(entry.label, round)),
					bench.stdout .. bench.stderr
				)
				local document: unknown = nil
				if Files.isFile(artifact) then
					local bytes = Files.read(artifact)
					Files.write(Files.join(out, ("bench-%s-%d.json"):format(entry.label, round)), bytes)
					local valid, decoded = pcall(Json.decode, bytes)
					if valid then
						document = decoded
					end
				end
				local errors, calibration = Paired.benchOutcome(bench.code, document)
				if #errors > 0 then
					for _, detail in errors do
						print(`paired run: {entry.label} round {round}: {detail}`)
					end
					return if calibration then 75 else 2
				end
				append(log, ("round %d %s bench end %s\n"):format(round, entry.label, os.date("%H:%M:%S")))
			end
		end
		append(log, ("round %d end %s\n"):format(round, os.date("%H:%M:%S")))
		if gate and (round == 3 or round == rounds) then
			local report = table.clone(invocation)
			report.positional = { "paired", "report", out, trees[1].label, trees[2].label }
			report.flags = table.clone(invocation.flags)
			report.flags.rounds = tostring(round)
			local status = pairedReport(report, round < rounds)
			if status == 1 and round == rounds and not Cli.switch(invocation, "confirmation") then
				local flagged = table.clone(lastFlagged)
				append(log, `Confirming {table.concat(flagged, ", ")} with a fresh run of those cases.\n`)
				print(`paired run: confirming {table.concat(flagged, ", ")} with a fresh run of those cases`)
				local again = table.clone(invocation)
				again.flags = {}
				for name, value in invocation.flags do
					if name ~= "scenes" and name ~= "shard" and name ~= "bench-cases" and name ~= "skip-bench" then
						again.flags[name] = value
					end
				end
				local named: { [string]: true } = {}
				local cases: { string } = {}
				for _, name in flagged do
					local scene = string.match(name, "^(%S+) %(") or name
					if table.find(Paired.SCENES, scene) then
						named[scene] = true
					else
						table.insert(cases, name)
					end
				end
				local scenes: { string } = {}
				for _, scene in Paired.SCENES do
					if named[scene] then
						table.insert(scenes, scene)
					end
				end
				again.flags.scenes = if #scenes > 0 then table.concat(scenes, ",") else "none"
				if #cases > 0 then
					again.flags["bench-cases"] = table.concat(cases, ",")
				else
					again.flags["skip-bench"] = true
				end
				again.flags.out = out .. "-confirm"
				again.flags.confirmation = true
				local confirmed = pairedRun(again, capture)
				if confirmed ~= 1 then
					append(log, if confirmed == 0 then "DONE after confirmation\n" else `GATE FAILED {confirmed}\n`)
					return confirmed
				end
				local repeated: { string } = {}
				for _, name in lastFlagged do
					if table.find(flagged, name) then
						table.insert(repeated, name)
					end
				end
				if #repeated == 0 then
					print("paired gate: PASS - no slowdown repeated in the confirmation run")
					append(log, "DONE after confirmation\n")
					return 0
				end
				print(`paired gate: FAIL - {trees[2].label} regresses in {table.concat(repeated, ", ")} in both runs`)
				append(log, "GATE FAILED 1\n")
				return 1
			end
			if status ~= 1 or round == rounds then
				append(log, if status == 0 then "DONE\n" else `GATE FAILED {status}\n`)
				return status
			end
			append(
				log,
				"Statistical slowdown after three rounds; retaining every measurement and continuing through six.\n"
			)
		end
	end
	append(log, "DONE\n")
	return 0
end

local function aggregate(invocation: Cli.Invocation): number
	local paths: { string } = {}
	for index = 2, #invocation.positional do
		table.insert(paths, invocation.positional[index])
	end
	if #paths == 0 then
		print(AGGREGATE_USAGE)
		return 1
	end
	local options: Microprofiler.Options = {
		all = Cli.switch(invocation, "all"),
		layout = Cli.switch(invocation, "layout"),
	}
	for _, path in paths do
		local ok, lines = pcall(function(): { string }
			local body = Microprofiler.load(path, Files.read(path))
			return Microprofiler.render(path, Microprofiler.parse(body), options)
		end)
		if not ok then
			print(tostring(lines))
			return 1
		end
		for _, line in lines :: { string } do
			print(line)
		end
	end
	return 0
end

return {
	aggregate = aggregate,
	pairedReport = pairedReport,
	pairedRun = pairedRun,
	sceneEntries = sceneEntries,
	shardOf = shardOf,
}
