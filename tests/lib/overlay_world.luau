--!strict

type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Compose = require("../../src/vendor/compose/src/core")
local Roblox = require("../../src/vendor/compose/src/roblox")
local controls = require("../../src/ui")
local engines = require("./native_engine")
local Shared = require("../../src/ui/types")
local Facet = require("../../src")
local pointerInput = require("./pointer_input")
local nodes = require("./nodes")

export type Setup = {
	inputs: boolean?,
	pointer: boolean?,
	runService: boolean?,
	preRender: boolean?,
	lastInputType: Enum.UserInputType?,
	size: Vector2?,
}

export type World = {
	engine: engines.Engine,
	gui: GuiService,
	input: UserInputService,
	inputParent: Instance?,
	runtime: ComposeRuntime,
	screen: ScreenGui,
	UI: FacetControls,
	Vector2: typeof(engines.types.Vector2),
	Enum: typeof(engines.types.Enum),
	find: (name: string) -> Instance?,
	get: nodes.Get,
	all: nodes.All,
	action: (name: string) -> InputAction,
	findAction: (name: string) -> InputAction?,
	size: (node: Instance, x: number, y: number) -> (),
	at: (node: Instance, x: number, y: number) -> (),
	scrolls: (frame: ScrollingFrame, nodes: { GuiObject }) -> RBXScriptConnection,
	advance: (seconds: number, steps: number?) -> (),
	tick: (seconds: number) -> (),
	stop: () -> (),
}

local world = {}

function world.new(
	build: (FacetControls, RobloxHost, engines.Engine, GuiService, ComposeRuntime) -> Shared.Child,
	options: Shared.Config?,
	setup: Setup?
): World
	local o: Setup = setup or {}
	local engine = engines.new()
	local now = 0
	engine.clock = function()
		return now
	end
	local gui = engine.new("GuiService")
	local input = engine.new("UserInputService")
	local lastInputType = o.lastInputType
	if lastInputType then
		engine.environment.fakeOn(input, "GetLastInputType", function(): Enum.UserInputType
			return lastInputType
		end)
	end
	engine.environment.fakeOn(input, "GetFocusedTextBox", function(): TextBox?
		return nil
	end)
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local target = engine.new("Folder")
	local given: Shared.Config = options or {}
	local config = table.clone(given)
	config.types = engine.types
	local pointerHost = if o.pointer then pointerInput.parent(engine) else nil
	config.inputParent = if o.inputs then target else pointerHost
	local frames: unknown = { Heartbeat = engine.heartbeat, PreRender = if o.preRender then engine.heartbeat else nil }
	config.services = {
		GuiService = gui,
		UserInputService = input,
		RunService = if o.runService then frames :: RunService else nil,
	}
	local UI = controls(Compose, runtime, config)
	local V = engine.types.Vector2
	local Host: RobloxHost = Facet.host(runtime)
	local stop, screen = nodes.mount(runtime, function()
		local props: Shared.ScreenGuiNativeProps = {
			build(UI, Host, engine, gui, runtime),
		}
		return Host.ScreenGui(props)
	end, target, "ScreenGui")
	local size = o.size or V.new(800, 600)
	engine.environment.poke(screen, "AbsoluteSize", size)
	local tree = nodes.within(screen)
	local function at(node: Instance, x: number, y: number)
		engine.environment.poke(node, "AbsolutePosition", V.new(x, y))
	end
	local function findAction(name: string): InputAction?
		return nodes.action(screen, name)
	end
	return {
		engine = engine,
		gui = gui,
		input = input,
		inputParent = pointerHost,
		runtime = runtime,
		screen = screen,
		UI = UI,
		Vector2 = V,
		Enum = engine.types.Enum,
		find = function(name: string): Instance?
			return nodes.find(screen, name)
		end,
		get = tree.get,
		all = tree.all,
		action = function(name: string): InputAction
			return assert(findAction(name), `no enabled {name} action`)
		end,
		findAction = findAction,
		size = function(node: Instance, x: number, y: number)
			engine.environment.poke(node, "AbsoluteSize", V.new(x, y))
		end,
		at = at,
		scrolls = function(frame: ScrollingFrame, moving: { GuiObject }): RBXScriptConnection
			local last = frame.CanvasPosition
			return frame:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				local moved = frame.CanvasPosition - last
				last = frame.CanvasPosition
				for _, node in moving do
					local position = node.AbsolutePosition - moved
					at(node, position.X, position.Y)
				end
			end)
		end,
		advance = function(seconds: number, steps: number?)
			local count = steps or 1
			for _ = 1, count do
				now += seconds / count
				engine.heartbeat:Fire(seconds / count)
			end
		end,
		tick = function(seconds: number)
			now += seconds
		end,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end

return world
