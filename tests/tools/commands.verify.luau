--!strict
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local Run = require("../../tools/facet/lib/run")
local Files = require("../../tools/facet/lib/files")
local Static = require("../../tools/facet/lib/static_findings")
local Analyzer = require("../../tools/facet/lib/analyzer")
local Lute = require("@verify/src/lute")
local system = require("@std/system")
local process = require("@std/process")

return function(harness: Verify.Harness)
	local test = Bdd.create(harness)
	local it, expect = test.it, test.expect

	it("test workers can fill the CPU budget and respect memory and explicit limits", function()
		local Policy = require("../../tools/facet/lib/gate")
		local gibibyte = 1024 ^ 3
		expect(Policy.workerCount(3, 16 * gibibyte, 100)):toBe(3)
		expect(Policy.workerCount(4, 16 * gibibyte, 100)):toBe(4)
		expect(Policy.workerCount(1, 16 * gibibyte, 100)):toBe(1)
		expect(Policy.workerCount(16, 64 * gibibyte, 100)):toBe(8)
		expect(Policy.workerCount(16, 4 * gibibyte, 100)):toBe(1)
		expect(Policy.workerCount(16, 64 * gibibyte, 3)):toBe(3)
		expect(Policy.workerCount(3, 16 * gibibyte, 100, 4)):toBe(4)
		expect(Policy.workerCount(16, 4 * gibibyte, 100, 8)):toBe(1)
		local sources = { "native_fields", "native_collections", "container_transfer", "hud_timer" }
		local override = tonumber(process.env.FACET_TEST_WORKERS or "")
		expect(Policy.tests("host-worker-units", sources).workers):toBe(
			Policy.workerCount(system.threadCount(), system.totalMemory() * 1024 ^ 2, #sources, override)
		)
		for _, invalid in { 0, -1, 1.5, math.huge } do
			expect(function()
				Policy.workerCount(8, 16 * gibibyte, 100, invalid)
			end):toThrow("positive integer")
		end
	end)

	it("parallel map keeps input order, bounds concurrency and raises the earliest failure", function()
		local Parallel = require("../../tools/facet/lib/parallel")
		local task = require("@std/task")
		local active, peak = 0, 0
		local doubled = Parallel.map({ 5, 1, 4, 2, 3 }, 2, function(delay: number): number
			active += 1
			peak = math.max(peak, active)
			task.wait(delay * 0.01)
			active -= 1
			return delay * 2
		end)
		expect(doubled):toEqual({ 10, 2, 8, 4, 6 })
		expect(peak):toBe(2)
		expect(function()
			Parallel.map({ 1, 2, 3 }, 3, function(value: number): number
				task.wait((4 - value) * 0.01)
				error("failed " .. value, 0)
			end)
		end):toThrow("failed 1")
	end)

	it("the gate audits off-reference scenes and preserves reference timing", function()
		local Policy = require("../../tools/facet/lib/gate")
		for _, reference in { false, true } do
			local found = false
			for _, producer in Policy.draft(reference).producers do
				if producer.id == "perf" then
					found = true
					expect(producer.env):toEqual({ FACET_PERF_TIMING = tostring(reference) })
					expect(producer.argv):toEqual({ "lute", "run", "tools/facet", "perf", "run" })
					expect(producer.requires):toBe(nil)
				end
			end
			expect(found):toBe(true)
		end
	end)

	it("consumer type cache reuses only matching analyzer, definitions and configuration", function(_own, t)
		local sources: { [string]: string } = {
			["sample.luau"] = "--!strict\nlocal value: number = 1\n",
			["default.project.json"] = '{"tree":{"Shared":{"$path":"shared"}}}',
			["shared/model.luau"] = "return 1",
			["shared/default.project.json"] = '{"tree":{"External":{"$path":"../external"}}}',
			["external/model.luau"] = "return 1",
			["tools/typecheck/roblox.d.luau"] = "declare value: number",
			["tools/typecheck/roblox.lock.json"] = '{"analyzerVersion":"1.70.1"}',
			[".luaurc"] = '{"languageMode":"strict"}',
		}
		local version, available, analyses = "1.70.1", true, 0
		local function relative(file: string): string
			return Analyzer.relative(file, Files.cwd())
		end
		local fakeFiles = {
			absolute = Files.absolute,
			parent = Files.parent,
			normalize = Files.normalize,
			collapse = Files.collapse,
			cwd = Files.cwd,
			join = Files.join,
			walk = function(directory: string): { string }
				local found: { string } = {}
				local prefix = relative(directory) .. "/"
				for file in sources do
					if string.sub(file, 1, #prefix) == prefix then
						table.insert(found, string.sub(file, #prefix + 1))
					end
				end
				return found
			end,
			isFile = function(file: string): boolean
				return sources[relative(file)] ~= nil
			end,
			isDirectory = function(directory: string): boolean
				local prefix = relative(directory) .. "/"
				for file in sources do
					if string.sub(file, 1, #prefix) == prefix then
						return true
					end
				end
				return false
			end,
			read = function(file: string): string
				return (assert(sources[relative(file)], file))
			end,
			write = function(file: string, text: string)
				sources[file] = text
			end,
			temporaryDirectory = function(_: string): string
				return "scratch"
			end,
			remove = function(_: string) end,
		}
		local function capture(argv: { string }, _: Run.Options?): Run.Result
			if argv[2] == "--version" then
				return {
					ok = available,
					code = if available then 0 else 127,
					stdout = version .. "\n",
					stderr = "",
					timedOut = false,
				}
			end
			if argv[1] == "rojo" then
				sources[argv[#argv]] = "{}"
				return { ok = true, code = 0, stdout = "", stderr = "", timedOut = false }
			end
			analyses += 1
			return {
				ok = false,
				code = 1,
				stdout = `sample.luau(1,1): TypeError: planted-{analyses}`,
				stderr = "",
				timedOut = false,
			}
		end
		local fakeRun = { capture = capture }
		type Consumer = typeof(require("../../tools/facet/lib/consumer_types"))
		local loaded: Consumer? = nil
		local requireHost = require
		local loader = Lute.loader.new({
			hostPaths = {
				"tests/tools/register_consumer",
				"tools/facet/lib/analyzer",
				"tools/facet/lib/definitions",
				"tools/facet/lib/files",
				"tools/facet/lib/hash",
				"tools/facet/lib/json",
				"tools/facet/lib/run",
			},
			requireHost = function(module: string): unknown
				if module == "tests/tools/register_consumer" then
					return function(value: Consumer)
						loaded = value
					end
				end
				if module == "tools/facet/lib/files" then
					return fakeFiles
				end
				if module == "tools/facet/lib/run" then
					return fakeRun
				end
				if module == "tools/facet/lib/definitions" then
					return {
						resolve = function(_: string, file: string): string
							return file
						end,
					}
				end
				return requireHost("../../" .. module)
			end,
		})
		loader.require("tests/tools/consumer_probe.luau")
		local consumer = assert(loaded)
		local function checked(): { Analyzer.Diagnostic }
			local diagnostics, problem = consumer.check({ "sample.luau" }, "default.project.json", "new")
			t:expect(problem):toBe(nil)
			return assert(diagnostics)
		end
		t:expect(checked()[1].message):toBe("planted-1")
		t:expect(checked()[1].message):toBe("planted-1")
		t:expect(analyses):toBe(1)
		version = "1.68.0"
		local mismatch, problem = consumer.check({ "sample.luau" }, "default.project.json", "new")
		t:expect(mismatch):toBe(nil)
		t:expect(string.find(problem or "", "differs from the pinned toolchain", 1, true) ~= nil):toBe(true)
		available = false
		local missing, unavailable = consumer.check({ "sample.luau" }, "default.project.json", "new")
		t:expect(missing):toBe(nil)
		t:expect(string.find(unavailable or "", "missing", 1, true) ~= nil):toBe(true)
		t:expect(analyses):toBe(1)
		available, version = true, "1.70.1"
		sources["tools/typecheck/roblox.d.luau"] = "declare value: string"
		t:expect(checked()[1].message):toBe("planted-2")
		sources[".luaurc"] = '{"languageMode":"nonstrict"}'
		t:expect(checked()[1].message):toBe("planted-3")
		version = "1.70.0"
		sources["tools/typecheck/roblox.lock.json"] = '{"analyzerVersion":"1.70.0"}'
		t:expect(checked()[1].message):toBe("planted-4")
		t:expect(checked()[1].message):toBe("planted-4")
		t:expect(analyses):toBe(4)
		sources["shared/model.luau"] = "return 'changed'"
		t:expect(checked()[1].message):toBe("planted-5")
		sources["external/model.luau"] = "return 'nested mapping changed'"
		t:expect(checked()[1].message):toBe("planted-6")
		sources["ui/sample.luau"] = sources["sample.luau"]
		local function standalone(): { Analyzer.Diagnostic }
			local diagnostics, failure = consumer.check({ "ui/sample.luau" }, "default.project.json", "new")
			t:expect(failure):toBe(nil)
			return assert(diagnostics)
		end
		standalone()
		t:expect(analyses):toBe(7)
		sources["ui/.luaurc"] = '{"languageMode":"strict"}'
		standalone()
		t:expect(analyses):toBe(8)
		sources["ui/.luaurc"] = '{"languageMode":"nonstrict"}'
		standalone()
		t:expect(analyses):toBe(9)
		standalone()
		t:expect(analyses):toBe(9)
	end)

	it("short type diagnostics point to typed options and retain the complete input finding", function(_own, t)
		local finding: Static.Finding = {
			severity = "error",
			rule = "types",
			message = "Available overloads: (StackProps) " .. string.rep("large type ", 80),
			location = "screen.luau:10",
		}
		local output = table.concat(Static.render({ finding }), "\n")
		t:expect(string.find(output, "lute run tools/facet docs Stack.props", 1, true) ~= nil):toBe(true)
		t:expect(#output < 400):toBe(true)
		t:expect(#finding.message > 800):toBe(true)
	end)

	it("verify rejects a Sheet captured before it enters the viewport", function(_own, t)
		local Look = require("../../tools/facet/lib/look")
		local dump = Look.decode(Look.sample(false))
		local panel = dump.elements[1]
		panel.path = "PlayerGui.Sample.Modal.SheetPanel"
		panel.selectionGroup = true
		t:expect(#Look.presentationProblems(dump)):toBe(0)
		panel.rect.y = dump.screen.height
		t:expect(#Look.presentationProblems(dump)):toBe(1)
		local found = false
		for _, finding in Look.audit(dump, "desktop").violations do
			found = found or finding.rule == "modal-presentation"
		end
		t:expect(found):toBe(true)
	end)

	it("audit reports a HUD zone that moved under a corner into the play view", function(_own, t)
		local Look = require("../../tools/facet/lib/look")
		local dump = Look.decode(Look.sample(false))
		local template = dump.elements[1]
		local function zone(name: string, x: number, y: number, width: number, height: number)
			local element = table.clone(template)
			element.path = "PlayerGui.Sample.Hud.Zones." .. name
			element.rect = { x = x, y = y, width = width, height = height }
			element.visible = true
			table.insert(dump.elements, element)
			return element
		end
		local function covered(): number
			local count = 0
			for _, finding in Look.audit(dump, "phone-portrait").violations do
				if finding.rule == "hud-in-view" then
					count += 1
				end
			end
			return count
		end
		zone("TopLeft", 8, 8, 103, 102)
		local top = zone("Top", 40, 118, 308, 27)
		t:expect(covered()):toBe(1)
		top.rect = { x = 160, y = 8, width = 180, height = 27 }
		t:expect(covered()):toBe(0)
		top.rect = { x = 40, y = 118, width = 0, height = 0 }
		t:expect(covered()):toBe(0)
		zone("BottomRight", 311, 626, 70, 70)
		zone("Bottom", 40, 548, 300, 40)
		t:expect(covered()):toBe(1)
	end)

	it("audit reports text that PageView dots cover", function(_own, t)
		local Look = require("../../tools/facet/lib/look")
		local Audit = require("@verify/src/roblox/ui-audit")
		local dump = Look.decode(Look.sample(false))
		local template = dump.elements[1]
		local function add(path: string, rect: Audit.Rect, content: string?, width: number?): Audit.Element
			local element = table.clone(template)
			element.path = path
			element.rect = rect
			element.visible = true
			element.clip = nil
			element.scrollClip = nil
			element.opacity = nil
			element.text = if content
				then {
					content = content,
					size = 18,
					bounds = { width = width or 0, height = 22 },
					xAlignment = "Left",
					yAlignment = "Center",
					scaled = false,
					wrapped = false,
					bold = false,
					color = { r = 1, g = 1, b = 1 },
					transparency = 0,
				}
				else nil
			table.insert(dump.elements, element)
			return element
		end
		local function covered(): number
			local count = 0
			for _, finding in Look.audit(dump, "desktop").violations do
				if finding.rule == "page-indicator-overlap" then
					count += 1
				end
			end
			return count
		end
		local dot = add("PlayerGui.Quest.Weekly.Indicators.quests.Dot", { x = 376, y = 284, width = 8, height = 8 })
		local row = add(
			"PlayerGui.Quest.Weekly.Pages.quests.List.Long",
			{ x = 90, y = 276, width = 400, height = 24 },
			"Play a word with 6+ letters",
			356
		)
		t:expect(#Look.pageIndicatorProblems(dump)):toBe(1)
		t:expect(covered()):toBe(1)
		row.clip = { x = 0, y = 0, width = 800, height = 270 }
		t:expect(covered()):toBe(0)
		row.clip = nil
		assert(row.text).bounds.width = 200
		t:expect(covered()):toBe(0)
		assert(row.text).bounds.width = 356
		dot.visible = false
		t:expect(covered()):toBe(0)
	end)

	it("static output groups by rule message and hint and bounds locations", function(_own, t)
		local findings: { Static.Finding } = {}
		for index = 1, 8 do
			local finding: Static.Finding = {
				rule = "types",
				severity = "error",
				message = "Wrong width",
				hint = "Use Size",
				location = `a.luau:{index}`,
			}
			table.insert(findings, finding)
		end
		local last: Static.Finding =
			{ rule = "types", severity = "error", message = "Wrong width", hint = "Use fill", location = "b.luau:1" }
		table.insert(findings, last)
		local text = table.concat(Static.render(findings), "\n")
		local _, messages = string.gsub(text, "Wrong width", "")
		t:expect(messages):toBe(2)
		t:expect(string.find(text, "(8 finding(s))", 1, true) ~= nil):toBe(true)
		t:expect(string.find(text, "and 3 more", 1, true) ~= nil):toBe(true)
		t:expect((string.find(text, "a.luau:6", 1, true))):toBe(nil)
		t:expect(#findings):toBe(9)
		for _, option in { "width", "height", "gap", "padding", "align", "distribute", "maxWidth" } do
			t:expect(Static.layoutHint(option) ~= nil):toBe(true)
		end
		t:expect(Static.layoutHint("unknown")):toBe(nil)
	end)

	it("live static warnings print counts and a report path without advice or locations", function(_own, t)
		local warning: Static.Finding =
			{ rule = "raw-input", severity = "warning", message = "Advice", location = "a:1" }
		local result = table.concat(Static.render({ warning, warning }, true), "\n")
		t:expect(result):toBe("warning [raw-input] 2 finding(s); read artifacts/facet-lint/report.txt")
		t:expect(string.find(table.concat(Static.render({ warning }), "\n"), "Advice", 1, true) ~= nil):toBe(true)
	end)

	it("only stack cascades explained by nested child option errors are hidden", function(_own, t)
		local source = 'UI.VStack({\n UI.Text { width = "fill" },\n}, "Rows")\nUI.VStack { gap = false }'
		local function diagnostic(line: number, column: number, message: string): Analyzer.Diagnostic
			return { file = "a.luau", line = line, column = column, kind = "TypeError", message = message }
		end
		local diagnostics = {
			diagnostic(1, 1, "None of the overloads for function"),
			diagnostic(1, 1, "Available overloads: (StackProps) -> Frame"),
			diagnostic(2, 12, "Expected this to be 'number', but got '\"width\"'"),
			diagnostic(4, 1, "None of the overloads for function"),
			diagnostic(4, 1, "Available overloads: (StackProps) -> Frame"),
		}
		local hidden = Static.cascades(diagnostics, { ["a.luau"] = source })
		t:expect(hidden[1]):toBe(true)
		t:expect(hidden[2]):toBe(true)
		t:expect(hidden[3]):toBe(nil)
		t:expect(hidden[4]):toBe(nil)
		t:expect(hidden[5]):toBe(nil)
		t:expect(#diagnostics):toBe(5)
		for _, diagnostic in diagnostics do
			diagnostic.file = "c:/project/a.luau"
		end
		t:expect(Static.cascades(diagnostics, { ["C:/Project/a.luau"] = source })[1]):toBe(true)
		for _, diagnostic in diagnostics do
			diagnostic.file = "a.luau"
		end
		diagnostics[3].file = "other.luau"
		t:expect((next(Static.cascades(diagnostics, { ["a.luau"] = source })))):toBe(nil)
	end)

	it("first docs call contains the small task map and recoverable node discovery", function()
		local first = Run.capture({ Run.lute(), "run", "tools/facet", "docs" })
		expect(first.ok):toBe(true)
		expect(#first.stdout <= 2048):toBe(true)
		for _, text in
			{
				"Tasks.collection-detail",
				"Tasks.sheet",
				"Controls",
				"Themes.index",
				"Tasks.pages",
				"ServerStorage.FacetDocs",
				"<Control>.card",
				"<Control>.props",
			}
		do
			expect(string.find(first.stdout, text, 1, true) ~= nil):toBe(true)
		end
		local theme = Run.capture({ Run.lute(), "run", "tools/facet", "docs", "Theme packages" })
		expect(theme.ok):toBe(true)
		expect(string.find(theme.stdout, "Resolved 'Theme packages' to Tasks.theme.", 1, true) ~= nil):toBe(true)
		local layout = Run.capture({ Run.lute(), "run", "tools/facet", "docs", "Sizing and layout" })
		expect(layout.ok):toBe(true)
		expect(string.find(layout.stdout, "Open one path", 1, true) ~= nil):toBe(true)
	end)

	require("./commands_verification")(harness)
end
