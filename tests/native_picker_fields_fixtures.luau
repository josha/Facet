--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local controls = require("../src/ui")
local engines = require("./lib/native_engine")
local expect = Verify.expect
local THREE = {
	{ value = "easy", label = "Easy" },
	{ value = "normal", label = "Normal" },
	{ value = "hard", label = "Hard" },
}
local find = Nodes.find
local function all(root: ScreenGui, name: string): { GuiObject }
	local out: { GuiObject } = {}
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") and node.Name == name then
			table.insert(out, node)
		end
	end
	return out
end
local function world(spec: Nodes.Fields, preferred: string?, tenFoot: boolean?)
	local engine = engines.new()
	local gui = engine.new("GuiService")
	if tenFoot then
		engine.environment.fakeOn(gui, "IsTenFootInterface", function()
			return true
		end)
	end
	local input = engine.new("UserInputService")
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)
	engine.environment.poke(
		input,
		"PreferredInput",
		assert(engine.types.Enum.PreferredInput:FromName(preferred or "KeyboardAndMouse"))
	)
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local UI = controls(Compose, runtime, {
		types = engine.types,
		services = { GuiService = gui, UserInputService = input },
	})
	local selected = Compose.cell("normal")
	local built: Facet.SinglePickerSpec<string> = { selected = selected, options = THREE }
	Nodes.merge(built, spec)
	local target = engine.new("Folder")
	local stop, screen = Nodes.mount(runtime, function()
		return Facet.host(runtime).ScreenGui({
			UI.Picker "P"(built),
		})
	end, target, "ScreenGui")
	return {
		engine = engine,
		gui = gui,
		input = input,
		runtime = runtime,
		screen = screen,
		selected = built.selected,
		E = engine.types.Enum,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end
type World = typeof(world(error("type only")))
local function open(w: World)
	Nodes.fire(Nodes.as(find(w.screen, "Trigger"), "TextButton").Activated)
end

return {
	expect = expect,
	THREE = THREE,
	find = find,
	all = all,
	world = world,
	open = open,
}
