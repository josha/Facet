--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local OverlayProps = require("./overlay_props")

local NAV_KEYS = {
	"onBack",
	"backLabel",
	"title",
	"titleSize",
	"leading",
	"center",
	"trailing",
	"gap",
	"padding",
	"surface",
}

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces
): (OverlayProps.NavBarSpec) -> Frame
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local E, D2, UD = ctx.types.Enum, ctx.types.UDim2, ctx.types.UDim

	local function space(value: (number | string)?, fallback: string, use: ComposeTypes.Use?): number
		if type(value) == "number" then
			return value
		end
		return ctx.metric("space." .. (value or fallback), use)
	end
	local function checkSlot(where: string, key: string, slot: unknown)
		if slot ~= nil and not parts.instance(slot) then
			error(`Facet {where}: {key} must be a GuiObject`, 0)
		end
	end

	return function(spec: OverlayProps.NavBarSpec): Frame
		local where = "UI.NavBar"
		local onBack = spec.onBack
		if onBack ~= nil and type(onBack) ~= "function" and not Compose.isValue(onBack) then
			error(`Facet {where}: onBack must be a function or a writable boolean cell`, 0)
		end
		local trailingContent = if type(spec.trailing) == "function" then spec.trailing() else spec.trailing
		if trailingContent ~= nil and (not parts.instance(trailingContent) or not trailingContent:IsA("GuiObject")) then
			error(`Facet {where}: trailing is one GuiObject or a factory that returns one; put a cluster in a frame`, 0)
		end
		if spec.trailing ~= nil and trailingContent == nil then
			error(`Facet {where}: trailing factory must return one GuiObject`, 0)
		end
		checkSlot(where, "leading", spec.leading)
		checkSlot(where, "center", spec.center)
		if spec.title ~= nil and not parts.bound(ctx, spec.title, "string") then
			error(`Facet {where}: title must be a string or a bound string`, 0)
		end
		local plate = ({ surface = "facet-surface", panel = "facet-panel", pane = "facet-pane" })[spec.surface or ""]
		if spec.surface ~= nil and plate == nil then
			error(`Facet {where}: surface must be surface, panel or pane`, 0)
		end
		local gap = function(use: ComposeTypes.Use?): number
			return space(spec.gap, "s", use)
		end
		local primary: { Types.Child } = {}
		if onBack then
			local shown: Types.ValueBoolean = true
			local activate: () -> ()
			if type(onBack) == "function" then
				activate = onBack
			else
				local presented = onBack
				if type(presented.set) ~= "function" then
					error(`Facet {where}: onBack must be a function or a writable boolean cell`, 0)
				end
				shown = presented
				activate = function()
					presented:set(false)
				end
			end
			table.insert(primary, parts.back(ctx, UI, spec.backLabel, activate, { Visible = shown }))
			table.insert(
				primary,
				Host.Frame "BackGap" {
					BackgroundTransparency = 1,
					Visible = shown,
					Size = function(use: ComposeTypes.Use)
						return D2.fromOffset(ctx.metric("space.s", use), 0)
					end,
				}
			)
		end
		if spec.leading then
			table.insert(primary, ctx.row({ spec.leading }, { Name = "Leading" }))
		end
		local center: Instance? = spec.center
		local titleMeasure: TextLabel? = nil
		if center == nil and spec.title ~= nil then
			local title = spec.title
			local titleRole: Types.TextRole = spec.titleSize or "title"
			local label = ctx.text({
				Name = "Title",
				Text = parts.words(ctx, title),
				TextWrapped = false,
				TextTruncate = E.TextTruncate.AtEnd,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
			})
			ctx.textRole(label, titleRole)
			center = label
			local measure = ctx.text({
				Name = "TitleMeasure",
				Text = parts.words(ctx, title),
				Visible = false,
				TextWrapped = false,
				Size = D2.fromOffset(0, 0),
				AutomaticSize = E.AutomaticSize.XY,
			})
			ctx.textRole(measure, titleRole)
			titleMeasure = measure
		end
		local centerProps: Types.FrameProps = {
			Name = "Center",
			BackgroundTransparency = 1,
			Size = D2.new(0, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
		}
		centerProps[#centerProps + 1] = Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill }
		centerProps[#centerProps + 1] = Host.UIListLayout {
			FillDirection = E.FillDirection.Horizontal,
			VerticalAlignment = E.VerticalAlignment.Center,
			SortOrder = E.SortOrder.LayoutOrder,
		}
		if center then
			centerProps[#centerProps + 1] = center
		end
		if titleMeasure then
			centerProps[#centerProps + 1] = titleMeasure
		end
		local centerFrame = Host.Frame(centerProps)
		table.insert(primary, centerFrame)
		local primaryFrame = ctx.row(primary, {
			Name = "Primary",
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
		})
		local stacked = Compose.cell(false)
		local rootChildren: { Types.Child } = { primaryFrame }
		local trailingFrame: ScrollingFrame? = nil
		if trailingContent then
			local trailing = Host.ScrollingFrame "Trailing" {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = D2.fromOffset(0, 0),
				AutomaticSize = E.AutomaticSize.XY,
				AutomaticCanvasSize = E.AutomaticSize.X,
				CanvasSize = D2.fromOffset(0, 0),
				CanvasPosition = ctx.types.Vector2.zero,
				ScrollingDirection = E.ScrollingDirection.X,
				ScrollBarThickness = 0,
				ClipsDescendants = true,
				Host.UIListLayout {
					FillDirection = E.FillDirection.Horizontal,
					HorizontalAlignment = E.HorizontalAlignment.Left,
					SortOrder = E.SortOrder.LayoutOrder,
				},
				trailingContent,
			}
			trailingFrame = trailing
			table.insert(rootChildren, trailing)
		end
		local root = ctx.row(
			rootChildren,
			ctx.props(spec, NAV_KEYS, {
				Name = "NavBar",
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
			})
		)
		if plate then
			root:AddTag(plate)
		end
		root:SetAttribute("FacetNavBar", true)
		local list = root:FindFirstChildWhichIsA("UIListLayout")
		if list then
			runtime.decorate(list, {
				FillDirection = function(use: ComposeTypes.Use)
					return if use(stacked) then E.FillDirection.Vertical else E.FillDirection.Horizontal
				end,
				HorizontalAlignment = E.HorizontalAlignment.Right,
				VerticalAlignment = E.VerticalAlignment.Center,
				Padding = function(use: ComposeTypes.Use)
					return UD.new(0, gap(use))
				end,
			})
		end
		local rows: { GuiObject } = { primaryFrame }
		if trailingFrame then
			table.insert(rows, trailingFrame)
		end
		for _, frame in rows do
			local layout = frame:FindFirstChildWhichIsA("UIListLayout")
			if layout then
				runtime.decorate(layout, {
					VerticalAlignment = E.VerticalAlignment.Center,
					Padding = function(use: ComposeTypes.Use)
						return UD.new(0, gap(use))
					end,
				})
			end
		end
		local primaryFlex = Host.UIFlexItem {
			FlexMode = function(use: ComposeTypes.Use)
				return if use(stacked) then E.UIFlexMode.None else E.UIFlexMode.Fill
			end,
		}
		surfaces.attach(primaryFrame, { primaryFlex })
		runtime.decorate(primaryFrame, {
			Size = function(use: ComposeTypes.Use)
				return if use(stacked) then D2.new(1, 0, 0, 0) else D2.new(0, 0, 0, 0)
			end,
		})
		if spec.padding ~= nil then
			surfaces.attach(root, { ctx.padding(space(spec.padding, "s"), space(spec.padding, "s")) })
		end
		if trailingFrame then
			local unit = ctx.layoutUnit(trailingFrame)
			local available = ctx.layoutSize(root, unit)
			local trailingLayout = assert(trailingFrame:FindFirstChildWhichIsA("UIListLayout"))
			local content = ctx.observe.AbsoluteContentSize(trailingLayout)
			local thickness = ctx.observeStyled.ScrollBarThickness(trailingFrame)
			local function offered(use: ComposeTypes.Use): number
				local width = use(available).X
				return if width > 0
					then math.max(0, width - (if spec.padding ~= nil then 2 * space(spec.padding, "s", use) else 0))
					else math.huge
			end
			runtime.decorate(trailingFrame, {
				AutomaticSize = E.AutomaticSize.None,
				Size = function(use: ComposeTypes.Use): UDim2
					local size = use(content) / use(unit)
					return D2.fromOffset(size.X, size.Y + (if size.X > offered(use) then use(thickness) else 0))
				end,
			})
			runtime.mount(function()
				return Host.UISizeConstraint "ViewportBounds" {
					MaxSize = function(use: ComposeTypes.Use): Vector2
						return ctx.types.Vector2.new(offered(use), math.huge)
					end,
				}
			end, trailingFrame)
			local box = ctx.observe.AbsoluteSize(root)
			local sides = ctx.observe.AbsoluteSize(trailingFrame)
			local before: { { size: ComposeTypes.ReadOnlyValue<Vector2>, shown: ComposeTypes.ReadOnlyValue<boolean> } } =
				{}
			for _, child in primaryFrame:GetChildren() do
				if child:IsA("GuiObject") and child ~= centerFrame then
					table.insert(before, { size = ctx.observe.AbsoluteSize(child), shown = ctx.observe.Visible(child) })
				end
			end
			local natural = if titleMeasure then ctx.observe.TextBounds(titleMeasure) else nil
			local decided = false
			Compose.watch(function(use: ComposeTypes.Use)
				local scale = use(unit)
				local width = use(box).X / scale
				if width <= 0 or use(sides).X <= 0 then
					return
				end
				local at: Instance? = root
				while decided and at do
					local zoom: unknown = at:GetAttribute("FacetTransitionZoom")
					if type(zoom) == "number" and zoom ~= 1 then
						return
					end
					at = at.Parent
				end
				decided = true
				local fixed = 0
				for _, part in before do
					if use(part.shown) then
						fixed += use(part.size).X / scale + gap(use)
					end
				end
				local room = width - fixed - use(sides).X / scale - gap(use)
				local wanted = if natural then use(natural).X / scale else ctx.metric("controls.popup.panelWidth", use)
				local floor = math.min(wanted, width - fixed)
				local next = room < floor
				if next ~= stacked:peek() then
					stacked:set(next)
				end
			end)
		end
		return root
	end
end
