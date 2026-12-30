--!strict
local Nodes = require("./lib/nodes")
local Shared = require("../src/ui/types")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
type WorldOptions = Shared.Config & { runService: RunService? }
local function world(build: (FacetControls, engineLib.Engine, Compose.Runtime) -> Instance, options: WorldOptions?)
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local gui, input = engine.new("GuiService"), engine.new("UserInputService")
	local config: Shared.Config = if options then options else {}
	config.types = engine.types
	config.services =
		{ GuiService = gui, UserInputService = input, RunService = if options then options.runService else nil }
	config.guiService = gui
	local UI = Facet.controls(runtime, config)
	local screen = engine.new("ScreenGui")
	local stop, node = Nodes.mount(runtime, function()
		return build(UI, engine, runtime)
	end, screen, "GuiObject")
	return {
		node = node,
		stop = stop,
		engine = engine,
		runtime = runtime,
		gui = gui,
		input = input,
		screen = screen,
		E = engine.types.Enum,
	}
end
local function find(root: Instance, path: string): Instance?
	local at: Instance? = root
	for name in string.gmatch(path, "[^/]+") do
		if at == nil then
			return nil
		end
		local found: Instance? = nil
		for _, child in at:GetChildren() do
			if child.Name == name then
				found = child
				break
			end
		end
		at = found
	end
	return at
end
local deep = Nodes.find
local function refused(build: (FacetControls) -> Instance): string?
	local ok, err = pcall(function()
		local w = world(function(UI: FacetControls)
			return build(UI)
		end)
		w.stop()
	end)
	return if ok then nil else tostring(err)
end
local function selectable(root: GuiObject): { string }
	local out: { string } = {}
	local function visit(node: Instance)
		if node:IsA("GuiObject") and node.Selectable == true and node.Visible ~= false then
			table.insert(out, node.Name)
		end
		for _, child in node:GetChildren() do
			visit(child)
		end
	end
	visit(root)
	return out
end

return {
	world = world,
	find = find,
	deep = deep,
	refused = refused,
	selectable = selectable,
}
