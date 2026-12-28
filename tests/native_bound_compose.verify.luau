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
	check: typeof(require("../src/ui/compose_version")),
	environmentOf: typeof(require("./lib/fenv")),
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
			check = facetLoader.require("src/ui/compose_version") :: typeof(require("../src/ui/compose_version")),
			environmentOf = facetLoader.require("tests/lib/fenv") :: typeof(require("./lib/fenv")),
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

		verifyHarness:case("refuses an older Compose and one with no version, and names bind in the message", function()
			local world = watched()
			local built = world.Facet.COMPOSE_VERSION
			Verify.expect(built):toBe(world.adopter.core.version)
			local major, minor, patch = string.match(built, "^(%d+)%.(%d+)%.(%d+)$")
			local function attempt(version: string?): (boolean, string)
				local copy = (table.clone(world.adopter.core) :: unknown) :: { [string]: unknown }
				copy.version = version
				local ok, failure = pcall(function(): FacetModule
					return world.Facet.bind(copy :: never, world.adopter.roblox)
				end)
				return ok, if ok then "" else tostring(failure)
			end
			Verify.expect((attempt(built))):toBe(true)
			Verify.expect((attempt(`{major}.{minor}.{assert(tonumber(patch)) + 1}`))):toBe(true)
			local oldest, older = "0.9.0", "0.8.99"
			Verify.expect((attempt(oldest))):toBe(true)
			local okOlder, olderFailure = attempt(older)
			Verify.expect(okOlder):toBe(false)
			for _, part in
				{
					`Facet.bind: the Compose given to bind is version {older}, older than Compose {oldest}`,
					`the oldest that Facet {world.Facet.VERSION} runs on`,
					`Give bind Compose {oldest} or newer`,
					`pin compose rev "v{built}" in pkg.luau`,
				}
			do
				Verify.expect(string.find(olderFailure, part, 1, true) ~= nil):toBeTrueWith(olderFailure)
			end
			Verify.expect(string.find(olderFailure, "native_bound_compose", 1, true) ~= nil):toBeTrueWith(olderFailure)
			local okMissing, missingFailure = attempt(nil)
			Verify.expect(okMissing):toBe(false)
			Verify.expect(
				string.find(
					missingFailure,
					"the Compose given to bind reports no version, so it is older than",
					1,
					true
				) ~= nil
			):toBeTrueWith(missingFailure)
			expectUntouched(world)
		end)

		verifyHarness:case("warns once for a newer Compose release line and goes on", function()
			local world = watched()
			local built = world.Facet.COMPOSE_VERSION
			local major, minor = string.match(built, "^(%d+)%.(%d+)%.")
			local env = world.environmentOf(world.check)
			local warnings: { string } = {}
			env.warn = function(message: string)
				table.insert(warnings, message)
			end
			local function bound(version: string): FacetModule
				local copy = (table.clone(world.adopter.core) :: unknown) :: { [string]: unknown }
				copy.version = version
				return world.Facet.bind(copy :: never, world.adopter.roblox)
			end
			local newerMinor = `{major}.{assert(tonumber(minor)) + 1}.0`
			local newerMajor = `{assert(tonumber(major)) + 1}.0.0`
			Verify.expect(bound(newerMinor).VERSION):toBe(world.Facet.VERSION)
			Verify.expect(#warnings):toBe(1)
			for _, part in
				{
					`the Compose given to bind is version {newerMinor}`,
					`the Compose {built} that Facet {world.Facet.VERSION} is tested with`,
					"Facet continues",
				}
			do
				Verify.expect(string.find(warnings[1], part, 1, true) ~= nil):toBeTrueWith(warnings[1])
			end
			bound(newerMinor)
			Verify.expect(#warnings):toBe(1)
			Verify.expect(bound(newerMajor).VERSION):toBe(world.Facet.VERSION)
			Verify.expect(#warnings):toBe(2)
			Verify.expect(string.find(warnings[2], newerMajor, 1, true) ~= nil):toBeTrueWith(warnings[2])
			bound(built)
			Verify.expect(#warnings):toBe(2)
			expectUntouched(world)
		end)

		verifyHarness:case("goes on with a newer Compose when the host has no warn", function()
			local world = watched()
			local built = world.Facet.COMPOSE_VERSION
			local major, minor = string.match(built, "^(%d+)%.(%d+)%.")
			local newer = `{major}.{assert(tonumber(minor)) + 1}.0`
			local env = world.environmentOf(world.check)
			local function verdict(version: string): string
				return world.check(version, "0.9.0", built, world.Facet.VERSION, false, 1)
			end
			local inherited = assert(getmetatable(env)).__index
			setmetatable(env, {
				__index = function(_, key: string): unknown
					return if key == "warn" then nil else inherited[key]
				end,
			})
			env.warn = nil
			Verify.expect(env.warn):toBe(nil)
			Verify.expect(verdict(built)):toBe("ok")
			Verify.expect(verdict(newer)):toBe("newer")
			local warnings: { string } = {}
			env.warn = function(message: string)
				table.insert(warnings, message)
			end
			Verify.expect(verdict(newer)):toBe("newer")
			Verify.expect(#warnings):toBe(1)
			expectUntouched(world)
		end)

		verifyHarness:case("names the mounted Compose, not bind, when the default table meets an older one", function()
			local world = watched()
			local mounted = (world.bundled :: unknown) :: { [string]: unknown }
			local real = mounted.version
			Verify.expect(world.Facet.COMPOSE_VERSION):toBe(real)
			mounted.version = "0.8.12"
			local function read(): unknown
				return world.Facet.themes
			end
			local ok, failure = pcall(read)
			Verify.expect(ok):toBe(false)
			local text = tostring(failure)
			Verify.expect(
				string.find(
					text,
					"Facet: the Compose mounted at vendor/compose/src is version 0.8.12, older than",
					1,
					true
				) ~= nil
			):toBeTrueWith(text)
			Verify.expect(string.find(text, "Mount Compose", 1, true) ~= nil):toBeTrueWith(text)
			Verify.expect(string.find(text, "Facet.bind", 1, true)):toBe(nil)
			Verify.expect(string.find(text, "native_bound_compose", 1, true) ~= nil):toBeTrueWith(text)
			Verify.expect(string.find(text, "src/init", 1, true)):toBe(nil)
			mounted.version = nil
			local missing, missingFailure = pcall(read)
			Verify.expect(missing):toBe(false)
			Verify.expect(
				string.find(tostring(missingFailure), "mounted at vendor/compose/src reports no version", 1, true)
					~= nil
			)
				:toBeTrueWith(tostring(missingFailure))
			mounted.version = real
			Verify.expect(world.Facet.Compose):toBe(world.bundled)
		end)

		verifyHarness:case("compares the major, minor and patch numbers as numbers", function()
			local world = watched()
			world.environmentOf(world.check).warn = function() end
			local function verdict(found: unknown, minimum: string, tested: string): string
				local ok, result = pcall(world.check, found, minimum, tested, "9.9.9", true, 2)
				if ok then
					return tostring(result)
				end
				local text = tostring(result)
				return if string.find(text, "reports no version", 1, true)
					then "missing"
					elseif
						string.find(text, `is version {tostring(found)}, older than Compose {minimum}`, 1, true)
					then "older"
					else text
			end
			for _, row in
				{
					{ "1.2.3", "1.2.3", "1.2.3", "ok" },
					{ "1.2.4", "1.2.3", "1.2.3", "ok" },
					{ "1.2.2", "1.2.3", "1.2.3", "older" },
					{ "1.1.9", "1.2.3", "1.2.3", "older" },
					{ "0.9.9", "1.2.3", "1.2.3", "older" },
					{ "1.10.0", "1.9.5", "1.9.5", "newer" },
					{ "1.3.0", "1.2.3", "1.2.3", "newer" },
					{ "2.0.0", "1.2.3", "1.2.3", "newer" },
					{ "2.0.0", "1.9.9", "2.1.0", "ok" },
					{ "1.2.10", "1.2.9", "1.2.9", "ok" },
					{ "1.2.3", "1.2.0", "1.4.0", "ok" },
					{ "1.2.3-rc.1", "1.2.3", "1.2.3", "ok" },
					{ "1.2", "1.2.3", "1.2.3", "missing" },
					{ "v1.2.3", "1.2.3", "1.2.3", "missing" },
					{ "", "1.2.3", "1.2.3", "missing" },
				}
			do
				Verify.expect(`{row[1]} against {row[2]}/{row[3]}: {verdict(row[1], row[2], row[3])}`)
					:toBe(`{row[1]} against {row[2]}/{row[3]}: {row[4]}`)
			end
			Verify.expect(verdict(nil, "1.2.3", "1.2.3")):toBe("missing")
			Verify.expect(verdict(9, "1.2.3", "1.2.3")):toBe("missing")
		end)

		verifyHarness:case("loads the optional modules only for a screen that uses them", function()
			local reads: { string } = {}
			local F = Loader.new(nil, function(path: string)
				table.insert(reads, path)
			end).require("src") :: FacetModule
			local engine = engines.new()
			local runtime = F.Roblox.createRuntime(engine)
			local app = F.app({
				runtime = runtime,
				types = engine.types,
				parent = engine.new("Folder"),
				guiService = engine.new("GuiService"),
			})
			local function loaded(part: string): boolean
				for _, path in reads do
					if string.find(path, part, 1, true) ~= nil then
						return true
					end
				end
				return false
			end
			local OPTIONAL = { "ui/compose_version", "ui/gameplay_input", "src/headless" }
			app.mount(function(): Instance
				local UI = app.UI
				local env = UI.environment()
				Verify.expect(env.ownsInput:peek()):toBe(false)
				return UI.VStack {
					UI.Text { text = "Plain" },
					UI.Button { label = "Go" },
					UI.TextInput { value = F.Compose.cell("") },
				}
			end)
			Verify.expect(loaded("ui/environment")):toBe(true)
			for _, part in OPTIONAL do
				Verify.expect(not loaded(part)):toBeTrueWith(part .. " loaded for a screen that does not use it")
			end
			app.mount(function(): Instance
				local UI = app.UI
				UI.gameplayInput(function() end)
				return UI.VStack {}
			end, { name = "Uses" })
			Verify.expect(loaded("ui/gameplay_input")):toBe(true)
			Verify.expect(loaded("ui/compose_version")):toBe(false)
			Verify.expect(loaded("src/headless")):toBe(false)
			app.dispose()
			runtime:dispose()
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
