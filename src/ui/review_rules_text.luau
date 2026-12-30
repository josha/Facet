--!strict
--!native
local Types = require("./review_types")
local Scene = require("./review_rules_scene")

type ReviewRect = Types.ReviewRect
type ReviewElement = Types.ReviewElement

local clean, quote, area, isPlate, face = Scene.clean, Scene.quote, Scene.area, Scene.isPlate, Scene.face
local solid, append, textOf, contentOf, overlap =
	Scene.solid, Scene.append, Scene.textOf, Scene.contentOf, Scene.overlap
local clipped, drawnBelow, fork, backs, leaf = Scene.clipped, Scene.drawnBelow, Scene.fork, Scene.backs, Scene.leaf

local EDGE_CUT = 4
local PLATE_CUT = 0.15
local SPAN = 0.9

local function inside(scene: Scene.Scene)
	local snapshot, prepared = scene.snapshot, scene.prepared
	local add, onScreen, beneath = scene.add, scene.onScreen, scene.beneath
	local lineage = scene.prepared.lineage
	local texts = scene.prepared.texts
	local function covered(chain: { ReviewElement }, other: { ReviewElement }, shared: ReviewRect): boolean
		for _, ancestor in chain do
			if table.find(other, ancestor) then
				return false
			end
			if backs(ancestor, shared) then
				return true
			end
			local group = prepared.children[ancestor.index]
			if group ~= nil then
				for _, child in group do
					if backs(child, shared) then
						return true
					end
				end
			end
		end
		return false
	end
	local inked: { { element: ReviewElement, ink: ReviewRect, chain: { ReviewElement } } } = {}
	for _, element in texts do
		if textOf(element).size < 8 then
			continue
		end
		local chain = lineage(element)
		local ink = clipped(textOf(element).ink, chain)
		if ink ~= nil and ink.width >= 4 and ink.height >= 4 then
			table.insert(inked, { element = element, ink = ink, chain = chain })
		end
	end
	local collisions = 0
	for first = 1, #inked do
		if collisions >= 3 then
			break
		end
		local a = inked[first]
		for second = first + 1, #inked do
			local b = inked[second]
			local shared = overlap(a.ink, b.ink)
			if shared == nil or shared.width < 4 or shared.height < 4 then
				continue
			end
			if area(shared) < 0.2 * math.min(area(a.ink), area(b.ink)) then
				continue
			end
			if table.find(a.chain, b.element) or table.find(b.chain, a.element) then
				continue
			end
			if contentOf(a.element) == contentOf(b.element) then
				continue
			end
			if covered(a.chain, b.chain, shared) or covered(b.chain, a.chain, shared) then
				continue
			end
			add(
				"overlapping-text",
				"high",
				a.element,
				"%s overlaps %s",
				quote(contentOf(a.element)),
				quote(contentOf(b.element))
			)
			collisions += 1
			break
		end
	end

	local limit = snapshot.width * snapshot.height * 0.35
	local buriedBy: { [number]: { ReviewElement } } = {}
	local covers: { ReviewElement } = {}
	for _, entry in inked do
		local element = entry.element
		for _, cover in snapshot.elements do
			if
				cover == element
				or cover.parent == element.parent
				or table.find(entry.chain, cover) ~= nil
				or not solid(cover)
				or area(cover.rect) >= limit
				or (cover.turn or 0) > 10
				or not onScreen(cover)
			then
				continue
			end
			local hidden = overlap(face(cover), entry.ink)
			if hidden == nil or area(hidden) < area(entry.ink) * 0.5 then
				continue
			end
			local coverChain = lineage(cover)
			local held, mine = fork(element, entry.chain, coverChain)
			local _, theirs = fork(cover, coverChain, entry.chain)
			if held == nil or held.fan or drawnBelow(theirs, mine) then
				continue
			end
			if append(buriedBy, cover.index, element) then
				table.insert(covers, cover)
			end
			break
		end
	end
	local buried = 0
	for _, cover in covers do
		local list = buriedBy[cover.index]
		if #list > 2 or buried >= 3 then
			continue
		end
		add(
			"covered-text",
			"medium",
			list[1],
			"%s is under %s",
			quote(contentOf(list[1])),
			quote(string.match(cover.path, "[^%.]+$") or cover.class)
		)
		buried += 1
	end
	local function past(ink: ReviewRect, rect: ReviewRect, size: number): boolean
		local across = math.max(rect.x - ink.x, ink.x + ink.width - rect.x - rect.width)
		local down = math.max(rect.y - ink.y, ink.y + ink.height - rect.y - rect.height)
		return across >= math.max(4, 0.3 * size) or down >= math.max(3, 0.25 * size)
	end
	local function edgeOf(backing: ReviewElement, ink: ReviewRect): ReviewRect
		local paint = face(backing)
		local on = overlap(paint, ink)
		return if on ~= nil and area(on) >= 0.5 * area(ink) then paint else backing.rect
	end
	local function near(backing: ReviewElement, chain: { ReviewElement }): boolean
		for depth, ancestor in chain do
			if ancestor == backing or (depth <= 3 and ancestor.index == backing.parent) then
				return true
			end
		end
		return false
	end
	local function grounds(backing: ReviewElement, chain: { ReviewElement }): boolean
		if backing.ground ~= true or not backing.image then
			return false
		end
		for _, ancestor in chain do
			if ancestor.index == backing.parent then
				return true
			end
		end
		return false
	end
	local cuts = 0
	for _, entry in inked do
		local text = textOf(entry.element)
		if text.cut and cuts < 3 then
			add("cut-text", "medium", entry.element, "%s does not fit its box", quote(clean(text.content)))
			cuts += 1
		end
	end
	local escapes = 0
	for _, entry in inked do
		if escapes >= 3 then
			break
		end
		local element = entry.element
		if (element.turn or 0) > 1 then
			continue
		end
		local text = textOf(element)
		local whole = assert(text.ink)
		local cutter: ReviewElement? = nil
		local kept: ReviewRect? = whole
		for _, ancestor in entry.chain do
			if kept == nil then
				break
			end
			if ancestor.clips then
				local left = overlap(kept, ancestor.rect)
				if cutter == nil and ancestor.class ~= "ScrollingFrame" and past(kept, ancestor.rect, text.size) then
					cutter = ancestor
				end
				kept = left
			end
		end
		if cutter ~= nil then
			add("escaped-text", "medium", element, "%s is cut by %s", quote(clean(text.content)), leaf(cutter))
			escapes += 1
			continue
		end
		local ink = entry.ink
		local nearest: ReviewElement? = if isPlate(element) then element else nil
		local held = false
		if nearest == nil then
			for _, backing in snapshot.elements do
				if backing == element or not (solid(backing) or backing.outlined) or not onScreen(backing) then
					continue
				end
				local owned = grounds(backing, entry.chain)
				local shared = overlap(backing.rect, ink)
				if
					(not owned and (shared == nil or area(shared) < 0.5 * area(ink)))
					or not beneath(backing, element)
				then
					continue
				end
				local edge = if owned then face(backing) else edgeOf(backing, ink)
				if area(backing.rect) < limit and not past(ink, edge, text.size) then
					held = true
				end
				if nearest == nil or beneath(nearest, backing) then
					nearest = backing
				end
			end
		end
		local framed = false
		if nearest ~= nil and nearest.outlined == true then
			for depth, ancestor in entry.chain do
				if depth > 3 then
					break
				end
				if ancestor == nearest then
					framed = true
				end
			end
		end
		if nearest == nil or (held and nearest ~= element and not framed) or (nearest.turn or 0) > 1 then
			continue
		end
		local owned = grounds(nearest, entry.chain)
		local edge = if owned then face(nearest) else edgeOf(nearest, ink)
		if area(nearest.rect) >= limit or not past(ink, edge, text.size) then
			continue
		end
		if nearest ~= element and not isPlate(nearest) and not owned and not framed then
			local shared = overlap(nearest.rect, ink)
			if shared == nil or area(shared) < 0.7 * area(ink) or not near(nearest, entry.chain) then
				continue
			end
		end
		add("escaped-text", "medium", element, "%s runs past the edge of %s", quote(clean(text.content)), leaf(nearest))
		escapes += 1
	end
end

local function edges(scene: Scene.Scene)
	local snapshot = scene.snapshot
	local add = scene.add
	local lineage = scene.prepared.lineage
	local screen = scene.screen
	local strays, flats, crushed = 0, 0, 0
	for _, element in snapshot.elements do
		if strays >= 3 and flats >= 3 and crushed >= 3 then
			break
		end
		local text = element.text
		local cleaned = if text ~= nil then clean(text.content) else ""
		if text == nil or not element.visible or text.size < 8 or cleaned == "" then
			continue
		end
		local flat = element.rect.width < 1 and element.rect.height >= 4
		local squeezed = not flat
			and text.size >= 10
			and #cleaned >= 12
			and string.find(cleaned, "%s") ~= nil
			and element.rect.width >= 1
			and element.rect.width < math.max(56, text.size * 3.5)
			and element.rect.height >= text.size * 4
		local ink = text.ink or element.rect
		local seen = overlap(ink, screen)
		local away = ink.width >= 4 and ink.height >= 4 and (seen == nil or area(seen) < 0.5 * area(ink))
		if not flat and not squeezed and not away then
			continue
		end
		local chain = lineage(element)
		local holder = if flat then nil else chain[1]
		local clipped = false
		for _, ancestor in chain do
			local empty = area(ancestor.rect) <= 0
			if not ancestor.visible then
				clipped = true
				break
			end
			if ancestor.clips then
				if empty then
					clipped = true
					break
				elseif squeezed then
					local visiblePart = overlap(element.rect, ancestor.rect)
					if visiblePart == nil or visiblePart.height < text.size * 3 then
						clipped = true
						break
					end
				elseif not flat then
					clipped = true
					break
				end
			end
			if holder == nil and not empty then
				holder = ancestor
			end
		end
		local held = if holder then overlap(holder.rect, screen) else nil
		if clipped or holder == nil or held == nil or area(held) < 0.5 * area(holder.rect) then
			continue
		end
		local words = quote(cleaned)
		if flat and flats < 3 then
			add("collapsed-text", "high", element, "%s has no width", words)
			flats += 1
		elseif squeezed and crushed < 3 then
			add(
				"crushed-text",
				"high",
				element,
				"%s is squeezed to %d px wide and %d px tall",
				words,
				math.floor(element.rect.width),
				math.floor(element.rect.height)
			)
			crushed += 1
		elseif away and strays < 3 then
			add("offscreen-text", "high", element, "%s is outside the screen", words)
			strays += 1
		end
	end

	local function crossing(box: ReviewRect): ReviewRect?
		local seen = overlap(box, screen)
		if
			box.width < 4
			or box.height < 4
			or box.width > snapshot.width
			or box.height > snapshot.height
			or seen == nil
			or area(seen) < 0.5 * area(box)
			or (box.width - seen.width < EDGE_CUT and box.height - seen.height < EDGE_CUT)
		then
			return nil
		end
		return seen
	end
	local function unclipped(element: ReviewElement): boolean
		for _, ancestor in lineage(element) do
			if not ancestor.visible or ancestor.clips then
				return false
			end
		end
		return true
	end
	local cuts = 0
	local holding: { [number]: boolean } = {}
	local reported: { [number]: boolean } = {}
	local plates: { ReviewElement } = {}
	for _, element in snapshot.elements do
		local text = element.text
		local lettered = text ~= nil and text.size >= 8 and clean(text.content) ~= ""
		if not element.visible then
			continue
		end
		if lettered or element.interactive then
			local box = if text and lettered then text.ink or element.rect else element.rect
			if overlap(box, screen) ~= nil then
				for _, ancestor in lineage(element) do
					holding[ancestor.index] = true
				end
			end
			if cuts >= 3 or crossing(box) == nil or not unclipped(element) then
				continue
			end
			local words = if text and lettered then quote(clean(text.content)) else leaf(element)
			add(
				"cut-at-edge",
				if text and lettered then "high" else "medium",
				element,
				"%s crosses the edge of the screen",
				words
			)
			for _, ancestor in lineage(element) do
				reported[ancestor.index] = true
			end
			cuts += 1
		elseif isPlate(element) then
			table.insert(plates, element)
		end
	end
	local cutPlates = 0
	for _, plate in plates do
		if cutPlates >= 3 then
			break
		end
		if not holding[plate.index] or reported[plate.index] then
			continue
		end
		local box = plate.rect
		local seen = crossing(box)
		if seen == nil or not unclipped(plate) then
			continue
		end
		local acrossX = box.width - seen.width >= math.max(EDGE_CUT, PLATE_CUT * box.width)
			and box.width <= 0.5 * snapshot.width
			and box.height < SPAN * snapshot.height
		local acrossY = box.height - seen.height >= math.max(EDGE_CUT, PLATE_CUT * box.height)
			and box.height <= 0.5 * snapshot.height
			and box.width < SPAN * snapshot.width
		if acrossX or acrossY then
			add("cut-at-edge", "medium", plate, "%s crosses the edge of the screen", leaf(plate))
			cutPlates += 1
		end
	end
end

return { inside = inside, edges = edges }
