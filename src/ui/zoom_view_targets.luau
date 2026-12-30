--!strict
local Shared = require("./types")
local ZoomTravelProps = require("./zoom_travel_props")

local function ownsPoint(root: ScrollingFrame, point: Vector2, tap: boolean): boolean
	local player = root:FindFirstAncestorWhichIsA("PlayerGui")
	if not player then
		return true
	end
	for _, hit in (player):GetGuiObjectsAtPosition(point.X, point.Y) do
		if hit == root or hit:IsDescendantOf(root) then
			local node: Instance? = hit
			while node and node ~= root do
				if
					node:IsA("GuiObject")
					and (
						node:IsA("ScrollingFrame")
						or (
							tap
							and (
								node:IsA("TextBox")
								or node:GetAttribute("FacetOwnsTaps") == true
								or (node.Active and not node:IsA("GuiButton"))
							)
						)
					)
				then
					return false
				end
				node = node.Parent
			end
			return true
		end
		if hit.Active or hit:IsA("GuiButton") or hit:IsA("TextBox") then
			return false
		end
	end
	return false
end

local function exposes(root: ScrollingFrame, point: Vector2): boolean
	local at: Instance? = root.Parent
	while at do
		if at:IsA("GuiObject") then
			if not at.Visible or not at.Interactable then
				return false
			end
			if at.ClipsDescendants then
				local position, size = at.AbsolutePosition, at.AbsoluteSize
				if
					point.X < position.X
					or point.Y < position.Y
					or point.X >= position.X + size.X
					or point.Y >= position.Y + size.Y
				then
					return false
				end
			end
		elseif at:IsA("LayerCollector") and not at.Enabled then
			return false
		end
		at = at.Parent
	end
	return ownsPoint(root, point, false)
end

local function bindActions(
	ctx: Shared.Context,
	spec: ZoomTravelProps.ZoomViewProps,
	root: ScrollingFrame,
	canvas: Frame,
	enabled: () -> boolean,
	blocked: () -> boolean,
	step: (number) -> (),
	fit: () -> boolean,
	pan: (Vector2) -> (),
	steer: (Vector2) -> (),
	rest: () -> ()
): ()
	local Compose, gui = ctx.Compose, ctx.config.guiService
	local V2, E = ctx.types.Vector2, ctx.types.Enum
	local selected: Shared.ReadOnlyValue<GuiObject?> = if gui then ctx.selection.observe() else Compose.cell(nil)
	local function active(use: Shared.Use): boolean
		return use(selected) == root and ctx.read(spec.enabled, use) ~= false and not blocked()
	end
	local function visibleTarget(node: GuiObject): boolean
		if not node.Selectable or not node:IsDescendantOf(canvas) or not ctx.available(node) then
			return false
		end
		local low, high = node.AbsolutePosition, node.AbsolutePosition + node.AbsoluteSize
		local at: Instance? = node.Parent
		while at do
			if at:IsA("GuiObject") and (at == root or at.ClipsDescendants) then
				local position = at.AbsolutePosition
				local size = if at == root then root.AbsoluteWindowSize else at.AbsoluteSize
				low = V2.new(math.max(low.X, position.X), math.max(low.Y, position.Y))
				high = V2.new(math.min(high.X, position.X + size.X), math.min(high.Y, position.Y + size.Y))
			end
			at = at.Parent
		end
		return high.X > low.X and high.Y > low.Y
	end
	local function enterContent()
		if not gui or ctx.selection.get() ~= root or not enabled() then
			return
		end
		local target = ctx.read<<GuiObject?>>(spec.preferredSelection)
		if target and visibleTarget(target) then
			ctx.selection.set(target)
			return
		end
		local centre = root.AbsolutePosition + root.AbsoluteWindowSize / 2
		local nearest = math.huge
		target = nil
		for _, node in canvas:GetDescendants() do
			if node:IsA("GuiObject") and visibleTarget(node) then
				local distance = (node.AbsolutePosition + node.AbsoluteSize / 2 - centre).Magnitude
				if distance < nearest then
					nearest, target = distance, node
				end
			end
		end
		if target then
			ctx.selection.set(target)
		end
	end
	ctx.action(root, "ZoomEnter", {
		E.KeyCode.DPadUp,
		E.KeyCode.DPadDown,
		E.KeyCode.DPadLeft,
		E.KeyCode.DPadRight,
		E.KeyCode.ButtonA,
	}, active, enterContent, { sink = true, priority = 250, capture = true })
	for _, entry in
		{
			{ name = "ZoomIn", key = E.KeyCode.Equals, pad = E.KeyCode.ButtonR1, direction = 1 },
			{ name = "ZoomOut", key = E.KeyCode.Minus, pad = E.KeyCode.ButtonL1, direction = -1 },
		}
	do
		ctx.action(root, entry.name, { entry.key, entry.pad }, active, function()
			step(entry.direction)
		end, { sink = true, priority = 250 })
	end
	ctx.action(root, "ZoomFit", { E.KeyCode.Home, E.KeyCode.ButtonY }, active, function()
		fit()
	end, { sink = true, priority = 250 })
	for _, entry in
		{
			{ name = "PanLeft", key = E.KeyCode.A, x = -1, y = 0 },
			{ name = "PanRight", key = E.KeyCode.D, x = 1, y = 0 },
			{ name = "PanUp", key = E.KeyCode.W, x = 0, y = -1 },
			{ name = "PanDown", key = E.KeyCode.S, x = 0, y = 1 },
		}
	do
		ctx.action(root, entry.name, { entry.key }, active, function()
			pan(V2.new(entry.x, entry.y) * ctx.metric("controls.zoom.panStep"))
		end, { sink = true, priority = 250 })
	end
	ctx.action(root, "ZoomPan", { E.KeyCode.Thumbstick2 }, active, function() end, {
		sink = true,
		priority = 250,
		direction2D = steer,
		onReleased = rest,
	})
end

return { ownsPoint = ownsPoint, exposes = exposes, bindActions = bindActions }
