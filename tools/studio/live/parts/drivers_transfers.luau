--!strict
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local DriverKit = require(game:GetService("ReplicatedStorage").FacetLive.parts.driver_kit)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type Pointer = DriverKit.Pointer

local settle = DriverKit.settle
local gui = DriverKit.gui
local centre = DriverKit.centre

type ReadCell = { read peek: (ReadCell) -> unknown }

local function textBoxText(instance: Instance): string
	return if instance:IsA("TextBox") then instance.Text else ""
end

return function(session: DriverKit.Session): DriverKit.Drivers
	local live = session.live
	local press = session.press
	local options = session.options
	local keyboardInput = session.keyboardInput
	local drivers: DriverKit.Drivers = {}
	drivers["reserved-slots-pointer-recall"] = function(
		_: LiveTest,
		value: {
			read source: unknown,
			read stage: GuiObject,
			read target: unknown,
		},
		io: Pointer
	)
		io.drag(centre(value.source), centre(value.target))
		live.step("afterStage")
		local slot: GuiObject = value.stage
		for _, child in value.stage:GetDescendants() do
			if child:IsA("GuiObject") and child:GetAttribute("FacetReservedKey") == "A" then
				slot = child
			end
		end
		io.drag(centre(value.target), centre(slot))
		live.step("afterRecall")
		live.step("afterRelease")
	end
	drivers["collection-immediate-touch-transfer"] = function(
		_: LiveTest,
		value: { read source: unknown, read target: unknown },
		io: Pointer
	)
		local from, to = centre(value.source), centre(value.target)
		io.down(from)
		io.move(from + Vector2.new(8, 0))
		live.step("afterEightPixels")
		for index = 1, 16 do
			io.move((from + Vector2.new(8, 0)):Lerp(to, index / 16))
		end
		live.step("whileDragging")
		io.up(to)
		live.step("afterDrop")
	end
	drivers["travel-recycled-destination"] = function(
		_: LiveTest,
		value: {
			read destination: { read set: (unknown, unknown) -> () },
			read remove: () -> (),
			read replace: () -> (),
			read targets: { unknown },
		}
	)
		value.destination:set(assert(value.targets[1]))
		settle(2)
		value.replace()
		settle(120)
		live.step("afterReplace")
		value.remove()
		settle(120)
		live.step("afterRemove")
	end
	for _, id in { "zoom-capture-camera", "zoom-collection-capture-camera" } do
		drivers[id] = function(_: LiveTest, value: { read tile: unknown }, io: Pointer)
			local at = centre(value.tile)
			io.heldDrag(at, at + Vector2.new(20, 20))
			settle(120)
			live.step("whileLifted")
			io.up(at + Vector2.new(20, 20))
			settle(120)
			live.step("afterRelease")
		end
	end
	drivers["shuffle-pointer"] = function(t: LiveTest, value: { read row: Instance }, io: Pointer)
		local button = gui(assert(value.row.Parent):FindFirstChild("Shuffle", true))
		assert(button:IsA("GuiButton"))
		local activated = 0
		local watch = button.Activated:Connect(function()
			activated += 1
		end)
		t.note("shuffle button", t.rect(button))
		io.click(centre(button))
		settle(240)
		t.note("shuffle activations", activated)
		live.step("afterShuffle")
		io.click(centre(button))
		settle(8)
		io.click(centre(button))
		settle(240)
		live.step("afterInterrupt")
		watch:Disconnect()
	end
	drivers["shuffle-gamepad"] = function(t: LiveTest, value: { read row: Instance })
		GuiService.SelectedObject = gui(assert(value.row.Parent):FindFirstChild("Shuffle", true))
		press(t, { "ButtonA" })
		settle(240)
		live.step("afterShuffle")
		press(t, { "ButtonA" })
		settle(8)
		press(t, { "ButtonA" })
		settle(240)
		live.step("afterInterrupt")
	end
	drivers["hover-slot-reflow"] = function(
		_: LiveTest,
		value: { read source: unknown, read stage: GuiObject },
		io: Pointer
	)
		local source = centre(value.source)
		local node = gui(value.stage:FindFirstChild("B", true))
		local slot = node.AbsolutePosition + node.AbsoluteSize * Vector2.new(0.25, 0.5)
		io.heldDrag(source, slot)
		live.step("whileHovering")
		io.move(source)
		live.step("afterLeave")
		io.up(source)
	end
	drivers["pointer-contact-scroll-and-travel"] = function(
		_: LiveTest,
		value: { read source: unknown, read target: unknown },
		io: Pointer
	)
		local source, target = centre(value.source), centre(value.target)
		io.click(source)
		live.step("afterTap")
		io.heldDrag(source, target)
		live.step("whileDragging")
		io.up(target)
		live.step("afterDrop")
	end
	drivers["keyboard-gamepad-place-and-cancel"] = function(t: LiveTest, _: unknown, io: Pointer)
		if keyboardInput then
			io.hold(Enum.KeyCode.Return, 3)
			live.step("afterPickUp")
			io.hold(Enum.KeyCode.Down, 3)
			live.step("afterTarget")
			io.hold(Enum.KeyCode.Return, 3)
			live.step("afterPlace")
			io.hold(Enum.KeyCode.Return, 3)
			press(t, { "ButtonB" })
			live.step("afterCancel")
		else
			press(t, { "ButtonA" })
			live.step("afterPickUp")
			press(t, { "DPadDown" })
			live.step("afterTarget")
			press(t, { "ButtonA" })
			live.step("afterPlace")
			press(t, { "ButtonA" })
			press(t, { "ButtonB" })
			live.step("afterCancel")
		end
	end
	drivers["travel-pointer"] = function(_: LiveTest, value: { read source: unknown }, io: Pointer)
		local stage = assert(gui(value.source).Parent)
		io.click(centre(assert(stage:FindFirstChild("Send", true))))
		settle(120)
		live.step("afterSend")
		io.click(centre(assert(stage:FindFirstChild("Return", true))))
		settle(120)
		live.step("afterReverse")
	end
	drivers["zoom-pointer"] = function(_: LiveTest, value: { read tile: unknown, read view: unknown }, io: Pointer)
		local view = gui(value.view)
		local at = view.AbsolutePosition + Vector2.new(view.AbsoluteSize.X - 80, 80)
		io.controlWheel(at, 1)
		live.step("afterFocusZoom")
		io.doubleClick(at)
		settle(60)
		live.step("afterDoubleTap")
		io.controlWheel(at, 2)
		live.step("afterWheelZoom")
		io.pointerAction(at, { Wheel = 2 })
		live.step("afterWheelPan")
		io.drag(at, at - Vector2.new(0, 40))
		live.step("afterMousePan")
		local contact = centre(value.tile)
		io.heldDrag(contact, contact + Vector2.new(20, 20))
		live.step("afterChildDrag")
		io.up(contact + Vector2.new(20, 20))
	end
	do
		local travelDrivers = require(game.ReplicatedStorage.FacetLive.zoom_travel_drivers)(
			live.step,
			press,
			settle,
			function(node)
				GuiService.SelectedObject = node
			end
		)
		for id, driver in travelDrivers do
			drivers[id] = function(t: LiveTest, value: never, _io: Pointer)
				driver(t, value)
			end
		end
	end
	drivers["board-typing-advances-native-selection"] = function(_: LiveTest, _value: unknown, io: Pointer)
		io.hold(Enum.KeyCode.A, 3)
		live.step("afterFirst")
		io.hold(Enum.KeyCode.A, 3)
		live.step("afterSecond")
		io.hold(Enum.KeyCode.Left, 3)
		live.step("afterNavigation")
	end
	drivers["board-typing-pointer-and-text-entry"] = function(
		t: LiveTest,
		value: {
			read chat: unknown,
			read counts: () -> ...unknown,
			read scope: { current: ReadCell, actions: { Letter: InputAction } },
		},
		io: Pointer
	)
		local received: { string } = {}
		local connection = UserInputService.InputBegan:Connect(function(event)
			table.insert(received, event.KeyCode.Name)
		end)
		t.note(
			"initial command state",
			{ key = value.scope.current:peek(), enabled = value.scope.actions.Letter.Enabled }
		)
		io.hold(Enum.KeyCode.A, 3)
		t.note("placement counts", { value.counts() })
		live.step("afterPlace")
		io.click(centre(value.chat))
		io.hold(Enum.KeyCode.A, 3)
		io.text("A")
		local chatBox = value.chat
		t.note("text entry state", {
			focused = UserInputService:GetFocusedTextBox() == chatBox,
			text = if typeof(chatBox) == "Instance" then textBoxText(chatBox) else "",
		})
		live.step("afterChat")
		io.hold(Enum.KeyCode.Backspace, 3)
		t.note("recall counts", { value.counts() })
		t.note("native keys received", received)
		connection:Disconnect()
		live.step("afterRecall")
	end
	drivers["reward-pointer"] = function(_: LiveTest, value: { read target: unknown }, io: Pointer)
		local root = assert(gui(value.target).Parent)
		local play = gui(root:FindFirstChild("Play", true))
		local finish = gui(root:FindFirstChild("Finish", true))
		io.click(centre(play))
		settle(180)
		live.step("afterReward")
		io.click(centre(play))
		io.click(centre(finish))
		settle(60)
		live.step("afterFinish")
	end
	drivers["board-command-gamepad"] = function(t: LiveTest, value: { read first: GuiObject })
		GuiService.SelectedObject = value.first
		press(t, { "ButtonX" })
		live.step("afterPlace")
		press(t, { "DPadRight" })
		press(t, { "ButtonY" })
		live.step("afterRecall")
	end
	drivers["reward-gamepad"] = function(t: LiveTest, value: { read target: unknown })
		local root = assert(gui(value.target).Parent)
		local play = gui(root:FindFirstChild("Play", true))
		local finish = gui(root:FindFirstChild("Finish", true))
		GuiService.SelectedObject = play
		press(t, { "ButtonA" })
		settle(180)
		live.step("afterReward")
		GuiService.SelectedObject = play
		press(t, { "ButtonA" })
		GuiService.SelectedObject = finish
		press(t, { "ButtonA" })
		settle(60)
		live.step("afterFinish")
	end
	drivers["tray-grows-with-text-size"] = function(_: LiveTest)
		assert(type(options.changeNativeTextSize) == "function", "native text-size setting requires an external driver")
		options.changeNativeTextSize()
		settle(60)
		live.step("afterChange")
	end
	drivers["text-edit-carries-gamepad-connect"] = function(_: LiveTest)
		assert(options.connectGamepad)()
		live.step("afterConnect")
		assert(options.disconnectGamepad)()
	end
	drivers["radial-hot-switch-keeps-open"] = function(_: LiveTest)
		assert(options.connectGamepad)()
		live.step("afterPlug")
		assert(options.disconnectGamepad)()
		live.step("afterUnplug")
	end
	drivers["input-fact-follows-device"] = function(_: LiveTest)
		assert(options.connectGamepad)()
		live.step("afterPlug")
		assert(options.disconnectGamepad)()
	end
	drivers["hover-arrives-with-a-mouse"] = function(_: LiveTest)
		game:GetService("StudioDeviceSimulatorService"):StopSimulationAsync()
		settle(60)
		live.step("afterDesktop")
	end
	return drivers
end
