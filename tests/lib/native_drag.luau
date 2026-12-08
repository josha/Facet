--!strict
local VerifyRoblox = require("@verify/src/roblox")
local actions = require("./actions")
local active: any = nil
local pointerRoot: Instance? = nil
local api = {}

local function stateful(value: any): boolean
	local ok, object = pcall(function(): boolean
		return value:IsA("InputObject")
	end)
	return ok and object and value.UserInputState ~= nil
end

local function named(value: any, name: string): boolean
	return tostring(value) == name
end

function api.pointer(root: Instance?)
	pointerRoot = root
end

function api.press(node: any, value: any)
	node.InputBegan:Fire(value)
	local isA: ((any, string) -> boolean)? = node.IsA
	if isA == nil or isA(node, "UserInputService") or value.Position == nil then
		return
	end
	local at: any = node
	local detector: any
	while at and not detector and not at:IsA("LayerCollector") do
		detector = at:FindFirstChildWhichIsA("UIDragDetector") or at:FindFirstChild("FacetCollectionDrag", true)
		at = at.Parent
	end
	if detector and detector.Enabled then
		active = { detector = detector, press = value }
		local V2 = require("./native_engine").types.Vector2
		detector.DragStart:Fire(V2.new(value.Position.X, value.Position.Y))
	end
end

function api.move(_input: any, value: any)
	local V2 = require("./native_engine").types.Vector2
	local mouse = named(value.UserInputType, "Enum.UserInputType.MouseMovement")
	if mouse and pointerRoot and value.Position then
		local action = actions.find(pointerRoot, "FacetPointer", "MousePosition")
		if action then
			action:Fire(V2.new(value.Position.X, value.Position.Y))
		end
	end
	if active and active.detector.Parent and value.Position and (value == active.press or mouse) then
		active.detector.DragContinue:Fire(V2.new(value.Position.X, value.Position.Y))
	end
end

local function release(value: any)
	if
		stateful(value)
		and not named(value.UserInputState, "Enum.UserInputState.End")
		and not named(value.UserInputState, "Enum.UserInputState.Cancel")
	then
		value.UserInputState = require("./native_engine").types.Enum.UserInputState.End
	end
end

function api.finish(_input: any, value: any)
	local drag = active
	if drag and value ~= drag.press and named(value.UserInputType, "Enum.UserInputType.Touch") then
		release(value)
		return
	end
	active = nil
	if named(value.UserInputState, "Enum.UserInputState.Cancel") then
		return
	end
	if drag and drag.detector.Parent then
		local position = value.Position or drag.press.Position
		local V2 = require("./native_engine").types.Vector2
		drag.detector.DragEnd:Fire(V2.new(position.X, position.Y))
	end
	release(value)
end

function api.measure(node: any, environment: VerifyRoblox.Environment)
	local size = if node:IsA("ScrollingFrame") then node.AbsoluteWindowSize else node.AbsoluteSize
	local position = node.AbsolutePosition
	local parent = node.Parent
	while parent and not parent:IsA("LayerCollector") do
		if parent:IsA("GuiObject") then
			environment.poke(parent, "AbsolutePosition", position)
			environment.poke(parent, "AbsoluteSize", size)
			if parent:IsA("ScrollingFrame") then
				environment.poke(parent, "AbsoluteWindowSize", size)
			end
		end
		parent = parent.Parent
	end
end

return api
