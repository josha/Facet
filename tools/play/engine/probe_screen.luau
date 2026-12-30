--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local selectionFaults = { invalid = 0 }
game:GetService("LogService").MessageOut:Connect(function(message: string)
	if string.find(message, "SelectedObject", 1, true) and string.find(message, "invalid GuiObject", 1, true) then
		selectionFaults.invalid += 1
	end
end)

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

export type Request = { command: string, [string]: unknown }

type Stash = { pieces: { string }, bytes: number, automatic: boolean? }

local FRAME_NAME = "QAProbeFrame"
local SAFE_NAME = "QAProbeSafeArea"
local TOPBAR_NAME = "QAProbeTopbarArea"
local EXCLUDED: { [string]: boolean } = {
	[FRAME_NAME] = true,
	[SAFE_NAME] = true,
	[TOPBAR_NAME] = true,
	TouchGui = true,
	Freecam = true,
	Chat = true,
	BubbleChat = true,
}
local CHUNK = 48000
local DIRECTIONS: { [string]: Enum.KeyCode } = {
	up = Enum.KeyCode.Up,
	down = Enum.KeyCode.Down,
	left = Enum.KeyCode.Left,
	right = Enum.KeyCode.Right,
}
local ORDER = { "down", "right", "up", "left" }

local state: {
	input: VirtualInput?,
	frame: ScreenGui?,
	safe: ScreenGui?,
	topbar: ScreenGui?,
	stashes: { [string]: Stash },
	serial: number,
} =
	{
		input = nil,
		frame = nil,
		safe = nil,
		topbar = nil,
		stashes = {},
		serial = 0,
	}

local function frames(count: number)
	for _ = 1, count do
		RunService.Heartbeat:Wait()
	end
end

local function playerGui(): PlayerGui
	local player: Player? = Players.LocalPlayer
	assert(player, "the probe needs a local player")
	return player:WaitForChild("PlayerGui", 10) :: PlayerGui
end

local function overlay(name: string, insets: Enum.ScreenInsets): ScreenGui
	local gui = playerGui()
	local existing = gui:FindFirstChild(name)
	if existing ~= nil and existing:IsA("ScreenGui") then
		return existing
	end
	local created = Instance.new("ScreenGui")
	created.Name = name
	created.ResetOnSpawn = false
	created.ScreenInsets = insets
	created.DisplayOrder = -1000
	created.Parent = gui
	return created
end

local function frame(): ScreenGui
	local current = state.frame
	if current == nil or current.Parent == nil then
		local created = overlay(FRAME_NAME, Enum.ScreenInsets.None)
		created.IgnoreGuiInset = true
		state.frame = created
		return created
	end
	return current :: ScreenGui
end

local function safeArea(): ScreenGui
	local current = state.safe
	if current == nil or current.Parent == nil then
		current = overlay(SAFE_NAME, Enum.ScreenInsets.CoreUISafeInsets)
		state.safe = current
	end
	return current :: ScreenGui
end

local function topbarArea(): ScreenGui
	local current = state.topbar
	if current == nil or current.Parent == nil then
		current = overlay(TOPBAR_NAME, Enum.ScreenInsets.TopbarSafeInsets)
		state.topbar = current
	end
	return current :: ScreenGui
end

local function input(): VirtualInput
	local current = state.input
	if current == nil then
		local created: Object? = UserInputService:CreateVirtualInput()
		assert(created, "virtual input is not available")
		current = created :: VirtualInput
		state.input = current
	end
	return current :: VirtualInput
end

local function origin(): Vector2
	return frame().AbsolutePosition
end

local function screenRect(): Rect
	local root = frame()
	return { x = 0, y = 0, width = root.AbsoluteSize.X, height = root.AbsoluteSize.Y }
end

local function rectOf(object: GuiBase2d): Rect
	local base = origin()
	return {
		x = object.AbsolutePosition.X - base.X,
		y = object.AbsolutePosition.Y - base.Y,
		width = object.AbsoluteSize.X,
		height = object.AbsoluteSize.Y,
	}
end

local function intersect(left: Rect, right: Rect): Rect
	local x1 = math.max(left.x, right.x)
	local y1 = math.max(left.y, right.y)
	local x2 = math.min(left.x + left.width, right.x + right.width)
	local y2 = math.min(left.y + left.height, right.y + right.height)
	return { x = x1, y = y1, width = math.max(0, x2 - x1), height = math.max(0, y2 - y1) }
end

local function roots(): { LayerCollector }
	local found: { LayerCollector } = {}
	local gui = playerGui()
	for _, child in gui:GetDescendants() do
		if
			child:IsA("LayerCollector")
			and not EXCLUDED[child.Name]
			and child:FindFirstAncestorWhichIsA("LayerCollector") == nil
		then
			table.insert(found, child)
		end
	end
	return found
end

local function shownRect(object: GuiObject, anywhere: boolean): Rect?
	local rect = rectOf(object)
	local cursor: Instance? = object
	local rooted = false
	while cursor ~= nil do
		if cursor:IsA("GuiObject") then
			if not cursor.Visible then
				return nil
			end
			if cursor ~= object and not anywhere then
				if cursor:IsA("ScrollingFrame") then
					local window = rectOf(cursor)
					window.width = cursor.AbsoluteWindowSize.X
					window.height = cursor.AbsoluteWindowSize.Y
					rect = intersect(rect, window)
				elseif cursor.ClipsDescendants or cursor:IsA("CanvasGroup") then
					rect = intersect(rect, rectOf(cursor))
				end
			end
			if cursor:IsA("CanvasGroup") and cursor.GroupTransparency >= 0.98 then
				return nil
			end
		elseif cursor:IsA("LayerCollector") then
			if not cursor.Enabled then
				return nil
			end
			rooted = true
			break
		end
		cursor = cursor.Parent
	end
	if not rooted then
		return nil
	end
	if not anywhere then
		rect = intersect(rect, screenRect())
	end
	if rect.width < 2 or rect.height < 2 then
		return nil
	end
	return rect
end

local function ownText(object: Instance): string?
	if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
		if object.TextTransparency >= 0.98 then
			return nil
		end
		local content = if object:IsA("TextBox") and object.ContentText == ""
			then object.PlaceholderText
			else object.ContentText
		if not object:IsA("TextBox") and object.MaxVisibleGraphemes >= 0 then
			local limit = object.MaxVisibleGraphemes
			local count = 0
			local cut = #content
			for position in utf8.graphemes(content) do
				if count >= limit then
					cut = position - 1
					break
				end
				count += 1
			end
			content = string.sub(content, 1, cut)
		end
		if content ~= "" then
			return content
		end
	end
	return nil
end

local function label(object: GuiObject): string
	local pieces: { string } = {}
	local own = ownText(object)
	if own ~= nil then
		table.insert(pieces, own)
	end
	if object:IsA("GuiButton") or object.Selectable then
		local function visit(parent: Instance, depth: number)
			if depth > 6 then
				return
			end
			for _, child in parent:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					local text = ownText(child)
					if text ~= nil then
						table.insert(pieces, text)
					end
					if not child:IsA("GuiButton") then
						visit(child, depth + 1)
					end
				end
			end
		end
		visit(object, 1)
	end
	if #pieces == 0 then
		for _, name in { "AccessibleLabel", "label", "FacetLabel" } do
			local value = object:GetAttribute(name)
			if type(value) == "string" and value ~= "" then
				return value
			end
		end
	end
	return table.concat(pieces, " ")
end

local function normalize(value: string): string
	return string.lower((string.gsub(value, "%s+", " ")))
end

local function textMatches(text: string, query: Query): boolean
	local normal = normalize(text)
	if query.exact ~= nil and normal ~= normalize(query.exact :: string) then
		return false
	end
	if query.text ~= nil and string.find(normal, normalize(query.text :: string), 1, true) == nil then
		return false
	end
	if query.pattern ~= nil and string.find(normal, query.pattern :: string) == nil then
		return false
	end
	return true
end

local function roleMatches(object: GuiObject, role: string?): boolean
	if role == nil or role == "any" then
		return true
	elseif role == "button" then
		return object:IsA("GuiButton")
	elseif role == "input" then
		return object:IsA("TextBox")
	elseif role == "text" then
		return ownText(object) ~= nil
	elseif role == "selectable" then
		return object.Selectable
	end
	return false
end

local function describe(object: GuiObject, rect: Rect): Info
	return {
		path = object:GetFullName(),
		class = object.ClassName,
		label = label(object),
		rect = rect,
		selectable = object.Selectable,
		interactable = object.Interactable,
		button = object:IsA("GuiButton"),
		score = nil,
	}
end

local function depthOf(object: Instance): number
	local depth = 0
	local cursor = object.Parent
	while cursor ~= nil do
		depth += 1
		cursor = cursor.Parent
	end
	return depth
end

local function treeDistance(left: Instance, right: Instance): number
	local seen: { [Instance]: number } = {}
	local steps = 0
	local cursor: Instance? = left
	while cursor ~= nil do
		seen[cursor] = steps
		steps += 1
		cursor = cursor.Parent
	end
	steps = 0
	cursor = right
	while cursor ~= nil do
		local found = seen[cursor]
		if found ~= nil then
			return found + steps
		end
		steps += 1
		cursor = cursor.Parent
	end
	return math.huge
end

return {
	CHUNK = CHUNK,
	DIRECTIONS = DIRECTIONS,
	EXCLUDED = EXCLUDED,
	ORDER = ORDER,
	depthOf = depthOf,
	describe = describe,
	frame = frame,
	frames = frames,
	input = input,
	label = label,
	normalize = normalize,
	origin = origin,
	ownText = ownText,
	playerGui = playerGui,
	rectOf = rectOf,
	roleMatches = roleMatches,
	roots = roots,
	safeArea = safeArea,
	screenRect = screenRect,
	selectionFaults = selectionFaults,
	shownRect = shownRect,
	state = state,
	textMatches = textMatches,
	topbarArea = topbarArea,
	treeDistance = treeDistance,
}
