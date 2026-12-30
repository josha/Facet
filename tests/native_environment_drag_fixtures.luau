--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local pointerInput = require("./lib/pointer_input")
local world = require("./native_environment_fixtures").world
local owned = require("./native_environment_fixtures").owned
type World = typeof(world())
local function stage()
	local w = world()
	local screen = w.engine.new("ScreenGui")
	local function box(name: string, y: number)
		local node = w.engine.new("TextButton")
		node.Name, node.Selectable, node.Parent = name, true, screen
		w.engine.environment.poke(
			FixtureRoblox.assertInstance(node),
			"AbsolutePosition",
			w.engine.types.Vector2.new(0, y)
		)
		w.engine.environment.poke(
			FixtureRoblox.assertInstance(node),
			"AbsoluteSize",
			w.engine.types.Vector2.new(100, 40)
		)
		return node
	end
	local card, open, closed =
		Nodes.as(box("Card", 0), "TextButton"),
		Nodes.as(box("Open", 100), "TextButton"),
		Nodes.as(box("Closed", 200), "TextButton")
	local log = {}
	local stop = owned(w.runtime, function()
		w.UI.draggable(card, { payload = "sponsor", armOnTap = true })
		w.UI.dropTarget(open, {
			onDrop = function(payload, info)
				table.insert(log, `drop {payload} {info.target.Name} {info.mode}`)
			end,
			onEnter = function(payload)
				table.insert(log, `enter {payload}`)
			end,
			onLeave = function(payload)
				table.insert(log, `leave {payload}`)
			end,
		})
		w.UI.dropTarget(closed, {
			accepts = function()
				return false, "FULL"
			end,
			onDrop = function()
				table.insert(log, "dropped on a full slot")
			end,
			onReject = function(payload, reason)
				table.insert(log, `reject {payload} {reason}`)
			end,
		})
	end)
	return w, screen, card, open, closed, log, stop
end
local function pointer(w: World, kind: string, y: number, held: boolean?): InputObject
	if kind == "MouseMovement" then
		return Nodes.service({
			UserInputType = assert(w.Enum.UserInputType:FromName(kind)),
			UserInputState = w.Enum.UserInputState.End,
			Position = w.engine.types.Vector3.new(50, y, 0),
		}, "InputObject")
	end
	return pointerInput.object(w.engine, {
		UserInputType = assert(w.Enum.UserInputType:FromName(kind)),
		UserInputState = if held then w.Enum.UserInputState.Begin else w.Enum.UserInputState.End,
		Position = w.engine.types.Vector3.new(50, y, 0),
	})
end
local function press(screen: ScreenGui, name: string): boolean
	for _, node in screen:GetDescendants() do
		if node:IsA("InputContext") and node.Name == "Facet" .. name and node.Enabled then
			Nodes.fire(Nodes.as(node:FindFirstChild(name), "InputAction").Pressed)
			return true
		end
	end
	return false
end

return {
	stage = stage,
	pointer = pointer,
	press = press,
}
