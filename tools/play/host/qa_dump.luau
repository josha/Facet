--!strict
local Capture = require("./capture")
local Devices = require("./devices")
local Lute = require("@verify/src/lute")

export type Rect = { x: number, y: number, width: number, height: number }

export type Query = {
	text: string?,
	pattern: string?,
	exact: string?,
	role: string?,
	near: string?,
	index: number?,
	clipped: boolean?,
}

export type Info = {
	path: string,
	class: string,
	label: string,
	rect: Rect,
	selectable: boolean,
	interactable: boolean,
	button: boolean,
	score: number?,
}

export type Route = {
	found: boolean,
	path: { string }?,
	reason: string?,
	visited: number,
	target: string?,
	stranded: string?,
}

export type Shot = {
	device: string,
	screen: string,
	path: string?,
	reviewPath: string?,
	classification: Capture.Classification | "missing",
	width: number,
	height: number,
	blank: boolean,
	attempts: number,
	detail: string?,
}

export type Context = {
	session: Lute.StudioSession,
	probe: string,
	probeRoot: string,
	outputs: string,
	captures: string,
	scratch: string,
	shots: { Shot },
	log: (string) -> (),
}

export type QA = {
	mountProblem: string?,
	device: Devices.Device,
	viewport: { width: number, height: number },
	call: (self: QA, command: string, fields: unknown?) -> unknown,
	admin: (self: QA, command: string, args: unknown?) -> unknown,
	find: (self: QA, query: Query, limit: number?) -> { Info },
	first: (self: QA, query: Query) -> Info?,
	waitFor: (self: QA, query: Query, seconds: number?) -> Info?,
	waitGone: (self: QA, query: Query, seconds: number?) -> boolean,
	texts: (self: QA) -> { string },
	hasText: (self: QA, pattern: string) -> string?,
	waitText: (self: QA, pattern: string, seconds: number?) -> string?,
	reveal: (self: QA, query: Query) -> boolean,
	reachable: (self: QA, query: Query) -> (boolean, string),
	tap: (self: QA, query: Query) -> (boolean, string),
	tapVisible: (self: QA, query: Query) -> (boolean, string, Info?),
	press: (self: QA, key: string) -> (boolean, string),
	hold: (self: QA, keys: { string }, seconds: number) -> (boolean, string),
	observe: (self: QA, datamodel: "Edit" | "Client" | "Server", source: string) -> unknown,
	typeText: (self: QA, query: Query, text: string, submit: boolean?) -> (boolean, string),
	slide: (self: QA, near: string, fraction: number) -> (boolean, string),
	selected: (self: QA) -> Info?,
	autoSelect: (self: QA) -> Info?,
	navigate: (self: QA, direction: string) -> Info?,
	activate: (self: QA) -> boolean,
	route: (self: QA, query: Query) -> Route,
	gamepadSelect: (self: QA, query: Query) -> (boolean, string),
	gamepadActivate: (self: QA, query: Query) -> (boolean, string),
	capture: (self: QA, screen: string) -> (),
	dump: (self: QA, screen: string) -> (),
	sleep: (self: QA, seconds: number) -> (),
	log: (self: QA, line: string) -> (),
}

local function record(value: unknown): { [string]: unknown }
	if type(value) == "table" then
		return value :: { [string]: unknown }
	end
	return {}
end

local function decode(text: string?): { [string]: unknown }
	if text == nil then
		error("the engine returned no text", 0)
	end
	local parsed, value: unknown = pcall(Lute.parse, text :: string)
	if not parsed or type(value) ~= "table" then
		error("the engine returned no JSON object: " .. string.sub(text :: string, 1, 300), 0)
	end
	return value :: { [string]: unknown }
end

local function infoOf(value: unknown): Info?
	if type(value) ~= "table" then
		return nil
	end
	local raw = value :: { [string]: unknown }
	local rect = record(raw.rect)
	return {
		path = tostring(raw.path),
		class = tostring(raw.class),
		label = tostring(raw.label),
		rect = {
			x = tonumber(rect.x) or 0,
			y = tonumber(rect.y) or 0,
			width = tonumber(rect.width) or 0,
			height = tonumber(rect.height) or 0,
		},
		selectable = raw.selectable == true,
		interactable = raw.interactable ~= false,
		button = raw.button == true,
		score = tonumber(raw.score),
	}
end

local function describe(query: Query): string
	return Lute.encode(query)
end

local function readDump(value: unknown, call: (string, unknown) -> unknown): string
	if type(value) == "string" then
		return value
	end
	local meta = record(value)
	local token = tostring(meta.token)
	local count = tonumber(meta.count) or 0
	assert(count >= 1, "the dump has no chunks")
	local pieces: { string } = {}
	if type(meta.first) == "string" then
		table.insert(pieces, meta.first)
	end
	local ok, problem = pcall(function()
		for index = #pieces + 1, count do
			local piece = call("chunk", { token = token, index = index })
			assert(type(piece) == "string", "a dump chunk is not text")
			table.insert(pieces, piece)
		end
	end)
	if meta.automatic ~= true or not ok then
		pcall(call, "release", { token = token })
	end
	assert(ok, tostring(problem))
	local text = table.concat(pieces)
	assert(meta.bytes == nil or #text == meta.bytes, "dump byte count differs")
	return text
end

return { decode = decode, describe = describe, infoOf = infoOf, readDump = readDump, record = record }
