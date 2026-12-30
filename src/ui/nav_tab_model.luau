--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local adaptive = require("./adaptive")
local NavigationProps = require("./navigation_props")
local transition = require("./transition")
local motion = require("./motion")

local COMPACT_HEIGHT = 480
local statuses: { [string]: boolean } = {
	neutral = true,
	info = true,
	success = true,
	warning = true,
	error = true,
	accent = true,
	voice = true,
	contrast = true,
}
local forms: { [string]: boolean } = { dot = true, ring = true, square = true, dash = true }

local function check(ctx: Types.Context, spec: NavigationProps.TabViewSpec): { [string]: string }
	local read = ctx.read
	local readTabs = read<<{ Nav.Tab }>>
	for _, tab in readTabs(spec.tabs) do
		local indicator = tab.indicator
		if indicator ~= nil then
			assert(
				type(indicator) == "table",
				"Facet UI.TabView: tab.indicator must be a StatusIndicator spec table { form?, status?, count?, max? }"
			)
			assert(
				indicator.status == nil or statuses[indicator.status],
				"Facet UI.TabView: tab.indicator.status must be neutral, info, success, warning, error or accent"
			)
			assert(
				indicator.form == nil or forms[indicator.form],
				"Facet UI.TabView: tab.indicator.form must be dot, ring, square or dash"
			)
		end
	end
	assert(
		spec.labelPlacement == nil
			or table.find(
				{ "besideIcon", "belowIcon" },
				read<<"besideIcon" | "belowIcon">>(assert(spec.labelPlacement))
			),
		"Invalid TabView.labelPlacement"
	)
	assert(
		spec.style == nil or table.find({ "automatic", "sidebarAdaptable", "collapsible" }, spec.style),
		"Invalid TabView.style"
	)
	local sectionLabels: { [string]: string } = {}
	local sections: { { id: string, label: string } } = spec.sections or {}
	for _, section in sections do
		assert(
			type(section.id) == "string" and type(section.label) == "string" and sectionLabels[section.id] == nil,
			"TabView sections require unique ids and labels"
		)
		sectionLabels[section.id] = section.label
	end
	return sectionLabels
end

local function tabs(
	ctx: Types.Context,
	spec: NavigationProps.TabViewSpec,
	sectionLabels: { [string]: string }
): (ComposeTypes.Value<{ [string]: Nav.Tab }>, ComposeTypes.Value<{ Nav.Tab }>)
	local Compose, read = ctx.Compose, ctx.read
	local readTabs = read<<{ Nav.Tab }>>
	local tabMap = Compose.formula(function(use: ComposeTypes.Use)
		local result: { [string]: Nav.Tab } = {}
		for _, tab in readTabs(spec.tabs, use) do
			assert(type(tab.id) == "string" and result[tab.id] == nil, "TabView tabs require unique string ids")
			assert(
				tab.section == nil or sectionLabels[tab.section] ~= nil,
				"TabView tab.section must name a declared section"
			)
			result[tab.id] = tab
		end
		return result
	end)
	local visibleTabs = Compose.formula(function(use: ComposeTypes.Use)
		local customized = read<<{ order: { string }?, hidden: { string }? }?>>(spec.customization, use)
		local byId = use(tabMap)
		if not customized then
			return readTabs(spec.tabs, use)
		end
		local ordered: { Nav.Tab } = {}
		local added: { [string]: boolean } = {}
		local hidden: { [string]: boolean } = {}
		local hiddenIds: { string } = customized.hidden or {}
		local orderedIds: { string } = customized.order or {}
		for _, id in hiddenIds do
			hidden[id] = true
		end
		for _, id in orderedIds do
			local tab = byId[id]
			if tab and not added[id] and (not hidden[id] or tab.required) then
				table.insert(ordered, tab)
				added[id] = true
			end
		end
		for _, tab in readTabs(spec.tabs, use) do
			if not added[tab.id] and (not hidden[tab.id] or tab.required) then
				table.insert(ordered, tab)
			end
		end
		assert(#ordered > 0, "TabView customization must leave a visible tab")
		return ordered
	end)
	return tabMap, visibleTabs
end

local function place(
	ctx: Types.Context,
	spec: NavigationProps.TabViewSpec,
	nested: ComposeTypes.ReadOnlyValue<boolean>,
	dimensions: ComposeTypes.ReadOnlyValue<Vector2>,
	input: UserInputService?,
	tenFoot: (ComposeTypes.Use?) -> boolean,
	tabLevel: (ComposeTypes.Use?) -> motion.Level
): (ComposeTypes.Value<string>, ComposeTypes.ReadOnlyValue<boolean>, ComposeTypes.ReadOnlyValue<
	number
>, ComposeTypes.ReadOnlyValue<boolean>)
	local Compose, read = ctx.Compose, ctx.read
	local E = ctx.types.Enum
	local readTabs = read<<{ Nav.Tab }>>
	local readPlacement = read<<Nav.Placement?>>
	local primaryInput: ComposeTypes.ReadOnlyValue<Enum.PreferredInput?> = if input
		then ctx.observe.PreferredInput(input)
		else Compose.cell<<Enum.PreferredInput?>>(nil)
	local displaySize = if ctx.config.guiService then ctx.observe.ViewportDisplaySize(ctx.config.guiService) else nil
	local function resolvePlacement(use: ComposeTypes.Use): Nav.Placement
		if spec.style == "collapsible" then
			return "topBar"
		end
		local explicit = readPlacement(spec.placement, use)
		if explicit and explicit ~= "automatic" then
			return explicit
		end
		local distant = tenFoot(use)
		if spec.style == "sidebarAdaptable" and distant and read(spec.sidebarExpanded, use) == true then
			return "sidebar"
		end
		if use(nested) then
			return "topBar"
		end
		local size, preferred = use(dimensions), use(primaryInput)
		local display = if displaySize then use(displaySize) else nil
		local home: Nav.Placement = adaptive.navPlacement({
			sizeClass = adaptive.sizeClass(size.X),
			heightClass = adaptive.heightClass(size.Y),
			primary = if preferred == E.PreferredInput.Gamepad
				then "gamepad"
				elseif preferred == E.PreferredInput.Touch then "touch"
				else "pointer",
			displaySize = if typeof(display) == "EnumItem" then display.Name else nil,
			tenFoot = distant,
		})
		if home == "bottomBar" and #readTabs(spec.tabs, use) > 5 then
			return "topBar"
		end
		if spec.style == "sidebarAdaptable" and not distant and (home == "sidebar" or home == "topBar") then
			local choice = read<<("automatic" | "topBar" | "sidebar")?>>(spec.sidebarPreference, use)
			if choice and choice ~= "automatic" then
				return choice
			end
		end
		return home
	end
	local requested: ComposeTypes.ReadOnlyValue<string> = Compose.formula(resolvePlacement)
	local placement = Compose.cell(requested:peek())
	local stowed = Compose.cell(requested:peek() == "none")
	local stow = transition.paced(
		ctx,
		function(use: ComposeTypes.Use): number
			return if use(stowed) then 1 else 0
		end,
		Compose.formula(function(use: ComposeTypes.Use): boolean
			return tabLevel(use) ~= "normal"
		end),
		function(use: ComposeTypes.Use?): number
			return ctx.metric("motion.durations.tabChrome", use)
		end,
		ctx.motionEase("fade"),
		true
	)
	Compose.watch(function(use: ComposeTypes.Use)
		local wanted = use(requested)
		stowed:set(wanted == "none")
		if wanted ~= "none" or use(stow) >= 1 then
			placement:set(wanted)
		end
	end)
	local collapsed = Compose.formula(function(use: ComposeTypes.Use): boolean
		if spec.style == "collapsible" then
			return true
		end
		if not use(nested) or (spec.style ~= nil and spec.style ~= "automatic") then
			return false
		end
		local explicit = readPlacement(spec.placement, use)
		if explicit and explicit ~= "automatic" then
			return false
		end
		local size = use(dimensions)
		return size.Y > 0 and size.Y < COMPACT_HEIGHT
	end)
	return placement, stowed, stow, collapsed
end

return { check = check, tabs = tabs, place = place }
