--!strict
local Nodes = require("./lib/nodes")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type ExampleContext = typeof(require("@repo/examples/types").Context)
type Screen = { read screen: () -> Instance }
local scenarios = {
	table_virtualized = require("../examples/gallery/scenarios/table_virtualized"),
	row_actions = require("../examples/gallery/scenarios/row_actions"),
	virtual_grid = require("../examples/gallery/scenarios/virtual_grid"),
	virtual_hgrid = require("../examples/gallery/scenarios/virtual_hgrid"),
	variable_extents = require("../examples/gallery/scenarios/variable_extents"),
	measured_extents = require("../examples/gallery/scenarios/measured_extents"),
	card_rail = require("../examples/gallery/scenarios/card_rail"),
	collection_workbench = require("../examples/gallery/scenarios/collection_workbench"),
}
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local Compose: ComposeModule = Facet.Compose
local find = Nodes.find
local function mount<G>(
	definition: { read build: (ExampleContext) -> G & Screen },
	size: { width: number, height: number }?,
	nativePaint: boolean?
)
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local target, guiService = engine.new("Folder"), engine.new("GuiService")
	local inputService = engine.new("UserInputService")
	engine.environment.poke(inputService, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
	local keys: { [string]: boolean } = {}
	engine.environment.fakeOn(inputService, "GetFocusedTextBox", function()
		return nil
	end)
	engine.environment.fakeOn(inputService, "IsKeyDown", function(_, code)
		local name = code.Name
		assert(type(name) == "string")
		return keys[name] == true
	end)
	local runService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService")
	local viewport = Compose.cell(size or { width = 1280, height = 720 })
	local baseline = engine.census()
	local ctx: ExampleContext = {
		Facet = Facet,
		Compose = Compose,
		runtime = runtime,
		Host = Facet.host(runtime),
		types = engine.types,
		viewport = viewport,
		guiService = guiService,
		runService = runService,
		UI = Facet.controls(runtime, {
			types = engine.types,
			viewport = viewport,
			guiService = guiService,
			services = {
				GuiService = guiService,
				UserInputService = inputService,
				RunService = if nativePaint then runService else nil,
			},
			inputParent = target,
			motionLevel = "none",
			environment = {
				viewportSize = function(use)
					local size = use(viewport)
					return engine.types.Vector2.new(size.width, size.height)
				end,
			},
		}),
	}
	local built: (G & Screen)? = nil
	local stop, node = Nodes.mount(runtime, function()
		local result = definition.build(ctx)
		built = result
		return ctx.Host.ScreenGui { result.screen() }
	end, target, "ScreenGui")
	return assert(built),
		node,
		function()
			stop()
			runtime:dispose()
		end,
		engine,
		{
			gui = guiService,
			keys = keys,
			input = inputService,
			target = target,
			baseline = baseline,
			viewport = viewport,
		}
end
local function action(root: Instance, name: string): InputAction?
	for _, child in root:GetChildren() do
		if child:IsA("InputContext") and child.Name == "Facet" .. name and child.Enabled then
			local found = Nodes.as(child:FindFirstChild(name), "InputAction")
			if found and found:IsA("InputAction") then
				return found
			end
		end
	end
	return nil
end
local function contains(found: Instance?, value: string): boolean
	local node = assert(found)
	if (node:IsA("TextLabel") or node:IsA("TextButton")) and string.find(node.Text, value, 1, true) then
		return true
	end
	for _, child in node:GetChildren() do
		if contains(child, value) then
			return true
		end
	end
	return false
end
local function viewport(node: ScrollingFrame, engine: engineLib.Engine, width: number, height: number)
	engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(width, height))
	engine.environment.poke(node, "AbsoluteWindowSize", engine.types.Vector2.new(width, height))
end
local function swipe(row: Frame, engine: engineLib.Engine, startX: number, endX: number)
	engine.environment.poke(row, "AbsoluteSize", engine.types.Vector2.new(320, 112))
	local detector = assert(row:FindFirstChildWhichIsA("UIDragDetector", true))
	Nodes.fire(detector.DragStart, engine.types.Vector2.new(startX, 20))
	Nodes.fire(detector.DragContinue, engine.types.Vector2.new(endX, 20))
	Nodes.fire(detector.DragEnd)
end

return {
	scenarios = scenarios,
	Compose = Compose,
	find = find,
	mount = mount,
	action = action,
	contains = contains,
	viewport = viewport,
	swipe = swipe,
}
