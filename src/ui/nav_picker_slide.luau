--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local Nav = require("./navigation_types")
local reducedMotion = require("./motion").reduced
local themeSupport = require("./theme_support")

export type SegmentBoxes = {
	[GuiObject]: {
		order: ComposeTypes.ReadOnlyValue<number>,
		size: ComposeTypes.ReadOnlyValue<Vector2>,
		at: ComposeTypes.ReadOnlyValue<Vector2>,
	},
}

local function create(ctx: Types.Context)
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local D2, V2 = ctx.types.UDim2, ctx.types.Vector2
	return function(
		picker: GuiObject,
		boxes: SegmentBoxes,
		currentOrder: ComposeTypes.ReadOnlyValue<number>,
		indicator: Types.Input<Nav.Indicator?>?
	): ()
		local reduced = reducedMotion(ctx)
		local spring = ctx.motionSpring("control")
		local laidOut = ctx.observe.AbsoluteContentSize(assert(picker:FindFirstChildWhichIsA("UIListLayout", true)))
		local seenOrder: number?, seenStrip: Vector2? = nil, nil
		local function reshaped(before: Vector2, after: Vector2): boolean
			if before.Y <= 0 or after.Y <= 0 then
				return math.abs(after.X - before.X) > 0.5 or math.abs(after.Y - before.Y) > 0.5
			end
			return math.abs(after.X * before.Y - before.X * after.Y) > 0.5 * math.max(before.Y, after.Y)
		end
		local function landsWithStrip(use: ComposeTypes.Use): boolean
			local strip = use(laidOut)
			if strip.X <= 0 or strip.Y <= 0 then
				return true
			end
			local order = use(currentOrder)
			local reflowed = seenStrip == nil or (order == seenOrder and reshaped(seenStrip, strip))
			seenOrder, seenStrip = order, strip
			return reduced(use) or reflowed
		end
		local sliding = runtime.spring(function(use: ComposeTypes.Use)
			local strip = use(laidOut)
			return if strip.X > 0
					and strip.Y > 0
					and read(indicator, use) ~= "underline"
					and not reduced(use)
				then use(currentOrder)
				else 0
		end, { period = spring.period, damping = spring.damping, tolerance = 1e-3, reducedMotion = landsWithStrip })
		local probe: Frame? = nil
		local _, slot = runtime.mount(function()
			probe = Host.Frame "SlideUnit" { Size = D2.fromScale(1, 1), Visible = false }
			return Host.Folder "Slide" { probe }
		end, picker)
		local basis = ctx.observe.AbsoluteSize(assert(probe))
		local content = ctx.observe.AbsolutePosition(assert(probe))
		local function rectAt(use: ComposeTypes.Use, order: number): (Vector2?, Vector2?)
			local whole = use(basis)
			if whole.X <= 0 or whole.Y <= 0 then
				return nil, nil
			end
			local room = use(laidOut)
			for _, box in boxes do
				if use(box.order) == order then
					local at = use(box.at) - use(content)
					local size = use(box.size)
					at = V2.new(math.clamp(at.X, 0, room.X), math.clamp(at.Y, 0, room.Y))
					size = V2.new(math.min(size.X, room.X - at.X), math.min(size.Y, room.Y - at.Y))
					return at / whole, size / whole
				end
			end
			return nil, nil
		end
		local rect = Compose.formula(function(use: ComposeTypes.Use): { Vector2 }?
			local strip = use(laidOut)
			if strip.X <= 0 or strip.Y <= 0 then
				return nil
			end
			local at = use(sliding)
			local low = math.floor(at)
			local fromAt, fromSize = rectAt(use, low)
			local toAt, toSize = rectAt(use, low + 1)
			local t = at - low
			if fromAt == nil or fromSize == nil or (t > 0 and (toAt == nil or toSize == nil)) then
				fromAt, fromSize = rectAt(use, use(currentOrder))
				t = 0
			end
			local origin, extent = fromAt, fromSize
			if origin == nil or extent == nil then
				return nil
			end
			if t > 0 and toAt ~= nil and toSize ~= nil then
				return { origin:Lerp(toAt, t), extent:Lerp(toSize, t) }
			end
			return { origin, extent }
		end)
		local shown = Compose.formula(function(use: ComposeTypes.Use): boolean
			return read(indicator, use) ~= "underline"
				and not reduced(use)
				and use(rect) ~= nil
				and use(currentOrder) ~= 0
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			themeSupport.setTag(runtime, picker, "facet-segmented-slides", use(shown))
		end)
		runtime.mount(function()
			return ctx.styled(
				Host.Frame "SelectionFill" {
					ZIndex = 0,
					Active = false,
					Visible = shown,
					Position = function(use: ComposeTypes.Use): UDim2
						local box = use(rect)
						return if box then D2.fromScale(box[1].X, box[1].Y) else D2.new()
					end,
					Size = function(use: ComposeTypes.Use): UDim2
						local box = use(rect)
						return if box then D2.fromScale(box[2].X, box[2].Y) else D2.new()
					end,
				},
				"segment-fill"
			)
		end, slot)
	end
end

return { create = create }
