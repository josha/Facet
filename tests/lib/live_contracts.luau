--!strict
local Verify = require("@verify/src/core")
local Double = require("./live_double")

local SUITES: { { id: string, cases: { string }, controller: boolean?, touch: boolean? } } = {}
local WEIGHTS: { [string]: number } = {}

for _, suite in require("./live_suites_1") do
	table.insert(SUITES, suite)
end

for _, suite in require("./live_suites_2") do
	table.insert(SUITES, suite)
end

for _, suite in require("./live_suites_3") do
	table.insert(SUITES, suite)
end

for name, weight in require("./live_weights_1") do
	WEIGHTS[name] = weight
end

for name, weight in require("./live_weights_2") do
	WEIGHTS[name] = weight
end

local SHARDS = 64

local function assignments(): { [string]: number }
	type Entry = { name: string, weight: number }
	local entries: { Entry } = {}
	for _, suite in SUITES do
		for _, id in suite.cases do
			local name = `{suite.id}/{id}`
			table.insert(entries, { name = name, weight = WEIGHTS[name] or 5 })
		end
	end
	table.sort(entries, function(left: Entry, right: Entry)
		if left.weight ~= right.weight then
			return left.weight > right.weight
		end
		return left.name < right.name
	end)
	local loads: { number } = table.create(SHARDS, 0)
	local shardOf: { [string]: number } = {}
	for _, entry in entries do
		local lightest = 1
		for shard = 2, SHARDS do
			if loads[shard] < loads[lightest] then
				lightest = shard
			end
		end
		loads[lightest] += entry.weight
		shardOf[entry.name] = lightest
	end
	return shardOf
end

local function register(harness: Verify.Harness, shard: number)
	local shardOf = assignments()
	for _, suite in SUITES do
		for _, id in suite.cases do
			if shardOf[`{suite.id}/{id}`] == shard then
				harness:case(`original live {suite.id}/{id} on the Verify engine double`, function(check)
					Double.run(check, suite.id, id, nil, suite.controller, if suite.touch then "iphone_14" else nil)
				end)
			end
		end
	end
end

local function names(): { [string]: boolean }
	local result: { [string]: boolean } = {}
	for _, suite in SUITES do
		for _, id in suite.cases do
			result[`{suite.id}/{id}`] = true
		end
	end
	return result
end

return { register = register, shards = SHARDS, names = names }
