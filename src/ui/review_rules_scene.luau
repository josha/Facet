--!strict
--!native
local Types = require("./review_types")
type ReviewRect = Types.ReviewRect
type ReviewColor = Types.ReviewColor
type ReviewText = Types.ReviewText
type ReviewElement = Types.ReviewElement
type ReviewSnapshot = Types.ReviewSnapshot
type ReviewSeverity = Types.ReviewSeverity
type ReviewFinding = Types.ReviewFinding

local function clean(content: string): string
	local plain = string.gsub(content, "<[^>]+>", "")
	plain = string.gsub(plain, "%s+", " ")
	plain = string.gsub(plain, "^ ", "")
	plain = string.gsub(plain, " $", "")
	return plain
end

local function channel(value: number): number
	return if value <= 0.03928 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4
end

local function luminance(color: ReviewColor): number
	return 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b)
end

local function contrast(first: ReviewColor, second: ReviewColor): number
	local a, b = luminance(first), luminance(second)
	return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
end

local function distance(first: ReviewColor, second: ReviewColor): number
	return math.max(math.abs(first.r - second.r), math.abs(first.g - second.g), math.abs(first.b - second.b))
end

local function area(rect: ReviewRect): number
	return math.max(0, rect.width) * math.max(0, rect.height)
end

local function median(values: { number }): number
	if #values == 0 then
		return 0
	end
	local sorted = table.clone(values)
	table.sort(sorted)
	local middle = (#sorted + 1) / 2
	return (sorted[math.floor(middle)] + sorted[math.ceil(middle)]) / 2
end

local function quote(content: string): string
	local length = utf8.len(content) or #content
	local cut = if length > 48 then (utf8.offset(content, 46) or 46) - 1 else #content
	local short = if length > 48 then string.sub(content, 1, cut) .. "..." else content
	return '"' .. short .. '"'
end

export type Prepared = {
	byIndex: { [number]: ReviewElement },
	children: { [number]: { ReviewElement } },
	texts: { ReviewElement },
	plates: { ReviewElement },
	plateOf: (ReviewElement) -> ReviewElement?,
	parentOf: (ReviewElement) -> number?,
	ancestorWhere: (ReviewElement, (ReviewElement) -> boolean) -> ReviewElement?,
	lineage: (ReviewElement) -> { ReviewElement },
	descendantTexts: (ReviewElement) -> { ReviewElement },
	descendantImages: (ReviewElement) -> { ReviewElement },
	hasImage: (ReviewElement) -> boolean,
}

local function shown(element: ReviewElement, width: number, height: number): boolean
	local rect = element.rect
	return element.visible
		and rect.width > 0
		and rect.height > 0
		and rect.x < width
		and rect.y < height
		and rect.x + rect.width > 0
		and rect.y + rect.height > 0
end

local function isPlate(element: ReviewElement): boolean
	return element.fillTransparency < 0.4 and element.rect.width >= 24 and element.rect.height >= 24
end

local function face(element: ReviewElement): ReviewRect
	local paint = element.paint
	return if paint ~= nil and element.image and not isPlate(element) then paint else element.rect
end

local function solid(element: ReviewElement): boolean
	return isPlate(element) or (element.image and area(face(element)) > 0)
end

local function append<K>(lists: { [K]: { ReviewElement } }, key: K, element: ReviewElement): boolean
	local list = lists[key]
	if list ~= nil then
		table.insert(list, element)
		return false
	end
	lists[key] = { element }
	return true
end

local function isScroller(element: ReviewElement): boolean
	return element.class == "ScrollingFrame"
end

local function inRegion(element: ReviewElement): boolean
	return element.region == true
end

local function prepare(snapshot: ReviewSnapshot): Prepared
	local byIndex: { [number]: ReviewElement } = {}
	local children: { [number]: { ReviewElement } } = {}
	local texts: { ReviewElement } = {}
	local plates: { ReviewElement } = {}
	for _, element in snapshot.elements do
		byIndex[element.index] = element
	end
	local function parentOf(element: ReviewElement): number?
		local parent = element.parent
		return if parent ~= nil and parent < element.index then parent else nil
	end
	for _, element in snapshot.elements do
		if not shown(element, snapshot.width, snapshot.height) then
			continue
		end
		local parent = parentOf(element)
		if parent ~= nil then
			append(children, parent, element)
		end
		local text = element.text
		if text ~= nil and text.transparency < 0.95 and clean(text.content) ~= "" then
			table.insert(texts, element)
		end
		if isPlate(element) then
			table.insert(plates, element)
		end
	end
	local function ancestorWhere(element: ReviewElement, matches: (ReviewElement) -> boolean): ReviewElement?
		local parent = parentOf(element)
		while parent ~= nil do
			local ancestor = byIndex[parent]
			if ancestor == nil then
				return nil
			end
			if matches(ancestor) then
				return ancestor
			end
			parent = parentOf(ancestor)
		end
		return nil
	end
	local function lineage(element: ReviewElement): { ReviewElement }
		local chain: { ReviewElement } = {}
		ancestorWhere(element, function(ancestor)
			table.insert(chain, ancestor)
			return false
		end)
		return chain
	end
	local descendants: { [number]: { ReviewElement } } = {}
	for _, text in texts do
		for _, ancestor in lineage(text) do
			append(descendants, ancestor.index, text)
		end
	end
	local images: { [number]: { ReviewElement } } = {}
	for _, element in snapshot.elements do
		if
			not element.image
			or not shown(element, snapshot.width, snapshot.height)
			or element.rect.width < 16
			or element.rect.height < 16
		then
			continue
		end
		append(images, element.index, element)
		for _, ancestor in lineage(element) do
			append(images, ancestor.index, element)
		end
	end
	return {
		byIndex = byIndex,
		children = children,
		texts = texts,
		plates = plates,
		plateOf = function(element: ReviewElement): ReviewElement?
			return ancestorWhere(element, function(ancestor)
				return isPlate(ancestor) and shown(ancestor, snapshot.width, snapshot.height)
			end)
		end,
		descendantTexts = function(element: ReviewElement): { ReviewElement }
			local own = element.text
			local list = table.clone(descendants[element.index] or {})
			if own ~= nil and clean(own.content) ~= "" then
				table.insert(list, element)
			end
			return list
		end,
		parentOf = parentOf,
		ancestorWhere = ancestorWhere,
		lineage = lineage,
		descendantImages = function(element: ReviewElement): { ReviewElement }
			return images[element.index] or {}
		end,
		hasImage = function(element: ReviewElement): boolean
			local floor = math.max(32, element.rect.height * 0.25)
			local found: { ReviewElement } = images[element.index] or {}
			for _, image in found do
				if image.rect.height >= floor and image.rect.width >= 32 then
					return true
				end
			end
			return false
		end,
	}
end

local function textOf(element: ReviewElement): ReviewText
	return assert(element.text)
end

local function contentOf(element: ReviewElement): string
	return clean(textOf(element).content)
end

local function within(outer: ReviewRect, element: ReviewElement): boolean
	local x = element.rect.x + element.rect.width / 2
	local y = element.rect.y + element.rect.height / 2
	return x >= outer.x and x <= outer.x + outer.width and y >= outer.y and y <= outer.y + outer.height
end

local function overlap(first: ReviewRect, second: ReviewRect): ReviewRect?
	local left, top = math.max(first.x, second.x), math.max(first.y, second.y)
	local right = math.min(first.x + first.width, second.x + second.width)
	local bottom = math.min(first.y + first.height, second.y + second.height)
	if right <= left or bottom <= top then
		return nil
	end
	return { x = left, y = top, width = right - left, height = bottom - top }
end

local function clipped(rect: ReviewRect?, chain: { ReviewElement }): ReviewRect?
	for _, ancestor in chain do
		if rect == nil then
			break
		end
		if ancestor.clips then
			rect = overlap(rect, ancestor.rect)
		end
	end
	return rect
end

local function drawnBelow(lower: ReviewElement, upper: ReviewElement): boolean
	local low, high = lower.z or 1, upper.z or 1
	return low < high or (low == high and lower.index < upper.index)
end

local function fork(
	element: ReviewElement,
	chain: { ReviewElement },
	other: { ReviewElement }
): (ReviewElement?, ReviewElement)
	local branch = element
	for _, ancestor in chain do
		if table.find(other, ancestor) then
			return ancestor, branch
		end
		branch = ancestor
	end
	return nil, branch
end

local function backs(element: ReviewElement, shared: ReviewRect): boolean
	if not solid(element) then
		return false
	end
	local hidden = overlap(face(element), shared)
	return hidden ~= nil and area(hidden) >= area(shared) * 0.9
end

local function leaf(element: ReviewElement): string
	return quote(string.match(element.path, "[^%.]+$") or element.class)
end

export type Scene = {
	snapshot: ReviewSnapshot,
	prepared: Prepared,
	findings: { ReviewFinding },
	screen: ReviewRect,
	fullArea: number,
	buttons: { ReviewElement },
	add: (string, ReviewSeverity, ReviewElement, string, ...(string | number)) -> (),
	onScreen: (ReviewElement) -> boolean,
	labelOf: (ReviewElement) -> string?,
	ancestorOf: (ReviewElement, ReviewElement) -> boolean,
	chainOf: (ReviewElement) -> { ReviewElement },
	beneath: (ReviewElement, ReviewElement) -> boolean,
}

local function build(snapshot: ReviewSnapshot): Scene
	local prepared = prepare(snapshot)
	local findings: { ReviewFinding } = {}
	local lineage, ancestorWhere = prepared.lineage, prepared.ancestorWhere
	local function add(
		rule: string,
		severity: ReviewSeverity,
		element: ReviewElement,
		detail: string,
		...: string | number
	)
		table.insert(findings, {
			rule = rule,
			severity = severity,
			path = element.path,
			detail = detail:format(...),
			rect = element.rect,
		})
	end
	local function onScreen(element: ReviewElement): boolean
		return shown(element, snapshot.width, snapshot.height)
	end
	local function labelOf(element: ReviewElement): string?
		local own = element.text
		if own and clean(own.content) ~= "" then
			return clean(own.content)
		end
		local inner = prepared.descendantTexts(element)[1]
		return if inner then contentOf(inner) else nil
	end
	local function ancestorOf(candidate: ReviewElement, element: ReviewElement): boolean
		return ancestorWhere(element, function(ancestor)
			return ancestor.index == candidate.index
		end) ~= nil
	end
	local chains: { [number]: { ReviewElement } } = {}
	local function chainOf(element: ReviewElement): { ReviewElement }
		local chain = chains[element.index]
		if chain == nil then
			chain = lineage(element)
			chains[element.index] = chain
		end
		return chain
	end
	local function beneath(lower: ReviewElement, upper: ReviewElement): boolean
		local lowerChain, upperChain = chainOf(lower), chainOf(upper)
		if table.find(upperChain, lower) then
			return true
		end
		if table.find(lowerChain, upper) then
			return false
		end
		local held, mine = fork(upper, upperChain, lowerChain)
		local _, theirs = fork(lower, lowerChain, upperChain)
		return held ~= nil and drawnBelow(theirs, mine)
	end
	local buttons: { ReviewElement } = {}
	for _, element in snapshot.elements do
		if element.interactive and onScreen(element) then
			table.insert(buttons, element)
		end
	end
	return {
		snapshot = snapshot,
		prepared = prepared,
		findings = findings,
		screen = { x = 0, y = 0, width = snapshot.width, height = snapshot.height },
		fullArea = math.max(1, snapshot.width * snapshot.height),
		buttons = buttons,
		add = add,
		onScreen = onScreen,
		labelOf = labelOf,
		ancestorOf = ancestorOf,
		chainOf = chainOf,
		beneath = beneath,
	}
end

return {
	build = build,
	clean = clean,
	quote = quote,
	contrast = contrast,
	distance = distance,
	area = area,
	median = median,
	shown = shown,
	isPlate = isPlate,
	face = face,
	solid = solid,
	append = append,
	isScroller = isScroller,
	inRegion = inRegion,
	textOf = textOf,
	contentOf = contentOf,
	within = within,
	overlap = overlap,
	clipped = clipped,
	drawnBelow = drawnBelow,
	fork = fork,
	backs = backs,
	leaf = leaf,
}
