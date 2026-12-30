--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")

type Level = { child: Instance, parent: Instance, siblings: { Instance } }
export type Snapshot = { node: GuiObject, levels: { Level }, modal: boolean }

export type Record = {
	root: Instance,
	passive: boolean,
	engaged: ComposeTypes.Value<boolean>,
	activated: ((GuiObject) -> ())?,
}
export type Scope = {
	shown: (Instance?) -> boolean,
	hidden: (Instance) -> boolean,
	collectorOf: (Instance) -> LayerCollector?,
	entryOf: (GuiObject, GuiObject?) -> GuiObject?,
	traverse: (number) -> (),
	enter: () -> (),
	snapshot: (GuiObject) -> Snapshot,
	keyed: (Snapshot) -> boolean,
	survivor: (Snapshot) -> GuiObject?,
}

return function(
	ctx: Shared.Context,
	registry: { [Instance]: boolean },
	responders: ComposeTypes.Value<{ Record }>
): Scope
	local Compose, config = ctx.Compose, ctx.config
	local E = ctx.types.Enum
	local gui = config.guiService
	local input = config.userInputService

	local function ordered(parent: Instance): { Instance }
		local children = parent:GetChildren()
		local sorted = parent:GetAttribute("FacetDocumentOrder") == true
		for _, child in children do
			if child:IsA("UIGridStyleLayout") and child.SortOrder == E.SortOrder.LayoutOrder then
				sorted = true
				break
			end
		end
		if not sorted then
			return children
		end
		local index: { [Instance]: number } = {}
		for position, child in children do
			index[child] = position
		end
		table.sort(children, function(a: Instance, b: Instance): boolean
			local left = if a:IsA("GuiObject") then a.LayoutOrder else 0
			local right = if b:IsA("GuiObject") then b.LayoutOrder else 0
			if left ~= right then
				return left < right
			end
			return index[a] < index[b]
		end)
		return children
	end

	local function shown(node: Instance?): boolean
		local at = node
		while at do
			if at:IsA("GuiObject") and (not at.Visible or not at.Interactable) then
				return false
			end
			if at:IsA("LayerCollector") then
				return at.Enabled
			end
			at = at.Parent
		end
		return false
	end

	local function hidden(node: Instance): boolean
		local at: Instance? = node
		while at do
			if at:IsA("GuiObject") and at.Visible == false then
				return true
			end
			if at:IsA("LayerCollector") then
				return at.Enabled == false
			end
			at = at.Parent
		end
		return false
	end

	local function collect(node: Instance, into: { GuiObject }): ()
		if node:IsA("GuiObject") then
			if not node.Visible or not node.Interactable then
				return
			end
			if node.Selectable then
				table.insert(into, node)
			end
		elseif node:IsA("LayerCollector") and not node.Enabled then
			return
		end
		for _, child in ordered(node) do
			collect(child, into)
		end
	end

	local function candidates(root: Instance): { GuiObject }
		local list: { GuiObject } = {}
		collect(root, list)
		return list
	end

	local function collectorOf(node: Instance): LayerCollector?
		return node:FindFirstAncestorWhichIsA("LayerCollector")
	end

	local function topModal(): Instance?
		local scopes = ctx.modalScopes:peek()
		for index = #scopes, 1, -1 do
			if shown(scopes[index]) then
				return scopes[index]
			end
		end
		return nil
	end

	local function screens(): { LayerCollector }
		local found: { [LayerCollector]: boolean } = {}
		local list: { LayerCollector } = {}
		for node in registry do
			local collector = collectorOf(node)
			if collector and not found[collector] and collector.Enabled then
				found[collector] = true
				table.insert(list, collector)
			end
		end
		table.sort(list, function(a: LayerCollector, b: LayerCollector): boolean
			local left = if a:IsA("ScreenGui") then a.DisplayOrder else 0
			local right = if b:IsA("ScreenGui") then b.DisplayOrder else 0
			return left > right
		end)
		return list
	end

	local function rectOf(node: GuiObject): ComposeTypes.FocusRect
		local at, size = node.AbsolutePosition, node.AbsoluteSize
		return { x = at.X, y = at.Y, width = size.X, height = size.Y }
	end

	local function scopeOf(selected: Instance?): { GuiObject }
		local modal = topModal()
		if modal then
			return candidates(modal)
		end
		if selected and shown(selected) then
			local collector = collectorOf(selected)
			if collector then
				return candidates(collector)
			end
		end
		local records = responders:peek()
		for index = #records, 1, -1 do
			local record = records[index]
			if record.passive and record.engaged:peek() and shown(record.root) then
				local list = candidates(record.root)
				if #list > 0 then
					return list
				end
			end
		end
		for _, screen in screens() do
			local list = candidates(screen)
			if #list > 0 then
				return list
			end
		end
		return {}
	end

	local function beyond(container: GuiObject, from: GuiObject): GuiObject?
		local fp, fs = from.AbsolutePosition, from.AbsoluteSize
		local cp, cs = container.AbsolutePosition, container.AbsoluteSize
		local dx = (cp.X + cs.X / 2) - (fp.X + fs.X / 2)
		local dy = (cp.Y + cs.Y / 2) - (fp.Y + fs.Y / 2)
		local vertical = cp.Y >= fp.Y + fs.Y or cp.Y + cs.Y <= fp.Y or math.abs(dy) >= math.abs(dx)
		local direction: ComposeTypes.FocusDirection = if vertical
			then (if dy >= 0 then "down" else "up")
			else (if dx >= 0 then "right" else "left")
		local pool: { GuiObject } = {}
		local rects: { ComposeTypes.FocusRect } = {}
		for _, candidate in scopeOf(from) do
			if
				candidate ~= from
				and candidate ~= container
				and not candidate:IsA("ScrollingFrame")
				and not candidate:IsDescendantOf(container)
			then
				table.insert(pool, candidate)
				table.insert(rects, rectOf(candidate))
			end
		end
		local index = Compose.focusNeighbor(rectOf(from), rects, direction)
		return if index then pool[index] else nil
	end

	local function owned(container: GuiObject): boolean
		local at = container.Parent
		while at ~= nil and not at:IsA("LayerCollector") do
			if at:GetAttribute("FacetSelectionOwner") == true then
				return true
			end
			at = at.Parent
		end
		return false
	end

	local function entryOf(container: GuiObject, from: GuiObject?): GuiObject?
		local list = candidates(container)
		if list[1] == container then
			table.remove(list, 1)
		end
		if #list == 0 then
			if
				from == nil
				or from == container
				or not shown(from)
				or from:IsDescendantOf(container)
				or container:IsDescendantOf(from)
				or owned(container)
			then
				return nil
			end
			return beyond(container, from) or from
		end
		if from and table.find(list, from) then
			return from
		end
		local entry = container:GetAttribute("FacetEntry")
		if type(entry) == "string" then
			for _, candidate in list do
				if candidate.Name == entry then
					return candidate
				end
			end
		end
		local target = list[1]
		if from and from ~= container and not from:IsDescendantOf(container) then
			local source = from.AbsolutePosition + from.AbsoluteSize / 2
			local box, window = container.AbsolutePosition, container.AbsoluteSize
			local vertical = source.Y <= box.Y or source.Y >= box.Y + window.Y
			local best = math.huge
			for _, candidate in list do
				local at, extent = candidate.AbsolutePosition, candidate.AbsoluteSize
				local edge = if vertical
					then (if source.Y <= box.Y then at.Y - box.Y else box.Y + window.Y - at.Y - extent.Y)
					else (if source.X <= box.X then at.X - box.X else box.X + window.X - at.X - extent.X)
				local across = if vertical
					then math.abs(at.X + extent.X / 2 - source.X)
					else math.abs(at.Y + extent.Y / 2 - source.Y)
				local score = math.max(edge, 0) * 100000 + across
				if score < best then
					best, target = score, candidate
				end
			end
		end
		return target
	end

	local function wraps(node: Instance): boolean
		local at: Instance? = node
		while at do
			if at:GetAttribute("FacetTraversalWrap") == false then
				return false
			end
			at = at.Parent
		end
		return true
	end

	local function traverse(step: number): ()
		if gui == nil then
			return
		end
		local selected = ctx.selection.get()
		local list = {}
		for _, node in scopeOf(selected) do
			if not node:IsA("ScrollingFrame") or node:GetAttribute("FacetSelectionOwner") == true then
				table.insert(list, node)
			end
		end
		if #list == 0 then
			return
		end
		local position: { [GuiObject]: number } = {}
		for index, node in list do
			position[node] = index
		end
		table.sort(list, function(a: GuiObject, b: GuiObject): boolean
			if a.SelectionOrder ~= b.SelectionOrder then
				return a.SelectionOrder < b.SelectionOrder
			end
			return position[a] < position[b]
		end)
		local at = if selected then table.find(list, selected) else nil
		local holder = if selected then selected.Parent else nil
		while at == nil and holder ~= nil do
			at = if holder:IsA("GuiObject") then table.find(list, holder) else nil
			holder = holder.Parent
		end
		if at and (at + step < 1 or at + step > #list) and not wraps(list[at]) then
			return
		end
		local target = if at then list[(at - 1 + step) % #list + 1] elseif step < 0 then list[#list] else list[1]
		local editing = if input and input.GetFocusedTextBox then input:GetFocusedTextBox() else nil
		if editing and editing ~= target then
			editing:ReleaseFocus(false)
		end
		ctx.selection.set(target)
	end

	local function resting(node: Instance): boolean
		local modal = topModal()
		if modal and (node == modal or node:IsDescendantOf(modal)) then
			return false
		end
		for _, record in responders:peek() do
			if record.passive and not record.engaged:peek() and node:IsDescendantOf(record.root) then
				return true
			end
		end
		return false
	end

	local function enter(): ()
		local gamepad = config.services.GamepadService
		if gui == nil or (gamepad and gamepad.GamepadCursorEnabled) then
			return
		end
		local selected = ctx.selection.get()
		if selected and shown(selected) then
			return
		end
		for _, candidate in scopeOf(nil) do
			if not resting(candidate) then
				ctx.selection.set(candidate)
				return
			end
		end
		if topModal() then
			return
		end
		for _, screen in screens() do
			for _, candidate in candidates(screen) do
				if not resting(candidate) then
					ctx.selection.set(candidate)
					return
				end
			end
		end
	end

	local function snapshot(node: GuiObject): Snapshot
		local levels: { Level } = {}
		local modal = false
		local scopes = ctx.modalScopes:peek()
		local child: Instance = node
		local parent = node.Parent
		while parent do
			if table.find(scopes, child) then
				modal = true
			end
			table.insert(levels, { child = child, parent = parent, siblings = ordered(parent) })
			if parent:IsA("LayerCollector") then
				break
			end
			child, parent = parent, parent.Parent
		end
		return { node = node, levels = levels, modal = modal }
	end

	local function keyed(record: Snapshot): boolean
		for _, level in record.levels do
			if level.parent:GetAttribute("FacetSelectionOwner") == true and shown(level.parent) then
				return true
			end
		end
		return false
	end

	local function remaining(level: Level, index: number): { GuiObject }
		local sibling = level.siblings[index]
		return if sibling.Parent == level.parent then candidates(sibling) else {}
	end

	local function survivor(record: Snapshot): GuiObject?
		for _, level in record.levels do
			local parent = level.parent
			if shown(parent) then
				local at = table.find(level.siblings, level.child) or 0
				for index = at + 1, #level.siblings do
					local list = remaining(level, index)
					if list[1] then
						return list[1]
					end
				end
				for index = at - 1, 1, -1 do
					local list = remaining(level, index)
					if list[1] then
						return list[#list]
					end
				end
			end
		end
		return nil
	end

	return {
		shown = shown,
		hidden = hidden,
		collectorOf = collectorOf,
		entryOf = entryOf,
		traverse = traverse,
		enter = enter,
		snapshot = snapshot,
		keyed = keyed,
		survivor = survivor,
	}
end
