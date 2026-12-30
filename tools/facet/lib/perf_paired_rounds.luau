--!strict
local Json = require("./json")
local Retained = require("./perf_retained")
local Paired = {}

export type Rounds = { [number]: Json.Object }

export type Bench = { path: string, round: number, document: Json.Object }
export type Scope = { rounds: number, scenes: { string }, bench: boolean }

export type Cell = { first: number?, second: number?, ratio: number?, paired: { number } }

function Paired.armIndex(round: number, position: number, count: number): number
	return if round % 2 == 1 then position else count + 1 - position
end

local function positive(value: unknown): boolean
	return type(value) == "number" and value > 0 and value < math.huge
end

function Paired.benchOutcome(code: number, document: unknown): ({ string }, boolean)
	local errors: { string } = {}
	if code ~= 0 then
		table.insert(errors, `benchmark command exited {code}`)
	end
	if
		Json.field(document, "schema") ~= "facet-bench/1"
		or Json.field(document, "status") ~= "PASS"
		or Json.field(document, "proofStatus") ~= "stable-cpu-rate-trend"
	then
		table.insert(errors, "benchmark report is missing, failed or unstable")
	end
	local drift = Json.numberField(document, "yardstickMedianDriftPct")
	if
		not positive(Json.field(document, "yardstickP95Ms"))
		or drift == nil
		or drift ~= drift
		or drift < 0
		or drift > 25
	then
		table.insert(errors, "benchmark yardstick is missing or unstable")
	end
	local rows = Json.arrayField(document, "results")
	if rows == nil or #rows == 0 then
		table.insert(errors, "benchmark measurements are missing")
		return errors, false
	end
	local validMeasurements = true
	local names: { [string]: boolean } = {}
	for _, row in rows do
		local name = Json.stringField(row, "name")
		local p50, p95, p99 =
			Json.numberField(row, "p50_ms"), Json.numberField(row, "p95_ms"), Json.numberField(row, "p99_ms")
		local samples = Json.numberField(row, "samples")
		if name == nil or name == "" or names[name] then
			validMeasurements = false
			table.insert(errors, "benchmark measurement has a missing or duplicate name")
		else
			names[name] = true
		end
		if
			not positive(p50)
			or not positive(p95)
			or not positive(p99)
			or (p50 ~= nil and p95 ~= nil and p50 > p95)
			or (p95 ~= nil and p99 ~= nil and p95 > p99)
			or samples == nil
			or samples < 1
			or samples % 1 ~= 0
		then
			validMeasurements = false
			table.insert(errors, `benchmark {name or "unknown"} has invalid measurements`)
		end
	end
	local calibration = validMeasurements
		and code == 2
		and Json.field(document, "schema") == "facet-bench/1"
		and Json.field(document, "status") == "FAIL"
		and Json.field(document, "proofStatus") == "unstable-cpu-rate"
		and Json.field(document, "failureKind") == "calibration"
		and Json.numberField(document, "expectedMeasurements") == #rows
		and positive(Json.field(document, "yardstickP95Ms"))
		and positive(drift)
		and (drift :: number) > 25
	return errors, calibration
end

function Paired.validate(
	scope: Scope,
	entries: { Json.Object },
	firstBenches: { Bench },
	secondBenches: { Bench },
	first: string,
	second: string
): { string }
	local errors: { string } = {}
	local selected: { [string]: boolean } = {}
	for _, scene in scope.scenes do
		selected[scene] = true
	end
	local seen: { [string]: boolean } = {}
	for _, entry in entries do
		local label, round = Json.stringField(entry, "label"), Json.numberField(entry, "round")
		if label ~= first and label ~= second then
			continue
		end
		local row = Json.field(entry, "row")
		local scene = Json.stringField(row, "scene")
		if
			round == nil
			or round < 1
			or round > scope.rounds
			or round % 1 ~= 0
			or scene == nil
			or not selected[scene]
		then
			table.insert(errors, "scene result is outside the expected comparison scope")
			continue
		end
		local key = `{label}\0{round}\0{scene}`
		local p50, p95 = Json.numberField(row, "p50"), Json.numberField(row, "p95")
		if
			seen[key]
			or Json.field(row, "status") ~= "ok"
			or not positive(p50)
			or not positive(p95)
			or (p50 ~= nil and p95 ~= nil and p50 > p95)
		then
			table.insert(errors, `{label} round {round} scene {scene} is duplicate or unavailable`)
		end
		seen[key] = true
		local _, memoryProblem = Retained.read(Json.field(row, "memory"))
		if memoryProblem then
			table.insert(errors, `{label} round {round} scene {scene}: {memoryProblem}`)
		end
	end
	for _, label in { first, second } do
		for round = 1, scope.rounds do
			for _, scene in scope.scenes do
				if not seen[`{label}\0{round}\0{scene}`] then
					table.insert(errors, `{label} round {round} scene {scene} is missing`)
				end
			end
		end
	end
	local expected: { [string]: boolean }? = nil
	for index, benches in { firstBenches, secondBenches } do
		local label = if index == 1 then first else second
		local rounds: { [number]: boolean } = {}
		for _, bench in benches do
			if
				not scope.bench
				or bench.round < 1
				or bench.round > scope.rounds
				or bench.round % 1 ~= 0
				or rounds[bench.round]
			then
				table.insert(errors, `{label} benchmark round {bench.round} is outside the expected comparison scope`)
			end
			rounds[bench.round] = true
			for _, detail in Paired.benchOutcome(0, bench.document) do
				table.insert(errors, `{label} round {bench.round}: {detail}`)
			end
			local names: { [string]: boolean } = {}
			for _, row in Json.arrayField(bench.document, "results") or Json.array() do
				local name = Json.stringField(row, "name")
				if name then
					names[name] = true
				end
			end
			if expected then
				for name in expected do
					if not names[name] then
						table.insert(errors, `{label} round {bench.round}: benchmark {name} is missing`)
					end
				end
				for name in names do
					if not expected[name] then
						table.insert(
							errors,
							`{label} round {bench.round}: benchmark {name} has no matching measurement`
						)
					end
				end
			else
				expected = names
			end
		end
		if scope.bench then
			for round = 1, scope.rounds do
				if not rounds[round] then
					table.insert(errors, `{label} benchmark round {round} is missing`)
				end
			end
		end
	end
	return errors
end

Paired.SCENES = {
	"hud-binding-storm",
	"settings-churn",
	"scroll-focus-traversal",
	"collection-mutation",
	"animation-interruption",
	"locale-textsize-change",
	"async-image-burst",
	"shadow-storm",
	"virtual-list-scroll",
	"native-scroll-drag",
	"dense-hud",
	"stylesheet-state-churn",
	"async-image-grid",
	"screen-lifecycle-churn",
	"theme-swap-flat",
	"theme-swap-metrics",
	"dense-motion",
	"control-motion",
	"theme-swap-assets",
	"lab-dense-scroll",
	"lab-collection-churn",
	"adaptive-navigation-images",
	"navigation-customization",
	"alert-present-dismiss",
	"picker-menu-open-close",
	"picker-segmented-textsize",
	"radial-menu-open-close",
}

local SCENE_SECONDS: { [string]: number } = {
	["hud-binding-storm"] = 1.3,
	["settings-churn"] = 5.0,
	["scroll-focus-traversal"] = 2.8,
	["collection-mutation"] = 1.9,
	["animation-interruption"] = 1.2,
	["locale-textsize-change"] = 1.3,
	["async-image-burst"] = 1.2,
	["shadow-storm"] = 1.2,
	["virtual-list-scroll"] = 1.4,
	["native-scroll-drag"] = 1.3,
	["dense-hud"] = 1.3,
	["stylesheet-state-churn"] = 1.3,
	["async-image-grid"] = 5.4,
	["screen-lifecycle-churn"] = 8.1,
	["theme-swap-flat"] = 2.2,
	["theme-swap-metrics"] = 2.9,
	["dense-motion"] = 1.7,
	["control-motion"] = 1.4,
	["theme-swap-assets"] = 3.1,
	["lab-dense-scroll"] = 1.4,
	["lab-collection-churn"] = 2.0,
	["adaptive-navigation-images"] = 1.7,
	["navigation-customization"] = 1.4,
	["alert-present-dismiss"] = 3.1,
	["picker-menu-open-close"] = 4.6,
	["picker-segmented-textsize"] = 1.2,
	["radial-menu-open-close"] = 3.5,
}
Paired.SCENE_SECONDS = table.freeze(SCENE_SECONDS)

function Paired.shard(index: number, count: number): { string }
	local order = table.clone(Paired.SCENES)
	table.sort(order, function(left: string, right: string): boolean
		local a, b = Paired.SCENE_SECONDS[left] or math.huge, Paired.SCENE_SECONDS[right] or math.huge
		if a ~= b then
			return a > b
		end
		return (table.find(Paired.SCENES, left) :: number) < (table.find(Paired.SCENES, right) :: number)
	end)
	local loads = table.create(count, 0)
	local owner: { [string]: number } = {}
	for _, scene in order do
		local lightest = 1
		for candidate = 2, count do
			if loads[candidate] < loads[lightest] then
				lightest = candidate
			end
		end
		owner[scene] = lightest
		loads[lightest] += Paired.SCENE_SECONDS[scene] or math.huge
	end
	local share: { string } = {}
	for _, scene in Paired.SCENES do
		if owner[scene] == index then
			table.insert(share, scene)
		end
	end
	return share
end

function Paired.median(values: { number }): number?
	if #values == 0 then
		return nil
	end
	local sorted = table.clone(values)
	table.sort(sorted)
	local middle = #sorted // 2
	if #sorted % 2 == 1 then
		return sorted[middle + 1]
	end
	return (sorted[middle] + sorted[middle + 1]) / 2
end

function Paired.number(value: number?, digits: number?): string
	if value == nil then
		return "n/a"
	end
	return ("%." .. tostring(digits or 4) .. "f"):format(value)
end

function Paired.consistentSlower(ratio: number?, paired: { number }): boolean
	if ratio == nil or ratio <= 1.05 or #paired == 0 then
		return false
	end
	for _, value in paired do
		if value <= 1.05 then
			return false
		end
	end
	return true
end

function Paired.sceneRow(output: string): Json.Object?
	local normalized = string.gsub(output, "\r\n", "\n")
	for _, text in string.split(normalized, "\n") do
		if string.sub(text, 1, 2) == "@@" then
			return Json.asObject(Json.decode(string.sub(text, 3)))
		end
	end
	return nil
end

return {
	SCENES = Paired.SCENES,
	SCENE_SECONDS = Paired.SCENE_SECONDS,
	armIndex = Paired.armIndex,
	benchOutcome = Paired.benchOutcome,
	consistentSlower = Paired.consistentSlower,
	median = Paired.median,
	number = Paired.number,
	sceneRow = Paired.sceneRow,
	shard = Paired.shard,
	validate = Paired.validate,
}
