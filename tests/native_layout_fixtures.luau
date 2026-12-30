--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
type ComposeModule = typeof(require("../src/vendor/compose/src/core"))
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type FacetControls = Facet.Controls
type RobloxHost = Facet.Host
local ComposeTypes = require("../src/vendor/compose/src/core")
local engineLib = require("./lib/native_engine")
local Compose: ComposeModule = Facet.Compose
local function make(options: Nodes.Fields?, engineOptions: engineLib.Options?)
	local engine, fixture = engineLib.new(engineOptions)
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetGuiInset", function()
		return engine.types.Vector2.zero, engine.types.Vector2.zero
	end)
	local config: ControlOptions = { types = engine.types, guiService = gui, services = { GuiService = gui } }
	if engineOptions then
		config.services =
			{ GuiService = gui, RunService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService") }
	end
	Nodes.merge(config, options)
	return engine, runtime, Facet.controls(runtime, config), fixture
end
local function build(
	options: Nodes.Fields?,
	body: (FacetControls, RobloxHost) -> Instance,
	engineOptions: engineLib.Options?
): (GuiObject, engineLib.Engine, () -> (), ComposeRuntime)
	local engine, runtime, UI = make(options, engineOptions)
	local unmount, root = Nodes.mount(runtime, function()
		return body(UI, Facet.host(runtime))
	end, engine.new("ScreenGui"), "GuiObject")
	return root, engine, function()
		unmount()
		runtime:dispose()
	end, runtime
end
local function child(node: Instance, className: string)
	return node:FindFirstChildWhichIsA(className)
end
local function refusal(body: (FacetControls, RobloxHost) -> ComposeTypes.Node): string?
	local engine, runtime, UI = make()
	local ok, message = pcall(function()
		runtime.mount(function()
			return body(UI, Facet.host(runtime))
		end, engine.new("ScreenGui"))
	end)
	runtime:dispose()
	return if ok then nil else tostring(message)
end
local function painted(root: GuiObject): string
	local nodes: { TextLabel } = {}
	for _, node in root:GetChildren() do
		if node:IsA("GuiObject") then
			table.insert(nodes, Nodes.as(node, "TextLabel"))
		end
	end
	table.sort(nodes, function(a: TextLabel, b: TextLabel)
		return a.LayoutOrder < b.LayoutOrder
	end)
	local texts = {}
	for at, node in nodes do
		table.insert(
			texts,
			if at > 1 and nodes[at - 1].LayoutOrder == node.LayoutOrder then "=" .. node.Text else node.Text
		)
	end
	return table.concat(texts, " ")
end
local function mentions(message: string?, fragment: string): boolean
	return message ~= nil and string.find(message, fragment, 1, true) ~= nil
end

return {
	Compose = Compose,
	make = make,
	build = build,
	child = child,
	refusal = refusal,
	painted = painted,
	mentions = mentions,
}
