--!strict
local Audit = require("@verify/src/roblox/ui-audit")
local Devices = require("../../play/host/devices")
local Look = {}

export type Step = { tap: string?, wait: number? }

export type Screen = {
	device: string,
	label: string,
	png: string?,
	dump: string?,
	problem: string?,
	tap: string?,
	found: boolean?,
	target: string?,
}

export type Result = { screens: { Screen }, problem: string?, out: string, log: { string } }

export type Options = {
	project: string,
	devices: { string },
	steps: { Step },
	out: string,
	keep: boolean?,
	basePlace: string?,
}

export type Line = { text: string, y: number, x: number }

local function overlap(left: Audit.Rect, right: Audit.Rect): Audit.Rect?
	local x = math.max(left.x, right.x)
	local y = math.max(left.y, right.y)
	local width = math.min(left.x + left.width, right.x + right.width) - x
	local height = math.min(left.y + left.height, right.y + right.height) - y
	if width <= 1 or height <= 1 then
		return nil
	end
	return { x = x, y = y, width = width, height = height }
end

local function shown(element: Audit.Element): Audit.Rect?
	local rect: Audit.Rect? = element.rect
	for _, bound in { element.clip, element.scrollClip } do
		if rect and bound then
			rect = overlap(rect, bound)
		end
	end
	return rect
end

local function ink(element: Audit.Element): Audit.Rect?
	local text = element.text
	if
		text == nil
		or string.match(text.content, "%S") == nil
		or text.transparency >= 1
		or (element.opacity or 1) <= 0
	then
		return nil
	end
	local box, width, height = element.rect, text.bounds.width, text.bounds.height
	local x = if text.xAlignment == "Left"
		then box.x
		elseif text.xAlignment == "Right" then box.x + box.width - width
		else box.x + (box.width - width) / 2
	local y = if text.yAlignment == "Top"
		then box.y
		elseif text.yAlignment == "Bottom" then box.y + box.height - height
		else box.y + (box.height - height) / 2
	local visible = shown(element)
	return if visible then overlap({ x = x, y = y, width = width, height = height }, visible) else nil
end

function Look.pageIndicatorProblems(dump: Audit.Dump): { Audit.Violation }
	local dots: { { path: string, rect: Audit.Rect } } = {}
	for _, element in dump.elements do
		local rect = if element.visible and string.match(element.path, "%.Indicators%.[^%.]+%.Dot$")
			then shown(element)
			else nil
		if rect then
			table.insert(dots, { path = element.path, rect = rect })
		end
	end
	local problems: { Audit.Violation } = {}
	if #dots == 0 then
		return problems
	end
	for _, element in dump.elements do
		if not element.visible or string.find(element.path, ".Indicators.", 1, true) then
			continue
		end
		local text = ink(element)
		if text == nil then
			continue
		end
		for _, dot in dots do
			if overlap(text, dot.rect) then
				local problem: Audit.Violation = {
					rule = "page-indicator-overlap",
					severity = "high",
					path = element.path,
					detail = "a page indicator covers the text: " .. dot.path,
				}
				table.insert(problems, problem)
				break
			end
		end
	end
	return problems
end

function Look.presentationProblems(dump: Audit.Dump): { Audit.Violation }
	local problems: { Audit.Violation } = {}
	for _, element in dump.elements do
		if not element.visible or not element.selectionGroup or not string.match(element.path, "%.SheetPanel$") then
			continue
		end
		local root = dump.roots[element.root]
		local room = if root
			then root.rect
			else { x = 0, y = 0, width = dump.screen.width, height = dump.screen.height }
		local rect = element.rect
		if
			rect.width <= 0
			or rect.height <= 0
			or rect.x < room.x - 1
			or rect.y < room.y - 1
			or rect.x + rect.width > room.x + room.width + 1
			or rect.y + rect.height > room.y + room.height + 1
		then
			local problem: Audit.Violation = {
				rule = "modal-presentation",
				severity = "high",
				path = element.path,
				detail = "the Sheet has not entered the player viewport",
			}
			table.insert(problems, problem)
		end
	end
	return problems
end

Look.DEVICES = (function(): { string }
	local ids: { string } = {}
	for _, device in Devices.list do
		table.insert(ids, device.id)
	end
	return ids
end)()

function Look.parseSteps(taps: { string }, wait: number?): { Step }
	local steps: { Step } = {}
	for _, text in taps do
		table.insert(steps, { tap = text, wait = wait })
	end
	return steps
end

local function slug(text: string): string
	local lowered = string.lower((string.gsub(text, "[^%w]+", "-")))
	return string.sub((string.gsub(lowered, "^%-+", "")), 1, 24)
end

return {
	DEVICES = Look.DEVICES,
	pageIndicatorProblems = Look.pageIndicatorProblems,
	parseSteps = Look.parseSteps,
	presentationProblems = Look.presentationProblems,
	slug = slug,
}
