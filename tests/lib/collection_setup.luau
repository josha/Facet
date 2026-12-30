--!strict
local VerifyRoblox = require("@verify/src/roblox")
local Compose = require("../../src/vendor/compose/src/core")
local Roblox = require("../../src/vendor/compose/src/roblox")
local registerCollections = require("../../src/ui/collections")
local registerRowActions = require("../../src/ui/collection_row_actions")
local registerTable = require("../../src/ui/collection_table")
local context = require("../../src/ui/context")
local SharedTypes = require("../../src/ui/control_types")
local FacetTypes = require("../../src/ui/types")
local families = require("./control_families")
local engineLib = require("./native_engine")
local Nodes = require("./nodes")

type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type SetupOptions = {
	read clock: (() -> number)?,
	read motionLevel: ("normal" | "limited" | "none")?,
	read userInputService: Nodes.Fields?,
}

local function idleInput(engine: engineLib.Engine, input: UserInputService)
	for _, name in { "GetKeysPressed", "GetMouseButtonsPressed", "GetGamepadState", "GetNavigationGamepads" } do
		engine.environment.fakeOn(VerifyRoblox.assertInstance(input), name, function()
			return {}
		end)
	end
	engine.environment.fakeOn(VerifyRoblox.assertInstance(input), "IsGamepadButtonDown", function()
		return false
	end)
	engine.environment.fakeOn(VerifyRoblox.assertInstance(input), "GetLastInputType", function()
		local E = engine.types.Enum
		return if input.PreferredInput == E.PreferredInput.Touch
			then E.UserInputType.Touch
			elseif input.PreferredInput == E.PreferredInput.Gamepad then E.UserInputType.Gamepad1
			else E.UserInputType.MouseMovement
	end)
end

local function setup(options: SetupOptions?)
	local given: SetupOptions = options or {}
	local engine, fixture = engineLib.new()
	local clock = given.clock
	if clock then
		engine.clock = clock
	end
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	gui.TouchControlsEnabled = true
	local root = engine.new("ScreenGui")
	engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetInsetArea", function()
		return engine.types.Rect.new(0, 0, 800, 600)
	end)
	local services: FacetTypes.Services = { GuiService = gui }
	local config: SharedTypes.Config = {
		types = engine.types,
		guiService = gui,
		services = services,
		inputParent = root,
		motionLevel = given.motionLevel or "none",
	}
	Nodes.merge(config, { clock = clock })
	local fields = given.userInputService
	if fields then
		local service = engine.new("UserInputService")
		engine.environment.fakeOn(service, "IsKeyDown", function()
			return false
		end)
		idleInput(engine, service)
		for key, value in fields do
			engine.environment.poke(service, key, value)
		end
		config.userInputService = service
		services.UserInputService = service
	end
	local ctx = context(Compose, runtime, config)
	local UI = families.blank()
	families.inputs(ctx, UI)
	local surfaces = require("../../src/ui/nav_modal")(ctx)
	require("../../src/ui/nav_menu")(ctx, UI, surfaces)
	families.surfaces(ctx, UI, surfaces)
	require("../../src/ui/nav_popover")(ctx, UI, surfaces)
	families.pages(ctx, UI, surfaces)
	require("../../src/ui/nav_radial")(ctx, UI, surfaces)
	local buildList = registerCollections(ctx, UI)
	registerRowActions(ctx, UI)
	registerTable(ctx, UI, buildList)
	return engine, runtime, UI, root, gui, ctx, fixture
end

return { idleInput = idleInput, setup = setup }
