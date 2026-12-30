--!strict
local Json = require("./json")
local Evidence = {}
local Budgets = require("./perf_evidence_budgets")
export type Outcome = Budgets.Outcome
export type ScenePredicate = Budgets.ScenePredicate
export type ThemePredicate = Budgets.ThemePredicate

Evidence.BUDGETS = Budgets.BUDGETS
Evidence.CONSOLE = Budgets.CONSOLE
Evidence.DEVICE_CLASSES = Budgets.DEVICE_CLASSES
Evidence.DEVICE_DIRECTORY = Budgets.DEVICE_DIRECTORY
Evidence.HEADLESS_CLASS = Budgets.HEADLESS_CLASS
Evidence.METRICS = Budgets.METRICS
Evidence.PERF = Budgets.PERF
Evidence.REFERENCE = Budgets.REFERENCE
Evidence.budgets = Budgets.budgets
Evidence.deviceRowCounter = Budgets.deviceRowCounter
Evidence.repr = Budgets.repr
Evidence.text = Budgets.text
Evidence.truthy = Budgets.truthy

local field = Budgets.field
local object = Budgets.object
local objectOr = Budgets.objectOr
local list = Budgets.list
local isObject = Budgets.isObject
local count = Budgets.count
local has = Budgets.has
local members = Budgets.members
local isBlind = Budgets.isBlind
local isDeviceClass = Budgets.isDeviceClass
local deviceRun = Budgets.deviceRun

local function headlessRun(run: Json.Object, class: unknown, where: string, fail: (string) -> ())
	if class ~= Evidence.HEADLESS_CLASS then
		fail(
			("%s: evidenceClass %s; a headless Lute process may only emit %s"):format(
				where,
				Evidence.repr(class),
				Evidence.repr(Evidence.HEADLESS_CLASS)
			)
		)
	end
	local level = field(run, "evidenceLevel")
	if level ~= "E1" then
		fail(("%s: evidenceLevel %s, expected E1"):format(where, Evidence.repr(level)))
	end
	if field(run, "authoritative") ~= false or field(run, "deviceRun") ~= false then
		fail(("%s: a headless record must stay deviceRun=false / authoritative=false"):format(where))
	end
	local metrics = Json.asObject(field(run, "metrics"))
	if metrics == nil then
		fail(("%s: no metrics block"):format(where))
		return
	end
	for _, metric in Evidence.METRICS do
		if not has(metrics, metric) then
			fail(("%s: metric %s missing entirely (an absent metric reads as zero)"):format(where, metric))
			continue
		end
		local value = metrics[metric]
		if isObject(value) and field(value, "measured") == false and not Evidence.truthy(field(value, "reason")) then
			fail(("%s: metric %s is unmeasured but gives no reason"):format(where, metric))
		end
	end
	if not isBlind(field(metrics, "frameWorkMs")) then
		fail(("%s: frameWorkMs must be explicitly blind in a headless record"):format(where))
	end
	local update = field(metrics, "updateMs")
	if not (isObject(update) and Evidence.truthy(field(update, "measured"))) then
		fail(("%s: updateMs must be measured"):format(where))
	end
	local connections = field(metrics, "connections")
	if not (isObject(connections) and Evidence.truthy(field(connections, "measured"))) then
		if
			not (
				isBlind(connections)
				and isBlind(field(connections, "adapterHandlers"))
				and isBlind(field(connections, "reactiveRegistrations"))
			)
		then
			fail(
				("%s: connections require a measurement or explicit native ownership blind markers for both counts"):format(
					where
				)
			)
		end
	end
	local memory = field(metrics, "memoryKb")
	if not (isObject(memory) and Evidence.truthy(field(memory, "measured"))) then
		fail(("%s: memoryKb must be measured"):format(where))
	end
end

function Evidence.metrics(report: unknown): Outcome
	local errors: { string } = {}
	local notes: { string } = {}
	local function fail(message: string)
		table.insert(errors, message)
	end
	if Evidence.truthy(field(report, "injectedRegression")) then
		fail(
			"the committed perf artifact carries an injectedRegression stamp: it came from a deliberate falsification run and is not a valid measurement"
		)
	end
	local classOrder: { string } = {}
	local classes: { [string]: Json.Object } = {}
	for _, entry in list(field(report, "evidenceClasses")) do
		local id = Evidence.text(field(entry, "id"))
		if classes[id] == nil then
			table.insert(classOrder, id)
		end
		classes[id] = object(entry)
	end
	for _, class in Evidence.DEVICE_CLASSES do
		if classes[class] == nil then
			fail(
				"the evidence-class inventory does not declare every device class; absence must be stated, not inferred"
			)
			break
		end
	end
	local ingested: { [string]: boolean } = {}
	local ingestedRows = list(field(report, "ingestedDeviceRows"))
	for _, item in ingestedRows do
		local text = Evidence.text(item)
		ingested[string.split(text, ":")[1]] = true
	end
	for _, class in Evidence.DEVICE_CLASSES do
		local declared = classes[class]
		if declared ~= nil then
			local rows = declared["rows"]
			local value = if rows == nil then 0 else rows
			if value ~= 0 and not ingested[class] then
				fail(
					("class %s claims %s rows that were never ingested from a stored capture"):format(
						class,
						Evidence.text(value)
					)
				)
			end
		end
	end
	for _, rejected in list(field(report, "rejectedDeviceRows")) do
		table.insert(
			notes,
			("NOTE rejected row %s: file '%s' vs row '%s'"):format(
				Evidence.text(field(rejected, "scene")),
				Evidence.text(field(rejected, "fileClass")),
				Evidence.text(field(rejected, "rowClass"))
			)
		)
	end
	for _, id in classOrder do
		for _, name in { "level", "instrument", "proves", "cannotProve" } do
			if not Evidence.truthy(field(classes[id], name)) then
				fail(("class %s declares no %s"):format(id, name))
			end
		end
	end
	local runs = Json.asArray(field(report, "runs"))
	if runs == nil then
		fail("the perf artifact has no runs list")
		return { errors = errors, notes = notes, summary = "" }
	end
	for _, entry in runs do
		local run = object(entry)
		local where = ("%s@%s"):format(Evidence.text(field(run, "scene")), Evidence.text(field(run, "device")))
		local class = field(run, "evidenceClass")
		if isDeviceClass(class) then
			deviceRun(run, class :: string, where, fail)
		else
			headlessRun(run, class, where, fail)
		end
	end
	local measuredScenes: { [string]: boolean } = {}
	local measuredCount = 0
	for _, entry in runs do
		local latency = field(field(entry, "metrics"), "inputToVisibleMs")
		if isObject(latency) and Evidence.truthy(field(latency, "measured")) then
			measuredCount += 1
			measuredScenes[Evidence.text(field(entry, "scene"))] = true
		end
	end
	if measuredCount == 0 then
		fail("no scene measures input-to-visible latency (M6); the metric is declared but never taken")
	end
	local deviceRows = 0
	for _, entry in runs do
		if isDeviceClass(field(entry, "evidenceClass")) then
			deviceRows += 1
		end
	end
	local deviceNote = if deviceRows > 0
		then ("; %d ingested device row(s) held to the device contract (E4, measured M1, M2-M5 present, an affirmative provenance attestation that agrees with the row's own device, and no Studio fingerprint)"):format(
			deviceRows
		)
		else "; 0 ingested device rows"
	return {
		errors = errors,
		notes = notes,
		summary = ("perf metrics ok: %d headless record(s) carry all %d metric rows%s; M6 measured in %d scene(s)"):format(
			#runs - deviceRows,
			#Evidence.METRICS,
			deviceNote,
			#members(measuredScenes)
		),
	}
end

local function wrong(extras: Json.Object, message: string): string
	return (message:gsub("%%x", function(): string
		return Evidence.repr(extras)
	end))
end

Evidence.PRODUCTION_ORDER = {
	"virtual-list-scroll",
	"native-scroll-drag",
	"dense-hud",
	"stylesheet-state-churn",
	"async-image-grid",
	"screen-lifecycle-churn",
	"alert-present-dismiss",
	"picker-menu-open-close",
	"picker-segmented-textsize",
	"radial-menu-open-close",
	"dense-motion",
	"control-motion",
}

Evidence.PRODUCTION = {
	["virtual-list-scroll"] = function(x: Json.Object): string?
		local windowed = count(x, "windowedRows")
		if count(x, "logicalRows") >= 1000 and windowed > 0 and windowed < 100 then
			return nil
		end
		return wrong(x, "windowing looks wrong: %x (expect a small window over >=1000 rows)")
	end,
	["native-scroll-drag"] = function(x: Json.Object): string?
		if count(x, "dragMoves") > 0 and count(x, "drops") > 0 then
			return nil
		end
		return wrong(x, "the UIDragDetector path committed no drag: %x")
	end,
	["dense-hud"] = function(x: Json.Object): string?
		if
			count(x, "activationCount") > 0
			and field(x, "activationText") == "Boost x" .. Evidence.text(field(x, "activationCount"))
		then
			return nil
		end
		return wrong(x, "the activate chain did not reach the mounted text: %x")
	end,
	["stylesheet-state-churn"] = function(x: Json.Object): string?
		if count(x, "tagsPerPass") > 0 then
			return nil
		end
		return wrong(x, "no state tags classified: %x")
	end,
	["async-image-grid"] = function(_x: Json.Object): string?
		return nil
	end,
	["screen-lifecycle-churn"] = function(_x: Json.Object): string?
		return nil
	end,
	["alert-present-dismiss"] = function(x: Json.Object): string?
		if count(x, "opens") > 0 and field(x, "surfaceItems") == 3 and field(x, "settled") == field(x, "opens") then
			return nil
		end
		return wrong(x, "the alert did not present its three actions and settle dismissed each time: %x")
	end,
	["picker-menu-open-close"] = function(x: Json.Object): string?
		if
			count(x, "opens") > 0
			and field(x, "surfaceItems") == 6
			and field(x, "presentation") == "picker"
			and field(x, "settled") == field(x, "opens")
		then
			return nil
		end
		return wrong(x, "the picker menu did not open with six rows and settle closed each time: %x")
	end,
	["picker-segmented-textsize"] = function(x: Json.Object): string?
		local segmented = field(x, "segmented")
		if
			isObject(segmented)
			and field(segmented, "segments") == 3
			and field(segmented, "textSizeBefore") ~= nil
			and field(segmented, "textSizeBefore") ~= field(segmented, "textSizeAfter")
		then
			return nil
		end
		return wrong(x, "the segmented strip did not follow the preferred text size: %x")
	end,
	["radial-menu-open-close"] = function(x: Json.Object): string?
		if count(x, "opens") > 0 and field(x, "surfaceItems") == 6 and field(x, "settled") == field(x, "opens") then
			return nil
		end
		return wrong(x, "the radial did not open six sectors and settle closed each time: %x")
	end,
	["dense-motion"] = function(x: Json.Object): string?
		local windowed = count(x, "windowedRows")
		if
			count(x, "springs") >= 20
			and count(x, "springsMoving") >= 20
			and count(x, "beats") > 0
			and count(x, "beatCallbacks") > 0
			and windowed > 0
			and windowed < count(x, "logicalRows")
			and count(x, "motionSteps") > 0
		then
			return nil
		end
		return wrong(x, "the dense-motion frame did not do its work: %x")
	end,
	["control-motion"] = function(x: Json.Object): string?
		if
			count(x, "rekeys") > 0
			and count(x, "flips") > 0
			and count(x, "pulses") > 0
			and count(x, "pops") > 0
			and count(x, "staggerHeld") > 0
			and count(x, "flipsSeen") > 0
			and count(x, "shakesSeen") > 0
			and count(x, "popsSeen") > 0
			and count(x, "motionSteps") > 0
			and count(x, "motionTransactions") >= count(x, "motionSteps")
		then
			return nil
		end
		return wrong(x, "the control-motion frame did not do its work: %x")
	end,
} :: { [string]: ScenePredicate }

Evidence.THEME_ORDER = { "theme-swap-flat", "theme-swap-metrics", "theme-swap-assets" }

Evidence.THEMES = {
	["theme-swap-flat"] = {
		accepts = function(s: Json.Object): boolean
			return field(s, "metricChanges") == 0 and field(s, "imageChanges") == 0 and count(s, "paintChanges") > 0
		end,
		why = "a palette-only swap must change paint rules and no metric rule or skin image",
	},
	["theme-swap-metrics"] = {
		accepts = function(s: Json.Object): boolean
			return count(s, "metricChanges") > 0
		end,
		why = "a metric-changing swap must change metric rules",
	},
	["theme-swap-assets"] = {
		accepts = function(s: Json.Object): boolean
			return count(s, "metricChanges") > 0 and count(s, "imageChanges") > 0
		end,
		why = "an asset-backed swap must change metric rules and the skin images",
	},
} :: { [string]: ThemePredicate }

function Evidence.scenes(report: unknown, themes: boolean): Outcome
	local errors: { string } = {}
	local notes: { string } = {}
	local function fail(message: string)
		table.insert(errors, message)
	end
	local schema = field(report, "schema")
	if schema ~= "facet-perf/2" then
		fail(("unexpected schema %s; expected facet-perf/2"):format(Evidence.repr(schema)))
	end
	if field(report, "injectedRegression") ~= nil then
		fail("the artifact is an injected-regression run, not a workload record")
	end
	local byScene: { [string]: Json.Object } = {}
	local devices: { [string]: boolean } = {}
	for _, entry in list(field(report, "runs")) do
		local run = object(entry)
		if field(run, "evidenceClass") ~= Evidence.HEADLESS_CLASS then
			continue
		end
		local device = Evidence.text(field(run, "device"))
		devices[device] = true
		if device == Evidence.REFERENCE then
			byScene[Evidence.text(field(run, "scene"))] = run
		end
	end
	if not themes and not devices[Evidence.CONSOLE] then
		fail(("no %s runs: the ten-foot profile is missing from the matrix"):format(Evidence.CONSOLE))
	end
	local wanted: { string } = if themes then Evidence.THEME_ORDER else Evidence.PRODUCTION_ORDER
	for _, scene in wanted do
		local run = byScene[scene]
		if run == nil then
			fail(("%s: no %s run recorded"):format(scene, Evidence.REFERENCE))
			continue
		end
		if not Evidence.truthy(field(run, "dataset")) then
			fail(("%s: no dataset recorded"):format(scene))
		end
		local extras = objectOr(field(run, "extras"))
		if themes then
			local predicate = Evidence.THEMES[scene]
			local swap = field(extras, "themeSwap")
			if not isObject(swap) or not Evidence.truthy(field(swap, "measured")) then
				fail(("%s: no measured themeSwap in extras (%s)"):format(scene, Evidence.repr(extras)))
				continue
			end
			local swapObject = object(swap)
			if not Evidence.truthy(field(swapObject, "controlsRetained")) then
				fail(("%s: the swap rebuilt the mounted controls (%s)"):format(scene, Evidence.repr(swapObject)))
			end
			if not predicate.accepts(swapObject) then
				fail(("%s: %s (%s)"):format(scene, predicate.why, Evidence.repr(swapObject)))
			end
		else
			local problem = Evidence.PRODUCTION[scene](extras)
			if problem ~= nil and problem ~= "" then
				fail(("%s: %s"):format(scene, problem))
			end
		end
	end
	if not themes then
		local grid = byScene["async-image-grid"]
		if grid ~= nil then
			local stats = objectOr(field(grid, "async"))
			local completed = field(stats, "completed")
			if type(completed) ~= "number" or completed <= 0 then
				fail(("async-image-grid: the provider completed nothing (%s)"):format(Evidence.repr(stats)))
			end
		end
	end
	if #errors > 0 then
		local stamp = field(report, "generatedAt")
		if not Evidence.truthy(stamp) then
			stamp = field(report, "timestamp")
		end
		table.insert(
			notes,
			("note: read %s, recorded %s"):format(
				Evidence.PERF,
				if Evidence.truthy(stamp) then Evidence.text(stamp) else "unknown"
			)
		)
	end
	return {
		errors = errors,
		notes = notes,
		summary = ("perf scenes ok: %d %s scenes did their work at %s"):format(
			#wanted,
			if themes then "theme-swap" else "production",
			Evidence.REFERENCE
		),
	}
end

return table.freeze(Evidence)
