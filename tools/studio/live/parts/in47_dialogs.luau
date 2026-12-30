--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local gamepadWatch = Kit.gamepadWatch
local device = Kit.device
local centre = Kit.centre
local selectedName = Kit.selectedName
local textBox = Kit.textBox
local visibleNamed = Kit.visibleNamed
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

type Built = { read screen: () -> Instance } | (() -> Instance)
local noSelection: { [string]: boolean } = {}
export type Score = { id: string, name: string }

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

return { cases = cases, noSelection = noSelection, temperatureField = temperatureField, touch = touch }
