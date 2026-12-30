--!strict
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
local Nodes = require("./lib/nodes")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local engineLib = require("./lib/native_engine")
local idleInput = require("./lib/collection_setup").idleInput
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Compose: ComposeModule = Facet.Compose
type Stage = {
	engine: engineLib.Engine,
	runtime: ComposeRuntime,
	UI: FacetControls,
	Host: RobloxHost,
	gui: GuiService,
	input: UserInputService,
	screen: ScreenGui,
	node: Frame,
	stop: () -> (),
}
local function services(engine: engineLib.Engine)
	local gui = engine.new("GuiService")
	gui.TouchControlsEnabled = true
	engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetInsetArea", function()
		return engine.types.Rect.new(0, 0, 800, 600)
	end)
	local input = engine.new("UserInputService")
	engine.environment.fakeOn(VerifyRoblox.assertInstance(input), "IsKeyDown", function()
		return false
	end)
	idleInput(engine, input)
	return gui, input
end
local function stage(
	build: (Facet.Controls, RobloxHost) -> GuiObject,
	config: Facet.ControlOptions?,
	clock: (() -> number)?
): Stage
	local engine = engineLib.new()
	if clock then
		engine.clock = clock
	end
	local runtime: Facet.Runtime = Facet.Roblox.createRuntime(engine)
	local gui, input = services(engine)
	local options: Facet.ControlOptions = {
		types = engine.types,
		guiService = gui,
		userInputService = input,
		services = { GuiService = gui, UserInputService = input },
		motionLevel = if config and config.motionLevel then config.motionLevel else "none",
		theme = if config then config.theme else nil,
	}
	local UI = Facet.controls(runtime, options)
	local Host = Facet.host(runtime)
	local stop, screen = Nodes.mount(runtime, function()
		return Host.ScreenGui { build(UI, Host) }
	end, engine.new("Folder"), "ScreenGui")
	return {
		engine = engine,
		runtime = runtime,
		UI = UI,
		Host = Host,
		gui = gui,
		input = input,
		screen = screen,
		node = assert(screen:FindFirstChildWhichIsA("Frame")),
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end
local find = Nodes.find
local function span(rowNode: GuiObject, target: GuiObject, canvasX: number): (number, number)
	local path: { GuiObject } = {}
	local cursor = target
	while cursor ~= rowNode do
		table.insert(path, 1, cursor)
		cursor = Nodes.as(cursor.Parent, "GuiObject")
	end
	local x, width = rowNode.Position.X.Offset - canvasX, rowNode.Size.X.Offset
	for _, node in path do
		local nextWidth = node.Size.X.Scale * width + node.Size.X.Offset
		x += node.Position.X.Scale * width + node.Position.X.Offset - node.AnchorPoint.X * nextWidth
		width = nextWidth
	end
	return x, width
end
local function cellRow(rowNode: Instance?)
	return assert(Nodes.as(rowNode, "Frame"):FindFirstChild("DisclosingRow", true)):FindFirstChild("Row")
end

return {
	Compose = Compose,
	services = services,
	stage = stage,
	find = find,
	span = span,
	cellRow = cellRow,
}
