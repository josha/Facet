--!strict
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local ThemeTypes = require("../src/ui/theme_types")
local Shared = require("../src/ui/types")
local context = require("../src/ui/context")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local Nodes = require("./lib/nodes")
local World = require("./lib/world")
local styleProperties = require("./lib/style_properties")
local mediaFamily = require("./lib/control_families").media
type Use = Compose.Use

type ThemeOptions = ThemeTypes.ThemeOptions
local function fresh(own: (() -> ()) -> (), opts: World.SetupOptions?): World.World
	local w = World.create(opts)
	own(w.stop)
	return w
end
local function mediaUI(w: World.World, extra: Shared.Config?)
	local cfg: Shared.Config = { types = w.types }
	if extra then
		Nodes.merge(cfg, extra)
	end
	return mediaFamily(context(Compose, w.runtime, cfg))
end
local function themeCell(pkg: ThemeTypes.ReadOnlyThemePackage): Compose.Value<ThemeTypes.ReadOnlyThemePackage>
	return Compose.cell(pkg)
end
local function definition(def: Facet.ThemeDefinition): Facet.ThemeDefinition
	return def
end
local function defineOk(def: Facet.ThemeDefinition): ThemeTypes.ThemePackage
	return assert((themes.define(def)))
end
local function rgb(r: number, g: number, b: number): ThemeTypes.RGB
	return { r = r / 255, g = g / 255, b = b / 255 }
end
local function hex(value: string): ThemeTypes.RGB
	return {
		r = assert(tonumber(string.sub(value, 1, 2), 16)) / 255,
		g = assert(tonumber(string.sub(value, 3, 4), 16)) / 255,
		b = assert(tonumber(string.sub(value, 5, 6), 16)) / 255,
	}
end
local function c3(w: World.World, v: ThemeTypes.RGB): Color3
	return w.C3.new(v.r, v.g, v.b)
end
local function luma(v: ThemeTypes.RGB): number
	local function lin(ch: number): number
		return if ch <= 0.04045 then ch / 12.92 else ((ch + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * lin(v.r) + 0.7152 * lin(v.g) + 0.0722 * lin(v.b)
end
local function contrastRatio(a: ThemeTypes.RGB, b: ThemeTypes.RGB): number
	local la, lb = luma(a), luma(b)
	return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end
local function sheetOf(
	w: World.World,
	pkg: Shared.Input<ThemeTypes.ReadOnlyThemePackage>,
	opts: Nodes.Fields?
): (StyleSheet, () -> ())
	local settings: ThemeOptions = { types = w.types }
	if opts then
		Nodes.merge(settings, opts)
	end
	local stop, sheet = Nodes.mount(w.runtime, function()
		return themes.createStyleSheet(w.runtime, pkg, settings)
	end, w.engine.new("Folder"), "StyleSheet")
	w.track(stop)
	return sheet, stop
end
local function ruleOf(sheet: StyleSheet, selector: string, last: boolean?): StyleRule
	local found: StyleRule? = nil
	for _, node in sheet:GetChildren() do
		local rule = Nodes.as(node, "StyleRule")
		if table.find(string.split(rule.Selector, ", "), selector) ~= nil then
			found = rule
			if not last then
				break
			end
		end
	end
	return assert(found, "No rule: " .. selector)
end
local function style(sheet: StyleSheet, selector: string, last: boolean?)
	return styleProperties(ruleOf(sheet, selector, last))
end
local function ruleOrder(sheet: StyleSheet, selector: string): number
	local top = -1
	for _, node in sheet:GetChildren() do
		local rule = Nodes.as(node, "StyleRule")
		if table.find(string.split(rule.Selector, ", "), selector) ~= nil then
			top = math.max(top, rule.Priority)
		end
	end
	return top
end
local function motionToggle()
	local reduced = Compose.cell(false)
	local level = (
		Compose.formula(function(use: Use): "normal" | "limited" | "none"
			return if use(reduced) then "none" else "normal"
		end)
	)
	return reduced, level
end
local function shadowOf(pkg: ThemeTypes.ReadOnlyThemePackage, name: string): ThemeTypes.Shadow?
	return if pkg.style.shadows then pkg.style.shadows[name] else nil
end
local function shadowY(pkg: ThemeTypes.ReadOnlyThemePackage, name: string): number
	return assert(assert(assert(assert(shadowOf(pkg, name)).offset).y).offset)
end
local function shadowBlur(pkg: ThemeTypes.ReadOnlyThemePackage, name: string): number
	return assert(assert(assert(shadowOf(pkg, name)).blurRadius).offset)
end
local function taggedFrame(w: World.World, tags: { string }): Frame
	local frame = w.engine.new("Frame")
	for _, tag in tags do
		frame:AddTag(tag)
	end
	return frame
end

return {
	fresh = fresh,
	mediaUI = mediaUI,
	themeCell = themeCell,
	definition = definition,
	defineOk = defineOk,
	rgb = rgb,
	hex = hex,
	c3 = c3,
	luma = luma,
	contrastRatio = contrastRatio,
	sheetOf = sheetOf,
	ruleOf = ruleOf,
	style = style,
	ruleOrder = ruleOrder,
	motionToggle = motionToggle,
	shadowOf = shadowOf,
	shadowY = shadowY,
	shadowBlur = shadowBlur,
	taggedFrame = taggedFrame,
}
