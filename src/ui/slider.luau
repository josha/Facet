--!strict
local pointerDragOf = require("./pointer_drag")
local inputKit = require("./input_kit")
local valueModel = require("./input_value")
local InputTypes = require("./input_types")
local Shared = require("./types")
local ControlTypes = require("./control_types")
local ComposeTypes = require("../vendor/compose/src/core")

type Spec = InputTypes.SliderImplementationProps
type Range = InputTypes.SliderRange
type Thumb = InputTypes.SliderThumb

local SLIDER_KEYS = {
	"value",
	"min",
	"max",
	"step",
	"format",
	"enabled",
	"onChange",
	"onCommit",
	"label",
	"tapToPosition",
	"row",
	"thumbImage",
	"trackImage",
	"axis",
	"range",
	"minGap",
	"thumb",
	"thumbContent",
	"trackContent",
	"rotation",
	"controlSize",
	"contained",
}
local THICKNESS: { [string]: number } = { xsmall = 3, compact = 4, regular = 6, large = 8 }
local VALUE_SAMPLES = 11
local KNOB = 24

local function finite(value: unknown): number?
	return if type(value) == "number" and value == value and math.abs(value) < math.huge then value else nil
end

return function(ctx: Shared.Context, UI: ControlTypes.Controls, kit: inputKit.Kit): ()
	local runtime, Host, Compose, read = ctx.runtime, ctx.Host, ctx.Compose, ctx.read
	local readSource = ctx.readSource
	local D, D2, V2, E = ctx.types.UDim, ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local dynamic = kit.dynamic
	local function derive<T>(compute: (ComposeTypes.Use?) -> T, ...: unknown): Shared.Input<T>
		for index = 1, select("#", ...) do
			if dynamic((select(index, ...))) then
				return compute
			end
		end
		return compute(nil)
	end
	local function enabledLive(spec: Spec): boolean
		local state = (spec :: unknown) :: { enabled: unknown, disabled: unknown, busy: unknown }
		return dynamic(state.enabled) or dynamic(state.disabled) or dynamic(state.busy)
	end
	local function construction(spec: Spec)
		for _, key in { "axis", "range", "minGap", "thumb", "tapToPosition" } do
			local source = (spec :: { [unknown]: unknown })[key]
			if dynamic(source) then
				error(`Facet UI.Slider: {key} is decided at construction; pass a plain value`, 0)
			end
		end
		assert(spec.axis == nil or spec.axis == "x" or spec.axis == "y", "Facet UI.Slider: axis must be x or y")
		assert(
			spec.thumb == nil or spec.thumb == "always" or spec.thumb == "auto" or spec.thumb == "none",
			"Facet UI.Slider: thumb must be always | auto | none"
		)
		assert(spec.range == nil or type(spec.range) == "boolean", "Facet UI.Slider: range must be a boolean")
		assert(
			spec.thumbContent == nil or type(spec.thumbContent) == "function",
			"Facet UI.Slider: thumbContent must be a function"
		)
		assert(
			spec.trackContent == nil or type(spec.trackContent) == "function",
			"Facet UI.Slider: trackContent must be a function"
		)
		if spec.thumbContent and spec.thumbImage then
			error("Facet UI.Slider: thumbImage and thumbContent both draw the handle; pass one", 0)
		end
		if spec.trackContent and spec.trackImage then
			error("Facet UI.Slider: trackImage and trackContent both draw the track; pass one", 0)
		end
		if spec.controlSize ~= nil then
			ctx.controlSize(spec.controlSize, "height")
		end
	end
	local function thickness(spec: Spec, use: ComposeTypes.Use?): number
		local rung = read<<Shared.ControlSize?>>(spec.controlSize, use)
		return THICKNESS[rung or "regular"] or THICKNESS.regular
	end
	local function unrotate(track: GuiObject, position: Vector2 | Vector3, degrees: number): (number, number)
		local size, at = track.AbsoluteSize, track.AbsolutePosition
		local cx, cy = at.X + size.X / 2, at.Y + size.Y / 2
		local dx, dy = position.X - cx, position.Y - cy
		if degrees % 360 ~= 0 then
			local a = -math.rad(degrees)
			dx, dy = dx * math.cos(a) - dy * math.sin(a), dx * math.sin(a) + dy * math.cos(a)
		end
		return dx + size.X / 2, dy + size.Y / 2
	end
	local function travelAt(
		track: GuiObject,
		position: Vector2 | Vector3,
		vertical: boolean,
		degrees: number
	): (number, number)
		local size = track.AbsoluteSize
		local x, y = unrotate(track, position, degrees)
		if vertical then
			return size.Y - y, size.Y
		end
		return x, size.X
	end
	local function fractionAt(point: number, length: number, side: number): number?
		local travel = length - side
		if length <= 0 then
			return nil
		end
		return if travel > 0 then (point - side / 2) / travel else 0.5
	end
	local function inset(fraction: number, side: number): number
		return math.round((0.5 - fraction) * side)
	end
	local function knob(
		spec: Spec,
		name: string,
		thumb: Thumb,
		value: (ComposeTypes.Use?) -> number,
		fraction: (ComposeTypes.Use?) -> number,
		dragging: ComposeTypes.ReadOnlyValue<boolean>,
		shown: (ComposeTypes.Use) -> boolean,
		vertical: boolean,
		target: boolean,
		extent: ComposeTypes.Value<number>
	): Frame
		local knobSize = function(use: ComposeTypes.Use?): number
			if spec.controlSize == nil then
				return KNOB
			end
			local icon = ctx.controlSize(spec.controlSize, "iconSize", use)
			return math.max(8, KNOB + icon - ctx.controlSize("regular", "iconSize", use))
		end
		local mode = spec.thumb or "always"
		local sizeSources = if spec.controlSize == nil then nil else ctx.config.theme
		local knobBox = derive(function(use: ComposeTypes.Use?): UDim2
			local side = knobSize(use)
			return D2.fromOffset(side, side)
		end, spec.controlSize, sizeSources)
		local knobFloor = derive(function(use: ComposeTypes.Use?): Vector2
			local side = knobSize(use)
			return V2.new(side, side)
		end, spec.controlSize, sizeSources)
		local visible: Shared.Input<boolean>? = if mode == "always" then nil elseif mode == "none" then false else shown
		local markName = if name == "ThumbStop" then "Thumb" else "Knob"
		local position = function(use: ComposeTypes.Use)
			local f, side = fraction(use), use(extent)
			local shift = inset(f, side)
			return if vertical then D2.new(0.5, 0, 1 - f, -shift) else D2.new(f, shift, 0.5, 0)
		end
		local function painted(partName: string, at: Shared.Input<UDim2>, zIndex: number?): Frame
			return kit.paintedPart({
				Name = partName,
				AnchorPoint = V2.new(0.5, 0.5),
				Position = at,
				Size = knobBox,
				Visible = visible,
				ZIndex = zIndex,
				Host.UICorner { CornerRadius = ctx.round },
			}, spec.thumbImage, "slider-thumb", "sliderThumb")
		end
		local function measure(art: GuiObject): ()
			if spec.thumb == "none" then
				return
			end
			local measured = ctx.observe.AbsoluteSize(art)
			Compose.watch(function(use: ComposeTypes.Use)
				local box: Vector2 = use(measured)
				local side = if vertical then box.Y else box.X
				extent:set(if side > 0 then side else knobSize(use))
			end)
		end
		local content = spec.thumbContent
		if not target and not content then
			local part = painted(name, position, 3)
			measure(part)
			return part
		end
		local mark: GuiObject
		if content then
			local built = content({
				thumb = thumb,
				value = Compose.formula(value),
				fraction = Compose.formula(fraction),
				dragging = dragging,
				enabled = Compose.formula(function(use: ComposeTypes.Use)
					return kit.enabled(spec, use)
				end),
			})
			mark = Host.Frame(markName)({
				BackgroundTransparency = 1,
				AnchorPoint = V2.new(0.5, 0.5),
				Position = D2.fromScale(0.5, 0.5),
				Size = D2.fromOffset(0, 0),
				AutomaticSize = E.AutomaticSize.XY,
				Visible = visible,
				Host.UISizeConstraint { MinSize = knobFloor },
				Host.UIListLayout {
					HorizontalAlignment = E.HorizontalAlignment.Center,
					VerticalAlignment = E.VerticalAlignment.Center,
				},
				built,
			})
		else
			mark = painted(markName, D2.fromScale(0.5, 0.5))
		end
		measure(if content then mark:FindFirstChildWhichIsA("GuiObject") or mark else mark)
		local holder: Shared.FrameProps = {
			Name = name,
			AnchorPoint = V2.new(0.5, 0.5),
			Position = position,
			Size = if target then D2.fromOffset(44, 44) else D2.fromOffset(0, 0),
			AutomaticSize = if target then nil else E.AutomaticSize.XY,
			ZIndex = 3,
			BackgroundTransparency = 1,
			if target then mark else Host.UISizeConstraint { MinSize = knobFloor },
			if target then Host.UICorner { CornerRadius = D.new(0.5, 0) } else mark,
		}
		return Host.Frame(holder)
	end

	local slider = ctx.construct("Slider", function(spec: Spec): Frame
		construction(spec)
		local isRange = spec.range == true
		local vertical = spec.axis == "y"
		local mode = spec.thumb or "always"
		local model = valueModel(spec, read)
		local gap = spec.minGap or 0
		assert(
			spec.minGap == nil or (finite(spec.minGap) and gap >= 0 and gap <= model.max - model.min),
			"Facet UI.Slider: minGap must be a number from 0 to the width of the range"
		)
		local function problem(pair: unknown): string?
			if type(pair) ~= "table" then
				return "a range value is { lower, upper }"
			end
			local fields = pair :: { [string]: unknown }
			local low, high = finite(fields.lower), finite(fields.upper)
			if low == nil or high == nil then
				return "a range value has finite lower and upper numbers"
			end
			if low > high then
				return `lower {low} is above upper {high}`
			end
			if high - low < gap - 1e-9 then
				return `the pair {low}-{high} is narrower than minGap {gap}`
			end
			return nil
		end
		if isRange then
			local initial = read<<Range>>(spec.value :: Shared.Input<Range>)
			local why = problem(initial)
			if why then
				error(`Facet UI.Slider: {why}`, 0)
			end
		else
			assert(type(read(spec.value)) == "number", "Facet.Slider: value must resolve to a number")
		end
		assert(
			kit.writable(spec.value) or type(spec.onChange) == "function",
			"Facet.Slider: editing a read-only value requires onChange"
		)
		local pointer, preferred = pointerDragOf(ctx)
		local function pointerDrag(use: ComposeTypes.Use): boolean
			return kit.enabled(spec, use) and pointer(use)
		end
		local degrees = function(use: ComposeTypes.Use?): number
			local turn = read<<number?>>(spec.rotation, use)
			assert(turn == nil or finite(turn), "Facet UI.Slider: rotation must be a finite number of degrees")
			return turn or 0
		end
		local track: Frame
		local extents: { [Thumb]: ComposeTypes.Value<number> } = {}
		local function extent(thumb: Thumb): ()
			extents[thumb] = Compose.cell(if mode == "none" then 0 else KNOB)
		end
		if isRange then
			extent("lower")
			extent("upper")
		else
			extent("value")
		end
		local function extentOf(thumb: Thumb): ComposeTypes.Value<number>
			return assert(extents[thumb])
		end
		local dragging = Compose.cell(false)
		local hovered = Compose.cell(false)
		local selectedInside = Compose.cell(false)
		local function shown(use: ComposeTypes.Use): boolean
			if mode == "none" then
				return false
			end
			if mode == "always" then
				return true
			end
			return use(hovered) or use(selectedInside) or use(dragging) or use(preferred) == E.PreferredInput.Touch
		end
		local diagnostics: { string } = {}
		local last: Range? = if isRange then table.clone(read<<Range>>(spec.value :: Shared.Input<Range>)) else nil
		local legal = Compose.cell(last)
		if isRange then
			Compose.watch(function(use: ComposeTypes.Use)
				local pair = read<<Range>>(spec.value :: Shared.Input<Range>, use)
				local why = problem(pair)
				if why then
					if diagnostics[#diagnostics] ~= why then
						table.insert(diagnostics, why)
						if #diagnostics > 16 then
							table.remove(diagnostics, 1)
						end
					end
					return
				end
				legal:set({ lower = pair.lower, upper = pair.upper })
			end)
		end
		local function pair(use: ComposeTypes.Use?): Range
			return assert(readSource(legal, use))
		end
		local function endOf(thumb: Thumb, use: ComposeTypes.Use?): number
			local current = pair(use)
			return if thumb == "lower" then current.lower else current.upper
		end
		local function single(use: ComposeTypes.Use?): number
			return read<<number>>(spec.value :: Shared.Input<number>, use)
		end
		local detent = ctx.haptic(true)
		local function writeSingle(value: number)
			if spec.onChange then
				(spec.onChange :: (number) -> ())(value)
			else
				(spec.value :: ComposeTypes.Value<number>):set(value)
			end
		end
		local function proposeSingle(value: number): boolean
			if not kit.enabled(spec) then
				return false
			end
			local nextValue = model.quantize(value)
			if single() == nextValue then
				return false
			end
			writeSingle(nextValue)
			local moved = single() == nextValue
			if moved and detent and spec.step ~= nil then
				detent:Play()
			end
			return moved
		end
		local function proposePair(nextPair: Range, thumb: Thumb): boolean
			if not kit.enabled(spec) then
				return false
			end
			local current = pair()
			if current.lower == nextPair.lower and current.upper == nextPair.upper then
				return false
			end
			if spec.onChange then
				(spec.onChange :: (Range, InputTypes.SliderChange) -> ())(
					{ lower = nextPair.lower, upper = nextPair.upper },
					{ thumb = thumb }
				)
			else
				(spec.value :: ComposeTypes.Value<Range>):set({ lower = nextPair.lower, upper = nextPair.upper })
			end
			if detent and spec.step ~= nil then
				detent:Play()
			end
			return true
		end
		local function moveThumb(thumb: Thumb, value: number): boolean
			local current = pair()
			local nextPair = { lower = current.lower, upper = current.upper }
			if thumb == "lower" then
				nextPair.lower = math.min(model.quantize(value), current.upper - gap)
				nextPair.lower = math.max(nextPair.lower, model.min)
			else
				nextPair.upper = math.max(model.quantize(value), current.lower + gap)
				nextPair.upper = math.min(nextPair.upper, model.max)
			end
			return proposePair(nextPair, thumb)
		end
		local function commit(thumb: Thumb)
			local onCommit = spec.onCommit
			if onCommit then
				if isRange then
					local callback = onCommit :: (Range, InputTypes.SliderChange) -> ()
					local current = pair()
					callback({ lower = current.lower, upper = current.upper }, { thumb = thumb })
				else
					(onCommit :: (number) -> ())(single())
				end
			end
		end

		local gesture: { thumb: Thumb, snapshot: number | Range }? = nil
		local function cancel()
			local active = gesture
			if active == nil then
				return
			end
			gesture = nil
			dragging:set(false)
			local snapshot = active.snapshot
			if type(snapshot) == "table" then
				proposePair({ lower = snapshot.lower, upper = snapshot.upper }, active.thumb)
			elseif single() ~= snapshot then
				writeSingle(snapshot)
			end
		end
		local function begin(thumb: Thumb)
			gesture = { thumb = thumb, snapshot = if isRange then table.clone(pair()) else single() }
			dragging:set(true)
		end
		local function drive(position: Vector2 | Vector3)
			local active = gesture
			if active == nil then
				return
			end
			local point, length = travelAt(track, position, vertical, degrees())
			local f = fractionAt(point, length, extentOf(active.thumb):peek())
			if f == nil then
				return
			end
			local value = model.min + math.clamp(f, 0, 1) * (model.max - model.min)
			if isRange then
				moveThumb(active.thumb, value)
			else
				proposeSingle(value)
			end
		end
		local function finish()
			local active = gesture
			if active == nil then
				return
			end
			gesture = nil
			dragging:set(false)
			commit(active.thumb)
		end
		local function nearest(position: Vector2 | Vector3): Thumb
			local point, length = travelAt(track, position, vertical, degrees())
			local current = pair()
			local function centre(thumb: Thumb): number
				local side = extentOf(thumb):peek()
				return side / 2 + model.fraction(endOf(thumb)) * math.max(0, length - side)
			end
			local low, high = centre("lower"), centre("upper")
			if current.lower == current.upper then
				if point < low then
					return "lower"
				elseif point > high then
					return "upper"
				end
				return if current.lower <= model.min then "upper" else "lower"
			end
			return if math.abs(point - low) <= math.abs(point - high) then "lower" else "upper"
		end
		local function detector(start: (Vector2) -> ()): UIDragDetector
			return Host.UIDragDetector "Drag" {
				ResponseStyle = E.UIDragDetectorResponseStyle.CustomOffset,
				Enabled = pointerDrag,
				DragStart = function(position)
					if kit.enabled(spec) then
						start(position)
					end
				end,
				DragContinue = drive,
				DragEnd = finish,
			}
		end
		local fraction = model.fraction
		assert(
			spec.contained == nil or type(spec.contained) == "boolean",
			"Facet UI.Slider: contained must be a boolean"
		)
		local contained = spec.contained == true
		local thin = function(use: ComposeTypes.Use?): number
			local knob: number = if contained
				then ctx.readSource(extentOf(if isRange then "lower" else "value"), use)
				else 0
			if knob > 0 then
				return knob
			end
			return thickness(spec, use)
		end
		local function railCorner(): UICorner
			return if contained then Host.UICorner({ CornerRadius = ctx.round }) else ctx.corner(3)
		end
		local trackChildren: { ComposeTypes.Child } = {}
		if spec.trackContent then
			local content = spec.trackContent()
			table.insert(
				trackChildren,
				Host.Frame "TrackContent" {
					BackgroundTransparency = 1,
					AnchorPoint = V2.new(0.5, 0.5),
					Position = D2.fromScale(0.5, 0.5),
					Size = D2.fromScale(1, 1),
					Host.UIListLayout {
						HorizontalAlignment = E.HorizontalAlignment.Center,
						VerticalAlignment = E.VerticalAlignment.Center,
					},
					content,
				}
			)
		else
			table.insert(
				trackChildren,
				kit.paintedPart({
					Name = "Rail",
					Size = derive(function(use: ComposeTypes.Use?)
						return if vertical then D2.new(0, thin(use), 1, 0) else D2.new(1, 0, 0, thin(use))
					end, spec.controlSize, if contained then thin else nil),
					Position = D2.fromScale(if vertical then 0.5 else 0, 0.5),
					AnchorPoint = V2.new(if vertical then 0.5 else 0, 0.5),
					railCorner(),
				}, spec.trackImage, "slider-rail", "sliderTrack")
			)
			local fill = ctx.styled(
				Host.Frame "Fill" {
					Size = function(use: ComposeTypes.Use)
						local low, high = 0, 0
						local lowShift, highShift = 0, 0
						if isRange then
							local current = pair(use)
							low = fraction(current.lower)
							high = fraction(current.upper)
							lowShift = inset(low, use(extentOf("lower")))
							highShift = inset(high, use(extentOf("upper")))
						else
							high = fraction(single(use))
							highShift = inset(high, use(extentOf("value")))
						end
						return if vertical
							then D2.new(0, thin(use), high - low, highShift - lowShift)
							else D2.new(high - low, highShift - lowShift, 0, thin(use))
					end,
					Position = function(use: ComposeTypes.Use)
						local low = if isRange then fraction(pair(use).lower) else 0
						local shift = if isRange then inset(low, use(extentOf("lower"))) else 0
						return if vertical then D2.new(0.5, 0, 1 - low, -shift) else D2.new(low, shift, 0.5, 0)
					end,
					AnchorPoint = V2.new(if vertical then 0.5 else 0, if vertical then 1 else 0.5),
					railCorner(),
				},
				"slider-fill"
			)
			ctx.skin(fill, "barFill")
			table.insert(trackChildren, fill)
		end
		local thumbStop = not isRange and mode == "always" and spec.thumbContent == nil
		local handles: { [Thumb]: Frame } = {}
		if isRange then
			for index = 1, 2 do
				local thumb: Thumb = if index == 1 then "lower" else "upper"
				local handle = knob(
					spec,
					if thumb == "lower" then "HandleLower" else "HandleUpper",
					thumb,
					function(use)
						return endOf(thumb, use)
					end,
					function(use)
						return fraction(endOf(thumb, use))
					end,
					dragging,
					shown,
					vertical,
					true,
					extentOf(thumb)
				)
				runtime.mountFragment(function()
					return {
						detector(function()
							begin(thumb)
						end),
					}
				end, handle)
				handles[thumb] = handle
				table.insert(trackChildren, handle)
			end
		else
			local handle = knob(spec, if thumbStop then "ThumbStop" else "Thumb", "value", single, function(use)
				return fraction(single(use))
			end, dragging, shown, vertical, thumbStop, extentOf("value"))
			handles.value = handle
			table.insert(trackChildren, handle)
		end
		table.insert(
			trackChildren,
			detector(function(position)
				begin(if isRange then nearest(position) else "value")
				if spec.tapToPosition ~= false then
					drive(position)
				end
			end)
		)
		table.insert(trackChildren, Host.UISizeConstraint { MinSize = V2.new(44, 44) })
		local trackProps: Shared.FrameProps = {
			Name = "Track",
			Size = if vertical then D2.new(0, 44, 1, 0) else D2.new(1, 0, 0, 44),
			BackgroundTransparency = 1,
			Rotation = if spec.rotation ~= nil then degrees else nil,
		}
		for _, child in trackChildren do
			trackProps[#trackProps + 1] = child
		end
		track = ctx.styled(Host.Frame(trackProps), "slider-track")
		local trackSlot = track
		if spec.rotation ~= nil then
			runtime.decorate(track, { Size = D2.fromScale(1, 1) })
			trackSlot = Host.Frame "TrackSlot" {
				Size = trackProps.Size,
				BackgroundTransparency = 1,
				Host.UISizeConstraint { MinSize = V2.new(44, 44) },
				track,
			}
		end
		local state = if mode ~= "always" and mode ~= "none" then ctx.observe.GuiState(track) else nil
		local previousInput = preferred:peek()
		Compose.watch(function(use: ComposeTypes.Use)
			if state then
				hovered:set(use(state) == E.GuiState.Hover)
			end
			local currentInput = use(preferred)
			if currentInput ~= previousInput then
				previousInput = currentInput
				cancel()
			end
		end)
		local trackLabel = (if spec.row then spec.row.title else nil) or spec.label
		if enabledLive(spec) then
			Compose.watch(function(use: ComposeTypes.Use)
				if not kit.enabled(spec, use) then
					cancel()
				end
			end)
		end
		local function longestText(use: ComposeTypes.Use?): string
			local span = model.max - model.min
			local increment = read<<number?>>(spec.step, use) or span / 97
			local steps = math.floor(span / increment)
			local first, second, firstLength, secondLength = "", "", 0, 0
			local function consider(value: number)
				local text = model.format(model.quantize(value))
				local length = utf8.len(text) or #text
				if length > firstLength then
					second, secondLength = first, firstLength
					first, firstLength = text, length
				elseif length > secondLength and text ~= first then
					second, secondLength = text, length
				end
			end
			for sample = 0, VALUE_SAMPLES do
				consider(model.min + math.floor(steps * sample / VALUE_SAMPLES) * increment)
			end
			consider(model.max - increment)
			consider(model.max)
			return (string.gsub(if isRange then `{second} – {first}` else first, "%d", "0"))
		end
		local readout = ctx.text({
			Name = "Value",
			Text = if isRange
				then function(use: ComposeTypes.Use)
					local current = pair(use)
					return `{model.format(current.lower)} – {model.format(current.upper)}`
				end
				else "",
			AutomaticSize = E.AutomaticSize.XY,
		})
		local valueCell: GuiObject = readout
		if not spec.row and not vertical then
			local longest = longestText()
			local reserves = (utf8.len(longest) or #longest) > 5
			runtime.decorate(readout, {
				Size = if reserves then D2.fromScale(1, 0) else D2.fromOffset(44, 0),
				AutomaticSize = E.AutomaticSize.XY,
				TextXAlignment = E.TextXAlignment.Right,
			})
			if reserves then
				valueCell = Host.Frame "ValueRoom" {
					BackgroundTransparency = 1,
					Size = D2.fromOffset(44, 0),
					AutomaticSize = E.AutomaticSize.XY,
					ctx.text({
						Name = "LongestValue",
						Text = if type(spec.step) == "number" or spec.step == nil then longest else longestText,
						TextTransparency = 1,
						AutomaticSize = E.AutomaticSize.XY,
					}),
					readout,
				}
			end
		end
		local parts: { ComposeTypes.Child } = {}
		local captions: { GuiObject } = {}
		if spec.row then
			local row = spec.row
			local header: { ComposeTypes.Child } = { readout }
			if spec.label or row.title then
				table.insert(
					header,
					1,
					ctx.text({
						Name = "Title",
						Text = row.title or spec.label,
						Size = D2.fromOffset(0, 0),
						AutomaticSize = E.AutomaticSize.Y,
						TextWrapped = true,
						Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
					})
				)
			end
			if row.icon then
				table.insert(header, 1, ctx.icon(row.icon, { Name = "LeadingIcon" }))
			end
			local heading =
				ctx.row(header, { Name = "Header", Size = D2.new(1, 0, 0, 0), AutomaticSize = E.AutomaticSize.Y })
			assert(heading:FindFirstChildWhichIsA("UIListLayout")).VerticalAlignment = E.VerticalAlignment.Center
			table.insert(captions, heading)
			if row.description then
				table.insert(
					captions,
					ctx.text({
						Name = "Description",
						Text = row.description,
						Size = D2.new(1, 0, 0, 0),
						AutomaticSize = E.AutomaticSize.Y,
						TextWrapped = true,
					})
				)
			end
			table.insert(captions, trackSlot)
		else
			if spec.label then
				table.insert(
					parts,
					ctx.text({
						Name = "Label",
						Text = spec.label,
						TextTruncate = E.TextTruncate.AtEnd,
						Host.UIFlexItem { FlexMode = E.UIFlexMode.Shrink },
						Host.UIPadding { PaddingRight = ctx.types.UDim.new(0, KNOB / 2 + 8) },
						AutomaticSize = E.AutomaticSize.XY,
					})
				)
			end
			if not vertical then
				runtime.decorate(trackSlot, { Size = D2.fromOffset(0, 44) })
			end
			runtime.mount(function()
				return Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill }
			end, trackSlot)
			table.insert(parts, trackSlot)
			table.insert(parts, valueCell)
		end
		local native = ctx.props(spec, SLIDER_KEYS, {
			BackgroundTransparency = 1,
			Selectable = function(use: ComposeTypes.Use): boolean
				return kit.stopEnabled(spec, use)
			end,
			Size = if vertical then D2.new(0, 0, 1, 0) else D2.new(1, 0, 0, 0),
			AutomaticSize = if vertical then E.AutomaticSize.X else E.AutomaticSize.Y,
		})
		local node: Frame
		if spec.row and not vertical then
			local content, size, mark = ctx.listRow({
				captions = captions,
				described = true,
				controlSize = spec.controlSize,
			})
			if spec.Size == nil then
				native.Size = size
				native.AutomaticSize = spec.AutomaticSize or E.AutomaticSize.Y
			end
			native[#native + 1] = content
			native[#native + 1] = Host.UIPadding {}
			node = ctx.styled(Host.Frame(native), "slider")
			mark(node)
			node:AddTag("facet-slider-settings")
		else
			node = ctx.styled(
				if spec.row
					then ctx.column(captions, native)
					elseif vertical then ctx.column(parts, native)
					else ctx.row(parts, native),
				"slider"
			)
		end
		if vertical then
			assert(node:FindFirstChildWhichIsA("UIListLayout")).HorizontalAlignment = E.HorizontalAlignment.Center
		elseif not spec.row then
			assert(node:FindFirstChildWhichIsA("UIListLayout")).VerticalAlignment = E.VerticalAlignment.Center
		end
		local gui = ctx.config.services.GuiService
		local selection = if gui then ctx.selection.observe() else nil
		if selection then
			local observed = selection
			Compose.watch(function(use: ComposeTypes.Use)
				selectedInside:set(use(observed) == node)
			end)
		end
		local function relative(part: Instance): string
			local names = {}
			local at: Instance? = part
			while at and at ~= node do
				table.insert(names, 1, at.Name)
				at = at.Parent
			end
			return table.concat(names, "/")
		end
		if not isRange then
			kit.attributes(node, {
				AccessibleLabel = function(use: ComposeTypes.Use): string
					local named = if trackLabel == nil
						then nil
						elseif type(trackLabel) == "string" then trackLabel
						else ctx.readSource(trackLabel, use)
					return if named and named ~= "" then named else model.format(single(use))
				end,
			})
			node:SetAttribute("FacetFocusPart", relative(if thumbStop then handles.value else track))
			kit.adjustment(node, (spec :: unknown) :: InputTypes.AdjustmentState, function(direction)
				if proposeSingle(model.stepped(single(), direction)) then
					commit("value")
				end
			end, cancel, model.min, model.max, { vertical = vertical, guard = true })
			kit.valueAttributes(node, single, model, readout)
		else
			local function thumbLabel(use: ComposeTypes.Use, thumb: string): string
				local named = read(spec.label, use)
				return ctx.phrase(
					"Facet.RangeThumb",
					"{range} {thumb}",
					{ range = if named and named ~= "" then named else "Range", thumb = thumb },
					use
				)
			end
			local adjusting = Compose.cell<<Thumb>>("lower")
			if selection then
				local observed = selection
				Compose.watch(function(use: ComposeTypes.Use)
					if use(observed) ~= node then
						adjusting:set("lower")
					end
				end)
			end
			Compose.watch(function(use: ComposeTypes.Use)
				local thumb = use(adjusting)
				node:SetAttribute("adjusting", thumb)
				node:SetAttribute("FacetFocusPart", relative(handles[thumb]))
			end)
			kit.attributes(node, {
				AccessibleLabel = function(use: ComposeTypes.Use): string
					return thumbLabel(use, use(adjusting))
				end,
			})
			kit.adjustment(
				node,
				(spec :: unknown) :: InputTypes.AdjustmentState,
				function(direction)
					local thumb: Thumb = adjusting:peek()
					if moveThumb(thumb, model.stepped(endOf(thumb), direction)) then
						commit(thumb)
					end
				end,
				cancel,
				model.min,
				model.max,
				{
					vertical = vertical,
					guard = true,
					arrows = function(use: ComposeTypes.Use, direction: number): boolean
						local base = endOf(use(adjusting), use)
						return if direction < 0 then base > model.min else base < model.max
					end,
					extra = function(active: (ComposeTypes.Use) -> boolean)
						ctx.action(node, "SwitchThumb", { E.KeyCode.ButtonA, E.KeyCode.Return }, active, function()
							local keyboard = ctx.config.services.UserInputService
							if keyboard and keyboard.GetFocusedTextBox and keyboard:GetFocusedTextBox() then
								return
							end
							adjusting:set(if adjusting:peek() == "lower" then "upper" else "lower")
						end, { priority = 5000 })
					end,
				}
			)
			for index = 1, 2 do
				local thumb: Thumb = if index == 1 then "lower" else "upper"
				kit.attributes(handles[thumb], {
					AccessibleLabel = function(use: ComposeTypes.Use): string
						return thumbLabel(use, thumb)
					end,
					value = function(use: ComposeTypes.Use): number
						return endOf(thumb, use)
					end,
					minimum = model.min,
					maximum = model.max,
				})
			end
			kit.attributes(node, {
				lower = function(use: ComposeTypes.Use)
					return pair(use).lower
				end,
				upper = function(use: ComposeTypes.Use)
					return pair(use).upper
				end,
				minimum = model.min,
				maximum = model.max,
				semanticValue = function(use: ComposeTypes.Use)
					local current = pair(use)
					return `{model.format(current.lower)} to {model.format(current.upper)} of {model.min} to {model.max}`
				end,
				diagnostics = function(use: ComposeTypes.Use)
					use(legal)
					read<<Range>>(spec.value :: Shared.Input<Range>, use)
					return table.concat(diagnostics, "\n")
				end,
			})
		end
		Compose.cleanup(cancel)
		return node
	end)
	UI.Slider = (slider :: unknown) :: typeof(UI.Slider)
end
