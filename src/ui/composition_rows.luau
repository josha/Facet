--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local layoutKit = require("./layout_kit")
local extentMatch = require("./extent_match")
local Region = require("./composition_region")
local zoneKit = require("./composition_zones")

local SETTLE_PASSES = 30
local SIMILAR_ROW = 0.5

return function(
	ctx: Types.Context,
	kit: layoutKit.Kit,
	declared: { [Instance]: Region.Declared },
	regions: { Frame },
	mode: Types.Input<"fit" | "match">?,
	gap: Types.Input<Types.Space>
): (
	use: ComposeTypes.Use,
	list: { zoneKit.Declared },
	chosen: { number },
	packed: zoneKit.Rows,
	empty: { [number]: boolean },
	placed: (index: number) -> string
) -> ()
	local read, Compose = ctx.read, ctx.Compose
	local heights = extentMatch.new()
	local pulse, settling, lastStep = Compose.cell(0), 0, -1
	local cancelPulse: (() -> ())? = nil
	local lastMins: { [unknown]: number } = {}
	local seenContent: { [unknown]: number } = {}
	Compose.cleanup(function()
		if cancelPulse then
			cancelPulse()
			cancelPulse = nil
		end
	end)
	return function(use, list, chosen, packed, empty, placed)
		local beat = use(pulse)
		local stepping = beat ~= lastStep or kit.frameless()
		lastStep = beat
		local unsettled = false
		local lifts: { [number]: number } = {}
		if read(mode, use) ~= "fit" then
			local spacing = kit.spacing(gap, use)
			for _, edge in { "top", "bottom" } do
				local room = if edge == "top" then packed.top else packed.bottom
				local used = -1
				if edge == "top" then
					for index, entry in list do
						local size = entry.sizes[chosen[index]]
						if entry.zone == "topbar" and placed(index) == "top" and size and not empty[index] then
							used = math.max(used, size.x)
						end
					end
				end
				local line: { number } = {}
				local function close()
					if #line < 2 then
						table.clear(line)
						return
					end
					local members: { unknown } = {}
					local measured: { [unknown]: number } = {}
					local natural: { [unknown]: number } = {}
					for _, index in line do
						local region = regions[index]
						local size = list[index].sizes[chosen[index]].y
						local content = declared[region].contents[chosen[index]]
						local scale = if size > 0 then content.AbsoluteSize.Y / size else 1
						table.insert(members, region)
						measured[region] = size
						local own = kit.intrinsic(content, false, if scale > 0 then scale else 1)
						natural[region] = own
						local before = seenContent[region]
						if before == nil or math.abs(before - own) >= 0.5 then
							settling = 0
						end
						seenContent[region] = own
					end
					table.sort(members, function(a: unknown, b: unknown): boolean
						return natural[a] > natural[b]
					end)
					local matched: { [unknown]: boolean } = {}
					local done = settling >= SETTLE_PASSES
					local steps = stepping and not done
					if steps then
						done = true
					end
					local at = 1
					while at <= #members do
						local lead = natural[members[at]]
						local group: { unknown } = {}
						while at <= #members and natural[members[at]] >= lead * SIMILAR_ROW do
							table.insert(group, members[at])
							at += 1
						end
						if #group < 2 then
							continue
						end
						for _, key in group do
							matched[key] = true
						end
						if steps then
							local mins, settled =
								extentMatch.step(heights, group, measured, natural, if kit.frameless() then 0 else nil)
							for _, key in group do
								lastMins[key] = mins[key]
							end
							done = done and settled
						end
					end
					unsettled = unsettled or not done
					for _, index in line do
						local region = regions[index]
						if not matched[region] then
							extentMatch.forget(heights, region)
							lastMins[region] = nil
							lifts[index] = 0
							continue
						end
						local floor = declared[region].floors[chosen[index]]
						if floor and not floor() and declared[region].lift:peek() > 0 then
							extentMatch.forget(heights, region)
						end
						lifts[index] = lastMins[region] or 0
					end
					table.clear(line)
				end
				for index, entry in list do
					local size = entry.sizes[chosen[index]]
					if entry.zone == edge and size and not empty[index] then
						if used >= 0 and used + spacing + size.x > room + 0.5 then
							close()
							used = -1
						end
						used = if used < 0 then size.x else used + spacing + size.x
						table.insert(line, index)
					end
				end
				close()
			end
		end
		for index, region in regions do
			local value = lifts[index]
			if value == nil then
				extentMatch.forget(heights, region)
				lastMins[region] = nil
				seenContent[region] = nil
			end
			if declared[region].lift:peek() ~= (value or 0) then
				declared[region].lift:set(value or 0)
			end
		end
		if stepping then
			settling += 1
		end
		if unsettled and cancelPulse == nil and settling < SETTLE_PASSES and not kit.frameless() then
			cancelPulse = kit.nextFrame(function()
				cancelPulse = nil
				pulse:set(pulse:peek() + 1)
			end)
		end
	end
end
