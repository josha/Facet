--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local FixtureRoblox = require("@verify/src/roblox")
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local Icons = require("../src/ui/icons")
local ThemeTypes = require("../src/ui/theme_types")
local MediaTypes = require("../src/ui/media_types")
local MediaProps = require("../src/ui/media_props")
local InputProps = require("../src/ui/input_props")
local Shared = require("../src/ui/types")
local context = require("../src/ui/context")
local controls = require("../src/ui")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local themeSupport = require("../src/ui/theme_support")
local mediaReadiness = require("../src/ui/media_readiness")
local mediaAsyncImage = require("../src/ui/media_async_image")
local nativeDecoration = require("../src/ui/native_decoration")
local StandardIcons = require("../examples/standard_icons")
local Nodes = require("./lib/nodes")
local World = require("./lib/world")
local engineLib = require("./lib/native_engine")
local transitionOf = require("./lib/transition")
local styleProperties = require("./lib/style_properties")
local styleRules = require("./lib/style_rules")
local mediaFamily = require("./lib/control_families").media

type Use = Compose.Use
type MotionLevel = Shared.MotionLevel
type ThemeOptions = ThemeTypes.ThemeOptions
type FixtureShadow = typeof(require("@repo/tools/typecheck/aliases").FixtureShadow)

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect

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

	local function motionToggle(): (Compose.Value<boolean>, MotionLevel)
		local reduced = Compose.cell(false)
		local level = (
			Compose.formula(function(use: Use): "normal" | "limited" | "none"
				return if use(reduced) then "none" else "normal"
			end) :: unknown
		) :: MotionLevel
		return reduced, level
	end

	local function stubTask(own: (() -> ()) -> (), target: unknown): ({ thread }, () -> ())
		assert(type(target) == "function")
		local env = getfenv(target) :: { task: { defer: (() -> ()) -> thread, cancel: (thread) -> () } }
		local original = env.task
		local pending: { thread } = {}
		env.task = {
			defer = function(callback: () -> ()): thread
				local co = coroutine.create(callback)
				table.insert(pending, co)
				return co
			end,
			cancel = function(co: thread)
				coroutine.close(co)
			end,
		}
		own(function()
			env.task = original
		end)
		return pending,
			function()
				for _, co in pending do
					if coroutine.status(co) == "suspended" then
						expect((coroutine.resume(co))):toBe(true)
					end
				end
			end
	end

	local function shadowOf(pkg: ThemeTypes.ReadOnlyThemePackage, name: string): ThemeTypes.Shadow?
		return if pkg.style.shadows then pkg.style.shadows[name] else nil
	end

	local function shadowY(pkg: ThemeTypes.ReadOnlyThemePackage, name: string): number
		return assert(assert(assert(shadowOf(pkg, name)).offset).y).offset :: number
	end

	local function shadowBlur(pkg: ThemeTypes.ReadOnlyThemePackage, name: string): number
		return assert(assert(shadowOf(pkg, name)).blurRadius).offset :: number
	end

	local function taggedFrame(w: World.World, tags: { string }): Frame
		local frame = w.engine.new("Frame")
		for _, tag in tags do
			frame:AddTag(tag)
		end
		return frame
	end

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

	describe("sound icon catalog", function()
		local case = Cases.bdd(it, "native_themes_media::sound icon catalog::")
		case("provides bundled sound placeholders and preserves theme overrides", function()
			for _, name in { "speaker", "volume", "mute" } do
				local entry = assert(Icons.resolve(name))
				expect(
					string.find(assert(entry.contentId), "rbxasset://textures/ui/VoiceChat/SpeakerLight/", 1, true) == 1
				):toBe(true)
				expect(Facet.themes.resolveIcon({}, name)):toBe(entry.contentId)
			end
			local catalog: { [string]: ThemeTypes.IconEntry } = { mute = "rbxassetid://123" }
			local override: ThemeTypes.IconRegistry = { icons = catalog }
			expect(Facet.themes.resolveIcon(override, "mute")):toBe("rbxassetid://123")
		end)
	end)

	describe("game glyph catalog", function()
		local case = Cases.bdd(it, "native_themes_media::game glyph catalog::")
		case("registers game glyphs as standard art below theme icons", function()
			local names = {
				"star",
				"heart",
				"chat",
				"gift",
				"coin",
				"gem",
				"bag",
				"trophy",
				"crown",
				"lock",
				"bolt",
				"wrench",
				"timer",
				"car",
			}
			for _, name in names do
				local art = assert(Icons.ART[name], name)
				expect(art.assetName):toBe("facet_icon_" .. name)
				expect(art.tintRole):toBe("content")
				expect(art.contentId):toBe(StandardIcons.CONTENT[name])
				expect(Facet.themes.resolveIcon({}, name)):toBe(StandardIcons.CONTENT[name])
				local standard = StandardIcons.apply(Facet.themes.neutralPackage())
				expect(Facet.themes.resolveIcon(standard, name)):toBe(StandardIcons.CONTENT[name])
				expect(Facet.themes.resolveIcon(standard, name .. ".fill")):toBe(StandardIcons.CONTENT[name])
				local catalog: { [string]: ThemeTypes.IconEntry } = { [name] = "rbxassetid://7" }
				local themed: ThemeTypes.IconRegistry = { icons = catalog }
				expect(Facet.themes.resolveIcon(themed, name)):toBe("rbxassetid://7")
			end
			expect(Facet.themes.resolveIcon(StandardIcons.apply(Facet.themes.neutralPackage()), "person")):toBe(
				StandardIcons.CONTENT.person
			)
			expect(Facet.themes.resolveIcon({}, "kart")):toBe(nil)
		end)
	end)

	describe("native themes and media", function()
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
			local cornerArt: ThemeTypes.AssetVariants =
				{ default = "corner", selected = "selected", hover = "cornerHover" }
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
			local opacity = styleRules.resolve(sheet, node, "TextTransparency") :: number
			local ink, bg = w.C3.new(0.06, 0.09, 0.12), w.C3.new(0.76, 0.96, 0.27)
			expect(opacity < 0.4):toBe(true)
			expect(themeSupport.contrast(ink:Lerp(bg, opacity), bg) >= 4.5):toBe(true)
		end)

		case("keeps the own text of a disabled captioned Button hidden under its caption", function(own)
			local w = fresh(own)
			local sheet = sheetOf(w, themes.neutralPackage())
			for _, role in
				{ "facet-role-default", "facet-accent", "facet-role-destructive", "facet-appearance-inverse" }
			do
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
				collectionService = (fake :: unknown) :: CollectionService,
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
				local methods = (rule :: unknown) :: { SetProperties: (StyleRule, ThemeTypes.RuleProperties) -> () }
				local set = methods.SetProperties
				methods.SetProperties = function(self, properties)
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
				local sheet = sheetOf(w, themeCell(assert((themes.define(def)))))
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
					expect(assert(scaled.chrome).control == nil or assert(scaled.chrome).control.shadow == nil):toBe(
						true
					)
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
			local marked = defineOk(({
				identity = { id = "tinted" },
				style = { themes = { { name = "Dark", extra = { brand = { r = 1, g = 0, b = 0 } } } } },
			} :: unknown) :: Facet.ThemeDefinition)
			expect(assert(marked.style.themes[1].extra).brand):toEqual({ r = 1, g = 0, b = 0 })
			expect(assert(marked.style.themes[1].extra).control):toEqual(assert(source[1].extra).control)
			expect(assert(marked.style.themes[1].extra).contentSecondary):toEqual(
				assert(source[1].extra).contentSecondary
			)
			local freshPkg, freshReport = themes.define(definition {
				identity = { id = "unknown" },
				style = { themes = { { name = "Dark" }, { name = "Aurora" } } },
				finish = { look = "raised" },
			})
			expect(freshPkg ~= nil):toBe(true)
			expect(#freshReport.errors):toBe(0)
			expect(assert(freshPkg).style.themes[2].colors):toBeNil()
			local bareBase = themes.neutralPackage()
			bareBase.style = nil :: never
			local partial =
				{ identity = { id = "partial" }, base = bareBase, style = { themes = { { name = "Dark" } } } }
			expect((pcall(themes.define, partial :: never))):toBe(true)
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
			local quiet, quietReport =
				themes.define(definition { identity = { id = "flat" }, finish = { look = "flat" } })
			expect(shadowOf(assert(quiet), "finish") == nil):toBe(true)
			expect(quietReport.ok):toBe(true)
			local odd = { identity = { id = "odd" }, finish = { look = "shiny" } }
			local none, refused = themes.define(odd :: never)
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
			expect(assert(quick.metrics.motion.springs).control.period < assert(neutral.springs).control.period):toBe(
				true
			)
			expect((quick :: { read motion: unknown? }).motion):toBe(nil)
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
			expect(assert(kept.metrics.motion.springs).move.period):toBe(
				assert(quick.metrics.motion.springs).move.period
			)
			local quieted = defineOk({ identity = { id = "settled" }, base = bouncy, motion = { feel = "calm" } })
			expect(assert(quieted.metrics.motion.materialize).popOvershoot):toBe(
				assert(slow.metrics.motion.materialize).popOvershoot
			)
			expect(assert(quieted.metrics.motion.springs).flick.damping):toBe(
				assert(slow.metrics.motion.springs).flick.damping
			)
			local wrong = { identity = { id = "wrong" }, motion = { feel = "wobbly" } }
			local missing, complaint = themes.define(wrong :: never)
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
			expect((rowLine.Color :: { read role: string }).role):toBe("content")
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
				local nothing, report = themes.define(
					{ identity = { id = "wrong" }, finish = { look = "raised", plates = bad.plates } } :: never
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
				local shadow = target:FindFirstChild("ChromeShadow") :: FixtureShadow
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
			expect(
				ruleOrder(sheet, ".facet-button.facet-disabled::UIStroke") > ruleOrder(sheet, ".facet-button::UIStroke")
			):toBe(true)
			expect(ruleOrder(sheet, ".facet-outlined::UIStroke") > ruleOrder(sheet, ".facet-panel::UIStroke")):toBe(
				true
			)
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
			for _, pt in
				((style(sheet, ".facet-panel::UIGradient", true).Transparency :: unknown) :: NumberSequence).Keypoints
			do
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
				local def = (table.clone(pkg) :: unknown) :: Facet.ThemeDefinition
				def.identity = { id = if light then "washed-light" else "washed-dark" }
				def.finish = { edge = { width = 0 }, depth = { lift = 0, glow = 0, sheen = 0.3, role = "accent" } }
				local sheet, stop = sheetOf(w, themeCell(assert((themes.define(def)))))
				local base = style(sheet, ".facet-panel", true).BackgroundColor3 :: Color3
				local keys = (style(sheet, ".facet-panel::UIGradient", true).Color :: ColorSequence).Keypoints
				local top = style(sheet, ".facet-tail-floating.facet-tail-edge-bottom", true).BackgroundColor3 :: Color3
				local fill = style(sheet, ".facet-tail-floating.facet-tail-edge-top", true).BackgroundColor3 :: Color3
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

		case("resolves authored metric rules through distance and theme changes", function(own)
			local w = fresh(own)
			local def = themes.neutralPackage()
			def.metrics.strokes.outline = 3
			def.rules = {
				{ selector = ".toy::UIStroke", properties = { Thickness = { metric = "strokes.outline" } } },
				{ selector = ".toy", properties = { TextSize = { metric = "typography.title.size" }, Rotation = 3 } },
			}
			local pkg = assert((themes.define(def)))
			local chosen, distant = themeCell(pkg), Compose.cell(false)
			local sheet = sheetOf(w, chosen, { tenFoot = distant })
			expect(style(sheet, ".toy::UIStroke").Thickness):toBe(3)
			distant:set(true)
			expect(style(sheet, ".toy::UIStroke").Thickness):toBe(4.5)
			expect(style(sheet, ".toy").TextSize):toBe(
				themes.forDistance(pkg, "ten-foot").metrics.typography.title.size
			)
			expect(style(sheet, ".toy").Rotation):toBe(3)
			def.metrics.strokes.outline = 4
			chosen:set(assert((themes.define(def))))
			expect(style(sheet, ".toy::UIStroke").Thickness):toBe(6)
			distant:set(false)
			expect(style(sheet, ".toy::UIStroke").Thickness):toBe(4)
		end)

		case("resolves authored data values for native types when the theme compiles", function(own)
			local w = fresh(own)
			local def = themes.neutralPackage()
			def.rules = {
				{ selector = ".mask::UICorner", properties = { CornerRadius = { udim = { 0.5, 0 } } } },
				{
					selector = ".mask",
					properties = { Size = { udim2 = { 1, -8, 0, 40 } }, AnchorPoint = { vector2 = { 0.5, 0.5 } } },
				},
				{
					selector = ".mask::UIGradient",
					properties = {
						Color = {
							colorSequence = {
								{ time = 0, color = "#ff0000" },
								{ time = 0.5, color = { r = 0, g = 1, b = 0 } },
								{ time = 1, color = { role = "accent" } },
							},
						},
						Transparency = { numberSequence = { { time = 0, value = 0 }, { time = 1, value = 0.75 } } },
					},
				},
			}
			local sheet, stop = sheetOf(w, themeCell(assert((themes.define(def)))))
			expect(style(sheet, ".mask::UICorner").CornerRadius):toEqual(w.types.UDim.new(0.5, 0))
			expect(style(sheet, ".mask").Size):toEqual(w.D2.new(1, -8, 0, 40))
			expect(style(sheet, ".mask").AnchorPoint):toEqual(w.V2.new(0.5, 0.5))
			local grad = style(sheet, ".mask::UIGradient")
			local colors = (grad.Color :: ColorSequence).Keypoints
			expect(#colors):toBe(3)
			expect(colors[1].Value):toEqual(w.C3.fromRGB(255, 0, 0))
			expect(colors[2].Value):toEqual(w.C3.fromRGB(0, 255, 0))
			expect(colors[3].Time):toBe(1)
			expect(((grad.Transparency :: unknown) :: NumberSequence).Keypoints[2].Value):toBe(0.75)
			stop()
			local broken = themes.neutralPackage()
			broken.rules = { { selector = ".bad", properties = { Size = { udim2 = { 1, 0 } } } } }
			local ok, problem = pcall(function()
				local _, stopBroken = sheetOf(w, themeCell(assert((themes.define(broken)))))
				stopBroken()
			end)
			expect(ok):toBe(false)
			expect(World.mentions(tostring(problem), "Size.udim2 must be a list of 4 numbers")):toBe(true)
			local unknown = themes.neutralPackage()
			unknown.rules = {
				{
					selector = ".bad",
					properties = ({ Size = { offset = 4 } } :: unknown) :: ThemeTypes.AuthoredRuleProperties,
				},
			}
			local refused, report = themes.define(unknown)
			expect(refused):toBe(nil)
			expect(report.errors[1].field):toBe("rules.1.properties.Size")
		end)

		case("rejects malformed or nonnumeric authored metric references", function()
			for _, path in
				{ "strokes.missing", "strokes", "strokes..hairline", ".strokes.hairline", "motion.easing.fade" }
			do
				local def = themes.neutralPackage()
				def.rules = { { selector = ".toy::UIStroke", properties = { Thickness = { metric = path } } } }
				local pkg, report = themes.define(def)
				expect(pkg):toBe(nil)
				expect(report.ok):toBe(false)
				expect(report.errors[1].field):toBe("rules.1.properties.Thickness")
			end
		end)

		case(
			"uses an end ellipsis for bounded disclosure text without changing wrap or authored truncation",
			function(own)
				local w = fresh(own)
				local UI = mediaUI(w)
				local labels: { TextLabel } = {}
				local text = "A deliberately long label that has to wrap or truncate honestly in every theme"
				local stop = w.runtime.mount(function()
					local specs: { MediaProps.TextProps } = {
						{ text = text, disclose = true },
						{ text = text, disclose = true, wrap = true },
						{ text = text, disclose = true, TextTruncate = w.E.TextTruncate.None },
						{ text = text, disclose = true, truncate = "middle" },
					}
					for i, spec in specs do
						local props = table.clone(spec)
						props.Size = w.D2.fromOffset(200, 24)
						labels[i] = Nodes.as(UI.Text(props), "TextLabel")
					end
					return labels
				end, w.engine.new("Frame"))
				w.track(stop)
				expect(labels[1].TextTruncate):toBe(w.E.TextTruncate.AtEnd)
				expect(labels[2].TextWrapped):toBe(true)
				expect(labels[2].TextTruncate):toBe(w.E.TextTruncate.None)
				expect(labels[3].TextTruncate):toBe(w.E.TextTruncate.None)
				expect(labels[4].TextTruncate):toBe(w.E.TextTruncate.None)
			end
		)

		it("paints a cached image with its prepared row without a second entrance", function(own)
			for _, grouped in { true, false } do
				local w = fresh(own)
				local image: ImageLabel? = nil
				local provider = {
					GetAssetFetchStatus = function(_self: unknown, _content: string): Enum.AssetFetchStatus
						return w.E.AssetFetchStatus.Success
					end,
				}
				local stop = w.runtime.mount(function()
					local ctx = context(Compose, w.runtime, {
						types = w.types,
						motionLevel = "normal",
						services = { ContentProvider = (provider :: unknown) :: ContentProvider },
					})
					local row = if grouped then w.Host.CanvasGroup { GroupTransparency = 1 } else w.Host.Frame {}
					row:SetAttribute("FacetCollectionRow", true)
					row:SetAttribute("FacetCollectionReady", false)
					local artwork = w.Host.ImageLabel { Image = "rbxassetid://10" }
					image = artwork
					w.size(artwork, 28, 28)
					w.poke(artwork, "IsLoaded", false)
					mediaReadiness(ctx, artwork)
					artwork.Parent = row
					return row
				end, w.engine.new("ScreenGui"))
				w.track(stop)
				expect(assert(image):GetAttribute("FacetMediaReady")):toBe(true)
				expect(assert(image).ImageTransparency):toBe(0)
			end
		end)

		case("keeps cached images ready when a visible row changes its image or parent", function(own)
			local w = fresh(own)
			local image: ImageLabel?, other: Frame? = nil, nil
			local provider = w.engine.new("ContentProvider")
			w.engine.environment.fakeOn(provider, "GetAssetFetchStatus", function(_self: unknown, content: string)
				return if content == "rbxassetid://12"
					then w.E.AssetFetchStatus.Failure
					else w.E.AssetFetchStatus.Success
			end)
			local stop = w.runtime.mount(function()
				local ctx = context(Compose, w.runtime, {
					types = w.types,
					motionLevel = "normal",
					services = { ContentProvider = provider },
				})
				local row = w.Host.Frame { Attributes = { FacetCollectionRow = true, FacetCollectionReady = true } }
				other = w.Host.Frame { Parent = Compose.static(row), Attributes = { FacetCollectionRow = true } }
				local artwork = w.Host.ImageLabel { Image = "rbxassetid://10" }
				image = artwork
				w.size(artwork, 28, 28)
				w.poke(artwork, "IsLoaded", true)
				mediaReadiness(ctx, artwork)
				artwork.Parent = row
				return row
			end, w.engine.new("ScreenGui"))
			w.track(stop)
			local artwork = assert(image)
			expect(artwork:GetAttribute("FacetMediaReady")):toBe(true)
			expect(artwork.ImageTransparency):toBe(0)
			artwork.Image = "rbxassetid://11"
			expect(artwork:GetAttribute("FacetMediaReady")):toBe(true)
			expect(artwork.ImageTransparency):toBe(0)
			artwork.Parent = assert(other)
			expect(artwork:GetAttribute("FacetMediaReady")):toBe(true)
			expect(artwork.ImageTransparency):toBe(0)
			w.poke(artwork, "IsLoaded", false)
			artwork.Image = "rbxassetid://12"
			expect(artwork:GetAttribute("FacetMediaReady")):toBe(false)
		end)

		it("reveals a fetched collection image when native IsLoaded stays false", function(own)
			local pending, flush = stubTask(own, mediaReadiness)
			local w = fresh(own)
			local fetched: Instance?, image: ImageLabel? = nil, nil
			local provider = {
				PreloadAsync = function(
					_self: unknown,
					instances: { Instance },
					cb: (string, Enum.AssetFetchStatus) -> ()
				)
					fetched = instances[1]
					cb("rbxassetid://10", w.E.AssetFetchStatus.Success)
				end,
			}
			local stop = w.runtime.mount(function()
				local ctx = context(Compose, w.runtime, {
					types = w.types,
					motionLevel = "none",
					services = { ContentProvider = (provider :: unknown) :: ContentProvider },
				})
				local row = w.Host.Frame {}
				row:SetAttribute("FacetCollectionRow", true)
				local artwork = w.Host.ImageLabel { Image = "rbxassetid://10" }
				image = artwork
				w.poke(artwork, "IsLoaded", false)
				mediaReadiness(ctx, artwork)
				artwork.Parent = row
				return row
			end, w.engine.new("ScreenGui"))
			w.track(stop)
			local artwork = assert(image)
			w.size(artwork, 240, 180)
			expect(#pending > 0):toBe(true)
			flush()
			expect(fetched):toBe(artwork)
			for _ = 1, 30 do
				w.step()
				flush()
			end
			expect(artwork.IsLoaded):toBe(false)
			expect(artwork:GetAttribute("FacetMediaReady")):toBe(true)
			expect(artwork.ImageTransparency):toBe(0)
		end)

		it("remembers a preloaded collection image for each ContentProvider and forgets a failed one", function(own)
			local _, flush = stubTask(own, mediaReadiness)
			local w = fresh(own)
			local statuses = w.E.AssetFetchStatus
			local outcomes: { [string]: Enum.AssetFetchStatus } = {}
			local function provider(): ContentProvider
				local made = w.engine.new("ContentProvider")
				w.engine.environment.fakeOn(made, "GetAssetFetchStatus", function()
					return statuses.None
				end)
				w.engine.environment.fakeOn(
					made,
					"PreloadAsync",
					function(_: unknown, instances: { ImageLabel }, cb: (string, Enum.AssetFetchStatus) -> ())
						local content = instances[1].Image
						cb(content, outcomes[content] or statuses.Success)
					end
				)
				return made
			end
			local function show(source: ContentProvider, content: string): ImageLabel
				local image: ImageLabel? = nil
				local stop = w.runtime.mount(function()
					local ctx = context(Compose, w.runtime, {
						types = w.types,
						motionLevel = "normal",
						services = { ContentProvider = source },
					})
					local row = w.Host.Frame { Attributes = { FacetCollectionRow = true, FacetCollectionReady = true } }
					local artwork = w.Host.ImageLabel { Image = content }
					image = artwork
					w.size(artwork, 28, 28)
					w.poke(artwork, "IsLoaded", false)
					mediaReadiness(ctx, artwork)
					artwork.Parent = row
					return row
				end, w.engine.new("ScreenGui"))
				w.track(stop)
				return assert(image)
			end
			local function settle()
				for _ = 1, 60 do
					w.step()
					flush()
				end
			end
			local first = provider()
			local loaded = show(first, "rbxassetid://10")
			expect(loaded:GetAttribute("FacetMediaReady")):toBe(false)
			flush()
			settle()
			expect(loaded:GetAttribute("FacetMediaReady")):toBe(true)
			expect(loaded.ImageTransparency):toBe(0)
			local again = show(first, "rbxassetid://10")
			expect(again:GetAttribute("FacetMediaReady")):toBe(true)
			expect(again.ImageTransparency):toBe(0)
			local elsewhere = show(provider(), "rbxassetid://10")
			expect(elsewhere:GetAttribute("FacetMediaReady")):toBe(false)
			expect(elsewhere.ImageTransparency):toBe(1)
			outcomes["rbxassetid://13"] = statuses.Failure
			local broken = show(first, "rbxassetid://13")
			flush()
			settle()
			expect(broken:GetAttribute("FacetMediaReady")):toBe(false)
			local brokenAgain = show(first, "rbxassetid://13")
			expect(brokenAgain:GetAttribute("FacetMediaReady")):toBe(false)
			expect(brokenAgain.ImageTransparency):toBe(1)
			outcomes["rbxassetid://10"] = statuses.TimedOut
			local stale = show(first, "rbxassetid://10")
			expect(stale:GetAttribute("FacetMediaReady")):toBe(true)
			flush()
			expect(stale:GetAttribute("FacetMediaReady")):toBe(false)
			local forgotten = show(first, "rbxassetid://10")
			expect(forgotten:GetAttribute("FacetMediaReady")):toBe(false)
			flush()
			expect(forgotten:GetAttribute("FacetMediaReady")):toBe(false)
		end)

		case("keeps a newly materialized stage on its current styled colour throughout media reveal", function(own)
			for _, channels in { { 32, 30, 44 }, { 242, 244, 248 } } do
				local w = fresh(own)
				local ctx = context(Compose, w.runtime, { types = w.types })
				local grey = w.C3.fromRGB(163, 162, 165)
				local themed = w.C3.fromRGB(channels[1], channels[2], channels[3])
				local resolved = Compose.cell(grey)
				local observed = ctx.observeStyled.BackgroundColor3
				local stage: ViewportFrame? = nil
				ctx.observeStyled.BackgroundColor3 = function(node: GuiObject)
					return if node == stage then resolved else observed(node)
				end
				local stop = w.runtime.mount(function()
					local row = w.Host.Frame { BackgroundColor3 = themed }
					row:SetAttribute("FacetCollectionRow", true)
					local viewport = w.Host.ViewportFrame { BackgroundColor3 = grey }
					stage = viewport
					w.engine.environment.fakeOn(viewport, "GetStyled", function(_: Instance, prop: string): unknown
						assert(prop == "BackgroundColor3")
						return if viewport.BackgroundColor3 == grey then resolved:peek() else viewport.BackgroundColor3
					end)
					mediaReadiness(ctx, viewport)
					viewport.Parent = row
					return row
				end, w.engine.new("ScreenGui"))
				w.track(stop)
				local node, baseline = assert(stage), w.engine.new("ViewportFrame")
				w.engine.environment.fakeOn(baseline, "GetStyled", function(_: Instance, prop: string): unknown
					assert(prop == "BackgroundColor3")
					return resolved:peek()
				end)
				resolved:set(themed)
				w.size(node, 240, 180)
				for _ = 1, 30 do
					w.step()
					expect(node:GetStyled("BackgroundColor3")):toBe(themed)
					expect(node:GetStyled("BackgroundColor3")):toBe(baseline:GetStyled("BackgroundColor3"))
				end
				baseline:Destroy()
			end
		end)

		case("keeps field ink separate from row selection and uses readable link ink", function(own)
			local w = fresh(own)
			local sheet = sheetOf(w, themes.neutralPackage())
			expect(style(sheet, ".facet-selected >> .facet-text.facet-field").TextColor3):toBe(
				style(sheet, ".facet-text").TextColor3
			)
			local link = style(sheet, ".facet-appearance-link >> .facet-button-caption").TextColor3 :: Color3
			local surface = style(sheet, ".facet-panel").BackgroundColor3 :: Color3
			expect(
				contrastRatio({ r = link.R, g = link.G, b = link.B }, { r = surface.R, g = surface.G, b = surface.B })
			):toBeGreaterThanOrEqual(4.5)
		end)

		case("reserves the full radial target for its native single line label", function(own)
			local w = fresh(own)
			local sheet = sheetOf(w, themes.neutralPackage())
			for _, side in { "Left", "Right", "Top", "Bottom" } do
				expect((style(sheet, ".facet-button.facet-radial-label::UIPadding")["Padding" .. side] :: UDim).Offset):toBe(
					0
				)
			end
		end)

		case("gives a text badge a native padding child for its status dot inset", function(own)
			local w = fresh(own)
			local stop, badge = Nodes.mount(w.runtime, function()
				return w.UI.Badge "Coins" { label = "120 coins", appearance = "status", status = "warning" }
			end, w.engine.new("Folder"), "GuiObject")
			w.track(stop)
			expect(badge:FindFirstChildWhichIsA("UIPadding") ~= nil):toBe(true)
		end)

		case("calendar scroll padding reserves only the panel artwork", function(own)
			local w = fresh(own)
			for _, inset in { 0, 24 } do
				local pkg = themes.neutralPackage()
				pkg.chrome =
					{ panel = { contentInsets = { left = inset, right = inset, top = inset, bottom = inset } } }
				local sheet, stop = sheetOf(w, pkg)
				for _, side in { "Left", "Right", "Top", "Bottom" } do
					expect(
						(style(sheet, ".facet-panel.facet-calendar-scroll::UIPadding")["Padding" .. side] :: UDim).Offset
					):toBe(inset)
				end
				stop()
			end
		end)

		case("pins artwork and captions to the observed automatic layout origin", function(own)
			local w = fresh(own)
			local stop, target = Nodes.mount(w.runtime, function()
				return w.Host.TextButton {
					AutomaticSize = w.E.AutomaticSize.XY,
					w.Host.UIPadding { PaddingLeft = w.types.UDim.new(0, 28), PaddingRight = w.types.UDim.new(0, 28) },
				}
			end, w.engine.new("Folder"), "TextButton")
			w.track(stop)
			local boundary: GuiObject? = nil
			w.runtime.mount(function()
				boundary = nativeDecoration(Compose, w.runtime, w.types, target, w.Host.Frame { Name = "Skin" })
				return boundary
			end, target)
			local box = assert(boundary)
			w.at(target, 1744, 104)
			w.size(target, 65, 38)
			w.size(box, 1, 1)
			w.at(box, 1809, 131)
			local bounds = Nodes.as(box:FindFirstChild("SkinBounds"), "Frame")
			w.size(bounds, 65, 38)
			local origin = box.AbsolutePosition
				+ w.V2.new(bounds.Position.X.Offset, bounds.Position.Y.Offset)
				- bounds.AbsoluteSize
			expect(origin):toBe(target.AbsolutePosition)
		end)

		case("applies a live text preference to every typography role", function(own)
			local w = fresh(own)
			local pref = Compose.cell("Medium")
			context(Compose, w.runtime, { types = w.types, environment = { preferredTextSize = pref } })
			local sheet = sheetOf(w, themes.neutralPackage())
			local base = style(sheet, ".facet-type-body").TextSize :: number
			pref:set("Largest")
			expect(style(sheet, ".facet-type-body").TextSize):toBe(base + 6)
			expect(style(sheet, ".facet-type-control").TextSize):toBe(
				themes.neutralPackage().metrics.typography.control.size + 6
			)
			pref:set("Medium")
			expect(style(sheet, ".facet-type-body").TextSize):toBe(base)
		end)

		case("keeps native theme rules reactive without writing instance paint", function()
			local w = World.create()
			local UI = mediaUI(w)
			local selected = themeCell(themes.neutralPackage())
			local sheet: StyleSheet, label: TextLabel
			local stop = w.runtime.mount(function()
				sheet = themes.createStyleSheet(w.runtime, selected, { types = w.types })
				label = Nodes.as(UI.Text { text = "Themed" }, "TextLabel")
				return w.Host.Frame {
					sheet,
					w.runtime.constructors.StyleLink { StyleSheet = Compose.static(sheet) },
					label,
				}
			end, w.engine.new("Folder"))
			local nextPkg = themes.neutralPackage()
			nextPkg.style.themes[1].colors.content = { r = 0.1, g = 0.2, b = 0.3 }
			selected:set(nextPkg)
			expect(style(sheet, ".facet-text").TextColor3):toBe(w.C3.new(0.1, 0.2, 0.3))
			expect(label.Text):toBe("Themed")
			stop()
			expect((Nodes.isDestroyed(sheet))):toBe(true)
			w.stop()
		end)

		case("retargets native theme paint with shared timing and disables motion without replacing rules", function()
			local w = World.create()
			local pkg = themes.neutralPackage()
			pkg.metrics.motion.normal = 0.32
			local light = table.clone(pkg.style.themes[1])
			light.name = "Light"
			light.colors = table.clone(light.colors)
			light.colors.surface = { r = 0.9, g = 0.9, b = 0.9 }
			light.colors.content = { r = 0.1, g = 0.1, b = 0.1 }
			light.colors.surfaceStrong = { r = 1, g = 1, b = 1 }
			light.colors.contentStrong = { r = 0, g = 0, b = 0 }
			light.extra = if light.extra then table.clone(light.extra) else {}
			assert(light.extra).onSelected = { r = 1, g = 1, b = 1 }
			assert(light.extra).contentSecondary = nil
			pkg.style.themes = { pkg.style.themes[1], light }
			local defined = assert((themes.define(pkg)))
			local selection, explicit: Compose.Value<(TweenInfo | false)?> =
				Compose.cell("Dark"), Compose.cell(nil :: TweenInfo | false | nil)
			local reduced, motionLevel = motionToggle()
			local sheet, stop =
				sheetOf(w, defined, { theme = selection, motionLevel = motionLevel, transition = explicit })
			local rules = sheet:GetChildren()
			local textRule, surfaceRule = ruleOf(sheet, ".facet-text"), ruleOf(sheet, ".facet-surface")
			local timing = assert(transitionOf(textRule, "TextColor3"))
			expect(timing.Time):toBeFloat32(0.32)
			expect(timing.EasingStyle):toBe(w.E.EasingStyle.Quad)
			expect((transitionOf(surfaceRule, "BackgroundColor3"))):toBe(timing)
			expect((transitionOf(surfaceRule, "BackgroundTransparency"))):toBe(timing)
			expect((transitionOf(textRule, "TextSize"))):toBe(nil)
			selection:set("Light")
			expect(styleProperties(textRule).TextColor3):toBe(w.C3.new(0.1, 0.1, 0.1))
			expect(styleProperties(surfaceRule).BackgroundColor3):toBe(w.C3.new(0.9, 0.9, 0.9))
			selection:set("Dark")
			expect((transitionOf(textRule, "TextColor3"))):toBe(timing)
			expect(styleProperties(textRule).TextColor3):toBe(w.C3.new(236 / 255, 239 / 255, 245 / 255))
			expect(sheet:GetChildren()[1]):toBe(rules[1])
			expect(#sheet:GetChildren()):toBe(#rules)
			expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
			reduced:set(true)
			expect(assert(transitionOf(textRule, "TextColor3")).Time):toBe(0)
			expect(assert(transitionOf(surfaceRule, "BackgroundColor3")).Time):toBe(0)
			selection:set("Light")
			expect(styleProperties(surfaceRule).BackgroundColor3):toBe(w.C3.new(0.9, 0.9, 0.9))
			reduced:set(false)
			local override = w.types.TweenInfo.new(0.6, w.E.EasingStyle.Linear)
			explicit:set(override)
			expect((transitionOf(surfaceRule, "BackgroundColor3"))):toBe(override)
			explicit:set(false :: false)
			expect(assert(transitionOf(textRule, "TextColor3")).Time):toBe(0)
			stop()
			expect((Nodes.isDestroyed(textRule))):toBe(true)
			expect((Nodes.isDestroyed(surfaceRule))):toBe(true)
			selection:set("Dark")
			expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
			w.stop()
		end)

		case("adds and removes native rules through Compose while shallow-frozen packages stay reactive", function()
			local w = World.create()
			local pkg: ThemeTypes.ThemePackage = themes.neutralPackage()
			local contributed: ThemeTypes.AuthoredRuleProperties = { BackgroundTransparency = 0.25 }
			local rules: { ThemeTypes.Rule } = {}
			pkg.rules = rules
			table.freeze(pkg)
			local rev = Compose.cell(0)
			local sheet, stop = sheetOf(w, function(use: Use)
				use(rev)
				return pkg :: Facet.ReadOnlyThemePackage
			end)
			local initial = sheet:GetChildren()
			table.insert(rules, { selector = ".game-added", properties = contributed })
			rev:set(1)
			expect(#sheet:GetChildren()):toBe(#initial + 1)
			local added = Nodes.as(sheet:GetChildren()[#initial + 1], "StyleRule")
			expect(added.Selector):toBe(".game-added")
			expect(added:GetProperties().BackgroundTransparency):toBe(0.25)
			expect(assert(transitionOf(added, "BackgroundTransparency")).Time):toBeFloat32(0.2)
			contributed.BackgroundTransparency = 0.75
			rev:set(2)
			expect(added:GetProperties().BackgroundTransparency):toBe(0.75)
			expect(sheet:GetChildren()[#initial + 1]):toBe(added)
			table.clear(rules)
			rev:set(3)
			expect((Nodes.isDestroyed(added))):toBe(true)
			expect(#sheet:GetChildren()):toBe(#initial)
			for i, rule in initial do
				expect(sheet:GetChildren()[i]):toBe(rule)
			end
			stop()
			for _, rule in initial do
				expect((Nodes.isDestroyed(rule))):toBe(true)
			end
			w.stop()
		end)

		case("keeps theme skin layers and state asset swaps inside native Compose ownership", function()
			local w = World.create()
			local pkg = themes.neutralPackage()
			pkg.assets = {
				rest = { content = "rbxassetid://1", sliceCenter = { x0 = 4, y0 = 4, x1 = 20, y1 = 20 } },
				pressed = { content = "rbxassetid://2" },
				corner = { content = "rbxassetid://3" },
			}
			local fill: ThemeTypes.AssetVariants = { default = "rest", pressed = "pressed" }
			assert(pkg.chrome).control = {
				kind = "layered",
				layers = {
					{ kind = "fill", asset = fill },
					{ kind = "corners", asset = "corner", topLeft = "corner", topRight = "corner", size = 12 },
				},
			}
			local state = Compose.cell("default" :: ThemeTypes.SkinState)
			local stop, node = Nodes.mount(w.runtime, function()
				return themes.skin(w.runtime, pkg, "control", { types = w.types, state = state })
			end, w.engine.new("Folder"), "Frame")
			expect(#node:GetChildren()):toBe(5)
			expect(Nodes.get(node, "control2bottomRight", "ImageLabel").Image):toBe("rbxassetid://3")
			local image = Nodes.get(node, "control1", "ImageLabel")
			expect(image.Image):toBe("rbxassetid://1")
			expect(image.ScaleType):toBe(w.E.ScaleType.Slice)
			state:set("pressed")
			expect(image.Image):toBe("rbxassetid://2")
			expect(image.ScaleType):toBe(w.E.ScaleType.Stretch)
			stop()
			expect((Nodes.isDestroyed(image))):toBe(true)
			w.stop()
		end)

		case("shares caller resources directly through Compose and releases the final reference", function(own)
			local w = fresh(own)
			local UI = mediaUI(w)
			local acquired, released = 0, 0
			local resource = Compose.createSharedResource(function(): (MediaTypes.ImageResource, (() -> ())?)
				acquired += 1
				return {
					state = Compose.cell("ready" :: "loading" | "ready" | "failed"),
					value = Compose.cell("rbxassetid://7"),
				}, function()
					released += 1
				end
			end)
			local function mountOne()
				return w.runtime.mount(function()
					return UI.AsyncImage {
						resource = function()
							return resource()
						end,
					}
				end, w.engine.new("Folder"))
			end
			local first, second = mountOne(), mountOne()
			expect(acquired):toBe(1)
			first()
			expect(released):toBe(0)
			second()
			expect(released):toBe(1)
		end)

		case("keeps async completions stale after a source change or disposal", function(own)
			local w = fresh(own)
			local UI = mediaUI(w)
			local source, requests, states, cancellations = Compose.cell("first" :: string?), {}, {}, 0
			local stop, root = Nodes.mount(w.runtime, function()
				return UI.AsyncImage {
					source = source,
					loader = function(content, resolve, reject)
						requests[content] = { resolve = resolve, reject = reject }
						return function()
							cancellations += 1
						end
					end,
					onStatus = function(status)
						table.insert(states, status)
					end,
				}
			end, w.engine.new("Folder"), "Frame")
			local img = Nodes.get(root, "Image", "ImageLabel")
			source:set("second")
			requests.first.resolve("wrong")
			expect(img.Visible):toBe(false)
			requests.second.resolve("right")
			expect(img.Image):toBe("right")
			expect(img.Visible):toBe(true)
			stop()
			local count = #states
			requests.second.reject("late")
			expect(#states):toBe(count)
			expect(cancellations):toBe(2)
		end)

		case("clamps progress, counts badges and releases stage scenes with Compose", function(own)
			local w = fresh(own)
			local UI = mediaUI(w)
			local progress, count, released = Compose.cell(0.25), Compose.cell(120 :: number?), 0
			local stage: ViewportFrame?, bar: Frame?, badge: TextLabel? = nil, nil, nil
			local stop = w.runtime.mount(function()
				bar = UI.ProgressView { value = progress }
				badge = UI.StatusIndicator { count = count, status = "success" }
				stage = UI.Stage {
					content = function(sceneRuntime: Compose.Runtime, world: WorldModel): (() -> ())?
						local Host = Facet.host(sceneRuntime)
						Host.Part "Direct" { Parent = Compose.static(world) }
						local stopModel = sceneRuntime.mount(function(): Part
							return Host.Part "Model" {}
						end, world)
						return stopModel
					end,
				}
				Compose.cleanup(function()
					released += 1
				end)
				return w.Host.Frame { bar, badge, stage }
			end, w.engine.new("Folder"))
			local stageNode, barNode, badgeNode = assert(stage), assert(bar), assert(badge)
			expect(Nodes.get(barNode, "Fill1", "Frame").Size.X.Scale):toBe(0.25)
			progress:set(2)
			expect(Nodes.get(barNode, "Fill1", "Frame").Size.X.Scale):toBe(1)
			expect(badgeNode.Text):toBe("99+")
			expect(badgeNode.AutomaticSize):toBe(w.E.AutomaticSize.XY)
			expect(assert(badgeNode:FindFirstChildWhichIsA("UISizeConstraint")).MinSize.X):toBe(24)
			expect((badgeNode:FindFirstChildWhichIsA("UIAspectRatioConstraint"))):toBe(nil)
			count:set(3)
			expect(badgeNode.Text):toBe("3")
			local model = Nodes.get(stageNode, "Model", "Part")
			expect(model.ClassName):toBe("Part")
			local direct = assert(stageNode:FindFirstChild("Direct", true))
			expect(direct.Parent):toBe(model.Parent)
			stop()
			expect(direct.Parent):toBe(nil)
			expect((Nodes.isDestroyed(model))):toBe(true)
			expect(released):toBe(1)
		end)

		case("preserves avatar initials presence rung changes and keyed roster identity", function(own)
			local w = fresh(own)
			local UI = mediaUI(w)
			local rung = Compose.cell("compact" :: "compact" | "large" | "regular" | "xsmall")
			local presence = Compose.cell("online" :: ("away" | "busy" | "inExperience" | "offline" | "online")?)
			local members: { MediaTypes.AvatarMember } = {
				{ id = "a", name = "Émile Noël" },
				{ id = "b", name = "Bo Lane" },
				{ id = "c", name = "Ada Quill" },
			}
			local roster, selected = Compose.cell(members), 0
			local avatar: TextButton?, group: Frame? = nil, nil
			local stop = w.runtime.mount(function()
				avatar = UI.Avatar { name = "Émile Noël", presence = presence, controlSize = rung }
				group = UI.AvatarGroup {
					items = roster,
					max = 2,
					onOverflow = function()
						selected += 1
					end,
				}
				return w.Host.Frame { avatar, group }
			end, w.engine.new("Folder"))
			w.track(stop)
			local av, grp = assert(avatar), assert(group)
			local initials = Nodes.get(av, "Initials", "TextLabel")
			expect(initials.Text):toBe("ÉN")
			expect(initials.TextScaled):toBe(true)
			expect(initials.AutomaticSize):toBe(w.E.AutomaticSize.None)
			expect(av.Size.X.Offset):toBe(36)
			expect(assert(initials:FindFirstChildWhichIsA("UITextSizeConstraint")).MaxTextSize):toBe(14)
			expect(av.Selectable):toBe(false)
			presence:set("busy")
			rung:set("large")
			expect((av:GetAttribute("AccessibleLabel"))):toBe("Émile Noël, busy")
			expect(av.Size.X.Offset):toBe(56)
			expect(assert(initials:FindFirstChildWhichIsA("UITextSizeConstraint")).MaxTextSize):toBe(22)
			expect(Nodes.get(av, "Presence", "TextLabel"):HasTag("facet-status-error")):toBe(true)
			expect((grp:HasTag("facet-avatar-stack"))):toBe(true)
			local first = Nodes.get(grp, "a", "TextButton")
			roster:set({
				{ id = "b", name = "Bo Lane" },
				{ id = "a", name = "Émile Changed" },
				{ id = "c", name = "Ada Quill" },
			})
			expect((grp:FindFirstChild("a"))):toBe(first)
			expect(Nodes.get(first, "Initials", "TextLabel").Text):toBe("ÉC")
			expect(first.LayoutOrder):toBe(2)
			local overflow = Nodes.get(grp, "Overflow", "TextButton")
			expect(overflow.Text):toBe("+1")
			Nodes.fire(overflow.Activated)
			expect(selected):toBe(1)
		end)

		case("pauses the shared shimmer when all skeletons are hidden", function()
			local w = World.create()
			local baseline = engineLib.connections(w.engine.heartbeat)
			local stop, screen = Nodes.mount(w.runtime, function()
				return w.Host.ScreenGui {
					w.Host.Frame "Hidden" { Visible = false, w.UI.Skeleton "One" {} },
					w.Host.Frame "Shown" { w.UI.Skeleton "Two" { Visible = false } },
				}
			end, w.engine.new("Folder"), "ScreenGui")
			local hidden, shown = Nodes.get(screen, "Hidden", "Frame"), Nodes.get(screen, "Shown", "Frame")
			local one, two = Nodes.get(hidden, "One", "Frame"), Nodes.get(shown, "Two", "Frame")
			local shimmer = Nodes.get(one, "Shimmer", "UIGradient")
			expect(engineLib.connections(w.engine.heartbeat)):toBe(baseline)
			two.Visible = true
			expect(engineLib.connections(w.engine.heartbeat) > baseline):toBe(true)
			hidden.Visible = true
			two.Visible = false
			local before = shimmer.Offset
			w.engine.heartbeat:Fire(0.2)
			expect(shimmer.Offset == before):toBe(false)
			hidden.Visible = false
			expect(engineLib.connections(w.engine.heartbeat)):toBe(baseline)
			one.Parent = shown
			expect(engineLib.connections(w.engine.heartbeat) > baseline):toBe(true)
			screen.Enabled = false
			expect(engineLib.connections(w.engine.heartbeat)):toBe(baseline)
			before = shimmer.Offset
			w.engine.heartbeat:Fire(0.2)
			expect(shimmer.Offset):toBe(before)
			screen.Enabled = true
			expect(engineLib.connections(w.engine.heartbeat) > baseline):toBe(true)
			stop()
			w.stop()
			expect(engineLib.connections(w.engine.heartbeat)):toBe(0)
		end)

		case("animates skeletons with one shared Compose clock and honors reduced motion", function()
			local w = World.create()
			local reduced, level = motionToggle()
			local UI = mediaUI(w, { motionLevel = level })
			local first, one = Nodes.mount(w.runtime, function()
				return UI.Skeleton { form = "line", lines = 3 }
			end, w.engine.new("Folder"), "Frame")
			local listeners = engineLib.connections(w.engine.heartbeat)
			local second, two = Nodes.mount(w.runtime, function()
				return UI.Skeleton { form = "circle" }
			end, w.engine.new("Folder"), "Frame")
			expect((engineLib.connections(w.engine.heartbeat))):toBe(listeners)
			expect(Nodes.get(one, "Placeholder3", "Frame").Size.X.Scale):toBeCloseTo(0.6, 1e-4)
			w.engine.heartbeat:Fire(0.4)
			local gradient = Nodes.get(two, "Shimmer", "UIGradient")
			local previous = gradient.Offset.X
			first()
			w.engine.heartbeat:Fire(0.2)
			expect(gradient.Offset.X > previous):toBe(true)
			reduced:set(true)
			expect(gradient.Enabled):toBe(false)
			previous = gradient.Offset.X
			w.engine.heartbeat:Fire(0.3)
			expect(gradient.Offset.X):toBe(previous)
			reduced:set(false)
			w.engine.heartbeat:Fire(0.2)
			expect(gradient.Enabled):toBe(true)
			expect(gradient.Offset.X ~= previous):toBe(true)
			second()
			w.stop()
			expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		end)

		case("keeps indeterminate progress stepping and trails determinate decreases", function()
			local w = World.create()
			local UI = mediaUI(w, { motionLevel = "none" })
			local value = Compose.cell(0.8)
			local bar: Frame?, busy: Frame? = nil, nil
			local stop = w.runtime.mount(function()
				bar = UI.ProgressView { value = value, trail = { delay = 0.2, duration = 0.4 } }
				busy = UI.ProgressView { presentation = "spinner" }
				return w.Host.Frame { bar, busy }
			end, w.engine.new("Folder"))
			local dot = Nodes.get(assert(busy), "Segment1", "Frame")
			local before = dot.BackgroundTransparency
			w.engine.heartbeat:Fire(0.1)
			expect(dot.BackgroundTransparency):toBe(before)
			w.engine.heartbeat:Fire(0.2)
			expect(dot.BackgroundTransparency ~= before):toBe(true)
			value:set(0.2)
			expect(Nodes.get(assert(bar), "Trail", "Frame").Size.X.Scale):toBeCloseTo(0.2, 1e-4)
			stop()
			w.stop()
			expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		end)

		case(
			"rejects malformed type roles and unknown shadow presets, and repairs unreadable selected labels",
			function()
				local typed = themes.neutralPackage()
				local roles = (typed.metrics.typography :: unknown) :: { [string]: unknown }
				roles.body = 5
				expect((select(2, themes.define(typed))).ok):toBe(false)
				local shadowed = themes.neutralPackage()
				shadowed.chrome = { control = { kind = "native", shadow = "floating" } }
				expect((select(2, themes.define(shadowed))).ok):toBe(false)
				local selected = themes.neutralPackage()
				local palette = selected.style.themes[1]
				palette.extra = if palette.extra then table.clone(palette.extra) else {}
				assert(palette.extra).controlSelected = { r = 0.9, g = 0.9, b = 0.92 }
				local mended, mending = themes.define(selected)
				expect(mending.ok):toBe(true)
				local mendedExtra = assert(assert(mended).style.themes[1].extra)
				expect(contrastRatio(assert(mendedExtra.onSelected), assert(mendedExtra.controlSelected)) >= 4.5):toBe(
					true
				)
				local told = false
				for _, note in mending.advice do
					told = told or World.mentions(note.message, "onSelected")
				end
				expect(told):toBeTrueWith("the report does not say that onSelected changed")
				local valid = themes.neutralPackage()
				valid.chrome = { control = { kind = "native", shadow = "raised" } }
				expect((select(2, themes.define(valid))).ok):toBe(true)
			end
		)

		case("validates the dimensions and overlap of panel arrow artwork", function()
			local cases: { { number | boolean } } = {
				{ 64, 64, 24, true },
				{ 0, 64, 24, false },
				{ math.huge, 64, 24, false },
				{ 64, 0, 24, false },
				{ 64, 64, 0, false },
				{ 64, 64, 65, false },
				{ 64, 64, 0 / 0, false },
				{ 32, 20, 12, true, 30 },
				{ 32, 20, 12, false, -1 },
				{ 32, 20, 12, false, math.huge },
				{ 32, 20, 12, false, 0 / 0 },
			}
			for _, values in cases do
				local pkg = themes.neutralPackage()
				pkg.assets = { arrow = { content = "rbxassetid://123" } }
				pkg.chrome = {
					panelTail = {
						kind = "fill",
						asset = "arrow",
						size = { w = values[1] :: number, h = values[2] :: number },
						overhang = values[3] :: number,
						margin = if type(values[5]) == "number" then values[5] else nil,
					},
				}
				expect(select(2, themes.define(pkg)).ok):toBe(values[4])
			end
		end, "native_themes_media::panel-tail-validation")

		case("keeps compiled theme data immutable and rejects callbacks or malformed values", function()
			local def = themes.neutralPackage()
			local pkg = themes.define(def)
			expect((table.isfrozen(assert(pkg).metrics.typography))):toBe(true)
			def.metrics.typography.body.size = 23
			expect(assert(pkg).metrics.typography.body.size):toBe(18)
			def.rules =
				{ { selector = ".bad", properties = { Text = (function()
					return "not data"
				end) :: never } } }
			expect(select(2, themes.define(def)).ok):toBe(false)
			expect(select(2, themes.define(false :: never)).ok):toBe(false)
		end)

		case("uses neutral preview light across palettes and follows the active camera", function(own)
			local pkg = Compose.cell(themes.neutralPackage())
			local w = fresh(own, { theme = pkg })
			local T = w.types
			local borrowed = w.engine.new("Camera")
			local active = Compose.cell(borrowed)
			local stop, stage = Nodes.mount(w.runtime, function()
				return w.UI.Stage { CurrentCamera = active }
			end, w.engine.new("Folder"), "ViewportFrame")
			w.track(stop)
			for _, palette in themes.neutralPackage().style.themes do
				local nextPkg = themes.neutralPackage()
				nextPkg.style.defaultTheme = palette.name
				pkg:set(nextPkg)
				expect(stage.Ambient):toBe(w.C3.new(1, 1, 1))
				expect(stage.LightColor):toBe(w.C3.new(1, 1, 1))
				borrowed.CFrame = T.CFrame.lookAt(T.Vector3.new(6, 3, 0), T.Vector3.zero)
				expect(stage.LightDirection):toBe((borrowed.CFrame.LookVector + T.Vector3.new(0, -0.6, 0)).Unit)
			end
			local nextCam = w.engine.new("Camera")
			nextCam.CFrame = T.CFrame.lookAt(T.Vector3.new(-6, 2, 0), T.Vector3.zero)
			active:set(nextCam)
			expect(stage.LightDirection):toBe((nextCam.CFrame.LookVector + T.Vector3.new(0, -0.6, 0)).Unit)
		end, "native_themes_media::neutral-stage-light")

		case("preserves external cameras and forwards native viewport lighting", function(own)
			local w = fresh(own)
			local UI = mediaUI(w)
			local camera, original = w.engine.new("Camera"), w.engine.new("Folder")
			camera.Parent = original
			local ambient = w.C3.new(0.2, 0.3, 0.4)
			local stop, stage = Nodes.mount(w.runtime, function()
				return UI.Stage { camera = camera, Ambient = ambient, LightDirection = w.types.Vector3.new(1, -1, 0) }
			end, w.engine.new("Folder"), "ViewportFrame")
			expect(stage.CurrentCamera):toBe(camera)
			expect(stage.Ambient):toBe(ambient)
			expect(camera.Parent):toBe(original)
			stop()
			expect((Nodes.isDestroyed(camera))):toBe(false)
		end)

		case("preserves accessible media names native constraints and caller resource sharing", function(own)
			local w = fresh(own)
			local UI = mediaUI(w)
			local loaded, released, activated = 0, 0, 0
			local resource = Compose.createSharedResource(function(): (MediaTypes.ImageResource, (() -> ())?)
				loaded += 1
				return {
					state = Compose.cell("ready" :: "loading" | "ready" | "failed"),
					value = Compose.cell("rbxassetid://21" :: string?),
				}, function()
					released += 1
				end
			end)
			local avatar: TextButton, group: Frame, badge: Frame, mark: TextLabel
			local stop = w.runtime.mount(function()
				avatar = UI.Avatar {
					name = "Ada",
					presence = "online",
					presenceLabel = "Disponible",
					diameter = 52,
					onActivate = function()
						activated += 1
					end,
				}
				local function useRes()
					return resource()
				end
				group = UI.AvatarGroup {
					items = {
						{ id = "a", name = "Ada", resource = useRes },
						{ id = "b", name = "Bo", resource = useRes },
						{ id = "c", name = "Cleo" },
					},
					max = 2,
					overflow = "ellipsis",
					overflowLabel = "Otra persona",
				}
				badge = Nodes.as(UI.Badge { icon = "checkmark", name = "Verified" }, "Frame")
				mark = UI.StatusIndicator { form = "dash", cutout = true, Size = w.D2.fromOffset(80, 12) }
				return w.Host.Frame { avatar, group, badge, mark }
			end, w.engine.new("Folder"))
			expect((avatar:GetAttribute("AccessibleLabel"))):toBe("Ada, Disponible")
			expect(avatar.Size.X.Offset):toBe(52)
			expect(avatar.Selectable):toBe(true)
			Nodes.fire(avatar.Activated)
			expect(activated):toBe(1)
			local overflow = Nodes.get(group, "Overflow", "TextButton")
			expect(overflow:GetAttribute("AccessibleLabel")):toBe("Otra persona")
			expect(overflow.Text):toBe("…")
			expect(loaded):toBe(1)
			expect(Nodes.get(Nodes.get(group, "a", "GuiObject"), "Initials", "GuiObject").Visible):toBe(false)
			expect(Nodes.get(avatar, "Initials", "TextLabel").Visible):toBe(true)
			local badgeText = assert(badge:FindFirstChildWhichIsA("TextLabel"))
			expect(badgeText:GetAttribute("AccessibleLabel")):toBe("Verified")
			expect(badge:HasTag("facet-badge")):toBe(true)
			expect(badgeText:HasTag("facet-badge")):toBe(false)
			expect(assert(badge:FindFirstChildWhichIsA("UIListLayout")).VerticalAlignment):toBe(
				w.E.VerticalAlignment.Center
			)
			local constraint = assert(mark:FindFirstChildWhichIsA("UIAspectRatioConstraint"))
			expect(constraint.AspectRatio):toBe(3)
			expect(constraint.AspectType):toBe(w.E.AspectType.FitWithinMaxSize)
			expect(Nodes.get(mark, "Cutout", "UIStroke").BorderStrokePosition):toBe(w.E.BorderStrokePosition.Inner)
			stop()
			expect(released):toBe(1)
		end)

		case("rejects malformed media policy and retains valid reactive captions", function(own)
			local builders: { (Facet.Controls) -> GuiObject } = {
				function(UI)
					return UI.Badge({ label = 3 } :: never)
				end,
				function(UI)
					return UI.Badge { icon = "checkmark" }
				end,
				function(UI)
					return UI.AvatarGroup({ items = {}, overflow = "unexpected" } :: never)
				end,
				function(UI)
					return UI.AvatarGroup { items = { { id = "a", name = "A" }, { id = "a", name = "B" } } }
				end,
				function(UI)
					return UI.StatusIndicator { count = 1, max = -1 }
				end,
			}
			for _, build in builders do
				local refused = World.refusal(function(UI: Facet.Controls)
					return build(UI)
				end)
				expect(refused == nil):toBe(false)
			end
			local w = fresh(own)
			local UI = mediaUI(w)
			local caption = Compose.cell("Ready")
			local stop, badge = Nodes.mount(w.runtime, function()
				return UI.Badge { label = caption }
			end, w.engine.new("Folder"), "TextLabel")
			w.track(stop)
			expect((pcall(function()
				caption:set(3 :: never)
			end))):toBe(false)
			caption:set("Recovered")
			expect(badge.Text):toBe("Recovered")
		end)

		case("hides a Badge while its bound label is empty and refuses a fixed empty label", function(own)
			local function refused(spec: MediaProps.BadgeProps): boolean
				return World.refusal(function(UI: Facet.Controls)
					return UI.Badge(spec)
				end) ~= nil
			end
			expect(refused({ label = "" })):toBe(true)
			expect(refused({})):toBe(true)
			expect(refused({ icon = "checkmark", label = "" })):toBe(true)
			expect(refused({ label = "New" })):toBe(false)
			local w = fresh(own)
			local UI = mediaUI(w)
			local caption, shown = Compose.cell(nil :: string?), Compose.cell(true)
			local sale: GuiObject?, owned: GuiObject?, verified: GuiObject?
			local stop = w.runtime.mount(function()
				sale = UI.Badge { label = caption, Visible = shown }
				owned = UI.Badge {
					label = function(): string?
						return nil
					end,
				}
				verified = UI.Badge { icon = "checkmark", name = "Verified", label = caption }
				return w.Host.Frame { sale, owned, verified }
			end, w.engine.new("Folder"))
			w.track(stop)
			local badge, empty, named = assert(sale), assert(owned), assert(verified)
			expect(badge.Visible):toBe(false)
			expect(empty.Visible):toBe(false)
			expect(named.Visible):toBe(true)
			caption:set("Sale")
			expect(badge.Visible):toBe(true)
			expect(Nodes.as(badge, "TextLabel").Text):toBe("Sale")
			shown:set(false)
			expect(badge.Visible):toBe(false)
			shown:set(true)
			caption:set("")
			expect(badge.Visible):toBe(false)
			expect(named.Visible):toBe(true)
		end)

		case("preserves full size progress art endcaps centers and fill direction", function(own)
			local w = fresh(own)
			local pkg = themes.neutralPackage()
			pkg.assets = {
				fill = { content = "rbxassetid://1" },
				start = { content = "rbxassetid://2" },
				finish = { content = "rbxassetid://3" },
				center = { content = "rbxassetid://4" },
			}
			assert(pkg.chrome).barFill = { kind = "nineSlice", asset = "fill", direction = "rtl" }
			assert(pkg.chrome).barCap =
				{ kind = "nineSlice", startAsset = "start", endAsset = "finish", size = { w = 28, h = 36 } }
			assert(pkg.chrome).barCenter = { kind = "nineSlice", asset = "center", size = { w = 36, h = 28 } }
			local selected = themeCell(pkg)
			local UI = mediaUI(w, { theme = selected })
			local value = Compose.cell(0.25)
			local stop, root = Nodes.mount(w.runtime, function()
				return UI.ProgressView { value = value, thickness = 36 }
			end, w.engine.new("Folder"), "Frame")
			w.track(stop)
			local fill = Nodes.get(root, "Fill1", "Frame")
			local boundary = Nodes.get(fill, "SkinBoundary", "Frame")
			local skin, bounds = Nodes.get(fill, "Skin", "Frame"), Nodes.get(fill, "SkinBounds", "Frame")
			expect(fill.AnchorPoint.X):toBe(1)
			expect(fill.Size.X.Scale):toBe(0.25)
			w.size(fill, 25, 6)
			w.size(boundary, 1, 1)
			expect(boundary.Size):toBe(w.D2.fromOffset(1, 1))
			expect(skin.Size.X.Scale):toBe(4)
			expect(bounds.Size.X.Offset):toBe(25)
			expect(Nodes.get(root, "barCap-start", "ImageLabel").Position.X.Scale):toBe(1)
			expect(Nodes.get(root, "barCap-end", "ImageLabel").Image):toBe("rbxassetid://3")
			expect(Nodes.get(root, "barCenter", "ImageLabel").Size.X.Offset):toBe(36)
			value:set(0.5)
			w.size(fill, 50, 6)
			expect(skin.Size.X.Scale):toBe(2)
			expect(bounds.Size.X.Offset):toBe(50)
			local nextPkg = table.clone(pkg)
			nextPkg.chrome = table.clone(pkg.chrome)
			assert(nextPkg.chrome).barFill = { kind = "nineSlice", asset = "fill", direction = "btt" }
			selected:set(nextPkg)
			expect(fill.AnchorPoint.Y):toBe(1)
			expect(fill.Size.Y.Scale):toBe(0.5)
			expect(Nodes.get(root, "barCap-start", "ImageLabel").Position.Y.Scale):toBe(1)
		end)

		case("sizes spanning progress fill art to the filled length so both ends of the art show", function(own)
			local w = fresh(own)
			local pkg = themes.neutralPackage()
			pkg.assets = { fill = { content = "rbxassetid://1" } }
			assert(pkg.chrome).barFill = { kind = "nineSlice", asset = "fill", span = "fill" }
			local UI = mediaUI(w, { theme = pkg })
			local value, holder = Compose.cell(0.25), w.engine.new("Folder")
			local stop = w.runtime.mount(function()
				return UI.ProgressView { value = value, thickness = 12 }
			end, holder)
			w.track(stop)
			local fill = Nodes.get(holder, "Fill1", "Frame")
			local skin, bounds = Nodes.get(fill, "Skin", "Frame"), Nodes.get(fill, "SkinBounds", "Frame")
			expect(fill.Size.X.Scale):toBe(0.25)
			w.size(fill, 25, 6)
			w.size(Nodes.get(fill, "SkinBoundary", "Frame"), 1, 1)
			expect(skin.Size.X.Scale):toBe(1)
			expect(bounds.Size.X.Offset):toBe(25)
			value:set(0.5)
			w.size(fill, 50, 6)
			expect(skin.Size.X.Scale):toBe(1)
			expect(bounds.Size.X.Offset):toBe(50)
		end)

		case("applies rich native skin slots to editable fields toggles steppers and sliders", function(own)
			local pkg = themes.neutralPackage()
			pkg.assets = { art = { content = "rbxassetid://30" }, selected = { content = "rbxassetid://31" } }
			local asset: ThemeTypes.AssetVariants = { default = "art", selected = "selected" }
			for _, slot in
				{ "field", "toggleTrack", "toggleKnob", "stepperPlate", "sliderTrack", "sliderThumb", "barFill" }
			do
				assert(pkg.chrome)[slot] = { kind = "nineSlice", asset = asset }
			end
			local w = fresh(own, { theme = pkg })
			local active = Compose.cell(false)
			local field: GuiObject?, toggle: TextButton?, stepper: Frame?, slider: Frame?
			local fieldProps: InputProps.TextInputCellProps = { value = Compose.cell("Ada"), label = "Name" }
			local toggleProps: InputProps.ToggleCellProps = { value = active }
			local stepperProps: InputProps.StepperCellProps = { value = Compose.cell(2), min = 0, max = 10 }
			local sliderProps: InputProps.SliderCellProps = { value = Compose.cell(0.5), min = 0, max = 1 }
			local stop = w.runtime.mount(function()
				field = w.UI.TextInput(fieldProps)
				toggle = w.UI.Toggle(toggleProps)
				stepper = w.UI.Stepper(stepperProps)
				slider = w.UI.Slider(sliderProps)
				return w.Host.Frame { field, toggle, stepper, slider }
			end, w.engine.new("Folder"))
			w.track(stop)
			local f, t, st, sl = assert(field), assert(toggle), assert(stepper), assert(slider)
			local roots: { [string]: GuiObject } = {
				field = f,
				toggleTrack = t,
				toggleKnob = t,
				stepperPlate = st,
				sliderTrack = sl,
				sliderThumb = sl,
				barFill = sl,
			}
			for slot, root in roots do
				expect(Nodes.get(root, slot .. "1", "ImageLabel").Image):toBe("rbxassetid://30")
			end
			expect(Nodes.get(f, "Field", "TextBox").Text):toBe("Ada")
			expect(Nodes.get(f, "Input", "Frame"):HasTag("facet-skinned")):toBe(true)
			active:set(true)
			expect(Nodes.get(t, "toggleTrack1", "ImageLabel").Image):toBe("rbxassetid://31")
			expect(Nodes.get(t, "toggleKnob1", "ImageLabel").Image):toBe("rbxassetid://31")
		end)

		case("uses native shadows with reactive theme parameters and Compose disposal", function()
			local w = World.create()
			local pkg = themes.neutralPackage()
			assert(pkg.chrome).control = { kind = "native", shadow = "raised" }
			local selected = themeCell(pkg)
			local stop, target = Nodes.mount(w.runtime, function()
				local btn = w.Host.TextButton { Text = "Play" }
				w.runtime.mount(function()
					return themes.skin(w.runtime, selected, "control", { types = w.types, target = btn })
				end, btn)
				return btn
			end, w.engine.new("Folder"), "TextButton")
			local shadow = target:FindFirstChild("ChromeShadow") :: FixtureShadow
			expect(shadow.ClassName):toBe("UIShadow")
			expect(shadow.BlurRadius.Offset):toBe(14)
			expect(shadow.Offset.Y.Offset):toBe(3)
			local nextPkg = themes.neutralPackage()
			assert(nextPkg.chrome).control = {
				kind = "native",
				shadow = { blurRadius = { offset = 16 }, transparency = 0.28, color = { r = 0.05, g = 0.42, b = 0.5 } },
			}
			selected:set(nextPkg)
			expect((target:FindFirstChild("ChromeShadow"))):toBe(shadow)
			expect(shadow.BlurRadius.Offset):toBe(16)
			expect(shadow.Transparency):toBe(0.28)
			selected:set(themes.neutralPackage())
			expect(shadow.Enabled):toBe(false)
			selected:set(nextPkg)
			expect((target:FindFirstChild("ChromeShadow"))):toBe(shadow)
			expect(shadow.Enabled):toBe(true)
			stop()
			expect((Nodes.isDestroyed(shadow))):toBe(true)
			w.stop()
		end)

		case("defers reactive control decoration until a theme needs it", function(own)
			local w = fresh(own)
			local selected = themeCell(themes.neutralPackage())
			local ctx = context(Compose, w.runtime, { types = w.types, theme = selected })
			local stop, node = Nodes.mount(w.runtime, function()
				local frame = ctx.Host.Frame { Size = w.D2.fromOffset(200, 44) }
				ctx.skin(frame, "control")
				return frame
			end, w.engine.new("Folder"), "Frame")
			expect(#node:GetDescendants()):toBe(1)
			expect(node:FindFirstChildWhichIsA("UIPadding") ~= nil):toBe(true)
			expect(node:FindFirstChild("SkinHost")):toBeNil()
			expect(node:FindFirstChild("SkinBoundary", true)):toBeNil()
			local art = themes.neutralPackage()
			assert(art.assets).image = { content = "rbxassetid://30" }
			assert(art.chrome).control = { kind = "nineSlice", asset = "image", shadow = "raised" }
			selected:set(art)
			local image = Nodes.get(node, "control1", "ImageLabel")
			expect(image.Image):toBe("rbxassetid://30")
			expect(node:FindFirstChild("ChromeShadow") ~= nil):toBe(true)
			selected:set(themes.neutralPackage())
			expect(image.Visible):toBe(false)
			selected:set(art)
			expect(node:FindFirstChild("control1", true)):toBe(image)
			expect(image.Visible):toBe(true)
			stop()
			expect(node.Parent):toBeNil()
		end)

		case("keeps the visibility option on reactive art that a theme adds later", function(own)
			local w = fresh(own)
			local selected, shown = themeCell(themes.neutralPackage()), Compose.cell(false)
			local ctx = context(Compose, w.runtime, { types = w.types, theme = selected })
			local stop, node = Nodes.mount(w.runtime, function()
				local frame = ctx.Host.Frame { Size = w.D2.fromOffset(200, 44) }
				ctx.skin(frame, "field", {
					visible = function(use: Use): boolean
						return use(shown)
					end,
				})
				return frame
			end, w.engine.new("Folder"), "Frame")
			w.track(stop)
			local art = themes.neutralPackage()
			assert(art.assets).image = { content = "rbxassetid://31" }
			assert(art.chrome).field = { kind = "nineSlice", asset = "image" }
			selected:set(art)
			local host = Nodes.get(node, "SkinHost", "Frame")
			expect(host.Visible):toBe(false)
			shown:set(true)
			expect(host.Visible):toBe(true)
		end)

		case("shares one theme watch across unskinned controls of one context", function()
			local function themeWork(count: number): number
				local w = World.create()
				local selected = themeCell(themes.neutralPackage())
				local UI = controls(Compose, w.runtime, { types = w.types, theme = selected })
				local stop = w.runtime.mount(function()
					local children: { Instance } = {}
					for i = 1, count do
						table.insert(children, UI.Button("Action" .. i) { label = `Action {i}` })
					end
					return w.runtime.constructors.Frame(children)
				end, w.engine.new("Folder"))
				local quiet = themes.neutralPackage()
				assert(quiet.chrome).toggleTrack = { kind = "native" }
				Compose.setWorkCounters(true)
				Compose.resetWorkCounters()
				selected:set(quiet)
				local runs = Compose.readWorkCounters().watchRuns
				Compose.setWorkCounters(false)
				stop()
				w.stop()
				return runs
			end
			expect(themeWork(8)):toBe(themeWork(1))
		end)

		case("skips static empty skin graphs while retaining later reactive art and shadows", function(own)
			local w = fresh(own)
			local function measureStatic(pkg: ThemeTypes.ReadOnlyThemePackage?)
				Compose.setWorkCounters(true)
				Compose.resetWorkCounters()
				local stop, root = Nodes.mount(w.runtime, function()
					return themes.skin(w.runtime, pkg, "control", { types = w.types })
				end, w.engine.new("Folder"), "Frame")
				local counters = Compose.readWorkCounters()
				Compose.setWorkCounters(false)
				expect(counters.watchRuns):toBe(0)
				expect(counters.formulaRecomputations):toBe(0)
				return stop, root
			end
			local stop, root = measureStatic(nil)
			expect(#root:GetChildren()):toBe(0)
			stop()
			local static = themes.neutralPackage()
			assert(static.chrome).control = { kind = "native", shadow = "raised" }
			stop, root = measureStatic(static)
			expect(Nodes.get(root, "ChromeShadow", "UIShadow").BlurRadius.Offset):toBe(14)
			stop()
			local selected = themeCell(themes.neutralPackage())
			stop, root = Nodes.mount(w.runtime, function()
				return themes.skin(w.runtime, selected, "control", { types = w.types })
			end, w.engine.new("Folder"), "Frame")
			w.track(stop)
			expect(#root:GetChildren()):toBe(0)
			local art = themes.neutralPackage()
			assert(art.assets).image = { content = "rbxassetid://30" }
			assert(art.chrome).control = { kind = "nineSlice", asset = "image", shadow = "raised" }
			selected:set(art)
			expect(Nodes.get(root, "control1", "ImageLabel").Image):toBe("rbxassetid://30")
			expect(root:FindFirstChild("ChromeShadow") ~= nil):toBe(true)
			selected:set(themes.neutralPackage())
			expect(#root:GetChildren()):toBe(2)
			expect(Nodes.get(root, "control1", "ImageLabel").Visible):toBe(false)
			expect(Nodes.get(root, "ChromeShadow", "UIShadow").Enabled):toBe(false)
		end)

		case("preloads the Compose owned ImageLabel after its source binding settles", function(own)
			local pending = stubTask(own, mediaAsyncImage)
			local w = fresh(own)
			local preloaded: { { read Image: string } } = {}
			local UI = mediaUI(w, {
				services = {
					ContentProvider = Nodes.service({
						PreloadAsync = function(
							_: unknown,
							instances: { { read Image: string } },
							cb: (string, Enum.AssetFetchStatus) -> ()
						)
							table.insert(preloaded, instances[1])
							cb(instances[1].Image, w.E.AssetFetchStatus.Success)
						end,
					}, "ContentProvider"),
				},
			})
			local source = Compose.cell("rbxassetid://10" :: string?)
			local stop, root = Nodes.mount(w.runtime, function()
				return UI.AsyncImage { source = source }
			end, w.engine.new("Folder"), "Frame")
			expect(#preloaded):toBe(0)
			expect((coroutine.resume(pending[1]))):toBe(true)
			local image = Nodes.get(root, "Image", "ImageLabel")
			expect(preloaded[1]):toBe(image)
			expect(image.Image):toBe("rbxassetid://10")
			expect(image.Visible):toBe(true)
			source:set("rbxassetid://20")
			expect((coroutine.resume(pending[2]))):toBe(true)
			expect(preloaded[2]):toBe(image)
			expect(image.Image):toBe("rbxassetid://20")
			stop()
			expect((Nodes.isDestroyed(image))):toBe(true)
		end)

		it("shows a remembered AsyncImage source at once when it mounts again", function(own)
			local _, flush = stubTask(own, mediaAsyncImage)
			local w = fresh(own)
			local statuses = w.E.AssetFetchStatus
			local outcome = statuses.Success
			local provider = w.engine.new("ContentProvider")
			w.engine.environment.fakeOn(provider, "GetAssetFetchStatus", function()
				return statuses.None
			end)
			w.engine.environment.fakeOn(
				provider,
				"PreloadAsync",
				function(_: unknown, instances: { ImageLabel }, cb: (string, Enum.AssetFetchStatus) -> ())
					cb(instances[1].Image, outcome)
				end
			)
			local UI = mediaUI(w, { services = { ContentProvider = provider } })
			local function show(): (() -> (), ImageLabel)
				local stop, root = Nodes.mount(w.runtime, function()
					return UI.AsyncImage { source = "rbxassetid://10" }
				end, w.engine.new("Folder"), "Frame")
				return stop, Nodes.get(root, "Image", "ImageLabel")
			end
			local stopFirst, first = show()
			expect(first.Visible):toBe(false)
			flush()
			expect(first.Visible):toBe(true)
			stopFirst()
			local stopSecond, second = show()
			expect(second.Visible):toBe(true)
			outcome = statuses.Failure
			flush()
			expect(second.Visible):toBe(false)
			stopSecond()
			local stopThird, third = show()
			expect(third.Visible):toBe(false)
			flush()
			expect(third.Visible):toBe(false)
			stopThird()
		end)

		case(
			"restyles simultaneous semantic progress fills and trails while preserving default paint and text",
			function(own)
				local first, second = themes.neutralPackage(), themes.neutralPackage()
				second.style.themes[1].colors.success = { r = 0.2, g = 0.7, b = 0.6 }
				second.style.themes[1].colors.danger = { r = 0.8, g = 0.3, b = 0.5 }
				local theme, value = themeCell(first), Compose.cell(1)
				local w = fresh(own, { theme = theme })
				local styles = assert(w.bridge.ui)
				local stop, root = Nodes.mount(w.runtime, function()
					local sheet = themes.createStyleSheet(w.runtime, theme, { types = w.types, motionLevel = "none" })
					return w.Host.Frame {
						w.Host.StyleLink { StyleSheet = Compose.static(sheet) },
						w.UI.ProgressView "Success" {
							value = value,
							role = "success",
							segments = 3,
							trail = {},
							label = "Ready",
							showValue = true,
						},
						w.UI.ProgressView "Danger" {
							value = value,
							role = "danger",
							trail = {},
							label = "Risk",
							showValue = true,
						},
						w.UI.ProgressView "Default" { value = value, trail = {}, label = "Progress", showValue = true },
					}
				end, w.engine.new("ScreenGui"), "Frame")
				w.track(stop)
				local roles: { [string]: string } = { Success = "success", Danger = "danger", Default = "accent" }
				local function paint(pkg: ThemeTypes.ThemePackage)
					local colors = pkg.style.themes[1].colors
					for name, role in roles do
						local meter = assert(root:FindFirstChild(name))
						local tint = c3(w, colors[role])
						for _, node in meter:GetDescendants() do
							if node:HasTag("facet-fill") then
								expect(styles.styled(FixtureRoblox.assertInstance(node), "BackgroundColor3")):toBe(tint)
							end
						end
						local trail = Nodes.get(meter, "Trail", "Frame")
						expect(trail:IsA("Frame")):toBe(true)
						expect(trail.BackgroundTransparency):toBe(0.6)
						expect(trail.Size.X.Scale):toBe(1)
						local text = Nodes.get(meter, "Value", "TextLabel")
						expect(styles.styled(FixtureRoblox.assertInstance(text), "TextColor3")):toBe(
							c3(w, colors.content)
						)
						expect(text.Text):toBe("50%")
					end
				end
				value:set(0.5)
				paint(first)
				theme:set(second)
				paint(second)
				theme:set(first)
				paint(first)
			end,
			"native_themes_media::semantic-progress-theme-swap"
		)

		case("updates progress role tags for every presentation", function(own)
			for _, presentation in { "bar", "circular", "gauge", "spinner" } do
				local pkg = themes.neutralPackage()
				local w = fresh(own, { theme = pkg })
				local styles = assert(w.bridge.ui)
				local role = Compose.cell<<"accent" | "success" | "warning" | "danger">>("warning")
				local props: MediaProps.ProgressViewProps = {
					value = 0.5,
					role = role,
					presentation = presentation :: "bar" | "circular" | "gauge" | "spinner",
				}
				local stop, meter = Nodes.mount(w.runtime, function()
					local node = w.UI.ProgressView(props)
					local sheet = themes.createStyleSheet(w.runtime, pkg, { types = w.types, motionLevel = "none" })
					local link = w.Host.StyleLink { StyleSheet = Compose.static(sheet) } :: StyleLink
					link.Parent = node
					return node
				end, w.engine.new("Folder"), "Frame")
				w.track(stop)
				local function check(active: string, prev: string?)
					if prev then
						expect(meter:HasTag("facet-progress-role-" .. prev)):toBe(false)
					end
					expect(meter:HasTag("facet-progress-role-" .. active)):toBe(true)
					local tint = c3(w, pkg.style.themes[1].colors[active])
					local fills = 0
					for _, node in meter:GetDescendants() do
						if node:HasTag("facet-fill") or node:HasTag("facet-progress-ring-fill") then
							local prop = if node:IsA("Path2D") then "Color3" else "BackgroundColor3"
							expect(styles.styled(FixtureRoblox.assertInstance(node), prop)):toBe(tint)
							fills += 1
						end
					end
					expect(fills > 0):toBe(true)
				end
				check("warning")
				role:set("danger")
				check("danger", "warning")
				role:set("accent")
				check("accent", "danger")
			end
		end, "native_themes_media::reactive-progress-roles")

		case("rejects unknown progress semantic roles", function()
			local msg = World.refusal(function(UI: Facet.Controls)
				return UI.ProgressView { value = 0.5, role = ("health" :: unknown) :: "accent" }
			end)
			expect(msg == nil):toBe(false)
			expect(World.mentions(msg, "role must be accent, success, warning or danger")):toBe(true)
		end, "native_themes_media::invalid-progress-role")

		case("holds damage trails then settles and snaps immediately on healing", function(own)
			local w = fresh(own)
			local UI = mediaUI(w)
			local value = Compose.cell(1)
			local stop, meter = Nodes.mount(w.runtime, function()
				return UI.ProgressView { value = value, trail = { delay = 0.2, duration = 0.3 } }
			end, w.engine.new("Folder"), "Frame")
			w.track(stop)
			local trail = Nodes.get(meter, "Trail", "Frame")
			value:set(0.5)
			w.engine.heartbeat:Fire(0.1)
			expect(trail.Size.X.Scale):toBe(1)
			w.engine.heartbeat:Fire(0.25)
			expect(trail.Size.X.Scale):toBeCloseTo(0.75, 1e-4)
			w.engine.heartbeat:Fire(0.2)
			expect(trail.Size.X.Scale):toBeCloseTo(0.5, 1e-4)
			expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
			value:set(0.25)
			value:set(0.4)
			expect(trail.Size.X.Scale):toBeCloseTo(0.4, 1e-4)
			expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
			value:set(0.1)
			w.engine.heartbeat:Fire(0.35)
			expect(trail.Size.X.Scale):toBeCloseTo(0.25, 1e-4)
			value:set(0.2)
			expect(trail.Size.X.Scale):toBeCloseTo(0.2, 1e-4)
		end)

		case("centers circular readouts when native text bounds fit the ring", function(own)
			local w = fresh(own)
			local UI = mediaUI(w)
			local value = Compose.cell(0.75)
			local stop, meter = Nodes.mount(w.runtime, function()
				return UI.ProgressView { value = value, presentation = "circular", diameter = 120, showValue = true }
			end, w.engine.new("Folder"), "Frame")
			w.track(stop)
			local readout, gauge = Nodes.get(meter, "Value", "TextLabel"), Nodes.get(meter, "Gauge", "Frame")
			w.bounds(readout, 38, 20)
			expect(readout.Text):toBe("75%")
			expect(readout.Parent):toBe(gauge)
			expect(readout.Position):toBe(w.D2.new(0.5, 0, 0, 60))
			expect(readout.AnchorPoint):toBe(w.V2.new(0.5, 0.5))
			expect(gauge.Size):toBe(w.D2.fromOffset(120, 120))
			expect(gauge.ClipsDescendants):toBe(false)
			value:set(1)
			expect(readout.Text):toBe("100%")
		end)

		case("keeps the value and end label of an unlabelled bar on the bar's row", function(own)
			local w = fresh(own)
			local UI = mediaUI(w)
			local stop, meter = Nodes.mount(w.runtime, function()
				return UI.ProgressView { value = 0.4, showValue = true, endLabel = "mowed" }
			end, w.engine.new("Folder"), "Frame")
			w.track(stop)
			local row, track = Nodes.get(meter, "Line", "Frame"), Nodes.get(meter, "Track", "Frame")
			expect(row ~= nil):toBe(true)
			expect(track.Parent):toBe(row)
			expect(assert(track:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(w.E.UIFlexMode.Fill)
			expect(assert(meter:FindFirstChild("Value", true)).Parent):toBe(row)
			expect(assert(meter:FindFirstChild("EndLabel", true)).Parent):toBe(row)
			expect(assert(row:FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(w.E.FillDirection.Horizontal)
		end)

		case("cancels pending damage trails for reduced motion and releases their clock", function()
			local w = World.create()
			local reduced, level = motionToggle()
			local value = Compose.cell(1)
			local UI = mediaUI(w, { motionLevel = level })
			local stop, meter = Nodes.mount(w.runtime, function()
				return UI.ProgressView { value = value, trail = { delay = 0.2, duration = 0.3 } }
			end, w.engine.new("Folder"), "Frame")
			local trail = Nodes.get(meter, "Trail", "Frame")
			value:set(0.4)
			expect((engineLib.connections(w.engine.heartbeat))):toBe(1)
			reduced:set(true)
			expect(trail.Size.X.Scale):toBeCloseTo(0.4, 1e-4)
			expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
			reduced:set(false)
			expect(trail.Size.X.Scale):toBeCloseTo(0.4, 1e-4)
			value:set(0.2)
			expect((engineLib.connections(w.engine.heartbeat))):toBe(1)
			stop()
			expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
			value:set(0.8)
			expect((Nodes.isDestroyed(trail))):toBe(true)
			w.stop()
		end)

		case("moves oversized circular readouts below the ring using native text bounds", function(own)
			local w = fresh(own)
			local UI = mediaUI(w)
			local stop, meter = Nodes.mount(w.runtime, function()
				return UI.ProgressView {
					value = 1,
					presentation = "circular",
					diameter = 80,
					showValue = true,
					label = "Shield",
					format = function()
						return "10000 / 10000"
					end,
				}
			end, w.engine.new("Folder"), "Frame")
			w.track(stop)
			local readout, gauge = Nodes.get(meter, "Value", "TextLabel"), Nodes.get(meter, "Gauge", "Frame")
			w.bounds(readout, 190, 32)
			expect(readout.Text):toBe("10000 / 10000")
			expect(readout.Position):toBe(w.D2.new(0.5, 0, 0, 88))
			expect(readout.AnchorPoint):toBe(w.V2.new(0.5, 0))
			expect(readout.TextWrapped):toBe(false)
			expect(readout.TextXAlignment):toBe(w.E.TextXAlignment.Center)
			expect(gauge.Size):toBe(w.D2.fromOffset(190, 120))
			w.bounds(readout, 40, 18)
			expect(readout.Position.Y.Offset):toBe(40)
			expect(gauge.Size):toBe(w.D2.fromOffset(80, 80))
		end)

		case("rotates a smooth native circular arc with reduced motion and themed stroke colors", function()
			local w = World.create()
			local reduced, level = motionToggle()
			local pkg = themeCell(themes.neutralPackage())
			local UI = mediaUI(w, { theme = pkg, motionLevel = level })
			local sheet: StyleSheet, meter: Frame
			local stop = w.runtime.mount(function()
				sheet = themes.createStyleSheet(w.runtime, pkg, { types = w.types })
				meter = UI.ProgressView { presentation = "circular", diameter = 120, thickness = 4 }
				return w.Host.Frame { sheet, meter }
			end, w.engine.new("Folder"))
			local arc = Nodes.get(meter, "RingFill", "Path2D")
			expect(arc.Thickness):toBe(4)
			expect(#arc:GetControlPoints()):toBe(3)
			expect(#Nodes.get(meter, "Indicator", "Frame"):GetDescendants()):toBe(2)
			local before = arc:GetControlPoints()[1].Position
			w.engine.heartbeat:Fire(0.1)
			expect(arc:GetControlPoints()[1].Position ~= before):toBe(true)
			reduced:set(true)
			before = arc:GetControlPoints()[1].Position
			w.engine.heartbeat:Fire(0.1)
			expect(arc:GetControlPoints()[1].Position):toBe(before)
			w.engine.heartbeat:Fire(0.1)
			expect(arc:GetControlPoints()[1].Position ~= before):toBe(true)
			local nextPkg = themes.neutralPackage()
			nextPkg.style.themes[1].colors.accent = { r = 0.7, g = 0.2, b = 0.1 }
			nextPkg.style.themes[1].colors.control = { r = 0.3, g = 0.4, b = 0.5 }
			nextPkg.style.themes[1].colors.contentSecondary = { r = 0.6, g = 0.6, b = 0.65 }
			pkg:set(nextPkg)
			expect(style(sheet, ".facet-progress-ring-fill").Color3):toBe(w.C3.new(0.7, 0.2, 0.1))
			expect(style(sheet, ".facet-progress-ring-track").Color3):toBe(w.C3.new(0.3, 0.4, 0.5))
			expect(style(sheet, ".facet-type-caption").TextColor3):toBe(
				c3(w, nextPkg.style.themes[1].colors.contentSecondary)
			)
			expect((meter:FindFirstChild("RingFill", true))):toBe(arc)
			stop()
			expect((Nodes.isDestroyed(arc))):toBe(true)
			expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
			w.stop()
		end)

		case("draws a gauge arc and a needle that follow the value across the sweep", function(own)
			local w = fresh(own)
			local pkg, value = themeCell(themes.neutralPackage()), Compose.cell(0)
			local UI = mediaUI(w, { theme = pkg })
			local sheet: StyleSheet, meter: Frame
			local stop = w.runtime.mount(function()
				sheet = themes.createStyleSheet(w.runtime, pkg, { types = w.types })
				meter = UI.ProgressView {
					presentation = "gauge",
					value = value,
					max = 100,
					sweep = 180,
					diameter = 100,
					thickness = 6,
				}
				return w.Host.Frame { sheet, meter }
			end, w.engine.new("Folder"))
			w.track(stop)
			local track = Nodes.get(meter, "GaugeTrack", "Path2D")
			local fill = Nodes.get(meter, "GaugeFill", "Path2D")
			local needle = Nodes.get(meter, "GaugeNeedle", "Path2D")
			local hub = Nodes.get(meter, "GaugeHub", "Frame")
			expect(track ~= nil and fill ~= nil and needle ~= nil and hub ~= nil):toBe(true)
			expect((meter:FindFirstChild("RingTrack", true))):toBe(nil)
			local function tip(): (number, number)
				local pts = needle:GetControlPoints()
				local p = pts[#pts].Position
				return p.X.Scale, p.Y.Scale
			end
			local x0, y0 = tip()
			expect(x0 < 0.2 and math.abs(y0 - 0.5) < 0.01):toBe(true)
			value:set(50)
			local x1, y1 = tip()
			expect(math.abs(x1 - 0.5) < 0.01 and y1 < 0.2):toBe(true)
			value:set(100)
			local x2, y2 = tip()
			expect(x2 > 0.8 and math.abs(y2 - 0.5) < 0.01):toBe(true)
			local tPts = track:GetControlPoints()
			expect(tPts[1].Position.X.Scale < 0.1):toBe(true)
			expect(tPts[#tPts].Position.X.Scale > 0.9):toBe(true)
			expect(style(sheet, ".facet-progress-gauge-needle").Color3 ~= nil):toBe(true)
		end)

		case("refuses a needle or a sweep outside the gauge", function()
			local bad: { { spec: MediaProps.ProgressViewProps, msg: string } } = {
				{
					spec = { presentation = "circular", value = 0.5, sweep = 180 },
					msg = "sweep requires the gauge presentation",
				},
				{ spec = { presentation = "gauge", value = 0.5, sweep = 20 }, msg = "sweep must be" },
				{ spec = { presentation = "gauge" }, msg = "gauge requires a value" },
			}
			for _, item in bad do
				local msg = World.refusal(function(UI: Facet.Controls)
					return UI.ProgressView(item.spec)
				end)
				expect(function()
					error(msg or "the spec was accepted", 0)
				end):toThrow(item.msg)
			end
		end)

		case("bounds idle skin slots and disposes every retained native owner", function()
			local w = World.create()
			local pkg = themes.neutralPackage()
			assert(pkg.assets).image = { content = "rbxassetid://99" }
			local layers: { ThemeTypes.SkinLayer } = {}
			for _ = 1, 24 do
				local layer: ThemeTypes.SkinLayer = { kind = "fill", asset = "image" }
				table.insert(layers, layer)
			end
			assert(pkg.chrome).control = { kind = "layered", layers = layers }
			local selected = themeCell(pkg)
			local stop, root = Nodes.mount(w.runtime, function()
				return themes.skin(w.runtime, selected, "control", { types = w.types })
			end, w.engine.new("Folder"), "Frame")
			local initial = root:GetChildren()
			expect(#initial):toBe(24)
			selected:set(themes.neutralPackage())
			expect(#root:GetChildren()):toBe(16)
			local retained = 0
			for _, image in initial do
				if not Nodes.isDestroyed(image) then
					retained += 1
					expect(image.Parent):toBe(root)
					expect(Nodes.as(image, "ImageLabel").Visible):toBe(false)
				end
			end
			expect(retained):toBe(16)
			selected:set(pkg)
			local active, reused = root:GetChildren(), 0
			for _, image in active do
				if table.find(initial, image) then
					reused += 1
				end
				expect(Nodes.as(image, "ImageLabel").Image):toBe("rbxassetid://99")
				expect(Nodes.as(image, "ImageLabel").Visible):toBe(true)
			end
			expect(reused):toBe(16)
			stop()
			for _, image in initial do
				expect((Nodes.isDestroyed(image))):toBe(true)
			end
			for _, image in active do
				expect((Nodes.isDestroyed(image))):toBe(true)
			end
			selected:set(themes.neutralPackage())
			selected:set(pkg)
			w.stop()
		end)

		case("retains bounded skin slots across frozen recipes while mutable art stays reactive", function()
			local w = World.create()
			local pkg: ThemeTypes.ThemePackage = themes.neutralPackage()
			local assets, chrome = assert(pkg.assets), assert(pkg.chrome)
			assets.image = { content = "rbxassetid://99" }
			chrome.control = { kind = "fill", asset = "image" }
			local frozen, neutral = assert((themes.define(pkg))), themes.neutralPackage()
			local selected, rev = themeCell(frozen), Compose.cell(0)
			local stop, root = Nodes.mount(w.runtime, function()
				return themes.skin(w.runtime, function(use: Use)
					use(rev)
					return use(selected)
				end, "control", { types = w.types })
			end, w.engine.new("Folder"), "Frame")
			local image = Nodes.get(root, "control1", "ImageLabel")
			for _ = 1, 50 do
				selected:set(neutral)
				expect(image.Visible):toBe(false)
				selected:set(frozen)
				expect((root:FindFirstChild("control1"))):toBe(image)
				expect(image.Visible):toBe(true)
			end
			expect(#root:GetChildren()):toBe(1)
			table.freeze(pkg)
			selected:set(pkg :: Facet.ReadOnlyThemePackage)
			assets.image.content = "rbxassetid://100"
			chrome.control.kind = "tile"
			chrome.control.tileSize = { w = 11, h = 12 }
			rev:set(1)
			expect(image.Image):toBe("rbxassetid://100")
			expect(image.ScaleType):toBe(w.E.ScaleType.Tile)
			expect(image.TileSize):toBe(w.D2.fromOffset(11, 12))
			selected:set(frozen)
			expect(image.Image):toBe("rbxassetid://99")
			expect(image.ScaleType):toBe(w.E.ScaleType.Stretch)
			stop()
			expect((Nodes.isDestroyed(image))):toBe(true)
			w.stop()
		end)

		case("skin art follows a host inset that code writes, not only one a style rule writes", function(own)
			local w = fresh(own, { engine = { styleOnlySignals = true } })
			local stop, host = Nodes.mount(w.runtime, function()
				return w.Host.Frame { Name = "Panel", w.Host.UIPadding {} }
			end, w.engine.new("Folder"), "Frame")
			w.track(stop)
			local boundary: GuiObject? = nil
			w.runtime.mount(function()
				boundary = nativeDecoration(Compose, w.runtime, w.types, host, w.Host.Frame { Name = "Skin" })
				return boundary
			end, host)
			local box = assert(boundary)
			w.size(host, 200, 100)
			w.size(box, 1, 1)
			local pad = assert(host:FindFirstChildWhichIsA("UIPadding"))
			pad.PaddingRight = w.types.UDim.new(0, 24)
			pad.PaddingBottom = w.types.UDim.new(0, 24)
			w.at(box, 175, 75)
			local bounds = Nodes.get(box, "SkinBounds", "Frame")
			expect(`{bounds.Position.X.Offset} {bounds.Position.Y.Offset}`):toBe("25 25")
		end)

		case("skin art on a scrolling host stays pinned to the window, not the scrolled canvas", function(own)
			local w = fresh(own)
			local stop, host = Nodes.mount(w.runtime, function()
				return w.Host.ScrollingFrame { Name = "Surface" }
			end, w.engine.new("Folder"), "ScrollingFrame")
			w.track(stop)
			local boundary: GuiObject? = nil
			w.runtime.mount(function()
				boundary = nativeDecoration(Compose, w.runtime, w.types, host, w.Host.Frame { Name = "Skin" })
				return boundary
			end, host)
			local box = assert(boundary)
			w.size(host, 300, 400)
			w.size(box, 1, 1)
			host.CanvasPosition = w.V2.new(0, 48)
			expect(`{box.Position.X.Offset} {box.Position.Y.Offset} {box.Position.Y.Scale}`):toBe("300 448 0")
		end)
	end)

	describe("native Avatar and AvatarGroup per-input rules", function()
		local case = Cases.bdd(it, "native_themes_media::native Avatar and AvatarGroup per-input rules::")
		local function roster(count: number): { MediaTypes.AvatarMember }
			local items: { MediaTypes.AvatarMember } = {}
			for i = 1, count do
				items[i] = { id = `p{i}`, name = `Player {i}` }
			end
			return items
		end
		local function inputWorld(own: (() -> ()) -> (), touch: boolean): World.World
			return fresh(own, { touchEnabled = touch, mouseEnabled = not touch })
		end

		case("lights only the avatar under the pointer and leaves passive faces out of input", function(own)
			local w = World.mount(function(UI: Facet.Controls, Host: Facet.Host)
				return Host.Frame {
					UI.Avatar "Passive" { name = "Pat Lane" },
					UI.Avatar "Ada" { name = "Ada Quill", onActivate = function() end },
					UI.Avatar "Bo" { name = "Bo Lane", onActivate = function() end },
				}
			end, { touchEnabled = false, mouseEnabled = true })
			own(w.stop)
			local passive, ada, bo =
				w.get("Passive", "TextButton"), w.get("Ada", "TextButton"), w.get("Bo", "TextButton")
			expect(passive.Interactable):toBe(false)
			expect(ada.Interactable):toBe(true)
			local adaRing, boRing = Nodes.get(ada, "HoverRing", "UIStroke"), Nodes.get(bo, "HoverRing", "UIStroke")
			expect(adaRing:HasTag("facet-avatar-hover")):toBe(true)
			expect(adaRing.Transparency):toBe(1)
			w.poke(ada, "GuiState", w.E.GuiState.Hover)
			expect(adaRing.Transparency):toBe(0)
			expect(boRing.Transparency):toBe(1)
			expect(adaRing.BorderStrokePosition):toBe(w.E.BorderStrokePosition.Inner)
			expect(w.find("HoverRing", passive)):toBe(nil)
		end)

		case("keeps the touch overflow chip its own whole target clear of the stacked faces", function(own)
			local w = inputWorld(own, true)
			local stop, group = Nodes.mount(w.runtime, function()
				return w.UI.AvatarGroup "Team" {
					items = roster(6),
					max = 3,
					controlSize = "compact",
					onOverflow = function() end,
				}
			end, w.screen, "Frame")
			w.track(stop)
			local chip, gap = Nodes.get(group, "Overflow", "TextButton"), Nodes.get(group, "OverflowGap", "Frame")
			local pad = assert(group:FindFirstChildWhichIsA("UIListLayout")).Padding.Offset
			expect(pad < 0):toBe(true)
			expect(Nodes.get(group, "p1", "TextButton").Interactable):toBe(false)
			expect(
				gap.LayoutOrder < chip.LayoutOrder
					and gap.LayoutOrder > Nodes.get(group, "p3", "TextButton").LayoutOrder
			):toBe(true)
			expect(gap.Size.X.Offset + 2 * pad > 0):toBe(true)
			expect(assert(chip:FindFirstChildWhichIsA("UISizeConstraint")).MinSize):toBe(w.V2.new(44, 44))
		end)

		case("keeps a display-only touch overflow chip at the face size", function(own)
			local w = inputWorld(own, true)
			local stop, group = Nodes.mount(w.runtime, function()
				return w.UI.AvatarGroup "Friends" { items = roster(4), max = 3, diameter = 28 }
			end, w.screen, "Frame")
			w.track(stop)
			local chip = Nodes.get(group, "Overflow", "TextButton")
			expect(chip.Selectable):toBe(false)
			expect(assert(chip:FindFirstChildWhichIsA("UISizeConstraint")).MinSize):toBe(w.V2.new(0, 0))
		end)

		case("lets gamepad B pass through a selected overflow chip", function(own)
			local calls = 0
			local w = World.mount(function(UI: Facet.Controls)
				return UI.AvatarGroup "Team" {
					items = roster(3),
					max = 1,
					onOverflow = function()
						calls += 1
					end,
				}
			end, { touchEnabled = false, mouseEnabled = true })
			own(w.stop)
			local chip = w.get("Overflow", "TextButton")
			w.gui.SelectedObject = chip
			for _, node in w.screen:GetDescendants() do
				if node:IsA("InputBinding") then
					expect(node.KeyCode == w.E.KeyCode.ButtonB):toBe(false)
				end
			end
			Nodes.fire(chip.Activated)
			expect(calls):toBe(1)
		end)
	end)

	it("keeps every shipped typography scale readable on every device", {
		id = "native_themes_media::typography::readable shipped scales",
		run = function()
			local packages = { themes.neutralPackage() }
			for _, descriptor in
				{
					require("../examples/themes/classic_desktop"),
					require("../examples/themes/compact_pointer"),
					require("../examples/themes/fantasy_ornate"),
					require("../examples/themes/fantasy_parchment"),
					require("../examples/themes/glossy_mobile"),
					require("../examples/themes/glossy_touch"),
					require("../examples/themes/pixel_quest"),
					require("../examples/themes/scifi_hud"),
				}
			do
				table.insert(packages, assert((descriptor.build(themes))))
			end
			table.insert(packages, assert((require("../examples/facet-lab/themes/foundation").build(themes))))
			for _, pkg in packages do
				for _, device in { "desktop", "phone-portrait", "phone-landscape", "tablet", "console" } do
					local scaled = themes.forDistance(pkg, if device == "console" then "ten-foot" else "near")
					local w = World.create()
					local pref = Compose.cell("Medium")
					context(Compose, w.runtime, { types = w.types, environment = { preferredTextSize = pref } })
					local sheet = sheetOf(w, scaled)
					for _, role in themes.TYPE_ROLES do
						expect(scaled.metrics.typography[role].size >= 14):toBe(true)
						for _, size in { "Medium", "Large", "Larger", "Largest" } do
							pref:set(size)
							expect((style(sheet, ".facet-type-" .. role).TextSize :: number) >= 14):toBe(true)
						end
					end
					w.stop()
				end
			end
			local def = themes.neutralPackage()
			def.metrics.typography.caption.size = 12
			def.metrics.typography.body.size = 15
			local resolved = assert((themes.define(def)))
			expect(resolved.metrics.typography.caption.size):toBe(16)
			expect(resolved.metrics.typography.body.size):toBe(17)
			expect(def.metrics.typography.caption.size):toBe(12)
			local compact = themes.neutralPackage()
			compact.metrics.typography.caption.size = 12
			compact.metrics.controls.typography.minimumSize = 14
			expect(assert((themes.define(compact))).metrics.typography.caption.size):toBe(14)
			local tiny = themes.neutralPackage()
			tiny.metrics.typography.caption.size = 10
			tiny.metrics.controls.typography.minimumSize = 8
			expect(assert((themes.define(tiny))).metrics.typography.caption.size):toBe(14)
		end,
	})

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
			local userId, icon = Compose.cell(nil :: number?), Compose.cell("bolt" :: string?)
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
