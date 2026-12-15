--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local EngineTypes = require("./engine_types")
local State = require("./collection_state")
export type Slot<V, K> = { key: K, item: V? }
export type Slots<V, K> = {
	source: ComposeTypes.Value<{ Slot<V, K> }>?,
	wrap: ((
		(ComposeTypes.ReadOnlyValue<V>, ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>, K) -> GuiObject
	) -> (ComposeTypes.ReadOnlyValue<Slot<V, K>>, ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>, K) -> GuiObject)?,
}
return function<V, K>(ctx: Types.Context, view: State.View<V, K>): Slots<V, K>
	local Compose, Host = ctx.Compose, ctx.Host
	local read = ctx.read
	local D2 = ctx.types.UDim2
	local spec, source, keyOf, horizontal = view.spec, view.source, view.keyOf, view.horizontal
	local slotNodes: { [K]: GuiObject } = {}
	local slotControls = spec.slotControls
	local reserved = spec.slots
	if reserved == nil then
		assert(slotControls == nil, "Facet collection slotControls requires slots")
		return {}
	end
	if slotControls then
		slotControls.nodeOfKey = function(key: K): GuiObject?
			return slotNodes[key]
		end
		Compose.cleanup(function()
			slotControls.nodeOfKey = nil
		end)
	end
	local itemsByKey = Compose.formula(function(use: ComposeTypes.Use): { [K]: V }
		local items: { [K]: V } = {}
		for index, item in source(use) do
			items[keyOf(item, index)] = item
		end
		return items
	end)
	local itemCells: { [K]: ComposeTypes.Value<V?> } = {}
	Compose.watch(function(use: ComposeTypes.Use)
		local items = use(itemsByKey)
		for key, cell in itemCells do
			local incoming = items[key]
			if not rawequal(cell:peek(), incoming) then
				cell:set(incoming)
			end
		end
	end)
	local previous: { Slot<V, K> } = {}
	local slotSource = Compose.formula(function(use: ComposeTypes.Use): { Slot<V, K> }
		local result: { Slot<V, K> } = {}
		local records: { [K]: Slot<V, K> } = {}
		for _, record in previous do
			records[record.key] = record
		end
		previous = result
		local function append(key: K, item: V?)
			local record = records[key]
			if record == nil or not rawequal(record.item, item) then
				record = { key = key, item = item }
			end
			table.insert(result, record)
		end
		local rows = source(use)
		local items = use(itemsByKey)
		local included: { [K]: boolean } = {}
		for _, key in read(reserved, use) do
			assert(not included[key], "Facet collection slots must have unique keys")
			included[key] = true
			append(key, items[key])
		end
		for index, item in rows do
			local key = keyOf(item, index)
			if not included[key] then
				append(key, item)
			end
		end
		return result
	end, function(before: { Slot<V, K> }?, after: { Slot<V, K> }): boolean
		if before == nil or #before ~= #after then
			return false
		end
		for index, entry in before do
			if entry.key ~= after[index].key then
				return false
			end
		end
		return true
	end)
	local function withSlots(renderItem: (
		ComposeTypes.ReadOnlyValue<V>,
		ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
		K
	) -> GuiObject)
		return function(
			record: ComposeTypes.ReadOnlyValue<Slot<V, K>>,
			placement: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
			key: K
		)
			local itemForKey = Compose.cell<<V?>>(itemsByKey:peek()[key])
			itemCells[key] = itemForKey
			Compose.cleanup(function()
				if itemCells[key] == itemForKey then
					itemCells[key] = nil
				end
			end)
			local last = record:peek().item
			local current = Compose.formula(function(use: ComposeTypes.Use): V
				local item = use(itemForKey)
				if item ~= nil then
					last = item
				end
				return assert(last)
			end)
			local recess: GuiObject = ctx.styled(
				Host.Frame "ReservedSlot" {
					Visible = function(use: ComposeTypes.Use): boolean
						return use(itemForKey) == nil
					end,
					Interactable = false,
					Selectable = false,
					Size = D2.fromScale(1, 1),
				},
				"fill"
			)
			local shown = Compose.cell<<UDim2?>>(nil)
			local attributes: EngineTypes.Attributes = { FacetReservedKey = tostring(key) }
			local anchor = Host.Frame "SlotAnchor" {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Selectable = false,
				Attributes = attributes,
				Position = function(use: ComposeTypes.Use): UDim2
					local item = use(shown)
					if item then
						return item
					end
					local at = use(placement)
					return if horizontal
						then D2.fromOffset(at.offset, at.crossOffset)
						else D2.fromOffset(at.crossOffset, at.offset)
				end,
				Size = function(use: ComposeTypes.Use): UDim2
					local at = use(placement)
					return if horizontal
						then D2.fromOffset(at.size, at.crossSize)
						else D2.fromOffset(at.crossSize, at.size)
				end,
				recess,
			}
			slotNodes[key] = anchor
			Compose.cleanup(function()
				if slotNodes[key] == anchor then
					slotNodes[key] = nil
				end
			end)
			local shellProps: Types.FrameProps = {
				Name = "Slot",
				BackgroundTransparency = 1,
				Size = D2.fromScale(1, 1),
				Compose.show(function(use: ComposeTypes.Use): boolean
					return use(itemForKey) ~= nil
				end, function()
					local rendered = renderItem(current, placement, key)
					local position = ctx.observe.Position(rendered)
					Compose.watch(function(use: ComposeTypes.Use)
						shown:set(use(position))
					end)
					Compose.cleanup(function()
						shown:set(nil)
					end)
					return rendered
				end),
				anchor,
			}
			return Host.Frame(shellProps)
		end
	end
	return { source = slotSource, wrap = withSlots }
end
