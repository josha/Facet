--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type Use = T.Use

export type Builder = T.Builder
export type Source = T.Source
export type Axis = T.Axis
export type State = T.State
export type Make = T.Make
export type Valid = T.Valid
local helpers = require("./catalog_helpers")({
	UDim2 = UDim2,
	Enum = Enum,
	Color3 = Color3,
	Vector2 = Vector2,
	ColorSequence = ColorSequence,
	ColorSequenceKeypoint = ColorSequenceKeypoint,
	Vector3 = Vector3,
	CFrame = CFrame,
	Instance = Instance,
	game = game,
	workspace = workspace,
	task = task,
})
local catalog = { DEFAULT = helpers.DEFAULT, NONE = helpers.NONE, FAMILIES = helpers.catalog.FAMILIES }
local NONE = helpers.NONE
local DEFAULT = helpers.DEFAULT
local ART = helpers.ART
local EMPTY = helpers.EMPTY
local axis = helpers.axis
local state = helpers.state
local liveState = helpers.liveState
local plate = helpers.plate
local stackDemo = helpers.stackDemo
local rowDropState = helpers.rowDropState
local SIZES = helpers.SIZES
local DISABLED = helpers.DISABLED
local ALIGN = helpers.ALIGN
local DISTRIBUTE = helpers.DISTRIBUTE
local GAP = helpers.GAP
local strips = helpers.strips

local PAGE_DATA: { [string]: PageDefinition } = {}
local function include(group: { [string]: PageDefinition })
	for id, page in group do
		PAGE_DATA[id] = page
	end
end
include(require("./catalog_actions")(helpers))
include(require("./catalog_inputs")(helpers))
include(require("./catalog_choices")(helpers))
include(require("./catalog_status")(helpers))
include(require("./catalog_presentation")(helpers))
include(require("./catalog_navigation")(helpers))
include(require("./catalog_cards")(helpers))
include(require("./catalog_tables")(helpers))
include(require("./catalog_interaction")(helpers))
include(require("./catalog_capabilities")(helpers))
include(require("./catalog_patterns")(helpers))

local kit: T.Kit = {
	SIZES = SIZES,
	DISABLED = DISABLED,
	ALIGN = ALIGN,
	DISTRIBUTE = DISTRIBUTE,
	GAP = GAP,
	DEFAULT = DEFAULT,
	NONE = NONE,
	ART = ART,
	EMPTY = EMPTY,
	plate = plate,
	stackDemo = stackDemo,
	strips = strips,
	state = state,
	liveState = liveState,
	axis = axis,
	Color3 = Color3,
	Enum = Enum,
	UDim2 = UDim2,
}
require("./catalog_groups")(PAGE_DATA, kit)
require("./catalog_layout")(PAGE_DATA, kit)
local outlines = require("./catalog_outline")(PAGE_DATA, kit)
PAGE_DATA.Outline = outlines.outline
local rewardPage: PageDefinition = outlines.rewardSequence

for _, name in { "VirtualList", "VirtualGrid", "Outline" } do
	table.insert(assert(PAGE_DATA[name].axes), axis("scrollReset", { "start", "once", "twice" }, false))
	table.insert(
		assert(PAGE_DATA[name].states),
		state("reserved key slot", {
			slots = if name == "Outline" then { "folder", "reserved" } else { "1", "reserved", "2" },
			slotControls = {},
		})
	)
end
for _, name in { "VirtualList", "VirtualGrid", "Table", "Outline" } do
	table.insert(
		assert(PAGE_DATA[name].states),
		liveState("drop a row onto another to copy its lap count", function(c: Context)
			local props = rowDropState(c)
			if name == "Table" then
				props.render = nil
			end
			return props
		end)
	)
end
for _, name in
	{
		"Screen",
		"Group",
		"VStack",
		"HStack",
		"ZStack",
		"ScrollView",
		"Grid",
		"AdaptiveStack",
		"ViewThatFits",
		"ErrorBoundary",
	}
do
	table.insert(
		assert(PAGE_DATA[name].states),
		state("width 480 capped at 280", { width = 480, maxWidth = 280, Size = NONE })
	)
end

PAGE_DATA.gestureArbiter = {
	host = "ScrollView",
	family = "layout",
	alias = "Shared gesture decision",
	purpose = "Keep a child drag and a parent pan from using the same contact.",
	alternatives = "ZoomView and draggable consult this policy directly.",
	snippet = "local gesture = UI.gestureArbiter(surface)",
	demonstrates = { "begin", "move", "claim", "get", "finish" },
	axes = {},
	states = {},
	make = function(UI: FacetControls, _: Properties, c: Context): Instance
		local surface = require("./container_transfer_demo")(UI, c.Host, c.Compose, c.types, { scrolled = true })
		UI.gestureArbiter(surface)
		return surface
	end,
}

PAGE_DATA.DiegeticScreen = require("./diegetic_demo")
PAGE_DATA.cameraRig = PAGE_DATA.DiegeticScreen
require("./game_hud_demo")(PAGE_DATA)
PAGE_DATA.Minimap = require("./minimap_demo").page
PAGE_DATA.ZoomView = require("./zoom_page")
PAGE_DATA.SpatialGrid = require("./spatial_grid_demo")
PAGE_DATA.CustomTransitions = require("./custom_transition_demo")
local travelPage: PageDefinition = {
	family = "layout",
	purpose = "Move one tile between clipped rows and show its destination.",
	alternatives = "Use Travel for every item slot change.",
	snippet = 'UI.Travel { destination = destination, path = "arc", content = Tile }',
	base = function(): Properties
		return { path = "arc", many = false, shuffle = false, recycle = false }
	end,
	axes = {
		axis("path", { "straight", "arc" }),
		axis("many", { false, true }),
		axis("shuffle", { false, true }),
		axis("recycle", { false, true }),
	},
	states = {
		state("recycled destinations", { recycle = true }),
		state("shuffle a row", { shuffle = true }),
		state("many items, same container", { many = true }),
		state("straight", { path = "straight" }),
		state("arc", { path = "arc" }),
	},
	make = function(UI: FacetControls, p: Properties, c: Context): Instance
		if p.recycle then
			return require("./travel_recycle_demo")(UI, c.Host, c.Compose)
		end
		local demo = require("./zoom_travel_demo")
		if p.shuffle then
			return demo.shuffle(UI, c.Host, c.Compose)
		elseif p.many then
			return demo.many(UI, c.Host, c.Compose)
		end
		return demo.travel(UI, c.Host, c.Compose, if p.path == "straight" then "straight" else "arc")
	end,
}
PAGE_DATA.Travel = travelPage
PAGE_DATA.RewardSequence = rewardPage
PAGE_DATA.sequence = rewardPage
PAGE_DATA.shake = require("./shake_demo")
local motionPages = require("./motion_pages")
PAGE_DATA.countUp, PAGE_DATA.follow, PAGE_DATA.toward = motionPages.countUp, motionPages.follow, motionPages.toward
PAGE_DATA.Flash = {
	family = "media",
	purpose = "Pulse or sweep over a GUI target.",
	alternatives = "Use a game-owned state for a lasting highlight.",
	snippet = "UI.Flash { target = slot, progress = progress }",
	axes = {},
	states = {},
	make = rewardPage.make,
}
PAGE_DATA.format = {
	facet = true,
	family = "media",
	purpose = "Read currency and XP totals in a HUD counter strip.",
	surface = "Facet.format",
	alternatives = "Use grouped for an exact wallet total.",
	snippet = "UI.Text { text = Facet.format.compact(93210) }",
	axes = {},
	states = {},
	make = function(_UI: FacetControls, _p: Properties, c: Context): Instance
		return require("./hud_demo").counters(c)
	end,
}
PAGE_DATA.Timer = {
	family = "media",
	purpose = "Track a round deadline and show its completion.",
	alternatives = "Use Facet.format.duration for a fixed duration.",
	snippet = "UI.Timer { deadline = roundDeadline, now = os.clock }",
	demonstrates = { "deadline", "start", "now", "onComplete", "textRole", "controls" },
	axes = { axis("hours", { false, true }), axis("elapsed", { false, true }) },
	states = {},
	make = function(_UI: FacetControls, p: Properties, c: Context): Instance
		return require("./hud_demo").timer(c, p.hours == true, p.elapsed == true)
	end,
}
PAGE_DATA.Stat = {
	family = "media",
	purpose = "Show a primary gameplay readout with prominent numeral hierarchy and automatic number formatting.",
	alternatives = "Use UI.Text for prose or UI.Badge for a short status pill.",
	snippet = 'UI.Stat { icon = "coin", label = "Coins", value = coins, surface = "panel" }',
	demonstrates = {
		"value",
		"label",
		"icon",
		"format",
		"decimals",
		"prefix",
		"suffix",
		"layout",
		"tier",
		"surface",
		"status",
	},
	axes = {
		axis("layout", { "stacked", "inline" }),
		axis("format", { "grouped", "compact", "integer", "duration" }),
		axis("tier", { "primary", "secondary" }),
	},
	states = {},
	make = function(_UI: FacetControls, p: Properties, c: Context): Instance
		local layout: "inline" | "stacked" = if p.layout == "inline" then "inline" else "stacked"
		local fmt: "grouped" | "compact" | "integer" | "duration" = if p.format == "compact"
			then "compact"
			elseif p.format == "integer" then "integer"
			elseif p.format == "duration" then "duration"
			else "grouped"
		local tier: ("primary" | "secondary")? = if p.tier == "primary"
			then "primary"
			elseif p.tier == "secondary" then "secondary"
			else nil
		return require("./hud_demo").stat(c, layout, fmt, tier)
	end,
}
PAGE_DATA.Typewriter = {
	family = "media",
	purpose = "Read an NPC dialogue line as it appears, or skip the reveal.",
	alternatives = "Use Text to show the full line at once.",
	snippet = "UI.Typewriter { text = dialogueLine, controls = reveal }",
	demonstrates = { "controls", "onRevealed" },
	axes = {},
	states = {},
	make = function(_UI: FacetControls, _p: Properties, c: Context): Instance
		return require("./hud_demo").dialogue(c)
	end,
}

local function kindOf(id: string, data: PageDefinition?, UI: { read [string]: unknown }): string
	if UI[id] ~= nil then
		return "control"
	end
	return if data and data.recipe then "recipe" elseif data and data.facet then "facet" else "stale"
end

export type Page = { id: string, title: string, family: string, kind: string, data: PageDefinition, helpers: { Page }? }

function catalog.build(UI: { read [string]: unknown })
	local pages: { [string]: Page }, missing: { string }, stale: { string }, ids: { string } = {}, {}, {}, {}
	for id in UI do
		table.insert(ids, id)
	end
	for id in PAGE_DATA do
		if UI[id] == nil then
			table.insert(ids, id)
		end
	end
	for _, id in ids do
		local data: PageDefinition? = PAGE_DATA[id]
		local kind = kindOf(id, data, UI)
		if kind == "stale" then
			table.insert(stale, id)
			continue
		end
		if data == nil then
			table.insert(missing, id)
			local fallback: PageDefinition = {
				family = "layout",
				purpose = "No lab data yet: a public capability the lab does not show (coverage fails).",
				axes = {},
				states = {},
			}
			data = fallback
		end
		local def = assert(data)
		pages[id] = { id = id, title = def.title or id, family = def.family, kind = kind, data = def }
	end
	for id, page in pages do
		local host = if page.data.host then pages[page.data.host] else nil
		if host then
			local helpers = host.helpers or {}
			host.helpers = helpers
			table.insert(helpers, page)
			table.sort(helpers, function(a: Page, b: Page)
				return a.id < b.id
			end)
			pages[id] = nil
		end
	end
	local families = {}
	for _, family in catalog.FAMILIES do
		local members: { Page } = {}
		for _, page in pages do
			if page.family == family.id then
				table.insert(members, page)
			end
		end
		table.sort(members, function(a, b)
			return string.lower(a.title) < string.lower(b.title)
		end)
		table.insert(families, { id = family.id, label = family.label, pages = members })
	end
	table.sort(missing)
	table.sort(stale)
	return { families = families, pages = pages, missing = missing, stale = stale }
end

catalog.PAGE_DATA = PAGE_DATA
return catalog
