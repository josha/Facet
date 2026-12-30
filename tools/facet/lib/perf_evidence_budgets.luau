--!strict
local Json = require("./json")
local Evidence = {}

export type Outcome = {
	errors: { string },
	notes: { string },
	summary: string,
}

export type ScenePredicate = (extras: Json.Object) -> string?

export type ThemePredicate = {
	accepts: (swap: Json.Object) -> boolean,
	why: string,
}

Evidence.PERF = "artifacts/phase-4/perf.json"
Evidence.BUDGETS = "bench/perf_budgets.json"
Evidence.DEVICE_DIRECTORY = "artifacts/cross-platform-proof/device"
Evidence.DEVICE_CLASSES = { "console-physical", "desktop-retail", "phone-physical" }
Evidence.HEADLESS_CLASS = "lute"
Evidence.METRICS =
	{ "frameWorkMs", "updateMs", "instances", "connections", "memoryKb", "inputToVisibleMs", "themeSwap" }
Evidence.REFERENCE = "floorAndroid"
Evidence.CONSOLE = "consoleTenFoot"

local EMPTY: Json.Object = Json.object()

local function quote(text: string): string
	local mark = if string.find(text, "'", 1, true) ~= nil and string.find(text, '"', 1, true) == nil then '"' else "'"
	local escaped = string.gsub(text, "[\\\n\r\t" .. mark .. "]", function(character: string): string
		if character == "\n" then
			return "\\n"
		elseif character == "\r" then
			return "\\r"
		elseif character == "\t" then
			return "\\t"
		end
		return "\\" .. character
	end)
	return mark .. escaped .. mark
end

local function number(value: number): string
	if value ~= value then
		return "nan"
	elseif value == math.huge then
		return "inf"
	elseif value == -math.huge then
		return "-inf"
	elseif value == math.floor(value) and math.abs(value) < 1e16 then
		return ("%d"):format(value)
	end
	return tostring(value)
end

function Evidence.repr(value: unknown): string
	if value == nil or Json.isNull(value) then
		return "None"
	elseif type(value) == "boolean" then
		return if value then "True" else "False"
	elseif type(value) == "number" then
		return number(value)
	elseif type(value) == "string" then
		return quote(value)
	end
	local array = Json.asArray(value)
	if array ~= nil then
		local parts: { string } = {}
		for _, item in array do
			table.insert(parts, Evidence.repr(item))
		end
		return "[" .. table.concat(parts, ", ") .. "]"
	end
	local object = Json.asObject(value)
	if object ~= nil then
		local parts: { string } = {}
		for _, key in Json.keys(object) do
			table.insert(parts, quote(key) .. ": " .. Evidence.repr(object[key]))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(value)
end

function Evidence.text(value: unknown): string
	if type(value) == "string" then
		return value
	end
	return Evidence.repr(value)
end

function Evidence.truthy(value: unknown): boolean
	if value == nil or value == false or Json.isNull(value) then
		return false
	elseif type(value) == "number" then
		return value ~= 0
	elseif type(value) == "string" then
		return value ~= ""
	elseif type(value) == "table" then
		return next(value :: { [unknown]: unknown }) ~= nil
	end
	return true
end

local function field(value: unknown, key: string): unknown
	return Json.field(value, key)
end

local function object(value: unknown): Json.Object
	return Json.asObject(value) or EMPTY
end

local function objectOr(value: unknown): Json.Object
	if not Evidence.truthy(value) then
		return EMPTY
	end
	return object(value)
end

local function list(value: unknown): Json.Array
	local array = Json.asArray(value)
	if array == nil then
		return Json.array()
	end
	return array
end

local function isObject(value: unknown): boolean
	return Json.asObject(value) ~= nil
end

local function isNumber(value: unknown): boolean
	return type(value) == "number"
end

local function count(value: Json.Object, key: string): number
	local found = field(value, key)
	return if type(found) == "number" then found else 0
end

local function has(value: Json.Object, key: string): boolean
	return value[key] ~= nil
end

local function sortedRepr(values: { string }): string
	local copy = table.clone(values)
	table.sort(copy)
	return Evidence.repr(Json.array(copy))
end

local function keys(value: Json.Object): { string }
	return Json.keys(value)
end

local function sameSet(left: { [string]: boolean }, right: { [string]: boolean }): boolean
	for key in left do
		if not right[key] then
			return false
		end
	end
	for key in right do
		if not left[key] then
			return false
		end
	end
	return true
end

local function members(set: { [string]: boolean }): { string }
	local list: { string } = {}
	for key in set do
		table.insert(list, key)
	end
	table.sort(list)
	return list
end

function Evidence.budgets(budgets: unknown, report: unknown, deviceRows: (string) -> number): Outcome
	local errors: { string } = {}
	local function fail(message: string)
		table.insert(errors, message)
	end
	if field(budgets, "schema") ~= "facet-perf-budgets/2" then
		fail(("unexpected schema %s; expected facet-perf-budgets/2"):format(Evidence.repr(field(budgets, "schema"))))
	end
	if field(budgets, "evidenceClass") ~= Evidence.HEADLESS_CLASS then
		fail("the scene budgets must be labelled with the evidence class that produced them")
	end
	local ceiling = objectOr(field(budgets, "frameCeiling"))
	local share = field(ceiling, "uiShare")
	local fraction = if Evidence.truthy(share) then share else 0
	if not (type(fraction) == "number" and fraction > 0 and fraction <= 1) then
		fail(("frameCeiling.uiShare is not a fraction: %s"):format(Evidence.repr(share)))
	end
	if field(ceiling, "directionality") ~= "one-way" then
		fail("frameCeiling must declare its one-way directionality")
	end
	local note = field(ceiling, "note")
	if type(note) ~= "string" or string.find(note, "proves NOTHING about a device", 1, true) == nil then
		fail("frameCeiling.note must state that passing the ceiling proves nothing about a device")
	end
	local scenes = objectOr(field(budgets, "scenes"))
	local sceneNames = keys(scenes)
	if #sceneNames < 15 then
		fail(("only %d scene budgets; the Step-4 scene set is larger than that"):format(#sceneNames))
	end
	for _, name in sceneNames do
		local budget = object(scenes[name])
		if not isNumber(field(budget, "observed_p95_ms")) then
			fail(("%s: no measured baseline (observed_p95_ms)"):format(name))
		end
		if not isNumber(field(budget, "frameTargetHz")) then
			fail(("%s: no frame target"):format(name))
		end
		local ceilingMs = field(budget, "ceilingMs")
		if type(ceilingMs) ~= "number" then
			fail(("%s: no frame ceiling"):format(name))
		elseif ceilingMs <= 0 then
			fail(("%s: non-positive frame ceiling"):format(name))
		end
		if not Evidence.truthy(field(budget, "hint")) then
			fail(("%s: no actionable hint"):format(name))
		end
	end
	local device = objectOr(field(budgets, "deviceBudgets"))
	local missing: { string } = {}
	for _, class in Evidence.DEVICE_CLASSES do
		if not has(device, class) then
			table.insert(missing, class)
		end
	end
	if #missing > 0 then
		fail(("device budgets missing for %s"):format(sortedRepr(missing)))
	end
	for _, class in keys(device) do
		local budget = object(device[class])
		local measured = field(budget, "measured")
		if measured == true then
			if deviceRows(class) == 0 then
				fail(
					("device budget %s claims measured=true but no capture of that evidence class exists under %s/ with rows in it — that would be a fabricated device claim"):format(
						class,
						Evidence.DEVICE_DIRECTORY
					)
				)
			end
		elseif measured ~= false then
			fail(("device budget %s: measured must be true or false, not %s"):format(class, Evidence.repr(measured)))
		end
		local budgetMs = field(budget, "budgetMs")
		if type(budgetMs) ~= "number" or budgetMs <= 0 then
			fail(("device budget %s: no positive budgetMs"):format(class))
		end
		if not isNumber(field(budget, "frameTargetHz")) then
			fail(("device budget %s: no frame target"):format(class))
		end
	end
	local budgetBlock = objectOr(field(report, "budget"))
	if Evidence.truthy(field(budgetBlock, "checked")) then
		local skipped: { [string]: boolean } = {}
		for _, entry in list(field(budgetBlock, "skippedDeviceBudgets")) do
			local class = field(entry, "class")
			skipped[Evidence.text(class)] = true
		end
		local expected: { [string]: boolean } = {}
		for _, class in keys(device) do
			if field(device[class], "measured") ~= true then
				expected[class] = true
			end
		end
		if not sameSet(skipped, expected) then
			fail(
				("the last perf run recorded skipped device budgets %s but %s are declared unmeasured — an unreported skip reads as a pass"):format(
					sortedRepr(members(skipped)),
					sortedRepr(members(expected))
				)
			)
		end
	end
	local measuredClasses: { string } = {}
	local unmeasuredClasses: { string } = {}
	for _, class in keys(device) do
		if Evidence.truthy(field(device[class], "measured")) then
			table.insert(measuredClasses, class)
		else
			table.insert(unmeasuredClasses, class)
		end
	end
	table.sort(measuredClasses)
	table.sort(unmeasuredClasses)
	local deviceNote = if #unmeasuredClasses > 0
		then ("%d device budget(s) declared and unmeasured (PENDING_PHYSICAL: %s)"):format(
			#unmeasuredClasses,
			table.concat(unmeasuredClasses, ", ")
		)
		else "0 unmeasured device budgets"
	if #measuredClasses > 0 then
		deviceNote ..= ("; %d MEASURED and enforced (%s)"):format(#measuredClasses, table.concat(measuredClasses, ", "))
	end
	return {
		errors = errors,
		notes = {},
		summary = ("perf budgets ok: %d scene budgets carry baseline+frame target; %s"):format(#sceneNames, deviceNote),
	}
end

function Evidence.deviceRowCounter(documents: { unknown }): (string) -> number
	return function(class: string): number
		local total = 0
		for _, document in documents do
			if Json.asObject(document) ~= nil and field(document, "evidenceClass") == class then
				local rows = field(document, "rows")
				if Evidence.truthy(rows) then
					local array = Json.asArray(rows)
					local objectRows = Json.asObject(rows)
					if array ~= nil then
						total += #array
					elseif objectRows ~= nil then
						total += #keys(objectRows)
					elseif type(rows) == "string" then
						total += #rows
					end
				end
			end
		end
		return total
	end
end

local function isBlind(value: unknown): boolean
	return isObject(value) and field(value, "measured") == false and Evidence.truthy(field(value, "reason"))
end

local function isDeviceClass(value: unknown): boolean
	return type(value) == "string" and table.find(Evidence.DEVICE_CLASSES, value) ~= nil
end

local function deviceRun(run: Json.Object, class: string, where: string, fail: (string) -> ())
	local level = field(run, "evidenceLevel")
	if level ~= "E4" then
		fail(("%s: a %s row must carry E4, not %s"):format(where, class, Evidence.repr(level)))
	end
	local metrics = objectOr(field(run, "metrics"))
	local frameWork = field(metrics, "frameWorkMs")
	if not Evidence.truthy(frameWork) then
		frameWork = field(metrics, "M1_frameWorkMs")
	end
	if not isObject(frameWork) then
		fail(("%s: an ingested %s row carries no frame-work metric"):format(where, class))
	elseif field(frameWork, "measured") ~= true then
		fail(("%s: an ingested %s row's frame work is not measured"):format(where, class))
	else
		local p95 = field(frameWork, "p95_ms")
		if type(p95) ~= "number" or p95 ~= p95 or p95 < 0 then
			fail(("%s: an ingested %s row's M1 p95_ms is %s"):format(where, class, Evidence.repr(p95)))
		end
	end
	for _, entry in
		{
			{ name = "updateMs", aliases = { "updateMs", "M2_updateMs" } },
			{ name = "instances", aliases = { "instances", "M3_instances" } },
			{ name = "connections", aliases = { "connections", "M4_connections" } },
			{ name = "memoryKb", aliases = { "memoryKb", "M5_memory", "memory" } },
		}
	do
		local present = false
		for _, alias in entry.aliases do
			if has(metrics, alias) then
				present = true
			end
		end
		if not present then
			fail(("%s: an ingested %s row is missing metric %s"):format(where, class, entry.name))
		end
	end
	local identity = objectOr(field(run, "identity"))
	if field(identity, "studioVersion") ~= nil then
		fail(("%s: a %s row carries identity.studioVersion"):format(where, class))
	end
	local device = objectOr(field(run, "device"))
	local deviceValue = field(run, "device")
	local live = if isObject(deviceValue) then objectOr(field(device, "live")) else EMPTY
	if field(live, "deviceId") ~= nil then
		fail(("%s: a %s row carries a Studio device-simulator preset id"):format(where, class))
	end
	local scaling = field(live, "scalingMode")
	if string.find(Evidence.text(if Evidence.truthy(scaling) then scaling else ""), "DeviceSimulator", 1, true) then
		fail(("%s: a %s row carries a Studio device-simulator scaling mode"):format(where, class))
	end
	local provenance = field(run, "provenance")
	if not isObject(provenance) then
		fail(("%s: a %s row carries no provenance attestation"):format(where, class))
		return
	end
	if field(provenance, "isStudio") ~= false then
		fail(("%s: provenance.isStudio must be the boolean false, stated"):format(where))
	end
	local clientKind = field(provenance, "clientKind")
	if clientKind ~= "retail" then
		fail(("%s: provenance.clientKind is %s, expected 'retail'"):format(where, Evidence.repr(clientKind)))
	end
	for _, name in { "instrument", "deviceModel", "capturedAt", "attestedBy" } do
		local value = field(provenance, name)
		if type(value) ~= "string" or value == "" then
			fail(("%s: provenance.%s is missing or empty"):format(where, name))
		end
	end
	local model = field(provenance, "deviceModel")
	local name = if isObject(deviceValue) then field(device, "name") else nil
	if type(model) == "string" and model ~= "" and type(name) == "string" and name ~= "" and model ~= name then
		fail(
			("%s: provenance.deviceModel %s disagrees with device.name %s"):format(
				where,
				Evidence.repr(model),
				Evidence.repr(name)
			)
		)
	end
end

return {
	BUDGETS = Evidence.BUDGETS,
	CONSOLE = Evidence.CONSOLE,
	DEVICE_CLASSES = Evidence.DEVICE_CLASSES,
	DEVICE_DIRECTORY = Evidence.DEVICE_DIRECTORY,
	HEADLESS_CLASS = Evidence.HEADLESS_CLASS,
	METRICS = Evidence.METRICS,
	PERF = Evidence.PERF,
	REFERENCE = Evidence.REFERENCE,
	budgets = Evidence.budgets,
	count = count,
	deviceRowCounter = Evidence.deviceRowCounter,
	deviceRun = deviceRun,
	field = field,
	has = has,
	isBlind = isBlind,
	isDeviceClass = isDeviceClass,
	isObject = isObject,
	list = list,
	members = members,
	object = object,
	objectOr = objectOr,
	repr = Evidence.repr,
	text = Evidence.text,
	truthy = Evidence.truthy,
}
