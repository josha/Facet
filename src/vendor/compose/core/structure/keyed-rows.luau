--!strict
--!native

local StructureTypes = require "../types"
local Owners = require "../ownership/owner"
local Block = require("../runtime/children").block
local Children = require "../runtime/children"
local Diagnostics = require "../diagnostics"
local Host = require "../host"
local Support = require "./support"
local Types = require "../reactive/types"
local longestIncreasingSubsequence = require "./lis"
local cellModule = require "../reactive/cell"

export type Render<V, K, S> = (value: Types.ReadOnlyValue<V>, second: Types.ReadOnlyValue<S>, key: K) -> Host.Node

export type Collect<V, K, S> = (list: { V }, wanted: number, keys: { K }, seconds: { S }) -> ({ S }, { K }?)

type Entry<V, K, S> = {
	owner: Owners.Owner,
	node: Host.Node,
	value: Types.Value<V>,
	second: Types.Value<S>,
	key: K,
	item: V,
	position: number,
	mark: number,
}

export type Source<V> = StructureTypes.KeyedSource<V>

local function keyedRows<V, K, S>(
	from: Source<V>,
	render: Render<V, K, S>,
	collect: Collect<V, K, S>,
	shared: Types.Value<S>?,
	equals: Types.Equals<S>?,
	keyOf: ((V, number) -> K)?,
	indexSecond: boolean?
): Children.Directive
	local source: Types.Body<{ V }> = Support.sourceOf(from, "keyed", "from")
	local tracks = shared == nil
	local tracksIndex = indexSecond == true

	return function(mountPoint: Children.MountPoint)
		local owner = Support.ownerFor "keyed"
		Support.mountPointOf(mountPoint, "keyed")
		local ordersChildren = mountPoint.ordersChildren
		local entries: { [K]: Entry<V, K, S> } = {}
		local order: { Entry<V, K, S> } = {}
		local matched: { [number]: Entry<V, K, S>? } = {}

		local keys: { K } = {}
		local scratch: { S } = {}
		local seconds: { S } = scratch
		local stale: { number } = {}
		local diffIndices: { number } = {}
		local diffKeys: { K } = {}
		local retainedPositions: { number } = {}
		local retainedTargets: { number } = {}
		local base, count, epoch, depth, passes = 0, 0, 0, 0, 0
		local hadFailure = false

		Owners.own(owner, function()
			for _, entry in entries do
				Block.releaseNode(mountPoint, entry.node)
			end
			table.clear(entries)
			table.clear(order)
			table.clear(matched)
			table.clear(keys)
			table.clear(scratch)
		end)

		local function normalize()
			if base == 0 then
				return
			end
			table.move(order, base + 1, base + count, 1)
			for index = count + 1, base + count do
				order[index] = nil
			end
			for index = 1, count do
				order[index].position = index
			end
			base = 0
		end

		local function reindex(from: number, to: number)
			for index = from, to do
				order[index].position = index
			end
		end

		local function secondValue(index: number): S
			if tracksIndex then
				local value: unknown = index
				local typed: { [number]: S } = seconds
				typed[1] = value
				return typed[1]
			end
			return seconds[index]
		end

		local function setSecond(entry: Entry<V, K, S>, index: number)
			local cell = entry.second
			local cached = cell.cache
			local wanted: S = if tracksIndex then secondValue(index) else seconds[index]
			if cached == nil or (cached.value ~= wanted and not (equals ~= nil and equals(cached.value, wanted))) then
				cell:set(wanted)
			end
		end

		local function mountRow(index: number, itemKey: K, at: number, item: V): Entry<V, K, S>?
			local pass = passes
			local value = cellModule.cell(item)
			local position = if shared ~= nil
				then shared
				else cellModule.cell(if tracksIndex then secondValue(index) else seconds[index])
			local node, rowOwner = Block.mountRow(mountPoint, owner, render, value, position, itemKey, "keyed row", at)
			if passes ~= pass then
				Block.releaseNode(mountPoint, node)
				Owners.dispose(rowOwner)
				return nil
			end
			local entry: Entry<V, K, S> = {
				owner = rowOwner,
				node = node,
				value = value,
				second = position,
				key = itemKey,
				item = item,
				position = 0,
				mark = 0,
			}
			entries[itemKey] = entry
			return entry
		end

		local function duplicate(index: number, earlier: number): never
			return Diagnostics.raise("structure/duplicate-key", "two items in a keyed collection share a key", {
				index = index,
				detail = ("the same key is also used at index %d"):format(earlier),
				contract = "keys identify rows across updates, so they must be unique within one update",
				fix = "pass a keyOf that returns a stable unique id, e.g. function(item) return item.id end",
			})
		end

		local function raiseFailures(failures: { string }?)
			if failures ~= nil then
				hadFailure = true
				if #failures == 1 then
					error(failures[1], 0)
				end
				error(
					("Compose: %d keyed row factories failed:\n  %s"):format(#failures, table.concat(failures, "\n  ")),
					0
				)
			end
			hadFailure = false
		end

		local function release(entry: Entry<V, K, S>)
			Block.releaseNode(mountPoint, entry.node)
			Owners.dispose(entry.owner)
			entries[entry.key] = nil
			entry.position = 0
		end

		local function trimHead(list: { V }, wanted: number, found: number, wantedKeys: { K }): boolean
			if count == 0 or wanted == 0 then
				return false
			end
			local head = entries[wantedKeys[1]]
			if head == nil then
				return false
			end
			local first = head.position
			local drop = first - base - 1
			local kept = count - drop
			if drop <= 0 or kept > wanted or found ~= kept then
				return false
			end
			for index = 2, kept do
				if order[first + index - 1].key ~= wantedKeys[index] then
					return false
				end
			end
			for at = base + 1, base + drop do
				release(order[at])
				order[at] = nil
			end
			base += drop
			count = kept
			for index = 1, kept do
				local entry = order[base + index]
				local item = list[index]
				if entry.item ~= item then
					entry.item = item
					entry.value:set(item)
				end
				if tracks then
					setSecond(entry, index)
				end
			end
			local pass = passes
			local failures: { string }? = nil
			for index = kept + 1, wanted do
				local itemKey = wantedKeys[index]
				local ok, made = pcall(mountRow, index, itemKey, count + 1, list[index])
				if passes ~= pass then
					return true
				end
				if ok and made ~= nil then
					count += 1
					local at = base + count
					order[at] = made
					made.position = at
				elseif not ok then
					local collected: { string } = failures or {}
					failures = collected
					table.insert(collected, tostring(made))
				end
			end
			if base > count then
				normalize()
			end
			raiseFailures(failures)
			return true
		end

		local function reconcile(use: Types.Use)
			passes += 1
			local pass = passes
			local list = source(use)
			local wanted = #list
			local previousCount = count
			if wanted == 0 then
				if previousCount > 0 then
					for at = base + 1, base + previousCount do
						local existing = order[at]
						Block.releaseNode(mountPoint, existing.node)
						Owners.dispose(existing.owner)
						order[at] = nil
					end
					table.clear(entries)
					base, count = 0, 0
				end
				hadFailure = false
				return
			end
			if not ordersChildren and not hadFailure and wanted == previousCount and tracksIndex then
				local rows, offset, byKey = order, base, entries
				local staleCount, diffCount = 0, 0
				if keyOf ~= nil then
					if offset == 0 then
						for index = 1, wanted do
							local entry = rows[index]
							local item = list[index]
							local itemKey = keyOf(item, index)
							local existingKey = entry.key
							if
								existingKey == itemKey
								and (type(existingKey) ~= "table" or rawequal(existingKey, itemKey))
							then
								if entry.item ~= item then
									staleCount += 1
									stale[staleCount] = index
								end
							else
								diffCount += 1
								diffIndices[diffCount] = index
								diffKeys[diffCount] = itemKey
							end
						end
					else
						for index = 1, wanted do
							local entry = rows[offset + index]
							local item = list[index]
							local itemKey = keyOf(item, index)
							local existingKey = entry.key
							if
								existingKey == itemKey
								and (type(existingKey) ~= "table" or rawequal(existingKey, itemKey))
							then
								if entry.item ~= item then
									staleCount += 1
									stale[staleCount] = index
								end
							else
								diffCount += 1
								diffIndices[diffCount] = index
								diffKeys[diffCount] = itemKey
							end
						end
					end
				else
					local _, returnedKeys = collect(list, wanted, keys, scratch)
					local wantedKeys = returnedKeys or keys
					for index = 1, wanted do
						local entry = rows[offset + index]
						local item = list[index]
						local itemKey = wantedKeys[index]
						local existingKey = entry.key
						if
							existingKey == itemKey
							and (type(existingKey) ~= "table" or rawequal(existingKey, itemKey))
						then
							if entry.item ~= item then
								staleCount += 1
								stale[staleCount] = index
							end
						else
							diffCount += 1
							diffIndices[diffCount] = index
							diffKeys[diffCount] = itemKey
						end
					end
				end
				if diffCount == 0 then
					for at = 1, staleCount do
						local index = stale[at]
						local entry = rows[offset + index]
						local item = list[index]
						entry.item = item
						entry.value:set(item)
					end
					return
				end
				if diffCount == 2 then
					local i1, i2 = diffIndices[1], diffIndices[2]
					local e1, e2 = rows[offset + i1], rows[offset + i2]
					if rawequal(e1.key, diffKeys[2]) and rawequal(e2.key, diffKeys[1]) then
						for at = 1, staleCount do
							local index = stale[at]
							local entry = rows[offset + index]
							local item = list[index]
							entry.item = item
							entry.value:set(item)
						end
						rows[offset + i1] = e2
						rows[offset + i2] = e1
						e2.position = offset + i1
						e1.position = offset + i2
						local item1, item2 = list[i1], list[i2]
						if e2.item ~= item1 then
							e2.item = item1
							e2.value:set(item1)
						end
						if e1.item ~= item2 then
							e1.item = item2
							e1.value:set(item2)
						end
						if tracks then
							setSecond(e2, i1)
							setSecond(e1, i2)
						end
						return
					end
				end
				local mark = epoch + 1
				epoch = mark + diffCount + 1
				for d = 1, diffCount do
					rows[offset + diffIndices[d]].mark = mark
				end
				local allMoved = true
				for d = 1, diffCount do
					local target = byKey[diffKeys[d]]
					if target ~= nil and target.mark == mark then
						target.mark = mark + 1
						matched[d] = target
					else
						allMoved = false
						break
					end
				end
				if allMoved then
					for at = 1, staleCount do
						local index = stale[at]
						local entry = rows[offset + index]
						local item = list[index]
						entry.item = item
						entry.value:set(item)
					end
					for d = 1, diffCount do
						local index = diffIndices[d]
						local entry = assert(matched[d])
						rows[offset + index] = entry
						entry.position = offset + index
						local item = list[index]
						if entry.item ~= item then
							entry.item = item
							entry.value:set(item)
						end
						if tracks then
							setSecond(entry, index)
						end
					end
					return
				end
			elseif not ordersChildren and not hadFailure and wanted == previousCount - 1 and tracksIndex then
				local rows, offset = order, base
				local staleCount = 0
				local removedIndex = previousCount
				local singleRemoval = true
				if keyOf ~= nil then
					local index = 1
					while index <= wanted do
						local entry = rows[offset + index]
						local item = list[index]
						local itemKey = keyOf(item, index)
						local existingKey = entry.key
						if
							existingKey == itemKey
							and (type(existingKey) ~= "table" or rawequal(existingKey, itemKey))
						then
							if entry.item ~= item then
								staleCount += 1
								stale[staleCount] = index
							end
							index += 1
						else
							removedIndex = index
							local shifted = rows[offset + index + 1]
							local shiftedKey = shifted.key
							if
								shiftedKey == itemKey
								and (type(shiftedKey) ~= "table" or rawequal(shiftedKey, itemKey))
							then
								index += 1
								while index <= wanted do
									local nextEntry = rows[offset + index + 1]
									local nextItem = list[index]
									local nextKey = keyOf(nextItem, index)
									local nextExisting = nextEntry.key
									if
										nextExisting == nextKey
										and (type(nextExisting) ~= "table" or rawequal(nextExisting, nextKey))
									then
										index += 1
									else
										singleRemoval = false
										break
									end
								end
							else
								singleRemoval = false
							end
							break
						end
					end
				else
					local _, returnedKeys = collect(list, wanted, keys, scratch)
					local wantedKeys = returnedKeys or keys
					local index = 1
					while index <= wanted do
						local entry = rows[offset + index]
						local item = list[index]
						local itemKey = wantedKeys[index]
						local existingKey = entry.key
						if
							existingKey == itemKey
							and (type(existingKey) ~= "table" or rawequal(existingKey, itemKey))
						then
							if entry.item ~= item then
								staleCount += 1
								stale[staleCount] = index
							end
							index += 1
						else
							removedIndex = index
							local shifted = rows[offset + index + 1]
							local shiftedKey = shifted.key
							if
								shiftedKey == itemKey
								and (type(shiftedKey) ~= "table" or rawequal(shiftedKey, itemKey))
							then
								index += 1
								while index <= wanted do
									local nextEntry = rows[offset + index + 1]
									local nextKey = wantedKeys[index]
									local nextExisting = nextEntry.key
									if
										nextExisting == nextKey
										and (type(nextExisting) ~= "table" or rawequal(nextExisting, nextKey))
									then
										index += 1
									else
										singleRemoval = false
										break
									end
								end
							else
								singleRemoval = false
							end
							break
						end
					end
				end
				if singleRemoval then
					for at = 1, staleCount do
						local index = stale[at]
						local entry = rows[offset + index]
						local item = list[index]
						entry.item = item
						entry.value:set(item)
					end
					release(rows[offset + removedIndex])
					if removedIndex <= wanted then
						table.move(rows, offset + removedIndex + 1, offset + previousCount, offset + removedIndex)
						for index = removedIndex, wanted do
							local entry = rows[offset + index]
							entry.position = offset + index
							local item = list[index]
							if entry.item ~= item then
								entry.item = item
								entry.value:set(item)
							end
							if tracks then
								setSecond(entry, index)
							end
						end
					end
					rows[offset + previousCount] = nil
					count = wanted
					return
				end
			end

			local returnedSeconds, returnedKeys = collect(list, wanted, keys, scratch)
			seconds = returnedSeconds
			local wantedKeys: { K } = if returnedKeys ~= nil then returnedKeys else keys
			if wantedKeys == keys then
				for index = #keys, wanted + 1, -1 do
					keys[index] = nil
				end
			end
			if not tracksIndex then
				for index = #scratch, wanted + 1, -1 do
					scratch[index] = nil
				end
			end

			if previousCount == 0 and not ordersChildren then
				local seen: { [K]: number } = {}
				for index = 1, wanted do
					local itemKey = wantedKeys[index]
					local earlier = seen[itemKey]
					if earlier ~= nil then
						duplicate(index, earlier)
					end
					seen[itemKey] = index
				end
				local failures: { string }? = nil
				local live = 0
				for index = 1, wanted do
					local ok, made = pcall(mountRow, index, wantedKeys[index], live + 1, list[index])
					if passes ~= pass then
						return
					end
					if not ok then
						local collected: { string } = failures or {}
						failures = collected
						table.insert(collected, tostring(made))
						continue
					end
					live += 1
					local mounted = assert(made)
					order[live] = mounted
					mounted.position = live
				end
				count = live
				raiseFailures(failures)
				return
			end

			local mark = epoch + 1
			epoch = mark + wanted
			table.clear(matched)
			local changed = 0
			local rows, wantedSeconds, offset = order, seconds, base
			local prefix, staleCount = 0, 0
			local shared = math.min(previousCount, wanted)
			while prefix < shared do
				local entry = rows[offset + prefix + 1]
				if not rawequal(entry.key, wantedKeys[prefix + 1]) then
					break
				end
				prefix += 1
				entry.mark = mark + prefix
				if
					entry.item ~= list[prefix]
					or (
						tracks
						and (not tracksIndex or hadFailure)
						and (
							entry.second.cache == nil
							or entry.second.cache.value
								~= (if tracksIndex then secondValue(prefix) else wantedSeconds[prefix])
						)
					)
				then
					staleCount += 1
					stale[staleCount] = prefix
				end
			end
			local oldEnd, newEnd = previousCount, wanted
			while oldEnd > prefix and newEnd > prefix and rawequal(rows[offset + oldEnd].key, wantedKeys[newEnd]) do
				local entry = rows[offset + oldEnd]
				entry.mark = mark + newEnd
				oldEnd -= 1
				newEnd -= 1
			end
			local suffixCount = wanted - newEnd
			local found = prefix + suffixCount
			local fresh: { [K]: number }? = nil
			local byKey, picked = entries, matched
			if ordersChildren then
				for index = newEnd + 1, wanted do
					picked[index] = rows[offset + index - (newEnd - oldEnd)]
				end
			end
			for index = prefix + 1, newEnd do
				local item = list[index]
				local itemKey = wantedKeys[index]
				local same = if index <= oldEnd then rows[offset + index] else nil
				if same ~= nil and rawequal(same.key, itemKey) then
					same.mark = mark + index
					found += 1
					if ordersChildren then
						picked[index] = same
					elseif
						same.item ~= item
						or (
							tracks
							and (not tracksIndex or hadFailure)
							and (
								same.second.cache == nil
								or same.second.cache.value
									~= (if tracksIndex then secondValue(index) else wantedSeconds[index])
							)
						)
					then
						changed += 1
						picked[changed] = same
					end
					continue
				end
				local entry = byKey[itemKey]
				if entry ~= nil then
					local at = entry.position - offset
					if entry.mark >= mark then
						local other = entry.mark - mark
						if index > other then
							duplicate(index, other)
						else
							duplicate(other, index)
						end
					end
					entry.mark = mark + index
					found += 1
					if ordersChildren then
						picked[index] = entry
					elseif
						at ~= index
						or entry.item ~= item
						or (
							tracks
							and (not tracksIndex or hadFailure)
							and (
								entry.second.cache == nil
								or entry.second.cache.value
									~= (if tracksIndex then secondValue(index) else wantedSeconds[index])
							)
						)
					then
						changed += 1
						picked[changed] = entry
					end
				else
					local added = fresh or {}
					fresh = added
					local earlier = added[itemKey]
					if earlier ~= nil then
						duplicate(index, earlier)
					end
					added[itemKey] = index
				end
			end
			for at = 1, staleCount do
				local index = stale[at]
				local entry = order[base + index]
				local item = list[index]
				if entry.item ~= item then
					entry.item = item
					entry.value:set(item)
				end
				if tracks then
					setSecond(entry, index)
				end
			end
			if not ordersChildren and fresh == nil and wanted == previousCount then
				for index = newEnd + 1, wanted do
					local entry = order[base + index]
					local item = list[index]
					if entry.item ~= item then
						entry.item = item
						entry.value:set(item)
					end
					if tracks then
						setSecond(entry, index)
					end
				end
				for at = 1, changed do
					local entry = assert(matched[at])
					local index = entry.mark - mark
					local item = list[index]
					if entry.item ~= item then
						entry.item = item
						entry.value:set(item)
					end
					if tracks then
						setSecond(entry, index)
					end
					order[base + index] = entry
					entry.position = base + index
				end
				hadFailure = false
				return
			end
			if trimHead(list, wanted, found, wantedKeys) then
				return
			end
			normalize()

			local shift = newEnd - oldEnd

			for index = newEnd + 1, wanted do
				local entry = order[index - shift]
				local item = list[index]
				if entry.item ~= item then
					entry.item = item
					entry.value:set(item)
				end
				if tracks then
					setSecond(entry, index)
				end
			end
			if prefix == wanted and previousCount == wanted then
				return
			end

			local removedAny = false
			if found < previousCount then
				for index = prefix + 1, oldEnd do
					local existing = order[index]
					if existing.mark < mark then
						release(existing)
						removedAny = true
					end
				end
			end
			if not ordersChildren then
				local live = prefix
				local failures: { string }? = nil
				if fresh == nil and newEnd == prefix then
					for index = newEnd + 1, wanted do
						local entry = order[index - shift]
						live += 1
						order[live] = entry
						entry.position = live
					end
					for index = #order, live + 1, -1 do
						order[index] = nil
					end
					count = live
					return
				end
				if shift > 0 and suffixCount > 0 then
					table.move(order, oldEnd + 1, previousCount, newEnd + 1)
				end
				for index = prefix + 1, newEnd do
					local itemKey = wantedKeys[index]
					local entry = entries[itemKey]
					if entry == nil then
						local ok, made = pcall(mountRow, index, itemKey, live + 1, list[index])
						if passes ~= pass then
							return
						end
						if not ok then
							local collected: { string } = failures or {}
							failures = collected
							table.insert(collected, tostring(made))
							continue
						end
						entry = made
					else
						local item = list[index]
						if entry.item ~= item then
							entry.item = item
							entry.value:set(item)
						end
						if tracks then
							setSecond(entry, index)
						end
					end
					live += 1
					local mounted = assert(entry)
					if mounted.position ~= live then
						order[live] = mounted
						mounted.position = live
					end
				end
				if suffixCount > 0 then
					local suffixStart = if shift > 0 then newEnd + 1 else oldEnd + 1
					if live + 1 ~= suffixStart then
						table.move(order, suffixStart, suffixStart + suffixCount - 1, live + 1)
					end
					for offsetIndex = 1, suffixCount do
						local at = live + offsetIndex
						order[at].position = at
					end
					live += suffixCount
				end
				for index = #order, live + 1, -1 do
					order[index] = nil
				end
				count = live
				raiseFailures(failures)
				return
			end
			if removedAny then
				local live = prefix
				local was = #order
				for index = prefix + 1, was do
					local existing = order[index]
					if existing.position ~= 0 then
						live += 1
						order[live] = existing
						existing.position = live
					end
				end
				for index = was, live + 1, -1 do
					order[index] = nil
				end
			end

			local retained = 0
			local previousPosition = 0
			local ordered = true
			for index = prefix + 1, newEnd do
				local entry = matched[index]
				if entry ~= nil then
					local item = list[index]
					if entry.item ~= item then
						entry.item = item
						entry.value:set(item)
					end
					if tracks then
						setSecond(entry, index)
					end
					local at = entry.position
					retained += 1
					if at < previousPosition then
						ordered = false
					end
					previousPosition = at
					retainedPositions[retained] = at
					retainedTargets[retained] = index
				end
			end

			local middle = newEnd - prefix
			if ordered and retained == middle and not removedAny and previousCount == wanted then
				return
			end
			if not ordered and retained == middle and previousCount == wanted then
				local first, last = order[prefix + 1], order[newEnd]
				local index = prefix + 2
				if matched[prefix + 1] == last and matched[newEnd] == first then
					while index < newEnd and matched[index] == order[index] do
						index += 1
					end
					if index >= newEnd then
						order[prefix + 1], order[newEnd] = last, first
						last.position, first.position = prefix + 1, newEnd
						mountPoint.moveTo(last.node, prefix + 1)
						if middle > 2 then
							mountPoint.moveTo(first.node, newEnd)
						end
						return
					end
				end
			end

			local stays: { number }? = nil
			if not ordered then
				stays = longestIncreasingSubsequence(retainedPositions, retained)
			end

			local failures: { string }? = nil
			if stays == nil then
				local live = prefix
				for index = prefix + 1, newEnd do
					local entry = matched[index]
					live += 1

					if entry == nil then
						local ok, made = pcall(mountRow, index, wantedKeys[index], live, list[index])
						if passes ~= pass then
							return
						end
						if not ok then
							local collected: { string } = failures or {}
							failures = collected
							table.insert(collected, tostring(made))
							live -= 1
							continue
						end
						table.insert(order, live, assert(made))
						reindex(live, #order)
					elseif retained < middle and order[live] ~= entry then
						local from = entry.position
						table.remove(order, from)
						table.insert(order, live, entry)
						reindex(math.min(from, live), math.max(from, live))
					else
						order[live] = entry
						entry.position = live
					end
				end
				for index = #order, live + wanted - newEnd + 1, -1 do
					order[index] = nil
				end
			else
				local following = matched[newEnd + 1]
				local anchor: Entry<V, K, S>? = if newEnd < wanted then following else nil
				local staying = 1
				for index = newEnd, prefix + 1, -1 do
					local entry = matched[index]

					local anchorLive = if anchor ~= nil then anchor.position else #order + 1

					if entry == nil then
						local ok, made = pcall(mountRow, index, wantedKeys[index], anchorLive, list[index])
						if passes ~= pass then
							return
						end
						if not ok then
							local collected: { string } = failures or {}
							failures = collected
							table.insert(collected, tostring(made))
							continue
						end
						local mounted = assert(made)
						table.insert(order, anchorLive, mounted)
						reindex(anchorLive, #order)
						entry = mounted
					elseif index ~= retainedTargets[stays[staying]] then
						local from = entry.position
						table.remove(order, from)
						local destination = if from < anchorLive then anchorLive - 1 else anchorLive
						table.insert(order, destination, entry)
						reindex(math.min(from, destination), math.max(from, destination))
						mountPoint.moveTo(entry.node, destination)
					else
						staying += 1
					end
					anchor = entry
				end
			end
			count = #order
			raiseFailures(failures)
		end
		Owners.watch(owner, function(use)
			depth += 1
			local outerKeys, outerMatched, outerScratch, outerSeconds = keys, matched, scratch, seconds
			if depth > 1 then
				keys, matched, scratch = {}, {}, {}
			end
			local ok, failure: unknown = pcall(reconcile, use)
			keys, matched, scratch, seconds = outerKeys, outerMatched, outerScratch, outerSeconds
			depth -= 1
			if not ok then
				error(failure, 0)
			end
		end)
	end
end

return keyedRows
