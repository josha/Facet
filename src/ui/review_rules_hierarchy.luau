--!strict
--!native
local Types = require("./review_types")
local Scene = require("./review_rules_scene")

type ReviewElement = Types.ReviewElement

local clean, quote, distance, area, median = Scene.clean, Scene.quote, Scene.distance, Scene.area, Scene.median
local isPlate, append, inRegion, textOf, contentOf =
	Scene.isPlate, Scene.append, Scene.inRegion, Scene.textOf, Scene.contentOf

local SEPARATORS = { " · ", " • ", " | ", " / ", " – " }

local function split(line: string): { string }
	local text = " " .. line .. " "
	local parts: { string } = {}
	local start, position = 1, 1
	while true do
		local found: number?, finish: number?, separator: string? = nil, nil, nil
		for _, candidate in SEPARATORS do
			local i, j = string.find(text, candidate, position, true)
			if i ~= nil and j ~= nil and (found == nil or i < found) then
				found, finish, separator = i, j, candidate
			end
		end
		if found == nil or finish == nil then
			break
		end
		local first, last = assert(found), assert(finish)
		local before = string.sub(text, first - 1, first - 1)
		local after = string.sub(text, last + 1, last + 1)
		local range = (separator == " / " or separator == " – ")
			and string.match(before, "%d") ~= nil
			and string.match(after, "%d") ~= nil
		if not range then
			table.insert(parts, string.sub(text, start, first - 1))
			start = last + 1
		end
		position = last + 1
	end
	table.insert(parts, string.sub(text, start))
	local kept: { string } = {}
	for _, part in parts do
		local trimmed = string.gsub(string.gsub(part, "^%s+", ""), "%s+$", "")
		if trimmed ~= "" then
			table.insert(kept, trimmed)
		end
	end
	return kept
end

local function lines(content: string): { string }
	local plain = string.gsub(content, "<[^>]+>", "")
	local found: { string } = {}
	for line in string.gmatch(plain .. "\n", "([^\n]*)\n") do
		local item = string.gsub(string.gsub(line, "%s+", " "), "^ ", "")
		item = string.gsub(item, "^[•·%-%*] ", "")
		item = string.gsub(item, " $", "")
		if item ~= "" then
			table.insert(found, item)
		end
	end
	return found
end

local function segments(content: string): { string }
	local found = lines(content)
	if #found ~= 1 then
		return if #found == 0 then {} else { content }
	end
	return split(found[1])
end

local function numbers(content: string): { number }
	local found: { number } = {}
	local rest = string.gsub(content, "%d+:%d+[:%d%.]*", function(time: string): string
		table.insert(found, if string.find(time, "[1-9]") then 1 else 0)
		return " "
	end)
	for token in string.gmatch(rest, "%d[%d,]*%.?%d*") do
		local value = tonumber((string.gsub(token, ",", "")))
		if value ~= nil then
			table.insert(found, value)
		end
	end
	return found
end

local function review(scene: Scene.Scene): { number }
	local prepared = scene.prepared
	local add = scene.add
	local ancestorWhere = scene.prepared.ancestorWhere
	local texts = scene.prepared.texts
	local sizes: { number } = {}
	local distinct: { number } = {}
	for _, element in texts do
		local size = textOf(element).size
		table.insert(sizes, size)
		if not table.find(distinct, size) then
			table.insert(distinct, size)
		end
	end
	table.sort(distinct)
	local common = median(sizes)

	for _, element in texts do
		local content = contentOf(element)
		if #content > 120 or #lines(textOf(element).content) ~= 1 then
			continue
		end
		local parts = segments(content)
		if #parts < 2 then
			continue
		end
		local digits = false
		for _, part in parts do
			if string.find(part, "%d") then
				digits = true
			end
		end
		if digits then
			local region = ancestorWhere(element, inRegion)
			local leads = region ~= nil
			if region then
				for _, other in prepared.descendantTexts(region) do
					if textOf(other).size > textOf(element).size then
						leads = false
						break
					end
				end
			end
			if leads then
				add("joined-facts", "high", element, "%s joins %d facts and leads a HUD region", quote(content), #parts)
			else
				add("joined-facts", "medium", element, "%s joins %d facts", quote(content), #parts)
			end
		elseif #parts >= 3 then
			add("joined-facts", "low", element, "%s joins %d phrases", quote(content), #parts)
		end
	end

	local numeric: { ReviewElement } = {}
	for _, element in texts do
		local content = contentOf(element)
		if #content <= 60 and string.find(content, "%d") then
			table.insert(numeric, element)
		end
	end
	if #numeric >= 3 then
		local largest, heavy = 0, false
		for _, element in numeric do
			local text = textOf(element)
			largest = math.max(largest, text.size)
			heavy = heavy or text.bold
		end
		if largest <= common and not heavy then
			add(
				"numbers-unemphasized",
				"medium",
				numeric[1],
				"%d texts carry numbers; the largest is %g px, the common size is %g px",
				#numeric,
				largest,
				common
			)
		end
	end

	if #texts >= 5 and common > 0 then
		local largest: ReviewElement = texts[1]
		for _, element in texts do
			if textOf(element).size > textOf(largest).size then
				largest = element
			end
		end
		local ratio = textOf(largest).size / common
		if ratio < 1.35 then
			add(
				"flat-hierarchy",
				"medium",
				largest,
				"the largest text %s is %.2f times the common size",
				quote(contentOf(largest)),
				ratio
			)
		end
	end

	local groups: { [number]: { ReviewElement } } = {}
	for _, element in texts do
		local plate = prepared.plateOf(element)
		append(groups, if plate then plate.index else 0, element)
	end
	for key, list in groups do
		if key == 0 or #list < 3 then
			continue
		end
		local top = 0
		for _, element in list do
			top = math.max(top, textOf(element).size)
		end
		local rest: { number } = {}
		for _, element in list do
			local size = textOf(element).size
			if size < 0.92 * top then
				table.insert(rest, size)
			end
		end
		if #rest == 0 or top < 1.25 * median(rest) then
			continue
		end
		local peaks: { ReviewElement } = {}
		local seen: { [string]: boolean } = {}
		local slots: { [string]: { [number]: boolean } } = {}
		for _, element in list do
			local content = contentOf(element)
			if textOf(element).size < 0.92 * top or seen[content] then
				continue
			end
			seen[content] = true
			local parent = prepared.parentOf(element) or 0
			local holder = prepared.byIndex[parent]
			local slot = element.class .. "|" .. tostring(textOf(element).size)
			if holder ~= nil then
				slot ..= ("|%d|%d|%d|%d"):format(
					math.floor((element.rect.x - holder.rect.x) / 4 + 0.5),
					math.floor((element.rect.y - holder.rect.y) / 4 + 0.5),
					math.floor(holder.rect.width / 4 + 0.5),
					math.floor(holder.rect.height / 4 + 0.5)
				)
			end
			local parents = slots[slot]
			if parents == nil then
				slots[slot] = { [parent] = true }
				table.insert(peaks, element)
			elseif parents[parent] then
				table.insert(peaks, element)
			else
				parents[parent] = true
			end
		end
		if #peaks >= 2 then
			local names: { string } = {}
			for index, element in peaks do
				if index > 3 then
					break
				end
				table.insert(names, quote(contentOf(element)))
			end
			add(
				"competing-peaks",
				"medium",
				peaks[1],
				"%s share the lead size %g px",
				table.concat(names, " and "),
				top
			)
		end
	end

	for _, siblings in prepared.children do
		local records: { ReviewElement } = {}
		for _, element in siblings do
			local inner = prepared.descendantTexts(element)
			local own = element.text
			local bare = own == nil or clean(own.content) == ""
			if bare and #inner > 0 and (#inner >= 2 or element.rect.height >= 56) then
				table.insert(records, element)
			end
		end
		if #records < 3 then
			continue
		end
		local width = records[1].rect.width
		local alike: { ReviewElement } = {}
		for _, element in records do
			if math.abs(element.rect.width - width) <= 2 then
				table.insert(alike, element)
			end
		end
		if #alike < 3 then
			continue
		end
		local pictured = 0
		local plated = 0
		local controls = 0
		for _, element in alike do
			if prepared.hasImage(element) then
				pictured += 1
			end
			if isPlate(element) then
				plated += 1
			end
			if element.interactive then
				controls += 1
			end
		end
		local items = plated == #alike or controls == #alike
		if items and pictured * 2 < #alike then
			local first = alike[1]
			add(
				"record-without-visual",
				"medium",
				first,
				"%d repeated records of %dx%d px%s; %d have a visual",
				#alike,
				math.floor(first.rect.width),
				math.floor(first.rect.height),
				if plated == #alike then " on identical plates" else "",
				pictured
			)
		end
	end

	for _, element in prepared.plates do
		if element.interactive then
			continue
		end
		local outer = prepared.plateOf(element)
		if outer == nil or outer.interactive then
			continue
		end
		if
			area(element.rect) >= 0.08 * area(outer.rect)
			and element.rect.width >= 0.4 * outer.rect.width
			and distance(element.fill, outer.fill) <= 0.12
			and #prepared.descendantTexts(element) > 0
		then
			add(
				"nested-surface",
				"low",
				element,
				"a plate of %dx%d px inside a plate of nearly the same color",
				math.floor(element.rect.width),
				math.floor(element.rect.height)
			)
		end
	end

	local zeros, total = 0, 0
	for _, element in texts do
		for _, value in numbers(contentOf(element)) do
			total += 1
			if value == 0 then
				zeros += 1
			end
		end
	end
	if zeros >= 3 and zeros * 2 >= total then
		local first: ReviewElement? = nil
		for _, element in texts do
			if first == nil and table.find(numbers(contentOf(element)), 0) then
				first = element
			end
		end
		if first ~= nil then
			add("zero-wall", "low", first, "%d of %d numbers are zero", zeros, total)
		end
	end

	if #texts >= 6 then
		local bold, font = textOf(texts[1]).bold, textOf(texts[1]).font
		local same = true
		for _, element in texts do
			local text = textOf(element)
			if text.bold ~= bold or text.font ~= font then
				same = false
				break
			end
		end
		if same then
			add("single-weight", "low", texts[1], "%d texts in one font and one weight", #texts)
		end
	end

	for parentIndex, list in prepared.children do
		local parent = prepared.byIndex[parentIndex]
		if parent == nil or parent.rect.width <= 0 then
			continue
		end
		local column: { ReviewElement } = {}
		local widest = 0
		for _, child in list do
			if not child.interactive then
				continue
			end
			local words = prepared.descendantTexts(child)
			if #words ~= 1 or (utf8.len(contentOf(words[1])) or 0) > 24 then
				continue
			end
			table.insert(column, child)
			widest = math.max(widest, child.rect.width)
		end
		if #column < 4 or widest > 0.6 * parent.rect.width then
			continue
		end
		table.sort(column, function(left: ReviewElement, right: ReviewElement): boolean
			return left.rect.y < right.rect.y
		end)
		local run = 1
		local best = 1
		for index = 2, #column do
			local above, below = column[index - 1].rect, column[index].rect
			local sameColumn = math.abs(above.x - below.x) < 8
				or math.abs((above.x + above.width / 2) - (below.x + below.width / 2)) < 8
			if sameColumn and below.y >= above.y + above.height - 2 then
				run += 1
				best = math.max(best, run)
			else
				run = 1
			end
		end
		if best >= 4 then
			add(
				"stacked-choices",
				"medium",
				parent,
				"%d short choices stacked one per row in a %d px wide space; the widest is %d px",
				best,
				math.floor(parent.rect.width),
				math.floor(widest)
			)
		end
	end
	return distinct
end

return { review = review, segments = segments }
