--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Verify = require(game:GetService("ReplicatedStorage").FacetVerify.core)
local visibleNamed = Kit.visibleNamed
local layerOf = Kit.layerOf
local overlap = Kit.overlap
local Callouts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_overlays_callouts)
type ThemeEntry = typeof(require("@repo/tools/typecheck/live").ThemeEntry)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type HelpSpec = typeof(require("@repo/tools/typecheck/aliases").HelpSpec)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type DialogAction = typeof(require("@repo/tools/typecheck/aliases").DialogAction)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local shrink = Callouts.shrink
local whole = Callouts.whole
local cases: { Case } = {}

local add = Kit.add(cases)

local function chain(node: Instance)
	local list = {}
	local at: Instance? = node
	while at do
		if at:IsA("GuiObject") or at:IsA("LayerCollector") then
			table.insert(list, at)
		end
		if at:IsA("LayerCollector") then
			break
		end
		at = at.Parent
	end
	return list
end

local function paintsAbove(a: Instance, b: Instance): (boolean?, unknown)
	local ca, cb = chain(a), chain(b)
	local index: { [Instance]: number } = {}
	for position, node in cb do
		index[node] = position
	end
	for position, node in ca do
		local other = index[node]
		if other then
			if position == 1 or other == 1 then
				return nil, { "nested", node.Name }
			end
			local ea, eb = ca[position - 1], cb[other - 1]
			local detail = { ea.Name, ea.ZIndex, eb.Name, eb.ZIndex, node.Name }
			if ea.ZIndex == eb.ZIndex then
				return nil, detail
			end
			return ea.ZIndex > eb.ZIndex, detail
		end
	end
	local la, lb = ca[#ca], cb[#cb]
	if la and lb and la:IsA("ScreenGui") and lb:IsA("ScreenGui") and la.DisplayOrder ~= lb.DisplayOrder then
		return la.DisplayOrder > lb.DisplayOrder, { la.Name, la.DisplayOrder, lb.Name, lb.DisplayOrder }
	end
	return nil, "unrelated"
end

add("sheet-room-hug-hero-short", {}, function(t)
	t.note("not checked", "the on-screen keyboard lift (the runner has no on-screen keyboard)")
	local rooms: { { where: string, size: Vector2 } } =
		{ { where = "desktop", size = Vector2.new(1280, 720) }, { where = "phone", size = Vector2.new(390, 844) } }
	for _, entry in rooms do
		t.device({ device = "hd_1080" })
		GuiService.SelectedObject = nil
		local where, size = entry.where, entry.size
		local stage, built = t.openScenario("sheet", { size = size })
		built.steps.lobby()
		t.settle(30)
		local panel = visibleNamed(t, stage, "SheetPanel")
		t.check(where .. " the lobby sheet shows", panel ~= nil)
		if panel then
			t.stable(panel)
			t.inside(where .. " the sheet inside the screen", panel, stage, 1)
			local room, body =
				t.maybe(t.find(panel, "Room"), "ScrollingFrame"),
				t.maybe(t.find(panel, "SheetContent"), "ScrollingFrame")
			t.check(
				where .. " the hug sheet keeps its regions pinned",
				room and room.ScrollingEnabled == false,
				room and room.ScrollingEnabled
			)
			t.check(
				where .. " the hug sheet fits its whole body",
				body and body.AbsoluteCanvasSize.Y <= body.AbsoluteWindowSize.Y + 1,
				body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
			)
			local text = t.maybe(t.find(panel, "LobbyBody"), "TextLabel")
			t.check(
				where .. " the lobby text shows in full",
				text ~= nil and whole(t, text) and t.fits(text),
				text and { t.rect(text), text.TextBounds }
			)
			t.check(
				where .. " the hug sheet is shorter than the large detent",
				panel.AbsoluteSize.Y < size.Y * 0.95 - 1,
				panel.AbsoluteSize
			)
			local strip, banner, utilities =
				t.maybe(t.find(panel, "Strip"), "Frame"),
				t.maybe(t.find(panel, "Banner"), "TextLabel"),
				t.maybe(t.find(panel, "Utilities"), "Frame")
			t.check(
				where .. " the content hero has its close strip",
				strip ~= nil and strip.AbsoluteSize.Y >= 43.5,
				strip and strip.AbsoluteSize
			)
			if strip and banner then
				t.check(
					where .. " the hero content starts below the strip",
					banner.AbsolutePosition.Y >= t.rect(strip).b - 0.5,
					{ t.rect(strip), t.rect(banner) }
				)
			end
			if utilities and banner then
				t.check(
					where .. " the close does not cover the hero content",
					not overlap(t.rect(utilities), t.rect(banner)),
					{ t.rect(utilities), t.rect(banner) }
				)
			end
			for _, name in { "NotNow", "Join" } do
				local action = t.maybe(t.find(panel, name), "TextButton")
				t.check(`{where} {name} shows in full`, action ~= nil and whole(t, action), action and t.rect(action))
			end
		end
		t.cleanup()
	end
	t.device({ device = "hd_1080" })
	GuiService.SelectedObject = nil
	local stage, built = t.openScenario("sheet", { size = Vector2.new(640, 120) })
	built.steps.lobby()
	t.settle(30)
	local panel = visibleNamed(t, stage, "SheetPanel")
	t.check("short: the lobby sheet shows", panel ~= nil)
	if panel then
		t.stable(panel)
		local room, body =
			t.maybe(t.find(panel, "Room"), "ScrollingFrame"), t.maybe(t.find(panel, "SheetContent"), "ScrollingFrame")
		t.check(
			"short: the regions unpin into one scroller",
			room and room.ScrollingEnabled == true,
			room and room.ScrollingEnabled
		)
		t.check(
			"short: the body no longer scrolls on its own",
			body and body.ScrollingEnabled == false,
			body and body.ScrollingEnabled
		)
		t.inside("short: the sheet inside the screen", panel, stage, 1)
		if room then
			room.CanvasPosition = Vector2.new(0, math.max(0, room.AbsoluteCanvasSize.Y - room.AbsoluteWindowSize.Y))
			t.settle(6)
			local join = t.maybe(t.find(room, "Join"), "TextButton")
			t.check(
				"short: the last action is reachable at the end of the room",
				join ~= nil and whole(t, join),
				join and { t.rect(join), t.clipped(join) }
			)
		end
	end
end)

local function themeNamed(t: LiveTest, key: string): ThemeEntry?
	for _, entry in t.themes do
		local name = string.lower((string.gsub(entry.name, "[%s_]", "")))
		if name == key then
			return entry
		end
	end
	return nil
end

add("snackbar-art-carve", {}, function(t)
	for _, key in { "pixelquest", "fantasyornate" } do
		local theme = themeNamed(t, key)
		if not theme then
			t.note(key, "theme not installed; skipped")
			continue
		end
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local shown = Compose.cell(true)
			return Host.Frame "Board" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				UI.Toast "Everything" {
					isPresented = shown,
					message = "Offline: your times will upload when you reconnect.",
					icon = "status.warning",
					action = { label = "Undo", onActivate = function(): () end },
					onPresentedChange = function(nextValue: boolean)
						shown:set(nextValue)
					end,
				},
			}
		end, { theme = theme.package, frames = 20 })
		local gui = layerOf(stage)
		local row = visibleNamed(t, assert(gui), "Snack")
		t.check(theme.name .. " the action toast shows", row ~= nil)
		if row then
			t.stable(row)
			local chrome = theme.package.chrome
			local skin = chrome and chrome.panel
			local insets: { left: number?, right: number?, top: number?, bottom: number? } = if skin
				then skin.contentInsets or {}
				else {}
			t.note(theme.name .. " panel insets", insets)
			local padding = row:FindFirstChildWhichIsA("UIPadding")
			local left = math.max(8, insets.left or 0)
			local right = math.max(8, insets.right or 0)
			local top = math.max(8, insets.top or 0)
			local bottom = math.max(8, insets.bottom or 0)
			t.check(
				theme.name .. " the row pads by the frame carve",
				padding ~= nil
					and padding.PaddingLeft.Offset == left
					and padding.PaddingRight.Offset == right
					and padding.PaddingTop.Offset == top
					and padding.PaddingBottom.Offset == bottom,
				padding and { padding.PaddingLeft, padding.PaddingRight, padding.PaddingTop, padding.PaddingBottom }
			)
			local inner = shrink(t.rect(row), left, top, right, bottom)
			for _, name in { "Icon", "Message", "Action", "Close" } do
				local node = t.maybe(t.find(row, name), "GuiObject")
				t.check(`{theme.name} {name} shows`, node ~= nil and t.visible(node))
				if node then
					t.inside(`{theme.name} {name} inside the frame art`, node, inner, 1)
				end
			end
			local message = t.maybe(t.find(row, "Message"), "TextLabel")
			t.check(
				theme.name .. " the message fits",
				message ~= nil and t.fits(message),
				message and { message.TextBounds, message.AbsoluteSize }
			)
			t.inside(theme.name .. " the row inside the window", row, t.rect(assert(gui)), 1)
		end
		t.cleanup()
	end
end)

add("snackbar-paint-order", {}, function(t)
	local calloutOn: BooleanCell?
	local dialogOn: BooleanCell?
	local trigger: TextButton?
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		calloutOn = Compose.cell(false)
		dialogOn = Compose.cell(false)
		local help: HelpSpec = { title = "Boost", body = "Fills the boost meter faster." }
		trigger = UI.Button "HelpTrigger" {
			label = "Boost",
			help = help,
		}
		local anchor = UI.Button "TourAnchor" { label = "Garage" }
		return Host.Frame "Board" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.Frame "Spots" {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -40),
				Size = UDim2.fromOffset(0, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
				Host.UIListLayout { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 24) },
				trigger,
				anchor,
			},
			UI.Callout {
				anchor = anchor :: GuiObject,
				isPresented = calloutOn,
				edge = "bottom" :: "bottom",
				title = "Welcome to the garage",
				content = function(): Instance
					return UI.Text { text = "Tune your car here before a race." }
				end,
				onRetire = function(): () end,
			},
			UI.Toast "Snack1" {
				isPresented = Compose.cell(true),
				message = "Kart sold. The garage has room for one more.",
				action = { label = "Undo", onActivate = function(): () end },
				closeButton = false,
			},
			UI.Dialog "Leave" {
				isPresented = dialogOn,
				closeButton = false,
				title = "Leave the race?",
				content = function(): Instance
					return UI.Text { text = "Your lap will not count." }
				end,
				actions = {
					{ id = "Stay", label = "Stay", role = "cancel" :: "cancel", onActivate = function(): () end } :: DialogAction,
				},
			},
		}
	end, { frames = 20 })
	local gui = layerOf(stage)
	t.note("layer z-index behavior", tostring(assert(gui).ZIndexBehavior))
	local row = visibleNamed(t, assert(gui), "Snack")
	t.check("the action toast row shows", row ~= nil)
	assert(calloutOn):set(true)
	GuiService.SelectedObject = trigger
	local started = os.clock()
	local plate = Verify.awaitValue(
		function()
			return visibleNamed(t, assert(gui), "Help")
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
	t.note("help appearance seconds", os.clock() - started)
	local callout = visibleNamed(t, assert(gui), "CalloutPanel")
	t.check("the callout shows", callout ~= nil)
	t.check("the help plate shows", plate ~= nil)
	if row and callout then
		local above, detail = paintsAbove(callout, row)
		t.check("the callout paints above the action toast row", above == true, detail)
		t.note("callout overlaps the row", overlap(t.rect(callout), t.rect(row)))
	end
	if row and plate then
		local above, detail = paintsAbove(plate, row)
		t.check("the help plate paints above the action toast row", above == true, detail)
	end
	assert(dialogOn):set(true)
	t.settle(30)
	local modal = visibleNamed(t, assert(gui), "DialogModal")
	local panel = modal and t.find(modal, "Panel")
	t.check("the dialog shows", panel ~= nil)
	if not panel then
		return
	end
	t.stable(t.as(panel, "Frame"))
	if row then
		local above, detail = paintsAbove(panel, row)
		t.check("the dialog paints above the action toast row", above == true, detail)
	end
	callout = visibleNamed(t, assert(gui), "CalloutPanel")
	plate = visibleNamed(t, assert(gui), "Help")
	t.note("still painted under the dialog", { callout = callout ~= nil, help = plate ~= nil })
	if callout then
		local above, detail = paintsAbove(panel, callout)
		t.check("the dialog paints above the callout", above == true, detail)
	else
		t.check("the callout does not paint over the dialog", true)
	end
	if plate then
		local above, detail = paintsAbove(panel, plate)
		t.check("the dialog paints above the help plate", above == true, detail)
	else
		t.check("the help plate does not paint over the dialog", true)
	end
	GuiService.SelectedObject = nil
end)

return { cases = cases }
