--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type StackProps = T.StackProps

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local UDim2 = helpers.native.UDim2
	local NONE = helpers.NONE
	local DEFAULT = helpers.DEFAULT
	local ART = helpers.ART
	local LONG = helpers.LONG
	local axis = helpers.axis
	local state = helpers.state
	local liveState = helpers.liveState
	local cellState = helpers.cellState
	local logState = helpers.logState
	local items = helpers.items
	local SIZES = helpers.SIZES
	local DISABLED = helpers.DISABLED
	local splitBack = helpers.splitBack
	local panes = helpers.panes
	local pages: { [string]: PageDefinition } = {
		Callout = {
			family = "overlays",
			cellHeight = 220,
			matrix = false,
			alias = "EducationalTooltip · Coachmark",
			purpose = "Teaches a feature anchored to a control, with steps, media, actions and retirement rules.",
			alternatives = "help on a Button for a hover/focus tooltip; Popover for arbitrary content.",
			scenarios = { "callout" },
			snippet = 'UI.Callout { anchor = button, title = "New!", onRetire = retire }',
			base = function(c)
				return {
					title = "New: lap counter",
					content = function(): Instance
						return c.UI.Text { text = "Press Plus to add a lap." }
					end,
					onRetire = c.log("onRetire"),
				}
			end,
			make = function(UI: FacetControls, p: T.CalloutSpec & { anchor: GuiObject }, c: Context): Instance
				local anchor = UI.Button { label = "Plus", onActivate = c.log("plus") }
				p.anchor = anchor
				local body: StackProps = { gap = "xs", padding = { top = 60, bottom = 60 }, anchor, UI.Callout(p) }
				return UI.VStack(body)
			end,
			demonstrates = { "anchor" },
			axes = {
				axis("edge", { "bottom", "top", "leading", "trailing" }),
				axis("align", { "leading", "center", "trailing" }),
			},
			states = {
				state("dismiss label", { dismissLabel = "Got it!" }),
				state("priority 2", { priority = 2 }),
				logState("show / hide reported", { "onShow", "onHide" }),
				state("already seen (retired)", { seen = true }),
				state("after 2 sessions (not yet)", { sessions = 1, afterSessions = 2 }),
				state("feature used (retired)", { featureUsed = true }),
				state("steps", { steps = { index = 1, count = 3 } }),
				state("close button", { closeButton = true }),
				state("no scrim", { scrim = false }),
				state("media", { media = { image = ART, aspectRatio = 2 } }),
				liveState("two actions", function(c: Context)
					return {
						actions = items {
							{ id = "Try", label = "Try it", role = "default", onActivate = c.log("try") },
							{ id = "Later", label = "Later", onActivate = c.log("later") },
						},
					}
				end),
				state("no tail", { tail = false }),
				cellState("controlled presentation", "isPresented", "calloutShown", true),
			},
		},
		TabView = {
			family = "navigation",
			cellWidth = 280,
			cellHeight = 220,
			alias = "Tabs · SideNav",
			purpose = "Peer destinations with lazy pages; adaptive placement (sidebar, top, bottom), sections and customization.",
			alternatives = "Picker (segmented) for a value inside a page; NavigationStack for drill-down.",
			scenarios = { "containers", "all_controls" },
			snippet = 'UI.TabView { selection = tab, tabs = { { id = "a", label = "A", content = pageA } } }',
			base = function(c)
				local function page(text: string)
					return function()
						return c.UI.Text { text = text }
					end
				end
				return {
					selection = c.cell("tab", "one"),
					tabs = items {
						{ id = "one", label = "One", icon = "flag", content = page("First page") },
						{ id = "two", label = "Two", icon = "edit", badge = 3, content = page("Second page") },
						{
							id = "three",
							label = "Three",
							icon = "person",
							indicator = { status = "success" },
							content = page("Third page"),
						},
					},
					Size = UDim2.fromScale(1, 1),
				}
			end,
			axes = {
				axis("indicator", { "automatic", "underline", "pill", "none" }),
				SIZES,
				axis("placement", { "automatic", "topBar", "bottomBar", "bottomBarCompact", "sidebar" }),
			},
			states = {
				state("floating phone track and icon mark", {
					track = "floating",
					indicator = "mark",
					placement = "bottomBar",
					labelPlacement = "belowIcon",
					controlSize = "compact",
				}, false),
				state(
					"floating rail and inset selection",
					{ track = "floating", indicator = "mark", placement = "sidebar", railWidth = 120 },
					false
				),
				liveState("floating mark and bottom badge anchor", function(c: Context)
					return {
						selection = c.cell("tab", "one"),
						track = "floating",
						indicator = "mark",
						indicatorPlacement = "belowIcon",
						placement = "bottomBar",
						labelPlacement = "belowIcon",
						tabs = items {
							{
								id = "one",
								label = "Games",
								icon = "view.grid",
								badge = 3,
								badgeAnchor = "bottomTrailing",
								content = function()
									return c.UI.Text {
										text = "The badge is below the icon. The mark has its own label gap.",
										wrap = true,
									}
								end,
							},
							{
								id = "two",
								label = "Profile",
								icon = "person",
								content = function()
									return c.UI.Text { text = "Profile page" }
								end,
							},
						},
					}
				end, false),
				state("labels below icons", { labelPlacement = "belowIcon" }),
				state("labels beside icons", { labelPlacement = "besideIcon" }),
				cellState(
					"sidebar adaptable, expanded at ten feet",
					"sidebarExpanded",
					"expanded",
					true,
					{ style = "sidebarAdaptable" },
					false
				),
				DISABLED,
				state("icon only", { iconOnly = true }),
				state("text size 12", { textSize = 12 }),
				state("sidebar adaptable", { style = "sidebarAdaptable", railWidth = 120 }, false),
				state("collapsible", { style = "collapsible" }, false),
				state("retain only the top page", { retention = "top" }),
				state("no motion", { transition = false }),
				state("slow crossfade", { transition = { seconds = 0.6 } }),
				liveState("sections + customization", function(c: Context)
					return {
						style = "sidebarAdaptable",
						sidebarPreference = "sidebar",
						sections = { { id = "main", label = "Main" } },
						customization = { order = { "three", "one", "two" }, hidden = {} },
						accessories = {
							foot = function()
								return c.UI.Button { label = "Edit", appearance = "utility" }
							end,
						},
					}
				end, false),
				state("shoulders move the content", { shoulderNavigation = "content" }),
				state("no scroll/focus restore", { restoreScroll = false, restoreFocus = false }),
				logState("change reported", { "onChange" }),
			},
			valid = function(p: Properties)
				local placement = p.placement or "automatic"
				return not (
						(p.style == "sidebarAdaptable" or p.style == "collapsible") and placement ~= "automatic"
					) and not (p.sidebarPreference ~= nil and p.style ~= "sidebarAdaptable")
			end,
		},
		NavigationSplitView = {
			family = "navigation",
			cellWidth = 760,
			cellHeight = 420,
			alias = "(Facet) related panes",
			purpose = "Shows panes side by side or stacked top/bottom, with a resize divider and compact navigation.",
			alternatives = "NavigationStack for a hierarchy; TabView for peer destinations.",
			scenarios = { "collection_workbench" },
			snippet = "UI.NavigationSplitView { sidebar = files, detail = linkedFiles }",
			base = function(c)
				local p = panes(c.UI)
				return {
					preferredCompactColumn = c.cell("column", "sidebar"),
					backLabel = "Files",
					detailLabel = "Linked files",
					sidebarWidth = c.cell("width", 320),
					sidebarHeight = c.cell("height", 220),
					sidebar = p.sidebar,
					detail = p.detail,
				}
			end,
			axes = {
				axis("axis", { "x", "y" }),
				axis("resizable", { true, false }),
				axis("alwaysShowResizeHandle", { true, false }),
			},
			states = {
				liveState("compact: Files opens detail, no Show detail row", splitBack(false), nil, 380),
				liveState("compact: the detail NavBar owns Back (compactBack)", splitBack(true), nil, 380),
				liveState("compact: zoom between columns", splitBack(false, true), nil, 380),
			},
		},
		NavigationStack = {
			family = "navigation",
			cellWidth = 320,
			cellHeight = 200,
			alias = "(Facet) drill-down navigation",
			purpose = "Pushes detail screens with Back; a spring slide by default, or a crossfade.",
			alternatives = "TabView for peers.",
			scenarios = { "navigation_stack" },
			snippet = 'UI.NavigationStack { path = path, root = { title = "Garage", content = list }, destinations = { … } }',
			base = function(c)
				local path = c.cell("path", {})
				return {
					path = path,
					backLabel = "Back",
					Size = UDim2.fromScale(1, 1),
					root = {
						title = "Garage",
						content = function(): Instance
							return c.UI.Button {
								label = "Open car",
								onActivate = function()
									path:set({ { id = "car", value = "Rally 7" } })
									c.log("push car")()
								end,
							}
						end,
					},
					destinations = {
						car = {
							title = "Car",
							content = function(entry): Instance
								return c.UI.Button { label = `Drive {entry and entry.value or "?"}` }
							end,
						},
					},
				}
			end,
			axes = { axis("transition", { DEFAULT, false }, false) },
			states = {
				state("crossfade 0.3 s", { transition = { seconds = 0.3 } }),
				liveState("page owns its header", function(c: Context)
					local path = c.cell("path", {})
					return {
						chrome = "hidden",
						destinations = {
							car = {
								chrome = "hidden",
								initialFocus = "Drive",
								content = function(): Instance
									return c.UI.VStack {
										width = "fill",
										height = "fill",
										c.UI.Text { text = "My page header", textRole = "heading" },
										c.UI.Button {
											label = "Back",
											onActivate = function()
												path:set({})
											end,
										},
										c.UI.Button "Drive" { label = "Drive (initialFocus selects it)" },
										c.UI.Text {
											text = "This page uses the whole stack rectangle. Back also uses Escape, B or a right swipe from the left edge.",
											TextWrapped = true,
										},
									}
								end,
							},
						},
					}
				end, false),
			},
		},
		NavBar = {
			family = "navigation",
			cellWidth = 360,
			alias = "HeaderBar (Leading · Content · Trailing · Actions)",
			purpose = "A header row with back, title and leading/centre/trailing slots.",
			alternatives = "A plain HStack when there is no navigation.",
			scenarios = { "overlays" },
			snippet = 'UI.NavBar { title = "Garage", onBack = back, trailing = tools }',
			base = function(c)
				return {
					title = "Garage",
					onBack = c.log("onBack"),
					backLabel = "Back",
					trailing = c.UI.Button { label = "Edit", appearance = "utility", onActivate = c.log("edit") },
					Size = UDim2.fromScale(1, 0),
				}
			end,
			axes = { axis("surface", { DEFAULT, "surface", "panel", "pane" }) },
			states = {
				state("heading title size", { titleSize = "heading" }),
				state("wide gap + padding", { gap = 24, padding = 16 }),
				state("long title", { title = LONG }),
				state("no back", { onBack = NONE }),
				cellState("back from a cell", "onBack", "navBack", true),
				liveState("leading slot", function(c: Context)
					return { leading = c.UI.Label { title = "Garage", icon = "settings", presentation = "iconOnly" } }
				end),
				liveState("centre slot", function(c: Context)
					local spec: T.StringSinglePickerSpec = {
						selected = c.cell("navSeg", "a"),
						style = "segmented",
						options = { { value = "a", label = "Cars" }, { value = "b", label = "Parts" } },
					}
					return { center = c.UI.Picker(spec) }
				end),
			},
		},
		PageView = {
			family = "navigation",
			cellWidth = 360,
			cellHeight = 220,
			alias = "(Facet) paged carousel",
			purpose = "Swipeable pages with indicators, summary and previous/next controls.",
			alternatives = "Pagination for result pages.",
			scenarios = { "page_view" },
			snippet = 'UI.PageView { selection = page, pages = { { id = "a", label = "A", content = view } } }',
			base = require("./page_view_demo"),
			axes = {},
			states = {
				state(
					"rotating carousel",
					{ autoAdvanceSeconds = 20, scrollWheel = true, controls = false, summary = false }
				),
				state("no summary", { summary = false }),
				state("no controls", { controls = false }),
				state("no indicators", { indicators = false }),
				state("overlay indicators", { indicatorPlacement = "overlay", summary = false, controls = false }),
				state(
					"overlay indicators over full-bleed content",
					{ indicatorPlacement = "overlay", indicatorInset = false, summary = false, controls = false }
				),
			},
		},
		StepIndicator = {
			family = "navigation",
			cellWidth = 420,
			alias = "(Facet) workflow steps",
			purpose = "Shows progress through a multi-step workflow; steps may be navigable or in error.",
			alternatives = "Stepper is a numeric control, not this.",
			scenarios = { "steps" },
			snippet = "UI.StepIndicator { steps = steps, current = current, onSelect = select }",
			base = function(c)
				local current, logSelect = c.cell("current", "ship"), c.log("onSelect")
				return {
					steps = items {
						{ id = "cart", label = "Cart", state = "complete", navigable = true },
						{ id = "ship", label = "Shipping", description = "Address and speed", navigable = true },
						{ id = "pay", label = "Payment", state = "error", navigable = true },
						{ id = "review", label = "Review", enabled = false },
					},
					current = current,
					onSelect = function(id)
						current:set(id)
						logSelect(id)
					end,
					Size = UDim2.fromScale(1, 0),
				}
			end,
			axes = { SIZES, axis("sizing", { "fill", "hug" }) },
			states = {
				DISABLED,
				state("list label (narrow)", { listLabel = "All steps", Size = UDim2.fromOffset(200, 0) }),
				state("diagnostics table", { controls = {} }),
			},
		},
	}
	return pages
end
