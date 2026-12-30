--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Verify = require(game:GetService("ReplicatedStorage").FacetVerify.core)
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local layerOf = Kit.layerOf
local overlap = Kit.overlap
local Callouts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_overlays_callouts)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type Help = typeof(require("@repo/tools/typecheck/aliases").ButtonProps.help)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local shrink = Callouts.shrink
local whole = Callouts.whole
local device = Callouts.device
local copyFits = Callouts.copyFits
local longDialog = Callouts.longDialog
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

type BodyWalk = {
	visits: { { name: string, canvas: number, limit: number } },
	body: ScrollingFrame?,
	connection: RBXScriptConnection?,
}

interactive(
	"dialog-body-pad-scrolls-then-moves",
	{},
	"afterDown: press DPadDown once; afterDownMany: press DPadDown 15 more times",
	function(t: LiveTest): BodyWalk
		local value: BodyWalk = { visits = {} }
		device(t, { device = "xbox" })
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return longDialog(UI, Host, Compose)
		end, { frames = 30 })
		local gui = layerOf(stage)
		local modal = visibleNamed(t, assert(gui), "DialogModal")
		local body = t.maybe(modal and t.find(modal, "Body"), "ScrollingFrame")
		value.body = body
		t.check("the dialog body shows", body ~= nil)
		if not body then
			return value
		end
		t.stable(body)
		t.check("the overflowing body is a selection stop", body.Selectable == true, body.Selectable)
		t.check(
			"the body overflows its window",
			body.AbsoluteCanvasSize.Y > body.AbsoluteWindowSize.Y + 1,
			{ body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
		)
		GuiService.SelectedObject = body
		t.settle(4)
		t.check("the selection lands on the body", GuiService.SelectedObject == body, selectedName())
		value.connection = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			table.insert(value.visits, {
				name = selectedName(),
				canvas = body.CanvasPosition.Y,
				limit = body.AbsoluteCanvasSize.Y - body.AbsoluteWindowSize.Y,
			})
		end)
		t.note("canvas limit", body.AbsoluteCanvasSize.Y - body.AbsoluteWindowSize.Y)
		return value
	end,
	{
		afterDown = function(t: LiveTest, value: BodyWalk)
			local body = value.body
			t.check("Down keeps the selection on the body", GuiService.SelectedObject == body, selectedName())
			t.check("Down scrolls the body", body and body.CanvasPosition.Y > 0.5, body and body.CanvasPosition)
		end,
		afterDownMany = function(t: LiveTest, value: BodyWalk)
			if value.connection then
				value.connection:Disconnect()
			end
			local body = value.body
			local selected = GuiService.SelectedObject
			t.note("selection visits", value.visits)
			t.check(
				"the selection moves on to an action",
				selected ~= nil and (selected.Name == "Stay" or selected.Name == "Leave"),
				selectedName()
			)
			local left = value.visits[1]
			t.check(
				"the body was scrolled to its end when the selection left it",
				left ~= nil and left.canvas >= left.limit - 1,
				left
			)
			t.check(
				"the body stays at its end",
				body and body.CanvasPosition.Y >= body.AbsoluteCanvasSize.Y - body.AbsoluteWindowSize.Y - 1,
				body and body.CanvasPosition
			)
			GuiService.SelectedObject = nil
		end,
	}
)

add("dialog-room-desktop-short-phone", {}, function(t)
	local viewport = device(t, { device = "xbox", width = 1280, height = 720 })
	t.note("desktop viewport", viewport)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return longDialog(UI, Host, Compose)
	end, { frames = 30 })
	local gui = layerOf(stage)
	local layer = t.rect(assert(gui))
	local modal = visibleNamed(t, assert(gui), "DialogModal")
	local panel = modal and t.find(modal, "Panel")
	t.check("desktop: the dialog shows", panel ~= nil)
	if panel then
		t.stable(t.as(panel, "GuiBase2d"))
		t.inside("desktop: the dialog inside the window", t.as(panel, "GuiBase2d"), layer, 1)
		local room, body =
			t.maybe(t.find(panel, "Room"), "ScrollingFrame"), t.maybe(t.find(panel, "Body"), "ScrollingFrame")
		t.check(
			"desktop: the room is pinned, not one scroller",
			room and room.ScrollingEnabled == false,
			room and room.ScrollingEnabled
		)
		t.check(
			"desktop: the body scrolls",
			body and body.ScrollingEnabled == true and body.AbsoluteCanvasSize.Y > body.AbsoluteWindowSize.Y + 1,
			body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
		)
		copyFits(t, "desktop:", body)
		for _, name in { "Header", "ActionLabel", "Actions" } do
			local node = t.maybe(t.find(panel, name), "GuiObject")
			t.check(`desktop: {name} shows in full`, node ~= nil and whole(t, node), node and t.rect(node))
			if node then
				t.inside(`desktop: {name} inside the window`, node, layer, 1)
			end
		end
		local title, leave = t.maybe(t.find(panel, "Title"), "GuiBase2d"), t.maybe(t.find(panel, "Leave"), "GuiBase2d")
		if body and title and leave then
			local before = { title.AbsolutePosition.Y, leave.AbsolutePosition.Y }
			body.CanvasPosition = Vector2.new(0, 200)
			t.settle(6)
			t.check("desktop: the body scrolled", body.CanvasPosition.Y >= 199, body.CanvasPosition)
			t.near("desktop: the title stays pinned while the body scrolls", title.AbsolutePosition.Y, before[1], 0.5)
			t.near(
				"desktop: the Leave action stays pinned while the body scrolls",
				leave.AbsolutePosition.Y,
				before[2],
				0.5
			)
			t.inside("desktop: Leave stays inside the panel", leave, t.as(panel, "GuiBase2d"), 1)
		else
			t.check("desktop: the title and Leave are found", false)
		end
	end
	t.cleanup()
	local short = device(t, { device = "xbox", width = 320, height = 256 })
	t.note("short viewport", short)
	t.note(
		"short window",
		"320x256 asked so the layer under the top inset and four ten-foot 24 px margins keeps a room taller than one action"
	)
	t.check("the short window applied", short ~= nil and short.Y <= 260, short)
	stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return longDialog(UI, Host, Compose)
	end, { frames = 30 })
	gui = layerOf(stage)
	layer = t.rect(assert(gui))
	t.note("short layer", { layer.w, layer.h })
	modal = visibleNamed(t, assert(gui), "DialogModal")
	panel = modal and t.find(modal, "Panel")
	t.check("short: the dialog shows", panel ~= nil)
	if panel then
		t.stable(t.as(panel, "GuiBase2d"))
		local room, body =
			t.maybe(t.find(panel, "Room"), "ScrollingFrame"), t.maybe(t.find(panel, "Body"), "ScrollingFrame")
		t.check(
			"short: every region moves into one scrolling room",
			room and room.ScrollingEnabled == true,
			room and room.ScrollingEnabled
		)
		t.check(
			"short: the body no longer scrolls on its own",
			body and body.ScrollingEnabled == false,
			body and body.ScrollingEnabled
		)
		t.inside("short: the dialog inside the window", t.as(panel, "GuiBase2d"), layer, 1)
		t.check(
			"short: the room is never a selection stop",
			room and room.Selectable == false,
			room and room.Selectable
		)
		if room then
			room.CanvasPosition = Vector2.new(0, math.max(0, room.AbsoluteCanvasSize.Y - room.AbsoluteWindowSize.Y))
			t.settle(6)
			local last
			for _, name in { "Stay", "Leave" } do
				local action = t.maybe(t.find(room, name), "GuiBase2d")
				if action and (last == nil or action.AbsolutePosition.Y > last.AbsolutePosition.Y) then
					last = action
				end
			end
			t.note("short room window", room.AbsoluteWindowSize)
			t.check(
				"short: the room is taller than its last action",
				last ~= nil and room.AbsoluteWindowSize.Y >= t.as(last, "GuiBase2d").AbsoluteSize.Y,
				last and { room.AbsoluteWindowSize.Y, t.as(last, "GuiBase2d").AbsoluteSize.Y }
			)
			t.check(
				"short: the last action is reachable at the end of the room",
				last ~= nil and whole(t, t.as(last, "GuiObject")),
				last and { last.Name, t.rect(t.as(last, "GuiBase2d")), t.clipped(t.as(last, "GuiObject")) }
			)
		end
	end
	t.cleanup()
	local phone = device(t, { device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait })
	t.note("phone viewport", phone)
	local built
	stage, built = t.openScenario("overlays")
	built.steps.openDialog()
	t.settle(30)
	gui = layerOf(stage)
	layer = t.rect(assert(gui))
	modal = visibleNamed(t, assert(gui), "DialogModal")
	panel = modal and t.find(modal, "Panel")
	t.check("phone: the dialog shows", panel ~= nil)
	if panel then
		t.stable(t.as(panel, "GuiBase2d"))
		t.inside("phone: the dialog inside the window", t.as(panel, "GuiBase2d"), layer, 1)
		local room, body = t.maybe(t.find(panel, "Room"), "ScrollingFrame"), t.maybe(t.find(panel, "Body"), "GuiBase2d")
		local content = body and body:FindFirstChild("Content")
		t.check(
			"phone: the room is not a scroller",
			room and room.ScrollingEnabled == false,
			room and room.ScrollingEnabled
		)
		if body and content then
			t.near(
				"phone: the body hugs its short copy",
				body.AbsoluteSize.Y,
				t.as(content, "GuiBase2d").AbsoluteSize.Y,
				1.5
			)
		end
		t.check(
			"phone: the dialog hugs its content",
			t.as(panel, "GuiBase2d").AbsoluteSize.Y < layer.h - 64,
			{ t.as(panel, "GuiBase2d").AbsoluteSize, layer.h }
		)
		local stay, leave = t.maybe(t.find(panel, "Stay"), "GuiBase2d"), t.maybe(t.find(panel, "Leave"), "GuiBase2d")
		t.check("phone: both actions show", stay ~= nil and leave ~= nil)
		if stay and leave then
			t.near("phone: two actions that fit share one row", stay.AbsolutePosition.Y, leave.AbsolutePosition.Y, 1)
			local void = t.rect(t.as(panel, "GuiBase2d")).b - math.max(t.rect(stay).b, t.rect(leave).b)
			t.check("phone: no reserved void under the actions, only the panel padding", void <= 17, void)
		end
	end
end)

add("help-plate-edges-and-shrinking-window", {}, function(t)
	local size = t.Facet.Compose.cell(Vector2.new(1280, 720))
	local buttons: { [string]: TextButton } = {}
	local function spot(
		UI: FacetControls,
		Host: RobloxHost,
		name: string,
		position: UDim2,
		anchor: Vector2,
		help: Help
	): Frame
		local button = UI.Button(name)({ label = name, help = help })
		buttons[name] = button
		return Host.Frame {
			Name = name .. "Spot",
			BackgroundTransparency = 1,
			AnchorPoint = anchor,
			Position = position,
			Size = UDim2.fromOffset(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			button,
		}
	end
	local function help(edge: "top" | "bottom" | "leading" | "trailing"?, align: "start" | "center" | "end"?): Help
		return {
			title = "Boost",
			body = "Fills the boost meter faster on clean exits.",
			shortcut = { { "Shift", "B" } },
			edge = edge,
			align = align,
		}
	end
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Board" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			spot(UI, Host, "Below", UDim2.fromOffset(200, 200), Vector2.zero, help("bottom")),
			spot(UI, Host, "Beside", UDim2.fromOffset(600, 200), Vector2.zero, help("trailing", "start")),
			spot(UI, Host, "Corner", UDim2.new(1, -4, 1, -4), Vector2.one, help("trailing")),
		}
	end, { size = size, frames = 20 })
	t.note("not checked", "hover with a mouse; the plate is armed through gamepad selection, the same armed path")
	local function plateFor(name: string)
		GuiService.SelectedObject = buttons[name]
		local started = os.clock()
		local plate = Verify.awaitValue(
			function()
				return visibleNamed(t, stage, "Help")
			end,
			2,
			1 / 60,
			{
				now = os.clock,
				sleep = function(seconds: number)
					task.wait(seconds)
				end,
			}
		)
		t.note(name .. " help appearance seconds", os.clock() - started)
		if plate then
			t.stable(plate)
		end
		return plate
	end
	local plate = plateFor("Below")
	t.check("Below: the help plate shows", plate ~= nil)
	if plate then
		local title, text, shortcut =
			t.maybe(t.find(plate, "HelpTitle"), "TextLabel"),
			t.maybe(t.find(plate, "HelpText"), "TextLabel"),
			t.maybe(t.find(plate, "HelpShortcut"), "TextLabel")
		t.check(
			"the plate shows the title",
			title and title.ContentText == "Boost" and t.fits(title),
			title and title.ContentText
		)
		t.check(
			"the plate shows the body",
			text and t.visible(text) and t.fits(text),
			text and { text.TextBounds, text.AbsoluteSize }
		)
		t.check(
			"the plate shows the shortcut",
			shortcut and shortcut.ContentText == "Shift+B" and t.fits(shortcut),
			shortcut and shortcut.ContentText
		)
		local anchor = t.rect(buttons.Below)
		t.check(
			"bottom: the plate sits below the trigger",
			t.rect(plate).y >= anchor.b + 4.5,
			{ t.rect(plate), anchor }
		)
		t.inside("bottom: the plate inside the window", plate, shrink(t.rect(stage), 8, 8, 8, 8), 1)
	end
	plate = plateFor("Beside")
	t.check("Beside: the help plate shows", plate ~= nil)
	if plate then
		local anchor = t.rect(buttons.Beside)
		local p = t.rect(plate)
		t.check("trailing: the plate sits after the trigger", p.x >= anchor.r + 4.5, { p, anchor })
		t.near("trailing start: the plate top meets the trigger top", p.y, anchor.y, 1)
		size:set(Vector2.new(720, 400))
		t.settle(10)
		t.stable(plate)
		local now = visibleNamed(t, stage, "Help")
		t.check("the plate stays live while the window shrinks", now ~= nil)
		if now then
			t.inside("a shrunken window keeps the plate inside its safe box", now, shrink(t.rect(stage), 8, 8, 8, 8), 1)
			t.check(
				"the plate does not cover its trigger",
				not overlap(t.rect(now), t.rect(buttons.Beside)),
				{ t.rect(now), t.rect(buttons.Beside) }
			)
		end
		size:set(Vector2.new(1280, 720))
		t.settle(10)
	end
	plate = plateFor("Corner")
	t.check("Corner: the help plate shows", plate ~= nil)
	if plate then
		t.inside("corner: the plate stays inside the window", plate, shrink(t.rect(stage), 8, 8, 8, 8), 1)
		size:set(Vector2.new(500, 300))
		t.settle(10)
		local now = visibleNamed(t, stage, "Help")
		if now then
			t.stable(now)
			t.inside("corner: the smaller window keeps the plate inside", now, shrink(t.rect(stage), 8, 8, 8, 8), 1)
		end
	end
	GuiService.SelectedObject = nil
end)

add("navbar-search-wraps-filter", {}, function(t)
	local size = t.Facet.Compose.cell(Vector2.new(1280, 720))
	local stage = t.openScenario("overlays", { size = size })
	local header = visibleNamed(t, stage, "Header")
	t.check("the search bar shows", header ~= nil)
	if not header then
		return
	end
	local primary, trailing =
		t.maybe(t.find(header, "Primary"), "GuiObject"), t.maybe(t.find(header, "Trailing"), "GuiObject")
	local filter = t.maybe(t.find(header, "Filter"), "TextButton")
	local input = header:FindFirstChildWhichIsA("TextBox", true)
	t.check("the bar parts are found", primary ~= nil and trailing ~= nil and filter ~= nil and input ~= nil)
	if not (primary and trailing and filter and input) then
		return
	end
	local function beside(): boolean
		local a, b = t.rect(primary), t.rect(trailing)
		return b.x >= a.r - 0.5 and b.y < a.b - 0.5
	end
	t.check("wide: Filter sits on the first row", beside(), { t.rect(primary), t.rect(trailing) })
	input.Text = "Coastal"
	input:CaptureFocus()
	t.settle(6)
	t.check("the search field takes focus", input:IsFocused())
	size:set(Vector2.new(390, 720))
	t.settle(10)
	t.stable(header)
	t.check(
		"narrow: Filter moves to a second row",
		trailing.AbsolutePosition.Y >= t.rect(primary).b - 0.5,
		{ t.rect(primary), t.rect(trailing) }
	)
	t.inside("narrow: Filter inside the window", filter, stage, 1)
	t.check("narrow: the search field is the same instance", input.Parent ~= nil and input:IsDescendantOf(header))
	t.check("narrow: the search text stays", input.Text == "Coastal", input.Text)
	t.check("narrow: the search field keeps focus", input:IsFocused())
	size:set(Vector2.new(1280, 720))
	t.settle(10)
	t.stable(header)
	t.check("wide again: Filter returns to the first row", beside(), { t.rect(primary), t.rect(trailing) })
	t.check("wide again: the search text stays", input.Text == "Coastal", input.Text)
	input:ReleaseFocus()
end)

return { cases = cases }
