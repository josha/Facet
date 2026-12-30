--!strict
local GuiService = game:GetService("GuiService")
local DriverKit = require(game:GetService("ReplicatedStorage").FacetLive.parts.driver_kit)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type Pointer = DriverKit.Pointer

local settle = DriverKit.settle
local gui = DriverKit.gui
local centre = DriverKit.centre
local point = DriverKit.point

return function(session: DriverKit.Session): DriverKit.Drivers
	local live = session.live
	local press = session.press
	local keyboardInput = session.keyboardInput
	local drivers: DriverKit.Drivers = {}
	drivers["dtp-menu-centred"] = function(t: LiveTest)
		press(t, { "Return" })
		live.step("afterReturn")
	end
	drivers["chip-edit-live"] = function(t: LiveTest)
		press(t, { "Delete" })
		live.step("afterDelete")
	end
	drivers["color-grid-wraps-two-dimensions"] = function(t: LiveTest)
		press(t, { "DPadDown" })
		live.step("afterDown")
		press(t, { "DPadRight" })
		live.step("afterRight")
	end
	for _, id in { "dtp-ten-foot-pad-open-and-back", "color-ten-foot-pad-open-and-back" } do
		drivers[id] = function(t: LiveTest)
			press(t, { "ButtonA" })
			live.step("afterOpen")
			press(t, { "ButtonB" })
			live.step("afterBack")
		end
	end
	drivers["color-ten-foot-center"] = function(t: LiveTest)
		for _ = 1, 8 do
			press(t, { "DPadDown" })
		end
		live.step("afterDown")
		for _ = 1, 8 do
			press(t, { "StickUp" })
		end
		live.step("afterUp")
	end
	drivers["dialog-body-pad-scrolls-then-moves"] = function(t: LiveTest)
		press(t, { "DPadDown" })
		live.step("afterDown")
		for _ = 1, 15 do
			press(t, { "DPadDown" })
		end
		live.step("afterDownMany")
	end
	drivers["menu-real-pad-opens-and-closes"] = function(t: LiveTest)
		for _ = 1, 2 do
			press(t, { "ButtonA" })
			live.step("opened")
			press(t, { "ButtonB" })
			live.step("closed")
		end
	end
	drivers["popover-real-pad-and-trigger-click"] = function(t: LiveTest, value: { read trigger: unknown }, io: Pointer)
		press(t, { "ButtonA" })
		live.step("opened")
		press(t, { "ButtonB" })
		live.step("cancelled")
		live.step("reopen")
		io.click(centre(value.trigger))
		live.step("clicked")
	end
	local shortRooms: { [string]: string } =
		{ ["dialog-short-room-pad-walk"] = "Leave", ["sheet-short-room-pad-walk"] = "Join" }
	for id, _last in shortRooms do
		drivers[id] = function(t: LiveTest, value: { read panel: Instance })
			local last: GuiObject? = nil
			for _, node in value.panel:GetDescendants() do
				if node:IsA("GuiButton") and (last == nil or node.AbsolutePosition.Y > last.AbsolutePosition.Y) then
					last = node
				end
			end
			for _ = 1, 40 do
				if GuiService.SelectedObject == last then
					break
				end
				press(t, { "DPadDown" })
			end
			live.step("walked")
		end
	end
	drivers["changed-controls-board"] = function(t: LiveTest, value: { read stage: GuiObject }, io: Pointer)
		io.pointerAction(centre(t.find(value.stage, "ReviewScroll")), { Wheel = -40 })
		live.step("held")
	end
	drivers["radial-menu-board"] = function(t: LiveTest, value: { read stage: GuiObject }, io: Pointer)
		io.click(centre(t.find(value.stage, "N")))
		live.step("held")
	end
	for _, width in { 390, 1280 } do
		drivers["hud-settings-nonmodal-" .. width] = function(
			_: LiveTest,
			value: {
				read close: unknown,
				read outside: unknown,
				read trigger: unknown,
			},
			io: Pointer
		)
			io.click(centre(value.trigger))
			settle(30)
			live.step("afterOpen")
			io.click(centre(value.outside))
			settle(30)
			live.step("afterOutside")
			io.click(centre(value.close))
			settle(30)
			live.step("afterClose")
		end
	end
	drivers["held-button-destruction-cancels"] = function(_: LiveTest, value: { read button: unknown }, io: Pointer)
		local at = centre(value.button)
		io.down(at)
		live.step("whileHeld")
		io.up(at)
		live.step("afterRelease")
	end
	drivers["gallery-keyboard-reaches-demos"] = function(t: LiveTest)
		press(t, { "Down", "Down" })
		live.step("afterDownDown")
		press(t, { "Return" })
		live.step("afterReturn")
		press(t, { "Return" })
		live.step("afterReturnAgain")
	end
	drivers["held-arrow-repeats-and-stops"] = function(_: LiveTest, _value: unknown, io: Pointer)
		io.hold(Enum.KeyCode.Down, 150)
		live.step("afterHold")
	end
	drivers["form-controls-traverse-in-document-order"] = function(t: LiveTest)
		local keys = {}
		for _ = 1, 20 do
			table.insert(keys, "Down")
		end
		press(t, keys)
		live.step("afterWalk")
	end
	drivers["return-activates-the-selected-row"] = function(t: LiveTest)
		press(t, { "Return" })
		live.step("afterReturn")
	end
	drivers["open-tray-steps-sideways"] = function(t: LiveTest)
		press(t, { "Right", "Right" })
		live.step("afterRight")
	end
	drivers["tab-key-traversal"] = function(t: LiveTest)
		press(t, { "Tab" })
		live.step("afterTab")
	end
	drivers["range-slider-drag"] = function(_: LiveTest, _value: unknown, io: Pointer)
		local points = session.points()
		io.drag(point(points, "gapLower"), point(points, "gapPast"))
		live.step("dragGap")
		io.drag(point(points, "pileUpper"), point(points, "pileLeft"))
		live.step("dragPile")
	end
	drivers["drag-moves-a-layer-below-its-siblings"] = function(_: LiveTest, _value: unknown, io: Pointer)
		local points = session.points()
		io.drag(point(points, "first"), point(points, "below"))
		live.step("drag")
	end
	drivers["resize-handle-drag-sets-the-layer-width"] = function(_: LiveTest, _value: unknown, io: Pointer)
		local points = session.points()
		io.drag(point(points, "east"), point(points, "past"))
		live.step("drag")
	end
	drivers["held-tile-opens-its-slot-and-settles-on-drop"] = function(_: LiveTest, _value: unknown, io: Pointer)
		local points = session.points()
		io.heldDrag(point(points, "from"), point(points, "to"))
		live.step("held")
		io.up(point(points, "to"))
		live.step("dropped")
	end
	drivers["double-tap-over-cell-buttons-toggles-zoom"] = function(_: LiveTest, _value: unknown, io: Pointer)
		local at = point(session.points(), "cell")
		io.click(at)
		live.step("single")
		io.click(at)
		io.click(at)
		live.step("zoomed")
		io.click(at)
		io.click(at)
		live.step("fitted")
	end
	drivers["color-plane-drag"] = function(_: LiveTest, _value: unknown, io: Pointer)
		local points = session.points()
		io.heldDrag(point(points, "down"), point(points, "to"))
		live.step("hold")
		io.up(point(points, "to"))
		live.step("release")
		io.click(point(points, "corner"))
		live.step("corner")
	end
	drivers["underline-hover"] = function(_: LiveTest, _value: unknown, io: Pointer)
		local points = session.points()
		io.move(point(points, "hover"))
		live.step("hover")
		io.move(point(points, "away"))
		live.step("away")
	end
	drivers["skinned-part-press-state"] = function(_: LiveTest, _value: unknown, io: Pointer)
		local points = session.points()
		io.down(point(points, "toggle"))
		live.step("pressToggle")
		io.up(point(points, "toggle"))
		live.step("releaseToggle")
		io.down(point(points, "stepper"))
		live.step("pressStepper")
		io.up(point(points, "stepper"))
		live.step("releaseStepper")
	end
	drivers["return-and-space-activate-once"] = function(t: LiveTest)
		press(t, { "Return" })
		live.step("afterReturn")
		press(t, { "Space" })
		live.step("afterSpace")
		press(t, { "Return", "Space" })
		live.step("afterDisabled")
	end
	drivers["skinned-part-hover-state"] = function(
		_: LiveTest,
		value: { read parts: { read [string]: unknown } },
		io: Pointer
	)
		io.move(centre(value.parts.Indicator))
		live.step("hoverIndicator")
		io.move(centre(value.parts.Stepper))
		live.step("hoverStepper")
		io.move(centre(value.parts.Thumb))
		live.step("hoverThumb")
	end
	drivers["shift-return-opens-row-menu"] = function(t: LiveTest, value: unknown, io: Pointer)
		io.shiftReturn()
		live.step("afterShiftReturn")
		io.click(Vector2.new(800, 600))
		press(t, { "Return" })
		live.step("afterReturn")
	end
	drivers["touch-drag-scrolls-reorderable-list"] = function(t: LiveTest, value: { read list: Instance }, io: Pointer)
		local cell = t.find(value.list, "Cell3")
		local from = centre(cell)
		local distance = math.min(160, from.Y - gui(value.list).AbsolutePosition.Y - 8)
		t.note("native scroll drag", { from = from, to = from - Vector2.new(0, distance) })
		io.drag(from, from - Vector2.new(0, distance))
		live.step("afterDrag")
	end
	drivers["mail-swipe-and-tap"] = function(t: LiveTest, value: { read stage: GuiObject }, io: Pointer)
		local row = gui(t.find(value.stage, "Row_m1"))
		local from = row.AbsolutePosition + Vector2.new(row.AbsoluteSize.X * 0.8, row.AbsoluteSize.Y / 2)
		io.drag(from, from - Vector2.new(row.AbsoluteSize.X * 0.4, 0), 20)
		live.step("afterSwipe")
		local fifth = gui(t.find(value.stage, "Row_m5"))
		local parent = fifth.Parent
		while parent do
			if parent:IsA("ScrollingFrame") then
				local below = fifth.AbsolutePosition.Y
					+ fifth.AbsoluteSize.Y
					- parent.AbsolutePosition.Y
					- parent.AbsoluteWindowSize.Y
				if below > 0 then
					parent.CanvasPosition += Vector2.new(0, below)
				end
			end
			parent = parent.Parent
		end
		settle(12)
		io.click(centre(fifth))
		live.step("afterTap")
	end
	drivers["list-keyboard-and-dpad"] = function(t: LiveTest)
		press(t, { "DPadDown" })
		live.step("afterDown")
		press(t, { "DPadDown" })
		live.step("afterDpad")
		press(t, { "DPadDown", "DPadDown", "DPadDown", "DPadDown", "DPadDown", "DPadDown" })
		live.step("afterPast")
	end
	drivers["scroll-into-view-by-gamepad"] = function(t: LiveTest)
		press(t, { "DPadDown", "DPadDown", "DPadDown", "DPadDown", "DPadDown", "DPadDown" })
		live.step("afterDpad")
	end
	drivers["sidebar-dpad-to-collections"] = function(t: LiveTest, value: { read across: boolean })
		press(t, { if value.across then "DPadRight" else "DPadDown" })
		live.step(if value.across then "afterRight" else "afterDown")
	end
	drivers["power-off-traversal"] = function(t: LiveTest, value: { read connection: RBXScriptConnection })
		press(t, { "DPadDown", "DPadDown", "DPadDown", "DPadDown", "DPadDown", "DPadDown" })
		live.step("afterDpad")
		if not keyboardInput then
			t.note(
				"unsupported keyboard phase",
				"Controller Emulator consumes Tab; power-off-traversal-tab requires native keyboard input"
			)
			value.connection:Disconnect()
			GuiService.SelectedObject = nil
			return
		end
		press(t, { "Tab", "Tab", "Tab", "Tab", "Tab", "Tab" })
		live.step("afterTab")
	end
	drivers["sheet-traps-and-orders-selection"] = function(t: LiveTest)
		t.note("up input", "StickUp delivers native Gamepad1 Thumbstick1; VirtualInput rejects the emulator DPadUp key")
		press(t, { "DPadDown", "DPadDown", "DPadDown", "DPadDown", "DPadDown", "DPadDown" })
		live.step("afterDown")
		press(t, { "DPadLeft", "DPadRight", "StickUp", "DPadDown", "DPadLeft", "DPadRight", "StickUp", "DPadDown" })
		live.step("afterAll")
		press(t, { "ButtonB" })
		live.step("afterBack")
	end
	drivers["alert-selection-stays-inside"] = function(t: LiveTest)
		t.note("up input", "StickUp delivers native Gamepad1 Thumbstick1; VirtualInput rejects the emulator DPadUp key")
		press(t, { "DPadDown", "DPadDown", "DPadDown", "DPadDown" })
		live.step("afterDown")
		press(t, { "StickUp", "StickUp", "StickUp", "StickUp" })
		live.step("afterUp")
		press(t, { "ButtonA" })
		live.step("afterActivate")
	end
	drivers["confirm-dialog-left-right"] = function(t: LiveTest, value: { read stage: GuiObject })
		GuiService.SelectedObject = gui(value.stage:FindFirstChild("Delete", true))
		settle(2)
		press(t, { "ButtonA" })
		live.step("afterOpen")
		press(t, { "DPadRight" })
		live.step("afterRight")
		press(t, { "DPadLeft" })
		live.step("afterLeft")
		press(t, { "ButtonB" })
		live.step("afterBack")
	end
	drivers["vote-pad-reaches-and-proposes"] = function(t: LiveTest)
		press(t, { "DPadRight" })
		live.step("afterRight")
		press(t, { "ButtonA" })
		live.step("afterReturn")
	end
	drivers["radial-list-scrolls-selection-into-view"] = function(t: LiveTest)
		for _ = 1, 12 do
			press(t, { "DPadDown" })
		end
		live.step("afterDown")
	end
	drivers["category-strip-dpad-keeps-page"] = function(t: LiveTest)
		press(t, { "DPadRight" })
		live.step("afterBasicsRight")
		press(t, { "DPadRight" })
		live.step("afterInputsRight")
	end
	drivers["grabber-activation-cycles-detents"] = function(t: LiveTest)
		press(t, { "ButtonA" })
		live.step("afterFirst")
		press(t, { "DPadLeft" })
		live.step("afterLower")
		press(t, { "DPadLeft" })
		live.step("afterShortest")
		for _, step in { "afterGrow", "afterLargest", "afterClose" } do
			press(t, { "ButtonA" })
			live.step(step)
		end
	end
	return drivers
end
