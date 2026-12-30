--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local layoutKit = require("./layout_kit")
local resolver = require("./composition_resolve")
local Region = require("./composition_region")
local LayoutProps = require("./layout_props")
local gameplayHold = require("./gameplay_hold")
local rowMatch = require("./composition_rows")
local unfit = require("./composition_unfit")

type Resolution = unfit.Resolution

local RESOLUTIONS = 32
local ENGINE_BUTTON = 44
local ENGINE_MARGIN = 2

local function regionsKey(list: { resolver.Declared }): string
	local parts: { string } = {}
	for _, entry in list do
		table.insert(
			parts,
			`{entry.zone}:{entry.rank}:{entry.mayDrop}:{entry.leading == true}:{entry.trailing == true}:{entry.collapses == true}`
		)
		for _, size in entry.sizes do
			table.insert(parts, `{size.x}x{size.y}`)
		end
		local hangs = entry.hangs
		if hangs then
			table.insert(parts, "h")
			for _, hang in hangs do
				table.insert(parts, tostring(hang))
			end
		end
		table.insert(parts, "/")
	end
	return table.concat(parts, ",")
end

local function sameLift(a: { [number]: number }, b: { [number]: number }): boolean
	for key, value in a do
		if b[key] ~= value then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

return function(
	ctx: Types.Context,
	kit: layoutKit.Kit,
	declared: { [Instance]: Region.Declared },
	regions: { Frame },
	spec: LayoutProps.CompositionProps,
	root: GuiObject,
	gap: Types.Input<Types.Space>,
	titled: (zone: string) -> string,
	studio: boolean,
	distant: (ComposeTypes.Use) -> boolean,
	safe: Frame,
	safeUnit: ComposeTypes.ReadOnlyValue<number>,
	safeSize: ComposeTypes.ReadOnlyValue<Vector2>,
	actionZone: ComposeTypes.ReadOnlyValue<resolver.Zone>,
	touchAreas: ComposeTypes.ReadOnlyValue<{ resolver.Area }>,
	shift: ComposeTypes.Value<resolver.Shift>,
	rows: ComposeTypes.Value<resolver.Rows>,
	landed: ComposeTypes.Value<{ boolean }>,
	extents: { [string]: ComposeTypes.Value<Vector2> },
	unfitDetails: StringValue,
	hiddenDetails: StringValue,
	later: ComposeTypes.Scheduler,
	riding: (ComposeTypes.Use) -> boolean,
	stripGui: ScreenGui?,
	stripLanes: number,
	topbarBand: ComposeTypes.ReadOnlyValue<Rect>?,
	stripScale: (ComposeTypes.Use) -> number,
	stripStart: (ComposeTypes.Use, number) -> number,
	stripEnd: (ComposeTypes.Use) -> number,
	notify: (message: string) -> ()
): ComposeTypes.ReadOnlyValue<{ string }>
	local read, Compose, runtime = ctx.read, ctx.Compose, ctx.runtime
	local V2, layoutSize = ctx.types.Vector2, ctx.layoutSize
	local safeOrigin = ctx.observe.AbsolutePosition(safe)
	local rootOrigin = ctx.observe.AbsolutePosition(root)
	local zoneOffset = Compose.formula(function(use: ComposeTypes.Use): number
		return (use(safeOrigin).X - use(rootOrigin).X) / use(safeUnit)
	end)
	local touchControls = if ctx.config.guiService
		then runtime.observe(ctx.config.guiService, "TouchControlsEnabled")
		else nil
	local holding = gameplayHold.held(ctx)
	local resolutions: { [string]: Resolution } = {}
	local resolutionCount = 0
	local function resolved(
		width: number,
		height: number,
		spacing: number,
		list: { resolver.Declared },
		listKey: string,
		band: resolver.Strip?,
		areas: { resolver.Area }?,
		holds: { boolean }?
	): Resolution
		local reserved: { string } = {}
		for _, area in areas or {} do
			table.insert(reserved, `{area.left}:{area.right}:{area.reach}`)
		end
		local key = `{width},{height},{spacing},{if band then `{band.x},{band.y},{band.lanes}` else "-"}|{table.concat(
			reserved,
			";"
		)}|{listKey}|{holds ~= nil}`
		local known = resolutions[key]
		if known then
			return known
		end
		local chosen, down, moved, overflow, packed, colliding, misses =
			resolver.resolve(width, height, spacing, list, band, nil, nil, areas)
		local gaveWay: { [number]: resolver.Miss } = {}
		local trial = list
		local order: { number } = {}
		local function hide(index: number)
			trial = table.clone(trial)
			local hidden = table.clone(trial[index])
			hidden.sizes = {}
			trial[index] = hidden
		end
		for _ = 1, if holds then #list else 0 do
			local pick: number? = nil
			local worst = -math.huge
			for _, index in colliding do
				local rank = trial[index].rank
				if holds and holds[index] and not table.find(order, index) and rank >= worst then
					pick, worst = index, rank
				end
			end
			if pick == nil then
				break
			end
			table.insert(order, pick)
			gaveWay[pick] = misses[pick] or { how = "overlap", by = 0 }
			hide(pick)
			chosen, down, moved, overflow, packed, colliding, misses =
				resolver.resolve(width, height, spacing, trial, band, nil, nil, areas)
		end
		for at = #order - 1, 1, -1 do
			local index = order[at]
			local before = trial
			trial = table.clone(trial)
			trial[index] = list[index]
			local again, low, shift, missed, rows, hits, causes =
				resolver.resolve(width, height, spacing, trial, band, nil, nil, areas)
			if #hits <= #colliding and not table.find(hits, index) then
				chosen, down, moved, overflow, packed, colliding, misses = again, low, shift, missed, rows, hits, causes
				table.remove(order, at)
			else
				trial = before
			end
		end
		if #order > 0 then
			overflow = table.clone(overflow)
			misses = table.clone(misses)
			for _, index in order do
				chosen[index] = 0
				misses[index] = gaveWay[index]
				if not table.find(overflow, index) then
					table.insert(overflow, index)
				end
			end
			table.sort(overflow)
		end
		local made: Resolution = {
			chosen = chosen,
			down = down,
			moved = moved,
			overflow = overflow,
			packed = packed,
			misses = misses,
		}
		if resolutionCount >= RESOLUTIONS then
			table.clear(resolutions)
			resolutionCount = 0
		end
		resolutions[key] = made
		resolutionCount += 1
		return made
	end
	local last: Vector2? = nil
	local placement = Compose.cell<<{ string }>>({}, function(a: { string }, b: { string }): boolean
		local same = #a == #b
		for index, zone in a do
			same = same and zone == b[index]
		end
		return same
	end)
	local stripUnit = if stripGui then ctx.layoutUnit(stripGui) else nil
	local stripSize = if stripGui then layoutSize(stripGui, stripUnit) else nil
	local equalize = rowMatch(ctx, kit, declared, regions, spec.rows, gap)
	local inspect = unfit(
		ctx,
		root,
		regions,
		declared,
		resolved,
		studio,
		distant,
		touchControls,
		holding,
		safeSize,
		safeUnit,
		unfitDetails,
		hiddenDetails,
		later,
		notify
	)
	Compose.watch(function(use: ComposeTypes.Use)
		local extent = use(safeSize) / use(safeUnit)
		local rides = riding(use)
		local list: { resolver.Declared } = {}
		for index, region in regions do
			local entry = declared[region]
			local measured, hangs, hanging = {}, {}, false
			local present = read(entry.authored, use) ~= false and not use(entry.entering)
			for form, observed in entry.sizes do
				local value = if present then use(observed) else V2.zero
				measured[form] = { x = value.X, y = value.Y }
				hangs[form] = use(entry.hangs[form])
				hanging = hanging or hangs[form] > 0
			end
			list[index] = {
				zone = if entry.zone == "action" then use(actionZone) else entry.zone,
				rank = entry.rank,
				mayDrop = entry.mayDrop,
				sizes = measured,
				hangs = if hanging and present then hangs else nil,
				leading = entry.leading,
				trailing = entry.trailing,
				collapses = entry.mayDrop and entry.reveals,
			}
		end
		local strip = if stripSize and rides then use(stripSize) else nil
		if strip and (strip.X <= 0 or strip.Y <= 0) and topbarBand and stripUnit then
			local inset = use(topbarBand)
			strip = V2.new(inset.Width, inset.Height) / use(stripUnit)
		end
		local scale, length = stripScale(use), kit.lengthScale(use)
		local band: resolver.Strip? = if strip
			then {
				x = (strip.X - stripEnd(use)) / scale - stripStart(use, scale),
				y = math.min(strip.Y / scale - ENGINE_MARGIN * length, math.floor(ENGINE_BUTTON * length + 0.5)),
				lanes = stripLanes,
			}
			else nil
		local spacing = kit.spacing(gap, use)
		local listKey = regionsKey(list)
		local holds: { boolean } = {}
		for index, region in regions do
			holds[index] = declared[region].reveal ~= nil and declared[region].zone ~= "topbar"
		end
		local offset = use(zoneOffset)
		local areas: { resolver.Area } = {}
		for _, area in use(touchAreas) do
			table.insert(areas, { left = area.left - offset, right = area.right - offset, reach = area.reach })
		end
		local result = resolved(
			extent.X,
			extent.Y,
			spacing,
			list,
			listKey,
			if band and strip and strip.X > 0 then band else nil,
			areas,
			holds
		)
		local chosen, down, moved, packed = result.chosen, result.down, result.moved, result.packed
		inspect(use, extent, spacing, list, listKey, areas, band, result)
		local before = landed:peek()
		local same = #before == #down
		for index, value in down do
			same = same and before[index] == value
		end
		if not same then
			landed:set(down)
		end
		local stacked = if moved.top > 0 then true else nil
		if root:GetAttribute("FacetTopStacked") ~= stacked then
			root:SetAttribute("FacetTopStacked", stacked)
		end
		local was = shift:peek()
		if
			was.top ~= moved.top
			or was.bottom ~= moved.bottom
			or was.hang ~= moved.hang
			or was.leanTop ~= moved.leanTop
			or was.leanBottom ~= moved.leanBottom
			or not sameLift(was.lift, moved.lift)
		then
			shift:set(moved)
		end
		local wrapped = rows:peek()
		if wrapped.top ~= packed.top or wrapped.bottom ~= packed.bottom then
			rows:set(packed)
		end
		local resized = last ~= nil and last.X > 0 and last ~= extent
		last = extent
		local stripped = band ~= nil and strip ~= nil and strip.X > 0
		local function placed(index: number): string
			local zone = list[index].zone
			if zone == "topbar" and (down[index] or not stripped) then
				return if list[index].trailing then "topRight" else "top"
			end
			return zone
		end
		local filled: { [string]: boolean } = {}
		local empty: { [number]: boolean } = {}
		local occupied: { string } = {}
		for index, entry in list do
			local size = entry.sizes[chosen[index]]
			occupied[index] = ""
			if size and (size.x <= 0 or size.y <= 0) then
				empty[index] = true
			elseif size then
				local home = placed(index)
				filled[home] = true
				if extent.X > 0 and extent.Y > 0 and not (entry.zone == "topbar" and rides and not down[index]) then
					occupied[index] = home
				end
			end
		end
		for index, region in regions do
			declared[region].animate = resized
			declared[region].form:set(chosen[index])
			declared[region].yielding:set(empty[index] == true and filled[placed(index)] == true)
		end
		local spaced = math.floor(kit.spacing(gap, use))
		local sums: { [string]: { x: number, y: number } } = {}
		local unknown: { [string]: boolean } = {}
		for index, entry in list do
			local size = entry.sizes[chosen[index]]
			if size and size.x > 0 and size.y > 0 then
				local home = placed(index)
				local name = titled(home)
				local cell = resolver.CELLS[home]
				local sum = sums[name] or { x = -spaced, y = -spaced }
				sums[name] = sum
				local w, h = math.floor(size.x), math.floor(size.y)
				if entry.zone == "topbar" then
					unknown[name] = true
				elseif cell[1] == 2 and cell[2] ~= 2 then
					sum.x += spaced + w
					sum.y = math.max(sum.y, h)
					local wraps = if cell[2] == 1 then packed.top else packed.bottom
					unknown[name] = unknown[name] or (wraps > 0 and sum.x > math.ceil(wraps))
				else
					sum.x = math.max(sum.x, w)
					sum.y += spaced + h
				end
			end
		end
		local settled: { [string]: Vector2 } = {}
		for name, sum in sums do
			if not unknown[name] and sum.x > 0 and sum.y > 0 then
				settled[name] = V2.new(sum.x, sum.y)
			end
		end
		for name, cell in extents do
			local value = settled[name] or V2.zero
			if cell:peek() ~= value then
				cell:set(value)
			end
		end
		equalize(use, list, chosen, packed, empty, placed)
		placement:set(occupied)
	end)
	return placement
end
