--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Facet = require("../src")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
local engineLib = require("./lib/native_engine")
local Compose: ComposeModule = Facet.Compose
local themes = Facet.themes
type World = {
	engine: engineLib.Engine,
	runtime: ComposeRuntime,
	gui: GuiService,
	input: UserInputService,
	root: ScreenGui,
	now: () -> number,
	step: (number) -> (),
	stop: () -> (),
}
type ParityOptions = { read engine: engineLib.Options?, read [string]: unknown }
local function setup(
	build: (Facet.Controls, RobloxHost, engineLib.Engine) -> Facet.Child,
	options: ParityOptions?
): World
	local engine = engineLib.new(options and options.engine)
	local now = 0
	engine.clock = function()
		return now
	end
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	gui.GuiNavigationEnabled = true
	gui.AutoSelectGuiEnabled = true
	gui.TouchControlsEnabled = true
	engine.environment.fakeOn(gui, "GetInsetArea", function()
		return engine.types.Rect.new(0, 0, 1280, 720)
	end)
	engine.environment.fakeOn(gui, "GetGuiInset", function()
		return engine.types.Vector2.zero, engine.types.Vector2.zero
	end)
	local input = engine.new("UserInputService")
	engine.environment.fakeOn(input, "GetLastInputType", function()
		return engine.types.Enum.UserInputType.Keyboard
	end)
	for _, method in { "IsKeyDown", "IsGamepadButtonDown" } do
		engine.environment.fakeOn(input, method, function()
			return false
		end)
	end
	for _, method in { "GetNavigationGamepads", "GetKeysPressed", "GetMouseButtonsPressed", "GetGamepadState" } do
		engine.environment.fakeOn(input, method, function()
			return {}
		end)
	end
	engine.environment.fakeOn(input, "IsKeyDown", function()
		return false
	end)
	local root = engine.new("ScreenGui")
	local config: ControlOptions = {
		types = engine.types,
		guiService = gui,
		services = {
			GuiService = gui,
			UserInputService = input,
		},
		inputParent = root,
		motionLevel = "none",
	}
	local given: ParityOptions = options or {}
	for key, value in given do
		if key ~= "engine" then
			Nodes.merge(config, { [key] = value })
		end
	end
	local UI = Facet.controls(runtime, config)
	local Host = Facet.host(runtime)
	local stop = runtime.mount(function()
		return Host.Frame "Surface" {
			Size = engine.types.UDim2.fromScale(1, 1),
			build(UI, Host, engine),
		}
	end, root)
	return {
		engine = engine,
		runtime = runtime,
		gui = gui,
		input = input,
		root = root,
		now = function()
			return now
		end,
		step = function(seconds: number)
			for _ = 1, math.ceil(seconds * 60) do
				now += 1 / 60
				engine.heartbeat:Fire(1 / 60)
			end
		end,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end
local find = Nodes.find
local action = Nodes.action
local function mountError(build: (Facet.Controls, RobloxHost) -> Facet.Child): string?
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	gui.GuiNavigationEnabled = true
	gui.AutoSelectGuiEnabled = true
	gui.TouchControlsEnabled = true
	engine.environment.fakeOn(gui, "GetInsetArea", function()
		return engine.types.Rect.new(0, 0, 1280, 720)
	end)
	engine.environment.fakeOn(gui, "GetGuiInset", function()
		return engine.types.Vector2.zero, engine.types.Vector2.zero
	end)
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
local function refuses(message: string, build: (Facet.Controls, RobloxHost) -> Facet.Child): boolean
	local failure = mountError(build)
	return failure ~= nil and string.find(failure, message, 1, true) ~= nil
end
local function settle(world: World, root: Instance)
	for _ = 1, 3 do
		for _, node in root:GetDescendants() do
			if node:IsA("TextLabel") or node:IsA("TextButton") then
				local fits = node.TextFits
				world.engine.environment.poke(node, "TextFits", not fits)
				world.engine.environment.poke(node, "TextFits", fits)
			end
		end
		world.step(0.25)
	end
end
local function V2(world: World, x: number, y: number): Vector2
	return world.engine.types.Vector2.new(x, y)
end
local function title(row: Instance): string
	local label = find(row, "Title")
	return if label then Nodes.as(label, "TextLabel").Text else Nodes.as(row, "TextButton").Text
end
local function count(row: Instance): string?
	local badge = row:FindFirstChild("Count", true)
	if badge == nil then
		return nil
	end
	if badge:IsA("TextLabel") then
		return badge.Text
	end
	for _, node in badge:GetDescendants() do
		if node:IsA("TextLabel") and node.Text ~= "" and node.Name ~= "CaptionMeasure" then
			return node.Text
		end
	end
	return nil
end

return {
	Compose = Compose,
	themes = themes,
	setup = setup,
	find = find,
	action = action,
	mountError = mountError,
	refuses = refuses,
	settle = settle,
	V2 = V2,
	title = title,
	count = count,
}
