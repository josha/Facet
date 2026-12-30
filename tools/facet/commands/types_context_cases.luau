--!strict
local Verify = require("@verify/src/core")
local Analyzer = require("../lib/analyzer")
local Files = require("../lib/files")
local Generator = require("../lib/engine_generator")
local Hash = require("../lib/hash")
local Json = require("../lib/json")
local Run = require("../lib/run")
local Analysis = require("./types_analysis")
local ProbesPart = require("./types_probes")
local Stages = require("./types_stages")
local SourceCases = require("./types_source_cases")

local ARTIFACTS = Analysis.ARTIFACTS
local uniqueName = Analysis.uniqueName
local lutePin = Analysis.lutePin
local matchesLutePin = Analysis.matchesLutePin
local aliasProblem = Analysis.aliasProblem
local luteRun = ProbesPart.luteRun
local PROBE_HEADER = ProbesPart.PROBE_HEADER
local probeSource = ProbesPart.probeSource
local pinned = Stages.pinned
local prepare = Stages.prepare
local diagnostic = SourceCases.diagnostic
local FIXTURE_FILES = SourceCases.FIXTURE_FILES
local robloxRun = SourceCases.robloxRun
local fileList = SourceCases.fileList

local function registerContexts(harness: Verify.Harness, prefix: string, idPrefix: string): ()
	harness:case(prefix .. "projects cover mapped and unmapped files in both security contexts", {
		id = idPrefix .. "projects cover mapped and unmapped files in both security contexts",
		run = function(test: Verify.Context): ()
			local runs = Analyzer.plan(FIXTURE_FILES, {
				{
					project = "default.project.json",
					name = "project-abc",
					sourcemap = "artifacts/verify/types/project-abc.sourcemap.json",
					mapped = { "src/a.luau", "tools/design_playground/a.luau", "elsewhere/b.luau" },
				},
			})
			local covered: { string } = {}
			local contexts: { string } = {}
			for _, planned in runs do
				table.move(planned.targets, 1, #planned.targets, #covered + 1, covered)
				table.insert(
					contexts,
					("%s/%s"):format(tostring(planned.project), if planned.plugin then "plugin" else "game")
				)
			end
			table.sort(covered)
			local expected = table.clone(FIXTURE_FILES)
			table.sort(expected)
			Verify.expect(covered):toEqual(expected)
			Verify.expect(contexts):toEqual({ "default.project.json/game", "default.project.json/plugin", "nil/game" })
			Verify.expect(runs[1] and runs[1].extra[1])
				:toBe("--sourcemap=artifacts/verify/types/project-abc.sourcemap.json")
		end,
	})
	harness:case(prefix .. "Lute runtime files are analyzed in their own context", {
		id = idPrefix .. "Lute runtime files are analyzed in their own context",
		run = function(test: Verify.Context): ()
			local roblox, lute = Analyzer.partition({
				"src/a.luau",
				"tools/facet/init.luau",
				"tests/lute/worker.luau",
				"tests/a.verify.luau",
				"tools/facet/commands/studio.luau",
				"tools/facet/lib/studio_docs_search.luau",
				"bench/perf_runner.luau",
				".lpm/verify@fixture/src/lute/host.luau",
				".lpm/verify@fixture/src/core/init.luau",
				".lpm/verify@fixture/tools/studio-worker.luau",
			})
			Verify.expect(roblox):toEqual({
				"src/a.luau",
				"tests/a.verify.luau",
				"tools/facet/lib/studio_docs_search.luau",
				"bench/perf_runner.luau",
				".lpm/verify@fixture/src/core/init.luau",
			})
			Verify.expect(lute):toEqual({
				"tools/facet/init.luau",
				"tests/lute/worker.luau",
				"tools/facet/commands/studio.luau",
				".lpm/verify@fixture/src/lute/host.luau",
				".lpm/verify@fixture/tools/studio-worker.luau",
			})
		end,
	})
	harness:case(prefix .. "the Lute context blocks only first-party diagnostics", {
		id = idPrefix .. "the Lute context blocks only first-party diagnostics",
		run = function(test: Verify.Context): ()
			local lute = luteRun({ "tools/facet/init.luau", ".lpm/verify@fixture/src/lute/host.luau" })
			local diagnostics = {
				diagnostic("tools/facet/init.luau"),
				diagnostic(".lpm/verify@fixture/src/lute/host.luau"),
				diagnostic(".lpm/verify@fixture/src/core/execution.luau"),
				diagnostic("C:/Users/someone/.lute/typedefs/1.0.1/std/path/win32/init.luau"),
				diagnostic("/home/runner/.lute/typedefs/1.0.1/lute/time.luau"),
			}
			local public = Analyzer.classify(lute, diagnostics, true, {})
			local focused =
				Analyzer.classify(lute, diagnostics, false, { [".lpm/verify@fixture/src/lute/host.luau"] = true })
			local robloxPublic = Analyzer.classify(robloxRun({}), {
				diagnostic("src/vendor/x.luau"),
				diagnostic("C:/Users/someone/.lute/typedefs/1.0.1/std/path/win32/init.luau"),
			}, true, {})
			Verify.expect(fileList(public.owned)):toEqual({ "tools/facet/init.luau:2" })
			Verify.expect(#public.external):toBe(4)
			Verify.expect(fileList(focused.owned)):toEqual({ ".lpm/verify@fixture/src/lute/host.luau:2" })
			Verify.expect(#robloxPublic.owned):toBe(1)
			Verify.expect(#robloxPublic.external):toBe(1)
		end,
	})
	harness:case(prefix .. "a diagnostic owned in one context is not also a dependency diagnostic", {
		id = idPrefix .. "a diagnostic owned in one context is not also a dependency diagnostic",
		run = function(test: Verify.Context): ()
			local shared = diagnostic(".lpm/verify@fixture/src/core/execution.luau")
			local merged = Analyzer.merge({
				{ owned = {}, external = { shared, diagnostic("C:/x.luau") } },
				{ owned = { shared, shared }, external = {} },
			})
			Verify.expect(fileList(merged.owned)):toEqual({ ".lpm/verify@fixture/src/core/execution.luau:2" })
			Verify.expect(fileList(merged.external)):toEqual({ "C:/x.luau:2" })
		end,
	})
	harness:case(prefix .. "analyzer paths normalize to repository-relative forward slashes", {
		id = idPrefix .. "analyzer paths normalize to repository-relative forward slashes",
		run = function(test: Verify.Context): ()
			local root = "C:/git/Facet/worktree"
			Verify.expect(Analyzer.relative("tools\\facet\\init.luau", root)):toBe("tools/facet/init.luau")
			Verify.expect(Analyzer.relative("c:\\git\\Facet\\worktree\\src\\a.luau", root)):toBe("src/a.luau")
			Verify.expect(Analyzer.relative("\\\\?\\C:\\git\\Facet\\worktree\\src\\a.luau", root)):toBe("src/a.luau")
			Verify.expect(Analyzer.relative("../../../Users/user/.lute/typedefs/1.0.1/std/fs.luau", root))
				:toBe("C:/Users/user/.lute/typedefs/1.0.1/std/fs.luau")
			Verify.expect(Analyzer.relative("../../../../t:/fixture/samples/a.luau", root))
				:toBe("t:/fixture/samples/a.luau")
			Verify.expect(Analyzer.relative("/repo/src/a.luau", "/repo")):toBe("src/a.luau")
			Verify.expect(Analyzer.relative("/Repo/src/a.luau", "/repo")):toBe("/Repo/src/a.luau")
			Verify.expect(Analyzer.withoutVerbatimPrefix("\\\\?\\C:\\repo\\src\\init.luau"))
				:toBe("C:\\repo\\src\\init.luau")
			Verify.expect(Analyzer.withoutVerbatimPrefix("/repo/src/init.luau")):toBe("/repo/src/init.luau")
			Verify.expect(Analyzer.isFirstParty("C:/Users/user/x.luau")):toBe(false)
			Verify.expect(Analyzer.isFirstParty("tools/facet/x.luau")):toBe(true)
		end,
	})
	harness:case(prefix .. "analyzer output with CRLF, log lines, project labels and lint kinds parses", {
		id = idPrefix .. "analyzer output with CRLF, log lines, project labels and lint kinds parses",
		run = function(test: Verify.Context): ()
			local output = table.concat({
				"[WARN] No definitions file provided by client",
				"tools/facet/a.luau(4,2): TypeError: Expected this to be",
				"\t'string'",
				"[INFO] Loading Luau configuration from c:\\repo\\.luaurc",
				"but got 'number'",
				"src/b.luau [game](7,3): SyntaxError: Expected identifier",
				"src/c.luau(1,1): LocalUnused: Variable 'x' is never used",
				"\tdetail",
				"src/d.lua(9,9): TypeError: legacy extension",
				"src/d.lua(9,9): TypeError: legacy extension",
				"",
			}, "\r\n")
			local diagnostics = Analyzer.parse(output, "/repo")
			Verify.expect(fileList(diagnostics)):toEqual({ "tools/facet/a.luau:4", "src/b.luau:7", "src/d.lua:9" })
			Verify.expect(diagnostics[1] and diagnostics[1].message)
				:toBe("Expected this to be\n\t'string'\nbut got 'number'")
			Verify.expect(diagnostics[2] and diagnostics[2].kind):toBe("SyntaxError")
			Verify.expect(diagnostics[2] and diagnostics[2].column):toBe(3)
		end,
	})
	harness:case(prefix .. "long target lists split under the argument budget", {
		id = idPrefix .. "long target lists split under the argument budget",
		run = function(test: Verify.Context): ()
			local chunks = Analyzer.chunks({ "aaaa", "bbbb", "cccc", "dddd", "e" }, 15)
			local shapes: { string } = {}
			for _, chunk in chunks do
				table.insert(shapes, table.concat(chunk, ","))
			end
			Verify.expect(shapes):toEqual({ "aaaa,bbbb", "cccc,dddd", "e" })
			Verify.expect(#Analyzer.chunks({}, 10)):toBe(0)
			Verify.expect(Analyzer.chunks({ string.rep("x", 40) }, 10)[1]):toEqual({ string.rep("x", 40) })
		end,
	})
	harness:case(prefix .. "public probes cover every exported control in both constructor forms", {
		id = idPrefix .. "public probes cover every exported control in both constructor forms",
		run = function(test: Verify.Context): ()
			local names = Analyzer.publicNames(
				"UI.Button = make\nlocal UI = {}\nUI.Badge=1\nXUI.Hidden = 1\nUI.helper = 2\nUI.Button = again\nif UI.Label == nil then end"
			)
			local source, expected, count = probeSource({ "Badge", "Button", "helper" })
			local lines = string.split(source, "\n")
			Verify.expect(names):toEqual({ "Badge", "Button", "Label", "helper" })
			local first = #PROBE_HEADER + 1
			Verify.expect(lines[first]):toBe("UI.Badge(42)")
			Verify.expect(expected[first]):toBe("Badge: table required")
			Verify.expect(expected[first + 1]):toBe("Button: table required")
			Verify.expect(lines[first + 2]):toBe("UI.Button({ label = 42 })")
			Verify.expect(count):toBe(#lines - first)
			Verify.expect(Analyzer.named('local wrong: number = UI.Button({ label = "Save" })'))
				:toBe('local wrong: number = UI.Button({ label = "Save" }, "Typed")')
			Verify.expect(string.find(source, 'UI.ThisControlDoesNotExist("Typed")', 1, true) == nil)
				:toBeTrueWith("the unknown control gained a named form")
			Verify.expect(string.find(source, 'UI.Badge({ label = false }, "Typed")', 1, true) ~= nil)
				:toBeTrueWith("Badge has no named form")
			Verify.expect(Analyzer.named('UI.Button { label = ")", onActivate = function() save() end }'))
				:toBe('UI.Button({ label = ")", onActivate = function() save() end }, "Typed")')
		end,
	})
	harness:case(prefix .. "preflight rejects missing tools and mismatched pins before expensive checks", {
		id = idPrefix .. "preflight rejects missing tools and mismatched pins before expensive checks",
		run = function(test: Verify.Context): ()
			for _, broken in { "rojo", "stylua", "git", "bash", "wrong-version" } do
				local ok, problem = pcall(function(): boolean
					prepare(function(argv: { string }, _: Run.Options?): Run.Result
						return {
							ok = argv[1] ~= broken,
							code = if argv[1] == broken then 127 else 0,
							stdout = if broken == "wrong-version"
								then "0.0.0"
								elseif argv[1] == "rojo" then "Rojo " .. pinned("rojo")
								else "stylua " .. pinned("stylua"),
							stderr = "missing fixture tool",
							timedOut = false,
						}
					end)
					return true
				end)
				local expected = if broken == "wrong-version" then "differs from pin" else broken
				if ok or not string.find(tostring(problem), expected, 1, true) then
					error(`preflight accepted {broken}: {tostring(problem)}`, 0)
				end
			end
		end,
	})
	harness:case(prefix .. "Lute accepts the pinned nightly and base version reports", {
		id = idPrefix .. "Lute accepts the pinned nightly and base version reports",
		run = function(test: Verify.Context): ()
			local pin, base = "1.0.1-nightly.20261006", "1.0.1"
			Verify.expect(matchesLutePin(pin, pin, base)):toBeTrueWith("the pinned nightly was refused")
			Verify.expect(matchesLutePin(base, pin, base)):toBeTrueWith("the base version was refused")
			Verify.expect(not matchesLutePin("1.0.0", pin, base)):toBeTrueWith("a different base version was accepted")
			Verify.expect(not matchesLutePin("1.0.1-nightly.20261007", pin, base))
				:toBeTrueWith("a different nightly was accepted")
		end,
	})
	harness:case(prefix .. "the Lute typedef pin follows rokit.toml and .luaurc", {
		id = idPrefix .. "the Lute typedef pin follows rokit.toml and .luaurc",
		run = function(test: Verify.Context): ()
			local pin, base =
				lutePin('[tools]\nrojo = "rojo-rbx/rojo@7.7.0"\nlute = "luau-lang/lute@1.0.1-nightly.20261006"\n')
			Verify.expect(pin):toBe("1.0.1-nightly.20261006")
			Verify.expect(base):toBe("1.0.1")
			Verify.expect(
				aliasProblem(
					Json.decode(
						'{"aliases": {"std": "~/.lute/typedefs/1.0.1/std", "lute": "~/.lute/typedefs/1.0.1/lute"}}'
					),
					"1.0.1"
				)
			):toBe(nil)
			Verify.expect(
				aliasProblem(Json.decode('{"aliases": {"std": "~/.lute/typedefs/1.0.0/std"}}'), "1.0.1") ~= nil
			)
				:toBeTrueWith("a stale alias was accepted")
		end,
	})
	harness:case(prefix .. "engine types map Enum, ContentId and any", {
		id = idPrefix .. "engine types map Enum, ContentId and any",
		run = function(test: Verify.Context): ()
			Verify.expect(Generator.nativeType("EnumFont")):toBe("Enum.Font")
			Verify.expect(Generator.nativeType("EnumItem")):toBe("EnumItem")
			Verify.expect(Generator.nativeType("{ EnumKeyCode }?")):toBe("{ Enum.KeyCode }?")
			Verify.expect(Generator.nativeType("ContentId | any")):toBe("string | unknown")
			Verify.expect(Generator.nativeType("anything | Enumerate")):toBe("anything | Enumerate")
		end,
	})
	harness:case(prefix .. "engine types generate props, signals, aliases, observers and the host", {
		id = idPrefix .. "engine types generate props, signals, aliases, observers and the host",
		run = function(test: Verify.Context): ()
			local definitions = table.concat({
				"declare extern type Instance with",
				"\tName: string",
				"\tParent: Instance?",
				"\tChanged: RBXScriptSignal<(string)>",
				"end",
				"declare extern type GuiObject extends Instance with",
				"\tVisible: boolean",
				"\tSize: UDim2",
				"\tSize: UDim2",
				"\tAbsoluteSize: Vector2",
				"\tInputBegan: RBXScriptSignal<(InputObject, EnumUserInputState, any)>",
				"end",
				"declare extern type Frame extends GuiObject with",
				"\tStyle: EnumFrameStyle",
				"end",
				"",
			}, "\n")
			local schema: Generator.Schema = {
				Instance = { writable = { "Name", "Parent" } },
				GuiObject = { writable = { "Visible", "Size" } },
				Frame = { writable = { "Style" } },
			}
			local text, ordered = Generator.generate(definitions, schema, { "Frame", "GuiObject" })
			local lines = string.split(text, "\n")
			local function has(line: string): ()
				Verify.expect(table.find(lines, line) ~= nil):toBeTrueWith("missing line: " .. line)
			end
			Verify.expect(ordered):toEqual({ "Instance", "GuiObject", "Frame" })
			has("export type ValueBoolean = Input<boolean>")
			has("export type ValueInstanceOptional = Input<Instance?>")
			has("\tStyle: Input<Enum.FrameStyle>?,")
			has("\tParent: (ValueInstanceOptional | StaticValue)?,")
			has("\tChanged: ((string) -> ())?,")
			has("\tInputBegan: ((InputObject, Enum.UserInputState, unknown) -> ())?,")
			has("\tAttributes: Attributes?,")
			has('\tFrame: Root<"Frame", Frame> & FrameFields,')
			has('export type FrameNativeProps = index<Natives, "FrameNativeProps">')
			has('export type FrameProps = index<Natives, "FrameProps">')
			has("\tFrame: NamedConstructor<FrameNativeProps, Frame>,")
			has("\tAbsoluteSize: ((GuiObject) -> Compose.ReadOnlyValue<Vector2>),")
			has("\tParent: ((Instance) -> Compose.ReadOnlyValue<Instance?>),")
			Verify.expect(string.find(text, "InstanceNativeProps", 1, true) == nil)
				:toBeTrueWith("an unselected class was exported")
			Verify.expect(table.find(lines, "\tGuiObject: Constructor<GuiObjectNativeProps, GuiObject>,") == nil)
				:toBeTrueWith("the abstract GuiObject gained a constructor")
			Verify.expect(lines[#lines - 1]):toBe("return {}")
		end,
	})
	harness:case(prefix .. "creator-docs metadata keeps writable, non-read-only properties", {
		id = idPrefix .. "creator-docs metadata keeps writable, non-read-only properties",
		run = function(test: Verify.Context): ()
			local yaml = table.concat({
				"name: Frame",
				"properties:",
				"  - name: Frame.Style",
				"    security:",
				"      read: None",
				"      write: None",
				"",
				"  - name: Frame.Locked",
				"    security:",
				"      write: PluginSecurity",
				"  - name: Frame.Absolute",
				"    tags:",
				"      - ReadOnly",
				"    security:",
				"      write: None",
				"  - name: Frame.Alpha  ",
				"      write: None",
				"methods:",
				"  - name: Frame.Later",
				"      write: None",
				"",
			}, "\r\n")
			local directory = Files.join(ARTIFACTS, uniqueName("creator-docs-"))
			local file = Files.join(directory, "content/en-us/reference/engine/classes/Frame.yaml")
			Files.write(file, yaml)
			local ok, metadata = pcall(Generator.metadata, directory, { "Frame" })
			Files.remove(directory)
			if not ok then
				error(tostring(metadata), 0)
			end
			local frame = Json.field(metadata, "Frame")
			Verify.expect(Json.strings(Json.field(frame, "writable")) or {}):toEqual({ "Alpha", "Style" })
			Verify.expect(Json.stringField(frame, "sha256")):toBe(Hash.sha256(yaml))
		end,
	})
end

return { registerContexts = registerContexts }
