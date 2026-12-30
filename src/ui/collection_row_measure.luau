--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local Rows = require("./collection_row_types")
local State = require("./collection_state")
local reorder = require("./collection_reorder")

export type Measure = (ComposeTypes.Use, Vector2?) -> ()

local function stretchOf<V, K>(
	ctx: Types.Context,
	view: State.View<V, K>,
	node: Frame,
	measuredNode: GuiObject,
	plate: GuiObject,
	plateLayout: UIListLayout
): (ComposeTypes.Use) -> number
	local observe = ctx.observe
	local plateSize, plateContent = observe.AbsoluteSize(plate), observe.AbsoluteContentSize(plateLayout)
	local tileSize, slotSize = observe.AbsoluteSize(measuredNode), observe.AbsoluteSize(node)
	local inset = plate:FindFirstChildWhichIsA("UIPadding")
	local floor = ctx.Host.UISizeConstraint { Name = "RowFloor" }
	floor.Parent = plate
	ctx.Compose.watch(function(use: ComposeTypes.Use)
		local unit = use(view.unitSize).X
		if unit <= 0 then
			return
		end
		local others = use(tileSize).Y - use(plateSize).Y
		local room = math.floor((use(slotSize).Y - others) / unit)
		local minimum = ctx.types.Vector2.new(0, math.max(0, room))
		if floor.MinSize ~= minimum then
			floor.MinSize = minimum
		end
	end)
	return function(use: ComposeTypes.Use): number
		local unit = use(view.unitSize).X
		local padding = if inset then (inset.PaddingTop.Offset + inset.PaddingBottom.Offset) * unit else 0
		return math.max(0, use(plateSize).Y - use(plateContent).Y - padding)
	end
end

return function<V, K>(
	ctx: Types.Context,
	view: State.View<V, K>,
	editor: reorder.Editor<V, K>?
): (
	Rows.Row<V, K>,
	ComposeTypes.ReadOnlyValue<K>,
	GuiObject,
	ComposeTypes.ReadOnlyValue<number>?
) -> Measure?
	local Host, observe, read = ctx.Host, ctx.observe, ctx.read
	local D2, E = ctx.types.UDim2, ctx.types.Enum
	local spec, tree, kind, horizontal = view.spec, view.tree, view.kind, view.horizontal
	local measured = view.measured
	local inferred = spec.measure == nil and tree == nil
	local unmountedSizes: { [K]: number } = {}
	local recordSizes = view.nextFrame(function()
		local sizes = table.clone(measured:peek())
		for key, extent in unmountedSizes do
			sizes[key] = extent
		end
		table.clear(unmountedSizes)
		measured:set(sizes)
	end)
	local function natural(measuredNode: GuiObject): boolean
		local automatic = measuredNode.AutomaticSize
		return (
			measuredNode:FindFirstChildWhichIsA("UIListLayout") ~= nil
			or measuredNode:IsA("GuiButton")
			or measuredNode:IsA("TextLabel")
			or measuredNode:IsA("TextBox")
		)
			and (automatic == E.AutomaticSize.XY or automatic == (if horizontal
				then E.AutomaticSize.X
				else E.AutomaticSize.Y))
			and read(spec.contentOverflow) ~= "clip"
	end
	return function(
		row: Rows.Row<V, K>,
		keyCell: ComposeTypes.ReadOnlyValue<K>,
		measuredNode: GuiObject,
		actionHeight: ComposeTypes.ReadOnlyValue<number>?
	): Measure?
		if
			not spec.measure
			and not (tree and not tree.columnar)
			and not (inferred and kind == "list" and natural(measuredNode))
		then
			return nil
		end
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
		local plateStretch: ((ComposeTypes.Use) -> number)? = nil
		if
			kind == "grid"
			and not horizontal
			and spec.measure == true
			and tree == nil
			and measuredNode:GetAttribute("FacetBody") ~= nil
		then
			local plate = measuredNode:FindFirstChild("Body")
			local plateLayout = if plate then plate:FindFirstChildWhichIsA("UIListLayout") else nil
			if plate and plateLayout and plate:IsA("GuiObject") then
				plateStretch = stretchOf(ctx, view, row.node, measuredNode, plate, plateLayout)
			end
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
			local key = keyCell:peek()
			unmountedSizes[key] = nil
			if extent > 0 and previous ~= extent then
				if row.paint == nil then
					unmountedSizes[key] = extent
					recordSizes()
					return
				end
				local nextSizes = table.clone(measured:peek())
				nextSizes[key] = extent
				measured:set(nextSizes)
			end
		end
		if inferred then
			return measure
		end
		ctx.Compose.watch(function(use: ComposeTypes.Use)
			measure(use)
		end)
		return nil
	end
end
