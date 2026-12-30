--!strict

local Json = require("../tools/facet/lib/json")

local perf_runner = {}

type EvidenceClass = {
	id: string,
	level: string,
	instrument: string,
	proves: string,
	cannotProve: string,
	rows: number?,
}

local EVIDENCE_CLASSES: { EvidenceClass } = {
	{
		id = "lute",
		level = "E1",
		instrument = "headless Lute on the development host",
		proves = "deterministic regressions in Facet's own decision/commit cost",
		cannotProve = "engine frame work, GPU/paint cost, or any device performance claim",
	},
	{
		id = "studio-emulated",
		level = "E3",
		instrument = "Roblox Studio Play session with a simulated device profile",
		proves = "the integrated adapter's real Instance/connection cost and frame work ON THE HOST",
		cannotProve = "low-end CPU/GPU, memory pressure, thermal or battery behavior",
	},
	{
		id = "desktop-retail",
		level = "E4",
		instrument = "retail Roblox client on the development desktop",
		proves = "non-Studio client behavior and desktop frame work",
		cannotProve = "mobile or console hardware behavior",
	},
	{
		id = "phone-physical",
		level = "E4",
		instrument = "the weakest supported physical Android device",
		proves = "the supported device floor",
		cannotProve = "console/ten-foot behavior or subjective feel",
	},
	{
		id = "console-physical",
		level = "E4",
		instrument = "the supported physical console / ten-foot path",
		proves = "gamepad delivery, overscan and console frame work",
		cannotProve = "mobile device behavior or subjective feel",
	},
}

perf_runner.EVIDENCE_CLASSES = EVIDENCE_CLASSES

local DEVICE_CLASSES: { [string]: boolean } = {
	["desktop-retail"] = true,
	["phone-physical"] = true,
	["console-physical"] = true,
}
perf_runner.DEVICE_CLASSES = DEVICE_CLASSES

perf_runner.CLASS = "lute"
perf_runner.LEVEL = "E1"

local PHYSICAL_REQUIRED_METRICS = {
	{ "updateMs", "M2_updateMs" },
	{ "instances", "M3_instances" },
	{ "connections", "M4_connections" },
	{ "memoryKb", "M5_memory", "memory" },
	{ "inputToVisibleMs", "M6_inputToCommittedWrite" },
}

local function fields(value: unknown): Json.Object
	local empty: Json.Object = {}
	return Json.asObject(value) or empty
end

function perf_runner.provenanceProblems(value: unknown): { string }
	local problems: { string } = {}
	if type(value) ~= "table" then
		return { "row is not a table" }
	end
	local row = fields(value)
	if DEVICE_CLASSES[tostring(row.evidenceClass)] ~= true then
		return problems
	end
	if row.evidenceLevel ~= "E4" then
		table.insert(
			problems,
			`evidenceLevel is {tostring(row.evidenceLevel)}; every physical class is published as E4 and E3 is the Studio level`
		)
	end

	local provenance = Json.asObject(row.provenance)
	if provenance == nil then
		table.insert(
			problems,
			"carries no `provenance` block; a physical row has to say affirmatively what measured it"
		)
	else
		if provenance.isStudio ~= false then
			table.insert(problems, "provenance.isStudio must be the boolean false, stated, not absent")
		end
		if provenance.clientKind ~= "retail" then
			table.insert(problems, `provenance.clientKind is {tostring(provenance.clientKind)}; expected "retail"`)
		end
		for _, field in { "instrument", "deviceModel", "capturedAt", "attestedBy" } do
			local value = provenance[field]
			if type(value) ~= "string" or value == "" then
				table.insert(problems, `provenance.{field} is missing or empty`)
			end
		end
	end
	local identity = fields(row.identity)
	if identity.studioVersion ~= nil then
		table.insert(
			problems,
			`carries identity.studioVersion '{tostring(identity.studioVersion)}'; a retail client on real hardware has none`
		)
	end
	local device = fields(row.device)
	local live = fields(device.live)
	if live.deviceId ~= nil then
		table.insert(
			problems,
			`carries device.live.deviceId '{tostring(live.deviceId)}'; that is a Studio device-simulator preset id`
		)
	end
	if type(live.source) == "string" and string.find(live.source, "StudioDeviceSimulator", 1, true) ~= nil then
		table.insert(problems, `device.live.source names the Studio device simulator: '{live.source}'`)
	end

	if type(live.scalingMode) == "string" and string.find(live.scalingMode, "DeviceSimulator", 1, true) ~= nil then
		table.insert(problems, `device.live.scalingMode is a Studio simulator value: '{live.scalingMode}'`)
	end

	if
		provenance ~= nil
		and type(provenance.deviceModel) == "string"
		and provenance.deviceModel ~= ""
		and type(device.name) == "string"
		and device.name ~= ""
		and provenance.deviceModel ~= device.name
	then
		table.insert(
			problems,
			`provenance.deviceModel '{provenance.deviceModel}' disagrees with device.name '{device.name}'`
		)
	end
	local metrics = fields(row.metrics)
	local frameWork = fields(metrics.frameWorkMs or metrics.M1_frameWorkMs)
	if frameWork.measured ~= true then
		table.insert(problems, "carries no MEASURED frame-work metric (M1)")
	else
		local p95 = frameWork.p95_ms
		if type(p95) ~= "number" or p95 ~= p95 or p95 < 0 then
			table.insert(problems, `M1 p95_ms is {tostring(p95)}; a device row needs a finite, non-negative number`)
		end
	end
	for _, names in PHYSICAL_REQUIRED_METRICS do
		local found = false
		for _, name in names do
			if metrics[name] ~= nil then
				found = true
				break
			end
		end
		if not found then
			table.insert(problems, `metric {names[1]} is absent; an absent metric reads as a free one`)
		end
	end
	return problems
end

return perf_runner
