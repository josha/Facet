--!strict
local Assets = require("../lib/assets")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Model = require("../lib/model")
local Receipts = require("./package_receipts")
type Cloud = Receipts.Cloud
type Facts = Receipts.Facts
type Refusal = Receipts.Refusal
type Verdict = Receipts.Verdict
type Arguments = Receipts.Arguments
type Environment = Receipts.Environment

local GATE_SCHEMA = Receipts.GATE_SCHEMA
local FORBIDDEN_SEGMENTS = Receipts.FORBIDDEN_SEGMENTS
local FORBIDDEN_SUBSTRINGS = Receipts.FORBIDDEN_SUBSTRINGS
local APPROVED_MODERATION = Receipts.APPROVED_MODERATION
local REQUIRED_DISTRIBUTION = Receipts.REQUIRED_DISTRIBUTION
local raw = Receipts.raw
local truthy = Receipts.truthy
local repr = Receipts.repr
local str = Receipts.str
local semver = Receipts.semver
local compareVersions = Receipts.compareVersions
local git = Receipts.git
local porcelain = Receipts.porcelain
local readGateEvidence = Receipts.readGateEvidence
local latestReceipt = Receipts.latestReceipt

local function decide(facts: Facts): Verdict
	local refusals: { Refusal } = {}
	local evaluated: { [string]: boolean } = {}
	local function mark(...: string)
		for _, code in { ... } do
			evaluated[code] = true
		end
	end
	local function refuse(code: string, message: string)
		evaluated[code] = true
		table.insert(refusals, { code = code, message = message })
	end

	mark("api-key-missing", "dirty-tree", "commit-mismatch", "version-mismatch", "build-drift", "creator-unset")
	if not facts.apiKeyPresent then
		refuse(
			"api-key-missing",
			"ROBLOX_API_KEY is not set in the environment. It is read from the environment ONLY — never a keys file, never a cookie — and it is never printed or written to a receipt."
		)
	end

	if facts.gitDirty then
		refuse("dirty-tree", "the working tree has uncommitted changes; a release must be an exact commit")
	end

	local argCommit = facts.argCommit
	if not truthy(argCommit) then
		refuse("commit-mismatch", "--commit <sha> is required and must equal HEAD")
	elseif argCommit ~= facts.headCommit then
		refuse("commit-mismatch", ("--commit %s is not HEAD (%s)"):format(str(argCommit), str(facts.headCommit)))
	end

	local argVersion = facts.argVersion
	if not truthy(argVersion) then
		refuse("version-mismatch", "--version <x.y.z> is required and must equal Facet.VERSION")
	elseif argVersion ~= facts.sourceVersion then
		refuse(
			"version-mismatch",
			("--version %s is not Facet.VERSION (%s)"):format(str(argVersion), str(facts.sourceVersion))
		)
	end

	if facts.manifestHash == nil then
		refuse(
			"build-drift",
			"there is no build/Facet.manifest.json to compare against; run `lute run tools/facet package build` (or `verify`) so there is a recorded build of this tree"
		)
	elseif facts.freshBuildHash ~= facts.manifestHash then
		refuse(
			"build-drift",
			("a fresh build hashes %s but build/Facet.manifest.json records %s; the recorded manifest is stale"):format(
				str(facts.freshBuildHash),
				str(facts.manifestHash)
			)
		)
	end

	local creator = facts.configCreator
	if not truthy(creator.type) or not truthy(creator.id) then
		refuse("creator-unset", "package/facet-package.json has no creator; it is filled at the owner checkpoint")
	else
		if truthy(facts.argCreatorType) or truthy(facts.argCreatorId) then
			mark("creator-mismatch")
		end
		if truthy(facts.argCreatorType) and facts.argCreatorType ~= creator.type then
			refuse(
				"creator-mismatch",
				("--creator-type %s != configured %s"):format(str(facts.argCreatorType), str(creator.type))
			)
		end
		if truthy(facts.argCreatorId) and str(facts.argCreatorId) ~= str(creator.id) then
			refuse(
				"creator-mismatch",
				("--creator-id %s != configured %s"):format(str(facts.argCreatorId), str(creator.id))
			)
		end
	end

	local configAsset = facts.configAssetId
	local argAsset = facts.argAssetId
	if facts.op == "create" then
		mark("asset-id-present")
		if truthy(configAsset) then
			refuse(
				"asset-id-present",
				("package/facet-package.json already records assetId %s; create is one-time. Use publish to push a revision."):format(
					str(configAsset)
				)
			)
		end
	else
		mark("asset-id-missing")
		if not truthy(configAsset) then
			refuse("asset-id-missing", "package/facet-package.json records no assetId; run create first")
		elseif truthy(argAsset) then
			mark("asset-id-mismatch")
			if str(argAsset) ~= str(configAsset) then
				refuse("asset-id-mismatch", ("--asset-id %s != configured %s"):format(str(argAsset), str(configAsset)))
			end
		end
	end

	local argRoute = facts.argRoute
	if truthy(argRoute) and argRoute ~= facts.configRoute then
		mark("route-override")
		if not facts.allowRouteOverride then
			refuse(
				"route-override",
				("--route %s overrides the configured route %s; the configured route is explicit. Pass --allow-route-override to mean it."):format(
					str(argRoute),
					str(facts.configRoute)
				)
			)
		end
	end

	local gate = facts.gate
	mark("gate-evidence-missing")
	if gate == nil then
		refuse(
			"gate-evidence-missing",
			("no usable release-gate evidence at %s — the file must exist and carry a Verify gate outcome with its build binding; the release tier must run first"):format(
				facts.gatePath
			)
		)
	else
		mark(
			"gate-evidence-schema",
			"gate-evidence-tier",
			"gate-evidence-failed",
			"gate-evidence-dirty",
			"gate-evidence-source"
		)
		if gate.schema ~= GATE_SCHEMA then
			refuse(
				"gate-evidence-schema",
				("release-gate evidence declares schema %s, not %s"):format(repr(gate.schema), repr(GATE_SCHEMA))
			)
		end
		if gate.tier ~= "release" then
			refuse(
				"gate-evidence-tier",
				("release-gate evidence is for tier %s; only a `release` run authorizes a publish"):format(
					repr(gate.tier)
				)
			)
		end
		if gate.status ~= "PASS" then
			refuse("gate-evidence-failed", ("release-gate evidence status is %s, not PASS"):format(repr(gate.status)))
		end
		if gate.treeDirty ~= false then
			refuse(
				"gate-evidence-dirty",
				("release-gate evidence records treeDirty=%s; the gate must have run on a clean tree for its result to describe this commit"):format(
					repr(gate.treeDirty)
				)
			)
		end
		if truthy(argCommit) and argCommit == facts.headCommit then
			mark("gate-evidence-commit")
			if gate.commit ~= argCommit then
				refuse(
					"gate-evidence-commit",
					("release-gate evidence attests commit %s, not the %s being released"):format(
						str(gate.commit),
						str(argCommit)
					)
				)
			end
		end
		if gate.sourceHash ~= facts.sourceHash then
			refuse(
				"gate-evidence-source",
				("release-gate evidence attests source hash %s, but this tree hashes %s"):format(
					str(gate.sourceHash),
					str(facts.sourceHash)
				)
			)
		end
	end

	local receipt = facts.latestReceipt
	if truthy(receipt) then
		mark("operation-in-flight")
	end
	if
		receipt ~= nil
		and truthy(receipt)
		and truthy(raw(receipt, "operationPath"))
		and not truthy(raw(receipt, "assetRevision"))
	then
		refuse(
			"operation-in-flight",
			("receipt for %s records operation %s with no assetRevision; resolve that operation before starting another"):format(
				str(raw(receipt, "version")),
				str(raw(receipt, "operationPath"))
			)
		)
	end

	local cloud = facts.cloudRevision
	if cloud ~= nil and receipt ~= nil and truthy(receipt) then
		mark("cloud-revision-newer")
		local known = Json.field(Json.field(receipt, "assetRevision"), "revisionId")
		local seen = if Json.isNull(cloud.revisionId) then nil else cloud.revisionId
		if known == nil or (seen ~= nil and str(seen) ~= str(known)) then
			refuse(
				"cloud-revision-newer",
				("the cloud asset is at revision %s but the newest receipt knows %s; something published outside this tool"):format(
					str(seen),
					str(known)
				)
			)
		end
	end

	if receipt ~= nil and truthy(receipt) then
		local last = semver(raw(receipt, "version"))
		local current = semver(facts.sourceVersion)
		if last ~= nil and current ~= nil then
			mark("version-not-advanced", "version-hash-conflict")
			local order = compareVersions(current, last)
			if order < 0 then
				refuse(
					"version-not-advanced",
					("VERSION %s is behind the last receipt's %s"):format(
						str(facts.sourceVersion),
						str(raw(receipt, "version"))
					)
				)
			elseif order == 0 then
				if raw(receipt, "sourceHash") ~= facts.sourceHash then
					refuse(
						"version-hash-conflict",
						("VERSION %s was already published from source hash %s; this tree hashes %s"):format(
							str(facts.sourceVersion),
							str(raw(receipt, "sourceHash")),
							str(facts.sourceHash)
						)
					)
				else
					refuse(
						"version-not-advanced",
						("VERSION %s did not advance past the last receipt"):format(str(facts.sourceVersion))
					)
				end
			end
		end
	end

	local moderation = facts.moderation
	if moderation ~= nil and not Json.isNull(moderation) then
		mark("moderation-not-approved")
		if type(moderation) ~= "string" or not APPROVED_MODERATION[moderation] then
			refuse(
				"moderation-not-approved",
				("the asset's moderation state reads %s, not approved"):format(repr(moderation))
			)
		end
	end

	return { refusals = refusals, evaluated = evaluated }
end

local function expectedTree(root: string): ({ [string]: string }, { [string]: boolean })
	local modules: { [string]: string } = {}
	local folders: { [string]: boolean } = {}
	for _, relative in Model.sourceFiles(root) do
		local parts = string.split(relative, "/")
		local rest = table.move(parts, 2, #parts, 1, {})
		if #rest == 1 and rest[1] == "init.luau" then
			modules.Facet = relative
			continue
		end
		local accumulated = "Facet"
		for index = 1, #rest - 1 do
			accumulated ..= "/" .. rest[index]
			folders[accumulated] = true
		end
		local last = rest[#rest]
		local key = if last == "init.luau" then accumulated else accumulated .. "/" .. string.sub(last, 1, -6)
		modules[key] = relative
	end
	for path in modules do
		folders[path] = nil
	end
	return modules, folders
end

local function approvedVendorPaths(root: string): { [string]: boolean }
	local approved: { [string]: boolean } = { ["Facet/vendor"] = true, ["Facet/vendor/compose"] = true }
	for _, name in Files.walk(Files.join(root, "src/vendor/compose")) do
		if string.sub(name, -5) ~= ".luau" then
			continue
		end
		local path = "Facet/vendor/compose/" .. string.sub(name, 1, -6)
		if string.sub(path, -5) == "/init" then
			path = string.sub(path, 1, -6)
		end
		while string.sub(path, 1, 13) == "Facet/vendor/" do
			approved[path] = true
			path = string.match(path, "^(.*)/[^/]*$") or ""
		end
	end
	return approved
end

local function sortedKeys<T>(map: { [string]: T }): { string }
	local keys: { string } = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

type Counts = { modules: number, folders: number, required: number, instances: number }

local function inspectTree(root: string, manifest: Model.Manifest): ({ string }, Counts)
	local modules, folders = expectedTree(root)
	local approved = approvedVendorPaths(root)
	local present: { [string]: Model.Instance } = {}
	for _, instance in manifest.instances do
		present[instance.path] = instance
	end
	local problems: { string } = {}
	for _, path in sortedKeys(modules) do
		local entry = present[path]
		if entry == nil then
			table.insert(problems, ("missing from the model: %s (from %s)"):format(path, modules[path]))
		elseif entry.className ~= "ModuleScript" then
			table.insert(problems, ("%s is a %s, not a ModuleScript"):format(path, entry.className))
		end
	end
	for _, path in sortedKeys(folders) do
		if present[path] == nil then
			table.insert(problems, "missing from the model: folder " .. path)
		end
	end
	local known: { [string]: boolean } = {}
	for path in modules do
		known[path] = true
	end
	for path in folders do
		known[path] = true
	end
	for _, required in REQUIRED_DISTRIBUTION do
		local path, className = required[1], required[2]
		known[path] = true
		local entry = present[path]
		if entry == nil then
			table.insert(
				problems,
				("missing from the model: %s — the release metadata and the MIT text travel inside the package and are not optional"):format(
					path
				)
			)
		elseif entry.className ~= className then
			table.insert(problems, ("%s is a %s, expected %s"):format(path, entry.className, className))
		end
	end
	local paths = sortedKeys(present)
	for _, path in paths do
		if not known[path] then
			table.insert(problems, ("UNEXPECTED instance in the model: %s (%s)"):format(path, present[path].className))
		end
	end
	for _, path in paths do
		for _, segment in string.split(path, "/") do
			if FORBIDDEN_SEGMENTS[segment] and not (segment == "vendor" and approved[path]) then
				table.insert(problems, ("FORBIDDEN in the distribution: %s (segment '%s')"):format(path, segment))
			end
		end
		local lowered = string.lower(path)
		for _, needle in FORBIDDEN_SUBSTRINGS do
			if string.find(lowered, needle, 1, true) ~= nil then
				table.insert(problems, ("FORBIDDEN in the distribution: %s (contains '%s')"):format(path, needle))
			end
		end
	end
	local folderCount = 0
	for _ in folders do
		folderCount += 1
	end
	local moduleCount = 0
	for _ in modules do
		moduleCount += 1
	end
	return problems,
		{ modules = moduleCount, folders = folderCount, required = #REQUIRED_DISTRIBUTION, instances = #paths }
end

local function shown(env: Environment, path: string): string
	return Model.shown(env.root, path)
end

local function api(env: Environment, method: string, path: string, apiKey: string, body: string?, contentType: string?)
	return Assets.call(env.transport, method, path, apiKey, body, contentType)
end

local function gatherFacts(
	env: Environment,
	op: string,
	arguments: Arguments,
	config: Json.Object,
	apiKey: string?,
	useTransport: boolean
): Facts
	local version = Model.readVersion(env.root)
	local commit = git(env.root, { "rev-parse", "HEAD" })
	local sourceHash = Model.sourceHash(env.root)
	local recorded = Model.loadManifest(env.manifest)
	local fresh = env.build(false)
	local configAsset = Json.field(config, "assetId")
	local cloud: Cloud? = nil
	local moderation: unknown = nil
	if useTransport and apiKey ~= nil and truthy(configAsset) then
		local status, payload = api(env, "GET", "/v1/assets/" .. str(configAsset), apiKey)
		if status == 200 then
			cloud = {
				revisionId = Json.field(payload, "revisionId"),
				revisionCreateTime = Json.field(payload, "revisionCreateTime"),
			}
			moderation = Json.field(Json.field(payload, "moderationResult"), "moderationState")
		end
	end
	local creator = Json.field(config, "creator")
	local route = Json.field(config, "route")
	return {
		op = op,
		apiKeyPresent = apiKey ~= nil,
		gitDirty = porcelain(env.root) ~= "",
		argCommit = arguments.commit,
		headCommit = commit,
		argVersion = arguments.version,
		sourceVersion = version,
		sourceHash = sourceHash,
		freshBuildHash = fresh.bodyHash,
		manifestHash = Json.stringField(recorded, "bodyHash"),
		configCreator = { type = Json.field(creator, "type"), id = Json.field(creator, "id") },
		argCreatorType = arguments.creatorType,
		argCreatorId = arguments.creatorId,
		configAssetId = configAsset,
		argAssetId = arguments.assetId,
		configRoute = if truthy(route) then str(route) else "studio",
		argRoute = arguments.route,
		allowRouteOverride = arguments.allowRouteOverride,
		gate = readGateEvidence(env.gate),
		gatePath = shown(env, env.gate),
		latestReceipt = latestReceipt(env.receipts),
		cloudRevision = cloud,
		moderation = moderation,
		manifest = fresh,
	}
end

return {
	api = api,
	decide = decide,
	expectedTree = expectedTree,
	gatherFacts = gatherFacts,
	inspectTree = inspectTree,
	shown = shown,
}
