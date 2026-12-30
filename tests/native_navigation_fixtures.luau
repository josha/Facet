--!strict
local Nodes = require("./lib/nodes")
local VerifyRoblox = require("@verify/src/roblox")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local RadialProps = require("../src/ui/radial_props")
local FixtureThemeTypes = require("../src/ui/theme_types")
local Navigation = require("../src/ui/navigation_types")
local SharedTypes = require("../src/ui/control_types")
local Shared = require("../src/ui/types")
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local controls = require("../src/ui")
local Facet = require("../src")
local engines = require("./lib/native_engine")
local pointerInput = require("./lib/pointer_input")
local LIFT = 16 * math.sqrt(2) / 2
local function noop() end
local function menuCommand(id: string, label: string): Navigation.MenuCommand
	return { id = id, label = label, onSelect = noop }
end
local function submenu(
	id: string,
	label: string,
	children: { Navigation.MenuItem<string> }
): Navigation.MenuSubmenu<string>
	return { id = id, label = label, children = children }
end
local function corner(panel: GuiObject): (number, number)
	return panel.Position.X.Offset - panel.AnchorPoint.X * panel.AbsoluteSize.X,
		panel.Position.Y.Offset - panel.AnchorPoint.Y * panel.AbsoluteSize.Y
end
local function near(actual: number, expected: number): boolean
	return math.abs(actual - expected) <= 1
end
local function play(engine: engines.Engine, seconds: number)
	local steps = math.ceil(seconds * 60)
	for _ = 1, steps do
		engine.heartbeat:Fire(seconds / steps)
	end
end
local find = Nodes.find
local function buildRadial(UI: FacetControls, spec: RadialProps.RadialMenuSpec<string>): Instance
	local build: Facet.RadialMenuBuilder = UI.RadialMenu
	return build<<string>>(spec)
end
type MainWorld = {
	engine: engines.Engine,
	gui: GuiService,
	input: UserInputService,
	runtime: ComposeRuntime,
	screen: ScreenGui,
	pointerHost: Instance?,
	settle: () -> (),
	stop: () -> (),
}
local function setup(
	build: (
		SharedTypes.Controls,
		RobloxHost,
		engines.Engine,
		GuiService,
		ComposeRuntime
	) -> Shared.Child,
	options: {
		theme: Shared.Input<FixtureThemeTypes.ReadOnlyThemePackage>?,
		pressHaptic: ((engines.Engine) -> HapticEffect)?,
		motionLevel: Shared.Input<Shared.MotionLevel>?,
		layout: VerifyRoblox.UiLayoutOptions?,
		runService: boolean?,
		preRender: boolean?,
		suspendGameplay: boolean?,
		tweens: {}?,
		pointer: boolean?,
	}?
): MainWorld
	local engine = engines.new({ layout = options and options.layout })
	local pointerHost = if options and options.pointer then pointerInput.parent(engine) else nil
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
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local runService = if options and (options.runService or options.preRender)
		then { Heartbeat = engine.heartbeat, PreRender = if options.preRender then engine.heartbeat else nil }
		else nil
	local UI = controls(Compose, runtime, {
		types = engine.types,
		services = {
			GuiService = gui,
			UserInputService = input,
			RunService = if runService then Nodes.service(runService, "RunService") else nil,
			TweenService = if options and options.tweens then Nodes.service(options.tweens, "TweenService") else nil,
		},
		theme = options and options.theme,
		pressHaptic = options and options.pressHaptic and options.pressHaptic(engine),
		motionLevel = options and options.motionLevel,
		suspendGameplay = options and options.suspendGameplay,
		inputParent = pointerHost,
	})
	local target = engine.new("Folder")
	local stop, screen = Nodes.mount(runtime, function()
		return Facet.host(runtime).ScreenGui({
			build(UI, Facet.host(runtime), engine, gui, runtime),
		})
	end, target, "ScreenGui")
	for _, node in screen:GetDescendants() do
		if node:IsA("ScrollingFrame") then
			engine.environment.fakeOn(node, "GetScrollVelocity", function()
				return engine.types.Vector2.zero
			end)
			engine.environment.fakeOn(node, "ResetScrollVelocity", function() end)
		end
	end
	return {
		engine = engine,
		gui = gui,
		input = input,
		runtime = runtime,
		screen = screen,
		pointerHost = pointerHost,
		settle = function()
			for _ = 1, 60 do
				engine.heartbeat:Fire(1 / 60)
			end
		end,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end

return {
	LIFT = LIFT,
	noop = noop,
	menuCommand = menuCommand,
	submenu = submenu,
	corner = corner,
	near = near,
	play = play,
	find = find,
	buildRadial = buildRadial,
	setup = setup,
}
