--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Engine = require("./engine_types")
local Theme = require("./theme_types")
local layoutKit = require("./layout_kit")
local scrollLock = require("./scroll_lock")
local initialScroll = require("./scroll_initial")
local scrollAnchor = require("./scroll_anchor")
local ControlTypes = require("./control_types")
local LayoutProps = require("./layout_props")
local themeSupport = require("./theme_support")

local SCROLL_KEYS = table.freeze({ "axis", "gap", "padding", "align", "distribute", "width", "height" })

type Split = (
	spec: { [number]: ComposeTypes.Child? },
	keys: { string }
) -> ({ [unknown]: unknown }, { ComposeTypes.Child }, UISizeConstraint?)
type SideObserve = {
	PaddingLeft: (UIPadding) -> ComposeTypes.Value<UDim>,
	PaddingRight: (UIPadding) -> ComposeTypes.Value<UDim>,
}

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	kit: layoutKit.Kit,
	split: Split,
	sideObserve: SideObserve
)
	local Host, read, Compose, runtime = ctx.Host, ctx.read, ctx.Compose, ctx.runtime
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local function plateReach(use: ComposeTypes.Use?): number
		return themeSupport.plateReach(read<<Theme.ReadOnlyThemePackage?>>(ctx.config.theme, use))
	end

	UI.ScrollView = ctx.construct("ScrollView", function(spec: LayoutProps.ScrollViewProps): ScrollingFrame
		local properties, children, limit = split(spec, SCROLL_KEYS)
		local axis = spec.axis or "y"
		assert(axis == "x" or axis == "y" or axis == "xy", "Facet ScrollView axis must be x, y or xy")
		local scaled = false
		local filling: { GuiObject } = {}
		for _, child in children do
			if typeof(child) == "Instance" and child:IsA("GuiObject") and child.Size.Y.Scale > 0 then
				scaled = true
				table.insert(filling, child)
			end
		end
		local size, automatic = kit.extent(spec, "fill", if axis == "x" and not scaled then "hug" else "fill")
		local native: Engine.ScrollingFrameProps = {
			Active = true,
			BorderSizePixel = 0,
			Size = size,
			AutomaticSize = automatic,
			CanvasSize = D2.new(),
			AutomaticCanvasSize = if axis == "x"
				then E.AutomaticSize.X
				elseif axis == "y" then E.AutomaticSize.Y
				else E.AutomaticSize.XY,
			ScrollingDirection = if axis == "x"
				then E.ScrollingDirection.X
				elseif axis == "y" then E.ScrollingDirection.Y
				else E.ScrollingDirection.XY,
		}
		native.VerticalScrollBarInset = if axis == "x" then E.ScrollBarInset.ScrollBar else E.ScrollBarInset.Always
		if axis ~= "y" then
			native.HorizontalScrollBarInset = E.ScrollBarInset.ScrollBar
		end
		local flow: Types.Flow = { gap = spec.gap, align = spec.align, distribute = spec.distribute }
		local insets: UIPadding? = nil
		if spec.padding ~= nil or plateReach() > 0 then
			local reach = Compose.formula(plateReach)
			local room = Compose.formula(function(use: ComposeTypes.Use): layoutKit.Room
				local pixels = use(reach)
				return { top = pixels, right = pixels, bottom = pixels, left = pixels }
			end)
			insets = kit.insets(spec.padding or 0, room)
		end
		local layout = kit.list(flow, axis ~= "x")
		local frame =
			kit.plain(Host.ScrollingFrame(kit.assemble(native, properties, { layout, insets }, children)), properties)
		scrollLock.own(frame, ctx)
		initialScroll(ctx, frame, spec.CanvasPosition)
		if axis ~= "x" then
			scrollAnchor(ctx, frame)
		end
		if properties.Selectable == nil then
			local later = runtime.scheduler()
			local pending = false
			local function holds(node: Instance): boolean
				for _, child in node:GetChildren() do
					if child:IsA("GuiObject") then
						if child.Visible and (child.Selectable or holds(child)) then
							return true
						end
					elseif holds(child) then
						return true
					end
				end
				return false
			end
			local function refresh(): ()
				pending = false
				frame.Selectable = not holds(frame)
			end
			local function queue(): ()
				if not pending then
					pending = true
					later.after(0, refresh)
				end
			end
			runtime.connect(frame, "DescendantAdded", queue)
			runtime.connect(frame, "DescendantRemoving", queue)
			Compose.cleanup(assert(runtime.host.observation).observeProperty(frame, "AbsoluteCanvasSize", queue))
			refresh()
		end
		if axis ~= "x" and spec.maxHeight ~= nil then
			local sized = properties.Size ~= nil or properties.AutomaticSize ~= nil
			local cap = spec.maxHeight
			local content, unit = ctx.observe.AbsoluteContentSize(layout), ctx.layoutUnit(frame)
			local top = if insets then ctx.observe.PaddingTop(insets) else nil
			local bottom = if insets then ctx.observe.PaddingBottom(insets) else nil
			local needed = Compose.formula(function(use: ComposeTypes.Use): number
				local height = use(content).Y / use(unit)
				if top and bottom then
					height += use(top).Offset + use(bottom).Offset
				end
				return math.ceil(height)
			end)
			local function hugs(use: ComposeTypes.Use): boolean
				local mode = read<<Enum.AutomaticSize>>(automatic, use)
				return not sized and (mode == E.AutomaticSize.Y or mode == E.AutomaticSize.XY)
			end
			local held = false
			local capped = Compose.formula(function(use: ComposeTypes.Use): boolean
				local limit, height = read<<number>>(cap, use), use(needed)
				held = hugs(use) and (height > limit or (held and height > limit / 2))
				return held
			end)
			if properties.CanvasSize == nil then
				runtime.decorate(frame, {
					CanvasSize = function(use: ComposeTypes.Use): UDim2
						return if use(capped) or not hugs(use) then D2.fromOffset(0, use(needed)) else D2.new()
					end,
				})
			end
			if not sized then
				runtime.decorate(frame, {
					Size = function(use: ComposeTypes.Use): UDim2
						local base = read<<UDim2>>(size, use)
						if not use(capped) then
							return base
						end
						local height = math.min(use(needed), read<<number>>(cap, use))
						return D2.new(base.X.Scale, base.X.Offset, 0, height)
					end,
					AutomaticSize = function(use: ComposeTypes.Use): Enum.AutomaticSize
						local mode = read<<Enum.AutomaticSize>>(automatic, use)
						if not use(capped) then
							return mode
						end
						return if mode == E.AutomaticSize.XY then E.AutomaticSize.X else E.AutomaticSize.None
					end,
				})
			end
		end
		if axis == "x" and properties.CanvasSize == nil and properties.AutomaticCanvasSize == nil then
			local content = ctx.observe.AbsoluteContentSize(layout)
			local unit = ctx.layoutUnit(frame)
			local window = ctx.observe.AbsoluteWindowSize(frame)
			local left = if insets then sideObserve.PaddingLeft(insets) else nil
			local right = if insets then sideObserve.PaddingRight(insets) else nil
			local mode = ctx.observe.AutomaticSize(frame)
			local thickness = ctx.observeStyled.ScrollBarThickness(frame)
			if limit ~= nil or frame:FindFirstChildWhichIsA("UISizeConstraint") == nil then
				local minimum = function(use: ComposeTypes.Use): Vector2
					local free = use(mode) == E.AutomaticSize.Y or use(mode) == E.AutomaticSize.XY
					local scale = use(unit)
					local extent, viewport = use(content), use(window)
					local height = if free
							and extent.X > viewport.X
							and viewport.X > 0
						then math.ceil(extent.Y / scale) + use(thickness)
						else 0
					local maximum = read<<number?>>(spec.maxHeight, use)
					return V2.new(0, math.min(height, maximum or math.huge))
				end
				if limit then
					runtime.decorate(limit, { MinSize = minimum })
				else
					runtime.mount(function()
						return Host.UISizeConstraint "ScrollBarRoom" { MinSize = minimum }
					end, frame)
				end
			end
			runtime.decorate(frame, {
				CanvasSize = function(use: ComposeTypes.Use): UDim2
					local scale = use(unit)
					local extent = use(content).X / scale
					local width = use(window).X / scale
					for _, side in { left, right } do
						if side then
							local padding: UDim = use(side)
							extent += padding.Offset + padding.Scale * width
						end
					end
					return D2.fromOffset(math.ceil(extent), 0)
				end,
			})
		end
		if axis ~= "x" and #filling > 0 then
			local window = ctx.layoutSize(frame)
			local top, bottom = Compose.cell(0), Compose.cell(0)
			if insets then
				local padTop, padBottom = ctx.observe.PaddingTop(insets), ctx.observe.PaddingBottom(insets)
				Compose.watch(function(use: ComposeTypes.Use)
					top:set(use(padTop).Offset)
					bottom:set(use(padBottom).Offset)
				end)
			end
			local frames = runtime.host.frames
			for _, node in filling do
				local size, automatic = node.Size, node.AutomaticSize
				local layout = node:FindFirstChildWhichIsA("UIListLayout")
				if node:IsA("Frame") and layout and layout.FillDirection == E.FillDirection.Vertical then
					automatic = if automatic == E.AutomaticSize.X or automatic == E.AutomaticSize.XY
						then E.AutomaticSize.XY
						else E.AutomaticSize.Y
					node.AutomaticSize = automatic
					local flex = node:FindFirstChildWhichIsA("UIFlexItem")
					if flex then
						if flex.FlexMode == E.UIFlexMode.Fill then
							flex.FlexMode = E.UIFlexMode.Grow
						elseif flex.FlexMode == E.UIFlexMode.Custom then
							flex.ShrinkRatio = 0
						end
					end
				end
				local rest = D2.new(size.X.Scale, size.X.Offset, 0, size.Y.Offset)
				local written = rest
				local authored = false
				node.Size = rest
				local floor = Compose.formula(function(use: ComposeTypes.Use): number
					local room = use(window).Y - use(top) - use(bottom)
					return math.max(0, size.Y.Scale * room + size.Y.Offset)
				end)
				local constraint = node:FindFirstChildWhichIsA("UISizeConstraint")
				if constraint then
					local minimum = constraint.MinSize
					runtime.decorate(constraint, {
						MinSize = function(use: ComposeTypes.Use): Vector2
							return V2.new(minimum.X, math.max(minimum.Y, use(floor)))
						end,
					})
				else
					runtime.mount(function()
						return Host.UISizeConstraint {
							MinSize = function(use: ComposeTypes.Use): Vector2
								return V2.new(0, use(floor))
							end,
						}
					end, node)
				end
				local observed = ctx.observe.Size(node)
				Compose.watch(function(use: ComposeTypes.Use)
					if use(observed) ~= written then
						authored = true
					end
				end)
				if frames and (automatic == E.AutomaticSize.Y or automatic == E.AutomaticSize.XY) then
					local last, settling: (() -> ())? = 0, nil
					Compose.watch(function(use: ComposeTypes.Use)
						local now = use(floor)
						if now < last and settling == nil and not authored then
							local scrolled, step = frame.CanvasPosition, 0
							node.AutomaticSize = E.AutomaticSize.None
							written = D2.new(size.X.Scale, size.X.Offset, 0, now)
							node.Size = written
							settling = frames.onFrame(function()
								step += 1
								if step == 1 then
									if not authored then
										written = rest
										node.AutomaticSize, node.Size = automatic, rest
									end
									return
								end
								if settling then
									settling()
									settling = nil
								end
								frame.CanvasPosition = scrolled
							end)
						end
						last = now
					end)
					Compose.cleanup(function()
						if settling then
							settling()
						end
					end)
				end
			end
		end
		return frame
	end)
end
