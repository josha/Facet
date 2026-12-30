--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local NavigationProps = require("./navigation_props")
local tabMetrics = require("./nav_tab_metrics")

local CORNER_OVERLAP = 0.25

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	spec: NavigationProps.TabViewSpec,
	metrics: tabMetrics.TabMetrics,
	tab: Nav.Tab,
	current: ComposeTypes.ReadOnlyValue<Nav.Tab>,
	button: TextButton,
	icon: GuiObject?,
	sizeOf: (Types.Runtime, GuiObject) -> ComposeTypes.ReadOnlyValue<Vector2>
): ()
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local readText = read<<string?>>
	local E, D2, V2, D = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2, ctx.types.UDim
	local stacked, iconGap, badgeClearances = metrics.stacked, metrics.iconGap, metrics.badgeClearances
	local function badgeOf(use: ComposeTypes.Use): string?
		local badge = read(use(current).badge, use)
		return if badge == nil or badge == "" then nil else tostring(badge)
	end
	if icon then
		local corner =
			UI.badged(Host.Frame { Name = "Anchor", BackgroundTransparency = 1, Size = D2.fromScale(1, 1) }, badgeOf)
		local sealSize = Compose.cell(V2.zero)
		local iconBox, iconSize = ctx.observe.AbsoluteSize(icon), ctx.observe.Size(icon)
		local function reach(use: ComposeTypes.Use): (number, number, number)
			local seal, box = use(sealSize), use(iconBox).X
			local side = use(iconSize).X.Offset
			local ratio = if side > 0 and box > 0 then side / box else 1
			local lift = side * CORNER_OVERLAP
			return math.round(math.max(0, seal.X * ratio / 2 - lift)),
				math.round(math.max(0, seal.Y * ratio / 2 - lift)),
				ratio
		end
		runtime.decorate(corner, {
			Size = function(use: ComposeTypes.Use): UDim2
				local across, up = reach(use)
				return D2.new(1, across, 1, up)
			end,
			Position = function(use: ComposeTypes.Use): UDim2
				local across, up = reach(use)
				local anchor = readText(use(current).badgeAnchor, use) or "topTrailing"
				assert(
					table.find({ "topLeading", "topTrailing", "bottomLeading", "bottomTrailing" }, anchor),
					"Invalid TabView tab.badgeAnchor"
				)
				return D2.fromOffset(
					if string.find(anchor, "Leading") then -across else 0,
					if string.find(anchor, "bottom") then 0 else -up
				)
			end,
			AutomaticSize = E.AutomaticSize.None,
		})
		runtime.mount(function()
			return corner
		end, icon)
		local seal = corner:FindFirstChild("Seal")
		local holder = if seal then seal:FindFirstChild("Corner") else nil
		if holder then
			runtime.decorate(holder, {
				Position = function(use: ComposeTypes.Use): UDim2
					local anchor = readText(use(current).badgeAnchor, use) or "topTrailing"
					return D2.fromScale(
						if string.find(anchor, "Leading") then 0 else 1,
						if string.find(anchor, "bottom") then 1 else 0
					)
				end,
			})
			local children = Compose.cell(0)
			local function track()
				children:set(children:peek() + 1)
			end
			Compose.watch(function(use: ComposeTypes.Use)
				use(children)
				local seal = holder:FindFirstChildWhichIsA("GuiObject")
				if seal == nil then
					sealSize:set(V2.zero)
					return
				end
				local size = sizeOf(runtime, seal)
				Compose.watch(function(use: ComposeTypes.Use)
					sealSize:set(use(size))
				end)
			end)
			local added, removed = holder.ChildAdded:Connect(track), holder.ChildRemoved:Connect(track)
			Compose.cleanup(function()
				added:Disconnect()
				removed:Disconnect()
			end)
		end
		local flow = icon.Parent and icon.Parent:FindFirstChildWhichIsA("UIListLayout")
		Compose.watch(function(use: ComposeTypes.Use)
			local anchor = readText(use(current).badgeAnchor, use) or "topTrailing"
			local _, up, ratio = reach(use)
			local clearance = if string.find(anchor, "bottom")
				then up + use(sealSize).Y * ratio / 2 + ctx.metric("space.xs", use)
				else 0
			local values = badgeClearances:peek()
			if values[tab.id] ~= clearance then
				local nextValues = table.clone(values)
				nextValues[tab.id] = clearance
				badgeClearances:set(nextValues)
			end
		end)
		Compose.cleanup(function()
			local values = table.clone(badgeClearances:peek())
			values[tab.id] = nil
			badgeClearances:set(values)
		end)
		if flow then
			local gap = flow.Padding.Offset
			runtime.decorate(flow, {
				Padding = function(use: ComposeTypes.Use): UDim
					if stacked(use) then
						return D.new(0, iconGap(use))
					end
					local width = use(sealSize).X
					if width <= 0 or read(spec.iconOnly, use) then
						return D.new(0, gap)
					end
					local across, _, ratio = reach(use)
					local overhang = math.ceil(across + width * ratio / 2)
					return D.new(0, math.max(gap, overhang + ctx.metric("space.xs", use)))
				end,
			})
		end
	end
	local row = button:FindFirstChild("Content")
	if not icon and row then
		runtime.mountFragment(function()
			return {
				Compose.show(function(use: ComposeTypes.Use): boolean
					return badgeOf(use) ~= nil
				end, function()
					return UI.Badge {
						Name = "Count",
						LayoutOrder = 900,
						label = function(use: ComposeTypes.Use): string
							return badgeOf(use) or ""
						end,
					}
				end),
			}
		end, row)
	end
end
