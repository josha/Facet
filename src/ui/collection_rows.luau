--!strict
local ControlTypes = require("./control_types")
local activation = require("./activation")
local preparePaint = require("./collection_paint")
local reorder = require("./collection_reorder")
local policy = require("./collection_policy")
local themeSupport = require("./theme_support")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local EngineTypes = require("./engine_types")
local CollectionTypes = require("./collection_types")
local State = require("./collection_state")
local Slots = require("./collection_slots")
local createHighlight = require("./collection_highlight")
local createArrivals = require("./collection_row_arrival")
local createHits = require("./collection_row_hit")
local createMeasure = require("./collection_row_measure")
local createOrdered = require("./collection_ordered_rows")
local expandSurface = require("./collection_row_surface")
local Glides = require("./collection_row_glide")
local Lifecycle = require("./collection_row_lifecycle")
local Rows = require("./collection_row_types")
local createSpring = require("./collection_row_spring")

type Row<V, K> = Rows.Row<V, K>
type Mark = Rows.Mark

local function bump(value: number): number
	return value + 1
end

local NO_EDITS: { activation.EditAction } = {}
table.freeze(NO_EDITS)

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
	local D2, E = ctx.types.UDim2, ctx.types.Enum
	local gui = ctx.config.guiService
	local spec, tree = view.spec, view.tree
	local directSelection = (gui == nil and spec.focus ~= nil) or (gui ~= nil and spec.mode ~= "all")
	local rowSignals = view.rowSignals
	local kind: ComposeTypes.OrderedCollectionLayoutKind = view.kind
	local source, selection = view.source, view.selection
	local coordinator, selectionMode = view.coordinator, view.selectionMode
	local paintSelection = spec.selectionIndicator ~= false and selectionMode ~= "none"
	local highlight = createHighlight(
		Compose,
		selection,
		spec.selection ~= nil or selectionMode ~= "none",
		function(mark: Rows.Mark, state: createHighlight.State, previous: createHighlight.State?)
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
				themeSupport.setTag(ctx.runtime, mark.logical, "facet-selected", on)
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
	local mounted, poolOwner = view.mounted, view.poolOwner
	local preparing, waiting = view.preparing, view.waiting
	local fill = D2.fromScale(1, 1)
	local keyedRows: { [{ V }]: Rows.Keyed<K> } = setmetatable({}, { __mode = "ks" })
	local function keysOf(rows: { V }): Rows.Keyed<K>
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
	local hits = createHits(ctx, view, editor, directSelection)
	local buildHit = hits.build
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
	local peek = State.peek
	local arrivals = if spec.arrival ~= nil then createArrivals(ctx, view, keysOf) else nil
	local sizeMain, sizeCross, sizeValue = -1, -1, D2.fromOffset(0, 0)
	local function place(row: Row<V, K>, at: ComposeTypes.Placement, use: ComposeTypes.Use?)
		local node = row.node
		local main, cross = at.offset, at.crossOffset
		local glide, reserved, entrance = row.glide, row.reserved, row.entrance
		if glide then
			main += glide.offset
		end
		if reserved then
			local position = if use then use(reserved) else reserved:peek()
			main, cross = position.Y, position.X
		end
		if entrance then
			main += (1 - (if use then use(entrance) else entrance:peek())) * ctx.metric(
				"motion.distances.rowArrival",
				use
			)
		end
		if row.index ~= at.index then
			row.index = at.index
			node.LayoutOrder = at.index
		end
		if row.position == nil and (row.main ~= main or row.cross ~= cross) then
			row.main, row.cross = main, cross
			node.Position = if horizontal then D2.fromOffset(main, cross) else D2.fromOffset(cross, main)
		end
		local size, crossSize = at.size, at.crossSize
		if row.size ~= size or row.crossSize ~= crossSize then
			row.size, row.crossSize = size, crossSize
			if size ~= sizeMain or crossSize ~= sizeCross then
				sizeMain, sizeCross = size, crossSize
				sizeValue = if horizontal then D2.fromOffset(size, crossSize) else D2.fromOffset(crossSize, size)
			end
			node.Size = sizeValue
		end
	end
	local move, rekey = Glides.create(ctx, view, function(row: Row<V, K>)
		place(row, row.placement:peek())
	end)
	local lifecycle = Lifecycle.create(ctx, view, highlight, keysOf, rekey)
	local follow, retire = lifecycle.follow, lifecycle.retire
	local measureOf = createMeasure(ctx, view, editor)
	local springPlacement = positionEditor == nil and (spec.slots ~= nil or spec.drag ~= nil or spec.drop ~= nil)
	local gliding = not springPlacement and positionEditor == nil and tree == nil and kind == "list"
	local function follows(row: Row<V, K>, owner: ComposeTypes.Owner, keyCell: ComposeTypes.ReadOnlyValue<K>)
		local position, entrance = row.position, row.entrance
		if position or entrance or row.reserved then
			Compose.owner.watchTerminal(owner, function(use: ComposeTypes.Use)
				local at = use(row.placement)
				if position then
					if entrance then
						use(entrance)
					end
					position(at)
				end
				if row.glide then
					move(row, at, use(keyCell))
				end
				place(row, at, use)
			end)
		else
			Compose.owner.watchStatic(owner, row.placement, function(at: ComposeTypes.Placement)
				if row.glide then
					move(row, at, keyCell:peek())
				end
				place(row, at)
			end)
		end
	end
	local function edited(row: Row<V, K>, key: K): (ComposeTypes.Placement) -> ()
		local entrance = row.entrance
		return assert(positionEditor).position(key, row.placement, function(value: Vector2)
			local main = value.Y
				+ (if entrance then (1 - entrance:peek()) * ctx.metric("motion.distances.rowArrival") else 0)
			if row.main ~= main or row.cross ~= value.X then
				row.main, row.cross = main, value.X
				row.node.Position = if horizontal then D2.fromOffset(main, value.X) else D2.fromOffset(value.X, main)
			end
		end, placementReduced)
	end
	local function gatedEdits(rendered: GuiObject, current: ComposeTypes.ReadOnlyValue<V>): { activation.EditAction }
		local found = activation.edits(rendered)
		if #found == 0 then
			return NO_EDITS
		end
		local edits: { activation.EditAction } = {}
		for _, edit in found do
			local gated = table.clone(edit)
			gated.enabled = function(use: ComposeTypes.Use?): boolean
				return edit.enabled(use) and not policy.disabled(spec.disabled, readSource(current, use))
			end
			table.insert(edits, gated)
		end
		return edits
	end
	local function mountRow(
		rowItem: ComposeTypes.ReadOnlyValue<V>,
		placement: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
		keyCell: ComposeTypes.ReadOnlyValue<K>,
		recycled: boolean
	): GuiObject
		local lease = view.pool.acquire()
		local node = lease.value.node
		runtime.borrow(node)
		local contentOwner: ComposeTypes.Owner
		local retained = if recycled or directRows then nil else Compose.cell(rowItem:peek())
		local current = retained or rowItem
		local row: Row<V, K> = {
			node = node,
			lease = lease,
			item = rowItem,
			placement = placement,
			edits = NO_EDITS,
			index = -1,
			main = math.huge,
			cross = math.huge,
			size = -1,
			crossSize = -1,
		}
		if springPlacement then
			row.reserved = createSpring(ctx, view, editor, placement, keyCell)
		elseif gliding then
			row.glide = { offset = 0, previous = placement:peek(), key = keyCell:peek() }
		end
		local entering = arrivals ~= nil and arrivals.arrived(keyCell:peek())
		local shown = if arrivals then Compose.cell(false) else nil
		if arrivals then
			row.entrance = Compose.cell(if entering then 0 else 1)
		end
		local entrance = row.entrance
		local interactable: ComposeTypes.Input<boolean> = if tree == nil and spec.disabled == nil
			then true
			else Compose.formula(function(use: ComposeTypes.Use): boolean
				return (tree == nil or tree.visible(use(keyCell), use))
					and not policy.disabled(spec.disabled, use(current))
			end)
		local measuredNode: GuiObject
		local actionHeight: ComposeTypes.ReadOnlyValue<number>? = nil
		row.stop = Compose.withOwner(poolOwner, function()
			return runtime.mount(function(): GuiObject
				contentOwner = assert(Compose.currentOwner())
				node.Name = tostring(keyCell:peek())
				node.ClipsDescendants = tree ~= nil
				if interactable == true then
					node.Interactable = true
				else
					runtime.decorate(node, { Interactable = interactable })
				end
				if positionEditor then
					row.position = edited(row, keyCell:peek())
				end
				follows(row, contentOwner, keyCell)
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
				local edits = gatedEdits(rendered, current)
				row.edits = edits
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
					local hit, activate = buildHit(rendered, current, keyCell, interactable)
					selectionHit, offered = hit, activate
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
					groupProperties, surface = expandSurface(ctx, view, rendered, children, attributes)
				end
				if entrance and shown then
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
				local content = if tree then ctx.fade(groupProperties) else Host.CanvasGroup(groupProperties)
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
					row.marked = mark
					highlight.track(mark, keyCell:peek())
					Compose.cleanup(function()
						if selectionHit and offered then
							activation.withdraw(selectionHit, offered)
						end
						highlight.forget(mark)
					end)
				end
				row.content = content
				return content
			end, node)
		end)
		local content = assert(row.content)
		if node.Parent then
			row.previousParent = node.Parent
		end
		if rowSignals then
			lifecycle.watchParent(row)
		end
		if directSelection then
			hits.wire(content, keyCell, if row.marked then row.marked.hit else nil)
		end
		view.slotKeys[node] = keyCell
		if arrivals and entrance and shown then
			row.arrive = arrivals.animate(entrance, shown, entering)
		end
		local owner = assert(Compose.currentOwner())
		if retained then
			Compose.owner.watchTerminal(owner, function(use: ComposeTypes.Use)
				retained:set(use(rowItem))
			end)
		end
		if recycled then
			Compose.owner.watchStatic(owner, keyCell, function(now: K)
				follow(row, now)
			end)
		else
			follow(row, keyCell:peek())
		end
		local measure = measureOf(row, keyCell, measuredNode, actionHeight)
		local paint = Compose.withOwner(contentOwner, function(): State.Preparing
			local ready, settle = preparePaint(
				ctx,
				if measure then measuredNode else content,
				measure,
				tree == nil and (spec.measure == true or measure ~= nil),
				rowSignals
			)
			return {
				ready = ready,
				content = content,
				placement = placement,
				painted = false,
				shown = shown,
				settle = settle,
				born = view.layouts:peek(),
			}
		end)
		preparing[node] = paint
		waiting:update(bump)
		row.paint = paint
		Compose.cleanup(function()
			retire(row)
		end)
		return node
	end
	return createOrdered(ctx, view, slots, recycling, mountRow)
end
