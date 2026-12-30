--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local settle = require("./settle")
local NavigationProps = require("./navigation_props")
local sheetSpace = require("./nav_sheet_space")

type Samples = { { height: number, at: number } }
local HELD_PULL = 0.2

local function pull(
	ctx: Types.Context,
	spec: NavigationProps.SheetSpec,
	space: sheetSpace.Space,
	canDismiss: (ComposeTypes.Use?) -> boolean,
	now: () -> number,
	velocity: (Samples) -> number,
	close: (string) -> boolean
): ((ComposeTypes.Use?) -> number, () -> number, (number) -> (), (number) -> boolean, () -> boolean)
	local Compose, read, readSource = ctx.Compose, ctx.read, ctx.readSource
	local edge = space.edge
	local pull = Compose.cell(0)
	local pulling: { origin: number, moved: boolean, samples: Samples }? = nil
	local held = Compose.cell(false)
	local pullBack = settle(ctx, function(): number
		return 0
	end, ctx.motionSpring("sheet"))
	local function pulled(use: ComposeTypes.Use?): number
		if read(held, use) then
			return readSource(pull, use)
		end
		return readSource(pullBack.value, use) or readSource(pull, use)
	end
	local function toward(): number
		return if edge == "left" then -1 else 1
	end
	local function begin(x: number)
		if pulling == nil then
			local from = pulled()
			pullBack.halt()
			local finger = if canDismiss() then from else from / HELD_PULL
			pulling = { origin = x - finger * toward(), moved = false, samples = {} }
			pull:set(from)
			held:set(true)
		end
	end
	local function pullTo(x: number): boolean
		local current = pulling
		if current == nil then
			return false
		end
		local moved = math.abs(x - current.origin) > 4
		if moved then
			current.moved = true
		end
		local amount = math.max(0, (x - current.origin) * toward())
		pull:set(if canDismiss() then amount else amount * HELD_PULL)
		table.insert(current.samples, { height = pull:peek(), at = now() })
		return moved
	end
	local function release(): boolean
		local current = pulling
		pulling = nil
		if current == nil then
			return false
		end
		held:set(false)
		if not current.moved then
			pullBack.launch(pull:peek(), 0)
			pull:set(0)
			return true
		end
		local amount = pull:peek()
		local speed = velocity(current.samples)
		local width = math.min(parts.width(ctx, spec.width), space.across())
		if canDismiss() and (amount > width / 3 or speed > 600) then
			if close("drag") then
				return false
			end
		end
		pullBack.launch(amount, speed)
		pull:set(0)
		return false
	end
	Compose.cleanup(function()
		pulling = nil
	end)
	return pulled, toward, begin, pullTo, release
end

local function grabber(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces,
	space: sheetSpace.Space,
	detector: Instance,
	activated: (InputObject?, number?) -> (),
	gui: GuiService?,
	preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput>?,
	resizable: boolean,
	canDismiss: (ComposeTypes.Use?) -> boolean,
	stepTo: (number, ComposeTypes.Use?) -> sheetSpace.Detent?,
	select: (string) -> ()
): TextButton
	local Host, runtime = ctx.Host, ctx.runtime
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local from, showGrabber, outset = space.from, space.showGrabber, space.outset
	local HANDLE, RESERVED = space.handle, space.reserved
	local grabber = Host.TextButton "Grabber" {
		SelectionOrder = -2,
		Attributes = { FacetFocusPart = "DragHandle" },
		AnchorPoint = V2.new(0.5, 0.5),
		Position = function(use: ComposeTypes.Use): UDim2
			local side = from(use)
			local offset = surfaces.inset(0, RESERVED[side], nil, use) + HANDLE / 2
			return if side == "bottom"
				then D2.new(0.5, (outset("left", use) - outset("right", use)) / 2, 0, offset)
				elseif side == "left" then D2.new(1, -offset, 0.5, 0)
				else D2.new(0, offset, 0.5, 0)
		end,
		Visible = showGrabber,
		Size = function(use: ComposeTypes.Use)
			return if from(use) == "bottom" then D2.fromOffset(88, 44) else D2.fromOffset(44, 88)
		end,
		BackgroundTransparency = 1,
		ZIndex = 2,
		Text = "",
		AutoButtonColor = false,
		Activated = activated,
		detector,
		ctx.styled(
			Host.Frame "DragHandle" {
				AnchorPoint = V2.new(0.5, 0.5),
				Position = D2.fromScale(0.5, 0.5),
				Size = function(use: ComposeTypes.Use)
					return if from(use) == "bottom" then D2.fromOffset(36, 5) else D2.fromOffset(5, 36)
				end,
				BorderSizePixel = 0,
				Host.UICorner { CornerRadius = ctx.round },
			},
			"grabber"
		),
	}

	if gui and gui.GetPropertyChangedSignal and preferred then
		local selection = ctx.selection.observe()
		local pad = preferred
		runtime.decorate(assert(grabber:FindFirstChildWhichIsA("UIDragDetector")), {
			Enabled = function(use: ComposeTypes.Use): boolean
				return showGrabber(use) and not (use(pad) == E.PreferredInput.Gamepad and use(selection) == grabber)
			end,
		})
	end
	UI.adjustable(grabber, {
		axis = "horizontal",
		enabled = function(use: ComposeTypes.Use): boolean
			return showGrabber(use) and (resizable or canDismiss(use))
		end,
		onAdjust = function(direction: number)
			local target = stepTo(direction)
			if target then
				select(target.id)
			end
		end,
		canAdjust = function(direction: number, use: ComposeTypes.Use?): boolean
			return stepTo(direction, use) ~= nil
		end,
	})
	return grabber
end

return { pull = pull, grabber = grabber }
