--!strict
type Typography = typeof(require("@repo/tools/typecheck/aliases").TypographyPatch)
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)
type ThemeEntry = typeof(require("@repo/tools/typecheck/live").ThemeEntry)
type DeviceOptions = typeof(require("@repo/tools/typecheck/live").DeviceOptions)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type Help = typeof(require("@repo/tools/typecheck/aliases").ButtonProps.help)
type RadialItem = typeof(require("@repo/tools/typecheck/aliases").RadialItem)
type StringRadialItem = typeof(require("@repo/tools/typecheck/aliases").StringRadialItem)
type HelpSpec = typeof(require("@repo/tools/typecheck/aliases").HelpSpec)
type NoticeSpec = typeof(require("@repo/tools/typecheck/aliases").NoticeSpec)
type ThemeCell = typeof(require("@repo/tools/typecheck/aliases").ThemeCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type MenuSpec = typeof(require("@repo/tools/typecheck/aliases").MenuSpec)
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type RadialMenuSpec = typeof(require("@repo/tools/typecheck/aliases").RadialMenuSpec)
type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").StringMenuItem)
type RadialAction = typeof(require("@repo/tools/typecheck/aliases").StringRadialAction)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type DialogAction = typeof(require("@repo/tools/typecheck/aliases").DialogAction)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Verify = require(game:GetService("ReplicatedStorage").FacetVerify.core)
local geometry = require(game:GetService("ReplicatedStorage").FacetLive.overlay_geometry)

type Case = typeof(require("@repo/tools/typecheck/live").Case)
local cases: { Case } = {}

local function register(case: Case)
	table.insert(cases, case)
end

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run })
end

add("sheet-guarded-dismissal", {}, function(t)
	local shown = t.Facet.Compose.cell(true)
	local accepted, requests, builds = false, 0, 0
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return UI.Sheet {
			title = "Draft",
			placement = "center",
			isPresented = shown,
			detents = { "medium" } :: { SheetDetent },
			onPresentedChange = function(nextValue: boolean)
				requests += 1
				if accepted then
					shown:set(nextValue)
				end
			end,
			content = function()
				builds += 1
				local draft: StringCell = t.Facet.Compose.cell("Unsaved design")
				return UI.TextInput "DraftName" { value = draft }
			end,
		}
	end, { frames = 30 })
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local close = t.get(assert(gui), "Close", "TextButton")
	local draft = t.find(assert(gui), "DraftName")
	local virtual = assert(UserInputService:CreateVirtualInput(), "native virtual input is unavailable")
	assert(virtual:IsA("VirtualInput"))
	local point = close.AbsolutePosition + close.AbsoluteSize / 2 + GuiService:GetGuiInset()
	virtual:SendMousePosition(point)
	t.settle(2)
	virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, true)
	t.settle(2)
	virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, false)
	t.settle(12)
	t.check("Close requests dismissal without discarding the draft", requests == 1 and shown:peek())
	t.check("rejected Close retains the mounted field", builds == 1 and t.find(assert(gui), "DraftName") == draft)
	local outside = Vector2.new(8, 300) + GuiService:GetGuiInset()
	virtual:SendMousePosition(outside)
	virtual:SendMouseButton(outside, Enum.UserInputType.MouseButton1, true)
	t.settle(2)
	virtual:SendMouseButton(outside, Enum.UserInputType.MouseButton1, false)
	t.settle(12)
	t.check("outside dismissal uses the same guard", requests == 2 and shown:peek())
	accepted = true
	virtual:SendMousePosition(point)
	virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, true)
	t.settle(2)
	virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, false)
	t.settle(30)
	t.check("accepting the request closes the sheet", requests == 3 and not shown:peek())
end)

add("sheet-placement-dismissal", {}, function(t)
	for _, theme in { t.themes[1], t.themes[#t.themes] } do
		for _, placement in { "center", "bottom", "side" } do
			local shown = t.Facet.Compose.cell(false)
			local purchases = 0
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
					UI.Button "OpenTask" {
						label = "Upgrades",
						onActivate = function()
							shown:set(true)
						end,
					} :: Instance,
					UI.Sheet {
						title = "Upgrades",
						placement = placement :: "center" | "bottom" | "side",
						detents = { "hug" } :: { SheetDetent },
						isPresented = shown,
						content = function()
							return UI.VStack {
								width = "fill",
								gap = "m",
								UI.Text { text = "Choose an upgrade for your next run.", wrap = true },
								UI.Button "Purchase" {
									label = "Upgrade speed",
									onActivate = function()
										purchases += 1
									end,
								},
							}
						end,
					},
				}
			end, { theme = theme.package, motionLevel = "normal", frames = 30 })
			local trigger = t.get(stage, "OpenTask", "TextButton")
			GuiService.SelectedObject = trigger
			t.settle(4)
			local virtual = assert(UserInputService:CreateVirtualInput(), "native virtual input is unavailable")
			assert(virtual:IsA("VirtualInput"))
			local inset = GuiService:GetGuiInset()
			local probe = trigger.AbsolutePosition + trigger.AbsoluteSize / 2 + inset
			local observed: Vector3? = nil
			local calibration = UserInputService.InputBegan:Connect(function(event)
				if event.UserInputType == Enum.UserInputType.Touch then
					observed = event.Position
				end
			end)
			virtual:SendMousePosition(probe)
			virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, true)
			t.settle(3)
			virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, false)
			t.settle(3)
			calibration:Disconnect()
			if observed then
				local point = observed :: Vector3
				inset = probe - Vector2.new(point.X, point.Y)
			end
			shown:set(true)
			t.settle(70)
			local layer = stage:FindFirstAncestorWhichIsA("LayerCollector")
			local panel = assert(t.find(assert(layer), "SheetPanel"))
			local close, grabber = t.get(panel, "Close", "TextButton"), t.get(panel, "Grabber", "TextButton")
			local command = if placement == "center" then close else grabber
			local other = if placement == "center" then grabber else close
			local where = theme.name .. "/" .. placement
			t.check(where .. " has one visible exit", t.visible(command) and not t.visible(other))
			t.check(where .. " links exit directly to content", command.NextSelectionDown == t.find(panel, "Purchase"))
			t.check(
				where .. " only docked panels drag",
				t.get(panel, "PanelDrag", "UIDragDetector").Enabled == (placement ~= "center")
			)
			local point = command.AbsolutePosition + command.AbsoluteSize / 2 + inset
			local received: string? = nil
			local input = UserInputService.InputBegan:Connect(function(event)
				if
					event.UserInputType == Enum.UserInputType.Touch
					or event.UserInputType == Enum.UserInputType.MouseButton1
				then
					received = event.UserInputType.Name
				end
			end)
			virtual:SendMousePosition(point)
			virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, true)
			t.settle(3)
			virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, false)
			t.settle(70)
			input:Disconnect()
			t.note(where .. " input", received)
			t.check(where .. " native input closes", not shown:peek())
			t.check(
				where .. " releases modal selection",
				GuiService.SelectedObject == nil or not assert(GuiService.SelectedObject):IsDescendantOf(panel)
			)
		end
	end
end)

local function interactive<V>(
	id: string,
	contracts: { string },
	plan: string,
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () }
)
	table.insert(cases, { id = id, contracts = contracts, plan = plan, setup = setup, steps = steps })
end

local function selectedName(): string
	local selected = GuiService.SelectedObject
	return if selected then selected.Name else "nil"
end

local function visibleNamed(t: LiveTest, root: Instance, name: string): GuiObject?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiObject") and t.visible(node) then
			return node
		end
	end
	return nil
end

local function layerOf(stage: Frame)
	return stage:FindFirstAncestorWhichIsA("LayerCollector")
end

local function box(x: number, y: number, r: number, b: number)
	return { x = x, y = y, w = r - x, h = b - y, r = r, b = b }
end

local function shrink(rect: LiveRect, left: number, top: number, right: number, bottom: number)
	return box(rect.x + left, rect.y + top, rect.r - right, rect.b - bottom)
end

local function overlap(a: LiveRect, b: LiveRect): boolean
	local w = math.min(a.r, b.r) - math.max(a.x, b.x)
	local h = math.min(a.b, b.b) - math.max(a.y, b.y)
	return w > 0.5 and h > 0.5
end

local function whole(t: LiveTest, node: GuiObject): boolean
	local seen = t.clipped(node)
	if seen == nil then
		return false
	end
	local full = t.rect(node)
	return seen.h >= full.h - 1 and seen.w >= full.w - 1
end

local function styled(node: Instance, property: string): unknown
	local ok, value = pcall(function()
		return node:GetStyled(property)
	end)
	if ok and value ~= nil then
		return value
	end
	return ((node :: unknown) :: { [string]: unknown })[property]
end

local function colorOf(node: Instance, property: string): Color3
	local value = styled(node, property)
	assert(typeof(value) == "Color3", `{node.Name} {property} is not a colour`)
	return value
end

local function numberOf(node: Instance, property: string): number
	local value = styled(node, property)
	assert(type(value) == "number", `{node.Name} {property} is not a number`)
	return value
end

local function luminance(color: Color3): number
	local function channel(value: number): number
		return if value <= 0.03928 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * channel(color.R) + 0.7152 * channel(color.G) + 0.0722 * channel(color.B)
end

local function contrast(a: Color3, b: Color3): number
	local x, y = luminance(a), luminance(b)
	if x < y then
		x, y = y, x
	end
	return (x + 0.05) / (y + 0.05)
end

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

local function device(t: LiveTest, options: DeviceOptions): Vector2?
	local ok, result = pcall(t.device, options)
	if not ok then
		t.note(`device {options.device} failed`, tostring(result))
		return nil
	end
	return result
end

local LONG = string.rep(
	"Your lap will not count, and your place in the grid goes to the next driver. You can rejoin from the lobby at any time. ",
	25
)

local function longContent(UI: FacetControls, Host: RobloxHost, width: number?): Frame
	return Host.Frame "Words" {
		BackgroundTransparency = 1,
		Size = if width then UDim2.fromOffset(width, 0) else UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
		UI.Text {
			Name = "Copy",
			LayoutOrder = 1,
			text = LONG,
			TextWrapped = true,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		},
		Host.Frame "Spacer" {
			LayoutOrder = 2,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 900),
		},
	}
end

local function copyFits(t: LiveTest, where: string, root: Instance?)
	local copy = t.maybe(root and root:FindFirstChild("Copy", true), "TextLabel")
	t.check(
		where .. " the long wrapped copy grows to its text and is not cut",
		copy ~= nil and copy.TextFits and copy.AbsoluteSize.Y >= copy.TextBounds.Y - 1,
		copy and { copy.TextBounds, copy.AbsoluteSize, copy.TextFits }
	)
end

local function longDialog(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, opened: BooleanCell?): Frame
	local actions: { DialogAction } = {
		{ id = "Stay", label = "Stay", role = "cancel", onActivate = function(): () end },
		{
			id = "Leave",
			label = "Leave",
			role = "destructive",
			onActivate = function(): () end,
		},
	}
	return Host.Frame "Board" {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		UI.Dialog "Long" {
			isPresented = opened or Compose.cell(true),
			onPresentedChange = function(): () end,
			title = "Leave the race?",
			content = function()
				return longContent(UI, Host)
			end,
			actionLabel = "Leaving now forfeits this heat.",
			actions = actions,
		},
	}
end

add("callout-tour-rich-parts", {}, function(t)
	local stage, built = t.openScenario("overlays", { size = Vector2.new(1280, 720) })
	built.steps.tour()
	t.settle(30)
	local panel = visibleNamed(t, stage, "CalloutPanel")
	t.check("the tour coach mark shows", panel ~= nil)
	if not panel then
		return
	end
	t.stable(panel)
	t.inside("the coach mark sits inside the screen", panel, stage, 1)
	local title = t.maybe(t.find(panel, "Title"), "TextLabel")
	t.check(
		"the title reads Welcome to the garage",
		title and title.ContentText == "Welcome to the garage",
		title and title.ContentText
	)
	t.check("the title fits", title ~= nil and t.fits(title), title and { title.TextBounds, title.AbsoluteSize })
	local media = t.maybe(t.find(panel, "Media"), "Frame")
	t.check("the media shows", media ~= nil and t.visible(media))
	if media then
		local size = media.AbsoluteSize
		t.check("the media has a height", size.Y > 1, size)
		t.near("the media is 2:1", size.X / math.max(1, size.Y), 2, 0.05)
		t.inside("the media inside the coach mark", media, panel, 1)
	end
	local steps = t.maybe(t.find(panel, "Steps"), "TextLabel")
	t.check("the steps read 1 of 3", steps and steps.ContentText == "1 of 3", steps and steps.ContentText)
	local later, go = t.maybe(t.find(panel, "Later"), "TextButton"), t.maybe(t.find(panel, "Go"), "TextButton")
	t.check("both actions show", later ~= nil and go ~= nil and t.visible(later) and t.visible(go))
	if later and go then
		t.near("the two actions share one row", later.AbsolutePosition.Y, go.AbsolutePosition.Y, 1)
		t.check("Later sits before Go", later.AbsolutePosition.X < go.AbsolutePosition.X, { t.rect(later), t.rect(go) })
		t.inside("Later inside the coach mark", later, panel, 1)
		t.inside("Go inside the coach mark", go, panel, 1)
		t.check("the Later label fits", t.fits(later), later.TextBounds)
		t.check("the Go label fits", t.fits(go), go.TextBounds)
	end
	t.check("the actions replace the bottom dismiss", t.find(panel, "Dismiss") == nil)
	local close = t.maybe(t.find(panel, "Close"), "TextButton")
	t.check("the close control shows", close ~= nil and t.visible(close))
	if close then
		t.check(
			"the close control is at least 44 pixels",
			close.AbsoluteSize.X >= 43.5 and close.AbsoluteSize.Y >= 43.5,
			close.AbsoluteSize
		)
	end
end)

add("callout-fixed-width-content-containment", {}, function(t)
	for _, theme in { t.themes[1], t.themes[#t.themes] } do
		local size = t.Facet.Compose.cell(Vector2.new(1280, 720))
		local message = t.Facet.Compose.cell("Open the garage to choose a vehicle and review its upgrades.")
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			local anchor = UI.Button "Garage" { label = "Garage" }
			return Host.Frame {
				Size = UDim2.fromScale(1, 1),
				anchor :: Instance,
				UI.Callout {
					anchor = anchor,
					title = "Open garage",
					content = function()
						return Host.Frame "HelpText" {
							BackgroundTransparency = 1,
							Size = UDim2.fromOffset(260, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
							UI.Text "Instruction" { text = message, wrap = true },
						}
					end,
					onRetire = function(): () end,
				},
			}
		end, { size = size, theme = theme.package, frames = 30 })
		for _, width in { 1280, 320 } do
			size:set(Vector2.new(width, 720))
			message:set(
				if width == 320
					then "Open the garage to compare every vehicle, review the upgrades you have unlocked, and choose your vehicle before the next race."
					else "Open the garage to choose a vehicle and review its upgrades."
			)
			t.settle(30)
			local panel = t.get(assert(layerOf(stage)), "CalloutPanel", "Frame")
			local content, body, text =
				t.get(panel, "CalloutContent", "Frame"),
				t.get(panel, "HelpText", "Frame"),
				t.get(panel, "Instruction", "TextLabel")
			local padding = assert(content:FindFirstChildWhichIsA("UIPadding"))
			local left, right = padding:GetStyled("PaddingLeft"), padding:GetStyled("PaddingRight")
			local available = content.AbsoluteSize.X * (1 - left.Scale - right.Scale) - left.Offset - right.Offset
			local where = theme.name .. "/" .. tostring(width)
			t.stable(panel)
			t.near(where .. " custom body fills the padded content width", body.AbsoluteSize.X, available, 1)
			t.inside(where .. " custom body stays inside the plate", body, panel, 1)
			t.inside(where .. " instruction stays inside the plate", text, panel, 1)
			t.check(where .. " full instruction fits", t.fits(text), { text.TextBounds, text.AbsoluteSize })
		end
		t.cleanup()
	end
end)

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

add("notice-affixed-banner-moves-content", {}, function(t)
	local stage, built = t.openScenario("status_family", { size = Vector2.new(1280, 720) })
	local family = t.maybe(t.find(stage, "StatusFamily"), "Frame")
	local content = family and family:FindFirstChild("Content")
	t.check("the Status page is found", content ~= nil)
	if not (family and content) then
		return
	end
	t.stable(t.as(content, "ScrollingFrame"))
	local before = t.as(content, "ScrollingFrame").AbsolutePosition.Y
	built.notices.banner:set(true)
	t.settle(10)
	local waited = t.stable(t.as(content, "ScrollingFrame"), 6, 120)
	t.check("the page settles with the banner pinned", waited < 120, waited)
	local banner = visibleNamed(t, stage, "Offline")
	t.check("the offline banner shows", banner ~= nil)
	if not banner then
		return
	end
	local layer = family:FindFirstAncestorWhichIsA("LayerCollector")
	local padding = family:FindFirstChildWhichIsA("UIPadding")
	t.note("reservation", {
		layer = layer and { layer:GetFullName(), layer.AbsolutePosition.Y, layer:GetAttribute("FacetInsetTop") },
		family = family.AbsolutePosition.Y,
		banner = { banner.AbsolutePosition.Y, banner.AbsoluteSize.Y, banner:GetFullName() },
		padding = padding and padding.PaddingTop.Offset,
	})
	local top = t.rect(family).y
	local b = t.rect(banner)
	t.check("the banner sits at the top of the Status page", b.y >= top - 0.5 and b.y <= top + 17, { b, top })
	t.near(
		"the content moves down by the banner height",
		t.as(content, "ScrollingFrame").AbsolutePosition.Y - before,
		b.h,
		2
	)
	t.check(
		"the content starts below the banner",
		t.as(content, "ScrollingFrame").AbsolutePosition.Y >= b.b - 0.5,
		{ t.as(content, "ScrollingFrame").AbsolutePosition, b }
	)
	built.notices.banner:set(false)
	t.settle(10)
	t.stable(t.as(content, "ScrollingFrame"), 6, 120)
	t.near(
		"the content moves back when the banner closes",
		t.as(content, "ScrollingFrame").AbsolutePosition.Y,
		before,
		1
	)
end)

add("notice-layout-and-emphasis-paint", {}, function(t)
	local colors: { [string]: Color3 } = {}
	local layouts: { { where: string, size: Vector2, expected: string } } = {
		{ where = "desktop", size = Vector2.new(1280, 720), expected = "beside" },
		{ where = "phone", size = Vector2.new(390, 844), expected = "below" },
	}
	for _, entry in layouts do
		local where, size, expected = entry.where, entry.size, entry.expected
		local stage = t.openScenario("notice", { size = size })
		local update = visibleNamed(t, stage, "Update")
		t.check(where .. " the Update notice shows", update ~= nil)
		if update then
			t.stable(update)
			t.check(
				`{where} places the link and actions {expected} the copy`,
				update:GetAttribute("NoticeAccessories") == expected,
				update:GetAttribute("NoticeAccessories")
			)
			local copy, accessories =
				t.maybe(t.find(update, "Copy"), "Frame"), t.maybe(t.find(update, "Accessories"), "Frame")
			if copy and accessories then
				local c, a = t.rect(copy), t.rect(accessories)
				if expected == "beside" then
					t.check(where .. " accessories sit to the right of the copy", a.x >= c.r - 0.5, { c, a })
				else
					t.check(where .. " accessories sit below the copy", a.y >= c.b - 0.5, { c, a })
				end
			end
			local found = t.offenders(update, stage)
			t.check(where .. " the Update notice inside the screen", #found.lateral == 0, found.lateral)
			t.check(where .. " no Update text is clipped", #found.clipped == 0, found.clipped)
			local fill = colorOf(update, "BackgroundColor3")
			for _, name in { "Link", "Install" } do
				local button = t.maybe(t.find(update, name), "TextButton")
				if button then
					local own = numberOf(button, "BackgroundTransparency")
					local behind = if own < 0.5 then colorOf(button, "BackgroundColor3") else fill
					local ratio = contrast(colorOf(button, "TextColor3"), behind)
					t.note(`{where} {name} plate`, { transparency = own, tags = button:GetTags() })
					t.check(`{where} the {name} label is readable on the emphasis fill`, ratio >= 4.5, ratio)
				else
					t.check(`{where} {name} found`, false)
				end
			end
		end
		for _, severity in { "info", "success", "warning", "error" } do
			local notice = visibleNamed(t, stage, "Severity-" .. severity)
			local message = notice and t.find(notice, "Message")
			if notice and message then
				local fill = colorOf(notice, "BackgroundColor3")
				colors[severity] = fill
				local ratio = contrast(colorOf(t.as(message, "TextLabel"), "TextColor3"), fill)
				t.check(`{where} {severity} emphasis text is readable`, ratio >= 4.5, ratio)
				t.check(
					`{where} {severity} emphasis fill is opaque`,
					numberOf(notice, "BackgroundTransparency") < 0.5,
					styled(notice, "BackgroundTransparency")
				)
			else
				t.check(`{where} {severity} notice found`, false)
			end
		end
		t.cleanup()
	end
	local distinct = {}
	for _, color in colors do
		distinct[color:ToHex()] = true
	end
	local count = 0
	for _ in distinct do
		count += 1
	end
	t.check("each severity paints its own color", count == 4, colors)
	local stage = t.mount(function(UI: FacetControls)
		local spec: NoticeSpec = {
			severity = "info" :: "info",
			message = "A new track pack is ready to install.",
			link = { label = "Release notes", onActivate = function(): () end },
		}
		return UI.Notice "Plain"(spec)
	end, { size = Vector2.new(1280, 720), frames = 12 })
	local link = t.maybe(t.find(stage, "Link"), "TextButton")
	t.check(
		"the standard link wears no plate",
		link ~= nil and numberOf(link, "BackgroundTransparency") >= 0.99,
		link and styled(link, "BackgroundTransparency")
	)
end)

add("popover-caps-and-side-hang", {}, function(t)
	local viewport = device(t, { device = "xbox", width = 1280, height = 720 })
	t.note("viewport", viewport)
	local cells: { [string]: BooleanCell } = {}
	local triggers: { [string]: TextButton } = {}
	local function pop(
		UI: FacetControls,
		Host: RobloxHost,
		Compose: ComposeModule,
		name: string,
		anchor: Vector2,
		position: UDim2,
		size: UDim2?,
		long: boolean
	): Frame
		local opened = Compose.cell(false)
		cells[name] = opened
		local trigger = UI.Button(name .. "Button")({
			label = name,
			Size = if size then UDim2.fromScale(1, 1) else nil,
			AutomaticSize = if size then Enum.AutomaticSize.None else nil,
		})
		triggers[name] = trigger
		return Host.Frame {
			Name = name .. "Spot",
			BackgroundTransparency = 1,
			AnchorPoint = anchor,
			Position = position,
			Size = size or UDim2.fromOffset(0, 0),
			AutomaticSize = if size then Enum.AutomaticSize.None else Enum.AutomaticSize.XY,
			UI.Popover(name)({
				isPresented = opened,
				onPresentedChange = function(nextValue: boolean)
					assert(opened):set(nextValue)
				end,
				trigger = trigger,
				maxWidth = if long then 320 else nil,
				maxHeight = if long then 180 else nil,
				content = function(): Instance
					if long then
						return longContent(UI, Host, 296)
					end
					return UI.Text {
						Name = "Words",
						text = "Short note",
						AutomaticSize = Enum.AutomaticSize.XY,
						Size = UDim2.fromOffset(0, 0),
					}
				end,
			}),
		}
	end
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Board" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			pop(UI, Host, Compose, "TopLeft", Vector2.zero, UDim2.fromOffset(8, 8), nil, true),
			pop(UI, Host, Compose, "TopRight", Vector2.new(1, 0), UDim2.new(1, -8, 0, 8), nil, true),
			pop(UI, Host, Compose, "BottomLeft", Vector2.new(0, 1), UDim2.new(0, 8, 1, -8), nil, true),
			pop(UI, Host, Compose, "BottomRight", Vector2.one, UDim2.new(1, -8, 1, -8), nil, true),
			pop(
				UI,
				Host,
				Compose,
				"Tall",
				Vector2.new(0.5, 0.5),
				UDim2.fromScale(0.5, 0.5),
				UDim2.new(0, 160, 1, -200),
				true
			),
			pop(UI, Host, Compose, "Plain", Vector2.new(0, 0.5), UDim2.new(0, 300, 0.5, 0), nil, false),
		}
	end, { frames = 20 })
	local gui = layerOf(stage)
	local safe = shrink(t.rect(assert(gui)), 8, 8, 8, 8)
	for _, name in { "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Tall", "Plain" } do
		cells[name]:set(true)
		t.settle(20)
		local modal = assert(gui):FindFirstChild(name .. "Modal", true)
		local panel = modal and modal:FindFirstChild("Panel", true)
		t.check(name .. " popover shows", panel ~= nil)
		if panel then
			t.stable(t.as(panel, "Frame"))
			local body = t.maybe(panel:FindFirstChild("Body", true), "ScrollingFrame")
			local p = t.rect(t.as(panel, "Frame"))
			t.inside(name .. " panel inside the safe box", p, safe, 1)
			if name == "Plain" then
				local words = body and body:FindFirstChild("Words", true)
				if body and words then
					local label = t.as(words, "TextLabel")
					local extra = p.w - (label.AbsoluteSize.X + 16)
					t.check(
						"absent caps keep the plain hug: the words fit the body, and the scroll bar sits in the margin",
						label.AbsoluteSize.X <= body.AbsoluteWindowSize.X + 1
							and math.abs(p.w - body.AbsoluteSize.X - 12) <= 1.5
							and extra <= 1.5,
						{ panel = p.w, body = body.AbsoluteSize.X, words = label.AbsoluteSize.X }
					)
					t.near("absent caps keep the plain hug: height", p.h, label.AbsoluteSize.Y + 16, 1.5)
				end
				t.check(
					"the plain body does not scroll",
					body and body.AbsoluteCanvasSize.Y <= body.AbsoluteWindowSize.Y + 1,
					body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
				)
			else
				t.check(name .. " panel width within maxWidth 320 with its chrome", p.w <= 320.5, p.w)
				t.check(name .. " panel height within maxHeight 180 with its chrome", p.h <= 180.5, p.h)
				t.check(
					name .. " body scrolls",
					body and body.ScrollingEnabled and body.AbsoluteCanvasSize.Y > body.AbsoluteWindowSize.Y + 1,
					body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
				)
				copyFits(t, name, body)
				t.check(
					name .. " panel does not cover its trigger",
					not overlap(p, t.rect(triggers[name])),
					{ p, t.rect(triggers[name]) }
				)
			end
			if name == "Tall" then
				local a = t.rect(triggers.Tall)
				t.check(
					"a panel that fits neither above nor below hangs beside the trigger",
					p.x >= a.r - 0.5 or p.r <= a.x + 0.5,
					{ p, a }
				)
			end
		end
		cells[name]:set(false)
		t.settle(12)
	end
end)

add("popover-compact-sheet-then-anchored", {}, function(t)
	t.note(
		"not checked",
		"the refused drag on the compact sheet (no drag input); the input switch is driven by moving from a touch phone to a desktop gamepad device, which changes the layer width as well as the input class"
	)
	local phone = device(t, { device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait })
	t.note("phone viewport", phone)
	t.note("phone preferred input", tostring(UserInputService.PreferredInput))
	local stage, built = t.openScenario("overlays")
	local gui = layerOf(stage)
	built.steps.openAbout()
	t.settle(30)
	local function route(): (unknown, Instance?)
		for _, node in assert(gui):GetDescendants() do
			local value = node:GetAttribute("FacetRoute")
			if value then
				return value, node
			end
		end
		return nil, nil
	end
	local kind = route()
	t.check("a touch phone presents the popover as a sheet", kind == "sheet", kind)
	local status = built.report().status
	local desk = device(t, { device = "xbox", width = 1280, height = 720 })
	t.note("desktop viewport", desk)
	t.note("desktop preferred input", tostring(UserInputService.PreferredInput))
	t.settle(20)
	local now, modal = route()
	t.check("the desktop switches it to the anchored panel", now == "popover", now)
	t.check("the popover stays presented across the switch", built.report().about == true, built.report())
	t.check("the switch is silent", built.report().status == status, built.report().status)
	if modal then
		local panel = modal:FindFirstChild("Panel", true)
		t.check("the anchored panel shows", panel ~= nil and t.visible(panel))
		t.check("the anchored panel has no close", visibleNamed(t, modal, "Close") == nil)
		local words = visibleNamed(t, modal, "Body")
		t.check("the content moved to the anchored panel", words ~= nil)
	end
end)

add("sheet-scroll-policy-and-detectors", {}, function(t)
	t.note(
		"not checked",
		"flick projection, settle speed, drag slop, input-class cancel and the downward pull at the tallest detent all need a drag or touch, which the runner cannot send"
	)
	local detent: StringCell?
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		detent = Compose.cell("medium")
		return Host.Frame "Board" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			UI.Sheet "Rules" {
				title = "Race rules",
				isPresented = Compose.cell(true),
				detent = detent,
				detents = { "medium", "large" } :: { SheetDetent },
				scrollPolicy = "atLargestDetent" :: "atLargestDetent",
				content = function()
					return longContent(UI, Host)
				end,
			},
		}
	end, { size = Vector2.new(1280, 720), frames = 30 })
	local panel = visibleNamed(t, stage, "SheetPanel")
	t.check("the sheet shows", panel ~= nil)
	if not panel then
		return
	end
	t.stable(panel)
	local detectors = {}
	for _, node in panel:GetDescendants() do
		if node:IsA("UIDragDetector") then
			table.insert(detectors, node.Name)
		end
	end
	t.note("drag detectors", detectors)
	t.check("the panel carries native drag detectors", #detectors >= 1, detectors)
	local body = t.maybe(t.find(panel, "SheetContent"), "ScrollingFrame")
	t.check(
		"below the tallest detent the body does not scroll",
		body and body.ScrollingEnabled == false,
		body and body.ScrollingEnabled
	)
	assert(detent):set("large")
	t.settle(20)
	t.stable(panel)
	t.check(
		"at the tallest detent the body scrolls",
		body and body.ScrollingEnabled == true,
		body and body.ScrollingEnabled
	)
	t.check(
		"the body overflows at the tallest detent",
		body and body.AbsoluteCanvasSize.Y > body.AbsoluteWindowSize.Y + 1,
		body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
	)
	copyFits(t, "at the tallest detent", body)
end)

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

interactive("sheet-short-room-pad-walk", {}, "press DPadDown until Join is selected, then step walked", function(t)
	local value = {}
	local stage, built = t.openScenario("sheet", { size = Vector2.new(640, 120) })
	built.steps.lobby()
	t.settle(30)
	value.panel = visibleNamed(t, stage, "SheetPanel")
	value.room = value.panel and t.find(value.panel, "Room")
	t.check(
		"the short sheet shows with a scrolling room",
		value.room ~= nil and t.as(value.room, "ScrollingFrame").ScrollingEnabled
	)
	t.check(
		"the room is never a selection stop",
		value.room ~= nil and t.as(value.room, "ScrollingFrame").Selectable == false
	)
	t.note("first selection", selectedName())
	return value
end, {
	walked = function(t, value)
		t.settle(10)
		local last = lowestAction(value.panel, { "NotNow", "Join" })
		t.check("the pad reached the last action", GuiService.SelectedObject == last, selectedName())
		t.check(
			"the room scrolled",
			t.as(value.room, "ScrollingFrame").CanvasPosition.Y > 0,
			t.as(value.room, "ScrollingFrame").CanvasPosition
		)
		t.check(
			"the last action is in view inside the room",
			last ~= nil and whole(t, last),
			last and { t.rect(last), t.clipped(last), t.rect(value.room) }
		)
	end,
})

add("popover-capped-follows-a-shrinking-window", {}, function(t)
	local size = t.Facet.Compose.cell(Vector2.new(1280, 720))
	local opened: BooleanCell?
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		opened = Compose.cell(false)
		local rows: { TextButton } = {}
		for index = 1, 30 do
			table.insert(rows, UI.Button(`Row{index}`)({ label = `Row {index}`, LayoutOrder = index }))
		end
		return Host.Frame "Board" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.Frame "Spot" {
				Position = UDim2.fromOffset(100, 20),
				Size = UDim2.fromOffset(0, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
				UI.Popover "Capped" {
					isPresented = opened,
					onPresentedChange = function(nextValue: boolean)
						assert(opened):set(nextValue)
					end,
					trigger = UI.Button "CappedButton" { label = "Rows" },
					maxWidth = 220,
					maxHeight = 180,
					content = function(): Instance
						return Host.Frame "Rows" {
							BackgroundTransparency = 1,
							Size = UDim2.fromOffset(0, 0),
							AutomaticSize = Enum.AutomaticSize.XY,
							Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
							table.unpack(rows),
						}
					end,
				},
			},
		}
	end, { size = size, frames = 20 })
	assert(opened):set(true)
	t.settle(20)
	local modal = stage:FindFirstChild("CappedModal", true)
	local panel = modal and modal:FindFirstChild("Panel", true)
	t.check("the capped popover shows", panel ~= nil)
	if not panel then
		return
	end
	t.stable(t.as(panel, "Frame"))
	local p = t.rect(t.as(panel, "Frame"))
	t.check("the whole panel is at most 220 wide", p.w <= 220.5, p.w)
	t.check("the whole panel is at most 180 tall", p.h <= 180.5, p.h)
	local body = t.maybe(panel:FindFirstChild("Body", true), "ScrollingFrame")
	t.check(
		"the capped body scrolls",
		body ~= nil and body.ScrollingEnabled and body.AbsoluteCanvasSize.Y > body.AbsoluteWindowSize.Y + 1,
		body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
	)
	for _, width in { 600, 300 } do
		size:set(Vector2.new(width, 720))
		t.settle(20)
		t.stable(t.as(panel, "Frame"))
		local safe = shrink(t.rect(stage), 8, 8, 8, 8)
		t.check(`at {width} px the popover is still open`, assert(opened):peek() == true and panel.Parent ~= nil)
		t.inside(`at {width} px the capped panel stays inside the new safe box`, t.as(panel, "Frame"), safe, 1)
		t.check(
			`at {width} px the panel keeps its caps`,
			t.as(panel, "Frame").AbsoluteSize.X <= 220.5 and t.as(panel, "Frame").AbsoluteSize.Y <= 180.5,
			t.as(panel, "Frame").AbsoluteSize
		)
	end
end)

local function grown(t: LiveTest, base: LiveTheme, offset: number): LiveTheme
	local typography: { [string]: Typography } = {}
	for _, role in t.Facet.themes.TYPE_ROLES do
		local entry = base.metrics.typography[role]
		if entry then
			typography[role] = { size = entry.size + offset, font = entry.font, lineHeight = entry.lineHeight }
		end
	end
	local definition: ThemeDefinition = {
		base = base,
		identity = { id = `{base.identity.id}-plus-{offset}` },
		metrics = { typography = typography },
	}
	local package, report = t.Facet.themes.define(definition)
	return assert(package, report.errors[1] and report.errors[1].message)
end

add("sheet-hug-follows-live-copy", {}, function(t)
	t.device({ device = "hd_1080" })
	local copy: StringCell?
	local builds = 0
	local themeCell: ThemeCell?
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		themeCell = env.theme
		copy = Compose.cell("Two short lines.")
		return Host.Frame "Board" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			UI.Sheet "Hug" {
				title = "Lobby",
				isPresented = Compose.cell(true),
				detent = Compose.cell("hug"),
				detents = { "hug", "large" } :: { SheetDetent },
				content = function(): Instance
					builds += 1
					return UI.Text {
						Name = "Copy",
						text = assert(copy),
						TextWrapped = true,
						Size = UDim2.fromOffset(420, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
					}
				end,
				actions = {
					{ id = "Go", label = "Go", onActivate = function(): () end } :: OverlayAction,
				},
			},
		}
	end, { size = Vector2.new(1280, 720), frames = 30 })
	local panel = visibleNamed(t, stage, "SheetPanel")
	t.check("the hug sheet shows", panel ~= nil)
	if not panel then
		return
	end
	t.stable(panel)
	local body = t.maybe(t.find(panel, "SheetContent"), "ScrollingFrame")
	local function fitsWhole(where: string)
		t.check(
			where .. ": the body shows its whole copy without scrolling",
			body ~= nil and body.AbsoluteCanvasSize.Y <= body.AbsoluteWindowSize.Y + 1,
			body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
		)
		local text = t.maybe(t.find(panel, "Copy"), "TextLabel")
		t.check(
			where .. ": the copy is not cut",
			text ~= nil and t.fits(text) and whole(t, text),
			text and text.TextBounds
		)
		local go = t.maybe(t.find(panel, "Go"), "TextButton")
		t.check(where .. ": the action shows in full", go ~= nil and whole(t, go))
	end
	local short = panel.AbsoluteSize.Y
	t.check("the hug sheet is shorter than the large detent", short < 720 * 0.95 - 1, short)
	fitsWhole("short copy")
	assert(copy):set(string.rep("Longer copy that wraps onto several lines. ", 8))
	t.settle(20)
	t.stable(panel)
	local tall = panel.AbsoluteSize.Y
	t.check("longer copy grows the sheet", tall > short + 10, { short, tall })
	fitsWhole("long copy")
	assert(copy):set("Two short lines.")
	t.settle(20)
	t.stable(panel)
	t.near("shorter copy shrinks it back", panel.AbsoluteSize.Y, short, 0.5)
	for cycle = 1, 2 do
		assert(copy):set(string.rep("Longer copy that wraps onto several lines. ", 8))
		t.settle(20)
		t.stable(panel)
		t.near(`growth cycle {cycle} restores the tall height`, panel.AbsoluteSize.Y, tall, 0.5)
		assert(copy):set("Two short lines.")
		t.settle(20)
		t.stable(panel)
		t.near(`shrink cycle {cycle} restores the short height`, panel.AbsoluteSize.Y, short, 0.5)
	end
	local text = t.find(panel, "Copy") :: TextLabel
	local idleReflows = 0
	local idleWatch = text:GetPropertyChangedSignal("AutomaticSize"):Connect(function()
		idleReflows += 1
	end)
	t.settle(60)
	idleWatch:Disconnect()
	t.check("resting copy does not reflow again", idleReflows == 0, idleReflows)
	assert(copy):set(string.rep("Longer copy that wraps onto several lines. ", 8))
	t.settle(20)
	t.stable(panel)
	local above = panel.AbsoluteSize.Y
	t.check("the longer copy lifts the hug sheet off its minimum height", above > short + 10, { short, above })
	assert(themeCell):set(grown(t, assert(themeCell):peek(), 14))
	t.settle(20)
	t.stable(panel)
	t.check("larger text re-measures the hug sheet taller", panel.AbsoluteSize.Y > above + 1, {
		above,
		panel.AbsoluteSize.Y,
	})
	fitsWhole("larger text")
	t.check("the content was built once", builds == 1, builds)
end)

for _, device in { "desktop", "iphone_14", "xbox" } do
	for _, kind in
		{
			"Alert",
			"Dialog",
			"Sheet",
			"Menu",
			"Popover",
			"Picker",
			"ColorPicker",
			"DateTimePicker",
			"CollapsibleView",
			"RadialMenu",
		}
	do
		register({
			id = `modal-scrim-safe-insets/{device}/{kind}`,
			contracts = {},
			run = function(t: LiveTest)
				if device ~= "desktop" then
					t.device({ device = device })
				end
				local opened: BooleanCell?
				local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule): GuiObject
					opened = Compose.cell(false)
					local function content(): Instance
						return UI.Text "Copy" {
							text = "Confirm the selected driver and race details before continuing.",
							TextWrapped = true,
							Size = UDim2.new(1, 0, 0, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
						}
					end
					if kind == "Alert" then
						return UI.Alert {
							isPresented = opened,
							title = "Confirm driver",
							message = "Review the race details.",
							actions = {
								{
									id = "Cancel",
									label = "Cancel",
									role = "cancel" :: "cancel",
									onActivate = function()
										assert(opened):set(false)
									end,
								},
							},
						}
					elseif kind == "Dialog" then
						return UI.Dialog {
							isPresented = opened,
							title = "Confirm driver",
							content = content,
							onPresentedChange = function(value: boolean)
								assert(opened):set(value)
							end,
						}
					elseif kind == "Sheet" then
						return UI.Sheet {
							isPresented = opened,
							title = "Confirm driver",
							content = content,
							detent = Compose.cell("hug"),
							detents = { "hug" } :: { SheetDetent },
						}
					elseif kind == "Menu" then
						local item: MenuCommand =
							{ id = "Review", label = "Review driver", onSelect = function(): () end }
						local options: MenuSpec = {
							isPresented = opened,
							label = "Options",
							presentation = "sheet",
							items = { item },
						}
						return UI.Menu(options)
					end
					if kind == "ColorPicker" then
						return UI.ColorPicker {
							value = Color3.fromRGB(40, 100, 180),
							onChange = function(): () end,
							isPresented = opened,
							onPresentedChange = function(value: boolean)
								assert(opened):set(value)
							end,
						}
					elseif kind == "Picker" then
						local options: StringPickerSpec = {
							style = "menu",
							selected = Compose.cell("ready"),
							isPresented = opened,
							options = {
								{ value = "ready", label = "Ready" },
								{ value = "review", label = "Review driver" },
							},
						}
						return UI.Picker(options)
					elseif kind == "DateTimePicker" then
						return UI.DateTimePicker {
							value = { year = 2026, month = 10, day = 15 },
							onChange = function(): () end,
							isPresented = opened,
							onPresentedChange = function(value: boolean)
								assert(opened):set(value)
							end,
						}
					elseif kind == "CollapsibleView" then
						return UI.CollapsibleView { label = "Review driver", expanded = opened, content = content }
					elseif kind == "RadialMenu" then
						local review: RadialAction = { id = "Review", label = "Review", onSelect = function(): () end }
						local confirm: RadialAction =
							{ id = "Confirm", label = "Confirm", onSelect = function(): () end }
						local items: { RadialItem } = { review, confirm }
						return UI.RadialMenu "RadialMenu" {
							label = "Race actions",
							isPresented = opened,
							items = items,
						}
					end
					local anchor = UI.Button { label = "Details", Position = UDim2.fromOffset(40, 100) }
					return UI.Popover {
						isPresented = opened,
						trigger = anchor,
						content = content,
						compact = "popover",
						maxWidth = 280,
						onPresentedChange = function(value: boolean)
							assert(opened):set(value)
						end,
					}
				end, { emulate = false, motionLevel = "normal", environment = { preferredTextSize = "Largest" } })
				local playerGui = game:GetService("Players").LocalPlayer.PlayerGui
				local function reference(name: string, insets: Enum.ScreenInsets): (ScreenGui, Frame)
					local screen = Instance.new("ScreenGui")
					screen.Name, screen.ScreenInsets = name, insets
					screen.ClipToDeviceSafeArea = false
					screen.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
					local frame = Instance.new("Frame")
					frame.BackgroundTransparency, frame.Size, frame.Parent = 1, UDim2.fromScale(1, 1), screen
					screen.Parent = playerGui
					return screen, frame
				end
				local full, viewport = reference("FullViewport", Enum.ScreenInsets.None)
				local core, safe = reference("CoreSafe", Enum.ScreenInsets.CoreUISafeInsets)
				local host = stage:FindFirstAncestorWhichIsA("ScreenGui")
				local clipped = assert(host).ClipToDeviceSafeArea
				assert(opened):set(true)
				t.settle(90)
				local layer = layerOf(stage)
				local catcher = t.maybe(t.find(assert(layer), "DismissTarget"), "TextButton")
				local scrim = t.maybe(t.find(assert(layer), "Scrim"), "ScrollingFrame")
				local panel = t.maybe(
					t.find(
						assert(layer),
						if kind == "Alert"
							then "AlertPanel"
							elseif kind == "Sheet" then "SheetPanel"
							elseif kind == "Menu" or kind == "Picker" then "MenuPanel"
							elseif kind == "DateTimePicker" then "CalendarSurface"
							elseif kind == "CollapsibleView" then "Expanded"
							elseif kind == "RadialMenu" then "RadialPanel"
							else "Panel"
					),
					"GuiObject"
				)
				t.check(
					"modal panel and scrim are presented",
					catcher ~= nil and panel ~= nil and t.visible(panel) == true
				)
				if catcher and panel then
					geometry.scrim(t, assert(scrim), viewport, safe, panel, kind == "Sheet")
					if kind == "Sheet" then
						local copy = t.maybe(t.find(panel, "Copy"), "TextLabel")
						local check: (string, boolean, unknown?) -> () = t.check
						check(
							"bottom sheet content stays inside core and device safe insets",
							copy ~= nil
								and copy.AbsolutePosition.Y >= safe.AbsolutePosition.Y - 1
								and copy.AbsolutePosition.Y + copy.AbsoluteSize.Y
									<= safe.AbsolutePosition.Y + safe.AbsoluteSize.Y + 1,
							copy and { copy.AbsolutePosition.Y, copy.AbsoluteSize.Y }
						)
					end
					t.check(
						"dismissal input stays inside safe bounds",
						catcher.AbsolutePosition.Y >= safe.AbsolutePosition.Y - 1
					)
					t.check(
						"fullscreen scrim blocks input without dismissing",
						scrim ~= nil and scrim.Active and not scrim:IsA("GuiButton")
					)
					t.check(
						"scrim can paint into device unsafe areas",
						assert(host).ScreenInsets == Enum.ScreenInsets.None or not host.ClipToDeviceSafeArea
					)
				end
				assert(opened):set(false)
				t.settle(60)
				t.check("closing restores device clipping policy", assert(host).ClipToDeviceSafeArea == clipped)
				full:Destroy()
				core:Destroy()
				t.cleanup()
			end,
		})
	end
end
return cases
