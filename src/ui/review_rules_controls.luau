--!strict
--!native
local Types = require("./review_types")
local Scene = require("./review_rules_scene")

type ReviewRect = Types.ReviewRect
type ReviewElement = Types.ReviewElement

local quote, area, face, solid, isScroller = Scene.quote, Scene.area, Scene.face, Scene.solid, Scene.isScroller
local inRegion, within, overlap, clipped, drawnBelow =
	Scene.inRegion, Scene.within, Scene.overlap, Scene.clipped, Scene.drawnBelow
local fork, leaf = Scene.fork, Scene.leaf

local COMMANDS: { [string]: string } = {
	settings = "settings",
	options = "settings",
	menu = "menu",
	more = "more",
	shop = "bag",
	store = "bag",
	inventory = "bag",
	backpack = "bag",
	stats = "trophy",
	["lifetime stats"] = "trophy",
	leaderboard = "trophy",
	rankings = "trophy",
	profile = "person",
	chat = "chat",
}
local OVERLAY_PANELS: { [string]: boolean } = { SheetPanel = true, Panel = true }
local DISMISSALS: { [string]: boolean } =
	{ close = true, done = true, dismiss = true, cancel = true, ok = true, exit = true }
local LEAVING: { [string]: boolean } = { close = true, dismiss = true, exit = true }

type Oversized = { first: ReviewElement, count: number, axis: string, size: number, room: number }

local function contacts(scene: Scene.Scene)
	local snapshot, prepared = scene.snapshot, scene.prepared
	local add, onScreen, ancestorOf, chainOf = scene.add, scene.onScreen, scene.ancestorOf, scene.chainOf
	local screen = scene.screen
	local buttons = scene.buttons
	local joined = 0
	for _, first in buttons do
		local reach = first.outset
		if reach == nil or joined >= 3 then
			continue
		end
		local a = first.rect
		for _, second in buttons do
			if second == first or joined >= 3 then
				continue
			end
			local b = second.rect
			local other = second.outset
			local across = math.min(a.x + a.width, b.x + b.width) - math.max(a.x, b.x)
			local along = math.min(a.y + a.height, b.y + b.height) - math.max(a.y, b.y)
			local below = across >= 0.5 * math.min(a.width, b.width) and b.y >= a.y + a.height
			local beside = along >= 0.5 * math.min(a.height, b.height) and b.x >= a.x + a.width
			local clear = if below
				then b.y - (a.y + a.height) - reach.bottom - (if other then other.top else 0)
				elseif beside then b.x - (a.x + a.width) - reach.right - (if other then other.left else 0)
				else nil
			if clear == nil or clear >= 1 then
				continue
			end
			if ancestorOf(first, second) or ancestorOf(second, first) then
				continue
			end
			add(
				"touching-controls",
				"medium",
				first,
				"the edge or the shadow of %s reaches %s",
				leaf(first),
				leaf(second)
			)
			joined += 1
		end
	end

	local function over(upper: ReviewElement, lower: ReviewElement): boolean
		local lowerChain, upperChain = chainOf(lower), chainOf(upper)
		if table.find(upperChain, lower) or table.find(lowerChain, upper) then
			return false
		end
		local held, mine = fork(lower, lowerChain, upperChain)
		local _, theirs = fork(upper, upperChain, lowerChain)
		if held == nil then
			if mine.layer ~= theirs.layer then
				return false
			end
		elseif held.fan then
			return false
		end
		return drawnBelow(mine, theirs)
	end
	local glass = snapshot.width * snapshot.height
	local sinks: { ReviewElement } = {}
	local solids: { { element: ReviewElement, rect: ReviewRect } } = {}
	for _, element in snapshot.elements do
		if not onScreen(element) then
			continue
		end
		local on = overlap(element.rect, screen)
		if element.sink and on ~= nil and area(on) >= 0.9 * glass then
			table.insert(sinks, element)
		end
		if solid(element) and area(element.rect) < 0.35 * glass and (element.turn or 0) <= 10 then
			local rect = clipped(face(element), chainOf(element))
			if rect ~= nil then
				table.insert(solids, { element = element, rect = rect })
			end
		end
	end
	local obscured = 0
	for _, control in buttons do
		if obscured >= 3 then
			break
		end
		local whole = control.rect
		local open = true
		for _, ancestor in chainOf(control) do
			local inside = if ancestor.clips then overlap(whole, ancestor.rect) else whole
			if ancestor.class == "ScrollingFrame" or inside == nil or area(inside) < area(whole) then
				open = false
				break
			end
		end
		local faced = solid(control) or #prepared.descendantTexts(control) > 0 or prepared.hasImage(control)
		if not open or not faced or whole.width < 16 or whole.height < 16 then
			continue
		end
		for _, sink in sinks do
			if over(sink, control) then
				open = false
				break
			end
		end
		if not open then
			continue
		end
		for _, cover in solids do
			local other = cover.element
			if other == control or other.parent == control.parent or area(cover.rect) < 0.5 * area(whole) then
				continue
			end
			local under = overlap(cover.rect, whole)
			if
				under == nil
				or under.width < 4
				or under.height < 4
				or area(under) < 0.1 * area(whole)
				or area(under) > 0.9 * area(whole)
				or not over(other, control)
			then
				continue
			end
			add(
				"covered-control",
				"medium",
				control,
				"%s covers %d by %d pixels of %s",
				leaf(other),
				math.floor(under.width + 0.5),
				math.floor(under.height + 0.5),
				leaf(control)
			)
			obscured += 1
			break
		end
	end
end

local function commands(scene: Scene.Scene)
	local snapshot, prepared = scene.snapshot, scene.prepared
	local add, onScreen, labelOf, ancestorOf = scene.add, scene.onScreen, scene.labelOf, scene.ancestorOf
	local ancestorWhere = scene.prepared.ancestorWhere
	local fullArea = scene.fullArea
	local marks = 0
	for _, element in snapshot.elements do
		if element.unfit then
			add(
				"composition-unfit",
				if element.gapOnly then "medium" else "high",
				element,
				if element.gapOnly then "parts are too close, nothing overlaps, %s" else "does not fit %s",
				element.unfit
			)
		end
		if element.hidden then
			local now = string.find(element.hidden, " now: ", 1, true) ~= nil
			add(
				"region-hidden",
				if now then "medium" else "low",
				element,
				"hides with no sign to the player %s",
				element.hidden
			)
		end
		if element.reveal and element.visible and marks < 3 and area(element.rect) > 0 then
			add("unnamed-reveal", "medium", element, "the mark does not say that it holds %s", element.reveal)
			marks += 1
		end
	end

	local function pressable(element: ReviewElement): boolean
		return element.interactive
			and (element.class == "TextButton" or element.class == "ImageButton")
			and onScreen(element)
	end
	local worded = 0
	for _, button in snapshot.elements do
		if worded >= 3 then
			break
		end
		if not pressable(button) then
			continue
		end
		local label = labelOf(button)
		local icon = if label then COMMANDS[string.lower(label)] else nil
		if label == nil or icon == nil or ancestorWhere(button, inRegion) == nil then
			continue
		end
		local pictured = false
		for _, other in snapshot.elements do
			if
				other.visible
				and string.match(other.path, "Icon$") ~= nil
				and area(other.rect) > 0
				and ancestorOf(button, other)
			then
				pictured = true
				break
			end
		end
		add(
			"worded-command",
			"medium",
			button,
			if pictured then "%s already has its icon; drop the label" else '%s can be icon = "%s"',
			quote(label),
			icon
		)
		worded += 1
	end
	local function lastName(element: ReviewElement): string
		return string.match(element.path, "([^%.]+)$") or element.path
	end
	local function panelOf(element: ReviewElement): ReviewElement?
		return ancestorWhere(element, function(ancestor)
			return OVERLAY_PANELS[lastName(ancestor)] == true
		end)
	end
	local marked: { [number]: boolean } = {}
	for _, button in snapshot.elements do
		local name = lastName(button)
		if
			button.interactive
			and (name == "Close" or name == "CloseCommand")
			and labelOf(button) == nil
			and onScreen(button)
		then
			local panel = panelOf(button)
			if panel then
				marked[panel.index] = true
			end
		end
	end
	local doubled = 0
	for _, button in snapshot.elements do
		if doubled >= 3 then
			break
		end
		if not pressable(button) then
			continue
		end
		local label = labelOf(button)
		local lowered = if label then string.lower(label) else ""
		local first = string.match(lowered, "^(%a+) ")
		if label == nil or not (DISMISSALS[lowered] or (first ~= nil and LEAVING[first])) then
			continue
		end
		local panel = panelOf(button)
		if panel and marked[panel.index] then
			add("duplicate-close", "medium", button, "%s repeats the Close in the header", quote(label))
			doubled += 1
		end
	end
	for _, element in snapshot.elements do
		if element.stacked and element.visible then
			add("top-row-stacked", "medium", element, "the top row moved below a corner region")
		end
	end

	local oversized: { [number]: Oversized } = {}
	local oversizedOrder: { number } = {}
	for _, element in snapshot.elements do
		if not element.visible or (element.class ~= "TextButton" and element.class ~= "ImageButton") then
			continue
		end
		local scroller = ancestorWhere(element, isScroller)
		if scroller == nil or not onScreen(scroller) then
			continue
		end
		local rect, window = element.rect, scroller.rect
		if window.width < 48 or window.height < 48 then
			continue
		end
		local axis: string? = nil
		local size, room = 0, 0
		if rect.height > window.height + 1 then
			axis, size, room = "tall", rect.height, window.height
		elseif rect.width > window.width + 1 then
			axis, size, room = "wide", rect.width, window.width
		end
		if axis == nil then
			continue
		end
		local group = oversized[scroller.index]
		if group == nil then
			oversized[scroller.index] = { first = element, count = 1, axis = axis, size = size, room = room }
			table.insert(oversizedOrder, scroller.index)
		else
			group.count += 1
			group.size = math.max(group.size, size)
		end
	end
	for _, index in oversizedOrder do
		local group = oversized[index]
		add(
			"oversized-target",
			"medium",
			group.first,
			"%d control(s) up to %d px %s in a scroll area %d px %s",
			group.count,
			math.floor(group.size),
			group.axis,
			math.floor(group.room),
			group.axis
		)
	end

	if snapshot.touch == true then
		local small = math.min(snapshot.width, snapshot.height) <= 500
		local size = if small then 70 else 120
		local jump: ReviewRect = {
			x = snapshot.width - (if small then 95 else 170),
			y = snapshot.height - (if small then 90 else 210),
			width = size,
			height = size,
		}
		for _, element in snapshot.elements do
			if not element.interactive or not onScreen(element) then
				continue
			end
			local covered = ancestorWhere(element, isScroller) ~= nil
			for _, plate in prepared.plates do
				if plate ~= element and area(plate.rect) >= 0.35 * fullArea and within(plate.rect, element) then
					covered = true
					break
				end
			end
			if covered then
				continue
			end
			local rect = element.rect
			local overlapX = math.min(rect.x + rect.width, jump.x + jump.width) - math.max(rect.x, jump.x)
			local overlapY = math.min(rect.y + rect.height, jump.y + jump.height) - math.max(rect.y, jump.y)
			if overlapX > 0 and overlapY > 0 and overlapX * overlapY >= 0.2 * size * size then
				add(
					"touch-control-overlap",
					"medium",
					element,
					"a %dx%d px control covers %d%% of the Jump button area",
					math.floor(rect.width),
					math.floor(rect.height),
					math.floor(100 * overlapX * overlapY / (size * size))
				)
				break
			end
		end
	end
end

return { contacts = contacts, commands = commands }
