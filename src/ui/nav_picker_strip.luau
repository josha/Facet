--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local ControlTypes = require("./control_types")
local Slide = require("./nav_picker_slide")
local scrollLock = require("./scroll_lock")
local segmentMetrics = require("./segment_metrics")

export type Strip = {
	across: (ComposeTypes.Use?) -> boolean,
	spilling: ComposeTypes.Value<boolean>,
	stripHeight: (ComposeTypes.Use?) -> number,
	chosenOrder: ComposeTypes.ReadOnlyValue<number>,
	boxes: Slide.SegmentBoxes,
}

return function(ctx: Types.Context, UI: ControlTypes.Controls)
	local Compose, runtime = ctx.Compose, ctx.runtime
	local readSize = ctx.read<<UDim2?>>
	local D2, V2 = ctx.types.UDim2, ctx.types.Vector2
	return function(
		picker: GuiObject,
		scroller: ScrollingFrame,
		fields: { [string]: unknown },
		base: Types.Input<UDim2>?,
		strip: Strip
	): ComposeTypes.ReadOnlyValue<boolean>
		local across, spilling, stripHeight = strip.across, strip.spilling, strip.stripHeight
		local chosenOrder, segmentBoxes = strip.chosenOrder, strip.boxes
		scrollLock.own(scroller, ctx)
		local layout = assert(picker:FindFirstChildWhichIsA("UIListLayout", true))
		local extent = ctx.observe.AbsoluteContentSize(layout)
		local unit = ctx.layoutUnit(picker)
		local window = ctx.observe.AbsoluteWindowSize(scroller)
		local function scaleOf(use: ComposeTypes.Use): number
			local scale = use(unit)
			return if scale > 0 then scale else 1
		end
		local moved = Compose.cell(0)
		runtime.connect(scroller, "AncestryChanged", function()
			moved:set(moved:peek() + 1)
		end)
		local placed = 0
		Compose.watch(function(use: ComposeTypes.Use)
			local place = use(moved)
			if not across(use) then
				spilling:set(false)
				return
			end
			local view, length = use(window).X, use(extent).X
			if place ~= placed then
				placed = place
				view, length = scroller.AbsoluteWindowSize.X, layout.AbsoluteContentSize.X
			end
			local room = view - 2 * segmentMetrics.inset * scaleOf(use)
			spilling:set(room > 0 and length > room + 1)
		end)
		local spills: ComposeTypes.ReadOnlyValue<boolean> = spilling
		local scrolling: { [string]: unknown } = {
			Size = function(use: ComposeTypes.Use): UDim2
				local size = readSize(base, use) or D2.new(1, 0, 0, stripHeight(use))
				if not across(use) then
					return size
				end
				local height = use(extent).Y / scaleOf(use)
				return D2.new(
					size.X.Scale,
					size.X.Offset,
					size.Y.Scale,
					math.max(size.Y.Offset, height + 2 * segmentMetrics.inset)
				)
			end,
		}
		if fields.CanvasSize == nil then
			scrolling.CanvasSize = function(use: ComposeTypes.Use): UDim2
				if not use(spills) then
					return D2.new(0, math.floor(use(window).X / scaleOf(use)), 1, 0)
				end
				return D2.new(0, math.ceil(use(extent).X / scaleOf(use)) + 2 * segmentMetrics.inset, 1, 0)
			end
		end
		if fields.ScrollingEnabled == nil then
			scrolling.ScrollingEnabled = function(use: ComposeTypes.Use): boolean
				return use(spills)
			end
		end
		if fields.ScrollBarThickness == nil then
			scrolling.ScrollBarThickness = function(use: ComposeTypes.Use): number
				return if use(spills) then segmentMetrics.inset - 1 else 0
			end
		end
		if fields.ClipsDescendants == nil then
			scrolling.ClipsDescendants = function(use: ComposeTypes.Use): boolean
				return use(spills)
			end
		end
		runtime.decorate(picker, scrolling)
		local revealed: string? = nil
		local shownOrder = 0
		Compose.watch(function(use: ComposeTypes.Use)
			if not use(spills) then
				revealed = nil
				if scroller.CanvasPosition.X ~= 0 then
					scroller.CanvasPosition = V2.new(0, scroller.CanvasPosition.Y)
				end
				return
			end
			local order, view = use(chosenOrder), use(window).X
			if order <= 0 or view <= 0 then
				return
			end
			local chosen: GuiObject? = nil
			for button, box in segmentBoxes do
				if use(box.order) == order then
					chosen = button
					use(box.at)
					use(box.size)
				end
			end
			local key = `{order}:{view}:{use(extent).X}`
			if chosen == nil or chosen.AbsoluteSize.X <= 0 or key == revealed then
				return
			end
			local animated = revealed ~= nil and order ~= shownOrder
			revealed, shownOrder = key, order
			local inset = segmentMetrics.inset * scaleOf(use)
			local start = chosen.AbsolutePosition.X - scroller.AbsolutePosition.X - inset
			local length = chosen.AbsoluteSize.X + 2 * inset
			local delta = if start < 0 then start elseif start + length > view then start + length - view else 0
			if delta ~= 0 then
				UI.scrollTo(scroller, { x = scroller.CanvasPosition.X + delta }, { animated = animated })
			end
		end)
		return spills
	end
end
