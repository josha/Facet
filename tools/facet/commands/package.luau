--!strict
local Gate = require("../lib/gate")
local Verify = require("@verify/src/core")
local Assets = require("../lib/assets")
local Cli = require("../lib/cli")
local Files = require("../lib/files")
local Hash = require("../lib/hash")
local Json = require("../lib/json")
local Model = require("../lib/model")
local Rule = require("../lib/rule")
local Selftest = require("../lib/selftest")
local Snapshot = require("../lib/snapshot")
local Receipts = require("./package_receipts")
local VerdictPart = require("./package_verdict")
local Inspect = require("./package_inspect")
local Publish = require("./package_publish")
local ArgumentsPart = require("./package_arguments")
local Fixtures = require("./package_fixtures")
local Workspace = require("./package_workspace")
type Reading = Workspace.Reading

local USAGE = Receipts.USAGE
local RBXM_CONTENT_TYPE = Receipts.RBXM_CONTENT_TYPE
local RECEIPT_SCHEMA = Receipts.RECEIPT_SCHEMA
local REQUIRED_DISTRIBUTION = Receipts.REQUIRED_DISTRIBUTION
local GUARDS = Receipts.GUARDS
local guarded = Receipts.guarded
local raw = Receipts.raw
local ordered = Receipts.ordered
local readGateEvidence = Receipts.readGateEvidence
local loadConfig = Receipts.loadConfig
local saveConfig = Receipts.saveConfig
local decide = VerdictPart.decide
local expectedTree = VerdictPart.expectedTree
local inspectTree = VerdictPart.inspectTree
local shown = VerdictPart.shown
local printVerdicts = Inspect.printVerdicts
local cmdStage = Inspect.cmdStage
local cmdManifest = Inspect.cmdManifest
local cmdBuild = Inspect.cmdBuild
local cmdStatus = Inspect.cmdStatus
local cmdVerify = Inspect.cmdVerify
local cmdCreate = Publish.cmdCreate
local cmdPublish = Publish.cmdPublish
local cmdRollback = Publish.cmdRollback
local cmdStamp = Publish.cmdStamp
local environment = ArgumentsPart.environment
local VALUES = ArgumentsPart.VALUES
local KNOWN = ArgumentsPart.KNOWN
local usageError = ArgumentsPart.usageError
local releaseArguments = ArgumentsPart.releaseArguments
local SELFTEST_KEY = Fixtures.SELFTEST_KEY
local goodFacts = Fixtures.goodFacts
local REFUSAL_CASES = Fixtures.REFUSAL_CASES
local codesOf = Fixtures.codesOf
local real = Workspace.real
local gateBuild = Workspace.gateBuild
local gateAcceptance = Workspace.gateAcceptance
local gateDocument = Workspace.gateDocument
local CREATED_ASSET = Workspace.CREATED_ASSET
local noRefusals = Workspace.noRefusals
local workspace = Workspace.workspace
local baseConfig = Workspace.baseConfig
local argumentsFor = Workspace.argumentsFor
local invoke = Workspace.invoke
local storedReceipts = Workspace.storedReceipts
local revisionOf = Workspace.revisionOf
local canned = Workspace.canned
local versionsPage = Workspace.versionsPage
local studioCase = Workspace.studioCase
local readEvidence = Workspace.readEvidence

local register: (Verify.Harness, string) -> ()

local function run(invocation: Cli.Invocation): number
	if Cli.switch(invocation, "selftest") then
		return Gate.selftest("tools/commands", "tools/commands::package::")
	end
	local subcommand = invocation.positional[1]
	if subcommand == nil then
		print(USAGE)
		return 2
	end
	local known = KNOWN[subcommand]
	if known == nil then
		return usageError(("invalid command '%s'"):format(subcommand))
	end
	if #invocation.positional > 1 then
		return usageError("unrecognized arguments: " .. table.concat(invocation.positional, " ", 2))
	end
	local allowed = table.clone(known)
	table.insert(allowed, "config")
	table.insert(allowed, "receipts")
	local unknown = Cli.unknownFlags(invocation, allowed)
	if unknown ~= nil or invocation.flags.json ~= nil then
		return usageError("unrecognized arguments: " .. (unknown or "--json"))
	end
	for _, name in VALUES do
		if invocation.flags[name] == true then
			return usageError(("argument --%s: expected one argument"):format(name))
		end
	end
	if subcommand == "source-hash" then
		print(Model.sourceHash("."))
		return 0
	end
	local checked, message = Snapshot.check(".", "compose")
	print(message)
	if not checked then
		return 1
	end
	local env = environment(invocation)
	return guarded(env.say, function(): number
		if subcommand == "stage" then
			return cmdStage(env, invocation)
		elseif subcommand == "manifest" then
			return cmdManifest(env, invocation)
		elseif subcommand == "build" then
			local code, manifest = cmdBuild(env, invocation)
			if code == 0 and Cli.switch(invocation, "verify") then
				return cmdVerify(env, invocation, manifest)
			end
			return code
		elseif subcommand == "status" then
			return cmdStatus(env)
		elseif subcommand == "verify" then
			return cmdVerify(env, invocation)
		elseif subcommand == "rollback" then
			return cmdRollback(env)
		elseif subcommand == "stamp" then
			return cmdStamp(env, invocation)
		end
		local arguments, problem = releaseArguments(invocation)
		if arguments == nil then
			return usageError(problem or "invalid arguments")
		end
		if subcommand == "create" then
			return cmdCreate(env, arguments)
		end
		return cmdPublish(env, arguments)
	end)
end

register = function(harness: Verify.Harness, prefix: string): ()
	local case = Selftest.cases(harness, prefix)
	for _, op in { "create", "publish" } do
		case(("the all-good %s facts produce no refusal"):format(op), function()
			Verify.expect(codesOf(decide(goodFacts(op)))):toEqual({})
		end)
	end
	for _, refusal in REFUSAL_CASES do
		case(("%s bites %s on %s"):format(refusal.op, refusal.code, refusal.label), function()
			local facts = goodFacts(refusal.op)
			refusal.change(facts)
			Verify.expect(codesOf(decide(facts))):toEqual({ refusal.code })
		end)
	end
	case("every guard has a refusal case", function()
		local covered: { [string]: boolean } = {}
		for _, r in REFUSAL_CASES do
			covered[r.code] = true
		end
		for _, g in GUARDS do
			if not covered[g[2]] then
				error("no case exercises " .. g[2], 0)
			end
		end
	end)
	case("the guard table prints every verdict", function()
		local lines: { string } = {}
		local facts = goodFacts("create")
		facts.gitDirty = true
		printVerdicts(function(l)
			table.insert(lines, l)
		end, decide(facts))
		local text = table.concat(lines, "\n")
		for _, want in
			{
				"  [REFUSE] working tree clean",
				"  [  ok  ] api key present (environment only)",
				"  [ n/a  ] moderation approved",
				"REFUSALS (1)",
			}
		do
			Verify.expect(string.find(text, want, 1, true) ~= nil):toBeTrueWith(text)
		end
	end)
	local readers: { { label: string, document: string?, want: Reading? } } = {
		{ label = "an absent file" },
		{
			label = "an outcome with no build binding",
			document = '{"schemaVersion": 1, "gate": "facet", "acceptance": {"releasable": true}}',
		},
		{ label = "an unreadable file", document = "{ this is not json" },
		{ label = "another gate's outcome", document = Json.pretty(gateDocument({ { "gate", "another-gate" } })) },
		{
			label = "the releasable outcome",
			document = Json.pretty(gateDocument()),
			want = { tier = "release", status = "PASS", treeDirty = false },
		},
		{
			label = "an outcome with an environment deferral",
			document = Json.pretty(gateDocument({ { "acceptance", gateAcceptance("deferred", false, true) } })),
			want = { tier = "release", status = "deferred", treeDirty = false },
		},
		{
			label = "a focused outcome",
			document = Json.pretty(gateDocument({ { "acceptance", gateAcceptance("selected", false, false) } })),
			want = { tier = "selected", status = "selected", treeDirty = false },
		},
		{
			label = "an outcome from a dirty tree",
			document = Json.pretty(gateDocument({ { "build", gateBuild(false) } })),
			want = { tier = "release", status = "PASS", treeDirty = true },
		},
	}
	for _, r in readers do
		case("the gate evidence reader reads " .. r.label, function(test)
			readEvidence(test, r.document, r.want)
		end)
	end
	case("real gate evidence clears every gate check", function(test)
		local dir = Files.temporaryDirectory("facet-package-gate-")
		test:defer(function()
			Files.remove(dir)
		end)
		local path = Files.join(dir, "evidence.json")
		Files.write(path, Json.pretty(gateDocument()))
		local publish = goodFacts("publish")
		publish.gate = readGateEvidence(path)
		Files.remove(dir)
		local gateCodes: { string } = {}
		for _, code in codesOf(decide(publish)) do
			if string.sub(code, 1, 5) == "gate-" then
				table.insert(gateCodes, code)
			end
		end
		Verify.expect(gateCodes):toEqual({})
	end)
	case("create --confirm under the real guards refuses with no transport call", function(test)
		local work = workspace(test, {}, decide)
		saveConfig(work.env.config, baseConfig(nil, "open-cloud"))
		Verify.expect(invoke(work, cmdCreate, argumentsFor("open-cloud", nil))):toBe(1)
		Verify.expect(#work.fake.calls):toBe(0)
	end)
	case("create against the fake records the asset id and one version", function(test)
		local work = workspace(test, {
			canned("POST", "/v1/assets", 200, { path = "operations/op-create", done = false }),
			canned("GET", "/v1/operations/op-create", 200, { path = "operations/op-create", done = false }),
			canned(
				"GET",
				"/v1/operations/op-create",
				200,
				{ path = "operations/op-create", done = true, response = CREATED_ASSET }
			),
		}, noRefusals)
		saveConfig(work.env.config, baseConfig(nil, "open-cloud"))
		Files.write(work.env.gate, Json.pretty(gateDocument()))
		local code = invoke(work, cmdCreate, argumentsFor("open-cloud", nil))
		local config, polls = loadConfig(work.env.config), 0
		for _, call in work.fake.calls do
			if string.find(call.url, "/operations/", 1, true) ~= nil then
				polls += 1
			end
		end
		local versions, uploaded, written =
			Json.arrayField(config, "versions") or {}, work.fake.calls[1], storedReceipts(work)
		Verify.expect(code):toBe(0)
		Verify.expect(raw(config, "assetId")):toBe(424242)
		Verify.expect(polls):toBe(2)
		Verify.expect(#versions):toBe(1)
		Verify.expect(Json.stringField(versions[1], "version")):toBe(real().version)
		Verify.expect(#written):toBe(1)
		Verify.expect(Json.field(versions[1], "assetRevision")):toBe(revisionOf(written[1]))
		Verify.expect(work.output[#work.output]):toBe("  receipt " .. shown(work.env, written[1].path))
		Verify.expect(uploaded ~= nil and uploaded.bodyBytes > Files.size(work.env.model))
			:toBeTrueWith("the POST did not carry the model file")
	end)
	case("publish against the fake writes a receipt bound to its gate evidence", function(test)
		local published = table.clone(CREATED_ASSET)
		published.revisionId, published.revisionCreateTime = "2", "2026-08-30T01:00:00Z"
		local work = workspace(test, {
			canned("GET", "/v1/assets/424242", 200, CREATED_ASSET),
			canned("PATCH", "/v1/assets/424242", 200, { path = "operations/op-publish", done = false }),
			canned(
				"GET",
				"/v1/operations/op-publish",
				200,
				{ path = "operations/op-publish", done = true, response = published }
			),
		}, noRefusals)
		local facts = real()
		saveConfig(work.env.config, baseConfig(424242, "open-cloud"))
		Files.write(work.env.gate, Json.pretty(gateDocument({ { "build", gateBuild(true, facts) } })))
		Files.write(
			Files.join(work.env.receipts, "0.9.0-0000000.json"),
			Json.encode(ordered({
				{ "schema", RECEIPT_SCHEMA },
				{ "version", "0.9.0" },
				{ "sourceHash", "old" .. string.rep("0", 61) },
				{ "operationPath", "operations/op-old" },
				{ "assetRevision", ordered({ { "revisionId", "1" } }) },
				{ "publishedAt", "2026-08-01T00:00:00Z" },
			}))
		)
		local code = invoke(work, cmdPublish, argumentsFor("open-cloud", nil))
		local written = storedReceipts(work, facts.version)
		local latest = written[#written]
		if code ~= 0 or latest == nil then
			error(("exit %d with %d receipts for %s"):format(code, #written, facts.version), 0)
		end
		local gateRun = Json.field(latest.receipt, "gateRun")
		local versions = Json.arrayField(loadConfig(work.env.config), "versions") or {}
		Verify.expect(revisionOf(latest)):toBe("2")
		Verify.expect(#versions):toBe(1)
		Verify.expect(Json.field(versions[1], "assetRevision")):toBe("2")
		Verify.expect(work.output[#work.output]):toBe("  receipt " .. shown(work.env, latest.path))
		Verify.expect(Json.stringField(gateRun, "status")):toBe("PASS")
		Verify.expect(Json.stringField(gateRun, "commit")):toBe(facts.commit)
		Verify.expect(string.find(Files.read(latest.path), SELFTEST_KEY, 1, true) == nil)
			:toBeTrueWith("the API key reached a receipt")
	end)
	local asset = canned("GET", "/v1/assets/424242", 200, CREATED_ASSET)
	case("studio create records an asset id only after reading it back", function(test)
		local work = workspace(test, { asset }, noRefusals)
		saveConfig(work.env.config, baseConfig(nil, "studio"))
		local args = argumentsFor("studio", nil)
		args.assetId = "424242"
		Verify.expect(invoke(work, cmdCreate, args)):toBe(0)
		Verify.expect(raw(loadConfig(work.env.config), "assetId")):toBe(424242)
		Verify.expect(#work.fake.calls):toBe(1)
	end)
	case("studio publish treats a pre-existing version as no publish", function(test)
		local script: { Assets.Canned } = { asset }
		for _ = 1, 6 do
			table.insert(script, canned("GET", "/versions", 200, versionsPage(5)))
		end
		studioCase(test, script, nil, 1, nil)
	end)
	case("studio publish records the edge from 5 to 6", function(test)
		studioCase(test, {
			asset,
			canned("GET", "/versions", 200, versionsPage(5)),
			canned("GET", "/versions", 200, versionsPage(6)),
		}, nil, 0, "6")
	end)
	case("studio publish refuses an unreadable version list", function(test)
		studioCase(test, { asset, canned("GET", "/versions", 500, { message = "boom" }) }, nil, 1, nil)
	end)
	case("studio publish uses --baseline-revision", function(test)
		studioCase(test, { asset, canned("GET", "/versions", 200, versionsPage(9)) }, "8", 0, "9")
	end)
	case("the multipart body carries the model bytes unchanged", function()
		local payload = "\0\1\2\255\r\n--not-a-boundary\r\n"
		local body, contentType = Assets.form({
			{ name = "request", value = '{"assetType": "Model"}' },
			{ name = "fileContent", value = payload, filename = "Facet.rbxm", contentType = RBXM_CONTENT_TYPE },
		}, "B")
		local expected = '--B\r\nContent-Disposition: form-data; name="request"\r\n\r\n{"assetType": "Model"}\r\n'
			.. '--B\r\nContent-Disposition: form-data; name="fileContent"; filename="Facet.rbxm"\r\n'
			.. "Content-Type: model/x-rbxm\r\n\r\n"
			.. payload
			.. "\r\n--B--\r\n"
		Verify.expect(contentType):toBe("multipart/form-data; boundary=B")
		Verify.expect(body == expected):toBeTrueWith("the multipart body differs from the expected bytes")
	end)
	case("the source hash uses slash paths and LF bodies", function(test)
		Rule.within(test, {
			["src/init.luau"] = 'local VERSION = "1.2.3"\r\nreturn VERSION\r\n',
			["src/ui/button.luau"] = "return {}\n",
			["src/ui/button.verify.luau"] = "return nil\n",
			["src/ui/notes.md"] = "not a module\n",
		}, function(context)
			local expected =
				Hash.sha256('src/init.luau\nlocal VERSION = "1.2.3"\nreturn VERSION\nsrc/ui/button.luau\nreturn {}\n')
			Verify.expect(Model.sourceFiles(context.root)):toEqual({ "src/init.luau", "src/ui/button.luau" })
			Verify.expect(Model.sourceHash(context.root)):toBe(expected)
			Verify.expect(Model.readVersion(context.root)):toBe("1.2.3")
		end)
	end)
	case("the manifest body hash matches the canonical instance list", function()
		local instances = Model.walkText(table.concat({
			"<roblox>",
			'<Item class="ModuleScript"><Properties><string name="Name">Facet</string>',
			'<string name="Source"><![CDATA[return "caf\195\169"\r\n]]></string></Properties>',
			'<Item class="Folder"><Properties><string name="Name">b &amp; c</string></Properties></Item>',
			'<Item class="StringValue"><Properties><string name="Name"></string></Properties></Item>',
			"</Item>",
			"</roblox>",
		}))
		local paths: { string } = {}
		for _, inst in instances do
			table.insert(paths, inst.path)
		end
		Verify.expect(paths):toEqual({ "Facet", "Facet/StringValue", "Facet/b & c" })
		Verify.expect(instances[1].sourceSha256)
			:toBe("fb807541a393a9812f90a3151246f6e0c5ff9fa53e3a0a7a45210c6f46bae803")
		Verify.expect(Model.bodyHash(instances))
			:toBe("9abb63495b372f6883b1eb5a89fc99228a7deebe21f624f350d5d00c18860220")
	end)
	case("the tree inspection accepts the declared tree and names strays", function()
		local instances: { Model.Instance } = {}
		local modules, folders = expectedTree(".")
		for path in modules do
			table.insert(instances, { path = path, className = "ModuleScript" })
		end
		for path in folders do
			table.insert(instances, { path = path, className = "Folder" })
		end
		for _, req in REQUIRED_DISTRIBUTION do
			table.insert(instances, { path = req[1], className = req[2] })
		end
		local manifest: Model.Manifest = {
			schema = Model.MANIFEST_SCHEMA,
			version = "0",
			sourceCommit = "0",
			sourceHash = "0",
			artifact = "x",
			artifactSha256 = "0",
			instanceCount = #instances,
			moduleCount = 0,
			bodyHash = "0",
			instances = instances,
		}
		local clean = inspectTree(".", manifest)
		table.insert(instances, { path = "Facet/tests/helper", className = "ModuleScript" })
		Verify.expect(clean):toEqual({})
		Verify.expect(inspectTree(".", manifest)):toEqual({
			"UNEXPECTED instance in the model: Facet/tests/helper (ModuleScript)",
			"FORBIDDEN in the distribution: Facet/tests/helper (segment 'tests')",
		})
	end)
end

local command: Cli.Command = {
	name = "package",
	summary = "Build, inspect and release Facet's Roblox Package (create and publish are dry runs).",
	usage = USAGE,
	values = VALUES,
	register = register,
	run = run,
}

return command
