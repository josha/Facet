--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local Lists = require(game:GetService("ReplicatedStorage").FacetLive.parts.needs_live_input_lists)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type RunContext = Lists.RunContext

local watchSelection = Lists.watchSelection
local t_visible = Lists.t_visible
local cases: { Case } = {}

local function register(case: Case)
	table.insert(cases, case)
end

local function add<V>(
	id: string,
	contracts: { string },
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () },
	keepGallery: boolean?
)
	table.insert(cases, { id = id, contracts = contracts, setup = setup, steps = steps, keepGallery = keepGallery })
end

type Built = (() -> Instance) | { screen: () -> Instance }
type Mount = index<LiveTest, "mount">

local function within(node: Instance?, ancestor: Instance?): boolean
	return node ~= nil and ancestor ~= nil and (node == ancestor or node:IsDescendantOf(ancestor))
end
type ModalState = {
	sheet: BooleanCell,
	alert: BooleanCell,
	visited: { string },
	panel: GuiObject?,
	stage: Instance,
	gui: LayerCollector?,
	connection: RBXScriptConnection?,
}
type StepContext = LiveTest

local function modalFixture(mount: Mount, withSheet: boolean, actions: { AlertAction }): ModalState
	local sheet: BooleanCell?
	local alert: BooleanCell?
	local stage = mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		sheet = Compose.cell(withSheet)
		alert = Compose.cell(not withSheet)
		return Host.Frame "Base" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
			UI.Button "Background" { label = "Background", LayoutOrder = 1 },
			UI.Button "Background2" { label = "Background two", LayoutOrder = 2 },
			UI.Sheet {
				isPresented = sheet,
				detent = Compose.cell("medium"),
				title = "Loadout",
				content = function(): Instance
					return Host.Frame "SheetList" {
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						BackgroundTransparency = 1,
						Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
						UI.Button "First" { label = "First", LayoutOrder = 1 },
						UI.Button "Second" { label = "Second", LayoutOrder = 2 },
						UI.Button "Third" { label = "Third", LayoutOrder = 3 },
					}
				end,
			},
			UI.Alert { isPresented = alert, title = "Leave the match?", actions = actions },
		}
	end, { frames = 14 })
	local value: ModalState = {
		sheet = assert(sheet),
		alert = assert(alert),
		visited = {},
		stage = stage,
		gui = stage:FindFirstAncestorWhichIsA("LayerCollector"),
	}
	value.visited, value.connection = watchSelection()
	return value
end

local function panelOf(value: { read gui: LayerCollector? }): GuiObject?
	for _, name in { "AlertPanel", "SheetPanel" } do
		for _, node in assert(value.gui):GetDescendants() do
			if node.Name == name and node:IsA("GuiObject") and t_visible(node) then
				return node
			end
		end
	end
	return nil
end

register({
	id = "sheet-traps-and-orders-selection",
	contracts = {},
	setup = function(t: RunContext)
		local value = modalFixture(t.mount, false, { { id = "ok", label = "OK" } })
		value.alert:set(false)
		t.settle(6)
		GuiService.SelectedObject = t.get(value.stage, "Background", "GuiObject")
		t.settle(4)
		value.sheet:set(true)
		t.settle(20)
		value.panel = panelOf(value)
		t.note("selection after present", selectedName())
		t.check(
			"presenting the sheet selects the first selectable in document order",
			selectedName() == "Grabber",
			selectedName()
		)
		table.clear(value.visited)
		return value
	end,
	steps = {
		afterDown = function(t: StepContext, value: ModalState)
			t.note("Down visits", table.clone(value.visited))
			local stops = {}
			for _, name in value.visited do
				local node = value.panel and value.panel:FindFirstChild(name, true)
				if not (node and node:IsA("ScrollingFrame")) then
					table.insert(stops, name)
				end
			end
			t.note("Down stops without scroll containers", stops)
			local handle = value.panel and value.panel:FindFirstChild("DragHandle", true)
			t.check(
				"the drag handle is a passive frame",
				handle ~= nil and handle:IsA("Frame") and not handle.Selectable
			)
			local close = value.panel and value.panel:FindFirstChild("Close", true)
			t.check("the docked sheet hides its duplicate Close command", close ~= nil and not t_visible(close))
			t.check(
				"Down walks the sheet controls in document order",
				table.concat(stops, ",") == "First,Second,Third",
				value.visited
			)
			t.check("Down stops at Third", selectedName() == "Third", selectedName())
			table.clear(value.visited)
		end,
		afterAll = function(t: StepContext, value: ModalState)
			local outside = {}
			for _, name in value.visited do
				if name == "Background" or name == "Background2" then
					table.insert(outside, name)
				end
			end
			t.note("four-direction visits", table.clone(value.visited))
			t.check(
				"selection never leaves the sheet",
				#outside == 0 and within(GuiService.SelectedObject, value.panel),
				{
					outside = outside,
					now = selectedName(),
				}
			)
			table.clear(value.visited)
		end,
		afterBack = function(t: StepContext, value: ModalState)
			t.check("ButtonB dismisses the sheet", value.sheet:peek() == false, value.sheet:peek())
			t.check(
				"Back returns the selection to the control that held it",
				selectedName() == "Background",
				selectedName()
			)
			assert(value.connection):Disconnect()
			GuiService.SelectedObject = nil
		end,
	},
})

register({
	id = "alert-selection-stays-inside",
	contracts = {},
	setup = function(t: RunContext)
		local value = modalFixture(t.mount, true, {
			{ id = "stay", label = "Stay", role = "cancel" :: "cancel" },
			{ id = "save", label = "Save and leave" },
			{ id = "leave", label = "Leave without saving", role = "destructive" :: "destructive" },
		})
		GuiService.SelectedObject = t.get(value.stage, "Background", "TextButton")
		t.settle(6)
		value.alert:set(true)
		t.settle(10)
		value.sheet:set(false)
		t.settle(10)
		value.panel = panelOf(value)
		t.check(
			"the alert is on top after the covered sheet leaves",
			value.panel ~= nil and value.panel.Name == "AlertPanel",
			value.panel and value.panel.Name
		)
		t.check("selection starts in the alert", within(GuiService.SelectedObject, value.panel), selectedName())
		t.note("initial alert selection", selectedName())
		table.clear(value.visited)
		return value
	end,
	steps = {
		afterDown = function(t: StepContext, value: ModalState)
			t.note("Down visits", table.clone(value.visited))
			t.check("Down at the last action stays on Stay", selectedName() == "stay", value.visited)
			t.check("two Downs stay inside the alert", within(GuiService.SelectedObject, value.panel), selectedName())
			table.clear(value.visited)
		end,
		afterUp = function(t: StepContext, value: ModalState)
			t.note("Up visits", table.clone(value.visited))
			t.check(
				"the first Up from Stay reaches the stacked destructive action",
				value.visited[1] == "leave",
				value.visited
			)
			t.check(
				"Up walks the stacked actions and stops at the top action",
				table.concat(value.visited, ",") == "leave,save" and selectedName() == "save",
				value.visited
			)
			t.check("Up stays inside the alert", within(GuiService.SelectedObject, value.panel), selectedName())
			table.clear(value.visited)
		end,
		afterActivate = function(t: StepContext, value: ModalState)
			t.check("ButtonA on an alert action closes the alert", value.alert:peek() == false, value.alert:peek())
			t.check("the selection returns to the control that held it", selectedName() == "Background", selectedName())
			assert(value.connection):Disconnect()
			GuiService.SelectedObject = nil
		end,
	},
})

add("confirm-dialog-left-right", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		local ctx = t.context(UI, Host, Compose, env)
		ctx.load = (function() end) :: never
		local folder = game:GetService("ReplicatedStorage"):WaitForChild("FacetExamples")
		local built: Built = (
			require :: (Instance) -> typeof(require("@repo/examples/gallery/examples/04_confirm_dialog"))
		)(folder:WaitForChild("04_confirm_dialog")).build(ctx)
		value.built = built
		return if type(built) == "function" then built() else built.screen()
	end, { frames = 14 })
	value.stage = stage
	value.gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	value.visited, value.connection = watchSelection()
	t.note("delete button", t.find(stage, "Delete") and t.get(stage, "Delete", "TextButton"):GetFullName())
	return value
end, {
	afterOpen = function(t, value)
		local cancel = nil
		for _, node in value.gui:GetDescendants() do
			if node.Name == "Cancel" and node:IsA("GuiButton") and t_visible(node) then
				cancel = node
			end
		end
		t.check("the dialog shows Cancel", cancel ~= nil)
		GuiService.SelectedObject = cancel
		value.cancel = cancel
		table.clear(value.visited)
	end,
	afterRight = function(t, value)
		t.check("Right selects Confirm", selectedName() == "Confirm", value.visited)
	end,
	afterLeft = function(t, value)
		t.check("Left selects Cancel", selectedName() == "Cancel", value.visited)
	end,
	afterBack = function(t, value)
		local open = false
		for _, node in value.gui:GetDescendants() do
			if node.Name == "Cancel" and node:IsA("GuiButton") and t_visible(node) then
				open = true
			end
		end
		t.check("ButtonB dismisses the dialog", not open)
		t.check("Back returns the selection to Delete", selectedName() == "Delete", selectedName())
		value.connection:Disconnect()
		GuiService.SelectedObject = nil
	end,
})

add("return-and-space-activate-once", {}, function(t)
	local value = { count = 0 }
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		value.enabled = Compose.cell(true)
		return UI.Button "Counter" {
			label = "Count",
			enabled = value.enabled,
			onActivate = function()
				value.count += 1
			end,
		}
	end, { frames = 10 })
	value.button = t.find(stage, "Counter")
	GuiService.SelectedObject = t.as(value.button, "TextButton")
	return value
end, {
	afterReturn = function(t, value)
		t.check("Return activates once", value.count == 1, value.count)
	end,
	afterSpace = function(t, value)
		t.check("Space activates once more", value.count == 2, value.count)
		value.enabled:set(false)
		t.settle(4)
		t.check("a disabled Button is not selectable", value.button.Selectable == false, value.button.Selectable)
		GuiService.SelectedObject = value.button
	end,
	afterDisabled = function(t, value)
		t.check("a disabled Button ignores Return and Space", value.count == 2, value.count)
		GuiService.SelectedObject = nil
	end,
})

add("shift-return-opens-row-menu", {}, function(t)
	local value = { count = 0 }
	local stage = t.mount(function(UI: FacetControls)
		local trailingActions: { RowAction } = {
			{ id = "delete", label = "Delete", role = "destructive", onActivate = function() end },
		}
		return UI.RowActions "Row" {
			content = UI.Button "Content" {
				label = "Message",
				Size = UDim2.fromScale(1, 1),
				onActivate = function()
					value.count += 1
				end,
			},
			trailing = trailingActions,
			Size = UDim2.fromOffset(360, 56),
		}
	end, { frames = 10 })
	value.stage = stage
	local content
	for _, node in stage:GetDescendants() do
		if node.Name == "Content" and node:IsA("GuiButton") then
			content = node
		end
	end
	GuiService.SelectedObject = content
	t.check(
		"the row content button is selected",
		GuiService.SelectedObject == content and content ~= nil,
		selectedName()
	)
	return value
end, {
	afterShiftReturn = function(t, value)
		local menu = nil
		for _, node in value.stage.Parent:GetDescendants() do
			if node.Name == "MenuPanel" and node:IsA("GuiObject") and t_visible(node) then
				menu = node
			end
		end
		t.check("Shift+Return opens the row actions menu", menu ~= nil)
		t.check("Shift+Return does not activate the content", value.count == 0, value.count)
	end,
	afterReturn = function(t, value)
		t.check("Return activates the content once", value.count == 1, value.count)
		GuiService.SelectedObject = nil
	end,
})

add("skinned-part-hover-state", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Column" {
			Size = UDim2.fromOffset(360, 300),
			BackgroundTransparency = 1,
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12) },
			UI.Toggle "Toggle" { value = Compose.cell(false), label = "On", LayoutOrder = 1 },
			UI.Stepper "Stepper" { value = Compose.cell(2), min = 0, max = 5, LayoutOrder = 2 },
			UI.Slider "Slider" { value = Compose.cell(0.5), LayoutOrder = 3 },
		}
	end, { frames = 10 })
	value.stage = stage
	value.parts = {
		Indicator = t.find(assert(t.find(stage, "Toggle")), "Indicator"),
		Stepper = t.find(stage, "Stepper"),
		Thumb = t.find(assert(t.find(stage, "Slider")), "Thumb"),
	}
	local paths = {}
	for name, node in value.parts :: { [string]: Instance? } do
		paths[name] = node and node:GetFullName()
	end
	t.note("parts", paths)
	return value
end, {
	hoverIndicator = function(t, value)
		local node = value.parts.Indicator
		t.note("Indicator state on hover", node and tostring(node.GuiState))
		t.check(
			"Indicator enters Hover",
			node ~= nil and node.GuiState == Enum.GuiState.Hover,
			node and tostring(node.GuiState)
		)
	end,
	hoverStepper = function(t, value)
		local node = value.parts.Stepper
		t.check(
			"Stepper root enters Hover",
			node ~= nil and node.GuiState == Enum.GuiState.Hover,
			node and tostring(node.GuiState)
		)
	end,
	hoverThumb = function(t, value)
		local node = value.parts.Thumb
		t.check(
			"Slider Thumb enters Hover",
			node ~= nil and node.GuiState == Enum.GuiState.Hover,
			node and tostring(node.GuiState)
		)
	end,
})

return { cases = cases, modalFixture = modalFixture, panelOf = panelOf, within = within }
