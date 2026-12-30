--!strict
local fs = require("@std/fs")
local task = require("@std/task")
local Eval = require("@verify/src/agent-eval")
local Lute = require("@verify/src/lute")
local Submission = require("../../../eval/submission")
local Files = require("./files")
local Json = require("./json")
local Run = require("./run")
local FacetbenchHost = require("./facetbench_host")
type RunOptions = FacetbenchHost.RunOptions

local startAwakeHold = FacetbenchHost.startAwakeHold
local copyTree = FacetbenchHost.copyTree
local maximizeWindow = FacetbenchHost.maximizeWindow
local verifyStudioReady = FacetbenchHost.verifyStudioReady
local parseTranscript = FacetbenchHost.parseTranscript
local buildAuthorCommand = FacetbenchHost.buildAuthorCommand
local SINGLE_PASS_NOTE = FacetbenchHost.SINGLE_PASS_NOTE

local function runPair(options: RunOptions): number
	local loader = Eval.lute.loader()
	local suitePath = Files.absolute(options.suitePath)
	local rawSuite = Json.decode(Files.read(suitePath))
	local suite = Eval.decodeSuite(rawSuite, suitePath, loader)
	local singlePass = if options.singlePass ~= nil
		then options.singlePass
		else Json.field(rawSuite, "singlePass") == true
	local evidence = Files.absolute(options.evidence or suite.evidence or "artifacts/facetbench/run")
	Files.makeDirectory(evidence)

	local specs = Eval.plan(suite, loader, {
		agents = { options.agentId },
		arms = options.arms,
	})
	assert(#specs > 0, "facetbench run: no runs matched agent " .. options.agentId)

	local neutralWorkspaces = Files.temporaryDirectory("facetbench-workspaces-")
	local services = Eval.lute.services({ workspaces = neutralWorkspaces })
	local scopedScript = Files.absolute("tools/facet/scoped_studio_mcp.luau")
	local luteBin = Run.lute()

	type Prepared = {
		spec: typeof(specs[1]),
		runDir: string,
		workspace: string,
		launched: Lute.StudioLaunched,
		argv: { string },
		inputPath: string,
		wallSeconds: number,
	}

	local prepared: { Prepared } = {}
	local releaseAwake = startAwakeHold(evidence)
	local okProvision, provisionErr = pcall(function()
		for _, spec in specs do
			local runDir = Files.join(evidence, spec.path)
			local buildDir = Files.join(runDir, "place-build")
			local workspace = Files.join(neutralWorkspaces, spec.arm.id .. "-" .. spec.agent.id)
			for _, dir in { buildDir, workspace } do
				if Files.exists(dir) then
					Files.remove(dir)
				end
				Files.makeDirectory(dir)
			end
			Files.makeDirectory(runDir)

			local starter = spec.task.starter
			if starter ~= nil then
				copyTree(starter, buildDir)
			end
			for _, overlayPath in spec.arm.setup.overlay do
				copyTree(overlayPath, buildDir)
			end
			if Files.isFile("rokit.toml") then
				fs.copy("rokit.toml", Files.join(buildDir, "rokit.toml"))
			end
			local catalog = Files.join(buildDir, ".codex-model-catalog.json")
			if spec.agent.adapter == "codex" and Files.isFile(catalog) then
				fs.copy(catalog, Files.join(workspace, ".codex-model-catalog.json"))
			end

			local studioCfg = assert(spec.arm.setup.studio, "arm " .. spec.arm.id .. " requires studio config")
			local placePath = string.gsub(studioCfg.place, "{evidence}", runDir)
			local buildArgv: { string } = {}
			for _, word in studioCfg.build do
				table.insert(buildArgv, (string.gsub(word, "{evidence}", runDir)))
			end
			local built = Run.capture(buildArgv, { cwd = buildDir })
			assert(built.ok, "rojo build failed for " .. spec.arm.id .. ": " .. built.stdout .. built.stderr)

			print(("facetbench run: launching owned Studio for %s..."):format(spec.arm.id))
			local opened, problem = Lute.studio.launch({
				place = placePath,
				directory = Files.join(runDir, "studio"),
				launchSeconds = 240,
				callSeconds = 60,
				runSeconds = 600,
			})
			assert(opened ~= nil, "Studio launch failed for " .. spec.arm.id .. ": " .. tostring(problem))
			maximizeWindow(opened.pid)
			verifyStudioReady(opened.session, studioCfg.device)
			opened.session.close()

			Files.write(
				Files.join(runDir, "studio-place.json"),
				Eval.lute.encode({
					place = opened.place,
					pid = opened.pid,
					studioId = opened.session.studio.id,
					studioName = opened.name,
				})
			)

			local wallSeconds = options.wallSeconds or spec.task.budgets.wallSeconds
			local scopePath = Files.join(runDir, "scope.json")
			Files.write(
				scopePath,
				Eval.lute.encode({
					studio = { id = opened.session.studio.id, name = opened.name },
					directory = Files.join(runDir, "scoped-mcp"),
					seconds = wallSeconds + 30,
					callSeconds = 60,
					singlePass = singlePass,
				})
			)
			local mcpPath = Files.join(runDir, "mcp.json")
			Files.write(
				mcpPath,
				Eval.lute.encode({
					mcpServers = {
						studio = {
							command = luteBin,
							args = { "run", scopedScript, scopePath },
						},
					},
				})
			)

			local promptPath = Files.join(runDir, "prompt.md")
			local authorInstructions = table.clone(spec.arm.setup.instructions)
			if singlePass then
				table.insert(authorInstructions, SINGLE_PASS_NOTE)
			end
			local argv, inputPath = buildAuthorCommand(
				authorInstructions,
				spec.arm.setup.allowedTools,
				spec.arm.setup.disallowedTools,
				spec.agent,
				spec.task.briefText,
				workspace,
				mcpPath,
				promptPath,
				services.files
			)
			Files.write(
				Files.join(runDir, "command.json"),
				Eval.lute.encode({
					argv = argv,
					cwd = workspace,
					input = inputPath,
					wallSeconds = wallSeconds,
					adapter = spec.agent.adapter,
					model = spec.agent.model,
					singlePass = singlePass,
				})
			)
			table.insert(prepared, {
				spec = spec,
				runDir = runDir,
				workspace = workspace,
				launched = opened,
				argv = argv,
				inputPath = inputPath,
				wallSeconds = wallSeconds,
			})
		end
	end)

	if not okProvision then
		releaseAwake()
		for _, item in prepared do
			pcall(item.launched.close)
		end
		error(provisionErr, 0)
	end

	print(
		("facetbench run: starting %d arm(s) concurrently (%s, mode=%s)..."):format(
			#prepared,
			options.agentId,
			if singlePass then "single-pass" else "interactive"
		)
	)
	type Outcome = {
		prepared: Prepared,
		startedAt: number,
		finishedAt: number,
		execution: Eval.Execution,
	}
	local outcomes: { [number]: Outcome } = {}
	local completed = 0
	for index, item in prepared do
		task.spawn(function()
			local startedAt = os.time()
			local env = table.clone(item.spec.arm.setup.env)
			local execution = services.execute({
				argv = item.argv,
				cwd = item.workspace,
				env = env,
				input = item.inputPath,
				deadlineSeconds = item.wallSeconds,
				stamp = true,
				scratch = Files.join(item.runDir, "io"),
			})
			local finishedAt = os.time()
			outcomes[index] = {
				prepared = item,
				startedAt = startedAt,
				finishedAt = finishedAt,
				execution = execution,
			}
			completed += 1
			print(
				("facetbench run: %s finished in %.1fs (exit=%d timedOut=%s)"):format(
					item.spec.arm.id,
					execution.seconds,
					execution.exitcode,
					tostring(execution.timedOut)
				)
			)
		end)
	end

	while completed < #prepared do
		task.wait(0.25)
	end
	releaseAwake()

	local overlap: { [string]: { startedAt: number, finishedAt: number, wallSeconds: number } } = {}
	local indexEntries: { { [string]: unknown } } = {}

	for index = 1, #prepared do
		local outcome = outcomes[index]
		local item = outcome.prepared
		local spec = item.spec
		local exec = outcome.execution
		overlap[spec.arm.id] = {
			startedAt = outcome.startedAt,
			finishedAt = outcome.finishedAt,
			wallSeconds = exec.seconds,
		}
		Files.write(Files.join(item.runDir, "transcript.stamped.jsonl"), exec.stdout)
		Files.write(Files.join(item.runDir, "stderr.txt"), exec.stderr)
	end

	for index = 1, #prepared do
		local outcome = outcomes[index]
		local item = outcome.prepared
		local spec = item.spec
		local exec = outcome.execution

		local lines = if #exec.lines > 0 then exec.lines else Eval.adapters.parseStamped(exec.stdout)
		local transcript = parseTranscript(spec.agent.adapter, lines, Eval.lute.decode)

		local stopSession = Lute.studio.attach({
			studioId = item.launched.session.studio.id,
			directory = Files.join(item.runDir, "stop-play"),
			callSeconds = 30,
			runSeconds = 60,
			authorize = function(): Lute.StudioAuthorization
				return { ok = true }
			end,
		})
		if stopSession ~= nil then
			pcall(stopSession.play, false)
			pcall(stopSession.close)
			task.wait(1)
		end

		local sealOk, sealResult = pcall(Submission.seal, item.runDir, spec.id)
		if not sealOk then
			error(
				("facetbench run: could not save and seal %s (Studio PID %d kept open so no work is lost): %s"):format(
					spec.arm.id,
					item.launched.pid,
					tostring(sealResult)
				),
				0
			)
		end
		local sealPassed = sealResult.passed == sealResult.total
		Lute.gate.writeReport(Files.join(item.runDir, "seal.verify.json"), spec.id, sealResult)

		if not options.keepStudios then
			pcall(item.launched.close)
		end

		local runStatus = if exec.timedOut
			then "timed_out"
			elseif not exec.started then "failed"
			elseif exec.exitcode == 0 and transcript.status == "success" then "completed"
			else "failed"
		local totalTokens = Eval.transcript.total(transcript.usage)
		local resultRecord: { [string]: unknown } = {
			schemaVersion = Eval.result.SCHEMA_VERSION,
			id = spec.id,
			digest = spec.digest,
			suite = suite.id,
			task = spec.task.id,
			tier = spec.task.tier,
			arm = spec.arm.id,
			agent = spec.agent.id,
			adapter = spec.agent.adapter,
			model = spec.agent.model,
			seed = spec.seed,
			order = spec.order,
			status = runStatus,
			detail = if exec.timedOut then "author wall deadline reached" elseif exec.detail then exec.detail else nil,
			passed = false,
			checksPassed = false,
			exceeded = if exec.timedOut then { "wallSeconds" } else {},
			metrics = {
				turns = transcript.turns,
				messages = transcript.messages,
				subagentMessages = transcript.subagentMessages,
				inputTokens = transcript.usage.input,
				cacheCreationTokens = transcript.usage.cacheCreation,
				cacheReadTokens = transcript.usage.cacheRead,
				outputTokens = transcript.usage.output,
				totalTokens = totalTokens,
				costUsd = transcript.costUsd,
				wallSeconds = exec.seconds,
				agentSeconds = transcript.durationSeconds,
				apiSeconds = transcript.apiSeconds,
				toolSeconds = transcript.toolSeconds,
				startupSeconds = transcript.startupSeconds,
				turnLatencies = transcript.turnLatencies,
				turnIntervals = transcript.turnIntervals,
				toolCalls = transcript.toolCalls,
				toolErrors = transcript.toolErrors,
				permissionDenials = transcript.permissionDenials,
			},
			session = {
				model = transcript.model or spec.agent.model,
				session = transcript.session,
				version = transcript.version,
				finish = transcript.subtype,
				usageSource = transcript.usageSource,
				tools = transcript.tools,
				mcpServers = transcript.mcpServers,
				result = transcript.result,
				malformed = transcript.malformed,
			},
			checks = {
				{
					id = "seal",
					check = "seal",
					kind = "verify",
					required = true,
					status = if sealPassed then "passed" else "failed",
					passed = sealPassed,
					cases = {
						{
							id = "submission/unchanged",
							status = if sealPassed then "passed" else "failed",
						},
					},
					scores = {},
				},
			},
			scores = {},
			audits = {},
			captures = {},
			startedAt = outcome.startedAt,
			finishedAt = outcome.finishedAt,
			directory = item.runDir,
		}
		Files.write(Files.join(item.runDir, "result.json"), Eval.lute.encode(resultRecord))
		local indexEntry: { [string]: unknown } = {
			id = spec.id,
			path = spec.path,
			task = spec.task.id,
			arm = spec.arm.id,
			agent = spec.agent.id,
			seed = spec.seed,
			status = runStatus,
			passed = false,
			reused = false,
		}
		table.insert(indexEntries, indexEntry)
	end

	Files.write(Files.join(evidence, "run-overlap.json"), Eval.lute.encode(overlap))
	Files.write(
		Files.join(evidence, "index.json"),
		Eval.lute.encode({
			schemaVersion = Eval.SCHEMA_VERSION,
			suite = suite.id,
			runs = indexEntries,
		})
	)
	print("facetbench run: saved results and sealed submissions in " .. evidence)
	return 0
end

return { runPair = runPair }
