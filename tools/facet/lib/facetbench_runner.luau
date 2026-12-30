--!strict
local task = require("@std/task")
local Eval = require("@verify/src/agent-eval")
local Judge = require("../../../eval/judge")
local Files = require("./files")
local Json = require("./json")
local FacetbenchHost = require("./facetbench_host")
local FacetbenchPair = require("./facetbench_pair")
export type RunOptions = FacetbenchHost.RunOptions
export type JudgeRunOptions = FacetbenchHost.JudgeRunOptions

local resolveBinary = FacetbenchHost.resolveBinary
local runPair = FacetbenchPair.runPair

local function runJudge(options: JudgeRunOptions): number
	local loader = Eval.lute.loader()
	local suitePath = Files.absolute(options.suitePath)
	local suite = Eval.decodeSuite(Json.decode(Files.read(suitePath)), suitePath, loader)
	local evidence = Files.absolute(options.evidence or suite.evidence or "artifacts/facetbench/run")
	local services = Eval.lute.services()
	local allResults = Eval.load(evidence, services.files, Eval.lute.decode)
	local results: { Eval.RunResult } = {}
	for _, entry in allResults do
		if options.agentId == nil or entry.agent == options.agentId then
			table.insert(results, entry)
		end
	end
	assert(#results >= 2, "facetbench judge: need at least two arm results in " .. evidence)

	local model = options.model
		or (if options.adapter ~= nil then Judge.DEFAULT_MODELS[options.adapter] else nil)
		or Json.stringField(suite.judge, "model")
		or Judge.DEFAULT_CONFIGURATION.model
	local adapter: Judge.Adapter = options.adapter or Judge.inferAdapter(model)
	local effort = options.effort or "medium"
	local neutralDir = options.neutralDir or Files.temporaryDirectory("facetbench-judge-")
	if string.sub(neutralDir, 1, 5) == "/var/" and Files.isDirectory("/private/var") then
		neutralDir = "/private" .. neutralDir
	elseif string.sub(neutralDir, 1, 5) == "/tmp/" and Files.isDirectory("/private/tmp") then
		neutralDir = "/private" .. neutralDir
	end
	if Files.exists(neutralDir) then
		Files.remove(neutralDir)
	end

	local command: { string }? = nil
	if adapter == "agy" then
		command = { resolveBinary("agy") }
	elseif adapter == "claude-code" then
		command = { resolveBinary("claude") }
	end

	local transport = Judge.transport({
		execute = services.execute,
		files = services.files,
		directory = neutralDir,
		deadlineSeconds = options.deadlineSeconds or 300,
	}, {
		adapter = adapter,
		model = model,
		effort = effort,
		command = command,
	})
	local rubric = Eval.judge.decodeRubric(Json.field(suite.judge, "rubric"), "suite.judge.rubric")
	local seed = Json.numberField(suite.judge, "seed") or 20261014
	local parallelism = options.parallelism or 5
	local transportName = ("%s:%s:%s"):format(adapter, model, effort)

	local judgments = Eval.judge.run({
		suite = suite,
		results = results,
		transport = transport,
		transportName = transportName,
		files = services.files,
		hash = services.hash,
		encode = Eval.lute.encode,
		decode = Eval.lute.decode,
		evidence = evidence,
		seed = seed,
		rubric = rubric,
		resume = options.resume,
		parallelism = parallelism,
		spawn = function(body: () -> ())
			task.spawn(body)
		end,
		wait = function(seconds: number)
			task.wait(seconds)
		end,
		log = print,
	})

	local judged, failed = 0, 0
	for _, item in judgments do
		if item.status == "judged" then
			judged += 1
		elseif item.status == "failed" then
			failed += 1
		end
	end
	print(
		("facetbench judge: %d judged, %d failed (transport=%s, parallelism=%d)"):format(
			judged,
			failed,
			transportName,
			parallelism
		)
	)
	return if failed == 0 then 0 else 1
end

return table.freeze({
	resolveBinary = resolveBinary,
	runPair = runPair,
	runJudge = runJudge,
})
