--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local styleProperties = require("./lib/style_properties")
local Facet = require("../src")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local SharedTypes = require("../src/ui/types")
local modelModule = require("../examples/virtual_monitors/model")
local screens = require("../examples/virtual_monitors/screens")
local engineModule = require("./lib/native_engine")
local function withModel(body)
	local root = Compose.createRootOwner(function()
		local model = modelModule.new(Compose)
		Compose.cleanup(model.dispose)
		body(model)
	end)
	root.dispose()
end
local find = Nodes.find
local function rule(sheet: StyleSheet, selector: string)
	for _, node in sheet:GetChildren() do
		if node:IsA("StyleRule") and table.find(string.split(node.Selector, ", "), selector) ~= nil then
			return styleProperties(node)
		end
	end
	error("No rule: " .. selector)
end
local function engage(card: Instance?): Frame
	local frame = Nodes.as(card, "Frame")
	Nodes.fire(frame.MouseEnter)
	return frame
end
local function saveCard(source: Instance?)
	local card = engage(source)
	Nodes.fire(Nodes.as(find(card, "Primary"), "TextButton").Activated)
	Nodes.fire(card.MouseLeave)
end
local function rate(node: ScreenGui, value: number, engine: engineModule.Engine)
	local types = engine.types
	local control = Nodes.as(find(node, "Stars"), "TextButton")
	engine.environment.poke(control, "AbsolutePosition", types.Vector2.new(0, 0))
	engine.environment.poke(control, "AbsoluteSize", types.Vector2.new(220, 44))
	Nodes.fire(control.Activated, { Position = types.Vector3.new((value - 0.5) * 44, 20, 0) })
end
type World = {
	model: typeof(modelModule.new(Compose)),
	runtime: ComposeRuntime,
	engine: engineModule.Engine,
	target: ScreenGui,
	gui: GuiService,
	input: UserInputService,
	types: typeof(engineModule.types),
	views: typeof(screens.create(Facet, error("type only"), error("type only"))),
	stops: { [string]: () -> () },
	mounted: { [string]: Frame },
	Discover: Frame,
	Avatar: Frame,
	Chat: Frame,
	Flap: Frame,
}
type ScreenOptions = { read smokeSize: { number }?, read [string]: unknown }
local function withScreens(body: (World) -> (), options: ScreenOptions?)
	local engine = engineModule.new()
	local hapticCapture = engine.environment.onCreate(function(effect)
		if effect:IsA("HapticEffect") then
			for _, method in { "Play", "Stop" } do
				engine.environment.fakeOn(effect, method, function() end)
			end
		end
	end)
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local target = engine.new("ScreenGui")
	local gui, input = engine.new("GuiService"), engine.new("UserInputService")
	local size = if options then options.smokeSize else nil
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)
	engine.environment.fakeOn(input, "IsKeyDown", function()
		return false
	end)
	local lifetime = Compose.createRootOwner(function()
		Compose.cleanup(function()
			hapticCapture:Disconnect()
		end)
		local model = modelModule.new(Compose)
		Compose.cleanup(model.dispose)
		local services: SharedTypes.Services = { GuiService = gui, UserInputService = input }
		local config: modelModule.Actions = {
			model = model,
			types = engine.types,
			services = services,
			motionLevel = "none",
		}
		if size then
			local workspace, camera = engine.new("Workspace"), engine.new("Camera")
			engine.environment.poke(camera, "ViewportSize", engine.types.Vector2.new(size[1], size[2]))
			workspace.CurrentCamera = camera
			services.Workspace = workspace
		end
		Nodes.merge(config, options)
		local views = screens.create(Facet, runtime, config)
		local stops: { [string]: () -> () } = {}
		local mounted: { [string]: Frame } = {}
		for _, name in screens.APPS do
			local stop, node = Nodes.mount(runtime, views[name], target, "Frame")
			mounted[name] = node
			stops[name] = stop
		end
		body({
			model = model,
			runtime = runtime,
			engine = engine,
			target = target,
			gui = gui,
			input = input,
			types = engine.types,
			views = views,
			stops = stops,
			mounted = mounted,
			Discover = mounted.Discover,
			Avatar = mounted.Avatar,
			Chat = mounted.Chat,
			Flap = mounted.Flap,
		})
	end, runtime.reactor)
	lifetime.dispose()
	Verify.expect(#target:GetChildren()):toBe(0)
	runtime:dispose()
end

return {
	withModel = withModel,
	find = find,
	rule = rule,
	engage = engage,
	saveCard = saveCard,
	rate = rate,
	withScreens = withScreens,
}
