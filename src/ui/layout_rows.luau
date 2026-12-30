--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local layoutKit = require("./layout_kit")
local textMeasure = require("./text_measure")

export type FillAxis = "x" | "y" | "none"

return function(ctx: Types.Context, kit: layoutKit.Kit)
	local Compose, runtime = ctx.Compose, ctx.runtime
	local E, V2 = ctx.types.Enum, ctx.types.Vector2
	local function unitScale(node: Instance): number
		local scale = 1
		local at: Instance? = node
		while at and at:IsA("GuiObject") do
			local factor = at:FindFirstChildWhichIsA("UIScale")
			if factor then
				scale *= factor.Scale
			end
			at = at.Parent
		end
		return scale
	end
	local function withoutAxis(automatic: Enum.AutomaticSize, axis: FillAxis): Enum.AutomaticSize
		if axis == "x" then
			return if automatic == E.AutomaticSize.XY
				then E.AutomaticSize.Y
				elseif automatic == E.AutomaticSize.X then E.AutomaticSize.None
				else automatic
		elseif axis == "y" then
			return if automatic == E.AutomaticSize.XY
				then E.AutomaticSize.X
				elseif automatic == E.AutomaticSize.Y then E.AutomaticSize.None
				else automatic
		end
		return automatic
	end
	local function heldConnections(): ({ RBXScriptConnection }, () -> ())
		local connections: { RBXScriptConnection } = {}
		return connections,
			function()
				for _, connection in connections do
					connection:Disconnect()
				end
				table.clear(connections)
			end
	end
	local function fillRoom(node: Frame, room: ComposeTypes.Value<FillAxis>)
		local connections, release = heldConnections()
		local function attach()
			release()
			local holder = node.Parent
			if holder == nil or not holder:IsA("GuiObject") or holder:IsA("ScrollingFrame") then
				room:set("none")
				return
			end
			local layout = holder:FindFirstChildWhichIsA("UIListLayout")
			if layout == nil then
				table.insert(connections, holder.ChildAdded:Connect(attach))
				room:set("none")
				return
			end
			local function update()
				local axis: FillAxis = if layout.FillDirection == E.FillDirection.Horizontal then "x" else "y"
				local hug = holder.AutomaticSize
				local free = hug == E.AutomaticSize.XY
					or (axis == "x" and hug == E.AutomaticSize.X)
					or (axis == "y" and hug == E.AutomaticSize.Y)
				room:set(if free then "none" else axis)
			end
			table.insert(connections, layout:GetPropertyChangedSignal("FillDirection"):Connect(update))
			table.insert(connections, holder:GetPropertyChangedSignal("AutomaticSize"):Connect(update))
			update()
		end
		runtime.connect(node, "AncestryChanged", attach)
		Compose.cleanup(release)
		attach()
	end
	local function looseRoom(node: Frame, free: ComposeTypes.Value<boolean>, span: ComposeTypes.Value<Vector2>)
		local connections, release = heldConnections()
		local function settle(loose: boolean, extent: Vector2)
			if free:peek() ~= loose then
				free:set(loose)
			end
			if span:peek() ~= extent then
				span:set(extent)
			end
		end
		local function hugs(holder: GuiObject): boolean
			local hug = holder.AutomaticSize
			return not holder:IsA("ScrollingFrame") and (hug == E.AutomaticSize.X or hug == E.AutomaticSize.XY)
		end
		local attach: () -> ()
		local function stretched(holder: GuiObject): boolean
			local upper = holder.Parent
			local layout = if upper then upper:FindFirstChildWhichIsA("UIListLayout") else nil
			if layout == nil then
				return false
			end
			for _, property in { "FillDirection", "HorizontalFlex", "ItemLineAlignment" } do
				table.insert(connections, layout:GetPropertyChangedSignal(property):Connect(attach))
			end
			if layout.FillDirection == E.FillDirection.Horizontal then
				return holder:FindFirstChildWhichIsA("UIFlexItem") ~= nil
			end
			return layout.HorizontalFlex ~= E.UIFlexAlignment.None
				or layout.ItemLineAlignment == E.ItemLineAlignment.Stretch
		end
		attach = function()
			release()
			if node.Size.X.Scale <= 0 then
				settle(false, V2.zero)
				return
			end
			local at: GuiObject = node
			while true do
				local holder = at.Parent
				if holder == nil or not holder:IsA("GuiObject") then
					settle(false, V2.zero)
					return
				end
				table.insert(connections, holder:GetPropertyChangedSignal("AutomaticSize"):Connect(attach))
				if not hugs(holder) then
					settle(false, V2.zero)
					return
				end
				if not stretched(holder) then
					break
				end
				at = holder
			end
			local inset = 0
			local holder = node.Parent
			local cursor: Instance? = if holder then holder.Parent else nil
			local bound: (GuiObject | LayerCollector)? = nil
			while cursor ~= nil do
				if cursor:IsA("LayerCollector") then
					bound = cursor
					break
				elseif not cursor:IsA("GuiObject") then
					break
				end
				local pad = cursor:FindFirstChildWhichIsA("UIPadding")
				if pad then
					inset += pad.PaddingLeft.Offset + pad.PaddingRight.Offset
				end
				if not hugs(cursor) then
					bound = cursor
					break
				end
				cursor = cursor.Parent
			end
			local edge = bound
			if edge == nil or holder == nil or not holder:IsA("GuiObject") then
				settle(true, V2.new(math.huge, inset))
				return
			end
			local function measure()
				local own = node.AbsoluteSize.X
				local rim = if own > 0 then math.max(0, holder.AbsoluteSize.X - own) else 0
				settle(true, V2.new(edge.AbsoluteSize.X - rim, inset))
			end
			for _, part in { edge, holder, node } do
				table.insert(connections, part:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure))
			end
			measure()
		end
		runtime.connect(node, "AncestryChanged", attach)
		Compose.cleanup(release)
		attach()
	end
	local function spill(frame: Frame, list: UIListLayout)
		frame:AddTag("facet-row-spills")
		local outer, content = ctx.observe.AbsoluteSize(frame), ctx.observe.AbsoluteContentSize(list)
		local fillers: { ComposeTypes.ReadOnlyValue<Vector2> } = {}
		local holds: { [GuiObject]: (number, boolean) -> boolean } = {}
		local fills = false
		local free, span = Compose.cell(false), Compose.cell(V2.zero)
		local lines: { [Instance]: ComposeTypes.ReadOnlyValue<Vector2> } = {}
		local measured = Compose.bindOwner(
			function(label: TextLabel | TextButton | TextBox): ComposeTypes.ReadOnlyValue<Vector2>
				return textMeasure.natural(ctx, label)
			end
		)
		for _, child in frame:GetChildren() do
			if child:IsA("GuiObject") and child:FindFirstChildWhichIsA("UIFlexItem") then
				fills = true
				holds[child] = kit.hold(child)
				local inner = child:FindFirstChildWhichIsA("UIListLayout")
				if inner then
					table.insert(fillers, ctx.observe.AbsoluteContentSize(inner))
				end
			end
		end
		if fills then
			looseRoom(frame, free, span)
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local width, used = use(outer).X, use(content).X
			for _, inner in fillers do
				use(inner)
			end
			local loose, bound = use(free), use(span)
			if width <= 0 and not loose then
				return
			end
			local scale = unitScale(frame)
			local pad = frame:FindFirstChildWhichIsA("UIPadding")
			local sides = if pad
				then (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * scale
					+ (pad.PaddingLeft.Scale + pad.PaddingRight.Scale) * width
				else 0
			local spills: boolean
			if fills then
				local room = if loose
					then math.max(0, (bound.X - sides) / scale - bound.Y)
					else math.max(0, (width - sides) / scale)
				local need, count = 0, 0
				local owns: { [GuiObject]: number } = {}
				local wants: { [GuiObject]: number } = {}
				local function line(label: TextLabel | TextButton | TextBox): number
					local known = lines[label]
					if known == nil then
						known = measured(label)
						lines[label] = known
					end
					local natural = use(known).X
					return if natural < math.huge then natural else 0
				end
				for _, child in frame:GetChildren() do
					if child:IsA("GuiObject") and child.Visible then
						local own = child.AbsoluteSize.X / scale
						if holds[child] then
							own = kit.rigid(child, scale)
							owns[child] = own
							if loose then
								wants[child] = math.max(own, kit.natural(child, scale, line))
							end
						end
						need += own
						count += 1
					end
				end
				need += list.Padding.Offset * math.max(count - 1, 0)
				if loose then
					spills = need > room + 0.5
					local spare, extra = math.max(0, room - need), 0
					for child, want in wants do
						extra += want - (owns[child] or 0)
					end
					local share = if extra > 0 then math.min(1, spare / extra) else 0
					for child, hold in holds do
						local own = owns[child] or 0
						hold(math.min(own + ((wants[child] or own) - own) * share, room), true)
					end
				else
					spills = need * scale + sides > width + 0.5
					for child, hold in holds do
						hold(if spills then math.min(owns[child] or 0, room) else 0, spills)
					end
				end
			else
				spills = (list.Wraps or used + sides > width + 0.5)
					and kit.intrinsic(frame, true, scale) * scale > width + 0.5
			end
			if list.Wraps ~= spills then
				list.Wraps = spills
			end
		end)
	end
	return {
		unitScale = unitScale,
		withoutAxis = withoutAxis,
		heldConnections = heldConnections,
		fillRoom = fillRoom,
		spill = spill,
	}
end
