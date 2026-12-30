--!strict
local fs = require("@std/fs")
local task = require("@std/task")
local AssistantSandbox = require("../../../tools/facet/lib/assistant_sandbox")
local Audit = require("@verify/src/roblox/ui-audit")
local Capture = require("./capture")
local Devices = require("./devices")
local Lute = require("@verify/src/lute")
local Dump = require("./qa_dump")
export type Rect = Dump.Rect
export type Query = Dump.Query
export type Info = Dump.Info
export type Route = Dump.Route
export type Shot = Dump.Shot
export type Context = Dump.Context
export type QA = Dump.QA

local record = Dump.record
local decode = Dump.decode
local infoOf = Dump.infoOf
local describe = Dump.describe
local readDump = Dump.readDump

local function create(context: Context, device: Devices.Device): QA
	local session = context.session
	local qa = {} :: QA
	qa.device = device
	qa.viewport = { width = 0, height = 0 }

	local function execute(datamodel: string, code: string): { [string]: unknown }
		local response = session.execute(datamodel, code)
		if not response.ok then
			error(
				("harness error: Studio %s call failed: %s (%s)"):format(
					datamodel,
					tostring(response.detail),
					response.delivery
				),
				0
			)
		end
		return decode(response.text)
	end

	function qa.call(_self: QA, command: string, fields: unknown?): unknown
		local request: { [string]: unknown } = {}
		for key, value in record(fields) do
			request[key] = value
		end
		request.command = command
		local code = ("%s\nreturn require(%s).call(%q)"):format(
			AssistantSandbox.prelude("{ " .. context.probeRoot .. " }"),
			context.probe,
			Lute.encode(request)
		)
		local reply = execute("Client", code)
		if reply.ok ~= true then
			error(("probe %s failed: %s"):format(command, tostring(reply.error)), 0)
		end
		if reply.raw ~= nil then
			return reply.raw
		end
		return reply.value
	end

	function qa.admin(_self: QA, command: string, args: unknown?): unknown
		local code = table.concat({
			"local HttpService = game:GetService('HttpService')",
			"local hook = game:GetService('ServerStorage'):WaitForChild('AdminCommands', 10)",
			"if hook == nil then return HttpService:JSONEncode({ ok = false, error = 'the game has no AdminCommands hook' }) end",
			("local ok, result = pcall(function() return hook:Invoke(%q, HttpService:JSONDecode(%q)) end)"):format(
				command,
				Lute.encode(if args ~= nil then args else {})
			),
			"if not ok then return HttpService:JSONEncode({ ok = false, error = tostring(result) }) end",
			"return HttpService:JSONEncode({ ok = true, value = result })",
		}, "\n")
		local reply = execute("Server", code)
		if reply.ok ~= true then
			error(("admin %s failed: %s"):format(command, tostring(reply.error)), 0)
		end
		return reply.value
	end

	function qa.observe(_self: QA, datamodel: "Edit" | "Client" | "Server", source: string): unknown
		local code = table.concat({
			"local HttpService = game:GetService('HttpService')",
			"local ok, result = pcall(function()",
			source,
			"end)",
			"if not ok then return HttpService:JSONEncode({ ok = false, error = tostring(result) }) end",
			"return HttpService:JSONEncode({ ok = true, value = result })",
		}, "\n")
		local reply = execute(datamodel, code)
		if reply.ok ~= true then
			error(("observe failed: %s"):format(tostring(reply.error)), 0)
		end
		return reply.value
	end

	function qa.find(self: QA, query: Query, limit: number?): { Info }
		local value = self:call("find", { query = query, limit = limit or 8 })
		local found: { Info } = {}
		if type(value) == "table" then
			for _, item in value :: { unknown } do
				local info = infoOf(item)
				if info ~= nil then
					table.insert(found, info)
				end
			end
		end
		return found
	end

	function qa.first(self: QA, query: Query): Info?
		return self:find(query, 1)[1]
	end

	function qa.waitFor(self: QA, query: Query, seconds: number?): Info?
		local deadline = os.clock() + (seconds or 5)
		repeat
			local found = self:first(query)
			if found ~= nil then
				return found
			end
			task.wait(0.25)
		until os.clock() >= deadline
		return nil
	end

	function qa.waitGone(self: QA, query: Query, seconds: number?): boolean
		local deadline = os.clock() + (seconds or 5)
		repeat
			if self:first(query) == nil then
				return true
			end
			task.wait(0.25)
		until os.clock() >= deadline
		return false
	end

	function qa.texts(self: QA): { string }
		local value = self:call("texts")
		local found: { string } = {}
		if type(value) == "table" then
			for _, item in value :: { unknown } do
				local text = record(item).text
				if type(text) == "string" then
					table.insert(found, text)
				end
			end
		end
		return found
	end

	function qa.hasText(self: QA, pattern: string): string?
		for _, text in self:texts() do
			local normal = string.lower((string.gsub(text, "%s+", " ")))
			if string.find(normal, pattern) ~= nil then
				return text
			end
		end
		return nil
	end

	function qa.waitText(self: QA, pattern: string, seconds: number?): string?
		local deadline = os.clock() + (seconds or 5)
		repeat
			local found = self:hasText(pattern)
			if found ~= nil then
				return found
			end
			task.wait(0.25)
		until os.clock() >= deadline
		return nil
	end

	function qa.reveal(self: QA, query: Query): boolean
		return record(self:call("reveal", { query = query, mode = self.device.mode })).revealed == true
	end

	function qa.reachable(self: QA, query: Query): (boolean, string)
		local value = record(self:call("reachable", { query = query }))
		return value.reachable == true, tostring(value.reason or "the target is not occluded")
	end

	function qa.tap(self: QA, query: Query): (boolean, string)
		if self.device.mode == "gamepad" then
			return self:gamepadActivate(query)
		end
		if not self:reveal(query) then
			return false, ("the matched control could not be revealed: %s"):format(describe(query))
		end
		local value = record(self:call("tap", { query = query }))
		if value.tapped ~= true then
			return false,
				("no visible control matches %s%s"):format(
					describe(query),
					if value.reason ~= nil then " (" .. tostring(value.reason) .. ")" else ""
				)
		end
		local info = infoOf(value.info)
		if value.activated == false then
			return false,
				("%q did not respond to %s tap(s)"):format(
					if info ~= nil then info.label else describe(query),
					tostring(value.attempts)
				)
		end
		return true, if info ~= nil then info.label else ""
	end

	function qa.tapVisible(self: QA, query: Query): (boolean, string, Info?)
		if self.device.mode == "gamepad" then
			return false, "visible-hit taps require mouse or touch input", nil
		end
		local reachable, detail = self:reachable(query)
		if not reachable then
			return false, detail, nil
		end
		local value = record(self:call("tap", { query = query }))
		local info = infoOf(value.info)
		if value.tapped ~= true or value.activated ~= true or info == nil then
			return false, tostring(value.reason or "the visible target did not activate"), info
		end
		return true, info.label, info
	end

	function qa.press(self: QA, key: string): (boolean, string)
		local value = record(self:call("key", { key = key }))
		return value.pressed == true, tostring(value.reason or "")
	end

	function qa.hold(self: QA, keys: { string }, seconds: number): (boolean, string)
		local value = record(self:call("hold", { keys = keys, seconds = seconds }))
		return value.held == true, tostring(value.reason or "")
	end

	function qa.typeText(self: QA, query: Query, text: string, submit: boolean?): (boolean, string)
		if self.device.mode == "gamepad" then
			local selected, detail = self:gamepadSelect(query)
			if not selected then
				return false, detail
			end
		else
			self:reveal(query)
		end
		local value = record(self:call("type", {
			query = query,
			text = text,
			submit = submit == true,
			mode = self.device.mode,
		}))
		if value.typed ~= true then
			return false, tostring(value.reason)
		end
		return true, ""
	end

	function qa.slide(self: QA, near: string, fraction: number): (boolean, string)
		local value = record(self:call("slide", { near = near, to = fraction }))
		if value.slid == true then
			return true, ""
		end
		return false, tostring(value.reason)
	end

	function qa.selected(self: QA): Info?
		return infoOf(record(self:call("selected")).selected)
	end

	function qa.autoSelect(self: QA): Info?
		return infoOf(record(self:call("autoselect")).selected)
	end

	function qa.navigate(self: QA, direction: string): Info?
		return infoOf(record(self:call("navigate", { direction = direction })).selected)
	end

	function qa.activate(self: QA)
		return record(self:call("activate")).activated == true
	end

	function qa.route(self: QA, query: Query): Route
		local raw = record(self:call("path", { query = query }))
		local steps: { string }? = nil
		if type(raw.path) == "table" then
			local list: { string } = {}
			for _, item in raw.path :: { unknown } do
				table.insert(list, tostring(item))
			end
			steps = list
		end
		return {
			found = raw.found == true,
			path = steps,
			reason = if raw.reason ~= nil then tostring(raw.reason) else nil,
			visited = tonumber(raw.visited) or 0,
			target = if raw.target ~= nil then tostring(raw.target) else nil,
			stranded = if raw.stranded ~= nil then tostring(raw.stranded) else nil,
		}
	end

	function qa.gamepadSelect(self: QA, query: Query): (boolean, string)
		local problem = "no attempt"
		for _ = 1, 4 do
			local start = self:selected() or self:autoSelect()
			if start == nil then
				return false, "nothing on the screen can be selected with a gamepad"
			end
			if record(self:call("matches", { query = query })).matches == true then
				return true, start.label
			end
			local route = self:route(query)
			if route.stranded ~= nil then
				self:log(
					("the selection rested on %q, which cannot act; a direction %s"):format(
						route.stranded,
						if route.found then "left it" else "did not reach the target"
					)
				)
			end
			if not route.found or route.path == nil then
				return false,
					("gamepad navigation from %q cannot reach %s: %s"):format(
						start.label,
						describe(query),
						tostring(route.reason)
					)
			end
			for _, direction in route.path :: { string } do
				self:navigate(direction)
			end
			if record(self:call("matches", { query = query })).matches == true then
				local now = self:selected()
				return true, if now ~= nil then now.label else ""
			end
			local now = self:selected()
			problem = ("the replayed path stopped on %q"):format(if now ~= nil then now.label else "nothing")
		end
		return false, "gamepad navigation did not settle on the target: " .. problem
	end

	function qa.gamepadActivate(self: QA, query: Query): (boolean, string)
		local selected, detail = self:gamepadSelect(query)
		if not selected then
			return false, detail
		end
		if not self:activate() then
			return false, "the selected target did not activate"
		end
		return true, detail
	end

	function qa.capture(self: QA, screen: string)
		local sequence = #context.shots + 1
		local directory = context.captures .. "/" .. self.device.id
		fs.createDirectory(directory, { makeParents = true })
		local target = directory .. "/" .. screen .. ".png"
		local reviewDirectory = context.outputs .. "/capture-review/" .. self.device.id
		fs.createDirectory(reviewDirectory, { makeParents = true })
		if fs.exists(target) then
			fs.remove(target)
		end
		local shot: Shot = {
			device = self.device.id,
			screen = screen,
			path = nil,
			reviewPath = nil,
			classification = "missing",
			width = 0,
			height = 0,
			blank = false,
			attempts = 0,
			detail = nil,
		}
		fs.createDirectory(context.scratch, { makeParents = true })
		for attempt = 1, 3 do
			shot.attempts = attempt
			local stem = ("%s-%s-%d-%d"):format(self.device.id, screen, sequence, attempt)
			local response = session.capture({ directory = context.scratch, stem = stem })
			local artifact = response.artifact
			if not response.ok or artifact == nil then
				shot.detail = "the capture failed: " .. tostring(response.detail)
			else
				local reviewPath = reviewDirectory .. "/" .. stem .. ".png"
				local inspection, problem = Capture.convert(artifact.reference, reviewPath)
				if inspection == nil then
					shot.detail = problem
				else
					shot.width = inspection.width
					shot.height = inspection.height
					shot.blank = inspection.blank
					shot.reviewPath = reviewPath
					shot.classification = inspection.classification
					shot.detail = inspection.reason
					if inspection.classification == "unreviewed" then
						fs.writeStringToFile(target, fs.readFileToString(reviewPath))
						shot.path = target
						break
					elseif inspection.classification == "needs-review" then
						break
					end
				end
			end
			task.wait(1)
		end
		if shot.path == nil then
			context.log(
				("qa: capture %s/%s is %s: %s; retained at %s"):format(
					self.device.id,
					screen,
					shot.classification,
					tostring(shot.detail),
					tostring(shot.reviewPath)
				)
			)
		end
		table.insert(context.shots, shot)
	end

	function qa.dump(self: QA, screen: string)
		local text = readDump(
			self:call("dump", { device = self.device.id, input = self.device.input, inline = true }),
			function(command, fields)
				return self:call(command, fields)
			end
		)
		Audit.decode(Lute.parse(text))
		local directory = context.outputs .. "/dumps/" .. self.device.id
		fs.createDirectory(directory, { makeParents = true })
		fs.writeStringToFile(directory .. "/" .. screen .. ".json", text)
	end

	function qa.sleep(_self: QA, seconds: number)
		task.wait(seconds)
	end

	function qa.log(_self: QA, line: string)
		context.log(line)
	end

	return qa
end

local function viewportReady(value: unknown): boolean
	local fields = record(value)
	local viewport = record(fields.viewport)
	for _, name in { "width", "height", "screenWidth", "screenHeight" } do
		local size = viewport[name]
		if type(size) ~= "number" or not (size > 1 and size < math.huge) then
			return false
		end
	end
	return true
end

local function interfaceMounted(value: unknown, requireContent: boolean?): boolean
	if type(value) ~= "table" then
		return false
	end
	local fields = value :: { [string]: unknown }
	return (tonumber(fields.roots) or 0) > 0 and (not requireContent or fields.mounted ~= false)
end

return {
	viewportReady = viewportReady,
	interfaceMounted = interfaceMounted,
	create = create,
	describe = describe,
	readDump = readDump,
}
