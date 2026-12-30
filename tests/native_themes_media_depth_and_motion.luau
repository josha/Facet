--!strict
local function gradient(value: unknown): NumberSequence
	assert(typeof(value) == "NumberSequence")
	return value
end
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local ThemeTypes = require("../src/ui/theme_types")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local themeSupport = require("../src/ui/theme_support")
local Nodes = require("./lib/nodes")
local styleRules = require("./lib/style_rules")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local fresh = require("./native_themes_media_fixtures").fresh
	local themeCell = require("./native_themes_media_fixtures").themeCell
	local definition = require("./native_themes_media_fixtures").definition
	local defineOk = require("./native_themes_media_fixtures").defineOk
	local sheetOf = require("./native_themes_media_fixtures").sheetOf
	local style = require("./native_themes_media_fixtures").style
	local ruleOrder = require("./native_themes_media_fixtures").ruleOrder
	local shadowOf = require("./native_themes_media_fixtures").shadowOf
	local shadowY = require("./native_themes_media_fixtures").shadowY
	local shadowBlur = require("./native_themes_media_fixtures").shadowBlur
	local taggedFrame = require("./native_themes_media_fixtures").taggedFrame
	local case = Cases.bdd(it, "native_themes_media::native themes and media::")

	case("takes the edge, the depth and the motion of a theme from a named look and a named feel", function()
		local lifted = defineOk({ identity = { id = "raised" }, finish = { look = "raised" } })
		expect(shadowY(lifted, "finish")):toBe(8)
		expect(shadowBlur(lifted, "finish")):toBe(24)
		expect(shadowY(lifted, "finishControl")):toBe(3)
		expect(shadowBlur(lifted, "finishControl")):toBe(9)
		expect(assert(shadowOf(lifted, "finishControl")).transparency):toBeCloseTo(0.45, 5)
		expect(assert(lifted.chrome).control.shadow):toBe("finishControl")
		expect(themeSupport.plateReach(lifted)):toBe(32)
		for lift, lip in { [0] = 0, [2] = 0.75, [16] = 6 } do
			local scaled =
				defineOk({ identity = { id = "stated" }, finish = { look = "raised", depth = { lift = lift } } })
			local near = shadowOf(scaled, "finishControl")
			if lip == 0 then
				expect(near):toBeNil()
				expect(assert(scaled.chrome).control == nil or assert(scaled.chrome).control.shadow == nil):toBe(true)
				expect(themeSupport.plateReach(scaled)):toBe(1)
			else
				expect(shadowY(scaled, "finishControl")):toBeCloseTo(lip, 5)
				expect(shadowBlur(scaled, "finishControl")):toBeCloseTo(9, 5)
			end
		end
		expect(
			shadowOf(
				defineOk({ identity = { id = "flat-hard" }, finish = { look = "hard", depth = { lift = 0 } } }),
				"finishControl"
			)
		):toBeNil()
		expect(
			assert(
				defineOk({ identity = { id = "full" }, finish = { look = "raised", depth = { controls = true } } }).chrome
			).control.shadow
		):toBe("finish")
		local both = defineOk({
			identity = { id = "named" },
			style = { themes = { { name = "Dark" }, { name = "Light" } } },
			finish = { look = "raised" },
		})
		local source = themes.neutralPackage().style.themes
		expect(#both.style.themes):toBe(2)
		for index, palette in both.style.themes do
			expect(palette.name):toBe(source[index].name)
			expect(palette.colors):toEqual(source[index].colors)
			expect(assert(palette.extra).control):toEqual(assert(source[index].extra).control)
		end
		local marked = defineOk({
			identity = { id = "tinted" },
			style = { themes = { { name = "Dark", extra = { brand = { r = 1, g = 0, b = 0 } } } } },
		})
		expect(assert(marked.style.themes[1].extra).brand):toEqual({ r = 1, g = 0, b = 0 })
		expect(assert(marked.style.themes[1].extra).control):toEqual(assert(source[1].extra).control)
		expect(assert(marked.style.themes[1].extra).contentSecondary):toEqual(assert(source[1].extra).contentSecondary)
		local freshPkg, freshReport = themes.define(definition {
			identity = { id = "unknown" },
			style = { themes = { { name = "Dark" }, { name = "Aurora" } } },
			finish = { look = "raised" },
		})
		expect(freshPkg ~= nil):toBe(true)
		expect(#freshReport.errors):toBe(0)
		expect(assert(freshPkg).style.themes[2].colors):toBeNil()
		local bareBase = themes.neutralPackage()
		Nodes.fields(bareBase).style = nil
		local partial = { identity = { id = "partial" }, base = bareBase, style = { themes = { { name = "Dark" } } } }
		expect((pcall(Nodes.invoke, themes.define, partial))):toBe(true)
		local glowing = defineOk({ identity = { id = "tuned" }, finish = { look = "glow", depth = { glow = 12 } } })
		expect(shadowBlur(glowing, "finish")):toBe(12)
		expect(assert(shadowOf(glowing, "finish")).transparency):toBeCloseTo(0.15, 5)
		local quietLit = defineOk({
			identity = { id = "quiet-glow" },
			finish = {
				edge = { width = 2, role = "accent", controls = { width = 1, role = "hairline" } },
				depth = { lift = 0, glow = 14, sheen = 0.16, role = "accent", controls = { lift = 0, glow = 0 } },
			},
		})
		local quietChrome = assert(quietLit.chrome)
		expect(assert(quietChrome.panel).shadow):toBe("finish")
		expect(quietChrome.control == nil or quietChrome.control.shadow == nil):toBe(true)
		local hasNestedStroke, hasNestedShadow = false, false
		for _, rule in quietLit.rules or {} do
			if rule.selector == ".facet-sheet >> .facet-panel::UIStroke" then
				hasNestedStroke = rule.properties.Thickness == 1 and rule.properties.Transparency == 0.25
			elseif rule.selector == ".facet-sheet >> .facet-panel::UIShadow" then
				hasNestedShadow = rule.properties.Enabled == false
			end
		end
		expect(hasNestedStroke):toBe(true)
		expect(hasNestedShadow):toBe(true)
		local quiet, quietReport = themes.define(definition { identity = { id = "flat" }, finish = { look = "flat" } })
		expect(shadowOf(assert(quiet), "finish") == nil):toBe(true)
		expect(quietReport.ok):toBe(true)
		local odd = { identity = { id = "odd" }, finish = { look = "shiny" } }
		local none, refused = Nodes.invoke(themes.define, odd)
		expect(none):toBe(nil)
		expect(refused.errors[1].field):toBe("finish.look")
		local bare: Facet.ThemeDefinition = {
			identity = { id = "bare" },
			style = {
				defaultTheme = "Night",
				themes = {
					{
						name = "Night",
						colors = {
							surface = { r = 0.06, g = 0.08, b = 0.12 },
							content = { r = 0.93, g = 0.95, b = 0.98 },
							accent = { r = 1, g = 0.38, b = 0.16 },
						},
					},
				},
			},
			finish = { look = "raised" },
		}
		local inked, inkedReport = themes.define(bare)
		expect(inked ~= nil):toBe(true)
		expect(#inkedReport.errors):toBe(0)
		local typo = table.clone(bare)
		typo.finish = { look = "raised", edge = { role = "hairlime" } }
		local refusedTypo, typoReport = themes.define(typo)
		expect(refusedTypo):toBe(nil)
		expect(typoReport.errors[1].field):toBe("finish.edge.role")
		local chunky = defineOk({ identity = { id = "chunky" }, finish = { look = "hard" } })
		expect(shadowY(chunky, "finish")):toBe(6)
		expect(shadowY(chunky, "finishControl")):toBe(4)
		expect(assert(chunky.chrome).control.shadow):toBe("finishControl")
		expect(assert(chunky.chrome).panel.shadow):toBe("finish")
		local dropped = defineOk({ identity = { id = "turned" }, finish = { look = "glow", depth = { lift = 6 } } })
		expect(shadowY(dropped, "finish")):toBe(6)
		expect(assert(shadowOf(dropped, "finish")).transparency):toBeCloseTo(0.65, 5)
		local neutral = themes.neutralPackage().metrics.motion
		local quick = defineOk({ identity = { id = "crisp" }, motion = { feel = "crisp" } })
		expect(assert(quick.metrics.motion.sheet).enter < assert(neutral.sheet).enter):toBe(true)
		expect(assert(quick.metrics.motion.springs).control.period < assert(neutral.springs).control.period):toBe(true)
		expect((Nodes.fields(quick)).motion):toBe(nil)
		local slow = defineOk({ identity = { id = "calm" }, motion = { feel = "calm" } })
		expect(assert(slow.metrics.motion.sheet).enter > assert(neutral.sheet).enter):toBe(true)
		local bouncy = defineOk({
			identity = { id = "lively" },
			motion = { feel = "lively" },
			metrics = { motion = { sheet = { enter = 0.5 } } },
		})
		expect(assert(bouncy.metrics.motion.springs).control.damping < 1):toBe(true)
		expect(assert(bouncy.metrics.motion.easing).present):toBe(assert(neutral.easing).present)
		expect(assert(bouncy.metrics.motion.sheet).enter):toBe(0.5)
		expect(assert(bouncy.metrics.motion.sheet).exit):toBe(assert(neutral.sheet).exit)
		local kept = defineOk({
			identity = { id = "nudged" },
			motion = { feel = "crisp" },
			metrics = { motion = { hover = 0.3 } },
		})
		expect(kept.metrics.motion.hover):toBe(0.3)
		expect(assert(kept.metrics.motion.sheet).enter):toBe(assert(quick.metrics.motion.sheet).enter)
		expect(assert(kept.metrics.motion.springs).move.period):toBe(assert(quick.metrics.motion.springs).move.period)
		local quieted = defineOk({ identity = { id = "settled" }, base = bouncy, motion = { feel = "calm" } })
		expect(assert(quieted.metrics.motion.materialize).popOvershoot):toBe(
			assert(slow.metrics.motion.materialize).popOvershoot
		)
		expect(assert(quieted.metrics.motion.springs).flick.damping):toBe(
			assert(slow.metrics.motion.springs).flick.damping
		)
		local wrong = { identity = { id = "wrong" }, motion = { feel = "wobbly" } }
		local missing, complaint = Nodes.invoke(themes.define, wrong)
		expect(missing):toBe(nil)
		expect(complaint.errors[1].field):toBe("motion.feel")
	end)

	case("gives a named plate its own line and shadow, and the control shadow a share of the fill", function()
		local pkg = defineOk({
			identity = { id = "plates" },
			finish = {
				edge = { width = 6, role = "content" },
				depth = {
					lift = 12,
					side = 10,
					blur = 0,
					glow = 0,
					sheen = 0,
					strength = 1,
					controls = { lift = 8, side = 0, shade = 0.4 },
				},
				plates = {
					row = { edge = { width = 4 }, depth = { lift = 8, side = 0 } },
					quiet = { edge = { width = 0 }, depth = { lift = 0 } },
				},
			},
		})
		local row = assert(shadowOf(pkg, "finishPlate.row"))
		expect(shadowY(pkg, "finishPlate.row")):toBe(8)
		expect(assert(assert(row.offset).x).offset):toBe(0)
		expect(shadowBlur(pkg, "finishPlate.row")):toBe(0)
		expect(row.transparency):toBe(0)
		expect(assert(pkg.chrome)["plate-row"].shadow):toBe("finishPlate.row")
		expect(assert(pkg.chrome)["plate-quiet"].shadow):toBeNil()
		expect(themeSupport.plateReach(pkg)):toBe(12)
		expect(shadowOf(pkg, "finishPlate.quiet")):toBeNil()
		expect(shadowY(pkg, "finish")):toBe(12)
		expect(assert(pkg.chrome).panel.shadow):toBe("finish")
		local near = assert(shadowOf(pkg, "finishControl"))
		expect(near.shade):toBe(0.4)
		expect(shadowY(pkg, "finishControl")):toBe(8)
		expect(assert(assert(near.offset).x).offset):toBe(0)
		expect(assert(pkg.chrome).control.shadow):toBe("finishControl")
		local function at(selector: string): (number, Facet.ThemeRuleProperties)
			for index, rule in assert(pkg.rules) do
				if rule.selector == selector then
					return index, assert(rule.properties)
				end
			end
			error("No rule: " .. selector)
		end
		local plates = at(".facet-panel::UIStroke, .facet-sheet::UIStroke")
		local rowIndex, rowLine = at(".facet-plate-row::UIStroke")
		expect(rowIndex > plates):toBe(true)
		expect(rowLine.Thickness == 4):toBe(true)
		expect((Nodes.fields(rowLine.Color)).role):toBe("content")
		expect(rowLine.Transparency == 0):toBe(true)
		expect((select(2, at(".facet-plate-quiet::UIStroke"))).Transparency == 1):toBe(true)
		expect((select(2, at(".facet-plate-row.facet-disabled::UIStroke"))).Transparency == 0.6):toBe(true)
		local tinted = defineOk({
			identity = { id = "same" },
			finish = { look = "hard", depth = { controls = { shade = 0.5 } } },
		})
		expect(assert(shadowOf(tinted, "finishControl")).shade):toBe(0.5)
		expect(shadowY(tinted, "finishControl")):toBe(4)
		local keyed = defineOk({
			identity = { id = "level" },
			finish = {
				look = "flat",
				depth = { controls = { lift = 4, shade = 0.4 } },
				plates = { row = { edge = { width = 2 }, depth = { lift = 20, blur = 0 } } },
			},
		})
		expect(shadowOf(keyed, "finish")):toBeNil()
		expect(assert(keyed.chrome).panel == nil or assert(keyed.chrome).panel.shadow == nil):toBe(true)
		expect(shadowY(keyed, "finishControl")):toBe(4)
		expect(shadowBlur(keyed, "finishControl")):toBe(8)
		expect(assert(shadowOf(keyed, "finishControl")).shade):toBe(0.4)
		expect(assert(keyed.chrome).control.shadow):toBe("finishControl")
		expect(assert(keyed.chrome)["plate-row"].shadow):toBe("finishPlate.row")
		expect(themeSupport.plateReach(keyed)):toBe(20)
		local unlifted = defineOk({
			identity = { id = "bare-keys" },
			finish = { look = "hard", depth = { controls = { lift = 0 } } },
		})
		expect(shadowOf(unlifted, "finishControl")):toBeNil()
		expect(assert(unlifted.chrome).control == nil or assert(unlifted.chrome).control.shadow == nil):toBe(true)
		local softened = defineOk({
			identity = { id = "soft" },
			finish = { look = "raised", plates = { row = { depth = { lift = 4 } } } },
		})
		expect(shadowY(softened, "finishPlate.row")):toBe(4)
		expect(shadowBlur(softened, "finishPlate.row")):toBe(12)
		local glowing = defineOk({
			identity = { id = "lit" },
			finish = { look = "glow", plates = { row = { depth = { lift = 4 } } } },
		})
		expect(shadowY(glowing, "finishPlate.row")):toBe(4)
		expect(shadowBlur(glowing, "finishPlate.row")):toBe(8)
		expect(assert(shadowOf(glowing, "finishPlate.row")).transparency):toBeCloseTo(0.65, 5)
		local badPlates: { { field: string, plates: unknown } } = {
			{ field = "finish.plates.big row", plates = { ["big row"] = {} } },
			{ field = "finish.plates.row.depth", plates = { row = { depth = { sheen = 0.4 } } } },
			{ field = "finish.plates.row.width", plates = { row = { width = 2 } } },
			{ field = "finish.plates.row.look", plates = { row = { look = "flat" } } },
			{ field = "finish.plates.row.edge", plates = { row = { edge = 2 } } },
			{ field = "finish.plates.row.depth.blur", plates = { row = { depth = { lift = 0, blur = "x" } } } },
		}
		for _, bad in badPlates do
			local nothing, report = Nodes.invoke(
				themes.define,
				{ identity = { id = "wrong" }, finish = { look = "raised", plates = bad.plates } }
			)
			expect(nothing):toBe(nil)
			expect(report.errors[1].field):toBe(bad.field)
		end
	end)

	case("colors a shaded shadow from the fill of its control", function(own)
		local w = fresh(own)
		for _, live in { false, true } do
			local pkg = themes.neutralPackage()
			assert(pkg.chrome).control = {
				kind = "native",
				shadow = { shade = 0.5, offset = { y = { offset = 8 } }, blurRadius = { offset = 0 } },
			}
			local fill = Compose.cell(w.C3.new(1, 0.5, 0.2))
			local stop, target = Nodes.mount(w.runtime, function()
				local node = w.Host.TextButton { Text = "Buy" }
				w.runtime.mount(function()
					return themes.skin(w.runtime, if live then themeCell(pkg) else pkg, "control", {
						types = w.types,
						target = node,
						fill = fill,
					})
				end, node)
				return node
			end, w.engine.new("Folder"), "TextButton")
			local shadow = Nodes.as(target:FindFirstChild("ChromeShadow"), "UIShadow")
			expect(shadow.Color.R):toBeCloseTo(0.5, 5)
			expect(shadow.Color.G):toBeCloseTo(0.25, 5)
			expect(shadow.Color.B):toBeCloseTo(0.1, 5)
			fill:set(w.C3.new(0.2, 1, 0.4))
			expect(shadow.Color.R):toBeCloseTo(0.1, 5)
			expect(shadow.Color.G):toBeCloseTo(0.5, 5)
			stop()
		end
	end)

	case("draws the finish edge inside the box, on plates and on controls", function(own)
		local w = fresh(own)
		local Inner = w.E.BorderStrokePosition.Inner
		local pkg = defineOk({
			identity = { id = "inked" },
			finish = {
				edge = { width = 4, role = "content", controls = true },
				depth = { lift = 0, glow = 0, sheen = 0 },
			},
		})
		local sheet = sheetOf(w, themeCell(pkg))
		for _, sel in { ".facet-sheet::UIStroke", ".facet-stepper-button::UIStroke" } do
			local p = style(sheet, sel, true)
			expect(p.Thickness):toBe(4)
			expect(p.BorderStrokePosition):toBe(Inner)
		end
		for _, sel in
			{
				".facet-button.facet-appearance-bare::UIStroke",
				".facet-button.facet-toggle-row::UIStroke",
				".facet-button.facet-toggle-plain::UIStroke",
				".facet-button.facet-appearance-utility::UIStroke",
				".facet-outlined::UIStroke",
				".facet-card-text > .facet-card-body::UIStroke",
				".facet-card-text >> .facet-card-inflow::UIStroke",
			}
		do
			expect(style(sheet, sel, true).Transparency):toBe(1)
		end
		expect(style(sheet, ".facet-button::UIStroke", true).Thickness):toBe(4)
		expect(style(sheet, ".facet-button.facet-disabled::UIStroke", true).Transparency):toBe(0.6)
		expect(style(sheet, ".facet-outline-floating", true).Thickness):toBe(4)
		expect(
			ruleOrder(sheet, ".facet-button.facet-appearance-bare::UIStroke")
				> ruleOrder(sheet, ".facet-button.facet-disabled::UIStroke")
		):toBe(true)
		expect(ruleOrder(sheet, ".facet-button.facet-disabled::UIStroke") > ruleOrder(sheet, ".facet-button::UIStroke")):toBe(
			true
		)
		expect(ruleOrder(sheet, ".facet-outlined::UIStroke") > ruleOrder(sheet, ".facet-panel::UIStroke")):toBe(true)
		local inner = ".facet-card-text > .facet-card-body::UIStroke"
		expect(ruleOrder(sheet, inner) > ruleOrder(sheet, ".facet-panel::UIStroke")):toBe(true)
		expect(ruleOrder(sheet, inner) > ruleOrder(sheet, ".facet-button::UIStroke")):toBe(true)
		expect(styleRules.resolve(sheet, taggedFrame(w, { "facet-outline", "facet-outline-tooltip" }), "Thickness")):toBe(
			1
		)
	end)

	case("washes a finish sheen over a plate that stays opaque", function(own)
		local w = fresh(own)
		local pkg = defineOk({
			identity = { id = "washed" },
			finish = { edge = { width = 0 }, depth = { lift = 0, glow = 0, sheen = 0.2, role = "accent" } },
		})
		local sheet = sheetOf(w, themeCell(pkg))
		for _, pt in gradient(style(sheet, ".facet-panel::UIGradient", true).Transparency).Keypoints do
			expect(pt.Value):toBe(0)
		end
		expect(typeof(style(sheet, ".facet-panel", true).BackgroundColor3)):toBe("Color3")
		local status = styleRules.resolve(sheet, taggedFrame(w, { "facet-status-error" }), "BackgroundColor3")
		local panel = taggedFrame(w, { "facet-panel", "facet-status-surface", "facet-status-error" })
		expect(styleRules.resolve(sheet, panel, "BackgroundColor3")):toBe(status)
		local sel = styleRules.resolve(sheet, taggedFrame(w, { "facet-selected" }), "BackgroundColor3")
		expect(styleRules.resolve(sheet, taggedFrame(w, { "facet-panel", "facet-selected" }), "BackgroundColor3")):toBe(
			sel
		)
	end)

	case("ends a sheen wash at the washed top and the plain fill, on dark and light palettes", function(own)
		local w = fresh(own)
		for _, light in { false, true } do
			local pkg = themes.neutralPackage()
			if light then
				local pal = table.clone(pkg.style.themes[1])
				pal.colors = table.clone(pal.colors)
				pal.colors.surface = { r = 0.92, g = 0.93, b = 0.95 }
				pal.colors.surfaceStrong = { r = 1, g = 1, b = 1 }
				pal.colors.content = { r = 0.1, g = 0.1, b = 0.12 }
				pal.colors.contentStrong = { r = 0, g = 0, b = 0 }
				pal.colors.accent = { r = 0.1, g = 0.4, b = 0.9 }
				pal.extra = if pal.extra then table.clone(pal.extra) else {}
				assert(pal.extra).contentSecondary = nil
				assert(pal.extra).onSelected = { r = 1, g = 1, b = 1 }
				pkg.style.themes = { pal }
			end
			local def = Nodes.fields(table.clone(pkg))
			def.identity = { id = if light then "washed-light" else "washed-dark" }
			def.finish = { edge = { width = 0 }, depth = { lift = 0, glow = 0, sheen = 0.3, role = "accent" } }
			local sheet, stop = sheetOf(w, themeCell(assert((Nodes.invoke(themes.define, def)))))
			local base = style(sheet, ".facet-panel", true).BackgroundColor3
			local keys = (style(sheet, ".facet-panel::UIGradient", true).Color).Keypoints
			local top = style(sheet, ".facet-tail-floating.facet-tail-edge-bottom", true).BackgroundColor3
			local fill = style(sheet, ".facet-tail-floating.facet-tail-edge-top", true).BackgroundColor3
			local function painted(s: Color3): Color3
				return w.C3.new(base.R * s.R, base.G * s.G, base.B * s.B)
			end
			local function near(a: Color3, b: Color3): boolean
				return math.abs(a.R - b.R) < 1e-4 and math.abs(a.G - b.G) < 1e-4 and math.abs(a.B - b.B) < 1e-4
			end
			expect(near(painted(keys[1].Value), top)):toBe(true)
			expect(near(painted(keys[#keys].Value), fill)):toBe(true)
			expect(near(top, fill)):toBe(false)
			if light then
				expect(near(fill, w.C3.new(1, 1, 1))):toBe(true)
			end
			stop()
		end
	end)
end
