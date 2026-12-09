--!strict

local Eval = require("@verify/src/agent-eval")

export type Adapter = "codex" | "claude-code" | "agy"

export type Configuration = {
	adapter: Adapter?,
	model: string,
	effort: string,
	command: { string }?,
}

export type Options = {
	execute: (Eval.Command) -> Eval.Execution,
	files: Eval.Files,
	directory: string,
	deadlineSeconds: number?,
}

local DEFAULT_MODELS: { [Adapter]: string } = {
	codex = "gpt-6.2-sol",
	["claude-code"] = "claude-opus-5-5",
	agy = "gemini-4-neon-medium",
}
table.freeze(DEFAULT_MODELS)

local DEFAULT_CONFIGURATION: Configuration = { adapter = "codex", model = DEFAULT_MODELS.codex, effort = "medium" }
table.freeze(DEFAULT_CONFIGURATION)

local function inferAdapter(model: string): Adapter
	local lower = string.lower(model)
	if string.find(lower, "gemini", 1, true) ~= nil or string.find(lower, "neon", 1, true) ~= nil then
		return "agy"
	elseif string.find(lower, "claude", 1, true) ~= nil or string.find(lower, "opus", 1, true) ~= nil then
		return "claude-code"
	end
	return "codex"
end

local function transport(options: Options, configuration: Configuration?): Eval.JudgeTransport
	local selected = configuration or DEFAULT_CONFIGURATION
	assert(selected.model ~= "" and selected.effort ~= "", "judge model and effort must be explicit")
	assert(
		not options.files.exists(options.directory),
		"judge directory already exists; choose a new neutral directory"
	)
	options.files.makeDirectory(options.directory)
	local adapter: Adapter = selected.adapter or inferAdapter(selected.model)
	if adapter == "agy" then
		return Eval.judge.agyCli({
			command = selected.command,
			execute = options.execute,
			files = options.files,
			directory = options.directory,
			encode = Eval.lute.encode,
			decode = Eval.lute.decode,
			model = selected.model,
			effort = selected.effort,
			deadlineSeconds = options.deadlineSeconds,
		})
	elseif adapter == "claude-code" then
		return Eval.judge.claudeCli({
			command = selected.command,
			execute = options.execute,
			files = options.files,
			directory = options.directory,
			decode = Eval.lute.decode,
			model = selected.model,
			effort = selected.effort,
			deadlineSeconds = options.deadlineSeconds,
		})
	end
	local codexCommand = selected.command
		or {
			"codex",
			"--enable",
			"skip_host_skill_discovery",
			"-c",
			"project_doc_max_bytes=0",
			"-c",
			"skills.include_instructions=false",
			"-c",
			"skills.bundled.enabled=false",
		}
	return Eval.judge.codexCli({
		command = codexCommand,
		execute = options.execute,
		files = options.files,
		directory = options.directory,
		encode = Eval.lute.encode,
		decode = Eval.lute.decode,
		model = selected.model,
		effort = selected.effort,
		deadlineSeconds = options.deadlineSeconds,
	})
end

return {
	DEFAULT_MODELS = DEFAULT_MODELS,
	DEFAULT_CONFIGURATION = DEFAULT_CONFIGURATION,
	inferAdapter = inferAdapter,
	transport = transport,
}
