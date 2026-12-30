--!strict
local time = require("@std/time")
local Analyzer = require("../lib/analyzer")
local Files = require("../lib/files")
local Hash = require("../lib/hash")
local Json = require("../lib/json")
local Parallel = require("../lib/parallel")
local Analysis = require("./types_analysis")
type Context = Analysis.Context
type Options = Analysis.Options
type Probes = Analysis.Probes
type Report = Analysis.Report
type LuteTypes = Analysis.LuteTypes

local ARTIFACTS = Analysis.ARTIFACTS
local LOCK = Analysis.LOCK
local PLUGIN_LOCK = Analysis.PLUGIN_LOCK
local fail = Analysis.fail
local decodeFile = Analysis.decodeFile
local record = Analysis.record
local encodeDiagnostics = Analysis.encodeDiagnostics
local flagsFor = Analysis.flagsFor
local uniqueName = Analysis.uniqueName
local repositoryFiles = Analysis.repositoryFiles
local analyze = Analysis.analyze
local analyzerLimit = Analysis.analyzerLimit

local function luteRun(files: { string }): Analyzer.Run
	return {
		targets = files,
		name = "lute",
		extra = {},
		platform = "standard",
		plugin = false,
		project = nil,
	}
end

local NEGATIVE_PROBES: { { string } } = {
	{ "Button label", "UI.Button({ label = 42 })" },
	{
		"Recovered control may return a placeholder",
		'local function build(ctx: Context): Frame return ctx.build("Panel", function(_: {}): Frame return Instance.new("Frame") end, {}) end',
	},
	{ "Menu command callback", 'local item: Facet.MenuCommand = { label = "Open", onSelect = 42 }' },
	{
		"Radial command callback",
		'local item: Facet.RadialAction<string> = { id = "open", label = "Open", onSelect = 42 }',
	},
	{ "Button native size", 'UI.Button({ label = "Save", Size = "large" })' },
	{ "Button native visibility", 'UI.Button({ label = "Save", Visible = "yes" })' },
	{ "Button nullable label", "UI.Button({ label = nullableText })" },
	{ "Button callback", 'UI.Button({ label = "Save", onActivate = "save" })' },
	{ "Button size rung", 'UI.Button({ label = "Save", controlSize = "tiny" })' },
	{ "Button native return", 'local wrong: number = UI.Button({ label = "Save" })' },
	{ "Button shortcut hint action", 'UI.Button({ label = "Boost", shortcutHint = "Boost" })' },
	{
		"Toggle callback value",
		"UI.Toggle({ value = Facet.Compose.cell(false), onChange = function(value: string) end })",
	},
	{
		"TextInput callback value",
		'UI.TextInput({ value = Facet.Compose.cell(""), onChange = function(value: number) end })',
	},
	{
		"Slider callback value",
		"UI.Slider({ value = Facet.Compose.cell(0.5), onChange = function(value: string) end })",
	},
	{ "Progress numeric value", 'UI.ProgressView({ value = "half" })' },
	{ "Badge label", "UI.Badge({ label = false })" },
	{ "Status status", 'UI.StatusIndicator({ status = "busy" })' },
	{ "Badged status", 'UI.badged(UI.Button { label = "Inbox" }, true, { status = "busy" })' },
	{ "Sheet writable presentation", 'UI.Sheet({ isPresented = "yes", detent = Facet.Compose.cell("large") })' },
	{ "Radial native hold action", 'UI.RadialMenu({ items = {}, holdAction = "Interact" })' },
	{
		"Radial selected value",
		'UI.RadialMenu({ items = {{id="choice", label="Choice", selected=Facet.Compose.cell("a"), value=42}} })',
	},
	{
		"Radial selected callback",
		'UI.RadialMenu({ items = {{id="choice", label="Choice", selected=Facet.Compose.cell("a"), value="a", onChange=function(value: number) end}} })',
	},
	{
		"Radial checked callback",
		'UI.RadialMenu({ items = {{id="choice", label="Choice", checked=Facet.Compose.cell(false), onChange=function(value: string) end}} })',
	},
	{ "Radial geometry", 'UI.RadialMenu({ items={}, preset="triangle" })' },
	{ "Slider controlled callback", "UI.Slider({value=0.5})" },
	{
		"Toggle controlled callback",
		"local source: Facet.ReadOnlyValue<boolean> = Facet.Compose.formula(function() return false end); UI.Toggle({value=source})",
	},
	{ "TextInput numeric model", 'UI.TextInput({value=Facet.Compose.cell("1"),presentation="number"})' },
	{
		"TextInput controlled callback",
		'local source: Facet.ReadOnlyValue<string> = Facet.Compose.formula(function() return "" end); UI.TextInput({value=source})',
	},
	{ "NumberInput numeric model", 'UI.NumberInput({value=Facet.Compose.cell("1")})' },
	{ "Civil date parse", 'local civilDay: number = Facet.civilDate.parse("09/03/2026")' },
	{ "Shortcut neither source", "UI.ShortcutHint({})" },
	{ "Shortcut both sources", 'UI.ShortcutHint({keys={{"Ctrl","K"}},action=Instance.new("InputAction")})' },
	{ "Progress presentation", 'UI.ProgressView({presentation="pie"})' },
	{ "Image resource value", 'UI.AsyncImage({resource=function() return {value=12,state="ready"} end})' },
	{ "Image loader source", "UI.AsyncImage({loader=function(source:number) end})" },
	{ "Stage world model", "UI.Stage({content=function(runtime:Facet.Runtime, world:Frame) end})" },
	{ "Theme numeric metric", 'Facet.themes.define({metrics={controlSizes={regular={height="tall"}}}})' },
	{ "VStack spacing type", "UI.VStack({ gap = true })" },
	{ "HStack padding side", "UI.HStack({ padding = { left = true } })" },
	{ "VStack padding side name", "UI.VStack({ padding = { start = 4 } })" },
	{ "HStack align", 'UI.HStack({ align = "middle" })' },
	{ "VStack distribute", 'UI.VStack({ distribute = "around" })' },
	{ "VStack maximum width", 'UI.VStack({ maxWidth = "fill" })' },
	{ "HStack corners", 'UI.HStack({ surface = "panel", corners = "round" })' },
	{ "VStack width", 'UI.VStack({ width = "stretch" })' },
	{ "VStack native size", "UI.VStack({ Size = 42 })" },
	{ "Screen gap", "UI.Screen({ gap = false })" },
	{ "Screen surface", 'UI.Screen({ surface = "card" })' },
	{ "ZStack alignment", 'UI.ZStack({ alignH = "stretch" })' },
	{ "ScrollView axis", 'UI.ScrollView({ axis = "z" })' },
	{ "ScrollView native canvas", "UI.ScrollView({ CanvasSize = 3 })" },
	{ "ScrollView native return", "local wrong: Frame = UI.ScrollView({})" },
	{ "Grid minCellWidth type", 'UI.Grid({ minCellWidth = "wide" })' },
	{ "Grid columns type", 'UI.Grid({ columns = "two" })' },
	{ "Grid alignment", 'UI.Grid({ columns = 2, align = "stretch" })' },
	{ "Fill weight", 'UI.fill("wide")' },
	{ "Fill return", "local wrong: Frame = UI.fill()" },
	{ "Unknown control", "UI.ThisControlDoesNotExist({})" },
	{ "App parent", "Facet.app({ parent = 42 })" },
	{ "App theme", 'Facet.app({ theme = "dark" })' },
	{ "App component", "Facet.app().mount(42)" },
	{
		"App mount return",
		'local wrong: number = Facet.app().mount(function() return UI.Label({ text = "Hi" }) end)',
	},
	{ "App screen property", 'Facet.app({ screen = { DisplayOrder = "top" } })' },
	{ "App sheet option", 'Facet.app({ sheet = { transition = "slow" } })' },
	{ "App dispose argument", "local wrong: string = Facet.app().dispose()" },
}

local PROBE_HEADER = {
	"--!strict",
	'local Facet = require("@repo/src")',
	'local Shared = require("@repo/src/ui/types")',
	"type Context = Shared.Context",
	"local runtime = Facet.Roblox.createRuntime()",
	"local UI = Facet.controls(runtime)",
	"local nullable: string? = nil; local nullableText: Facet.Value<string?> = Facet.Compose.cell(nullable)",
}

local function probeSource(names: { string }): (string, { [number]: string }, number)
	local probes: { { string } } = {}
	for _, name in names do
		if string.match(name, "^%u") ~= nil then
			table.insert(probes, { name .. ": table required", ("UI.%s(42)"):format(name) })
		end
	end
	for _, probe in NEGATIVE_PROBES do
		table.insert(probes, probe)
	end
	local named: { { string } } = {}
	for _, probe in probes do
		local label, code = probe[1], probe[2]
		if
			string.find(code, "({", 1, true) ~= nil
			and string.find(code, "UI.", 1, true) ~= nil
			and string.sub(label, 1, 7) ~= "Unknown"
		then
			table.insert(named, { label .. " named", Analyzer.named(code) })
		end
	end
	table.move(named, 1, #named, #probes + 1, probes)
	local lines = table.clone(PROBE_HEADER)
	local expected: { [number]: string } = {}
	local count = 0
	for _, probe in probes do
		table.insert(lines, probe[2])
		expected[#lines] = probe[1]
		count += 1
	end
	return table.concat(lines, "\n") .. "\n", expected, count
end

local function publicSource(): string
	local parts: { string } = {}
	for _, entry in Files.list("src/ui") do
		if entry.type == "file" and string.sub(entry.name, -5) == ".luau" then
			table.insert(parts, Files.text(Files.join("src/ui", entry.name)))
		end
	end
	return table.concat(parts, "\n")
end

local function withProbe<T>(file: string, contents: string, body: () -> T): T
	Files.write(file, contents)
	local ok, result = pcall(body)
	Files.remove(file)
	if not ok then
		error(result, 0)
	end
	return result
end

local function negativeProbes(flags: { string }): Probes
	local source, expected, count = probeSource(Analyzer.publicNames(publicSource()))
	local file = Files.join(ARTIFACTS, uniqueName("_negative_") .. ".luau")
	return withProbe(file, source, function(): Probes
		local diagnostics, log = analyze({ file }, "negative", {}, "roblox", LOCK, flags)
		local rejected: { [number]: boolean } = {}
		local unexpected: { Analyzer.Diagnostic } = {}
		for _, diagnostic in diagnostics do
			if diagnostic.file == file then
				rejected[diagnostic.line] = true
				if expected[diagnostic.line] == nil then
					table.insert(unexpected, diagnostic)
				end
			end
		end
		local lines: { number } = {}
		for line in expected do
			table.insert(lines, line)
		end
		table.sort(lines)
		local missed: { string } = {}
		for _, line in lines do
			if not rejected[line] then
				table.insert(missed, expected[line])
			end
		end
		return { count = count, missed = missed, unexpected = unexpected, log = log }
	end)
end

local function encodeProbes(probes: Probes?): unknown
	if probes == nil then
		return Json.null
	end
	return record({
		{ "count", probes.count },
		{ "missed", Json.array(probes.missed) },
		{ "unexpected", encodeDiagnostics(probes.unexpected) },
		{ "log", probes.log },
	})
end

local function modeOf(options: Options): string
	return if options.files ~= nil then "focused" elseif options.sourceOnly then "owned-source" else "full"
end

local function assemble(
	options: Options,
	targets: { string },
	flags: { string },
	missingStrict: { string },
	contexts: { Context },
	probes: Probes?,
	locks: { [string]: unknown }
): Report
	local classified: { Analyzer.Classified } = {}
	local encodedContexts = Json.array()
	for _, context in contexts do
		table.insert(classified, context.classified)
		local security: unknown = Json.null
		if context.run.platform == "roblox" then
			local lock = locks[if context.run.plugin then "plugin" else "game"]
			security = Json.field(lock, "security")
		end
		table.insert(
			encodedContexts,
			record({
				{ "project", context.run.project },
				{ "platform", context.run.platform },
				{ "security", security },
				{ "targets", Json.array(context.run.targets) },
				{ "log", context.log },
			})
		)
	end
	local merged = Analyzer.merge(classified)
	local ok = #merged.owned == 0
		and #missingStrict == 0
		and (probes == nil or (#probes.missed == 0 and #probes.unexpected == 0))
	local document = record({
		{ "ok", ok },
		{ "solver", options.solver },
		{ "mode", modeOf(options) },
		{ "targets", Json.array(targets) },
		{ "flags", Json.array(flags) },
		{ "missingStrict", Json.array(missingStrict) },
		{ "diagnostics", encodeDiagnostics(merged.owned) },
		{ "dependencyDiagnostics", encodeDiagnostics(merged.external) },
		{ "publicProbes", encodeProbes(probes) },
		{ "contexts", encodedContexts },
		{ "definitions", locks.game },
		{ "pluginDefinitions", locks.plugin },
		{ "luteDefinitions", locks.lute },
	})
	return { ok = ok, owned = merged.owned, external = merged.external, document = document }
end

local function normalizeTargets(files: { string }): { string }
	local root = Files.cwd()
	local list: { string } = {}
	for _, file in files do
		table.insert(list, Analyzer.relative(file, root))
	end
	return list
end

local function selectTargets(options: Options): { string }
	local files: { string } = if options.files ~= nil then normalizeTargets(options.files) else repositoryFiles()
	if options.sourceOnly then
		local owned: { string } = {}
		for _, file in files do
			if Analyzer.isOwnedSource(file) then
				table.insert(owned, file)
			end
		end
		files = owned
	end
	return files
end

local function loadLocks(lute: LuteTypes?): { [string]: unknown }
	return {
		game = decodeFile(LOCK),
		plugin = decodeFile(PLUGIN_LOCK),
		lute = if lute ~= nil
			then record({ { "version", lute.version }, { "pin", lute.pin }, { "typedefs", lute.typedefs } })
			else Json.null,
	}
end

local function check(
	options: Options,
	targets: { string },
	projectList: { Analyzer.Project }?,
	lute: LuteTypes?
): boolean
	local flags = flagsFor(options.flags)
	local public = options.files == nil and not options.sourceOnly
	local missing: { string } = {}
	for _, file in targets do
		if not Files.isFile(file) then
			table.insert(missing, file)
		end
	end
	if #missing > 0 then
		fail("Missing type targets: " .. table.concat(missing, ", "))
	end
	local missingStrict: { string } = {}
	for _, file in targets do
		if Analyzer.missingStrict(Files.read(file)) then
			table.insert(missingStrict, file)
		end
	end
	local name = if options.files ~= nil
		then "focused-" .. string.sub(
			Hash.sha256(table.concat(flags, "\n") .. "\n" .. table.concat(targets, "\n")),
			1,
			10
		)
		elseif options.sourceOnly then "source"
		else "repository"
	local started = time.now()
	local roblox, luteFiles = Analyzer.partition(targets)
	local runs: { Analyzer.Run } = if projectList ~= nil
		then Analyzer.plan(roblox, projectList)
		else {
			{
				targets = roblox,
				name = name,
				extra = {},
				platform = "roblox",
				plugin = false,
				project = nil,
			},
		}
	if #luteFiles > 0 then
		table.insert(runs, luteRun(luteFiles))
	end
	local targetSet: { [string]: boolean } = {}
	for _, file in targets do
		targetSet[file] = true
	end
	local pending: { Analyzer.Run } = {}
	for _, run in runs do
		if #run.targets > 0 then
			table.insert(pending, run)
		end
	end
	local contexts = Parallel.map(pending, analyzerLimit(), function(run: Analyzer.Run): Context
		local diagnostics, log =
			analyze(run.targets, run.name, run.extra, run.platform, if run.plugin then PLUGIN_LOCK else LOCK, flags)
		return {
			run = run,
			classified = Analyzer.classify(run, diagnostics, public, targetSet),
			log = log,
		}
	end)
	local probes = if public then negativeProbes(flags) else nil
	local report = assemble(options, targets, flags, missingStrict, contexts, probes, loadLocks(lute))
	local reportPath = Files.join(ARTIFACTS, name .. "-v2.json")
	Files.write(reportPath, Json.pretty(report.document))
	print(
		("types (%s solver): %s; %d targets, %d blocking diagnostics, %d dependency diagnostics; %.1fs analyzer wall time"):format(
			options.solver,
			if report.ok then "PASS" else "FAIL",
			#targets,
			#report.owned,
			#report.external,
			time.since(started)
		)
	)
	for index = 1, math.min(#report.owned, 35) do
		local diagnostic = report.owned[index]
		print(
			("%s:%d:%d: %s"):format(
				diagnostic.file,
				diagnostic.line,
				diagnostic.column,
				Analyzer.truncate(diagnostic.message, 320)
			)
		)
	end
	for _, file in missingStrict do
		print("missing strict directive: " .. file)
	end
	if probes ~= nil then
		print(("public negative probes: %d/%d rejected"):format(probes.count - #probes.missed, probes.count))
		for _, label in probes.missed do
			print("missed: " .. label)
		end
		for _, diagnostic in probes.unexpected do
			print("probe setup error: " .. Analyzer.truncate(diagnostic.message, 320))
		end
	end
	print(("report: %s; %d analysis contexts; raw logs are listed in the report"):format(reportPath, #contexts))
	return report.ok
end

return {
	PROBE_HEADER = PROBE_HEADER,
	assemble = assemble,
	check = check,
	luteRun = luteRun,
	probeSource = probeSource,
	selectTargets = selectTargets,
	withProbe = withProbe,
}
