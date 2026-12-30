--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")

local function belongsTo(node: Instance?, ancestor: Instance): boolean
	return node ~= nil and (node == ancestor or node:IsDescendantOf(ancestor))
end
local function findSelectable(node: Instance, names: { string }?, depth: number): GuiObject?
	if node:IsA("GuiObject") and (not node.Visible or not node.Interactable) then
		return nil
	end
	if names and names[depth] then
		for _, child in node:GetChildren() do
			if child.Name == names[depth] then
				local found = findSelectable(child, names, depth + 1)
				if found then
					return found
				end
			end
		end
	end
	if node:IsA("GuiObject") and node.Selectable and node.Visible and node.Interactable then
		return node
	end
	for _, child in node:GetChildren() do
		local found = findSelectable(child, nil, 1)
		if found then
			return found
		end
	end
	return nil
end
local function indexOf<V, K>(rows: { V }, keyOf: (V, number) -> K, wanted: K): number?
	for index, item in rows do
		if keyOf(item, index) == wanted then
			return index
		end
	end
	return nil
end
local function pathWithin(node: Instance, row: Instance?): { string }
	local path: { string } = {}
	local current: Instance? = node
	while current and current ~= row do
		table.insert(path, 1, current.Name)
		current = current.Parent
	end
	return path
end
local function inView(
	mode: ComposeTypes.OrderedCollectionMode?,
	at: ComposeTypes.Placement?,
	window: ComposeTypes.OrderedCollectionViewport
): boolean
	return mode == "all"
		or window.size <= 0
		or (at ~= nil and at.offset + at.size > window.offset and at.offset < window.offset + window.size)
end
local function pruneSizes<V, K>(
	ctx: Types.Context,
	source: (ComposeTypes.Use) -> { V },
	keyOf: (V, number) -> K,
	sizes: ComposeTypes.Value<{ [K]: number }>
): ()
	ctx.Compose.watch(function(use: ComposeTypes.Use)
		local rows = source(use)
		if next(sizes:peek()) == nil then
			return
		end
		local valid: { [K]: boolean } = {}
		for index, item in rows do
			valid[keyOf(item, index)] = true
		end
		local kept: { [K]: number } = {}
		local changed = false
		for key, size in sizes:peek() do
			if valid[key] then
				kept[key] = size
			else
				changed = true
			end
		end
		if changed then
			sizes:set(kept)
		end
	end)
end

return {
	belongsTo = belongsTo,
	findSelectable = findSelectable,
	indexOf = indexOf,
	pathWithin = pathWithin,
	inView = inView,
	pruneSizes = pruneSizes,
}
