--!strict

local VerifyRoblox = require("@verify/src/roblox")
local Roblox = require("../../src/vendor/compose/src/roblox")
local Facet = require("../../src")
local Shared = require("../../src/ui/types")
local ThemeTypes = require("../../src/ui/theme_types")
local engineLib = require("./native_engine")
local nodes = require("./nodes")

type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type Build = (Facet.Controls, Facet.Host) -> Shared.Child

export type SetupOptions = {
	read engine: engineLib.Options?,
	read theme: Shared.Input<ThemeTypes.ReadOnlyThemePackage>?,
	read touchEnabled: boolean?,
	read mouseEnabled: boolean?,
}

export type World = {
	engine: engineLib.Engine,
	bridge: VerifyRoblox.FixtureBridge,
	runtime: ComposeRuntime,
	gui: GuiService,
	screen: ScreenGui,
	UI: Facet.Controls,
	Host: Facet.Host,
	types: Shared.RobloxTypes,
	V2: typeof(engineLib.types.Vector2),
	D2: typeof(engineLib.types.UDim2),
	E: typeof(engineLib.types.Enum),
	C3: typeof(engineLib.types.Color3),
	poke: (node: Instance, key: string, value: unknown) -> (),
	size: (node: Instance, x: number, y: number) -> (),
	at: (node: Instance, x: number, y: number) -> (),
	bounds: (node: Instance, x: number, y: number?) -> (),
	find: (name: string, root: Instance?) -> Instance?,
	get: nodes.Get,
	step: (dt: number?) -> (),
	track: (stop: () -> ()) -> (),
	stop: () -> (),
}

local World = {}

local function idleInput(engine: engineLib.Engine, input: UserInputService)
	for _, name in { "GetKeysPressed", "GetMouseButtonsPressed", "GetGamepadState", "GetNavigationGamepads" } do
		engine.environment.fakeOn(input, name, function()
			return {}
		end)
	end
	for _, name in { "IsKeyDown", "IsGamepadButtonDown" } do
		engine.environment.fakeOn(input, name, function()
			return false
		end)
	end
	engine.environment.fakeOn(input, "GetFocusedTextBox", function(): TextBox?
		return nil
	end)
	engine.environment.fakeOn(input, "GetLastInputType", function()
		local E = engine.types.Enum
		return if input.PreferredInput == E.PreferredInput.Touch
			then E.UserInputType.Touch
			elseif input.PreferredInput == E.PreferredInput.Gamepad then E.UserInputType.Gamepad1
			else E.UserInputType.MouseMovement
	end)
end

function World.create(options: SetupOptions?): World
	local given: SetupOptions = options or {}
	local engine, bridge = engineLib.new(given.engine)
	local V2 = engine.types.Vector2
	local now = 0
	engine.clock = function()
		return now
	end
	local function poke(node: Instance, key: string, value: unknown)
		engine.environment.poke(node, key, value)
	end
	local gui = engine.new("GuiService")
	gui.TouchControlsEnabled = true
	engine.environment.fakeOn(gui, "GetInsetArea", function()
		return engine.types.Rect.new(0, 0, 1280, 720)
	end)
	engine.environment.fakeOn(gui, "GetGuiInset", function()
		return V2.zero, V2.zero
	end)
	local input = engine.new("UserInputService")
	idleInput(engine, input)
	if given.touchEnabled ~= nil then
		poke(input, "TouchEnabled", given.touchEnabled)
	end
	if given.mouseEnabled ~= nil then
		poke(input, "MouseEnabled", given.mouseEnabled)
	end
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local screen = engine.new("ScreenGui")
	local stops: { () -> () } = {}
	local self: World
	self = {
		engine = engine,
		bridge = bridge,
		runtime = runtime,
		gui = gui,
		screen = screen,
		UI = Facet.controls(runtime, {
			types = engine.types,
			guiService = gui,
			services = { GuiService = gui, UserInputService = input },
			theme = given.theme,
		}),
		Host = Facet.host(runtime),
		types = engine.types,
		V2 = V2,
		D2 = engine.types.UDim2,
		E = engine.types.Enum,
		C3 = engine.types.Color3,
		poke = poke,
		size = function(node: Instance, x: number, y: number)
			poke(node, "AbsoluteSize", V2.new(x, y))
		end,
		at = function(node: Instance, x: number, y: number)
			poke(node, "AbsolutePosition", V2.new(x, y))
		end,
		bounds = function(node: Instance, x: number, y: number?)
			poke(node, "TextBounds", V2.new(x, y or 20))
		end,
		find = function(name: string, root: Instance?): Instance?
			return nodes.find(root or self.screen, name)
		end,
		get = nodes.within(screen).get,
		step = function(dt: number?)
			local delta = dt or (1 / 60)
			now += delta
			engine.heartbeat:Fire(delta)
		end,
		track = function(stop: () -> ())
			table.insert(stops, stop)
		end,
		stop = function()
			for index = #stops, 1, -1 do
				stops[index]()
			end
			table.clear(stops)
			runtime:dispose()
		end,
	}
	return self
end

local function mountScreen(w: World, build: Build): (() -> (), ScreenGui)
	return nodes.mount(w.runtime, function()
		return w.Host.ScreenGui { build(w.UI, w.Host) }
	end, w.engine.new("Folder"), "ScreenGui")
end

function World.mount(build: Build, options: SetupOptions?): World
	local w = World.create(options)
	local stop, screen = mountScreen(w, build)
	w.track(stop)
	w.screen = screen
	w.get = nodes.within(screen).get
	return w
end

function World.refusal(build: Build): string?
	local w = World.create()
	local ok, message = pcall(mountScreen, w, build)
	w.stop()
	return if ok then nil else tostring(message)
end

function World.mentions(message: string?, fragment: string): boolean
	return message ~= nil and string.find(message, fragment, 1, true) ~= nil
end

return World
