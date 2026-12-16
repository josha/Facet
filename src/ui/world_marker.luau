--!strict
local Types = require("./types")
local ControlTypes = require("./control_types")
local ComposeTypes = require("../vendor/compose/src/core")
local HudProps = require("./hud_props")
local Env = require("./environment_types")
local layoutKit = require("./layout_kit")

type Props = HudProps.WorldMarkerProps

local EDGES: { [string]: boolean } = { clamp = true, hide = true }
local MARKER_KEYS = table.freeze({ "anchor", "edge", "margin", "arrow" })
local STILL_PIXELS = 1
local STILL_PIXELS_SQ = STILL_PIXELS * STILL_PIXELS
local STILL_RADIANS = 0.025

return function(ctx: Types.Context, UI: ControlTypes.Controls)
	local Host, Compose, read, types, runtime = ctx.Host, ctx.Compose, ctx.read, ctx.types, ctx.runtime
	local D2, V2 = types.UDim2, types.Vector2
	local kit = layoutKit.of(ctx)
	UI.WorldMarker = ctx.construct("WorldMarker", function(spec: Props): Frame
		assert(spec.anchor ~= nil, "Facet WorldMarker requires an anchor from UI.worldAnchor")
		local dynamicArrow = Compose.isValue(spec.arrow) or type(spec.arrow) == "function"
		local dynamicTheme = Compose.isValue(ctx.config.theme) or type(ctx.config.theme) == "function"
		local function pad(use: ComposeTypes.Use?): number
			return if read(spec.arrow, use) == false then 0 else ctx.controlSize(nil, "iconSize", use) + 8
		end
		local dynamicPad = dynamicArrow or dynamicTheme
		local staticPadNumber = if dynamicPad then 0 else pad()
		local staticPadDim = if dynamicPad then nil else types.UDim.new(0, staticPadNumber)
		local staticArrowSize = if dynamicPad then nil else D2.fromOffset(staticPadNumber, staticPadNumber)
		local staticArrowDisabled = not dynamicArrow and spec.arrow == false
		local contentCell = if dynamicPad then Compose.cell(V2.zero) else nil
		local contentX, contentY = 0, 0
		local shownState = false
		local clampedState = false
		local headingAngle = 0
		local placedX, placedY = 0, 0
		local placedOnce = false
		local root = Host.Frame(ctx.props(spec, MARKER_KEYS, {
			BackgroundTransparency = 1,
			AnchorPoint = V2.new(0.5, 0.5),
			Size = if dynamicPad
				then function(use: ComposeTypes.Use): UDim2
					local inner = use(assert(contentCell))
					local ring = pad(use)
					return D2.fromOffset(inner.X + 2 * ring, inner.Y + 2 * ring)
				end
				else D2.fromOffset(2 * staticPadNumber, 2 * staticPadNumber),
			Position = D2.fromOffset(0, 0),
			Visible = false,
		}))
		local ring = if dynamicPad
			then Host.UIPadding {
				PaddingTop = function(use: ComposeTypes.Use): UDim
					return types.UDim.new(0, pad(use))
				end,
				PaddingBottom = function(use: ComposeTypes.Use): UDim
					return types.UDim.new(0, pad(use))
				end,
				PaddingLeft = function(use: ComposeTypes.Use): UDim
					return types.UDim.new(0, pad(use))
				end,
				PaddingRight = function(use: ComposeTypes.Use): UDim
					return types.UDim.new(0, pad(use))
				end,
			}
			else Host.UIPadding {
				PaddingTop = assert(staticPadDim),
				PaddingBottom = assert(staticPadDim),
				PaddingLeft = assert(staticPadDim),
				PaddingRight = assert(staticPadDim),
			}
		ring.Parent = root
		local pointer = Host.Folder "Pointer" {}
		pointer.Parent = root
		local arrow = ctx.styled(
			Host.Frame "Arrow" {
				AnchorPoint = V2.new(0.5, 0.5),
				Size = if dynamicPad
					then function(use: ComposeTypes.Use): UDim2
						local side = pad(use)
						return D2.fromOffset(side, side)
					end
					else assert(staticArrowSize),
				Visible = false,
				Rotation = 0,
				Host.UICorner { CornerRadius = types.UDim.new(0.5, 0) },
				ctx.icon("chevron.trailing", {
					AnchorPoint = V2.new(0.5, 0.5),
					Position = D2.fromScale(0.5, 0.5),
					Size = D2.fromScale(0.7, 0.7),
				}),
			},
			"badge"
		)
		arrow.Parent = pointer
		root:SetAttribute("Clamped", false)
		local arrowShown = false
		local function setArrowVisible(nextVisible: boolean)
			if arrowShown ~= nextVisible then
				arrowShown = nextVisible
				arrow.Visible = nextVisible
			end
		end
		local function setClamped(nextClamped: boolean, arrowEnabled: boolean)
			if clampedState ~= nextClamped then
				clampedState = nextClamped
				root:SetAttribute("Clamped", nextClamped)
			end
			setArrowVisible(nextClamped and arrowEnabled)
		end
		local function setShown(nextShown: boolean)
			if shownState ~= nextShown then
				shownState = nextShown
				root.Visible = nextShown
			end
		end
		local watched: { [Instance]: { RBXScriptConnection } } = {}
		local unit = ctx.layoutUnit(root, "MarkerUnit")
		local function measure()
			local widest, tallest = 0, 0
			for _, child in root:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					if child.Size.X.Scale == 0 then
						widest = math.max(widest, child.AbsoluteSize.X)
					end
					if child.Size.Y.Scale == 0 then
						tallest = math.max(tallest, child.AbsoluteSize.Y)
					end
				end
			end
			local factor = unit:peek()
			local scale = if factor > 0 then factor else 1
			local nextX, nextY = widest / scale, tallest / scale
			if nextX ~= contentX or nextY ~= contentY then
				contentX, contentY = nextX, nextY
				if contentCell ~= nil then
					contentCell:set(V2.new(nextX, nextY))
				else
					root.Size = D2.fromOffset(nextX + 2 * staticPadNumber, nextY + 2 * staticPadNumber)
				end
			end
		end
		local remeasure = ctx.afterLayout(measure)
		local function track(child: Instance)
			if child:IsA("GuiObject") and watched[child] == nil then
				watched[child] = {
					child:GetPropertyChangedSignal("AbsoluteSize"):Connect(remeasure),
					child:GetPropertyChangedSignal("Visible"):Connect(measure),
				}
			end
			measure()
		end
		for _, child in root:GetChildren() do
			track(child)
		end
		runtime.connect(root, "ChildAdded", track)
		runtime.connect(root, "ChildRemoved", function(child: Instance)
			local connections = watched[child]
			if connections then
				for _, connection in connections do
					connection:Disconnect()
				end
				watched[child] = nil
			end
			measure()
		end)
		local geometry = Compose.cell(0)
		local holding: { RBXScriptConnection } = {}
		local function release()
			for _, connection in holding do
				connection:Disconnect()
			end
			table.clear(holding)
		end
		local function bump()
			geometry:set(geometry:peek() + 1)
		end
		local moved = ctx.afterLayout(bump)
		local inScreenGui = false
		local function hold()
			release()
			local parent = root.Parent
			inScreenGui = root:FindFirstAncestorWhichIsA("ScreenGui") ~= nil
			if parent and parent:IsA("GuiObject") then
				table.insert(holding, parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(moved))
				table.insert(holding, parent:GetPropertyChangedSignal("AbsolutePosition"):Connect(moved))
			end
			bump()
		end
		runtime.connect(root, "AncestryChanged", hold)
		hold()
		Compose.cleanup(function()
			release()
			for _, connections in watched do
				for _, connection in connections do
					connection:Disconnect()
				end
			end
			table.clear(watched)
		end)
		local size = ctx.observe.AbsoluteSize(root)
		local literalMargin = kit.literal(spec.margin)
		local marginSpec = spec.margin
		local dynamicMargin = true
		local staticMargin = 0
		if not dynamicTheme then
			if marginSpec == nil then
				dynamicMargin = false
				staticMargin = kit.spacing("m", nil, literalMargin)
			elseif type(marginSpec) == "number" or type(marginSpec) == "string" then
				dynamicMargin = false
				staticMargin = kit.spacing(marginSpec, nil, literalMargin)
			end
		end
		local staticMarginLeft, staticMarginTop, staticMarginRight, staticMarginBottom =
			staticMargin, staticMargin, staticMargin, staticMargin
		local edgeSource = spec.edge
		local staticEdge: string? = if edgeSource == nil
			then "clamp"
			elseif type(edgeSource) == "string" then edgeSource
			else nil
		if staticEdge ~= nil then
			assert(EDGES[staticEdge] == true, "Facet WorldMarker edge must be clamp or hide")
		end
		local lastArrowX: number?, lastArrowY: number? = nil, nil
		Compose.watch(function(use: ComposeTypes.Use)
			local point = ctx.readSource(spec.anchor, use) :: Env.WorldAnchorPoint
			local arrowEnabled = if dynamicArrow then read(spec.arrow, use) ~= false else not staticArrowDisabled
			local edge: string
			if staticEdge ~= nil then
				edge = staticEdge
			else
				local dynamicEdge = read<<string?>>(spec.edge, use) or "clamp"
				assert(EDGES[dynamicEdge] == true, "Facet WorldMarker edge must be clamp or hide")
				edge = dynamicEdge
			end
			use(geometry)
			local factor = use(unit)
			local scale = if factor > 0 then factor else 1
			local rawExtent = use(size)
			local halfX, halfY = (rawExtent.X / scale) * 0.5, (rawExtent.Y / scale) * 0.5
			local marginLeft, marginTop, marginRight, marginBottom =
				staticMarginLeft, staticMarginTop, staticMarginRight, staticMarginBottom
			if dynamicMargin then
				local requested = read(spec.margin, use)
				if type(requested) == "table" then
					local sides = requested :: Types.Sides
					marginLeft = kit.spacing(if sides.left == nil then "m" else sides.left, use, literalMargin)
					marginTop = kit.spacing(if sides.top == nil then "m" else sides.top, use, literalMargin)
					marginRight = kit.spacing(if sides.right == nil then "m" else sides.right, use, literalMargin)
					marginBottom = kit.spacing(if sides.bottom == nil then "m" else sides.bottom, use, literalMargin)
				else
					local uniform =
						kit.spacing(if requested == nil then "m" else requested :: Types.Space, use, literalMargin)
					marginLeft, marginTop, marginRight, marginBottom = uniform, uniform, uniform, uniform
				end
			end
			local parent = root.Parent
			if not point.visible or point.x == nil or point.y == nil or not (parent and parent:IsA("GuiObject")) then
				setShown(false)
				return
			end
			local holder = parent :: GuiObject
			local x, y = point.x :: number, point.y :: number
			local gui = ctx.config.guiService
			if gui and inScreenGui then
				local ok, inset = pcall(gui.GetGuiInset, gui)
				if ok and typeof(inset) == "Vector2" then
					x, y = x - inset.X, y - inset.Y
				end
			end
			local origin, holderSize = holder.AbsolutePosition, holder.AbsoluteSize
			x, y = (x - origin.X) / scale, (y - origin.Y) / scale
			local roomX, roomY = holderSize.X / scale, holderSize.Y / scale
			local left, top = marginLeft + halfX, marginTop + halfY
			local right, bottom = roomX - marginRight - halfX, roomY - marginBottom - halfY
			local inside = point.onscreen ~= false and x >= left and x <= right and y >= top and y <= bottom
			local wasShown = shownState
			if inside then
				local sx, sy = math.round(x), math.round(y)
				local ddx, ddy = sx - placedX, sy - placedY
				if not placedOnce or ddx * ddx + ddy * ddy >= STILL_PIXELS_SQ or not wasShown then
					placedX, placedY, placedOnce = sx, sy, true
					root.Position = D2.fromOffset(sx, sy)
				end
				setClamped(false, arrowEnabled)
				setShown(true)
				return
			end
			if edge == "hide" then
				setShown(false)
				return
			end
			local cx, cy = (left + right) * 0.5, (top + bottom) * 0.5
			local dx, dy = x - cx, y - cy
			if math.abs(dx) < 0.001 and math.abs(dy) < 0.001 then
				dy = 1
			end
			local spanX, spanY = math.max(0, (right - left) * 0.5), math.max(0, (bottom - top) * 0.5)
			local reachEdge = math.min(
				if math.abs(dx) > 0.001 then spanX / math.abs(dx) else math.huge,
				if math.abs(dy) > 0.001 then spanY / math.abs(dy) else math.huge
			)
			local turned = math.atan2(dy, dx)
			local wasClamped = clampedState
			local delta = (turned - headingAngle + math.pi) % (2 * math.pi) - math.pi
			if math.abs(delta) >= STILL_RADIANS or not wasClamped then
				headingAngle = turned
				arrow.Rotation = math.deg(turned)
			end
			local angle = headingAngle
			local sx, sy = math.round(cx + dx * reachEdge), math.round(cy + dy * reachEdge)
			local ddx, ddy = sx - placedX, sy - placedY
			if not placedOnce or ddx * ddx + ddy * ddy >= STILL_PIXELS_SQ or not wasShown then
				placedX, placedY, placedOnce = sx, sy, true
				root.Position = D2.fromOffset(sx, sy)
			end
			local inset = (if dynamicPad then pad() else staticPadNumber) * 0.5
			local cos, sin = math.cos(angle), math.sin(angle)
			local reach = math.min(
				if math.abs(cos) > 0.001 then math.max(0, halfX - inset) / math.abs(cos) else math.huge,
				if math.abs(sin) > 0.001 then math.max(0, halfY - inset) / math.abs(sin) else math.huge
			)
			local arrowX, arrowY = math.round(cos * reach), math.round(sin * reach)
			if arrowX ~= lastArrowX or arrowY ~= lastArrowY then
				lastArrowX, lastArrowY = arrowX, arrowY
				arrow.Position = D2.new(0.5, arrowX, 0.5, arrowY)
			end
			setClamped(true, arrowEnabled)
			setShown(true)
		end)
		return root
	end)
end
