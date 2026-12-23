--!strict
type Themes = typeof(require("@repo/tools/typecheck/aliases").FacetModule.themes)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
type Module = { read build: (themes: Themes) -> (ThemePackage?, { read ok: boolean }) }

local modules: { read [string]: Module } = {
	classic_desktop = require("../../examples/themes/classic_desktop"),
	compact_pointer = require("../../examples/themes/compact_pointer"),
	fantasy_ornate = require("../../examples/themes/fantasy_ornate"),
	fantasy_parchment = require("../../examples/themes/fantasy_parchment"),
	glossy_mobile = require("../../examples/themes/glossy_mobile"),
	glossy_touch = require("../../examples/themes/glossy_touch"),
	pixel_quest = require("../../examples/themes/pixel_quest"),
	scifi_hud = require("../../examples/themes/scifi_hud"),
}

local function build(name: string, themes: Themes): ThemePackage
	local package, report = assert(modules[name], `no theme {name}`).build(themes)
	assert(report.ok, `{name} did not build`)
	return assert(package)
end

return { build = build }
