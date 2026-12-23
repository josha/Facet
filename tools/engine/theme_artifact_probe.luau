--!strict

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
type Artifact = {
	build: (typeof(require("../../src").themes)) -> (ThemePackage?, { ok: boolean, advice: { { message: string } } }),
}
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local fs = require("@std/fs")
local process = require("@std/process")
local Lute = require("@verify/src/lute")
local Loader = require("../../tests/lib/loader")
local loader = Loader.new()
local Facet = loader.require("src") :: typeof(require("../../src"))
local engineLib = loader.require("tests/lib/native_engine.luau") :: typeof(require("../../tests/lib/native_engine"))
local themes, Compose: ComposeModule = Facet.themes, Facet.Compose
local failures: { string } = {}
local checks = 0
local function check(ok: boolean, message: string)
	checks += 1
	if not ok then
		table.insert(failures, message)
	end
end
if not fs.exists("installed/expected.json") then
	print("theme_artifact_probe requires the isolated tree from lute run tools/facet check theme-artifacts")
	process.exit(2)
end
type Entry = { artifact: string, packageId: string, version: string, schemaVersion: string, themes: { string } }
local nodes = engineLib.nodes
local expected = Lute.parse(fs.readFileToString("installed/expected.json")) :: { packages: { Entry } }
local function inspect(entry: Entry)
	local name = entry.artifact
	local module = loader.require("installed/" .. name) :: Artifact
	assert(type(module) == "table" and type(module.build) == "function", name .. ": artifact exposes no build(themes)")
	local package, report = module.build(themes)
	assert(package and report.ok, name .. ": build() refused the theme package")
	for _, note in report.advice do
		check(
			not string.find(note.message, "contrast below 4.5:1", 1, true),
			name .. ": a shipped theme needs a contrast repair: " .. note.message
		)
	end
	check(package.schema == themes.SCHEMA, name .. ": theme schema mismatch")
	check(package.identity.id == entry.packageId, name .. ": artifact identity differs from manifest")
	check(package.identity.version == entry.version, name .. ": artifact version differs from manifest")
	check(
		package.identity.schemaVersion == entry.schemaVersion,
		name .. ": artifact schemaVersion differs from manifest"
	)
	check(table.isfrozen(package.metrics), name .. ": compiled metrics are mutable")
	check(themes.checkCoverage(package, {}).ok, name .. ": coverage rejected compiled package")
	local missing = themes.checkCoverage(
		package,
		{ { name = "probe:dial", section = "metrics.controlSizes", fields = { "height" } } }
	)
	check(not missing.ok and missing.missing[1].name == "probe:dial", name .. ": missing contribution was accepted")
	for _, palette in entry.themes do
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local Host = (runtime.constructors :: unknown) :: RobloxHost
		local UI = Facet.controls(runtime, { types = engine.types, theme = package })
		local mountedSheet: StyleSheet? = nil
		local mountedButton: TextButton? = nil
		local stop = runtime.mount(function()
			local sheet = themes.createStyleSheet(runtime, package, { types = engine.types, theme = palette })
			local button = UI.Button({ label = "Play" })
			mountedSheet, mountedButton = sheet, button
			return Host.Frame({
				sheet,
				Host.StyleLink({ StyleSheet = Compose.static(sheet) }),
				UI.Text({ text = "Theme artifact" }),
				button,
			})
		end, engine.new("Folder"))
		local sheet, button = assert(mountedSheet), assert(mountedButton)
		check(
			button:IsA("TextButton") and button.Text == "Play",
			name .. "/" .. palette .. ": native control did not mount"
		)
		check(#sheet:GetChildren() > 30, name .. "/" .. palette .. ": native theme rules are missing")
		check(
			button.Size.Y.Offset == package.metrics.controlSizes.regular.height,
			name .. "/" .. palette .. ": semantic control height was lost"
		)
		stop()
		check(
			nodes.isDestroyed(button) and nodes.isDestroyed(sheet),
			name .. "/" .. palette .. ": Compose nodes survived unmount"
		)
		runtime:dispose()
	end
end
for _, entry in expected.packages do
	local ok, failure = pcall(function(): boolean
		inspect(entry)
		return true
	end)
	if not ok then
		table.insert(failures, entry.artifact .. ": " .. tostring(failure))
	end
end
if #failures > 0 then
	print(`theme_artifact_probe: {#failures} of {checks} checks FAILED`)
	for _, message in failures do
		print("  - " .. message)
	end
	process.exit(1)
end
print(`theme_artifact_probe: {#expected.packages} isolated theme artifacts, {checks} native structure checks OK`)
