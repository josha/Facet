--!strict
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Collect = require("@verify/src/roblox/ui-audit-collect")
local racingDrive = require("./racing_drive")
local Screen = require("./probe_screen")
local Targets = require("./probe_targets")
local Requests = require("./probe_requests")
type Rect = Screen.Rect
type Info = Screen.Info

local selectionFaults = Screen.selectionFaults
local CHUNK = Screen.CHUNK
local DIRECTIONS = Screen.DIRECTIONS
local frames = Screen.frames
local playerGui = Screen.playerGui
local frame = Screen.frame
local safeArea = Screen.safeArea
local topbarArea = Screen.topbarArea
local roots = Screen.roots
local queryOf = Targets.queryOf
local key = Targets.key
local selectedInfo = Targets.selectedInfo
local targetOf = Requests.targetOf
local same = Requests.same
local gamepadPath = Requests.gamepadPath
local stash = Requests.stash
local stringField = Requests.stringField
local numberField = Requests.numberField
local handlers = Requests.handlers

handlers.selected = function()
	return { selected = selectedInfo() }
end

handlers.autoselect = function()
	if GuiService.SelectedObject == nil then
		GuiService:Select(playerGui())
		frames(2)
	end
	return { selected = selectedInfo() }
end

handlers.deselect = function()
	GuiService.SelectedObject = nil
	frames(2)
	return { selected = selectedInfo() }
end

handlers.navigate = function(request)
	key(DIRECTIONS[stringField(request, "direction")])
	return { selected = selectedInfo() }
end

local function activateSelected(): { activated: boolean, selected: Info? }
	local before = selectedInfo()
	local selected = GuiService.SelectedObject
	if selected == nil or not selected:IsA("GuiButton") then
		return { activated = false, selected = before }
	end
	local fired = false
	local connection = selected.Activated:Connect(function()
		fired = true
	end)
	key(Enum.KeyCode.Return)
	for _ = 1, 20 do
		if fired or selected.Parent == nil then
			break
		end
		frames(1)
	end
	connection:Disconnect()
	return { activated = fired, selected = before }
end

handlers.activate = function()
	return activateSelected()
end

handlers.path = function(request)
	return gamepadPath(queryOf(request.query), numberField(request, "limit", 80))
end

handlers.matches = function(request)
	local selected = GuiService.SelectedObject
	local target = targetOf(queryOf(request.query))
	return { matches = selected ~= nil and target ~= nil and same(selected, target), selected = selectedInfo() }
end

handlers.racingDrive = function()
	return racingDrive()
end

handlers.racingState = function()
	local player = Players.LocalPlayer
	assert(player)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return {
		racing = player:GetAttribute("Racing") == true,
		x = if root and root:IsA("BasePart") then root.Position.X else 0,
		z = if root and root:IsA("BasePart") then root.Position.Z else 0,
		invalidSelections = selectionFaults.invalid,
	}
end

handlers.dump = function(request)
	local inputList: { string } = {}
	local raw = request.input
	if type(raw) == "table" then
		for _, item in raw :: { unknown } do
			if type(item) == "string" then
				table.insert(inputList, item)
			end
		end
	end
	local rootList: { unknown } = {}
	for _, root in roots() do
		table.insert(rootList, root)
	end
	local dump = Collect.collect({
		game = game,
		roots = rootList,
		device = if type(request.device) == "string" then request.device :: string else nil,
		scale = 1,
		input = inputList,
		safeAreaRoot = safeArea(),
		topbarSafeAreaRoot = topbarArea(),
		failureAttributes = { "FacetError" },
	})
	local viewport = frame()
	local offset = viewport.AbsolutePosition + Vector2.new(dump.screen.guiInset.left, dump.screen.guiInset.top)
	local shifted: { [unknown]: boolean } = {}
	local function translate(rect: Rect?)
		if rect ~= nil and not shifted[rect] then
			shifted[rect] = true
			rect.x -= offset.X
			rect.y -= offset.Y
		end
	end
	for _, root in dump.roots do
		if not root.world then
			translate(root.rect)
		end
	end
	for _, element in dump.elements do
		local root = dump.roots[element.root]
		if root ~= nil and not root.world then
			translate(element.rect)
			translate(element.clip)
			translate(element.scrollClip)
		end
	end
	translate(dump.screen.safeArea)
	translate(dump.screen.topbarSafeArea)
	dump.screen.width = viewport.AbsoluteSize.X
	dump.screen.height = viewport.AbsoluteSize.Y
	local safe = dump.screen.safeArea
	if safe ~= nil then
		dump.screen.guiInset = {
			left = safe.x,
			top = safe.y,
			right = dump.screen.width - safe.x - safe.width,
			bottom = dump.screen.height - safe.y - safe.height,
		}
	end
	local text = HttpService:JSONEncode(dump)
	return if request.inline == true and #text <= CHUNK then text else stash(text, request.inline == true)
end

return { activateSelected = activateSelected }
