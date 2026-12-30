--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local motion = require("./motion")
local NavigationProps = require("./navigation_props")
local pageLayers = require("./nav_page_layers")
local tabMetrics = require("./nav_tab_metrics")

export type Nesting = { depth: number }

return function(
	ctx: Types.Context,
	surfaces: Nav.Surfaces,
	layers: pageLayers.PageLayers,
	spec: NavigationProps.TabViewSpec,
	nesting: Nesting,
	byId: { [string]: Nav.Tab },
	tabMap: ComposeTypes.Value<{ [string]: Nav.Tab }>,
	visibleTabs: ComposeTypes.Value<{ Nav.Tab }>,
	tabButtons: { [string]: TextButton },
	gui: GuiService?,
	selectedObject: ComposeTypes.ReadOnlyValue<GuiObject?>,
	tabLevel: (ComposeTypes.Use?) -> motion.Level
): (
	(string) -> ComposeTypes.ReadOnlyValue<boolean>,
	tabMetrics.TabMetrics,
	ComposeTypes.Value<string>,
	ComposeTypes.ReadOnlyValue<boolean>,
	ComposeTypes.ReadOnlyValue<number>,
	ComposeTypes.ReadOnlyValue<number>
) -> Frame
	local Host, Compose, runtime = ctx.Host, ctx.Compose, ctx.runtime
	local D2, V2 = ctx.types.UDim2, ctx.types.Vector2
	local layer = layers.layer
	local visited = Compose.cell<<{ string }>>({})
	local tabsReady = false
	local panels: { [string]: GuiObject } = {}
	local bookmarks: { [string]: GuiObject? } = {}
	local bookmarkPaths: { [string]: { string } } = {}
	local previous: string?
	local handoff = Compose.cell<<string?>>(nil)
	local needsFocus = Compose.selector(handoff)
	Compose.watch(function(use: ComposeTypes.Use)
		local id = use(spec.selection)
		local entries = use(tabMap)
		local allowed = false
		for _, tab in use(visibleTabs) do
			if tab.id == id then
				allowed = true
				break
			end
		end
		if not allowed then
			spec.selection:set(use(visibleTabs)[1].id)
			return
		end
		if entries ~= byId then
			byId = entries
			local retained = {}
			for _, old in visited:peek() do
				if byId[old] then
					table.insert(retained, old)
				end
			end
			if #retained ~= #visited:peek() then
				visited:set(retained)
			end
		end
		if previous == id then
			return
		end
		local leaving = false
		local previousPanel = if previous then panels[previous] else nil
		local selected = selectedObject:peek()
		if gui and previous and previousPanel and surfaces.within(selected, previousPanel) then
			leaving = true
			bookmarks[previous] = selected
		end
		local order = visited:peek()
		local at = table.find(order, id)
		if not at or spec.transition ~= false or spec.retention == "top" then
			order = table.clone(order)
			if at then
				table.remove(order, at)
			end
			table.insert(order, id)
			visited:set(order)
		end
		local bookmark = bookmarks[id]
		handoff:set(
			if spec.restoreFocus ~= false and gui and (leaving or (bookmark and bookmark.Parent)) then id else nil
		)
		if spec.restoreScroll == false and panels[id] then
			local function reset(node: Instance): ()
				if node:IsA("ScrollingFrame") then
					node.CanvasPosition = V2.zero
				end
				for _, child in node:GetChildren() do
					reset(child)
				end
			end
			reset(panels[id])
		end
		previous = id
	end)
	return function(
		isCurrent: (string) -> ComposeTypes.ReadOnlyValue<boolean>,
		metrics: tabMetrics.TabMetrics,
		placement: ComposeTypes.Value<string>,
		stowed: ComposeTypes.ReadOnlyValue<boolean>,
		stow: ComposeTypes.ReadOnlyValue<number>,
		aboveHeight: ComposeTypes.ReadOnlyValue<number>
	): Frame
		local band, railWidth, bottomInset = metrics.band, metrics.railWidth, metrics.bottomInset
		local prepared: { [string]: ComposeTypes.Value<boolean> } = {}
		local groupReady: ComposeTypes.ReadOnlyValue<boolean>? = nil
		if spec.transition ~= false then
			for id in byId do
				prepared[id] = Compose.cell(false)
			end
			groupReady = Compose.formula(function(use: ComposeTypes.Use): boolean
				return use(prepared[use(spec.selection)])
			end)
		end
		local pages = Host.Frame "Content" {
			BackgroundTransparency = 1,

			ClipsDescendants = true,
			Position = function(use: ComposeTypes.Use)
				local place = use(placement)
				return if place == "sidebar"
					then D2.fromOffset(railWidth(use), 0)
					elseif place == "topBar" then D2.fromOffset(0, band(use) + 8)
					else D2.fromOffset(0, 0)
			end,
			Size = function(use: ComposeTypes.Use)
				local place = use(placement)
				return if place == "sidebar"
					then D2.new(1, -(railWidth(use)), 1, 0)
					elseif place == "none" then D2.fromScale(1, 1)
					else D2.new(
						1,
						0,
						1,
						-band(use) - metrics.contentGap(use) - use(aboveHeight) - bottomInset(use)
					)
			end,
			Compose.LayerStack {
				from = visited,
				retention = "all",
				render = function(
					current: ComposeTypes.ReadOnlyValue<string>,
					state: ComposeTypes.ReadOnlyValue<ComposeTypes.LayerStackState>,
					id: string
				): Instance
					local function onTop(use: ComposeTypes.Use): boolean
						return if spec.transition == false then use(isCurrent(id)) else use(state).top
					end
					local step = if spec.placement == "none" then 0 else 1
					nesting.depth += step
					local ok, built = pcall(function(): Instance
						local content = byId[current:peek()].content
						return if type(content) == "function" then content() else content
					end)
					nesting.depth -= step
					if not ok then
						error(built, 0)
					end
					local panel = layer(
						{
							Name = id,
							BackgroundTransparency = 1,
							Size = D2.fromScale(1, 1),
							Visible = onTop,
							SelectionGroup = true,
							Attributes = { FacetTabPage = spec.placement ~= "none" },
							built,
						},
						state,
						if spec.transition == nil
							then {
								seconds = function(): number
									return if tabLevel() == "limited"
										then ctx.metric("motion.reducedFade")
										else ctx.metric("motion.durations.tabFade")
								end,
								ease = ctx.motionEase("fade"),
							}
							else spec.transition,
						if spec.retention == "top"
							then function()
								if spec.selection:peek() == id then
									return
								end
								local retained = {}
								for _, key in visited:peek() do
									if key ~= id then
										table.insert(retained, key)
									end
								end
								visited:set(retained)
							end
							else nil,
						not tabsReady,
						prepared[id],
						groupReady
					)
					panels[id] = panel
					local shown = ctx.observe.Visible(panel)
					local interactable = ctx.observe.Interactable(panel)
					local attached = Compose.cell(0)
					runtime.connect(panel, "AncestryChanged", function()
						attached:set(attached:peek() + 1)
					end)
					Compose.watch(function(use: ComposeTypes.Use)
						if not use(needsFocus(id)) then
							return
						end
						local service = gui
						use(attached)
						if
							not use(shown)
							or not use(interactable)
							or not onTop(use)
							or not service
							or panel:FindFirstAncestorWhichIsA("LayerCollector") == nil
						then
							return
						end
						handoff:set(nil)
						local bookmark = bookmarks[id]
						if not bookmark and bookmarkPaths[id] then
							local node: Instance? = panel
							for _, name in bookmarkPaths[id] do
								node = if node then node:FindFirstChild(name) else nil
							end
							bookmark = if node and node:IsA("GuiObject") then node else nil
						end
						bookmarkPaths[id] = nil
						local button = tabButtons[id]
						ctx.selection.set(
							if bookmark
									and surfaces.within(bookmark, panel)
									and bookmark.Visible
									and bookmark.Interactable
								then bookmark
								else surfaces.firstSelectable(panel) or (if button
										and button.Parent
										and button.Visible
									then button
									else nil)
						)
					end)
					Compose.cleanup(function()
						local bookmark = bookmarks[id]
						if bookmark and surfaces.within(bookmark, panel) then
							local names: { string } = {}
							local node: Instance? = bookmark
							while node and node ~= panel do
								table.insert(names, 1, node.Name)
								node = node.Parent
							end
							bookmarkPaths[id] = names
						end
						panels[id], bookmarks[id] = nil, nil
					end)
					return panel
				end,
			},
		}
		Compose.watch(function(use: ComposeTypes.Use)
			pages:SetAttribute("FacetSettling", use(stowed) and use(stow) > 0 and use(placement) ~= "none")
		end)
		tabsReady = true
		return pages
	end
end
