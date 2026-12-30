--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type Item = {
	id: string,
	name: string,
	slot: string,
	warmth: number,
	power: number,
	color: { number },
	artIndex: number?,
}
type Entry = { id: string, value: string? }
local makeView = require("./showcase_view")

return function(ctx: ExampleContext)
	local UI, Host, C = ctx.UI, ctx.Host, ctx.Compose
	local V3, C3, E, D2 = ctx.types.Vector3, ctx.types.Color3, ctx.types.Enum, ctx.types.UDim2
	local items: { Item } = {
		{ id = "traveler", name = "Traveler's coat", slot = "coat", warmth = 1, power = 0, color = { 117, 89, 63 } },
		{ id = "frostcoat", name = "Frostguard coat", slot = "coat", warmth = 6, power = 0, color = { 77, 156, 189 } },
		{ id = "embercoat", name = "Ember cloak", slot = "coat", warmth = 3, power = 2, color = { 209, 107, 70 } },
		{ id = "boots", name = "Trail boots", slot = "boots", warmth = 1, power = 0, color = { 124, 91, 57 } },
		{ id = "snowboots", name = "Snowstep boots", slot = "boots", warmth = 4, power = 0, color = { 181, 211, 223 } },
		{ id = "sword", name = "Iron sword", slot = "tool", warmth = 0, power = 5, color = { 178, 191, 201 } },
		{ id = "lantern", name = "Sunstone lantern", slot = "tool", warmth = 2, power = 1, color = { 247, 193, 82 } },
		{ id = "pick", name = "Glacier pick", slot = "tool", warmth = 0, power = 8, color = { 113, 199, 211 } },
	}
	local byId: { [string]: Item } = {}
	for index, item in items do
		item.artIndex = index - 1
		byId[item.id] = item
	end

	local view = makeView(ctx)
	local outfit: { [string]: string } = { coat = "traveler", boots = "boots", tool = "sword" }
	local entries: { Entry } = {}
	local equipped = C.cell(outfit)
	local query, filter, path = C.cell(""), C.cell("all"), C.cell(entries)
	local resetVersion = C.cell(0)
	local hotbar = C.cell({ "sword", "lantern", "pick" })
	local width, loadoutOpen, roomy = C.cell(1100), C.cell(false), C.cell(true)
	local wideAt = UI.environment().scaled(850)
	local toolPayloads: { [string]: { kind: string, id: string } } = {}
	local toolOf: { [unknown]: string } = {}
	for _, item in items do
		if item.slot == "tool" then
			local payload = { kind = "tool", id = item.id }
			toolPayloads[item.id] = payload
			toolOf[payload] = item.id
		end
	end
	local wide = C.formula(function(use: Use)
		return use(width) >= use(wideAt)
	end)
	local notice = C.cell("The frost cave needs 10 warmth. Find a warmer outfit.")
	local warmth = C.formula(function(use: Use)
		local total = 0
		for _, id in use(equipped) do
			total += byId[id].warmth
		end
		return total
	end)
	local filtered = C.formula(function(use: Use)
		local found = {}
		local search, category = string.lower(use(query)), use(filter)
		for _, item in items do
			if
				(category == "all" or item.slot == category)
				and string.find(string.lower(item.name), search, 1, true)
			then
				table.insert(found, item)
			end
		end
		return found
	end)
	local function equip(id: string)
		local item = byId[id]
		if not item then
			return false
		end
		local nextEquipment = table.clone(equipped:peek())
		nextEquipment[item.slot] = id
		equipped:set(nextEquipment)
		notice:set("Equipped " .. item.name .. ".")
		return true
	end
	local function assign(id: string, slot: number)
		if not byId[id] or byId[id].slot ~= "tool" or slot < 1 or slot > 3 then
			return false
		end
		local nextBar = table.clone(hotbar:peek())
		for index, value in nextBar do
			if value == id then
				nextBar[index] = nextBar[slot]
				break
			end
		end
		nextBar[slot] = id
		hotbar:set(nextBar)
		notice:set(`Assigned {byId[id].name} to slot {slot}.`)
		return true
	end
	local function reset()
		resetVersion:set(resetVersion:peek() + 1)
		equipped:set({ coat = "traveler", boots = "boots", tool = "sword" })
		hotbar:set({ "sword", "lantern", "pick" })
		query:set("")
		filter:set("all")
		path:set({})
		notice:set("The frost cave needs 10 warmth. Find a warmer outfit.")
	end

	return {
		UI = UI,
		Host = Host,
		C = C,
		V3 = V3,
		C3 = C3,
		E = E,
		D2 = D2,
		view = view,
		byId = byId,
		items = items,
		outfit = outfit,
		equipped = equipped,
		query = query,
		filter = filter,
		path = path,
		resetVersion = resetVersion,
		hotbar = hotbar,
		width = width,
		loadoutOpen = loadoutOpen,
		roomy = roomy,
		toolPayloads = toolPayloads,
		toolOf = toolOf,
		wide = wide,
		notice = notice,
		warmth = warmth,
		filtered = filtered,
		equip = equip,
		assign = assign,
		reset = reset,
	}
end
