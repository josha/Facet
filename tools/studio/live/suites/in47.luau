--!strict
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type RadialSpec = typeof(require("@repo/tools/typecheck/aliases").StringRadialSpec)
type RadialMenuBuilder = typeof(require("@repo/tools/typecheck/aliases").RadialMenuBuilder)
type StringRadialItem = typeof(require("@repo/tools/typecheck/aliases").StringRadialItem)
type IdNameTableSpec = typeof(require("@repo/tools/typecheck/aliases").IdNameTableSpec)
type LiveContext = typeof(require("@repo/tools/typecheck/live").Context)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type StringRadialAction = typeof(require("@repo/tools/typecheck/aliases").StringRadialAction)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RadialItem = typeof(require("@repo/tools/typecheck/aliases").RadialItem)
type Built = { read screen: () -> Instance } | (() -> Instance)
local noSelection: { [string]: boolean } = {}
type SelectionCell = typeof(require("@repo/src/vendor/compose/src/core").cell(noSelection))
type TableColumn = typeof(require("@repo/tools/typecheck/aliases").IdNameTableColumn)
type Score = { id: string, name: string }
type NumberMapCell = typeof(require("@repo/tools/typecheck/aliases").NumberMapCell)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local storage = game:GetService("ReplicatedStorage")
local loadModel: (Instance) -> typeof(require("@repo/examples/virtual_monitors/model")) = require
local loadTheme: (Instance) -> typeof(require("@repo/examples/virtual_monitors/theme")) = require
local loadScreens: (Instance) -> typeof(require("@repo/examples/virtual_monitors/screens")) = require

type Case = typeof(require("@repo/tools/typecheck/live").Case)
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run })
end

local function interactive<V>(
	id: string,
	contracts: { string },
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () },
	keepGallery: boolean?
)
	table.insert(cases, { id = id, contracts = contracts, setup = setup, steps = steps, keepGallery = keepGallery })
end

local PAD: { [string]: Enum.KeyCode } = {
	ButtonA = Enum.KeyCode.Nine,
	ButtonB = Enum.KeyCode.Zero,
	ButtonX = Enum.KeyCode.Eight,
	ButtonY = Enum.KeyCode.Seven,
	DPadDown = Enum.KeyCode.Three,
	DPadLeft = Enum.KeyCode.Two,
	DPadRight = Enum.KeyCode.Four,
	ButtonL1 = Enum.KeyCode.R,
	ButtonR1 = Enum.KeyCode.O,
	ButtonL2 = Enum.KeyCode.E,
	ButtonSelect = Enum.KeyCode.Q,
	StickUp = Enum.KeyCode.W,
	StickDown = Enum.KeyCode.S,
	StickLeft = Enum.KeyCode.A,
	StickRight = Enum.KeyCode.D,
	RightStickUp = Enum.KeyCode.I,
	RightStickDown = Enum.KeyCode.K,
	RightStickLeft = Enum.KeyCode.J,
	RightStickRight = Enum.KeyCode.L,
}

local function gamepadWatch(): () -> { string }
	local seen: { string } = {}
	local connection = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			table.insert(seen, input.KeyCode.Name)
		end
	end)
	return function()
		connection:Disconnect()
		return seen
	end
end

local function device(t: LiveTest)
	local virtual = UserInputService:CreateVirtualInput()
	assert(virtual:IsA("VirtualInput"))
	t.check("virtual input is available", virtual ~= nil)
	local inset = GuiService:GetGuiInset()
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		local shield = Instance.new("ScreenGui")
		shield.DisplayOrder = 10000
		shield.IgnoreGuiInset = true
		local pad = Instance.new("TextButton")
		pad.Size = UDim2.fromScale(1, 1)
		pad.BackgroundTransparency = 1
		pad.Text = ""
		pad.Parent = shield
		shield.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
		t.settle(2)
		local seen: Vector3? = nil
		local watch = UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				seen = input.Position
			end
		end)
		local probe = workspace.CurrentCamera.ViewportSize / 2 + inset
		virtual:SendMousePosition(probe)
		virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, true)
		t.settle(2)
		virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, false)
		t.settle(2)
		watch:Disconnect()
		shield:Destroy()
		if seen then
			inset = probe - Vector2.new(seen.X, seen.Y)
		end
		t.note("touch calibration inset", inset)
	end
	local io = { virtual = virtual, inset = inset }
	function io.move(at: Vector2)
		virtual:SendMousePosition(at + inset)
		t.settle(1)
	end
	function io.down(at: Vector2)
		virtual:SendMousePosition(at + inset)
		virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, true)
		t.settle(1)
	end
	function io.up(at: Vector2)
		virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, false)
		t.settle(1)
	end
	function io.drag(from: Vector2, to: Vector2, steps: number?, hold: number?)
		local count = steps or 12
		virtual:SendMousePosition(from + inset)
		t.settle(2)
		virtual:SendMouseButton(from + inset, Enum.UserInputType.MouseButton1, true)
		t.settle(hold or 2)
		for index = 1, count do
			virtual:SendMousePosition(from:Lerp(to, index / count) + inset)
			t.settle(1)
		end
		virtual:SendMouseButton(to + inset, Enum.UserInputType.MouseButton1, false)
		t.settle(4)
	end
	function io.click(at: Vector2)
		virtual:SendMousePosition(at + inset)
		t.settle(2)
		virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, true)
		t.settle(2)
		virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, false)
		t.settle(4)
	end
	function io.press(key: Enum.KeyCode, down: boolean)
		virtual:SendKey(down, key, false)
		t.settle(1)
	end
	function io.key(key: Enum.KeyCode)
		virtual:SendKey(true, key, false)
		t.settle(2)
		virtual:SendKey(false, key, false)
		t.settle(4)
	end
	function io.pad(button: string)
		local key = PAD[button]
		assert(key, "no emulator key for " .. button)
		virtual:SendKey(true, key, false)
		t.settle(3)
		virtual:SendKey(false, key, false)
		t.settle(5)
	end
	function io.warm()
		virtual:SendKey(true, PAD.ButtonL2, false)
		t.settle(3)
		virtual:SendKey(false, PAD.ButtonL2, false)
		t.settle(8)
		local previous = GuiService.SelectedObject
		local shield = Instance.new("ScreenGui")
		shield.DisplayOrder = 10000
		local pad = Instance.new("TextButton")
		pad.Size = UDim2.fromOffset(40, 40)
		pad.BackgroundTransparency = 1
		pad.Text = ""
		pad.Parent = shield
		shield.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
		t.settle(2)
		GuiService.SelectedObject = pad
		t.settle(2)
		virtual:SendKey(true, PAD.ButtonA, false)
		t.settle(3)
		virtual:SendKey(false, PAD.ButtonA, false)
		t.settle(4)
		shield:Destroy()
		GuiService.SelectedObject = previous
		t.settle(2)
	end
	function io.padHold(button: string, down: boolean)
		virtual:SendKey(down, PAD[button], false)
		t.settle(1)
	end
	function io.text(value: string)
		virtual:SendTextInput(value)
		t.settle(2)
	end
	function io.wheel(at: Vector2, up: boolean)
		virtual:SendMousePosition(at + inset)
		virtual:SendPointerAction(at + inset, { Wheel = if up then 1 else -1 })
		t.settle(4)
	end
	return io
end

local function centre(node: GuiObject): Vector2
	return node.AbsolutePosition + node.AbsoluteSize / 2
end

local function selectedName(): string
	local selected = GuiService.SelectedObject
	return if selected then selected.Name else "nil"
end

local function textBox(root: Instance?): TextBox?
	if root == nil then
		return nil
	end
	if root:IsA("TextBox") then
		return root
	end
	return root:FindFirstChildWhichIsA("TextBox", true)
end

local function visibleNamed(t: LiveTest, root: Instance, name: string): GuiObject?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiObject") and t.visible(node) then
			return node
		end
	end
	return nil
end

local function hits(at: Vector2): { GuiObject }
	return (Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):GetGuiObjectsAtPosition(at.X, at.Y)
end

local function touch(t: LiveTest)
	t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, restore = "xbox" })
	for _ = 1, 180 do
		if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			break
		end
		t.settle(1)
	end
	t.settle(10)
end

local function temperatureField(t: LiveTest)
	local stage, built = t.openExample("01_temperature_converter")
	local field = textBox(t.find(stage, "Fahrenheit"))
	t.check("the Fahrenheit TextBox mounts", field ~= nil)
	return stage, built, field
end

add("temperature-pointer-enters-edit", {}, function(t: LiveTest)
	local io = device(t)
	local _, built, field = temperatureField(t)
	if not field then
		return
	end
	t.check("the field starts unfocused", not field:IsFocused())
	io.click(centre(field))
	t.check("a mouse click focuses the field for editing", field:IsFocused())
	io.text("212")
	t.settle(4)
	t.check("typed text reaches the value", built.fahrenheitText() == "212", built.fahrenheitText())
	t.check("the live preview follows", built.liveCelsius() == 100, built.liveCelsius())
	t.check("nothing is committed while editing", built.celsius() == nil, built.celsius())
	io.key(Enum.KeyCode.Return)
	t.check("Return commits the conversion", built.celsius() == 100, built.celsius())
	t.check("Return ends the edit", not field:IsFocused())
end)

add("temperature-touch-enters-edit", {}, function(t: LiveTest)
	touch(t)
	t.check("the emulator reports touch", UserInputService.PreferredInput == Enum.PreferredInput.Touch)
	local io = device(t)
	local kinds: { string } = {}
	local watch = UserInputService.InputBegan:Connect(function(input)
		table.insert(kinds, input.UserInputType.Name)
	end)
	local _, built, field = temperatureField(t)
	if not field then
		watch:Disconnect()
		return
	end
	io.click(centre(field))
	watch:Disconnect()
	t.note("input kinds", kinds)
	t.check("the tap arrives as touch", table.find(kinds, "Touch") ~= nil, kinds)
	t.check("a touch tap focuses the field for editing", field:IsFocused())
	io.text("32")
	t.settle(2)
	field:ReleaseFocus()
	t.settle(4)
	t.check("focus loss commits", built.celsius() == 0, built.celsius())
end)

add("temperature-return-enters-edit", {}, function(t: LiveTest)
	local io = device(t)
	for _, key in { Enum.KeyCode.Return } do
		local _, built, field = temperatureField(t)
		if not field then
			return
		end
		GuiService.SelectedObject = field
		t.settle(3)
		t.check(`{key.Name}: the field is the selected object`, GuiService.SelectedObject == field, selectedName())
		io.key(key)
		t.settle(4)
		t.check(`{key.Name} on the selected field enters editing`, field:IsFocused())
		io.text("5")
		t.settle(2)
		t.check(`{key.Name}: typing edits the value`, built.fahrenheitText() == "5", built.fahrenheitText())
		field:ReleaseFocus()
		GuiService.SelectedObject = nil
		t.cleanup()
	end
end)

add("confirm-dialog-keyboard-to-cancel", {}, function(t: LiveTest)
	local io = device(t)
	local stage, built = t.openExample("04_confirm_dialog")
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local delete = t.get(stage, "Delete", "TextButton")
	GuiService.SelectedObject = delete
	t.settle(3)
	t.check("Delete is selected", GuiService.SelectedObject == delete, selectedName())
	io.key(Enum.KeyCode.Return)
	t.settle(40)
	local cancel, confirm = visibleNamed(t, assert(gui), "Cancel"), visibleNamed(t, assert(gui), "Confirm")
	t.check("Return on Delete opens the dialog", cancel ~= nil and confirm ~= nil)
	t.check("the selection lands on Cancel, the safe default", selectedName() == "Cancel", selectedName())
	io.key(Enum.KeyCode.Right)
	t.check("Right moves to Confirm", selectedName() == "Confirm", selectedName())
	io.key(Enum.KeyCode.Left)
	t.check("Left returns to Cancel", selectedName() == "Cancel", selectedName())
	io.key(Enum.KeyCode.Up)
	io.key(Enum.KeyCode.Up)
	local inside = GuiService.SelectedObject ~= nil
		and cancel ~= nil
		and GuiService.SelectedObject:IsDescendantOf(cancel:FindFirstAncestorWhichIsA("LayerCollector") or assert(gui))
	t.check(
		"Up cannot leave the dialog",
		selectedName() == "Cancel" or selectedName() == "Confirm",
		{ selectedName(), inside }
	)
	GuiService.SelectedObject = cancel
	t.settle(2)
	io.key(Enum.KeyCode.Return)
	t.settle(40)
	t.check("Return on Cancel reports a cancel", built.result() == "cancelled", built.result())
	t.check("the save is kept", built.hasSave() == true)
	t.check("the dialog is dismissed", visibleNamed(t, assert(gui), "Confirm") == nil)
	t.note("selection after dismissal", selectedName())
	t.check("selection returns to Delete", selectedName() == "Delete", selectedName())
	GuiService.SelectedObject = nil
end)

add("pad-with-animation-a", {}, function(t: LiveTest)
	local io = device(t)
	local stage, built = t.openScenario("with_animation")
	local animate = t.maybe(t.find(stage, "Animate"), "TextButton")
	t.check("the Animate button mounts", animate ~= nil)
	if not animate then
		return
	end
	io.warm()
	local stop = gamepadWatch()
	GuiService.SelectedObject = animate
	t.settle(2)
	io.pad("ButtonA")
	t.check("gamepad A on the selected button animates once", built.report().runs == 1, built.report())
	io.pad("ButtonA")
	t.check("a second gamepad A animates once more", built.report().runs == 2, built.report())
	t.note("gamepad events", stop())
	GuiService.SelectedObject = nil
end)

add("with-animation-four-inputs", {}, function(t: LiveTest)
	local io = device(t)
	local function world()
		local stage, built = t.openScenario("with_animation")
		local animate = t.find(stage, "Animate")
		t.check("the Animate button mounts", animate ~= nil)
		return stage, built, animate
	end
	local stage, built, animate = world()
	io.click(centre(t.as(animate, "TextButton")))
	t.check("mouse click animates once", built.report().runs == 1, built.report())
	GuiService.SelectedObject = t.as(animate, "TextButton")
	t.settle(2)
	io.key(Enum.KeyCode.Return)
	t.check("Return on the selected button animates once more", built.report().runs == 2, built.report())
	local reduced: GuiObject? = t.maybe(t.find(stage, "Reduced"), "TextButton")
	local target = textBox(reduced) or reduced
	local button = if reduced and reduced:IsA("GuiButton")
		then reduced
		else reduced and reduced:FindFirstChildWhichIsA("GuiButton", true)
	GuiService.SelectedObject = button
	t.settle(2)
	io.key(Enum.KeyCode.Return)
	t.check(
		"Return reaches the reduced-motion toggle",
		built.report().reduced == true,
		{ built.report(), target and target.Name }
	)
	GuiService.SelectedObject = nil
	t.cleanup()
	touch(t)
	local io2 = device(t)
	local _, touched, pad = world()
	io2.click(centre(t.as(pad, "TextButton")))
	t.check("a touch tap animates once", touched.report().runs == 1, touched.report())
end)

add("settings-sheet-stays-over-demo", {}, function(t: LiveTest)
	local io = device(t)
	local stage, context = t.gallery({ demo = "all-controls" })
	t.settle(10)
	local gui = assert(stage:FindFirstAncestorWhichIsA("LayerCollector"))
	local showcase = t.maybe(t.find(stage, "Showcase"), "TextButton")
	t.check("the Showcase chrome button is visible", showcase ~= nil and t.visible(showcase))
	if not showcase then
		return
	end
	io.click(centre(showcase))
	t.settle(40)
	local panel = t.maybe(t.find(stage, "ShowcasePanel"), "Frame")
	t.check("a click opens the showcase panel", panel ~= nil and t.visible(panel))
	if not panel then
		return
	end
	local section = t.find(panel, "Section")
	local settings = section and section:FindFirstChild("settings")
	t.check("the panel has a Settings choice", settings ~= nil)
	if not settings then
		return
	end
	io.click(centre(t.as(settings, "TextButton")))
	t.settle(40)
	local function settingsShown(root: Instance): boolean
		local content = t.find(root, "Settings")
		return content ~= nil and t.visible(content) and t.find(content, "ResetAll") ~= nil
	end
	t.check("the panel shows the gallery settings", settingsShown(panel))
	local surface = panel:FindFirstAncestor("Expanded")
	t.check("the settings panel uses the collapsible surface", surface ~= nil)
	if not surface then
		return
	end
	local demo = t.maybe(t.find(stage, "Demos"), "Frame")
	local function onTop(label: string)
		local box = t.clipped(t.as(panel, "Frame")) or t.rect(panel)
		local at = Vector2.new(box.x + box.w / 2, box.y + math.min(box.h / 2, 40))
		local list = hits(at)
		local overlays = t.find(stage, "PreviewOverlays")
		if overlays then
			t.check(
				label .. ": the overlay container has no paint or input",
				overlays:IsA("Frame") and overlays.BackgroundTransparency == 1 and not overlays.Active
			)
		end
		local names = {}
		local panelAt, demoAt = nil, nil
		for index, hit in list do
			if index <= 6 then
				names[index] = hit:GetFullName()
			end
			if not panelAt and (hit == surface or hit:IsDescendantOf(surface)) then
				panelAt = index
			end
			if not demoAt and demo and (hit == demo or hit:IsDescendantOf(assert(demo))) then
				demoAt = index
			end
		end
		t.note(label, names)
		local top: GuiObject? = nil
		for _, hit in list do
			if hit ~= overlays then
				top = hit
				break
			end
		end
		t.check(label, top ~= nil and (top == surface or top:IsDescendantOf(surface)), top and top:GetFullName())
		t.check(
			label .. ": the demo is beneath the panel",
			panelAt ~= nil and (demoAt == nil or panelAt < demoAt),
			{ panelAt, demoAt }
		)
	end
	onTop("the settings panel is topmost when it opens")
	local shown = {}
	for _ = 1, 6 do
		table.insert(shown, context.dispatch("next", 1).current)
		t.settle(30)
	end
	t.note("demos swapped under the settings panel", shown)
	t.check("six different demos were shown", #shown == 6 and shown[1] ~= shown[6], shown)
	local retained = t.find(stage, "ShowcasePanel")
	t.check("the same settings panel stays open after six demo swaps", retained == panel and t.visible(panel))
	if retained then
		t.check("the panel still shows the gallery settings", settingsShown(retained))
		onTop("the settings panel stays topmost over the new demo")
		local count = 0
		for _, node in gui:GetDescendants() do
			if node.Name == "ShowcasePanel" and node:IsA("GuiObject") and t.visible(node) then
				count += 1
			end
		end
		t.check("there is exactly one open settings panel", count == 1, count)
	end
	local close = t.maybe(t.find(surface, "Close"), "TextButton")
	t.check("the settings surface has a Close control", close ~= nil)
	if close then
		context.UI.scrollToVisible(close, nil, { animated = false })
		t.settle(20)
		t.check("the Close control is visible in the scroll window", t.clipped(close) ~= nil)
		io.click(centre(close))
	end
	t.settle(40)
	t.check("Close dismisses the settings panel", t.find(stage, "ShowcasePanel") == nil)
end)

add("pad-confirm-dialog-to-cancel", {}, function(t: LiveTest)
	local io = device(t)
	local stage, built = t.openExample("04_confirm_dialog")
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local delete = t.get(stage, "Delete", "TextButton")
	io.warm()
	local stop = gamepadWatch()
	GuiService.SelectedObject = delete
	t.settle(3)
	io.pad("ButtonA")
	t.settle(40)
	t.check("gamepad A on Delete opens the dialog", visibleNamed(t, assert(gui), "Confirm") ~= nil)
	local panel = visibleNamed(t, assert(gui), "AlertPanel") or visibleNamed(t, assert(gui), "Card")
	if panel then
		t.stable(panel, 10)
	end
	t.settle(30)
	t.check("the selection lands on Cancel", selectedName() == "Cancel", selectedName())
	io.pad("DPadRight")
	t.check("DPadRight moves to Confirm", selectedName() == "Confirm", selectedName())
	io.pad("DPadLeft")
	t.check("DPadLeft returns to Cancel", selectedName() == "Cancel", selectedName())
	io.pad("StickUp")
	t.settle(10)
	t.check(
		"the stick up cannot leave the dialog",
		selectedName() == "Cancel" or selectedName() == "Confirm",
		selectedName()
	)
	GuiService.SelectedObject = visibleNamed(t, assert(gui), "Cancel")
	t.settle(2)
	io.pad("ButtonA")
	t.settle(40)
	t.check("gamepad A on Cancel reports a cancel", built.result() == "cancelled", built.result())
	t.check("the save is kept", built.hasSave() == true)
	t.check("the dialog is dismissed", visibleNamed(t, assert(gui), "Confirm") == nil)
	t.check("the selection returns to Delete", selectedName() == "Delete", selectedName())
	built.restore()
	t.settle(4)
	GuiService.SelectedObject = t.get(stage, "Delete", "TextButton")
	t.settle(2)
	io.pad("ButtonA")
	t.settle(40)
	t.check("gamepad A reopens the dialog", visibleNamed(t, assert(gui), "Confirm") ~= nil)
	io.pad("ButtonB")
	t.settle(40)
	t.check("gamepad B dismisses the dialog", visibleNamed(t, assert(gui), "Confirm") == nil)
	t.check("gamepad B deletes nothing", built.hasSave() == true)
	t.check("gamepad B returns the selection to Delete", selectedName() == "Delete", selectedName())
	local seen = stop()
	t.note("gamepad events", seen)
	t.check(
		"the presses arrived as Gamepad1 input",
		table.find(seen, "ButtonA") ~= nil
			and table.find(seen, "DPadRight") ~= nil
			and table.find(seen, "ButtonB") ~= nil,
		seen
	)
	GuiService.SelectedObject = nil
end)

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

local COMPASS =
	{ { "N", "chevron.up" }, { "E", "chevron.trailing" }, { "S", "chevron.down" }, { "W", "chevron.leading" } }

type RadialOptions = {
	read theme: LiveTheme?,
	read scale: number?,
	read iconOnly: boolean?,
	read size: Vector2?,
	read preset: index<RadialSpec, "preset">,
	read anchor: index<RadialSpec, "anchor">,
}
local liveTest: LiveTest
type Io = typeof(device(liveTest))
type HotSwitch = {
	fired: { string },
	open: BooleanCell,
	stage: Frame,
	panel: GuiObject?,
	sectors: { [string]: Sector },
	io: Io,
}
type Sector = { slot: Instance?, sector: Instance?, button: Instance?, paint: Instance? }

local function radial(t: LiveTest, options: RadialOptions?)
	local config: RadialOptions = options or {}
	local fired: { string } = {}
	local open: BooleanCell = t.Facet.Compose.cell(false)
	local stage = t.mount(function(UI: FacetControls)
		local items: { StringRadialItem } = {}
		for _, entry in COMPASS do
			local item: StringRadialAction = {
				id = entry[1],
				label = entry[1],
				icon = entry[2],
				labelStyle = if config.iconOnly then "icon" :: "icon" else nil,
				completion = "stay" :: "stay",
				slot = entry[1] :: "N" | "E" | "S" | "W",
				onSelect = function()
					table.insert(fired, entry[1])
				end,
			}
			table.insert(items, item)
		end
		local build: RadialMenuBuilder = UI.RadialMenu
		return build<<string>>({
			isPresented = open,
			items = items,
			preset = config.preset,
			anchor = config.anchor,
		}, "Quick")
	end, {
		size = (config.size or Vector2.new(800, 600)) / (config.scale or 1),
		theme = config.theme,
		frames = 20,
	})
	if config.scale then
		local scale = Instance.new("UIScale")
		scale.Name = "ViewingDistance"
		scale.Scale = config.scale
		scale.Parent = stage
		t.settle(4)
	end
	local gui = assert(stage:FindFirstAncestorWhichIsA("LayerCollector"))
	open:set(true)
	t.settle(60)
	local panel = visibleNamed(t, gui, "RadialPanel")
	t.check("the radial menu presents", panel ~= nil)
	if panel then
		t.stable(panel, 6)
	end
	local sectors: { [string]: Sector } = {}
	for _, entry in COMPASS do
		local slot = panel and panel:FindFirstChild("SectorSlot/" .. entry[1])
		local sector = slot and slot:FindFirstChild("Sector-" .. entry[1])
		local button = sector and sector:FindFirstChild(entry[1])
		sectors[entry[1]] =
			{ slot = slot, sector = sector, button = button, paint = sector and sector:FindFirstChild("Paint") }
	end
	return { fired = fired, open = open, stage = stage, gui = gui, panel = panel, sectors = sectors }
end

local function layoutWatch(root: Instance): () -> number
	local count = 0
	local connections = {}
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") then
			table.insert(
				connections,
				node:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
					count += 1
				end)
			)
			table.insert(
				connections,
				node:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
					count += 1
				end)
			)
		end
	end
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		return count
	end
end

add("pad-radial-held-dpad-steps-once", {}, function(t: LiveTest)
	local io = device(t)
	local menu = radial(t)
	local north, east = t.maybe(menu.sectors.N.button, "GuiObject"), menu.sectors.E.button
	if not (north and east) then
		t.check("the compass buttons mount", false)
		return
	end
	io.warm()
	GuiService.SelectedObject = north
	t.settle(4)
	local visited: { string } = {}
	local watch = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		table.insert(visited, selectedName())
	end)
	io.padHold("DPadDown", true)
	t.settle(4)
	local landed = selectedName()
	local stopLayout = layoutWatch(assert(menu.panel))
	table.clear(visited)
	t.settle(60)
	local layoutChanges = stopLayout()
	local held = table.clone(visited)
	io.padHold("DPadDown", false)
	t.settle(4)
	watch:Disconnect()
	t.note("held d-pad", { landed = landed, during = held, layoutChanges = layoutChanges })
	t.check("the first DPadDown step leaves North", landed ~= "N" and landed ~= "nil", landed)
	t.check("there is still a stop below the one it landed on", landed ~= "S", landed)
	t.note("engine repeat stops during the hold", held)
	local inside = true
	for _, name in held do
		if not (menu.sectors[name] or name == "Center") then
			inside = false
		end
	end
	t.check("any engine repeat during the hold stays on the ring's own stops", inside, held)
	t.check("the held d-pad changes no ring geometry across 60 frames", layoutChanges == 0, layoutChanges)
	t.check("holding the d-pad fires no item", #menu.fired == 0, menu.fired)
	GuiService.SelectedObject = nil
end)

add("pad-radial-held-stick-rests", {}, function(t: LiveTest)
	local io = device(t)
	local menu = radial(t)
	local south = t.maybe(menu.sectors.S.button, "GuiObject")
	if not south then
		t.check("the compass buttons mount", false)
		return
	end
	io.warm()
	GuiService.SelectedObject = south
	t.settle(4)
	local visited: { string } = {}
	local watch = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		table.insert(visited, selectedName())
	end)
	io.padHold("StickUp", true)
	t.settle(12)
	local aimed = selectedName()
	table.clear(visited)
	local stopLayout = layoutWatch(assert(menu.panel))
	t.settle(60)
	local layoutChanges = stopLayout()
	local held = table.clone(visited)
	io.padHold("StickUp", false)
	t.settle(6)
	watch:Disconnect()
	t.note("held stick", { aimed = aimed, during = held, layoutChanges = layoutChanges, afterRelease = selectedName() })
	t.check("the stick aim leaves South for a ring stop", aimed ~= "nil" and aimed ~= "S", aimed)
	t.check("there is still a stop above the one it landed on", aimed ~= "N", aimed)
	t.check("a held, unchanged stick moves the selection no further across 60 frames", #held == 0, held)
	t.check("a held, unchanged stick changes no ring geometry across 60 frames", layoutChanges == 0, layoutChanges)
	t.check("the menu is still open", t.visible(assert(menu.panel)))
	t.check("holding the stick fires no item", #menu.fired == 0, menu.fired)
	io.pad("DPadDown")
	t.check(
		"after release the d-pad steps the ring again",
		selectedName() ~= aimed and selectedName() ~= "nil",
		{ aimed, selectedName() }
	)
	GuiService.SelectedObject = nil
end)

add("radial-icons-centred-on-paint", {}, function(t: LiveTest)
	for _, entry in t.themes do
		for _, scale in { 1, 1.5 } do
			for _, iconOnly in { false, true } do
				local where = `{entry.name} x{scale}{if iconOnly then " icon-only" else ""}`
				local menu =
					radial(t, { theme = entry.package, scale = if scale ~= 1 then scale else nil, iconOnly = iconOnly })
				local expected = if entry.name == "glossy_mobile" then "list" else "radial"
				local presentation = menu.panel and menu.panel:GetAttribute("Presentation")
				t.check(`{where} uses the expected {expected} presentation`, presentation == expected, presentation)
				for id, parts in menu.sectors do
					local button, paint = t.maybe(parts.button, "TextButton"), parts.paint
					if not (button and paint) then
						t.check(`{where} {id} sector mounts`, false)
						continue
					end
					local icon = t.maybe(button:FindFirstChild("LeadingIcon", true), "ImageLabel")
					local title = t.maybe(button:FindFirstChild("Title", true), "TextLabel")
					local b = t.rect(button)
					local middle = Vector2.new(b.x + b.w / 2, b.y + b.h / 2)
					if presentation == "list" then
						t.inside(`{where} {id} row stays in the list`, button, assert(menu.panel), 1)
						t.check(`{where} {id} row has a usable height`, b.h >= 44 * scale - 0.5, b.h)
						t.check(`{where} {id} list row keeps its label`, title ~= nil and title.ContentText == id)
						if title then
							t.check(
								`{where} {id} list label fits`,
								t.fits(title),
								{ title.TextBounds, title.AbsoluteSize }
							)
							t.inside(`{where} {id} list label stays in its row`, title, button, 1)
						end
						t.check(
							`{where} {id} list row has an image icon`,
							icon ~= nil and icon:IsA("ImageLabel") and icon.Image ~= ""
						)
						if icon then
							local i = t.rect(icon)
							t.near(`{where} {id} list icon is square`, i.w, i.h, 0.5)
							t.near(`{where} {id} list icon centred vertically`, i.y + i.h / 2, middle.Y, 1.5)
							t.inside(`{where} {id} list icon stays in its row`, icon, button, 0.5)
						end
						continue
					end
					t.inside(`{where} {id} button on its painted surface`, button, t.as(paint, "Frame"), 1)
					local wordsVisible = title ~= nil and title.ContentText ~= "" and t.visible(title)
					if not iconOnly and wordsVisible then
						t.check(
							`{where} {id} shows its complete label and no icon`,
							assert(title).ContentText == id and not (icon and t.visible(icon))
						)
						local words = t.rect(assert(title))
						t.check(
							`{where} {id} label fits`,
							t.fits(assert(title)),
							{ assert(title).TextBounds, assert(title).AbsoluteSize }
						)
						t.near(`{where} {id} label centred horizontally`, words.x + words.w / 2, middle.X, 1.5)
						t.near(`{where} {id} label centred vertically`, words.y + words.h / 2, middle.Y, 1.5)
						continue
					end
					t.check(`{where} {id} compact form has no painted caption`, not wordsVisible)
					local caption = t.maybe(button:FindFirstChild("CaptionMeasure"), "TextLabel")
					t.check(
						`{where} {id} compact form retains its complete action name`,
						caption ~= nil and caption.ContentText == id and caption.TextTruncate == Enum.TextTruncate.None
					)
					t.check(
						`{where} {id} has an image icon`,
						icon ~= nil and icon:IsA("ImageLabel") and icon.Image ~= "" and t.visible(icon)
					)
					if not icon then
						continue
					end
					local i = t.rect(icon)
					t.near(`{where} {id} icon is square`, i.w, i.h, 0.5)
					local metric = icon:GetStyled("Size").X.Offset
					t.near(`{where} {id} icon paints at the theme icon size`, i.w, metric * scale, 0.75)
					t.check(
						`{where} {id} icon is a usable square of at least {12 * scale} px`,
						i.w >= 12 * scale - 0.5,
						i.w
					)
					t.near(`{where} {id} icon centred horizontally`, i.x + i.w / 2, middle.X, 1.5)
					t.near(`{where} {id} icon centred vertically`, i.y + i.h / 2, middle.Y, 1.5)
					t.inside(`{where} {id} icon inside its button`, icon, button, 0.5)
				end
				t.cleanup()
			end
		end
	end
end)

add("pad-radial-selection-on-paint", {}, function(t: LiveTest)
	local io = device(t)
	io.warm()
	local menu = radial(t, { anchor = { x = 400, y = 300 } })
	t.check(
		"the centered menu uses its ring presentation",
		t.as(menu.panel, "ScrollingFrame"):GetAttribute("Presentation") == "radial",
		t.as(menu.panel, "ScrollingFrame"):GetAttribute("Presentation")
	)
	GuiService.SelectedObject = t.as(menu.sectors.N.button, "TextButton")
	t.settle(4)
	local seen: { [string]: string } = {}
	for _, key in { "DPadRight", "DPadDown", "DPadLeft", "StickUp" } do
		if key == "StickUp" then
			io.padHold(key, true)
			t.settle(8)
			io.padHold(key, false)
			t.settle(6)
		else
			io.pad(key)
		end
		local selected = GuiService.SelectedObject
		local parts = selected and menu.sectors[selected.Name]
		seen[key] = selectedName()
		t.check(`{key} selects a ring button`, parts ~= nil and parts.button == selected, selectedName())
		if selected and parts and parts.paint then
			t.inside(
				`{key} the selection ring's target {selected.Name} sits on its painted surface`,
				selected,
				t.as(parts.paint, "Frame"),
				1
			)
			t.check(
				`{key} the selected button keeps the engine selection ring`,
				selected.Selectable and (selected.SelectionImageObject :: GuiObject?) == nil,
				selected.SelectionImageObject
			)
		end
	end
	t.note("selection walk", seen)
	GuiService.SelectedObject = nil
end)

interactive("radial-hot-switch-keeps-open", {}, function(t: LiveTest): HotSwitch
	pcall(function()
		game:GetService("StudioDeviceSimulatorService"):StopSimulationAsync()
	end)
	t.settle(40)
	local io = device(t)
	local ring = radial(t)
	local menu: HotSwitch = {
		fired = ring.fired,
		open = ring.open,
		stage = ring.stage,
		panel = nil,
		sectors = ring.sectors,
		io = io,
	}
	menu.open:set(false)
	t.settle(40)
	local launcher = t.maybe(t.find(menu.stage, "Launcher"), "GuiObject")
	t.check("the launcher mounts", launcher ~= nil)
	if launcher then
		io.click(centre(launcher))
		t.settle(40)
	end
	menu.panel = visibleNamed(t, ring.gui, "RadialPanel")
	t.check("a mouse click opens the ring", menu.panel ~= nil and menu.open:peek() == true)
	t.check(
		"the engine reports keyboard and mouse",
		UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse,
		UserInputService.PreferredInput
	)
	t.check("no gamepad is connected yet", not UserInputService.GamepadEnabled)
	return menu
end, {
	afterPlug = function(t: LiveTest, menu: HotSwitch)
		t.settle(10)
		t.check("the Controller Emulator connected a gamepad", UserInputService.GamepadEnabled)
		menu.io.warm()
		t.settle(20)
		t.check(
			"a gamepad press flips the engine to gamepad",
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		t.check(
			"the ring stays open across the flip to gamepad",
			menu.open:peek() == true and t.visible(assert(menu.panel))
		)
		menu.io.pad("DPadRight")
		t.check("the pad steers the ring that the mouse opened", menu.sectors[selectedName()] ~= nil, selectedName())
	end,
	afterUnplug = function(t: LiveTest, menu: HotSwitch)
		t.settle(20)
		t.note(
			"after unplug",
			{ preferred = UserInputService.PreferredInput, gamepad = UserInputService.GamepadEnabled }
		)
		t.check("the gamepad is gone", not UserInputService.GamepadEnabled)
		t.check(
			"the engine leaves gamepad",
			UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		t.check("the ring stays open across the flip back", menu.open:peek() == true and t.visible(assert(menu.panel)))
		t.check("no item fired during the switches", #menu.fired == 0, menu.fired)
		GuiService.SelectedObject = nil
	end,
})

type MonitorActions = typeof(require("@repo/tools/typecheck/live").MonitorActions)

local function monitors(t: LiveTest, size: Vector2?, app: string)
	local folder = storage:WaitForChild("VirtualMonitors")
	local screens = loadScreens(folder:WaitForChild("screens"))
	local theme = loadTheme(folder:WaitForChild("theme"))
	local modelModule = loadModel(folder:WaitForChild("model"))
	local package = theme.create(t.Facet, app)
	local value = {}
	value.stage = t.mount(function(_, _, Compose: ComposeModule, env)
		local model = modelModule.new(Compose)
		Compose.cleanup(model.dispose)
		value.model = model
		local actions: MonitorActions = {
			model = model,
			spatial = false,
			theme = package,
			reducedMotion = Compose.cell(true),
			motionLevel = "none",
		}
		local views = screens.create(t.Facet, env.runtime, actions)
		model.selectedTab:set(app)
		return views[app]()
	end, { size = size, theme = package, palette = theme.paletteName("sage", true), frames = 30 })
	t.settle(20)
	return value
end

local function tableProbe(t: LiveTest)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local columns1265: { TableColumn } = {
			{ id = "name", label = "Name", width = 160, minWidth = 60, maxWidth = 300 },
		}
		local scores: { Score } = { { id = "a", name = "Alpha" }, { id = "b", name = "Bravo" } }
		local widths: NumberMapCell = Compose.cell({})
		local spec: IdNameTableSpec = {
			Name = "Scores",
			from = scores,
			key = "id",
			widths = widths,
			Size = UDim2.fromOffset(400, 200),
			columns = columns1265,
		}
		return UI.Table(spec)
	end, { size = Vector2.new(600, 400), frames = 20 })
	return t.find(stage, "Header"), t.find(stage, "Resize")
end

local function readTable(t: LiveTest, where: string, header: Instance?, handle: Instance?, height: number, grip: number)
	t.check(`{where}: the table header mounts`, header ~= nil)
	if header then
		t.near(`{where}: the table header is {height} px`, t.as(header, "GuiBase2d").AbsoluteSize.Y, height, 0.5)
	end
	if handle then
		t.near(`{where}: the column resize grip is {grip} px wide`, t.as(handle, "GuiBase2d").AbsoluteSize.X, grip, 0.5)
	else
		t.check(`{where}: the column resize grip mounts`, false)
	end
end

add("touch-icon-button-reaches-44", {}, function(t)
	touch(t)
	local io = device(t)
	local presses = 0
	local stage = t.mount(function(UI: FacetControls)
		return UI.Button "Close" {
			name = "Close",
			icon = "close",
			controlSize = "compact",
			Position = UDim2.fromOffset(100, 80),
			onActivate = function()
				presses += 1
			end,
		}
	end, { size = Vector2.new(300, 200) })
	t.settle(8)
	local middle = centre(t.get(stage, "Close", "TextButton"))
	local sides: { Vector2 } = { Vector2.new(-1, 0), Vector2.new(1, 0), Vector2.new(0, -1), Vector2.new(0, 1) }
	for _, side in sides do
		presses = 0
		io.click(middle + side * 20)
		t.check(`a tap 20 pixels from the centre activates once at {side}`, presses == 1, presses)
		presses = 0
		io.click(middle + side * 25)
		t.check(`a tap 25 pixels from the centre does nothing at {side}`, presses == 0, presses)
	end
	presses = 0
	io.click(middle)
	t.check("a tap on the plate activates once", presses == 1, presses)
end)

add("touch-icon-button-shows-press", {}, function(t)
	touch(t)
	local io = device(t)
	local stage = t.mount(function(UI: FacetControls)
		return UI.Button "Close" {
			name = "Close",
			icon = "close",
			controlSize = "compact",
			Position = UDim2.fromOffset(100, 80),
			onActivate = function() end,
		}
	end, { size = Vector2.new(300, 200) })
	t.settle(8)
	local node = t.get(stage, "Close", "GuiObject")
	local middle = centre(node)
	io.down(middle)
	t.settle(2)
	t.check("a press on the plate shows on the Button", node.GuiState == Enum.GuiState.Press, node.GuiState)
	io.up(middle)
	t.settle(4)
	local beside = middle + Vector2.new(20, 0)
	io.down(beside)
	t.settle(2)
	t.check("a press beside the plate does not show", node.GuiState == Enum.GuiState.Idle, node.GuiState)
	io.up(beside)
	t.settle(4)
end)

add("touch-vm-tap-leaves-no-ring", {}, function(t: LiveTest)
	touch(t)
	local io = device(t)
	local value = monitors(t, nil, "Discover")
	local card
	for _, node in value.stage:GetDescendants() do
		if
			node:IsA("GuiButton")
			and t.visible(node)
			and string.find(node:GetFullName(), "Games", 1, true)
			and t.clipped(node)
		then
			card = node
			break
		end
	end
	t.check("a feed card is on screen", card ~= nil)
	if not card then
		return
	end
	GuiService.SelectedObject = nil
	t.settle(2)
	local box = assert(t.clipped(card))
	io.click(Vector2.new(box.x + box.w / 2, box.y + box.h / 2))
	t.settle(20)
	t.note("after the tap", { selected = selectedName(), preferred = UserInputService.PreferredInput })
	t.check(
		"the engine reports touch",
		UserInputService.PreferredInput == Enum.PreferredInput.Touch,
		UserInputService.PreferredInput
	)
	t.check(
		"a touch tap selects nothing, so no selection ring is drawn",
		GuiService.SelectedObject == nil,
		selectedName()
	)
end)

interactive("input-fact-follows-device", {}, function(t: LiveTest)
	local simulator = game:GetService("StudioDeviceSimulatorService")
	pcall(function()
		simulator:StopSimulationAsync()
	end)
	t.settle(40)
	local value = { io = device(t), simulator = simulator }
	t.check("a desktop without a pad has no gamepad", not UserInputService.GamepadEnabled)
	t.check(
		"a desktop without a pad prefers keyboard and mouse",
		UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse,
		UserInputService.PreferredInput
	)
	for _ = 1, 3 do
		value.io.click(Vector2.new(300, 300))
	end
	t.check(
		"pointer use keeps keyboard and mouse",
		UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse,
		UserInputService.PreferredInput
	)
	local header, handle = tableProbe(t)
	readTable(t, "desktop", header, handle, 40, 12)
	t.cleanup()
	return value
end, {
	afterPlug = function(t, value)
		t.settle(20)
		t.check("the Controller Emulator connected a gamepad", UserInputService.GamepadEnabled)
		value.io.warm()
		t.check(
			"a pad press makes the pad primary",
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		for index = 1, 10 do
			value.io.move(Vector2.new(200 + index * 7, 300))
		end
		t.settle(10)
		t.check(
			"mouse movement does not take the pad's primacy",
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		local header, handle = tableProbe(t)
		readTable(t, "desktop with a pad", header, handle, 44, 12)
		t.cleanup()
		value.simulator:SetDeviceAsync("xbox")
		t.settle(40)
		t.check("a console has no pointer", not UserInputService.MouseEnabled and not UserInputService.TouchEnabled)
		t.check(
			"a console prefers the pad",
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		local io = device(t)
		io.click(Vector2.new(300, 300))
		t.check(
			"a console stays on the pad whatever else arrives",
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		header, handle = tableProbe(t)
		readTable(t, "console", header, handle, 44, 12)
		t.cleanup()
		value.simulator:SetDeviceAsync("iphone_14")
		t.settle(60)
		t.check(
			"a phone prefers touch",
			UserInputService.PreferredInput == Enum.PreferredInput.Touch,
			UserInputService.PreferredInput
		)
		header, handle = tableProbe(t)
		readTable(t, "phone", header, handle, 44, 44)
		t.cleanup()
		value.simulator:SetDeviceAsync("xbox")
		t.settle(30)
	end,
})

add("pad-vm-navigation-selects", {}, function(t: LiveTest)
	local io = device(t)
	local value = monitors(t, Vector2.new(1280, 720), "Discover")
	io.warm()
	GuiService.SelectedObject = nil
	t.settle(4)
	io.pad("DPadDown")
	t.settle(6)
	local first = GuiService.SelectedObject
	t.note("first selection", first and first:GetFullName())
	t.check(
		"with nothing selected, one DPadDown shows the selection on a Discover control",
		first ~= nil and first:IsDescendantOf(value.stage),
		first and first:GetFullName()
	)
	io.pad("DPadDown")
	t.check(
		"the next DPadDown moves it",
		GuiService.SelectedObject ~= nil and GuiService.SelectedObject ~= first,
		selectedName()
	)
	GuiService.SelectedObject = nil
end)

add("pad-temperature-a-enters-edit", {}, function(t: LiveTest)
	local io = device(t)
	local _, built, field = temperatureField(t)
	if not field then
		return
	end
	io.warm()
	local stop = gamepadWatch()
	GuiService.SelectedObject = field
	t.settle(3)
	io.pad("ButtonA")
	t.check("gamepad A on the selected field enters editing", field:IsFocused())
	io.text("5")
	t.settle(2)
	t.check("typing edits the value", built.fahrenheitText() == "5", built.fahrenheitText())
	local seen = stop()
	t.note("gamepad events", seen)
	t.check("the press arrived as Gamepad1 ButtonA", table.find(seen, "ButtonA") ~= nil, seen)
	t.check("nothing is committed while editing", built.celsius() == nil, built.celsius())
	field:ReleaseFocus()
	t.settle(4)
	GuiService.SelectedObject = nil
end)

add("native-context-arbitration", {}, function(t: LiveTest)
	local io = device(t)
	local value = { high = 0, low = 0, highReleased = 0 }
	local stage = t.mount(function(_, Host: RobloxHost, Compose: ComposeModule)
		value.highOn = Compose.cell(true)
		return Host.Frame "Root" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.InputContext "High" {
				Priority = 3000,
				Sink = true,
				Enabled = value.highOn,
				Host.InputAction "Hit" {
					Type = Enum.InputActionType.Bool,
					Pressed = function()
						value.high += 1
					end,
					Released = function()
						value.highReleased += 1
					end,
					Host.InputBinding { KeyCode = Enum.KeyCode.X },
				},
			},
			Host.InputContext "Low" {
				Priority = 1000,
				Sink = false,
				Host.InputAction "Hit" {
					Type = Enum.InputActionType.Bool,
					Pressed = function()
						value.low += 1
					end,
					Host.InputBinding { KeyCode = Enum.KeyCode.X },
				},
			},
		}
	end, { frames = 10 })
	local high, low = t.find(stage, "High"), t.find(stage, "Low")
	t.check("both native contexts mount", high ~= nil and low ~= nil)
	if not (high and low) then
		return
	end
	io.key(Enum.KeyCode.X)
	t.check(
		"the higher sink context takes the key and the lower does not",
		value.high == 1 and value.low == 0,
		{ value.high, value.low }
	)
	value.highOn:set(false)
	t.settle(3)
	io.key(Enum.KeyCode.X)
	t.check(
		"disabling the high context releases the key to the lower one",
		value.high == 1 and value.low == 1,
		{ value.high, value.low }
	)
	io.press(Enum.KeyCode.X, true)
	io.press(Enum.KeyCode.X, true)
	io.press(Enum.KeyCode.X, false)
	t.settle(3)
	t.check("a repeated identical key-down presses once", value.low == 2, value.low)
	value.highOn:set(true)
	t.settle(3)
	local lowAction = t.as(low:FindFirstChild("Hit"), "InputAction")
	lowAction:Fire(true)
	lowAction:Fire(false)
	t.settle(3)
	t.check(
		"a scripted Fire reaches the lower action even under the sink",
		value.low == 3 and value.high == 1,
		{ value.high, value.low }
	)
	local highAction = t.as(high:FindFirstChild("Hit"), "InputAction")
	io.press(Enum.KeyCode.X, true)
	t.settle(3)
	t.check("the held key holds the high action's Bool state", highAction:GetState() == true, highAction:GetState())
	value.highOn:set(false)
	t.settle(4)
	t.check("disabling the context resets its held Bool state", highAction:GetState() == false, highAction:GetState())
	t.note("releases after disable", value.highReleased)
	io.press(Enum.KeyCode.X, false)
	t.settle(3)
	low:Destroy()
	t.settle(2)
	local ok = pcall(function()
		io.key(Enum.KeyCode.X)
	end)
	t.check("a key for a destroyed context raises nothing", ok)
	t.check("a destroyed context delivers nothing", value.low == 3, value.low)
	local fired = pcall(function()
		lowAction:Fire(true)
		lowAction:Fire(false)
	end)
	t.note("scripted fire on a destroyed context", { ok = fired, low = value.low })
end)

local function shortcutPair(t: LiveTest)
	local value = { plain = 0, shifted = 0 }
	t.mount(function(UI: FacetControls)
		local shift: boolean? = true
		return UI.VStack "Pair" {
			UI.Button "Plain" {
				label = "Plain K",
				shortcut = { keyCode = "K" },
				onActivate = function()
					value.plain += 1
				end,
			},
			UI.Button "Shifted" {
				label = "Shift K",
				shortcut = { keyCode = "K", modifiers = { shift = shift } },
				onActivate = function()
					value.shifted += 1
				end,
			},
		}
	end, { frames = 12 })
	return value
end

add("modifier-shortcuts-and-key-up", {}, function(t: LiveTest)
	local io = device(t)
	local value = shortcutPair(t)
	GuiService.SelectedObject = nil
	io.key(Enum.KeyCode.K)
	t.check(
		"plain K fires the plain shortcut only",
		value.plain == 1 and value.shifted == 0,
		{ value.plain, value.shifted }
	)
	io.press(Enum.KeyCode.LeftShift, true)
	io.key(Enum.KeyCode.K)
	io.press(Enum.KeyCode.LeftShift, false)
	t.settle(3)
	t.check(
		"Shift+K fires the shifted shortcut and preempts the plain one",
		value.shifted == 1 and value.plain == 1,
		{ value.plain, value.shifted }
	)
	io.key(Enum.KeyCode.K)
	t.check(
		"plain K works normally after a shifted press",
		value.plain == 2 and value.shifted == 1,
		{ value.plain, value.shifted }
	)
	io.press(Enum.KeyCode.RightShift, true)
	io.key(Enum.KeyCode.K)
	io.press(Enum.KeyCode.RightShift, false)
	t.settle(3)
	t.check(
		"the right Shift sibling fires the same shortcut",
		value.shifted == 2 and value.plain == 2,
		{ value.plain, value.shifted }
	)
	io.press(Enum.KeyCode.K, true)
	io.press(Enum.KeyCode.LeftShift, true)
	io.press(Enum.KeyCode.K, false)
	io.press(Enum.KeyCode.LeftShift, false)
	t.settle(3)
	io.key(Enum.KeyCode.K)
	t.check(
		"tapping Shift while plain K is held does not steal its key-up",
		value.plain == 4 and value.shifted == 2,
		{ value.plain, value.shifted }
	)
	io.press(Enum.KeyCode.LeftShift, true)
	io.press(Enum.KeyCode.K, true)
	io.press(Enum.KeyCode.LeftShift, false)
	io.press(Enum.KeyCode.K, false)
	t.settle(3)
	io.press(Enum.KeyCode.LeftShift, true)
	io.key(Enum.KeyCode.K)
	io.press(Enum.KeyCode.LeftShift, false)
	t.settle(3)
	t.check(
		"a chord whose Shift released first leaves no stuck state: the next chord fires",
		value.shifted == 4,
		{ value.plain, value.shifted }
	)
	io.press(Enum.KeyCode.LeftShift, true)
	t.settle(2)
	io.press(Enum.KeyCode.LeftShift, false)
	t.settle(2)
	io.key(Enum.KeyCode.K)
	t.check(
		"after an interrupted Shift the engine holds no modifier: plain K fires",
		value.plain == 5,
		{ value.plain, value.shifted }
	)
end)

add("editing-sinks-lower-navigation", {}, function(t: LiveTest)
	local io = device(t)
	local moved = 0
	local _, value = fieldForm(t)
	local extra = t.mount(function(_, Host: RobloxHost)
		return Host.InputContext "CharacterControls" {
			Priority = 1000,
			Sink = false,
			Host.InputAction "Move" {
				Type = Enum.InputActionType.Bool,
				Pressed = function()
					moved += 1
				end,
				Host.InputBinding { KeyCode = Enum.KeyCode.Down },
			},
		}
	end, { frames = 6 })
	t.check("the character context mounts", extra ~= nil)
	local field = value.field
	if not field then
		return
	end
	GuiService.SelectedObject = nil
	t.settle(2)
	io.key(Enum.KeyCode.Down)
	t.check("with nothing editing, Down reaches the lower gameplay context", moved == 1, moved)
	GuiService.SelectedObject = field
	t.settle(3)
	io.key(Enum.KeyCode.Return)
	t.check("Return enters editing", field:IsFocused())
	io.key(Enum.KeyCode.Down)
	io.key(Enum.KeyCode.Down)
	t.check("while editing, Down never reaches the lower context", moved == 1, moved)
	t.check("the selection stays on the field", GuiService.SelectedObject == field, selectedName())
	io.key(Enum.KeyCode.Return)
	t.check("Return ends the edit", not field:IsFocused())
	GuiService.SelectedObject = nil
	t.settle(3)
	io.key(Enum.KeyCode.Down)
	t.check("after the edit, Down reaches the lower context again", moved == 2, moved)
end)

add("actions-released-with-their-owner", {}, function(t: LiveTest)
	local io = device(t)
	local baseline = #t.inputContexts()
	local fired = 0
	t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.VStack "Owned" {
			UI.Button "Save" {
				label = "Save",
				shortcut = { keyCode = "K" },
				onActivate = function()
					fired += 1
				end,
			},
			UI.Button "Close" { label = "Close", dialogAction = "cancel" :: "cancel" },
			UI.TextInput "Name" { value = Compose.cell("seed"), onChange = function() end },
		}
	end, { frames = 12 })
	local mounted = #t.inputContexts()
	t.note("contexts", { baseline = baseline, mounted = mounted })
	t.check("the mounted controls own native input contexts", mounted > baseline, { baseline, mounted })
	io.key(Enum.KeyCode.K)
	t.check("the shortcut fires while mounted", fired == 1, fired)
	t.cleanup()
	t.settle(4)
	t.check(
		"unmounting destroys every context the controls created",
		#t.inputContexts() == baseline,
		{ baseline, #t.inputContexts() }
	)
	local ok = pcall(function()
		io.key(Enum.KeyCode.K)
	end)
	t.check("a key after teardown raises nothing", ok)
	t.check("a disposed control delivers nothing", fired == 1, fired)
end)

add("one-action-many-devices", {}, function(t: LiveTest)
	local io = device(t)
	local fired = 0
	local before: { InputContext } = t.inputContexts()
	local stage = t.mount(function(UI: FacetControls)
		return UI.Button "Close" {
			label = "Close",
			shortcut = { keyCode = "K" },
			dialogAction = "cancel" :: "cancel",
			onActivate = function()
				fired += 1
			end,
		}
	end, { frames = 12 })
	local action: Instance?
	local after: { InputContext } = t.inputContexts()
	for _, context in after do
		if not table.find(before, context) then
			local found = context:FindFirstChild("Shortcut")
			if found then
				action = found
			end
		end
	end
	t.check("the button owns one Shortcut InputAction", action ~= nil)
	if not action then
		return
	end
	local keys = {}
	for _, binding in action:GetChildren() do
		if binding:IsA("InputBinding") then
			table.insert(keys, binding.KeyCode.Name)
		end
	end
	t.note("bindings", keys)
	t.check(
		"one action carries a keyboard and a gamepad binding",
		table.find(keys, "K") ~= nil and table.find(keys, "ButtonB") ~= nil,
		keys
	)
	io.key(Enum.KeyCode.K)
	t.check("the keyboard binding fires the action", fired == 1, fired)
	local button = t.get(stage, "Close", "TextButton")
	io.click(centre(button))
	t.check("a pointer press on the same control fires it", fired == 2, fired)
end)

add("pad-one-action-many-devices", {}, function(t: LiveTest)
	local io = device(t)
	local fired = 0
	t.mount(function(UI: FacetControls)
		return UI.Button "Close" {
			label = "Close",
			shortcut = { keyCode = "K" },
			dialogAction = "cancel" :: "cancel",
			onActivate = function()
				fired += 1
			end,
		}
	end, { frames = 12 })
	io.warm()
	GuiService.SelectedObject = nil
	t.settle(2)
	local stop = gamepadWatch()
	io.pad("ButtonB")
	t.note("gamepad events", stop())
	t.check("Gamepad1 ButtonB fires the same action", fired == 1, fired)
end)

add("touch-one-action-many-devices", {}, function(t: LiveTest)
	touch(t)
	local io = device(t)
	local fired = 0
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Holder" {
			Position = UDim2.fromOffset(40, 240),
			Size = UDim2.fromOffset(200, 100),
			BackgroundTransparency = 1,
			UI.Button "Close" {
				label = "Close",
				shortcut = { keyCode = "K" },
				dialogAction = "cancel" :: "cancel",
				onActivate = function()
					fired += 1
				end,
			},
		}
	end, { frames = 12 })
	io.click(centre(t.get(stage, "Close", "TextButton")))
	t.check("a touch tap fires the same control once", fired == 1, fired)
end)

local function hoverProbe(t: LiveTest, value: { activated: number })
	return t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Holder" {
			Position = UDim2.fromOffset(40, 240),
			Size = UDim2.fromOffset(300, 200),
			BackgroundTransparency = 1,
			UI.VStack "Column" {
				UI.Button "Go" {
					label = "Go",
					help = "Starts the race",
					onActivate = function()
						value.activated += 1
					end,
				},
				UI.Text "Caption" { text = "A caption" },
			},
		}
	end, { frames = 12 })
end

local function guiStates(node: GuiObject): { string }
	local seen: { string } = {}
	node:GetPropertyChangedSignal("GuiState"):Connect(function()
		table.insert(seen, node.GuiState.Name)
	end)
	return seen
end

local function fill(node: GuiObject): string
	return `{node:GetStyled("BackgroundColor3")}|{node:GetStyled("BackgroundTransparency")}`
end

local function paint(node: GuiObject): string
	return `{node:GetStyled("TextColor3")}|{node:GetStyled("BackgroundColor3")}|{node:GetStyled(
		"BackgroundTransparency"
	)}|{node:GetStyled("TextTransparency")}`
end

add("hover-follows-the-pointer", {}, function(t: LiveTest)
	local io = device(t)
	local value = { activated = 0 }
	local stage = hoverProbe(t, value)
	local go, caption = t.maybe(t.find(stage, "Go"), "GuiObject"), t.maybe(t.find(stage, "Caption"), "GuiObject")
	t.check("the button and caption mount", go ~= nil and caption ~= nil)
	if not (go and caption) then
		return
	end
	io.move(Vector2.new(5, 5))
	t.settle(10)
	local rest = fill(go)
	io.move(centre(go))
	io.move(centre(go) + Vector2.new(2, 0))
	t.settle(10)
	t.check(
		"a resting mouse puts the button in the engine Hover state",
		go.GuiState == Enum.GuiState.Hover,
		go.GuiState
	)
	local hovered = fill(go)
	t.note("rest and hover fills", { rest = rest, hover = hovered })
	t.check("the hover StyleRule paints a fill distinct from rest", hovered ~= rest, { rest, hovered })
	io.move(Vector2.new(5, 5))
	t.settle(10)
	local calm = paint(caption)
	io.move(centre(caption))
	io.move(centre(caption) + Vector2.new(2, 0))
	t.settle(10)
	t.note("caption state under the mouse", caption.GuiState)
	t.check(
		"a non-interactive caption paints nothing different under the mouse",
		paint(caption) == calm,
		{ calm, paint(caption) }
	)
	io.move(Vector2.new(5, 5))
	t.settle(10)
	t.check(
		"leaving returns the button to rest",
		go.GuiState == Enum.GuiState.Idle and fill(go) == rest,
		{ go.GuiState, fill(go) }
	)
	io.click(centre(go))
	t.check("a click activates the button once", value.activated == 1, value.activated)
end)

add("touch-never-hovers", {}, function(t: LiveTest)
	touch(t)
	local io = device(t)
	local value = { activated = 0 }
	local stage = hoverProbe(t, value)
	local go = t.maybe(t.find(stage, "Go"), "TextButton")
	if not go then
		t.check("the button mounts", false)
		return
	end
	t.settle(10)
	local rest = fill(go)
	local states = guiStates(go)
	io.click(centre(go))
	t.settle(40)
	t.note("touch states", states)
	t.check("a touch tap never puts the button in the Hover state", table.find(states, "Hover") == nil, states)
	t.check(
		"the tap still activates the button: nothing essential is behind hover",
		value.activated == 1,
		value.activated
	)
	t.check("the button settles back to its rest fill", fill(go) == rest, { fill(go), rest })
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	t.check("no help panel shows on touch", visibleNamed(t, assert(gui), "HelpText") == nil)
end)

interactive("hover-arrives-with-a-mouse", {}, function(t: LiveTest)
	touch(t)
	local stage = hoverProbe(t, { activated = 0 })
	local go = t.maybe(t.find(stage, "Go"), "TextButton")
	t.check("the button mounts on the phone", go ~= nil)
	local value = { stage = stage, go = assert(go) }
	return value
end, {
	afterDesktop = function(t: LiveTest, value: { stage: Frame, go: GuiObject })
		t.settle(20)
		t.check("the device now has a mouse", UserInputService.MouseEnabled)
		local io = device(t)
		io.move(Vector2.new(5, 5))
		t.settle(6)
		local rest = fill(value.go)
		io.move(centre(value.go))
		io.move(centre(value.go) + Vector2.new(2, 0))
		t.settle(10)
		t.check(
			"the button mounted under touch hovers when a mouse joins",
			value.go.GuiState == Enum.GuiState.Hover,
			value.go.GuiState
		)
		t.check("and paints its hover fill", fill(value.go) ~= rest, { rest, fill(value.go) })
	end,
})

add("help-leaves-with-its-surface", {}, function(t: LiveTest)
	local io = device(t)
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		open = Compose.cell(true)
		return UI.Sheet "Editor" {
			isPresented = open,
			detent = Compose.cell("medium"),
			title = "Editor",
			content = function(): Instance
				return UI.Button "Post" { label = "Post", help = "Posts this avatar" }
			end,
		}
	end, { frames = 30 })
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local post = visibleNamed(t, assert(gui), "Post")
	t.check("the sheet shows its Post button", post ~= nil)
	if not post then
		return
	end
	io.move(centre(post))
	io.move(centre(post) + Vector2.new(1, 0))
	t.settle(50)
	local text = t.maybe(visibleNamed(t, assert(gui), "HelpText"), "TextLabel")
	t.check(
		"resting the mouse shows the help",
		text ~= nil and text.ContentText == "Posts this avatar",
		text and text.ContentText
	)
	open:set(false)
	t.settle(40)
	t.check("dismissing the surface takes its help with it", visibleNamed(t, assert(gui), "HelpText") == nil)
	t.check("and its button", visibleNamed(t, assert(gui), "Post") == nil)
end)

local function sliderProbe(t: LiveTest)
	local value: NumberCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		value = Compose.cell(0)
		return Host.Frame "Holder" {
			Position = UDim2.new(0, 40, 0.5, -40),
			Size = UDim2.fromOffset(300, 80),
			BackgroundTransparency = 1,
			UI.Slider "Vol" { value = value, min = 0, max = 100, Size = UDim2.fromOffset(300, 44) },
		}
	end, { frames = 12 })
	return stage, value
end

local function sliderDrag(
	t: LiveTest,
	io: { read drag: (Vector2, Vector2, number?, number?) -> () },
	stage: Frame,
	value: NumberCell,
	where: string
)
	local track = t.maybe(t.find(stage, "Track"), "Frame")
	t.check(`{where}: the track mounts`, track ~= nil)
	if not track then
		return
	end
	t.inside(`{where}: the track is inside the test stage`, track, stage)
	local r = t.rect(track)
	local y = r.y + r.h / 2
	local samples = {}
	local watches: { RBXScriptConnection } = {}
	for _, detector in track:GetDescendants() do
		if detector:IsA("UIDragDetector") then
			local connection: RBXScriptConnection = detector.DragContinue:Connect(function(position: Vector2)
				table.insert(samples, {
					detector = assert(detector.Parent).Name,
					pointer = position,
					track = t.rect(track),
					value = value:peek(),
				})
			end)
			table.insert(watches, connection)
		end
	end
	t.note(`{where} track before`, r)
	io.drag(Vector2.new(r.x + 1, y), Vector2.new(r.x + r.w / 2, y), 16)
	t.settle(10)
	for _, watch in watches do
		watch:Disconnect()
	end
	t.note(`{where} track after`, t.rect(track))
	t.note(`{where} native drag samples`, samples)
	t.note(`{where} value`, value:peek())
	t.near(`{where}: a drag to the middle of the track sets the middle value`, value:peek(), 50, 3)
end

add("slider-mouse-drag", {}, function(t: LiveTest)
	local io = device(t)
	local stage, value = sliderProbe(t)
	sliderDrag(t, io, stage, value, "mouse")
end)

add("touch-slider-drag", {}, function(t: LiveTest)
	touch(t)
	local io = device(t)
	local stage, value = sliderProbe(t)
	sliderDrag(t, io, stage, value, "touch")
end)

add("pad-table-row-a-selects", {}, function(t: LiveTest)
	local io = device(t)
	local selection: SelectionCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local columns2064: { TableColumn } = { { id = "name", label = "Name" } }
		local made: SelectionCell = Compose.cell({})
		selection = made
		local scores: { Score } =
			{ { id = "a", name = "Alpha" }, { id = "b", name = "Bravo" }, { id = "c", name = "Charlie" } }
		local spec: IdNameTableSpec = {
			Name = "Scores",
			from = scores,
			key = "id",
			selection = made,
			selectionMode = "multiple" :: "multiple",
			editing = true,
			Size = UDim2.fromOffset(400, 240),
			columns = columns2064,
		}
		return UI.Table(spec)
	end, { size = Vector2.new(600, 400), frames = 20 })
	local rows: { GuiButton } = {}
	for _, node in stage:GetDescendants() do
		if
			node:IsA("GuiButton")
			and node.Selectable
			and t.visible(node)
			and string.find(node:GetFullName(), "Body", 1, true)
		then
			table.insert(rows, node)
		end
	end
	table.sort(rows, function(a: GuiButton, b: GuiButton)
		return a.AbsolutePosition.Y < b.AbsolutePosition.Y
	end)
	t.check("the table rows are selection stops", #rows >= 3, #rows)
	if #rows < 2 then
		return
	end
	io.warm()
	local stop = gamepadWatch()
	GuiService.SelectedObject = rows[1]
	t.settle(3)
	io.pad("ButtonA")
	t.check("gamepad A on the first row selects it", selection:peek().a == true, selection:peek())
	io.pad("DPadDown")
	t.check("DPadDown moves to the next row", GuiService.SelectedObject ~= rows[1], selectedName())
	io.pad("ButtonA")
	t.check(
		"gamepad A adds the second row",
		selection:peek().a == true and selection:peek().b == true,
		selection:peek()
	)
	io.pad("ButtonA")
	t.check("gamepad A again removes it", selection:peek().b ~= true, selection:peek())
	t.note("gamepad events", stop())
	GuiService.SelectedObject = nil
end)

return cases
