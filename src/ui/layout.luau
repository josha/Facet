--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Engine = require("./engine_types")
local Media = require("./media_types")
local Theme = require("./theme_types")
local Environment = require("./environment_types")
local Layout = require("./layout_types")
local layoutKit = require("./layout_kit")
local scrollLock = require("./scroll_lock")
local initialScroll = require("./scroll_initial")
local scrollAnchor = require("./scroll_anchor")
local glass = require("./glass")
local artGround = require("./art_ground")
local ControlTypes = require("./control_types")
local LayoutProps = require("./layout_props")
local themeSupport = require("./theme_support")
local textMeasure = require("./text_measure")
local stackTail = require("./stack_tail")
local textFit = require("./text_fit")
local sizeLimits = require("./size_limits")

local ROW_RETURN_MARGIN = 8
local hugWarned: { [string]: boolean } = {}

return function(ctx: Types.Context, controls: ControlTypes.Controls?): ControlTypes.Controls
	local Host, read, Compose, runtime = ctx.Host, ctx.read, ctx.Compose, ctx.runtime
	local kit = layoutKit.of(ctx)
	local limits = sizeLimits(ctx)
	local E, D, D2, V2 = ctx.types.Enum, ctx.types.UDim, ctx.types.UDim2, ctx.types.Vector2
	local UI: ControlTypes.Controls = controls or ({} :: ControlTypes.Controls)
	local flowKeys = {
		"gap",
		"padding",
		"align",
		"distribute",
		"wrap",
		"width",
		"height",
		"surface",
		"plate",
		"status",
		"corners",
		"ground",
		"tail",
		"accessibleLabel",
	}
	table.freeze(flowKeys)
	local PLATES: { [string]: string } = { surface = "facet-surface", panel = "facet-panel", pane = "facet-pane" }
	type FillAxis = "x" | "y" | "none"
	local function fills(children: { ComposeTypes.Child }): boolean
		for _, child in children do
			if typeof(child) == "Instance" and child:IsA("UIFlexItem") then
				return true
			end
		end
		return false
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
	local sideObserve = (ctx.observe :: unknown) :: {
		PaddingLeft: (UIPadding) -> ComposeTypes.Value<UDim>,
		PaddingRight: (UIPadding) -> ComposeTypes.Value<UDim>,
	}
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
	local function containerProps(spec: unknown, keys: { string }): ({ [unknown]: unknown }, UISizeConstraint?)
		local bounds = spec :: sizeLimits.Limits
		local omitted = keys
		if bounds.grow ~= nil or bounds.maxWidth ~= nil or bounds.maxHeight ~= nil then
			omitted = table.clone(keys)
			table.insert(omitted, "grow")
			table.insert(omitted, "maxWidth")
			table.insert(omitted, "maxHeight")
		end
		local properties = ctx.props(spec, omitted) :: { [unknown]: unknown }
		local children, constraint = limits.children(bounds)
		for _, child in children do
			properties[#properties + 1] = child
		end
		return properties, constraint
	end
	local function split(
		spec: { [number]: ComposeTypes.Child? },
		keys: { string }
	): ({ [unknown]: unknown }, { ComposeTypes.Child }, UISizeConstraint?)
		local fields = spec :: { [unknown]: unknown }
		local named: { [unknown]: unknown } = {}
		local children: { ComposeTypes.Child } = {}
		local maxIndex = 0
		local numericCount = 0
		for key, value in fields do
			if type(key) ~= "number" then
				named[key] = value
			elseif key >= 1 and key % 1 == 0 then
				numericCount += 1
				if key > maxIndex then
					maxIndex = key
				end
			end
		end
		if numericCount > 0 then
			if numericCount == maxIndex then
				for index = 1, maxIndex do
					children[index] = spec[index] :: ComposeTypes.Child
				end
			else
				local order: { number } = {}
				for key in fields do
					if type(key) == "number" and key >= 1 and key % 1 == 0 then
						table.insert(order, key)
					end
				end
				table.sort(order)
				for _, index in order do
					table.insert(children, spec[index] :: ComposeTypes.Child)
				end
			end
		end
		local properties, constraint = containerProps(named, keys)
		return properties, children, constraint
	end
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
	local function sized(box: Types.Box, width: Types.Extent, height: Types.Extent): Engine.FrameNativeProps
		local size, automatic = kit.extent(box, width, height)
		return { BorderSizePixel = 0, Size = size, AutomaticSize = automatic }
	end
	local function trimmed(properties: { [unknown]: unknown }, flow: Types.Flow): Types.Input<Enum.AutomaticSize>
		local _, automatic = kit.extent(flow, "hug", "hug")
		return kit.trimAutomatic(automatic, properties.Size, flow)
	end
	local function labelled(properties: { [unknown]: unknown }, label: Types.ValueString?)
		if label == nil then
			return
		end
		local attributes: { [string]: unknown } = {}
		local given = properties.Attributes
		if type(given) == "table" then
			for key, value in given do
				if type(key) == "string" then
					attributes[key] = value
				end
			end
		end
		attributes.AccessibleLabel = if type(label) == "string"
			then label
			else function(use: ComposeTypes.Use): string
				return read<<string>>(label, use)
			end
		properties.Attributes = attributes
	end
	local CORNERS: { [string]: string } = { surface = "radii.control", panel = "radii.panel" }
	local SIDES: { "top" | "right" | "bottom" | "left" } = { "top", "right", "bottom", "left" }
	local function clearCorners(
		padding: Types.Input<Types.Padding>,
		bend: (ComposeTypes.Use) -> (number, boolean?)
	): Types.Input<Types.Padding>
		local authored = kit.literal(padding)
		return function(use: ComposeTypes.Use): Types.Padding
			local value = read<<Types.Padding>>(padding, use)
			local given: { [string]: unknown } = if type(value) == "table"
				then (value :: unknown) :: { [string]: unknown }
				else { top = value, right = value, bottom = value, left = value }
			local pixels: { [string]: number } = {}
			for _, name in SIDES do
				local side = given[name]
				if typeof(side) == "UDim" then
					if side.Scale ~= 0 then
						local kept: { [string]: UDim } = {}
						for _, other in SIDES do
							local given2 = given[other]
							kept[other] = if typeof(given2) == "UDim"
								then given2
								else ctx.types.UDim.new(0, kit.spacing(given2 :: Types.Space?, use, authored))
						end
						return (kept :: unknown) :: Types.Padding
					end
					pixels[name] = side.Offset
				else
					pixels[name] = kit.spacing(side :: Types.Space?, use, authored)
				end
			end
			local radius, wide = bend(use)
			local grown = table.clone(pixels)
			local reach = math.ceil(radius)
			for _, corner in { { "top", "left" }, { "top", "right" }, { "bottom", "left" }, { "bottom", "right" } } do
				local vertical, horizontal = corner[1], corner[2]
				local bleed = pixels[vertical] == 0 and pixels[horizontal] == 0
				if not bleed and pixels[vertical] < radius and pixels[horizontal] < radius then
					local across = if wide == nil then pixels[horizontal] >= pixels[vertical] else wide
					local grow = if across then horizontal else vertical
					grown[grow] = math.max(grown[grow], reach)
				end
			end
			local D = ctx.types.UDim
			return (
				{
					top = D.new(0, grown.top),
					right = D.new(0, grown.right),
					bottom = D.new(0, grown.bottom),
					left = D.new(0, grown.left),
				} :: unknown
			) :: Types.Padding
		end
	end
	local function cornerShape(corners: Types.Input<Layout.StackCorners>?, owner: string, use: ComposeTypes.Use?): UDim
		local value = read(corners, use)
		if value == "pill" then
			return D.new(1, 0)
		elseif value == "square" then
			return D.new(0, 0)
		elseif value == "control" or value == "panel" then
			return D.new(0, ctx.metric(if value == "panel" then "radii.panel" else "radii.control", use))
		end
		assert(
			type(value) == "number" and value >= 0 and value < math.huge,
			`Facet {owner}: corners must be pill, square, control, panel or a finite number of pixels, 0 or more`
		)
		return D.new(0, value)
	end
	local function constantCorners(corners: Types.Input<Layout.StackCorners>): boolean
		return (type(corners) == "string" or type(corners) == "number") and corners ~= "control" and corners ~= "panel"
	end
	local function cornerNode(corners: Types.Input<Layout.StackCorners>, owner: string): UICorner
		return Host.UICorner {
			Name = "Corners",
			CornerRadius = if constantCorners(corners)
				then cornerShape(corners, owner)
				else function(use: ComposeTypes.Use): UDim
					return cornerShape(corners, owner, use)
				end,
		}
	end
	local function stack(spec: LayoutProps.StackProps, vertical: boolean): Frame
		local surface: string? = if type(spec.surface) == "string" then spec.surface else nil
		local plate = PLATES[surface or ""]
		if spec.surface ~= nil and plate == nil then
			local message = "Facet stack: surface must be surface, panel or pane"
			if not ctx.recover(message .. "; this stack uses panel") then
				error(message, 0)
			end
			surface = "panel"
			plate = PLATES.panel
		end
		local corners = spec.corners
		assert(corners == nil or plate ~= nil, "Facet stack: corners need a surface")
		assert(spec.tail == nil or surface == "panel", 'Facet stack: tail needs surface = "panel"')
		local properties, children = split(spec, flowKeys)
		labelled(properties, spec.accessibleLabel)
		local metric = CORNERS[surface or ""]
		local function shape(use: ComposeTypes.Use?): UDim
			return cornerShape(corners, "stack", use)
		end
		local fixed = type(corners) == "string" or type(corners) == "number"
		local measures = spec.padding ~= nil and (corners == "pill" or (corners ~= nil and not fixed))
		local box = if measures then Compose.cell(V2.zero) else nil
		local function bend(use: ComposeTypes.Use): (number, boolean?)
			if corners == nil then
				return ctx.metric(assert(metric), use), nil
			end
			local radius = shape(use)
			if radius.Scale == 0 then
				return radius.Offset, nil
			end
			local extent = if box then use(box) else V2.zero
			return math.min(extent.X, extent.Y) / 2, extent.X >= extent.Y
		end
		if corners ~= nil then
			properties[#properties + 1] =
				Host.UICorner { CornerRadius = if constantCorners(corners) then shape() else shape }
		end
		local flow: Types.Flow = spec
		if (metric ~= nil or corners ~= nil) and spec.padding ~= nil then
			flow = table.clone(spec)
			flow.padding = clearCorners(spec.padding, bend)
		end
		local art = spec.ground
		assert(
			art == nil or (typeof(art) == "Instance" and art:IsA("GuiObject")),
			"Facet stack: ground must be one GuiObject, such as a UI.Image"
		)
		local carve = if art ~= nil then artGround.margins(ctx) else nil
		if carve then
			flow = table.clone(flow)
			local authored: Types.Input<Types.Padding>? = (flow :: Types.Flow).padding
			flow.padding = artGround.padding(ctx, kit.spacing, authored, carve)
		end
		local room: ComposeTypes.Value<FillAxis>? = nil
		if properties.AutomaticSize == nil then
			if fills(children) then
				local bounded = Compose.cell("none" :: FillAxis)
				local automatic = trimmed(properties, flow)
				properties.AutomaticSize = function(use: ComposeTypes.Use): Enum.AutomaticSize
					return withoutAxis(read<<Enum.AutomaticSize>>(automatic, use), use(bounded))
				end
				room = bounded
			elseif properties.Size ~= nil then
				properties.AutomaticSize = trimmed(properties, flow)
			end
		end
		local frame = kit.stack(
			children,
			properties :: Engine.FrameNativeProps,
			flow,
			vertical,
			nil,
			nil,
			plate ~= nil or spec.status ~= nil
		)
		if room then
			fillRoom(frame, room)
		end
		if art ~= nil and carve then
			artGround.mount(ctx, frame, art, carve)
		end
		local bounded = spec.width ~= nil and spec.width ~= "hug" or properties.Size ~= nil
		if not vertical and spec.wrap ~= true and bounded then
			local guiCount = 0
			for _, child in frame:GetChildren() do
				if child:IsA("GuiObject") then
					guiCount += 1
				end
			end
			if guiCount > 1 then
				for _, child in frame:GetChildren() do
					if
						child:IsA("GuiObject")
						and child.Size.X.Scale >= 1
						and child.Size.X.Offset == 0
						and child:FindFirstChildWhichIsA("UIFlexItem") == nil
					then
						Host.UIFlexItem({
							Name = "RowFill",
							FlexMode = E.UIFlexMode.Fill,
						}).Parent =
							child
					end
				end
			end
		end
		local spillable = not vertical and spec.wrap == nil and bounded
		local list = if spillable then frame:FindFirstChildWhichIsA("UIListLayout") else nil
		if type(spec.width) == "number" then
			frame:AddTag("facet-fixed-width")
		end
		if list then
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
		if box then
			local measured, size = box, ctx.layoutSize(frame, ctx.layoutUnit(frame, "CornerUnit"))
			Compose.watch(function(use: ComposeTypes.Use)
				measured:set(use(size))
			end)
		end
		if plate then
			frame:AddTag(plate)
		end
		if corners ~= nil then
			Compose.watch(function(use: ComposeTypes.Use)
				if read(corners, use) == "pill" then
					frame:AddTag("facet-stack-pill")
				elseif frame:HasTag("facet-stack-pill") then
					frame:RemoveTag("facet-stack-pill")
				end
			end)
		end
		local wanted: unknown = spec.plate
		if surface == "panel" then
			local slot = "panel"
			if wanted ~= nil then
				local problem = if spec.tail ~= nil
					then "a stack with a tail has the panel finish. Remove plate or tail"
					else themeSupport.plateProblem(
						ctx.read<<Theme.ReadOnlyThemePackage?>>(ctx.config.theme),
						wanted
					)
				if problem == nil then
					slot = themeSupport.PLATE .. (wanted :: string)
					frame:AddTag("facet-plate-" .. (wanted :: string))
				elseif not ctx.recover(`Facet stack: {problem}; this stack uses the panel finish`) then
					error(`Facet stack: {problem}`, 0)
				end
			end
			ctx.skin(frame, slot)
		elseif wanted ~= nil and not ctx.recover('Facet stack: plate needs surface = "panel"') then
			error('Facet stack: plate needs surface = "panel"', 0)
		end
		if spec.tail ~= nil then
			stackTail(ctx, frame, spec.tail, function(use: ComposeTypes.Use, extent: Vector2): number
				if corners == nil then
					return ctx.metric(assert(metric), use)
				end
				local radius = shape(use)
				return if radius.Scale == 0 then radius.Offset else math.min(extent.X, extent.Y) / 2
			end)
		end
		local declared: Types.Input<Media.Status?>? = spec.status
		if declared ~= nil then
			local worn: string? = nil
			Compose.watch(function(use: ComposeTypes.Use)
				local status = read<<Media.Status?>>(declared, use)
				local tag = if status then "facet-status-" .. status else nil
				if tag == worn then
					return
				end
				if worn then
					frame:RemoveTag(worn)
				end
				if tag then
					frame:AddTag(tag)
					frame:AddTag("facet-status-surface")
				else
					frame:RemoveTag("facet-status-surface")
				end
				worn = tag
			end)
		end
		return frame
	end

	UI.VStack = ctx.construct("VStack", function(spec: LayoutProps.StackProps): Frame
		return stack(spec, true)
	end)

	UI.HStack = ctx.construct("HStack", function(spec: LayoutProps.StackProps): Frame
		return stack(spec, false)
	end)

	UI.Screen = ctx.construct("Screen", function(spec: LayoutProps.ScreenProps): Frame
		local properties, children =
			split(spec, { "gap", "padding", "align", "distribute", "width", "height", "chrome", "surface", "ground" })
		local chrome = spec.chrome or "device"
		assert(
			chrome == "device" or chrome == "band" or chrome == "edge",
			"Facet UI.Screen: chrome must be device, band or edge"
		)
		local plate = PLATES[spec.surface or ""]
		assert(spec.surface == nil or plate ~= nil, "Facet UI.Screen: surface must be surface, panel or pane")
		local base: Types.Input<Types.Padding> = if spec.padding == nil then "m" else spec.padding
		local under = Compose.cell(0)
		local touch = Compose.cell(0)
		local clearance: ComposeTypes.Value<{ [string]: number }?> = Compose.cell(nil :: { [string]: number }?)
		local distant = ctx.tenFoot()
		local authored = ctx.config.environment and ctx.config.environment.overscanInsets
		local needsInsets = Compose.formula(function(use: ComposeTypes.Use): boolean
			local margins = read<<(Environment.SafeInsets | "none")?>>(authored, use)
			return chrome ~= "edge" and (type(margins) == "table" or (margins == nil and distant(use)))
		end)
		local FRACTION: { [string]: number } =
			{ top = 60 / 1080, bottom = 60 / 1080, left = 90 / 1920, right = 90 / 1920 }
		local authoredPadding = kit.literal(base)
		local flow: Types.Flow = {
			gap = spec.gap,
			align = spec.align,
			distribute = spec.distribute,
			padding = function(use: ComposeTypes.Use): Types.Padding
				local value = read<<Types.Padding>>(base, use)
				local sides: Types.Sides = if type(value) == "table"
					then value :: Types.Sides
					else { top = value, right = value, bottom = value, left = value }
				local margins = read<<(Environment.SafeInsets | "none")?>>(authored, use)
				local function side(name: "top" | "right" | "bottom" | "left", extra: number, bar: number?): UDim
					local pixels = kit.spacing((sides :: { [string]: Types.Space? })[name], use, authoredPadding)
						+ extra
					local available = use(clearance)
					if available and chrome ~= "edge" then
						return ctx.types.UDim.new(0, pixels + math.max(available[name], bar or 0))
					end
					if type(margins) == "table" and chrome ~= "edge" then
						return ctx.types.UDim.new(
							0,
							pixels + math.max((margins :: { [string]: number })[name] or 0, bar or 0)
						)
					end
					local fraction = if margins == nil and chrome ~= "edge" and distant(use) then FRACTION[name] else 0
					return ctx.types.UDim.new(fraction, pixels + (bar or 0))
				end
				return (
					{
						top = side("top", 0, if chrome == "device" then use(under) else 0),
						right = side("right", 0),
						bottom = side("bottom", if chrome == "device" then use(touch) else 0),
						left = side("left", 0),
					} :: unknown
				) :: Types.Padding
			end,
			width = spec.width,
			height = spec.height,
		}
		local frame = kit.stack(children, properties :: Engine.FrameNativeProps, flow, true, "fill", "fill")
		kit.underTopbar(frame, under)
		if chrome == "device" then
			kit.touchClearance(frame, touch)
			Compose.watch(function(use: ComposeTypes.Use)
				frame:SetAttribute("FacetTouchClearance", use(touch))
			end)
		end
		if plate then
			glass.backdrop(ctx, frame, plate, CORNERS[spec.surface or ""], spec.surface == "panel")
		end
		local art = spec.ground
		if art ~= nil then
			assert(
				typeof(art) == "Instance" and art:IsA("GuiObject"),
				"Facet UI.Screen: ground must be one GuiObject, such as a UI.Image"
			)
			glass.ground(ctx, frame, art)
		end
		local owner = assert(Compose.currentOwner())
		local rescope = layoutKit.scope(Compose, owner)
		local function locate()
			if Compose.owner.isDisposed(owner) then
				return
			end
			rescope()
			local layer = (ctx.config.overlayParent or frame:FindFirstAncestorWhichIsA("LayerCollector")) :: GuiBase2d?
			if layer == nil or not needsInsets:peek() then
				clearance:set(nil)
				return
			end
			rescope(function()
				local position, size = ctx.observe.AbsolutePosition(frame), ctx.observe.AbsoluteSize(frame)
				local origin, extent = ctx.observe.AbsolutePosition(layer), ctx.observe.AbsoluteSize(layer)
				local unit = ctx.layoutUnit(frame)
				local screenTop = kit.screenTop(layer)
				Compose.watch(function(use: ComposeTypes.Use)
					local at, box, start, bounds = use(position), use(size), use(origin), use(extent)
					if box.X <= 0 or box.Y <= 0 or bounds.X <= 0 or bounds.Y <= 0 then
						clearance:set(nil)
						return
					end
					local scale, down = use(unit), use(screenTop)
					local margins = read<<(Environment.SafeInsets | "none")?>>(authored, use)
					local function remaining(
						name: "top" | "right" | "bottom" | "left",
						span: number,
						gap: number
					): number
						local inset = if type(margins) == "table"
							then ((margins :: { [string]: number })[name] or 0) * scale
							elseif margins == nil and distant(use) then span * FRACTION[name]
							else 0
						return if inset > 0 then math.max(0, inset - gap) / scale else 0
					end
					clearance:set({
						top = remaining("top", bounds.Y + down, at.Y - start.Y + down),
						left = remaining("left", bounds.X, at.X - start.X),
						bottom = remaining("bottom", bounds.Y + down, start.Y + bounds.Y - at.Y - box.Y),
						right = remaining("right", bounds.X, start.X + bounds.X - at.X - box.X),
					})
				end)
			end)
		end
		runtime.connect(frame, "AncestryChanged", locate)
		Compose.watch(function(use: ComposeTypes.Use)
			use(needsInsets)
			locate()
		end)
		return frame
	end)

	UI.Group = ctx.construct("Group", function(spec: LayoutProps.GroupProps): CanvasGroup
		local properties, children = split(spec, { "groupTransparency", "width", "height", "padding", "corners" })
		local size, automatic = kit.extent(spec, "hug", "hug")
		if spec.corners ~= nil then
			properties[#properties + 1] = cornerNode(spec.corners, "Group")
		end
		local native: Engine.CanvasGroupNativeProps = {
			BorderSizePixel = 0,
			Size = size,
			AutomaticSize = automatic,
			GroupTransparency = spec.groupTransparency,
		}
		return kit.plain(
			Host.CanvasGroup(kit.assemble(native, properties, { kit.insets(spec.padding) }, children)),
			properties
		)
	end)

	UI.ZStack = ctx.construct("ZStack", function(spec: LayoutProps.ZStackProps): Frame
		local properties, children =
			split(spec, { "padding", "width", "height", "alignH", "alignV", "ground", "corners", "accessibleLabel" })
		labelled(properties, spec.accessibleLabel)
		if spec.corners ~= nil then
			properties[#properties + 1] = cornerNode(spec.corners, "ZStack")
		end
		local art = spec.ground
		assert(
			art == nil or (typeof(art) == "Instance" and art:IsA("GuiObject")),
			"Facet ZStack: ground must be one GuiObject, such as a UI.Image"
		)
		local carve = if art ~= nil then artGround.margins(ctx) else nil
		local inner: Types.Input<Types.Padding>? = if carve
			then artGround.padding(ctx, kit.spacing, spec.padding, carve)
			else spec.padding
		local aligned = spec.alignH ~= nil or spec.alignV ~= nil
		local function fraction(value: Layout.Edge?): number
			assert(
				value == nil or value == "start" or value == "center" or value == "end",
				"Facet ZStack alignH and alignV must be start, center or end"
			)
			return if value == "center" then 0.5 elseif value == "end" then 1 else 0
		end
		local placed: { [GuiObject]: ComposeTypes.ReadOnlyValue<Vector2> } = setmetatable({}, { __mode = "k" })
		local members = Compose.cell(0)
		local function hugsContent(
			value: Layout.Extent?,
			room: number,
			largest: number,
			extents: { [GuiObject]: Vector2 },
			horizontal: boolean,
			scale: number
		): boolean
			if value ~= nil and value ~= "hug" then
				return false
			end
			if room <= largest + 1 then
				return true
			end
			for node, extent in extents do
				local position = if horizontal then node.Position.X else node.Position.Y
				local length = if horizontal then extent.X else extent.Y
				if node.Visible and position.Scale == 0 and room <= position.Offset * scale + length + 1 then
					return true
				end
			end
			return false
		end
		local native = sized(spec, "hug", "hug")
		local frame = kit.plain(
			Host.Frame(kit.assemble(native, properties, { kit.insets(inner) }, children, function(node, index)
				if node.ZIndex == 1 then
					node.ZIndex = index
				end
				if aligned then
					node:SetAttribute("FacetPlaced", true)
					placed[node] = ctx.observe.AbsoluteSize(node)
					members:update(function(count: number): number
						return count + 1
					end)
				end
			end)),
			properties
		)
		if aligned then
			local outer = ctx.observe.AbsoluteSize(frame)
			local makeFit = Compose.bindOwner(function(): UIScale
				return Host.UIScale { Name = "TextFit" }
			end)
			local function contentBox(use: ComposeTypes.Use, scale: number): Vector2
				local box = use(assert(outer))
				local pad = frame:FindFirstChildWhichIsA("UIPadding")
				if pad == nil then
					return box
				end
				local left, right = use(sideObserve.PaddingLeft(pad)), use(sideObserve.PaddingRight(pad))
				local top, bottom = use(ctx.observe.PaddingTop(pad)), use(ctx.observe.PaddingBottom(pad))
				return V2.new(
					box.X - (left.Offset + right.Offset) * scale - (left.Scale + right.Scale) * box.X,
					box.Y - (top.Offset + bottom.Offset) * scale - (top.Scale + bottom.Scale) * box.Y
				)
			end
			Compose.watch(function(use: ComposeTypes.Use)
				use(members)
				local x, y =
					fraction(read<<Types.Edge?>>(spec.alignH, use)), fraction(read<<Types.Edge?>>(spec.alignV, use))
				local nodes: { GuiObject } = {}
				local extents: { [GuiObject]: Vector2 } = {}
				local widest, tallest = 0, 0
				for node, observed in placed do
					if node.Parent == frame then
						local extent = use(observed)
						table.insert(nodes, node)
						extents[node] = extent
						widest = math.max(widest, extent.X)
						tallest = math.max(tallest, extent.Y)
					end
				end
				local wide, tall, scale = false, false, unitScale(frame)
				local box: Vector2? = if outer then contentBox(use, scale) else nil
				if box then
					wide = hugsContent(read<<Types.Extent?>>(spec.width, use), box.X, widest, extents, true, scale)
					tall = hugsContent(read<<Types.Extent?>>(spec.height, use), box.Y, tallest, extents, false, scale)
				end
				for _, node in nodes do
					local label = textFit.eligible(ctx, node)
					if label == nil then
						continue
					end
					if not label:HasTag("facet-text-aligned") then
						local glyphs = if x == 0.5
							then E.TextXAlignment.Center
							elseif x == 1 then E.TextXAlignment.Right
							else E.TextXAlignment.Left
						if label.TextXAlignment ~= glyphs then
							label.TextXAlignment = glyphs
						end
					end
					local mode = label.AutomaticSize
					if mode == E.AutomaticSize.X or mode == E.AutomaticSize.XY then
						local room = if wide or box == nil then nil else box.X / scale
						local own = textFit.current(label)
						local natural = extents[node].X / (scale * math.max(own, 1e-3))
						textFit.apply(label, textFit.target(ctx, label, room, natural), makeFit)
					end
				end
				for _, node in nodes do
					local extent = extents[node]
					node.AnchorPoint = V2.new(if wide then 0 else x, if tall then 0 else y)
					node.Position = D2.new(
						if wide then 0 else x,
						if wide then math.floor(x * (widest - extent.X) / scale + 0.5) else 0,
						if tall then 0 else y,
						if tall then math.floor(y * (tallest - extent.Y) / scale + 0.5) else 0
					)
				end
			end)
		end
		if art ~= nil and carve then
			artGround.mount(ctx, frame, art, carve)
		end
		return frame
	end)

	local function plateReach(use: ComposeTypes.Use?): number
		return themeSupport.plateReach(read<<Theme.ReadOnlyThemePackage?>>(ctx.config.theme, use))
	end

	UI.ScrollView = ctx.construct("ScrollView", function(spec: LayoutProps.ScrollViewProps): ScrollingFrame
		local properties, children, limit =
			split(spec, { "axis", "gap", "padding", "align", "distribute", "width", "height" })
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

	UI.Grid = ctx.construct("Grid", function(spec: LayoutProps.GridProps): Frame
		local properties, children = split(spec, {
			"columns",
			"minCellWidth",
			"fitItems",
			"flow",
			"gap",
			"rowGap",
			"cellHeight",
			"aspectRatio",
			"align",
			"padding",
			"width",
			"height",
		})
		local flow = spec.flow or "row"
		assert(flow == "row" or flow == "column", "Facet Grid flow must be row or column")
		assert(spec.fitItems == nil or type(spec.fitItems) == "boolean", "Facet Grid fitItems must be a boolean")
		local fitItems = spec.fitItems == true
		local cells = if flow == "column" or fitItems then Compose.cell(0) else nil
		local cardHeight = if spec.cellHeight == nil and spec.aspectRatio == nil then Compose.cell(0) else nil
		local cellWidth = if spec.aspectRatio ~= nil then Compose.cell(0) else nil
		local least = spec.minCellWidth
		assert(
			least == nil or (type(least) == "number" and least > 0 and least < math.huge),
			"Facet Grid minCellWidth must be a pixel width above 0"
		)
		local floorWidth = if least then UI.environment().scaled(least) else nil
		local across = Compose.cell(0)
		local function columns(use: ComposeTypes.Use?): number
			local count = read<<number?>>(spec.columns, use)
			assert(
				(count == nil and floorWidth ~= nil) or (type(count) == "number" and count >= 1 and count % 1 == 0),
				"Facet Grid columns must be a whole number, 1 or more; without it, set minCellWidth"
			)
			local resolved: number
			if floorWidth == nil then
				resolved = assert(count)
			else
				local width = read<<number>>(across, use)
				local gap = kit.spacing(spec.gap, use)
				local fit = if width > 0
					then math.max(1, math.floor((width + gap) / (read<<number>>(floorWidth, use) + gap)))
					else count or 2
				resolved = if count then math.min(count, fit) else fit
			end
			if fitItems and cells ~= nil then
				local visible = read<<number>>(cells, use)
				if visible > 0 then
					return math.min(resolved, visible)
				end
			end
			return resolved
		end
		local layout: Engine.UIGridLayoutProps = {
			SortOrder = E.SortOrder.LayoutOrder,
			FillDirection = if flow == "column" then E.FillDirection.Vertical else E.FillDirection.Horizontal,
			FillDirectionMaxCells = function(use: ComposeTypes.Use): number
				local count = columns(use)
				if flow == "column" and cells ~= nil then
					return math.max(1, math.ceil(use(cells) / count))
				end
				return count
			end,
			CellPadding = function(use: ComposeTypes.Use): UDim2
				local gap = kit.spacing(spec.gap, use)
				local rowGap = spec.rowGap
				return D2.fromOffset(gap, if rowGap == nil then gap else kit.spacing(rowGap, use))
			end,
			CellSize = function(use: ComposeTypes.Use): UDim2
				local count = columns(use)
				local gap = kit.spacing(spec.gap, use)
				local tallest = if cardHeight then use(cardHeight) else 0
				local height = if cellWidth
					then math.floor(use(cellWidth) / assert(read<<number?>>(spec.aspectRatio, use)))
					elseif tallest > 0 then math.max(
						tallest,
						ctx.controlSize(ctx.config.controlSize, "height", use)
					)
					else read<<number?>>(spec.cellHeight, use)
				return D2.new(
					1 / count,
					-math.ceil(gap * (count - 1) / count),
					0,
					if height == nil then ctx.controlSize(ctx.config.controlSize, "height", use) else height
				)
			end,
		}
		if spec.align ~= nil then
			layout.HorizontalAlignment = function(use: ComposeTypes.Use): Enum.HorizontalAlignment
				local value = read(spec.align, use)
				assert(
					value == "start" or value == "center" or value == "end",
					"Facet Grid align must be start, center or end"
				)
				return if value == "center"
					then E.HorizontalAlignment.Center
					elseif value == "end" then E.HorizontalAlignment.Right
					else E.HorizontalAlignment.Left
			end
		end
		local native = sized(spec, "fill", "hug")
		local node = kit.plain(
			Host.Frame(
				kit.assemble(native, properties, { Host.UIGridLayout(layout), kit.insets(spec.padding) }, children)
			),
			properties
		)
		if floorWidth then
			local extent, unit = ctx.observe.AbsoluteSize(node), ctx.layoutUnit(node)
			local insets = node:FindFirstChildWhichIsA("UIPadding")
			Compose.watch(function(use: ComposeTypes.Use)
				local inset = if insets then insets.PaddingLeft.Offset + insets.PaddingRight.Offset else 0
				across:set(math.max(0, math.floor(use(extent).X / use(unit) + 0.5) - inset))
			end)
		end
		if cellWidth then
			local grid = assert(node:FindFirstChildWhichIsA("UIGridLayout"))
			local cell, unit = ctx.observe.AbsoluteCellSize(grid), ctx.layoutUnit(node)
			Compose.watch(function(use: ComposeTypes.Use)
				cellWidth:set(use(cell).X / use(unit))
			end)
		end
		if cardHeight then
			local grid = assert(node:FindFirstChildWhichIsA("UIGridLayout"))
			local scale = ctx.layoutUnit(node)
			local watched: { [Instance]: RBXScriptConnection } = {}
			local adopted: { [Instance]: { RBXScriptConnection } } = {}
			local heights: { [Instance]: number } = {}
			local measuring = false
			local function measure()
				if measuring then
					return
				end
				measuring = true
				local ok, err = pcall(function()
					local unit = scale:peek()
					for _, child in node:GetChildren() do
						if child:IsA("GuiObject") and not child.Visible then
							heights[child] = nil
						elseif child:IsA("GuiObject") and not child:IsA("GuiButton") then
							local reach, found, card = 0, false, false
							for _, part in child:GetChildren() do
								if part:IsA("GuiObject") then
									card = card or part:HasTag("facet-card-part")
									if part.Visible and part.Size.Y.Scale == 0 then
										found = true
										local bottom = part.AbsolutePosition.Y + part.AbsoluteSize.Y
										reach = math.max(reach, (bottom - child.AbsolutePosition.Y) / unit)
									end
								end
							end
							local hugging = child.AutomaticSize == E.AutomaticSize.Y
								or child.AutomaticSize == E.AutomaticSize.XY
							if found and (card or hugging) then
								local padding = child:FindFirstChildWhichIsA("UIPadding")
								heights[child] = reach + (if padding then padding.PaddingBottom.Offset else 0)
							end
						end
					end
					local best = 0
					for child, reach in heights do
						if child.Parent == node then
							best = math.max(best, reach)
						else
							heights[child] = nil
						end
					end
					local nextHeight = math.ceil(best - 0.01)
					if nextHeight ~= cardHeight:peek() then
						cardHeight:set(nextHeight)
					end
				end)
				measuring = false
				if not ok then
					error(err, 0)
				end
			end
			local function watch(part: Instance)
				if part:IsA("GuiObject") and watched[part] == nil then
					watched[part] = part:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
				end
			end
			local function unwatch(part: Instance)
				local connection = watched[part]
				if connection then
					connection:Disconnect()
					watched[part] = nil
				end
			end
			local function adoptNode(child: Instance): boolean
				if child:IsA("GuiObject") and not child:IsA("GuiButton") then
					for _, part in child:GetChildren() do
						watch(part)
					end
					if adopted[child] == nil then
						adopted[child] = {
							child.ChildAdded:Connect(function(part: Instance)
								watch(part)
								measure()
							end),
							child.ChildRemoved:Connect(function(part: Instance)
								unwatch(part)
								measure()
							end),
							child:GetPropertyChangedSignal("Visible"):Connect(measure),
						}
					end
					return true
				end
				return false
			end
			local function adopt(child: Instance)
				if adoptNode(child) then
					measure()
				end
			end
			local function release(child: Instance)
				local connections = adopted[child]
				if connections ~= nil then
					for _, connection in connections do
						connection:Disconnect()
					end
					adopted[child] = nil
					for _, part in child:GetChildren() do
						unwatch(part)
					end
					heights[child] = nil
					measure()
				end
			end
			local anyAdopted = false
			for _, child in node:GetChildren() do
				if adoptNode(child) then
					anyAdopted = true
				end
			end
			if anyAdopted then
				measure()
			end
			runtime.connect(node, "ChildAdded", adopt)
			runtime.connect(node, "ChildRemoved", release)
			watched[grid] = grid:GetPropertyChangedSignal("AbsoluteCellSize"):Connect(measure)
			Compose.watch(function(use: ComposeTypes.Use)
				use(scale)
				measure()
			end)
			Compose.cleanup(function()
				for _, connection in watched do
					connection:Disconnect()
				end
				for _, connections in adopted do
					for _, connection in connections do
						connection:Disconnect()
					end
				end
			end)
		end
		local function cellWide(child: Instance)
			if child:IsA("GuiObject") then
				if child.AutomaticSize == E.AutomaticSize.XY then
					child.AutomaticSize = E.AutomaticSize.Y
				elseif child.AutomaticSize == E.AutomaticSize.X then
					child.AutomaticSize = E.AutomaticSize.None
				end
			end
		end
		for _, child in node:GetChildren() do
			cellWide(child)
		end
		runtime.connect(node, "ChildAdded", cellWide)
		if cells then
			local visibleWatches: { [Instance]: RBXScriptConnection } = {}
			local function count()
				local total = 0
				for _, child in node:GetChildren() do
					if child:IsA("GuiObject") and (not fitItems or child.Visible) then
						total += 1
					end
				end
				cells:set(total)
			end
			local function watchVisibility(child: Instance)
				if fitItems and child:IsA("GuiObject") and visibleWatches[child] == nil then
					visibleWatches[child] = child:GetPropertyChangedSignal("Visible"):Connect(count)
				end
			end
			local function unwatchVisibility(child: Instance)
				local conn = visibleWatches[child]
				if conn ~= nil then
					conn:Disconnect()
					visibleWatches[child] = nil
				end
			end
			for _, child in node:GetChildren() do
				watchVisibility(child)
			end
			runtime.connect(node, "ChildAdded", function(child: Instance)
				watchVisibility(child)
				count()
			end)
			runtime.connect(node, "ChildRemoved", function(child: Instance)
				unwatchVisibility(child)
				count()
			end)
			if fitItems then
				Compose.cleanup(function()
					for _, conn in visibleWatches do
						conn:Disconnect()
					end
					table.clear(visibleWatches)
				end)
			end
			count()
		end

		local owner, active = assert(Compose.currentOwner(), "Facet Grid selection needs an owner"), false
		local function selectable(cell: GuiObject): GuiObject?
			if cell.Selectable then
				return cell
			end
			for _, inner in cell:GetDescendants() do
				if inner:IsA("GuiObject") and inner.Selectable then
					return inner
				end
			end
			return nil
		end
		local function activate(selected: GuiObject?)
			if active or selected == nil or not selected:IsDescendantOf(node) then
				return
			end
			active = true
			Compose.withOwner(owner, function()
				local clamped: { [GuiObject]: GuiObject } = setmetatable({}, { __mode = "kvs" })
				local revision = Compose.cell(0)
				local function bump()
					revision:set(revision:peek() + 1)
				end
				runtime.connect(node, "ChildAdded", bump)
				runtime.connect(node, "ChildRemoved", bump)
				Compose.watch(function(use: ComposeTypes.Use)
					use(revision)
					local list: { GuiObject } = {}
					local index: { [GuiObject]: number } = {}
					local orders: { [GuiObject]: number } = {}
					for position, child in node:GetChildren() do
						if child:IsA("GuiObject") and child.Visible then
							table.insert(list, child)
							index[child], orders[child] = position, child.LayoutOrder
						end
					end
					table.sort(list, function(a: GuiObject, b: GuiObject): boolean
						return if orders[a] ~= orders[b] then orders[a] < orders[b] else index[a] < index[b]
					end)
					local total, lanes = #list, columns(use)
					if flow == "column" then
						lanes = math.max(1, math.ceil(total / lanes))
					end
					local lines = math.ceil(total / lanes)
					local short = total - (lines - 1) * lanes
					local last = if lines >= 2 and short < lanes then selectable(list[total]) else nil
					for position, cell in list do
						local clamp = last ~= nil
							and position > (lines - 2) * lanes + short
							and position <= (lines - 1) * lanes
						local target = if clamp then selectable(cell) else clamped[cell]
						if target == nil then
							continue
						end
						local nextSelection = if flow == "column"
							then target.NextSelectionRight
							else target.NextSelectionDown
						if clamp and nextSelection ~= nil and clamped[cell] ~= target then
							continue
						end
						local nextTarget = if clamp then last else nil
						clamped[cell] = if clamp then target else nil
						if nextSelection ~= nextTarget then
							runtime.host.render.setProperty(
								target,
								if flow == "column" then "NextSelectionRight" else "NextSelectionDown",
								nextTarget
							)
						end
					end
				end, "Grid selection clamp")
			end)
		end
		runtime.connect(node, "SelectionChanged", function(_selected, _previous, selected: GuiObject?)
			activate(selected)
		end)
		local gui = ctx.config.guiService
		activate(if gui then ctx.selection.get() else nil)
		return node
	end)

	local function scrolls(holder: Instance?, horizontal: boolean): boolean
		if holder == nil or not holder:IsA("ScrollingFrame") then
			return false
		end
		local direction = holder.ScrollingDirection
		return direction == E.ScrollingDirection.XY
			or direction == (if horizontal then E.ScrollingDirection.X else E.ScrollingDirection.Y)
	end
	local function tracked(
		node: GuiObject,
		sizes: { [GuiObject]: ComposeTypes.ReadOnlyValue<Vector2> },
		parents: { [GuiObject]: ComposeTypes.ReadOnlyValue<Instance?> },
		members: ComposeTypes.Value<number>,
		spills: { [GuiObject]: ComposeTypes.Value<boolean> }?
	)
		sizes[node] = ctx.observe.AbsoluteSize(node)
		parents[node] = ctx.observe.Parent(node)
		if spills then
			local spilling = Compose.cell(node:GetAttribute("FacetOverflow") == true)
			runtime.connect(node, "AttributeChanged", function(name: string)
				if name == "FacetOverflow" then
					spilling:set(node:GetAttribute("FacetOverflow") == true)
				end
			end)
			spills[node] = spilling
		end
		members:update(function(count: number): number
			return count + 1
		end)
	end

	UI.AdaptiveStack = ctx.construct("AdaptiveStack", function(spec: LayoutProps.AdaptiveStackProps): Frame
		local properties, children = split(spec, { "axis", "gap", "padding", "align", "distribute", "width", "height" })
		local flow: Types.Flow = {
			gap = spec.gap,
			padding = spec.padding,
			align = spec.align,
			distribute = spec.distribute,
			width = spec.width,
			height = spec.height,
		}
		local axis = spec.axis
		if axis ~= nil then
			local function column(use: ComposeTypes.Use?): boolean
				local value = read(axis, use)
				assert(value == "x" or value == "y", "Facet AdaptiveStack axis must be x or y")
				return value == "y"
			end
			local vertical: Types.Input<boolean> = if Compose.isValue(axis) or type(axis) == "function"
				then column
				else column(nil)
			if properties.AutomaticSize == nil and properties.Size ~= nil then
				properties.AutomaticSize = trimmed(properties, flow)
			end
			return kit.stack(children, properties :: Engine.FrameNativeProps, flow, vertical)
		end
		local vertical = Compose.cell(false)
		local sizes: { [GuiObject]: ComposeTypes.ReadOnlyValue<Vector2> } = setmetatable({}, { __mode = "k" })
		local parents: { [GuiObject]: ComposeTypes.ReadOnlyValue<Instance?> } = setmetatable({}, { __mode = "ks" })
		local shown: { [GuiObject]: ComposeTypes.ReadOnlyValue<boolean> } = setmetatable({}, { __mode = "ks" })
		local members = Compose.cell(0)
		local size, automatic = kit.extent(flow, "fill", "hug")
		if properties.AutomaticSize == nil and properties.Size ~= nil then
			automatic = kit.trimAutomatic(automatic, properties.Size, flow)
		end
		local layout = kit.list(flow, vertical)
		local native: Engine.FrameNativeProps = {
			BorderSizePixel = 0,
			Size = size,
			AutomaticSize = automatic,
		}
		local room = if spec.padding ~= nil then Compose.cell({ top = 0, right = 0, bottom = 0, left = 0 }) else nil
		local ADAPTIVE_FILL_MIN = 260
		local managedFlex: { [GuiObject]: UIFlexItem } = setmetatable({}, { __mode = "ks" })
		local node = kit.plain(
			Host.Frame(
				kit.assemble(native, properties, { layout, kit.insets(spec.padding, room) }, children, function(child)
					shown[child] = ctx.observe.Visible(child)
					tracked(child, sizes, parents, members)
					if
						child.Size.X.Scale > 0
						and not child:HasTag("facet-divider")
						and child:FindFirstChildWhichIsA("UIFlexItem") == nil
					then
						local flex = Host.UIFlexItem {
							Name = "FacetAdaptiveFill",
							FlexMode = function(use: ComposeTypes.Use): Enum.UIFlexMode
								return if use(vertical) then E.UIFlexMode.None else E.UIFlexMode.Fill
							end,
							Parent = Compose.static(child),
						}
						managedFlex[child] = flex
					end
				end)
			),
			properties
		)
		if room then
			kit.shadowRoom(node, room)
		end
		local box, holder = ctx.observe.AbsoluteSize(node), ctx.observe.Parent(node)
		local measured, lastCount = 0, 0
		local retried: string?, refusal: { key: string, need: number }? = nil, nil
		Compose.watch(function(use: ComposeTypes.Use)
			use(members)
			local width = use(box).X
			if scrolls(use(holder), true) then
				vertical:set(false)
				return
			end
			if read<<Types.Extent?>>(spec.width, use) == "hug" and not hugWarned[node.Name] then
				hugWarned[node.Name] = true
				warn(
					`Facet AdaptiveStack '{node.Name}' has width = "hug", so it is always as wide as its row and never turns into a column. Give it a bounded width, or set axis`
				)
			end
			local padding = node:FindFirstChildWhichIsA("UIPadding")
			local offered = if padding then width - padding.PaddingLeft.Offset - padding.PaddingRight.Offset else width
			local count, total = 0, 0
			local scalePanes, flexCount = 0, 0
			for child, extent in sizes do
				if use(parents[child]) == node and use(shown[child]) then
					count += 1
					local userFlex = child:FindFirstChildWhichIsA("UIFlexItem")
					local managed = managedFlex[child]
					local hasUserFlex = userFlex ~= nil and userFlex ~= managed
					if hasUserFlex then
						flexCount += 1
					elseif child.Size.X.Scale == 0 then
						total += use(extent).X
					elseif not child:HasTag("facet-divider") then
						scalePanes += 1
					end
				end
			end
			if scalePanes > 0 then
				total += (scalePanes + flexCount) * ADAPTIVE_FILL_MIN
			end
			local need = total + kit.spacing(spec.gap, use) * math.max(count - 1, 0)
			local stretched = read(spec.align, use) == "stretch"
			local key = if stretched then `{count}` else `{total}/{count}`
			if not vertical:peek() then
				measured = need
				if width > 0 and need > offered then
					if retried ~= nil then
						refusal = { key = retried, need = need }
					end
					retried = nil
					vertical:set(true)
				end
			else
				if not stretched then
					measured = need
				elseif count ~= lastCount then
					measured = 0
				end
				local estimate = if refusal and refusal.key == key then math.max(measured, refusal.need) else measured
				if width > 0 and estimate + ROW_RETURN_MARGIN <= offered then
					retried = key
					vertical:set(false)
				end
			end
			lastCount = count
		end)
		return node
	end)

	UI.ViewThatFits = ctx.construct("ViewThatFits", function(spec: LayoutProps.ViewThatFitsProps): Frame
		local properties, children = split(spec, { "width", "height" })
		assert(#children > 0, "Facet ViewThatFits needs at least one candidate")
		local sizes: { [GuiObject]: ComposeTypes.ReadOnlyValue<Vector2> } = setmetatable({}, { __mode = "k" })
		local parents: { [GuiObject]: ComposeTypes.ReadOnlyValue<Instance?> } = setmetatable({}, { __mode = "ks" })
		local spills: { [GuiObject]: ComposeTypes.Value<boolean> } = setmetatable({}, { __mode = "ks" })
		local members = Compose.cell(0)
		local native = sized({ width = spec.width, height = spec.height }, "fill", "hug")
		local node = kit.plain(
			Host.Frame(kit.assemble(native, properties, { kit.list({}, true) }, children, function(child)
				tracked(child, sizes, parents, members, spills)
			end)),
			properties
		)
		if #children == 1 then
			return node
		end
		local offered, holder = ctx.observe.AbsoluteSize(node), ctx.observe.Parent(node)
		Compose.watch(function(use: ComposeTypes.Use)
			use(members)
			local offer, parent = use(offered), use(holder)
			local openX = read<<Types.Extent?>>(spec.width, use) == "hug" or offer.X <= 0 or scrolls(parent, true)
			local height = read<<Types.Extent?>>(spec.height, use)
			local openY = height == nil or height == "hug" or offer.Y <= 0 or scrolls(parent, false)
			local candidates: { GuiObject } = {}
			for child in sizes do
				if use(parents[child]) == node then
					table.insert(candidates, child)
				end
			end
			table.sort(candidates, function(a: GuiObject, b: GuiObject)
				return a.LayoutOrder < b.LayoutOrder
			end)
			local winner = candidates[#candidates]
			for _, child in candidates do
				local extent = use(sizes[child])
				local wide = extent.X <= offer.X and not use(spills[child])
				if (openX or wide) and (openY or extent.Y <= offer.Y) then
					winner = child
					break
				end
			end
			for _, child in candidates do
				child.Visible = child == winner
			end
		end)
		return node
	end)

	UI.ErrorBoundary = ctx.construct("ErrorBoundary", function(spec: LayoutProps.ErrorBoundaryProps): Frame
		assert(type(spec.view) == "function", "Facet ErrorBoundary requires a view function")
		assert(type(spec.fallback) == "function", "Facet ErrorBoundary requires a fallback function")
		local properties = containerProps(spec, { "view", "fallback", "onError", "width", "height" })
		local failed: ComposeTypes.Value<string?> = Compose.cell(nil :: string?)
		local native = sized({ width = spec.width, height = spec.height }, "hug", "hug")
		local region = Compose.boundary(function()
			failed:set(nil)
			return spec.view() :: ComposeTypes.Node
		end, function(failure: unknown, retry: () -> ())
			failed:set(tostring(failure))
			local report: ((unknown) -> ())? = spec.onError or ctx.config.onError
			if report then
				report(failure)
			end
			return spec.fallback(failure, retry) :: ComposeTypes.Node
		end)
		local root = kit.plain(Host.Frame(kit.assemble(native, properties, {}, { region })), properties)
		Compose.watch(function(use: ComposeTypes.Use)
			root:SetAttribute("FacetError", use(failed))
		end)
		return root
	end)

	local function stackAxis(node: Frame, axis: ("x" | "y")?): (ComposeTypes.Use) -> "x" | "y"
		if axis ~= nil then
			assert(axis == "x" or axis == "y", "Facet axis must be x or y")
			return function(): "x" | "y"
				return axis
			end
		end
		local direction: ComposeTypes.Value<"x" | "y"> = Compose.cell("y" :: "x" | "y")
		local connections, release = heldConnections()
		local function attach()
			release()
			local holder = node.Parent
			if holder == nil then
				return
			end
			local layout = holder:FindFirstChildWhichIsA("UIListLayout")
			if layout == nil then
				table.insert(connections, holder.ChildAdded:Connect(attach))
				direction:set("y")
				return
			end
			local function update()
				direction:set(if layout.FillDirection == E.FillDirection.Horizontal then "x" else "y")
			end
			table.insert(connections, layout:GetPropertyChangedSignal("FillDirection"):Connect(update))
			update()
		end
		runtime.connect(node, "AncestryChanged", attach)
		Compose.cleanup(release)
		attach()
		return function(use: ComposeTypes.Use): "x" | "y"
			return if use(direction) == "x" then "x" else "y"
		end
	end

	local DIVIDER_KEYS = table.freeze({ "orientation", "axis", "thickness", "appearance" })
	local SPACER_KEYS = table.freeze({ "minLength" })

	UI.Divider = ctx.construct("Divider", function(spec: LayoutProps.DividerProps): Frame
		local orientation = spec.orientation
		assert(orientation == nil or spec.axis == nil, "Facet UI.Divider: set either orientation or axis, not both")
		assert(
			orientation == nil or orientation == "horizontal" or orientation == "vertical",
			"Facet UI.Divider orientation must be horizontal or vertical"
		)
		local resolvedAxis: ("x" | "y")? = if orientation == "vertical"
			then "x"
			elseif orientation == "horizontal" then "y"
			else spec.axis
		local thickness = spec.thickness
		assert(
			thickness == nil or type(thickness) == "string" or (type(thickness) == "number" and thickness > 0),
			"Facet Divider thickness must be a positive number or a theme metric name"
		)
		local function weight(use: ComposeTypes.Use?): number
			if type(thickness) == "number" then
				return thickness
			end
			local path = if type(thickness) == "string" then thickness else "strokes.hairline"
			return if string.find(path, ".", 1, true) then ctx.metric(path, use) else kit.spacing(path, use)
		end
		local native: Engine.FrameNativeProps = {
			Name = "Divider",
			BorderSizePixel = 0,
		}
		local node = ctx.styled(Host.Frame(ctx.props(spec, DIVIDER_KEYS, native)), "divider")
		local along = stackAxis(node, resolvedAxis)
		if spec.Size == nil then
			runtime.decorate(node, {
				Size = function(use: ComposeTypes.Use): UDim2
					local pixels = weight(use)
					return if along(use) == "x" then D2.new(0, pixels, 1, 0) else D2.new(1, 0, 0, pixels)
				end,
			})
			if resolvedAxis == "y" then
				local warned = false
				local function checkHorizontalInHuggingRow()
					if warned then
						return
					end
					local holder = node.Parent
					if holder == nil or not holder:IsA("GuiObject") then
						return
					end
					local list = holder:FindFirstChildWhichIsA("UIListLayout")
					if list == nil or list.FillDirection ~= E.FillDirection.Horizontal then
						return
					end
					local auto = holder.AutomaticSize
					if auto == E.AutomaticSize.X or auto == E.AutomaticSize.XY then
						warned = true
						warn(
							'Facet UI.Divider: horizontal divider inside a hugging HStack stretches to full width. Omit axis to auto-infer, or pass orientation = "vertical".'
						)
					end
				end
				runtime.connect(node, "AncestryChanged", checkHorizontalInHuggingRow)
				checkHorizontalInHuggingRow()
			end
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local appearance = read(spec.appearance, use) or "standard"
			assert(
				appearance == "standard" or appearance == "strong",
				"Facet Divider appearance must be standard or strong"
			)
			if appearance == "strong" then
				node:AddTag("facet-divider-strong")
			elseif node:HasTag("facet-divider-strong") then
				node:RemoveTag("facet-divider-strong")
			end
		end)
		return node
	end)

	UI.Spacer = ctx.construct("Spacer", function(spec: LayoutProps.SpacerProps): Frame
		local native: Engine.FrameNativeProps = {
			Name = "Spacer",
			BorderSizePixel = 0,
			Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
		}
		local node = kit.plain(Host.Frame(ctx.props(spec, SPACER_KEYS, native)), spec)
		local along = stackAxis(node, nil)
		if spec.Size == nil then
			runtime.decorate(node, {
				Size = function(use: ComposeTypes.Use): UDim2
					local floor = kit.spacing(spec.minLength, use)
					return if along(use) == "x" then D2.fromOffset(floor, 0) else D2.fromOffset(0, floor)
				end,
			})
		end
		return node
	end)

	UI.fill = function(weight: number?): UIFlexItem
		if weight == nil then
			return Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill }
		end
		assert(type(weight) == "number" and weight > 0, "Facet fill weight must be a positive number")
		return Host.UIFlexItem { FlexMode = E.UIFlexMode.Custom, GrowRatio = weight, ShrinkRatio = weight }
	end

	return UI
end
