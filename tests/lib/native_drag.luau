--!strict
local VerifyRoblox = require("@verify/src/roblox")
local actions = require("./actions")
local engineLib = require("./native_engine")
local nodes = require("./nodes")
export type Contact = InputObject | {
	UserInputType: Enum.UserInputType,
	UserInputState: Enum.UserInputState?,
	Position: Vector3 | Vector2,
}
local active: { detector: UIDragDetector, press: Contact }? = nil
local pointerRoot: Instance? = nil
local api = {}

local function named(value: unknown, name: string): boolean
	return tostring(value) == name
end

function api.pointer(root: Instance?)
	pointerRoot = root
end

function api.press(node: Instance, value: InputObject)
	if node:IsA("UserInputService") then
		nodes.fire(node.InputBegan, value)
		return
	end
	nodes.fire(nodes.as(node, "GuiObject").InputBegan, value)
	if value.Position == nil then
		return
	end
	local at: Instance? = node
	local detector: Instance? = nil
	while at and not detector and not at:IsA("LayerCollector") do
		detector = at:FindFirstChildWhichIsA("UIDragDetector") or at:FindFirstChild("FacetCollectionDrag", true)
		at = at.Parent
	end
	if detector and detector:IsA("UIDragDetector") and detector.Enabled then
		active = { detector = detector, press = value }
		local V2 = engineLib.types.Vector2
		nodes.fire(detector.DragStart, V2.new(value.Position.X, value.Position.Y))
	end
end

function api.move(_input: unknown, value: Contact)
	local V2 = engineLib.types.Vector2
	local mouse = named(value.UserInputType, "Enum.UserInputType.MouseMovement")
	if mouse and pointerRoot and value.Position then
		local action = actions.find(pointerRoot, "FacetPointer", "MousePosition")
		if action then
			action:Fire(V2.new(value.Position.X, value.Position.Y))
		end
	end
	local drag = active
	if drag and drag.detector.Parent and value.Position and (value == drag.press or mouse) then
		nodes.fire(drag.detector.DragContinue, V2.new(value.Position.X, value.Position.Y))
	end
end

local function release(value: Contact)
	if
		VerifyRoblox.isInstance(value)
		and value.UserInputState ~= nil
		and not named(value.UserInputState, "Enum.UserInputState.End")
		and not named(value.UserInputState, "Enum.UserInputState.Cancel")
	then
		value.UserInputState = engineLib.types.Enum.UserInputState.End
	end
end

function api.finish(_input: unknown, value: Contact)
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
		nodes.fire(drag.detector.DragEnd, engineLib.types.Vector2.new(position.X, position.Y))
	end
	release(value)
end

function api.measure(node: GuiObject, environment: engineLib.Environment)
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
