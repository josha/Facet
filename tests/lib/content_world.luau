--!strict

type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Facet = require("../../src")
local Shared = require("../../src/ui/types")
local engineLib = require("./native_engine")
local nodes = require("./nodes")
local VerifyRoblox = require("@verify/src/roblox")

export type World = {
	layout: VerifyRoblox.UiLayoutController?,
	engine: engineLib.Engine,
	runtime: ComposeRuntime,
	gui: GuiService,
	input: UserInputService,
	screen: ScreenGui,
	UI: Facet.Controls,
	Host: RobloxHost,
	stop: () -> (),
	find: (name: string, root: Instance?) -> Instance?,
	get: nodes.Get,
	all: nodes.All,
	action: (name: string) -> InputAction,
	findAction: (name: string) -> InputAction?,
	V2: (number, number) -> Vector2,
	resize: (Instance, number, number) -> (),
	bounds: (Instance, number, number?) -> (),
}

local function new(
	build: (Facet.Controls, RobloxHost, engineLib.Engine, ComposeRuntime) -> Facet.Child,
	options: Shared.Config?,
	engineOptions: engineLib.Options?
): World
	local engine, bridge = engineLib.new(engineOptions)
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	local input = engine.new("UserInputService")
	engine.environment.fakeOn(input, "GetFocusedTextBox", function(): TextBox?
		return nil
	end)
	engine.environment.fakeOn(input, "IsKeyDown", function(): boolean
		return false
	end)
	local given: Shared.Config = options or {}
	local config = table.clone(given)
	config.types = given.types or engine.types
	config.guiService = given.guiService or gui
	config.services = given.services or { GuiService = gui, UserInputService = input }
	local UI = Facet.controls(runtime, config)
	local Host = Facet.host(runtime)
	local parent = engine.new("Folder")
	local stop, screen = nodes.mount(runtime, function()
		return Host.ScreenGui { build(UI, Host, engine, runtime) }
	end, parent, "ScreenGui")
	local function findAction(name: string): InputAction?
		return nodes.action(screen, name)
	end
	return {
		layout = bridge.layout,
		engine = engine,
		runtime = runtime,
		gui = gui,
		input = input,
		screen = screen,
		UI = UI,
		Host = Host,
		stop = function()
			stop()
			runtime:dispose()
			parent:Destroy()
			gui:Destroy()
			input:Destroy()
		end,
		find = function(name: string, root: Instance?): Instance?
			return nodes.find(root or screen, name)
		end,
		get = nodes.within(screen).get,
		all = nodes.within(screen).all,
		action = function(name: string): InputAction
			return assert(findAction(name), `no enabled {name} action`)
		end,
		findAction = findAction,
		V2 = function(x: number, y: number): Vector2
			return engine.types.Vector2.new(x, y)
		end,
		resize = function(node: Instance, x: number, y: number)
			engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(x, y))
		end,
		bounds = function(node: Instance, x: number, y: number?)
			engine.environment.poke(node, "TextBounds", engine.types.Vector2.new(x, y or 20))
		end,
	}
end

local function mountError(build: (Facet.Controls, RobloxHost) -> Facet.Child): string?
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	local UI = Facet.controls(runtime, { types = engine.types, guiService = gui, services = { GuiService = gui } })
	local Host = Facet.host(runtime)
	local ok, message = pcall(function()
		local stop = runtime.mount(function()
			return Host.ScreenGui { build(UI, Host) }
		end, engine.new("Folder"))
		stop()
	end)
	runtime:dispose()
	return if ok then nil else tostring(message)
end

return { new = new, mountError = mountError }
