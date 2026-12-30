--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local scrollLock = require("./scroll_lock")
local selectionKeys = require("./selection_keys")
local Checks = require("./overlay_parts_checks")

local room = {}

function room.usableWithin(node: Instance, region: Instance): boolean
	local at: Instance? = node
	while at and at ~= region do
		if at:IsA("GuiObject") and (not at.Visible or not at.Interactable) then
			return false
		end
		at = at.Parent
	end
	return at == region
end

function room.reach(
	ctx: Types.Context,
	scroller: ScrollingFrame,
	active: ComposeTypes.ReadOnlyValue<boolean>,
	padding: UIPadding?,
	unit: ComposeTypes.ReadOnlyValue<number>?
)
	local Compose, V2 = ctx.Compose, ctx.types.Vector2
	local gui = ctx.config.guiService
	local frames = ctx.runtime.host.frames
	if gui == nil or ctx.config.userInputService == nil or frames == nil then
		return
	end
	local function nearest(from: GuiObject, direction: number): GuiObject?
		local top, bottom = from.AbsolutePosition.Y, from.AbsolutePosition.Y + from.AbsoluteSize.Y
		local middle = from.AbsolutePosition.X + from.AbsoluteSize.X / 2
		local best: GuiObject?, bestGap, bestSide = nil, math.huge, math.huge
		for _, node in scroller:GetDescendants() do
			if
				node:IsA("GuiObject")
				and node ~= from
				and node.Selectable
				and not node:IsA("ScrollingFrame")
				and not from:IsDescendantOf(node)
				and node.AbsoluteSize.X > 0
				and node.AbsoluteSize.Y > 0
				and room.usableWithin(node, scroller)
			then
				local at, size = node.AbsolutePosition, node.AbsoluteSize
				local gap = if direction > 0 then at.Y - bottom else top - (at.Y + size.Y)
				local beyond = if direction > 0 then at.Y > top + 1 else at.Y + size.Y < bottom - 1
				if beyond and gap >= -size.Y / 2 then
					local side = math.abs(at.X + size.X / 2 - middle)
					if gap < bestGap - 0.5 or (math.abs(gap - bestGap) <= 0.5 and side < bestSide) then
						best, bestGap, bestSide = node, gap, side
					end
				end
			end
		end
		return best
	end
	local function reveal(node: GuiObject)
		local window = scroller.AbsolutePosition.Y
		local height = scroller.AbsoluteWindowSize.Y
		local at, size = node.AbsolutePosition.Y, node.AbsoluteSize.Y
		local canvas = scroller.CanvasPosition
		local limit = math.max(0, scroller.AbsoluteCanvasSize.Y - height)
		local top, bottom = window, window + height
		if padding then
			local spare = math.max(0, (height - size) / 2)
			local scale = if unit then unit:peek() else 1
			top += math.min(spare, padding.PaddingTop.Offset * scale)
			bottom -= math.min(spare, padding.PaddingBottom.Offset * scale)
		end
		local shift = 0
		if at + size > bottom then
			shift = at + size - bottom
		elseif at < top then
			shift = at - top
		end
		scroller.CanvasPosition = V2.new(canvas.X, math.clamp(canvas.Y + shift, 0, limit))
	end
	local pending: (() -> ())? = nil
	local function cancel()
		local stop = pending
		pending = nil
		if stop then
			stop()
		end
	end
	Compose.cleanup(cancel)
	local settled: GuiObject? = nil
	local tracking: (() -> ())? = nil
	local function untrack()
		local stop = tracking
		tracking = nil
		settled = nil
		if stop then
			stop()
		end
	end
	Compose.watch(function(use: ComposeTypes.Use)
		if not use(active) then
			untrack()
		elseif tracking == nil then
			local window, canvas = V2.zero, V2.zero
			tracking = frames.onFrame(function()
				local selected = ctx.selection.get()
				local resized = window ~= scroller.AbsoluteWindowSize or canvas ~= scroller.AbsoluteCanvasSize
				if selected and selected:IsDescendantOf(scroller) and (selected ~= settled or resized) then
					reveal(selected)
				end
				window, canvas = scroller.AbsoluteWindowSize, scroller.AbsoluteCanvasSize
				settled = selected
			end)
		end
	end)
	Compose.cleanup(untrack)
	local directions: { [string]: number } = { Down = 1, DPadDown = 1, Up = -1, DPadUp = -1 }
	local codes: { [string]: boolean } = { Down = true, DPadDown = true, Up = true, DPadUp = true }
	local function began(code: Enum.KeyCode, _event: InputObject): ()
		local direction = directions[code.Name]
		local from = ctx.selection.get()
		if
			direction == nil
			or from == nil
			or from ~= settled
			or not active:peek()
			or not from:IsDescendantOf(scroller)
		then
			return
		end
		cancel()
		local waited = 0
		pending = frames.onFrame(function()
			waited += 1
			if waited < 6 then
				return
			end
			cancel()
			if ctx.selection.get() ~= from or from.Parent == nil or not active:peek() then
				return
			end
			local target = nearest(from, direction)
			if target then
				reveal(target)
				ctx.selection.set(target)
			end
		end)
	end
	Compose.cleanup(selectionKeys.subscribe(ctx, { codes = codes, began = began }))
end

function room.build(
	ctx: Types.Context,
	regions: { GuiObject },
	body: ScrollingFrame?,
	natural: (ComposeTypes.Use) -> number,
	maximum: (ComposeTypes.Use) -> number,
	fill: boolean | ComposeTypes.ReadOnlyValue<boolean>,
	unit: ComposeTypes.ReadOnlyValue<number>?,
	insets: { padding: UIPadding, verticalInset: (ComposeTypes.Use) -> number }?
): Checks.Room
	local Compose, Host, E, D2 = ctx.Compose, ctx.Host, ctx.types.Enum, ctx.types.UDim2
	local gap = 8
	local function filling(use: ComposeTypes.Use): boolean
		return if type(fill) == "boolean" then fill else use(fill)
	end
	local sizes: { { size: ComposeTypes.ReadOnlyValue<Vector2>?, visible: ComposeTypes.ReadOnlyValue<boolean> } } = {}
	for _, region in regions do
		table.insert(sizes, {
			size = if region ~= body then ctx.layoutSize(region, unit) else nil,
			visible = ctx.observe.Visible(region),
		})
	end
	local pinned = Compose.formula(function(use: ComposeTypes.Use): number
		local total, count = 0, 0
		for _, region in sizes do
			if use(region.visible) then
				count += 1
				if region.size then
					total += use(region.size).Y
				end
			end
		end
		return total + math.max(0, count - 1) * gap
	end)
	local tight = Compose.formula(function(use: ComposeTypes.Use): boolean
		local limit = maximum(use)
		if limit <= 0 then
			return false
		end
		local minimum = if body then math.min(44, natural(use)) else 0
		return use(pinned) + minimum > limit + 0.5
	end)
	local bodyHeight = Compose.formula(function(use: ComposeTypes.Use): number
		local content = natural(use)
		if use(tight) then
			return content
		end
		local space = math.max(0, maximum(use) - use(pinned))
		return if filling(use) then space else math.min(content, space)
	end)
	local overflowing = Compose.formula(function(use: ComposeTypes.Use): boolean
		return not use(tight) and natural(use) > use(bodyHeight) + 1
	end)
	if body then
		ctx.runtime.decorate(body, {
			Size = function(use: ComposeTypes.Use)
				return D2.new(1, 0, 0, use(bodyHeight))
			end,
			ScrollingEnabled = function(use: ComposeTypes.Use)
				return not use(tight)
			end,
		})
	end
	local layout = Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder, Padding = ctx.types.UDim.new(0, gap) }
	local props: Types.ScrollingFrameProps = {
		Name = "Room",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollingDirection = E.ScrollingDirection.Y,
		CanvasSize = D2.fromOffset(0, 0),
		AutomaticCanvasSize = E.AutomaticSize.Y,
		ScrollingEnabled = tight,
		AutomaticSize = function(use: ComposeTypes.Use)
			return if filling(use) or use(tight) then E.AutomaticSize.None else E.AutomaticSize.Y
		end,
		Size = function(use: ComposeTypes.Use)
			if filling(use) or use(tight) then
				return D2.new(1, 0, 0, maximum(use) + (if insets then insets.verticalInset(use) else 0))
			end
			return D2.new(1, 0, 0, 0)
		end,
	}
	for index, region in regions do
		ctx.runtime.decorate(region, { LayoutOrder = index })
	end
	if insets then
		props[#props + 1] = Host.Frame "Regions" {
			BackgroundTransparency = 1,
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			layout,
			insets.padding,
			table.unpack(regions),
		}
	else
		props[#props + 1] = layout
		for _, region in regions do
			props[#props + 1] = region
		end
	end
	props.Selectable = false
	props.SelectionGroup = false
	local frame = Host.ScrollingFrame(props)
	scrollLock.own(frame, ctx)
	room.reach(ctx, frame, tight, if insets then insets.padding else nil, unit)
	return { frame = frame, pinned = pinned, tight = tight, bodyHeight = bodyHeight, overflowing = overflowing }
end

return room
