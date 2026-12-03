--!strict
local Verify = require("@verify/src/core")
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local fs = require("@std/fs")
local task = require("@std/task")
local VerifyRoblox = require("@verify/src/roblox")
local Lute = require("@verify/src/lute")
local gallery = require("../examples/gallery/client/screen")
type Context = typeof(require("@repo/examples/types").Context) & { preview: unknown }
type Lab = {
	state: { errors: { [string]: { [string]: string } } },
	pageIds: () -> { string },
	open: (string) -> { ok: boolean },
	configure: (string) -> { ok: boolean },
	report: () -> { errors: { [string]: string }, missing: { string }, values: { [string]: string } },
}
type BuiltCatalog = { pages: { [string]: { data: { base: unknown, make: unknown } } }, stale: { string } }
type Catalog = { build: (Facet.Controls) -> BuiltCatalog }
type Settings = { new: (unknown, unknown) -> unknown }
type Browser = { mount: (unknown) -> Lab }
return function(harness: Verify.Harness)
	harness:case("real Lab loader mounts every page and rejects new refusals", function(t)
		local engine = engineLib.new()
		local function activate(button: Instance)
			engine.environment.fire(VerifyRoblox.assertInstance(button), "Activated")
		end
		local C = Facet.Compose
		local motion = C.cell("none" :: "normal" | "limited" | "none")
		local runtime = Facet.Roblox.createRuntime(engine)
		local Host = Facet.host(runtime)
		local gui, input = engine.new("GuiService"), engine.new("UserInputService")
		local world = engine.new("Workspace")
		local camera = engine.new("Camera")
		engine.environment.poke(camera, "ViewportSize", engine.types.Vector2.new(1440, 900))
		camera.WorldToViewportPoint = function(_self: unknown, point: Vector3): (Vector3, boolean)
			return engine.types.Vector3.new(720 + point.X, 450 - point.Y, 20), true
		end
		world.CurrentCamera = camera
		input.GetFocusedTextBox = function()
			return nil
		end
		local demoTabs = require("../examples/gallery/scenarios/demo_tabs")
		local services: { [string]: unknown } = {
			GuiService = gui,
			RunService = { Heartbeat = engine.heartbeat },
			ReplicatedStorage = {
				WaitForChild = function(_self: unknown, name: string)
					assert(name == "FacetScenarios")
					return {
						WaitForChild = function(_folder: unknown, child: string): string
							assert(child == "demo_tabs")
							return "demo_tabs"
						end,
					}
				end,
			},
		}
		local target: PlayerGui = engine.new("PlayerGui")
		local modules: { [string]: unknown } = {}
		local loadLab: (string) -> unknown
		local names = {
			"collection_editing",
			"drag_drop_demo",
			"variant_cell",
			"matrix_row",
			"matrix_width",
			"matrix_limit",
			"render_result",
			"page_key",
		}
		local siblings: { [string]: string } = {}
		for _, name in names do
			siblings[name] = name
		end
		loadLab = function(name: string): unknown
			if modules[name] ~= nil then
				return modules[name]
			end
			local environment = (table.clone(engine.types) :: unknown) :: { [string]: unknown }
			environment.workspace = world
			environment.Instance = { new = engine.new }
			environment.game = {
				GetService = function(_self: unknown, service: string): unknown
					return assert(services[service], service)
				end,
			}
			environment.task = task
			environment.script = { Parent = siblings }
			environment.require = function(path: string): unknown
				if path == "demo_tabs" then
					return demoTabs
				end
				return loadLab((string.gsub(path, "^%./", "")))
			end
			local module = Lute.chunk.load(fs.readFileToString("examples/facet-lab/src/" .. name .. ".luau"), {
				name = "Lab/" .. name,
				environment = environment,
			})()
			modules[name] = module
			return module
		end
		local catalog = loadLab("catalog") :: Catalog
		local browser = loadLab("browser") :: Browser
		local settings = loadLab("lab_settings") :: Settings
		local lab: Lab
		local app: Facet.App
		local built: BuiltCatalog
		local stop = runtime.mount(function()
			local theme = Facet.themes.neutralPackage()
			local themeCell = C.cell(theme)
			app = Facet.app {
				runtime = runtime,
				types = engine.types,
				parent = target,
				theme = themeCell,
				motionLevel = motion,
				guiService = gui,
				userInputService = input,
				services = { Workspace = world, GuiService = gui, UserInputService = input },
			}
			C.cleanup(app.dispose)
			local context: Context = {
				UI = app.UI,
				Facet = Facet,
				Compose = C,
				runtime = runtime,
				Host = Host,
				types = engine.types,
				viewport = C.cell({ width = 1440, height = 900 }),
				guiService = gui,
				inputTarget = target,
				worldTarget = world,
				runService = ({ Heartbeat = engine.heartbeat } :: unknown) :: RunService,
				theme = themeCell,
				themeMode = C.cell(theme.style.defaultTheme),
				themeName = C.cell("Neutral"),
				packages = { Neutral = theme },
				sceneVisible = C.cell(false),
				preview = gallery.preview,
			}
			gallery.configure(context)
			built = catalog.build(app.UI)
			lab = browser.mount {
				Facet = Facet,
				app = app,
				ctx = context,
				settings = settings.new(context, input),
				catalog = built,
			}
			return Host.Folder { Name = "LabLoaderOwner" }
		end, engine.new("Folder"))
		t:defer(function()
			stop()
			runtime:dispose()
		end)
		local pages = lab.pageIds()
		Verify.expect(#pages >= 75):toBe(true)
		Verify.expect(#built.stale):toBe(0)
		Verify.expect(table.find(pages, "themeFinish") ~= nil):toBe(true)
		Verify.expect(#lab.report().missing):toBe(0)
		local refusals: { [string]: string } = {}
		for _, id in pages do
			assert(lab.open(id).ok, `Page_{id} did not open: {lab.report().errors.page or "no page error"}`)
			assert(
				target:FindFirstChild("Page_" .. id, true) ~= nil,
				`Page_{id} did not mount: {lab.report().errors.page or "no page error"}`
			)
			if built.pages[id].data.base ~= nil or built.pages[id].data.make ~= nil then
				local page = assert(target:FindFirstChild("Page_" .. id, true))
				local playground = assert(page:FindFirstChild("Playground"), `{id} did not mount its playground`)
				local live = assert(playground:FindFirstChild("Live"), `{id} did not mount its demo host`)
				local demo = assert(live:FindFirstChild("Live"), `{id} did not mount its demo boundary`)
				local mounted = false
				for _, child in demo:GetChildren() do
					if not child:IsA("UIComponent") then
						mounted = true
					end
				end
				assert(mounted, `{id} did not mount its demo output`)
			end
			if id == "DiegeticScreen" or id == "cameraRig" then
				local page = assert(target:FindFirstChild("Page_" .. id, true))
				assert(page:FindFirstChild("SpatialDemo", true), `{id} did not mount SpatialDemo`)
				assert(page:FindFirstChild("EnterSpatialDemo", true), `{id} did not mount EnterSpatialDemo`)
			end
			for page, errors in lab.state.errors do
				for where, message in errors do
					refusals[page .. "/" .. where] = message
				end
			end
		end
		local failures: { string } = {}
		assert(lab.open("Button").ok, `lab.open('Button') failed: {lab.report().errors.page or "no page error"}`)
		assert(
			lab.configure("+reactive width (tap to change)").ok,
			`lab.configure('+reactive width (tap to change)') failed: {lab.report().errors.page or "no page error"}`
		)
		local page = assert(target:FindFirstChild("Page_Button", true))
		local playground = assert(page:FindFirstChild("Playground"))
		local live = assert(playground:FindFirstChild("Live"))
		local button = assert(live:FindFirstChildWhichIsA("GuiButton", true))
		for _, expected in { "220", "0", "140" } do
			activate(button)
			Verify.expect(lab.report().values.plainWidth):toBe(expected)
		end
		assert(
			lab.open("Composition").ok,
			`lab.open('Composition') failed: {lab.report().errors.page or "no page error"}`
		)
		local composition = assert(target:FindFirstChild("Page_Composition", true))
		local stripPlayground = assert(composition:FindFirstChild("Playground"))
		local strip = assert(stripPlayground:FindFirstChild("StripSettingsButton", true))
		activate(strip)
		Verify.expect(lab.report().values.stripSettingsOpen):toBe("true")
		activate(strip)
		Verify.expect(lab.report().values.stripSettingsOpen):toBe("false")
		assert(lab.open("Minimap").ok, `lab.open('Minimap') failed: {lab.report().errors.page or "no page error"}`)
		local mapPage = assert(target:FindFirstChild("Page_Minimap", true))
		local mapDemo = assert(mapPage:FindFirstChild("MinimapDemo", true))
		local function pressMap(name: string)
			local button = assert(mapDemo:FindFirstChild(name, true), name)
			activate(button)
		end
		pressMap("PauseMap")
		Verify.expect(lab.report().values.mapRunning):toBe("true")
		pressMap("PauseMap")
		Verify.expect(lab.report().values.mapRunning):toBe("false")
		pressMap("AdvanceMap")
		local advanced = lab.report().values.mapProgress
		if advanced == "0.15" then
			local trail: { string } = {}
			local at: Instance? = mapDemo:FindFirstChild("AdvanceMap", true)
			while at and at ~= mapPage do
				local shown = if at:IsA("GuiObject") then tostring(at.Visible) else "-"
				table.insert(trail, `{at.Name}:{at.ClassName}:{shown}`)
				at = at.Parent
			end
			local found: { string } = {}
			for _, node in mapDemo:GetDescendants() do
				if node.Name == "AdvanceMap" or string.find(node.Name, "^FacetFailed") then
					table.insert(found, node:GetFullName())
				end
			end
			local values: { string } = {}
			for name, value in lab.report().values do
				table.insert(values, `{name}={tostring(value)}`)
			end
			table.sort(values)
			error(
				`AdvanceMap did not move. trail {table.concat(trail, " < ")} | found {table.concat(found, ", ")} | {table.concat(
					values,
					" "
				)}`,
				0
			)
		end
		pressMap("OpenMap")
		assert(mapDemo:FindFirstChild("FullMap", true), "minimap full map did not open")
		local hud = assert(mapDemo:FindFirstChild("MinimapHUD", true))
		assert(hud:FindFirstChild("CourseArt", true), "minimap HUD art was removed during expansion")
		assert(mapDemo:FindFirstChild("MapZoom", true), "minimap zoom view missing")
		pressMap("CloseMap")
		Verify.expect(lab.report().values.mapProgress):toBe(advanced)
		assert(hud:FindFirstChild("CourseArt", true), "minimap HUD art missing after close")
		motion:set("normal")
		engine.environment.poke(
			VerifyRoblox.assertInstance(mapDemo),
			"AbsoluteSize",
			engine.types.Vector2.new(600, 460)
		)
		pressMap("OpenMap")
		for _ = 1, 60 do
			engine.heartbeat:Fire(1 / 60)
		end
		local expansion = assert(mapDemo:FindFirstChild("MapExpansion", true))
		assert(expansion:IsA("UIScale"))
		Verify.expect(expansion.Scale):toBe(1)
		pressMap("CloseMap")
		engine.heartbeat:Fire(1 / 60)
		assert(mapDemo:FindFirstChild("MapBoard", true), "closing removed map art before the animation finished")
		assert(expansion.Scale > 0 and expansion.Scale < 1, "closing map must shrink")
		for _ = 1, 60 do
			engine.heartbeat:Fire(1 / 60)
		end
		assert(mapDemo:FindFirstChild("FullMap", true) == nil, "closed map was not released after shrinking")
		motion:set("none")
		assert(
			lab.configure("radar=true").ok,
			`lab.configure('radar=true') failed: {lab.report().errors.page or "no page error"}`
		)
		mapDemo = assert(mapPage:FindFirstChild("MinimapDemo", true))
		pressMap("OpenMap")
		pressMap("RadarRange")
		pressMap("RadarHeading")
		pressMap("CloseMap")
		pressMap("OpenMap")
		Verify.expect(lab.report().values.mapRange):toBe("80")
		Verify.expect(lab.report().values.mapHeadingUp):toBe("true")
		pressMap("CloseMap")
		assert(
			lab.configure("expandable=false").ok,
			`lab.configure('expandable=false') failed: {lab.report().errors.page or "no page error"}`
		)
		mapDemo = assert(mapPage:FindFirstChild("MinimapDemo", true))
		assert(mapDemo:FindFirstChild("OpenMapSurface", true) == nil, "passive minimap has surface opener")
		assert(mapDemo:FindFirstChild("OpenMap", true) == nil, "passive minimap has open button")
		assert(mapDemo:FindFirstChild("MapFallback", true) == nil, "passive minimap has fallback button")
		local mapCommands = assert(mapDemo:FindFirstChild("MinimapCommands"))
		assert(mapCommands:IsA("InputContext"))
		Verify.expect(mapCommands.Enabled):toBe(false)
		for location, message in refusals do
			if location == "focusSection/helper" and message == "Facet UI.Button: unknown option 'width'." then
				t:attach("baseline-focusSection", "text/plain", location .. ": " .. message)
			else
				table.insert(failures, location .. ": " .. message)
			end
		end
		table.sort(failures)
		assert(#failures == 0, table.concat(failures, "\n"))
	end)
end
