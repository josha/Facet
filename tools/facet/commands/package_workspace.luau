--!strict
local Verify = require("@verify/src/core")
local Assets = require("../lib/assets")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Model = require("../lib/model")
local Receipts = require("./package_receipts")
local VerdictPart = require("./package_verdict")
local Publish = require("./package_publish")
local Fixtures = require("./package_fixtures")
type Facts = Receipts.Facts
type Verdict = Receipts.Verdict
type Decide = Receipts.Decide
type Arguments = Receipts.Arguments
type Environment = Receipts.Environment
type Stored = Receipts.Stored

local DEFAULT_CONFIG = Receipts.DEFAULT_CONFIG
local GATE_SCHEMA = Receipts.GATE_SCHEMA
local GATE_ID = Receipts.GATE_ID
local guarded = Receipts.guarded
local nullable = Receipts.nullable
local raw = Receipts.raw
local str = Receipts.str
local ordered = Receipts.ordered
local readGateEvidence = Receipts.readGateEvidence
local loadConfig = Receipts.loadConfig
local saveConfig = Receipts.saveConfig
local receipts = Receipts.receipts
local shown = VerdictPart.shown
local cmdPublish = Publish.cmdPublish
local GOOD_COMMIT = Fixtures.GOOD_COMMIT
local GOOD_SOURCE_HASH = Fixtures.GOOD_SOURCE_HASH
local SELFTEST_KEY = Fixtures.SELFTEST_KEY

type Real = { version: string, commit: string, sourceHash: string }

local realFacts: Real? = nil

local function real(): Real
	local known = realFacts
	if known ~= nil then
		return known
	end
	local commit = Model.headCommit(".")
	if commit == nil then
		error("the selftest needs a git checkout: git rev-parse HEAD failed", 0)
	end
	local fresh: Real = { version = Model.readVersion("."), commit = commit, sourceHash = Model.sourceHash(".") }
	realFacts = fresh
	return fresh
end

local function gateBuild(clean: boolean, facts: Real?): Json.Object
	return ordered({
		{ "commit", if facts then facts.commit else GOOD_COMMIT },
		{ "tree", string.rep("t", 40) },
		{ "clean", clean },
		{ "digest", if facts then facts.sourceHash else GOOD_SOURCE_HASH },
	})
end

local function gateAcceptance(verdict: string, releasable: boolean, complete: boolean): Json.Object
	return ordered({ { "verdict", verdict }, { "releasable", releasable }, { "complete", complete } })
end

local function gateDocument(overrides: { { unknown } }?): Json.Object
	local document = ordered({
		{ "schemaVersion", 1 },
		{ "gate", GATE_ID },
		{ "runId", "selftest-run" },
		{ "build", gateBuild(true) },
		{ "acceptance", gateAcceptance("release", true, true) },
	})
	if overrides ~= nil then
		for _, entry in overrides do
			local key = entry[1]
			if type(key) == "string" then
				Json.set(document, key, entry[2])
			end
		end
	end
	return document
end

local SYNTHETIC_MODEL = table.concat({
	'<roblox version="4">',
	'  <Item class="ModuleScript" referent="RBX0">',
	"    <Properties>",
	'      <string name="Name">Facet</string>',
	'      <string name="Source"><![CDATA[return {}]]></string>',
	"    </Properties>",
	"  </Item>",
	"</roblox>",
	"",
}, "\n")

local CREATED_ASSET = {
	path = "assets/424242",
	assetId = "424242",
	revisionId = "1",
	revisionCreateTime = "2026-08-30T00:00:00Z",
	assetType = "ASSET_TYPE_MODEL",
	creationContext = { creator = { userId = "1234" } },
	moderationResult = { moderationState = "MODERATION_STATE_APPROVED" },
}

type Work = {
	directory: string,
	env: Environment,
	output: { string },
	fake: Assets.Fake,
}

local function noRefusals(_facts: Facts): Verdict
	return { refusals = {}, evaluated = {} }
end

local function workspace(test: Verify.Context, script: { Assets.Canned }, decider: Decide): Work
	local directory = Files.temporaryDirectory("facet-package-selftest-")
	test:defer(function()
		Files.remove(directory)
	end)
	local output: { string } = {}
	local before = Files.read(DEFAULT_CONFIG)
	test:defer(function()
		Verify.expect(Files.read(DEFAULT_CONFIG)):toBe(before)
		for _, line in output do
			Verify.expect(string.find(line, SELFTEST_KEY, 1, true) == nil)
				:toBeTrueWith("the API key reached the output: " .. line)
		end
	end)
	local fake = Assets.fake(script)
	local model = Files.join(directory, "Facet.rbxm")
	local xml = Files.join(directory, "Facet.rbxmx")
	local manifest = Files.join(directory, "Facet.manifest.json")
	Files.write(model, "<roblox!\0\1\2\255 synthetic model bytes\r\n")
	Files.write(xml, SYNTHETIC_MODEL)
	local now = 0
	local env: Environment = {
		root = ".",
		config = Files.join(directory, "config.json"),
		receipts = Files.join(directory, "receipts"),
		gate = Files.join(directory, "gate.json"),
		model = model,
		xml = xml,
		manifest = manifest,
		publisher = Files.join(directory, "FacetPublisher.rbxl"),
		transport = fake.transport,
		decide = decider,
		apiKey = function(): string?
			return SELFTEST_KEY
		end,
		build = function(_publisher: boolean): Model.Manifest
			return Model.writeManifest(".", xml, model, manifest)
		end,
		toolchain = function(): Json.Object
			return ordered({ { "rojo", "selftest" }, { "lute", "selftest" } })
		end,
		clock = {
			now = function(): number
				return now
			end,
			sleep = function(seconds: number)
				now += seconds
			end,
		},
		say = function(line: string)
			table.insert(output, line)
		end,
	}
	return { directory = directory, env = env, output = output, fake = fake }
end

local function baseConfig(assetId: number?, route: string): Json.Object
	local decoded = Json.decode(Files.read(DEFAULT_CONFIG))
	local config = Json.asObject(decoded)
	if config == nil then
		error(DEFAULT_CONFIG .. " is not a JSON object", 0)
	end
	Json.set(config, "route", route)
	Json.set(config, "creator", ordered({ { "type", "user" }, { "id", 1234 } }))
	Json.set(config, "assetId", nullable(assetId))
	Json.set(config, "versions", Json.array())
	return config
end

local function argumentsFor(route: string, baseline: string?): Arguments
	local facts = real()
	return {
		confirm = true,
		route = route,
		allowRouteOverride = false,
		version = facts.version,
		commit = facts.commit,
		assetId = nil,
		creatorId = nil,
		creatorType = nil,
		actor = "selftest",
		baselineRevision = baseline,
		timeout = 1,
		poll = 1,
	}
end

local function invoke(work: Work, command: (Environment, Arguments) -> number, arguments: Arguments): number
	return guarded(work.env.say, function(): number
		return command(work.env, arguments)
	end)
end

local function storedReceipts(work: Work, version: string?): { Stored }
	local found: { Stored } = {}
	for _, stored in receipts(work.env.receipts) do
		if version == nil or raw(stored.receipt, "version") == version then
			table.insert(found, stored)
		end
	end
	return found
end

local function revisionOf(stored: Stored?): string?
	if stored == nil then
		return nil
	end
	return Json.stringField(Json.field(stored.receipt, "assetRevision"), "revisionId")
end

local function canned(method: string, fragment: string, status: number, payload: unknown): Assets.Canned
	return { method = method, fragment = fragment, status = status, payload = payload }
end

local function versionsPage(number: number): unknown
	return {
		assetVersions = {
			{
				path = ("assets/424242/versions/%d"):format(number),
				moderationResult = { moderationState = "Approved" },
			},
		},
	}
end

local function studioCase(
	test: Verify.Context,
	script: { Assets.Canned },
	baseline: string?,
	expectCode: number,
	revision: string?
): ()
	local work = workspace(test, script, noRefusals)
	saveConfig(work.env.config, baseConfig(424242, "studio"))
	Files.write(work.env.gate, Json.pretty(gateDocument()))
	local code = invoke(work, cmdPublish, argumentsFor("studio", baseline))
	local written = storedReceipts(work, nil)
	if code ~= expectCode then
		error(("exit %d, expected %d"):format(code, expectCode), 0)
	end
	if revision == nil then
		Verify.expect(#written == 0):toBeTrueWith(("expected no receipt, found %d"):format(#written))
		return
	end
	Verify.expect(revisionOf(written[#written])):toBe(revision)
	local versions = Json.arrayField(loadConfig(work.env.config), "versions") or {}
	Verify.expect(#versions):toBe(1)
	Verify.expect(Json.field(versions[1], "assetRevision")):toBe(revision)
	Verify.expect(work.output[#work.output]):toBe("  receipt " .. shown(work.env, written[#written].path))
end

export type Reading = { tier: string, status: string, treeDirty: boolean }

type Reader = { label: string, document: string?, want: Reading? }

local function readEvidence(test: Verify.Context, document: string?, want: Reading?): ()
	local directory = Files.temporaryDirectory("facet-package-gate-")
	test:defer(function()
		Files.remove(directory)
	end)
	local path = Files.join(directory, "evidence.json")
	if document ~= nil then
		Files.write(path, document)
	end
	local ok, got = pcall(readGateEvidence, path)
	Files.remove(directory)
	if not ok then
		error("raised: " .. tostring(got), 0)
	end
	if want == nil then
		Verify.expect(got == nil)
			:toBeTrueWith("expected no evidence, got " .. (if got then str(got.status) else "none"))
		return
	end
	if got == nil then
		error("expected evidence, got none", 0)
	end
	if got.tier ~= want.tier or got.status ~= want.status or got.treeDirty ~= want.treeDirty then
		error(("read %s/%s/%s"):format(str(got.tier), str(got.status), str(got.treeDirty)), 0)
	end
	if got.schema ~= GATE_SCHEMA or got.commit ~= GOOD_COMMIT or got.sourceHash ~= GOOD_SOURCE_HASH then
		error(("the evidence binding reads %s %s %s"):format(str(got.schema), str(got.commit), str(got.sourceHash)), 0)
	end
end

return {
	CREATED_ASSET = CREATED_ASSET,
	argumentsFor = argumentsFor,
	baseConfig = baseConfig,
	canned = canned,
	gateAcceptance = gateAcceptance,
	gateBuild = gateBuild,
	gateDocument = gateDocument,
	invoke = invoke,
	noRefusals = noRefusals,
	readEvidence = readEvidence,
	real = real,
	revisionOf = revisionOf,
	storedReceipts = storedReceipts,
	studioCase = studioCase,
	versionsPage = versionsPage,
	workspace = workspace,
}
