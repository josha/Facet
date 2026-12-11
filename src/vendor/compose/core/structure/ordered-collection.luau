--!strict
--!native

local freeze: ({}) -> {} = table.freeze

local CoreTypes = require "../types"
local Children = require "../runtime/children"
local Diagnostics = require "../diagnostics"
local Host = require "../host"
local Layout = require "../collection/layout"
local Support = require "./support"
local Types = require "../reactive/types"
local retain = require "../collection/retain"
local cellModule = require "../reactive/cell"

export type Viewport = CoreTypes.OrderedCollectionViewport

export type Mode = CoreTypes.OrderedCollectionMode
export type Direction = CoreTypes.OrderedCollectionDirection
export type LayoutKind = CoreTypes.OrderedCollectionLayoutKind
export type Align = CoreTypes.OrderedCollectionAlign

export type LayoutOptions = CoreTypes.OrderedCollectionLayout

export type Status = CoreTypes.OrderedCollectionStatus

export type Controls<K> = CoreTypes.OrderedCollectionControls<K>

export type Options<V, K> = CoreTypes.OrderedCollectionOptions<V, K>

local KNOWN_FIELDS: { [string]: true } = {
	from = true,
	key = true,
	render = true,
	recycle = true,
	mode = true,
	viewport = true,
	direction = true,
	layout = true,
	overscan = true,
	measured = true,
	follow = true,
	followThreshold = true,
	status = true,
	controls = true,
}

local KNOWN_LAYOUT: { [string]: true } = {
	kind = true,
	columns = true,
	itemSize = true,
	gap = true,
	crossSize = true,
	crossGap = true,
}

local function numberOr(value: unknown, fallback: number): number
	if value == nil then
		return fallback
	end
	if type(value) == "number" and value == value then
		return value
	end
	return fallback
end

local identity = require("../reactive/graph").identityKey

local function geometryOptions(value: unknown): Layout.Options
	local supplied = Support.optionsOf(value, "OrderedCollection.layout", "kind = ..., itemSize = ...")
	Support.noUnknownFields(supplied, "OrderedCollection.layout", KNOWN_LAYOUT)
	assert(type(supplied) == "table")
	local layoutOptions: { [unknown]: unknown } = {}
	for key, item in supplied do
		layoutOptions[key] = item
	end
	local kind = layoutOptions.kind or "list"
	if kind ~= "list" and kind ~= "grid" then
		return Diagnostics.raise(
			"collection/unknown-layout",
			"OrderedCollection was given a layout kind it does not have",
			{
				primitive = "OrderedCollection",
				actual = Diagnostics.describe(layoutOptions.kind),
				expected = '"list" or "grid"',
			}
		)
	end
	return {
		count = 0,
		columns = if kind == "grid" then math.max(1, math.floor(numberOr(layoutOptions.columns, 1))) else 1,
		rowSize = numberOr(layoutOptions.itemSize, 1),
		gap = numberOr(layoutOptions.gap, 0),
		crossSize = numberOr(layoutOptions.crossSize, 0),
		crossGap = numberOr(layoutOptions.crossGap, 0),
	}
end

local function orderedCollection<V, K>(options: Options<V, K>): Children.Directive
	local settings = Support.optionsOf(options, "OrderedCollection", "from = ..., render = ...")
	Support.noUnknownFields(settings, "OrderedCollection", KNOWN_FIELDS)

	local source: Types.Body<{ V }> = Support.sourceOf(settings.from, "OrderedCollection", "from")
	if (settings.render == nil) == (settings.recycle == nil) then
		return Diagnostics.raise(
			"collection/render-or-recycle",
			"OrderedCollection needs exactly one of render and recycle",
			{
				primitive = "OrderedCollection",
				expected = "render = function(value, placement, key) or recycle = function(value, placement, key)",
				contract = "render mounts one row per key; recycle reuses rows and passes the key as a readable",
				fix = "pass render, or pass recycle when row content can follow a changing key",
			}
		)
	end
	local render: ((Types.ReadOnlyValue<V>, Types.ReadOnlyValue<Layout.Placement>, K) -> Host.Node)? = if settings.render
			~= nil
		then Support.builderOf(settings.render, "OrderedCollection", "render")
		else nil
	local recycle: ((Types.ReadOnlyValue<V>, Types.ReadOnlyValue<Layout.Placement>, Types.ReadOnlyValue<K>) -> Host.Node)? = if settings.recycle
			~= nil
		then Support.builderOf(settings.recycle, "OrderedCollection", "recycle")
		else nil

	local keyOf: (value: V, index: number) -> K
	if settings.key ~= nil then
		keyOf = Support.builderOf(settings.key, "OrderedCollection", "key")
	else
		keyOf = identity
	end

	local mode: Mode = settings.mode or "all"
	if mode ~= "all" and mode ~= "windowed" then
		return Diagnostics.raise("collection/unknown-mode", "OrderedCollection was given a mode it does not have", {
			primitive = "OrderedCollection",
			actual = Diagnostics.describe(settings.mode),
			expected = '"all" or "windowed"',
			contract = "the retention policy is explicit; there is no population at which one becomes the other",
		})
	end

	local direction: Direction = settings.direction or "vertical"
	if direction ~= "vertical" and direction ~= "horizontal" then
		return Diagnostics.raise(
			"collection/unknown-direction",
			"OrderedCollection was given a direction it does not have",
			{
				primitive = "OrderedCollection",
				actual = Diagnostics.describe(settings.direction),
				expected = '"vertical" or "horizontal"',
			}
		)
	end

	local layoutBody: Types.Body<unknown>? = nil
	local initialLayout: Layout.Options
	local layout = settings.layout
	local readableLayout = cellModule.asValue(layout)
	if type(layout) == "function" then
		layoutBody = layout
		initialLayout = geometryOptions {}
	elseif readableLayout ~= nil then
		layoutBody = function(use: Types.Use): unknown
			return use(readableLayout)
		end
		initialLayout = geometryOptions {}
	else
		initialLayout = geometryOptions(layout or {})
	end
	local overscan = math.max(0, math.floor(numberOr(settings.overscan, 0)))
	local followThreshold = numberOr(settings.followThreshold, 4)
	local followEnd = settings.follow == "end"

	local viewportBody: Types.Body<Viewport>
	if settings.viewport ~= nil then
		viewportBody = Support.sourceOf(settings.viewport, "OrderedCollection", "viewport")
	elseif mode == "windowed" then
		return Diagnostics.raise("collection/no-viewport", 'OrderedCollection mode = "windowed" needs a viewport', {
			primitive = "OrderedCollection",
			contract = "a windowed collection retains what the viewport covers, so it has to be told where it is",
			fix = 'pass viewport = a cell holding { offset = ..., size = ... }, or use mode = "all"',
		})
	end

	local measuredBody: Types.Body<{ [K]: number }>? = nil
	if settings.measured ~= nil then
		measuredBody = Support.sourceOf(settings.measured, "OrderedCollection", "measured")
	end

	local statusCell = if settings.status == nil
		then nil
		else Support.writableOf(settings.status, "OrderedCollection", "status")
	local controls = settings.controls
	if controls ~= nil and type(controls) ~= "table" then
		return Diagnostics.raise("collection/controls-not-a-table", "OrderedCollection cannot fill in these controls", {
			key = "controls",
			actual = Diagnostics.describe(controls),
			expected = "a table, which the collection fills in on mount",
			contract = "controls is an out-parameter: the collection writes its query functions into it",
			fix = "pass a table you keep -- local controls = {} -- and read controls.placementOf after mounting",
		})
	end

	return function(mountPoint: Children.MountPoint)
		local builtFor: { V }? = nil
		local indexMap: { [K]: number }? = nil
		local mountLayout = table.clone(initialLayout)
		local geometry = Layout.create(mountLayout)
		local applied: { [K]: number } = {}

		local appliedFrom: { [K]: number }? = nil
		local measuredCount = 0
		local following = followEnd
		local lastOffset: number? = nil
		local lastOffsetRevision: number? = nil
		local requestedOffset: number? = nil
		local anchorKey: K? = nil
		local anchorOffset = 0
		local anchorIndex = 0
		local measurementsChanged = false

		local placements: { [number]: Layout.Placement } = {}
		local cachedFirst, cachedLast = 1, 0
		local selection: retain.Selection<V, Layout.Placement, K> = { values = {}, keys = {}, states = {} }
		local published: Status? = nil
		local windowRange: Layout.Range = { first = 1, last = 0, firstRow = 1, lastRow = 0 }
		local anchorRange: Layout.Range = { first = 1, last = 0, firstRow = 1, lastRow = 0 }
		local wholeRange: Layout.Range = { first = 1, last = 0, firstRow = 1, lastRow = 0 }

		local function geometryChanged()
			table.clear(placements)
			cachedFirst, cachedLast = 1, 0
		end

		local function placementFor(index: number): Layout.Placement
			local held = placements[index]
			if held ~= nil then
				return held
			end
			local made = Layout.placementOf(geometry, index)
			freeze(made)
			placements[index] = made
			return made
		end

		local function keyIndex(): { [K]: number }
			local existing = indexMap
			if existing ~= nil then
				return existing
			end
			local list = builtFor
			if list == nil then
				return {}
			end
			local map: { [K]: number } = {}
			for index = 1, #list do
				map[keyOf(list[index], index)] = index
			end
			indexMap = map
			return map
		end

		local function rebuild(list: { V }, layout: Layout.Options)
			local previous = geometry
			indexMap = nil
			builtFor = list
			layout.count = #list
			local created = Layout.create(layout)
			geometry = created
			measurementsChanged = true
			if
				not previous.uniform
				or previous.columns ~= created.columns
				or previous.rowSize ~= created.rowSize
				or previous.gap ~= created.gap
				or previous.crossSize ~= created.crossSize
				or previous.crossGap ~= created.crossGap
			then
				geometryChanged()
			end
		end

		local function findAnchorIndex(list: { V }, wanted: K): number?
			local count = #list
			if anchorIndex >= 1 and anchorIndex <= count and keyOf(list[anchorIndex], anchorIndex) == wanted then
				return anchorIndex
			end
			for distance = 1, 64 do
				local before = anchorIndex - distance
				if before >= 1 and before <= count and keyOf(list[before], before) == wanted then
					return before
				end
				local after = anchorIndex + distance
				if after >= 1 and after <= count and keyOf(list[after], after) == wanted then
					return after
				end
			end
			return keyIndex()[wanted]
		end

		local function applyMeasurements(sizes: { [K]: number })
			local map = keyIndex()
			local moved = false
			for key in applied do
				local at = map[key]
				if sizes[key] == nil or at == nil then
					if at ~= nil and Layout.setItemSize(geometry, at, geometry.rowSize) then
						moved = true
					end
					applied[key] = nil
				end
			end

			measuredCount = 0
			for key, size in sizes do
				local at = map[key]
				if at ~= nil then
					applied[key] = size
					if Layout.setItemSize(geometry, at, size) then
						moved = true
					end
					measuredCount += 1
				end
			end
			measurementsChanged = false
			if moved then
				geometryChanged()
			end
		end

		if controls ~= nil then
			controls.indexOfKey = function(key: K): number?
				return keyIndex()[key]
			end
			controls.placementOf = function(index: number): Layout.Placement
				if index >= cachedFirst and index <= cachedLast then
					return placementFor(index)
				end
				local made = Layout.placementOf(geometry, index)
				freeze(made)
				return made
			end
			controls.offsetOf = function(index: number, align: Align?, size: number?): number
				local placement = Layout.placementOf(geometry, index)
				local viewportSize = numberOr(size, 0)
				local extent = Layout.totalExtent(geometry)
				local target: number
				if align == "end" then
					target = placement.offset + placement.size - viewportSize
				elseif align == "center" then
					target = placement.offset + placement.size / 2 - viewportSize / 2
				else
					target = placement.offset
				end
				return math.clamp(target, 0, math.max(0, extent - viewportSize))
			end
		end

		local function select(use: Types.Use, list: { V }): retain.Selection<V, Layout.Placement, K>
			local readLayout: Types.Body<unknown>? = layoutBody
			local layout = if readLayout ~= nil then geometryOptions(readLayout(use)) else mountLayout
			if
				list ~= builtFor
				or layout.columns ~= geometry.columns
				or layout.rowSize ~= geometry.rowSize
				or layout.gap ~= geometry.gap
				or layout.crossSize ~= geometry.crossSize
				or layout.crossGap ~= geometry.crossGap
			then
				rebuild(list, layout)
			end

			local readMeasured: Types.Body<{ [K]: number }>? = measuredBody
			if readMeasured ~= nil then
				local sizes = readMeasured(use)
				if measurementsChanged or sizes ~= appliedFrom then
					appliedFrom = sizes
					applyMeasurements(sizes)
				end
			end

			local count = #list
			local extent = Layout.totalExtent(geometry)
			local range: Layout.Range
			local viewportOffset = 0
			local viewportSize = extent
			local offsetRevision: number? = nil
			if mode == "windowed" then
				local read = viewportBody(use)
				viewportOffset = numberOr(read.offset, 0)
				viewportSize = numberOr(read.size, 0)
				offsetRevision = read.offsetRevision
				range = windowRange
			else
				wholeRange.first = 1
				wholeRange.last = count
				wholeRange.firstRow = if count > 0 then 1 else 0
				wholeRange.lastRow = geometry.rowCount
				range = wholeRange
			end

			local scrollChanged = lastOffset ~= nil
				and (viewportOffset ~= lastOffset or offsetRevision ~= lastOffsetRevision)
			local effectiveOffset = if not scrollChanged and requestedOffset ~= nil
				then requestedOffset
				else viewportOffset
			local desiredOffset: number? = nil
			if followEnd and mode == "windowed" then
				if lastOffset == nil or scrollChanged then
					local distanceFromEnd = extent - (viewportOffset + viewportSize)
					following = distanceFromEnd <= followThreshold
				end
				if following then
					desiredOffset = math.max(0, extent - viewportSize)
				end
			end

			if desiredOffset == nil and mode == "windowed" and anchorKey ~= nil and not scrollChanged then
				local at = findAnchorIndex(list, anchorKey)
				if at ~= nil then
					local moved = Layout.offsetOf(geometry, at) - anchorOffset
					if moved ~= 0 then
						desiredOffset = effectiveOffset + moved
					end
				end
			end
			if mode == "windowed" then
				effectiveOffset = math.clamp(desiredOffset or effectiveOffset, 0, math.max(0, extent - viewportSize))
				desiredOffset = if effectiveOffset ~= viewportOffset then effectiveOffset else nil
				Layout.rangeInto(geometry, effectiveOffset, viewportSize, overscan, windowRange)
			end
			requestedOffset = desiredOffset

			local first = range.first
			local last = range.last
			local values, keys, states = selection.values, selection.keys, selection.states
			local retained = 0
			for index = first, last do
				local value = list[index]
				retained += 1
				values[retained] = value
				keys[retained] = keyOf(value, index)
				states[retained] = placementFor(index)
			end
			for index = #values, retained + 1, -1 do
				values[index] = nil
				keys[index] = nil
				states[index] = nil
			end
			for index = cachedFirst, math.min(cachedLast, first - 1) do
				placements[index] = nil
			end
			for index = math.max(cachedFirst, last + 1), cachedLast do
				placements[index] = nil
			end
			cachedFirst, cachedLast = first, last

			lastOffset = viewportOffset
			lastOffsetRevision = offsetRevision

			if retained > 0 then
				anchorIndex = if mode == "windowed"
					then Layout.rangeInto(geometry, effectiveOffset, viewportSize, 0, anchorRange).first
					else first
				anchorKey = keyOf(list[anchorIndex], anchorIndex)
				anchorOffset = Layout.offsetOf(geometry, anchorIndex)
			else
				anchorKey = nil
				anchorOffset = 0
				anchorIndex = 0
			end

			if statusCell ~= nil then
				local previous = published
				if
					previous == nil
					or previous.total ~= count
					or previous.retained ~= retained
					or previous.first ~= first
					or previous.last ~= last
					or previous.firstRow ~= range.firstRow
					or previous.lastRow ~= range.lastRow
					or previous.rowCount ~= geometry.rowCount
					or previous.extent ~= extent
					or previous.following ~= following
					or previous.desiredOffset ~= desiredOffset
					or previous.measured ~= measuredCount
				then
					local fresh: Status = {
						mode = mode,
						direction = direction,
						total = count,
						retained = retained,
						first = first,
						last = last,
						firstRow = range.firstRow,
						lastRow = range.lastRow,
						rowCount = geometry.rowCount,
						extent = extent,
						following = following,
						desiredOffset = desiredOffset,
						measured = measuredCount,
					}
					published = fresh
					statusCell:set(fresh)
				end
			end

			return selection
		end

		local mount = retain {
			primitive = "OrderedCollection",
			source = source,
			key = keyOf,
			select = select,
			render = render,
			recycle = recycle,
			equals = function(current: Layout.Placement, incoming: Layout.Placement): boolean
				return current.index == incoming.index
					and current.row == incoming.row
					and current.column == incoming.column
					and current.offset == incoming.offset
					and current.size == incoming.size
					and current.crossOffset == incoming.crossOffset
					and current.crossSize == incoming.crossSize
			end,
		}
		return mount(mountPoint)
	end
end

return orderedCollection
