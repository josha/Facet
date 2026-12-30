--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local layoutKit = require("./layout_kit")
local zoneKit = require("./composition_zones")

local lowered, leaned = zoneKit.lowered, zoneKit.leaned

type Side = "top" | "right" | "bottom" | "left"
type Edges = { left: number, right: number }
type Margins = { top: number, left: number, bottom: number, right: number }

local FRACTION = { top = 60 / 1080, bottom = 60 / 1080, left = 90 / 1920, right = 90 / 1920 }

local function marginOf(margins: Margins, name: Side): number
	return if name == "top"
		then margins.top
		elseif name == "right" then margins.right
		elseif name == "bottom" then margins.bottom
		else margins.left
end

local function track(
	ctx: Types.Context,
	kit: layoutKit.Kit,
	root: GuiObject,
	striped: boolean,
	distant: (ComposeTypes.Use) -> boolean,
	overscan: Types.Input<Types.OverscanInsets?>?,
	hostClearance: ComposeTypes.Value<number>,
	topGap: ComposeTypes.Value<number?>,
	bandEdges: ComposeTypes.Value<Edges>,
	nested: ComposeTypes.Value<{ [string]: number }?>
)
	local Compose, runtime = ctx.Compose, ctx.runtime
	local E = ctx.types.Enum
	local readOverscan = ctx.read<<Types.OverscanInsets?>>
	local host = ctx.observe.Parent(root)
	Compose.watch(function(use: ComposeTypes.Use)
		local parent = use(host)
		if parent == nil then
			hostClearance:set(0)
			return
		end
		local function read()
			local value = parent:GetAttribute("FacetTouchClearance")
			local list = parent:FindFirstChildWhichIsA("UIListLayout")
			local fromTop = list == nil or list.VerticalAlignment == E.VerticalAlignment.Top
			hostClearance:set(if fromTop and type(value) == "number" then value else 0)
		end
		local changed = parent:GetAttributeChangedSignal("FacetTouchClearance"):Connect(read)
		Compose.cleanup(function()
			changed:Disconnect()
		end)
		read()
	end)

	local owner = assert(Compose.currentOwner())
	local rescope = layoutKit.scope(Compose, owner)
	local framing = Compose.formula(function(use: ComposeTypes.Use): boolean
		return readOverscan(overscan, use) ~= nil or distant(use)
	end)
	local function measure()
		if Compose.owner.isDisposed(owner) then
			return
		end
		rescope()
		local layer = root:FindFirstAncestorWhichIsA("LayerCollector")
		topGap:set(nil)
		if layer == nil or not layer:IsA("GuiBase2d") or (root.Parent == layer and not framing:peek()) then
			bandEdges:set({ left = 0, right = 0 })
			nested:set(nil)
			return
		end
		local surface: GuiBase2d = layer
		rescope(function()
			local position, size = ctx.observe.AbsolutePosition(root), ctx.observe.AbsoluteSize(root)
			local origin = ctx.observe.AbsolutePosition(surface)
			local extent = ctx.observe.AbsoluteSize(surface)
			local unit = ctx.layoutUnit(root)
			local screenTop = kit.screenTop(surface)
			local bar = if striped and ctx.config.guiService
				then ctx.observe.TopbarInset(ctx.config.guiService)
				else nil
			Compose.watch(function(use: ComposeTypes.Use)
				local margins = readOverscan(overscan, use)
				local at, box, start, bounds = use(position), use(size), use(origin), use(extent)
				if
					not (type(margins) == "table" or (margins == nil and distant(use)))
					or box.X <= 0
					or bounds.X <= 0
				then
					nested:set(nil)
					topGap:set(nil)
					bandEdges:set({ left = 0, right = 0 })
					return
				end
				local scale, down = use(unit), use(screenTop)
				local function remaining(name: "top" | "right" | "bottom" | "left", span: number, gap: number): number
					local fraction: number = FRACTION[name]
					local inset = if type(margins) == "table" then marginOf(margins, name) * scale else span * fraction
					return math.max(0, inset - gap) / scale
				end
				local clear = remaining("top", bounds.Y + down, at.Y - start.Y + down)
				topGap:set(clear)
				local rect: Rect? = if bar then use(bar) else nil
				bandEdges:set(if rect and rect.Width > 0
					then {
						left = remaining("left", bounds.X, rect.Min.X) * scale,
						right = remaining("right", bounds.X, start.X + bounds.X - rect.Max.X) * scale,
					}
					else { left = 0, right = 0 })
				if root.Parent == layer then
					nested:set(nil)
					return
				end
				nested:set({
					top = clear,
					left = remaining("left", bounds.X, at.X - start.X),
					bottom = remaining("bottom", bounds.Y + down, start.Y + bounds.Y - at.Y - box.Y),
					right = remaining("right", bounds.X, start.X + bounds.X - at.X - box.X),
				})
			end)
		end)
	end
	runtime.connect(root, "AncestryChanged", measure)
	Compose.watch(function(use: ComposeTypes.Use)
		use(framing)
		measure()
	end)
end

local function zoneFrame(
	ctx: Types.Context,
	name: string,
	column: number,
	row: number,
	padding: (ComposeTypes.Use) -> UDim,
	children: { Frame },
	shift: ComposeTypes.ReadOnlyValue<zoneKit.Shift>,
	rows: ComposeTypes.ReadOnlyValue<zoneKit.Rows>,
	settled: ComposeTypes.ReadOnlyValue<Vector2>
): Frame
	local Host = ctx.Host
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local flowing = column == 2 and row ~= 2
	local wrapping = flowing and (#children ~= 1 or row == 3)
	local function packedWidth(use: ComposeTypes.Use): number
		return if wrapping then (if row == 1 then use(rows).top else use(rows).bottom) else 0
	end
	local fields: Types.FrameProps = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = V2.new((column - 1) / 2, (row - 1) / 2),
		ZIndex = if column == 2 then 2 else 1,
		Position = function(use: ComposeTypes.Use): UDim2
			local moved = use(shift)
			return D2.new((column - 1) / 2, leaned(moved, column, row), (row - 1) / 2, lowered(moved, column, row))
		end,
		Size = function(use: ComposeTypes.Use): UDim2
			local packed = packedWidth(use)
			local extent = use(settled)
			return if packed > 0 then D2.fromOffset(math.ceil(packed), extent.Y) else D2.fromOffset(extent.X, extent.Y)
		end,
		AutomaticSize = function(use: ComposeTypes.Use): Enum.AutomaticSize
			return if packedWidth(use) > 0 then E.AutomaticSize.Y else E.AutomaticSize.XY
		end,
		Host.UIListLayout {
			SortOrder = E.SortOrder.LayoutOrder,
			FillDirection = if flowing then E.FillDirection.Horizontal else E.FillDirection.Vertical,
			Wraps = flowing,
			ItemLineAlignment = if not flowing
				then E.ItemLineAlignment.Automatic
				elseif row == 1 then E.ItemLineAlignment.Start
				else E.ItemLineAlignment.End,
			VerticalAlignment = if flowing and row == 3 then E.VerticalAlignment.Bottom else E.VerticalAlignment.Top,
			HorizontalAlignment = if column == 1
				then E.HorizontalAlignment.Left
				elseif column == 2 then E.HorizontalAlignment.Center
				else E.HorizontalAlignment.Right,
			Padding = padding,
		},
	}
	for _, child in children do
		fields[#fields + 1] = child
	end
	return Host.Frame(fields, name)
end

return { FRACTION = FRACTION, marginOf = marginOf, track = track, zoneFrame = zoneFrame }
