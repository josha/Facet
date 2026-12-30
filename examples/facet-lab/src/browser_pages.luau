--!strict
local BrowserTypes = require("./browser_types")
type Page = BrowserTypes.Page
type MountOpts = BrowserTypes.MountOpts
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type TextProps = typeof(require("@repo/tools/typecheck/aliases").TextProps)
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)
type ScrollViewProps = typeof(require("@repo/tools/typecheck/aliases").ScrollViewProps)
type DemoTab = typeof(require("@repo/examples/types").DemoTab)
type Scenario = typeof(require("@repo/examples/types").Scenario)
type ExampleContext = typeof(require("@repo/examples/types").Context)
local loadScenario: (Instance) -> Scenario = require

local catalog = require("./catalog")
type Controls = typeof(require("@repo/tools/typecheck/aliases").Controls)
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)
type PaletteExtra = typeof(require("@repo/tools/typecheck/aliases").PaletteExtra)
type Reply = { ok: boolean, reason: string?, id: string?, page: string?, section: string?, current: string? }
local collectionEditing = require("./collection_editing")
local function list<T>(items: { T }?): { T }
	return items or {}
end

return function(opts: MountOpts)
	local examples = require("./browser_examples")(opts)
	local session = examples.session
	local Facet = session.Facet
	local app = session.app
	local ctx = session.ctx
	local settings = session.settings
	local UI = session.UI
	local Compose = session.Compose
	local Host = session.Host
	local scenarios = session.scenarios
	local demoTabs = session.demoTabs
	local state = session.state
	local compact = session.compact
	local wrapped = session.wrapped
	local caption = session.caption
	local section = session.section
	local scroller = session.scroller
	local when = session.when
	local dropdown = session.dropdown
	local titled = session.titled
	local pageState = session.pageState
	local contextFor = session.contextFor
	local configure = session.configure
	local render = examples.render
	local Controls = examples.Controls
	local Playground = examples.Playground
	local Examples = examples.Examples
	local function InContext(page: Page): GuiObject
		local ps = pageState(page)
		return UI.VStack "InContext" {
			width = "fill",
			gap = "s",
			when(function(use: Use)
				return not use(ps.examples)
			end, function()
				return UI.Button "ShowExamples" {
					label = "Open interactive examples",
					appearance = "utility",
					controlSize = "compact",
					onActivate = function()
						ps.examples:set(true)
					end,
				}
			end),
			when(ps.examples, function()
				local entries: { DemoTab } = {}
				for _, name in assert(page.data.scenarios) do
					local module = scenarios:FindFirstChild(name)
					if module ~= nil then
						table.insert(entries, { id = name, label = name, scenario = loadScenario(module) })
					end
				end
				local scenarioCtx = (table.clone(ctx) :: unknown) :: ExampleContext
				scenarioCtx.UI = UI
				local built = demoTabs(scenarioCtx, "Examples", entries)
				return UI.VStack "Examples" { width = "fill", height = 600, built.screen() }
			end),
		}
	end

	local function Content(page: Page): GuiObject
		local data = page.data
		local body: { Child } = {}
		table.insert(body, caption(`Foundation: {data.alias or "—"}`))
		if data.alternatives then
			table.insert(body, caption(`Choose instead: {data.alternatives}`))
		end
		if data.snippet then
			table.insert(body, wrapped({ text = data.snippet, textRole = "caption", role = "content" }))
		end
		table.insert(
			body,
			caption(
				if page.kind == "control"
					then `Public: app.UI.{page.id} — docs/reference/api.md`
					elseif page.kind == "facet" then `Public: {data.surface or page.id} — docs/reference/api.md`
					else "Recipe: composed from the public controls above (no constructor of its own)"
			)
		)
		if page.id == "draggable" or page.id == "dropTarget" then
			table.insert(
				body,
				UI.Button "OpenDragDropDemo" {
					label = "Open Drag and drop demo",
					onActivate = function()
						state.top:set("drag-drop")
					end,
				}
			)
		end
		if data.scenarios then
			table.insert(
				body,
				caption("Try this control in complete interfaces below. These examples have their own state.")
			)
			table.insert(body, InContext(page))
		end
		return section("Content", "Usage and examples", body)
	end

	local function Header(title: string, description: string?, note: string?): GuiObject
		local children: StackProps = {
			Name = "Header",
			width = "fill",
			gap = "m",
			wrapped({
				Name = "Title",
				text = title,
				textRole = "title",
				Visible = function(use: Use): boolean
					return not use(compact)
				end,
			}),
		}
		if description then
			children[#children + 1] = wrapped({ Name = "Description", text = description })
		end
		if note then
			children[#children + 1] = wrapped({ Name = "Note", text = note })
		end
		return UI.VStack(children)
	end

	local function Page(page: Page): GuiObject
		local data = page.data
		local children: ScrollViewProps = { Header(page.title, data.purpose, data.note) }
		if page.id == "Table" or page.id == "VirtualList" or page.id == "VirtualGrid" or page.id == "Outline" then
			children[#children + 1] =
				section("Editing", if page.id == "Outline" then "Two-column hierarchy and editing" else "Editing", {
					collectionEditing(contextFor(pageState(page), true), page.id),
				})
		end
		if data.base ~= nil or data.make ~= nil then
			local options = #list(data.axes)
			for _, st in list(data.states) do
				options += if st.matrixOnly then 0 else 1
			end
			if options > 0 then
				children[#children + 1] = Controls(page)
			end
			children[#children + 1] = Playground(page)
			for _, view in Examples(page) do
				children[#children + 1] = view
			end
		end
		local helpers: { Page } = page.helpers or {}
		for _, helper in helpers do
			local hs = pageState(helper)
			local c = contextFor(hs, false)
			local values = {}
			for _, axis in list(helper.data.axes) do
				values[axis.key] = axis.values[1]
			end
			children[#children + 1] = section(`Helper_{helper.id}`, helper.data.alias or helper.id, {
				caption(`{helper.data.purpose} ({helper.data.snippet})`),
				render(helper, c, configure(helper, c, values, {}), "helper"),
			})
		end
		children[#children + 1] = Content(page)
		return scroller(`Page_{page.id}`, children)
	end

	local function tagged(name: string, tag: string, w: number, h: number): GuiObject
		local node = Host.Frame { Name = name, Size = UDim2.fromOffset(w, h), BorderSizePixel = 0 }
		node:AddTag(tag)
		return node
	end
	local function StylePage(): GuiObject
		local surfaces: StackProps = { Name = "Surfaces", gap = "m", width = "fill", wrap = true }
		for _, tag in
			{ "surface", "pane", "panel", "control", "field", "button", "badge", "track", "skeleton", "scrim" }
		do
			surfaces[#surfaces + 1] = UI.VStack {
				gap = "xs",
				tagged(tag, `facet-{tag}`, 96, 56),
				UI.Text { text = `facet-{tag}`, textRole = "caption" },
			}
		end

		local palette = Compose.formula(function(use: Use)
			local package, name = use(ctx.theme), use(ctx.themeMode)
			for _, entry in package.style.themes do
				if entry.name == name then
					return entry
				end
			end
			return package.style.themes[1]
		end)
		local swatches: StackProps = { Name = "Palette", gap = "m", width = "fill", wrap = true }
		for _, role in
			{ "surface", "surfaceStrong", "content", "contentStrong", "accent", "danger", "success", "warning" }
		do
			local swatch: StackProps = {
				gap = "xs",
				Host.Frame {
					Name = role,
					Size = UDim2.fromOffset(72, 40),
					BorderSizePixel = 0,
					BackgroundColor3 = function(use: Use)
						local color = use(palette).colors[role]
						return if color then Color3.new(color.r, color.g, color.b) else Color3.new()
					end,
				},
				UI.Text { text = role, textRole = "caption" },
			}
			swatches[#swatches + 1] = UI.VStack(swatch)
		end
		local derived = Compose.formula(function(use: Use): PaletteExtra?
			local entry = use(palette)
			local own = entry.extra
			if own == nil or own.control == nil then
				return nil
			end
			local extra = table.clone(own)
			extra.controlHover, extra.controlPressed = nil, nil
			local colors: { [string]: { r: number?, g: number?, b: number? } } = {}
			for role, value in entry.colors do
				colors[role] = { r = value.r, g = value.g, b = value.b }
			end
			local definition: ThemeDefinition = {
				base = Facet.themes.neutralPackage(),
				identity = { id = "lab-derived-control-states" },
				style = {
					defaultTheme = "Derived",
					themes = { { name = "Derived", colors = colors, extra = extra } },
				},
			}
			local package = Facet.themes.define(definition)
			return if package then package.style.themes[1].extra else nil
		end)
		local function plate(extra: PaletteExtra?, role: string): { r: number, g: number, b: number }?
			if extra == nil then
				return nil
			elseif role == "controlHover" then
				return extra.controlHover
			elseif role == "controlPressed" then
				return extra.controlPressed
			end
			return extra.control
		end
		local states: StackProps = { Name = "ControlStates", gap = "m", width = "fill", wrap = true }
		for _, item in
			{
				{ label = "control", role = "control", derived = false },
				{ label = "controlHover", role = "controlHover", derived = false },
				{ label = "controlPressed", role = "controlPressed", derived = false },
				{ label = "derived hover", role = "controlHover", derived = true },
				{ label = "derived pressed", role = "controlPressed", derived = true },
			}
		do
			local swatch: StackProps = {
				gap = "xs",
				Host.Frame {
					Name = item.label,
					Size = UDim2.fromOffset(72, 40),
					BorderSizePixel = 0,
					BackgroundColor3 = function(use: Use)
						local color = plate(if item.derived then use(derived) else use(palette).extra, item.role)
						return if color then Color3.new(color.r, color.g, color.b) else Color3.new()
					end,
				},
				UI.Text { text = item.label, textRole = "caption" },
			}
			states[#states + 1] = UI.VStack(swatch)
		end
		local ramp: StackProps = { Name = "Type", gap = "xs", width = "fill" }
		for _, role in Facet.themes.TYPE_ROLES do
			ramp[#ramp + 1] = wrapped({
				text = `{role} — The quick brown fox`,
				textRole = (role :: unknown) :: typeof(require("@repo/tools/typecheck/aliases").TextProps.textRole),
			})
		end
		local ladder: StackProps = { Name = "Ladder", gap = "m", width = "fill", wrap = true }
		local sizes: { "xsmall" | "compact" | "regular" | "large" } = { "xsmall", "compact", "regular", "large" }
		local appearances: { "standard" | "emphasis" | "soft" | "utility" | "link" | "inverse" } =
			{ "standard", "emphasis", "soft", "utility", "link", "inverse" }
		for _, size in sizes do
			for _, appearance in appearances do
				ladder[#ladder + 1] = UI.Button {
					label = appearance,
					appearance = appearance,
					controlSize = size,
				}
			end
		end
		local dividers = UI.VStack "Dividers" {
			width = 240,
			gap = "s",
			UI.Text { text = "standard", textRole = "caption" },
			UI.Divider {},
			UI.Text { text = "strong", textRole = "caption" },
			UI.Divider { appearance = "strong" },
		}
		return scroller("Style", {
			Header(
				"Style",
				"Theme token gallery: the public theme tags, the live palette, type roles and the control ladder."
			),
			caption(function(use: Use)
				return `Theme: {use(ctx.themeName)} / {use(ctx.themeMode)}`
			end),
			section("SurfacesSection", "Surface tags", { UI.HStack(surfaces) }),
			section("PaletteSection", "Palette", { UI.HStack(swatches) }),
			section("ControlStatesSection", "Control states", {
				caption("Derived: the hover and pressed plates that define makes from this palette's control alone."),
				UI.HStack(states),
			}),
			section("TypeSection", "Type roles", { UI.VStack(ramp) }),
			section("DividerSection", "Dividers", { dividers }),
			section("LadderSection", "Control ladder × appearance", { UI.HStack(ladder) }),
		})
	end

	local function themeOptions(): { { value: string, label: string } }
		local out: { { value: string, label: string } } = {}
		local names: { string } = {}
		for name in ctx.packages do
			table.insert(names, name)
		end
		table.sort(names, function(a: string, b: string)
			return if a == "foundation" then true elseif b == "foundation" then false else a < b
		end)
		for _, name in names do
			local package = ctx.packages[name]
			for _, palette in package.style.themes do
				table.insert(out, {
					value = `{name}/{palette.name}`,
					label = if name == "foundation"
						then palette.name
						else `{package.identity and package.identity.displayName or name} · {palette.name}`,
				})
			end
		end
		return out
	end
	local THEMES = themeOptions()
	local themeChoice = Compose.formula(function(use: Use)
		return `{use(ctx.themeName)}/{use(ctx.themeMode)}`
	end)
	local function setTheme(value: string): Reply
		local name, palette = string.match(value, "^([^/]+)/?(.*)$")
		local package = ctx.packages[name or ""]
		if package == nil then
			return { ok = false, reason = "unknown theme" }
		end
		app.runtime:batch(function()
			ctx.themeName:set(assert(name))
			ctx.theme:set(package)
			ctx.themeMode:set(if palette ~= nil and palette ~= "" then palette else package.style.defaultTheme)
		end)
		return { ok = true, current = themeChoice:peek() }
	end

	local themeCell = Compose.cell(themeChoice:peek())
	Compose.watch(function(use: Use)
		themeCell:set(use(themeChoice))
	end)

	local function settingPicker(key: string, label: string): GuiObject
		return dropdown(
			`Setting_{key}`,
			label,
			settings.cells[key],
			titled(settings.CHOICES[key]),
			function(value: string)
				settings.set(key, value)
			end,
			nil,
			true
		)
	end

	local MOTION_OPTIONS = {
		{ value = "automatic", label = "Device" },
		{ value = "normal", label = "Game: Normal" },
		{ value = "limited", label = "Game: Limited" },
		{ value = "none", label = "Game: None" },
	}
	local function motionPicker(): GuiObject
		return dropdown("Setting_motion", "Motion", settings.cells.motion, MOTION_OPTIONS, function(value: string)
			settings.set("motion", value)
		end, nil, true)
	end

	local function SettingsPage(): GuiObject
		return scroller("Settings", {
			Header("Settings", "Theme and preview. Every setting is reused public Facet or showcase logic."),
			section("ThemeSection", "Theme", {
				dropdown("Theme", "Theme", themeCell, THEMES, function(value: string)
					setTheme(value)
				end, nil, true),
			}),
			section("PreviewSection", "Preview", {
				settingPicker("platform", "Platform"),
				settingPicker("orientation", "Orientation"),
				settingPicker("distance", "Viewing distance"),
				motionPicker(),
				settingPicker("transparency", "Preferred transparency"),
				settingPicker("hover", "Hover paint"),
				settingPicker("input", "Input"),
				settingPicker("text", "Text size"),
				UI.Toggle "Setting_buttonGuides" { label = "Button guides", value = settings.buttonGuides },
				caption(
					"A forced input or text size is a preview of Facet's decisions (the controls' environment option); real engine input still arrives and the engine still renders the device text size. For real touch and gamepad use Studio's Device Emulator and Controller Emulator."
				),
			}),
			section("SimulationSection", "Simulated or real", {
				caption(settings.lines),
				UI.Button "ResetAll" {
					label = "Reset everything to Automatic",
					onActivate = function()
						settings.reset()
					end,
				},
			}),
			section("BuildSection", "Build", {
				caption(`Facet {Facet.VERSION} · {tostring(workspace:GetAttribute("Facet_Build"))}`),
			}),
		})
	end

	return {
		examples = examples,
		Page = Page,
		StylePage = StylePage,
		themeChoice = themeChoice,
		setTheme = setTheme,
		SettingsPage = SettingsPage,
	}
end
