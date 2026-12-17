--!strict

local fs = require("@std/fs")
local process = require("@std/process")
local system = require("@std/system")
local task = require("@std/task")

local Eval = require("@verify/src/agent-eval")
local Lute = require("@verify/src/lute")
local Judge = require("../../../eval/judge")
local Submission = require("../../../eval/submission")
local Files = require("./files")
local Json = require("./json")
local Run = require("./run")

export type RunOptions = {
	suitePath: string,
	agentId: string,
	arms: { string }?,
	evidence: string?,
	wallSeconds: number?,
	keepStudios: boolean?,
	singlePass: boolean?,
}

export type JudgeRunOptions = {
	suitePath: string,
	agentId: string?,
	evidence: string?,
	adapter: Judge.Adapter?,
	model: string?,
	effort: string?,
	parallelism: number?,
	neutralDir: string?,
	resume: boolean?,
	deadlineSeconds: number?,
}

local MAXIMIZE_PS = [[
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class FacetBenchWin {
	public delegate bool EnumProc(IntPtr h, IntPtr l);
	[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
	[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
	[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr window, StringBuilder sb, int max);
	[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr window, out uint pid);
	[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr window, int command);
}
'@
$targetPid = [uint32]%d
$deadline = (Get-Date).AddSeconds(30)
$script:win = [IntPtr]::Zero
while ($script:win -eq [IntPtr]::Zero -and (Get-Date) -lt $deadline) {
	[void][FacetBenchWin]::EnumWindows({
		param($h, $l)
		$p = [uint32]0
		[void][FacetBenchWin]::GetWindowThreadProcessId($h, [ref]$p)
		if ($p -eq $targetPid -and [FacetBenchWin]::IsWindowVisible($h)) {
			$sb = New-Object System.Text.StringBuilder 512
			[void][FacetBenchWin]::GetWindowText($h, $sb, 512)
			if ($sb.ToString() -like '*Roblox Studio*') { $script:win = $h; return $false }
		}
		return $true
	}, [IntPtr]::Zero)
	if ($script:win -eq [IntPtr]::Zero) { Start-Sleep -Milliseconds 200 }
}
if ($script:win -ne [IntPtr]::Zero) {
	[void][FacetBenchWin]::ShowWindow($script:win, 3)
}
]]

local AWAKE_PS = [[
$ErrorActionPreference = 'Stop'
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class FacetBenchAwake {
	[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint flags);
}
'@
$sentinel = '%s'
$prev = [FacetBenchAwake]::SetThreadExecutionState(0x80000003)
[System.IO.File]::WriteAllText($sentinel + '.ack', [string]$prev)
try {
	while ([System.IO.File]::Exists($sentinel)) {
		Start-Sleep -Milliseconds 250
	}
} finally {
	[void][FacetBenchAwake]::SetThreadExecutionState(0x80000000)
	[System.IO.File]::WriteAllText($sentinel + '.rel', 'released')
}
]]

local function startAwakeHold(evidence: string): () -> ()
	if not system.win32 then
		return function() end
	end
	local sentinel = Files.join(evidence, "awake.hold")
	Files.write(sentinel, "holding")
	local script = AWAKE_PS:format((string.gsub((string.gsub(sentinel, "/", "\\")), "'", "''")))
	task.spawn(function()
		pcall(Run.capture, { "powershell", "-NoProfile", "-NonInteractive", "-Command", script }, nil)
	end)
	local limit = os.clock() + 10
	while not Files.exists(sentinel .. ".ack") and os.clock() < limit do
		task.wait(0.05)
	end
	return function()
		pcall(Files.remove, sentinel)
		local relLimit = os.clock() + 5
		while not Files.exists(sentinel .. ".rel") and os.clock() < relLimit do
			task.wait(0.05)
		end
	end
end

local function resolveBinary(name: string): string
	if not system.win32 then
		return name
	end
	if name == "agy" then
		local localApp = process.env.LOCALAPPDATA
		if localApp ~= nil and localApp ~= "" then
			local candidate = Files.join(localApp, "agy/bin/agy.exe")
			if Files.isFile(candidate) then
				return candidate
			end
		end
	elseif name == "claude" then
		local profile = process.env.USERPROFILE
		if profile ~= nil and profile ~= "" then
			local candidate = Files.join(profile, ".local/bin/claude.exe")
			if Files.isFile(candidate) then
				return candidate
			end
		end
	end
	return name
end

local function copyTree(source: string, destination: string)
	if Files.isFile(source) then
		Files.makeDirectory(Files.parent(destination))
		fs.copy(source, destination)
		return
	end
	Files.makeDirectory(destination)
	for _, entry in fs.listDirectory(source) do
		local from = Files.join(source, entry.name)
		local to = Files.join(destination, entry.name)
		if entry.type == "dir" then
			copyTree(from, to)
		else
			fs.copy(from, to)
		end
	end
end

local function maximizeWindow(pid: number)
	if not system.win32 then
		return
	end
	Run.capture({
		"powershell",
		"-NoProfile",
		"-NonInteractive",
		"-Command",
		MAXIMIZE_PS:format(pid),
	})
end

local function verifyStudioReady(session: Lute.StudioSession, device: string?)
	local code = table.concat({
		"local camera = workspace.CurrentCamera",
		"local started = os.clock()",
		"while (camera == nil or camera.ViewportSize.X <= 64 or camera.ViewportSize.Y <= 64) and os.clock() - started < 20 do",
		"  task.wait(0.2)",
		"  camera = workspace.CurrentCamera",
		"end",
		"assert(camera ~= nil and camera.ViewportSize.X > 64 and camera.ViewportSize.Y > 64, 'camera viewport not ready: ' .. tostring(if camera then camera.ViewportSize else 'nil'))",
		if device ~= nil
			then ("game:GetService('StudioDeviceSimulatorService'):SetDeviceAsync(%q)"):format(device)
			else "",
		"return tostring(camera.ViewportSize)",
	}, "\n")
	local edit = session.execute("Edit", code)
	assert(edit.ok, "preflight Edit viewport check failed: " .. tostring(edit.detail))
	local played = session.play(true)
	assert(played.ok, "preflight start Play failed: " .. tostring(played.detail))
	local client = session.ready("Client", 45)
	assert(client.ok, "preflight Client ready failed: " .. tostring(client.detail))
	local shot = session.capture()
	assert(shot.ok, "preflight screen_capture failed: " .. tostring(shot.detail))
	local stopped = session.play(false)
	assert(stopped.ok, "preflight stop Play failed: " .. tostring(stopped.detail))
	task.wait(1)
end

local function parseTranscript(adapter: string, lines: { Eval.Line }, decode: (string) -> unknown): Eval.Transcript
	if adapter == "agy" then
		return Eval.transcript.parseAgyStream(lines, decode)
	elseif adapter == "codex" then
		return Eval.transcript.parseCodexStream(lines, decode)
	end
	return Eval.transcript.parseClaudeStream(lines, decode)
end

local function buildAuthorCommand(
	instructionsList: { string },
	allowedTools: { string }?,
	disallowedTools: { string }?,
	agent: Eval.Agent,
	briefText: string,
	workspace: string,
	mcpPath: string,
	promptPath: string,
	files: Eval.Files
): ({ string }, string)
	local instructions = table.concat(instructionsList, "\n\n")
	local adapter = agent.adapter
	local model = agent.model
	local options = agent.options
	if adapter == "agy" then
		local configured = table.clone(options)
		if configured.command == nil then
			configured.command = { resolveBinary("agy") }
		end
		local argv = Eval.adapters.agyPrepare({
			workspace = workspace,
			instructions = instructions,
			allowedTools = allowedTools,
			disallowedTools = disallowedTools,
			model = model,
			options = configured,
		}, files.read(mcpPath), files, Eval.lute.encode, Eval.lute.decode)
		local promptJsonl = Files.join(workspace, ".agy-prompt.jsonl")
		files.write(promptJsonl, Eval.adapters.agyUserMessage(briefText))
		return argv, promptJsonl
	elseif adapter == "codex" then
		local configured = table.clone(options)
		if configured.command == nil then
			configured.command = { resolveBinary("codex") }
		end
		local argv = Eval.adapters.codexArguments({
			workspace = workspace,
			instructions = instructions,
			allowedTools = allowedTools,
			disallowedTools = disallowedTools,
			model = model,
			options = configured,
		}, files.read(mcpPath), Eval.lute.decode)
		files.write(promptPath, briefText)
		return argv, promptPath
	end
	local argv: { string } = { resolveBinary("claude") }
	for _, word in
		{
			"-p",
			"--output-format",
			"stream-json",
			"--verbose",
			"--permission-mode",
			"bypassPermissions",
			"--strict-mcp-config",
			"--mcp-config",
			mcpPath,
		}
	do
		table.insert(argv, word)
	end
	if model ~= nil then
		table.insert(argv, "--model")
		table.insert(argv, model)
	end
	local effort = Json.stringField(options, "effort")
	if effort ~= nil then
		table.insert(argv, "--effort")
		table.insert(argv, effort)
	end
	local settingSources = Json.stringField(options, "settingSources")
	if settingSources ~= nil then
		table.insert(argv, "--setting-sources")
		table.insert(argv, settingSources)
	end
	if instructions ~= "" then
		table.insert(argv, "--append-system-prompt")
		table.insert(argv, instructions)
	end
	for _, word in Json.strings(Json.field(options, "arguments")) or {} do
		table.insert(argv, word)
	end
	files.write(promptPath, briefText)
	return argv, promptPath
end

local SINGLE_PASS_NOTE = table.concat({
	"# Single-pass authoring mode",
	"",
	"Play, screenshot capture, and virtual input tools are disabled during authoring for this run.",
	'Build the complete game, server/client logic, and responsive multi-device UI cleanly in Edit (`execute_luau` with `datamodel_type = "Edit"`), verify every script compiles with `loadstring` (and run any pure Edit data/theme checks), and finish in one clean pass.',
	"An independent evaluation harness will run Play, capture phone portrait, phone landscape, tablet, desktop, and console viewports, and score the result afterward.",
}, "\n")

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
