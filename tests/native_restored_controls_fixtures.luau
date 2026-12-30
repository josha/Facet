--!strict
local exampleThemes = require("./lib/example_themes")
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
local styleProperties = require("./lib/style_properties")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local Compose: ComposeModule = Facet.Compose
local themes = Facet.themes
local SHIPPED = {
	"classic_desktop",
	"compact_pointer",
	"fantasy_ornate",
	"fantasy_parchment",
	"glossy_mobile",
	"glossy_touch",
	"pixel_quest",
	"scifi_hud",
}
local function make(options: Nodes.Fields?): (engineLib.Engine, ComposeRuntime, Facet.Controls)
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	local config: ControlOptions = { types = engine.types, guiService = gui, services = { GuiService = gui } }
	Nodes.merge(config, options)
	local controlOptions: Facet.ControlOptions = config
	return engine, runtime, Facet.controls(runtime, controlOptions)
end
local function build(
	options: Nodes.Fields?,
	body: (Facet.Controls, Facet.Host) -> Instance
): (GuiObject, engineLib.Engine, () -> ())
	local engine, runtime, UI = make(options)
	local _, root = Nodes.mount(runtime, function()
		return body(UI, Facet.host(runtime))
	end, engine.new("ScreenGui"), "GuiObject")
	return root, engine, function()
		runtime:dispose()
	end
end
local function refusal(body: (Facet.Controls, Facet.Host) -> Instance, options: Nodes.Fields?): string?
	local engine, runtime, UI = make(options)
	local ok, message = pcall(function()
		runtime.mount(function()
			return body(UI, Facet.host(runtime))
		end, engine.new("ScreenGui"))
	end)
	runtime:dispose()
	return if ok then nil else tostring(message)
end
local function mentions(message: string?, fragment: string): boolean
	return message ~= nil and string.find(message, fragment, 1, true) ~= nil
end
local function sheetOf(package: ThemePackage): (StyleSheet, () -> ())
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local _, sheet = Nodes.mount(runtime, function()
		return themes.createStyleSheet(
			runtime,
			package,
			{ types = engine.types, preferredTransparency = 1, motionLevel = "normal" }
		)
	end, engine.new("Folder"), "StyleSheet")
	return sheet, function()
		runtime:dispose()
	end
end
local function style(sheet: StyleSheet, selector: string): styleProperties.Resolved
	for _, node in sheet:GetChildren() do
		if table.find(string.split(Nodes.as(node, "StyleRule").Selector, ", "), selector) ~= nil then
			return styleProperties(Nodes.as(node, "StyleRule"))
		end
	end
	error("No rule: " .. selector)
end
local function packages(): { { label: string, package: ThemePackage } }
	local out = { { label = "Facet Neutral", package = themes.neutralPackage() } }
	for _, name in SHIPPED do
		local package = exampleThemes.build(name, themes)
		table.insert(out, { label = name, package = package })
	end
	return out
end

return {
	Compose = Compose,
	themes = themes,
	SHIPPED = SHIPPED,
	make = make,
	build = build,
	refusal = refusal,
	mentions = mentions,
	sheetOf = sheetOf,
	style = style,
	packages = packages,
}
