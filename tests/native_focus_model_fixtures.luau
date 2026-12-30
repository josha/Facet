--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Roblox = require("@verify/src/roblox")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local Compose: ComposeModule = Facet.Compose
local function setup(
	build: (Facet.Controls, RobloxHost) -> Facet.Child,
	options: Facet.ControlOptions?,
	withoutInputParent: boolean?
)
	local engine = engineLib.new()
	local clock = 0
	engine.clock = function(): number
		return clock
	end
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	local input = engine.new("UserInputService")
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)
	engine.environment.fakeOn(input, "IsKeyDown", function()
		return false
	end)
	engine.environment.poke(input, "KeyboardEnabled", true)
	local parent = engine.new("Folder")
	local config: ControlOptions = {
		types = engine.types,
		guiService = gui,
		inputParent = parent,
		services = { GuiService = gui, UserInputService = input },
	}
	Nodes.merge(config, options)
	if withoutInputParent then
		config.inputParent = nil
	end
	local UI = Facet.controls(runtime, config)
	local Host = Facet.host(runtime)
	local stop, screen = Nodes.mount(runtime, function()
		return Host.ScreenGui { build(UI, Host) }
	end, parent, "ScreenGui")
	local world = { engine = engine, runtime = runtime, gui = gui, input = input, screen = screen, parent = parent }
	function world.find(name: string, root: Instance?): Instance?
		return Nodes.find(root or screen, name)
	end
	function world.wait(seconds: number)
		clock += seconds
	end
	function world.tab(shift: boolean?)
		local E = engine.types.Enum
		local event = {
			KeyCode = E.KeyCode.Tab,
			UserInputType = E.UserInputType.Keyboard,
			IsModifierKeyDown = function(_: unknown, modifier: Enum.ModifierKey): boolean
				return shift == true and modifier == E.ModifierKey.Shift
			end,
		}
		Nodes.fire(input.InputBegan, event, false)
		Nodes.fire(input.InputEnded, event, false)
	end
	function world.stick(x: number, y: number)
		Nodes.fire(
			Nodes.as(world.find("Enter", world.find("FacetEntry", parent)), "InputAction").StateChanged,
			engine.types.Vector2.new(x, y)
		)
	end
	function world.press(key: Enum.KeyCode): { string }
		local contexts = {}
		local function walk(at: Instance)
			for _, child in at:GetChildren() do
				if child:IsA("InputContext") then
					table.insert(contexts, child)
				else
					walk(child)
				end
			end
		end
		walk(parent)
		table.sort(contexts, function(a: InputContext, b: InputContext): boolean
			return a.Priority > b.Priority
		end)
		local hits: { InputAction } = {}
		for _, context in contexts do
			if context.Enabled then
				local took = false
				for _, action in context:GetChildren() do
					if action:IsA("InputAction") and action.Enabled then
						for _, binding in action:GetChildren() do
							if binding:IsA("InputBinding") and binding.KeyCode == key then
								table.insert(hits, action)
								took = true
								break
							end
						end
					end
				end
				if took and context.Sink then
					break
				end
			end
		end
		local names = {}
		for _, action in hits do
			local owner = action.Parent
			table.insert(names, if owner then owner.Name else action.Name)
			engine.environment.fire(Roblox.assertInstance(action), "Pressed")
		end
		for _, action in hits do
			engine.environment.fire(Roblox.assertInstance(action), "Released")
		end
		return names
	end
	function world.selected(): string
		return if gui.SelectedObject then gui.SelectedObject.Name else "nil"
	end
	function world.activateKeys(): { string }
		local keys = {}
		local context = Nodes.as(world.find("FacetActivate", parent), "InputContext")
		if context and context.Enabled then
			for _, binding in Nodes.as(context:FindFirstChild("Activate"), "InputAction"):GetChildren() do
				table.insert(keys, Nodes.as(binding, "InputBinding").KeyCode.Name)
			end
		end
		table.sort(keys)
		return keys
	end
	function world.stop()
		stop()
		runtime:dispose()
	end
	return world
end

return {
	Compose = Compose,
	setup = setup,
}
