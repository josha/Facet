--!strict
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
local Nodes = require("./lib/nodes")
local VerifyRoblox = require("@verify/src/roblox")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local Facet = require("../src")
local StandardIcons = require("../examples/standard_icons")
local Shared = require("../src/ui/types")
local Radial = require("../src/ui/radial_types")
local RadialProps = require("../src/ui/radial_props")
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local controls = require("../src/ui")
local engines = require("./lib/native_engine")
local pointerInput = require("./lib/pointer_input")
type Item = Radial.RadialItem<string>
local function action(item: Radial.RadialAction<string>): Item
	return item
end
local function choice(item: Radial.RadialChoice<string>): Item
	return item
end
type World = {
	engine: engines.Engine,
	gui: GuiService,
	input: UserInputService,
	screen: ScreenGui,
	opened: Compose.Value<boolean>,
	find: (string) -> Instance?,
	step: (number) -> (),
	stop: () -> (),
	layout: VerifyRoblox.UiLayoutController?,
	pointerHost: Instance?,
}
local function buildRadial(UI: FacetControls, spec: RadialProps.RadialMenuSpec<string>): Instance
	local build: Facet.RadialMenuBuilder = UI.RadialMenu
	return build<<string>>(spec)
end
local function setup(
	spec: RadialProps.RadialMenuSpec<string> | ((engines.Engine) -> RadialProps.RadialMenuSpec<string>),
	animated: boolean?,
	environment: Shared.EnvironmentPreview?,
	nativeOptions: engines.Options?,
	measuresText: boolean?,
	pointer: boolean?,
	plugin: boolean?,
	bare: boolean?
): World
	local engine, bridge = engines.new(nativeOptions)
	local now = 0
	local actual: RadialProps.RadialMenuSpec<string> = if type(spec) == "function" then spec(engine) else spec
	local gui: GuiService, input: UserInputService = engine.new("GuiService"), engine.new("UserInputService")
	engine.environment.fakeOn(VerifyRoblox.assertInstance(input), "GetLastInputType", function()
		return engine.types.Enum.UserInputType.Keyboard
	end)
	for _, method in { "IsKeyDown", "IsGamepadButtonDown" } do
		engine.environment.fakeOn(VerifyRoblox.assertInstance(input), method, function()
			return false
		end)
	end
	for _, method in { "GetNavigationGamepads", "GetKeysPressed", "GetGamepadState" } do
		engine.environment.fakeOn(VerifyRoblox.assertInstance(input), method, function()
			return {}
		end)
	end
	gui.GuiNavigationEnabled = true
	gui.AutoSelectGuiEnabled = true
	gui.TouchControlsEnabled = true
	engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetInsetArea", function()
		return engine.types.Rect.new(0, 0, 1280, 720)
	end)
	engine.clock = function()
		return now
	end
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local pointerHost = if pointer
		then pointerInput.parent(engine)
		elseif plugin then engine.new("DockWidgetPluginGui")
		else nil
	local UI = controls(Compose, runtime, {
		types = engine.types,
		services = {
			GuiService = gui,
			UserInputService = if bare then nil else input,
			TextService = if measuresText then engine.new("TextService") else nil,
		},
		motionLevel = if not animated then "none" else "normal",
		environment = environment,
		icons = StandardIcons.apply(Facet.themes.neutralPackage()).icons,
		inputParent = pointerHost,
	})
	local opened = actual.isPresented or Compose.cell(true)
	actual.isPresented = opened
	local stopInitialBounds = engine.environment.onCreate(function(node)
		if node:IsA("ScreenGui") then
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.zero)
		end
	end)
	local stop, screen = Nodes.mount(runtime, function()
		return Facet.host(runtime).ScreenGui({ buildRadial(UI, actual) })
	end, engine.new("Folder"), "ScreenGui")
	stopInitialBounds:Disconnect()
	return {
		engine = engine,
		layout = bridge.layout,
		pointerHost = pointerHost,
		gui = gui,
		input = input,
		screen = screen,
		opened = opened,
		find = function(name)
			return screen:FindFirstChild(name, true)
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
local function foundationEnded(): number
	local engine = engines.new()
	local gui: GuiService, input: UserInputService = engine.new("GuiService"), engine.new("UserInputService")
	engine.environment.fakeOn(VerifyRoblox.assertInstance(input), "GetLastInputType", function()
		return engine.types.Enum.UserInputType.Keyboard
	end)
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local UI = controls(Compose, runtime, {
		types = engine.types,
		services = { GuiService = gui, UserInputService = input },
		motionLevel = "none",
	})
	local stop = runtime.mount(function()
		return Facet.host(runtime).ScreenGui({ UI.Button "Plain" { label = "Plain" } })
	end, engine.new("Folder"))
	local count = engines.connections(input.InputEnded)
	stop()
	runtime:dispose()
	return count
end
local function compass(callback: (string) -> ()): { Radial.RadialItem<string> }
	local entries: { Radial.RadialItem<string> } = {}
	local slots: { Radial.CompassSlot } = { "N", "E", "S", "W" }
	for _, slot in slots do
		table.insert(
			entries,
			action({
				id = slot,
				slot = slot,
				label = slot,
				completion = "stay",
				onSelect = function()
					callback(slot)
				end,
			})
		)
	end
	return entries
end
local function pointer(world: World, x: number, y: number): InputObject
	return pointerInput.object(world.engine, {
		UserInputType = world.engine.types.Enum.UserInputType.Touch,
		UserInputState = world.engine.types.Enum.UserInputState.Begin,
		Position = world.engine.types.Vector3.new(x, y, 0),
	})
end
local function lift(world: World, touch: InputObject)
	local E = world.engine.types.Enum
	if touch.UserInputState ~= E.UserInputState.End and touch.UserInputState ~= E.UserInputState.Cancel then
		touch.UserInputState = E.UserInputState.End
	end
end

return {
	action = action,
	choice = choice,
	buildRadial = buildRadial,
	setup = setup,
	foundationEnded = foundationEnded,
	compass = compass,
	pointer = pointer,
	lift = lift,
}
