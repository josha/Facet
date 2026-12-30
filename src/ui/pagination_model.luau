--!strict
local Content = require("./content_types")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local ContentProps = require("./content_props")
local window = require("./pagination_window")

export type Entry = {
	kind: "page" | "gap" | "label" | "first" | "previous" | "next" | "last",
	key: string,
	page: number?,
}
export type State = { current: number?, count: number?, hasPrevious: boolean, hasNext: boolean }

local MAX_SAFE = 9007199254740991
local MAX_WINDOW = 20
local SAMPLED = 64

local function isPage(value: unknown): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) <= MAX_SAFE
end
local function isCount(value: unknown): boolean
	return value == nil or (type(value) == "number" and isPage(value) and value >= 0)
end
local function isFlag(value: unknown): boolean
	return value == nil or type(value) == "boolean"
end
local function windowCount(key: string, value: number?)
	assert(
		value == nil or (isPage(value) and value >= 0 and value <= MAX_WINDOW),
		`Facet UI.Pagination: {key} is a whole number from 0 to {MAX_WINDOW}`
	)
end

local function check(ctx: Types.Context, spec: ContentProps.PaginationSpec): ()
	local read, E = ctx.read, ctx.types.Enum
	local function flag(key: string, source: unknown)
		assert(isFlag(read(source)), `Facet UI.Pagination: {key} is a boolean or a readable boolean`)
	end
	assert(isPage(read(spec.page)), "Facet UI.Pagination: page is required: a finite whole number or a readable of one")
	assert(type(spec.onChange) == "function", "Facet UI.Pagination: onChange(nextPage) is required")
	assert(
		isCount(read(spec.pageCount)),
		"Facet UI.Pagination: pageCount is a whole number of 0 or more, or nil for an unknown count"
	)
	flag("hasNext", spec.hasNext)
	flag("hasPrevious", spec.hasPrevious)
	flag("enabled", spec.enabled)
	windowCount("siblingCount", spec.siblingCount)
	windowCount("boundaryCount", spec.boundaryCount)
	assert(
		spec.showFirstLast == nil or type(spec.showFirstLast) == "boolean",
		"Facet UI.Pagination: showFirstLast is a boolean"
	)
	local form = spec.form or "numbers"
	assert(
		form == "numbers" or form == "arrows" or form == "label" or form == "step",
		"Facet UI.Pagination: form is numbers, arrows, label or step"
	)
	local format = spec.label
	assert(
		format == nil or type(format) == "function",
		"Facet UI.Pagination: label is a function (page, count) that returns a string"
	)
	local direction = spec.direction or "ltr"
	assert(direction == "ltr" or direction == "rtl", "Facet UI.Pagination: direction is ltr or rtl")
	local automatic = read(spec.AutomaticSize)
	assert(
		automatic ~= E.AutomaticSize.X and automatic ~= E.AutomaticSize.XY,
		"Facet UI.Pagination: AutomaticSize cannot include X. The window narrows to the width that it is offered"
	)
end

local function arrange(
	st: State,
	form: Content.PaginationForm,
	sibling: number,
	boundary: number,
	showFirstLast: boolean,
	direction: "ltr" | "rtl",
	floor: (ComposeTypes.Use?) -> number,
	gap: (ComposeTypes.Use?) -> number,
	ellipsisBounds: ComposeTypes.ReadOnlyValue<Vector2>,
	offered: ComposeTypes.ReadOnlyValue<number>,
	slotWidth: (number, ComposeTypes.Use?) -> number,
	use: ComposeTypes.Use
): { Entry }
	local out: { Entry } = {}
	local current = st.current
	if current == nil then
		out[#out + 1] = { kind = "label", key = "label" }
		return out
	end
	local chosen: Content.PaginationForm = form
	if chosen == "numbers" and st.count == nil then
		chosen = "label"
	end
	local pages: { window.Entry } = {}
	if chosen == "numbers" then
		pages = window(current, assert(st.count), sibling, boundary)
		local spacing = gap(use)
		local arrows = 2 + (if showFirstLast then 2 else 0)
		local function need(): number
			local total, previous: number? = arrows * (floor(use) + spacing), nil
			for _, entry in pages do
				if previous ~= nil and entry.page > previous + 1 then
					total += use(ellipsisBounds).X + spacing
				end
				total += slotWidth(entry.page, use) + spacing
				previous = entry.page
			end
			return total
		end
		local width = use(offered)
		local room = if width > 0 then width else math.huge
		while need() > room do
			local drop: number? = nil
			for _, role in { "boundary", "neighbor" } do
				for index, entry in pages do
					if entry.role == role then
						local distance = math.abs(entry.page - current)
						local best = if drop ~= nil then math.abs(pages[drop].page - current) else -1
						if distance > best or (distance == best and drop ~= nil and entry.page > pages[drop].page) then
							drop = index
						end
					end
				end
				if drop ~= nil then
					break
				end
			end
			if drop == nil then
				break
			end
			table.remove(pages, drop)
		end
		if need() > room then
			chosen = "label"
		end
	end
	if showFirstLast then
		out[#out + 1] = { kind = "first", key = "first" }
	end
	out[#out + 1] = { kind = "previous", key = "previous" }
	if chosen == "numbers" then
		local previous: number? = nil
		for _, entry in pages do
			if previous ~= nil and entry.page > previous + 1 then
				out[#out + 1] = { kind = "gap", key = `gap-{previous}` }
			end
			out[#out + 1] = { kind = "page", key = tostring(entry.page), page = entry.page }
			previous = entry.page
		end
	elseif chosen == "label" or chosen == "step" then
		out[#out + 1] = { kind = "label", key = "label" }
	end
	out[#out + 1] = { kind = "next", key = "next" }
	if showFirstLast and st.count ~= nil then
		out[#out + 1] = { kind = "last", key = "last" }
	end
	if direction == "rtl" then
		local reversed: { Entry } = {}
		for index = #out, 1, -1 do
			table.insert(reversed, out[index])
		end
		out = reversed
	end
	return out
end

return {
	MAX_SAFE = MAX_SAFE,
	SAMPLED = SAMPLED,
	isPage = isPage,
	isCount = isCount,
	isFlag = isFlag,
	check = check,
	arrange = arrange,
}
