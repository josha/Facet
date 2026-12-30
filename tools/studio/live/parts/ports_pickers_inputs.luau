--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local overlap = Kit.overlap
local partOf = Kit.partOf
local found = Kit.found
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_fields)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type TextInputCellProps = typeof(require("@repo/tools/typecheck/aliases").TextInputCellProps)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local point = Fields.point
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

interactive(
	"fields-visible-lines",
	{},
	"afterType: type the letter x once on the keyboard (the Crew briefing field already has keyboard focus with the caret at the end)",
	function(t)
		local lines = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local children: { Child } = {
				Host.UIListLayout { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder },
			}
			for order, count in { 1, 3, 5 } do
				local value: StringCell = Compose.cell("One line")
				local spec: TextInputCellProps = {
					Name = `Lines{count}`,
					LayoutOrder = order,
					value = value,
					multiline = true,
					visibleLines = count,
					label = `{count} lines`,
				}
				table.insert(children, UI.TextInput(spec))
			end
			return Host.Frame "Lines" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				table.unpack(children),
			}
		end, { size = Vector2.new(400, 700), frames = 20 })
		local heights = {}
		for _, count in { 1, 3, 5 } do
			local viewport = partOf(t.find(lines, `Lines{count}`), "Viewport")
			heights[count] = if viewport then viewport.AbsoluteSize.Y else -1
		end
		t.note("viewport heights for 1, 3 and 5 lines", { heights[1], heights[3], heights[5] })
		t.check(
			"the viewport for 1 line is shorter than 3, and 3 shorter than 5",
			heights[1] > 0 and heights[1] < heights[3] and heights[3] < heights[5],
			{ heights[1], heights[3], heights[5] }
		)
		local stage, built = t.openScenario("text_controls", { size = Vector2.new(1280, 720) })
		local briefing = t.find(stage, "Briefing")
		local viewport = t.maybe(partOf(briefing, "Viewport"), "ScrollingFrame")
		local field = t.maybe(partOf(viewport, "Field"), "TextBox")
		local value = { viewport = viewport, field = field }
		if
			not found(
				t,
				"Briefing has Viewport and Field",
				{ "viewport", "field" },
				{ viewport = viewport, field = field }
			)
		then
			return value
		end
		t.stable(viewport)
		local before = assert(viewport).AbsoluteSize.Y
		built.steps.briefLines()
		t.settle(8)
		t.stable(field)
		t.near(
			"the Briefing viewport keeps its height after 12 more lines",
			assert(viewport).AbsoluteSize.Y,
			before,
			0.5
		)
		t.check(
			"the Briefing Field grows taller than its viewport",
			assert(field).AbsoluteSize.Y > assert(viewport).AbsoluteSize.Y + 0.5,
			{ assert(field).AbsoluteSize.Y, assert(viewport).AbsoluteSize.Y }
		)
		assert(field):CaptureFocus()
		t.settle(2)
		assert(field).CursorPosition = #assert(field).Text + 1
		t.settle(4)
		t.note("canvas before typing", assert(viewport).CanvasPosition)
		t.note("not checked", "the scenario adds 12 lines, not 20")
		return value
	end,
	{
		afterType = function(t: LiveTest, value: { viewport: ScrollingFrame?, field: TextBox? })
			local viewport, field = value.viewport, value.field
			if not viewport or not field then
				t.check("Briefing parts were found", false)
				return
			end
			t.settle(4)
			local bottom = viewport.AbsoluteCanvasSize.Y - viewport.AbsoluteWindowSize.Y
			t.note("canvas after typing", { viewport.CanvasPosition.Y, bottom })
			t.check(
				"the typed letter reached the Briefing text",
				string.find(field.Text, "x", 1, true) ~= nil,
				field.Text
			)
			t.check(
				"the caret line at the end is scrolled into view",
				bottom > 0 and viewport.CanvasPosition.Y >= bottom - 24,
				{ canvas = viewport.CanvasPosition.Y, bottom = bottom }
			)
			if field:IsFocused() then
				field:ReleaseFocus()
			end
		end,
	}
)

type ClickFields = { all: TextBox?, tail: TextBox?, plain: TextBox? }

interactive(
	"fields-select-on-focus",
	{},
	"afterAll: left-click once at the screen point noted as clickAll; afterEnd: left-click once at the screen point noted as clickEnd; afterNone: left-click once at the screen point noted as clickNone",
	function(t)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Column" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Host.UIPadding { PaddingLeft = UDim.new(0, 40), PaddingTop = UDim.new(0, 40) },
				Host.UIListLayout { Padding = UDim.new(0, 24), SortOrder = Enum.SortOrder.LayoutOrder },
				UI.NumberInput "Speed" {
					LayoutOrder = 1,
					Size = UDim2.fromOffset(420, 0),
					value = Compose.cell("120"),
					numericValue = Compose.cell(120),
					min = 0,
					max = 300,
					step = 5,
					suffix = "km/h",
					label = "Pit lane limit",
					scrub = true,
					selectOnFocus = "all" :: "all",
				},
				UI.TextInput "Tail" {
					LayoutOrder = 2,
					Size = UDim2.fromOffset(420, 0),
					value = Compose.cell("Coastal circuit"),
					label = "Caret at the end",
					selectOnFocus = "end" :: "end",
				},
				UI.TextInput "Plain" {
					LayoutOrder = 3,
					Size = UDim2.fromOffset(420, 0),
					value = Compose.cell("Coastal circuit"),
					label = "Caret where the click lands",
					selectOnFocus = "none" :: "none",
				},
			}
		end, { size = Vector2.new(700, 500), frames = 20 })
		local value: ClickFields = {
			all = t.maybe(partOf(t.find(stage, "Speed"), "Field"), "TextBox"),
			tail = t.maybe(partOf(t.find(stage, "Tail"), "Field"), "TextBox"),
			plain = t.maybe(partOf(t.find(stage, "Plain"), "Field"), "TextBox"),
		}
		if
			not found(t, "the three Field boxes were found", { "all", "tail", "plain" }, {
				all = value.all,
				tail = value.tail,
				plain = value.plain,
			})
		then
			return value
		end
		t.stable(value.plain)
		t.note("clickAll", point(value.all))
		t.note("clickEnd", point(value.tail, 12))
		t.note("clickNone", point(value.plain, 12))
		return value
	end,
	{
		afterAll = function(t: LiveTest, value: ClickFields)
			local box = value.all
			t.settle(4)
			t.check("the Speed box has focus after the click", box ~= nil and box:IsFocused())
			if box then
				t.check(
					"all: the whole number is selected after release",
					box.SelectionStart == 1 and box.CursorPosition == #box.Text + 1,
					{
						selection = box.SelectionStart,
						cursor = box.CursorPosition,
						length = #box.Text,
					}
				)
			end
		end,
		afterEnd = function(t: LiveTest, value: ClickFields)
			local box = value.tail
			t.settle(4)
			t.check("the end box has focus after the click", box ~= nil and box:IsFocused())
			if box then
				t.check(
					"end: the caret sits at the end with no selection",
					box.CursorPosition == #box.Text + 1 and box.SelectionStart == -1,
					{
						selection = box.SelectionStart,
						cursor = box.CursorPosition,
						length = #box.Text,
					}
				)
			end
		end,
		afterNone = function(t: LiveTest, value: ClickFields)
			local box = value.plain
			t.settle(4)
			t.check("the none box has focus after the click", box ~= nil and box:IsFocused())
			if box then
				t.note("none: caret after the click near the start", box.CursorPosition)
				t.check("none: no selection is written", box.SelectionStart == -1, box.SelectionStart)
				t.check(
					"none: the caret stays where the click put it, not at the end",
					box.CursorPosition >= 1 and box.CursorPosition < #box.Text + 1,
					{ cursor = box.CursorPosition, length = #box.Text }
				)
				box:ReleaseFocus()
			end
			t.note("not checked", "the touch emulator tap is not driven")
		end,
	}
)

interactive(
	"number-step-buttons",
	{},
	"afterRight: press the Right arrow key once; afterRightAgain: press the Right arrow key once more",
	function(t)
		local stage, built = t.openScenario("text_controls", { size = Vector2.new(1280, 720) })
		local input = partOf(t.find(stage, "Laps"), "Input")
		local field = t.maybe(input and input:FindFirstChild("Field"), "GuiObject")
		local dec = t.maybe(input and input:FindFirstChild("Decrement"), "GuiObject")
		local inc = t.maybe(input and input:FindFirstChild("Increment"), "GuiObject")
		local value = { built = built, dec = dec, inc = inc }
		if
			not found(
				t,
				"Laps has Input, Field, Decrement and Increment",
				{ "input", "field", "dec", "inc" },
				{ input = input, field = field, dec = dec, inc = inc }
			)
		then
			return value
		end
		t.stable(input)
		local d, i, f = t.rect(assert(dec)), t.rect(assert(inc)), t.rect(assert(field))
		t.near("Decrement is 44 px wide", d.w, 44, 0.5)
		t.near("Decrement is 44 px tall", d.h, 44, 0.5)
		t.near("Increment is 44 px wide", i.w, 44, 0.5)
		t.near("Increment is 44 px tall", i.h, 44, 0.5)
		t.check("the step buttons do not overlap", not overlap(d, i), { d.r, i.x })
		t.inside("Decrement lies inside the Input plate", assert(dec), assert(input), 1)
		t.inside("Increment lies inside the Input plate", assert(inc), assert(input), 1)
		t.check("Field comes before Decrement", f.r <= d.x + 0.5, { f.r, d.x })
		t.check("Decrement comes before Increment", d.r <= i.x + 0.5, { d.r, i.x })
		local clear = t.maybe(assert(input):FindFirstChild("Clear"), "GuiBase2d")
		if clear and t.visible(clear) then
			t.check("Clear comes before Decrement", t.rect(clear).r <= d.x + 0.5, { t.rect(clear).r, d.x })
		else
			t.note("clear", "Laps shows no Clear button")
		end
		value.laps = built.report().laps
		GuiService.SelectedObject = field
		t.settle(2)
		t.check("the Laps Field holds the selection at the start", GuiService.SelectedObject == field, selectedName())
		t.note("input", "The report records the native input delivered by the driver.")
		return value
	end,
	{
		afterRight = function(t, value)
			t.check("Right from the Field selects Decrement", GuiService.SelectedObject == value.dec, selectedName())
			t.check("the lap count is unchanged", value.built.report().laps == value.laps, value.built.report().laps)
		end,
		afterRightAgain = function(t, value)
			t.check("Right from Decrement selects Increment", GuiService.SelectedObject == value.inc, selectedName())
			t.check(
				"the arrow key on a step button does not change the number",
				value.built.report().laps == value.laps,
				value.built.report().laps
			)
			GuiService.SelectedObject = nil
		end,
	}
)

add("number-units", {}, function(t)
	for _, size in { Vector2.new(1280, 720), Vector2.new(320, 640) } do
		local where = `{size.X}x{size.Y}`
		local stage = t.openScenario("text_controls", { size = size })
		local input = partOf(t.find(stage, "Fee"), "Input")
		local prefix = t.maybe(input and input:FindFirstChild("Prefix"), "TextLabel")
		local suffix = t.maybe(input and input:FindFirstChild("Suffix"), "TextLabel")
		local field = t.maybe(input and input:FindFirstChild("Field"), "TextBox")
		if
			found(
				t,
				`{where} Fee has Input, Prefix, Field and Suffix`,
				{ "input", "prefix", "field", "suffix" },
				{ input = input, prefix = prefix, field = field, suffix = suffix }
			)
		then
			t.stable(input)
			local p, f, s = t.rect(assert(prefix)), t.rect(assert(field)), t.rect(assert(suffix))
			t.check(`{where} Prefix ends before the Field starts`, p.r <= f.x + 0.5, { p.r, f.x })
			t.check(`{where} Suffix starts after the Field ends`, s.x >= f.r - 0.5, { s.x, f.r })
			t.inside(`{where} Prefix inside the Fee plate`, assert(prefix), assert(input), 1)
			t.inside(`{where} Suffix inside the Fee plate`, assert(suffix), assert(input), 1)
			t.check(`{where} the Fee Field keeps at least 40 px`, f.w >= 40, f.w)
		end
		t.cleanup()
	end
	t.note("text size", t.environment.preferredTextSize)
	t.note(
		"not checked",
		"the largest PreferredTextSize cannot be set from a script; run this case again after a person sets Largest"
	)
end)

add("slider-axis-live", {}, function(t)
	local stage, built = t.openScenario("adaptive_controls", { size = Vector2.new(1280, 720) })
	local track = partOf(t.find(stage, "Balance"), "Track")
	local fill = partOf(track, "Fill")
	local thumb = partOf(track, "Thumb")
	if
		not found(
			t,
			"Balance has Track, Fill and Thumb",
			{ "track", "fill", "thumb" },
			{ track = track, fill = fill, thumb = thumb }
		)
	then
		return
	end
	t.stable(track)
	local tr, fi = t.rect(assert(track)), t.rect(assert(fill))
	t.check("the vertical track is taller than it is wide", tr.h > tr.w, { tr.w, tr.h })
	t.near("at 50 the fill bottom meets the track bottom", fi.b, tr.b, 1)
	t.near("at 50 the fill is half the track height", fi.h, tr.h / 2, 1)
	local before = assert(thumb).AbsolutePosition.Y + assert(thumb).AbsoluteSize.Y / 2
	built.steps.sliderAxis()
	t.settle(6)
	t.stable(thumb)
	local after = assert(thumb).AbsolutePosition.Y + assert(thumb).AbsoluteSize.Y / 2
	fi = t.rect(assert(fill))
	t.check("at 90 the thumb is higher on screen than at 50", after < before - 0.5, { at50 = before, at90 = after })
	t.near("at 90 the fill bottom still meets the track bottom", fi.b, tr.b, 1)
	t.near("at 90 the fill ends at the thumb centre", fi.y, after, 1)
	t.near(
		"at 90 the fill is nine tenths of the thumb's travel plus half a thumb",
		fi.h,
		(tr.h - assert(thumb).AbsoluteSize.Y) * 0.9 + assert(thumb).AbsoluteSize.Y / 2,
		1
	)
end)

interactive(
	"slider-landing-live",
	{},
	"afterUp: press the Up arrow key once; afterSecondUp: press the Up arrow key once more",
	function(t)
		local stage, built = t.openScenario("adaptive_controls", { size = Vector2.new(1280, 720) })
		local boost = t.get(stage, "Boost", "GuiObject")
		local balance = t.find(stage, "Balance")
		local value = { built = built, boost = boost, balance = balance }
		if
			not found(
				t,
				"Boost and Balance tracks were found",
				{ "boost", "balance" },
				{ boost = boost, balance = balance }
			)
		then
			return value
		end
		GuiService.SelectedObject = boost
		t.settle(4)
		t.check("the Boost track holds the selection at the start", GuiService.SelectedObject == boost, selectedName())
		local report = built.report()
		t.note("start values", { rear = report.rear, boost = report.boost })
		t.note("input", "The report records the native keyboard arrows delivered by the driver.")
		return value
	end,
	{
		afterUp = function(t, value)
			local report = value.built.report()
			local selected = GuiService.SelectedObject
			t.note("selection after Up", selected and selected:GetFullName())
			t.note("Balance selection box", { value.balance:GetFullName(), t.rect(value.balance) })
			t.check(
				"Up moves the selection onto the Balance track",
				GuiService.SelectedObject == value.balance,
				selectedName()
			)
			t.check("landing on Balance does not change its value", report.rear == 50, report.rear)
			t.check("leaving Boost does not change its value", report.boost == 35, report.boost)
		end,
		afterSecondUp = function(t, value)
			local report = value.built.report()
			t.check("a second Up raises Balance by one step", report.rear == 55, report.rear)
			t.check(
				"the selection stays on the Balance track",
				GuiService.SelectedObject == value.balance,
				selectedName()
			)
			GuiService.SelectedObject = nil
		end,
	}
)

return { cases = cases }
