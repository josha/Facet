--!strict

local fs = require("@std/fs")
local io = require("@lute/io")
local json = require("@std/json")
local process = require("@std/process")

local Lute = require("@verify/src/lute")
local Json = require("./lib/json")
local ScopedMcp = require("./lib/scoped_studio_mcp")

local path = process.args[2]
assert(path ~= nil and #process.args == 2, "usage: lute run tools/facet/scoped_studio_mcp.luau <scope.json>")
local raw = assert(Json.asObject(Lute.parse(fs.readFileToString(path))), "scope must be a JSON object")
local studioObj = assert(Json.asObject(raw.studio), "scope.studio must be a JSON object")
local identity: ScopedMcp.StudioIdentity = {
	id = assert(Json.stringField(studioObj, "id"), "scope.studio.id is required"),
	name = assert(Json.stringField(studioObj, "name"), "scope.studio.name is required"),
}
local directory = assert(Json.stringField(raw, "directory"), "scope.directory is required")
local seconds = assert(Json.numberField(raw, "seconds"), "scope.seconds is required")
local callSeconds = Json.numberField(raw, "callSeconds") or 60
local singlePass = Json.field(raw, "singlePass") == true
assert(seconds > 0 and seconds < math.huge, "seconds must be finite and positive")
assert(callSeconds > 0 and callSeconds < math.huge, "callSeconds must be finite and positive")
local deadline = os.clock() + seconds

local session: Lute.StudioSession? = nil
local generation = 0
local callFailure: string? = nil

local function dropSession()
	local previous = session
	session = nil
	if previous ~= nil then
		pcall(previous.close)
	end
end

local function ensureSession(): Lute.StudioSession
	if session ~= nil then
		return session
	end
	local remaining = deadline - os.clock()
	assert(remaining > 0, "the run deadline expired before connecting to Studio")
	generation += 1
	local opened, refusal = Lute.studio.attach({
		studioId = identity.id,
		directory = ("%s/conn-%d"):format(directory, generation),
		callSeconds = callSeconds,
		runSeconds = remaining + 10,
		authorize = function(): Lute.StudioAuthorization
			return { ok = true }
		end,
	})
	if opened == nil then
		error("the scoped Studio connection could not attach: " .. (if refusal then refusal.detail else "unknown"), 0)
	end
	session = opened
	return opened
end

local function encode(value: unknown): string
	return Lute.encode(value)
end

local scope = ScopedMcp.create(identity, {
	call = function(name: string, arguments: { [string]: unknown }): unknown
		assert(os.clock() < deadline, "the run deadline expired before the scoped Studio call")
		local opened = ensureSession()
		local ok, response = pcall(opened.call, name, encode(arguments))
		if not ok then
			callFailure =
				"the scoped Studio call failed without a response; it may have been applied; inspect state before repeating it"
			dropSession()
			error(callFailure, 0)
		end
		if response.delivery ~= "answered" then
			callFailure = if response.delivery == "possibly_sent"
				then "the scoped Studio call did not return; it may have been applied; inspect state before repeating it"
				else "the scoped Studio call was not sent: " .. tostring(response.detail)
			if response.sessionLost or response.expired then
				dropSession()
			end
			error(callFailure, 0)
		end
		if response.result ~= nil then
			return response.result
		end
		assert(response.ok, tostring(response.detail or "the scoped Studio backend returned an error"))
		return { content = { { type = "text", text = response.text or "" } } }
	end,
}, encode, { singlePass = singlePass })

local function respond(line: string)
	local request = assert(Json.asObject(Lute.parse(line)), "request must be a JSON object")
	local method = assert(Json.stringField(request, "method"), "request.method is required")
	if request.id ~= nil then
		callFailure = nil
		local ok, result = pcall(function(): unknown
			assert(os.clock() < deadline, "the scoped Studio run deadline expired")
			return scope.dispatch(method, request.params)
		end)
		if ok and method == "ping" then
			result = json.object({})
		end
		local response: { [string]: unknown } = if ok
			then { jsonrpc = "2.0", id = request.id, result = result }
			else {
				jsonrpc = "2.0",
				id = request.id,
				error = { code = -32602, message = callFailure or tostring(result) },
			}
		io.write(encode(response) .. "\n")
	end
end

local served, problem = pcall(function()
	local pending = ""
	while os.clock() < deadline do
		local read, chunk = pcall(io.read)
		if not read or chunk == "" then
			break
		end
		pending ..= chunk
		while true do
			local ending = string.find(pending, "\n", 1, true)
			if ending == nil then
				break
			end
			local line = string.sub(pending, 1, ending - 1)
			pending = string.sub(pending, ending + 1)
			line = string.gsub(line, "\r$", "")
			if line ~= "" then
				respond(line)
			end
		end
	end
end)

scope.close()
dropSession()

assert(served, tostring(problem))
