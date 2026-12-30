--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local resolver = require("./composition_resolve")
local Region = require("./composition_region")

export type Resolution = {
	chosen: { number },
	down: { boolean },
	moved: resolver.Shift,
	overflow: { number },
	packed: resolver.Rows,
	misses: { [number]: resolver.Miss },
}

type Notify = (message: string) -> ()
type Resolved = (
	width: number,
	height: number,
	spacing: number,
	list: { resolver.Declared },
	listKey: string,
	band: resolver.Strip?,
	areas: { resolver.Area }?,
	holds: { boolean }?
) -> Resolution

local PHONES: { { X: number, Y: number } } = { { X = 358, Y = 812 }, { X = 812, Y = 358 } }
local SCREENS: { { X: number, Y: number } } = {
	PHONES[1],
	PHONES[2],
	{ X = 448, Y = 298 },
	{ X = 536, Y = 288 },
	{ X = 298, Y = 448 },
	{ X = 328, Y = 608 },
	{ X = 594, Y = 858 },
	{ X = 788, Y = 1148 },
}
local TABLET = 500
local CONTENT = 4
local STICK_REACH, JUMP_REACH, JUMP_INSET, JUMP_SIZE = 111, 132, 60, 72

local function real(miss: resolver.Miss?): boolean
	return miss ~= nil and miss.how ~= "gap"
end

local function told(miss: resolver.Miss, neighbor: string?): string
	local by = math.ceil(miss.by)
	if miss.how == "overlap" then
		return `overlaps {neighbor or "another region"} by {by} px`
	elseif miss.how == "screen" then
		return `goes {by} px past the screen`
	elseif miss.how == "controls" then
		return `goes {by} px under the touch controls`
	elseif miss.how == "strip" then
		return `is {by} px too large for the top bar`
	end
	return if neighbor then `is {by} px too close to {neighbor}` else "is too large for its lane"
end

local function phoneControls(phone: { X: number, Y: number }): { resolver.Area }
	local stick = if phone.X > phone.Y then phone.X * 0.4 else phone.X
	return {
		{ left = 0, right = stick, reach = STICK_REACH },
		{ left = phone.X - JUMP_INSET - JUMP_SIZE, right = phone.X - JUMP_INSET, reach = JUMP_REACH },
	}
end

return function(
	ctx: Types.Context,
	root: GuiObject,
	regions: { Frame },
	declared: { [Instance]: Region.Declared },
	resolved: Resolved,
	studio: boolean,
	distant: (ComposeTypes.Use) -> boolean,
	touchControls: ComposeTypes.ReadOnlyValue<unknown>?,
	holding: ComposeTypes.ReadOnlyValue<boolean>,
	safeSize: ComposeTypes.ReadOnlyValue<Vector2>,
	safeUnit: ComposeTypes.ReadOnlyValue<number>,
	unfitDetails: StringValue,
	hiddenDetails: StringValue,
	later: ComposeTypes.Scheduler,
	notify: Notify
)
	local warned: { [Frame]: boolean } = {}
	local overflowing: { [Frame]: boolean } = {}
	local streaks: { [Frame]: number } = {}
	local landedNow: { [Frame]: boolean } = {}
	local landWarned: { [Frame]: boolean } = {}
	local function note(details: StringValue, text: string)
		if details.Value ~= text then
			details.Value = text
		end
	end
	local function flag(name: string, on: boolean)
		local value = if on then true else nil
		if root:GetAttribute(name) ~= value then
			root:SetAttribute(name, value)
		end
	end
	local function nameOf(index: number?): string?
		return if index then regions[index].Name else nil
	end
	local function hidden(
		size: { X: number, Y: number },
		at: Resolution,
		controls: { resolver.Area }?,
		list: { resolver.Declared },
		spacing: number
	): string?
		local names: { string } = {}
		for index, region in regions do
			local sizes = list[index].sizes
			local least = sizes[#sizes]
			if
				at.chosen[index] ~= 0
				or declared[region].reveals
				or least == nil
				or least.x < CONTENT
				or least.y < CONTENT
			then
				continue
			end
			local frozen: { resolver.Declared } = {}
			for other, entry in list do
				local form = if other == index then #sizes else at.chosen[other]
				local copy = table.clone(entry)
				copy.sizes = if form > 0 then { entry.sizes[form] } else {}
				copy.hangs = if form > 0 and entry.hangs then { entry.hangs[form] or 0 } else nil
				copy.mayDrop, copy.collapses = false, nil
				frozen[other] = copy
			end
			local _, _, _, _, _, _, misses = resolver.resolve(size.X, size.Y, spacing, frozen, nil, nil, nil, controls)
			local miss = misses[index]
			local why = if miss then `: {told(miss, nameOf(miss.other))}` else ""
			table.insert(names, `{region.Name} ({math.ceil(least.x)} by {math.ceil(least.y)}{why})`)
		end
		return if #names > 0 then table.concat(names, ", ") else nil
	end
	local function misfits(
		width: number,
		missed: { number },
		misses: { [number]: resolver.Miss },
		everyMiss: boolean,
		list: { resolver.Declared }
	): { string }
		local names: { string } = {}
		local notes: { string } = {}
		local paired: { [string]: boolean } = {}
		for _, index in missed do
			local miss = misses[index]
			if not everyMiss and not real(miss) then
				continue
			end
			local name, neighbor = regions[index].Name, if miss then nameOf(miss.other) else nil
			table.insert(names, name)
			if miss and not (neighbor and paired[`{neighbor}/{name}`]) then
				paired[`{name}/{neighbor}`] = true
				table.insert(notes, `{name} {told(miss, neighbor)}`)
			end
		end
		local note = if #notes > 0 then ` ({table.concat(notes, ", ")})` else ""
		for index, region in regions do
			local entry = declared[region]
			local full = list[index].sizes[1]
			local opens = entry.reveals and (entry.mayDrop or #entry.contents > 1)
			if opens and full and full.x > width and not table.find(names, region.Name) then
				table.insert(names, region.Name)
			end
		end
		if #names > 0 then
			names[#names] ..= note
		end
		return names
	end
	return function(
		use: ComposeTypes.Use,
		extent: Vector2,
		spacing: number,
		list: { resolver.Declared },
		listKey: string,
		areas: { resolver.Area },
		band: resolver.Strip?,
		result: Resolution
	)
		local overflow, down = result.overflow, result.down
		local unfit: { string } = {}
		local absent: { string } = {}
		local here = misfits(extent.X, overflow, result.misses, true, list)
		local tight = #here > 0 and #here == #overflow
		for _, index in overflow do
			tight = tight and not real(result.misses[index])
		end
		local hiddenNow = if studio then hidden(extent, result, areas, list, spacing) else nil
		if hiddenNow then
			table.insert(absent, `{math.floor(extent.X)} by {math.floor(extent.Y)} now: {hiddenNow}`)
		end
		if #here > 0 then
			table.insert(unfit, `{math.floor(extent.X)} by {math.floor(extent.Y)} now: {table.concat(here, ", ")}`)
		end
		if not distant(use) then
			local observed = touchControls
			local shown = if observed then use(observed) ~= false or use(holding) else true
			for _, phone in if studio then SCREENS else PHONES do
				if extent.X > phone.X or extent.Y > phone.Y then
					local controls = if shown and math.min(phone.X, phone.Y) < TABLET then phoneControls(phone) else nil
					local there = resolved(phone.X, phone.Y, spacing, list, listKey, nil, controls)
					local names = misfits(phone.X, there.overflow, there.misses, false, list)
					local gone = if studio then hidden(phone, there, controls, list, spacing) else nil
					if gone then
						table.insert(absent, `{phone.X} by {phone.Y}: {gone}`)
					end
					if #names > 0 then
						tight = false
						table.insert(
							unfit,
							`{math.floor(phone.X)} by {math.floor(phone.Y)}: {table.concat(names, ", ")}`
						)
					end
				end
			end
		end
		note(unfitDetails, table.concat(unfit, "; "))
		note(hiddenDetails, table.concat(absent, "; "))
		flag("FacetUnfitGapOnly", tight)
		flag("FacetUnfit", #unfit > 0)
		local still: { [Frame]: boolean } = {}
		for _, index in overflow do
			local region = regions[index]
			local miss = result.misses[index]
			if not miss or miss.how == "gap" then
				continue
			end
			local cause = `it {told(miss, nameOf(miss.other))}`
			still[region] = true
			if not overflowing[region] and not warned[region] then
				local streak = (streaks[region] or 0) + 1
				streaks[region] = streak
				later.after(2, function()
					if overflowing[region] and streaks[region] == streak and not warned[region] then
						warned[region] = true
						local size = safeSize:peek() / safeUnit:peek()
						notify(
							`Facet Composition: Region '{region.Name}' does not fit {math.floor(size.X)} by {math.floor(
								size.Y
							)} even at its last form and nothing else can give way: {cause}. Give it a smaller form or a higher rank number, or mayDrop = true when the player can miss it`
						)
					end
				end)
			end
		end
		local fallen: { [Frame]: boolean } = {}
		for index, region in regions do
			local entry = list[index]
			local least = entry.sizes[#entry.sizes]
			if
				studio
				and band
				and band.x > 0
				and down[index]
				and (entry.leading or entry.trailing)
				and least
				and least.x > 0
			then
				fallen[region] = true
				if not landedNow[region] and not landWarned[region] then
					later.after(2, function()
						if landedNow[region] and not landWarned[region] then
							landWarned[region] = true
							notify(
								`Facet Composition: Region '{region.Name}' ({math.ceil(least.x)} by {math.ceil(least.y)} at its last form) does not fit the free part of the Roblox top bar ({math.floor(
									band.x
								)} by {math.floor(band.y)}), so it moved below the bar. Give it a smaller form or fewer neighbors in the bar`
							)
						end
					end)
				end
			end
		end
		landedNow = fallen
		overflowing = still
	end
end
