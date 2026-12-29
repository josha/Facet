--!strict
local T = require("./catalog_types")
type FacetControls = T.FacetControls
type Use = T.Use
type Context = T.Context
type Properties = T.Properties
type PageDefinition = T.PageDefinition
type StackProps = T.StackProps
type ScrollViewProps = T.ScrollViewProps
type ErrorBoundaryLabProps = { fails: boolean?, width: (number | "fill" | "hug")?, maxWidth: number? }
type CompositionLabProps = T.CompositionProps & { captions: boolean?, room: (number | "fill" | "hug")? }
type RegionLabProps = {
	room: (number | "fill" | "hug")?,
	zone: T.Zone,
	rank: number,
	leading: boolean?,
	trailing: boolean?,
	mayDrop: boolean?,
	reveal: boolean?,
	label: string?,
	icon: string?,
}
return function(pages: { [string]: PageDefinition }, kit: T.Kit)
	local DEFAULT, NONE, EMPTY, state, liveState, axis =
		kit.DEFAULT, kit.NONE, kit.EMPTY, kit.state, kit.liveState, kit.axis
	local Color3, Enum, UDim2 = kit.Color3, kit.Enum, kit.UDim2
	local function wtext(UI: FacetControls, text: T.TextValue, role: ("heading" | "caption")?): GuiObject
		return UI.Text {
			text = text,
			textRole = role,
			wrap = true,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		}
	end
	local layout: { [string]: PageDefinition } = {
		Divider = {
			family = "layout",
			alias = "Divider",
			purpose = "A hairline between content groups; turns with its stack.",
			alternatives = "Spacing alone when the grouping is already clear.",
			scenarios = { "containers" },
			snippet = "UI.Divider {}",
			base = EMPTY,
			axes = {
				axis("appearance", { "standard", "strong" }),
				axis("thickness", { DEFAULT, 3, "strokes.hairline" }),
			},
			states = {
				state("vertical (in an HStack)", { vertical = true }, false),
				state("orientation vertical", { vertical = true, orientation = "vertical" }, false),
				state("orientation horizontal", { orientation = "horizontal" }, false),
				state("axis x forced", { axis = "x", Size = UDim2.fromOffset(1, 40) }),
			},
			make = function(UI: FacetControls, p: T.DividerProps & { vertical: boolean? }): Instance
				local vertical = p.vertical
				p.vertical = nil
				if vertical then
					return UI.HStack {
						height = 40,
						gap = "s",
						UI.Text { text = "Left" },
						UI.Divider(p),
						UI.Text { text = "Right" },
					}
				end
				return UI.VStack {
					width = 200,
					gap = "s",
					UI.Text { text = "Above" },
					UI.Divider(p),
					UI.Text { text = "Below" },
				}
			end,
		},
		Grid = {
			family = "layout",
			alias = "Grid (Root · Cell)",
			purpose = "A UIGridLayout of equal cells: columns, gaps, row gap, cell height or aspect ratio, alignment.",
			alternatives = "VirtualGrid for large data.",
			scenarios = { "container_grid" },
			snippet = 'UI.Grid { columns = 3, gap = "s", … }',
			base = function(c)
				local cells: Properties = { columns = 3, gap = "xs", Size = UDim2.fromOffset(300, 0) }
				for i = 1, 6 do
					cells[i] = c.UI.Button { label = `Cell {i}`, Size = UDim2.fromScale(1, 1) }
				end
				return cells
			end,
			axes = { axis("columns", { 1, 2, 3, 4 }), axis("align", { "start", "center", "end" }) },
			states = {
				state("row gap l", { rowGap = "l" }),
				state("cell height 64", { cellHeight = 64 }),
				state("square cells", { aspectRatio = 1 }),
				state("padding s", { padding = "s" }),
				state("width 200, height 160 (extents)", { Size = NONE, width = 200, height = 160 }, false),
				state("column flow", { flow = "column" }),
				state("min cell width 120 (as many columns as fit)", { columns = NONE, minCellWidth = 120 }, false),
				state(
					"fit items (clamp columns to visible item count)",
					{ columns = NONE, minCellWidth = 120, fitItems = true },
					false
				),
			},
		},
		Path = {
			family = "layout",
			alias = "Path (vector stroke) · Facet.pathShapes",
			purpose = "Strokes normalized points (a ring, an arc, a needle from Facet.pathShapes) in a theme role or tint.",
			alternatives = "ProgressView circular for a progress ring.",
			scenarios = { "progress_ring" },
			snippet = 'UI.Path { points = Facet.pathShapes.ring({ radius = 0.4 }), closed = true, thickness = 4, role = "accent" }',
			base = function(c)
				return {
					points = c.Facet.pathShapes.ring({ radius = 0.4 }),
					closed = true,
					thickness = 4,
					width = 64,
					height = 64,
				}
			end,
			axes = { axis("role", { "accent", "secondary", "content" }), axis("thickness", { 2, 4, 8 }) },
			states = {
				liveState("arc 250°", function(c: Context)
					return { points = c.Facet.pathShapes.arc(0, 250, { radius = 0.4 }), closed = false }
				end),
				liveState("needle at 45°", function(c: Context)
					return {
						points = c.Facet.pathShapes.needle(45, { innerRadius = 0.1, radius = 0.45 }),
						closed = false,
					}
				end),
				state("tint", { tint = Color3.fromRGB(63, 184, 113) }),
			},
		},
		HStack = {
			family = "layout",
			alias = "HStack (row)",
			purpose = "Lays children out in a row; gap, cross-axis align, main-axis distribution and wrapping.",
			alternatives = "VStack for a column; Grid for aligned columns.",
			scenarios = { "flow_wrap" },
			snippet = 'UI.HStack { gap = "s", align = "center", distribute = "spaceBetween", a, b, c }',
			base = function(c)
				return kit.stackDemo(c, { width = 300, height = 80 })
			end,
			axes = { kit.ALIGN, kit.DISTRIBUTE, kit.GAP },
			states = {
				state("wrap (narrow)", { wrap = true, width = 120, height = "hug" }, false),
				state("panel surface", { surface = "panel", padding = "s" }, false),
				state("pill surface", { surface = "panel", corners = "pill", padding = "s" }, false),
				state("warning status", { surface = "panel", status = "warning", padding = "s" }, false),
				state("tail at the bottom", { surface = "panel", padding = "s", tail = "bottom" }, false),
				state("accessible label", { accessibleLabel = "Three actions" }, false),
			},
			demonstrates = { "grow" },
		},
		VStack = {
			family = "layout",
			alias = "VStack (column)",
			purpose = "Lays children out in a column; gap, cross-axis align, main-axis distribution and wrapping.",
			alternatives = "HStack for a row; ScrollView when the column can outgrow its box.",
			scenarios = { "containers" },
			snippet = 'UI.VStack { gap = "s", align = "start", a, b, c }',
			base = function(c)
				return kit.stackDemo(c, { width = 160, height = 240 })
			end,
			axes = { kit.ALIGN, kit.DISTRIBUTE, kit.GAP },
			states = {
				state("wrap (short)", { wrap = true, height = 80, width = "hug" }, false),
				state("panel surface", { surface = "panel", padding = "s" }, false),
				state("pane, 6 px corners", { surface = "pane", corners = 6, padding = "s" }, false),
				state("success status", { surface = "panel", status = "success", padding = "s" }, false),
				state("height 240 held to max height 180", { maxHeight = 180 }, false),
				state("accessible label", { accessibleLabel = "Three items" }, false),
				liveState("ground behind the content", function(c: Context)
					return { ground = kit.plate(c, "facet-status-info", 10, 10) }
				end, false),
			},
		},
		Spacer = {
			family = "layout",
			alias = "Spacer",
			purpose = "Flexible space that takes a stack's leftover, never less than its minimum length.",
			alternatives = "distribute on the stack when every gap should grow alike; UI.fill() to grow a child.",
			scenarios = { "navigation_stack" },
			snippet = "UI.HStack { back, UI.Spacer {}, done }",
			base = EMPTY,
			axes = { axis("minLength", { 0, 24, "l" }), axis("room", { "hug", 360 }) },
			states = {},
			make = function(UI: FacetControls, p: T.SpacerProps & { room: (number | string)? }, c: Context): Instance
				local room = p.room
				p.room = nil
				local props: StackProps = {
					align = "center",
					width = if room == 360 then 360 else "hug",
					UI.Button { label = "Back", onActivate = c.log("back") },
					UI.Spacer(p),
					UI.Button { label = "Done", appearance = "emphasis", onActivate = c.log("done") },
				}
				return UI.HStack(props)
			end,
		},
		fill = {
			host = "HStack",
			family = "layout",
			alias = "Flex grow (UIFlexItem)",
			purpose = "Makes one child grow along its stack's main axis; a weight shares the free space.",
			alternatives = 'Spacer for empty space; width = "fill" on the cross axis.',
			snippet = 'UI.Button { label = "Grows", UI.fill() }',
			base = EMPTY,
			axes = { axis("weight", { DEFAULT, 1, 3 }) },
			states = {},
			make = function(UI: FacetControls, p: { weight: number? }): Instance
				return UI.VStack {
					gap = "s",
					UI.HStack {
						width = 360,
						gap = "s",
						UI.Button { label = "Grows", UI.fill(p.weight) },
						UI.Button { label = "Weight 1", UI.fill(1) },
						UI.Button { label = "Fixed" },
					},
					UI.HStack {
						width = 360,
						gap = "s",
						UI.VStack { surface = "panel", padding = "s", grow = 2, UI.Text { text = "grow = 2" } },
						UI.VStack { surface = "panel", padding = "s", grow = 1, UI.Text { text = "grow = 1" } },
						UI.Button { label = "Fixed" },
					},
				}
			end,
		},
		Screen = {
			family = "layout",
			alias = "Screen (a mount's root)",
			purpose = "The root of a screen: it fills its parent, stacks its children vertically and pads them "
				.. "(padding m by default). The safe area is the ScreenGui's job (ScreenInsets keeps the root out "
				.. "of the top bar and notches); a long body goes in a ScrollView that takes the remaining height.",
			alternatives = "A stack for anything that is not the root.",
			snippet = 'app.mount(function() return UI.Screen { Name = "Main", UI.Text { … }, UI.ScrollView { UI.fill(), … } } end)',
			cellWidth = 380,
			cellHeight = 320,
			base = EMPTY,
			axes = {
				axis("padding", { DEFAULT, 0, "xl" }),
				axis("align", { DEFAULT, "start", "center", "end" }),
				axis("distribute", { DEFAULT, "start", "center", "spaceBetween" }),
			},
			states = {
				state("chrome band", { chrome = "band" }),
				state("chrome edge", { chrome = "edge" }),
				state("surface (reaches the glass at safe edges)", { surface = "surface" }),
				state("gap l", { gap = "l" }),
				state("fixed 300×200 (width/height)", { width = 300, height = 200 }),
				liveState("ground behind the content", function(c: Context)
					return { ground = kit.plate(c, "facet-status-info", 10, 10) }
				end),
			},
			make = function(UI: FacetControls, p: T.ScreenProps, c: Context): Instance
				local env = UI.environment()
				local facts = c.Compose.formula(function(use: Use)
					local inset, size = use(env.safeInsets), use(env.viewportSize)
					return `Environment: {math.floor(size.X)}×{math.floor(size.Y)} {use(env.sizeClass)}, input {use(
						env.effectiveInput
					)}; safe insets top {inset.top} (the top bar) — the ScreenGui keeps the root below it`
				end)
				local rows: ScrollViewProps = { width = "fill", gap = "xs", UI.fill() }
				for i = 1, 8 do
					table.insert(rows, wtext(UI, `Body row {i} — scrolls inside the remaining height`))
				end
				table.insert(p, wtext(UI, "Screen title (first child)", "heading"))
				table.insert(p, wtext(UI, facts, "caption"))
				if p.surface then
					table.insert(p, require("./full_bleed_demo")(c))
				end
				table.insert(p, UI.ScrollView(rows))
				table.insert(p, UI.Button { label = "Continue (last child, stays pinned)", appearance = "emphasis" })
				local screen = UI.Screen(p)
				screen:AddTag("facet-panel")
				return UI.VStack {
					gap = "xs",
					width = "fill",
					wtext(
						UI,
						"The plate is the Screen's box (it fills this cell like a ScreenGui); its padding is the gap to the plate edge.",
						"caption"
					),
					UI.VStack { width = "fill", height = 260, screen },
				}
			end,
		},
		ErrorBoundary = {
			family = "layout",
			alias = "ErrorBoundary",
			purpose = "Contains a failing view: its fallback shows in its place, with retry; the rest of the screen lives.",
			alternatives = "Validate data before it reaches the view when the failure is expected.",
			snippet = "UI.ErrorBoundary { view = risky, fallback = function(err, retry) … end }",
			base = EMPTY,
			axes = {},
			states = { state("view fails", { fails = true }) },
			make = function(UI: FacetControls, p: ErrorBoundaryLabProps, c: Context): Instance
				local fail = c.Compose.cell(p.fails == true)
				return UI.ErrorBoundary {
					view = function()
						if fail:peek() then
							error("the track list could not load", 0)
						end
						return UI.Text { text = "Track list loaded" }
					end,
					fallback = function(err, retry)
						return UI.VStack {
							gap = "xs",
							UI.Text { text = `Fallback: {tostring(err)}` },
							UI.Button {
								label = "Retry (succeeds)",
								onActivate = function()
									fail:set(false)
									retry()
								end,
							},
						}
					end,
					onError = c.log("onError"),
					width = p.width or 260,
					maxWidth = p.maxWidth,
				}
			end,
			demonstrates = { "view", "fallback", "onError", "width", "height" },
		},
		AdaptiveStack = {
			family = "layout",
			fills = true,
			alias = "AdaptiveStack (row that folds to a column)",
			purpose = "A row while its children fit its width, a column when they do not; `axis` pins one. "
				.. "The playground is the preview's width: switch Platform (phone, desktop) to watch it fold live.",
			alternatives = "ViewThatFits to swap whole layouts; HStack wrap to flow onto more lines.",
			scenarios = { "hud" },
			snippet = 'UI.AdaptiveStack { gap = "s", start, garage, leaderboard }',
			cellWidth = 460,
			base = function(c)
				return {
					width = "fill",
					gap = "s",
					c.UI.Button { label = "Start race", appearance = "emphasis" },
					c.UI.Button { label = "Garage" },
					c.UI.Button { label = "Leaderboard" },
					c.UI.Button { label = "Settings" },
				}
			end,
			make = function(UI: FacetControls, p: T.AdaptiveStackProps): Instance
				if p.axis ~= "x" then
					return UI.AdaptiveStack(p)
				end
				local row = table.clone(p)
				row.width, row.height = "hug", "hug"
				local window: ScrollViewProps =
					{ axis = "x", width = p.width or "fill", height = p.height or "hug", UI.AdaptiveStack(row) }
				return UI.ScrollView(window)
			end,
			axes = {
				axis("width", { "fill", 460, 240 }),
				axis("axis", { DEFAULT, "x", "y" }),
				axis("gap", { "xs", "s", "l" }),
			},
			states = {
				state("padding s", { padding = "s" }),
				state("align center", { align = "center" }),
				state("distribute spaceBetween", { distribute = "spaceBetween" }),
				state("height 160", { height = 160 }),
				state("grows with weight 1", { grow = 1 }),
				state(
					"column, height 400 held to max height 240",
					{ axis = "y", height = 400, maxHeight = 240 },
					false
				),
			},
		},
		ViewThatFits = {
			family = "layout",
			fills = true,
			alias = "ViewThatFits (first candidate that fits)",
			purpose = "Shows the first child, richest first, that fits its width (and height when fixed); the "
				.. "last is the fallback. The playground is the preview's width: switch Platform to watch it step down.",
			alternatives = "AdaptiveStack when only the axis should change; compactLabel on one Button.",
			scenarios = { "hud" },
			snippet = "UI.ViewThatFits { fullToolbar, shortToolbar, menuButton }",
			cellWidth = 380,
			base = function(c)
				local UI = c.UI
				return {
					width = "fill",
					UI.HStack {
						gap = "s",
						UI.Button { label = "Start race", appearance = "emphasis" },
						UI.Button { label = "Garage" },
						UI.Button { label = "Leaderboard" },
						UI.Button { label = "Settings" },
					},
					UI.HStack {
						gap = "s",
						UI.Button { label = "Start", appearance = "emphasis" },
						UI.Button { label = "More" },
					},
					UI.Button { label = "Menu" },
				}
			end,
			axes = { axis("width", { "fill", 360, 200, 110 }) },
			states = {
				state("height 32 (too short for any)", { height = 32 }),
				liveState("segmented, then menu", kit.strips.fallback),
			},
		},
		Composition = {
			family = "layout",
			fills = true,
			alias = "Composition (HUD zones)",
			purpose = "A HUD with ranked regions. Narrow the plate: higher ranks give way first. "
				.. "The caption names each form; tap a short form to expand it.",
			note = "Room sets the plate width; gap and padding set spacing. Enable topbar for the real Roblox strip. "
				.. "In the captioned bottom row, captioned circles and the Race Button share one baseline. "
				.. "The leading Settings button opens a popup. Resize Studio to see strip regions land in the top zone. "
				.. "With topbar, a trailing badge keeps the padding from the screen edge.",
			alternatives = "A Screen with stacks when nothing competes for the same edge.",
			scenarios = { "hud", "radial_menu" },
			snippet = 'UI.Composition { UI.Region { zone = "topLeft", rank = 1, full, short }, … }',
			cellWidth = 380,
			cellHeight = 300,
			base = function()
				return { topbar = false, passive = false }
			end,
			axes = {
				axis("room", { "fill", 300, 200 }),
				axis("gap", { DEFAULT, "xs", "m" }),
				axis("padding", { DEFAULT, 0, "l" }),
				axis("rows", { DEFAULT, "fit" }, false),
				axis("topbar", { false, true }, false),
			},
			states = { state("captioned bottom row", { captions = true }) },
			make = function(UI: FacetControls, p: CompositionLabProps, c: Context): Instance
				local room, captions = p.room or "fill", p.captions == true
				p.room, p.captions = nil, nil
				local forms: { T.Value<number> }, names: { string } = {}, {}
				local function region(name: string, zone, rank, mayDrop, ...)
					local form = c.cell("form" .. name, 1)
					table.insert(forms, form)
					table.insert(names, name)
					return UI.Region {
						Name = name,
						zone = zone,
						rank = rank,
						mayDrop = mayDrop,
						form = form,
						expand = if name == "Round"
							then function(): Instance
								return UI.Text { text = "Round 3 · Capture the flag · 2:14 left" }
							end
							else nil,
						...,
					}
				end
				table.insert(
					p,
					region("Menu", "topLeft", 1, false, UI.Button { label = "Open menu" }, UI.Button { label = "Menu" })
				)
				table.insert(
					p,
					region(
						"Round",
						"top",
						2,
						false,
						UI.Badge { label = "Round 3 · Capture the flag" },
						UI.Badge { label = "R3" }
					)
				)
				table.insert(
					p,
					region(
						"Weapons",
						"topRight",
						3,
						true,
						UI.HStack { gap = "xs", UI.Badge { label = "Rifle 24/90" }, UI.Badge { label = "Pistol 7/21" } }
					)
				)
				table.insert(p, region("Strip", "topbar", 5, true, UI.Badge { label = "Top bar strip" }))
				for _, strip in require("./topbar_demo")(c, p.topbar == true) do
					table.insert(p, strip)
				end
				if captions then
					for _, item in require("./caption_row_demo")(UI) do
						table.insert(p, item)
					end
				else
					table.insert(
						p,
						region("Ready", "bottom", 1, false, UI.Button { label = "Ready up", appearance = "emphasis" })
					)
					table.insert(
						p,
						region("Fps", "bottomRight", 4, true, UI.Text { text = "60 FPS", textRole = "caption" })
					)
				end
				local plate = UI.VStack { width = room, height = "fill", UI.Composition(p) }
				plate:AddTag("facet-panel")
				return UI.VStack {
					width = "fill",
					height = 260,
					gap = "xs",
					wtext(UI, function(use: Use)
						local parts = {}
						for i, form in forms do
							local shown = use(form)
							table.insert(
								parts,
								`{names[i]}: {if shown == 0 then "hidden" elseif shown == 1 then "full" else "short"}`
							)
						end
						return "Showing now — " .. table.concat(parts, " · ")
					end, "caption"),
					plate,
				}
			end,
		},
		Region = {
			family = "layout",
			fills = true,
			alias = "Region (a Composition zone member)",
			purpose = "A full and short form compete with a rank 1 neighbour. Narrow the plate to change forms; "
				.. "tap a short form to expand it. Choose topbar to compare strip placements.",
			note = "Higher ranks give way first. Form is 1 for full, 2 for short, 0 for hidden. "
				.. 'A hidden mayDrop region has a "…" reveal button unless reveal is false.',
			alternatives = "A plain child of a Screen when it never competes for room.",
			scenarios = { "hud" },
			snippet = 'UI.Region { zone = "topRight", rank = 2, mayDrop = true, form = formCell, full, short }',
			cellWidth = 380,
			cellHeight = 220,
			base = function()
				return { zone = "top", rank = 2 }
			end,
			axes = {
				axis("zone", {
					"topLeft",
					"top",
					"topRight",
					"left",
					"center",
					"right",
					"bottomLeft",
					"bottom",
					"bottomRight",
					"topbar",
					"action",
				}),
				axis("rank", { 1, 2, 3 }),
				axis("room", { "fill", 200 }),
			},
			states = {
				state("mayDrop", { mayDrop = true }),
				state("noReveal", { mayDrop = true, reveal = false }),
				state("leading top bar", { zone = "topbar", leading = true }),
				state("trailing", { zone = "topbar", trailing = true }),
				state(
					"label and icon on the mark of a hidden region",
					{ mayDrop = true, label = "Map", icon = "flag", room = 120 },
					false
				),
			},
			make = function(UI: FacetControls, p: RegionLabProps, c: Context): Instance
				local form = c.cell("form", 1)
				local plate = UI.VStack {
					width = p.room or "fill",
					height = "fill",
					UI.Composition {
						topbar = p.zone == "topbar",
						UI.Region "Neighbour" {
							zone = "top",
							rank = 1,
							UI.Badge { label = "Neighbour · rank 1 · top" },
						},
						UI.Region "UnderTest" {
							zone = p.zone,
							rank = p.rank,
							leading = if p.zone == "topbar" then p.leading else nil,
							trailing = if p.zone == "topbar" then p.trailing else nil,
							mayDrop = p.mayDrop,
							reveal = p.reveal,
							label = p.label,
							icon = p.icon,
							form = form,
							expand = function(): Instance
								return UI.Text { text = "Region under test — the full form, disclosed in place" }
							end,
							UI.Badge { label = "Region under test (full form)" },
							UI.Badge { label = "Short form" },
						},
					},
				}
				plate:AddTag("facet-panel")
				return UI.VStack {
					width = "fill",
					height = 200,
					gap = "xs",
					wtext(UI, function(use: Use)
						local shown = use(form)
						return `Showing now: {if shown == 0
							then "hidden (form 0)"
							elseif shown == 1 then "full form (form 1)"
							else "short form (form 2) — tap it to expand"}`
					end, "caption"),
					plate,
				}
			end,
			demonstrates = { "form", "expand", "leading", "trailing" },
		},
	}
	for id, page in layout do
		pages[id] = page
	end
end
