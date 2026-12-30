--!strict
local Nodes = require("./lib/nodes")
local ThemeTypes = require("../src/ui/theme_types")
local FixtureBridge = require("@verify/src/roblox/fixture-bridge")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local SharedTypes = require("../src/ui/control_types")
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local context = require("../src/ui/context")
local register = require("./lib/control_families").inputs
local Facet = require("../src")
local function fixtureTheme(definition: ThemeTypes.ThemeDefinition): ThemeTypes.ThemePackage
	local package = Nodes.invoke(Facet.themes.define, definition)
	return assert(package)
end
local engineLib = require("./lib/native_engine")
local function world(
	build: (SharedTypes.Controls, engineLib.Engine, Compose.Runtime) -> Instance,
	configure: ((engineLib.Engine, FixtureBridge.Bridge) -> SharedTypes.Config)?
)
	local engine, fixture = engineLib.new()
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local UI = require("./lib/control_families").blank()
	local options: SharedTypes.Config = if configure then configure(engine, fixture) else {}
	options.types = engine.types
	local ctx = context(Compose, runtime, options)
	register(ctx, UI)
	local screen = engine.new("ScreenGui")
	screen.Parent = engine.new("DataModel")
	local stop, node = Nodes.mount(runtime, function()
		return build(UI, engine, runtime)
	end, screen, "GuiObject")
	return node, stop, engine, runtime, ctx
end
local find = Nodes.find
local function enabledAction(root: Instance, name: string): InputAction?
	local found: InputAction? = nil
	for _, child in root:GetChildren() do
		if child:IsA("InputContext") and child.Enabled then
			local action = child:FindFirstChild(name)
			if action and action:IsA("InputAction") then
				found = action
				break
			end
		end
	end
	return found
end
local function actionContext(action: InputAction): InputContext
	local parent = assert(action.Parent)
	assert(parent:IsA("InputContext"))
	return parent
end

return {
	fixtureTheme = fixtureTheme,
	world = world,
	find = find,
	enabledAction = enabledAction,
	actionContext = actionContext,
}
