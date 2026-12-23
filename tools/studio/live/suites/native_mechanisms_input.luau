--!strict
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type IdReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").IdReadOnlyValue)
local GuiService = game:GetService("GuiService")

type Case = typeof(require("@repo/tools/typecheck/live").Case)
local cases: { Case } = {}

type TrayValue = { stage: Frame, visited: { string }, connection: RBXScriptConnection }

local function add<V>(
	id: string,
	contracts: { string },
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () },
	keepGallery: boolean?
)
	table.insert(cases, { id = id, contracts = contracts, setup = setup, steps = steps, keepGallery = keepGallery })
end

local function selectedName(): string
	local selected = GuiService.SelectedObject
	return if selected then selected.Name else "nil"
end

local function watch(): ({ string }, RBXScriptConnection)
	local visited: { string } = {}
	return visited,
		GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			table.insert(visited, selectedName())
		end)
end

local function visibleNamed(t: LiveTest, root: Instance, name: string): GuiObject?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiObject") and t.visible(node) then
			return node
		end
	end
	return nil
end

add("held-button-destruction-cancels", {}, function(t)
	local value = { down = 0, cancelled = 0, up = 0 }
	local stage = t.mount(function(UI: FacetControls)
		return UI.Button "Held" {
			label = "Hold then remove",
			Size = UDim2.fromOffset(240, 80),
			onPointerDown = function()
				value.down += 1
			end,
			onPointerCancel = function()
				value.cancelled += 1
			end,
			onPointerUp = function()
				value.up += 1
			end,
		}
	end, { frames = 12 })
	value.button = t.find(stage, "Held")
	return value
end, {
	whileHeld = function(t, value)
		t.check("native press reached the Button", value.down == 1, value.down)
		value.button:Destroy()
		t.settle(3)
		t.check("destruction cancels the held press once", value.cancelled == 1, value.cancelled)
	end,
	afterRelease = function(t, value)
		t.cleanup()
		t.check("release and owner cleanup do not cancel twice", value.cancelled == 1, value.cancelled)
		t.check("destroyed Button did not receive a normal release", value.up == 0, value.up)
	end,
})

add("gallery-keyboard-reaches-demos", {}, function(t)
	local value = {}
	local stage, context = t.gallery({ size = Vector2.new(1280, 720), demo = "all-controls" })
	value.stage, value.context = stage, context
	context.dispatch("panel", "demos")
	t.settle(20)
	GuiService.SelectedObject = visibleNamed(t, stage, "Demo-all-controls")
	t.check("the sidebar demo accepts selection", selectedName() == "Demo-all-controls", selectedName())
	value.visited, value.connection = watch()
	return value
end, {
	afterDownDown = function(t, value)
		t.check("two arrow presses reach Motion and layout", selectedName() == "Demo-motion-layout", value.visited)
	end,
	afterReturn = function(t, value)
		t.check(
			"Return changes the demo",
			value.context.selection:peek() == "motion-layout",
			value.context.selection:peek()
		)
		value.context.dispatch("panel", "demos")
		t.settle(10)
		GuiService.SelectedObject = visibleNamed(t, value.stage, "Demo-collections")
	end,
	afterReturnAgain = function(t, value)
		t.check(
			"Return on Collections changes the demo",
			value.context.selection:peek() == "collections",
			value.context.selection:peek()
		)
		value.connection:Disconnect()
		GuiService.SelectedObject = nil
	end,
})

add("held-arrow-repeats-and-stops", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local children: { Instance } =
			{ Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) } }
		for index = 1, 12 do
			table.insert(children, UI.Button { Name = "B" .. index, label = "Button " .. index, LayoutOrder = index })
		end
		return Host.Frame "Column" {
			Size = UDim2.fromOffset(240, 700),
			BackgroundTransparency = 1,
			table.unpack(children),
		}
	end, { frames = 12 })
	GuiService.SelectedObject = t.get(stage, "B1", "TextButton")
	value.visited, value.connection = watch()
	return value
end, {
	afterHold = function(t, value)
		t.note("held Down visits", table.clone(value.visited))
		t.check("a held arrow repeats", #value.visited >= 4, value.visited)
		t.check(
			"the walk stops at the last control and does not wrap",
			selectedName() == "B12" and not table.find(value.visited, "B1"),
			value.visited
		)
		value.connection:Disconnect()
		GuiService.SelectedObject = nil
	end,
})

add("form-controls-traverse-in-document-order", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Form" {
			Size = UDim2.fromOffset(360, 700),
			BackgroundTransparency = 1,
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
			UI.Button "First" { label = "First", LayoutOrder = 1 },
			UI.Slider "Volume" { value = Compose.cell(0.5), LayoutOrder = 2 },
			UI.Stepper "Laps" { value = Compose.cell(3), min = 1, max = 9, LayoutOrder = 3 },
			UI.Toggle "Music" { value = Compose.cell(true), label = "Music", LayoutOrder = 4 },
			UI.Picker "Mode" {
				style = "segmented" :: "segmented",
				selected = Compose.cell("a"),
				options = {
					{ value = "a", label = "Arcade" } :: StringPickerOption,
					{ value = "b", label = "Sim" } :: StringPickerOption,
				},
				indicator = "underline" :: "underline",
				LayoutOrder = 5,
			},
			UI.Button "Last" { label = "Last", LayoutOrder = 6 },
		}
	end, { frames = 12 })
	value.stage = stage
	GuiService.SelectedObject = t.get(stage, "First", "TextButton")
	value.visited, value.connection = watch()
	return value
end, {
	afterWalk = function(t, value)
		t.note("Down visits", table.clone(value.visited))
		local order = {}
		for _, name in value.visited do
			if not table.find(order, name) then
				table.insert(order, name)
			end
		end
		t.check("the walk reaches the last control", selectedName() == "Last", value.visited)
		t.check("no selection indicator is a stop", not table.find(value.visited, "SelectionIndicator"), value.visited)
		local positions = {}
		for _, name in order do
			local node = t.maybe(t.find(value.stage, name), "GuiObject")
			if node then
				table.insert(positions, node.AbsolutePosition.Y)
			end
		end
		local ordered = true
		for index = 2, #positions do
			ordered = ordered and positions[index] >= positions[index - 1] - 0.5
		end
		t.check("the walk follows document position", ordered, { order = order, y = positions })
		value.connection:Disconnect()
		GuiService.SelectedObject = nil
	end,
})

add("return-activates-the-selected-row", {}, function(t)
	local value = { activated = {} }
	local stage = t.mount(function(UI: FacetControls)
		local rows: { { id: string } } = {}
		for index = 1, 30 do
			rows[index] = { id = tostring(index) }
		end
		return UI.VirtualList "List" {
			from = rows,
			key = "id",
			itemSize = 44,
			Size = UDim2.fromOffset(320, 300),
			render = function(current: IdReadOnlyValue)
				return UI.Button {
					Name = "Row" .. current:peek().id,
					label = "Row " .. current:peek().id,
					Size = UDim2.fromScale(1, 1),
					onActivate = function()
						table.insert(value.activated, current:peek().id)
					end,
				}
			end,
		}
	end, { frames = 12 })
	GuiService.SelectedObject = t.get(stage, "Row3", "TextButton")
	t.check("row 3 is selected", selectedName() == "Row3", selectedName())
	return value
end, {
	afterReturn = function(t, value)
		t.check(
			"Return activates the selected row once",
			#value.activated == 1 and value.activated[1] == "3",
			value.activated
		)
		GuiService.SelectedObject = nil
	end,
})

add("open-tray-steps-sideways", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local trailingActions: { RowAction } = {
			{ id = "archive", label = "Archive", onActivate = function() end },
			{ id = "flag", label = "Flag", onActivate = function() end },
			{
				id = "delete",
				label = "Delete",
				role = "destructive",
				onActivate = function() end,
			},
		}
		return UI.RowActions "Row" {
			content = UI.Button "Content" { label = "Message", Size = UDim2.fromScale(1, 1) },
			open = Compose.cell("trailing" :: "leading" | "trailing" | nil),
			trailing = trailingActions,
			Size = UDim2.fromOffset(480, 56),
		}
	end, { frames = 16 })
	value.stage = stage
	local tray = t.find(stage, "trailing")
	local first
	for _, node in tray and tray:GetDescendants() or {} do
		if
			node:IsA("GuiButton")
			and t.visible(node)
			and (first == nil or node.AbsolutePosition.X < first.AbsolutePosition.X)
		then
			first = node
		end
	end
	t.check("the open tray shows its actions", first ~= nil)
	GuiService.SelectedObject = first
	value.visited, value.connection = watch()
	t.note("first tray action", selectedName())
	return value
end, {
	afterRight = function(t: LiveTest, value: TrayValue)
		t.note("Right visits", table.clone(value.visited))
		local tray = t.find(value.stage, "trailing")
		local inside = GuiService.SelectedObject ~= nil
			and tray ~= nil
			and GuiService.SelectedObject:IsDescendantOf(tray)
		t.check("Right walks along the tray", #value.visited >= 2 and inside, value.visited)
		value.connection:Disconnect()
		GuiService.SelectedObject = nil
	end,
})

add("tab-key-traversal", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Row" {
			Size = UDim2.fromOffset(600, 60),
			BackgroundTransparency = 1,
			Host.UIListLayout { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) },
			UI.Button "A" { label = "A" },
			UI.Button "B" { label = "B" },
			UI.Button "C" { label = "C" },
		}
	end, { frames = 10 })
	GuiService.SelectedObject = t.get(stage, "A", "TextButton")
	value.visited, value.connection = watch()
	return value
end, {
	afterTab = function(t, value)
		t.note("Tab visits", table.clone(value.visited))
		t.check(
			"Tab moves the selection to the next control",
			selectedName() == "B",
			{ now = selectedName(), visits = value.visited }
		)
		value.connection:Disconnect()
		GuiService.SelectedObject = nil
	end,
})

return cases
