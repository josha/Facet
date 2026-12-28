--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local scrollLock = require("./scroll_lock")

local MEASURE = 100000

export type Bound = {
	wide: ComposeTypes.ReadOnlyValue<number>,
	limit: (ComposeTypes.Use) -> number,
}

return function(
	ctx: Types.Context,
	props: Types.ScrollingFrameProps,
	children: { Types.Child },
	options: {
		hug: boolean?,
		name: string?,
		rest: boolean?,
		bound: Bound?,
		limit: ((ComposeTypes.Use) -> number)?,
	}?
): (
	ScrollingFrame,
	Frame,
	ComposeTypes.ReadOnlyValue<Vector2>,
	ComposeTypes.ReadOnlyValue<number>,
	ComposeTypes.ReadOnlyValue<boolean>
)
	local Host, Compose, E, D2 = ctx.Host, ctx.Compose, ctx.types.Enum, ctx.types.UDim2
	local hug = options ~= nil and options.hug == true
	local bound = if hug and options then options.bound else nil
	local limit = if options then options.limit else nil
	local flowProps: Types.FrameProps = {
		Name = if options and options.name then options.name else "Flow",
		BackgroundTransparency = 1,
		Size = if hug then D2.fromOffset(0, 0) else D2.new(1, 0, 0, 0),
		AutomaticSize = if hug then E.AutomaticSize.XY else E.AutomaticSize.Y,
	}
	if bound then
		flowProps.Size = function(use: ComposeTypes.Use): UDim2
			return D2.fromOffset(if use(bound.wide) > 0 then bound.limit(use) else 0, 0)
		end
		flowProps.AutomaticSize = function(use: ComposeTypes.Use): Enum.AutomaticSize
			return if use(bound.wide) > 0 then E.AutomaticSize.Y else E.AutomaticSize.XY
		end
	end
	for _, child in children do
		flowProps[#flowProps + 1] = child
	end
	local flow = Host.Frame(flowProps)
	local size = ctx.observe.AbsoluteSize(flow)
	local extent = Compose.cell(0)
	props.AutomaticCanvasSize = E.AutomaticSize.None
	props.CanvasSize = function(use: ComposeTypes.Use)
		local height = use(extent)
		return D2.fromOffset(if bound then use(bound.wide) else 0, if limit and height <= limit(use) then 0 else height)
	end
	props[#props + 1] = Host.Frame "Measure" {
		BackgroundTransparency = 1,
		Size = if hug then D2.fromOffset(0, MEASURE) else D2.new(1, 0, 0, MEASURE),
		AutomaticSize = if hug then E.AutomaticSize.X else E.AutomaticSize.None,
		flow,
	}
	local scroller = Host.ScrollingFrame(props)
	scrollLock.own(scroller, ctx)
	local laidOut = ctx.layoutSize(flow, ctx.layoutUnit(scroller))
	Compose.watch(function(use: ComposeTypes.Use)
		extent:set(math.ceil(use(laidOut).Y - 0.01))
	end)
	local rested = if options and options.rest
		then ctx.runtime.settled {
			sample = function(): number
				return extent:peek()
			end,
			equals = function(a: number, b: number): boolean
				return (b > 0 or size:peek().X > 0) and a == b
			end,
			timeout = ctx.metric("motion.restLimit"),
		}
		else Compose.cell(true)
	return scroller, flow, size, extent, rested
end
