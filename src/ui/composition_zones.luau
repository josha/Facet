--!strict
--!native
export type Zone =
	"topLeft"
	| "top"
	| "topRight"
	| "left"
	| "center"
	| "right"
	| "bottomLeft"
	| "bottom"
	| "bottomRight"
	| "topbar"
export type Declared = {
	zone: Zone,
	rank: number,
	mayDrop: boolean,
	sizes: { { x: number, y: number } },
	hangs: { number }?,
	leading: boolean?,
	trailing: boolean?,
	collapses: boolean?,
}
export type Strip = { x: number, y: number, lanes: number? }
export type Shift = {
	top: number,
	bottom: number,
	hang: number,
	leanTop: number,
	leanBottom: number,
	lift: { [number]: number },
}
export type Area = { left: number, right: number, reach: number }
export type Rows = { top: number, bottom: number }
export type Miss = { how: "overlap" | "screen" | "controls" | "strip" | "gap", by: number, other: number? }
export type Edge = "top" | "bottom"
export type Stacked = { top: boolean, bottom: boolean, sink: boolean?, wide: boolean? }

local CELLS: { [string]: { number } } = {
	topLeft = { 1, 1 },
	top = { 2, 1 },
	topRight = { 3, 1 },
	left = { 1, 2 },
	center = { 2, 2 },
	right = { 3, 2 },
	bottomLeft = { 1, 3 },
	bottom = { 2, 3 },
	bottomRight = { 3, 3 },
	topbar = { 2, 1 },
}

export type Extent = { x: number, y: number }
export type Box = { key: number, x: number, y: number, w: number, h: number }
local function cellOf(zone: string, riding: boolean, trailing: boolean?): (number, number)
	if zone == "topbar" and riding then
		return 0, 0
	end
	local cell = if zone == "topbar" and trailing then CELLS.topRight else CELLS[zone]
	return cell[1], cell[2]
end

local function visible(size: Extent?): boolean
	return size ~= nil and size.x > 0 and size.y > 0
end

local function edgeOf(row: number): Edge
	return if row == 1 then "top" else "bottom"
end

local function occupied(
	regions: { Declared },
	forms: { number },
	landed: { boolean },
	riding: boolean
): { [string]: boolean }
	local zones: { [string]: boolean } = {}
	for index, region in regions do
		local form = forms[index] or 0
		local size = if form > 0 then region.sizes[form] else nil
		local inStrip = region.zone == "topbar" and riding and not landed[index]
		if visible(size) and not inStrip then
			local home: string = if region.zone == "topbar"
				then (if region.trailing then "topRight" else "top")
				else region.zone
			zones[home] = true
		end
	end
	return zones
end

local function sizeAt(regions: { Declared }, forms: { number }, index: number): Extent?
	local form = forms[index]
	return if form > 0 then regions[index].sizes[form] else nil
end

local function pack(items: { Extent }, room: number, gap: number): (number, number)
	local widest, total, lineW, lineH = 0, -gap, -1, 0
	for _, item in items do
		if lineW >= 0 and lineW + gap + item.x <= room then
			lineW += gap + item.x
			lineH = math.max(lineH, item.y)
		else
			if lineW >= 0 then
				widest = math.max(widest, lineW)
				total += gap + lineH
			end
			lineW, lineH = item.x, item.y
		end
	end
	widest = math.max(widest, lineW)
	total += gap + lineH
	return widest, total
end

local function reachOver(areas: { Area }?, left: number, right: number): number
	local reach = 0
	for _, area in areas or {} do
		if area.right > area.left and left < area.right and right > area.left then
			reach = math.max(reach, area.reach)
		end
	end
	return reach
end

local function stripLanes(regions: { Declared }, forms: { number }, riders: { number }): number
	local filled: { [string]: boolean } = {}
	local lanes = 0
	for _, index in riders do
		if visible(sizeAt(regions, forms, index)) then
			local lane = if regions[index].leading
				then "leading"
				elseif regions[index].trailing then "trailing"
				else "middle"
			if not filled[lane] then
				filled[lane] = true
				lanes += 1
			end
		end
	end
	return lanes
end

local function shorter(regions: { Declared }, forms: { number }, held: { number }, limit: number): boolean
	for _, index in held do
		for form = 1, forms[index] - 1 do
			local size = regions[index].sizes[form]
			if size and size.y <= limit then
				return true
			end
		end
	end
	return false
end

local function colliding(
	regions: { Declared },
	forms: { number },
	members: { [number]: { number } },
	shown: { Box }
): { number }
	local hit: { [number]: boolean } = {}
	for first, a in shown do
		for second = first + 1, #shown do
			local b = shown[second]
			if a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y then
				hit[a.key], hit[b.key] = true, true
			end
		end
	end
	local crossed: { number } = {}
	for key in hit do
		for _, index in members[key] or {} do
			if visible(sizeAt(regions, forms, index)) then
				table.insert(crossed, index)
			end
		end
	end
	table.sort(crossed)
	return crossed
end

local function overflowing(regions: { Declared }, forms: { number }, failing: { [number]: boolean }): { number }
	local overflow: { number } = {}
	for index in failing do
		if visible(sizeAt(regions, forms, index)) then
			table.insert(overflow, index)
		end
	end
	table.sort(overflow)
	return overflow
end

local function blocked(held: { number }, failing: { [number]: boolean }): boolean
	for _, index in held do
		if failing[index] then
			return true
		end
	end
	return false
end

local function advance(
	region: Declared,
	index: number,
	forms: { number },
	landed: { boolean },
	returned: { boolean },
	strip: boolean
)
	local form, last = forms[index], #region.sizes
	local authored = if region.collapses and last > 1 then last - 1 else last
	local strips = strip and region.zone == "topbar"
	if strips and not landed[index] and not returned[index] and form >= authored then
		landed[index] = true
		forms[index] = 1
	elseif strips and landed[index] and authored < last and form == authored then
		landed[index] = false
		returned[index] = true
		forms[index] = last
	elseif form < last then
		forms[index] += 1
	else
		forms[index] = 0
	end
end

local function lowered(moved: Shift, column: number, row: number): number
	local lift = moved.lift[column * 4 + row] or 0
	return if row == 3
		then -moved.hang - (if column == 2 then moved.bottom else 0) + lift
		elseif row == 1 and column == 2 then moved.top
		else lift
end

local function leaned(moved: Shift, column: number, row: number): number
	return if column ~= 2 then 0 elseif row == 1 then moved.leanTop elseif row == 3 then moved.leanBottom else 0
end

return {
	CELLS = CELLS,
	cellOf = cellOf,
	edgeOf = edgeOf,
	visible = visible,
	occupied = occupied,
	sizeAt = sizeAt,
	pack = pack,
	reachOver = reachOver,
	stripLanes = stripLanes,
	shorter = shorter,
	colliding = colliding,
	overflowing = overflowing,
	blocked = blocked,
	advance = advance,
	lowered = lowered,
	leaned = leaned,
}
