--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local visibleNamed = Kit.visibleNamed
local layerOf = Kit.layerOf
type DeviceOptions = typeof(require("@repo/tools/typecheck/live").DeviceOptions)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type DialogAction = typeof(require("@repo/tools/typecheck/aliases").DialogAction)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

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

local function box(x: number, y: number, r: number, b: number)
	return { x = x, y = y, w = r - x, h = b - y, r = r, b = b }
end

local function shrink(rect: LiveRect, left: number, top: number, right: number, bottom: number)
	return box(rect.x + left, rect.y + top, rect.r - right, rect.b - bottom)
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

local function numberOf(node: Instance, property: string): number
	local value = styled(node, property)
	assert(type(value) == "number", `{node.Name} {property} is not a number`)
	return value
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

return {
	cases = cases,
	copyFits = copyFits,
	device = device,
	longContent = longContent,
	longDialog = longDialog,
	numberOf = numberOf,
	shrink = shrink,
	styled = styled,
	whole = whole,
}
