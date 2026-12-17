--!strict

local Json = require("./json")

export type StudioIdentity = { id: string, name: string }
export type Tool = { name: string, description: string, inputSchema: { [string]: unknown } }
export type Backend = { call: (name: string, arguments: { [string]: unknown }) -> unknown }
export type ScopeOptions = { singlePass: boolean? }
export type Scope = { dispatch: (method: string, params: unknown) -> unknown, close: () -> () }

local ALLOWED: { [string]: boolean } = {
	start_stop_play = true,
	screen_capture = true,
	execute_luau = true,
	get_console_output = true,
	input = true,
}

local function collapse(text: string): string
	local lines: { string } = {}
	local previous: string? = nil
	local repeats = 0
	local function flush()
		if previous ~= nil and repeats > 1 then
			lines[#lines] = ("%s (repeated %d times)"):format(previous, repeats)
		end
	end
	for line in string.gmatch(text .. "\n", "(.-)\n") do
		if line == previous then
			repeats += 1
		else
			flush()
			table.insert(lines, line)
			previous, repeats = line, 1
		end
	end
	flush()
	return table.concat(lines, "\n")
end

local function checkKeys(object: Json.Object, label: string, allowed: { string })
	local permitted: { [string]: boolean } = {}
	for _, key in allowed do
		permitted[key] = true
	end
	for key in object do
		if not permitted[key] then
			error(("%s has unknown field %q (allowed: %s)"):format(label, key, table.concat(allowed, ", ")), 0)
		end
	end
end

local function create(
	studio: StudioIdentity,
	backend: Backend,
	encode: (unknown) -> string,
	options: ScopeOptions?
): Scope
	assert(studio.id ~= "", "a scope requires one Studio id")
	local target: StudioIdentity = { id = studio.id, name = studio.name }
	local singlePass = options ~= nil and options.singlePass == true
	local closed = false

	local function textReply(value: unknown): unknown
		return { content = { { type = "text", text = encode(value) } } }
	end

	local function itemsOf(result: unknown): { unknown }
		local found = Json.asObject(result)
		if found == nil then
			return {}
		end
		return Json.asArray(found.content) or {}
	end

	local function textOf(item: unknown): string?
		local found = Json.asObject(item)
		if found ~= nil and found.type == "text" and type(found.text) == "string" then
			return found.text
		end
		return nil
	end

	local function textsOf(result: unknown): { string }
		local found: { string } = {}
		for _, item in itemsOf(result) do
			local value = textOf(item)
			if value ~= nil then
				table.insert(found, value)
			end
		end
		return found
	end

	local function forward(name: string, arguments: { [string]: unknown }): unknown
		local ok, result = pcall(backend.call, name, arguments)
		assert(ok, "the scoped Studio call failed; inspect this run's console")
		local response = Json.asObject(result)
		if response ~= nil and response.isError == true then
			local detail = string.sub(table.concat(textsOf(result), "\n"), 1, 2000)
			detail = string.gsub(
				detail,
				"%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x",
				function(id: string): string
					return if id == target.id then id else "<other Studio>"
				end
			)
			error("the Studio tool returned an error: " .. (if detail ~= "" then detail else "no detail"), 0)
		end
		if name == "get_console_output" and response ~= nil then
			local content: { unknown } = {}
			for _, item in itemsOf(result) do
				local value = textOf(item)
				local found = Json.asObject(item)
				if value ~= nil and found ~= nil then
					local changed = table.clone(found)
					changed.text = collapse(value)
					table.insert(content, changed)
				else
					table.insert(content, item)
				end
			end
			local copy = table.clone(response)
			copy.content = content
			return copy
		end
		return result
	end

	local function dispatch(method: string, params: unknown): unknown
		assert(not closed, "the run scope is closed")
		if method == "initialize" then
			return {
				protocolVersion = "2025-06-18",
				capabilities = { tools = { listChanged = false } },
				serverInfo = { name = "facetbench-scoped-studio", version = "1" },
			}
		elseif method == "ping" then
			return {}
		elseif method == "tools/list" then
			local tools: { Tool } = {}
			local fields: { [string]: { [string]: unknown } } = {
				studio_id = { type = "string", enum = { target.id } },
				code = { type = "string" },
				datamodel_type = {
					type = "string",
					enum = if singlePass then { "Edit" } else { "Edit", "Client", "Server" },
				},
				is_start = { type = "boolean" },
				capture_id = { type = "string" },
			}
			local function add(name: string, description: string, required: { string }, optional: { string }?)
				local properties: { [string]: unknown } = { studio_id = fields.studio_id }
				for _, key in required do
					properties[key] = fields[key]
				end
				for _, key in optional or {} do
					properties[key] = fields[key]
				end
				local schema: { [string]: unknown } = {
					type = "object",
					properties = properties,
					additionalProperties = false,
				}
				if #required > 0 then
					schema.required = required
				end
				table.insert(tools, {
					name = name,
					description = description .. " Operates only on the Studio owned by this run.",
					inputSchema = schema,
				})
			end
			add("list_roblox_studios", "List the available owned Studio. Parameters: none (or studio_id).", {})
			if not singlePass then
				add(
					"start_stop_play",
					"Start Play with is_start=true or stop it with is_start=false. Parameters: is_start (boolean), optional studio_id.",
					{ "is_start" }
				)
				add(
					"screen_capture",
					"Capture the current Studio viewport. Parameters: optional capture_id (string), optional studio_id.",
					{},
					{ "capture_id" }
				)
			end
			add(
				"execute_luau",
				if singlePass
					then "Execute Luau in Edit. Parameters: code (string), datamodel_type ('Edit'), optional studio_id. Return the result. Edit changes persist. Play, screenshot capture, and virtual input are disabled in single-pass mode."
					else "Execute Luau in Edit, Client, or Server. Parameters: code (string), datamodel_type ('Edit' | 'Client' | 'Server'), optional studio_id. Return the result. Edit changes persist; Play changes are temporary. "
						.. "Assistant code lacks Network. Before requiring an owned module that needs no Network, "
						.. "give it the calling thread's capabilities and enable its sandbox:\n```luau\n"
						.. "local module = game:GetService('ReplicatedStorage').Payload\n"
						.. "module.Capabilities = SecurityCapabilities.fromCurrent():Remove(Enum.SecurityCapability.Unassigned)\n"
						.. "module.Sandboxed = true\nreturn require(module)\n```",
				{ "code", "datamodel_type" }
			)
			add("get_console_output", "Read this Studio's console output. Parameters: none (or studio_id).", {})
			if not singlePass then
				add(
					"input",
					"Execute Luau on Client for native virtual input during Play. Parameters: code (string), optional studio_id. "
						.. "local input = game:GetService('UserInputService'):CreateVirtualInput(); "
						.. "input:SendKey(true, Enum.KeyCode.W, false) presses W; false releases it. "
						.. "input:SendMouseButton(Vector2.new(x, y), Enum.UserInputType.MouseButton1, true) presses; false releases. "
						.. "Release held inputs. CoreGUI-reserved keys cannot be injected.",
					{ "code" }
				)
			end
			return { tools = tools }
		end
		assert(method == "tools/call", "unsupported MCP method")
		local request = assert(Json.asObject(params), "tool call must be a JSON object")
		checkKeys(request, "tool call", { "name", "arguments", "_meta" })
		local name = assert(Json.stringField(request, "name"), "tool call.name must be text")
		local args: Json.Object = if request.arguments == nil
			then {}
			else assert(Json.asObject(request.arguments), "tool call.arguments must be a JSON object")
		assert(args.studio_id == nil or args.studio_id == target.id, "the tool call targets another Studio")
		if name == "list_roblox_studios" then
			checkKeys(args, "list arguments", { "studio_id" })
			return textReply({ studios = { { id = target.id, name = target.name } } })
		end
		assert(ALLOWED[name] == true, "tool is outside the run scope")
		if singlePass and (name == "start_stop_play" or name == "screen_capture" or name == "input") then
			error(`tool '{name}' is disabled in single-pass authoring mode`, 0)
		end
		local forwarded: { [string]: unknown } = table.clone(args)
		forwarded.studio_id = target.id
		if name == "input" then
			checkKeys(args, "input arguments", { "studio_id", "code" })
			if Json.stringField(args, "code") == nil then
				error("input arguments.code must be text", 0)
			end
			forwarded.datamodel_type = "Client"
			return forward("execute_luau", forwarded)
		elseif name == "execute_luau" then
			checkKeys(args, "execute arguments", { "studio_id", "code", "datamodel_type" })
			if Json.stringField(args, "code") == nil then
				error("execute arguments.code must be text", 0)
			end
			if singlePass and args.datamodel_type ~= "Edit" then
				error("execute_luau is restricted to datamodel_type='Edit' in single-pass authoring mode", 0)
			end
			if
				args.datamodel_type ~= "Edit"
				and args.datamodel_type ~= "Client"
				and args.datamodel_type ~= "Server"
			then
				error("invalid datamodel_type (expected 'Edit', 'Client', or 'Server')", 0)
			end
		elseif name == "start_stop_play" then
			checkKeys(args, "play arguments", { "studio_id", "is_start" })
			if type(args.is_start) ~= "boolean" then
				error("play requires boolean is_start", 0)
			end
		elseif name == "screen_capture" then
			checkKeys(args, "capture arguments", { "studio_id", "capture_id" })
			forwarded.capture_id = Json.stringField(args, "capture_id") or "facetbench-agent"
		else
			checkKeys(args, "tool arguments", { "studio_id" })
		end
		return forward(name, forwarded)
	end

	return {
		dispatch = dispatch,
		close = function()
			closed = true
		end,
	}
end

return table.freeze({ create = create })
