--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local device = Kit.device
local centre = Kit.centre
local textBox = Kit.textBox
local visibleNamed = Kit.visibleNamed
local Stacks = require(game:GetService("ReplicatedStorage").FacetLive.parts.in24_stacks)
local Reorder = require(game:GetService("ReplicatedStorage").FacetLive.parts.in24_reorder)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local touch = Stacks.touch
local onPhone = Stacks.onPhone
local sortable = Reorder.sortable
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run, keepGallery = false })
end

add(
	"split-long-press-vs-tap",
	{},
	onPhone(function(t: LiveTest)
		local io = device(t)
		local value = { primary = 0, alternative = 0 }
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame "Holder" {
				Position = UDim2.fromOffset(40, 240),
				Size = UDim2.fromOffset(200, 60),
				BackgroundTransparency = 1,
				UI.SplitButton "Run" {
					Size = UDim2.fromOffset(148, 44),
					AutomaticSize = Enum.AutomaticSize.None,
					label = "Run",
					onActivate = function()
						value.primary += 1
					end,
					items = {
						{
							id = "Alternate",
							label = "Alternate",
							onSelect = function()
								value.alternative += 1
							end,
						} :: MenuItem,
					},
				},
			}
		end, { frames = 16 })
		local primary = t.maybe(t.find(stage, "Primary"), "GuiObject")
		t.check("the split primary mounts", primary ~= nil)
		if not primary then
			return
		end
		io.click(centre(primary))
		t.settle(10)
		t.check("a touch tap runs the primary once", value.primary == 1, value.primary)
		local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
		local presses: { string } = {}
		local watch = primary.TouchLongPress:Connect(function(_, state: Enum.UserInputState)
			table.insert(presses, state.Name)
		end)
		io.down(centre(primary))
		t.settle(90)
		io.up(centre(primary))
		t.settle(30)
		watch:Disconnect()
		t.note("long press states", presses)
		t.check("the engine reports a touch long press", table.find(presses, "Begin") ~= nil, presses)
		t.check("the long press opens the alternatives", visibleNamed(t, assert(gui), "Alternate") ~= nil)
		t.check("the long press does not run the primary", value.primary == 1, value.primary)
		local alternate = visibleNamed(t, assert(gui), "Alternate")
		if alternate then
			io.click(centre(alternate))
			t.settle(20)
			t.check("tapping the alternative runs it once", value.alternative == 1, value.alternative)
		end
	end)
)

add("pinch-is-not-a-pan", {}, function(t)
	local io = device(t)
	local value = sortable(t, 30)
	if not value.body then
		t.check("the list mounts", false)
		return
	end
	local at = centre(value.body)
	local before = value.body.CanvasPosition.Y
	local ok = pcall(function()
		io.pinch(at, 0.5)
		io.pinch(at, -0.5)
	end)
	t.settle(20)
	t.check("a trackpad pinch can be sent", ok)
	t.note("canvas after a trackpad pinch", { before, value.body.CanvasPosition.Y })
	value.body.CanvasPosition = Vector2.new(0, 0)
	t.settle(6)
	before = 0
	t.check("nor reorder", #value.reorders == 0)
	io.wheel(at, -3)
	t.settle(10)
	t.check("the wheel still scrolls it afterwards", value.body.CanvasPosition.Y > before, value.body.CanvasPosition.Y)
end)

local function multiline(t: LiveTest, touchDevice: boolean?)
	if touchDevice then
		touch(t)
	end
	local value = { commits = 0 }
	value.io = device(t)
	value.stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local text: StringCell = Compose.cell("")
		value.text = text
		return Host.Frame "Holder" {
			Position = UDim2.fromOffset(20, 200),
			Size = UDim2.fromOffset(300, 200),
			BackgroundTransparency = 1,
			UI.VStack "Column" {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				UI.TextInput "Notes" {
					value = text,
					onChange = function(text)
						value.text:set(text)
					end,
					onCommit = function()
						value.commits += 1
					end,
					multiline = true,
					visibleLines = 4,
				},
				UI.Text "Below" { text = "Below" },
			},
		}
	end, { frames = 16 })
	value.field = textBox(t.find(value.stage, "Notes"))
	value.scroller = value.field and value.field:FindFirstAncestor("Viewport")
	value.root = t.find(value.stage, "Notes")
	return value
end

add("multiline-editing-scroll-and-reveal", {}, function(t)
	local value = multiline(t)
	local field, io = value.field, value.io
	t.check("the multiline TextBox mounts", field ~= nil and field.MultiLine)
	if not field then
		return
	end
	t.note(
		"structure",
		{ root = value.root and value.root.ClassName, scroller = value.scroller and value.scroller:GetFullName() }
	)
	t.check("the editor sits in a native scrolling viewport", value.scroller ~= nil)
	t.check(
		"the field frame stays outside the scrolling viewport",
		value.scroller ~= nil and not t.as(value.root, "Frame"):IsDescendantOf(value.scroller)
	)
	io.click(centre(field))
	t.check("a click starts editing", field:IsFocused())
	io.text("one")
	io.key(Enum.KeyCode.Return)
	io.text("two")
	t.settle(4)
	t.check(
		"Return inserts a newline and keeps editing",
		field:IsFocused() and value.text:peek() == "one\ntwo",
		value.text:peek()
	)
	t.check("Return does not commit a multiline field", value.commits == 0, value.commits)
	for index = 3, 14 do
		io.key(Enum.KeyCode.Return)
		io.text("line " .. index)
	end
	t.settle(10)
	local scroller = t.maybe(value.scroller, "ScrollingFrame")
	if scroller then
		t.note("scroll", {
			window = scroller.AbsoluteWindowSize,
			canvas = scroller.AbsoluteCanvasSize,
			position = scroller.CanvasPosition,
		})
		t.check(
			"long text grows the canvas past the viewport",
			scroller.AbsoluteCanvasSize.Y > scroller.AbsoluteWindowSize.Y,
			{ scroller.AbsoluteCanvasSize, scroller.AbsoluteWindowSize }
		)
		t.check("typing at the end reveals the caret line", scroller.CanvasPosition.Y > 0, scroller.CanvasPosition)
		local bottom = field.AbsolutePosition.Y + field.AbsoluteSize.Y
		local windowBottom = scroller.AbsolutePosition.Y + scroller.AbsoluteWindowSize.Y
		t.check(
			"the last line is inside the viewport",
			bottom <= windowBottom + field.LineHeight * field.TextSize + 2,
			{ bottom, windowBottom }
		)
		field.CursorPosition = 1
		io.text("X")
		t.settle(10)
		t.check(
			"typing at the start scrolls back to reveal the first line",
			scroller.CanvasPosition.Y < 1,
			scroller.CanvasPosition
		)
	end
	t.check(
		"the frame keeps the Below label in place outside the editor",
		t.get(value.stage, "Below", "TextLabel").AbsolutePosition.Y
			>= t.as(value.root, "Frame").AbsolutePosition.Y + t.as(value.root, "Frame").AbsoluteSize.Y - 0.5
	)
	field:ReleaseFocus()
	t.settle(4)
	t.check("focus loss commits once", value.commits == 1, value.commits)
	t.check("the newlines are kept", select(2, string.gsub(value.text:peek(), "\n", "")) >= 13, value.text:peek())
end)

add("multiline-grows-with-hard-breaks", {}, function(t)
	local io = device(t)
	local value = { commits = 0 }
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local text: StringCell = Compose.cell("")
		value.text = text
		return Host.Frame "Holder" {
			Position = UDim2.fromOffset(20, 200),
			Size = UDim2.fromOffset(300, 400),
			BackgroundTransparency = 1,
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
			UI.TextInput "Notes" {
				value = text,
				onChange = function(text)
					value.text:set(text)
				end,
				multiline = true,
				LayoutOrder = 1,
			},
			UI.Text "Below" { text = "Below", LayoutOrder = 2 },
		}
	end, { frames = 16 })
	local field = textBox(t.find(stage, "Notes"))
	if not field then
		t.check("the field mounts", false)
		return
	end
	local start = field.AbsoluteSize.Y
	io.click(centre(field))
	t.check("a click starts editing", field:IsFocused())
	for index = 1, 16 do
		io.text("row " .. index)
		io.key(Enum.KeyCode.Return)
	end
	t.settle(10)
	t.note("heights", { start = start, now = field.AbsoluteSize.Y, bounds = field.TextBounds })
	t.check("hard breaks grow the editor", field.AbsoluteSize.Y > start, { start, field.AbsoluteSize.Y })
	t.check(
		"the editor holds every line including the final empty one",
		field.AbsoluteSize.Y >= field.TextBounds.Y,
		{ field.AbsoluteSize.Y, field.TextBounds.Y }
	)
	local measure = field:FindFirstChild("Measure") :: TextLabel?
	t.check(
		"the unclamped measure is an invisible label",
		measure ~= nil and measure.Visible == false,
		measure and measure.Visible
	)
	local below = t.get(stage, "Below", "TextLabel")
	t.check(
		"the label below moves down with the editor",
		below.AbsolutePosition.Y >= field.AbsolutePosition.Y + field.AbsoluteSize.Y - 0.5
	)
	field:ReleaseFocus()
end)

return { cases = cases }
