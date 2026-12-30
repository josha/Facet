--!strict
--!native
local Types = require("./review_types")
local Scene = require("./review_rules_scene")

type ReviewRect = Types.ReviewRect
type ReviewElement = Types.ReviewElement

local clean, quote, area, isPlate, append = Scene.clean, Scene.quote, Scene.area, Scene.isPlate, Scene.append
local textOf, contentOf, within, backs, leaf = Scene.textOf, Scene.contentOf, Scene.within, Scene.backs, Scene.leaf

local function plates(scene: Scene.Scene)
	local snapshot, prepared = scene.snapshot, scene.prepared
	local add, onScreen, ancestorOf = scene.add, scene.onScreen, scene.ancestorOf
	local fullArea = scene.fullArea
	local contentElements: { ReviewElement } = {}
	for _, element in snapshot.elements do
		if not onScreen(element) then
			continue
		end
		local text = element.text
		if
			element.interactive
			or (element.image and element.rect.width >= 16 and element.rect.height >= 16)
			or (text ~= nil and text.transparency < 0.95 and clean(text.content) ~= "")
		then
			table.insert(contentElements, element)
		end
	end
	local insideCache: { [number]: { ReviewElement } } = {}
	local function inside(plate: ReviewElement): { ReviewElement }
		local cached = insideCache[plate.index]
		if cached ~= nil then
			return cached
		end
		local list: { ReviewElement } = {}
		for _, element in contentElements do
			if
				element ~= plate
				and area(element.rect) < area(plate.rect)
				and within(plate.rect, element)
				and not ancestorOf(element, plate)
			then
				table.insert(list, element)
			end
		end
		insideCache[plate.index] = list
		return list
	end
	local function bounds(list: { ReviewElement }, within: ReviewRect): ReviewRect?
		local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
		for _, element in list do
			local rect = element.rect
			left = math.min(left, math.max(rect.x, within.x))
			top = math.min(top, math.max(rect.y, within.y))
			right = math.max(right, math.min(rect.x + rect.width, within.x + within.width))
			bottom = math.max(bottom, math.min(rect.y + rect.height, within.y + within.height))
		end
		if right <= left or bottom <= top then
			return nil
		end
		return { x = left, y = top, width = right - left, height = bottom - top }
	end

	local hollow: { [string]: { ReviewElement } } = {}
	local hollowOrder: { string } = {}
	for _, plate in prepared.plates do
		if plate.interactive or plate.rect.width < 280 or area(plate.rect) < 40000 then
			continue
		end
		if area(plate.rect) >= 0.35 * fullArea then
			continue
		end
		local content = inside(plate)
		if #content == 0 then
			continue
		end
		local used = bounds(content, plate.rect)
		if used ~= nil and area(used) < 0.35 * area(plate.rect) then
			local key = ("%d:%d"):format(math.floor(plate.rect.width / 8), math.floor(plate.rect.height / 8))
			if append(hollow, key, plate) then
				table.insert(hollowOrder, key)
			end
		end
	end
	for _, key in hollowOrder do
		local group = hollow[key]
		local first = group[1]
		local used = assert(bounds(inside(first), first.rect))
		add(
			"hollow-plate",
			"medium",
			first,
			"%d plate(s) of %dx%d px; the content uses %d%% of each",
			#group,
			math.floor(first.rect.width),
			math.floor(first.rect.height),
			math.floor(100 * area(used) / area(first.rect))
		)
	end

	if snapshot.width >= 900 then
		for _, plate in prepared.plates do
			if plate.rect.width < 0.8 * snapshot.width or area(plate.rect) < 0.6 * fullArea then
				continue
			end
			local content = inside(plate)
			if #content < 3 then
				continue
			end
			local middle = plate.rect.x + plate.rect.width / 2
			local leftWeight, rightWeight = 0, 0
			for _, element in content do
				local weight = math.min(area(element.rect), area(plate.rect))
				local center = element.rect.x + element.rect.width / 2
				if center < middle then
					leftWeight += weight
				else
					rightWeight += weight
				end
			end
			local total = leftWeight + rightWeight
			if total > 0 and math.max(leftWeight, rightWeight) >= 0.85 * total then
				add(
					"lopsided-page",
					"medium",
					plate,
					"%d%% of the content sits in one half of a %d px wide surface",
					math.floor(100 * math.max(leftWeight, rightWeight) / total),
					math.floor(plate.rect.width)
				)
			end
		end
	end
end

local function floating(scene: Scene.Scene)
	local snapshot, prepared = scene.snapshot, scene.prepared
	local add, onScreen, beneath = scene.add, scene.onScreen, scene.beneath
	local texts = scene.prepared.texts
	local foreign: { ReviewElement } = {}
	for _, element in texts do
		if textOf(element).native == true and textOf(element).size >= 8 then
			table.insert(foreign, element)
		end
	end
	if #foreign >= 3 then
		add(
			"native-text",
			"medium",
			foreign[1],
			"%d texts were not built with UI.Text, such as %s",
			#foreign,
			quote(contentOf(foreign[1]))
		)
	end

	local backdrops: { ReviewElement } = {}
	for _, element in snapshot.elements do
		if element.image and area(element.rect) >= snapshot.width * snapshot.height * 0.25 then
			table.insert(backdrops, element)
		end
	end
	local pictures: { ReviewElement } = {}
	for _, element in snapshot.elements do
		if element.image and element.text == nil and onScreen(element) then
			table.insert(pictures, element)
		end
	end
	local function backed(element: ReviewElement): boolean
		if prepared.plateOf(element) ~= nil then
			return true
		end
		for _, plate in prepared.plates do
			if area(plate.rect) > area(element.rect) and within(plate.rect, element) then
				return true
			end
		end
		for _, art in backdrops do
			if within(art.rect, element) then
				return true
			end
		end
		for _, art in pictures do
			if art ~= element and backs(art, element.rect) and beneath(art, element) then
				return true
			end
		end
		return false
	end
	local floating: { ReviewElement } = {}
	for _, element in texts do
		local text = textOf(element)
		if text.size < 12 or utf8.len(clean(text.content)) == nil or (utf8.len(clean(text.content)) or 0) < 2 then
			continue
		end
		if backed(element) then
			continue
		end
		local parent = prepared.parentOf(element)
		local owner = if parent ~= nil then prepared.byIndex[parent] else nil
		if element.interactive or (owner ~= nil and owner.interactive) then
			continue
		end
		table.insert(floating, element)
	end
	if #floating >= 3 then
		add(
			"floating-text",
			"medium",
			floating[1],
			"%d texts on the world with no plate, such as %s",
			#floating,
			quote(contentOf(floating[1]))
		)
	end

	local bare: { ReviewElement } = {}
	for _, element in snapshot.elements do
		if
			not element.interactive
			or element.sink
			or isPlate(element)
			or element.rect.width < 16
			or element.rect.height < 16
			or element.rect.width > 200
			or element.rect.height > 200
			or not onScreen(element)
		then
			continue
		end
		if not backed(element) then
			table.insert(bare, element)
		end
	end
	if #bare > 0 then
		add(
			"floating-button",
			"medium",
			bare[1],
			"%d buttons on the world with no plate, such as %s",
			#bare,
			leaf(bare[1])
		)
	end
end

local function stranded(scene: Scene.Scene)
	local prepared = scene.prepared
	local add = scene.add
	local screenArea = scene.fullArea
	for _, plate in prepared.plates do
		if area(plate.rect) < 0.35 * screenArea then
			continue
		end
		local content = prepared.descendantTexts(plate)
		if #content < 2 then
			continue
		end
		for _, image in prepared.descendantImages(plate) do
			if image ~= plate then
				table.insert(content, image)
			end
		end
		local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
		for _, element in content do
			left = math.min(left, element.rect.x)
			top = math.min(top, element.rect.y)
			right = math.max(right, element.rect.x + element.rect.width)
			bottom = math.max(bottom, element.rect.y + element.rect.height)
		end
		local used: ReviewRect = { x = left, y = top, width = right - left, height = bottom - top }
		local offsetX = math.abs((left + right) / 2 - (plate.rect.x + plate.rect.width / 2)) / plate.rect.width
		local offsetY = math.abs((top + bottom) / 2 - (plate.rect.y + plate.rect.height / 2)) / plate.rect.height
		if area(used) < 0.4 * area(plate.rect) and (offsetX > 0.25 or offsetY > 0.25) then
			add(
				"stranded-content",
				"low",
				plate,
				"the content uses %d%% of a %dx%d px surface",
				math.floor(100 * area(used) / area(plate.rect)),
				math.floor(plate.rect.width),
				math.floor(plate.rect.height)
			)
		end
	end
end

return { plates = plates, floating = floating, stranded = stranded }
