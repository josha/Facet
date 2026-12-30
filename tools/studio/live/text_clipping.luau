--!strict
export type Fault = { element: string, ancestor: string, overflow: { number }, text: string, reason: string }

type TextNode = TextLabel | TextButton | TextBox

local function unitOf(node: Instance): number
	local unit = 1
	local owner: Instance? = node
	while owner do
		local scale = owner:FindFirstChildWhichIsA("UIScale")
		if scale then
			unit *= scale.Scale
		end
		owner = owner.Parent
	end
	return unit
end

type Measure = (node: TextNode, width: number) -> Vector2

local function measureText(node: TextNode, width: number): Vector2
	local params = Instance.new("GetTextBoundsParams")
	params.Text = node.Text
	params.RichText = node.RichText
	params.Font = node:GetStyled("FontFace")
	params.Size = node:GetStyled("TextSize")
	params.Width = width
	local bounds = game:GetService("TextService"):GetTextBoundsAsync(params)
	params:Destroy()
	return bounds
end

local function wrappedFits(node: TextNode, measure: Measure): boolean
	local unit = unitOf(node)
	local width, height = node.AbsoluteSize.X / unit, node.AbsoluteSize.Y / unit
	local padding = node:FindFirstChildWhichIsA("UIPadding")
	if padding then
		local left: UDim, right: UDim = padding:GetStyled("PaddingLeft"), padding:GetStyled("PaddingRight")
		local top: UDim, bottom: UDim = padding:GetStyled("PaddingTop"), padding:GetStyled("PaddingBottom")
		width = width * (1 - left.Scale - right.Scale) - left.Offset - right.Offset
		height = height * (1 - top.Scale - bottom.Scale) - top.Offset - bottom.Offset
	end
	if width <= 0 or height <= 0 then
		return false
	end
	local ok, measured = pcall(measure, node, width)
	if not ok then
		return false
	end
	local size: number, spacing: number = node:GetStyled("TextSize"), node:GetStyled("LineHeight")
	local lines = math.max(1, math.round(measured.Y / size))
	local needed = measured.Y + (lines - 1) * size * (math.max(spacing, 1) - 1)
	return measured.X <= width + 0.5 and needed <= height + 0.5
end

local function inspect(root: Instance, measure: Measure?): ({ Fault }, number)
	local faults: { Fault } = {}
	local sampled = 0
	local nodes = root:GetDescendants()
	table.insert(nodes, root)
	for _, node in nodes do
		if not (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) then
			continue
		end
		local words = if node.Text ~= "" then node.Text elseif node:IsA("TextBox") then node.PlaceholderText else ""
		if words == "" or node.TextTransparency >= 1 then
			continue
		end
		local low, high = node.AbsolutePosition, node.AbsolutePosition + node.AbsoluteSize
		local visible = node.Visible and node.AbsoluteSize.X > 0 and node.AbsoluteSize.Y > 0
		local clips: { GuiObject } = {}
		local at = node.Parent
		while at do
			if at:IsA("GuiObject") then
				visible = visible and at.Visible and (not at:IsA("CanvasGroup") or at.GroupTransparency < 1)
				if at.ClipsDescendants or at:IsA("CanvasGroup") then
					table.insert(clips, at)
					local ending = at.AbsolutePosition + at.AbsoluteSize
					low = Vector2.new(math.max(low.X, at.AbsolutePosition.X), math.max(low.Y, at.AbsolutePosition.Y))
					high = Vector2.new(math.min(high.X, ending.X), math.min(high.Y, ending.Y))
				end
			elseif at:IsA("LayerCollector") then
				visible = visible and at.Enabled
			end
			at = at.Parent
		end
		if not visible or high.X <= low.X or high.Y <= low.Y then
			continue
		end
		sampled += 1
		local paddingFits = false
		local padding = node:FindFirstChildWhichIsA("UIPadding")
		if
			padding
			and not node.TextWrapped
			and not node.TextScaled
			and node.TextBounds.X > 0
			and node.TextBounds.Y > 0
		then
			local unit = unitOf(node)
			local left, right = padding:GetStyled("PaddingLeft") :: UDim, padding:GetStyled("PaddingRight") :: UDim
			local top, bottom = padding:GetStyled("PaddingTop") :: UDim, padding:GetStyled("PaddingBottom") :: UDim
			local width = node.AbsoluteSize.X * (1 - left.Scale - right.Scale) - (left.Offset + right.Offset) * unit
			local height = node.AbsoluteSize.Y * (1 - top.Scale - bottom.Scale) - (top.Offset + bottom.Offset) * unit
			paddingFits = node.TextBounds.X <= width + 0.5 and node.TextBounds.Y <= height + 0.5
		elseif not node.TextWrapped and not node.TextScaled and node.TextBounds.X > 0 and node.TextBounds.Y > 0 then
			paddingFits = node.TextBounds.X <= node.AbsoluteSize.X + 0.5
				and node.TextBounds.Y <= node.AbsoluteSize.Y + 0.5
		end
		if
			not node:IsA("TextBox")
			and not node.TextFits
			and not paddingFits
			and node.TextTruncate == Enum.TextTruncate.None
			and not (
				node:GetStyled("TextWrapped") == true
				and not node.TextScaled
				and wrappedFits(node, measure or measureText)
			)
		then
			table.insert(faults, {
				element = node:GetFullName(),
				ancestor = node:GetFullName(),
				text = words,
				reason = "TextFits is false",
				overflow = {
					math.max(0, node.TextBounds.X - node.AbsoluteSize.X),
					math.max(0, node.TextBounds.Y - node.AbsoluteSize.Y),
				},
			})
		end
		local position, ending = node.AbsolutePosition, node.AbsolutePosition + node.AbsoluteSize
		for _, clip in clips do
			if clip:IsA("ScrollingFrame") then
				local boundary = clip.AbsolutePosition + clip.AbsoluteSize
				position = Vector2.new(
					math.max(position.X, clip.AbsolutePosition.X),
					math.max(position.Y, clip.AbsolutePosition.Y)
				)
				ending = Vector2.new(math.min(ending.X, boundary.X), math.min(ending.Y, boundary.Y))
			end
		end
		for _, clip in clips do
			if clip:IsA("ScrollingFrame") then
				continue
			end
			local boundary = clip.AbsolutePosition + clip.AbsoluteSize
			local overflow = {
				math.max(0, clip.AbsolutePosition.X - position.X),
				math.max(0, clip.AbsolutePosition.Y - position.Y),
				math.max(0, ending.X - boundary.X),
				math.max(0, ending.Y - boundary.Y),
			}
			if math.max(table.unpack(overflow)) > 0.5 then
				table.insert(faults, {
					element = node:GetFullName(),
					ancestor = clip:GetFullName(),
					overflow = overflow,
					text = words,
					reason = "clipping ancestor overflow: left, top, right, bottom",
				})
			end
		end
	end
	return faults, sampled
end

return { inspect = inspect }
