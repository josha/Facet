--!strict
local stringext = require("@std/stringext")
local Assets = require("../lib/assets")
local Cli = require("../lib/cli")
local Files = require("../lib/files")
local Hash = require("../lib/hash")
local Json = require("../lib/json")
local Model = require("../lib/model")
local Rule = require("../lib/rule")
local Run = require("../lib/run")
local purity = require("../checks/library_purity")
local Receipts = require("./package_receipts")
local VerdictPart = require("./package_verdict")
type Facts = Receipts.Facts
type Verdict = Receipts.Verdict
type Environment = Receipts.Environment

local CANARY = Receipts.CANARY
local RBXM_CONTENT_TYPE = Receipts.RBXM_CONTENT_TYPE
local RECEIPT_SCHEMA = Receipts.RECEIPT_SCHEMA
local GATE_SCHEMA = Receipts.GATE_SCHEMA
local REDACTED = Receipts.REDACTED
local GUARDS = Receipts.GUARDS
local raw = Receipts.raw
local truthy = Receipts.truthy
local str = Receipts.str
local prefix = Receipts.prefix
local lastSegment = Receipts.lastSegment
local semver = Receipts.semver
local compareVersions = Receipts.compareVersions
local nowIso = Receipts.nowIso
local ordered = Receipts.ordered
local git = Receipts.git
local porcelain = Receipts.porcelain
local readGateEvidence = Receipts.readGateEvidence
local loadConfig = Receipts.loadConfig
local saveConfig = Receipts.saveConfig
local latestReceipt = Receipts.latestReceipt
local inspectTree = VerdictPart.inspectTree
local shown = VerdictPart.shown

local function printVerdicts(say: (string) -> (), verdict: Verdict)
	say("")
	say("GUARDS")
	local codes: { [string]: boolean } = {}
	for _, refusal in verdict.refusals do
		codes[refusal.code] = true
	end
	for _, guard in GUARDS do
		local label, code = guard[1], guard[2]
		local mark = if codes[code] then "REFUSE" elseif verdict.evaluated[code] then "  ok  " else " n/a  "
		say(("  [%s] %s"):format(mark, label))
	end
	say("")
	if #verdict.refusals > 0 then
		say(("REFUSALS (%d)"):format(#verdict.refusals))
		for _, refusal in verdict.refusals do
			say(("  - %s: %s"):format(refusal.code, refusal.message))
		end
	else
		local count = 0
		for _ in verdict.evaluated do
			count += 1
		end
		say(("REFUSALS (0) — %d guard(s) evaluated, all passed"):format(count))
	end
end

local function describeRequest(env: Environment, method: string, path: string, request: Json.Object, file: string)
	local say = env.say
	say("")
	say("REQUEST THAT WOULD BE SENT")
	say(("  %s %s%s"):format(method, Assets.BASE, path))
	say(("  headers: %s, Accept: application/json"):format(REDACTED))
	say("  body: multipart/form-data")
	say(("    part 'request'     (application/json): %s"):format(Json.encode(request)))
	say(
		("    part 'fileContent' (%s): %s (%d bytes, sha256 %s) — contents not shown"):format(
			RBXM_CONTENT_TYPE,
			shown(env, file),
			Files.size(file),
			Hash.sha256(Files.read(file))
		)
	)
end

local function creationContext(config: Json.Object): Json.Object
	local creator = Json.field(config, "creator")
	local kind, id = Json.field(creator, "type"), Json.field(creator, "id")
	local inner = Json.object()
	if not truthy(kind) or not truthy(id) then
		Json.set(inner, "<userId or groupId>", "<unset — owner checkpoint>")
	else
		Json.set(inner, if kind == "user" then "userId" else "groupId", str(id))
	end
	return ordered({ { "creator", inner } })
end

type ReceiptInput = {
	operationPath: string?,
	assetRevision: Json.Object,
	moderation: unknown,
	actor: string,
}

local function recordRelease(env: Environment, config: Json.Object, facts: Facts, input: ReceiptInput): number
	local version = str(facts.sourceVersion)
	local commit = str(facts.headCommit)
	local gate = facts.gate
	local operationId = lastSegment(input.operationPath or "")
	local receipt = ordered({
		{ "schema", RECEIPT_SCHEMA },
		{ "version", version },
		{ "sourceCommit", commit },
		{ "sourceHash", facts.sourceHash },
		{ "artifactSha256", if facts.manifest then facts.manifest.artifactSha256 else nil },
		{ "assetId", Json.field(config, "assetId") },
		{ "operationId", if operationId ~= "" then operationId else nil },
		{ "operationPath", input.operationPath },
		{ "assetRevision", input.assetRevision },
		{ "moderation", input.moderation },
		{ "publishedAt", nowIso() },
		{ "actor", input.actor },
		{ "route", Json.field(config, "route") },
		{ "toolchain", env.toolchain() },
		{
			"gateRun",
			ordered({
				{ "schema", if gate then gate.schema else nil },
				{ "tier", if gate then gate.tier else nil },
				{ "status", if gate then gate.status else nil },
				{ "commit", if gate then gate.commit else nil },
				{ "treeDirty", if gate then gate.treeDirty else nil },
				{ "sourceHash", if gate then gate.sourceHash else nil },
				{ "completedAt", if gate then gate.completedAt else nil },
				{ "runId", if gate then gate.runId else nil },
			}),
		},
		{
			"studio_verification",
			ordered({ { "status", "pending" }, { "by", nil }, { "date", nil }, { "notes", nil } }),
		},
	})
	Files.makeDirectory(env.receipts)
	local path = Files.join(env.receipts, ("%s-%s.json"):format(version, string.sub(commit, 1, 7)))
	Files.writeAtomic(path, Json.pretty(receipt))
	local versions = Json.arrayField(config, "versions")
	if versions == nil then
		local fresh = Json.array()
		Json.set(config, "versions", fresh)
		versions = fresh
	end
	assert(versions ~= nil)
	table.insert(
		versions,
		ordered({
			{ "version", Json.field(receipt, "version") },
			{ "sourceCommit", Json.field(receipt, "sourceCommit") },
			{ "assetRevision", Json.field(Json.field(receipt, "assetRevision"), "revisionId") },
			{ "publishedAt", Json.field(receipt, "publishedAt") },
		})
	)
	saveConfig(env.config, config)
	env.say("  receipt " .. shown(env, path))
	return 0
end

local function cmdStage(env: Environment, invocation: Cli.Invocation): number
	local quiet = Cli.switch(invocation, "quiet")
	local staged = Model.stage(env.root, Cli.flag(invocation, "out"), quiet)
	if not quiet then
		env.say("staged " .. shown(env, staged.path))
	end
	return 0
end

local function cmdManifest(env: Environment, invocation: Cli.Invocation): number
	local model, artifact, out =
		Cli.flag(invocation, "model"), Cli.flag(invocation, "artifact"), Cli.flag(invocation, "out")
	if model == nil or artifact == nil or out == nil then
		local missing: { string } = {}
		for _, name in { "model", "artifact", "out" } do
			if Cli.flag(invocation, name) == nil then
				table.insert(missing, "--" .. name)
			end
		end
		env.say("package manifest: the following arguments are required: " .. table.concat(missing, ", "))
		return 2
	end
	local manifest = Model.writeManifest(env.root, model, artifact, out)
	env.say(
		("manifest %s: %d instances (%d modules), body %s"):format(
			shown(env, out),
			manifest.instanceCount,
			manifest.moduleCount,
			string.sub(manifest.bodyHash, 1, 12)
		)
	)
	return 0
end

local function cmdBuild(env: Environment, invocation: Cli.Invocation): (number, Model.Manifest?)
	local built, message, manifest =
		Model.build({ output = env.model, publisher = Cli.switch(invocation, "publisher"), root = env.root })
	env.say(message)
	if not built then
		return 2, nil
	end
	if manifest == nil then
		env.say("package build: the builder produced no manifest")
		return 1, nil
	end
	env.say(
		("  version %s  commit %s\n  sourceHash   %s\n  artifactSha  %s\n  manifest     %s instances, %s modules, body %s"):format(
			manifest.version,
			manifest.sourceCommit,
			manifest.sourceHash,
			manifest.artifactSha256,
			str(manifest.instanceCount),
			str(manifest.moduleCount),
			manifest.bodyHash
		)
	)
	return 0, manifest
end

local function cmdStatus(env: Environment): number
	local say = env.say
	local manifest = env.build(false)
	local config = loadConfig(env.config)
	local receipt = latestReceipt(env.receipts)
	local dirty = porcelain(env.root)
	say("package status")
	say("  route            " .. str(raw(config, "route")))
	say("  version          " .. manifest.version)
	say("  commit           " .. manifest.sourceCommit)
	say("  sourceHash       " .. manifest.sourceHash)
	say("  artifactSha256   " .. manifest.artifactSha256)
	local assetId = raw(config, "assetId")
	say("  assetId          " .. (if truthy(assetId) then str(assetId) else "(unset — owner checkpoint)"))
	say("  creator          " .. str(raw(config, "creator")))
	say("  working tree     " .. (if dirty ~= "" then "DIRTY" else "clean"))
	if dirty ~= "" then
		local lines = Files.lines(dirty)
		for index = 1, math.min(#lines, 10) do
			say("                   " .. stringext.trim(lines[index]))
		end
	end
	if receipt == nil then
		say("  last receipt     (none — nothing has ever been published)")
		say("  drift            n/a")
	else
		local drift = raw(receipt, "sourceHash") ~= manifest.sourceHash
		local commit = raw(receipt, "sourceCommit")
		say(
			("  last receipt     %s @ %s (%s)"):format(
				str(raw(receipt, "version")),
				if commit == nil then "" else prefix(commit, 7),
				str(raw(receipt, "publishedAt"))
			)
		)
		say("  drift            " .. (if drift then "YES — source has changed since the last publish" else "no"))
		local last, current = semver(raw(receipt, "version")), semver(manifest.version)
		if last ~= nil and current ~= nil then
			local order = compareVersions(current, last)
			if order > 0 then
				say(("  semver           advanced %s -> %s"):format(str(raw(receipt, "version")), manifest.version))
			elseif order == 0 then
				local same = raw(receipt, "sourceHash") == manifest.sourceHash
				say(
					("  semver           NOT advanced (still %s, %s)"):format(
						manifest.version,
						if same then "same source" else "DIFFERENT SOURCE — republishing this version is refused"
					)
				)
			else
				say(("  semver           BEHIND the last receipt (%s)"):format(str(raw(receipt, "version"))))
			end
		end
		local studio = Json.field(receipt, "studio_verification")
		local status = raw(studio, "status")
		say(
			"  studio check     "
				.. str(status)
				.. (
					if status == "verified"
						then (" by %s on %s"):format(str(raw(studio, "by")), str(raw(studio, "date")))
						else ""
				)
		)
	end
	local changelog = Files.join(env.root, "CHANGELOG.md")
	if Files.isFile(changelog) then
		local mentioned = string.find(Files.text(changelog), manifest.version, 1, true) ~= nil
		say(("  changelog        %s %s"):format(if mentioned then "mentions" else "DOES NOT mention", manifest.version))
	else
		say("  changelog        (CHANGELOG.md not present yet)")
	end
	local gate = readGateEvidence(env.gate)
	if gate == nil then
		local detail = if Files.isFile(env.gate)
			then "present but carries no readable Verify gate outcome"
			else "absent"
		say(("  gate evidence    %s (%s)"):format(detail, shown(env, env.gate)))
	else
		local agrees = gate.schema == GATE_SCHEMA
			and gate.tier == "release"
			and gate.status == "PASS"
			and gate.treeDirty == false
			and gate.commit == git(env.root, { "rev-parse", "HEAD" })
			and gate.sourceHash == manifest.sourceHash
		say(
			("  gate evidence    %s/%s at %s, %s"):format(
				str(gate.tier),
				str(gate.status),
				prefix(gate.commit, 7),
				if agrees then "attests this tree" else "DOES NOT attest this tree"
			)
		)
	end
	return 0
end

local function indented(say: (string) -> (), text: string)
	local stripped = stringext.trim(text)
	if stripped == "" then
		return
	end
	for _, line in Files.lines(stripped) do
		say("         " .. line)
	end
end

local function cmdVerify(env: Environment, invocation: Cli.Invocation, built: Model.Manifest?): number
	local say = env.say
	say("package verify")
	local failures: { string } = {}
	local manifest = built or env.build(false)
	say(("  [ ok ] build: %d instances, %d modules"):format(manifest.instanceCount, manifest.moduleCount))

	local problems, counts = inspectTree(env.root, manifest)
	if #problems > 0 then
		table.insert(failures, "tree inspection")
		say(("  [FAIL] tree inspection: %d problem(s)"):format(#problems))
		for _, problem in problems do
			say("         - " .. problem)
		end
	else
		say(
			("  [ ok ] tree inspection: %d modules, %d folders and the %d-instance Distribution subtree present, nothing else"):format(
				counts.modules,
				counts.folders,
				counts.required
			)
		)
	end

	local work = Files.temporaryDirectory("facet-stage-")
	local staged = Model.stage(env.root, work, true)
	Files.remove(work)
	if #staged.placeholders > 0 then
		say("  [warn] distribution notices: placeholder text for " .. table.concat(staged.placeholders, ", "))
	else
		say("  [ ok ] distribution notices: LICENSE and THIRD_PARTY_NOTICES copied from the root files")
	end

	local findings = purity.checkModel(Rule.context(env.root), Files.read(env.xml))
	if #findings == 0 then
		say("  [ ok ] library purity")
	else
		table.insert(failures, "library purity")
		say("  [FAIL] library purity")
		say(("         %s: %d problem(s)"):format(purity.name, #findings))
		for _, finding in findings do
			say("           - " .. finding)
		end
	end

	if Cli.switch(invocation, "skip-canary") then
		say("  [skip] packaged-consumer canary (--skip-canary)")
	else
		local canary = Run.capture({ Run.lute(), "run", CANARY }, { cwd = env.root })
		indented(say, canary.stdout .. canary.stderr)
		if canary.ok then
			say("  [ ok ] packaged-consumer canary")
		else
			table.insert(failures, "packaged-consumer canary")
			say("  [FAIL] packaged-consumer canary")
		end
	end

	say("")
	if #failures > 0 then
		say(("package verify: FAIL (%s)"):format(table.concat(failures, ", ")))
		return 1
	end
	say("package verify: PASS")
	return 0
end

export type Preamble = {
	config: Json.Object,
	route: string,
	apiKey: string?,
	facts: Facts,
	verdict: Verdict,
}

return {
	cmdBuild = cmdBuild,
	cmdManifest = cmdManifest,
	cmdStage = cmdStage,
	cmdStatus = cmdStatus,
	cmdVerify = cmdVerify,
	creationContext = creationContext,
	describeRequest = describeRequest,
	printVerdicts = printVerdicts,
	recordRelease = recordRelease,
}
