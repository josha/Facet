--!strict
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Mount = require("./mount")
local MemoryReady = require("./memory_ready")
local Stats = game:GetService("Stats")
local Screen = require("./probe_screen")
local Targets = require("./probe_targets")
local Requests = require("./probe_requests")
require("./probe_gestures")
local Report = require("./probe_report")
type Request = Screen.Request
export type Rect = Screen.Rect
export type Query = Screen.Query
export type Info = Screen.Info

local DIRECTIONS = Screen.DIRECTIONS
local state = Screen.state
local frames = Screen.frames
local playerGui = Screen.playerGui
local roots = Screen.roots
local ownText = Screen.ownText
local resolve = Targets.resolve
local queryOf = Targets.queryOf
local key = Targets.key
local selectedInfo = Targets.selectedInfo
local reveal = Requests.reveal
local targetOf = Requests.targetOf
local same = Requests.same
local gamepadPath = Requests.gamepadPath
local stringField = Requests.stringField
local numberField = Requests.numberField
local handlers = Requests.handlers
local activateSelected = Report.activateSelected

local frameTimes: { number } = {}
local sampling: RBXScriptConnection? = nil
local perfMark = 0

local function sample()
	if sampling == nil then
		frameTimes = {}
		sampling = RunService.RenderStepped:Connect(function(delta: number)
			table.insert(frameTimes, delta)
		end)
	end
end

local function stopSampling()
	if sampling ~= nil then
		sampling:Disconnect()
		sampling = nil
	end
end

local function frameStats(from: number): { [string]: number }
	local window: { number } = {}
	for index = from + 1, #frameTimes do
		table.insert(window, frameTimes[index] * 1000)
	end
	table.sort(window)
	local count = #window
	if count == 0 then
		return { frames = 0 }
	end
	local sum = 0
	for _, value in window do
		sum += value
	end
	local function at(fraction: number): number
		return window[math.clamp(math.ceil(count * fraction), 1, count)]
	end
	return { frames = count, mean = sum / count, p50 = at(0.5), p95 = at(0.95), max = window[count] }
end

local function census(): { [string]: number }
	local gui, components, other = 0, 0, 0
	local layerCollectors = roots()
	for _, root in layerCollectors do
		for _, node in root:GetDescendants() do
			if node:IsA("GuiObject") then
				gui += 1
			elseif node:IsA("UIComponent") then
				components += 1
			else
				other += 1
			end
		end
	end
	return {
		roots = #layerCollectors,
		gui = gui,
		components = components,
		other = other,
		instances = #layerCollectors + gui + components + other,
	}
end

local function signature(): number
	local value = 0
	for _, root in roots() do
		for _, node in root:GetDescendants() do
			value += 1
			if node:IsA("GuiObject") then
				local at, size = node.AbsolutePosition, node.AbsoluteSize
				value += math.floor(at.X + at.Y * 3 + size.X * 7 + size.Y * 11 + 0.5) % 100003
			end
		end
	end
	return value
end

local function memory(): { [string]: number }
	local result: { [string]: number } = { luaHeapKb = gcinfo() }
	local counted, instances = pcall(function(): number
		return Stats.InstanceCount
	end)
	if counted then
		result.instances = instances
	end
	local tagged, guiMb = pcall(function(): number
		assert(Stats.MemoryTrackingEnabled, "memory tracking is disabled")
		return Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Gui)
	end)
	if tagged then
		result.guiMb = guiMb
	end
	return result
end

local function mountSnapshot(identities: { [Instance]: number }, nextIdentity: { number }): Mount.Snapshot
	local snapshot: Mount.Snapshot = {}
	local function add(node: Instance)
		if identities[node] == nil then
			nextIdentity[1] += 1
			identities[node] = nextIdentity[1]
		end
		local entry: Mount.Node = { parent = node.Parent, path = node:GetFullName(), identity = identities[node] }
		if node:IsA("GuiBase2d") then
			entry.x, entry.y = node.AbsolutePosition.X, node.AbsolutePosition.Y
			entry.width, entry.height = node.AbsoluteSize.X, node.AbsoluteSize.Y
			if node:IsA("TextLabel") or node:IsA("TextButton") then
				entry.text = node.Text
			end
		end
		snapshot[node] = entry
	end
	for _, root in roots() do
		add(root)
		for _, node in root:GetDescendants() do
			add(node)
		end
	end
	return snapshot
end

type LiveContent = {
	path: string,
	identity: number,
	reason: string,
	frames: number,
	firstSeconds: number,
	lastSeconds: number,
	firstBefore: string,
	firstAfter: string,
	lastBefore: string,
	lastAfter: string,
}

local function settle(quiet: number, limit: number, compareLegacy: boolean): { [string]: unknown }
	local started = os.clock()
	local identities: { [Instance]: number } = {}
	local nextIdentity = { 0 }
	local run = Mount.start(mountSnapshot(identities, nextIdentity), started)
	local legacyPrevious = signature()
	local legacyChange = started
	local legacySeconds = nil :: number?
	local live: {
		[string]: {
			path: string,
			identity: number,
			reason: string,
			frames: number,
			firstSeconds: number,
			lastSeconds: number,
			firstBefore: string,
			firstAfter: string,
			lastBefore: string,
			lastAfter: string,
		},
	} =
		{}
	local frames = 0
	while os.clock() - started < limit do
		RunService.RenderStepped:Wait()
		frames += 1
		local now = os.clock()
		local measuring = run.seconds == nil
		local exclusions = Mount.step(run, mountSnapshot(identities, nextIdentity), now, quiet)
		if measuring then
			for _, exclusion in exclusions do
				local key = tostring(exclusion.identity) .. ":" .. exclusion.reason
				local entry: LiveContent = live[key]
					or {
						path = exclusion.path,
						identity = exclusion.identity,
						reason = exclusion.reason,
						frames = 0,
						firstSeconds = now - started,
						lastSeconds = now - started,
						firstBefore = exclusion.before,
						firstAfter = exclusion.after,
						lastBefore = exclusion.before,
						lastAfter = exclusion.after,
					}
				entry.frames += 1
				entry.lastSeconds = now - started
				entry.lastBefore, entry.lastAfter = exclusion.before, exclusion.after
				live[key] = entry
			end
		end
		if compareLegacy and legacySeconds == nil then
			local value = signature()
			if value ~= legacyPrevious then
				legacyChange = now
			end
			legacyPrevious = value
			if now - legacyChange >= quiet then
				legacySeconds = legacyChange - started
			end
		end
		if run.seconds ~= nil and (not compareLegacy or legacySeconds ~= nil) then
			break
		end
	end
	return {
		seconds = run.seconds or limit,
		timedOut = run.seconds == nil,
		frames = frames,
		quiet = quiet,
		limit = limit,
		liveContent = live,
		legacySeconds = if compareLegacy then legacySeconds or (legacyChange - started) else nil,
		legacyTimedOut = if compareLegacy then legacySeconds == nil else nil,
	}
end

handlers.perf = function(request: Request): unknown
	local action = stringField(request, "action")
	if action == "geometry" then
		local previous: { [Instance]: string } = {}
		local changed: { [string]: { changes: number, first: string, last: string } } = {}
		local untilTime = os.clock() + numberField(request, "seconds", 2)
		repeat
			for _, root in roots() do
				for _, node in root:GetDescendants() do
					if node:IsA("GuiObject") then
						local value = `{node.AbsolutePosition}:{node.AbsoluteSize}:{node.Visible}`
						local before = previous[node]
						if before and before ~= value then
							local path = node:GetFullName()
							local record: { changes: number, first: string, last: string } = changed[path]
								or { changes = 0, first = before, last = value }
							record.changes += 1
							record.last = value
							changed[path] = record
						end
						previous[node] = value
					end
				end
			end
			RunService.RenderStepped:Wait()
		until os.clock() >= untilTime
		return changed
	elseif action == "settle" then
		local result =
			settle(numberField(request, "quiet", 1), numberField(request, "limit", 20), request.compareLegacy == true)
		result.census = census()
		return result
	elseif action == "idle" then
		local readiness = MemoryReady.waitFor(
			Stats.MemoryTrackingEnabled,
			function(): number?
				local ok, value = pcall(function(): number
					return Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Gui)
				end)
				return if ok then value else nil
			end,
			os.clock,
			function()
				RunService.RenderStepped:Wait()
			end,
			20
		)
		sample()
		local mark = #frameTimes
		task.wait(numberField(request, "seconds", 2))
		stopSampling()
		return { frames = frameStats(mark), census = census(), memory = memory(), memoryReadiness = readiness }
	elseif action == "begin" then
		sample()
		perfMark = #frameTimes
		return { census = census() }
	elseif action == "end" then
		stopSampling()
		return { frames = frameStats(perfMark), census = census(), memory = memory() }
	elseif action == "memory" then
		return { census = census(), memory = memory() }
	end
	error("unknown perf action " .. action, 0)
end

handlers.chunk = function(request)
	local token = stringField(request, "token")
	local entry = state.stashes[token]
	assert(entry ~= nil, "unknown stash")
	local index = numberField(request, "index", 1)
	local piece = entry.pieces[index]
	if entry.automatic and index == #entry.pieces then
		state.stashes[token] = nil
	end
	return piece
end

handlers.release = function(request)
	state.stashes[stringField(request, "token")] = nil
	return true
end

handlers.preview = function(request: Request): unknown
	local query = queryOf(request.query)
	local wide = table.clone(query)
	wide.clipped = true
	local deadline = os.clock() + 4
	while resolve(wide) == nil and os.clock() < deadline do
		RunService.RenderStepped:Wait()
	end
	local tapped: { [string]: unknown } = { tapped = false, reason = "no visible control matches" }
	if request.mode == "gamepad" then
		for _ = 1, 4 do
			if GuiService.SelectedObject == nil then
				GuiService:Select(playerGui())
				frames(2)
			end
			local selected, target = GuiService.SelectedObject, targetOf(query)
			if selected == nil or selectedInfo() == nil then
				tapped.reason = "nothing on the screen can be selected with a gamepad"
				break
			end
			if target == nil or not same(selected, target) then
				local route = gamepadPath(query, 80)
				if route.found ~= true or type(route.path) ~= "table" then
					tapped.reason = route.reason
					break
				end
				for _, direction in route.path :: { string } do
					key(DIRECTIONS[direction])
				end
			end
			local now, destination = GuiService.SelectedObject, targetOf(query)
			if now ~= nil and destination ~= nil and same(now, destination) then
				local activation = activateSelected()
				tapped = { tapped = true, activated = activation.activated, info = activation.selected }
				break
			end
			tapped.reason = "gamepad navigation did not settle on the target"
		end
	else
		if query.role == nil and query.index == nil then
			local aggregate = resolve(wide)
			if
				aggregate ~= nil
				and not aggregate.object:IsA("GuiButton")
				and not aggregate.object:IsA("TextBox")
				and ownText(aggregate.object) == nil
			then
				local buttons = table.clone(wide)
				buttons.role = "button"
				local button = resolve(buttons)
				if button ~= nil and button.object:IsDescendantOf(aggregate.object) then
					query = table.clone(query)
					query.role = "button"
					request = table.clone(request)
					request.query = query
				end
			end
		end
		local shown = reveal(query, if request.mode == "touch" then "touch" else "wheel")
		if shown.revealed then
			tapped = handlers.tap(request) :: { [string]: unknown }
			if shown.oversized then
				tapped.oversized = true
			end
		else
			tapped.reason = "the matched control could not be revealed"
		end
	end
	local wait = request.wait
	local settled = true
	if type(wait) == "number" then
		task.wait(wait)
	else
		settled = settle(0.1, 20, false).timedOut == false
	end
	request.inline = true
	return { tap = tapped, settled = settled, dump = handlers.dump(request) }
end

local function call(encoded: string): string
	local ok, result = pcall(function(): unknown
		local decoded = HttpService:JSONDecode(encoded)
		assert(type(decoded) == "table", "a request must be an object")
		local request = decoded :: Request
		local handler = handlers[request.command]
		assert(handler ~= nil, "unknown command " .. tostring(request.command))
		return handler(request)
	end)
	if not ok then
		return HttpService:JSONEncode({ ok = false, error = tostring(result) })
	end
	if type(result) == "string" then
		return HttpService:JSONEncode({ ok = true, raw = result })
	end
	return HttpService:JSONEncode({ ok = true, value = result })
end

return { call = call }
