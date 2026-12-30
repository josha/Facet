--!strict
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
local Facet = require("../src")
local V2 = require("./lib/native_engine").types.Vector2
local mount = require("./native_sheet_parts_fixtures").mount
local three: { Facet.PickerOption<string> } = {
	{ value = "easy", label = "Easy" },
	{ value = "normal", label = "Normal" },
	{ value = "hard", label = "Hard" },
}
local function marginTheme(space: { m: number, s: number }, sheet: { [string]: number }?): ThemePackage
	local def = Facet.themes.neutralPackage()
	def.metrics.space.m, def.metrics.space.s = space.m, space.s
	if sheet then
		def.metrics.controls.sheet = sheet
	end
	local pkg, report = Facet.themes.define(def)
	return assert(pkg, report and report.errors[1] and report.errors[1].message)
end
local function centeredPanel(theme: ThemePackage, w0: number, h0: number): (number, number)
	local w = mount(
		{ width = "wide", placement = "center" },
		{ room = V2.new(w0, h0), detent = "large", motionLevel = "none", theme = theme }
	)
	local width, height = w.panel().Size.X.Offset, w.panel().Size.Y.Offset
	w.stop()
	return width, height
end

return {
	three = three,
	marginTheme = marginTheme,
	centeredPanel = centeredPanel,
}
