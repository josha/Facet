--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local ThemeTypes = require("../src/ui/theme_types")
local InputProps = require("../src/ui/input_props")
local controls = require("../src/ui")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local themeSupport = require("../src/ui/theme_support")
local Nodes = require("./lib/nodes")
local World = require("./lib/world")
local transitionOf = require("./lib/transition")
local styleRules = require("./lib/style_rules")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local fresh = require("./native_themes_media_fixtures").fresh
	local themeCell = require("./native_themes_media_fixtures").themeCell
	local defineOk = require("./native_themes_media_fixtures").defineOk
	local sheetOf = require("./native_themes_media_fixtures").sheetOf
	local ruleOf = require("./native_themes_media_fixtures").ruleOf
	local style = require("./native_themes_media_fixtures").style
	local taggedFrame = require("./native_themes_media_fixtures").taggedFrame
	local function checkStateCycle(
		w: World.World,
		button: TextButton,
		art: ImageLabel,
		enabled: Compose.Value<boolean>,
		idle: string,
		hover: string,
		press: string,
		disabled: string,
		hoverColor: Color3?
	)
		local G = w.E.GuiState
		expect(art.Image):toBe(idle)
		w.poke(button, "GuiState", G.Hover)
		expect(art.Image):toBe(hover)
		if hoverColor then
			expect(art.ImageColor3):toBe(hoverColor)
		end
		w.poke(button, "GuiState", G.Press)
		expect(art.Image):toBe(press)
		enabled:set(false)
		expect(art.Image):toBe(disabled)
		enabled:set(true)
		w.poke(button, "GuiState", G.Idle)
		expect(art.Image):toBe(idle)
	end
	local case = Cases.bdd(it, "native_themes_media::native themes and media::")

	case("keeps authored Button chrome states over emphasis artwork", function(own)
		local pkg = themes.neutralPackage()
		local palette = pkg.style.themes[1]
		palette.colors.accent = { r = 1, g = 0.7, b = 0.4 }
		palette.colors.onAccent = { r = 0, g = 0, b = 0 }
		pkg.assets = {
			rest = { contentId = "rbxassetid://100" },
			selected = { contentId = "rbxassetid://101" },
			hover = { contentId = "rbxassetid://102" },
			pressed = { contentId = "rbxassetid://103" },
			disabled = { contentId = "rbxassetid://104" },
		}
		local hover: ThemeTypes.AssetLink = { asset = "hover", tint = { r = 0.75, g = 0.5, b = 0.25 } }
		local variants: ThemeTypes.AssetVariants = {
			default = "rest",
			selected = "selected",
			hover = hover,
			pressed = "pressed",
			disabled = "disabled",
		}
		assert(pkg.chrome).control = { kind = "fill", asset = variants }
		local w = fresh(own, { theme = assert((themes.define(pkg))) })
		local enabled = Compose.cell(true)
		local stop, button = Nodes.mount(w.runtime, function()
			return w.UI.Button { label = "Continue", appearance = "emphasis", enabled = enabled }
		end, w.engine.new("ScreenGui"), "TextButton")
		w.track(stop)
		local art = Nodes.get(button, "control1", "ImageLabel")
		checkStateCycle(
			w,
			button,
			art,
			enabled,
			"rbxassetid://101",
			"rbxassetid://102",
			"rbxassetid://103",
			"rbxassetid://104",
			w.C3.new(0.75, 0.5, 0.25)
		)
		expect(button:HasTag("facet-selected")):toBe(false)
	end, "native_themes_media::emphasis-chrome-state-precedence")

	case("uses emphasis fallback on edges and inherited corners", function(own)
		local w = fresh(own)
		local pkg = themes.neutralPackage()
		local palette = pkg.style.themes[1]
		palette.colors.accent = { r = 1, g = 0.7, b = 0.4 }
		palette.colors.onAccent = { r = 0, g = 0, b = 0 }
		pkg.assets = {
			rest = { contentId = "rbxassetid://100" },
			selected = { contentId = "rbxassetid://101" },
			hover = { contentId = "rbxassetid://102" },
			corner = { contentId = "rbxassetid://103" },
			cornerHover = { contentId = "rbxassetid://104" },
		}
		local layerArt: ThemeTypes.AssetVariants = { default = "rest", selected = "selected", hover = "hover" }
		local cornerArt: ThemeTypes.AssetVariants = { default = "corner", selected = "selected", hover = "cornerHover" }
		local recipes: { ThemeTypes.SkinLayer } = {
			{ kind = "edges", asset = layerArt },
			{ kind = "corners", asset = layerArt, topRight = cornerArt },
		}
		for _, recipe in recipes do
			assert(pkg.chrome).control = recipe
			local UI = controls(Compose, w.runtime, { types = w.types, theme = assert((themes.define(pkg))) })
			local stop, button = Nodes.mount(w.runtime, function()
				return UI.Button { label = "Continue", appearance = "emphasis" }
			end, w.engine.new("ScreenGui"), "TextButton")
			local corners = recipe.kind == "corners"
			local inherited = Nodes.get(button, if corners then "control1topLeft" else "control1top", "ImageLabel")
			local explicit = if corners then Nodes.get(button, "control1topRight", "ImageLabel") else nil
			expect(inherited.Image):toBe("rbxassetid://101")
			if explicit then
				expect(explicit.Image):toBe("rbxassetid://103")
			end
			w.poke(button, "GuiState", w.E.GuiState.Hover)
			expect(inherited.Image):toBe("rbxassetid://102")
			if explicit then
				expect(explicit.Image):toBe("rbxassetid://104")
			end
			stop()
		end
	end, "native_themes_media::emphasis-multipart-chrome")

	case("updates a row icon's art across button states beside a static trailing icon", function(own)
		for _, withTrailing in { true, false } do
			local pkg = themes.neutralPackage()
			pkg.icons = {
				rowState = {
					default = "rbxassetid://100",
					hover = "rbxassetid://101",
					pressed = "rbxassetid://102",
					disabled = "rbxassetid://103",
				},
				fixed = "rbxassetid://104",
			}
			local w = fresh(own, { theme = pkg })
			local enabled = Compose.cell(true)
			local stop, button = Nodes.mount(w.runtime, function()
				local props: InputProps.ButtonProps = {
					row = { title = "Row", icon = "rowState" },
					trailingIcon = if withTrailing then "fixed" else nil,
					enabled = enabled,
					onActivate = function() end,
				}
				return w.UI.Button "Row"(props)
			end, w.engine.new("ScreenGui"), "TextButton")
			w.track(stop)
			local icon = Nodes.get(button, "LeadingIcon", "ImageLabel")
			checkStateCycle(
				w,
				button,
				icon,
				enabled,
				"rbxassetid://100",
				"rbxassetid://101",
				"rbxassetid://102",
				"rbxassetid://103"
			)
			if withTrailing then
				expect(Nodes.get(button, "TrailingIcon", "ImageLabel").Image):toBe("rbxassetid://104")
			end
		end
	end, "native_themes_media::row-icon-button-states")

	it("scales the caption outline at ten feet and keeps its opacity", function()
		local pkg = themes.neutralPackage()
		local far, near = themes.forDistance(pkg, "ten-foot").metrics.controls.button, pkg.metrics.controls.button
		expect(far.captionStroke):toBeGreaterThan(near.captionStroke)
		expect(far.captionStrokeOpacity):toBe(near.captionStrokeOpacity)
	end)

	case("ten-foot text never drops below the console reading floors", function()
		local pkg = defineOk({ identity = { id = "floors", displayName = "Floors" } })
		local far, near = themes.forDistance(pkg, "ten-foot").metrics.typography, pkg.metrics.typography
		local smallest = math.huge
		for _, entry in near do
			smallest = math.min(smallest, entry.size)
		end
		for role, entry in far do
			local size = near[role].size
			expect(entry.size >= (if size == smallest then 28 else 32)):toBe(true)
			expect(entry.size >= math.floor(size * 1.5 + 0.5)):toBe(true)
			for other, peer in far do
				if near[other].size < size then
					expect(peer.size < entry.size):toBe(true)
				elseif near[other].size == size then
					expect(peer.size):toBe(entry.size)
				end
			end
		end
	end, "native_themes_media::ten-foot-text-floors")

	case("keeps each fade stroke presence selector on its theme motion token", function(own)
		local w = fresh(own)
		local pkg = themes.neutralPackage()
		local hoverProps: ThemeTypes.AuthoredRuleProperties = { Thickness = 2 }
		local pressProps: ThemeTypes.AuthoredRuleProperties = { Thickness = 3 }
		pkg.rules = {
			{ selector = ".facet-button:Hover::UIStroke", properties = hoverProps },
			{ selector = ".facet-button:Press::UIStroke", properties = pressProps },
		}
		local sheet = sheetOf(w, pkg)
		local checked = 0
		for _, child in sheet:GetChildren() do
			local rule = Nodes.as(child, "StyleRule")
			if string.find(rule.Name, "presence", 1, true) then
				for _, sel in string.split(rule.Selector, ", ") do
					local role = if string.find(sel, ":Press", 1, true)
						then "Press"
						elseif string.find(sel, ":Hover", 1, true) then "Hover"
						else "Normal"
					expect(rule:GetPropertyTransitions().Transparency):toBe("$FacetMotion" .. role)
					checked += 1
				end
			end
		end
		expect(checked > 0):toBe(true)
	end)

	case("keeps disabled emphasis text readable after a consumer changes its accent pair", function(own)
		local w = fresh(own)
		local pkg = themes.neutralPackage()
		pkg.style.themes[1].colors.accent = { r = 0.76, g = 0.96, b = 0.27 }
		pkg.style.themes[1].colors.onAccent = { r = 0.06, g = 0.09, b = 0.12 }
		local sheet = sheetOf(w, pkg)
		local node = w.engine.new("TextButton")
		node:AddTag("facet-accent")
		node:AddTag("facet-disabled")
		local opacity = styleRules.resolve(sheet, node, "TextTransparency")
		assert(type(opacity) == "number")
		local ink, bg = w.C3.new(0.06, 0.09, 0.12), w.C3.new(0.76, 0.96, 0.27)
		expect(opacity < 0.4):toBe(true)
		expect(themeSupport.contrast(ink:Lerp(bg, opacity), bg) >= 4.5):toBe(true)
	end)

	case("keeps the own text of a disabled captioned Button hidden under its caption", function(own)
		local w = fresh(own)
		local sheet = sheetOf(w, themes.neutralPackage())
		for _, role in { "facet-role-default", "facet-accent", "facet-role-destructive", "facet-appearance-inverse" } do
			local node = w.engine.new("TextButton")
			node:AddTag("facet-button")
			node:AddTag("facet-button-captioned")
			node:AddTag(role)
			expect(styleRules.resolve(sheet, node, "TextTransparency")):toBe(1)
			node:AddTag("facet-disabled")
			expect(styleRules.resolve(sheet, node, "TextTransparency")):toBe(1)
		end
		local bare = w.engine.new("TextButton")
		bare:AddTag("facet-button")
		bare:AddTag("facet-appearance-bare")
		expect(styleRules.resolve(sheet, bare, "PaddingLeft", "UIPadding")):toBe(w.types.UDim.new(0, 0))
		expect(styleRules.resolve(sheet, bare, "PaddingTop", "UIPadding")):toBe(w.types.UDim.new(0, 0))
	end)

	case("installs motion tokens before a palette token starts a theme transition", function(own)
		local w = fresh(own)
		local nextPkg = themes.neutralPackage()
		nextPkg.metrics.motion.normal = 0.4
		nextPkg.style.themes[1].colors.content = { r = 0.8, g = 0.8, b = 0.8 }
		local source = Compose.cell(assert((themes.define(themes.neutralPackage()))))
		local sheet = sheetOf(w, source)
		local observed: number? = nil
		local conn = sheet:GetAttributeChangedSignal("FacetColor_content"):Connect(function()
			observed = assert(transitionOf(ruleOf(sheet, ".facet-text"), "TextColor3")).Time
		end)
		own(function()
			conn:Disconnect()
		end)
		source:set(assert((themes.define(nextPkg))))
		expect(observed):toBeFloat32(0.4)
	end)

	case("compiles an edited copy of a package apart from an unedited copy", function(own)
		local w = fresh(own)
		local function contentColor(pkg: Facet.ThemePackage): unknown
			return sheetOf(w, pkg):GetAttribute("FacetColor_content")
		end
		local plain, again = contentColor(themes.neutralPackage()), contentColor(themes.neutralPackage())
		local edited = themes.neutralPackage()
		edited.style.themes[1].colors.content = { r = 0.8, g = 0.9, b = 1 }
		expect(plain ~= nil):toBe(true)
		expect(again):toBe(plain)
		expect(contentColor(edited) ~= plain):toBe(true)
	end)

	case("swaps a palette with one token write and no control or rule work", function(own)
		local first = assert((themes.define(themes.neutralPackage())))
		local tinted = themes.neutralPackage()
		tinted.style.themes[1].colors.content = { r = 0.8, g = 0.9, b = 1 }
		local second = assert((themes.define(tinted)))
		local source = Compose.cell(first)
		local w = fresh(own, { theme = source })
		local stop, root = Nodes.mount(w.runtime, function()
			return w.Host.Folder "Screen" {
				themes.createStyleSheet(w.runtime, source, { types = w.types }),
				w.UI.Button "Action" { label = "Action", onActivate = function() end },
			}
		end, w.engine.new("Folder"), "Folder")
		w.track(stop)
		local sheet = assert(root:FindFirstChildWhichIsA("StyleSheet"))
		source:set(second)
		source:set(first)
		local writes: { string } = {}
		local obs = w.engine.environment.observe(function(ev)
			if ev.operation == "setProperty" or ev.operation == "setAttribute" then
				table.insert(writes, `{ev.object.ClassName}.{tostring(ev.member)}`)
			end
		end)
		source:set(second)
		obs:Disconnect()
		expect(writes):toEqual({ "StyleSheet.FacetColor_content" })
		expect(sheet:GetAttribute("FacetColor_content")):toBe(w.C3.new(0.8, 0.9, 1))
		source:set(first)
		expect(sheet:GetAttribute("FacetColor_content") == w.C3.new(0.8, 0.9, 1)):toBe(false)
	end)

	case("mounts a rule only once an instance carries every class its selector names", function(own)
		local w = fresh(own)
		type Listener = { callback: (Instance) -> (), connected: boolean }
		local tagged: { [string]: boolean } = { ["facet-text"] = true }
		local listeners: { [string]: { Listener } } = {}
		local fake = {
			GetTagged = function(_: unknown, class: string): { Instance }
				return if tagged[class] then { w.engine.new("Frame") } else {}
			end,
			GetInstanceAddedSignal = function(_: unknown, class: string)
				return {
					Connect = function(_: unknown, callback: (Instance) -> ())
						local entry: Listener = { callback = callback, connected = true }
						listeners[class] = listeners[class] or {}
						table.insert(listeners[class], entry)
						return {
							Disconnect = function()
								entry.connected = false
							end,
						}
					end,
				}
			end,
		}
		local function has(sheet: StyleSheet, selector: string): boolean
			for _, child in sheet:GetChildren() do
				if table.find(string.split(Nodes.as(child, "StyleRule").Selector, ", "), selector) ~= nil then
					return true
				end
			end
			return false
		end
		local everything = sheetOf(w, themes.neutralPackage())
		local sheet, stop = sheetOf(w, themes.neutralPackage(), {
			collectionService = Nodes.service(fake, "CollectionService"),
		})
		expect(has(sheet, ".facet-text")):toBe(true)
		expect(has(sheet, ".facet-validation")):toBe(false)
		expect(#sheet:GetChildren() < #everything:GetChildren()):toBe(true)
		tagged["facet-validation"] = true
		for _, listener in listeners["facet-validation"] or {} do
			if listener.connected then
				listener.callback(w.engine.new("Frame"))
			end
		end
		expect(has(sheet, ".facet-validation")):toBe(true)
		expect(style(sheet, ".facet-validation").TextColor3):toBe(style(everything, ".facet-validation").TextColor3)
		stop()
		local open = 0
		for _, list in listeners do
			for _, listener in list do
				if listener.connected then
					open += 1
				end
			end
		end
		expect(open):toBe(0)
	end)

	case("keeps palette roles distinct and updates their native tokens without rewriting color rules", function(own)
		local w = fresh(own)
		local pkg = themes.neutralPackage()
		pkg.style.themes[1].colors.accent = pkg.style.themes[1].colors.danger
		local alt = table.clone(pkg.style.themes[1])
		alt.name = "Alternate"
		alt.colors = table.clone(alt.colors)
		alt.colors.accent = { r = 0.2, g = 0.3, b = 0.4 }
		table.insert(pkg.style.themes, alt)
		local palette = Compose.cell(pkg.style.defaultTheme)
		local sheet = sheetOf(w, assert((themes.define(pkg))), { theme = palette })
		local writes = 0
		for _, sel in { ".facet-text", ".facet-accent-text" } do
			local rule = ruleOf(sheet, sel)
			local methods = Nodes.fields(rule)
			local set = rule.SetProperties
			methods.SetProperties = function(self: StyleRule, properties: { [string]: unknown })
				writes += 1
				set(self, properties)
			end
		end
		local content = style(sheet, ".facet-validation").TextColor3
		palette:set("Alternate")
		expect(style(sheet, ".facet-validation").TextColor3):toBe(content)
		expect(style(sheet, ".facet-accent-text").TextColor3):toBe(w.C3.new(0.2, 0.3, 0.4))
		expect(writes):toBe(0)
		palette:set(pkg.style.defaultTheme)
		expect(style(sheet, ".facet-accent-text").TextColor3):toBe(content)
		expect(writes):toBe(0)
	end)

	case("styles the outline and the tint of a panel tail from the panel of the theme", function(own)
		local function resolved(
			def: Facet.ThemeDefinition,
			tags: { string },
			property: string,
			holder: { string }?
		): unknown
			local w = fresh(own)
			local sheet = sheetOf(w, themeCell(assert((Nodes.invoke(themes.define, def)))))
			local node = taggedFrame(w, tags)
			if holder then
				local plate, folder = taggedFrame(w, holder), w.engine.new("Folder")
				folder.Parent = plate
				node.Parent = folder
			end
			return styleRules.resolve(sheet, node, property)
		end
		local outline = { "facet-outline", "facet-outline-panel" }
		expect(resolved({ identity = { id = "plain" } }, outline, "Transparency")):toBe(1)
		local inked: Facet.ThemeDefinition = {
			identity = { id = "inked" },
			finish = { edge = { width = 3, role = "content" }, depth = { lift = 0, glow = 0, sheen = 0 } },
		}
		expect(resolved(inked, outline, "Thickness")):toBe(3)
		expect(resolved(inked, outline, "Transparency")):toBe(0)
		local edge: ThemeTypes.AuthoredRuleProperties = { Thickness = 5, Transparency = 0.2 }
		local ruled: Facet.ThemeDefinition = {
			identity = { id = "ruled" },
			rules = { { selector = ".facet-panel::UIStroke", properties = edge } },
		}
		expect(resolved(ruled, outline, "Thickness")):toBe(5)
		expect(resolved(ruled, outline, "Transparency")):toBe(0.2)
		local plain: Facet.ThemeDefinition = { identity = { id = "plain" } }
		local tail = { "facet-tail", "facet-tail-panel" }
		local warned = resolved(plain, tail, "BackgroundColor3", { "facet-status-surface", "facet-status-error" })
		expect(warned ~= resolved(plain, tail, "BackgroundColor3")):toBe(true)
		expect(warned):toBe(resolved(plain, { "facet-status-error" }, "BackgroundColor3"))
	end)
end
