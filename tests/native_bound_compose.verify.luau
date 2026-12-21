--!strict
local Verify = require("@verify/src/core")

type FacetModule = typeof(require("../src"))
type CoreModule = typeof(require("../src/vendor/compose/src/core"))
type RobloxModule = typeof(require("../src/vendor/compose/src/roblox"))
type DesignModule = typeof(require("../src/vendor/compose/src/design"))
type EditorModule = typeof(require("../src/vendor/compose/design-editor"))
type Callable = (...unknown) -> ...unknown

type Copy = {
	reads: { string },
	core: CoreModule,
	roblox: RobloxModule,
}

type Watched = {
	Facet: FacetModule,
	bundled: CoreModule,
	adopter: Copy,
	design: DesignModule,
	editor: () -> EditorModule,
	editorLoads: { number },
	facetReads: { string },
	calls: { string },
	counters: () -> { [string]: number },
	mounts: () -> number,
}

return function(verifyHarness: Verify.Harness)
	local FacetTypes = require("../src")
	local Loader = require("./lib/loader")
	local engines = require("./lib/native_engine")

	local function tripwire(module: { [string]: unknown }, prefix: string, calls: { string }, seen: { [unknown]: true })
		seen[module] = true
		for key, value in module do
			if type(value) == "function" then
				local original = value :: Callable
				local function wrapped(...)
					table.insert(calls, prefix .. key)
					return original(...)
				end
				module[key] = wrapped
			elseif type(value) == "table" and not table.isfrozen(value) and not seen[value] then
				tripwire(value :: { [string]: unknown }, prefix .. key .. ".", calls, seen)
			end
		end
	end

	local function watched(): Watched
		local facetReads: { string } = {}
		local gameReads: { string } = {}
		local facetLoader = Loader.new(nil, function(path: string)
			table.insert(facetReads, path)
		end)
		local gameLoader = Loader.new(nil, function(path: string)
			table.insert(gameReads, path)
		end)
		local Facet = facetLoader.require("src") :: FacetModule
		local bundled = facetLoader.require("src/vendor/compose/src/core") :: CoreModule
		local bundledRoblox = facetLoader.require("src/vendor/compose/src/roblox") :: RobloxModule
		local counters, mounts = bundled.readWorkCounters, bundled.outstandingMounts
		bundled.setWorkCounters(true)
		bundled.resetWorkCounters()
		local calls: { string } = {}
		local seen: { [unknown]: true } = {}
		tripwire((bundled :: unknown) :: { [string]: unknown }, "Compose.", calls, seen)
		tripwire((bundledRoblox :: unknown) :: { [string]: unknown }, "Roblox.", calls, seen)
		local editorLoads: { number } = {}
		return {
			Facet = Facet,
			bundled = bundled,
			adopter = {
				reads = gameReads,
				core = gameLoader.require("src/vendor/compose/src/core") :: CoreModule,
				roblox = gameLoader.require("src/vendor/compose/src/roblox") :: RobloxModule,
			},
			design = gameLoader.require("src/vendor/compose/src/design") :: DesignModule,
			editor = function(): EditorModule
				table.insert(editorLoads, 1)
				return gameLoader.require("src/vendor/compose/design-editor") :: EditorModule
			end,
			editorLoads = editorLoads,
			facetReads = facetReads,
			calls = calls,
			counters = function(): { [string]: number }
				return (counters() :: unknown) :: { [string]: number }
			end,
			mounts = mounts,
		}
	end

	local function editorReads(reads: { string }): { string }
		local found: { string } = {}
		for _, path in reads do
			if string.find(path, "design-editor", 1, true) ~= nil then
				table.insert(found, path)
			end
		end
		return found
	end

	local function exercise(world: Watched, Bound: FacetModule, withDesign: boolean)
		local engine = engines.new()
		local core = world.adopter.core
		local runtime = world.adopter.roblox.createRuntime(engine)
		local app = Bound.app({
			runtime = runtime,
			types = engine.types,
			parent = engine.new("Folder"),
			guiService = engine.new("GuiService"),
		})
		local defined = Bound.themes.define(Bound.themes.neutralPackage())
		Verify.expect(defined ~= nil):toBe(true)
		local amount = core.cell(3)
		local enabled = core.cell(true)
		local tint = core.cell(engine.types.Color3.new(1, 0, 0))
		local made: { unknown } = {}
		app.mount(function()
			local UI = app.UI
			local followed = UI.follow(tint, "quick")
			table.insert(made, followed)
			return UI.VStack {
				UI.Text { text = "Bound" },
				UI.Button { label = "Continue" },
				UI.Toggle { label = "Enabled", value = enabled },
				UI.Slider { value = amount, min = 0, max = 10 },
				UI.ScrollView { UI.Text { text = "Row" } },
			}
		end)
		local close = app.presentAnchored(function(UI: FacetTypes.Controls): Instance
			return UI.Button { label = "Anchored" }
		end, { source = { rect = { x = 10, y = 10, w = 20, h = 20 } }, modal = false })
		local toast = app.presentToast(function(UI: FacetTypes.Controls): Instance
			return UI.Text { text = "Toast" }
		end, nil)
		amount:set(7)
		enabled:set(false)
		tint:set(engine.types.Color3.new(0, 1, 0))
		if withDesign then
			local kit = Bound.design()
			Verify.expect(kit.Design):toBe(world.design)
			local library = kit.library({ UI = app.UI, types = engine.types })
			local document = kit.Design.document.new("Bound", library, "Toggle")
			app.mount(function()
				local rendered = kit.Design.render(document, library)
				return rendered :: Instance
			end, { name = "Design" })
		end
		toast.dismiss()
		close()
		for _, value in made do
			Verify.expect(core.isValue(value)):toBe(true)
		end
		app.dispose()
		runtime:dispose()
	end

	local function expectUntouched(world: Watched)
		Verify.expect(table.concat(world.calls, ", ")):toBe("")
		for name, count in world.counters() do
			Verify.expect(`{name} = {count}`):toBe(`{name} = 0`)
		end
		Verify.expect(world.mounts()):toBe(0)
	end

	verifyHarness:suite("a game that binds its own Compose", function()
		verifyHarness:case("runs no function and makes no state in the bundled Compose", function()
			local world = watched()
			local Bound = world.Facet.bind(world.adopter.core, world.adopter.roblox)
			Verify.expect(Bound.Compose):toBe(world.adopter.core)
			exercise(world, Bound, false)
			expectUntouched(world)
		end)

		verifyHarness:case("uses the game's Design module and builds designs in the game's Compose", function()
			local world = watched()
			local Bound = world.Facet.bind(world.adopter.core, world.adopter.roblox, {
				design = world.design,
				editor = world.editor,
			})
			exercise(world, Bound, true)
			expectUntouched(world)
			Verify.expect(#world.editorLoads):toBe(0)
			Verify.expect(table.concat(editorReads(world.facetReads), ", ")):toBe("")
			Verify.expect(table.concat(editorReads(world.adopter.reads), ", ")):toBe("")
		end)

		verifyHarness:case("loads the Design editor only through the editor function", function()
			local world = watched()
			local designOnly = world.Facet.bind(world.adopter.core, world.adopter.roblox, { design = world.design })
			local ok, problem = pcall(function()
				designOnly.composeDesign()
			end)
			Verify.expect(ok):toBe(false)
			Verify.expect(string.find(tostring(problem), "editor = function", 1, true) ~= nil):toBe(true)
			Verify.expect(table.concat(editorReads(world.facetReads), ", ")):toBe("")
			local invalid = pcall(world.Facet.bind, world.adopter.core, world.adopter.roblox, { design = {} } :: never)
			Verify.expect(invalid):toBe(false)
		end)

		verifyHarness:case("opens the Design editor that the authoring host supplies", function()
			local world = watched()
			local missing, problem = pcall(function()
				world.Facet.composeDesign()
			end)
			Verify.expect(missing):toBe(false)
			Verify.expect(string.find(tostring(problem), "Facet.designEditor(function()", 1, true) ~= nil):toBe(true)
			world.Facet.designEditor(world.editor)
			Verify.expect(world.Facet.composeDesign().name):toBe("Facet")
			Verify.expect(#world.editorLoads):toBe(1)
			local designOnly = world.Facet.bind(world.adopter.core, world.adopter.roblox, { design = world.design })
			designOnly.designEditor(world.editor)
			Verify.expect(designOnly.composeDesign().name):toBe("Facet")
			Verify.expect(#world.editorLoads):toBe(2)
			local bound = world.Facet.bind(
				world.adopter.core,
				world.adopter.roblox,
				{ design = world.design, editor = world.editor }
			)
			Verify.expect(bound.composeDesign().name):toBe("Facet")
			Verify.expect(#world.editorLoads):toBe(3)
		end)

		verifyHarness:case("refuses a Compose whose version is outside the line Facet is built against", function()
			local world = watched()
			local built = world.Facet.COMPOSE_VERSION
			Verify.expect(built):toBe(world.adopter.core.version)
			local major, minor, patch = string.match(built, "^(%d+)%.(%d+)%.(%d+)$")
			local function attempt(version: string?): (boolean, string)
				local copy = (table.clone(world.adopter.core) :: unknown) :: { [string]: unknown }
				copy.version = version
				local ok, failure = pcall(world.Facet.bind, copy :: never, world.adopter.roblox, nil)
				return ok, if ok then "" else tostring(failure)
			end
			Verify.expect((attempt(built))):toBe(true)
			Verify.expect((attempt(`{major}.{minor}.{assert(tonumber(patch)) + 1}`))):toBe(true)
			local newer = `{major}.{assert(tonumber(minor)) + 1}.0`
			local okNewer, newerFailure = attempt(newer)
			Verify.expect(okNewer):toBe(false)
			Verify.expect(string.find(newerFailure, `this Compose is version {newer}`, 1, true) ~= nil)
				:toBeTrueWith(newerFailure)
			Verify.expect(string.find(newerFailure, `built against Compose {built}`, 1, true) ~= nil)
				:toBeTrueWith(newerFailure)
			Verify.expect(string.find(newerFailure, "vendor/compose/src", 1, true) ~= nil):toBeTrueWith(newerFailure)
			local okOlder, olderFailure = attempt(`{major}.{assert(tonumber(minor)) - 1}.99`)
			Verify.expect(okOlder):toBe(false)
			Verify.expect(string.find(olderFailure, "this Compose is version", 1, true) ~= nil)
				:toBeTrueWith(olderFailure)
			local okMissing, missingFailure = attempt(nil)
			Verify.expect(okMissing):toBe(false)
			Verify.expect(string.find(missingFailure, "reports no version", 1, true) ~= nil)
				:toBeTrueWith(missingFailure)
			expectUntouched(world)
		end)

		verifyHarness:case("builds the default instance on first use from the bundled Compose", function()
			local world = watched()
			Verify.expect(world.Facet.VERSION ~= ""):toBe(true)
			world.Facet.bind(world.adopter.core, world.adopter.roblox)
			expectUntouched(world)
			Verify.expect(world.Facet.Compose):toBe(world.bundled)
			Verify.expect(table.isfrozen(world.Facet)):toBe(true)
			local keys = 0
			for _ in (world.Facet :: unknown) :: { [string]: unknown } do
				keys += 1
			end
			Verify.expect(keys > 20):toBe(true)
		end)
	end)
end
