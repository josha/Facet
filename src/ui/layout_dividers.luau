--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Engine = require("./engine_types")
local layoutKit = require("./layout_kit")
local ControlTypes = require("./control_types")
local LayoutProps = require("./layout_props")

local DIVIDER_KEYS = table.freeze({ "orientation", "axis", "thickness", "appearance" })
local SPACER_KEYS = table.freeze({ "minLength" })

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	kit: layoutKit.Kit,
	heldConnections: () -> ({ RBXScriptConnection }, () -> ())
)
	local Host, read, Compose, runtime = ctx.Host, ctx.read, ctx.Compose, ctx.runtime
	local E, D2 = ctx.types.Enum, ctx.types.UDim2
	local function stackAxis(node: Frame, axis: ("x" | "y")?): (ComposeTypes.Use) -> "x" | "y"
		if axis ~= nil then
			assert(axis == "x" or axis == "y", "Facet axis must be x or y")
			return function(): "x" | "y"
				return axis
			end
		end
		local direction = Compose.cell<<"x" | "y">>("y")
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
end
