--!strict
local Verify = require("@verify/src/core")
local Cli = require("../lib/cli")
local Evidence = require("../lib/perf_evidence")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Lute = require("@verify/src/lute")
local Paired = require("../lib/perf_paired")
local Retained = require("../lib/perf_retained")
local Reports = require("./perf_reports")

local readJson = Reports.readJson

export type SpecRow = { spec: string, cases: number, casesMs: number }

local function specRows(outcome: unknown): { SpecRow }
	local results = Json.arrayField(Json.objectField(Json.objectField(outcome, "execution"), "report"), "results")
	if results == nil then
		error("the gate outcome has no execution.report.results", 0)
	end
	local rows: { SpecRow } = {}
	local bySource: { [string]: SpecRow } = {}
	for _, result in results do
		local value = Json.field(result, "source")
		local source = if value == nil then "unknown" else tostring(value)
		local row = bySource[source]
		if row == nil then
			row = { spec = source, cases = 0, casesMs = 0 }
			bySource[source] = row
			table.insert(rows, row)
		end
		row.cases += 1
		row.casesMs += (Json.numberField(result, "durationMicros") or 0) / 1000
	end
	return rows
end

local function specTable(rows: { SpecRow }): string
	local lines = { "spec\tcases\tcases_ms" }
	for _, row in rows do
		table.insert(lines, `{row.spec}\t{row.cases}\t{row.casesMs}`)
	end
	return table.concat(lines, "\n") .. "\n"
end

local function specTimings(invocation: Cli.Invocation): number
	local source = invocation.positional[2] or "artifacts/verify/native/gate/latest.json"
	local output = invocation.positional[3] or "artifacts/spec-timings.tsv"
	if not Files.isFile(source) then
		print(("perf spec-timings: FAIL - %s is missing; run the gate first"):format(source))
		return 1
	end
	local ok, rows = pcall(specRows, readJson(source))
	if not ok then
		print(("perf spec-timings: FAIL - %s"):format(tostring(rows)))
		return 1
	end
	Files.write(output, specTable(rows :: { SpecRow }))
	print(`spec timings from the last gate outcome: {output}`)
	return 0
end

local function decode(text: string): unknown
	return Json.decode(text)
end

local function budgetFixture(): string
	local scenes: { string } = {}
	for index = 1, 15 do
		table.insert(
			scenes,
			('"scene-%02d": {"observed_p95_ms": 0.5, "frameTargetHz": 30, "ceilingMs": 8.3, "hint": "profile it"}'):format(
				index
			)
		)
	end
	return ([[{
		"schema": "facet-perf-budgets/2",
		"evidenceClass": "lute",
		"frameCeiling": {"uiShare": 0.25, "directionality": "one-way", "note": "Passing it proves NOTHING about a device."},
		"scenes": {%s},
		"deviceBudgets": {
			"console-physical": {"budgetMs": 4.1, "frameTargetHz": 60, "measured": false},
			"desktop-retail": {"budgetMs": 4.1, "frameTargetHz": 60, "measured": false},
			"phone-physical": {"budgetMs": 8.3, "frameTargetHz": 30, "measured": false}
		}
	}]]):format(table.concat(scenes, ", "))
end

local function noRows(_class: string): number
	return 0
end

local function contains(list: { string }, fragment: string): boolean
	for _, item in list do
		if string.find(item, fragment, 1, true) ~= nil then
			return true
		end
	end
	return false
end

local function expectContains(list: { string }, fragment: string)
	Verify.expect(table.concat(list, "\n")):toContain(fragment)
end

local HEADLESS_METRICS = [[{
	"frameWorkMs": {"measured": false, "reason": "headless"},
	"updateMs": {"measured": true, "p95_ms": 0.1},
	"instances": {"measured": true, "count": 4},
	"connections": {"measured": true, "count": 2},
	"memoryKb": {"measured": true, "kb": 12},
	"inputToVisibleMs": {"measured": true, "p95_ms": 0.2},
	"themeSwap": {"measured": false, "reason": "not a theme scene"}
}]]

local EVIDENCE_CLASSES = [=[[
	{"id": "lute", "level": "E1", "instrument": "os.clock", "proves": "trend", "cannotProve": "device"},
	{"id": "desktop-retail", "level": "E4", "instrument": "MicroProfiler", "proves": "device", "cannotProve": "other devices", "rows": 0},
	{"id": "phone-physical", "level": "E4", "instrument": "MicroProfiler", "proves": "device", "cannotProve": "other devices", "rows": 0},
	{"id": "console-physical", "level": "E4", "instrument": "MicroProfiler", "proves": "device", "cannotProve": "other devices", "rows": 0}
]]=]

local function metricsReport(runs: string, extra: string?): string
	return ([[{"evidenceClasses": %s, "runs": [%s]%s}]]):format(EVIDENCE_CLASSES, runs, extra or "")
end

local function headlessRun(scene: string, metricsText: string?): string
	return ([[{"scene": "%s", "device": "floorAndroid", "evidenceClass": "lute", "evidenceLevel": "E1", "authoritative": false, "deviceRun": false, "metrics": %s}]]):format(
		scene,
		metricsText or HEADLESS_METRICS
	)
end

local PRODUCTION_EXTRAS: { [string]: string } = {
	["virtual-list-scroll"] = [[{"logicalRows": 1000, "windowedRows": 24}]],
	["native-scroll-drag"] = [[{"dragMoves": 4, "drops": 1}]],
	["dense-hud"] = [[{"activationCount": 5, "activationText": "Boost x5"}]],
	["stylesheet-state-churn"] = [[{"tagsPerPass": 3}]],
	["async-image-grid"] = [[{}]],
	["screen-lifecycle-churn"] = [[{}]],
	["alert-present-dismiss"] = [[{"opens": 4, "surfaceItems": 3, "settled": 4}]],
	["picker-menu-open-close"] = [[{"opens": 4, "surfaceItems": 6, "presentation": "picker", "settled": 4}]],
	["picker-segmented-textsize"] = [[{"segmented": {"segments": 3, "textSizeBefore": 14, "textSizeAfter": 18}}]],
	["radial-menu-open-close"] = [[{"opens": 2, "surfaceItems": 6, "settled": 2}]],
	["dense-motion"] = [[{"springs": 20, "springsMoving": 20, "beats": 1, "beatCallbacks": 1, "windowedRows": 10, "logicalRows": 100, "motionSteps": 3}]],
	["control-motion"] = [[{"rekeys": 1, "flips": 1, "pulses": 1, "pops": 1, "staggerHeld": 1, "flipsSeen": 1, "shakesSeen": 1, "popsSeen": 1, "motionSteps": 2, "motionTransactions": 2}]],
	["theme-swap-flat"] = [[{"themeSwap": {"measured": true, "controlsRetained": true, "metricChanges": 0, "imageChanges": 0, "paintChanges": 9}}]],
	["theme-swap-metrics"] = [[{"themeSwap": {"measured": true, "controlsRetained": true, "metricChanges": 4}}]],
	["theme-swap-assets"] = [[{"themeSwap": {"measured": true, "controlsRetained": true, "metricChanges": 4, "imageChanges": 2}}]],
}

local function scenesReport(overrides: { [string]: string }?): string
	local runs: { string } = {}
	local names = table.clone(Evidence.PRODUCTION_ORDER)
	table.move(Evidence.THEME_ORDER, 1, #Evidence.THEME_ORDER, #names + 1, names)
	for _, scene in names do
		local extras = if overrides ~= nil and overrides[scene] ~= nil
			then overrides[scene]
			else PRODUCTION_EXTRAS[scene]
		local async = if scene == "async-image-grid" then [[, "async": {"completed": 12}]] else ""
		table.insert(
			runs,
			([[{"scene": "%s", "device": "floorAndroid", "evidenceClass": "lute", "dataset": "perf-dataset/1", "extras": %s%s}]]):format(
				scene,
				extras,
				async
			)
		)
	end
	table.insert(runs, [[{"scene": "dense-hud", "device": "consoleTenFoot", "evidenceClass": "lute"}]])
	return ([[{"schema": "facet-perf/2", "generatedAt": "2026-10-14T09:00:00Z", "runs": [%s]}]]):format(
		table.concat(runs, ", ")
	)
end

local PLACE_XML = [==[<roblox version="4">
	<Item class="ReplicatedStorage" referent="1">
		<Properties><string name="Name">ReplicatedStorage</string></Properties>
		<Item class="ModuleScript" referent="2">
			<Properties>
				<string name="Name">FacetScenarios</string>
				<ProtectedString name="Source"><![CDATA[return {}]]></ProtectedString>
			</Properties>
			<Item class="ModuleScript" referent="3">
				<Properties>
					<string name="Name">dataset</string>
					<ProtectedString name="Source"><![CDATA[local dataset = {}
dataset.VERSION = "perf-dataset/3"
return dataset
]]></ProtectedString>
				</Properties>
			</Item>
			<Item class="Script" referent="4">
				<Properties>
					<string name="Name">rows</string>
					<ProtectedString name="Source"><![CDATA[print("plugin:Install") return {}]]></ProtectedString>
				</Properties>
			</Item>
		</Item>
	</Item>
</roblox>]==]

local function memoryFixture(mounted: number?, teardown: number?): Json.Object
	local result = Json.object()
	local fields: { [string]: string | number } = {
		method = Lute.memory.METHOD,
		cycles = Retained.CYCLES,
		baselineHeapKb = 1000,
		baselineAllocations = 10,
		mountedAllocations = 10,
		teardownAllocations = 10,
	}
	for key, value in fields do
		Json.set(result, key, value)
	end
	Json.set(result, "mountedHeapKb", 1000 + (mounted or 1000))
	Json.set(result, "teardownHeapKb", 1000 + (teardown or 0))
	Json.set(result, "mountedKb", mounted or 1000)
	Json.set(result, "releasedKb", (mounted or 1000) - (teardown or 0))
	Json.set(result, "teardownRetainedKb", teardown or 0)
	return result
end

local function pairedEntries(lines: { string }): { Json.Object }
	local entries: { Json.Object } = {}
	for _, line in lines do
		local entry = Json.asObject(Json.decode(line)) or Json.object()
		local row = Json.asObject(Json.field(entry, "row"))
		if row ~= nil and Json.field(row, "memory") == nil then
			Json.set(row, "memory", memoryFixture())
		end
		table.insert(entries, entry)
	end
	return entries
end

local function benchDocument(round: number, label: string, p50: number, p95: number): Paired.Bench
	return {
		path = ("out/bench-%s-%d.json"):format(label, round),
		round = round,
		document = Json.asObject(
			decode(
				([[{"yardstickP95Ms": 0.5, "yardstickDriftPct": 1.26, "yardstickMedianDriftPct": 0.4, "results": [{"name": "row-build", "p50_ms": %s, "p95_ms": %s}, {"name": "zz-yardstick-cpu", "p50_ms": %s, "p95_ms": %s}, {"name": "skipped", "p50_ms": null}]}]]):format(
					tostring(p50),
					tostring(p95),
					tostring(p50),
					tostring(p95)
				)
			)
		) or Json.object(),
	}
end

local function requiredBench(round: number, label: string): Paired.Bench
	return {
		path = `out/bench-{label}-{round}.json`,
		round = round,
		document = assert(Json.asObject(decode([[{
			"schema": "facet-bench/1", "status": "PASS", "proofStatus": "stable-cpu-rate-trend",
			"yardstickP95Ms": 0.5, "yardstickDriftPct": 1.2, "yardstickMedianDriftPct": 1.2,
			"results": [{"name": "table-resize-drag", "p50_ms": 1, "p95_ms": 2, "p99_ms": 3, "samples": 1500}]
		}]]))),
	}
end

local function requiredPairs(): (Paired.Scope, { Json.Object }, { Paired.Bench }, { Paired.Bench })
	local entries: { Json.Object } = {}
	local first, second = {}, {}
	for round = 1, 2 do
		for _, label in { "base", "cand" } do
			table.insert(
				entries,
				assert(
					Json.asObject(
						decode(
							([[{"label":"%s","round":%d,"row":{"scene":"dense-hud","status":"ok","p50":1,"p95":2}}]]):format(
								label,
								round
							)
						)
					)
				)
			)
		end
		table.insert(first, requiredBench(round, "base"))
		table.insert(second, requiredBench(round, "cand"))
	end
	for _, entry in entries do
		Json.set(assert(Json.asObject(Json.field(entry, "row"))), "memory", memoryFixture())
	end
	return { rounds = 2, scenes = { "dense-hud" }, bench = true }, entries, first, second
end

return {
	PLACE_XML = PLACE_XML,
	benchDocument = benchDocument,
	budgetFixture = budgetFixture,
	contains = contains,
	decode = decode,
	expectContains = expectContains,
	headlessRun = headlessRun,
	memoryFixture = memoryFixture,
	metricsReport = metricsReport,
	noRows = noRows,
	pairedEntries = pairedEntries,
	requiredBench = requiredBench,
	requiredPairs = requiredPairs,
	scenesReport = scenesReport,
	specRows = specRows,
	specTable = specTable,
	specTimings = specTimings,
}
