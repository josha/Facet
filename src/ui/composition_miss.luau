--!strict
--!native
local Zones = require("./composition_zones")

local cellOf, visible, sizeAt = Zones.cellOf, Zones.visible, Zones.sizeAt
local SLIVER = 0.5

local function missOf(
	width: number,
	height: number,
	gap: number,
	regions: { Zones.Declared },
	forms: { number },
	landed: { boolean },
	strip: Zones.Strip?,
	members: { [number]: { number } },
	riding: Zones.Extent,
	shown: { Zones.Box },
	floorOf: (key: number) -> number,
	index: number
): Zones.Miss
	local region = regions[index]
	local column, row = cellOf(region.zone, strip ~= nil and not landed[index], region.trailing)
	local key = column * 4 + row
	local box: Zones.Box? = nil
	for _, other in shown do
		if other.key == key then
			box = other
		end
	end
	if box == nil then
		local wide = if strip then riding.x - strip.x else 0
		local tall = if strip then riding.y - strip.y else 0
		return { how = "strip", by = math.max(0, wide, tall) }
	end
	local depth, against = -math.huge, 0
	for _, other in shown do
		local across = math.min(box.x + box.w, other.x + other.w) - math.max(box.x, other.x)
		local along = math.min(box.y + box.h, other.y + other.h) - math.max(box.y, other.y)
		if other ~= box and math.min(across, along) > depth then
			depth, against = math.min(across, along), other.key
		end
	end
	local neighbor: number? = nil
	local near = members[against]
	if near then
		for _, member in near do
			if neighbor == nil and visible(sizeAt(regions, forms, member)) then
				neighbor = member
			end
		end
	end
	local past = math.max(-box.x, box.x + box.w - width, -box.y, box.y + box.h - height)
	if past > SLIVER and past >= depth then
		return { how = "screen", by = past }
	elseif depth > SLIVER then
		return { how = "overlap", by = depth, other = neighbor }
	end
	local under = box.y + box.h + floorOf(key) - height
	if floorOf(key) > 0 and under > SLIVER then
		return { how = "controls", by = under }
	end
	local short = math.max(0, gap + depth)
	return { how = "gap", by = short, other = if short > 0 then neighbor else nil }
end

return function(
	width: number,
	height: number,
	gap: number,
	regions: { Zones.Declared },
	forms: { number },
	landed: { boolean },
	strip: Zones.Strip?,
	members: { [number]: { number } },
	riding: Zones.Extent,
	shown: { Zones.Box },
	floorOf: (key: number) -> number,
	overflow: { number }
): { [number]: Zones.Miss }
	local misses: { [number]: Zones.Miss } = {}
	for _, index in overflow do
		misses[index] =
			missOf(width, height, gap, regions, forms, landed, strip, members, riding, shown, floorOf, index)
	end
	return misses
end
