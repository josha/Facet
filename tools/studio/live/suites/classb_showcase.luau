--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local Rails = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_showcase_rails)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local monitors = Rails.monitors
local selectableIn = Rails.selectableIn
local cases: { Case } = Kit.joined({ Rails.cases })

local add = Kit.add(cases)

local interactive = Kit.interactive(cases)

local function endDevice(t: LiveTest)
	pcall(function()
		game:GetService("StudioDeviceSimulatorService"):StopSimulationAsync()
	end)
	t.settle(30)
end

local function buttonNamed(root: Instance, name: string): GuiButton?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiButton") then
			return node
		end
	end
	return nil
end

add("vm-card-expansion-paints-before-it-finishes", {}, function(t)
	endDevice(t)
	local value = monitors(t, nil, "Discover", { motionLevel = "normal" })
	local card = t.as(t.find(value.stage, "Game_1"), "Frame")
	local body = t.as(t.find(card, "Body"), "TextButton")
	local gui = assert(value.stage:FindFirstAncestorWhichIsA("LayerCollector"))
	local samples = {}
	local closing = false
	local connection = game:GetService("RunService").PreRender:Connect(function()
		local panel = gui:FindFirstChild("AlertPanel", true)
		if panel and panel:IsA("GuiObject") then
			local painted = true
			local at: Instance? = panel
			while at and at ~= gui do
				if at:IsA("GuiObject") then
					painted = painted and at.Visible
					if at:IsA("CanvasGroup") then
						painted = painted and at.GroupTransparency < 1
					end
					local gradient = at:FindFirstChildWhichIsA("UIGradient")
					if gradient and gradient.Enabled then
						local masked = true
						for _, point in gradient.Transparency.Keypoints do
							masked = masked and point.Value >= 1
						end
						painted = painted and not masked
					end
				end
				at = at.Parent
			end
			table.insert(samples, { width = panel.AbsoluteSize.X, painted = painted, closing = closing })
		end
	end)
	local virtual = game:GetService("UserInputService"):CreateVirtualInput()
	assert(virtual:IsA("VirtualInput"))
	local function click(node: GuiObject)
		local at = node.AbsolutePosition + node.AbsoluteSize / 2 + GuiService:GetGuiInset()
		virtual:SendMousePosition(at)
		t.settle(2)
		virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, true)
		t.settle(2)
		virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, false)
	end
	local sourceWidth = card.AbsoluteSize.X
	click(body)
	t.settle(45)
	local panel = gui:FindFirstChild("AlertPanel", true)
	t.check("tapping the card opens its detail", panel ~= nil)
	local growing, shrinking = 0, 0
	if panel and panel:IsA("GuiObject") then
		local destination = panel.AbsoluteSize.X
		for _, sample in samples do
			if sample.painted and sample.width > sourceWidth + 2 and sample.width < destination - 2 then
				growing += 1
			end
		end
		closing = true
		click(assert(buttonNamed(panel, "close")))
		t.settle(30)
		for _, sample in samples do
			if
				sample.closing
				and sample.painted
				and sample.width > sourceWidth + 2
				and sample.width < destination - 2
			then
				shrinking += 1
			end
		end
		t.check("closing releases the detail", gui:FindFirstChild("AlertPanel", true) == nil)
	end
	connection:Disconnect()
	t.attach("card-motion.json", samples)
	t.check("the expansion paints intermediate rectangles", growing > 0, growing)
	t.check("the return paints intermediate rectangles", shrinking > 0, shrinking)
	t.cleanup()
end)

add("vm-detail-information-scrolls", {}, function(t)
	for _, size in { Vector2.new(920, 640), Vector2.new(393, 852), Vector2.new(1920, 1080) } do
		local where = `{size.X}x{size.Y}`
		local viewport = if size.X == 1920
			then workspace.CurrentCamera.ViewportSize
			else t.device({ device = "generic_handheld_720", width = size.X, height = size.Y })
		t.note(`{where} viewport`, viewport)
		local value = monitors(t, nil, "Discover")
		local item = value.model.catalog.items:peek()[1]
		value.model.selectGame(item)
		t.settle(40)
		local gui = value.stage:FindFirstAncestorWhichIsA("LayerCollector")
		local details = gui and visibleNamed(t, gui, "GameDetails")
		t.check(`{where} the detail opens`, details ~= nil)
		if details then
			local panel = t.maybe(details:FindFirstAncestor("AlertPanel"), "Frame")
			local scroller = t.maybe(details:FindFirstAncestorWhichIsA("ScrollingFrame"), "ScrollingFrame")
			t.check(`{where} the detail content is in a scroller in the panel`, scroller ~= nil and panel ~= nil)
			if scroller and panel then
				t.inside(`{where} the panel is inside the screen`, panel, assert(gui), 1)
				t.inside(`{where} the scroller is inside the panel`, scroller, panel, 1)
				local window = scroller.AbsoluteWindowSize
				local canvas = scroller.AbsoluteCanvasSize
				t.note(`{where} panel, window and canvas`, { t.rect(panel), window, canvas })
				t.check(
					`{where} the canvas holds the whole detail`,
					canvas.Y + 1 >= details.AbsoluteSize.Y,
					{ canvas = canvas.Y, details = details.AbsoluteSize.Y }
				)
				scroller.CanvasPosition = Vector2.new(0, math.max(0, canvas.Y - window.Y))
				t.settle(10)
				local frame = {
					x = scroller.AbsolutePosition.X,
					y = scroller.AbsolutePosition.Y,
					r = scroller.AbsolutePosition.X + window.X,
					b = scroller.AbsolutePosition.Y + window.Y,
				}
				for _, name in { "Sparkline", "DetailsTabs" } do
					local node = visibleNamed(t, details, name)
					t.check(`{where} {name} exists`, node ~= nil)
					if node then
						t.inside(`{where} {name} is inside the scroller window at the scroll end`, node, frame, 1)
					end
				end
				local found = t.offenders(details, panel)
				t.check(`{where} nothing in the detail crosses the panel sides`, #found.lateral == 0, found.lateral)
			end
		end
		t.cleanup()
		endDevice(t)
	end
end)

local function tabButton(t: LiveTest, root: Instance, id: string): GuiButton?
	for _, node in root:GetDescendants() do
		if node.Name == id and node:IsA("GuiButton") and t.visible(node) and t.clipped(node) ~= nil then
			return node
		end
	end
	return nil
end

local function clipCheck(t: LiveTest, name: string, node: GuiObject, stage: Frame): number
	local hosts = 0
	local at = node.Parent
	local seen = t.rect(node)
	while at and at:IsA("GuiObject") do
		if at.ClipsDescendants or at:IsA("ScrollingFrame") then
			if at:IsA("ScrollingFrame") then
				hosts += 1
			end
			t.inside(`{name} inside {at.Name}`, seen, at, 0.5)
		end
		at = at.Parent
	end
	t.inside(`{name} inside the screen`, seen, stage, 0.5)
	return hosts
end

interactive("showcase-rail-tail-inside-clips", {}, function(t)
	local value = {}
	local stage, built = t.openScenario("all_controls", { size = Vector2.new(390, 700), frames = 30 })
	value.stage, value.built = stage, built
	local actions = tabButton(t, stage, "actions")
	t.check("the Actions category is a selection stop", actions ~= nil)
	GuiService.SelectedObject = actions
	t.settle(4)
	return value
end, {
	afterReturnActions = function(t, value)
		t.settle(30)
		t.check(
			"Return opens Actions",
			value.built.report().selected.Categories == "actions",
			value.built.report().selected
		)
		GuiService.SelectedObject = tabButton(t, value.stage, "recipes")
		t.settle(4)
		t.check("the Recipes tab takes the selection", selectedName() == "recipes", selectedName())
	end,
	afterReturnRecipes = function(t, value)
		t.settle(30)
		t.check("Return opens Recipes", value.built.report().active == "recipes", value.built.report().active)
		local rail = visibleNamed(t, value.stage, "RailChips")
		value.rail = rail
		GuiService.SelectedObject = rail and selectableIn(assert(t.find(rail, "Ghost Lap")))
		t.settle(10)
		t.check("Ghost Lap takes the selection", selectedName() == "Ghost Lap", selectedName())
	end,
	afterRight = function(t, value)
		t.settle(10)
		local target = GuiService.SelectedObject
		t.check("Right selects Custom Rules", selectedName() == "Custom Rules", selectedName())
		if target then
			local hosts = clipCheck(t, "Custom Rules", target, value.stage)
			t.note("scroll hosts around Custom Rules", hosts)
			t.check("Custom Rules sits in nested scroll hosts", hosts >= 2, hosts)
			t.note("Custom Rules rect", t.rect(target))
		end
	end,
	afterReturnChip = function(t, value)
		t.settle(6)
		local example = value.built.report().example
		t.check(
			"Return selects Custom Rules",
			example ~= nil and example.railSelected["Custom Rules"] == true,
			example and example.railSelected
		)
		GuiService.SelectedObject = nil
	end,
})

interactive("inner-tabs-widen-to-engine-words", {}, function(t)
	local value = {}
	local stage, built = t.openScenario("all_controls", { size = Vector2.new(1500, 740), frames = 30 })
	value.stage, value.built = stage, built
	GuiService.SelectedObject = tabButton(t, stage, "actions")
	t.settle(4)
	t.check("the Actions category takes the selection", selectedName() == "actions", selectedName())
	return value
end, {
	afterReturn = function(t, value)
		t.settle(40)
		t.check(
			"Return opens Actions",
			value.built.report().selected.Categories == "actions",
			value.built.report().selected
		)
		for id, word in
			{ buttons = "Buttons", recipes = "Recipes", menus = "Menus", sheets = "Sheets", help = "Help" } :: { [string]: string }
		do
			local button = tabButton(t, value.stage, id)
			t.check(`{word} tab shows`, button ~= nil)
			if button then
				local label = button:FindFirstChild("Label", true)
				local text = if label and label:IsA("TextLabel") then label else button
				t.check(
					`{word} shows its whole word`,
					text.ContentText == word and text.TextBounds.X <= text.AbsoluteSize.X + 0.5,
					{ text.ContentText, text.TextBounds, text.AbsoluteSize }
				)
				t.check(
					`{word} tab is wider than its engine words plus padding`,
					button.AbsoluteSize.X >= text.TextBounds.X + 24 - 0.5,
					{ button = button.AbsoluteSize.X, words = text.TextBounds.X }
				)
			end
		end
		GuiService.SelectedObject = nil
	end,
})

local overlayCase: Case = {
	id = "showcase-outside-dismiss",
	contracts = {},
	keepGallery = true,
	run = function(t: LiveTest)
		local api = assert(workspace:WaitForChild("FacetShowcaseAPI"))
		local playerGui = game:GetService("Players").LocalPlayer.PlayerGui
		local input = game:GetService("UserInputService")
		local virtual = input:CreateVirtualInput()
		assert(virtual:IsA("VirtualInput"))
		local inset = GuiService:GetGuiInset()
		if input.TouchEnabled and not input.MouseEnabled then
			local shield = Instance.new("ScreenGui")
			shield.DisplayOrder, shield.IgnoreGuiInset = 10000, true
			local pad = Instance.new("TextButton")
			pad.Size, pad.BackgroundTransparency, pad.Text = UDim2.fromScale(1, 1), 1, ""
			pad.Parent, shield.Parent = shield, playerGui
			t.settle(2)
			local seen: Vector3? = nil
			local connection = input.InputBegan:Connect(function(event)
				if event.UserInputType == Enum.UserInputType.Touch then
					seen = event.Position
				end
			end)
			local probe = workspace.CurrentCamera.ViewportSize / 2 + inset
			virtual:SendMousePosition(probe)
			virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, true)
			t.settle(2)
			virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, false)
			t.settle(2)
			connection:Disconnect()
			shield:Destroy()
			local observed = assert(seen, "Touch calibration needs a native Touch event")
			inset = probe - Vector2.new(observed.X, observed.Y)
			t.note("touch calibration inset", inset)
		end
		local function click(point: Vector2)
			local at = point + inset
			local delivered = ""
			local connection = input.InputBegan:Connect(function(event)
				delivered = event.UserInputType.Name
			end)
			virtual:SendMousePosition(at)
			t.settle(2)
			virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, true)
			t.settle(2)
			virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, false)
			t.settle(30)
			connection:Disconnect()
			t.note("delivered input", delivered)
		end
		for _, section in { "demos", "settings" } do
			t.invoke(api, "panel", section)
			t.settle(40)
			local panel = t.maybe(t.find(playerGui, "Expanded"), "Frame")
			t.check(section .. " opens", panel ~= nil)
			if not panel then
				continue
			end
			local at, size = panel.AbsolutePosition, panel.AbsoluteSize
			click(Vector2.new(at.X + size.X - 4, at.Y + size.Y / 2))
			t.check(section .. " stays open inside", t.find(playerGui, "Expanded") == panel)
			local outside = Vector2.new(at.X + size.X + 1, at.Y + math.min(100, size.Y / 2))
			local hits = playerGui:GetGuiObjectsAtPosition(outside.X, outside.Y)
			local names = {}
			for _, hit in hits do
				table.insert(names, hit:GetFullName())
			end
			t.note(section .. " outside hit targets", names)
			click(outside)
			t.check(section .. " closes outside", t.find(playerGui, "Expanded") == nil)
			local state = t.invoke(api, "report")
			if type(state) == "table" and state.panel then
				t.invoke(api, "panel")
			end
			t.settle(30)
		end
	end,
}
table.insert(cases, overlayCase)

return cases
