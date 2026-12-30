--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Engine = require("./engine_types")
local Environment = require("./environment_types")
local layoutKit = require("./layout_kit")
local glass = require("./glass")
local ControlTypes = require("./control_types")
local LayoutProps = require("./layout_props")

local SCREEN_KEYS =
	table.freeze({ "gap", "padding", "align", "distribute", "width", "height", "chrome", "surface", "ground" })

type Split = (
	spec: { [number]: ComposeTypes.Child? },
	keys: { string }
) -> ({ [unknown]: unknown }, { ComposeTypes.Child }, UISizeConstraint?)
type Side = "top" | "right" | "bottom" | "left"

local function marginOf(margins: Environment.SafeInsets, side: Side): number
	local margin = if side == "top"
		then margins.top
		elseif side == "right" then margins.right
		elseif side == "bottom" then margins.bottom
		else margins.left
	return margin or 0
end

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	kit: layoutKit.Kit,
	split: Split,
	plates: { [string]: string },
	corners: { [string]: string },
	layerOf: (frame: Frame) -> GuiBase2d?,
	frameProps: (properties: { [unknown]: unknown }) -> Engine.FrameNativeProps,
	paddingOf: (sides: { top: UDim, right: UDim, bottom: UDim, left: UDim }) -> Types.Padding
)
	local read, Compose, runtime = ctx.read, ctx.Compose, ctx.runtime
	UI.Screen = ctx.construct("Screen", function(spec: LayoutProps.ScreenProps): Frame
		local properties, children = split(spec, SCREEN_KEYS)
		local chrome = spec.chrome or "device"
		assert(
			chrome == "device" or chrome == "band" or chrome == "edge",
			"Facet UI.Screen: chrome must be device, band or edge"
		)
		local plate = plates[spec.surface or ""]
		assert(spec.surface == nil or plate ~= nil, "Facet UI.Screen: surface must be surface, panel or pane")
		local base: Types.Input<Types.Padding> = if spec.padding == nil then "m" else spec.padding
		local under = Compose.cell(0)
		local touch = Compose.cell(0)
		local clearance = Compose.cell<<{ [string]: number }?>>(nil)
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
					then value
					else { top = value, right = value, bottom = value, left = value }
				local margins = read<<(Environment.SafeInsets | "none")?>>(authored, use)
				local function side(name: Side, given: Types.Space?, extra: number, bar: number?): UDim
					local pixels = kit.spacing(given, use, authoredPadding) + extra
					local available = use(clearance)
					if available and chrome ~= "edge" then
						return ctx.types.UDim.new(0, pixels + math.max(available[name], bar or 0))
					end
					if type(margins) == "table" and chrome ~= "edge" then
						return ctx.types.UDim.new(0, pixels + math.max(marginOf(margins, name), bar or 0))
					end
					local fraction = if margins == nil and chrome ~= "edge" and distant(use) then FRACTION[name] else 0
					return ctx.types.UDim.new(fraction, pixels + (bar or 0))
				end
				return paddingOf({
					top = side("top", sides.top, 0, if chrome == "device" then use(under) else 0),
					right = side("right", sides.right, 0),
					bottom = side("bottom", sides.bottom, if chrome == "device" then use(touch) else 0),
					left = side("left", sides.left, 0),
				})
			end,
			width = spec.width,
			height = spec.height,
		}
		local frame = kit.stack(children, frameProps(properties), flow, true, "fill", "fill")
		kit.underTopbar(frame, under)
		if chrome == "device" then
			kit.touchClearance(frame, touch)
			Compose.watch(function(use: ComposeTypes.Use)
				frame:SetAttribute("FacetTouchClearance", use(touch))
			end)
		end
		if plate then
			glass.backdrop(ctx, frame, plate, corners[spec.surface or ""], spec.surface == "panel")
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
			local layer = layerOf(frame)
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
					local function remaining(name: Side, span: number, gap: number): number
						local inset = if type(margins) == "table"
							then marginOf(margins, name) * scale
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
end
