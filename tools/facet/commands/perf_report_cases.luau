--!strict
local Verify = require("@verify/src/core")
local Evidence = require("../lib/perf_evidence")
local Lute = require("@verify/src/lute")
local Place = require("../lib/perf_place")
local Fixtures = require("./perf_fixtures")
local PairFixtures = require("./perf_pair_fixtures")

local decode = Fixtures.decode
local budgetFixture = Fixtures.budgetFixture
local noRows = Fixtures.noRows
local contains = Fixtures.contains
local expectContains = Fixtures.expectContains
local metricsReport = Fixtures.metricsReport
local headlessRun = Fixtures.headlessRun
local scenesReport = Fixtures.scenesReport
local PLACE_XML = Fixtures.PLACE_XML
local REGISTRATIONS = PairFixtures.REGISTRATIONS

REGISTRATIONS.budgets = function(harness: Verify.Harness, prefix: string): ()
	local idPrefix = prefix
	prefix ..= "budgets::"
	harness:case(prefix .. "budgets: a complete budget file passes while the run did not check device budgets", {
		id = idPrefix .. "budgets: a complete budget file passes while the run did not check device budgets",
		run = function(test: Verify.Context): ()
			local outcome = Evidence.budgets(decode(budgetFixture()), decode("{}"), noRows)
			Verify.expect(outcome.errors):toEqual({})
			Verify.expect(outcome.summary):toBe(
				"perf budgets ok: 15 scene budgets carry baseline+frame target; 3 device budget(s) declared and unmeasured (PENDING_PHYSICAL: console-physical, desktop-retail, phone-physical)"
			)
		end,
	})
	harness:case(prefix .. "budgets: a measured device budget without a stored capture is a fabricated claim", {
		id = idPrefix .. "budgets: a measured device budget without a stored capture is a fabricated claim",
		run = function(test: Verify.Context): ()
			local fixture = string.gsub(
				budgetFixture(),
				'"phone%-physical": {"budgetMs": 8.3, "frameTargetHz": 30, "measured": false}',
				'"phone-physical": {"budgetMs": 8.3, "frameTargetHz": 30, "measured": true}'
			)
			local refused = Evidence.budgets(decode(fixture), decode("{}"), noRows)
			local counted = Evidence.budgets(
				decode(fixture),
				decode("{}"),
				Evidence.deviceRowCounter({ decode([[{"evidenceClass": "phone-physical", "rows": [{}, {}]}]]) })
			)
			expectContains(refused.errors, "device budget phone-physical claims measured=true")
			Verify.expect(counted.errors):toEqual({})
			expectContains({ counted.summary }, "1 MEASURED and enforced (phone-physical)")
		end,
	})
	harness:case(prefix .. "budgets: an unreported device-budget skip in the last run fails", {
		id = idPrefix .. "budgets: an unreported device-budget skip in the last run fails",
		run = function(test: Verify.Context): ()
			local report =
				decode([[{"budget": {"checked": true, "skippedDeviceBudgets": [{"class": "phone-physical"}]}}]])
			local outcome = Evidence.budgets(decode(budgetFixture()), report, noRows)
			expectContains(
				outcome.errors,
				"the last perf run recorded skipped device budgets ['phone-physical'] but ['console-physical', 'desktop-retail', 'phone-physical'] are declared unmeasured"
			)
		end,
	})
	harness:case(prefix .. "budgets: schema, ceiling, scene and device faults are each reported", {
		id = idPrefix .. "budgets: schema, ceiling, scene and device faults are each reported",
		run = function(test: Verify.Context): ()
			local outcome = Evidence.budgets(
				decode(
					[[{"schema": "facet-perf-budgets/1", "frameCeiling": {"uiShare": 2}, "scenes": {"a": {"ceilingMs": 0}}, "deviceBudgets": {"phone-physical": {"measured": "yes", "budgetMs": 0}}}]]
				),
				decode("{}"),
				noRows
			)
			expectContains(outcome.errors, "unexpected schema 'facet-perf-budgets/1'")
			expectContains(outcome.errors, "the scene budgets must be labelled")
			expectContains(outcome.errors, "frameCeiling.uiShare is not a fraction: 2")
			expectContains(outcome.errors, "frameCeiling must declare its one-way directionality")
			expectContains(outcome.errors, "only 1 scene budgets")
			expectContains(outcome.errors, "a: non-positive frame ceiling")
			expectContains(outcome.errors, "a: no actionable hint")
			expectContains(outcome.errors, "device budgets missing for ['console-physical', 'desktop-retail']")
			expectContains(outcome.errors, "device budget phone-physical: measured must be true or false, not 'yes'")
			expectContains(outcome.errors, "device budget phone-physical: no positive budgetMs")
		end,
	})
end

REGISTRATIONS.metrics = function(harness: Verify.Harness, prefix: string): ()
	local idPrefix = prefix
	prefix ..= "metrics::"
	harness:case(prefix .. "metrics: a headless record with all metric rows passes", {
		id = idPrefix .. "metrics: a headless record with all metric rows passes",
		run = function(test: Verify.Context): ()
			local outcome = Evidence.metrics(decode(metricsReport(headlessRun("dense-hud"))))
			Verify.expect(outcome.errors):toEqual({})
			Verify.expect(outcome.summary):toBe(
				"perf metrics ok: 1 headless record(s) carry all 7 metric rows; 0 ingested device rows; M6 measured in 1 scene(s)"
			)
		end,
	})
	harness:case(prefix .. "metrics: absent, unexplained and unblinded metrics fail", {
		id = idPrefix .. "metrics: absent, unexplained and unblinded metrics fail",
		run = function(test: Verify.Context): ()
			local metricsText =
				[[{"frameWorkMs": {"measured": true}, "updateMs": {"measured": false}, "connections": {"measured": false}, "memoryKb": {"measured": true}}]]
			local outcome = Evidence.metrics(
				decode(metricsReport(headlessRun("dense-hud", metricsText), [[, "injectedRegression": "x"]]))
			)
			expectContains(outcome.errors, "injectedRegression stamp")
			expectContains(outcome.errors, "dense-hud@floorAndroid: metric instances missing entirely")
			expectContains(outcome.errors, "dense-hud@floorAndroid: metric updateMs is unmeasured but gives no reason")
			expectContains(outcome.errors, "frameWorkMs must be explicitly blind")
			expectContains(outcome.errors, "updateMs must be measured")
			expectContains(outcome.errors, "connections require a measurement")
			expectContains(outcome.errors, "no scene measures input-to-visible latency (M6)")
		end,
	})
	harness:case(prefix .. "metrics: a device row is held to the device contract", {
		id = idPrefix .. "metrics: a device row is held to the device contract",
		run = function(test: Verify.Context): ()
			local device =
				[[{"scene": "dense-hud", "device": {"name": "Pixel 4a", "live": {"deviceId": "sim", "scalingMode": "DeviceSimulator"}}, "evidenceClass": "phone-physical", "evidenceLevel": "E1", "identity": {"studioVersion": "0.700"}, "metrics": {"frameWorkMs": {"measured": true, "p95_ms": -1}}, "provenance": {"isStudio": true, "clientKind": "studio", "instrument": "MicroProfiler", "deviceModel": "Pixel 7", "capturedAt": "2026-10-01", "attestedBy": ""}}]]
			local outcome = Evidence.metrics(
				decode(
					metricsReport(
						headlessRun("dense-hud") .. ", " .. device,
						[=[, "rejectedDeviceRows": [{"scene": "a", "fileClass": "x", "rowClass": "y"}]]=]
					)
				)
			)
			expectContains(outcome.notes, "NOTE rejected row a: file 'x' vs row 'y'")
			expectContains(outcome.errors, "a phone-physical row must carry E4, not 'E1'")
			expectContains(outcome.errors, "M1 p95_ms is -1")
			expectContains(outcome.errors, "is missing metric memoryKb")
			expectContains(outcome.errors, "carries identity.studioVersion")
			expectContains(outcome.errors, "carries a Studio device-simulator preset id")
			expectContains(outcome.errors, "carries a Studio device-simulator scaling mode")
			expectContains(outcome.errors, "provenance.isStudio must be the boolean false")
			expectContains(outcome.errors, "provenance.clientKind is 'studio', expected 'retail'")
			expectContains(outcome.errors, "provenance.attestedBy is missing or empty")
			expectContains(outcome.errors, "provenance.deviceModel 'Pixel 7' disagrees with device.name 'Pixel 4a'")
			expectContains(outcome.errors, "dense-hud@{'name': 'Pixel 4a', 'live':")
		end,
	})
	harness:case(prefix .. "metrics: device-class rows must have been ingested", {
		id = idPrefix .. "metrics: device-class rows must have been ingested",
		run = function(test: Verify.Context): ()
			local classes = [=[[
					{"id": "desktop-retail", "level": "E4", "instrument": "i", "proves": "p", "cannotProve": "c", "rows": 3},
					{"id": "phone-physical", "level": "E4", "instrument": "i", "proves": "p", "cannotProve": "c", "rows": 2},
					{"id": "console-physical", "level": "E4", "instrument": "i", "proves": "p", "cannotProve": "c"}
				]]=]
			local report = ([[{"evidenceClasses": %s, "ingestedDeviceRows": ["phone-physical:capture.json#1"], "runs": [%s]}]]):format(
				classes,
				headlessRun("dense-hud")
			)
			local outcome = Evidence.metrics(decode(report))
			expectContains(outcome.errors, "class desktop-retail claims 3 rows that were never ingested")
			Verify.expect(not contains(outcome.errors, "phone-physical claims"))
				:toBeTrueWith("an ingested class was refused")
			Verify.expect(not contains(outcome.errors, "console-physical claims"))
				:toBeTrueWith("an absent row count was refused")
		end,
	})
end

REGISTRATIONS.scenes = function(harness: Verify.Harness, prefix: string): ()
	local idPrefix = prefix
	prefix ..= "scenes::"
	harness:case(prefix .. "scenes: every production scene doing its work passes", {
		id = idPrefix .. "scenes: every production scene doing its work passes",
		run = function(test: Verify.Context): ()
			local outcome = Evidence.scenes(decode(scenesReport()), false)
			Verify.expect(outcome.errors):toEqual({})
			Verify.expect(outcome.summary):toBe("perf scenes ok: 12 production scenes did their work at floorAndroid")
		end,
	})
	harness:case(prefix .. "scenes: idle production workloads fail with their recorded extras", {
		id = idPrefix .. "scenes: idle production workloads fail with their recorded extras",
		run = function(test: Verify.Context): ()
			local outcome = Evidence.scenes(
				decode(scenesReport({
					["virtual-list-scroll"] = [[{"logicalRows": 10, "windowedRows": 10}]],
					["dense-hud"] = [[{"activationCount": 5, "activationText": "Boost x4"}]],
				})),
				false
			)
			expectContains(
				outcome.errors,
				"virtual-list-scroll: windowing looks wrong: {'logicalRows': 10, 'windowedRows': 10} (expect a small window over >=1000 rows)"
			)
			expectContains(outcome.errors, "dense-hud: the activate chain did not reach the mounted text")
			expectContains(outcome.notes, "note: read artifacts/phase-4/perf.json, recorded 2026-10-14T09:00:00Z")
		end,
	})
	harness:case(prefix .. "scenes: theme swaps must retain controls and change the right rules", {
		id = idPrefix .. "scenes: theme swaps must retain controls and change the right rules",
		run = function(test: Verify.Context): ()
			local passing = Evidence.scenes(decode(scenesReport()), true)
			local failing = Evidence.scenes(
				decode(scenesReport({
					["theme-swap-flat"] = [[{"themeSwap": {"measured": true, "controlsRetained": false, "metricChanges": 1, "imageChanges": 0, "paintChanges": 9}}]],
					["theme-swap-assets"] = [[{}]],
				})),
				true
			)
			Verify.expect(passing.errors):toEqual({})
			Verify.expect(passing.summary):toBe("perf scenes ok: 3 theme-swap scenes did their work at floorAndroid")
			expectContains(failing.errors, "theme-swap-flat: the swap rebuilt the mounted controls")
			expectContains(failing.errors, "theme-swap-flat: a palette-only swap must change paint rules")
			expectContains(failing.errors, "theme-swap-assets: no measured themeSwap in extras ({})")
		end,
	})
	harness:case(prefix .. "scenes: the schema, the console profile and async completion are required", {
		id = idPrefix .. "scenes: the schema, the console profile and async completion are required",
		run = function(test: Verify.Context): ()
			local outcome = Evidence.scenes(
				decode(
					[[{"schema": "facet-perf/1", "runs": [{"scene": "async-image-grid", "device": "floorAndroid", "evidenceClass": "lute", "dataset": "d", "extras": {}, "async": {"completed": 0}}]}]]
				),
				false
			)
			expectContains(outcome.errors, "unexpected schema 'facet-perf/1'; expected facet-perf/2")
			expectContains(outcome.errors, "no consoleTenFoot runs")
			expectContains(outcome.errors, "dense-hud: no floorAndroid run recorded")
			expectContains(outcome.errors, "async-image-grid: the provider completed nothing ({'completed': 0})")
			expectContains(outcome.notes, "recorded unknown")
		end,
	})
end

REGISTRATIONS.place = function(harness: Verify.Harness, prefix: string): ()
	local idPrefix = prefix
	prefix ..= "place::"
	harness:case(prefix .. "place: the built place index joins names and reads protected sources", {
		id = idPrefix .. "place: the built place index joins names and reads protected sources",
		run = function(test: Verify.Context): ()
			local tree, order = Place.index(Lute.model.read(PLACE_XML))
			local dataset = tree["ReplicatedStorage/FacetScenarios/dataset"]
			Verify.expect(order):toEqual({
				"ReplicatedStorage",
				"ReplicatedStorage/FacetScenarios",
				"ReplicatedStorage/FacetScenarios/dataset",
				"ReplicatedStorage/FacetScenarios/rows",
			})
			Verify.expect(dataset and dataset.class):toBe("ModuleScript")
			Verify.expect(
				dataset ~= nil and string.find(dataset.source, 'dataset.VERSION = "perf-dataset/', 1, true) ~= nil
			)
				:toBeTrueWith("the dataset source lost its version marker")
		end,
	})
	harness:case(prefix .. "place: missing instances, wrong classes, drifted workloads and plugin use fail", {
		id = idPrefix .. "place: missing instances, wrong classes, drifted workloads and plugin use fail",
		run = function(test: Verify.Context): ()
			local tree, order = Place.index(Lute.model.read(PLACE_XML))
			local problems, notes = Place.inspectTree(tree, order, function(module: string): string?
				if module == "dataset" then
					return '\nlocal dataset = {}\ndataset.VERSION = "perf-dataset/3"\nreturn dataset\n\n'
				end
				return nil
			end)
			expectContains(problems, "the built place has no ReplicatedStorage/Facet/ui")
			expectContains(problems, "ReplicatedStorage/FacetScenarios/rows is a Script, expected ModuleScript")
			expectContains(problems, "FacetScenarios/workloads differs from examples/performance/lab/workloads.luau")
			Verify.expect(not contains(problems, "FacetScenarios/dataset differs"))
				:toBeTrueWith("surrounding whitespace made the dataset differ")
			expectContains(problems, "does not carry the version marker 'VERSION = \"native-perf-rows/'")
			expectContains(problems, "the built place source contains 'plugin:'")
			expectContains(notes, "4 workload modules are byte-identical")
		end,
	})
	harness:case(prefix .. "place: the built binary must carry the Roblox magic and a plausible size", {
		id = idPrefix .. "place: the built binary must carry the Roblox magic and a plausible size",
		run = function(test: Verify.Context): ()
			local missing = Place.inspectBuilt("place.rbxl", nil, nil)
			local wrong = Place.inspectBuilt("place.rbxl", 12, "<roblox ")
			local good, goodNotes = Place.inspectBuilt("place.rbxl", 300000, "<roblox!")
			Verify.expect(missing):toEqual({ "missing built place place.rbxl" })
			expectContains(wrong, "is not a Roblox binary place")
			expectContains(wrong, "is only 12 bytes")
			Verify.expect(good):toEqual({})
			Verify.expect(goodNotes):toEqual({ "place.rbxl: 300000 bytes, binary place" })
		end,
	})
end

return {}
