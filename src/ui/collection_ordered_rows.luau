--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local CollectionTypes = require("./collection_types")
local State = require("./collection_state")
local Slots = require("./collection_slots")

export type Render<V, K> = (
	ComposeTypes.ReadOnlyValue<V>,
	ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
	ComposeTypes.ReadOnlyValue<K>,
	boolean
) -> GuiObject

return function<V, K>(
	ctx: Types.Context,
	view: State.View<V, K>,
	slots: Slots.Slots<V, K>,
	recycling: boolean,
	row: Render<V, K>
): (CollectionTypes.Follow?) -> ComposeTypes.Child
	local Compose, read = ctx.Compose, ctx.read
	local spec, tree, kind = view.spec, view.tree, view.kind
	local source, viewport, cross = view.source, view.viewport, view.cross
	local status, controls = view.status, view.controls
	local crossEdge, fullSizes = view.crossEdge, view.fullSizes
	local function share(room: number, columns: number): number
		return if columns > 1 then math.floor(room / columns) else room / columns
	end
	local function itemSize(use: ComposeTypes.Use): number
		local size = read(spec.itemSize or 40, use)
		assert(type(size) == "number", "Facet collection requires a numeric itemSize")
		return size
	end
	return function(follow: CollectionTypes.Follow?): ComposeTypes.Child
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
end
