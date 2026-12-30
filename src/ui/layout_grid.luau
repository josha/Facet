--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Engine = require("./engine_types")
local layoutKit = require("./layout_kit")
local ControlTypes = require("./control_types")
local LayoutProps = require("./layout_props")

local GRID_KEYS = table.freeze({
	"columns",
	"minCellWidth",
	"fitItems",
	"flow",
	"gap",
	"rowGap",
	"cellHeight",
	"aspectRatio",
	"align",
	"padding",
	"width",
	"height",
})

type Split = (
	spec: { [number]: ComposeTypes.Child? },
	keys: { string }
) -> ({ [unknown]: unknown }, { ComposeTypes.Child }, UISizeConstraint?)

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	kit: layoutKit.Kit,
	split: Split,
	sized: (box: Types.Box, width: Types.Extent, height: Types.Extent) -> Engine.FrameNativeProps
)
	local Host, read, Compose, runtime = ctx.Host, ctx.read, ctx.Compose, ctx.runtime
	local E, D2 = ctx.types.Enum, ctx.types.UDim2
	UI.Grid = ctx.construct("Grid", function(spec: LayoutProps.GridProps): Frame
		local properties, children = split(spec, GRID_KEYS)
		local flow = spec.flow or "row"
		assert(flow == "row" or flow == "column", "Facet Grid flow must be row or column")
		assert(spec.fitItems == nil or type(spec.fitItems) == "boolean", "Facet Grid fitItems must be a boolean")
		local fitItems = spec.fitItems == true
		local cells = if flow == "column" or fitItems then Compose.cell(0) else nil
		local cardHeight = if spec.cellHeight == nil and spec.aspectRatio == nil then Compose.cell(0) else nil
		local cellWidth = if spec.aspectRatio ~= nil then Compose.cell(0) else nil
		local least = spec.minCellWidth
		assert(
			least == nil or (type(least) == "number" and least > 0 and least < math.huge),
			"Facet Grid minCellWidth must be a pixel width above 0"
		)
		local floorWidth = if least then UI.environment().scaled(least) else nil
		local across = Compose.cell(0)
		local function columns(use: ComposeTypes.Use?): number
			local count = read<<number?>>(spec.columns, use)
			assert(
				(count == nil and floorWidth ~= nil) or (type(count) == "number" and count >= 1 and count % 1 == 0),
				"Facet Grid columns must be a whole number, 1 or more; without it, set minCellWidth"
			)
			local resolved: number
			if floorWidth == nil then
				resolved = assert(count)
			else
				local width = read<<number>>(across, use)
				local gap = kit.spacing(spec.gap, use)
				local fit = if width > 0
					then math.max(1, math.floor((width + gap) / (read<<number>>(floorWidth, use) + gap)))
					else count or 2
				resolved = if count then math.min(count, fit) else fit
			end
			if fitItems and cells ~= nil then
				local visible = read<<number>>(cells, use)
				if visible > 0 then
					return math.min(resolved, visible)
				end
			end
			return resolved
		end
		local layout: Engine.UIGridLayoutProps = {
			SortOrder = E.SortOrder.LayoutOrder,
			FillDirection = if flow == "column" then E.FillDirection.Vertical else E.FillDirection.Horizontal,
			FillDirectionMaxCells = function(use: ComposeTypes.Use): number
				local count = columns(use)
				if flow == "column" and cells ~= nil then
					return math.max(1, math.ceil(use(cells) / count))
				end
				return count
			end,
			CellPadding = function(use: ComposeTypes.Use): UDim2
				local gap = kit.spacing(spec.gap, use)
				local rowGap = spec.rowGap
				return D2.fromOffset(gap, if rowGap == nil then gap else kit.spacing(rowGap, use))
			end,
			CellSize = function(use: ComposeTypes.Use): UDim2
				local count = columns(use)
				local gap = kit.spacing(spec.gap, use)
				local tallest = if cardHeight then use(cardHeight) else 0
				local height = if cellWidth
					then math.floor(use(cellWidth) / assert(read<<number?>>(spec.aspectRatio, use)))
					elseif tallest > 0 then math.max(
						tallest,
						ctx.controlSize(ctx.config.controlSize, "height", use)
					)
					else read<<number?>>(spec.cellHeight, use)
				return D2.new(
					1 / count,
					-math.ceil(gap * (count - 1) / count),
					0,
					if height == nil then ctx.controlSize(ctx.config.controlSize, "height", use) else height
				)
			end,
		}
		if spec.align ~= nil then
			layout.HorizontalAlignment = function(use: ComposeTypes.Use): Enum.HorizontalAlignment
				local value = read(spec.align, use)
				assert(
					value == "start" or value == "center" or value == "end",
					"Facet Grid align must be start, center or end"
				)
				return if value == "center"
					then E.HorizontalAlignment.Center
					elseif value == "end" then E.HorizontalAlignment.Right
					else E.HorizontalAlignment.Left
			end
		end
		local native = sized(spec, "fill", "hug")
		local node = kit.plain(
			Host.Frame(
				kit.assemble(native, properties, { Host.UIGridLayout(layout), kit.insets(spec.padding) }, children)
			),
			properties
		)
		if floorWidth then
			local extent, unit = ctx.observe.AbsoluteSize(node), ctx.layoutUnit(node)
			local insets = node:FindFirstChildWhichIsA("UIPadding")
			Compose.watch(function(use: ComposeTypes.Use)
				local inset = if insets then insets.PaddingLeft.Offset + insets.PaddingRight.Offset else 0
				across:set(math.max(0, math.floor(use(extent).X / use(unit) + 0.5) - inset))
			end)
		end
		if cellWidth then
			local grid = assert(node:FindFirstChildWhichIsA("UIGridLayout"))
			local cell, unit = ctx.observe.AbsoluteCellSize(grid), ctx.layoutUnit(node)
			Compose.watch(function(use: ComposeTypes.Use)
				cellWidth:set(use(cell).X / use(unit))
			end)
		end
		if cardHeight then
			local grid = assert(node:FindFirstChildWhichIsA("UIGridLayout"))
			local scale = ctx.layoutUnit(node)
			local watched: { [Instance]: RBXScriptConnection } = {}
			local adopted: { [Instance]: { RBXScriptConnection } } = {}
			local heights: { [Instance]: number } = {}
			local measuring = false
			local function measure()
				if measuring then
					return
				end
				measuring = true
				local ok, err = pcall(function()
					local unit = scale:peek()
					for _, child in node:GetChildren() do
						if child:IsA("GuiObject") and not child.Visible then
							heights[child] = nil
						elseif child:IsA("GuiObject") and not child:IsA("GuiButton") then
							local reach, found, card = 0, false, false
							for _, part in child:GetChildren() do
								if part:IsA("GuiObject") then
									card = card or part:HasTag("facet-card-part")
									if part.Visible and part.Size.Y.Scale == 0 then
										found = true
										local bottom = part.AbsolutePosition.Y + part.AbsoluteSize.Y
										reach = math.max(reach, (bottom - child.AbsolutePosition.Y) / unit)
									end
								end
							end
							local hugging = child.AutomaticSize == E.AutomaticSize.Y
								or child.AutomaticSize == E.AutomaticSize.XY
							if found and (card or hugging) then
								local padding = child:FindFirstChildWhichIsA("UIPadding")
								heights[child] = reach + (if padding then padding.PaddingBottom.Offset else 0)
							end
						end
					end
					local best = 0
					for child, reach in heights do
						if child.Parent == node then
							best = math.max(best, reach)
						else
							heights[child] = nil
						end
					end
					local nextHeight = math.ceil(best - 0.01)
					if nextHeight ~= cardHeight:peek() then
						cardHeight:set(nextHeight)
					end
				end)
				measuring = false
				if not ok then
					error(err, 0)
				end
			end
			local function watch(part: Instance)
				if part:IsA("GuiObject") and watched[part] == nil then
					watched[part] = part:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
				end
			end
			local function unwatch(part: Instance)
				local connection = watched[part]
				if connection then
					connection:Disconnect()
					watched[part] = nil
				end
			end
			local function adoptNode(child: Instance): boolean
				if child:IsA("GuiObject") and not child:IsA("GuiButton") then
					for _, part in child:GetChildren() do
						watch(part)
					end
					if adopted[child] == nil then
						adopted[child] = {
							child.ChildAdded:Connect(function(part: Instance)
								watch(part)
								measure()
							end),
							child.ChildRemoved:Connect(function(part: Instance)
								unwatch(part)
								measure()
							end),
							child:GetPropertyChangedSignal("Visible"):Connect(measure),
						}
					end
					return true
				end
				return false
			end
			local function adopt(child: Instance)
				if adoptNode(child) then
					measure()
				end
			end
			local function release(child: Instance)
				local connections = adopted[child]
				if connections ~= nil then
					for _, connection in connections do
						connection:Disconnect()
					end
					adopted[child] = nil
					for _, part in child:GetChildren() do
						unwatch(part)
					end
					heights[child] = nil
					measure()
				end
			end
			local anyAdopted = false
			for _, child in node:GetChildren() do
				if adoptNode(child) then
					anyAdopted = true
				end
			end
			if anyAdopted then
				measure()
			end
			runtime.connect(node, "ChildAdded", adopt)
			runtime.connect(node, "ChildRemoved", release)
			watched[grid] = grid:GetPropertyChangedSignal("AbsoluteCellSize"):Connect(measure)
			Compose.watch(function(use: ComposeTypes.Use)
				use(scale)
				measure()
			end)
			Compose.cleanup(function()
				for _, connection in watched do
					connection:Disconnect()
				end
				for _, connections in adopted do
					for _, connection in connections do
						connection:Disconnect()
					end
				end
			end)
		end
		local function cellWide(child: Instance)
			if child:IsA("GuiObject") then
				if child.AutomaticSize == E.AutomaticSize.XY then
					child.AutomaticSize = E.AutomaticSize.Y
				elseif child.AutomaticSize == E.AutomaticSize.X then
					child.AutomaticSize = E.AutomaticSize.None
				end
			end
		end
		for _, child in node:GetChildren() do
			cellWide(child)
		end
		runtime.connect(node, "ChildAdded", cellWide)
		if cells then
			local visibleWatches: { [Instance]: RBXScriptConnection } = {}
			local function count()
				local total = 0
				for _, child in node:GetChildren() do
					if child:IsA("GuiObject") and (not fitItems or child.Visible) then
						total += 1
					end
				end
				cells:set(total)
			end
			local function watchVisibility(child: Instance)
				if fitItems and child:IsA("GuiObject") and visibleWatches[child] == nil then
					visibleWatches[child] = child:GetPropertyChangedSignal("Visible"):Connect(count)
				end
			end
			local function unwatchVisibility(child: Instance)
				local conn = visibleWatches[child]
				if conn ~= nil then
					conn:Disconnect()
					visibleWatches[child] = nil
				end
			end
			for _, child in node:GetChildren() do
				watchVisibility(child)
			end
			runtime.connect(node, "ChildAdded", function(child: Instance)
				watchVisibility(child)
				count()
			end)
			runtime.connect(node, "ChildRemoved", function(child: Instance)
				unwatchVisibility(child)
				count()
			end)
			if fitItems then
				Compose.cleanup(function()
					for _, conn in visibleWatches do
						conn:Disconnect()
					end
					table.clear(visibleWatches)
				end)
			end
			count()
		end

		local owner, active = assert(Compose.currentOwner(), "Facet Grid selection needs an owner"), false
		local function selectable(cell: GuiObject): GuiObject?
			if cell.Selectable then
				return cell
			end
			for _, inner in cell:GetDescendants() do
				if inner:IsA("GuiObject") and inner.Selectable then
					return inner
				end
			end
			return nil
		end
		local function activate(selected: GuiObject?)
			if active or selected == nil or not selected:IsDescendantOf(node) then
				return
			end
			active = true
			Compose.withOwner(owner, function()
				local clamped: { [GuiObject]: GuiObject } = setmetatable({}, { __mode = "kvs" })
				local revision = Compose.cell(0)
				local function bump()
					revision:set(revision:peek() + 1)
				end
				runtime.connect(node, "ChildAdded", bump)
				runtime.connect(node, "ChildRemoved", bump)
				Compose.watch(function(use: ComposeTypes.Use)
					use(revision)
					local list: { GuiObject } = {}
					local index: { [GuiObject]: number } = {}
					local orders: { [GuiObject]: number } = {}
					for position, child in node:GetChildren() do
						if child:IsA("GuiObject") and child.Visible then
							table.insert(list, child)
							index[child], orders[child] = position, child.LayoutOrder
						end
					end
					table.sort(list, function(a: GuiObject, b: GuiObject): boolean
						return if orders[a] ~= orders[b] then orders[a] < orders[b] else index[a] < index[b]
					end)
					local total, lanes = #list, columns(use)
					if flow == "column" then
						lanes = math.max(1, math.ceil(total / lanes))
					end
					local lines = math.ceil(total / lanes)
					local short = total - (lines - 1) * lanes
					local last = if lines >= 2 and short < lanes then selectable(list[total]) else nil
					for position, cell in list do
						local clamp = last ~= nil
							and position > (lines - 2) * lanes + short
							and position <= (lines - 1) * lanes
						local target = if clamp then selectable(cell) else clamped[cell]
						if target == nil then
							continue
						end
						local nextSelection = if flow == "column"
							then target.NextSelectionRight
							else target.NextSelectionDown
						if clamp and nextSelection ~= nil and clamped[cell] ~= target then
							continue
						end
						local nextTarget = if clamp then last else nil
						clamped[cell] = if clamp then target else nil
						if nextSelection ~= nextTarget then
							runtime.host.render.setProperty(
								target,
								if flow == "column" then "NextSelectionRight" else "NextSelectionDown",
								nextTarget
							)
						end
					end
				end, "Grid selection clamp")
			end)
		end
		runtime.connect(node, "SelectionChanged", function(_selected, _previous, selected: GuiObject?)
			activate(selected)
		end)
		local gui = ctx.config.guiService
		activate(if gui then ctx.selection.get() else nil)
		return node
	end)
end
