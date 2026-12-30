--!strict
local stringext = require("@std/stringext")
local Assets = require("../lib/assets")
local Cli = require("../lib/cli")
local Files = require("../lib/files")
local Model = require("../lib/model")
local Run = require("../lib/run")
local Receipts = require("./package_receipts")
local VerdictPart = require("./package_verdict")
local Publish = require("./package_publish")
type Arguments = Receipts.Arguments
type Environment = Receipts.Environment

local USAGE = Receipts.USAGE
local DEFAULT_CONFIG = Receipts.DEFAULT_CONFIG
local DEFAULT_RECEIPTS = Receipts.DEFAULT_RECEIPTS
local GATE_EVIDENCE = Receipts.GATE_EVIDENCE
local stop = Receipts.stop
local repr = Receipts.repr
local toolchain = Receipts.toolchain
local decide = VerdictPart.decide
local integer = Publish.integer

local function realBuild(root: string, model: string): (boolean) -> Model.Manifest
	return function(publisher: boolean): Model.Manifest
		local built, message, manifest = Model.build({ output = model, publisher = publisher, root = root })
		if not built then
			print(message)
			stop(2)
		end
		return assert(manifest)
	end
end

local function environment(invocation: Cli.Invocation): Environment
	local root = "."
	local model = Files.join(root, Model.DEFAULT_OUTPUT)
	local base = string.sub(model, 1, -6)
	local xml = base .. ".rbxmx"
	local manifest = base .. ".manifest.json"
	return {
		root = root,
		config = Cli.flag(invocation, "config") or DEFAULT_CONFIG,
		receipts = Cli.flag(invocation, "receipts") or DEFAULT_RECEIPTS,
		gate = GATE_EVIDENCE,
		model = model,
		xml = xml,
		manifest = manifest,
		publisher = Files.join(root, Model.PUBLISHER_PLACE),
		transport = Assets.network,
		decide = decide,
		apiKey = function(): string?
			local key = Run.env("ROBLOX_API_KEY")
			if key == nil or stringext.trim(key) == "" then
				return nil
			end
			return stringext.trim(key)
		end,
		build = realBuild(root, model),
		toolchain = toolchain,
		clock = Assets.realClock(),
		say = function(line: string)
			print(line)
		end,
	}
end

local RELEASE_VALUES: { string } = {
	"route",
	"version",
	"commit",
	"asset-id",
	"creator-id",
	"creator-type",
	"actor",
	"baseline-revision",
	"timeout",
	"poll",
}
local RELEASE_SWITCHES: { string } = { "confirm", "allow-route-override" }

local VALUES: { string } = { "config", "receipts", "out", "model", "artifact", "receipt", "by", "notes" }
for _, name in RELEASE_VALUES do
	table.insert(VALUES, name)
end

local KNOWN: { [string]: { string } } = {
	stage = { "out", "quiet" },
	manifest = { "model", "artifact", "out" },
	build = { "publisher", "verify" },
	status = {},
	verify = { "skip-canary" },
	create = {},
	publish = {},
	rollback = {},
	stamp = { "receipt", "studio-verified", "by", "notes" },
	["source-hash"] = {},
}
for _, name in RELEASE_VALUES do
	table.insert(KNOWN.create, name)
	table.insert(KNOWN.publish, name)
end
for _, name in RELEASE_SWITCHES do
	table.insert(KNOWN.create, name)
	table.insert(KNOWN.publish, name)
end

local function usageError(message: string): number
	print("package: " .. message)
	print("")
	print(USAGE)
	return 2
end

local function releaseArguments(invocation: Cli.Invocation): (Arguments?, string?)
	local route: string? = Cli.flag(invocation, "route")
	if route ~= nil and route ~= "studio" and route ~= "open-cloud" then
		return nil, ("argument --route: invalid choice: %s (choose from 'studio', 'open-cloud')"):format(repr(route))
	end
	local creatorType: string? = Cli.flag(invocation, "creator-type")
	if creatorType ~= nil and creatorType ~= "user" and creatorType ~= "group" then
		return nil,
			("argument --creator-type: invalid choice: %s (choose from 'user', 'group')"):format(repr(creatorType))
	end
	local numbers: { [string]: number } = { timeout = 1800, poll = 15 }
	for name in numbers do
		local text = Cli.flag(invocation, name)
		if text ~= nil then
			local value = integer(text)
			if value == nil then
				return nil, ("argument --%s: invalid int value: %s"):format(name, repr(text))
			end
			numbers[name] = value
		end
	end
	return {
		confirm = Cli.switch(invocation, "confirm"),
		route = Cli.flag(invocation, "route"),
		allowRouteOverride = Cli.switch(invocation, "allow-route-override"),
		version = Cli.flag(invocation, "version"),
		commit = Cli.flag(invocation, "commit"),
		assetId = Cli.flag(invocation, "asset-id"),
		creatorId = Cli.flag(invocation, "creator-id"),
		creatorType = Cli.flag(invocation, "creator-type"),
		actor = Cli.flag(invocation, "actor"),
		baselineRevision = Cli.flag(invocation, "baseline-revision"),
		timeout = numbers.timeout,
		poll = numbers.poll,
	},
		nil
end

return {
	KNOWN = KNOWN,
	VALUES = VALUES,
	environment = environment,
	releaseArguments = releaseArguments,
	usageError = usageError,
}
