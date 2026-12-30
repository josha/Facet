--!strict
local Verify = require("@verify/src/core")
local Cli = require("../lib/cli")
local Analysis = require("./types_analysis")
local Stages = require("./types_stages")
local SourceCases = require("./types_source_cases")
local ContextCases = require("./types_context_cases")

local USAGE = Analysis.USAGE
local flagsFor = Analysis.flagsFor
local prepare = Stages.prepare
local liveSelftest = Stages.liveSelftest
local run = Stages.run
local registerSources = SourceCases.registerSources
local registerContexts = ContextCases.registerContexts

local function register(harness: Verify.Harness, prefix: string): ()
	registerSources(harness, prefix .. "checker::", prefix)
	registerContexts(harness, prefix .. "checker::", prefix)
end

local command: Cli.Command = {
	name = "types",
	summary = "Type check every Luau context with the pinned analyzer, or check the engine type generation.",
	usage = USAGE,
	values = { "solver", "files", "flag", "definitions", "creator-docs" },
	register = function(harness: Verify.Harness, prefix: string)
		register(harness, prefix)
		local name = "the analyzers accept native and Lute types and reject planted scalar faults"
		harness:case(prefix .. "analyzer new::" .. name, {
			id = prefix .. name,
			run = function()
				prepare()
				Verify.expect(liveSelftest(flagsFor({}))):toBe(0)
			end,
		})
	end,
	run = run,
}

return command
