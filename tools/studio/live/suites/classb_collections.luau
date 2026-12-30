--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local Cards = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_collections_cards)
local Columns = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_collections_columns)
local Departures = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_collections_departures)
type RacerValue = typeof(require("@repo/tools/typecheck/live").RacerValue)
type Racer = typeof(require("@repo/tools/typecheck/live").Racer)
type RacerColumn = typeof(require("@repo/tools/typecheck/live").RacerColumn)
type SelectionCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<{ [string]: boolean }>>({}))
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RowActionsShape = typeof(require("@repo/tools/typecheck/aliases").RowActionsShape)
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local rows = Cards.rows
local racers = Cards.racers
local rowOf = Cards.rowOf
local selectedRow = Cards.selectedRow
local screenCenter = Departures.screenCenter
local cases: { Case } = Kit.joined({ Cards.cases, Columns.cases, Departures.cases })

local interactive = Kit.interactive(cases)

local function watchSelection(): ({ Instance }, RBXScriptConnection)
	local visited: { Instance } = {}
	return visited,
		GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			local node: Instance? = GuiService.SelectedObject
			if node then
				table.insert(visited, node)
			end
		end)
end

interactive("left-reaches-this-rows-minus", {}, function(t)
	local value: { fired: { string }, stage: Instance? } = { fired = {} }
	value.stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local columns1109: { RacerColumn } =
			{ { id = "name", label = "Name" }, { id = "laps", label = "Laps", width = 120 } }
		return racers(UI, "Racers", {
			from = rows(6),
			key = "id",
			selectionMode = "single" :: "single",
			editing = Compose.cell(true),
			columns = columns1109,
			rowActions = function(_, key): RowActionsShape?
				local trailingActions: { RowAction } = {
					{
						id = "delete",
						label = "Delete",
						role = "destructive",
						onActivate = function()
							table.insert(value.fired, "delete:" .. tostring(key))
						end,
					},
				}
				return {
					editing = Compose.cell(true),
					trailing = trailingActions,
				}
			end,
		})
	end, { size = Vector2.new(700, 500), frames = 24 })
	local hit = t.as(t.as(rowOf(assert(value.stage), "r2"), "Frame"):FindFirstChild("RowHit", true), "TextButton")
	GuiService.SelectedObject = hit
	t.settle(2)
	t.check("r2 holds the selection", GuiService.SelectedObject == hit, selectedName())
	return value
end, {
	afterLeft = function(t, value)
		local selected = GuiService.SelectedObject
		t.check("Left selects a minus", selected ~= nil and selected.Name == "Delete", selectedName())
		t.check("the minus belongs to r2", selectedRow() == "r2", selectedRow())
	end,
	afterReturn = function(t, value)
		t.check("Return deletes r2 only", #value.fired == 1 and value.fired[1] == "delete:r2", value.fired)
		GuiService.SelectedObject = nil
	end,
})

interactive("collapsed-column-leaves-the-ring", {}, function(t)
	local value = {}
	value.stage = t.mount(function(UI: FacetControls)
		local columns1152: { RacerColumn } = {
			{ id = "name", label = "Name", minWidth = 200 },
			{ id = "laps", label = "Laps", width = 120, minWidth = 120, priority = 1 },
		}
		return racers(UI, "Racers", {
			from = rows(6),
			key = "id",
			selectionMode = "single" :: "single",
			columns = columns1152,
		})
	end, { size = Vector2.new(280, 500), frames = 24 })
	local header = t.get(value.stage, "Header", "ScrollingFrame")
	local hidden = t.as(header:FindFirstChild("laps"), "Frame")
	value.hidden = hidden
	t.check("the laps column is collapsed", hidden.Visible == false)
	t.check(
		"a More button shows on the rows",
		t.as(rowOf(value.stage, "r1"), "Frame"):FindFirstChild("Details", true) ~= nil
	)
	GuiService.SelectedObject =
		t.as(t.as(header:FindFirstChild("name"), "GuiObject"):FindFirstChild("Sort"), "GuiObject")
	t.settle(2)
	value.visited, value.connection = watchSelection()
	return value
end, {
	afterWalk = function(t, value)
		value.connection:Disconnect()
		local names: { string } = {}
		local hidden: { string } = {}
		for _, node in value.visited do
			table.insert(names, node.Name)
			if not t.visible(node) then
				hidden[#hidden + 1] = node:GetFullName()
			end
		end
		t.note("visited", names)
		t.check("the walk visited several stops", #names >= 3, names)
		t.check("no hidden node was ever selected", #hidden == 0, hidden)
		local details = t.as(t.as(rowOf(value.stage, "r1"), "Frame"):FindFirstChild("Details", true), "TextButton")
		GuiService.SelectedObject = details
		t.settle(2)
	end,
	afterReturn = function(t, value)
		local plate = nil
		for _, node in value.stage:FindFirstAncestorWhichIsA("ScreenGui"):GetDescendants() do
			if node.Name == "FullValue" and t.visible(node) then
				plate = node
			end
		end
		t.check(
			"Return opens the plate with the collapsed value",
			plate ~= nil and plate.ContentText == "1",
			plate and plate.ContentText
		)
		GuiService.SelectedObject = nil
	end,
})

interactive("return-toggles-multi-selection", {}, function(t)
	local value = {}
	value.stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local selection: SelectionCell = Compose.cell({})
		value.selection = selection
		local columns: { RacerColumn } = { { id = "name", label = "Name" } }
		local editing: BooleanCell = Compose.cell(true)
		return racers(UI, nil, {
			Name = "Racers",
			from = rows(6),
			key = "id",
			selection = selection,
			selectionMode = "multiple" :: "multiple",
			editing = editing,
			columns = columns,
		})
	end, { size = Vector2.new(500, 400), frames = 20 })
	GuiService.SelectedObject =
		t.as(t.as(rowOf(assert(value.stage), "r1"), "Frame"):FindFirstChild("RowHit", true), "TextButton")
	t.settle(2)
	return value
end, {
	afterReturn = function(t, value)
		t.check("Return selects r1", value.selection:peek().r1 == true, value.selection:peek())
	end,
	afterDown = function(t, value)
		t.check("Down moves to r2", selectedRow() == "r2", selectedRow())
		t.check(
			"Down keeps the selection",
			value.selection:peek().r1 == true and not value.selection:peek().r2,
			value.selection:peek()
		)
	end,
	afterReturnTwo = function(t, value)
		local now = value.selection:peek()
		t.check("Return adds r2", now.r1 == true and now.r2 == true, now)
	end,
	afterReturnThree = function(t, value)
		local now = value.selection:peek()
		t.check("Return again removes r2", now.r1 == true and not now.r2, now)
		GuiService.SelectedObject = nil
	end,
})

type StripValue = { activations: { { string } }, stage: Frame, strip: Instance? }

interactive("horizontal-list-keys", {}, function(t: LiveTest): StripValue
	local activations: { { string } } = {}
	local value = { activations = activations }
	value.stage = t.mount(function(UI: FacetControls)
		return UI.VirtualList "Strip" {
			from = rows(40),
			key = "id",
			itemSize = 140,
			direction = "horizontal" :: "horizontal",
			Size = UDim2.fromOffset(600, 120),
			onActivate = function(item: Racer, _: number, input: InputObject?)
				table.insert(activations, { item.id, if input then assert(input).KeyCode.Name else "nil" })
			end,
			render = function(current: RacerValue)
				return UI.Text { text = current:peek().name }
			end,
		}
	end, { size = Vector2.new(800, 400), frames = 20 })
	value.strip = t.find(value.stage, "Strip")
	GuiService.SelectedObject =
		t.as(t.as(rowOf(assert(value.strip), "r1"), "Frame"):FindFirstChild("RowHit", true), "TextButton")
	t.settle(2)
	return value
end, {
	afterRight = function(t: LiveTest, value: StripValue)
		t.check("Right moves along the strip", selectedRow() == "r2", selectedRow())
		t.check("moving activates nothing", #value.activations == 0, value.activations)
	end,
	afterReturn = function(t: LiveTest, value: StripValue)
		t.check(
			"Return activates the selected item once",
			#value.activations == 1 and value.activations[1][1] == "r2",
			value.activations
		)
		t.as(value.strip, "ScrollingFrame").CanvasPosition = Vector2.new(700, 0)
		t.settle(6)
		t.check("an engine scroll activates nothing", #value.activations == 1, value.activations)
		GuiService.SelectedObject = nil
	end,
})

interactive("drag-across-rows-after-page-scroll", {}, function(t)
	local value = { reorders = {} }
	value.stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local columns1293: { RacerColumn } = { { id = "name", label = "Name" } }
		return Host.ScrollingFrame "Page" {
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.fromOffset(0, 1400),
			BackgroundTransparency = 1,
			Host.Frame "Holder" {
				Position = UDim2.fromOffset(0, 200),
				Size = UDim2.fromOffset(500, 700),
				BackgroundTransparency = 1,
				racers(UI, "Racers", {
					from = rows(10),
					key = "id",
					scrolls = false,
					header = false,
					reorderable = true,
					onReorder = function(keys, slot)
						table.insert(value.reorders, { keys = keys, slot = slot })
					end,
					columns = columns1293,
				}),
			},
		}
	end, { size = Vector2.new(600, 600), frames = 20 })
	local page = t.get(value.stage, "Page", "ScrollingFrame")
	page.CanvasPosition = Vector2.new(0, 120)
	t.settle(4)
	value.body = t.find(value.stage, "Body")
	local handle = t.as(t.as(rowOf(assert(value.body), "r1"), "Frame"):FindFirstChild("RowHit", true), "TextButton")
	value.height = t.as(rowOf(assert(value.body), "r1"), "Frame").AbsoluteSize.Y
	local start = screenCenter(handle)
	value.start = start
	t.note("handle start", start)
	t.note("row height", value.height)
	t.note("path", {
		start,
		{ start[1], start[2] + math.floor(value.height) },
		{ start[1], start[2] + math.floor(value.height * 2.2) },
	})
	return value
end, {
	afterDrag = function(t, value)
		t.note("reorders", value.reorders)
		local expectedSlot = 2
		t.check("one reorder committed", #value.reorders == 1, value.reorders)
		local first = value.reorders[1]
		t.check("the original row r1 moved", first ~= nil and first.keys[1] == "r1" and #first.keys == 1, first)
		t.check(
			"the slot is the row under the pointer after the page scroll",
			first ~= nil and first.slot == expectedSlot,
			first and first.slot
		)
		t.check("the drag feedback is gone", value.stage:FindFirstChild("DragLabel", true) == nil)
	end,
})

return cases
