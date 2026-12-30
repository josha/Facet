--!strict
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local scrollTarget = require("./scroll_target")
local frameStability = require("../../studio/live/frame_stability")
local Screen = require("./probe_screen")
local Targets = require("./probe_targets")
type Rect = Screen.Rect
type Query = Screen.Query
type Info = Screen.Info
type Request = Screen.Request
type Line = Targets.Line

local CHUNK = Screen.CHUNK
local DIRECTIONS = Screen.DIRECTIONS
local ORDER = Screen.ORDER
local state = Screen.state
local frames = Screen.frames
local playerGui = Screen.playerGui
local frame = Screen.frame
local safeArea = Screen.safeArea
local topbarArea = Screen.topbarArea
local origin = Screen.origin
local screenRect = Screen.screenRect
local roots = Screen.roots
local shownRect = Screen.shownRect
local ownText = Screen.ownText
local label = Screen.label
local describe = Screen.describe
local each = Targets.each
local search = Targets.search
local resolve = Targets.resolve
local reachable = Targets.reachable
local queryOf = Targets.queryOf
local key = Targets.key
local revealedState = Targets.revealedState
local nudge = Targets.nudge
local seek = Targets.seek

local function reveal(query: Query, mode: string): { revealed: boolean, oversized: boolean, steps: number, info: Info? }
	local wide = table.clone(query)
	wide.clipped = true
	local target = resolve(wide)
	if target == nil and seek(query, mode) then
		target = resolve(wide)
	end
	if target == nil then
		return { revealed = false, oversized = false, steps = 0, info = nil }
	end
	local object = target.object
	local steps = 0
	while not revealedState(object) and steps < 40 do
		local scroller, deltaX, deltaY = scrollTarget(object, mode == "touch")
		if scroller == nil then
			break
		end
		local window = shownRect(scroller, false)
		if window == nil then
			break
		end
		if deltaX == 0 and deltaY == 0 then
			break
		end
		steps += 1
		if not nudge(scroller, window, deltaX, deltaY, mode) then
			if mode ~= "touch" then
				mode = "touch"
			else
				break
			end
		end
	end
	local shown = shownRect(object, false)
	local revealed, oversized = revealedState(object)
	return {
		revealed = revealed,
		oversized = oversized,
		steps = steps,
		info = if shown ~= nil then describe(object, shown) else nil,
	}
end

local function targetOf(query: Query): GuiObject?
	local wide = table.clone(query)
	wide.clipped = true
	local found = resolve(wide)
	return if found ~= nil then found.object else nil
end

local function same(left: GuiObject, right: GuiObject): boolean
	return left == right or left:IsDescendantOf(right) or right:IsDescendantOf(left)
end

local function gamepadPath(query: Query, limit: number): { [string]: unknown }
	local selected = GuiService.SelectedObject
	if selected == nil then
		return { found = false, reason = "nothing is selected", visited = 0 }
	end
	local target = targetOf(query)
	if target == nil then
		return { found = false, reason = "no element matches the target", visited = 0 }
	end
	local start: GuiObject = selected
	local stranded: string? = nil
	if not start.Selectable or not start.Interactable or shownRect(start, false) == nil then
		stranded = label(start)
		local left: GuiObject? = nil
		for _, direction in ORDER do
			key(DIRECTIONS[direction])
			local moved = GuiService.SelectedObject
			if moved ~= nil and moved ~= selected then
				left = moved
				break
			end
		end
		if left == nil then
			return {
				found = false,
				reason = "the selection rests on a control that cannot act, and no direction leaves it",
				visited = 1,
				labels = { stranded },
				stranded = stranded,
			}
		end
		start = left
	end
	local function selectionMatches(node: GuiObject, _query: Query): boolean
		return same(node, target :: GuiObject)
	end
	local parents: { [GuiObject]: { from: GuiObject, direction: string } } = {}
	local visited: { [GuiObject]: boolean } = { [start] = true }
	local queue: { GuiObject } = { start }
	local count = 1
	local found: GuiObject? = nil
	local labels: { string } = {}
	while #queue > 0 do
		local node = table.remove(queue, 1) :: GuiObject
		table.insert(labels, label(node))
		if selectionMatches(node, query) then
			found = node
			break
		end
		if count >= limit then
			continue
		end
		for _, direction in ORDER do
			if not node.Selectable or not node.Interactable or shownRect(node, false) == nil then
				break
			end
			GuiService.SelectedObject = node
			frames(1)
			key(DIRECTIONS[direction])
			local next = GuiService.SelectedObject
			if next ~= nil and next ~= node and not visited[next] then
				visited[next] = true
				parents[next] = { from = node, direction = direction }
				table.insert(queue, next)
				count += 1
			end
		end
	end
	if start.Selectable and start.Interactable and shownRect(start, false) ~= nil then
		GuiService.SelectedObject = start
	end
	frames(2)
	if found == nil then
		return {
			found = false,
			reason = "no selection path reaches the control",
			visited = count,
			labels = labels,
			stranded = stranded,
		}
	end
	local path: { string } = {}
	local cursor: GuiObject = found
	while parents[cursor] ~= nil do
		local step = parents[cursor]
		table.insert(path, 1, step.direction)
		cursor = step.from
	end
	return { found = true, path = path, visited = count, target = label(found), stranded = stranded }
end

local function visibleTexts(): { { text: string, rect: Rect } }
	local found: { Line } = {}
	each(function(object)
		local own = ownText(object)
		if own ~= nil then
			local rect = shownRect(object, false)
			if rect ~= nil then
				table.insert(found, { text = own, rect = rect })
			end
		end
	end)
	table.sort(found, function(left: Line, right: Line): boolean
		if math.abs(left.rect.y - right.rect.y) > 2 then
			return left.rect.y < right.rect.y
		end
		return left.rect.x < right.rect.x
	end)
	return found
end

local function stash(
	text: string,
	first: boolean?
): { token: string, count: number, bytes: number, first: string?, automatic: boolean? }
	state.serial += 1
	local token = "s" .. tostring(state.serial)
	local pieces: { string } = {}
	local cursor = 1
	while cursor <= #text do
		local last = math.min(cursor + CHUNK - 1, #text)
		while last < #text and last > cursor do
			local following = string.byte(text, last + 1)
			if following >= 128 and following < 192 then
				last -= 1
			else
				break
			end
		end
		table.insert(pieces, string.sub(text, cursor, last))
		cursor = last + 1
	end
	if #pieces == 0 then
		table.insert(pieces, "")
	end
	state.stashes[token] = { pieces = pieces, bytes = #text, automatic = first }
	return { token = token, count = #pieces, bytes = #text, first = if first then pieces[1] else nil, automatic = first }
end

local function inputs(): { [string]: boolean }
	return {
		touch = UserInputService.TouchEnabled,
		mouse = UserInputService.MouseEnabled,
		keyboard = UserInputService.KeyboardEnabled,
		gamepad = UserInputService.GamepadEnabled,
		tenFoot = GuiService:IsTenFootInterface(),
	}
end

local function viewport(): { width: number, height: number, screenWidth: number, screenHeight: number }
	local camera: Camera? = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.zero
	local screen = screenRect()
	return { width = size.X, height = size.Y, screenWidth = screen.width, screenHeight = screen.height }
end

local function stringField(request: Request, key: string): string
	local value = request[key]
	assert(type(value) == "string", key .. " must be a string")
	return value
end

local function numberField(request: Request, key: string, default: number): number
	local value = request[key]
	if value == nil then
		return default
	end
	assert(type(value) == "number", key .. " must be a number")
	return value
end

local handlers: { [string]: (Request) -> unknown } = {}

local stabilityConnection: RBXScriptConnection? = nil
local stabilityTracker = frameStability.new()
handlers.frameStability = function(request): unknown
	if stabilityConnection then
		stabilityConnection:Disconnect()
		stabilityConnection = nil
	end
	if stringField(request, "action") == "begin" then
		stabilityTracker = frameStability.new()
		local identities: { [Instance]: number } = {}
		local serial = 0
		stabilityConnection = RunService.RenderStepped:Connect(function()
			local samples: { frameStability.Sample } = {}
			each(function(object)
				if shownRect(object, false) == nil then
					return
				end
				if identities[object] == nil then
					serial += 1
					identities[object] = serial
				end
				local position, size = object.AbsolutePosition, object.AbsoluteSize
				table.insert(samples, {
					path = object:GetFullName() .. "#" .. tostring(identities[object]),
					rect = { position.X, position.Y, size.X, size.Y },
				})
			end)
			frameStability.push(stabilityTracker, samples)
		end)
	end
	return { frames = stabilityTracker.frame, seen = stabilityTracker.seen, faults = stabilityTracker.faults }
end

handlers.touchControls = function(): unknown
	local gui = playerGui()
	local touch = gui:FindFirstChild("TouchGui")
	local controlFrame = if touch then touch:FindFirstChild("TouchControlFrame") else nil
	local rectangles: { { name: string, path: string, rect: Rect } } = {}
	local function add(node: Instance?, name: string)
		if node == nil or not node:IsA("GuiObject") or node.AbsoluteSize.X <= 0 or node.AbsoluteSize.Y <= 0 then
			return
		end
		local parent: Instance? = node
		while parent ~= nil and parent ~= gui do
			if parent:IsA("GuiObject") and not parent.Visible then
				return
			elseif parent:IsA("ScreenGui") and not parent.Enabled then
				return
			end
			parent = parent.Parent
		end
		local base = origin()
		table.insert(rectangles, {
			name = name,
			path = node:GetFullName(),
			rect = {
				x = node.AbsolutePosition.X - base.X,
				y = node.AbsolutePosition.Y - base.Y,
				width = node.AbsoluteSize.X,
				height = node.AbsoluteSize.Y,
			},
		})
	end
	if controlFrame ~= nil then
		for _, name in { "ThumbstickFrame", "DynamicThumbstickFrame", "JumpButton" } do
			add(controlFrame:FindFirstChild(name, true), name)
		end
	end
	local actions = game:GetService("ContextActionService")
	for name in actions:GetAllBoundActionInfo() do
		add(actions:GetButton(name), "CAS:" .. name)
	end
	return { available = controlFrame ~= nil, rectangles = rectangles }
end

local function clientErrors(): { string }
	local found: { string } = {}
	local ok, history = pcall(function()
		return game:GetService("LogService"):GetLogHistory()
	end)
	if ok then
		for _, entry in history do
			if entry.messageType == Enum.MessageType.MessageError then
				table.insert(found, string.sub(entry.message, 1, 300))
			end
		end
	end
	return found
end

handlers.ping = function()
	local gui = playerGui()
	frame()
	safeArea()
	topbarArea()
	local mounted = false
	for _, root in roots() do
		if root:FindFirstChildWhichIsA("GuiObject", true) ~= nil then
			mounted = true
			break
		end
	end
	return {
		ready = true,
		roots = #roots(),
		mounted = mounted,
		viewport = viewport(),
		inputs = inputs(),
		loaded = game:IsLoaded(),
		gui = gui:GetFullName(),
		errors = clientErrors(),
	}
end

handlers.find = function(request)
	local query = queryOf(request.query)
	local found: { Info } = {}
	for index, candidate in search(query) do
		if index > numberField(request, "limit", 8) then
			break
		end
		local info = describe(candidate.object, candidate.rect)
		info.score = candidate.score
		table.insert(found, info)
	end
	return found
end

handlers.texts = function()
	return visibleTexts()
end

handlers.reachable = function(request: Request): unknown
	local target = targetOf(queryOf(request.query))
	if target == nil then
		return { reachable = false, reason = "no visible element matches" }
	end
	local owner = if target:IsA("GuiButton") then nil else target:FindFirstAncestorWhichIsA("GuiButton")
	if owner then
		target = owner
	end
	local rect = shownRect(target, false)
	if rect == nil then
		return { reachable = false, reason = "the matched element is not visible" }
	end
	local point, covering = reachable(target, rect)
	return { reachable = point ~= nil, reason = covering }
end

return {
	gamepadPath = gamepadPath,
	handlers = handlers,
	numberField = numberField,
	reveal = reveal,
	same = same,
	stash = stash,
	stringField = stringField,
	targetOf = targetOf,
}
