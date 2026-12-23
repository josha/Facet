--!strict
local ControlTypes = require("./control_types")
local activation = require("./activation")
local preparePaint = require("./collection_paint")
local reorder = require("./collection_reorder")
local policy = require("./collection_policy")
local travelEngine = require("./travel_engine")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local EngineTypes = require("./engine_types")
local CollectionTypes = require("./collection_types")
local State = require("./collection_state")
local Slots = require("./collection_slots")
local createHighlight = require("./collection_highlight")
local themeSupport = require("./theme_support")
return function<V, K>(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	view: State.View<V, K>,
	editor: reorder.Editor<V, K>?,
	slots: Slots.Slots<V, K>,
	rowEditor: reorder.Editor<V, K>?
): (CollectionTypes.Follow?) -> ComposeTypes.Child
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local read = ctx.read
	local readSource = ctx.readSource
	local observe = ctx.observe
	local D2, D, V2, E = ctx.types.UDim2, ctx.types.UDim, ctx.types.Vector2, ctx.types.Enum
	local gui = ctx.config.guiService
	local spec, tree = view.spec, view.tree
	local directSelection = (gui == nil and spec.focus ~= nil) or (gui ~= nil and spec.mode ~= "all")
	local rowSignals = view.rowSignals
	local kind: ComposeTypes.OrderedCollectionLayoutKind = view.kind
	local source, viewport, cross = view.source, view.viewport, view.cross
	local mountedVersion, status, controls, selection = view.mountedVersion, view.status, view.controls, view.selection
	local coordinator, selectionMode = view.coordinator, view.selectionMode
	local paintSelection = spec.selectionIndicator ~= false and selectionMode ~= "none"
	type Mark = {
		hit: TextButton?,
		logical: GuiObject,
		selected: ComposeTypes.Value<boolean>?,
		isSelected: boolean?,
		onlySelected: boolean,
	}
	local highlight = createHighlight(
		Compose,
		selection,
		spec.selection ~= nil or selectionMode ~= "none",
		function(mark: Mark, state: createHighlight.State, previous: createHighlight.State?)
			local on, only = state ~= "none", state == "only"
			local shownOn: boolean? = if previous == nil then nil else previous ~= "none"
			local hit = mark.hit
			if hit then
				if mark.onlySelected and (previous == nil or (previous == "only") ~= only) then
					hit:SetAttribute("FacetOnlySelected", only)
				end
				if shownOn ~= on then
					hit:SetAttribute("FacetSelected", on)
				end
			end
			if paintSelection and (shownOn == true) ~= on then
				if on then
					mark.logical:AddTag("facet-selected")
					if game == nil then
						themeSupport.noteTag(runtime, "facet-selected")
					end
				else
					mark.logical:RemoveTag("facet-selected")
				end
			end
			local selected = mark.selected
			if selected then
				selected:set(on)
			end
			mark.isSelected = on
		end
	)
	local measured, containsCards, horizontal = view.measured, view.containsCards, view.horizontal
	local reduced = view.reduced
	local liveOverflow = Compose.isValue(spec.contentOverflow) or type(spec.contentOverflow) == "function"
	local mounted, cellEdits, placed, poolOwner = view.mounted, view.cellEdits, view.placed, view.poolOwner
	local preparing, waiting = view.preparing, view.waiting
	local crossEdge, fullSizes = view.crossEdge, view.fullSizes
	local fill, middle, centre = D2.fromScale(1, 1), D2.fromScale(0.5, 0.5), V2.new(0.5, 0.5)
	local keyedRows: { [{ V }]: { keys: { K }, index: { [K]: number } } } = setmetatable({}, { __mode = "ks" })
	local function keysOf(rows: { V }): { keys: { K }, index: { [K]: number } }
		local cached = keyedRows[rows]
		if cached == nil then
			local keys: { K }, index: { [K]: number } = table.create(#rows), {}
			for position, item in rows do
				local key = view.keyOf(item, position)
				keys[position] = key
				index[key] = position
			end
			cached = { keys = keys, index = index }
			keyedRows[rows] = cached
		end
		return cached
	end
	local function select(key: K, current: ComposeTypes.ReadOnlyValue<V>, input: InputObject?, clicks: number?): ()
		if policy.disabled(spec.disabled, current:peek()) or activation.consumed(input) then
			return
		end
		if editor and spec.onActivate == nil and read(spec.editing) ~= true and editor.pickUp(key, input) then
			return
		end
		local pointer = input ~= nil and input.UserInputType == E.UserInputType.MouseButton1
		local double = pointer and (clicks or 0) >= 2
		if not double then
			view.selectRow(key, current:peek(), input)
		end
		local choosing = selectionMode ~= "none" and read(spec.editing) == true
		if spec.onActivate and not choosing and (selectionMode == "none" or not pointer or double) then
			spec.onActivate(current:peek(), key, input, clicks)
		end
	end
	local function captureSelection(node: Instance, key: K)
		local scope = view.scope
		if scope == nil then
			return
		end
		view.focusActive:set(true)
		view.focusOwned = true
		local path: { string } = {}
		local current: Instance? = node
		while current and current ~= mounted[key] do
			table.insert(path, 1, current.Name)
			current = current.Parent
		end
		view.focusedPath = path
		scope.focus(key)
	end
	local function wireSelection(node: Instance, key: ComposeTypes.ReadOnlyValue<K>, wired: Instance?)
		if
			node ~= wired
			and node:IsA("GuiObject")
			and (node.Selectable or node:IsA("GuiButton") or node:IsA("TextBox"))
		then
			runtime.connect(node, "SelectionGained", function()
				captureSelection(node, key:peek())
			end)
		end
		for _, child in node:GetChildren() do
			wireSelection(child, key, wired)
		end
	end
	local positionEditor = rowEditor or (if spec.reorderable or spec.drag then editor else nil)
	local placementReduced: Types.ValueBoolean? = if tree
		then Compose.formula(function(use: ComposeTypes.Use): boolean
			return read(spec.reducedMotion, use) == true or not use(tree.settled)
		end)
		else spec.reducedMotion
	local recycling = spec.recycle ~= false
		and spec.slots == nil
		and tree == nil
		and editor == nil
		and rowEditor == nil
		and spec.rowActions == nil
		and spec.rowDrop == nil
	local directRows = (editor ~= nil or rowEditor ~= nil) and spec.slots == nil
	local function peek<T>(cell: ComposeTypes.ReadOnlyValue<T>): T
		return cell:peek()
	end
	local arrivals = spec.arrival ~= nil
	local latestRows: { V }? = if arrivals then source(peek) else nil
	local fresh: { [K]: boolean } = {}
	local clearFresh: (() -> ())? = nil
	local function syncArrivals(rows: { V }): ()
		local previous = latestRows
		if previous == nil or rows == previous then
			return
		end
		latestRows = rows
		local known = keysOf(previous).index
		for _, key in keysOf(rows).keys do
			if known[key] == nil then
				fresh[key] = true
			end
		end
		if clearFresh == nil and next(fresh) ~= nil then
			clearFresh = view.frames.onFrame(function()
				table.clear(fresh)
				if clearFresh then
					clearFresh()
					clearFresh = nil
				end
			end)
		end
	end
	if arrivals then
		Compose.watch(function(use: ComposeTypes.Use)
			syncArrivals(source(use))
		end)
		Compose.cleanup(function()
			if clearFresh then
				clearFresh()
				clearFresh = nil
			end
		end)
	end
	local function arrived(key: K): boolean
		syncArrivals(source(peek))
		local entering = fresh[key] == true
		fresh[key] = nil
		return entering and read(spec.arrival) == "rise" and not reduced()
	end
	type Parking = { parent: Instance?, destroyed: RBXScriptConnection? }
	type Retiring = {
		node: Frame,
		lease: ComposeTypes.PoolLease<State.PooledRow>,
		stop: (() -> ())?,
		content: GuiObject,
		paint: State.Preparing?,
		held: K?,
		parking: Parking?,
		previousParent: Instance?,
		restore: RBXScriptConnection?,
		live: boolean,
		item: ComposeTypes.ReadOnlyValue<V>,
		placement: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
		edits: { activation.EditAction },
		marked: Mark?,
		arrive: ((K) -> ())?,
		rekey: ((K) -> ())?,
	}
	local restoring: Retiring? = nil
	local function bump(value: number): number
		return value + 1
	end
	local function lower(value: number): number
		return math.max(0, value - 1)
	end
	local function restoreParent(r: Retiring)
		local node, parking = r.node, r.parking
		local parked = if parking then parking.parent else nil
		if node.Parent and parked == nil then
			r.previousParent = node.Parent
		end
		if parking and parked and restoring ~= r and not Compose.owner.isDisposed(poolOwner) and node.Parent == nil then
			local outer = restoring
			restoring = r
			local ok = pcall(function()
				node.Parent = parked
			end)
			restoring = outer
			if not ok then
				parking.parent = nil
			end
		end
		if r.live then
			mountedVersion:update(bump)
		end
	end
	local function watchParent(r: Retiring): RBXScriptConnection
		return r.node.AncestryChanged:Connect(function()
			restoreParent(r)
		end)
	end
	local function releaseRow(r: Retiring)
		local stop = r.stop
		if stop == nil then
			return
		end
		r.stop = nil
		local restore, parking = r.restore, r.parking
		r.parking = nil
		if restore then
			restore:Disconnect()
		end
		if parking and parking.destroyed then
			parking.destroyed:Disconnect()
		end
		stop()
		r.lease.release()
	end
	local function follow(r: Retiring, now: K)
		local gone: K? = r.held
		if gone == now then
			return
		end
		local node = r.node
		if gone ~= nil then
			if mounted[gone] == node then
				mounted[gone], placed[gone], cellEdits[gone] = nil, nil, nil
			end
			if gui and State.belongsTo(ctx.selection.get(), node) then
				view.focusOwned = true
				ctx.selection.set(nil)
			end
			local arrive = r.arrive
			if arrive then
				arrive(now)
			end
		end
		r.held = now
		local rekey = r.rekey
		if rekey then
			rekey(now)
		end
		node.Name = tostring(now)
		mounted[now], placed[now], cellEdits[now] = node, r.placement, r.edits
		if gone ~= nil then
			local marked = r.marked
			if marked then
				highlight.move(marked, now)
			end
			if tree == nil and spec.disabled ~= nil then
				node.Interactable = not policy.disabled(spec.disabled, r.item:peek())
			end
			mountedVersion:update(bump)
		end
	end
	local function retireRow(r: Retiring)
		r.live = false
		local node, held, paint = r.node, r.held, r.paint
		if gui and State.belongsTo(ctx.selection.get(), node) then
			view.focusOwned = true
			ctx.selection.set(nil)
		end
		if held ~= nil and mounted[held] == node then
			mounted[held], placed[held], cellEdits[held] = nil, nil, nil
		end
		view.slotKeys[node] = nil
		if preparing[node] then
			preparing[node] = nil
			waiting:update(lower)
		end
		local nextRows = source(peek)
		local keyed = keysOf(nextRows)
		local wanted = held ~= nil and keyed.index[held] ~= nil
		local pendingReplacement = false
		if not wanted then
			local window = viewport:peek()
			for index, nextKey in keyed.keys do
				if mounted[nextKey] == nil then
					local locate = controls.placementOf
					local at = if locate then locate(index) else nil
					if
						spec.mode == "all"
						or window.size <= 0
						or (
							at ~= nil
							and at.offset + at.size > window.offset
							and at.offset < window.offset + window.size
						)
					then
						pendingReplacement = true
						break
					end
				end
			end
		end
		if
			not wanted
			and pendingReplacement
			and paint ~= nil
			and paint.painted
			and not Compose.owner.isDisposed(poolOwner)
			and #nextRows > 0
		then
			local parking: Parking = { parent = node.Parent or r.previousParent or view.rowParent, destroyed = nil }
			r.parking = parking
			if r.restore == nil then
				r.restore = watchParent(r)
			end
			parking.destroyed = node.Destroying:Connect(function()
				parking.parent = nil
			end)
			node.Parent = parking.parent
			r.content.Interactable = false
			view.retiring[node] = function()
				releaseRow(r)
			end
		else
			releaseRow(r)
		end
	end
	local function row(
		rowItem: ComposeTypes.ReadOnlyValue<V>,
		placement: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
		keyCell: ComposeTypes.ReadOnlyValue<K>,
		follows: boolean
	): GuiObject
		local lease = view.pool.acquire()
		local node = lease.value.node
		runtime.borrow(node)
		local contentOwner: ComposeTypes.Owner
		local retained = if follows or directRows then nil else Compose.cell(rowItem:peek())
		local current = retained or rowItem
		local springPlacement = spec.slots ~= nil or spec.drag ~= nil or spec.drop ~= nil
		local reservedPosition: ComposeTypes.ReadOnlyValue<Vector2>? = nil
		local glideOffset = 0
		local reposition: (() -> ())? = nil
		local rekey: ((K) -> ())? = nil
		local move: ((ComposeTypes.Placement, K) -> ())? = nil
		if springPlacement and positionEditor == nil then
			local position = Compose.cell(V2.new(placement:peek().crossOffset, placement:peek().offset))
			reservedPosition = position
			local target: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement> = placement
			if editor and (spec.drag or spec.drop) then
				local activeEditor = editor
				target = Compose.formula(function(use: ComposeTypes.Use): ComposeTypes.Placement
					return activeEditor.placement(use(keyCell), use(placement), use)
				end)
			end
			local engine = travelEngine(ctx, {
				initial = { placement:peek().crossOffset, placement:peek().offset },
				target = function(): { number }
					local at = target:peek()
					return { at.crossOffset, at.offset }
				end,
				sample = function(values: { number })
					position:set(V2.new(values[1], values[2]))
				end,
				reduced = function(): boolean
					return reduced() or (tree ~= nil and not tree.settled:peek())
				end,
				motion = "spring",
				duration = ctx.metric("motion.durations.travel"),
				ease = ctx.motionEase("travel"),
				spring = ctx.motionSpring("travel"),
			})
			Compose.watch(function(use: ComposeTypes.Use)
				use(target)
				engine.retarget()
			end)
		elseif positionEditor == nil and tree == nil and kind == "list" then
			local stopGlide: (() -> ())? = nil
			local function halt()
				if stopGlide then
					stopGlide()
					stopGlide = nil
				end
			end
			Compose.cleanup(halt)
			local previous, previousKey = placement:peek(), keyCell:peek()
			local function shift(value: number)
				if glideOffset ~= value then
					glideOffset = value
					if reposition then
						reposition()
					end
				end
			end
			rekey = function(now: K)
				if now ~= previousKey then
					previousKey = now
					halt()
					shift(0)
				end
			end
			move = function(at: ComposeTypes.Placement, now: K)
				local delta = previous.offset + glideOffset - at.offset
				local moved = at.index ~= previous.index and now == previousKey
				if now ~= previousKey then
					halt()
					glideOffset = 0
				end
				previous, previousKey = at, now
				if not moved or math.abs(delta) > viewport:peek().size or reduced() then
					return
				end
				halt()
				local elapsed = 0
				local seconds = ctx.metric("motion.durations.glide")
				local present = ctx.motionEase("present")
				glideOffset = delta
				stopGlide = view.frames.onFrame(function(step: number)
					elapsed = math.min(seconds, elapsed + step)
					shift(delta * (1 - present(elapsed / seconds)))
					if elapsed >= seconds then
						halt()
					end
				end)
			end
		end
		local entering = arrivals and arrived(keyCell:peek())
		local entrance: ComposeTypes.Value<number>? = if arrivals then Compose.cell(if entering then 0 else 1) else nil
		local interactable: ComposeTypes.Input<boolean> = if tree == nil and spec.disabled == nil
			then true
			else Compose.formula(function(use: ComposeTypes.Use): boolean
				return (tree == nil or tree.visible(use(keyCell), use))
					and not policy.disabled(spec.disabled, use(current))
			end)
		local edits: { activation.EditAction } = {}
		local measuredNode: GuiObject
		local actionHeight: ComposeTypes.ReadOnlyValue<number>? = nil
		local shown = if arrivals then Compose.cell(false) else nil
		local marked: Mark? = nil
		local content: GuiObject
		local stop = Compose.withOwner(poolOwner, function()
			return runtime.mount(function(): GuiObject
				contentOwner = assert(Compose.currentOwner())
				node.Name = tostring(keyCell:peek())
				node.ClipsDescendants = tree ~= nil
				if interactable == true then
					node.Interactable = true
				else
					runtime.decorate(node, { Interactable = interactable })
				end
				local placed = { index = -1, main = math.huge, cross = math.huge, size = -1, crossSize = -1 }
				local position = if positionEditor
					then positionEditor.position(keyCell:peek(), placement, function(value: Vector2)
						local main = value.Y
							+ (
								if entrance
									then (1 - entrance:peek()) * ctx.metric("motion.distances.rowArrival")
									else 0
							)
						if placed.main ~= main or placed.cross ~= value.X then
							placed.main, placed.cross = main, value.X
							node.Position = if horizontal
								then D2.fromOffset(main, value.X)
								else D2.fromOffset(value.X, main)
						end
					end, placementReduced)
					else nil
				local function apply(at: ComposeTypes.Placement, use: ComposeTypes.Use?)
					local main, cross = at.offset + glideOffset, at.crossOffset
					if reservedPosition then
						local position = if use then use(reservedPosition) else reservedPosition:peek()
						main, cross = position.Y, position.X
					end
					if entrance then
						main += (1 - (if use then use(entrance) else entrance:peek())) * ctx.metric(
							"motion.distances.rowArrival",
							use
						)
					end
					if placed.index ~= at.index then
						placed.index = at.index
						node.LayoutOrder = at.index
					end
					if position == nil and (placed.main ~= main or placed.cross ~= cross) then
						placed.main, placed.cross = main, cross
						node.Position = if horizontal then D2.fromOffset(main, cross) else D2.fromOffset(cross, main)
					end
					if placed.size ~= at.size or placed.crossSize ~= at.crossSize then
						placed.size, placed.crossSize = at.size, at.crossSize
						node.Size = if horizontal
							then D2.fromOffset(at.size, at.crossSize)
							else D2.fromOffset(at.crossSize, at.size)
					end
				end
				reposition = function()
					apply(placement:peek())
				end
				if position or entrance or reservedPosition then
					Compose.owner.watchTerminal(contentOwner, function(use: ComposeTypes.Use)
						local at = use(placement)
						if position then
							if entrance then
								use(entrance)
							end
							position(at)
						end
						if move then
							move(at, use(keyCell))
						end
						apply(at, use)
					end)
				else
					Compose.owner.watchStatic(contentOwner, placement, function(at: ComposeTypes.Placement)
						if move then
							move(at, keyCell:peek())
						end
						apply(at)
					end)
				end
				local rendered = assert(spec.render)(current, placement, keyCell)
				if tree and not tree.columnar then
					rendered = tree.wrap(rendered, current, keyCell:peek())
				end
				measuredNode = rendered
				if
					rendered:GetAttribute("FacetBody") ~= nil
					and (kind == "grid" or read(spec.contentOverflow) ~= "clip")
				then
					containsCards:set(true)
				end
				for _, edit in activation.edits(rendered) do
					local gated = table.clone(edit)
					gated.enabled = function(use: ComposeTypes.Use?): boolean
						return edit.enabled(use) and not policy.disabled(spec.disabled, readSource(current, use))
					end
					table.insert(edits, gated)
				end
				if not view.actionsWrapped and (spec.rowActions ~= nil or #edits > 0) then
					rendered, actionHeight = policy.actions(
						ctx,
						spec,
						current,
						keyCell:peek(),
						rendered,
						UI.RowActions,
						coordinator,
						kind == "grid"
					)
				end
				if editor then
					rendered = editor.wrap(rendered, current, keyCell:peek())
					local press = editor.press
					Compose.cleanup(activation.providePress(rendered, function(value: InputObject)
						press(keyCell:peek(), value)
					end))
				end
				local selectionHit: TextButton? = nil
				local offered: ((InputObject?, number?) -> ())? = nil
				local attributes: EngineTypes.Attributes = { FacetCollectionRow = true }
				local children: Types.CanvasGroupProps = {
					Name = "Content",
					Size = if tree
						then function(use: ComposeTypes.Use): UDim2
							local minimum = read(spec.itemSize or 40, use)
							assert(type(minimum) == "number", "Facet.Outline requires a numeric itemSize")
							local extent = use(measured)[use(keyCell)]
							if spec.measured ~= nil then
								local external = read<<{ [K]: number }>>(spec.measured, use)[use(keyCell)]
								if external ~= nil then
									extent = external
								end
							end
							return D2.new(1, 0, 0, math.max(minimum, extent or 0))
						end
						else fill,
					BackgroundTransparency = 1,
					Attributes = attributes,
					ClipsDescendants = if liveOverflow
						then function(use: ComposeTypes.Use): boolean
							return read(spec.contentOverflow, use) == "clip"
						end
						else read(spec.contentOverflow) == "clip",
					rendered,
				}
				if
					spec.onSelectionChange
					or spec.onActivate
					or spec.selection
					or spec.selectionMode
					or spec.rowDrop
					or #edits > 0
					or editor
				then
					local hit: TextButton
					local function activate(input: InputObject?, clicks: number?)
						if not activation.intercepted(hit, input) then
							select(keyCell:peek(), current, input, clicks)
						end
					end
					local hitAttributes: EngineTypes.Attributes = { FacetSelectionRequired = selectionMode ~= "none" }
					local rowLabel = spec.rowLabel
					if rowLabel then
						hitAttributes.label = function(use: ComposeTypes.Use): string
							return rowLabel(use(current), use(keyCell))
						end
					end
					hit = Host.TextButton "RowHit" {
						AnchorPoint = centre,
						Position = middle,
						Size = fill,
						Text = "",
						BackgroundTransparency = 1,
						Selectable = true,
						Interactable = interactable,
						Activated = activate,
						SelectionGained = if directSelection
							then function()
								captureSelection(hit, keyCell:peek())
							end
							else nil,
						Attributes = hitAttributes,
					}
					selectionHit, offered = hit, activate
					activation.offer(hit, activate)
					if activation.pressable(rendered) then
						local target = rendered
						local function pressed(value: InputObject)
							activation.press(target, value)
						end
						runtime.connect(hit, "InputBegan", pressed)
						Compose.cleanup(activation.providePress(hit, pressed))
					end
					if editor and ctx.config.inputParent and ctx.config.inputParent:IsA("PluginGui") then
						local activeEditor = editor
						runtime.connect(hit, "MouseButton1Down", function(x: number, y: number)
							activeEditor.mouseDown(V2.new(x, y))
						end)
						runtime.connect(hit, "InputEnded", editor.finish)
					end
					children[2], children[1] = children[1], hit
				end
				local carded = tree == nil
					and rendered:GetAttribute("FacetBody") ~= nil
					and read(spec.contentOverflow) ~= "clip"
				if paintSelection and not carded then
					children.BackgroundTransparency = nil
				end
				local groupProperties: Types.CanvasGroupProps = children
				local surface: Frame? = nil
				if carded then
					local cardSize = observe.AbsoluteSize(rendered)
					local cardLift = rendered:FindFirstChildWhichIsA("UIScale")
					local lift = if cardLift then observe.Scale(cardLift) else nil
					local function edges(use: ComposeTypes.Use): (number, number)
						if read(spec.contentOverflow, use) == "clip" then
							return 0, 0
						end
						local unit = math.max(use(view.unitSize).X * (if lift then use(lift) else 1), 0.001)
						local size = use(cardSize)
						local length = (if horizontal then size.X else size.Y) / unit
						local growth = math.max(0, ctx.metric("motion.materialize.lift", use) - 1)
						local main = math.max(view.mainEdge(use), math.ceil(length * growth))
						return if horizontal then main else crossEdge(use), if horizontal then crossEdge(use) else main
					end
					children.Name = "Surface"
					children.Attributes = nil
					children.AutomaticSize = if horizontal then E.AutomaticSize.X else E.AutomaticSize.Y
					surface = Host.Frame(children)
					local function crossPadding(use: ComposeTypes.Use): UDim
						local x = edges(use)
						return D.new(0, x)
					end
					local function mainPadding(use: ComposeTypes.Use): UDim
						local _, y = edges(use)
						return D.new(0, y)
					end
					local expanded: Types.CanvasGroupProps = {
						Name = "Content",
						BackgroundTransparency = 1,
						Attributes = attributes,
						Position = function(use: ComposeTypes.Use): UDim2
							local x, y = edges(use)
							return D2.fromOffset(-x, -y)
						end,
						Size = function(use: ComposeTypes.Use): UDim2
							local x, y = edges(use)
							return D2.new(1, 2 * x, 1, 2 * y)
						end,
						Host.UIPadding {
							PaddingLeft = crossPadding,
							PaddingRight = crossPadding,
							PaddingTop = mainPadding,
							PaddingBottom = mainPadding,
						},
						surface,
					}
					groupProperties = expanded
				end
				if shown and entrance then
					local arrival, visible = entrance, shown
					groupProperties.GroupTransparency = function(use: ComposeTypes.Use): number
						return if use(visible) then 1 - use(arrival) else 1
					end
				else
					groupProperties.GroupTransparency = 1
				end
				groupProperties.Attributes = { FacetCollectionRow = true, FacetCollectionReady = false }
				local overflow = read(spec.contentOverflow)
				groupProperties.AutomaticSize = if tree ~= nil or overflow == "clip"
					then E.AutomaticSize.None
					elseif overflow == "grow" and not carded then E.AutomaticSize.XY
					elseif horizontal then E.AutomaticSize.X
					else E.AutomaticSize.Y
				content = if tree then ctx.fade(groupProperties) else Host.CanvasGroup(groupProperties)
				local logical = surface or content
				policy.drop(ctx, spec, current, keyCell:peek(), logical, kind == "grid" or horizontal, selectionHit)
				local selected: ComposeTypes.Value<boolean>? = nil
				local mark: Mark? = if selectionHit or paintSelection
					then {
						hit = selectionHit,
						logical = logical,
						selected = nil,
						isSelected = false,
						onlySelected = editor ~= nil or #edits > 0,
					}
					else nil
				if paintSelection and not carded then
					ctx.styled(logical, "TableRow")
					if (kind == "grid" or horizontal) and ctx.config.theme ~= nil then
						ctx.skin(logical, "control", {
							selected = function(use: ComposeTypes.Use?): boolean
								local cell = selected
								if cell == nil then
									local created = Compose.cell(if mark then mark.isSelected == true else false)
									selected = created
									if mark then
										mark.selected = created
									end
									cell = created
								end
								return if use then use(assert(cell)) else assert(cell):peek()
							end,
						})
					end
				end
				if mark then
					marked = mark
					highlight.track(mark, keyCell:peek())
					Compose.cleanup(function()
						if selectionHit and offered then
							activation.withdraw(selectionHit, offered)
						end
						highlight.forget(mark)
					end)
				end
				return content
			end, node)
		end)
		local r: Retiring = {
			node = node,
			lease = lease,
			stop = stop,
			content = content,
			paint = nil,
			held = nil,
			parking = nil,
			previousParent = node.Parent,
			restore = nil,
			live = true,
			item = rowItem,
			placement = placement,
			edits = edits,
			marked = marked,
			arrive = nil,
			rekey = rekey,
		}
		if rowSignals then
			r.restore = watchParent(r)
		end
		if directSelection then
			wireSelection(content, keyCell, if marked then marked.hit else nil)
		end
		view.slotKeys[node] = keyCell
		local arrive: ((K) -> ())? = nil
		if entrance and shown then
			local cell, visible = entrance, shown
			local stopArrival: (() -> ())? = nil
			local function settle(): ()
				if stopArrival then
					stopArrival()
					stopArrival = nil
				end
				cell:set(1)
			end
			Compose.cleanup(settle)
			local function animate(): ()
				local elapsed = 0
				local seconds = ctx.metric("motion.durations.rowArrival")
				local present = ctx.motionEase("present")
				stopArrival = view.frames.onFrame(function(step: number)
					if not visible:peek() then
						return
					end
					elapsed = math.min(seconds, elapsed + step)
					cell:set(present(elapsed / seconds))
					if elapsed >= seconds then
						settle()
					end
				end)
			end
			arrive = function(key: K): ()
				settle()
				if arrived(key) then
					cell:set(0)
					animate()
				end
			end
			if entering then
				animate()
			end
		end
		r.arrive = arrive
		local owner = assert(Compose.currentOwner())
		if retained then
			Compose.owner.watchTerminal(owner, function(use: ComposeTypes.Use)
				retained:set(use(rowItem))
			end)
		end
		if follows then
			Compose.owner.watchStatic(owner, keyCell, function(now: K)
				follow(r, now)
			end)
		else
			follow(r, keyCell:peek())
		end
		local measureRow: ((ComposeTypes.Use, Vector2) -> ())? = nil
		local automatic = measuredNode.AutomaticSize
		local natural = (
			measuredNode:FindFirstChildWhichIsA("UIListLayout") ~= nil
			or measuredNode:IsA("GuiButton")
			or measuredNode:IsA("TextLabel")
			or measuredNode:IsA("TextBox")
		)
			and (automatic == E.AutomaticSize.XY or automatic == (if horizontal
				then E.AutomaticSize.X
				else E.AutomaticSize.Y))
			and read(spec.contentOverflow) ~= "clip"
		if
			spec.measure
			or (tree and not tree.columnar)
			or (spec.measure == nil and tree == nil and kind == "list" and natural)
		then
			local inferred = spec.measure == nil and tree == nil
			local size = if inferred then nil else observe.AbsoluteSize(measuredNode)
			local lift = measuredNode:FindFirstChildWhichIsA("UIScale")
			local layoutUnit = if measuredNode:GetAttribute("FacetBody")
				then measuredNode:FindFirstChild("LayoutUnit")
				else nil
			local measurementUnit: Frame? = if lift
				then if layoutUnit and layoutUnit:IsA("Frame")
					then layoutUnit
					else Host.Frame {
						Name = "MeasurementUnit",
						Size = D2.fromOffset(1, 1),
						Visible = false,
					}
				else nil
			if measurementUnit then
				measurementUnit.Parent = measuredNode
			end
			local paintedSize = if measurementUnit then observe.AbsoluteSize(measurementUnit) else nil
			local factor = if lift then observe.Scale(lift) else nil
			local plate = if kind == "grid"
					and not horizontal
					and spec.measure == true
					and tree == nil
				then measuredNode:FindFirstChild("Body")
				else nil
			local plateLayout = if plate and measuredNode:GetAttribute("FacetBody") ~= nil
				then plate:FindFirstChildWhichIsA("UIListLayout")
				else nil
			local plateStretch: ((ComposeTypes.Use) -> number)? = nil
			if plate and plateLayout and plate:IsA("GuiObject") then
				local plateSize, plateContent = observe.AbsoluteSize(plate), observe.AbsoluteContentSize(plateLayout)
				local tileSize, slotSize = observe.AbsoluteSize(measuredNode), observe.AbsoluteSize(node)
				local inset = plate:FindFirstChildWhichIsA("UIPadding")
				local function stretch(use: ComposeTypes.Use): number
					local unit = use(view.unitSize).X
					local padding = if inset then (inset.PaddingTop.Offset + inset.PaddingBottom.Offset) * unit else 0
					return math.max(0, use(plateSize).Y - use(plateContent).Y - padding)
				end
				plateStretch = stretch
				local floor = Host.UISizeConstraint { Name = "RowFloor" }
				floor.Parent = plate
				Compose.watch(function(use: ComposeTypes.Use)
					local unit = use(view.unitSize).X
					if unit <= 0 then
						return
					end
					local others = use(tileSize).Y - use(plateSize).Y
					local room = math.floor((use(slotSize).Y - others) / unit)
					local minimum = V2.new(0, math.max(0, room))
					if floor.MinSize ~= minimum then
						floor.MinSize = minimum
					end
				end)
			end
			local function measure(use: ComposeTypes.Use, box: Vector2?)
				use(keyCell)
				if spec.measure == nil and tree == nil then
					local automatic = measuredNode.AutomaticSize
					local axis = if horizontal then E.AutomaticSize.X else E.AutomaticSize.Y
					if automatic ~= axis and automatic ~= E.AutomaticSize.XY then
						return
					end
				end
				local ancestors = use(view.unitSize).X
				if ancestors <= 0 then
					ancestors = 1
				end
				local liftScale = if factor then use(factor) else 1
				local painted = if paintedSize then use(paintedSize).X else 0
				local scale = math.max(if painted > 0 then painted else liftScale * ancestors, 0.001)
				local dimensions = box or use(assert(size))
				local stretched = if plateStretch and not horizontal then plateStretch(use) else 0
				local extent = ((if horizontal then dimensions.X else dimensions.Y) - stretched) / scale
					+ (if editor and not horizontal then use(editor.header) else 0)
					+ (if actionHeight and not horizontal then use(actionHeight) else 0)
				extent = math.round(extent)
				if spec.measure == nil and tree == nil and read(spec.contentOverflow, use) ~= "clip" then
					local estimate = read(spec.itemSize or 40, use)
					if type(estimate) == "number" then
						extent = math.max(estimate, extent)
					end
				end
				local previous = measured:peek()[keyCell:peek()]
				local lifting = liftScale ~= 1 and measuredNode:GetAttribute("FacetLifting") ~= nil
				if previous and (lifting or (liftScale ~= 1 and math.abs(extent - previous) <= 1)) then
					return
				end
				if extent > 0 and previous ~= extent then
					local nextSizes = table.clone(measured:peek())
					nextSizes[keyCell:peek()] = extent
					measured:set(nextSizes)
				end
			end
			if inferred then
				measureRow = measure
			else
				Compose.watch(function(use: ComposeTypes.Use)
					measure(use)
				end)
			end
		end
		local settle: (() -> ())? = nil
		local ready = Compose.withOwner(contentOwner, function()
			local prepared, close = preparePaint(
				ctx,
				if measureRow then measuredNode else content,
				measureRow,
				tree == nil and (spec.measure == true or measureRow ~= nil),
				rowSignals
			)
			settle = close
			return prepared
		end)
		local paint: State.Preparing = {
			ready = ready,
			content = content,
			placement = placement,
			painted = false,
			shown = shown,
			settle = settle,
		}
		preparing[node] = paint
		waiting:update(function(value)
			return value + 1
		end)
		r.paint = paint
		Compose.cleanup(function()
			retireRow(r)
		end)
		return node
	end
	local function share(room: number, columns: number): number
		return if columns > 1 then math.floor(room / columns) else room / columns
	end
	local function itemSize(use: ComposeTypes.Use): number
		local size = read(spec.itemSize or 40, use)
		assert(type(size) == "number", "Facet collection requires a numeric itemSize")
		return size
	end
	local function orderedRows(follow: CollectionTypes.Follow?): ComposeTypes.Child
		local render = if recycling
			then nil
			else function(
				current: ComposeTypes.ReadOnlyValue<V>,
				placement: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
				key: K
			): GuiObject
				return row(current, placement, Compose.cell(key), false)
			end
		local function ordered<Item>(rows: ComposeTypes.OrderedCollectionOptions<Item, K>): ComposeTypes.Child
			return Compose.OrderedCollection {
				from = rows.from,
				key = rows.key,
				mode = spec.mode or "windowed",
				direction = spec.direction or "vertical",
				viewport = viewport,
				status = status,
				controls = controls,
				overscan = spec.overscan or 2,
				measured = Compose.formula(function(use: ComposeTypes.Use)
					local sizes = fullSizes(use)
					return if tree
						then tree.sizes(use, sizes, itemSize(use), read<<number>>(spec.gap or 0, use))
						else sizes
				end),
				follow = follow,
				followThreshold = spec.followThreshold,
				layout = function(use: ComposeTypes.Use)
					if spec.minColumns ~= nil then
						local least = read(spec.minColumns, use)
						assert(
							type(least) == "number"
								and spec.minColumnWidth ~= nil
								and spec.columns == nil
								and least >= 1
								and least % 1 == 0,
							"Facet minColumns needs minColumnWidth, a positive whole number and no columns"
						)
					end
					if spec.minColumnWidth ~= nil then
						local minimum = read(spec.minColumnWidth, use)
						assert(
							type(minimum) == "number"
								and kind == "grid"
								and spec.columns == nil
								and minimum > 0
								and minimum < math.huge,
							"Facet minColumnWidth needs a grid, a positive width and no columns"
						)
					end
					local columns = view.gridColumns(use, math.max(0, use(cross) - 2 * crossEdge(use)))
					local gap: number = read<<number>>(spec.gap or 0, use)
					local crossGap: number = read<<number>>(spec.crossGap or gap, use)
					return {
						kind = kind,
						columns = columns,
						itemSize = if view.cardsMode then (view.cardLayout(use)) else itemSize(use),
						gap = if tree then 0 else gap,
						crossGap = crossGap,
						crossSize = math.max(
							0,
							share(use(cross) - 2 * crossEdge(use) - crossGap * (columns - 1), columns)
						),
					}
				end,
				render = rows.render,
				recycle = rows.recycle,
			}
		end
		if spec.slots == nil then
			local keys: { K } = {}
			return ordered {
				from = Compose.formula(function(use: ComposeTypes.Use): { V }
					local rows = source(use)
					local current: { V } = table.create(#rows)
					keys = table.create(#rows)
					for index, item in rows do
						table.insert(current, item)
						keys[#current] = view.keyOf(item, index)
					end
					return current
				end),
				key = function(_item: V, index: number): K
					return keys[index]
				end,
				render = render,
				recycle = if recycling
					then function(
						current: ComposeTypes.ReadOnlyValue<V>,
						placement: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
						key: ComposeTypes.ReadOnlyValue<K>
					): GuiObject
						return row(current, placement, key, true)
					end
					else nil,
			}
		end
		return ordered {
			from = assert(slots.source),
			key = function(record: Slots.Slot<V, K>, _index: number): K
				return record.key
			end,
			render = (assert(slots.wrap))(assert(render)),
		}
	end
	return orderedRows
end
