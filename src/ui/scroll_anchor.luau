--!strict
local Types = require("./types")

local DEPTH = 8

return function(ctx: Types.Context, frame: ScrollingFrame)
	local runtime = ctx.runtime
	local V2 = ctx.types.Vector2
	local unit = ctx.layoutUnit(frame)
	local container = frame:FindFirstChild("LayoutUnitContainer")
	local origin = assert(if container then container:FindFirstChild("LayoutUnit") else nil) :: GuiObject
	local anchor: GuiObject? = nil
	local distance = 0

	local children: { GuiObject } = {}
	local childrenDirty = true
	local anchorIndex = 0

	local function refreshChildren()
		table.clear(children)
		for _, child in frame:GetChildren() do
			if child:IsA("GuiObject") then
				table.insert(children, child)
			end
		end
		childrenDirty = false
	end

	local function first(parent: Instance, line: number): GuiObject?
		if parent == frame then
			if childrenDirty then
				refreshChildren()
			end
			local count = #children
			if count == 0 then
				return nil
			end
			local best: GuiObject? = nil
			local bestTop = math.huge
			local hint = anchorIndex
			if hint >= 1 and hint <= count then
				local step = if children[hint].AbsolutePosition.Y > line then -1 else 1
				local cursor = hint
				local checked = 0
				while cursor >= 1 and cursor <= count and checked < 16 do
					local child = children[cursor]
					if child.Visible then
						local top, height = child.AbsolutePosition.Y, child.AbsoluteSize.Y
						if height > 0 and top <= line and top + height > line then
							anchorIndex = cursor
							return child
						end
					end
					cursor += step
					checked += 1
				end
			end
			local bestIndex = 0
			for index = 1, count do
				local child = children[index]
				if child.Visible then
					local top, height = child.AbsolutePosition.Y, child.AbsoluteSize.Y
					if height > 0 and top + height > line and top < bestTop then
						best, bestTop, bestIndex = child, top, index
					end
				end
			end
			anchorIndex = bestIndex
			return best
		end
		local best: GuiObject? = nil
		local bestTop = math.huge
		for _, child in parent:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				local top, height = child.AbsolutePosition.Y, child.AbsoluteSize.Y
				if height > 0 and top + height > line and top < bestTop then
					best, bestTop = child, top
				end
			end
		end
		return best
	end

	local function pick(line: number): GuiObject?
		local node = first(frame, line)
		local depth = 0
		while node and node.AbsolutePosition.Y < line and depth < DEPTH do
			local inner = first(node, line)
			if inner == nil then
				break
			end
			node = inner
			depth += 1
		end
		return node
	end

	local function record()
		if frame.CanvasPosition.Y <= 0 or frame.AbsoluteCanvasSize.Y <= 0 or frame.AbsoluteWindowSize.Y <= 0 then
			anchor = nil
			distance = 0
			anchorIndex = 0
			return
		end
		local line = frame.AbsolutePosition.Y
		local current = anchor
		local top = if current then current.AbsolutePosition.Y else 0
		if
			current == nil
			or not current:IsDescendantOf(frame)
			or top > line
			or top + current.AbsoluteSize.Y <= line
		then
			current = pick(line)
			anchor = current
			distance = if current then current.AbsolutePosition.Y - origin.AbsolutePosition.Y else 0
		end
	end

	local function settle()
		local current = anchor
		if current ~= nil and frame.CanvasPosition.Y > 0 and current:IsDescendantOf(frame) then
			local drift = current.AbsolutePosition.Y - origin.AbsolutePosition.Y - distance
			if math.abs(drift) > 0.5 then
				local scale = unit:peek()
				local most = math.max(0, frame.AbsoluteCanvasSize.Y - frame.AbsoluteWindowSize.Y) / scale
				local position = frame.CanvasPosition
				distance += drift
				frame.CanvasPosition = V2.new(position.X, math.clamp(position.Y + drift / scale, 0, most))
			end
		end
		record()
	end

	local observation = assert(runtime.host.observation)
	local function markDirty()
		childrenDirty = true
	end
	ctx.runtime.connect(frame, "ChildAdded", markDirty)
	ctx.runtime.connect(frame, "ChildRemoved", markDirty)
	ctx.Compose.cleanup(observation.observeProperty(frame, "CanvasPosition", record))
	ctx.Compose.cleanup(observation.observeProperty(frame, "AbsoluteCanvasSize", settle))
end
