--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Kits = require("./layout_kit_types")
local extentMatch = require("./extent_match")
local sizeFloor = require("./size_floor")

local function wrapScale(stack: Frame): number
	local scale = 1
	local at: Instance? = stack
	while at and not at:IsA("LayerCollector") do
		if at:IsA("GuiObject") then
			local transform = at:FindFirstChildWhichIsA("UIScale")
			if transform then
				scale *= transform.Scale
			end
		end
		at = at.Parent
	end
	return if scale > 0 then scale else 1
end

return function(ctx: Shared.Context, kit: Kits.Kit)
	local read = ctx.read
	local Host, types, config, Compose, runtime = ctx.Host, ctx.types, ctx.config, ctx.Compose, ctx.runtime
	local Enum = types.Enum
	local PLATES = { "facet-panel", "facet-surface", "facet-pane" }
	local function plated(node: Instance): boolean
		for _, tag in PLATES do
			if node:HasTag(tag) then
				return true
			end
		end
		return false
	end
	function kit.liftTarget(node: GuiObject): GuiObject
		local at = node
		while at:IsA("Frame") and not plated(at) and at:FindFirstChildWhichIsA("UIGridStyleLayout") do
			local only: GuiObject? = nil
			local count = 0
			for _, child in at:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					count += 1
					only = child
				end
			end
			if count ~= 1 or only == nil then
				break
			end
			at = assert(only)
		end
		return at
	end
	local mounted: { [GuiObject]: boolean } = setmetatable({}, { __mode = "ks" })
	local FLOORS: { [string]: boolean } = { Lift = true, TargetFloor = true }
	local function floorOf(target: GuiObject, owner: ComposeTypes.Owner): sizeFloor.Floor?
		for _, child in target:GetChildren() do
			if child:IsA("UISizeConstraint") and not FLOORS[child.Name] then
				return nil
			end
		end
		local floor = sizeFloor.of(target, Compose.cell)
		if not mounted[target] and target:FindFirstChild("TargetFloor") == nil then
			mounted[target] = true
			Compose.withOwner(owner, function()
				runtime.mount(function()
					return Host.UISizeConstraint "Lift" {
						MinSize = function(use: ComposeTypes.Use): Vector2
							return types.Vector2.new(use(floor.x), use(floor.y))
						end,
					}
				end, target)
			end)
		end
		return floor
	end
	local function lifted(node: GuiObject, horizontal: boolean): boolean
		local floor = sizeFloor.peek(node)
		return floor ~= nil and (if horizontal then floor.x:peek() else floor.y:peek()) > 0
	end
	local RIGID_PARTS = 128
	local LOOSE_MEASURE = 320
	type Lettered = TextLabel | TextButton | TextBox
	local function rigid(node: GuiObject, scale: number, budget: { number }, line: ((Lettered) -> number)?): number
		if node:HasTag("facet-fixed-width") then
			return node.Size.X.Offset
		end
		local pad = node:FindFirstChildWhichIsA("UIPadding")
		local sides = if pad then pad.PaddingLeft.Offset + pad.PaddingRight.Offset else 0
		if (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) and node.Text ~= "" then
			local cut = node.TextScaled or node.TextTruncate ~= Enum.TextTruncate.None
			if not cut and not node.TextWrapped then
				return node.TextBounds.X / scale + sides
			end
			local natural = if line and not cut then line(node) else 0
			return if natural > 0 then math.min(math.ceil(natural) + 1, LOOSE_MEASURE) + sides else sides
		end
		if node:IsA("ScrollingFrame") and node.ScrollingDirection ~= Enum.ScrollingDirection.Y then
			return 0
		end
		local list = node:FindFirstChildWhichIsA("UIListLayout")
		local along = list ~= nil and list.FillDirection == Enum.FillDirection.Horizontal
		local folds = list ~= nil and along and (list.Wraps or node:HasTag("facet-row-spills"))
		local total, count = 0, 0
		for _, child in node:GetChildren() do
			if budget[1] <= 0 then
				break
			end
			if child:IsA("GuiObject") and child.Visible then
				budget[1] -= 1
				local extent = rigid(child, scale, budget, line)
				if along and not folds then
					total += extent
					count += 1
				else
					total = math.max(total, extent)
				end
			end
		end
		if list and along and not folds and count > 1 then
			total += list.Padding.Offset * (count - 1)
		end
		return total + sides
	end
	function kit.rigid(node: GuiObject, scale: number): number
		return rigid(node, scale, { RIGID_PARTS })
	end
	function kit.natural(node: GuiObject, scale: number, line: (Lettered) -> number): number
		return rigid(node, scale, { RIGID_PARTS }, line)
	end
	function kit.intrinsic(node: GuiObject, horizontal: boolean, scale: number): number
		local function pixels(value: Vector2): number
			return (if horizontal then value.X else value.Y) / scale
		end
		local pad = node:FindFirstChildWhichIsA("UIPadding")
		local sides = if pad == nil
			then 0
			elseif horizontal then pad.PaddingLeft.Offset + pad.PaddingRight.Offset
			else pad.PaddingTop.Offset + pad.PaddingBottom.Offset
		local text = 0
		if (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) and node.Text ~= "" then
			text = pixels(node.TextBounds)
		end
		local list = node:FindFirstChildWhichIsA("UIListLayout")
		local along = list ~= nil and ((list.FillDirection == Enum.FillDirection.Horizontal) == horizontal)
		local stretched = false
		if list and not along then
			local cross = if list.FillDirection == Enum.FillDirection.Vertical
				then list.HorizontalFlex
				else list.VerticalFlex
			stretched = cross ~= Enum.UIFlexAlignment.None or list.ItemLineAlignment == Enum.ItemLineAlignment.Stretch
		end
		local total, count = 0, 0
		for _, child in node:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				local size = child.Size
				local scaled = (if horizontal then size.X.Scale else size.Y.Scale) ~= 0
				local flexed = list ~= nil
					and (stretched or (along and child:FindFirstChildWhichIsA("UIFlexItem") ~= nil))
				local extent = if scaled
						or flexed
						or lifted(child, horizontal)
					then kit.intrinsic(child, horizontal, scale)
					else pixels(child.AbsoluteSize)
				if list and along then
					total += extent
					count += 1
				elseif list then
					total = math.max(total, extent)
				else
					local offset = if horizontal then child.Position.X.Offset else child.Position.Y.Offset
					total = math.max(total, extent + math.max(0, offset))
				end
			end
		end
		if list and along and count > 1 then
			total += list.Padding.Offset * (count - 1)
		end
		local own = if horizontal then node.Size.X.Offset else node.Size.Y.Offset
		return math.max(own, text + sides, total + sides)
	end
	function kit.hold(node: GuiObject): (number, boolean) -> boolean
		local owner = assert(Compose.currentOwner(), "Facet hold needs an owner")
		local held: sizeFloor.Floor? = nil
		Compose.cleanup(function()
			if held then
				held.x:set(0)
			end
		end)
		return function(value: number, squeezed: boolean): boolean
			if Compose.owner.isDisposed(owner) then
				return false
			end
			local floor = held
			if floor == nil then
				if not squeezed or value <= 0 then
					return false
				end
				floor = floorOf(node, owner)
				held = floor
			end
			if floor == nil then
				return false
			end
			if floor.x:peek() ~= value then
				floor.x:set(value)
			end
			return true
		end
	end
	function kit.lifter(source: GuiObject, axis: "x" | "y", placement: "self"?): (number) -> boolean
		local owner = assert(Compose.currentOwner(), "Facet lift needs an owner")
		local target: GuiObject? = nil
		local function apply(node: GuiObject, floor: sizeFloor.Floor, value: number)
			local size = if axis == "x" then floor.x else floor.y
			local changed = value ~= size:peek()
			size:set(value)
			if changed then
				local automatic = node.AutomaticSize
				node.AutomaticSize = Enum.AutomaticSize.None
				node.AutomaticSize = automatic
			end
		end
		local function aimed(value: number): GuiObject?
			if value <= 0 or Compose.owner.isDisposed(owner) then
				return nil
			end
			local aim = if placement == "self" then source else kit.liftTarget(source)
			local automatic = aim.AutomaticSize
			if
				automatic ~= Enum.AutomaticSize.XY
				and automatic ~= (if axis == "x" then Enum.AutomaticSize.X else Enum.AutomaticSize.Y)
			then
				return nil
			end
			return aim
		end
		local function release()
			local held = if target then sizeFloor.peek(target) else nil
			if held and target then
				apply(target, held, 0)
			end
			target = nil
		end
		Compose.cleanup(release)
		return function(value: number): boolean
			local aim = aimed(value)
			local floor = if aim then floorOf(aim, owner) else nil
			if aim ~= target or floor == nil then
				release()
			end
			if aim == nil or floor == nil then
				return false
			end
			target = aim
			apply(aim, floor, value)
			return true
		end
	end
	function kit.follow(source: GuiObject, axis: "x" | "y", value: (ComposeTypes.Use?) -> number): () -> boolean
		local owner = assert(Compose.currentOwner(), "Facet lift needs an owner")
		local lift = kit.lifter(source, axis)
		local applied = false
		local pending = false
		local function apply()
			pending = false
			if not Compose.owner.isDisposed(owner) then
				applied = lift(value())
			end
		end
		local function later()
			if pending then
				return
			end
			pending = true
			kit.nextFrame(apply)
		end
		Compose.watch(function(use: ComposeTypes.Use)
			applied = lift(value(use))
		end)
		runtime.connect(source, "DescendantAdded", later)
		runtime.connect(source, "DescendantRemoving", later)
		return function(): boolean
			return applied
		end
	end
	function kit.frameless(): boolean
		return config.services == nil or config.services.RunService == nil
	end
	function kit.nextFrame(callback: () -> ()): () -> ()
		local frames = config.services and config.services.RunService
		if frames == nil then
			callback()
			return function() end
		end
		local connection: RBXScriptConnection? = nil
		connection = frames.Heartbeat:Connect(function()
			if connection then
				connection:Disconnect()
			end
			callback()
		end)
		return function()
			if connection then
				connection:Disconnect()
			end
		end
	end
	function kit.match(frame: Frame, column: boolean, active: (ComposeTypes.Use?) -> boolean)
		local owner = assert(Compose.currentOwner(), "Facet stack matching needs an owner")
		local frames = config.services and config.services.RunService
		local axis: "x" | "y" = if column then "x" else "y"
		local floors: { [GuiObject]: (number) -> boolean } = setmetatable({}, { __mode = "k" })
		local unliftable: { [GuiObject]: boolean } = setmetatable({}, { __mode = "ks" })
		local unit = ctx.layoutUnit(frame, "MatchUnit")
		local function extent(node: GuiObject): number
			local scale = unit:peek()
			return (if column then node.AbsoluteSize.X else node.AbsoluteSize.Y) / (if scale > 0 then scale else 1)
		end
		local state = extentMatch.new()
		local SETTLE_FRAMES = 30
		local settling = 0
		local seen: { [unknown]: number } = {}
		local function check(): boolean
			if Compose.owner.isDisposed(owner) then
				return true
			end
			local members: { unknown } = {}
			local measured: { [unknown]: number } = {}
			local natural: { [unknown]: number } = {}
			local scale = unit:peek()
			local fresh = false
			for _, child in frame:GetChildren() do
				if child:IsA("GuiObject") and child.Visible and floors[child] and not unliftable[child] then
					table.insert(members, child)
					measured[child] = extent(child)
					local own = kit.intrinsic(child, column, if scale > 0 then scale else 1)
					natural[child] = own
					local before = seen[child]
					if before == nil or math.abs(before - own) >= 0.5 then
						fresh = true
					end
				end
			end
			local count = 0
			for key in seen do
				count += 1
				if natural[key] == nil then
					fresh = true
				end
			end
			if count ~= #members then
				fresh = true
			end
			table.clear(seen)
			for key, own in natural do
				seen[key] = own
			end
			local on = active()
			if fresh then
				settling = 0
			end
			if on and settling >= SETTLE_FRAMES then
				return true
			end
			settling += 1
			local mins: { [unknown]: number }, settled = {}, true
			if on then
				mins, settled = extentMatch.step(state, members, measured, natural, if frames then nil else 0)
			end
			for child, lift in floors do
				local member = child.Parent == frame and child.Visible and not unliftable[child]
				local value = if member then mins[child] or 0 else 0
				if not lift(value) and value > 0 then
					unliftable[child] = true
					extentMatch.forget(state, child)
					settling = 0
				elseif value <= 0 and (not member or not on) then
					extentMatch.forget(state, child)
				end
			end
			return settled
		end
		local pending = false
		local function schedule()
			if pending or Compose.owner.isDisposed(owner) then
				return
			end
			if frames == nil then
				check()
				return
			end
			pending = true
			kit.nextFrame(function()
				pending = false
				if not check() then
					schedule()
				end
			end)
		end
		local function changed()
			schedule()
		end
		local watched: { [Instance]: { RBXScriptConnection } } = {}
		local function forget(child: Instance)
			local connections = watched[child]
			if connections then
				for _, connection in connections do
					connection:Disconnect()
				end
			end
			watched[child] = nil
			local lift = if child:IsA("GuiObject") then floors[child] else nil
			if lift then
				lift(0)
			end
			if child:IsA("GuiObject") then
				unliftable[child] = nil
			end
			extentMatch.forget(state, child)
			schedule()
		end
		local function watch(child: Instance)
			if watched[child] or not child:IsA("GuiObject") then
				return
			end
			local node = child
			if floors[node] == nil then
				floors[node] = Compose.withOwner(owner, function(): (number) -> boolean
					return kit.lifter(node, axis)
				end)
			end
			watched[child] = {
				node:GetPropertyChangedSignal("AbsoluteSize"):Connect(changed),
				node:GetPropertyChangedSignal("Visible"):Connect(changed),
				node.DescendantAdded:Connect(changed),
				node.DescendantRemoving:Connect(changed),
			}
			schedule()
		end
		for _, child in frame:GetChildren() do
			watch(child)
		end
		runtime.connect(frame, "ChildAdded", watch)
		runtime.connect(frame, "ChildRemoved", forget)
		Compose.watch(function(use: ComposeTypes.Use)
			active(use)
			schedule()
		end)
		Compose.cleanup(function()
			for _, connections in watched do
				for _, connection in connections do
					connection:Disconnect()
				end
			end
			table.clear(watched)
		end)
	end
	return function(
		built: Frame,
		list: UIListLayout,
		flow: Shared.Flow,
		vertical: Shared.Input<boolean>,
		room: ComposeTypes.Value<Kits.Room>?
	)
		local content = ctx.observe.AbsoluteContentSize(list)
		local liftX, liftY = kit.lifter(built, "x", "self"), kit.lifter(built, "y", "self")
		Compose.watch(function(use: ComposeTypes.Use)
			local size, scale = use(content), wrapScale(built)
			local inset = if room then use(room) else { top = 0, right = 0, bottom = 0, left = 0 }
			local wraps, vertical = read(flow.wrap, use) == true, read(vertical, use)
			liftX(if wraps and vertical then size.X / scale + inset.left + inset.right else 0)
			liftY(if wraps and not vertical then size.Y / scale + inset.top + inset.bottom else 0)
		end)
	end
end
