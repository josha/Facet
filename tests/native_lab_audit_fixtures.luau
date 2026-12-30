--!strict
local exampleThemes = require("./lib/example_themes")
local Nodes = require("./lib/nodes")
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)

local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local Compose: ComposeModule = Facet.Compose
local themes = Facet.themes
local fs = require("@std/fs")
local Lute = require("@verify/src/lute")
local function loadSource(path: string, environment: unknown): unknown
	local result: unknown =
		Lute.chunk.load(fs.readFileToString(path), { name = path, environment = Nodes.fields(environment) })()
	return result
end
type CatalogPage = engineLib.CatalogPage
local function catalogPages(environment: unknown): { [string]: CatalogPage }
	local catalog = loadSource("examples/facet-lab/src/catalog.luau", environment)
	return Nodes.fixtures().catalog(catalog)
end
local function package(name: string)
	if name == "neutral" then
		return themes.neutralPackage()
	end
	return exampleThemes.build(name, themes)
end
local function tall(node: GuiObject): number
	local floor = node:FindFirstChildWhichIsA("UISizeConstraint")
	return math.max(node.Size.Y.Offset, if floor then floor.MinSize.Y else 0)
end
local function tagged(root: ScreenGui, tag: string): { GuiObject }
	local found: { GuiObject } = {}
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") and node:HasTag(tag) then
			table.insert(found, node)
		end
	end
	return found
end
local function sheetFor(theme: ThemePackage): (StyleSheet, () -> ())
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local stop, sheet = Nodes.mount(runtime, function()
		return themes.createStyleSheet(runtime, theme, { types = engine.types })
	end, engine.new("Folder"), "StyleSheet")
	return sheet, stop
end
local function rule(sheet: StyleSheet, selector: string): StyleRule?
	for _, child in sheet:GetChildren() do
		local node = Nodes.as(child, "StyleRule")
		if table.find(string.split(node.Selector, ", "), selector) ~= nil then
			return node
		end
	end
	return nil
end

return {
	Compose = Compose,
	themes = themes,
	loadSource = loadSource,
	catalogPages = catalogPages,
	package = package,
	tall = tall,
	tagged = tagged,
	sheetFor = sheetFor,
	rule = rule,
}
