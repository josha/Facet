--!strict
local Nodes = require("./lib/nodes")
local VerifyRoblox = require("@verify/src/roblox")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local FixtureComposeTypes = require("../src/vendor/compose/src/core")
type Use = FixtureComposeTypes.Use
type Record = { id: number, label: string }
local SharedTypes = require("../src/ui/control_types")
local FacetTypes = require("../src/ui/types")
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local context = require("../src/ui/context")
local families = require("./lib/control_families")
local registerCollections = require("../src/ui/collections")
local registerRowActions = require("../src/ui/collection_row_actions")
local registerTable = require("../src/ui/collection_table")
local engineLib = require("./lib/native_engine")
local idleInput = require("./lib/collection_setup").idleInput
type SetupOptions = {
	read engine: engineLib.Options?,
	read clock: (() -> number)?,
	read pointer: boolean?,
	read userInputService: Nodes.Fields?,
	read [string]: unknown,
}
local function bind(menu: typeof(require("../src/ui/nav_menu")), radial: typeof(require("../src/ui/nav_radial")))
	return function(options: SetupOptions?)
		local given: SetupOptions = options or {}
		local engine, fixture = engineLib.new(given.engine)
		if given.clock then
			engine.clock = given.clock
		end
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local gui = engine.new("GuiService")
		gui.TouchControlsEnabled = true
		local root = engine.new("ScreenGui")
		if given.pointer then
			root.Parent = engine.new("DataModel")
		end
		engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetInsetArea", function()
			return engine.types.Rect.new(0, 0, 800, 600)
		end)
		local services: FacetTypes.Services = { GuiService = gui }
		local config: SharedTypes.Config = {
			types = engine.types,
			guiService = gui,
			services = services,
			inputParent = root,
			motionLevel = "none",
		}
		for field, value in given do
			if field ~= "engine" and field ~= "pointer" and field ~= "userInputService" then
				Nodes.merge(config, { [field] = value })
			end
		end
		local fields = given.userInputService
		if fields then
			local service = engine.new("UserInputService")
			engine.environment.fakeOn(service, "IsKeyDown", function()
				return false
			end)
			idleInput(engine, service)
			for key, value in Nodes.fields(fields) do
				if type(value) == "function" then
					Nodes.invoke(engine.environment.fakeOn, service, key, value)
				else
					engine.environment.poke(service, key, value)
				end
			end
			config.userInputService = service
			services.UserInputService = service
		end
		local ctx = context(Compose, runtime, config)
		local UI = require("./lib/control_families").blank()
		families.inputs(ctx, UI)
		local surfaces = require("../src/ui/nav_modal")(ctx)
		menu(ctx, UI, surfaces)
		families.surfaces(ctx, UI, surfaces)
		require("../src/ui/nav_popover")(ctx, UI, surfaces)
		families.pages(ctx, UI, surfaces)
		radial(ctx, UI, surfaces)
		local buildList = registerCollections(ctx, UI)
		registerRowActions(ctx, UI)
		registerTable(ctx, UI, buildList)
		return engine, runtime, UI, root, gui, ctx, fixture
	end
end
local function records(count: number): { Record }
	local values = {}
	for index = 1, count do
		values[index] = { id = index, label = tostring(index) }
	end
	return values
end
type KeyedRecord = { read id: number }
local function key(item: KeyedRecord): number
	return item.id
end
local function button(UI: SharedTypes.Controls, current: Compose.ReadOnlyValue<Record>): GuiObject
	return UI.Button "Action" {
		label = function(use: Use)
			return use(current).label
		end,
	}
end

return {
	bind = bind,
	setup = bind(require("../src/ui/nav_menu"), require("../src/ui/nav_radial")),
	records = records,
	key = key,
	button = button,
}
