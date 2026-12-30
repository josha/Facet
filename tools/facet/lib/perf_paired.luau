--!strict
local Json = require("./json")
local Retained = require("./perf_retained")
local Paired = {}
local RoundsPart = require("./perf_paired_rounds")
type Cell = RoundsPart.Cell
export type Rounds = RoundsPart.Rounds
export type Bench = RoundsPart.Bench
export type Scope = RoundsPart.Scope

Paired.SCENES = RoundsPart.SCENES
Paired.SCENE_SECONDS = RoundsPart.SCENE_SECONDS
Paired.armIndex = RoundsPart.armIndex
Paired.benchOutcome = RoundsPart.benchOutcome
Paired.consistentSlower = RoundsPart.consistentSlower
Paired.median = RoundsPart.median
Paired.number = RoundsPart.number
Paired.sceneRow = RoundsPart.sceneRow
Paired.shard = RoundsPart.shard
Paired.validate = RoundsPart.validate

local function numeric(value: unknown): number
	return if type(value) == "number" then value else 0
end

local function sortedRounds(rounds: Rounds): { number }
	local list: { number } = {}
	for round in rounds do
		table.insert(list, round)
	end
	table.sort(list)
	return list
end

local function values(rounds: Rounds, field: string): { number }
	local list: { number } = {}
	for _, round in sortedRounds(rounds) do
		table.insert(list, numeric(rounds[round][field]))
	end
	return list
end

local function cell(left: Rounds, right: Rounds, field: string): Cell
	local first = Paired.median(values(left, field))
	local second = Paired.median(values(right, field))
	local ratio = if first ~= nil and first ~= 0 and second ~= nil then second / first else nil
	local paired: { number } = {}
	for _, round in sortedRounds(left) do
		local other = right[round]
		local base = numeric(left[round][field])
		if other ~= nil and base > 0 then
			table.insert(paired, numeric(other[field]) / base)
		end
	end
	return { first = first, second = second, ratio = ratio, paired = paired }
end

local function range(list: { number }, digits: number): string
	if #list == 0 then
		return "n/a"
	end
	local low, high = math.huge, -math.huge
	for _, value in list do
		low = math.min(low, value)
		high = math.max(high, value)
	end
	return ("%." .. digits .. "f-%." .. digits .. "f"):format(low, high)
end

local function okRounds(rounds: { [number]: Json.Object }?): Rounds
	local kept: Rounds = {}
	if rounds == nil then
		return kept
	end
	for round, row in rounds do
		if Json.field(row, "status") == "ok" then
			kept[round] = row
		end
	end
	return kept
end

local function isEmpty(rounds: Rounds): boolean
	return next(rounds) == nil
end

function Paired.sceneTable(entries: { Json.Object }, first: string, second: string): { string }
	local data: { [string]: { [string]: { [number]: Json.Object } } } = {}
	local order: { string } = {}
	for _, entry in entries do
		local row = Json.asObject(entry.row) or Json.object()
		local scene = tostring(Json.field(row, "scene"))
		if data[scene] == nil then
			data[scene] = {}
			table.insert(order, scene)
		end
		local label = tostring(Json.field(entry, "label"))
		local byLabel = data[scene][label]
		if byLabel == nil then
			byLabel = {}
			data[scene][label] = byLabel
		end
		byLabel[numeric(Json.field(entry, "round"))] = row
	end
	local lines: { string } = {
		("| Scene | %s p50 | %s p50 | p50 ratio | p50 paired range | %s p95 | %s p95 | p95 ratio | p95 paired range | %s p95 spread | %s p95 spread | Flag |"):format(
			first,
			second,
			first,
			second,
			first,
			second
		),
		"|---|---:|---:|---:|---|---:|---:|---:|---|---|---|---|",
	}
	for _, scene in order do
		local left = okRounds(data[scene][first])
		local right = okRounds(data[scene][second])
		local p50 = cell(left, right, "p50")
		local p95 = cell(left, right, "p95")
		local flag = ""
		if isEmpty(left) then
			local statuses: { [string]: boolean } = {}
			local firstRows: { [number]: Json.Object } = data[scene][first] or {}
			for _, row in firstRows do
				local status = Json.field(row, "status")
				statuses[if status == nil then "?" else tostring(status)] = true
			end
			local list: { string } = {}
			for status in statuses do
				table.insert(list, status)
			end
			table.sort(list)
			flag = ("%s unavailable (%s)"):format(first, table.concat(list, "/"))
		elseif isEmpty(right) then
			flag = ("%s unavailable"):format(second)
		else
			local slower: { string } = {}
			if Paired.consistentSlower(p50.ratio, p50.paired) then
				table.insert(slower, "p50")
			end
			if Paired.consistentSlower(p95.ratio, p95.paired) then
				table.insert(slower, "p95")
			end
			if #slower > 0 then
				flag = ("%s slower (%s)"):format(second, table.concat(slower, ", "))
			end
		end
		table.insert(
			lines,
			("| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |"):format(
				scene,
				Paired.number(p50.first),
				Paired.number(p50.second),
				Paired.number(p50.ratio, 3),
				range(p50.paired, 2),
				Paired.number(p95.first),
				Paired.number(p95.second),
				Paired.number(p95.ratio, 3),
				range(p95.paired, 2),
				range(values(left, "p95"), 4),
				range(values(right, "p95"), 4),
				flag
			)
		)
	end
	return lines
end

local function benchResults(benches: { Bench }): { [string]: Rounds }
	local results: { [string]: Rounds } = {}
	for _, bench in benches do
		local entries: Json.Array = Json.arrayField(bench.document, "results") or Json.array()
		for _, entry in entries do
			local object = Json.asObject(entry)
			if object ~= nil and Json.field(object, "p50_ms") ~= nil then
				local name = tostring(Json.field(object, "name"))
				local rounds = results[name]
				if rounds == nil then
					rounds = {}
					results[name] = rounds
				end
				rounds[bench.round] = object
			end
		end
	end
	return results
end

function Paired.benchTables(
	firstBenches: { Bench },
	secondBenches: { Bench },
	first: string,
	second: string
): { string }
	local left = benchResults(firstBenches)
	local right = benchResults(secondBenches)
	if next(left) == nil and next(right) == nil then
		return {}
	end
	local lines: { string } = {
		"",
		("| Microbenchmark | %s p50 | %s p50 | p50 ratio | p50 paired range | %s p95 | %s p95 | p95 ratio | Flag |"):format(
			first,
			second,
			first,
			second
		),
		"|---|---:|---:|---:|---|---:|---:|---:|---|",
	}
	local names: { [string]: boolean } = {}
	for name in left do
		names[name] = true
	end
	for name in right do
		names[name] = true
	end
	local sorted: { string } = {}
	for name in names do
		table.insert(sorted, name)
	end
	table.sort(sorted)
	for _, name in sorted do
		local leftRounds = left[name] or {}
		local rightRounds = right[name] or {}
		local p50 = cell(leftRounds, rightRounds, "p50_ms")
		local p95 = cell(leftRounds, rightRounds, "p95_ms")
		local slower: { string } = {}
		if Paired.consistentSlower(p50.ratio, p50.paired) then
			table.insert(slower, "p50")
		end
		if Paired.consistentSlower(p95.ratio, p95.paired) then
			table.insert(slower, "p95")
		end
		local flag = if #slower > 0 and string.sub(name, 1, 3) ~= "zz-"
			then ("%s slower (%s)"):format(second, table.concat(slower, ", "))
			else ""
		table.insert(
			lines,
			("| %s | %s | %s | %s | %s | %s | %s | %s | %s |"):format(
				name,
				Paired.number(p50.first),
				Paired.number(p50.second),
				Paired.number(p50.ratio, 3),
				range(p50.paired, 2),
				Paired.number(p95.first),
				Paired.number(p95.second),
				Paired.number(p95.ratio, 3),
				flag
			)
		)
	end
	table.insert(lines, "")
	table.insert(lines, "| Bench run | Yardstick p95 ms | Yardstick p95 drift % | CPU median drift % |")
	table.insert(lines, "|---|---:|---:|---:|")
	for _, benches in { firstBenches, secondBenches } do
		local ordered = table.clone(benches)
		table.sort(ordered, function(a: Bench, b: Bench): boolean
			return a.round < b.round
		end)
		for _, bench in ordered do
			local stem = string.match(bench.path, "([^/\\]+)%.json$") or bench.path
			table.insert(
				lines,
				("| %s | %.4f | %.1f | %.1f |"):format(
					string.sub(stem, 7),
					numeric(Json.field(bench.document, "yardstickP95Ms")),
					numeric(Json.field(bench.document, "yardstickDriftPct")),
					numeric(Json.field(bench.document, "yardstickMedianDriftPct"))
				)
			)
		end
	end
	return lines
end

local function percent(text: string): string
	local ratio = tonumber(text)
	if ratio == nil then
		return "n/a"
	end
	local change = (ratio - 1) * 100
	return ("%s%.1f%%"):format(if change < 0 then "-" else "+", math.abs(change))
end

function Paired.summary(lines: { string }, first: string, second: string): { string }
	local scenes, benches, unavailable = 0, 0, 0
	local slower: { string } = {}
	local kind: string? = nil
	for _, line in lines do
		if string.sub(line, 1, 8) == "| Scene " then
			kind = "scene"
			continue
		elseif string.sub(line, 1, 17) == "| Microbenchmark " then
			kind = "bench"
			continue
		elseif string.sub(line, 1, 4) == "|---" then
			continue
		elseif string.sub(line, 1, 1) ~= "|" then
			kind = nil
			continue
		elseif kind == nil then
			continue
		end
		local cells: { string } = {}
		for _, value in string.split(line, "|") do
			table.insert(cells, (string.gsub(value, "^%s*(.-)%s*$", "%1")))
		end
		table.remove(cells, 1)
		table.remove(cells)
		local name, flag = cells[1], cells[#cells]
		if kind == "scene" then
			scenes += 1
		else
			benches += 1
		end
		if string.find(flag, "unavailable", 1, true) then
			unavailable += 1
		elseif string.find(flag, second .. " slower (", 1, true) then
			local which = string.match(flag, "%((.-)%)") or ""
			table.insert(
				slower,
				("| %s%s | %s | %s | %s |"):format(
					name,
					if kind == "bench" then " (microbenchmark)" else "",
					percent(cells[4]),
					percent(cells[8]),
					which
				)
			)
		end
	end
	local measured = ("%d scenes%s"):format(
		scenes,
		if benches > 0 then (" and %d microbenchmarks"):format(benches) else ""
	)
	local summary: { string } = {}
	if #slower == 0 then
		table.insert(summary, "### Paired performance: PASS")
		table.insert(summary, "")
		table.insert(summary, ("%s is not consistently slower than %s in any of %s."):format(second, first, measured))
	else
		table.insert(summary, "### Paired performance: FAIL")
		table.insert(summary, "")
		table.insert(
			summary,
			("%s is consistently slower than %s in %d of %s."):format(second, first, #slower, measured)
		)
		table.insert(summary, "")
		table.insert(summary, "| Slower | p50 change | p95 change | Slower at |")
		table.insert(summary, "|---|---:|---:|---|")
		for _, row in slower do
			table.insert(summary, row)
		end
	end
	if unavailable > 0 then
		table.insert(summary, "")
		table.insert(summary, ("%d measurements were unavailable; see the full table."):format(unavailable))
	end
	table.insert(summary, "")
	table.insert(summary, "Consistently slower means the median ratio and every paired ratio are above 1.05.")
	return summary
end

function Paired.memoryTable(entries: { Json.Object }, first: string, second: string): ({ string }, { string })
	local groups: { [string]: { first: { Retained.Reading }, second: { Retained.Reading } } } = {}
	for _, entry in entries do
		local label = Json.stringField(entry, "label")
		if label ~= first and label ~= second then
			continue
		end
		local row = Json.field(entry, "row")
		local scene, round = Json.stringField(row, "scene"), Json.numberField(entry, "round")
		local reading = Retained.read(Json.field(row, "memory"))
		if scene == nil or round == nil or reading == nil then
			continue
		end
		local group = groups[scene]
		if group == nil then
			group = { first = {}, second = {} }
			groups[scene] = group
		end
		local target = if label == first then group.first else group.second
		target[round] = reading
	end
	local scenes: { string } = {}
	for scene in groups do
		table.insert(scenes, scene)
	end
	table.sort(scenes)
	local lines = {
		"",
		`| Retained scene | State | {first} KiB | {second} KiB | Growth KiB | Ratio | Flag |`,
		"|---|---|---:|---:|---:|---:|---|",
	}
	local flags: { string } = {}
	for _, scene in scenes do
		local group = groups[scene]
		for _, compared in Retained.compare(group.first, group.second) do
			local flag = if compared.regressed then second .. " retains more" else ""
			if compared.regressed then
				table.insert(flags, `{scene} ({compared.metric} retained memory)`)
			end
			table.insert(
				lines,
				("| %s | %s | %.1f | %.1f | %+.1f | %s | %s |"):format(
					scene,
					compared.metric,
					compared.first,
					compared.second,
					compared.deltaKb,
					Paired.number(compared.ratio, 3),
					flag
				)
			)
		end
	end
	return lines, flags
end

function Paired.benchRound(name: string, label: string): number?
	if string.sub(name, 1, #label + 7) ~= "bench-" .. label .. "-" or string.sub(name, -5) ~= ".json" then
		return nil
	end
	local digits = string.match(name, "%-(%d+)%.json$")
	return if digits ~= nil then tonumber(digits) else nil
end

return table.freeze(Paired)
