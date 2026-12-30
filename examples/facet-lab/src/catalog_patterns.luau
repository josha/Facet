--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type Use = T.Use
type ReadOnlyValue<T> = T.ReadOnlyValue<T>
type StackProps = T.StackProps
type ControlStateProps = { controlSize: T.ControlSize?, enabled: boolean? }
type FieldGroupProps = {
	layout: ("column" | "wrap")?,
	controlSize: T.ControlSize?,
	indicatorPosition: ("leading" | "trailing")?,
	hints: boolean?,
	enabled: boolean?,
}
type Row = { id: string, name: string, laps: number }

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local UDim2 = helpers.native.UDim2
	local ROWS = helpers.ROWS
	local EMPTY = helpers.EMPTY
	local axis = helpers.axis
	local state = helpers.state
	local wrapText = helpers.wrapText
	local fieldGroup = helpers.fieldGroup
	local SIZES = helpers.SIZES
	local CORNERS = helpers.CORNERS
	local FIELD_APPEARANCE = helpers.FIELD_APPEARANCE
	local DISABLED = helpers.DISABLED
	local pages: { [string]: PageDefinition } = {
		Motion = {
			facet = true,
			family = "facet",
			alias = "Motion (runtime.tween · runtime.spring)",
			purpose = "Compose motion on any bound property: a tween with easing or a spring; reduced motion is an option.",
			alternatives = "The controls' own motion needs nothing.",
			scenarios = { "component_motion", "with_animation", "time_curves" },
			snippet = "Size = runtime.spring(function(use: Use) return use(open) and 1 or 0 end, { period = 0.3 })",
			surface = "app.runtime.tween / app.runtime.spring",
			base = EMPTY,
			axes = { axis("kind", { "tween", "spring" }), axis("reducedMotion", { false, true }) },
			states = {},
			make = function(UI: FacetControls, p: Properties, c: Context): Instance
				local runtime, at, reduced =
					c.app.runtime, c.Compose.cell(false), c.Compose.cell(p.reducedMotion == true)
				local function body(use: Use): number
					return if use(at) then 1 else 0
				end
				local motion: ReadOnlyValue<number> = if p.kind == "spring"
					then runtime.spring(body, { period = 0.4, damping = 0.6, reducedMotion = reduced })
					else runtime.tween(
						body,
						{ seconds = 0.4, ease = c.Compose.easing.outQuad, reducedMotion = reduced }
					)
				local track = UI.ZStack {
					width = 300,
					height = 40,
					UI.Badge {
						label = "●",
						appearance = "status",
						status = "accent",
						Position = function(use: Use)
							return UDim2.new(use(motion) * 0.8, 0, 0, 0)
						end,
					},
				}
				track:AddTag("facet-track")
				return UI.VStack {
					gap = "s",
					UI.Button {
						label = "Move",
						onActivate = function()
							at:set(not at:peek())
						end,
					},
					track,
				}
			end,
		},
		adaptive = {
			facet = true,
			family = "facet",
			cellWidth = 360,
			alias = "Facet.adaptive (pure decisions)",
			purpose = "Size class, height class, orientation, axis and column decisions from numbers, never a device name.",
			alternatives = "UI.environment for the live facts these decide from.",
			surface = "Facet.adaptive",
			snippet = "Facet.adaptive.sizeClass(width) · axisFor(width) · columnsFor(available, 200, 16)",
			base = EMPTY,
			axes = { axis("width", { 360, 700, 1200 }) },
			states = {},
			make = function(UI: FacetControls, p: { width: number? }, c: Context): Instance
				local a, w = c.Facet.adaptive, p.width or 360
				return wrapText(
					UI,
					`sizeClass({w}) = {a.sizeClass(w)} · heightClass({w}) = {a.heightClass(w)} · orientationFor({w}, 600) = {a.orientationFor(
						w,
						600
					)} · axisFor = {a.axisFor(w)} · columnsFor(…, 200, 16) = {a.columnsFor(w, 200, 16)} · atLeast regular = {tostring(
						a.sizeClassAtLeast(a.sizeClass(w), "regular")
					)} · breakpoints {a.BREAKPOINTS.regular}/{a.BREAKPOINTS.wide}`
				)
			end,
		},
		civilDate = {
			facet = true,
			family = "facet",
			cellWidth = 360,
			alias = "Facet.civilDate (calendar arithmetic)",
			purpose = "Civil dates with no time zone: arithmetic, words (format/parse in a locale) and fixed-offset instants.",
			alternatives = "DateTimePicker for the player's choice.",
			surface = "Facet.civilDate",
			snippet = "civil.format(civil.addDays({ year = 2026, month = 2, day = 27 }, 3))",
			base = EMPTY,
			axes = { axis("order", { "mdy", "dmy", "ymd" }) },
			states = {},
			make = function(UI: FacetControls, p: { order: ("mdy" | "dmy" | "ymd")? }, c: Context): Instance
				local civil, d: T.CivilDate = c.Facet.civilDate, { year = 2026, month = 2, day = 27 }
				local locale: T.CivilLocale = { order = p.order or "mdy", separator = "/" }
				local parsed, why = civil.parse("02/30/2026")
				return wrapText(
					UI,
					table.concat({
						`format(+3 days) = {civil.format(civil.addDays(d, 3), locale)}`,
						`addMonths(Jan 31, 1) = {civil.format(
							civil.addMonths({ year = 2026, month = 1, day = 31 }, 1),
							locale
						)}`,
						`weekday = {civil.weekday(d)} · isLeap(2028) = {tostring(civil.isLeap(2028))} · daysIn(Feb) = {civil.daysIn(
							2026,
							2
						)}`,
						`parse("02/30/2026") = {tostring(parsed)} ({tostring(why)})`,
						`formatTime 14:05 (12h) = {civil.formatTime(
							{ year = 2026, month = 1, day = 1, hour = 14, minute = 5 },
							12
						)}`,
					}, "\n")
				)
			end,
		},
		ButtonGroup = {
			recipe = true,
			family = "actions",
			alias = "ButtonGroup",
			purpose = "Two or three related actions in one row or column.",
			alternatives = "Dialog/Sheet `actions` inside an overlay; a Menu for many actions.",
			snippet = 'UI.HStack { gap = "s", UI.Button { label = "Cancel" }, UI.Button { label = "Save", appearance = "emphasis" } }',
			base = EMPTY,
			axes = { axis("axis", { "x", "y" }), axis("sizing", { "fit", "fill" }), axis("count", { 2, 3 }) },
			states = {},
			make = function(
				UI: FacetControls,
				p: { sizing: string?, axis: string?, count: number? },
				c: Context
			): Instance
				local grow = p.sizing == "fill"
				local function button(spec: T.ButtonProps)
					if grow then
						table.insert(spec, UI.fill())
					end
					return UI.Button(spec)
				end
				local group: StackProps = {
					gap = "s",
					width = if grow then 320 else "hug",
					align = if grow and p.axis == "y" then "stretch" else nil,
					button({ label = "Cancel", onActivate = c.log("cancel") }),
					button({ label = "Save", appearance = "emphasis", onActivate = c.log("save") }),
				}
				if p.count == 3 then
					table.insert(
						group,
						button({
							label = "Delete",
							role = "destructive",
							appearance = "utility",
							onActivate = c.log("delete"),
						})
					)
				end
				return if p.axis == "y" then UI.VStack(group) else UI.HStack(group)
			end,
		},
		CheckboxGroup = {
			recipe = true,
			family = "selection",
			alias = "CheckboxGroup",
			purpose = "A legend over independent checkboxes sharing one rung and side.",
			alternatives = "Picker radioGroup when exactly one may be chosen.",
			snippet = 'UI.VStack { UI.Text { text = "Show" }, UI.Toggle { presentation = "checkbox", … }, … }',
			base = EMPTY,
			axes = { SIZES, axis("indicatorPosition", { "leading", "trailing" }), axis("layout", { "column", "wrap" }) },
			states = { DISABLED, state("hints", { hints = true }) },
			make = function(UI: FacetControls, p: FieldGroupProps, c: Context): Instance
				return fieldGroup(UI, p, c, "checkbox")
			end,
		},
		ToggleGroup = {
			recipe = true,
			family = "selection",
			alias = "ToggleGroup",
			purpose = "A legend over switches sharing one rung and side.",
			alternatives = "CheckboxGroup for choices applied later.",
			snippet = 'UI.VStack { UI.Text { text = "Audio" }, UI.Toggle { label = "Music", value = music }, … }',
			base = EMPTY,
			axes = { SIZES, axis("indicatorPosition", { "leading", "trailing" }), axis("layout", { "column", "wrap" }) },
			states = { DISABLED, state("hints", { hints = true }) },
			make = function(UI: FacetControls, p: FieldGroupProps, c: Context): Instance
				return fieldGroup(UI, p, c, "switch")
			end,
		},
		ChipGroup = {
			recipe = true,
			family = "selection",
			alias = "ChipGroup",
			purpose = "Filter chips in a wrapping block or one scrolling rail.",
			alternatives = "Picker segmented for one exclusive choice.",
			snippet = 'UI.HStack { wrap = true, gap = "s", UI.Chip { label = "Rain", selected = rain }, … }',
			base = EMPTY,
			axes = { axis("layout", { "wrap", "scroll" }), SIZES },
			states = { DISABLED },
			make = function(UI: FacetControls, p: ControlStateProps & { layout: string? }, c: Context): Instance
				local chips: { GuiObject } = {}
				for _, tag in { "Rain", "Night", "Mirror", "Reverse", "Traffic", "Fog" } do
					local spec: T.ChipCellProps = {
						label = tag,
						selected = c.cell(`chip{tag}`, tag == "Night"),
						controlSize = p.controlSize,
						enabled = p.enabled,
					}
					table.insert(chips, UI.Chip(spec))
				end
				if p.layout == "scroll" then
					return UI.ScrollView { axis = "x", gap = "s", width = 240, height = 56, table.unpack(chips) }
				end
				return UI.HStack { wrap = true, gap = "s", width = 240, table.unpack(chips) }
			end,
		},
		HeaderBarActions = {
			recipe = true,
			family = "navigation",
			title = "HeaderBar.Actions",
			cellWidth = 360,
			alias = "HeaderBar.Actions",
			purpose = "A header's trailing row of icon actions: an HStack of icon Buttons in NavBar `trailing`.",
			alternatives = "A More Menu when there are more than three actions.",
			snippet = 'UI.NavBar { title = "Garage", trailing = UI.HStack { UI.Button { label = "Edit", icon = "edit", shape = "circle" }, … } }',
			base = EMPTY,
			axes = { axis("count", { 1, 2, 3 }) },
			states = {},
			make = function(UI: FacetControls, p: { count: number? }, c: Context): Instance
				local row: StackProps = { gap = "xs" }
				for i, icon in { "settings", "edit", "flag" } do
					if i <= (p.count or 1) then
						table.insert(
							row,
							UI.Button {
								label = icon,
								icon = icon,
								shape = "circle",
								appearance = "utility",
								onActivate = c.log(`action {icon}`),
							}
						)
					end
				end
				return UI.NavBar {
					title = "Garage",
					trailing = UI.HStack(row),
					Size = UDim2.fromScale(1, 0),
				}
			end,
		},
		Empty = {
			recipe = true,
			family = "status",
			cellWidth = 280,
			alias = "Empty state",
			purpose = "A region placeholder: icon, title, message and one next action.",
			alternatives = "Skeleton while loading; Notice for a transient condition.",
			snippet = 'UI.VStack { align = "center", UI.Label { icon = "flag", … }, UI.Text { … }, UI.Button { appearance = "soft" } }',
			base = EMPTY,
			axes = { axis("kind", { "empty", "no results", "failed" }) },
			states = {},
			make = function(UI: FacetControls, p: Properties, c: Context): Instance
				local copy = ({
					empty = { "flag", "No tracks yet", "Create one to race it with friends.", "Create" },
					["no results"] = { "menu", "No matches", "Nothing matches your filters.", "Clear search" },
					failed = { "status.warning", "Couldn't load", "Check your connection and try again.", "Retry" },
				})[p.kind or "empty"]
				return UI.VStack {
					width = "fill",
					align = "center",
					gap = "s",
					padding = "m",
					UI.Label { title = copy[2], icon = copy[1], presentation = "iconOnly", iconSize = 32 },
					UI.Text { text = copy[2], textRole = "strong", textAlign = "center" },
					wrapText(UI, copy[3], "secondary", nil, "center"),
					UI.Button { label = copy[4], appearance = "soft", onActivate = c.log(copy[4]) },
				}
			end,
		},
		Tooltip = {
			recipe = true,
			family = "overlays",
			alias = "Tooltip",
			purpose = "Hover/focus help: `help` on a Button (title, body, shortcut, edge, align). Nothing on touch, by design.",
			alternatives = "Callout to teach a feature; Popover for interactive content.",
			snippet = 'UI.Button { label = "Plus", help = { title = "Laps", body = "Adds a lap", shortcut = { { "L" } } } }',
			base = EMPTY,
			axes = {
				axis("edge", { "bottom", "top", "leading", "trailing" }),
				axis("align", { "start", "center", "end" }),
			},
			states = { state("one sentence", { plain = true }, false) },
			make = function(
				UI: FacetControls,
				p: {
					plain: boolean?,
					edge: ("top" | "bottom" | "leading" | "trailing")?,
					align: ("start" | "center" | "end")?,
				},
				c: Context
			): Instance
				if p.plain then
					return UI.Button { label = "Plus", help = "Adds a lap", onActivate = c.log("plus") }
				end
				return UI.Button {
					label = "Plus",
					onActivate = c.log("plus"),
					help = {
						title = "Laps",
						body = "Adds a lap to the race.",
						shortcut = { { "L" } },
						edge = p.edge,
						align = p.align,
					},
				}
			end,
		},
		SearchForm = {
			recipe = true,
			family = "inputs",
			title = "Search",
			cellWidth = 280,
			alias = "SearchInput (search form)",
			purpose = 'A search field filtering a list live: `TextInput { presentation = "search" }` has the leading mark and a clear button.',
			alternatives = "ComboBox to pick one suggestion; Picker with `query` for a searchable choice.",
			scenarios = { "text_controls" },
			snippet = 'UI.TextInput { presentation = "search", value = query, onCommit = run }',
			base = EMPTY,
			axes = { FIELD_APPEARANCE, SIZES, CORNERS },
			states = { DISABLED },
			make = function(
				UI: FacetControls,
				p: ControlStateProps & { appearance: string?, corners: ("pill" | "square")? },
				c: Context
			): Instance
				local query = c.cell("query", "")
				local function matches(use: Use, row: Row): boolean
					local q = string.lower(use(query))
					return q == "" or string.find(string.lower(row.name), q, 1, true) ~= nil
				end
				local list: StackProps = { width = "fill", gap = "xs" }
				for _, row in ROWS do
					table.insert(
						list,
						UI.Text {
							text = `{row.name} · {row.laps} laps`,
							Visible = function(use: Use)
								return matches(use, row)
							end,
						}
					)
				end
				local search: T.TextInputCellProps = {
					presentation = "search",
					value = query,
					placeholder = "Search tracks",
					clearButton = true,
					onCommit = c.log("onCommit"),
					appearance = p.appearance,
					controlSize = p.controlSize,
					corners = p.corners,
					enabled = p.enabled,
					Size = UDim2.fromScale(1, 0),
				}
				local body: StackProps = {
					width = "fill",
					gap = "s",
					UI.TextInput(search),
					UI.VStack(list),
					c.Compose.show(function(use: Use)
						for _, row in ROWS do
							if matches(use, row) then
								return false
							end
						end
						return true
					end, function()
						return UI.Text { text = "No tracks match", role = "secondary" }
					end),
				}
				return UI.VStack(body)
			end,
		},
		SettingsRows = {
			recipe = true,
			family = "selection",
			title = "Settings rows",
			cellWidth = 360,
			alias = "List (settings rows)",
			purpose = "Button, Toggle and Slider rows share one leading edge: a settings list from public row options.",
			alternatives = "Table for data.",
			snippet = 'UI.Button { row = { title = "Garage", value = "12" } } · UI.Toggle { row = { … } } · UI.Slider { row = { … } }',
			base = EMPTY,
			axes = { SIZES },
			states = { DISABLED },
			make = function(UI: FacetControls, p: ControlStateProps, c: Context): Instance
				local toggle: T.ToggleCellProps = {
					label = "Music",
					row = { description = "Plays in menus", icon = "edit" },
					value = c.cell("music", true),
					enabled = p.enabled,
					controlSize = p.controlSize,
				}
				local slider: T.SliderCellProps = {
					label = "Volume",
					row = { description = "Master", icon = "flag" },
					value = c.cell("volume", 60),
					min = 0,
					max = 100,
					enabled = p.enabled,
					Size = UDim2.fromScale(1, 0),
				}
				local body: StackProps = {
					width = "fill",
					gap = 0,
					UI.Button {
						label = "Garage",
						row = { description = "12 cars", icon = "settings", value = "Open" },
						onActivate = c.log("garage"),
						enabled = p.enabled,
						controlSize = p.controlSize,
					},
					UI.Divider {},
					UI.Toggle(toggle),
					UI.Divider {},
					UI.Slider(slider),
				}
				return UI.VStack(body)
			end,
		},
	}
	return pages
end
