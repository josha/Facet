--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type StackProps = T.StackProps
type DisclosureLabProps = T.DisclosureGroupSpec & {
	singleOpen: boolean?,
	label: string,
	expanded: T.BooleanCell?,
	onToggle: ((boolean) -> ())?,
}
type CardLabProps = T.CardSpec & {
	row: boolean?,
	title: string,
	onActivate: ((...unknown) -> ())?,
	primaryAction: { label: string, onActivate: (...unknown) -> () }?,
}

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local UDim2 = helpers.native.UDim2
	local Vector3 = helpers.native.Vector3
	local CFrame = helpers.native.CFrame
	local NONE = helpers.NONE
	local ART = helpers.ART
	local LONG = helpers.LONG
	local axis = helpers.axis
	local state = helpers.state
	local liveState = helpers.liveState
	local cellState = helpers.cellState
	local logState = helpers.logState
	local changeState = helpers.changeState
	local wrapText = helpers.wrapText
	local menuItems = helpers.menuItems
	local DISABLED = helpers.DISABLED
	local nativeGlyph = helpers.nativeGlyph
	local pages: { [string]: PageDefinition } = {
		DisclosureGroup = {
			family = "navigation",
			cellWidth = 280,
			alias = "Accordion (Item · Root) · Outline row",
			purpose = "Shows and hides a section of content under a labelled header.",
			alternatives = "CollapsibleView for a single expandable panel with its own chrome.",
			scenarios = { "containers", "collapsible_view" },
			snippet = 'UI.DisclosureGroup { label = "Race rules", expanded = open, outsideDismiss = true, content = body }',
			base = function(c)
				return {
					label = "Race rules",
					expanded = c.cell("expanded", true),
					content = function(): Instance
						local t1: T.ToggleCellProps =
							{ label = "Collisions", value = c.cell("collisions", true), Size = UDim2.fromScale(1, 0) }
						local t2: T.ToggleCellProps =
							{ label = "Catch-up boost", value = c.cell("boost", false), Size = UDim2.fromScale(1, 0) }
						local body: StackProps = {
							width = "fill",
							gap = "xs",
							c.UI.Toggle(t1),
							c.UI.Toggle(t2),
							wrapText(
								c.UI,
								"Laps and items follow the track's defaults unless a host changes them.",
								"secondary"
							),
						}
						return c.UI.VStack(body)
					end,
					Size = UDim2.fromScale(1, 0),
				}
			end,
			axes = {
				axis("appearance", { "plain", "contained", "divided", "outline" }),
				axis("chevronPosition", { "leading", "trailing" }),
			},
			states = {
				DISABLED,
				cellState("collapsed", "expanded", "shut", false),
				state("description", { description = "Three settings" }),
				state("icon", { icon = "settings" }),
				state("outline row type + indent", { textSize = "label", indent = "m" }),
				logState("toggle reported", { "onToggle" }),
				state("single-open group", { singleOpen = true }, false),
			},
			make = function(UI: FacetControls, p: DisclosureLabProps, c: Context): Instance
				if not p.singleOpen then
					return UI.DisclosureGroup(p)
				end
				p.singleOpen = nil
				local sections, cells = { "Rules", "Rewards", "Credits" }, {}
				for _, name in sections do
					cells[name] = c.cell(`open{name}`, name == "Rules")
				end
				local list: StackProps = { width = "fill", gap = "xs" }
				for _, name in sections do
					local spec = table.clone(p)
					spec.label, spec.expanded = name, cells[name]
					spec.onToggle = function(open)
						if open then
							c.app.runtime:batch(function()
								for other, cell in cells do
									if other ~= name then
										cell:set(false)
									end
								end
							end)
						end
					end
					table.insert(list, UI.DisclosureGroup(spec))
				end
				return UI.VStack(list)
			end,
		},
		CollapsibleView = {
			family = "navigation",
			alias = "(Facet) collapsible panel",
			purpose = "A button that expands into a larger presented panel, restoring focus when it collapses.",
			alternatives = "DisclosureGroup inside lists.",
			scenarios = { "collapsible_view" },
			snippet = 'UI.CollapsibleView { label = "Filters", expanded = open, content = body }',
			base = function(c)
				return {
					label = "Filters",
					expanded = c.cell("expanded", false),
					content = function(): Instance
						return c.UI.VStack {
							gap = "s",
							padding = "m",
							c.UI.Text { text = "Panel content" },
							c.UI.Button "Apply" { label = "Apply" },
						}
					end,
				}
			end,
			axes = { axis("appearance", { "standard", "emphasis", "soft", "utility" }) },
			states = {
				liveState("native glyph", nativeGlyph),
				DISABLED,
				state("icon", { icon = "settings" }),
				state("dismiss button", { dismissButton = true }),
				state("outside dismissal disabled", { outsideDismiss = false }),
				state("selected", { selected = true }),
				state("initial focus: Apply", { initialFocus = "Apply" }),
				logState("activation reported", { "onActivate" }),
			},
		},
		Card = {
			family = "collections",
			cellWidth = 240,
			alias = "(Facet) media card with action reveal",
			purpose = "Artwork, title and caption with a primary action and a More menu revealed on hover/focus.",
			alternatives = "Image Button for a single action.",
			scenarios = { "cards", "card_rail" },
			snippet = 'UI.Card { image = art, title = "Coast", primaryAction = { label = "Play", onActivate = play } }',
			base = function(c)
				return {
					image = ART,
					title = "Coastal Circuit",
					caption = "12 playing",
					onActivate = c.log("onActivate"),
					primaryAction = { label = "Play", icon = "flag", onActivate = c.log("play") },
					menu = { items = menuItems(c), label = "More" },
					Size = UDim2.fromScale(1, 0),
				}
			end,
			axes = { axis("reveal", { "automatic", "always" }), axis("ringTarget", { "card", "media" }) },
			states = {
				DISABLED,
				state("long title", { title = LONG }),
				state("square artwork", { imageAspectRatio = 1 }),
				state("fit framing", { imageFraming = "fit" }),
				state("informational (no body action)", { onActivate = NONE }),
				state("no actions (ends at the body)", { primaryAction = NONE, menu = NONE }),
				state("badges", {
					badges = {
						leading = { label = "Rare", status = "accent" },
						trailing = { label = "Owned", status = "success", icon = "checkmark" },
					},
				}),
				liveState("3D artwork", function(c: Context)
					return {
						artwork = function()
							return c.UI.Stage { camera = CFrame.lookAt(Vector3.new(4, 3, 6), Vector3.zero) }
						end,
					}
				end),
				state("controls table", { controls = {} }),
				state("row layout", { layout = "row", menu = NONE }, nil, 420),
				state(
					"row layout, action beside the title",
					{ layout = "row", reveal = "always", menu = NONE, onActivate = NONE },
					false,
					420
				),
				state(
					"row layout, glyph for the picture",
					{ image = NONE, glyph = "star", layout = "row", menu = NONE },
					nil,
					420
				),
				state("row of cards", { row = true }, false, 740),
			},
			demonstrates = { "browseTarget" },
			make = function(UI: FacetControls, p: CardLabProps, c: Context): Instance
				if not p.row then
					return UI.Card(p)
				end
				p.row = nil
				local cards: T.GridProps = {
					gap = "m",
					columns = c.Facet.adaptive.columnsFor(720, 200, 16),
					cellHeight = 240,
					Size = UDim2.fromOffset(720, 0),
				}
				for i, name in { "Coastal Circuit", "Canyon Run", "City Loop" } do
					local spec = table.clone(p)
					spec.title, spec.onActivate = name, c.log(`open {i}`)
					spec.primaryAction = { label = "Play", onActivate = c.log(`play {i}`) }
					table.insert(cards, UI.Card(spec))
				end
				return UI.Grid(cards)
			end,
		},
		CellEditor = {
			family = "collections",
			cellWidth = 280,
			cellHeight = 90,
			purpose = "A row label that becomes a text field while renaming, with durable drafts and commit validation.",
			alternatives = "TextInput for immediate text changes.",
			scenarios = { "table_virtualized" },
			snippet = 'UI.CellEditor { editor = "text", value = name, draft = draft, onChange = save }',
			base = function(c)
				local value = c.cell("value", "Coast")
				return {
					editor = "text",
					label = "File name",
					value = value,
					draft = c.cell("draft", nil),
					onChange = function(v)
						value:set(v)
					end,
					Size = UDim2.fromScale(1, 1),
				}
			end,
			states = {
				DISABLED,
				state("pending", { busy = true }),
				state("custom edit action", { editLabel = "Edit title" }),
				cellState("renaming", "editing", "cellEditing", true),
				state("validation", {
					validate = function(v)
						return if v == "" then "Enter a name." else nil
					end,
				}),
				changeState(
					"number",
					"onChange",
					"number",
					10,
					"value",
					{ editor = "number", min = 0, max = 100, step = 1 }
				),
				changeState("menu", "onChange", "menu", "Blue", "value", {
					editor = "menu",
					draft = NONE,
					options = { { value = "Blue", label = "Blue" }, { value = "Coral", label = "Coral" } },
				}),
				changeState("toggle", "onChange", "flag", true, "value", { editor = "toggle", draft = NONE }),
			},
		},
	}
	return pages
end
