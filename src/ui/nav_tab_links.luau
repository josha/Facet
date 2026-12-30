--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local NavigationProps = require("./navigation_props")

return function(
	ctx: Types.Context,
	surfaces: Nav.Surfaces,
	spec: NavigationProps.TabViewSpec,
	root: Frame,
	bar: ScrollingFrame,
	depth: number,
	placement: ComposeTypes.ReadOnlyValue<string>,
	visibleTabs: ComposeTypes.ReadOnlyValue<{ Nav.Tab }>,
	tabButtons: { [string]: TextButton },
	tabLinks: ComposeTypes.ReadOnlyValue<number>,
	targets: { [string]: ComposeTypes.Value<GuiObject?> },
	gui: GuiService?,
	selectedObject: ComposeTypes.ReadOnlyValue<GuiObject?>,
	tenFoot: (ComposeTypes.Use?) -> boolean,
	tabEnabled: (string, ComposeTypes.Use?) -> boolean,
	select: (string) -> ()
): ()
	local Compose, runtime, read = ctx.Compose, ctx.runtime, ctx.read
	local setProperty = runtime.host.render.setProperty
	local function linkBack(target: GuiObject?, property: string, tab: TextButton?)
		if target and tab then
			local readProperty = assert(runtime.host.observation).readProperty
			local previous = readProperty(target, property)
			setProperty(target, property, tab)
			Compose.cleanup(function()
				if readProperty(target, property) == tab then
					setProperty(target, property, previous)
				end
			end)
		end
	end
	Compose.watch(function(use: ComposeTypes.Use)
		use(tabLinks)
		local vertical = use(placement) == "sidebar"
		local order: { TextButton } = {}
		for _, tab in use(visibleTabs) do
			local button = tabButtons[tab.id]
			if button and button.Parent then
				local live = read(spec.enabled, use) ~= false and tabEnabled(tab.id, use)
				if live then
					table.insert(order, button)
				else
					setProperty(button, "NextSelectionLeft", nil)
					setProperty(button, "NextSelectionRight", nil)
					setProperty(button, "NextSelectionUp", nil)
					setProperty(button, "NextSelectionDown", nil)
				end
			end
		end
		local head = if vertical then targets.head else nil
		local tail = if vertical then targets.foot else targets.trailing
		local leading = if head then use(head) else nil
		local trailing = if tail then use(tail) else nil
		linkBack(leading, "NextSelectionDown", order[1])
		linkBack(trailing, if vertical then "NextSelectionUp" else "NextSelectionLeft", order[#order])
		for index, button in order do
			local before: GuiObject?, after: GuiObject? = order[index - 1] or leading, order[index + 1] or trailing
			setProperty(button, "NextSelectionLeft", if vertical then nil else before)
			setProperty(button, "NextSelectionRight", if vertical then nil else after)
			setProperty(button, "NextSelectionUp", if vertical then before else nil)
			setProperty(button, "NextSelectionDown", if vertical then after else nil)
		end
	end)
	local function advance(direction: number): ()
		local list = visibleTabs:peek()
		local at = 1
		for index, tab in list do
			if tab.id == spec.selection:peek() then
				at = index
				break
			end
		end
		local nextIndex = at
		for _ = 1, #list do
			local candidate = if spec.shoulderNavigation == "content"
				then math.clamp(nextIndex + direction, 1, #list)
				else (nextIndex - 1 + direction) % #list + 1
			if candidate == nextIndex then
				break
			end
			nextIndex = candidate
			if tabEnabled(list[nextIndex].id) then
				break
			end
		end
		select(list[nextIndex].id)
	end
	if ctx.action then
		local active = function(use: ComposeTypes.Use)
			return read(spec.enabled, use) ~= false
				and gui ~= nil
				and surfaces.within(use(selectedObject), if spec.shoulderNavigation == "content" then root else bar)
		end
		ctx.action(root, "PreviousTab", { "ButtonL1" }, active, function()
			advance(-1)
		end, { priority = 50 + depth })
		ctx.action(root, "NextTab", { "ButtonR1" }, active, function()
			advance(1)
		end, { priority = 50 + depth })
		local expanded = spec.sidebarExpanded
		if expanded ~= nil then
			assert(
				type(expanded) == "table" and expanded.set ~= nil,
				"Facet UI.TabView: sidebarExpanded must be a writable Compose cell"
			)
			ctx.action(root, "SidebarCollapse", { "ButtonB" }, function(use: ComposeTypes.Use)
				return use(expanded) == true
					and tenFoot(use)
					and gui ~= nil
					and surfaces.within(use(selectedObject), bar)
			end, function()
				expanded:set(false)
			end, { priority = 1100 + depth })
		end
		local function inChrome(node: GuiObject?): boolean
			local content = root:FindFirstChild("Content")
			return node ~= nil
				and surfaces.within(node, root)
				and not (content and surfaces.within(node, content))
				and not surfaces.within(node, bar)
		end
		local accessory: GuiObject? = nil
		Compose.watch(function(use: ComposeTypes.Use)
			local current = use(selectedObject)
			accessory = if inChrome(current) then current else nil
		end)
		local first = true
		Compose.watch(function(use: ComposeTypes.Use)
			use(placement)
			if first then
				first = false
				return
			end
			local button = tabButtons[spec.selection:peek()]
			local current = gui and ctx.selection.get()
			if gui and button and (accessory ~= nil or inChrome(current)) and current ~= button then
				accessory = nil
				ctx.selection.set(button)
			end
		end)
	end
end
