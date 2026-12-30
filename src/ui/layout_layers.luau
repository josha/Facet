--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Engine = require("./engine_types")
local Layout = require("./layout_types")
local layoutKit = require("./layout_kit")
local artGround = require("./art_ground")
local ControlTypes = require("./control_types")
local LayoutProps = require("./layout_props")
local textFit = require("./text_fit")

local GROUP_KEYS = table.freeze({ "groupTransparency", "width", "height", "padding", "corners" })
local ZSTACK_KEYS =
	table.freeze({ "padding", "width", "height", "alignH", "alignV", "ground", "corners", "accessibleLabel" })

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
	sized: (box: Types.Box, width: Types.Extent, height: Types.Extent) -> Engine.FrameNativeProps,
	labelled: (properties: { [unknown]: unknown }, label: Types.ValueString?) -> (),
	cornerNode: (corners: Types.Input<Layout.StackCorners>, owner: string) -> UICorner,
	unitScale: (node: Instance) -> number,
	sideObserve: SideObserve
)
	local Host, read, Compose = ctx.Host, ctx.read, ctx.Compose
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	UI.Group = ctx.construct("Group", function(spec: LayoutProps.GroupProps): CanvasGroup
		local properties, children = split(spec, GROUP_KEYS)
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
		local properties, children = split(spec, ZSTACK_KEYS)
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
end
