--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local partOf = Kit.partOf
local found = Kit.found
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_fields)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type SliderRangeProps = typeof(require("@repo/tools/typecheck/aliases").SliderRangeProps)
type RangeCell = typeof(require("@repo/tools/typecheck/aliases").RangeCell)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local point = Fields.point
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

local function paintedPoint(track: GuiObject, fraction: number, degrees: number): { number }
	local at, size = track.AbsolutePosition, track.AbsoluteSize
	local cx, cy = at.X + size.X / 2, at.Y + size.Y / 2
	local a = math.rad(degrees)
	local along = (fraction - 0.5) * size.X
	return {
		math.floor(cx + along * math.cos(a) + 0.5),
		math.floor(cy + along * math.sin(a) + 0.5),
	}
end

interactive(
	"slider-rotation-live",
	{},
	"afterTurn0: left-click once at the screen point noted as click0; afterTurn135: left-click once at the screen point given in the detail of the afterTurn0 check 'the next click point click135'; afterTurn270Scrolled: left-click once at the screen point given in the detail of the afterTurn135 check 'the next click point click270'",
	function(t)
		local value = {}
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local band: RangeCell = Compose.cell({ lower = 10, upper = 30 })
			value.band = band
			value.turn = Compose.cell(0)
			local slider: SliderRangeProps = {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(0.8, 0, 0, 0),
				value = band,
				min = 0,
				max = 100,
				step = 10,
				range = true :: true,
				minGap = 10,
				rotation = value.turn,
			}
			return Host.ScrollingFrame "Scroller" {
				Size = UDim2.fromOffset(700, 520),
				CanvasSize = UDim2.fromOffset(0, 1100),
				BackgroundTransparency = 1,
				ScrollBarThickness = 6,
				Host.Frame "TiltStage" {
					Size = UDim2.fromOffset(320, 320),
					Position = UDim2.fromOffset(190, 100),
					BackgroundTransparency = 1,
					UI.Slider "Tilt"(slider),
				},
			}
		end, { size = Vector2.new(800, 600), frames = 20 })
		value.scroller = t.find(stage, "Scroller")
		value.track = partOf(t.find(stage, "Tilt"), "Track")
		if not found(t, "the Tilt track was found", { "track" }, { track = value.track }) then
			return value
		end
		t.stable(value.track)
		t.note("click0", paintedPoint(assert(value.track), 0.8, 0))
		t.note("expected", "each click at fraction 0.8 moves the nearer (upper) handle to 80; lower stays 10")
		t.note(
			"harness",
			"if UIDragDetector.DragStart does not fire on a click from the input tools, record that as the harness limit"
		)
		return value
	end,
	{
		afterTurn0 = function(t, value)
			local band = value.band:peek()
			t.check("at 0 degrees the click sets the upper handle to 80", band.upper == 80 and band.lower == 10, band)
			value.band:set({ lower = 10, upper = 30 })
			value.turn:set(135)
			t.settle(6)
			local next = paintedPoint(value.track, 0.8, 135)
			t.note("click135", next)
			t.check("the next click point click135 lies on the screen", next[1] >= 0 and next[2] >= 0, next)
		end,
		afterTurn135 = function(t, value)
			local band = value.band:peek()
			t.check("at 135 degrees the click sets the upper handle to 80", band.upper == 80 and band.lower == 10, band)
			value.band:set({ lower = 10, upper = 30 })
			value.turn:set(270)
			value.scroller.CanvasPosition = Vector2.new(0, 60)
			t.settle(6)
			local next = paintedPoint(value.track, 0.8, 270)
			t.note("click270", next)
			t.check("the next click point click270 lies on the screen", next[1] >= 0 and next[2] >= 0, next)
		end,
		afterTurn270Scrolled = function(t, value)
			local band = value.band:peek()
			t.check(
				"at 270 degrees on a scrolled page the click sets the upper handle to 80",
				band.upper == 80 and band.lower == 10,
				band
			)
		end,
	}
)

add("slider-range-live", {}, function(t)
	local stage = t.openScenario("adaptive_controls", { size = Vector2.new(1280, 720) })
	local track = partOf(t.find(stage, "LapWindow"), "Track")
	local lower = partOf(track, "HandleLower")
	local upper = partOf(track, "HandleUpper")
	local fill = partOf(track, "Fill")
	if
		found(
			t,
			"LapWindow has Track, both handles and Fill",
			{ "track", "lower", "upper", "fill" },
			{ track = track, lower = lower, upper = upper, fill = fill }
		)
	then
		t.stable(track)
		local handles: { GuiObject } = { assert(lower), assert(upper) }
		for _, handle in handles do
			t.check(
				`{handle.Name} is at least 44x44 on screen`,
				handle.AbsoluteSize.X >= 43.5 and handle.AbsoluteSize.Y >= 43.5,
				handle.AbsoluteSize
			)
		end
		local f = t.rect(assert(fill))
		t.near(
			"the fill starts at the lower handle centre",
			f.x,
			assert(lower).AbsolutePosition.X + assert(lower).AbsoluteSize.X / 2,
			1
		)
		t.near(
			"the fill ends at the upper handle centre",
			f.r,
			assert(upper).AbsolutePosition.X + assert(upper).AbsoluteSize.X / 2,
			1
		)
	end
	t.cleanup()
	local knobs = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local value: RangeCell = Compose.cell({ lower = 0, upper = 100 })
		local spec: SliderRangeProps = {
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(420, 0),
			value = value,
			min = 0,
			max = 100,
			range = true :: true,
			thumbContent = function(info: { read thumb: string? }): Instance
				local edge = if info.thumb == "lower" then 16 else 36
				return Host.Frame "Art" { Size = UDim2.fromOffset(edge, edge) }
			end,
		}
		return UI.Slider "Knobs"(spec)
	end, { size = Vector2.new(600, 200), frames = 20 })
	local knobTrack = partOf(t.find(knobs, "Knobs"), "Track")
	local low = partOf(knobTrack, "HandleLower")
	local high = partOf(knobTrack, "HandleUpper")
	local lowArt = partOf(low, "Art")
	local highArt = partOf(high, "Art")
	if
		found(
			t,
			"the custom-knob slider has both handles and their art",
			{ "low", "high", "lowArt", "highArt" },
			{ low = low, high = high, lowArt = lowArt, highArt = highArt }
		)
	then
		t.stable(knobTrack)
		local tr = t.rect(assert(knobTrack))
		t.check(
			"the two knobs are drawn at different sizes",
			math.abs(assert(lowArt).AbsoluteSize.X - assert(highArt).AbsoluteSize.X) > 4,
			{
				assert(lowArt).AbsoluteSize,
				assert(highArt).AbsoluteSize,
			}
		)
		t.near("the small knob at min stops flush with the track start", assert(lowArt).AbsolutePosition.X, tr.x, 1)
		t.near(
			"the large knob at max stops flush with the track end",
			assert(highArt).AbsolutePosition.X + assert(highArt).AbsoluteSize.X,
			tr.r,
			1
		)
	end
	t.note(
		"not checked",
		"dragging a handle past the other to minGap needs a pointer drag, which the input tools cannot send"
	)
end)

interactive(
	"slider-thumb-auto-live",
	{},
	"afterHover: move the mouse (no button) to the screen point noted as hover; afterLeave: move the mouse (no button) to the screen point noted as away",
	function(t)
		local stage = t.openScenario("adaptive_controls", { size = Vector2.new(1280, 720) })
		local track = partOf(t.find(stage, "Boost"), "Track")
		local thumb = partOf(track, "Thumb")
		local value = { track = track, thumb = thumb }
		if not found(t, "Boost has Track and Thumb", { "track", "thumb" }, value) then
			return value
		end
		GuiService.SelectedObject = nil
		t.settle(4)
		t.check("the Boost handle is hidden at rest", not assert(thumb).Visible, assert(thumb).Visible)
		GuiService.SelectedObject = t.get(stage, "Boost", "Frame")
		t.settle(4)
		t.check(
			"the Boost handle shows while the Boost slider is selected",
			assert(thumb).Visible,
			assert(thumb).Visible
		)
		GuiService.SelectedObject = nil
		t.settle(4)
		t.check(
			"the Boost handle hides again when the selection leaves",
			not assert(thumb).Visible,
			assert(thumb).Visible
		)
		t.note("hover", point(track))
		t.note("away", point(stage, 8, 8))
		return value
	end,
	{
		afterHover = function(t, value)
			t.settle(4)
			t.check(
				"the Boost handle shows while the pointer hovers the track",
				value.thumb.Visible,
				value.track.GuiState
			)
		end,
		afterLeave = function(t, value)
			t.settle(4)
			t.check("the Boost handle hides when the pointer leaves", not value.thumb.Visible, value.track.GuiState)
			t.device({ device = "iphone_14" })
			t.settle(6)
			t.note("preferred input on the phone", tostring(game:GetService("UserInputService").PreferredInput))
			t.check(
				"the Boost handle is always visible with touch as the preferred input",
				value.thumb.Visible,
				value.thumb.Visible
			)
		end,
	}
)

add("slider-label-shrinks-live", {}, function(t)
	local stage = t.openScenario("adaptive_controls", { size = Vector2.new(320, 640) })
	for _, name in { "Brightness", "LapWindow", "Boost", "Camera", "Steer" } do
		local slider = t.find(stage, name)
		local track = partOf(slider, "Track")
		local readout = t.as(partOf(slider, "Value"), "TextLabel")
		local label = t.as(partOf(slider, "Label"), "TextLabel")
		if
			not found(
				t,
				`{name} has Track, Value and Label`,
				{ "track", "readout", "label" },
				{ track = track, readout = readout, label = label }
			)
		then
			continue
		end
		t.stable(track)
		t.check(
			`{name} track keeps at least 120 px at 320 px`,
			assert(track).AbsoluteSize.X >= 120,
			assert(track).AbsoluteSize.X
		)
		t.check(`{name} readout is not cut`, t.fits(readout), { readout.TextBounds, readout.AbsoluteSize })
		t.check(
			`{name} label truncates rather than overflowing`,
			assert(label).TextTruncate == Enum.TextTruncate.AtEnd,
			tostring(assert(label).TextTruncate)
		)
	end
	t.note("text size", t.environment.preferredTextSize)
	t.note(
		"not checked",
		"the largest PreferredTextSize cannot be set from a script; run this case again after a person sets Largest"
	)
end)

return { cases = cases }
