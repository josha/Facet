--!strict
local stringext = require("@std/stringext")
local Assets = require("../lib/assets")
local Cli = require("../lib/cli")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Receipts = require("./package_receipts")
local VerdictPart = require("./package_verdict")
local Inspect = require("./package_inspect")
type Verdict = Receipts.Verdict
type Arguments = Receipts.Arguments
type Environment = Receipts.Environment
type Preamble = Inspect.Preamble

local RBXM_CONTENT_TYPE = Receipts.RBXM_CONTENT_TYPE
local ASSET_TYPE = Receipts.ASSET_TYPE
local REDACTED = Receipts.REDACTED
local UNSET_ASSET = Receipts.UNSET_ASSET
local APPROVED_MODERATION = Receipts.APPROVED_MODERATION
local stop = Receipts.stop
local raw = Receipts.raw
local truthy = Receipts.truthy
local repr = Receipts.repr
local str = Receipts.str
local prefix = Receipts.prefix
local lastSegment = Receipts.lastSegment
local nowIso = Receipts.nowIso
local ordered = Receipts.ordered
local loadConfig = Receipts.loadConfig
local saveConfig = Receipts.saveConfig
local latestReceipt = Receipts.latestReceipt
local shown = VerdictPart.shown
local api = VerdictPart.api
local gatherFacts = VerdictPart.gatherFacts
local printVerdicts = Inspect.printVerdicts
local describeRequest = Inspect.describeRequest
local creationContext = Inspect.creationContext
local recordRelease = Inspect.recordRelease

local function preamble(env: Environment, op: string, arguments: Arguments): Preamble
	local config = loadConfig(env.config)
	local configured = raw(config, "route")
	local route = arguments.route or (if truthy(configured) then str(configured) else "studio")
	if route ~= "studio" and route ~= "open-cloud" then
		env.say(("package %s: unknown route %s (expected 'studio' or 'open-cloud')"):format(op, repr(route)))
		stop(1)
	end
	local apiKey = env.apiKey()
	local facts = gatherFacts(env, op, arguments, config, apiKey, apiKey ~= nil)
	local verdict = env.decide(facts)
	env.say(("package %s (route %s, %s)"):format(op, route, if arguments.confirm then "CONFIRMED" else "DRY RUN"))
	env.say(
		("  version %s  commit %s  sourceHash %s"):format(
			str(facts.sourceVersion),
			prefix(facts.headCommit, 7),
			prefix(facts.sourceHash, 12)
		)
	)
	return { config = config, route = route, apiKey = apiKey, facts = facts, verdict = verdict }
end

local function studioPublisherSteps(env: Environment, config: Json.Object, verb: string)
	local say = env.say
	env.build(true)
	say("")
	say("STUDIO ROUTE — do these steps by hand, then come back")
	say(("  1. Open %s in Roblox Studio."):format(shown(env, env.publisher)))
	say("  2. In Explorer, select ReplicatedStorage > Facet.")
	if verb == "create" then
		say("  3. Right-click it and choose 'Convert to Package'.")
		say("     Name:        " .. str(raw(config, "displayName")))
		say("     Description: " .. str(raw(config, "description")))
		say("     Ownership:   the account named in package/facet-package.json's creator.")
		say("                  Ownership transfers are NOT supported by the asset system — choose once.")
		say("  4. Copy the asset id from the new PackageLink's PackageId.")
		say("  5. Re-run: lute run tools/facet package create --confirm --version <v> --commit <sha> --asset-id <id>")
	else
		say("  3. Right-click it and choose 'Publish to Package'.")
		say("  4. Add a version description naming the version and commit above.")
		say("  5. Leave this command running; it polls the asset's version list for the new version.")
	end
end

local function dryRunOrRefuse(env: Environment, arguments: Arguments, verdict: Verdict): number?
	if not arguments.confirm then
		env.say("")
		env.say("DRY RUN — no network call was made. Re-run with --confirm once every guard is green.")
		return 0
	end
	if #verdict.refusals > 0 then
		env.say("")
		env.say(("REFUSED — %d guard(s) failed; nothing was sent."):format(#verdict.refusals))
		return 1
	end
	return nil
end

local function excerpt(payload: unknown, length: number): string
	return string.sub(Json.encode(payload), 1, length)
end

local function modelPart(env: Environment, request: Json.Object): (string, string)
	return Assets.form({
		{ name = "request", value = Json.encode(request) },
		{
			name = "fileContent",
			value = Files.read(env.model),
			filename = Files.name(env.model),
			contentType = RBXM_CONTENT_TYPE,
		},
	})
end

local function operationResult(
	env: Environment,
	apiKey: string,
	status: number,
	payload: Json.Object,
	verb: string
): (Json.Object?, string?)
	if status ~= 200 then
		env.say(("  %s failed: HTTP %d %s"):format(verb, status, excerpt(payload, 300)))
		return nil, nil
	end
	local operationPath = raw(payload, "path")
	local polledStatus, polled = Assets.poll(env.transport, str(operationPath), apiKey, env.clock, env.say)
	if polledStatus ~= 200 or not truthy(raw(polled, "done")) or truthy(raw(polled, "error")) then
		env.say(("  operation did not complete: HTTP %d %s"):format(polledStatus, excerpt(polled, 300)))
		return nil, nil
	end
	return Json.objectField(polled, "response") or Json.object(),
		if type(operationPath) == "string" then operationPath else nil
end

local function integer(value: unknown): number?
	local number = if type(value) == "number"
		then value
		elseif type(value) == "string" then tonumber(stringext.trim(value))
		else nil
	if number == nil or number ~= math.floor(number) then
		return nil
	end
	return number
end

local function cmdCreate(env: Environment, arguments: Arguments): number
	local say = env.say
	local opened = preamble(env, "create", arguments)
	local config, route, apiKey, facts = opened.config, opened.route, opened.apiKey, opened.facts
	printVerdicts(say, opened.verdict)
	local request = ordered({
		{ "assetType", ASSET_TYPE },
		{ "displayName", Json.field(config, "displayName") },
		{ "description", Json.field(config, "description") },
		{ "creationContext", creationContext(config) },
	})
	if route == "open-cloud" then
		describeRequest(env, "POST", "/v1/assets", request, env.model)
	else
		say("")
		say("REQUEST THAT WOULD BE SENT")
		say("  none on create — the studio route mints the asset in Studio and this command only READS it back:")
		say(("  GET %s/v1/assets/<the id you supply with --asset-id>"):format(Assets.BASE))
		say("  headers: " .. REDACTED)
	end
	local early = dryRunOrRefuse(env, arguments, opened.verdict)
	if early ~= nil then
		return early
	end
	local key = assert(apiKey, "the api-key guard passed without a key")

	if route == "studio" then
		local assetId = arguments.assetId
		if not truthy(assetId) or assetId == nil then
			studioPublisherSteps(env, config, "create")
			say("")
			say("No --asset-id given, so nothing was recorded. Do the steps above and re-run with --asset-id.")
			return 0
		end
		local status, payload = api(env, "GET", "/v1/assets/" .. assetId, key)
		if status ~= 200 then
			say(("  read-back failed: HTTP %d %s"):format(status, excerpt(payload, 300)))
			return 1
		end
		local creator = Json.field(Json.field(payload, "creationContext"), "creator")
		if not truthy(creator) then
			creator = Json.object()
		end
		local configured = Json.field(config, "creator")
		if not truthy(configured) then
			configured = Json.object()
		end
		local field = if Json.field(configured, "type") == "user" then "userId" else "groupId"
		if str(Json.field(creator, field)) ~= str(Json.field(configured, "id")) then
			say(
				("  read-back refuses the id: asset %s belongs to %s, not %s"):format(
					assetId,
					repr(creator),
					repr(configured)
				)
			)
			return 1
		end
		local assetType = raw(payload, "assetType")
		if
			truthy(assetType)
			and string.find(string.lower(str(assetType)), string.lower(ASSET_TYPE), 1, true) == nil
		then
			say(("  read-back refuses the id: asset %s is a %s, not a Model"):format(assetId, str(assetType)))
			return 1
		end
		local number = integer(assetId)
		if number == nil then
			stop(1, ("package create: --asset-id %s is not an integer"):format(assetId))
		end
		Json.set(config, "assetId", number)
		saveConfig(env.config, config)
		say(("  recorded assetId %s in %s"):format(assetId, shown(env, env.config)))
		return 0
	end

	local body, contentType = modelPart(env, request)
	local status, payload = api(env, "POST", "/v1/assets", key, body, contentType)
	local asset, operationPath = operationResult(env, key, status, payload, "create")
	if asset == nil then
		return 1
	end
	local created = integer(raw(asset, "assetId"))
	if created == nil then
		stop(
			1,
			("package create: the operation returned asset id %s, not an integer"):format(str(raw(asset, "assetId")))
		)
	end
	Json.set(config, "assetId", created)
	saveConfig(env.config, config)
	say(("  created assetId %s (revision %s)"):format(str(created), str(raw(asset, "revisionId"))))
	return recordRelease(env, config, facts, {
		operationPath = operationPath,
		assetRevision = ordered({
			{ "revisionId", Json.field(asset, "revisionId") },
			{ "revisionCreateTime", Json.field(asset, "revisionCreateTime") },
		}),
		moderation = Json.field(Json.field(asset, "moderationResult"), "moderationState"),
		actor = arguments.actor or "maintainer",
	})
end

local function versionsOf(payload: Json.Object): Json.Array
	local assetVersions = raw(payload, "assetVersions")
	if truthy(assetVersions) then
		return Json.asArray(assetVersions) or Json.array()
	end
	local data = raw(payload, "data")
	if truthy(data) then
		return Json.asArray(data) or Json.array()
	end
	return Json.array()
end

local function versionNumber(version: unknown): string
	local path = raw(version, "path")
	return lastSegment(if path == nil then "" else str(path))
end

local function cmdPublish(env: Environment, arguments: Arguments): number
	local say = env.say
	local opened = preamble(env, "publish", arguments)
	local config, route, apiKey, facts = opened.config, opened.route, opened.apiKey, opened.facts
	printVerdicts(say, opened.verdict)
	local configured = raw(config, "assetId")
	local assetId = if truthy(configured) then str(configured) else UNSET_ASSET
	local request = ordered({
		{ "assetId", assetId },
		{ "assetType", ASSET_TYPE },
		{ "displayName", Json.field(config, "displayName") },
		{ "description", Json.field(config, "description") },
	})
	if route == "open-cloud" then
		describeRequest(env, "PATCH", "/v1/assets/" .. assetId, request, env.model)
		say("  NOTE: the usage guide says content updates currently work for .fbx only. This route is")
		say("        implemented; verify .rbxm package behavior in Studio before release.")
	else
		say("")
		say("REQUEST THAT WOULD BE SENT")
		say("  none on publish — the studio route publishes in Studio and this command only READS:")
		say(("  GET %s/v1/assets/%s/versions?maxPageSize=1"):format(Assets.BASE, assetId))
		say("  headers: " .. REDACTED)
	end
	local early = dryRunOrRefuse(env, arguments, opened.verdict)
	if early ~= nil then
		return early
	end
	local key = assert(apiKey, "the api-key guard passed without a key")
	local versionsPath = ("/v1/assets/%s/versions?maxPageSize=1"):format(assetId)

	if route == "studio" then
		local baseline: string? = arguments.baselineRevision
		local source = "--baseline-revision"
		if baseline == nil then
			local status, payload = api(env, "GET", versionsPath, key)
			if status ~= 200 then
				say(("  cannot read the asset's version list: HTTP %d %s"):format(status, excerpt(payload, 200)))
				say("  REFUSED: without a pre-publish baseline this command cannot tell a version the human just")
				say("           published from the one that was already there. Re-run with --baseline-revision")
				say("           <n>, the newest version number you can see on the asset today.")
				return 1
			end
			local versions = versionsOf(payload)
			if #versions > 0 then
				baseline = versionNumber(versions[1])
				source = "read from the cloud before publishing"
			else
				source = "the asset has no versions yet, so any version is new"
			end
		end
		say("")
		say(("  pre-publish baseline: %s (%s)"):format(baseline or "(none)", source))
		studioPublisherSteps(env, config, "publish")
		say("")
		say(
			("  polling %s/v1/assets/%s/versions for a version other than %s"):format(
				Assets.BASE,
				assetId,
				repr(baseline)
			)
		)
		local deadline = env.clock.now() + arguments.timeout
		local found: unknown = nil
		while env.clock.now() < deadline do
			local status, payload = api(env, "GET", versionsPath, key)
			if status == 200 then
				local versions = versionsOf(payload)
				if #versions > 0 then
					local newest = versions[1]
					local number = versionNumber(newest)
					if baseline == nil or number ~= baseline then
						found = newest
						break
					end
				end
			end
			env.clock.sleep(math.min(arguments.poll, 60))
		end
		if found == nil then
			say(
				("  no version other than %s appeared within %ds; nothing was recorded"):format(
					repr(baseline),
					arguments.timeout
				)
			)
			return 1
		end
		local number = versionNumber(found)
		local moderation = Json.field(Json.field(found, "moderationResult"), "moderationState")
		say(("  observed version %s (moderation %s)"):format(number, str(moderation)))
		return recordRelease(env, config, facts, {
			operationPath = nil,
			assetRevision = ordered({ { "revisionId", number }, { "revisionPath", Json.field(found, "path") } }),
			moderation = moderation,
			actor = arguments.actor or "maintainer",
		})
	end

	local body, contentType = modelPart(env, request)
	local status, payload = api(env, "PATCH", "/v1/assets/" .. assetId, key, body, contentType)
	local asset, operationPath = operationResult(env, key, status, payload, "publish")
	if asset == nil then
		return 1
	end
	local moderation = Json.field(Json.field(asset, "moderationResult"), "moderationState")
	say(("  published revision %s (moderation %s)"):format(str(raw(asset, "revisionId")), str(moderation)))
	if moderation ~= nil and (type(moderation) ~= "string" or not APPROVED_MODERATION[moderation]) then
		say(
			("  WARNING: moderation is %s; the receipt records it and `status` will keep saying so"):format(
				repr(moderation)
			)
		)
	end
	return recordRelease(env, config, facts, {
		operationPath = operationPath,
		assetRevision = ordered({
			{ "revisionId", Json.field(asset, "revisionId") },
			{ "revisionCreateTime", Json.field(asset, "revisionCreateTime") },
		}),
		moderation = moderation,
		actor = arguments.actor or "maintainer",
	})
end

local function cmdRollback(env: Environment): number
	local say = env.say
	local config = loadConfig(env.config)
	local configured = raw(config, "assetId")
	local assetId = if truthy(configured) then str(configured) else UNSET_ASSET
	local receipt = latestReceipt(env.receipts)
	say("package rollback — this command never uploads anything.")
	say("")
	say("ROUTE A — Studio package version history (the documented Package mechanism)")
	say("  1. In Studio, right-click the package > Package Options > Package Details.")
	say("  2. Open the Versions tab: every published version with its date and description.")
	say("  3. Click the checkmark beside the version to restore, then Submit.")
	say("  4. Note: restoring does NOT reset package attributes; revert those separately.")
	say("  5. Consumers on AutoUpdate pick the restored version up on next place-open;")
	say("     a locally modified copy has AutoUpdate disabled and is skipped, not overwritten.")
	say("")
	say("ROUTE B — Open Cloud asset-version rollback (the scripted mechanism)")
	say(("  POST %s/v1/assets/%s/versions:rollback"):format(Assets.BASE, assetId))
	say("  headers: " .. REDACTED)
	say("  body: multipart/form-data")
	say(("    part 'assetVersion': assets/%s/versions/<versionNumber>"):format(assetId))
	say("  Scopes: asset:read AND asset:write. Rate limit 100/min.")
	say(("  List the versions first: GET %s/v1/assets/%s/versions?maxPageSize=50"):format(Assets.BASE, assetId))
	say("")
	say("WHICH ONE. The two sequences are not proved to be the same sequence — the docs")
	say("do not establish equivalent Package versions and Asset revisions.")
	say("Roll back on the route that published the version.")
	if receipt ~= nil then
		say("")
		say(
			("  newest receipt: %s route %s revision %s"):format(
				str(raw(receipt, "version")),
				str(raw(receipt, "route")),
				str(Json.field(Json.field(receipt, "assetRevision"), "revisionId"))
			)
		)
	end
	return 0
end

local function cmdStamp(env: Environment, invocation: Cli.Invocation): number
	local path = Cli.flag(invocation, "receipt")
	if path == nil then
		env.say("package stamp: the following arguments are required: --receipt")
		return 2
	end
	local receipt = loadConfig(path)
	if not Cli.switch(invocation, "studio-verified") then
		env.say("package stamp: pass --studio-verified to record a completed Studio check")
		return 1
	end
	local by = Cli.flag(invocation, "by")
	Json.set(
		receipt,
		"studio_verification",
		ordered({
			{ "status", "verified" },
			{ "by", by },
			{ "date", nowIso() },
			{ "notes", Cli.flag(invocation, "notes") },
		})
	)
	Files.write(path, Json.pretty(receipt))
	env.say(("stamped %s: verified by %s"):format(shown(env, path), str(by)))
	return 0
end

return {
	cmdCreate = cmdCreate,
	cmdPublish = cmdPublish,
	cmdRollback = cmdRollback,
	cmdStamp = cmdStamp,
	integer = integer,
}
