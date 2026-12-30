--!strict
local fs = require("@std/fs")
local process = require("@std/process")
local AgentEval = require("@verify/src/agent-eval")
local Core = require("@verify/src/core")
local Devices = require("./devices")
local QA = require("./qa")

export type CaseBody = (qa: QA.QA, context: Core.Context) -> ()

export type Case = {
	id: string,
	run: CaseBody,
	timeoutSeconds: number?,
	screen: string?,
	shot: string?,
	tier: ("universal" | "spec")?,
}

export type Session = { device: string, cases: { Case } }

export type Scenario = { sessions: { Session } }

export type HostOptions = {
	workspace: string,
	outputs: string,
	captures: string,
	project: string?,
	keep: boolean?,
	quiet: boolean?,
	compareMount: boolean?,
	performance: boolean?,
	reusePlay: boolean?,
	basePlace: string?,
	requireInterface: boolean?,
}

export type DevicePerf = {
	mountSeconds: number?,
	mount: { [string]: unknown }?,
	legacyMountSeconds: number?,
	idle: { [string]: unknown }?,
	screens: { [string]: { [string]: unknown } },
	final: { [string]: unknown }?,
	returned: boolean?,
	returnProblem: string?,
}

export type Host = {
	build: () -> (boolean, string?),
	enter: (device: string) -> QA.QA,
	measure: (device: string, screen: string, body: () -> ()) -> (),
	perf: { [string]: DevicePerf },
	close: () -> (),
	log: (line: string) -> (),
	lines: { string },
	timings: { [string]: number },
	shots: { QA.Shot },
}

type Arguments = {
	workspace: string,
	place: string?,
	outputs: string,
	captures: string,
	report: string,
	run: string,
	scores: string?,
	devices: { [string]: boolean }?,
	keep: boolean,
	tier: "universal" | "spec",
}

local absolute = AgentEval.lute.absolute
local ROOT_NAME = "PlayProbe"

local function directoryOf(source: string): string
	local path = absolute((string.gsub(source, "^@", "")))
	return string.match(path, "^(.*)/[^/]*$") or "."
end

local HERE = directoryOf(debug.info(1, "s"))
local PROBE = absolute(HERE .. "/../engine/probe.luau")

local function arguments(): Arguments
	local values: { [string]: string } = {}
	local keep = false
	local index = 2
	while index <= #process.args do
		local word = process.args[index]
		local name = string.match(word, "^%-%-([%w%-]+)$")
		if name == "keep" then
			keep = true
		elseif name ~= nil and process.args[index + 1] ~= nil then
			values[name] = process.args[index + 1]
			index += 1
		end
		index += 1
	end
	local function given(name: string): string
		local value = values[name]
		if value == nil then
			error("--" .. name .. " is required", 0)
		end
		return value
	end
	local function required(name: string): string
		return absolute(given(name))
	end
	local devices: { [string]: boolean }? = nil
	if values.devices ~= nil and values.devices ~= "" then
		local chosen: { [string]: boolean } = {}
		for id in string.gmatch(values.devices, "[^,]+") do
			Devices.get(id)
			chosen[id] = true
		end
		devices = chosen
	end
	local scores: string? = values.scores
	local place = if values.place ~= nil then absolute(tostring(values.place)) else nil
	assert(values.tier == nil or values.tier == "universal" or values.tier == "spec", "invalid --tier")
	return {
		workspace = if values.workspace ~= nil
			then required("workspace")
			else directoryOf((assert(place, "--place or --workspace is required"))),
		place = place,
		outputs = required("outputs"),
		captures = required("captures"),
		report = required("report"),
		run = given("run"),
		scores = if scores ~= nil then absolute(scores) else nil,
		devices = devices,
		keep = keep,
		tier = if values.tier == "spec" then "spec" else "universal",
	}
end

local function ensure(path: string)
	if not fs.exists(path) then
		fs.createDirectory(path, { makeParents = true })
	end
end

local function simulatorCode(device: Devices.Device): string
	local orientation = if device.orientation == "portrait"
		then "Enum.ScreenOrientation.Portrait"
		elseif device.orientation == "landscape" then "Enum.ScreenOrientation.LandscapeLeft"
		else "nil"
	return table.concat({
		"local service = game:GetService('StudioDeviceSimulatorService')",
		("service:SetDeviceAsync(%q)"):format(device.preset),
		("local orientation = %s"):format(orientation),
		"if orientation ~= nil then service:SetOrientationAsync(orientation) end",
		"service:SetScalingModeAsync(Enum.DeviceSimulatorScalingMode.FitToWindow)",
		"return service:GetDeviceAsync()",
	}, "\n")
end

return {
	PROBE = PROBE,
	ROOT_NAME = ROOT_NAME,
	absolute = absolute,
	arguments = arguments,
	directoryOf = directoryOf,
	ensure = ensure,
	simulatorCode = simulatorCode,
}
