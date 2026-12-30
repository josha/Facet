--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local gamepadWatch = Kit.gamepadWatch
local device = Kit.device
local centre = Kit.centre
local selectedName = Kit.selectedName
local textBox = Kit.textBox
local Dialogs = require(game:GetService("ReplicatedStorage").FacetLive.parts.in47_dialogs)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local touch = Dialogs.touch
local cases: { Case } = {}

local add = Kit.add(cases)

local function interactive<V>(
	id: string,
	contracts: { string },
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () },
	keepGallery: boolean?
)
	table.insert(cases, { id = id, contracts = contracts, setup = setup, steps = steps, keepGallery = keepGallery })
end

local function chromeBar(t: LiveTest)
	local pressed = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Root" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			UI.HStack "Bar" {
				UI.Button "Left" {
					label = "Left",
					onActivate = function()
						table.insert(pressed, "Left")
					end,
				},
				UI.Button "Right" {
					label = "Right",
					onActivate = function()
						table.insert(pressed, "Right")
					end,
				},
			},
			Host.Frame "Content" {
				Position = UDim2.fromOffset(0, 200),
				Size = UDim2.fromOffset(300, 100),
				BackgroundTransparency = 1,
				UI.Button "A" {
					label = "Content A",
					onActivate = function()
						table.insert(pressed, "A")
					end,
				},
			},
		}
	end, { frames = 12 })
	local left, a = t.find(stage, "Left"), t.find(stage, "A")
	t.check("the chrome and content buttons mount", left ~= nil and a ~= nil)
	local leftButton = left and (if left:IsA("GuiButton") then left else left:FindFirstChildWhichIsA("GuiButton", true))
	local aButton = a and (if a:IsA("GuiButton") then a else a:FindFirstChildWhichIsA("GuiButton", true))
	return pressed, leftButton, aButton
end

add("slider-steps-on-the-first-arrow-along-it", {}, function(t)
	local io = device(t)
	local value: NumberCell = t.Facet.Compose.cell(50)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return UI.VStack "Column" {
			gap = "m",
			UI.HStack "Top" {
				Host.Frame "Gap" { Size = UDim2.fromOffset(200, 1), BackgroundTransparency = 1 },
				UI.Button "Above" { label = "Above" },
			},
			UI.HStack "Row" {
				gap = "m",
				align = "center",
				UI.Button "Beside" { label = "Beside" },
				UI.Slider "Volume" { value = value, min = 0, max = 100, step = 10, Size = UDim2.fromOffset(240, 44) },
			},
		}
	end, { size = Vector2.new(500, 240) })
	local slider = t.maybe(t.find(stage, "Volume"), "Frame")
	local function onSlider(): boolean
		local selected = GuiService.SelectedObject
		return selected ~= nil and (selected == slider or selected:IsDescendantOf(assert(slider)))
	end
	for _, arrival in
		{
			{
				name = "Down at 50",
				from = "Above",
				start = 50,
				by = Enum.KeyCode.Down,
				key = Enum.KeyCode.Right,
				reads = 60,
			},
			{
				name = "Right at 50",
				from = "Beside",
				start = 50,
				by = Enum.KeyCode.Right,
				key = Enum.KeyCode.Right,
				reads = 60,
			},
			{
				name = "Right at 100",
				from = "Beside",
				start = 100,
				by = Enum.KeyCode.Right,
				key = Enum.KeyCode.Left,
				reads = 90,
			},
		}
	do
		value:set(arrival.start)
		GuiService.SelectedObject = t.get(stage, arrival.from, "TextButton")
		t.settle(6)
		io.key(arrival.by)
		t.settle(6)
		local landed = GuiService.SelectedObject
		t.check(`{arrival.name}: the arrow lands on the slider`, onSlider(), if landed then landed.Name else "nil")
		t.check(
			`{arrival.name}: the arrow that lands does not change the value`,
			value:peek() == arrival.start,
			value:peek()
		)
		io.key(arrival.key)
		t.settle(6)
		t.check(
			`{arrival.name}: the first arrow along the slider moves it one step`,
			value:peek() == arrival.reads,
			value:peek()
		)
	end
	GuiService.SelectedObject = nil
end)

add("selection-enters-the-step-a-press-opens", {}, function(t)
	local io = device(t)
	local cell = t.Facet.Compose.cell
	local step, ready = cell(1), cell(false)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return UI.VStack "Steps" {
			gap = "m",
			UI.Button "Next" {
				label = "Next",
				pop = true,
				onActivate = function()
					step:set(2)
				end,
			},
			Compose.show(function(use)
				return use(step) == 2
			end, function()
				local group = Host.Frame "Step" {
					Size = UDim2.fromOffset(300, 80),
					BackgroundTransparency = 1,
					Interactable = ready,
					UI.Button "First" { label = "First" },
				}
				UI.focusSection(group, { focusOnAppear = true })
				return group
			end),
		}
	end, { size = Vector2.new(400, 300), motionLevel = "normal" })
	for _, arrival in
		{ { name = "during the press feedback", frames = 3 }, { name = "after the press feedback", frames = 60 } }
	do
		step:set(1)
		ready:set(false)
		t.settle(30)
		GuiService.SelectedObject = t.get(stage, "Next", "TextButton")
		t.settle(4)
		io.key(Enum.KeyCode.Return)
		t.settle(arrival.frames)
		t.check(`the press opens the step {arrival.name}`, step:peek() == 2)
		ready:set(true)
		t.settle(20)
		local selected = GuiService.SelectedObject
		t.check(
			`the selection enters a step that is ready {arrival.name}`,
			selected ~= nil and selected == t.find(stage, "First"),
			if selected then selected.Name else "nil"
		)
	end
	GuiService.SelectedObject = nil
end)

add("chrome-press-activates-once", {}, function(t: LiveTest)
	local io = device(t)
	local pressed, leftButton, aButton = chromeBar(t)
	if not (leftButton and aButton) then
		return
	end
	GuiService.SelectedObject = leftButton
	t.settle(2)
	io.key(Enum.KeyCode.Return)
	t.check("Return on the chrome button runs its handler once", #pressed == 1 and pressed[1] == "Left", pressed)
	table.clear(pressed)
	GuiService.SelectedObject = aButton
	t.settle(2)
	io.key(Enum.KeyCode.Return)
	t.check("Return on the content button runs the content handler once", #pressed == 1 and pressed[1] == "A", pressed)
	table.clear(pressed)
	GuiService.SelectedObject = nil
	t.settle(2)
	io.click(centre(leftButton))
	t.check("a click on the chrome button runs its handler once", #pressed == 1 and pressed[1] == "Left", pressed)
end)

add("pad-chrome-press-activates-once", {}, function(t: LiveTest)
	local io = device(t)
	local pressed, leftButton, aButton = chromeBar(t)
	if not (leftButton and aButton) then
		return
	end
	io.warm()
	local stop = gamepadWatch()
	GuiService.SelectedObject = leftButton
	t.settle(2)
	io.pad("ButtonA")
	t.check("gamepad A on the chrome button runs its handler once", #pressed == 1 and pressed[1] == "Left", pressed)
	table.clear(pressed)
	GuiService.SelectedObject = aButton
	t.settle(2)
	io.pad("ButtonA")
	t.check(
		"gamepad A on the content button runs the content handler once",
		#pressed == 1 and pressed[1] == "A",
		pressed
	)
	t.note("gamepad events", stop())
	GuiService.SelectedObject = nil
end)

local function fieldForm(t: LiveTest)
	local text: StringCell = t.Facet.Compose.cell("seed")
	local commits: { { string } } = {}
	local changes: { string } = {}
	local events: { string } = {}
	local connections: { RBXScriptConnection } = {}
	local stage = t.mount(function(UI: FacetControls)
		return UI.VStack "Form" {
			gap = "s",
			UI.TextInput "Name" {
				value = text,
				onChange = function(next: string)
					table.insert(changes, next)
					text:set(next)
				end,
				onCommit = function(final: string, reason: "focusLost" | "submit")
					table.insert(commits, { final, reason })
				end,
			},
			UI.Button "Next" { label = "Next" },
		}
	end, { frames = 12 })
	local value = {
		commits = commits,
		changes = changes,
		events = events,
		connections = connections,
		text = text,
		field = textBox(t.find(stage, "Name")),
		next = t.get(stage, "Next", "TextButton"),
	}
	t.check("the field and the next button mount", value.field ~= nil and value.next ~= nil)
	return stage, value
end

add("text-input-return-enters-once", {}, function(t: LiveTest)
	local io = device(t)
	local _, value = fieldForm(t)
	local field = value.field
	if not field then
		return
	end
	GuiService.SelectedObject = field
	t.settle(3)
	io.key(Enum.KeyCode.Return)
	t.settle(10)
	t.check("Return on the selected field enters editing", field:IsFocused())
	t.check("the entering Return commits nothing", #value.commits == 0, value.commits)
	t.check("the entering Return changes nothing", #value.changes == 0, value.changes)
	t.settle(20)
	t.check("the field is still editing twenty frames later", field:IsFocused())
	io.key(Enum.KeyCode.Return)
	t.settle(6)
	t.note("second Return commits", value.commits)
	t.check("a second Return is the native submit: exactly one commit", #value.commits == 1, value.commits)
	t.check("the submit keeps the value", value.text:peek() == "seed", value.text:peek())
	t.check("the second Return does not re-enter editing", not field:IsFocused())
	GuiService.SelectedObject = nil
end)

add("text-input-owns-arrows", {}, function(t: LiveTest)
	local io = device(t)
	local _, value = fieldForm(t)
	local field = value.field
	if not field then
		return
	end
	GuiService.SelectedObject = field
	t.settle(3)
	io.key(Enum.KeyCode.Down)
	t.check(
		"before editing, Down moves the selection off the field",
		GuiService.SelectedObject ~= field,
		selectedName()
	)
	GuiService.SelectedObject = field
	t.settle(3)
	io.key(Enum.KeyCode.Return)
	t.check("Return enters editing", field:IsFocused())
	for _, key in { Enum.KeyCode.Down, Enum.KeyCode.Up, Enum.KeyCode.Left, Enum.KeyCode.Right } do
		io.key(key)
		t.check(
			`{key.Name} while editing leaves the selection on the field`,
			GuiService.SelectedObject == field,
			selectedName()
		)
		t.check(`{key.Name} while editing keeps the edit open`, field:IsFocused())
	end
	io.text("x")
	t.settle(2)
	t.check("typing still reaches the field after the arrows", string.find(field.Text, "x", 1, true) ~= nil, field.Text)
	field:ReleaseFocus()
	GuiService.SelectedObject = nil
end)

type FieldForm = {
	commits: { { string } },
	changes: { string },
	events: { string },
	connections: { RBXScriptConnection },
	text: StringCell,
	field: TextBox?,
	next: TextButton,
}

interactive("text-edit-carries-gamepad-connect", {}, function(t: LiveTest): FieldForm
	touch(t)
	local io = device(t)
	local _, value = fieldForm(t)
	table.insert(
		value.connections,
		UserInputService.GamepadConnected:Connect(function(gamepad)
			table.insert(value.events, "connected " .. gamepad.Name)
		end)
	)
	table.insert(
		value.connections,
		UserInputService.GamepadDisconnected:Connect(function(gamepad)
			table.insert(value.events, "disconnected " .. gamepad.Name)
		end)
	)
	local field = value.field
	if field then
		io.click(centre(field))
		t.check("a touch tap starts editing", field:IsFocused())
		field.CursorPosition = #field.Text + 1
		io.text("hi")
		t.settle(4)
		t.check("typing reaches the value", value.text:peek() == "seedhi", value.text:peek())
		t.check("no gamepad is enabled before the arrival", not UserInputService.GamepadEnabled)
	end
	return value
end, {
	afterConnect = function(t: LiveTest, value: FieldForm)
		t.settle(10)
		t.note("device events", value.events)
		t.check(
			"the Controller Emulator connected Gamepad1 mid-edit",
			table.find(value.events, "connected Gamepad1") ~= nil,
			value.events
		)
		t.check("the engine now reports a gamepad", UserInputService.GamepadEnabled)
		t.check("the edit carries across the gamepad arrival", assert(value.field):IsFocused())
		t.check("the text is intact", value.text:peek() == "seedhi", value.text:peek())
		t.check("nothing was committed", #value.commits == 0, value.commits)
		for _, connection in value.connections do
			connection:Disconnect()
		end
		assert(value.field):ReleaseFocus()
	end,
})

add("pad-text-edit-commits-on-dock", {}, function(t: LiveTest)
	touch(t)
	local io = device(t)
	local _, value = fieldForm(t)
	local field = value.field
	if not field then
		return
	end
	io.click(centre(field))
	t.check("a touch tap starts editing", field:IsFocused())
	field.CursorPosition = #field.Text + 1
	io.text("hi")
	t.settle(4)
	t.check("the typed text is in the value", value.text:peek() == "seedhi", value.text:peek())
	local simulator = game:GetService("StudioDeviceSimulatorService")
	simulator:SetDeviceAsync("xbox")
	t.settle(40)
	t.note("after dock", {
		preferred = UserInputService.PreferredInput,
		touch = UserInputService.TouchEnabled,
		focused = field:IsFocused(),
		commits = value.commits,
	})
	t.check("docking to a console ends the edit", not field:IsFocused())
	t.check("the edit ended through exactly one commit", #value.commits == 1, value.commits)
	t.check(
		"the commit reports focus loss",
		value.commits[1] ~= nil and value.commits[1][2] == "focusLost",
		value.commits
	)
	t.check("the value keeps the last accepted text", value.text:peek() == "seedhi", value.text:peek())
	local pad = device(t)
	pad.warm()
	GuiService.SelectedObject = field
	t.settle(3)
	pad.pad("DPadDown")
	t.check(
		"navigation resumes after the edit ends: DPadDown leaves the field",
		GuiService.SelectedObject ~= field and GuiService.SelectedObject ~= nil,
		selectedName()
	)
	GuiService.SelectedObject = nil
end)

return { cases = cases, fieldForm = fieldForm }
