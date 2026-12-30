--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local layerOf = Kit.layerOf
local overlap = Kit.overlap
local Callouts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_overlays_callouts)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").StringMenuItem)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local whole = Callouts.whole
local numberOf = Callouts.numberOf
local device = Callouts.device
local longDialog = Callouts.longDialog
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

add("snackbar-composition-widths", {}, function(t)
	local long =
		"Offline: your lap times will upload when you reconnect to the race servers. Keep driving; nothing is lost."
	for _, entry in
		{
			{ name = "desktop", device = "xbox", width = 1280, height = 720 },
			{ name = "phone", device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait },
		}
	do
		local where = entry.name
		t.note(where .. " viewport", device(t, entry))
		local cells: { [string]: BooleanCell } = {}
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local function cell(name: string): BooleanCell
				local value = Compose.cell(false)
				cells[name] = value
				return value
			end
			local undo: typeof(require("@repo/tools/typecheck/aliases").ToastSpec.action) =
				{ label = "Undo", onActivate = function(): () end }
			local close = cell("WithClose")
			local function answer(name: string): (boolean, string?) -> ()
				return function(nextValue: boolean, _reason: string?)
					cells[name]:set(nextValue)
				end
			end
			return Host.Frame "Board" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				UI.Toast "Plain" {
					isPresented = cell("Plain"),
					message = "Saved to your garage.",
					width = "hug" :: "hug",
					duration = 60,
					onPresentedChange = answer("Plain"),
				},
				UI.Toast "WithAction" {
					isPresented = cell("WithAction"),
					message = "Kart sold.",
					action = undo,
					closeButton = false,
				},
				UI.Toast "WithClose" {
					isPresented = close,
					message = "Friend request sent.",
					action = undo,
					onPresentedChange = function(nextValue: boolean)
						close:set(nextValue)
					end,
				},
				UI.Toast "LongPlain" {
					isPresented = cell("LongPlain"),
					message = long,
					width = "hug" :: "hug",
					duration = 60,
					onPresentedChange = answer("LongPlain"),
				},
				UI.Toast "LongAction" {
					isPresented = cell("LongAction"),
					message = long,
					action = undo,
					closeButton = false,
				},
			}
		end, { frames = 12 })
		local gui = layerOf(stage)
		local layer = t.rect(assert(gui))
		local widths: { [string]: number } = {}
		local function show(name: string)
			cells[name]:set(true)
			t.settle(14)
			local row = visibleNamed(t, assert(gui), if string.find(name, "Plain") then "ToastRow" else "Snack")
			t.check(`{where} {name} shows`, row ~= nil)
			if row then
				t.stable(row)
				widths[name] = row.AbsoluteSize.X
				t.inside(`{where} {name} inside the window`, row, layer, 1)
			end
			return row
		end
		local function hide(name: string)
			cells[name]:set(false)
			t.settle(10)
		end
		local row = show("Plain")
		if row then
			local message = t.maybe(t.find(row, "Message"), "TextLabel")
			local padding = row:FindFirstChildWhichIsA("UIPadding")
			local pads = if padding then padding.PaddingLeft.Offset + padding.PaddingRight.Offset else 16
			if message then
				t.near(
					`{where} a message-only row hugs its text`,
					row.AbsoluteSize.X,
					math.ceil(message.TextBounds.X) + pads,
					3
				)
				t.check(
					`{where} the plain message stays on one line`,
					message.TextBounds.Y < numberOf(message, "TextSize") * 1.6,
					message.TextBounds
				)
			end
		end
		hide("Plain")
		row = show("WithAction")
		if row then
			local message, action =
				t.maybe(t.find(row, "Message"), "GuiObject"), t.maybe(t.find(row, "Action"), "GuiObject")
			if message and action then
				local m, a = t.rect(message), t.rect(action)
				t.check(
					`{where} a short action sits beside the text`,
					a.x >= m.r - 0.5 and a.y < m.b and a.b > m.y,
					{ m, a }
				)
			end
		end
		hide("WithAction")
		show("WithClose")
		hide("WithClose")
		row = show("LongPlain")
		if row then
			local message = t.maybe(t.find(row, "Message"), "TextLabel")
			local capNode = t.maybe(row:FindFirstChild("WidthCap"), "UISizeConstraint")
			local first = { row.AbsoluteSize, message and message.TextBounds, capNode and capNode.MaxSize.X }
			t.settle(60)
			t.note(where .. " long plain row at rest and 60 frames later", {
				first,
				{ row.AbsoluteSize, message and message.TextBounds, capNode and capNode.MaxSize.X },
			})
			t.check(
				`{where} long plain copy wraps`,
				message ~= nil and message.TextBounds.Y > numberOf(message, "TextSize") * 1.6,
				message and message.TextBounds
			)
		end
		hide("LongPlain")
		row = show("LongAction")
		if row then
			local message, action =
				t.maybe(t.find(row, "Message"), "TextLabel"), t.maybe(t.find(row, "Action"), "TextButton")
			t.check(
				`{where} long copy wraps`,
				message ~= nil and message.TextBounds.Y > numberOf(message, "TextSize") * 1.6,
				message and message.TextBounds
			)
			if message and action then
				t.check(
					`{where} the action moves below the long copy`,
					action.AbsolutePosition.Y >= t.rect(message).b - 0.5,
					{ t.rect(message), t.rect(action) }
				)
				t.inside(`{where} the action inside the row`, action, row, 1)
			end
		end
		hide("LongAction")
		t.note(where .. " widths", widths)
		local cap = layer.w - 32
		local withAction: number?, withClose: number? = widths.WithAction, widths.WithClose
		if withAction and withClose then
			t.near(`{where} action and close rows share the constrained width`, withAction, withClose, 1)
			t.check(
				`{where} the constrained width stays inside the strip`,
				withAction <= cap + 0.5,
				{ withAction, cap }
			)
		end
		if widths.Plain and widths.WithAction then
			t.check(
				`{where} the message-only row is narrower than the constrained row`,
				widths.Plain < widths.WithAction - 1,
				widths
			)
		end
		if widths.LongPlain and widths.WithAction then
			t.near(`{where} a long plain row hugs up to its cap`, widths.LongPlain, math.min(560, cap), 1)
		end
		t.cleanup()
	end
end)

local function mousePath(node: Instance): string
	local full = node:GetFullName()
	local player = game:GetService("Players").LocalPlayer
	local prefix = "Players." .. player.Name .. "."
	if string.sub(full, 1, #prefix) == prefix then
		return "LocalPlayer." .. string.sub(full, #prefix + 1)
	end
	return full
end

local function lowestAction(root: Instance, names: { string })
	local last
	for _, name in names do
		local action = root:FindFirstChild(name, true) :: GuiObject?
		if action and (last == nil or action.AbsolutePosition.Y >= last.AbsolutePosition.Y) then
			last = action
		end
	end
	return last
end

interactive(
	"menu-real-pad-opens-and-closes",
	{},
	"with the Options trigger selected: ButtonA, step opened; ButtonB, step closed; ButtonA, step opened; ButtonB, step closed",
	function(t)
		local value = {}
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			value.presented = Compose.cell(false)
			local items: { MenuItem } = {}
			for index = 1, 3 do
				local item: MenuCommand = { id = `row{index}`, label = `Row {index}`, onSelect = function(): () end }
				table.insert(items, item)
			end
			return Host.Frame "Board" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Host.Frame "Spot" {
					Position = UDim2.fromOffset(200, 160),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					UI.Menu "M" { label = "Options", isPresented = value.presented, items = items },
				},
			}
		end, { frames = 20 })
		value.gui = layerOf(stage)
		value.trigger = t.find(stage, "Trigger")
		t.check("the menu trigger mounts", value.trigger ~= nil)
		GuiService.SelectedObject = t.as(value.trigger, "TextButton")
		t.settle(6)
		t.check("the trigger holds the selection", GuiService.SelectedObject == value.trigger, selectedName())
		return value
	end,
	{
		opened = function(t, value)
			t.settle(10)
			local panel = visibleNamed(t, value.gui, "MenuPanel")
			t.check("ButtonA opened the menu", value.presented:peek() == true and panel ~= nil)
			local selected = GuiService.SelectedObject
			t.check(
				"the selection moved into the menu panel",
				panel ~= nil and selected ~= nil and selected:IsDescendantOf(panel),
				selectedName()
			)
		end,
		closed = function(t, value)
			t.settle(10)
			t.check("ButtonB closed the menu", value.presented:peek() == false, value.presented:peek())
			t.check("no menu panel is drawn", visibleNamed(t, value.gui, "MenuPanel") == nil)
			t.check("the selection is back on the trigger", GuiService.SelectedObject == value.trigger, selectedName())
		end,
	}
)

interactive(
	"popover-real-pad-and-trigger-click",
	{},
	"with Open selected: ButtonA, step opened; ButtonB, step cancelled; step reopen; click the trigger path it notes with the mouse; step clicked",
	function(t)
		local value = { dismissed = {}, changes = {} }
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			value.open = Compose.cell(false)
			return Host.Frame "Board" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Host.Frame "Spot" {
					Position = UDim2.fromOffset(200, 160),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					UI.Popover "Tip" {
						isPresented = value.open,
						onPresentedChange = function(nextValue: boolean)
							table.insert(value.changes, nextValue)
							value.open:set(nextValue)
						end,
						onDismiss = function(reason: "anchorLost" | "cancel" | "outside" | "trigger")
							table.insert(value.dismissed, reason)
						end,
						trigger = UI.Button "Open" { label = "Open" },
						content = function(): Instance
							return Host.Frame "Card" {
								BackgroundTransparency = 1,
								Size = UDim2.fromOffset(0, 0),
								AutomaticSize = Enum.AutomaticSize.XY,
								Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
								UI.Text { Name = "Line", text = "Popover body", LayoutOrder = 1 },
								UI.Button "Inner" { label = "Inner", LayoutOrder = 2 },
							}
						end,
					},
				},
			}
		end, { frames = 20 })
		value.gui = layerOf(stage)
		value.trigger = t.find(stage, "Open")
		t.check("the popover trigger mounts", value.trigger ~= nil)
		GuiService.SelectedObject = t.as(value.trigger, "TextButton")
		t.settle(6)
		t.check("the trigger holds the selection", GuiService.SelectedObject == value.trigger, selectedName())
		return value
	end,
	{
		opened = function(t, value)
			t.settle(10)
			local modal = value.gui:FindFirstChild("TipModal", true)
			local panel = modal and visibleNamed(t, modal, "Panel")
			t.check("ButtonA on the selected trigger opened the popover", value.open:peek() == true and panel ~= nil)
			local selected = GuiService.SelectedObject
			t.check(
				"the selection moved into the popover",
				panel ~= nil and selected ~= nil and selected:IsDescendantOf(panel),
				selectedName()
			)
		end,
		cancelled = function(t, value)
			t.settle(10)
			t.check("ButtonB proposed the close and it closed", value.open:peek() == false, value.changes)
			t.check("the close reports cancel once", table.concat(value.dismissed, ",") == "cancel", value.dismissed)
			t.check("the selection is back on the trigger", GuiService.SelectedObject == value.trigger, selectedName())
		end,
		reopen = function(t, value)
			value.open:set(true)
			t.settle(20)
			local modal = value.gui:FindFirstChild("TipModal", true)
			local panel = modal and visibleNamed(t, modal, "Panel")
			t.check("the popover is open again", panel ~= nil)
			t.check(
				"the open panel does not cover its trigger",
				panel ~= nil and not overlap(t.rect(panel), t.rect(value.trigger)),
				panel and { t.rect(panel), t.rect(value.trigger) }
			)
			t.note("trigger mouse path", mousePath(value.trigger))
		end,
		clicked = function(t, value)
			t.settle(10)
			t.check("a mouse press on the trigger of the open popover closed it", value.open:peek() == false)
			t.check(
				"that press landed outside the modal: reasons cancel then outside, once each",
				table.concat(value.dismissed, ",") == "cancel,outside",
				value.dismissed
			)
			t.check("it did not reopen", visibleNamed(t, value.gui, "TipModal") == nil)
		end,
	}
)

interactive(
	"dialog-short-room-pad-walk",
	{},
	"press DPadDown until the last action is selected, then step walked",
	function(t)
		local short = device(t, { device = "xbox", width = 320, height = 220 })
		t.note("short viewport", short)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return longDialog(UI, Host, Compose)
		end, { frames = 30 })
		local gui = assert(layerOf(stage))
		local modal = visibleNamed(t, gui, "DialogModal")
		local panel = t.maybe(modal and t.find(modal, "Panel"), "Frame")
		local room = t.maybe(panel and t.find(panel, "Room"), "ScrollingFrame")
		t.check("the short dialog shows with a scrolling room", room ~= nil and room.ScrollingEnabled)
		t.note("first selection", selectedName())
		return { gui = gui, panel = panel, room = room }
	end,
	{
		walked = function(t: LiveTest, value: { gui: LayerCollector, panel: GuiObject?, room: ScrollingFrame? })
			local room = assert(value.room)
			t.settle(10)
			local last = lowestAction(assert(value.panel), { "Stay", "Leave" })
			t.note("short dialog scroll", {
				room = t.rect(room),
				window = room.AbsoluteWindowSize,
				canvas = room.AbsoluteCanvasSize,
				position = room.CanvasPosition,
				enabled = room.ScrollingEnabled,
				selected = selectedName(),
			})
			t.check("the pad reached the last action", GuiService.SelectedObject == last, selectedName())
			t.check("the room scrolled", room.CanvasPosition.Y > 0, room.CanvasPosition)
			t.check(
				"the last action is in view inside the room",
				last ~= nil and whole(t, last),
				last and { t.rect(last), t.clipped(last), t.rect(room) }
			)
			if last then
				local clearance = t.rect(room).b - t.rect(last).b
				t.check("the last action has room below its focus paint", clearance >= 10, clearance)
			end
		end,
	}
)

return { cases = cases, lowestAction = lowestAction }
