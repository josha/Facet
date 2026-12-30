--!strict
type Area = typeof(require("@repo/tools/typecheck/live").Area)
type Offenders = typeof(require("@repo/tools/typecheck/live").Offenders)
type Rect = typeof(require("@repo/tools/typecheck/live").Rect)
type TextNode = typeof(require("@repo/tools/typecheck/live").TextNode)

local function rectOf(node: GuiBase2d): Rect
	local at, size = node.AbsolutePosition, node.AbsoluteSize
	return { x = at.X, y = at.Y, w = size.X, h = size.Y, r = at.X + size.X, b = at.Y + size.Y }
end

local function fits(label: TextNode): boolean
	local bounds, size = label.TextBounds, label.AbsoluteSize
	return label.ContentText ~= "" and bounds.X <= size.X + 0.5 and bounds.Y <= size.Y + 0.5
end

local function visible(node: Instance): boolean
	local current: Instance? = node
	while current and not current:IsA("LayerCollector") do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		end
		current = current.Parent
	end
	return current ~= nil and (current :: LayerCollector).Enabled
end

local function clipped(node: GuiObject): Rect?
	local box: Rect = rectOf(node)
	local x: number, y: number, r: number, b: number = box.x, box.y, box.r, box.b
	local at = node.Parent
	while at and not at:IsA("LayerCollector") do
		if at:IsA("GuiObject") and (at.ClipsDescendants or at:IsA("ScrollingFrame")) then
			local clip: Rect = rectOf(at)
			x = math.max(x, clip.x)
			y = math.max(y, clip.y)
			r = math.min(r, clip.r)
			b = math.min(b, clip.b)
		end
		at = at.Parent
	end
	if r - x < 0.5 or b - y < 0.5 then
		return nil
	end
	return { x = x, y = y, w = r - x, h = b - y, r = r, b = b }
end

local function textClipped(node: TextNode): boolean
	local bounds, size = node.TextBounds, node.AbsoluteSize
	if bounds.X > size.X + 0.5 or bounds.Y > size.Y + 0.5 then
		return true
	end
	if node.TextFits or node:GetStyled("TextWrapped") ~= true then
		return false
	end
	local params = Instance.new("GetTextBoundsParams")
	params.Text = node.Text
	params.Font = node:GetStyled("FontFace")
	params.Size = node:GetStyled("TextSize")
	params.Width = size.X
	params.RichText = node.RichText
	local measured = game:GetService("TextService"):GetTextBoundsAsync(params)
	params:Destroy()
	return measured.X > size.X + 0.5 or measured.Y * node.LineHeight > size.Y + 0.5
end

local function row(...: unknown): { unknown }
	return { ... }
end

local function offenders(root: Instance, bounds: Area, options: { read margin: number? }?): Offenders
	local config: { read margin: number? } = options or {}
	local limit = if typeof(bounds) == "table" then bounds else rectOf(bounds)
	local margin = config.margin or 0.5
	local out: Offenders = { lateral = {}, vertical = {}, clipped = {} }
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") and visible(node) and node.AbsoluteSize.X > 0.5 and node.AbsoluteSize.Y > 0.5 then
			local seen = clipped(node)
			if seen then
				if seen.x < limit.x - margin or seen.r > limit.r + margin then
					table.insert(out.lateral, row(node.Name, seen.x, seen.r))
				end
				if seen.y < limit.y - margin or seen.b > limit.b + margin then
					table.insert(out.vertical, row(node.Name, seen.y, seen.b))
				end
				if
					(node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox"))
					and node.ContentText ~= ""
					and not node.TextScaled
					and node:GetStyled("TextTransparency") < 1
					and textClipped(node)
					and node:GetStyled("TextTruncate") == Enum.TextTruncate.None
				then
					table.insert(out.clipped, row(node.Name, node.ContentText, node.TextBounds, node.AbsoluteSize))
				end
			end
		end
	end
	return out
end

return { clipped = clipped, fits = fits, offenders = offenders, rectOf = rectOf, visible = visible }
