--!strict
local Players = game:GetService("Players")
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
	local drivers: DriverKit.Drivers = {}
	drivers["tray-keys-and-hover"] = function(t: LiveTest, value: { read tray: Instance }, io: Pointer)
		press(t, { "Right" })
		live.step("afterRight")
		press(t, { "Return" })
		live.step("afterReturn")
		io.move(centre(assert(value.tray:FindFirstChild("flag"))))
		live.step("afterHover")
	end
	drivers["header-sort-keys"] = function(t: LiveTest)
		for _, action in
			{
				{ "Return", "afterReturn" },
				{ "Return", "afterReturnAgain" },
				{ "Right", "afterRight" },
				{ "Return", "afterReturnLaps" },
				{ "Down", "afterDown" },
				{ "Up", "afterUp" },
			}
		do
			press(t, { action[1] })
			live.step(action[2])
		end
	end
	drivers["left-reaches-this-rows-minus"] = function(t: LiveTest)
		press(t, { "Left" })
		live.step("afterLeft")
		press(t, { "Return" })
		live.step("afterReturn")
	end
	drivers["collapsed-column-leaves-the-ring"] = function(t: LiveTest)
		press(t, { "Tab", "Tab", "Tab", "Tab", "Tab", "Tab", "Tab", "Tab" })
		live.step("afterWalk")
		press(t, { "Return" })
		live.step("afterReturn")
	end
	drivers["return-toggles-multi-selection"] = function(t: LiveTest)
		for _, action in
			{
				{ "Return", "afterReturn" },
				{ "Down", "afterDown" },
				{ "Return", "afterReturnTwo" },
				{ "Return", "afterReturnThree" },
			}
		do
			press(t, { action[1] })
			live.step(action[2])
		end
	end
	drivers["horizontal-list-keys"] = function(t: LiveTest)
		press(t, { "Right" })
		live.step("afterRight")
		press(t, { "Return" })
		live.step("afterReturn")
	end
	drivers["drag-across-rows-after-page-scroll"] = function(
		_: LiveTest,
		value: { read height: number, read start: { number } },
		io: Pointer
	)
		local start = Vector2.new(value.start[1], value.start[2]) - GuiService:GetGuiInset()
		io.down(start)
		io.move(start + Vector2.new(0, math.floor(value.height)))
		local finish = start + Vector2.new(0, math.floor(value.height * 2.2))
		io.move(finish)
		io.up(finish)
		live.step("afterDrag")
	end
	drivers["segment-fill-follows-track"] = function(_: LiveTest)
		live.step("capture")
	end
	drivers["navigation-back-pointer"] = function(_: LiveTest, value: { read back: unknown }, io: Pointer)
		io.move(centre(value.back))
		live.step("hovered")
		io.click(centre(value.back))
		live.step("clicked")
	end
	drivers["path-clipped-in-scroll"] = function(_: LiveTest)
		live.step("scrolled")
	end
	drivers["files-linked-input"] = function(
		t: LiveTest,
		value: { read layer: Instance, read root: GuiObject },
		io: Pointer
	)
		local api = assert(workspace:WaitForChild("FacetShowcaseAPI"))
		live.invoke(api, "device", "desktop")
		settle(20)
		local detail = value.root:FindFirstChild("Detail")
		if detail == nil or not detail:IsA("GuiObject") or not detail.Visible then
			local menu = gui(t.find(value.layer, "ViewOptions"))
			io.click(centre(menu:FindFirstChild("Trigger", true) or menu))
			settle(8)
			local panel = gui(t.find(Players.LocalPlayer.PlayerGui, "MenuPanel"))
			local linked = gui(t.find(panel, "linked"))
			io.click(centre(linked))
			settle(20)
		end
		live.step("wide")
		local dividerPoint = centre(gui(value.root:FindFirstChild("Resize")))
		io.drag(dividerPoint, dividerPoint + Vector2.new(32, 0))
		live.step("resized")
		local function firstStop(root: Instance): GuiObject
			for _, node in root:GetDescendants() do
				if node:IsA("GuiObject") and node.Selectable and t.visible(node) then
					return node
				end
			end
			error("split pane has no selection stop")
		end
		GuiService.SelectedObject = firstStop(gui(value.root:FindFirstChild("Sidebar")))
		settle(4)
		GuiService.SelectedObject = firstStop(gui(value.root:FindFirstChild("Detail")))
		settle(4)
		t.note(
			"pane crossing",
			"Native SelectedObject changes from sidebar to detail; resize and Back use native input."
		)
		live.step("divider")
		live.invoke(api, "device", "phone")
		settle(20)
		if not gui(value.root:FindFirstChild("Detail")).Visible then
			io.click(centre(assert(assert(value.root:FindFirstChild("NavigationBar")):FindFirstChild("ShowDetail"))))
			settle(12)
		end
		live.step("compact")
		local back = gui(t.find(assert(value.root:FindFirstChild("NavigationBar")), "Back"))
		io.click(centre(back))
		settle(12)
		live.step("back")
		live.invoke(api, "device", "automatic")
	end
	drivers["files-nested-touch-handoff"] = function(t: LiveTest, value: { read inner: GuiObject }, io: Pointer)
		live.invoke(assert(workspace:WaitForChild("FacetShowcaseAPI")), "device", "phone")
		settle(30)
		local function swipe(direction: number)
			local clip: { x: number, y: number, w: number, h: number }? = t.clipped(value.inner)
			local window = assert(clip, "file list has no visible touch area")
			local start = Vector2.new(window.x + window.w / 2, window.y + window.h / 2)
			local finish = start + Vector2.new(0, direction * math.min(120, window.h / 3))
			io.heldDrag(start, finish)
			io.up(finish)
		end
		live.step("top")
		swipe(1)
		live.step("upstream")
		live.step("bottom")
		swipe(-1)
		live.step("downstream")
	end
	drivers["chrome-strips-dpad"] = function(t: LiveTest)
		for _, action in
			{
				{ "Up", "afterUp" },
				{ "Right", "afterRight" },
				{ "Left", "afterLeft" },
				{ "Down", "afterDown" },
				{ "Down", "afterDown2" },
				{ "Down", "afterDown3" },
				{ "Right", "afterRight2" },
			}
		do
			press(t, { action[1] })
			live.step(action[2])
		end
	end
	drivers["form-controls-reach-by-arrows"] = function(t: LiveTest)
		for _ = 1, 30 do
			press(t, { "Down" })
		end
		live.step("afterDowns")
	end
	drivers["slider-between-controls-by-arrows"] = function(t: LiveTest)
		press(t, { "Down" })
		live.step("afterDown")
		press(t, { "Up" })
		live.step("afterUp")
		press(t, { "Down" })
		live.step("afterVolumeDown")
	end
	for _, width in { 390, 1920 } do
		drivers["hud-dpad-reaches-actions-" .. width] = function(t: LiveTest, value: { read vertical: boolean })
			press(t, { if value.vertical then "Up" else "Left" })
			live.step("afterWalk")
			press(t, { "Return" })
			live.step("afterOpen")
			press(t, { "Return" })
			live.step("afterPick")
		end
	end
	drivers["recipe-rail-tab-scrolls-tail"] = function(t: LiveTest)
		press(t, { "Right" })
		live.step("afterRight")
		for _ = 1, 40 do
			press(t, { "Down" })
			local selected = GuiService.SelectedObject
			if selected and selected.Name == "tires" and selected.Parent and selected.Parent.Name == "WrapChecks" then
				press(t, { "Right" })
				live.step("afterWrapRight")
				press(t, { "Left" })
			end
		end
		live.step("afterWalk")
		for _ = 1, 40 do
			press(t, { "Down" })
		end
		live.step("afterAccordion")
	end
	drivers["showcase-rail-tail-inside-clips"] = function(t: LiveTest)
		for _, action in
			{
				{ "Return", "afterReturnActions" },
				{ "Return", "afterReturnRecipes" },
				{ "Right", "afterRight" },
				{ "Return", "afterReturnChip" },
			}
		do
			press(t, { action[1] })
			live.step(action[2])
		end
	end
	drivers["inner-tabs-widen-to-engine-words"] = function(t: LiveTest)
		press(t, { "Return" })
		live.step("afterReturn")
	end
	drivers["dense-menu-and-picker-rows"] = function(_: LiveTest, value: { read [string]: unknown }, io: Pointer)
		live.step("pointer")
		io.click(centre(assert((value.panel :: Instance):FindFirstChild("b", true))))
		live.step("clicked")
		live.step("touch")
		live.step("gamepad")
		live.step("desktop")
		io.click(point(value, "trigger") - GuiService:GetGuiInset())
		live.step("picker")
		live.step("pickertouch")
	end
	drivers["sheet-adaptive"] = function(_: LiveTest)
		live.step("phone")
		live.step("narrow")
	end
	drivers["selection-mark-hover"] = function(_: LiveTest, value: { read chip: unknown }, io: Pointer)
		io.move(centre(value.chip))
		live.step("hovered")
	end
	drivers["underline-live"] = function(_: LiveTest, value: { read more: unknown }, io: Pointer)
		live.step("rest")
		io.move(centre(value.more))
		live.step("hovered")
		io.move(Vector2.new(20, 500))
		live.step("left")
		live.step("selected")
	end
	drivers["inverse-paint"] = function(_: LiveTest, value: { read buttons: { read [string]: unknown } }, io: Pointer)
		local dark, light = centre(value.buttons.Dark), centre(value.buttons.Light)
		io.move(dark)
		live.step("darkhover")
		io.down(dark)
		live.step("darkpress")
		io.up(dark)
		io.move(light)
		live.step("lighthover")
		io.down(light)
		live.step("lightpress")
		io.up(light)
	end
	drivers["xsmall-rung"] = function(_: LiveTest, value: { read [string]: unknown }, io: Pointer)
		io.click(point(value, "Tiny") - GuiService:GetGuiInset())
		live.step("button")
		io.click(point(value, "TinyChip") - GuiService:GetGuiInset())
		live.step("chip")
	end
	drivers["pagination-neighbours-arrive-and-land"] = function(t: LiveTest)
		press(t, { "Down" })
		live.step("afterDown")
	end
	drivers["card-hover-reveals-inside-the-envelope"] = function(_: LiveTest, _value: unknown, io: Pointer)
		io.move(point(session.notes(), "hover point"))
		live.step("afterHover")
	end
	drivers["card-keys-enter-and-stay-inside"] = function(t: LiveTest)
		for _, action in
			{
				{ "ButtonA", "afterReturn" },
				{ "DPadRight", "afterRight" },
				{ "DPadRight", "afterRightAgain" },
				{ "DPadDown", "afterDown" },
				{ "ButtonB", "afterBack" },
			}
		do
			press(t, { action[1] })
			live.step(action[2])
		end
		press(t, { "ButtonA", "DPadRight", "ButtonY" })
		live.step("afterMenuY")
		press(t, { "ButtonB" })
		live.step("afterMenuBack")
	end
	drivers["menu-lands-on-selected-and-walks-bounded"] = function(t: LiveTest)
		for _ = 1, 11 do
			press(t, { "Down" })
		end
		live.step("afterDown")
	end
	drivers["choices-vote-row-inside-the-page"] = function(t: LiveTest)
		press(t, { "Return" })
		live.step("afterReturn")
	end
	drivers["badge-seal-sits-on-the-corner"] = function(_: LiveTest, _value: unknown, io: Pointer)
		local notes = session.notes()
		io.click(point(notes, "Inbox seal point"))
		live.step("afterInbox")
		io.click(point(notes, "Alerts seal point"))
		live.step("afterAlerts")
	end
	local clickCases: { [string]: { string } } = {
		["fields-control-size"] = { "click", "afterClick" },
		["pickers-avatar-row-press"] = { "avatar", "afterClick" },
		["plain-checkbox-row-tap"] = { "click", "click" },
	}
	for id, action in clickCases do
		drivers[id] = function(_: LiveTest, _value: unknown, io: Pointer)
			io.click(point(session.notes(), action[1]))
			live.step(action[2])
		end
	end
	drivers["fields-visible-lines"] = function(_: LiveTest, _value: unknown, io: Pointer)
		io.text("x")
		live.step("afterType")
	end
	drivers["fields-select-on-focus"] = function(_: LiveTest, _value: unknown, io: Pointer)
		for _, action in { { "clickAll", "afterAll" }, { "clickEnd", "afterEnd" }, { "clickNone", "afterNone" } } do
			io.click(point(session.notes(), action[1]))
			live.step(action[2])
		end
	end
	drivers["number-step-buttons"] = function(t: LiveTest)
		press(t, { "Right" })
		live.step("afterRight")
		press(t, { "Right" })
		live.step("afterRightAgain")
	end
	drivers["slider-landing-live"] = function(t: LiveTest)
		press(t, { "Up" })
		live.step("afterUp")
		press(t, { "Up" })
		live.step("afterSecondUp")
	end
	drivers["slider-rotation-live"] = function(_: LiveTest, _value: unknown, io: Pointer)
		for _, action in
			{
				{ "click0", "afterTurn0" },
				{ "click135", "afterTurn135" },
				{ "click270", "afterTurn270Scrolled" },
			}
		do
			io.click(point(session.notes(), action[1]))
			live.step(action[2])
		end
	end
	drivers["slider-thumb-auto-live"] = function(_: LiveTest, _value: unknown, io: Pointer)
		io.move(point(session.notes(), "hover"))
		live.step("afterHover")
		io.move(point(session.notes(), "away"))
		live.step("afterLeave")
	end
	drivers["dtp-icon-toggle"] = function(_: LiveTest, _value: unknown, io: Pointer)
		for _, step in { "afterOpen", "afterClose", "afterReopen" } do
			io.click(point(session.notes(), "icon"))
			live.step(step)
		end
	end
	drivers["dtp-native-navigation"] = function(t: LiveTest)
		for _, action in
			{
				{ "Up", "afterUpWalk" },
				{ "Down", "afterDownWalk" },
				{ "Down", "afterDraftDown" },
				{ "Down", "afterInlineDown" },
			}
		do
			press(t, { action[1], action[1], action[1] })
			live.step(action[2])
		end
	end
	return drivers
end
