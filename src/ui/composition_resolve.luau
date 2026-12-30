--!strict
--!native
local zones = require("./composition_zones")

export type Zone = zones.Zone
export type Declared = zones.Declared
export type Strip = zones.Strip
export type Shift = zones.Shift
export type Area = zones.Area
export type Rows = zones.Rows
export type Miss = zones.Miss
type Edge = zones.Edge
type Stacked = zones.Stacked
type Extent = zones.Extent
type Box = zones.Box

local CELLS, cellOf, edgeOf, visible, sizeAt = zones.CELLS, zones.cellOf, zones.edgeOf, zones.visible, zones.sizeAt
local pack, reachOver, stripLanes, blocked = zones.pack, zones.reachOver, zones.stripLanes, zones.blocked
local shorter, colliding, overflowing, advance = zones.shorter, zones.colliding, zones.overflowing, zones.advance
local FLOWS: { [number]: number } = { [9] = 1, [11] = 3 }
local ANCHOR = 48
local loadedMisses: typeof(require("./composition_miss"))? = nil
local BOTTOM: { number } = { 7, 11, 15 }
local DEFAULT_STACKED: Stacked = { top = false, bottom = false }
local DEFAULT_LEANING: { [string]: number } = { top = 0, bottom = 0 }
local function resolve(
	width: number,
	height: number,
	gap: number,
	regions: { Declared },
	strip: Strip?,
	stacked: Stacked?,
	leaning: { [string]: number }?,
	areas: { Area }?
): ({ number }, { boolean }, Shift, { number }, Rows, { number }, { [number]: Miss })
	local forms = table.create(#regions, 1)
	local landed = table.create(#regions, false)
	local returned = table.create(#regions, false)
	local shift: Shift = { top = 0, bottom = 0, hang = 0, leanTop = 0, leanBottom = 0, lift = {} }
	if width <= 0 or height <= 0 then
		return forms, landed, shift, {}, { top = 0, bottom = 0 }, {}, {}
	end
	local stack: Stacked = stacked or DEFAULT_STACKED
	local lane = (width - 2 * gap) / 3
	local lean: { [string]: number } = leaning or DEFAULT_LEANING
	local function sizeOf(index: number): Extent?
		return sizeAt(regions, forms, index)
	end
	local function stackedAt(edge: Edge): boolean
		return if edge == "top" then stack.top else stack.bottom
	end
	while true do
		local zoneW: { [number]: number }, zoneH: { [number]: number }, members: { [number]: { number } } = {}, {}, {}
		local flowItems: { [number]: { Extent } }, landedBlock: { [number]: Extent } = {}, {}
		local hang = 0
		local lift: { [number]: number } = {}
		local function steps(index: number, lands: boolean): boolean
			local region = regions[index]
			return visible(sizeOf(index)) and (forms[index] < #region.sizes or region.mayDrop or lands)
		end
		local function membersOf(key: number): { number }
			return members[key] or {}
		end
		local function between(row: number, edge: string?): (number, number, number, number)
			local left, right = zoneW[4 + row] or 0, zoneW[12 + row] or 0
			local side = math.max(left, right)
			if side <= 0 then
				return width, 0, 0, 0
			end
			local lone = if left > 0 and right <= 0 then 1 elseif right > 0 and left <= 0 then -1 else 0
			if edge and lone ~= 0 and lean[edge] == lone then
				return width - side - gap, lone, side, lone
			end
			local centered = width - 2 * (side + gap)
			if centered >= lane then
				return centered, 0, side, lone
			end
			local shrinks = false
			for _, key in { 4 + row, 12 + row } do
				for _, index in membersOf(key) do
					local region = regions[index]
					local size = sizeOf(index)
					if
						steps(
							index,
							strip ~= nil and region.zone == "topbar" and not landed[index] and not returned[index]
						)
					then
						shrinks = true
					elseif size and size.x > lane and size.y > 0 then
						return math.max(0, centered), 0, side, lone
					end
				end
			end
			if shrinks then
				return lane, 0, side, lone
			end
			return math.max(0, centered), 0, side, lone
		end
		for index, region in regions do
			local column, row = cellOf(region.zone, strip ~= nil and not landed[index], region.trailing)
			local key = column * 4 + row
			members[key] = members[key] or {}
			table.insert(members[key], index)
			local form = forms[index]
			local size = sizeOf(index)
			if size and visible(size) then
				if row == 3 and region.hangs then
					hang = math.max(hang, region.hangs[form] or 0)
				end
				if key == 0 then
					zoneW[key] = (zoneW[key] or -gap) + gap + size.x
					zoneH[key] = math.max(zoneH[key] or 0, size.y)
				elseif FLOWS[key] then
					local items = flowItems[key] or {}
					flowItems[key] = items
					if region.zone == "topbar" then
						local block = landedBlock[key]
						if block == nil then
							block = { x = 0, y = -gap }
							landedBlock[key] = block
							table.insert(items, 1, block)
						end
						block.x = math.max(block.x, size.x)
						block.y += gap + size.y
					else
						table.insert(items, { x = size.x, y = size.y })
					end
				else
					zoneW[key] = math.max(zoneW[key] or 0, size.x)
					zoneH[key] = (zoneH[key] or -gap) + gap + size.y
				end
			end
		end
		for key, row in FLOWS do
			local items = flowItems[key]
			if items then
				local edge = edgeOf(row)
				local room = if stackedAt(edge) then width else (between(row, edge))
				zoneW[key], zoneH[key] = pack(items, room, gap)
			end
		end
		for _, key in BOTTOM do
			if (zoneH[key] or 0) > 0 then
				zoneH[key] += hang
			end
		end
		local function aside(): number
			local wide, left = zoneW[9] or 0, zoneW[5] or 0
			return if stack.wide
					and stack.top
					and wide > 0
					and left > 0
					and wide <= math.max(left, lane)
				then (wide - width) / 2
				else 0
		end
		local function leanOf(row: number): number
			local edge = edgeOf(row)
			if stackedAt(edge) then
				return if row == 1 then aside() else 0
			end
			local _, direction, side = between(row, edge)
			return direction * (side + gap) / 2
		end
		local function span(key: number): (number, number)
			local column, row = key // 4, key % 4
			local w = zoneW[key] or 0
			local x = if column == 1 then 0 elseif column == 3 then width - w else (width - w) / 2
			if column == 2 and row ~= 2 then
				x += leanOf(row)
			end
			return x, x + w
		end
		local function floorOf(key: number): number
			return if areas == nil
					or (zoneW[key] or 0) <= 0
					or (zoneH[key] or 0) <= 0
				then 0
				else reachOver(areas, span(key))
		end
		local failing: { [number]: boolean } = {}
		local function fail(key: number, wider: number?)
			for _, index in membersOf(key) do
				local size = sizeOf(index)
				if wider == nil or (size and size.x > wider) then
					failing[index] = true
				end
			end
		end
		local function check(key: number, room: number, tall: number)
			if (zoneH[key] or 0) > tall then
				fail(key)
			elseif (zoneW[key] or 0) > room then
				fail(key, room)
			end
		end
		if strip then
			local lanes = stripLanes(regions, forms, membersOf(0))
			local empty = if lanes > 0 then math.max(0, (strip.lanes or 1) - lanes) else 0
			if (zoneW[0] or 0) + empty * gap > strip.x then
				fail(0)
			elseif (zoneH[0] or 0) > strip.y then
				for _, index in membersOf(0) do
					local size = sizeOf(index)
					if size and size.y > strip.y then
						failing[index] = true
					end
				end
			end
		end
		local function anchorFloor(column: number): number
			local left = if column == 1 then 0 elseif column == 3 then width - ANCHOR else (width - ANCHOR) / 2
			return reachOver(areas, left, left + ANCHOR)
		end
		local function raised(key: number): number
			local tall = zoneH[key] or 0
			return if tall > 0 then tall + floorOf(key) else 0
		end
		local function settled(key: number): boolean
			for _, index in membersOf(key) do
				if steps(index, false) then
					return false
				end
			end
			return true
		end
		local sink = if stack.sink and (zoneH[5] or 0) > 0 and (zoneH[13] or 0) > 0 then zoneH[5] + gap else 0
		local corner = {
			top = if sink > 0 then sink + zoneH[13] else math.max(zoneH[5] or 0, zoneH[13] or 0),
			bottom = math.max(raised(7), raised(15)),
		}
		local squeezed: { [Edge]: boolean } = { top = false, bottom = false }
		for column = 1, 3 do
			local top, middle, bottom = column * 4 + 1, column * 4 + 2, column * 4 + 3
			for row, key in { top, middle, bottom } do
				local room = lane
				local below = if row == 1 then stack.top elseif row == 3 then stack.bottom else false
				local alone = (zoneW[8 + row] or 0) == 0
					or (stack.wide == true and row == 1 and stack.top)
					or (below and settled(key))
				if column ~= 2 and row ~= 2 and alone then
					local opposite = if sink > 0 and row == 1
						then 0
						else zoneW[(if column == 1 then 12 else 4) + row] or 0
					room = math.max(lane, if opposite > 0 then width - opposite - gap else width)
				end
				local leaning: Edge? = if row == 1 then "top" elseif row == 3 then "bottom" else nil
				local middle = zoneW[8 + row] or 0
				if column ~= 2 and leaning and middle > 0 and not below then
					if lean[leaning] == (if column == 1 then 1 else -1) then
						room = math.max(room, width - middle - gap)
					elseif lean[leaning] == 0 then
						room = math.max(room, (width - middle) / 2 - gap)
					end
				end
				if column == 2 then
					local edge: Edge? = if row == 1 then "top" elseif row == 3 then "bottom" else nil
					room = between(row, edge)
					local wide = zoneW[key] or 0
					if edge and stackedAt(edge) then
						room = width
					elseif wide > room then
						if edge then
							squeezed[edge] = true
						end
						if wide <= width and (zoneH[key] or 0) <= height then
							local spare = (width - wide) / 2 - gap
							fail(4 + row, spare)
							fail(12 + row, spare)
						end
					end
				end
				local reach = floorOf(key)
				if column == 2 and row == 1 and stack.top and (zoneH[key] or 0) > 0 then
					reach += corner.top + gap
				end
				if column == 2 and row == 3 and stack.bottom and (zoneH[key] or 0) > 0 then
					reach = math.max(reach, corner.bottom + gap)
				end
				check(key, room, height - reach - (if key == 13 then sink else 0))
			end
			local h1, h2, h3 = zoneH[top] or 0, zoneH[middle] or 0, zoneH[bottom] or 0
			local f2, f3 = floorOf(middle), floorOf(bottom)
			local stackedBottom = column == 2 and stack.bottom and h3 > 0
			if column == 2 then
				h1 = if stack.top and h1 > 0 then corner.top + gap + h1 else h1
				h3 = if stackedBottom then corner.bottom + gap + h3 else h3
			elseif column == 3 and sink > 0 then
				h1 += sink
				lift[top] = sink
			end
			local base = if h3 <= 0 then 0 elseif stackedBottom then math.max(0, f3 - corner.bottom - gap) else f3
			lift[bottom] = if h3 > 0 then -base else -anchorFloor(column)
			if h2 > 0 then
				local centered = (height - h2) / 2
				local desired = (height - f2 - h2) / 2
				if column == 2 then
					lift[middle] = desired - centered
					if h1 > 0 and h1 + gap > desired then
						fail(top)
						fail(middle)
					end
					if h3 > 0 and desired + h2 + gap > height - h3 - base then
						fail(bottom)
						fail(middle)
					end
				else
					local high = if h1 > 0 then h1 + gap else 0
					local low = if h3 > 0 then height - h3 - base - gap else height
					local w = zoneW[middle] or 0
					local x0, x1 = if column == 1 then 0 else width - w, if column == 1 then w else width
					if (zoneW[9] or 0) > 0 and (zoneH[9] or 0) > 0 then
						local a, b = span(9)
						if a < x1 + gap and b + gap > x0 then
							high = math.max(high, (zoneH[9] or 0) + (if stack.top then corner.top + gap else 0) + gap)
						end
					end
					if (zoneW[11] or 0) > 0 and (zoneH[11] or 0) > 0 then
						local a, b = span(11)
						if a < x1 + gap and b + gap > x0 then
							local reach = floorOf(11)
							local raise = if stack.bottom
								then math.max(0, reach - corner.bottom - gap) + corner.bottom + gap
								else reach
							low = math.min(low, height - (zoneH[11] or 0) - raise - gap)
						end
					end
					local limit = math.min(low, height - f2)
					if limit - high < h2 then
						fail(middle)
						if h1 > 0 then
							fail(top)
						end
						if h3 > 0 and low <= height - f2 then
							fail(bottom)
						end
					end
					lift[middle] = math.clamp(desired, high, math.max(high, limit - h2)) - centered
				end
			elseif h1 > 0 and h3 > 0 and h1 + gap + h3 + base > height then
				fail(top)
				fail(bottom)
			end
		end
		local function clearSides(stacked: boolean, key: number, reach: number)
			local wide = zoneW[key] or 0
			if not stacked or wide <= 0 then
				return
			end
			for _, side in { 6, 14 } do
				local sideW, sideH = zoneW[side] or 0, zoneH[side] or 0
				if sideH > 0 and sideW + gap > (width - wide) / 2 and reach + gap > (height - sideH) / 2 then
					fail(side)
					fail(key)
				end
			end
		end
		clearSides(stack.top, 9, corner.top + gap + (zoneH[9] or 0))
		clearSides(stack.bottom, 11, corner.bottom + gap + (zoneH[11] or 0))
		local boxes: { Box } = {}
		local function placed(key: number, h: number): (number, number)
			local column, row = key // 4, key % 4
			local x = span(key)
			local y = (if row == 1 then 0 elseif row == 3 then height - h else (height - h) / 2) + (lift[key] or 0)
			if column == 2 and row ~= 2 then
				local edge = edgeOf(row)
				if stackedAt(edge) then
					y += (if row == 1 then 1 else -1) * (corner[edge] + gap)
				end
			end
			return x, y
		end
		for column = 1, 3 do
			for row = 1, 3 do
				local key = column * 4 + row
				local w, h = zoneW[key] or 0, zoneH[key] or 0
				if w <= 0 or h <= 0 or blocked(membersOf(key), failing) then
					continue
				end
				local x, y = placed(key, h)
				for _, box in boxes do
					if
						box.key % 4 ~= row
						and math.floor(box.key / 4) ~= column
						and x < box.x + box.w + gap
						and x + w + gap > box.x
						and y < box.y + box.h + gap
						and y + h + gap > box.y
					then
						fail(key)
						fail(box.key)
					end
				end
				table.insert(boxes, { key = key, x = x, y = y, w = w, h = h })
			end
		end
		local chosen: number? = nil
		for index, region in regions do
			local form = forms[index]
			local lands = strip ~= nil and region.zone == "topbar" and not landed[index] and not returned[index]
			local steppable = failing[index] and form > 0 and (form < #region.sizes or region.mayDrop or lands)
			if steppable and (chosen == nil or region.rank >= regions[chosen].rank) then
				chosen = index
			end
		end
		if chosen == nil then
			for edge in squeezed do
				local _, _, _, lone = between(if edge == "top" then 1 else 3, edge)
				if squeezed[edge] and not stackedAt(edge) and lean[edge] == 0 and lone ~= 0 then
					local next = table.clone(lean)
					next[edge] = lone
					return resolve(width, height, gap, regions, strip, stack, next, areas)
				end
			end
			for edge in squeezed do
				local tall = zoneH[if edge == "top" then 9 else 11] or 0
				if
					squeezed[edge]
					and not stackedAt(edge)
					and corner[edge] > 0
					and corner[edge] + gap + tall <= height
				then
					local next = table.clone(stack)
					if edge == "top" then
						next.top = true
					else
						next.bottom = true
					end
					return resolve(width, height, gap, regions, strip, next, lean, areas)
				end
			end
			local leftCorner, rightCorner = zoneW[5] or 0, zoneW[13] or 0
			local crowded = leftCorner > 0 and rightCorner > 0 and leftCorner + gap + rightCorner > width
			local tall = false
			for _, key in { 5, 13 } do
				local reserved = floorOf(key)
				local limit = height - reserved - (if key == 13 then sink else 0)
				tall = tall
					or (reserved > 0 and (zoneH[key] or 0) > limit and shorter(regions, forms, membersOf(key), limit))
			end
			if (crowded or tall) and not stack.wide and (zoneW[9] or 0) > 0 then
				local next = table.clone(stack)
				next.top, next.wide = true, true
				return resolve(width, height, gap, regions, strip, next, lean, areas)
			end
			if crowded and not stack.sink then
				local next = table.clone(stack)
				next.sink = true
				return resolve(width, height, gap, regions, strip, next, lean, areas)
			end
			shift.top = if stack.top and (zoneW[9] or 0) > 0 then corner.top + gap else 0
			shift.bottom = if stack.bottom and (zoneW[11] or 0) > 0 then corner.bottom + gap else 0
			shift.hang = hang
			shift.lift = lift
			shift.leanTop, shift.leanBottom = leanOf(1), leanOf(3)
			local shown: { Box } = {}
			for column = 1, 3 do
				for row = 1, 3 do
					local key = column * 4 + row
					local w, h = zoneW[key] or 0, zoneH[key] or 0
					if w > 0 and h > 0 then
						local x, y = placed(key, h)
						table.insert(shown, { key = key, x = x, y = y, w = w, h = h })
					end
				end
			end
			local overflow = overflowing(regions, forms, failing)
			local crossed = colliding(regions, forms, members, shown)
			local misses: { [number]: Miss } = {}
			if #overflow > 0 then
				local riding = { x = zoneW[0] or 0, y = zoneH[0] or 0 }
				local missesOf = loadedMisses or require("./composition_miss")
				loadedMisses = missesOf
				misses = missesOf(
					width,
					height,
					gap,
					regions,
					forms,
					landed,
					strip,
					members,
					riding,
					shown,
					floorOf,
					overflow
				)
			end
			return forms, landed, shift, overflow, { top = zoneW[9] or 0, bottom = zoneW[11] or 0 }, crossed, misses
		end
		advance(regions[chosen], chosen, forms, landed, returned, strip ~= nil)
	end
end

return {
	CELLS = CELLS,
	occupied = zones.occupied,
	resolve = resolve,
}
