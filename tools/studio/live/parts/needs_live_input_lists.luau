--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local selectedName = Kit.selectedName
type MailRow = typeof(require("@repo/tools/typecheck/live").MailRow)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type IdReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").IdReadOnlyValue)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local function add<V>(
	id: string,
	contracts: { string },
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () },
	keepGallery: boolean?
)
	table.insert(cases, { id = id, contracts = contracts, setup = setup, steps = steps, keepGallery = keepGallery })
end

type Rect = { x: number, y: number, w: number, h: number, r: number, b: number }
export type RunContext = LiveTest

local function watchSelection(): ({ string }, RBXScriptConnection)
	local visited: { string } = {}
	return visited,
		GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			local selected = GuiService.SelectedObject
			table.insert(visited, if selected then selected.Name else "nil")
		end)
end

local function t_visible(node: Instance): boolean
	local current: Instance? = node
	while current and current:IsA("GuiObject") do
		if not current.Visible then
			return false
		end
		current = current.Parent
	end
	return true
end

local function rows(count: number): { { id: string } }
	local list = {}
	for index = 1, count do
		list[index] = { id = tostring(index) }
	end
	return list
end

add("list-keyboard-and-dpad", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return UI.VirtualList "List" {
			from = rows(100),
			key = "id",
			itemSize = 40,
			Size = UDim2.fromOffset(300, 200),
			render = function(current: IdReadOnlyValue): GuiObject
				return UI.Button {
					Name = function(use: Use): string
						return "Row" .. use(current).id
					end,
					label = function(use: Use): string
						return "Row " .. use(current).id
					end,
					Size = UDim2.fromScale(1, 1),
				}
			end,
		}
	end, { frames = 12 })
	value.list = t.get(stage, "List", "ScrollingFrame")
	GuiService.SelectedObject = t.get(stage, "Row1", "TextButton")
	t.check("row 1 selected at the start", selectedName() == "Row1", selectedName())
	return value
end, {
	afterDown = function(t)
		t.check("the first Down selects row 2", selectedName() == "Row2", selectedName())
	end,
	afterDpad = function(t)
		t.check("a second Down selects row 3", selectedName() == "Row3", selectedName())
	end,
	afterPast = function(t: LiveTest, value: { list: ScrollingFrame })
		local name = selectedName()
		local row = tonumber(string.match(name, "%d+")) or 0
		t.note("selected after moving past the band", name)
		t.check("eight Down inputs reach row 9", row == 9, name)
		local selected = GuiService.SelectedObject
		local r = selected and t.rect(selected)
		local top = value.list.AbsolutePosition.Y
		local bottom = top + value.list.AbsoluteWindowSize.Y
		t.check(
			"the canvas moves to keep the selected row fully visible",
			value.list.CanvasPosition.Y > 0 and r ~= nil and r.y >= top - 0.5 and r.b <= bottom + 0.5,
			{ row = r, window = { top, bottom }, canvas = value.list.CanvasPosition }
		)
	end,
})

add("scroll-into-view-by-gamepad", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local children: { Child } = {
			Host.UIListLayout { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder },
		}
		for index = 1, 20 do
			table.insert(children, UI.Button { Name = "Item" .. index, label = "Item " .. index, LayoutOrder = index })
		end
		return Host.ScrollingFrame "Plain" {
			Size = UDim2.fromOffset(300, 200),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			table.unpack(children),
		}
	end, { frames = 12 })
	value.frame = t.find(stage, "Plain")
	GuiService.SelectedObject = t.get(stage, "Item1", "TextButton")
	return value
end, {
	afterDpad = function(t, value)
		local selected = GuiService.SelectedObject
		if not selected then
			t.check("an item is selected", false)
			return
		end
		local s, f = t.rect(selected), t.rect(value.frame)
		t.note("selected", selected.Name)
		t.check(
			"selection moved below the first band",
			(tonumber(string.match(selected.Name, "%d+")) or 0) >= 5,
			selected.Name
		)
		t.check(
			"canvas moved",
			t.as(value.frame, "ScrollingFrame").CanvasPosition.Y > 0,
			t.as(value.frame, "ScrollingFrame").CanvasPosition
		)
		t.check(
			"selected item is fully visible",
			s.y >= f.y - 0.5 and s.b <= f.b + 0.5,
			{ item = { s.y, s.b }, frame = { f.y, f.b } }
		)
	end,
})

add("sidebar-dpad-to-collections", {}, function(t)
	local api = assert(workspace:WaitForChild("FacetShowcaseAPI"))
	local shown = t.invoke(api, "show", "all-controls")
	if type(shown) == "table" and shown.panel ~= "demos" then
		t.invoke(api, "panel", "demos")
	end
	local currentReport = t.invoke(api, "report")
	t.check("the Demos panel is open", currentReport.panel == "demos")
	t.settle(10)
	local gui = (Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):WaitForChild("FacetGallery")
	local tabs = gui:FindFirstChild("DemoList", true)
	local tab = (tabs and tabs:FindFirstChild("Demo-all-controls", true)) :: GuiObject?
	t.check("all-controls tab found", tab ~= nil)
	GuiService.SelectedObject = tab
	t.settle(2)
	t.check("all-controls tab selected", selectedName() == "Demo-all-controls", selectedName())
	local peer = tabs and tabs:FindFirstChild("Demo-collections", true)
	local across = tab ~= nil
		and peer ~= nil
		and (peer :: GuiObject).AbsolutePosition.X > tab.AbsolutePosition.X + tab.AbsoluteSize.X / 2
	t.note("demo strip axis", if across then "horizontal: press DPadRight" else "vertical: press DPadDown")
	return { across = across }
end, {
	afterDown = function(t)
		t.check("one DPadDown selects the collections tab", selectedName() == "Demo-collections", selectedName())
		GuiService.SelectedObject = nil
	end,
	afterRight = function(t)
		t.check(
			"one DPadRight along the demo strip selects the collections tab",
			selectedName() == "Demo-collections",
			selectedName()
		)
		GuiService.SelectedObject = nil
	end,
}, true)

add("power-off-traversal", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		value.built = t.scenario("inherited_subtree").build(t.context(UI, Host, Compose, env))
		return value.built.screen()
	end, { frames = 12 })
	value.stage = stage
	value.built.live:set(false)
	t.settle(6)
	GuiService.SelectedObject = t.get(stage, "PowerToggle", "GuiObject")
	t.settle(2)
	value.visited, value.connection = watchSelection()
	return value
end, {
	afterDpad = function(t, value)
		local visited = table.clone(value.visited)
		t.note("DPadDown visits", visited)
		t.check(
			"DPadDown never selects Go or InnerGo",
			not table.find(visited, "Go") and not table.find(visited, "InnerGo"),
			visited
		)
		t.check("DPadDown reaches After", table.find(visited, "After") ~= nil, visited)
		table.clear(value.visited)
		GuiService.SelectedObject = t.get(value.stage, "PowerToggle", "GuiObject")
		t.settle(2)
		table.clear(value.visited)
	end,
	afterTab = function(t, value)
		local visited = table.clone(value.visited)
		t.note("Tab visits", visited)
		t.check(
			"Tab never selects Go or InnerGo",
			not table.find(visited, "Go") and not table.find(visited, "InnerGo"),
			visited
		)
		t.note("Tab reaches After", table.find(visited, "After") ~= nil)
		value.connection:Disconnect()
		GuiService.SelectedObject = nil
	end,
})

add("touch-drag-scrolls-reorderable-list", {}, function(t)
	local value = { reorders = 0 }
	local stage = t.mount(function(UI: FacetControls)
		return UI.VirtualList "Sortable" {
			from = rows(50),
			key = "id",
			itemSize = 44,
			reorderable = true,
			onReorder = function()
				value.reorders += 1
			end,
			Size = UDim2.fromOffset(320, 220),
			render = function(current: IdReadOnlyValue)
				return UI.Text {
					Name = "Cell" .. current:peek().id,
					text = "Row " .. current:peek().id,
					Size = UDim2.fromScale(1, 1),
				}
			end,
		}
	end, { frames = 12 })
	value.list = t.find(stage, "Sortable")
	local cell = t.maybe(t.find(stage, "Cell3"), "GuiBase2d")
	t.note("drag start", cell and cell.AbsolutePosition + cell.AbsoluteSize / 2)
	t.note("touch", t.environment.touch)
	return value
end, {
	afterDrag = function(t, value)
		t.check("the list scrolled", value.list.CanvasPosition.Y > 0, value.list.CanvasPosition)
		t.check("no reorder request", value.reorders == 0, value.reorders)
	end,
})

add("mail-swipe-and-tap", {}, function(t)
	local value = {}
	local demo = t.scenario("collection_demo")
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		local seed: { MailRow } = {}
		for index = 1, 6 do
			seed[index] = {
				id = "m" .. index,
				from = "Sender " .. index,
				subject = "Subject " .. index,
				preview = "Preview " .. index,
				read = false,
				flagged = false,
			}
		end
		value.built = demo(t.context(UI, Host, Compose, env), {
			name = "Mail_list",
			title = "Mail",
			rows = seed,
			count = 6,
			actions = true,
			mail = true,
			list = true,
		})
		return value.built.screen()
	end, { frames = 16 })
	value.stage = stage
	return value
end, {
	afterSwipe = function(t, value)
		local row = t.find(value.stage, "Row_m1")
		local tray = row and row:FindFirstChild("trailing")
		t.check(
			"the trailing tray of m1 opened",
			tray ~= nil and t.as(tray, "GuiBase2d").AbsoluteSize.X > 0,
			tray and t.as(tray, "GuiBase2d").AbsoluteSize
		)
	end,
	afterTap = function(t, value)
		local read = value.built.report().read
		t.check("a tap on m5 marks it read", read.m5 == true, read)
	end,
})

add("tray-grows-with-text-size", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local trailingActions: { RowAction } = {
			{
				id = "delete",
				label = "Delete",
				role = "destructive",
				onActivate = function() end,
			},
		}
		return UI.RowActions "Row" {
			content = UI.Text { text = "Message", Size = UDim2.fromScale(1, 1) },
			open = Compose.cell("trailing" :: "leading" | "trailing" | nil),
			onOpenChange = function() end,
			trailing = trailingActions,
			Size = UDim2.fromOffset(360, 56),
		}
	end, { frames = 12 })
	value.tray = t.get(stage, "trailing", "GuiObject")
	value.before = t.as(value.tray, "GuiBase2d").AbsoluteSize.X
	value.size = t.environment.preferredTextSize
	t.note("tray width before", value.before)
	return value
end, {
	afterChange = function(t: LiveTest, value: { tray: GuiObject, before: number, size: string })
		local label: TextLabel | TextButton | nil = nil
		for _, node in value.tray:GetDescendants() do
			if (node:IsA("TextLabel") or node:IsA("TextButton")) and node.Text ~= "" then
				label = node
			end
		end
		local width = value.tray.AbsoluteSize.X
		t.note("text size", { before = value.size, after = tostring(GuiService.PreferredTextSize) })
		t.note("tray width after", width)
		t.check("tray is at least the label width plus 32", label ~= nil and width >= label.TextBounds.X + 32 - 0.5, {
			width = width,
			label = label and label.TextBounds,
		})
		t.check("tray width followed the text size", width ~= value.before, { before = value.before, after = width })
	end,
})

return { cases = cases, t_visible = t_visible, watchSelection = watchSelection }
