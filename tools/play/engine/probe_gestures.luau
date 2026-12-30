--!strict
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Screen = require("./probe_screen")
local Targets = require("./probe_targets")
local Requests = require("./probe_requests")
type Rect = Screen.Rect
type Request = Screen.Request

local frames = Screen.frames
local input = Screen.input
local shownRect = Screen.shownRect
local label = Screen.label
local describe = Screen.describe
local treeDistance = Screen.treeDistance
local each = Targets.each
local anchors = Targets.anchors
local center = Targets.center
local resolve = Targets.resolve
local reachable = Targets.reachable
local queryOf = Targets.queryOf
local click = Targets.click
local press = Targets.press
local key = Targets.key
local keyCode = Targets.keyCode
local reveal = Requests.reveal
local targetOf = Requests.targetOf
local stringField = Requests.stringField
local numberField = Requests.numberField
local handlers = Requests.handlers

handlers.tap = function(request: Request): unknown
	local query = queryOf(request.query)
	local target = targetOf(query)
	if target == nil then
		return { tapped = false, reason = "no element matches" }
	end
	local owner = if target:IsA("GuiButton") then nil else target:FindFirstAncestorWhichIsA("GuiButton")
	if owner then
		target = owner
	end
	local rect = shownRect(target, false)
	if rect == nil then
		return { tapped = false, reason = "the matched element is not visible" }
	end
	local point, covering = reachable(target, rect)
	if point == nil then
		return { tapped = false, reason = ("%s is covered by %s"):format(label(target), tostring(covering)) }
	end
	local activated, attempts = press(target, point)
	return {
		tapped = true,
		activated = activated,
		attempts = attempts,
		info = describe(target, rect),
		point = { x = point.X, y = point.Y },
	}
end

handlers.point = function(request)
	local x = numberField(request, "x", 0)
	local y = numberField(request, "y", 0)
	click(Vector2.new(x, y))
	return { tapped = true }
end

handlers.drag = function(request: Request): unknown
	local query = queryOf(request.query)
	local target = resolve(query)
	if target == nil then
		return { dragged = false, reason = "no visible element matches" }
	end
	local rect = target.rect
	local fromX = numberField(request, "fromX", 0.5)
	local toX = numberField(request, "toX", 0.5)
	local fromY = numberField(request, "fromY", 0.5)
	local toY = numberField(request, "toY", 0.5)
	local start = Vector2.new(rect.x + rect.width * fromX, rect.y + rect.height * fromY)
	local finish = Vector2.new(rect.x + rect.width * toX, rect.y + rect.height * toY)
	local device = input()
	device:SendMousePosition(start)
	frames(1)
	device:SendMouseButton(start, Enum.UserInputType.MouseButton1, true, 0)
	frames(2)
	local steps = math.floor(numberField(request, "steps", 12))
	for step = 1, steps do
		device:SendMousePosition(start:Lerp(finish, step / steps))
		frames(1)
	end
	frames(2)
	device:SendMouseButton(finish, Enum.UserInputType.MouseButton1, false, 0)
	frames(3)
	return { dragged = true, info = describe(target.object, rect) }
end

local function draggable(object: GuiObject): boolean
	return object:IsA("GuiButton") or object.Active or object:FindFirstChildWhichIsA("UIDragDetector") ~= nil
end

local function sliderParts(near: string): (GuiObject?, GuiObject?, number)
	local anchorList = anchors(near)
	local bestTrack: GuiObject? = nil
	local bestScore = math.huge
	local bestWidth = 0
	for _, anchor in anchorList do
		each(function(object)
			if not draggable(object) then
				return
			end
			local rect = shownRect(object, false)
			if rect == nil or rect.width < rect.height * 2 or rect.width < 40 then
				return
			end
			local distance = treeDistance(object, anchor.object)
			if distance > 6 then
				return
			end
			if distance < bestScore or (distance == bestScore and rect.width > bestWidth) then
				bestScore = distance
				bestWidth = rect.width
				bestTrack = object
			end
		end)
	end
	if bestTrack == nil then
		for _, anchor in anchorList do
			each(function(object)
				local rect = shownRect(object, false)
				if rect == nil or rect.width < rect.height * 2 or rect.width < 40 then
					return
				end
				if object:FindFirstChildWhichIsA("UIDragDetector", true) == nil then
					return
				end
				local distance = treeDistance(object, anchor.object)
				if distance <= 6 and (distance < bestScore or (distance == bestScore and rect.width > bestWidth)) then
					bestScore = distance
					bestWidth = rect.width
					bestTrack = object
				end
			end)
		end
	end
	if bestTrack == nil then
		return nil, nil, 0
	end
	local track = bestTrack :: GuiObject
	local thumb: GuiObject? = nil
	local thumbArea = math.huge
	for _, descendant in track:GetDescendants() do
		if descendant:IsA("GuiObject") and draggable(descendant) then
			local rect = shownRect(descendant, false)
			if rect ~= nil and rect.width * rect.height < thumbArea then
				thumbArea = rect.width * rect.height
				thumb = descendant
			end
		end
	end
	return track, thumb, bestScore
end

handlers.slide = function(request: Request): unknown
	local near = stringField(request, "near")
	local fraction = math.clamp(numberField(request, "to", 0.5), 0, 1)
	local track, thumb = sliderParts(near)
	if track == nil then
		return { slid = false, reason = "no slider control is near " .. near }
	end
	local trackRect = shownRect(track, false) :: Rect
	local target = Vector2.new(trackRect.x + trackRect.width * fraction, trackRect.y + trackRect.height / 2)
	local start = target
	if thumb ~= nil then
		local thumbRect = shownRect(thumb, false)
		if thumbRect ~= nil then
			start = center(thumbRect)
		end
	end
	local device = input()
	device:SendMousePosition(start)
	frames(1)
	device:SendMouseButton(start, Enum.UserInputType.MouseButton1, true, 0)
	frames(2)
	for step = 1, 12 do
		device:SendMousePosition(start:Lerp(target, step / 12))
		frames(1)
	end
	frames(2)
	device:SendMouseButton(target, Enum.UserInputType.MouseButton1, false, 0)
	frames(4)
	return {
		slid = true,
		track = describe(track, trackRect),
		thumb = if thumb ~= nil then thumb:GetFullName() else nil,
	}
end

handlers.wheel = function(request)
	local query = queryOf(request.query)
	local target = resolve(query)
	if target == nil then
		return { scrolled = false }
	end
	input():SendPointerAction(center(target.rect), { Wheel = numberField(request, "delta", -1) })
	frames(4)
	return { scrolled = true }
end

handlers.hold = function(request: Request): unknown
	local names = request.keys
	assert(type(names) == "table", "hold needs keys")
	local seconds = tonumber(request.seconds)
	assert(seconds ~= nil and seconds > 0 and seconds <= 30, "hold needs 0 to 30 seconds")
	local codes: { Enum.KeyCode } = {}
	for _, name in names :: { unknown } do
		assert(type(name) == "string", "hold keys must be names")
		table.insert(codes, keyCode(name))
	end
	local device = input()
	for _, code in codes do
		device:SendKey(true, code, false)
	end
	local ok, problem = pcall(task.wait, seconds)
	for _, code in codes do
		device:SendKey(false, code, false)
	end
	frames(2)
	if not ok then
		return { held = false, reason = tostring(problem) }
	end
	return { held = true, reason = "" }
end

handlers.steer = function(request: Request): unknown
	local path = stringField(request, "path")
	local raw = request.points
	assert(type(raw) == "table", "steer needs centerline points")
	local points: { Vector3 } = {}
	for _, item in raw :: { unknown } do
		assert(type(item) == "table", "steer points are { x, z }")
		local pair = item :: { number }
		table.insert(points, Vector3.new(pair[1], 0, pair[2]))
	end
	assert(#points >= 3, "steer needs at least three points")
	local seconds = tonumber(request.seconds) or 20
	local look = tonumber(request.look) or 3
	local function resolve(): BasePart?
		local item: Instance? = game
		for part in string.gmatch(path, "[^%.]+") do
			item = if item then item:FindFirstChild(part) else nil
		end
		if item and item:IsA("Model") then
			return item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart", true)
		end
		return if item and item:IsA("BasePart") then item else nil
	end
	local function nearest(position: Vector3): number
		local flat = Vector3.new(position.X, 0, position.Z)
		local best, index = math.huge, 1
		for i, point in points do
			local distance = (point - flat).Magnitude
			if distance < best then
				best, index = distance, i
			end
		end
		return index
	end
	local device = input()
	local held: { [Enum.KeyCode]: boolean } = {}
	local function set(code: Enum.KeyCode, down: boolean)
		if (held[code] == true) ~= down then
			device:SendKey(down, code, false)
			held[code] = down
		end
	end
	local first = resolve()
	assert(first, "steer could not find the kart at " .. path)
	local startIndex = nearest(first.Position)
	local startPosition = first.Position
	local advanced = 0
	local last = startIndex
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		local root = resolve()
		if root == nil then
			break
		end
		local index = nearest(root.Position)
		local step = (index - last) % #points
		if step < #points / 2 then
			advanced += step
		else
			advanced -= #points - step
		end
		last = index
		local target = points[(index + look - 1) % #points + 1]
		local offset = root.CFrame:VectorToObjectSpace(target - Vector3.new(root.Position.X, 0, root.Position.Z))
		local angle = math.atan2(offset.X, -offset.Z)
		set(Enum.KeyCode.W, true)
		set(Enum.KeyCode.A, angle < -0.12)
		set(Enum.KeyCode.D, angle > 0.12)
		RunService.Heartbeat:Wait()
	end
	for code in held do
		set(code, false)
	end
	frames(2)
	local final = resolve()
	return {
		startIndex = startIndex,
		endIndex = last,
		advanced = advanced,
		points = #points,
		moved = if final then (final.Position - startPosition).Magnitude else 0,
	}
end

handlers.reveal = function(request)
	return reveal(queryOf(request.query), if request.mode == "touch" then "touch" else "wheel")
end

handlers.key = function(request: Request): unknown
	local ok, problem = pcall(function(): boolean
		key(keyCode(stringField(request, "key")))
		return true
	end)
	if not ok then
		return { pressed = false, reason = tostring(problem) }
	end
	return { pressed = true, reason = "" }
end

handlers.type = function(request: Request): unknown
	local query = queryOf(request.query)
	local target = resolve(query)
	if target == nil then
		return { typed = false, reason = "no visible element matches" }
	end
	local object = target.object
	if not object:IsA("TextBox") then
		return { typed = false, reason = object:GetFullName() .. " is not a text field" }
	end
	local box = object :: TextBox
	if request.mode == "gamepad" then
		if GuiService.SelectedObject ~= box then
			return { typed = false, reason = "the text field is not selected" }
		end
		key(Enum.KeyCode.Return)
	else
		for _ = 1, 2 do
			local current = shownRect(box, false)
			if current == nil then
				return { typed = false, reason = "the text field is not on the screen" }
			end
			local point = reachable(box, current :: Rect)
			if point == nil then
				return { typed = false, reason = "the text field is covered" }
			end
			click(point :: Vector2)
			for _ = 1, 15 do
				if box:IsFocused() then
					break
				end
				frames(1)
			end
			if box:IsFocused() then
				break
			end
		end
	end
	for _ = 1, 15 do
		if box:IsFocused() then
			break
		end
		frames(1)
	end
	if not box:IsFocused() then
		return { typed = false, reason = "the text field did not take focus" }
	end
	local wanted = stringField(request, "text")
	local attempts = 0
	while request.replace ~= false and box.Text ~= "" and attempts < 3 do
		attempts += 1
		box.CursorPosition = #box.Text + 1
		for _ = 1, utf8.len(box.Text) or #box.Text do
			input():SendKey(true, Enum.KeyCode.Backspace, false)
			frames(1)
			input():SendKey(false, Enum.KeyCode.Backspace, false)
		end
		frames(2)
	end
	if request.replace ~= false and box.Text ~= "" then
		return { typed = false, reason = ("the text field still holds %q after it was cleared"):format(box.Text) }
	end
	if wanted ~= "" then
		input():SendTextInput(wanted)
	end
	local function loose(value: string): string
		return string.lower((string.gsub(value, "%s", "")))
	end
	for _ = 1, 10 do
		if string.find(loose(box.Text), loose(wanted), 1, true) ~= nil then
			break
		end
		frames(1)
	end
	local entered = box.Text
	if request.submit == true then
		key(Enum.KeyCode.Return)
	elseif box:IsFocused() then
		box:ReleaseFocus(false)
		frames(2)
	end
	if string.find(loose(entered), loose(wanted), 1, true) == nil then
		return { typed = false, reason = ("the text field shows %q instead of %q"):format(entered, wanted) }
	end
	return { typed = true, text = entered, info = describe(box, target.rect) }
end

return {}
