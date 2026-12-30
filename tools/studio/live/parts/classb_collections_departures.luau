--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local selectedName = Kit.selectedName
local Cards = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_collections_cards)
type ThemeEntry = typeof(require("@repo/tools/typecheck/live").ThemeEntry)
type RacerColumn = typeof(require("@repo/tools/typecheck/live").RacerColumn)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type FrameNativeProps = typeof(require("@repo/tools/typecheck/aliases").FrameNativeProps)
type SideCell = typeof(require("@repo/tools/typecheck/aliases").SideCell)
type SortCell = typeof(require("@repo/tools/typecheck/aliases").SortCell)
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local rows = Cards.rows
local racers = Cards.racers
local selectedRow = Cards.selectedRow
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.interactive(cases)

local function theme(t: LiveTest, pattern: string): ThemeEntry?
	for _, entry in t.themes do
		if string.find(string.lower(entry.name), pattern, 1, true) then
			return entry
		end
	end
	return nil
end

local function departureCase(t: LiveTest, entry: ThemeEntry, edge: string, scroll: boolean)
	local fired = 0
	local departing: GuiObject? = nil
	local actionSize: UDim2? = nil
	local actionVisible: boolean? = nil
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local action: RowAction = {
			id = "delete",
			label = "Delete",
			role = "destructive" :: "destructive",
			onActivate = function()
				fired += 1
				if departing then
					actionSize = t.as(departing, "Frame").Size
					local content = departing:FindFirstChild("Content")
					if content and content:IsA("GuiObject") then
						actionVisible = content.Visible
					end
				end
			end,
		}
		local list: FrameNativeProps = {
			Name = "Rows",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
			Host.UIPadding {
				PaddingLeft = UDim.new(0, 17),
				PaddingRight = UDim.new(0, 17),
				PaddingTop = UDim.new(0, 17),
			},
			UI.RowActions "Row" {
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 0, 70),
				leading = if edge == "leading" then { action } else nil,
				trailing = if edge == "trailing" then { action } else nil,
				content = UI.Button { Name = "Body", label = "Body", Size = UDim2.fromScale(1, 1) },
			},
			Host.Frame "Next" { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 70), BackgroundTransparency = 1 },
		}
		local host = if scroll
			then Host.ScrollingFrame "Scroll" {
				Position = UDim2.fromOffset(16, 16),
				Size = UDim2.new(1, -32, 0, 300),
				CanvasSize = UDim2.fromOffset(0, 600),
				BackgroundTransparency = 1,
				Host.Frame(list),
			}
			else Host.Frame "Scroll" {
				Position = UDim2.fromOffset(16, 16),
				Size = UDim2.new(1, -32, 0, 300),
				BackgroundTransparency = 1,
				Host.Frame(list),
			}
		return host
	end, { size = Vector2.new(900, 400), theme = entry.package, motionLevel = "normal", frames = 30 })
	local where = `{entry.name} {edge} scroll={scroll}`
	local row = t.maybe(t.find(stage, "Row"), "Frame")
	departing = row
	local nextFrame = t.maybe(t.find(stage, "Next"), "Frame")
	local body = t.maybe(t.find(stage, "Body"), "TextButton")
	local content = row and row:FindFirstChild("Content")
	t.check(where .. " the row mounted", row ~= nil and nextFrame ~= nil and body ~= nil and content ~= nil)
	if not row or not nextFrame or not body or not content then
		return
	end
	t.stable(row)
	local restY = nextFrame.AbsolutePosition.Y
	GuiService.SelectedObject = body
	t.settle(2)
	local inputAction = nil
	for _, node in t.inputContexts() do
		if node.Name == "FacetRowActionsDelete" and node.Enabled then
			inputAction = node:FindFirstChild("RowActionsDelete")
		end
	end
	t.check(where .. " the delete action exists", inputAction ~= nil)
	if not inputAction then
		GuiService.SelectedObject = nil
		return
	end
	t.as(inputAction, "InputAction"):Fire(true)
	t.as(inputAction, "InputAction"):Fire(false)
	GuiService.SelectedObject = nil
	local collapsedFrames, leaks, frames = 0, {}, 0
	for _ = 1, 120 do
		RunService.RenderStepped:Wait()
		frames += 1
		if row.Parent == nil or fired > 0 then
			break
		end
		if nextFrame.AbsolutePosition.Y < restY - 1 then
			collapsedFrames += 1
			for _, node in content:GetDescendants() do
				if node:IsA("GuiObject") and t.visible(node) and node.AbsoluteSize.X > 0.5 then
					local seen = t.clipped(node)
					if seen then
						table.insert(leaks, { node.Name, seen.x, seen.w, nextFrame.AbsolutePosition.Y })
					end
				end
			end
			local seen = t.clipped(t.as(content, "Frame"))
			if seen then
				table.insert(leaks, { "Content", seen.x, seen.w })
			end
		end
	end
	t.note(where .. " frames", { frames = frames, collapsed = collapsedFrames })
	t.check(
		where .. " the row finished collapsing before the action ran",
		actionSize ~= nil and actionSize.Y.Scale == 0 and actionSize.Y.Offset <= 0.5,
		actionSize
	)
	t.check(where .. " the departing content is hidden when the action runs", actionVisible == false, actionVisible)
	t.check(where .. " nothing of the departing row paints while the next row rises", #leaks == 0, leaks)
	t.settle(10)
	t.check(where .. " the action ran exactly once", fired == 1, fired)
end

add("departure-clears-before-reflow", {}, function(t)
	local list = { t.themes[1] }
	local ornate = theme(t, "ornate") or theme(t, "fantasy")
	if ornate then
		table.insert(list, ornate)
	end
	t.note(
		"themes",
		(function()
			local names = {}
			for _, entry in list do
				table.insert(names, entry.name)
			end
			return names
		end)()
	)
	t.check("an ornate package is available", ornate ~= nil)
	for _, entry in list do
		for _, scroll in { true, false } do
			for _, edge in { "leading", "trailing" } :: { "leading" | "trailing" } do
				departureCase(t, entry, edge, scroll)
				t.cleanup()
			end
		end
	end
end)

add("plate-decoration-stays-inside-the-band", {}, function(t)
	local list = { t.themes[1] }
	local ornate = theme(t, "ornate") or theme(t, "fantasy")
	if ornate then
		table.insert(list, ornate)
	end
	for _, entry in list do
		local open: SideCell
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			open = (function(value: ("leading" | "trailing")?): SideCell
				return Compose.cell(value)
			end)(nil)
			local trailingActions: { RowAction } = {
				{ id = "flag", label = "Flag" },
				{ id = "delete", label = "Delete", role = "destructive" },
			}
			return UI.RowActions "Row" {
				open = open,
				Size = UDim2.new(0, 500, 0, 56),
				content = UI.Button { label = "Row", Size = UDim2.fromScale(1, 1) },
				trailing = trailingActions,
			}
		end, { size = Vector2.new(700, 300), theme = entry.package, motionLevel = "normal", frames = 20 })
		local row = t.get(stage, "Row", "Frame")
		local worst, narrowest, sampled, overhang, plateWidth = 0, math.huge, 0, 0, math.huge
		local function sample()
			local found = t.maybe(row:FindFirstChild("trailing"), "Frame")
			if not found or not found.Visible or found.AbsoluteSize.X < 0.5 then
				return
			end
			local band = t.rect(found)
			for _, id in { "flag", "delete" } do
				local plate = t.maybe(found:FindFirstChild(id), "TextButton")
				if plate and plate.AbsoluteSize.X > 0 then
					sampled += 1
					narrowest = math.min(narrowest, band.w)
					plateWidth = math.min(plateWidth, plate.AbsoluteSize.X)
					local paint = plate:GetDescendants()
					table.insert(paint, plate)
					for _, node in paint do
						if node:IsA("GuiObject") and t.visible(node) and node.AbsoluteSize.X > 0.5 then
							local raw = t.rect(node)
							overhang = math.max(overhang, band.x - raw.x, raw.r - band.r)
							local seen = t.clipped(node)
							if seen then
								worst =
									math.max(worst, band.x - seen.x, seen.r - band.r, band.y - seen.y, seen.b - band.b)
							end
						end
					end
				end
			end
		end
		open:set("trailing")
		for _ = 1, 40 do
			RunService.RenderStepped:Wait()
			sample()
		end
		open:set(nil)
		for _ = 1, 60 do
			RunService.RenderStepped:Wait()
			sample()
		end
		t.note(
			entry.name .. " sample",
			{ sampled = sampled, narrowest = narrowest, rawOverhang = overhang, plateWidth = plateWidth }
		)
		t.check(entry.name .. " the flight sampled mounted plates", sampled >= 20, sampled)
		t.check(
			entry.name .. " the close flight narrowed the band below 8 px over a mounted plate",
			narrowest < 8,
			narrowest
		)
		t.check(entry.name .. " a fixed-width plate overhung the narrowed band before clipping", overhang > 8, overhang)
		t.check(entry.name .. " no painted plate decoration leaves the band", worst <= 0.5, worst)
		t.cleanup()
	end
end)

local function screenCenter(node: GuiObject): { number }
	local inset = GuiService:GetGuiInset()
	local center = node.AbsolutePosition + node.AbsoluteSize / 2
	return { math.floor(center.X + 0.5), math.floor(center.Y + inset.Y + 0.5) }
end

interactive("tray-keys-and-hover", {}, function(t)
	local value: { fired: { string }, stage: Instance?, open: SideCell?, tray: Instance? } = { fired = {} }
	value.stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		value.open = (function(value: ("leading" | "trailing")?): SideCell
			return Compose.cell(value)
		end)(nil)
		local trailingActions: { RowAction } = {
			{
				id = "flag",
				label = "Flag",
				onActivate = function()
					table.insert(value.fired, "flag")
				end,
			},
			{
				id = "delete",
				label = "Delete",
				onActivate = function()
					table.insert(value.fired, "delete")
				end,
			},
		}
		return UI.RowActions "Row" {
			open = value.open,
			Size = UDim2.new(0, 500, 0, 56),
			content = UI.Button { Name = "Body", label = "Row body", Size = UDim2.fromScale(1, 1) },
			trailing = trailingActions,
		}
	end, { size = Vector2.new(700, 300), frames = 20 })
	local row = t.get(assert(value.stage), "Row", "Frame")
	GuiService.SelectedObject = t.get(row, "Body", "TextButton")
	t.settle(2)
	assert(value.open):set("trailing")
	t.settle(10)
	value.tray = assert(row:FindFirstChild("trailing"))
	t.check("opening the tray selects its first action", selectedName() == "flag", selectedName())
	return value
end, {
	afterRight = function(t, value)
		t.check("Right moves the native selection to the next tray action", selectedName() == "delete", selectedName())
	end,
	afterReturn = function(t, value)
		t.check(
			"Return runs the selected tray action once",
			#value.fired == 1 and value.fired[1] == "delete",
			value.fired
		)
		t.check("the tray closed after the action", value.open:peek() == nil, value.open:peek())
		GuiService.SelectedObject = nil
		value.open:set("trailing")
		t.settle(12)
		local flag = value.tray:FindFirstChild("flag")
		value.idle = tostring(flag:GetStyled("BackgroundColor3"))
		t.note("flag path", flag:GetFullName())
		t.note("flag screen center", screenCenter(flag))
	end,
	afterHover = function(t, value)
		local flag = value.tray:FindFirstChild("flag")
		t.check(
			"the pointer puts the tray action in the Hover state",
			flag.GuiState == Enum.GuiState.Hover,
			flag.GuiState
		)
		local hovered = tostring(flag:GetStyled("BackgroundColor3"))
		t.check("the hovered plate paints the hover color", hovered ~= value.idle, { value.idle, hovered })
	end,
})

interactive("header-sort-keys", {}, function(t)
	local value = {}
	value.stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local columns1045: { RacerColumn } = {
			{ id = "name", label = "Name", resizable = false },
			{ id = "laps", label = "Laps", width = 140, resizable = false },
		}
		value.sort = (function(value: { column: string, direction: "ascending" | "descending" }?): SortCell
			return Compose.cell(value)
		end)(nil)
		return racers(UI, "Racers", {
			from = rows(8),
			key = "id",
			sort = value.sort,
			selectionMode = "single" :: "single",
			columns = columns1045,
		})
	end, { size = Vector2.new(600, 500), frames = 20 })
	local header = t.get(value.stage, "Header", "ScrollingFrame")
	value.nameSort = t.as(t.as(header:FindFirstChild("name"), "GuiObject"):FindFirstChild("Sort"), "GuiObject")
	value.lapsSort = t.as(t.as(header:FindFirstChild("laps"), "GuiObject"):FindFirstChild("Sort"), "GuiObject")
	GuiService.SelectedObject = value.nameSort
	t.settle(2)
	t.check("the name sort button holds the selection", GuiService.SelectedObject == value.nameSort)
	return value
end, {
	afterReturn = function(t, value)
		local order = value.sort:peek()
		t.check(
			"Return sorts by name ascending",
			order and order.column == "name" and order.direction == "ascending",
			order
		)
	end,
	afterReturnAgain = function(t, value)
		local order = value.sort:peek()
		t.check(
			"a second Return flips to descending",
			order and order.column == "name" and order.direction == "descending",
			order
		)
	end,
	afterRight = function(t, value)
		t.check("Right walks to the next sort header", GuiService.SelectedObject == value.lapsSort, selectedName())
	end,
	afterReturnLaps = function(t, value)
		local order = value.sort:peek()
		t.check(
			"Return on the second header sorts it ascending",
			order and order.column == "laps" and order.direction == "ascending",
			order
		)
	end,
	afterDown = function(t, value)
		local selected = GuiService.SelectedObject
		t.check("Down leaves the header for a row", selected ~= nil and selected.Name == "RowHit", selectedName())
		t.note("row after Down", selectedRow())
	end,
	afterUp = function(t, value)
		t.check(
			"Up re-enters the header",
			GuiService.SelectedObject == value.lapsSort or GuiService.SelectedObject == value.nameSort,
			selectedName()
		)
		GuiService.SelectedObject = nil
	end,
})

return { cases = cases, screenCenter = screenCenter }
