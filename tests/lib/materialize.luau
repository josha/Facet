--!strict
local nodes = require("./nodes")
local materialize = {}
local function scaleOf(panel: GuiObject): number
	local uniform = panel:FindFirstChild("PresentationScale", true)
	if uniform then
		return nodes.as(uniform, "UIScale").Scale
	end
	local content = panel:FindFirstChild("PresentationContent", true)
	if content == nil then
		return 1
	end
	local paint = panel:FindFirstChild("PresentationPaint", true)
	local plate = if paint then nodes.as(paint, "GuiObject") else panel
	local width = nodes.as(content, "GuiObject").Size.X.Offset
	local padding = plate:FindFirstChildWhichIsA("UIPadding")
	if padding then
		width += padding.PaddingLeft.Offset + padding.PaddingRight.Offset
	end
	return if width > 0 then plate.Size.X.Offset / width else 1
end

type View = { read Scale: number }

function materialize.of(panel: GuiObject): View
	local view: unknown = setmetatable({}, {
		__index = function(_, key: string): number
			assert(key == "Scale")
			return scaleOf(panel)
		end,
	})
	return view :: View
end

function materialize.position(panel: GuiObject): UDim2
	local size = panel.AbsoluteSize
	if panel:FindFirstChild("PresentationContent", true) then
		size = require("./native_engine").types.Vector2.new(panel.Size.X.Offset, panel.Size.Y.Offset)
	end
	local painted = panel:FindFirstChild("PresentationPaint", true)
	if painted then
		local paint = nodes.as(painted, "GuiObject")
		local position, anchor = panel.Position, panel.AnchorPoint
		local rest = panel.Size
		local pivot = paint.AnchorPoint
		local uniform = paint:FindFirstChild("PresentationScale")
		local factor = if uniform then nodes.as(uniform, "UIScale").Scale else 1
		return require("./native_engine").types.UDim2.new(
			position.X.Scale,
			position.X.Offset - anchor.X * rest.X.Offset + pivot.X * (rest.X.Offset - paint.Size.X.Offset * factor),
			position.Y.Scale,
			position.Y.Offset - anchor.Y * rest.Y.Offset + pivot.Y * (rest.Y.Offset - paint.Size.Y.Offset * factor)
		)
	end
	local position, anchor = panel.Position, panel.AnchorPoint
	return require("./native_engine").types.UDim2.new(
		position.X.Scale,
		position.X.Offset - anchor.X * size.X,
		position.Y.Scale,
		position.Y.Offset - anchor.Y * size.Y
	)
end
return materialize
