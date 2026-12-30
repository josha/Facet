--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Kits = require("./layout_kit_types")
local gameplayHold = require("./gameplay_hold")
local multiTouch = require("./multi_touch")

local STICK_REACH = 1.5

type Scope = (Shared.ComposeModule, ComposeTypes.Owner) -> (body: (() -> ())?) -> ()

return function(ctx: Shared.Context, scope: Scope)
	local read, config, Compose, runtime = ctx.read, ctx.config, ctx.Compose, ctx.runtime
	return function(
		frame: GuiObject,
		clearance: ComposeTypes.Value<number>,
		areas: ComposeTypes.Value<{ Kits.TouchArea }>?
	)
		local input = config.userInputService
		local before: { [string]: boolean } = {}
		if input == nil then
			return
		end
		local owner = assert(Compose.currentOwner())
		local rescope = scope(Compose, owner)
		local function locate(excluded: Instance?)
			if Compose.owner.isDisposed(owner) then
				return
			end
			rescope()
			clearance:set(0)
			if areas then
				areas:set({})
			end
			local player = frame:FindFirstAncestorWhichIsA("PlayerGui")
			if player == nil or frame:FindFirstAncestorWhichIsA("ScreenGui") == nil then
				return
			end
			rescope(function()
				runtime.connect(player, "DescendantAdded", function(node: Instance)
					if node.Name == "TouchGui" or node:FindFirstAncestor("TouchGui") then
						locate()
					end
				end)
				runtime.connect(player, "DescendantRemoving", function(node: Instance)
					if node.Name == "TouchGui" or node:FindFirstAncestor("TouchGui") then
						locate(node)
					end
				end)
				local candidate = player:FindFirstChild("TouchGui")
				local touchGui = if candidate
						and candidate ~= excluded
						and candidate:IsA("ScreenGui")
					then candidate
					else nil
				if touchGui == nil and config.touchReservations == nil then
					return
				end
				local controls: { GuiObject } = {}
				local stickArt: { [GuiObject]: { GuiObject } } = {}
				local resting: { [GuiObject]: { size: Vector2, tallest: number, top: number } } = {}
				local columns: { [GuiObject]: { size: Vector2, left: number, right: number } } = {}
				for _, node in if touchGui then touchGui:GetDescendants() else {} do
					if excluded and (node == excluded or node:IsDescendantOf(excluded)) then
						continue
					end
					local region = node:FindFirstAncestor("DynamicThumbstickFrame")
					if region and region:IsA("GuiObject") then
						if node:IsA("GuiObject") and not node:IsA("GuiButton") then
							local art = stickArt[region] or {}
							stickArt[region] = art
							table.insert(art, node)
						end
						continue
					end
					if
						node:IsA("GuiObject")
						and (
							node:IsA("GuiButton")
							or (
								node.Name == "ThumbstickFrame"
								or node.Name == "DynamicThumbstickFrame"
								or node.Name == "ThumbpadFrame"
							)
						)
					then
						table.insert(controls, node)
					end
				end
				local touch = ctx.observe.TouchEnabled(input)
				local fingers = multiTouch.track(ctx)
				local free, lifted = fingers.free, fingers.lifted
				local enabled = if touchGui then ctx.observe.Enabled(touchGui) else nil
				local controlsEnabled = if config.guiService
					then runtime.observe(config.guiService, "TouchControlsEnabled")
					else nil
				local position, size = ctx.observe.AbsolutePosition(frame), ctx.observe.AbsoluteSize(frame)
				local unit = ctx.layoutUnit(frame)
				local holding = gameplayHold.held(ctx)
				Compose.watch(function(use: ComposeTypes.Use)
					local held = use(holding)
					local active = use(touch)
					local nativeActive = active
						and enabled ~= nil
						and (use(enabled) or held)
						and (controlsEnabled == nil or use(controlsEnabled) ~= false or held)
					local at, box, scale = use(position), use(size), use(unit)
					local bottom = 0
					local found: { Kits.TouchArea } = {}
					local function reserve(
						start: Vector2,
						bounds: Vector2,
						shown: boolean,
						from: number?,
						near: number?,
						far: number?
					)
						local top = from or start.Y
						local left = math.max(start.X, near or start.X)
						local right = math.min(start.X + bounds.X, far or start.X + bounds.X)
						if
							active
							and shown
							and bounds.X > 0
							and start.Y + bounds.Y > top
							and start.X < at.X + box.X
							and start.X + bounds.X > at.X
							and top < at.Y + box.Y
							and start.Y + bounds.Y > at.Y
						then
							local reach = math.min(box.Y, at.Y + box.Y - top) / scale
							bottom = math.max(bottom, reach)
							table.insert(found, {
								left = (math.max(left, at.X) - at.X) / scale,
								right = (math.min(right, at.X + box.X) - at.X) / scale,
								reach = reach,
							})
						end
					end
					for _, control in controls do
						local start = use(ctx.observe.AbsolutePosition(control))
						local bounds = use(ctx.observe.AbsoluteSize(control))
						local visible = true
						local node: Instance? = control
						while node and node ~= touchGui do
							if node:IsA("GuiObject") and not use(ctx.observe.Visible(node)) then
								visible = false
							end
							node = node.Parent
						end
						local shown = visible
						local key = control:GetFullName()
						if held then
							local kept = before[key]
							shown = if kept == nil then true else kept
						else
							before[key] = visible
						end
						local idle = use(free)
						local settled = idle and use(lifted)
						local tallestNow, topNow, leftNow, rightNow = 0, math.huge, start.X, start.X + bounds.X
						for _, image in stickArt[control] or {} do
							local drawn = use(ctx.observe.AbsoluteSize(image))
							local visible = use(ctx.observe.Visible(image)) or held
							if visible and drawn.Y < bounds.Y / 2 and drawn.Y >= tallestNow then
								local spot = ctx.observe.AbsolutePosition(image)
								local placed = if settled then use(spot) else spot:peek()
								tallestNow = drawn.Y
								topNow = placed.Y
								leftNow, rightNow = placed.X, placed.X + drawn.X
							end
						end
						local sample = resting[control]
						if sample == nil or sample.size ~= bounds or tallestNow > sample.tallest then
							sample = { size = bounds, tallest = tallestNow, top = topNow }
							resting[control] = sample
						end
						local column = columns[control]
						if column and column.size ~= bounds then
							column = nil
						end
						if idle and tallestNow > 0 and (settled or column == nil) then
							column = { size = bounds, left = leftNow, right = rightNow }
							columns[control] = column
						end
						local tallest = sample.tallest
						local from: number? = nil
						if tallest > 0 then
							local rest = start.Y + bounds.Y
							local host = control.Parent
							if host and host:IsA("GuiObject") then
								local hostEnd = use(ctx.observe.AbsolutePosition(host)).Y
									+ use(ctx.observe.AbsoluteSize(host)).Y
								rest = math.min(rest, hostEnd)
							end
							from = math.max(start.Y, math.min(sample.top, rest - tallest * STICK_REACH))
						end
						local travel = tallest * (STICK_REACH - 1)
						local near = if column and tallest > 0 then column.left - travel else nil
						local far = if column and tallest > 0 then column.right + travel else nil
						reserve(start, bounds, shown and nativeActive, from, near, far)
					end
					for _, declaration in read(config.touchReservations, use) or {} do
						local area = read<<(Rect | GuiObject)?>>(declaration, use)
						if typeof(area) == "Rect" then
							reserve(area.Min, area.Max - area.Min, true)
						elseif area then
							local start = use(ctx.observe.AbsolutePosition(area))
							local bounds = use(ctx.observe.AbsoluteSize(area))
							local shown, screen = true, false
							local node: Instance? = area
							while node and node ~= player do
								if node:IsA("GuiObject") and not use(ctx.observe.Visible(node)) then
									shown = false
								elseif node:IsA("ScreenGui") then
									screen = true
									shown = use(ctx.observe.Enabled(node)) and shown
								end
								node = use(ctx.observe.Parent(node))
							end
							reserve(start, bounds, shown and screen and node == player)
						end
					end
					clearance:set(bottom)
					if areas then
						areas:set(found)
					end
				end)
			end)
		end
		runtime.connect(frame, "AncestryChanged", function()
			locate()
		end)
		locate()
	end
end
