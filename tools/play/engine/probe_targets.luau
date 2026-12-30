--!strict
local GuiService = game:GetService("GuiService")
local Screen = require("./probe_screen")
type Rect = Screen.Rect
type Query = Screen.Query
type Info = Screen.Info

local EXCLUDED = Screen.EXCLUDED
local DIRECTIONS = Screen.DIRECTIONS
local frames = Screen.frames
local playerGui = Screen.playerGui
local input = Screen.input
local origin = Screen.origin
local rectOf = Screen.rectOf
local roots = Screen.roots
local shownRect = Screen.shownRect
local ownText = Screen.ownText
local label = Screen.label
local normalize = Screen.normalize
local textMatches = Screen.textMatches
local roleMatches = Screen.roleMatches
local describe = Screen.describe
local depthOf = Screen.depthOf
local treeDistance = Screen.treeDistance

type Candidate = { object: GuiObject, rect: Rect, score: number, distance: number }

export type Line = { text: string, rect: Rect }

local function each(callback: (GuiObject) -> ())
	for _, root in roots() do
		if root.Enabled then
			for _, descendant in root:GetDescendants() do
				if descendant:IsA("GuiObject") then
					callback(descendant)
				end
			end
		end
	end
end

local function anchors(text: string): { { object: GuiObject, rect: Rect } }
	local found: { { object: GuiObject, rect: Rect } } = {}
	local wanted = normalize(text)
	each(function(object)
		local own = ownText(object)
		if
			own ~= nil
			and object:FindFirstAncestorWhichIsA("ScreenGui") ~= nil
			and string.find(normalize(own), wanted, 1, true) ~= nil
		then
			local rect = shownRect(object, true)
			if rect ~= nil then
				table.insert(found, { object = object, rect = rect })
			end
		end
	end)
	return found
end

local function center(rect: Rect): Vector2
	return Vector2.new(rect.x + rect.width / 2, rect.y + rect.height / 2)
end

local function search(query: Query): { Candidate }
	local candidates: { Candidate } = {}
	local near = if query.near ~= nil then anchors(query.near :: string) else nil
	each(function(object)
		if object:FindFirstAncestorWhichIsA("ScreenGui") == nil or not roleMatches(object, query.role) then
			return
		end
		local text = label(object)
		if (query.text ~= nil or query.pattern ~= nil or query.exact ~= nil) and not textMatches(text, query) then
			return
		end
		local rect = shownRect(object, query.clipped == true)
		if rect == nil then
			return
		end
		local score = 0
		local distance = 0
		if near ~= nil then
			score = math.huge
			distance = math.huge
			for _, anchor in near do
				local tree = treeDistance(object, anchor.object)
				local gap = (center(rect) - center(anchor.rect)).Magnitude
				if tree < score or (tree == score and gap < distance) then
					score = tree
					distance = gap
				end
			end
			if score == math.huge then
				return
			end
		end
		table.insert(candidates, { object = object, rect = rect, score = score, distance = distance })
	end)
	table.sort(candidates, function(left: Candidate, right: Candidate): boolean
		if left.score ~= right.score then
			return left.score < right.score
		end
		if left.distance ~= right.distance then
			return left.distance < right.distance
		end
		if math.abs(left.rect.y - right.rect.y) > 2 then
			return left.rect.y < right.rect.y
		end
		if math.abs(left.rect.x - right.rect.x) > 2 then
			return left.rect.x < right.rect.x
		end
		return depthOf(left.object) > depthOf(right.object)
	end)
	return candidates
end

local function resolve(query: Query): Candidate?
	local found = search(query)
	return found[query.index or 1]
end

local function blocker(point: Vector2, dragging: boolean?): GuiObject?
	local base = origin()
	local absolute = point + base
	for _, object in playerGui():GetGuiObjectsAtPosition(math.floor(absolute.X), math.floor(absolute.Y)) do
		local root = object:FindFirstAncestorWhichIsA("LayerCollector")
		if root ~= nil and EXCLUDED[root.Name] then
			continue
		end
		local detector = if dragging then object:FindFirstChildWhichIsA("UIDragDetector") else nil
		if
			(
				object:IsA("GuiButton")
				or object:IsA("TextBox")
				or object.Active
				or (dragging and object:IsA("ScrollingFrame") and object.ScrollingEnabled)
				or (detector and detector.Enabled)
			) and object.Interactable
		then
			local interactive = true
			local ancestor = object.Parent
			while ancestor and not ancestor:IsA("LayerCollector") do
				if ancestor:IsA("GuiObject") and not ancestor.Interactable then
					interactive = false
					break
				end
				ancestor = ancestor.Parent
			end
			if interactive and shownRect(object, false) ~= nil then
				return object
			end
		end
	end
	return nil
end

local function reachable(object: GuiObject, rect: Rect): (Vector2?, string?)
	local samples = {
		Vector2.new(0.5, 0.5),
		Vector2.new(0.3, 0.5),
		Vector2.new(0.7, 0.5),
		Vector2.new(0.5, 0.3),
		Vector2.new(0.5, 0.7),
	}
	local covering: string? = nil
	for _, sample in samples do
		local point = Vector2.new(rect.x + rect.width * sample.X, rect.y + rect.height * sample.Y)
		local top = blocker(point)
		if top == nil or top == object or top:IsDescendantOf(object) or object:IsDescendantOf(top) then
			return point, nil
		end
		covering = top:GetFullName()
	end
	return nil, covering
end

local function queryOf(value: unknown): Query
	assert(type(value) == "table", "a query must be a table")
	local raw = value :: { [string]: unknown }
	local function text(key: string): string?
		local item = raw[key]
		if item == nil then
			return nil
		end
		assert(type(item) == "string", "query field " .. key .. " must be a string")
		return item
	end
	local index = raw.index
	assert(index == nil or type(index) == "number", "query index must be a number")
	return {
		text = text("text"),
		pattern = text("pattern"),
		exact = text("exact"),
		role = text("role"),
		near = text("near"),
		index = index :: number?,
		clipped = raw.clipped == true,
	}
end

local function click(point: Vector2)
	local device = input()
	device:SendMousePosition(point)
	frames(1)
	device:SendMouseButton(point, Enum.UserInputType.MouseButton1, true, 0)
	frames(2)
	device:SendMouseButton(point, Enum.UserInputType.MouseButton1, false, 0)
	frames(2)
end

local function press(object: GuiObject, point: Vector2): (boolean, number)
	if not object:IsA("GuiButton") then
		click(point)
		return true, 1
	end
	local button = object :: GuiButton
	local fired = false
	local connection = button.Activated:Connect(function()
		fired = true
	end)
	local attempts = 0
	while not fired and attempts < 2 do
		attempts += 1
		click(point)
		for _ = 1, 20 do
			if fired or button.Parent == nil then
				break
			end
			frames(1)
		end
		if button.Parent == nil then
			break
		end
	end
	connection:Disconnect()
	return fired, attempts
end

local function key(code: Enum.KeyCode)
	local device = input()
	device:SendKey(true, code, false)
	frames(2)
	device:SendKey(false, code, false)
	frames(2)
end

local function keyCode(name: string): Enum.KeyCode
	local direction = DIRECTIONS[string.lower(name)]
	if direction ~= nil then
		return direction
	end
	for _, item in Enum.KeyCode:GetEnumItems() do
		if item.Name == name then
			return item
		end
	end
	error("unknown key " .. name, 0)
end

local function selectedInfo(): Info?
	local selected = GuiService.SelectedObject
	if selected == nil then
		return nil
	end
	local rect = shownRect(selected, true) or rectOf(selected)
	return describe(selected, rect)
end

local function revealedState(object: GuiObject): (boolean, boolean)
	local rect = shownRect(object, false)
	if rect == nil then
		return false, false
	end
	local whole = rectOf(object)
	local wide, tall = rect.width >= whole.width - 1, rect.height >= whole.height - 1
	if wide and tall then
		return true, false
	end
	local scroller = object:FindFirstAncestorWhichIsA("ScrollingFrame")
	if scroller == nil then
		return false, false
	end
	local room = scroller.AbsoluteWindowSize
	local overX, overY = whole.width > room.X + 1, whole.height > room.Y + 1
	if not overX and not overY then
		return false, false
	end
	local window = shownRect(scroller, false)
	if window == nil then
		return false, true
	end
	local fillsX = if overX then rect.width >= math.min(window.width, room.X) - 1 else wide
	local fillsY = if overY then rect.height >= math.min(window.height, room.Y) - 1 else tall
	return fillsX and fillsY, true
end

local function nudge(scroller: ScrollingFrame, window: Rect, deltaX: number, deltaY: number, mode: string): boolean
	local before = scroller.CanvasPosition
	local middle = center(window)
	if mode == "touch" then
		local limitY = window.height * 0.4
		local limitX = window.width * 0.4
		local moveY = math.clamp(deltaY, -limitY, limitY)
		local moveX = math.clamp(deltaX, -limitX, limitX)
		local device = input()
		local travel = Vector2.new(moveX, moveY)
		for _, fraction in { 0.05, 0.95, 0.01, 0.99, 0.25, 0.75, 0.5 } do
			local offset = if math.abs(moveY) >= math.abs(moveX)
				then Vector2.new(window.width * (fraction - 0.5), 0)
				else Vector2.new(0, window.height * (fraction - 0.5))
			local start = middle + travel / 2 + offset
			local hit = blocker(start, true)
			if hit and hit ~= scroller and not scroller:IsDescendantOf(hit) then
				local detector = hit:FindFirstChildWhichIsA("UIDragDetector")
				if not hit:IsA("GuiButton") or not hit:IsDescendantOf(scroller) or (detector and detector.Enabled) then
					continue
				end
			end
			local finish = start - travel
			device:SendMousePosition(start)
			device:SendMouseButton(start, Enum.UserInputType.MouseButton1, true, 0)
			local started = os.clock()
			while true do
				local progress = math.clamp((os.clock() - started) / 0.2, 0, 1)
				device:SendMousePosition(start:Lerp(finish, progress))
				if progress >= 1 then
					break
				end
				frames(1)
			end
			task.wait(0.1)
			device:SendMouseButton(finish, Enum.UserInputType.MouseButton1, false, 0)
			frames(10)
			local deadline = os.clock() + 3
			while scroller:GetScrollVelocity().Magnitude > 1 and os.clock() < deadline do
				frames(1)
			end
			if (scroller.CanvasPosition - before).Magnitude >= 0.5 then
				return true
			end
		end
	else
		local wheel = if math.abs(deltaY) >= math.abs(deltaX) then -math.sign(deltaY) else -math.sign(deltaX)
		input():SendPointerAction(middle, { Wheel = wheel })
		frames(4)
	end
	return (scroller.CanvasPosition - before).Magnitude >= 0.5
end

local function scrollers(): { ScrollingFrame }
	local found: { { scroller: ScrollingFrame, area: number } } = {}
	each(function(object)
		if not object:IsA("ScrollingFrame") or not object.ScrollingEnabled then
			return
		end
		local spare = object.AbsoluteCanvasSize - object.AbsoluteWindowSize
		if spare.X < 1 and spare.Y < 1 then
			return
		end
		local window = shownRect(object, false)
		if window ~= nil then
			table.insert(found, { scroller = object, area = window.width * window.height })
		end
	end)
	table.sort(
		found,
		function(
			left: { scroller: ScrollingFrame, area: number },
			right: { scroller: ScrollingFrame, area: number }
		): boolean
			return left.area > right.area
		end
	)
	local ordered: { ScrollingFrame } = {}
	for _, entry in found do
		table.insert(ordered, entry.scroller)
	end
	return ordered
end

local function sweep(scroller: ScrollingFrame, direction: number, mode: string, wide: Query): boolean
	local vertical = scroller.AbsoluteCanvasSize.Y - scroller.AbsoluteWindowSize.Y >= 1
	local wheelMode = mode
	for _ = 1, 80 do
		local window = shownRect(scroller, false)
		if window == nil then
			return false
		end
		local stride = direction * (if vertical then window.height else window.width) * 0.8
		local moved = nudge(scroller, window, if vertical then 0 else stride, if vertical then stride else 0, wheelMode)
		if resolve(wide) ~= nil then
			return true
		end
		if not moved then
			if wheelMode == "touch" then
				return false
			end
			wheelMode = "touch"
		end
	end
	return false
end

local function seek(query: Query, mode: string): boolean
	local wide = table.clone(query)
	wide.clipped = true
	if resolve(wide) ~= nil then
		return true
	end
	for _, scroller in scrollers() do
		if sweep(scroller, 1, mode, wide) or sweep(scroller, -1, mode, wide) then
			return true
		end
	end
	return false
end

return {
	anchors = anchors,
	center = center,
	click = click,
	each = each,
	key = key,
	keyCode = keyCode,
	nudge = nudge,
	press = press,
	queryOf = queryOf,
	reachable = reachable,
	resolve = resolve,
	revealedState = revealedState,
	search = search,
	seek = seek,
	selectedInfo = selectedInfo,
}
