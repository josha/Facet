--!strict
local stringext = require("@std/stringext")
local Assets = require("../lib/assets")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Model = require("../lib/model")
local Run = require("../lib/run")

local USAGE = [[usage: lute run tools/facet package <command> [options]

The maintainer interface to Facet's Roblox Package release channel. Git is
canonical: the version, the commit and the source hash come from the repository.

commands:
  stage [--out DIR] [--quiet]                    stage the Distribution folder
  manifest --model XML --artifact FILE --out M   write the semantic manifest
  build [--publisher] [--verify]                 rebuild build/Facet.rbxm and its manifest; --verify also inspects the package
  status                                         this tree against the last receipt
  verify [--skip-canary]                         build, tree inspection, purity, packaged canary
  create [release options]                       mint the asset (DRY RUN unless --confirm)
  publish [release options]                      push a revision (DRY RUN unless --confirm)
  rollback                                       print both rollback procedures; never uploads
  stamp --receipt R --studio-verified [--by NAME] [--notes TEXT]
  source-hash                                    print the source hash of src/
  --selftest                                     prove every refusal and drive a fake transport

release options: --confirm --route studio|open-cloud --allow-route-override
  --version X.Y.Z --commit SHA --asset-id ID --creator-id ID --creator-type user|group
  --actor NAME --baseline-revision N --timeout SECONDS --poll SECONDS
global options: --config PATH --receipts DIR

ROBLOX_API_KEY is read from the environment only. It is never printed or written.
Exit codes: 0 success (a dry run included), 1 a refusal or a failed check,
2 an environment failure or a usage error.]]

local CANARY = "tools/engine/package_canary.luau"
local DEFAULT_CONFIG = "package/facet-package.json"
local DEFAULT_RECEIPTS = "package/receipts"
local GATE_EVIDENCE = "artifacts/verify/native/gate/latest.json"
local RBXM_CONTENT_TYPE = "model/x-rbxm"
local ASSET_TYPE = "Model"
local RECEIPT_SCHEMA = "facet-package-receipt/1"
local GATE_SCHEMA = "verify-gate/1"
local GATE_ID = "facet"
local REDACTED = "x-api-key: <redacted — never printed>"
local UNSET_ASSET = "<assetId — unset until create>"

local FORBIDDEN_SEGMENTS: { [string]: boolean } = {
	tests = true,
	examples = true,
	vendor = true,
	bench = true,
	spikes = true,
}
local FORBIDDEN_SUBSTRINGS: { string } = { "fusion_adapter", "imperative", ".verify" }
local APPROVED_MODERATION: { [string]: boolean } = { Approved = true, MODERATION_STATE_APPROVED = true }
local REQUIRED_DISTRIBUTION: { { string } } = {
	{ "Facet/Distribution", "Folder" },
	{ "Facet/Distribution/LICENSE", "StringValue" },
	{ "Facet/Distribution/THIRD_PARTY_NOTICES", "StringValue" },
}

local GUARDS: { { string } } = {
	{ "api key present (environment only)", "api-key-missing" },
	{ "working tree clean", "dirty-tree" },
	{ "--commit == HEAD", "commit-mismatch" },
	{ "--version == Facet.VERSION", "version-mismatch" },
	{ "fresh build matches the recorded manifest", "build-drift" },
	{ "creator configured", "creator-unset" },
	{ "creator argument matches config", "creator-mismatch" },
	{ "create only when no asset id exists", "asset-id-present" },
	{ "publish only when an asset id exists", "asset-id-missing" },
	{ "asset id argument matches config", "asset-id-mismatch" },
	{ "route override acknowledged", "route-override" },
	{ "release-gate evidence present", "gate-evidence-missing" },
	{ "release-gate evidence schema", "gate-evidence-schema" },
	{ "release-gate evidence is a release run", "gate-evidence-tier" },
	{ "release-gate evidence green", "gate-evidence-failed" },
	{ "release-gate ran on a clean tree", "gate-evidence-dirty" },
	{ "release-gate evidence attests this commit", "gate-evidence-commit" },
	{ "release-gate evidence attests this source", "gate-evidence-source" },
	{ "no operation in flight", "operation-in-flight" },
	{ "cloud revision not ahead of the receipts", "cloud-revision-newer" },
	{ "VERSION advanced under semver", "version-not-advanced" },
	{ "VERSION not reused with different source", "version-hash-conflict" },
	{ "moderation approved", "moderation-not-approved" },
}

export type Gate = {
	schema: unknown,
	tier: unknown,
	status: unknown,
	commit: unknown,
	treeDirty: unknown,
	sourceHash: unknown,
	completedAt: unknown,
	runId: unknown?,
}

type Creator = { type: unknown, id: unknown }

export type Cloud = { revisionId: unknown, revisionCreateTime: unknown }

export type Facts = {
	op: string,
	apiKeyPresent: boolean,
	gitDirty: boolean,
	argCommit: string?,
	headCommit: string?,
	argVersion: string?,
	sourceVersion: string?,
	sourceHash: string?,
	freshBuildHash: string?,
	manifestHash: string?,
	configCreator: Creator,
	argCreatorType: string?,
	argCreatorId: unknown?,
	configAssetId: unknown?,
	argAssetId: unknown?,
	configRoute: string,
	argRoute: string?,
	allowRouteOverride: boolean,
	gate: Gate?,
	gatePath: string,
	latestReceipt: Json.Object?,
	cloudRevision: Cloud?,
	moderation: unknown?,
	manifest: Model.Manifest?,
}

export type Refusal = { code: string, message: string }

export type Verdict = { refusals: { Refusal }, evaluated: { [string]: boolean } }

export type Decide = (Facts) -> Verdict

export type Arguments = {
	confirm: boolean,
	route: string?,
	allowRouteOverride: boolean,
	version: string?,
	commit: string?,
	assetId: string?,
	creatorId: string?,
	creatorType: string?,
	actor: string?,
	baselineRevision: string?,
	timeout: number,
	poll: number,
}

export type Environment = {
	root: string,
	config: string,
	receipts: string,
	gate: string,
	model: string,
	xml: string,
	manifest: string,
	publisher: string,
	transport: Assets.Transport,
	decide: Decide,
	apiKey: () -> string?,
	build: (publisher: boolean) -> Model.Manifest,
	toolchain: () -> Json.Object,
	clock: Assets.Clock,
	say: (string) -> (),
}

export type Stored = { path: string, receipt: Json.Object }

local stopCode = 1

local function stop(code: number, message: string?): never
	stopCode = code
	error(message or "", 0)
end

local function guarded(say: (string) -> (), body: () -> number): number
	stopCode = 1
	local ok, result = pcall(body)
	if ok then
		return result
	end
	local message = tostring(result)
	if message ~= "" then
		say(message)
	end
	return stopCode
end

local function nullable(value: unknown): unknown
	if value == nil then
		return Json.null
	end
	return value
end

local function raw(value: unknown, key: string): unknown
	local object = Json.asObject(value)
	if object == nil then
		return nil
	end
	return object[key]
end

local function truthy(value: unknown): boolean
	if value == nil or value == false or value == 0 or value == "" or Json.isNull(value) then
		return false
	end
	if type(value) == "table" then
		return next(value) ~= nil
	end
	return true
end

local function quoted(text: string): string
	local quote = if string.find(text, "'", 1, true) ~= nil and string.find(text, '"', 1, true) == nil then '"' else "'"
	local escaped = string.gsub(text, "[%c\\'\"]", function(char: string): string
		if char == "\\" then
			return "\\\\"
		elseif char == quote then
			return "\\" .. char
		elseif char == "'" or char == '"' then
			return char
		elseif char == "\n" then
			return "\\n"
		elseif char == "\r" then
			return "\\r"
		elseif char == "\t" then
			return "\\t"
		end
		return ("\\x%02x"):format(string.byte(char))
	end)
	return quote .. escaped .. quote
end

local repr: (unknown) -> string

local function str(value: unknown): string
	if value == nil or Json.isNull(value) then
		return "None"
	elseif value == true then
		return "True"
	elseif value == false then
		return "False"
	elseif type(value) == "number" then
		if value == math.floor(value) and math.abs(value) < 2 ^ 53 then
			return ("%d"):format(value)
		end
		return tostring(value)
	elseif type(value) == "string" then
		return value
	end
	return repr(value)
end

repr = function(value: unknown): string
	if type(value) == "string" then
		return quoted(value)
	end
	local object = Json.asObject(value)
	if object ~= nil then
		local parts: { string } = {}
		for _, key in Json.keys(object) do
			table.insert(parts, quoted(key) .. ": " .. repr(object[key]))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	local array = Json.asArray(value)
	if array ~= nil then
		local parts: { string } = {}
		for _, item in array do
			table.insert(parts, repr(item))
		end
		return "[" .. table.concat(parts, ", ") .. "]"
	end
	return str(value)
end

local function prefix(value: unknown, length: number): string
	return string.sub(str(value), 1, length)
end

local function lastSegment(value: string): string
	local segments = string.split(value, "/")
	return segments[#segments]
end

local function semver(value: unknown): { number }?
	local text = if truthy(value) then str(value) else ""
	local major, minor, patch = string.match(text, "^(%d+)%.(%d+)%.(%d+)")
	if major == nil or minor == nil or patch == nil then
		return nil
	end
	return { tonumber(major) or 0, tonumber(minor) or 0, tonumber(patch) or 0 }
end

local function compareVersions(left: { number }, right: { number }): number
	for index = 1, 3 do
		if left[index] ~= right[index] then
			return if left[index] < right[index] then -1 else 1
		end
	end
	return 0
end

local function nowIso(): string
	return os.date("!%Y-%m-%dT%H:%M:%SZ")
end

local function ordered(entries: { { unknown } }): Json.Object
	local object = Json.object()
	for _, entry in entries do
		local key = entry[1]
		if type(key) == "string" then
			Json.set(object, key, nullable(entry[2]))
		end
	end
	return object
end

local function git(root: string, arguments: { string }): string
	local result = Run.git(arguments, root)
	if not result.ok then
		stop(1, ("package: git %s failed: %s"):format(table.concat(arguments, " "), stringext.trim(result.stderr)))
	end
	return stringext.trim(result.stdout)
end

local function porcelain(root: string, paths: { string }?): string
	local arguments = { "status", "--porcelain" }
	if paths ~= nil and #paths > 0 then
		table.insert(arguments, "--")
		for _, path in paths do
			table.insert(arguments, path)
		end
	end
	return git(root, arguments)
end

local function versionOf(tool: string): string
	local result = Run.capture({ tool, "--version" })
	local out = stringext.trim(result.stdout)
	if out ~= "" then
		return out
	end
	local err = stringext.trim(result.stderr)
	if err ~= "" and string.sub(err, 1, 16) ~= "could not start " then
		return err
	end
	return "unknown"
end

local function toolchain(): Json.Object
	return ordered({ { "rojo", versionOf("rojo") }, { "lute", versionOf("lute") } })
end

local function readGateEvidence(path: string): Gate?
	if not Files.isFile(path) then
		return nil
	end
	local decoded, problem = Json.tryDecode(Files.read(path))
	if problem ~= nil then
		return nil
	end
	local outcome = Json.asObject(decoded)
	if outcome == nil then
		return nil
	end
	local acceptance = Json.objectField(outcome, "acceptance")
	local build = Json.objectField(outcome, "build")
	if acceptance == nil or build == nil or Json.field(outcome, "gate") ~= GATE_ID then
		return nil
	end
	return {
		schema = "verify-gate/" .. str(raw(outcome, "schemaVersion")),
		tier = if Json.field(acceptance, "complete") == true then "release" else "selected",
		status = if Json.field(acceptance, "releasable") == true then "PASS" else str(raw(acceptance, "verdict")),
		commit = Json.field(build, "commit"),
		treeDirty = Json.field(build, "clean") ~= true,
		sourceHash = Json.field(build, "digest"),
		completedAt = os.date("!%Y-%m-%dT%H:%M:%SZ", math.floor(Files.modifiedSeconds(path))),
		runId = Json.field(outcome, "runId"),
	}
end

local function loadConfig(path: string): Json.Object
	if not Files.isFile(path) then
		stop(1, "package: no config at " .. path)
	end
	local decoded, problem = Json.tryDecode(Files.read(path))
	if problem ~= nil then
		stop(1, ("package: %s is not JSON: %s"):format(path, problem))
	end
	local config = Json.asObject(decoded)
	if config == nil then
		return stop(1, ("package: %s is not a JSON object"):format(path))
	end
	return config
end

local function saveConfig(path: string, config: Json.Object)
	Files.writeAtomic(path, Json.pretty(config))
end

local function receipts(directory: string): { Stored }
	local found: { Stored } = {}
	for _, entry in Files.list(directory) do
		if string.sub(entry.name, -5) ~= ".json" then
			continue
		end
		local path = Files.join(directory, entry.name)
		if not Files.isFile(path) then
			continue
		end
		local decoded, problem = Json.tryDecode(Files.read(path))
		local receipt = Json.asObject(decoded)
		if problem == nil and receipt ~= nil then
			table.insert(found, { path = path, receipt = receipt })
		end
	end
	local order: { [Stored]: number } = {}
	for index, stored in found do
		order[stored] = index
	end
	local function published(stored: Stored): string
		local value = raw(stored.receipt, "publishedAt")
		return if truthy(value) then str(value) else ""
	end
	table.sort(found, function(left: Stored, right: Stored): boolean
		local a, b = published(left), published(right)
		if a ~= b then
			return a < b
		end
		return order[left] < order[right]
	end)
	return found
end

local function latestReceipt(directory: string): Json.Object?
	local found = receipts(directory)
	if #found == 0 then
		return nil
	end
	return found[#found].receipt
end

return {
	APPROVED_MODERATION = APPROVED_MODERATION,
	ASSET_TYPE = ASSET_TYPE,
	CANARY = CANARY,
	DEFAULT_CONFIG = DEFAULT_CONFIG,
	DEFAULT_RECEIPTS = DEFAULT_RECEIPTS,
	FORBIDDEN_SEGMENTS = FORBIDDEN_SEGMENTS,
	FORBIDDEN_SUBSTRINGS = FORBIDDEN_SUBSTRINGS,
	GATE_EVIDENCE = GATE_EVIDENCE,
	GATE_ID = GATE_ID,
	GATE_SCHEMA = GATE_SCHEMA,
	GUARDS = GUARDS,
	RBXM_CONTENT_TYPE = RBXM_CONTENT_TYPE,
	RECEIPT_SCHEMA = RECEIPT_SCHEMA,
	REDACTED = REDACTED,
	REQUIRED_DISTRIBUTION = REQUIRED_DISTRIBUTION,
	UNSET_ASSET = UNSET_ASSET,
	USAGE = USAGE,
	compareVersions = compareVersions,
	git = git,
	guarded = guarded,
	lastSegment = lastSegment,
	latestReceipt = latestReceipt,
	loadConfig = loadConfig,
	nowIso = nowIso,
	nullable = nullable,
	ordered = ordered,
	porcelain = porcelain,
	prefix = prefix,
	raw = raw,
	readGateEvidence = readGateEvidence,
	receipts = receipts,
	repr = repr,
	saveConfig = saveConfig,
	semver = semver,
	stop = stop,
	str = str,
	toolchain = toolchain,
	truthy = truthy,
}
