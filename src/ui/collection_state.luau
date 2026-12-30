--!strict
--!native
local ThemeTypes = require("./theme_types")
local TreeTypes = require("./collection_tree")
local activation = require("./activation")
local createSelection = require("./collection_selection")
local reducedMotion = require("./motion").reduced
local adaptive = require("./adaptive")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")
local themeSupport = require("./theme_support")
export type PooledRow = { node: Frame, owner: ComposeTypes.Owner }
export type Preparing = {
	ready: ComposeTypes.ReadOnlyValue<boolean>,
	content: GuiObject,
	placement: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
	painted: boolean,
	shown: ComposeTypes.Value<boolean>?,
	settle: (() -> ())?,
	born: number,
}
export type View<V, K> = {
	spec: CollectionTypes.CollectionShape<V, K>,
	kind: ComposeTypes.OrderedCollectionLayoutKind,
	keyOf: (V, number) -> K,
	tree: TreeTypes.Tree<V, K>?,
	actionsWrapped: boolean?,
	source: (ComposeTypes.Use) -> { V },
	viewport: ComposeTypes.Value<ComposeTypes.OrderedCollectionViewport>,
	cross: ComposeTypes.Value<number>,
	window: ComposeTypes.Value<number>,
	mountedVersion: ComposeTypes.Value<number>,
	status: ComposeTypes.Value<ComposeTypes.OrderedCollectionStatus>,
	controls: ComposeTypes.OrderedCollectionControls<K>,
	selection: ComposeTypes.Value<CollectionTypes.Selection<K>>,
	coordinator: ComposeTypes.Value<{}?>,
	selectionMode: "none" | "single" | "multiple",
	selectRow: (K, V, InputObject?) -> (),
	extendSelection: (K?, K) -> (),
	measured: ComposeTypes.Value<{ [K]: number }>,
	containsCards: ComposeTypes.Value<boolean>,
	horizontal: boolean,
	cardsMode: boolean,
	preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput>?,
	frames: ComposeTypes.Frames,
	reduced: () -> boolean,
	unit: Frame,
	unitSize: ComposeTypes.ReadOnlyValue<Vector2>,
	focusActive: ComposeTypes.Value<boolean>,
	noFocusCandidates: { V },
	initialFollow: boolean,
	focusedPath: { string },
	focusOwned: boolean,
	armPaging: (() -> ())?,
	scope: ComposeTypes.FocusScope<K>?,
	mounted: { [K]: Frame? },
	slotKeys: { [Frame]: ComposeTypes.ReadOnlyValue<K> },
	nodeOf: (K) -> Frame?,
	cellEdits: { [K]: { activation.EditAction } },
	placed: { [K]: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement> },
	poolOwner: ComposeTypes.Owner,
	rowParent: Frame?,
	rowSignals: boolean,
	preparing: { [Frame]: Preparing },
	retiring: { [Frame]: () -> () },
	waiting: ComposeTypes.Value<number>,
	layouts: ComposeTypes.Value<number>,
	nextFrame: (work: () -> ()) -> () -> (),
	pool: ComposeTypes.Pool<PooledRow>,
	mainEdge: (ComposeTypes.Use?, number?) -> number,
	crossEdge: (ComposeTypes.Use?) -> number,
	gridColumns: (ComposeTypes.Use?, number) -> number,
	cardLayout: (ComposeTypes.Use?) -> (number, number),
	fullSizes: (ComposeTypes.Use) -> { [K]: number },
}
local EMPTY_STATUS: ComposeTypes.OrderedCollectionStatus = {
	mode = "windowed",
	direction = "vertical",
	total = 0,
	retained = 0,
	first = 0,
	last = 0,
	firstRow = 0,
	lastRow = 0,
	rowCount = 0,
	extent = 0,
	following = false,
	measured = 0,
}
local function belongsTo(node: Instance?, ancestor: Instance): boolean
	return node ~= nil and (node == ancestor or node:IsDescendantOf(ancestor))
end
local function findSelectable(node: Instance, names: { string }?, depth: number): GuiObject?
	if node:IsA("GuiObject") and (not node.Visible or not node.Interactable) then
		return nil
	end
	if names and names[depth] then
		for _, child in node:GetChildren() do
			if child.Name == names[depth] then
				local found = findSelectable(child, names, depth + 1)
				if found then
					return found
				end
			end
		end
	end
	if node:IsA("GuiObject") and node.Selectable and node.Visible and node.Interactable then
		return node
	end
	for _, child in node:GetChildren() do
		local found = findSelectable(child, nil, 1)
		if found then
			return found
		end
	end
	return nil
end
local function peek<T>(readable: ComposeTypes.ReadOnlyValue<T>): T
	return readable:peek()
end
local function indexOf<V, K>(rows: { V }, keyOf: (V, number) -> K, wanted: K): number?
	for index, item in rows do
		if keyOf(item, index) == wanted then
			return index
		end
	end
	return nil
end
local function pathWithin(node: Instance, row: Instance?): { string }
	local path: { string } = {}
	local current: Instance? = node
	while current and current ~= row do
		table.insert(path, 1, current.Name)
		current = current.Parent
	end
	return path
end
local function inView(
	mode: ComposeTypes.OrderedCollectionMode?,
	at: ComposeTypes.Placement?,
	window: ComposeTypes.OrderedCollectionViewport
): boolean
	return mode == "all"
		or window.size <= 0
		or (at ~= nil and at.offset + at.size > window.offset and at.offset < window.offset + window.size)
end
local function statusOf(
	ctx: Types.Context,
	authored: (
		ComposeTypes.Value<ComposeTypes.OrderedCollectionStatus>
		| ComposeTypes.Value<ComposeTypes.OrderedCollectionStatus?>
	)?
): ComposeTypes.Value<ComposeTypes.OrderedCollectionStatus>
	local status = (authored or ctx.Compose.cell(EMPTY_STATUS)) :: ComposeTypes.Value<
		ComposeTypes.OrderedCollectionStatus
	>
	if status:peek() == nil then
		status:set(EMPTY_STATUS)
	end
	return status
end
local function pruneSizes<V, K>(
	ctx: Types.Context,
	source: (ComposeTypes.Use) -> { V },
	keyOf: (V, number) -> K,
	sizes: ComposeTypes.Value<{ [K]: number }>
): ()
	ctx.Compose.watch(function(use: ComposeTypes.Use)
		local rows = source(use)
		if next(sizes:peek()) == nil then
			return
		end
		local valid: { [K]: boolean } = {}
		for index, item in rows do
			valid[keyOf(item, index)] = true
		end
		local kept: { [K]: number } = {}
		local changed = false
		for key, size in sizes:peek() do
			if valid[key] then
				kept[key] = size
			else
				changed = true
			end
		end
		if changed then
			sizes:set(kept)
		end
	end)
end
local function keyReader(key: unknown, name: string): (unknown, number) -> unknown
	if key == nil then
		return function(item: unknown, _index: number): unknown
			return item
		end
	end
	if type(key) == "string" then
		assert(key ~= "", `{name}: key field must not be empty`)
		return function(item: unknown, _index: number): unknown
			return tostring((item :: { [string]: unknown })[key])
		end
	end
	assert(type(key) == "function", `{name}: key must be a function or a field name`)
	return key :: (unknown, number) -> unknown
end
local function create<V, K>(
	ctx: Types.Context,
	spec: CollectionTypes.CollectionShape<V, K>,
	kind: ComposeTypes.OrderedCollectionLayoutKind,
	keyOf: (V, number) -> K,
	tree: TreeTypes.Tree<V, K>?,
	actionsWrapped: boolean?,
	source: (ComposeTypes.Use) -> { V }
): View<V, K>
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local read = ctx.read
	local readNumber = read<<number>>
	local readSource = ctx.readSource
	local observe = ctx.observe
	local D2, E = ctx.types.UDim2, ctx.types.Enum
	local initialViewport: ComposeTypes.OrderedCollectionViewport = { offset = 0, size = 0 }
	local viewport = Compose.cell(initialViewport)
	local cross, window, mountedVersion = Compose.cell(0), Compose.cell(math.huge), Compose.cell(0)
	local status = statusOf(ctx, spec.status)
	local controls: ComposeTypes.OrderedCollectionControls<K> = spec.controls or {}
	local selection: ComposeTypes.Value<CollectionTypes.Selection<K>>
	if spec.selection then
		selection = spec.selection
	else
		local initialSelection: CollectionTypes.Selection<K> = {}
		selection = Compose.cell(initialSelection)
	end
	local coordinator = Compose.cell<<{}?>>(nil)
	local selectionMode: "none" | "single" | "multiple" = spec.selectionMode
		or (if spec.selection or spec.onSelectionChange then "single" else "none")
	local selectRow, extendSelection = createSelection(ctx, spec, source, keyOf, controls, selection, selectionMode)
	local measured: ComposeTypes.Value<{ [K]: number }> = Compose.cell({})
	local containsCards = Compose.cell(false)
	local horizontal = spec.direction == "horizontal"
	local cardsMode = spec.itemSize == "cards"
	assert(not cardsMode or horizontal, 'Facet collection: itemSize = "cards" needs a horizontal list')
	assert(spec.cards == nil or cardsMode, 'Facet collection: cards needs itemSize = "cards"')
	local preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput>? = if ctx.config.userInputService
		then observe.PreferredInput(ctx.config.userInputService)
		else nil
	local frames = assert(runtime.host.frames)
	local motionReduced = reducedMotion(ctx)
	local function reduced(): boolean
		return if spec.reducedMotion == nil then motionReduced() else read(spec.reducedMotion) == true
	end
	local unit = Host.Frame {
		Name = "LayoutUnit",
		Size = D2.fromOffset(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}
	local unitSize = observe.AbsoluteSize(unit)
	local focusActive = Compose.cell(spec.focus ~= nil or spec.initialFocus ~= nil or spec.autoFocus == true)
	local noFocusCandidates: { V } = {}
	local initialFollow = read(spec.follow) == "end" and spec.CanvasPosition == nil
	local mounted: { [K]: Frame? } = {}
	local slotKeys: { [Frame]: ComposeTypes.ReadOnlyValue<K> } = {}
	local function nodeOf(key: K): Frame?
		local node = mounted[key]
		local slot = if node then slotKeys[node] else nil
		if node and (slot == nil or slot:peek() == key) then
			return node
		end
		for candidate, held in slotKeys do
			if held:peek() == key then
				return candidate
			end
		end
		return nil
	end
	local cellEdits: { [K]: { activation.EditAction } } = {}
	local placed: { [K]: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement> } = {}
	local poolOwner = Compose.owner.createChild(assert(Compose.currentOwner()))
	local preparing: { [Frame]: Preparing } = {}
	local retiring: { [Frame]: () -> () } = {}
	local waiting = Compose.cell(0)
	local resume: (() -> ())? = nil
	local layouts = Compose.cell(0)
	local function nextFrame(work: () -> ()): () -> ()
		local stop: (() -> ())? = nil
		local function cancel()
			local held = stop
			stop = nil
			if held then
				held()
			end
		end
		Compose.cleanup(cancel)
		return function()
			if stop == nil then
				stop = frames.onFrame(function()
					cancel()
					work()
				end)
			end
		end
	end
	local laidOut = nextFrame(function()
		layouts:set(layouts:peek() + 1)
	end)
	local seenSizes: { [K]: number }? = nil
	local seenCross = -1
	local function required(node: Frame, entry: Preparing): boolean
		local idle = node.Parent == nil and entry.born ~= layouts:peek()
		return not idle and inView(spec.mode, entry.placement:peek(), viewport:peek())
	end
	local function reveal(entry: Preparing): ()
		entry.painted = true
		local shown = entry.shown
		if shown then
			shown:set(true)
		elseif tree then
			ctx.fadeTo(entry.content, 0)
		else
			local content = entry.content
			if content:IsA("CanvasGroup") then
				content.GroupTransparency = 0
			end
		end
		entry.content:SetAttribute("FacetCollectionReady", true)
	end
	local function itemExtent(use: ComposeTypes.Use?): number
		return read(spec.itemSize or 40, use) :: number
	end
	if tree then
		Compose.watch(function(use: ComposeTypes.Use)
			local size = use(viewport).size
			tree.preview:set(
				if spec.mode == "all"
					then math.huge
					else math.ceil(size / math.max(1, itemExtent(use))) + (spec.overscan or 2) * 2
			)
		end)
		Compose.cleanup(function()
			if resume then
				resume()
			end
		end)
	end
	Compose.watch(function(use: ComposeTypes.Use)
		use(waiting)
		use(viewport)
		use(layouts)
		local pending = tree ~= nil and use(tree.preparing)
		for node, entry in preparing do
			if required(node, entry) and not use(entry.ready) then
				local sizes, across = use(measured), use(cross)
				if node.Parent == nil or sizes ~= seenSizes or across ~= seenCross then
					seenSizes, seenCross = sizes, across
					laidOut()
				end
				return
			end
		end
		for node, entry in preparing do
			if use(entry.ready) then
				reveal(entry)
				preparing[node] = nil
				local settle = entry.settle
				if settle then
					entry.settle = nil
					settle()
				end
			end
		end
		waiting:set(0)
		for node, release in retiring do
			retiring[node] = nil
			release()
		end
		if pending and resume == nil then
			resume = frames.onFrame(function()
				assert(resume)()
				resume = nil
				for node, entry in preparing do
					if required(node, entry) and not entry.ready:peek() then
						return
					end
				end
				assert(tree).resume()
			end)
		end
	end)
	local pool: ComposeTypes.Pool<PooledRow> = Compose.createPool({
		maxRetained = spec.maxRetained or 32,
		create = function()
			local owner = Compose.owner.createChild(poolOwner)
			local node = Compose.withOwner(owner, function(): Frame
				local nativeProps: Types.FrameProps = {
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ClipsDescendants = false,
				}
				return Host.Frame(nativeProps)
			end)
			return { node = node, owner = owner }
		end,
		reset = function(record: PooledRow)
			if record.node.Parent ~= nil then
				record.node.Parent = nil
			end
		end,
		destroy = function(record: PooledRow)
			Compose.owner.dispose(record.owner)
			record.node:Destroy()
		end,
	})
	local function edgeOf(gutter: Types.Input<number>?, use: ComposeTypes.Use?): number
		return if kind == "grid" then math.ceil(math.max(0, read<<number>>(gutter or 0, use)) / 2) else 0
	end

	local function plateReach(use: ComposeTypes.Use?): number
		return themeSupport.plateReach(read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use))
	end
	local function mainEdge(use: ComposeTypes.Use?, room: number?): number
		local edge = edgeOf(spec.gap, use)
		if not readSource(containsCards, use) then
			return edge
		end
		edge = math.max(edge, plateReach(use))
		local extent = itemExtent(use)
		for _, size in readSource(measured, use) do
			extent = math.max(extent, size)
		end
		for _, size in read(spec.measured or {}, use) do
			extent = math.max(extent, size)
		end
		if spec.mode ~= "all" then
			extent = math.min(extent, room or readSource(window, use))
		end
		return math.max(edge, math.ceil(extent * math.max(0, ctx.metric("motion.materialize.lift", use) - 1)))
	end
	local function gridColumns(use: ComposeTypes.Use?, available: number): number
		if kind ~= "grid" then
			return 1
		end
		if spec.minColumnWidth == nil then
			return math.max(1, math.floor(readNumber(spec.columns or 1, use)))
		end
		local fitted = adaptive.columnsFor(
			available,
			readNumber(spec.minColumnWidth, use),
			readNumber(spec.crossGap or spec.gap or 0, use)
		)
		local columns = math.max(fitted, readNumber(spec.minColumns or 1, use))
		if not spec.hug or spec.slots ~= nil then
			return columns
		end
		local items = source(use or peek)
		return math.min(columns, math.max(1, #items))
	end
	local function crossEdge(use: ComposeTypes.Use?): number
		local edge = edgeOf(spec.crossGap or spec.gap, use)
		if not readSource(containsCards, use) then
			return edge
		end
		edge = math.max(edge, plateReach(use))
		local available = readSource(cross, use)
		local columns = gridColumns(use, available)
		return math.max(
			edge,
			math.ceil(available / columns * math.max(0, ctx.metric("motion.materialize.lift", use) - 1))
		)
	end
	local function cardLayout(use: ComposeTypes.Use?): (number, number)
		local options: { perView: number?, minWidth: number?, peek: number? } = spec.cards or {}
		local available = if use then use(viewport).size else viewport:peek().size
		local gap: number = read<<number>>(spec.gap or 0, use)
		local touch = preferred ~= nil and readSource(preferred, use) == E.PreferredInput.Touch
		local perView = options.perView
			or if touch and available < adaptive.BREAKPOINTS.regular
				then 1
				else adaptive.columnsFor(available, options.minWidth or 200, gap)
		local peek = options.peek
			or if perView == 1 and options.perView == nil then math.clamp(available * 0.1, 24, 56) else 0
		local extent = (available - peek - gap * (perView - 1) - (if peek > 0 then gap else 0)) / perView
		return math.max(1, math.floor(extent)), perView
	end
	local function fullSizes(use: ComposeTypes.Use): { [K]: number }
		local combined = table.clone(use(measured))
		for key, size in read(spec.measured or {}, use) do
			combined[key] = size
		end
		return combined
	end
	return {
		spec = spec,
		kind = kind,
		keyOf = keyOf,
		tree = tree,
		actionsWrapped = actionsWrapped,
		source = source,
		viewport = viewport,
		cross = cross,
		window = window,
		mountedVersion = mountedVersion,
		status = status,
		controls = controls,
		selection = selection,
		coordinator = coordinator,
		selectionMode = selectionMode,
		selectRow = selectRow,
		extendSelection = extendSelection,
		measured = measured,
		containsCards = containsCards,
		horizontal = horizontal,
		cardsMode = cardsMode,
		preferred = preferred,
		frames = frames,
		reduced = reduced,
		unit = unit,
		unitSize = unitSize,
		focusActive = focusActive,
		noFocusCandidates = noFocusCandidates,
		initialFollow = initialFollow,
		focusedPath = {},
		focusOwned = false,
		armPaging = nil,
		scope = nil,
		mounted = mounted,
		slotKeys = slotKeys,
		nodeOf = nodeOf,
		cellEdits = cellEdits,
		placed = placed,
		poolOwner = poolOwner,
		rowParent = nil,
		rowSignals = spec.recycle == false or (ctx.config.guiService == nil and spec.focus ~= nil),
		preparing = preparing,
		retiring = retiring,
		waiting = waiting,
		layouts = layouts,
		nextFrame = nextFrame,
		pool = pool,
		mainEdge = mainEdge,
		crossEdge = crossEdge,
		gridColumns = gridColumns,
		cardLayout = cardLayout,
		fullSizes = fullSizes,
	}
end
return {
	create = create,
	belongsTo = belongsTo,
	findSelectable = findSelectable,
	peek = peek,
	indexOf = indexOf,
	pathWithin = pathWithin,
	inView = inView,
	statusOf = statusOf,
	pruneSizes = pruneSizes,
	keyReader = keyReader,
}
