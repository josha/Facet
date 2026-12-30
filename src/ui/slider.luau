--!strict
local pointerDragOf = require("./pointer_drag")
local inputKit = require("./input_kit")
local valueModel = require("./input_value")
local InputTypes = require("./input_types")
local Shared = require("./types")
local ControlTypes = require("./control_types")
local ComposeTypes = require("../vendor/compose/src/core")
local trackOf = require("./slider_track")
local layoutOf = require("./slider_layout")

type Spec = InputTypes.SliderImplementationProps
type Range = InputTypes.SliderRange
type Thumb = InputTypes.SliderThumb

local THICKNESS: { [string]: number } = { xsmall = 3, compact = 4, regular = 6, large = 8 }
local rangeModule: typeof(require("./slider_range"))? = nil

local function finite(value: unknown): number?
	return if type(value) == "number" and value == value and math.abs(value) < math.huge then value else nil
end

return function(ctx: Shared.Context, UI: ControlTypes.Controls, kit: inputKit.Kit): ()
	local runtime, Host, Compose, read = ctx.runtime, ctx.Host, ctx.Compose, ctx.read
	local readSource = ctx.readSource
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local parts, shell = trackOf(ctx, kit), layoutOf(ctx, kit)
	local KNOB, travelAt, fractionAt, knob = parts.KNOB, parts.travelAt, parts.fractionAt, parts.knob
	local dynamic = kit.dynamic
	local function enabledLive(spec: Spec): boolean
		local state = (spec :: unknown) :: { enabled: unknown, disabled: unknown, busy: unknown }
		return dynamic(state.enabled) or dynamic(state.disabled) or dynamic(state.busy)
	end
	local function thickness(spec: Spec, use: ComposeTypes.Use?): number
		local rung = read<<Shared.ControlSize?>>(spec.controlSize, use)
		return THICKNESS[rung or "regular"] or THICKNESS.regular
	end

	local slider = ctx.construct("Slider", function(spec: Spec): Frame
		shell.check(spec, spec :: { [unknown]: unknown })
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
		parts.trackParts(
			spec,
			trackChildren,
			isRange,
			vertical,
			contained,
			thin,
			railCorner,
			pair,
			single,
			extentOf,
			fraction
		)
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
		local node, readout = shell.layout(spec, model, isRange, vertical, pair, trackSlot)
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
		local adjustment = (spec :: unknown) :: InputTypes.AdjustmentState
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
			kit.adjustment(node, adjustment, function(direction)
				if proposeSingle(model.stepped(single(), direction)) then
					commit("value")
				end
			end, cancel, model.min, model.max, { vertical = vertical, guard = true })
			kit.valueAttributes(node, single, model, readout)
		else
			local range = rangeModule or require("./slider_range")
			rangeModule = range
			range(
				ctx,
				kit,
				spec,
				adjustment,
				node,
				handles,
				model,
				vertical,
				legal,
				diagnostics,
				selection,
				pair,
				endOf,
				moveThumb,
				commit,
				cancel,
				relative
			)
		end
		Compose.cleanup(cancel)
		return node
	end)
	UI.Slider = (slider :: unknown) :: typeof(UI.Slider)
end
