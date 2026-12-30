--!strict
local Json = require("../lib/json")
local Receipts = require("./package_receipts")
type Gate = Receipts.Gate
type Facts = Receipts.Facts
type Verdict = Receipts.Verdict

local GATE_EVIDENCE = Receipts.GATE_EVIDENCE
local GATE_SCHEMA = Receipts.GATE_SCHEMA
local ordered = Receipts.ordered

local GOOD_COMMIT = string.rep("c", 40)
local GOOD_SOURCE_HASH = string.rep("s", 64)
local SELFTEST_KEY = "selftest-key-never-sent"

local function receiptOf(version: string, sourceHash: string, operationPath: string, revision: string?): Json.Object
	return ordered({
		{ "version", version },
		{ "sourceHash", sourceHash },
		{ "operationPath", operationPath },
		{ "assetRevision", if revision then ordered({ { "revisionId", revision } }) else nil },
	})
end

local function goodGate(): Gate
	return {
		schema = GATE_SCHEMA,
		tier = "release",
		status = "PASS",
		commit = GOOD_COMMIT,
		treeDirty = false,
		sourceHash = GOOD_SOURCE_HASH,
		completedAt = "2026-08-30T00:00:00Z",
	}
end

local function goodFacts(op: string): Facts
	local facts: Facts = {
		op = op,
		apiKeyPresent = true,
		gitDirty = false,
		argCommit = GOOD_COMMIT,
		headCommit = GOOD_COMMIT,
		argVersion = "0.11.0",
		sourceVersion = "0.11.0",
		sourceHash = GOOD_SOURCE_HASH,
		freshBuildHash = string.rep("b", 64),
		manifestHash = string.rep("b", 64),
		configCreator = { type = "user", id = 1234 },
		argCreatorType = "user",
		argCreatorId = 1234,
		configAssetId = nil,
		argAssetId = nil,
		configRoute = "studio",
		argRoute = nil,
		allowRouteOverride = false,
		gate = goodGate(),
		gatePath = GATE_EVIDENCE,
		latestReceipt = nil,
		cloudRevision = nil,
		moderation = nil,
	}
	if op == "publish" then
		facts.configAssetId = 999
		facts.argAssetId = 999
		facts.latestReceipt = receiptOf("0.10.0", "old" .. string.rep("0", 61), "operations/op-1", "3")
		facts.cloudRevision = { revisionId = "3", revisionCreateTime = nil }
		facts.moderation = "Approved"
	end
	return facts
end

type RefusalCase = { code: string, op: string, label: string, change: (Facts) -> () }

local function gateWith(change: (Gate) -> ()): Gate
	local gate = goodGate()
	change(gate)
	return gate
end

local REFUSAL_CASES: { RefusalCase } = {
	{
		code = "api-key-missing",
		op = "create",
		label = "no API key",
		change = function(facts: Facts)
			facts.apiKeyPresent = false
		end,
	},
	{
		code = "dirty-tree",
		op = "create",
		label = "a dirty tree",
		change = function(facts: Facts)
			facts.gitDirty = true
		end,
	},
	{
		code = "commit-mismatch",
		op = "create",
		label = "no --commit",
		change = function(facts: Facts)
			facts.argCommit = nil
		end,
	},
	{
		code = "commit-mismatch",
		op = "create",
		label = "a --commit that is not HEAD",
		change = function(facts: Facts)
			facts.argCommit = string.rep("d", 40)
		end,
	},
	{
		code = "version-mismatch",
		op = "create",
		label = "no --version",
		change = function(facts: Facts)
			facts.argVersion = nil
		end,
	},
	{
		code = "version-mismatch",
		op = "create",
		label = "a --version that is not Facet.VERSION",
		change = function(facts: Facts)
			facts.argVersion = "9.9.9"
		end,
	},
	{
		code = "build-drift",
		op = "create",
		label = "a fresh build that differs from the manifest",
		change = function(facts: Facts)
			facts.freshBuildHash = string.rep("x", 64)
		end,
	},
	{
		code = "build-drift",
		op = "create",
		label = "no recorded manifest",
		change = function(facts: Facts)
			facts.manifestHash = nil
		end,
	},
	{
		code = "creator-unset",
		op = "create",
		label = "no configured creator",
		change = function(facts: Facts)
			facts.configCreator = { type = nil, id = nil }
			facts.argCreatorType = nil
			facts.argCreatorId = nil
		end,
	},
	{
		code = "creator-mismatch",
		op = "create",
		label = "another --creator-id",
		change = function(facts: Facts)
			facts.argCreatorId = 4321
		end,
	},
	{
		code = "creator-mismatch",
		op = "create",
		label = "another --creator-type",
		change = function(facts: Facts)
			facts.argCreatorType = "group"
		end,
	},
	{
		code = "asset-id-present",
		op = "create",
		label = "an asset id already recorded",
		change = function(facts: Facts)
			facts.configAssetId = 777
		end,
	},
	{
		code = "asset-id-missing",
		op = "publish",
		label = "no recorded asset id",
		change = function(facts: Facts)
			facts.configAssetId = nil
			facts.argAssetId = nil
			facts.cloudRevision = nil
		end,
	},
	{
		code = "asset-id-mismatch",
		op = "publish",
		label = "another --asset-id",
		change = function(facts: Facts)
			facts.argAssetId = 555
		end,
	},
	{
		code = "route-override",
		op = "create",
		label = "an unacknowledged --route",
		change = function(facts: Facts)
			facts.argRoute = "open-cloud"
		end,
	},
	{
		code = "gate-evidence-missing",
		op = "create",
		label = "no gate evidence",
		change = function(facts: Facts)
			facts.gate = nil
		end,
	},
	{
		code = "gate-evidence-schema",
		op = "create",
		label = "another evidence schema",
		change = function(facts: Facts)
			facts.gate = gateWith(function(gate: Gate)
				gate.schema = "some-other-schema/9"
			end)
		end,
	},
	{
		code = "gate-evidence-tier",
		op = "create",
		label = "a fast-tier run",
		change = function(facts: Facts)
			facts.gate = gateWith(function(gate: Gate)
				gate.tier = "fast"
			end)
		end,
	},
	{
		code = "gate-evidence-failed",
		op = "create",
		label = "a failed run",
		change = function(facts: Facts)
			facts.gate = gateWith(function(gate: Gate)
				gate.status = "FAIL"
			end)
		end,
	},
	{
		code = "gate-evidence-dirty",
		op = "create",
		label = "a run on a dirty tree",
		change = function(facts: Facts)
			facts.gate = gateWith(function(gate: Gate)
				gate.treeDirty = true
			end)
		end,
	},
	{
		code = "gate-evidence-commit",
		op = "create",
		label = "evidence for another commit",
		change = function(facts: Facts)
			facts.gate = gateWith(function(gate: Gate)
				gate.commit = string.rep("d", 40)
			end)
		end,
	},
	{
		code = "gate-evidence-source",
		op = "create",
		label = "evidence for another source",
		change = function(facts: Facts)
			facts.gate = gateWith(function(gate: Gate)
				gate.sourceHash = string.rep("x", 64)
			end)
		end,
	},
	{
		code = "operation-in-flight",
		op = "publish",
		label = "an unresolved operation",
		change = function(facts: Facts)
			facts.latestReceipt = receiptOf("0.10.0", "old" .. string.rep("0", 61), "operations/stuck", nil)
			facts.cloudRevision = nil
		end,
	},
	{
		code = "cloud-revision-newer",
		op = "publish",
		label = "a newer cloud revision",
		change = function(facts: Facts)
			facts.cloudRevision = { revisionId = "4", revisionCreateTime = nil }
		end,
	},
	{
		code = "version-not-advanced",
		op = "publish",
		label = "the same version and source",
		change = function(facts: Facts)
			facts.latestReceipt = receiptOf("0.11.0", string.rep("s", 64), "operations/op-1", "3")
		end,
	},
	{
		code = "version-hash-conflict",
		op = "publish",
		label = "the same version from another source",
		change = function(facts: Facts)
			facts.latestReceipt = receiptOf("0.11.0", "different" .. string.rep("0", 55), "operations/op-1", "3")
		end,
	},
	{
		code = "moderation-not-approved",
		op = "publish",
		label = "a rejected asset",
		change = function(facts: Facts)
			facts.moderation = "Rejected"
		end,
	},
}

local function codesOf(verdict: Verdict): { string }
	local codes: { string } = {}
	for _, refusal in verdict.refusals do
		table.insert(codes, refusal.code)
	end
	return codes
end

return {
	GOOD_COMMIT = GOOD_COMMIT,
	GOOD_SOURCE_HASH = GOOD_SOURCE_HASH,
	REFUSAL_CASES = REFUSAL_CASES,
	SELFTEST_KEY = SELFTEST_KEY,
	codesOf = codesOf,
	goodFacts = goodFacts,
}
