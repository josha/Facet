--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Engine = require("./engine_types")
local layoutKit = require("./layout_kit")
local ControlTypes = require("./control_types")
local LayoutProps = require("./layout_props")

local ADAPTIVE_KEYS = table.freeze({ "axis", "gap", "padding", "align", "distribute", "width", "height" })
local FITS_KEYS = table.freeze({ "width", "height" })

local ROW_RETURN_MARGIN = 8
local hugWarned: { [string]: boolean } = {}

type Split = (
	spec: { [number]: ComposeTypes.Child? },
	keys: { string }
) -> ({ [unknown]: unknown }, { ComposeTypes.Child }, UISizeConstraint?)

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	kit: layoutKit.Kit,
	split: Split,
	sized: (box: Types.Box, width: Types.Extent, height: Types.Extent) -> Engine.FrameNativeProps,
	trimmed: (properties: { [unknown]: unknown }, flow: Types.Flow) -> Types.Input<Enum.AutomaticSize>,
	frameProps: (properties: { [unknown]: unknown }) -> Engine.FrameNativeProps
)
	local Host, read, Compose, runtime = ctx.Host, ctx.read, ctx.Compose, ctx.runtime
	local E = ctx.types.Enum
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
		local properties, children = split(spec, ADAPTIVE_KEYS)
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
			return kit.stack(children, frameProps(properties), flow, vertical)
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
		local properties, children = split(spec, FITS_KEYS)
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
end
