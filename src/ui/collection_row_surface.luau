--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local EngineTypes = require("./engine_types")
local State = require("./collection_state")

return function<V, K>(
	ctx: Types.Context,
	view: State.View<V, K>,
	rendered: GuiObject,
	children: Types.CanvasGroupProps,
	attributes: EngineTypes.Attributes
): (Types.CanvasGroupProps, Frame)
	local Host, observe, read = ctx.Host, ctx.observe, ctx.read
	local D2, D, E = ctx.types.UDim2, ctx.types.UDim, ctx.types.Enum
	local spec, horizontal, crossEdge = view.spec, view.horizontal, view.crossEdge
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
	local surface = Host.Frame(children)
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
	return expanded, surface
end
