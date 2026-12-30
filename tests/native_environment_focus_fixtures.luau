--!strict
local Nodes = require("./lib/nodes")
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
local Facet = require("../src")
local world = require("./native_environment_fixtures").world
local owned = require("./native_environment_fixtures").owned
local function ring(package: ThemePackage?, environment: Nodes.Fields?)
	local w = world(nil, { theme = package, environment = environment })
	local playerGui = w.engine.new("PlayerGui")
	local stop = owned(w.runtime, function()
		w.UI.focusRing(playerGui)
	end)
	local template = playerGui.SelectionImageObject
	return w, template, function()
		stop()
		w.stop()
	end
end
type ThemeAsset = typeof(assert(Facet.themes.neutralPackage().assets).panel)
local function define(focus: Facet.SkinLayerPatch, assets: { [string]: ThemeAsset }?)
	local definition: Facet.ThemeDefinition = {
		base = Facet.themes.neutralPackage(),
		identity = { id = "focus-test" },
		chrome = { focus = focus },
		assets = assets,
	}
	local package, report = Nodes.invoke(Facet.themes.define, definition)
	assert(package, report and report.errors[1] and report.errors[1].message)
	return package
end

return {
	ring = ring,
	define = define,
}
