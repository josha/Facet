--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Compose = require("../src/vendor/compose/src/core")
local ThemeTypes = require("../src/ui/theme_types")
local Shared = require("../src/ui/types")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local Nodes = require("./lib/nodes")
local World = require("./lib/world")
local styleProperties = require("./lib/style_properties")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local fresh = require("./native_themes_media_fixtures").fresh
	local themeCell = require("./native_themes_media_fixtures").themeCell
	local definition = require("./native_themes_media_fixtures").definition
	local rgb = require("./native_themes_media_fixtures").rgb
	local hex = require("./native_themes_media_fixtures").hex
	local c3 = require("./native_themes_media_fixtures").c3
	local luma = require("./native_themes_media_fixtures").luma
	local contrastRatio = require("./native_themes_media_fixtures").contrastRatio
	local sheetOf = require("./native_themes_media_fixtures").sheetOf
	local ruleOf = require("./native_themes_media_fixtures").ruleOf
	local style = require("./native_themes_media_fixtures").style

	describe("native parity paint", function()
		local case = Cases.bdd(it, "native_themes_media::native parity paint::")
		local function paritySheet(
			w: World.World,
			pkg: Shared.Input<ThemeTypes.ReadOnlyThemePackage>
		): (StyleSheet, () -> ())
			return sheetOf(w, pkg, { preferredTransparency = 1, motionLevel = "normal" })
		end
		local function neutralColors()
			local palette = themes.neutralPackage().style.themes[1]
			return palette.colors, assert(palette.extra)
		end
		local function step(from: ThemeTypes.RGB, to: ThemeTypes.RGB): number
			return (luma(to) + 0.05) / (luma(from) + 0.05)
		end

		case("outlines an off switch track only when its fill matches the surface", function(own)
			local w = fresh(own)
			local function sheetWith(control: ThemeTypes.RGB): StyleSheet
				local base = themes.neutralPackage()
				assert(base.style.themes[1].extra).control = control
				return (paritySheet(w, themeCell(base)))
			end
			local colors, extra = neutralColors()
			local blended = sheetWith(colors.surface)
			local outline = style(blended, ".facet-toggle-switch::UIStroke", true)
			expect(outline.Color):toBe(c3(w, assert(extra.contentSecondary)))
			expect(style(blended, ".facet-toggle-switch.facet-toggle-on::UIStroke", true).Color):toBe(
				c3(w, extra.selection or colors.accent)
			)
			local s = colors.surface
			local fill = if s.r + s.g + s.b > 1.5 then { r = 0, g = 0, b = 0 } else { r = 1, g = 1, b = 1 }
			local hidden = style(sheetWith(fill), ".facet-toggle-switch::UIStroke", true)
			expect(hidden.Color):toBe(c3(w, fill))
			expect(hidden.Thickness):toBe(outline.Thickness)
			expect(hidden.Transparency):toBe(outline.Transparency)
		end)

		case(
			"compiles the button role and appearance vocabulary to palette rules above their base states",
			function(own)
				local w = fresh(own)
				local colors, extra = neutralColors()
				local pkg = themeCell(themes.neutralPackage())
				local sheet = paritySheet(w, pkg)
				local colorChecks: { { sel: string, prop: string, val: ThemeTypes.RGB } } = {
					{ sel = ".facet-role-destructive", prop = "BackgroundColor3", val = colors.danger },
					{ sel = ".facet-role-destructive", prop = "TextColor3", val = colors.onDanger },
					{ sel = ".facet-role-destructive:Hover", prop = "BackgroundColor3", val = colors.danger },
					{ sel = ".facet-role-destructive:Press", prop = "BackgroundColor3", val = colors.danger },
					{
						sel = ".facet-role-destructive >> .facet-button-caption",
						prop = "TextColor3",
						val = colors.onDanger,
					},
					{
						sel = ".facet-role-cancel >> .facet-button-caption",
						prop = "TextColor3",
						val = assert(extra.contentSecondary),
					},
					{
						sel = ".facet-role-onIndicator >> .facet-button-caption",
						prop = "TextColor3",
						val = colors.onAccent,
					},
					{ sel = ".facet-accent", prop = "BackgroundColor3", val = colors.accent },
					{ sel = ".facet-accent", prop = "TextColor3", val = colors.onAccent },
					{ sel = ".facet-accent >> .facet-button-caption", prop = "TextColor3", val = colors.onAccent },
					{ sel = ".facet-appearance-soft", prop = "BackgroundColor3", val = colors.accent },
					{
						sel = ".facet-appearance-soft >> .facet-button-caption",
						prop = "TextColor3",
						val = colors.content,
					},
					{ sel = ".facet-appearance-soft >> .facet-icon", prop = "ImageColor3", val = colors.content },
					{ sel = ".facet-appearance-soft >> .facet-text", prop = "TextColor3", val = colors.content },
					{ sel = ".facet-appearance-soft.facet-selected", prop = "BackgroundColor3", val = colors.accent },
					{
						sel = ".facet-appearance-soft.facet-selected >> .facet-button-caption",
						prop = "TextColor3",
						val = colors.onAccent,
					},
					{
						sel = ".facet-appearance-soft.facet-selected >> .facet-text",
						prop = "TextColor3",
						val = colors.onAccent,
					},
					{
						sel = ".facet-appearance-utility:Hover",
						prop = "BackgroundColor3",
						val = assert(extra.controlHover),
					},
					{
						sel = ".facet-appearance-utility:Press",
						prop = "BackgroundColor3",
						val = assert(extra.controlPressed),
					},
					{ sel = ".facet-appearance-link", prop = "TextColor3", val = colors.content },
					{
						sel = ".facet-appearance-link >> .facet-button-caption",
						prop = "TextColor3",
						val = colors.content,
					},
					{ sel = ".facet-appearance-link >> .facet-icon", prop = "ImageColor3", val = colors.content },
					{ sel = ".facet-quiet-destructive", prop = "TextColor3", val = colors.danger },
					{
						sel = ".facet-quiet-destructive >> .facet-button-caption",
						prop = "TextColor3",
						val = colors.danger,
					},
					{ sel = ".facet-selected", prop = "BackgroundColor3", val = assert(extra.controlSelected) },
					{ sel = ".facet-selected", prop = "TextColor3", val = colors.content },
					{ sel = ".facet-button:Hover", prop = "BackgroundColor3", val = assert(extra.controlHover) },
					{ sel = ".facet-button:Press", prop = "BackgroundColor3", val = assert(extra.controlPressed) },
				}
				for _, item in colorChecks do
					expect(style(sheet, item.sel, true)[item.prop]):toBe(c3(w, item.val))
				end
				local valueChecks: { { sel: string, prop: string, val: unknown } } = {
					{ sel = ".facet-appearance-soft", prop = "BackgroundTransparency", val = 0.8 },
					{ sel = ".facet-appearance-soft:Hover", prop = "BackgroundTransparency", val = 0.7 },
					{ sel = ".facet-appearance-soft:Press", prop = "BackgroundTransparency", val = 0.6 },
					{ sel = ".facet-appearance-soft.facet-selected", prop = "BackgroundTransparency", val = 0 },
					{ sel = ".facet-appearance-utility", prop = "BackgroundTransparency", val = 1 },
					{ sel = ".facet-appearance-utility:Hover", prop = "BackgroundTransparency", val = 0 },
					{ sel = ".facet-appearance-link", prop = "BackgroundTransparency", val = 1 },
					{ sel = ".facet-appearance-link::UIPadding", prop = "PaddingLeft", val = w.types.UDim.new(0, 0) },
					{ sel = ".facet-disabled", prop = "TextTransparency", val = extra.disabledContentOpacity },
					{
						sel = ".facet-disabled >> .facet-button-caption",
						prop = "TextTransparency",
						val = extra.disabledContentOpacity,
					},
					{
						sel = ".facet-disabled >> .facet-toggle-indicator",
						prop = "BackgroundTransparency",
						val = extra.disabledContentOpacity,
					},
				}
				for _, item in valueChecks do
					expect(style(sheet, item.sel, true)[item.prop]):toBe(item.val)
				end
				local function prio(sel: string): number
					return ruleOf(sheet, sel, true).Priority
				end
				for _, base in
					{
						".facet-role-destructive",
						".facet-appearance-soft",
						".facet-appearance-utility",
						".facet-appearance-link",
					}
				do
					for _, state in { ":Hover", ":Press" } do
						expect(prio(base .. state) > prio(base)):toBe(true)
						expect(prio(base .. state) > prio(".facet-button" .. state)):toBe(true)
					end
				end
				expect(prio(".facet-button:Hover") > prio(".facet-button")):toBe(true)
				expect(prio(".facet-disabled >> .facet-toggle-indicator") > prio(".facet-toggle-indicator")):toBe(true)
				for _, state in { ":Hover", ":Press" } do
					local disabled = ".facet-menu-destructive.facet-disabled" .. state
					expect(style(sheet, disabled, true).BackgroundTransparency):toBe(1)
					expect(prio(disabled) > prio(".facet-menu-destructive" .. state)):toBe(true)
				end
				for _, state in { "", ":Hover", ":Press" } do
					expect(prio(".facet-appearance-soft.facet-selected") > prio(".facet-appearance-soft" .. state)):toBe(
						true
					)
				end
				expect(prio(".facet-quiet-destructive") > prio(".facet-appearance-utility")):toBe(true)
				expect(
					prio(".facet-quiet-destructive >> .facet-button-caption")
						> prio(".facet-appearance-link >> .facet-button-caption")
				):toBe(true)
				local destructive = ruleOf(sheet, ".facet-role-destructive", true)
				local retuned = themes.neutralPackage()
				retuned.style.themes[1].colors.danger = { r = 0.5, g = 0, b = 0.1 }
				pkg:set(retuned)
				expect(ruleOf(sheet, ".facet-role-destructive", true)):toBe(destructive)
				expect(styleProperties(destructive).BackgroundColor3):toBe(w.C3.new(0.5, 0, 0.1))
			end
		)

		case("derives control hover and pressed plates from the palette's own control", function(own)
			type Plates = { control: ThemeTypes.RGB, hover: ThemeTypes.RGB, pressed: ThemeTypes.RGB }
			local function plates(extra: ThemeTypes.PaletteExtra?): Plates
				local r = assert(extra)
				return {
					control = assert(r.control),
					hover = assert(r.controlHover),
					pressed = assert(r.controlPressed),
				}
			end
			local function follows(derived: Plates, ref: Plates)
				expect(step(derived.control, derived.hover)):toBeCloseTo(step(ref.control, ref.hover))
				expect(step(derived.control, derived.pressed)):toBeCloseTo(step(ref.control, ref.pressed))
				for _, plate in { derived.hover, derived.pressed } do
					expect(plate.r > plate.g and plate.g > plate.b):toBe(true)
				end
			end
			local w = fresh(own)
			local function paint(pkg: ThemeTypes.ThemePackage?, sel: string): unknown
				local sheet, stop = paritySheet(w, assert(pkg))
				local value = style(sheet, sel, true).BackgroundColor3
				stop()
				return value
			end
			local neutral = themes.neutralPackage()
			local neutralDark, neutralLight =
				plates(neutral.style.themes[1].extra), plates(neutral.style.themes[2].extra)
			local game, report = themes.define(definition {
				base = themes.neutralPackage(),
				identity = { id = "derived-control-states" },
				style = {
					defaultTheme = "Game",
					themes = { { name = "Game", extra = { control = rgb(168, 114, 47) } } },
				},
			})
			expect(report.ok):toBe(true)
			expect(#report.contrast):toBeGreaterThan(0)
			local dark = plates(assert(game).style.themes[1].extra)
			expect(luma(dark.hover)):toBeGreaterThan(luma(dark.control))
			expect(luma(dark.pressed)):toBeLessThan(luma(dark.control))
			follows(dark, neutralDark)
			expect(neutralDark.hover.b > neutralDark.hover.r):toBe(true)
			expect(paint(game, ".facet-button:Hover")):toBe(c3(w, dark.hover))
			expect(paint(game, ".facet-button:Press")):toBe(c3(w, dark.pressed))
			local pkg = themes.neutralPackage()
			local parchment = assert(pkg.style.themes[2].extra)
			parchment.control, parchment.controlHover, parchment.controlPressed = rgb(214, 194, 156), nil, nil
			local light = plates(assert((themes.define(pkg))).style.themes[2].extra)
			expect(luma(light.hover)):toBeLessThan(luma(light.control))
			expect(luma(light.pressed)):toBeLessThan(luma(light.hover))
			follows(light, neutralLight)
			local explicit = themes.neutralPackage()
			local partial = assert(explicit.style.themes[1].extra)
			partial.control, partial.controlHover, partial.controlPressed = rgb(168, 114, 47), rgb(200, 40, 40), nil
			local resolved = assert((themes.define(explicit)))
			local kept = plates(resolved.style.themes[1].extra)
			expect(kept.hover):toEqual(rgb(200, 40, 40))
			expect(kept.pressed):toEqual(dark.pressed)
			expect(plates(resolved.style.themes[2].extra)):toEqual(neutralLight)
			local untouched, plainReport = themes.define(definition {
				base = themes.neutralPackage(),
				identity = { id = "plain-control-states" },
				style = {
					defaultTheme = "Game",
					themes = { { name = "Game", extra = { contentSecondary = rgb(150, 160, 170) } } },
				},
			})
			expect(plainReport.ok):toBe(true)
			local unset = assert(assert(untouched).style.themes[1].extra)
			expect(unset.controlHover):toBeNil()
			expect(unset.controlPressed):toBeNil()
			expect(paint(untouched, ".facet-button:Hover")):toBe(c3(w, neutralDark.hover))
			expect(paint(untouched, ".facet-button:Press")):toBe(c3(w, neutralDark.pressed))
			local undefined = themes.neutralPackage()
			local sand = assert(undefined.style.themes[1])
			sand.colors.surface = rgb(240, 232, 214)
			local sandExtra = assert(sand.extra)
			sandExtra.controlHover, sandExtra.controlPressed = nil, nil
			expect(paint(undefined, ".facet-button:Hover")):toBe(c3(w, neutralLight.hover))
			expect(paint(undefined, ".facet-button:Press")):toBe(c3(w, neutralLight.pressed))
		end)

		case("derives the unstated roles of a palette from its own surface, content and accent", function()
			local surface, strong = hex("23305a"), hex("2f4075")
			local def: ThemeTypes.ThemeDefinition = {
				base = themes.neutralPackage(),
				identity = { id = "derived-palette-roles" },
				style = {
					defaultTheme = "Dusk",
					themes = {
						{
							name = "Dusk",
							colors = {
								surface = surface,
								surfaceStrong = strong,
								content = hex("fff6dc"),
								accent = hex("ffc83d"),
								onAccent = hex("2a1a00"),
							},
						},
					},
				},
			}
			local pkg, report = themes.define(def)
			expect(report.ok):toBe(true)
			local extra = assert(assert(pkg).style.themes[1].extra)
			local secondary = assert(extra.contentSecondary)
			expect(contrastRatio(secondary, strong) >= 4.5):toBe(true)
			expect(contrastRatio(secondary, surface) >= 4.5):toBe(true)
			local neutral = assert(themes.neutralPackage().style.themes[1].extra)
			local control = assert(extra.control)
			expect(control.b > control.r):toBe(true)
			expect(contrastRatio(control, assert(neutral.control)) > 1.1):toBe(true)
			expect(extra.controlHover ~= nil and extra.controlPressed ~= nil):toBe(true)
			local pairs: { [string]: boolean } = {}
			for _, entry in report.contrast do
				pairs[entry.pair] = entry.ok
			end
			expect(pairs["contentSecondary/surface"]):toBe(true)
			expect(pairs["contentSecondary/surfaceStrong"]):toBe(true)
			local faint = table.clone(def)
			faint.style = {
				defaultTheme = "Dusk",
				themes = {
					{
						name = "Dusk",
						colors = { surface = surface, surfaceStrong = strong, content = hex("fff6dc") },
						extra = { contentSecondary = hex("5a6480") },
					},
				},
			}
			local mended, mending = themes.define(faint)
			expect(mending.ok):toBe(true)
			local dusk = assert(assert(assert(mended).style.themes[1].extra).contentSecondary)
			expect(contrastRatio(dusk, strong) >= 4.5):toBe(true)
			expect(contrastRatio(dusk, surface) >= 4.5):toBe(true)
			local told = false
			for _, note in mending.advice do
				told = told or World.mentions(note.message, "contentSecondary")
			end
			expect(told):toBeTrueWith("the report does not say that contentSecondary changed")
		end)

		case("keeps the contrast step on a saturated control plate", function()
			local base = assert(themes.neutralPackage().style.themes[1].extra)
			local up, down =
				step(assert(base.control), assert(base.controlHover)),
				step(assert(base.control), assert(base.controlPressed))
			local plates: { ThemeTypes.RGB } = {
				{ r = 1, g = 0, b = 0 },
				{ r = 1, g = 120 / 255, b = 0 },
				{ r = 1, g = 200 / 255, b = 0 },
			}
			for _, plate in plates do
				local pkg, report = themes.define(definition {
					base = themes.neutralPackage(),
					identity = { id = "saturated-control-states" },
					style = { defaultTheme = "Game", themes = { { name = "Game", extra = { control = plate } } } },
				})
				expect(report.ok):toBe(true)
				local extra = assert(assert(pkg).style.themes[1].extra)
				local lighter, darker = assert(extra.controlHover), assert(extra.controlPressed)
				expect(step(plate, lighter)):toBeCloseTo(up)
				expect(step(plate, darker)):toBeCloseTo(down)
				expect(lighter.r):toBeCloseTo(1)
				expect(lighter.g > plate.g and lighter.b > plate.b):toBe(true)
				expect(darker.r < 1 and darker.r > darker.g):toBe(true)
			end
		end)

		case("allows reactive userId and icon together on Avatar for mixed player and AI rows", function(own)
			local w = fresh(own)
			local userId, icon = Compose.cell<<number?>>(nil), Compose.cell<<string?>>("bolt")
			local stop, avatar = Nodes.mount(w.runtime, function()
				return w.UI.Avatar { name = "Rival", userId = userId, icon = icon }
			end, w.engine.new("Frame"), "TextButton")
			w.track(stop)
			expect(avatar ~= nil):toBe(true)
			expect(avatar:GetAttribute("FacetFailed")):toBe(nil)
			expect(avatar:FindFirstChild("Face", true) ~= nil):toBe(true)
			userId:set(42)
			icon:set(nil)
			expect(avatar:FindFirstChild("Face", true)):toBe(nil)
		end)

		case("allows static userId and fallback icon together on Avatar", function(own)
			local w = fresh(own)
			local stop, avatar = Nodes.mount(w.runtime, function()
				return w.UI.Avatar { name = "Racer", userId = 42, icon = "person" }
			end, w.engine.new("Frame"), "TextButton")
			w.track(stop)
			expect(avatar ~= nil):toBe(true)
			expect(avatar:GetAttribute("FacetFailed")):toBe(nil)
			expect(avatar:FindFirstChild("Face", true) ~= nil):toBe(true)
		end)
	end)
end
