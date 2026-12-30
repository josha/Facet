--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local Compose = require("../src/vendor/compose/src/core")
local function setup(build: (FacetControls, RobloxHost) -> Compose.Node, options: Nodes.Fields?)
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	local input = engine.new("UserInputService")
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)
	engine.environment.fakeOn(input, "IsKeyDown", function()
		return false
	end)
	local parent = engine.new("Folder")
	local config: ControlOptions = {
		types = engine.types,
		guiService = gui,
		inputParent = parent,
		motionLevel = "none",
		services = { GuiService = gui, UserInputService = input },
	}
	Nodes.merge(config, options)
	local UI = Facet.controls(runtime, config)
	local Host = Facet.host(runtime)
	local stop, screen = Nodes.mount(runtime, function()
		return Host.ScreenGui {
			build(UI, Host),
		}
	end, parent, "ScreenGui")
	local world = { engine = engine, gui = gui, input = input, screen = screen, parent = parent, UI = UI }
	function world.find(name: string, root: Instance?): Instance?
		return Nodes.find(root or screen, name)
	end
	function world.press(key: string)
		Nodes.fire(input.InputBegan, {
			KeyCode = assert(engine.types.Enum.KeyCode:FromName(key)),
			UserInputType = engine.types.Enum.UserInputType.Gamepad1,
		}, true)
		Nodes.fire(input.InputEnded, {
			KeyCode = assert(engine.types.Enum.KeyCode:FromName(key)),
			UserInputType = engine.types.Enum.UserInputType.Gamepad1,
		}, true)
	end
	function world.stick(x: number, y: number, key: string?)
		Nodes.fire(input.InputChanged, {
			KeyCode = assert(engine.types.Enum.KeyCode:FromName(key or "Thumbstick1")),
			UserInputType = engine.types.Enum.UserInputType.Gamepad1,
			Position = engine.types.Vector3.new(x, y, 0),
		}, true)
	end
	function world.stickEnded()
		Nodes.fire(input.InputEnded, {
			KeyCode = engine.types.Enum.KeyCode.Thumbstick1,
			UserInputType = engine.types.Enum.UserInputType.Gamepad1,
			Position = engine.types.Vector3.new(0, 0, 0),
		}, true)
	end
	function world.action(name: string)
		for _, node in parent:GetDescendants() do
			if node:IsA("InputContext") and node.Name == "Facet" .. name and node.Enabled then
				Nodes.fire(Nodes.as(node:FindFirstChild(name), "InputAction").Pressed)
				return true
			end
		end
		return false
	end
	function world.stop()
		stop()
		runtime:dispose()
	end
	return world
end
local function selectableInside(root: GuiObject): { string }
	local found = {}
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") and node.Selectable then
			table.insert(found, node.Name)
		end
	end
	return found
end

return {
	setup = setup,
	selectableInside = selectableInside,
}
