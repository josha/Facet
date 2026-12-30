--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Engine = require("./engine_types")
local Media = require("./media_types")
local Theme = require("./theme_types")
local Layout = require("./layout_types")
local layoutKit = require("./layout_kit")
local artGround = require("./art_ground")
local ControlTypes = require("./control_types")
local LayoutProps = require("./layout_props")
local themeSupport = require("./theme_support")
local stackTail = require("./stack_tail")
local sizeLimits = require("./size_limits")
local layoutRows = require("./layout_rows")
local layoutScreen = require("./layout_screen")
local layoutLayers = require("./layout_layers")
local layoutScroll = require("./layout_scroll")
local layoutGrid = require("./layout_grid")
local layoutAdaptive = require("./layout_adaptive")
local layoutDividers = require("./layout_dividers")

return function(ctx: Types.Context, controls: ControlTypes.Controls?): ControlTypes.Controls
	local Host, read, Compose, runtime = ctx.Host, ctx.read, ctx.Compose, ctx.runtime
	local kit = layoutKit.of(ctx)
	local limits = sizeLimits(ctx)
	local rows = layoutRows(ctx, kit)
	local withoutAxis, heldConnections = rows.withoutAxis, rows.heldConnections
	local fillRoom, spill = rows.fillRoom, rows.spill
	local E, D, V2 = ctx.types.Enum, ctx.types.UDim, ctx.types.Vector2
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
	local function fills(children: { ComposeTypes.Child }): boolean
		for _, child in children do
			if typeof(child) == "Instance" and child:IsA("UIFlexItem") then
				return true
			end
		end
		return false
	end
	local sideObserve = (ctx.observe :: unknown) :: {
		PaddingLeft: (UIPadding) -> ComposeTypes.Value<UDim>,
		PaddingRight: (UIPadding) -> ComposeTypes.Value<UDim>,
	}
	local limitedKeys: { [{ string }]: { string } } = setmetatable({}, { __mode = "ks" })
	local function containerProps(spec: unknown, keys: { string }): ({ [unknown]: unknown }, UISizeConstraint?)
		local bounds = spec :: sizeLimits.Limits
		local omitted: { string }? = keys
		if bounds.grow ~= nil or bounds.maxWidth ~= nil or bounds.maxHeight ~= nil then
			omitted = limitedKeys[keys]
			if omitted == nil then
				omitted = table.clone(keys)
				table.insert(omitted, "grow")
				table.insert(omitted, "maxWidth")
				table.insert(omitted, "maxHeight")
				table.freeze(omitted)
				limitedKeys[keys] = omitted
			end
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
	local function paddingOf(sides: { top: UDim, right: UDim, bottom: UDim, left: UDim }): Types.Padding
		return (sides :: unknown) :: Types.Padding
	end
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
		local room: ComposeTypes.Value<layoutRows.FillAxis>? = nil
		if properties.AutomaticSize == nil then
			if fills(children) then
				local bounded = Compose.cell("none" :: layoutRows.FillAxis)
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
			spill(frame, list)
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

	local function frameProps(properties: { [unknown]: unknown }): Engine.FrameNativeProps
		return properties :: Engine.FrameNativeProps
	end
	local function layerOf(frame: Frame): GuiBase2d?
		return (ctx.config.overlayParent or frame:FindFirstAncestorWhichIsA("LayerCollector")) :: GuiBase2d?
	end
	layoutScreen(ctx, UI, kit, split, PLATES, CORNERS, layerOf, frameProps, paddingOf)
	layoutLayers(ctx, UI, kit, split, sized, labelled, cornerNode, rows.unitScale, sideObserve)
	layoutScroll(ctx, UI, kit, split, sideObserve)
	layoutGrid(ctx, UI, kit, split, sized)
	layoutAdaptive(ctx, UI, kit, split, sized, trimmed, frameProps)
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

	layoutDividers(ctx, UI, kit, heldConnections)
	return UI
end
