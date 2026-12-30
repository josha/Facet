--!strict
local Core = require("@verify/src/core")
local Eval = require("@verify/src/agent-eval")
local Compare = require("../../eval/compare")
local Play = require("../../tools/play/host/play")
local function result(arm: string): Eval.RunResult
	local tokens = if arm == "facet" then 500 else 1000
	return Eval.result.decode({
		schemaVersion = 1,
		id = arm,
		digest = "fixture",
		suite = "facetbench-run",
		task = "run",
		tier = "game",
		arm = arm,
		agent = "codex-sol",
		adapter = "codex",
		model = "gpt-6.2-sol",
		seed = 1,
		order = 1,
		status = "completed",
		passed = true,
		checksPassed = true,
		exceeded = {},
		metrics = {
			turns = 1,
			messages = 1,
			subagentMessages = 0,
			inputTokens = tokens * 0.2,
			cacheCreationTokens = 0,
			cacheReadTokens = tokens * 0.6,
			outputTokens = tokens * 0.2,
			totalTokens = tokens,
			wallSeconds = if arm == "facet" then 300 else 500,
			turnLatencies = { if arm == "facet" then 299 else 499 },
			turnIntervals = {},
			toolCalls = 1,
			toolErrors = 0,
			permissionDenials = 0,
		},
		session = { usageSource = "turn.completed", malformed = 0, tools = {}, mcpServers = {} },
		checks = {},
		scores = {},
		audits = {},
		captures = {},
		startedAt = 1,
		finishedAt = 501,
		directory = "fixture",
	})
end
local function status(
	runs: { Eval.RunResult },
	id: string,
	judgments: { Eval.Judgment }?,
	identity: Compare.Identity?
): string
	local report = Core.runCases(
		Compare.cases(runs, judgments or {}, identity),
		{ executor = "comparison-regression" },
		os.clock,
		{ id }
	)
	assert(#report.results == 1, "one selected assertion is required")
	return report.results[1].status
end

return function(harness: Core.Harness)
	harness:case("visual preference requires five devices and both orders and does not accept forfeits", function(t)
		local judgments: { Eval.Judgment } = {}
		local devices = { "desktop", "phone-portrait", "phone-landscape", "tablet", "console" }
		local scores = { 1, 1, 1, 0.5, 0 }
		for index, device in devices do
			local first: Eval.Verdict = {
				overall = if scores[index] == 1 then "first" elseif scores[index] == 0 then "second" else "tie",
				criteria = {},
				confidence = 1,
				reasons = {},
			}
			local second: Eval.Verdict = {
				overall = if scores[index] == 1 then "second" elseif scores[index] == 0 then "first" else "tie",
				criteria = {},
				confidence = 1,
				reasons = {},
			}
			judgments[index] = {
				id = device,
				task = "run",
				agent = "codex-sol",
				seed = 1,
				device = device,
				a = "facet",
				b = "plain",
				status = "judged",
				order = "a-first",
				scoreA = scores[index],
				criteria = {},
				presentations = {
					{ first = "a", attempts = 1, model = "gpt-6.2-sol", verdict = first },
					{ first = "b", attempts = 1, model = "gpt-6.2-sol", verdict = second },
				},
			}
		end
		t:expect(status({}, "visual/preference", judgments)):toBe("passed")
		local astra: Compare.Identity = {
			suite = "facetbench-run",
			task = "run",
			agent = "codex-astra",
			adapter = "codex",
			model = "gpt-6-astra",
			seed = 1,
			judgeModel = "gpt-6-astra",
		}
		for _, judgment in judgments do
			judgment.agent = astra.agent
			for _, presentation in judgment.presentations do
				presentation.model = astra.judgeModel
			end
		end
		t:expect(status({}, "visual/preference", judgments, astra)):toBe("passed")
		t:expect(status({}, "visual/preference", judgments)):toBe("failed")
		judgments[1].presentations[2].model = "gpt-6.2-sol"
		t:expect(status({}, "visual/preference", judgments, astra)):toBe("failed")
		for _, judgment in judgments do
			judgment.agent = "codex-sol"
			for _, presentation in judgment.presentations do
				presentation.model = "gpt-6.2-sol"
			end
		end
		judgments[4].scoreA = 0
		(assert(judgments[4].presentations[1].verdict)).overall = "second"
		(assert(judgments[4].presentations[2].verdict)).overall = "first"
		t:expect(status({}, "visual/preference", judgments)):toBe("failed")
		judgments[4].scoreA = 0.5
		(assert(judgments[4].presentations[1].verdict)).overall = "tie"
		(assert(judgments[4].presentations[2].verdict)).overall = "tie"
		judgments[5].scoreA = 1
		t:expect(status({}, "visual/preference", judgments)):toBe("failed")
		judgments[5].scoreA = 0
		judgments[1].status = "forfeit"
		t:expect(status({}, "visual/preference", judgments)):toBe("failed")
		judgments[1].status = "judged"
		judgments[1].presentations[2].first = "a"
		t:expect(status({}, "visual/preference", judgments)):toBe("failed")
		judgments[1].presentations[2].first = "b"
		table.remove(judgments)
		t:expect(status({}, "visual/preference", judgments)):toBe("failed")
	end)

	harness:case("state performance preserves race cost and rejects five percent or missing samples", function(t)
		local plain, facet = result("plain"), result("facet")
		local pair = { plain, facet }
		for _, run in pair do
			local scores: { [string]: number } = {}
			local observations: { [string]: Play.DevicePerf } = {}
			local idle: { [string]: unknown } = {
				frames = { frames = 120, p50 = 10, p95 = 20 },
				memory = { luaHeapKb = 100, guiMb = 10 },
			}
			local final: { [string]: unknown } = { memory = { luaHeapKb = 100, guiMb = 10 } }
			observations.desktop = {
				idle = idle,
				screens = {
					shop = { frames = { frames = 120, p50 = 10, p95 = 20 } },
					race = { frames = { frames = 120, p50 = 20, p95 = 30 } },
				},
				final = final,
				returned = true,
			}
			Play.perfScores(observations, scores)
			for key, value in scores do
				run.scores["play." .. key] = value
			end
		end
		t:expect(status(pair, "runtime/desktop")):toBe("passed")
		facet.scores["play.perf.desktop.race.p95"] = 31.5
		t:expect(status(pair, "runtime/desktop")):toBe("failed")
		facet.scores["play.perf.desktop.race.p95"] = 31.4
		t:expect(status(pair, "runtime/desktop")):toBe("passed")
		facet.scores["play.perf.desktop.race.frames"] = nil
		t:expect(status(pair, "runtime/desktop")):toBe("failed")
	end)
end
