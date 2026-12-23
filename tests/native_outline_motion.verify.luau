--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local StandardIcons = require("../examples/standard_icons")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local cells = require("./lib/cells")

	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FrameConstructor = typeof(require("@repo/tools/typecheck/aliases").FrameConstructor)
	type TextBoxConstructor = typeof(require("@repo/tools/typecheck/aliases").TextBoxConstructor)
	type TextLabelConstructor = typeof(require("@repo/tools/typecheck/aliases").TextLabelConstructor)
	type UIScaleConstructor = typeof(require("@repo/tools/typecheck/aliases").UIScaleConstructor)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local FixtureEnvironmentTypes = require("../src/ui/environment_types")
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local FixtureEngineTypes = require("../src/ui/engine_types")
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

	type OutlineControls = Compose.OrderedCollectionControls<string>

	type SetupOptions = {
		read clock: (() -> number)?,
		read motionLevel: ("normal" | "limited" | "none")?,
		read userInputService: Nodes.Fields?,
	}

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
		local UI = ({} :: unknown) :: SharedTypes.Controls
		families.inputs(ctx, UI)
		local surfaces = require("../src/ui/nav_modal")(ctx)
		require("../src/ui/nav_menu")(ctx, UI, surfaces)
		families.surfaces(ctx, UI, surfaces)
		require("../src/ui/nav_popover")(ctx, UI, surfaces)
		families.pages(ctx, UI, surfaces)
		require("../src/ui/nav_radial")(ctx, UI, surfaces)
		local buildList = registerCollections(ctx, UI)
		registerRowActions(ctx, UI)
		registerTable(ctx, UI, buildList)
		return engine, runtime, UI, root, gui, ctx, fixture
	end

	type OutlineRecord = { id: string, label: string?, children: { OutlineRecord }? }

	describe("outline motion", function()
		it("collapses a folder's visible rows as one sweep across a collapsed child folder", {
			id = "native_outline_motion::outline motion::collapses a folder's visible rows as one sweep across a collapsed child folder",
			run = function()
				local now = 0
				local engine, runtime, UI, target = setup({
					motionLevel = "normal",
					clock = function()
						return now
					end,
				})
				local expanded = Compose.cell({ folder = true } :: { [string]: boolean })
				local controls: OutlineControls = {}
				local stop = runtime.mount(function()
					local listSpec: FixtureCollectionProps.KeyedOutlineSpec<OutlineRecord, string> = {
						from = {
							{
								id = "folder",
								children = {
									{ id = "sub", children = { { id = "deep" } } },
									{ id = "a" },
									{ id = "b" },
								},
							},
							{ id = "last" },
						} :: { OutlineRecord },
						key = "id",
						children = "children",
						expanded = expanded,
						mode = "all" :: "all",
						itemSize = 80,
						controls = controls,
						render = function(): GuiObject
							return Facet.host(runtime).Frame {
								Size = engine.types.UDim2.new(1, 0, 0, 40),
							}
						end,
					}
					return UI.Outline(listSpec)
				end, target)
				now += 1
				engine.heartbeat:Fire(1)
				expanded:set({})
				local sampled = 0
				for _ = 1, 40 do
					now += 1 / 60
					engine.heartbeat:Fire(1 / 60)
					local partial, last, total = 0, nil, 0
					for _, key in { "sub", "a", "b" } do
						local index = assert(controls.indexOfKey)(key)
						if index then
							local size = assert(controls.placementOf)(index).size
							total += size
							if size > 0 and size < 80 then
								partial += 1
							end
						end
					end
					local lastIndex = assert(controls.indexOfKey)("last")
					if lastIndex then
						last = assert(controls.placementOf)(lastIndex).offset
					end
					expect(partial <= 1):toBe(true)
					expect(last):toBe(80 + total)
					sampled += 1
				end
				expect(sampled):toBe(40)
				expect(assert(controls.placementOf)(assert(assert(controls.indexOfKey)("last"))).offset):toBe(80)
				stop()
				runtime:dispose()
			end,
		})

		it("keeps reorderable rows on their placement while an expansion animates", {
			id = "native_outline_motion::outline motion::keeps reorderable rows on their placement while an expansion animates",
			run = function()
				local now = 0
				local engine, runtime, UI, target = setup({
					motionLevel = "normal",
					clock = function()
						return now
					end,
				})
				local expanded = Compose.cell({ folder = true } :: { [string]: boolean })
				local controls: OutlineControls = {}
				local stop, node = Nodes.mount(runtime, function()
					local listSpec: FixtureCollectionProps.KeyedOutlineSpec<OutlineRecord, string> = {
						from = {
							{ id = "folder", children = { { id = "a" }, { id = "b" }, { id = "c" } } },
							{ id = "last" },
						} :: { OutlineRecord },
						key = "id",
						children = "children",
						expanded = expanded,
						mode = "all" :: "all",
						itemSize = 80,
						reorderable = true,
						onReorder = function() end,
						controls = controls,
						render = function(): GuiObject
							return Facet.host(runtime).Frame {
								Size = engine.types.UDim2.new(1, 0, 0, 40),
							}
						end,
					}
					return UI.Outline(listSpec)
				end, target, "ScrollingFrame")
				now += 1
				engine.heartbeat:Fire(1)
				expanded:set({})
				for _ = 1, 40 do
					now += 1 / 60
					engine.heartbeat:Fire(1 / 60)
					local row = Nodes.as(node:FindFirstChild("last", true), "Frame")
					local placed = assert(controls.placementOf)(assert(assert(controls.indexOfKey)("last"))).offset
					expect(math.abs(row.Position.Y.Offset - placed) < 1):toBe(true)
				end
				stop()
				runtime:dispose()
			end,
		})
	end)
end
