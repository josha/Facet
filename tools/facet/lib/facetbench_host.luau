--!strict
local fs = require("@std/fs")
local process = require("@std/process")
local system = require("@std/system")
local task = require("@std/task")
local Eval = require("@verify/src/agent-eval")
local Lute = require("@verify/src/lute")
local Judge = require("../../../eval/judge")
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

return {
	SINGLE_PASS_NOTE = SINGLE_PASS_NOTE,
	buildAuthorCommand = buildAuthorCommand,
	copyTree = copyTree,
	maximizeWindow = maximizeWindow,
	parseTranscript = parseTranscript,
	resolveBinary = resolveBinary,
	startAwakeHold = startAwakeHold,
	verifyStudioReady = verifyStudioReady,
}
