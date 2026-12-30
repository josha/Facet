--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local Containers = require(game:GetService("ReplicatedStorage").FacetLive.parts.scroll_live_containers)
type IdNameTableSpec = typeof(require("@repo/tools/typecheck/aliases").IdNameTableSpec)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ColorPickerMode = typeof(require("@repo/tools/typecheck/aliases").ColorPickerMode)
type EntryColumn = typeof(require("@repo/tools/typecheck/aliases").IdNameTableColumn)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local noSelection = Containers.noSelection
type SelectionCell = typeof(require("@repo/src/vendor/compose/src/core").cell(noSelection))
local cases: { Case } = Kit.joined({ Containers.cases })

local function register(case: Case)
	table.insert(cases, case)
end

local add = Kit.add(cases)

type Entry = { id: string, name: string }
type Use = <T>(ReadOnlyValue<T>) -> T
type Handoff = { outer: ScrollingFrame, inner: ScrollingFrame, before: number, edge: number }

register({
	id = "files-nested-touch-handoff",
	contracts = {},
	keepGallery = true,
	setup = function(t: LiveTest)
		t.invoke(assert(workspace:WaitForChild("FacetShowcaseAPI")), "show", "files")
		t.settle(20)
		local layer = game:GetService("Players").LocalPlayer.PlayerGui:WaitForChild("FacetGallery")
		local outer = t.get(layer, "FileViewport", "ScrollingFrame")
		local inner = t.get(outer, "primary", "ScrollingFrame")
		local value: Handoff = { outer = outer, inner = inner, before = 0, edge = 0 }
		return value
	end,
	steps = {
		top = function(t: LiveTest, s: Handoff)
			s.inner:ResetScrollVelocity()
			s.outer:ResetScrollVelocity()
			s.inner.CanvasPosition = Vector2.zero
			s.outer.CanvasPosition = Vector2.new(0, 100)
			t.settle(10)
			s.before = s.outer.CanvasPosition.Y
			s.edge = s.inner.CanvasPosition.Y
			t.check("outer has room toward top", s.before > 20)
		end,
		upstream = function(t: LiveTest, s: Handoff)
			t.settle(30)
			t.check("swipe over file tile scrolls outer toward top", s.outer.CanvasPosition.Y < s.before - 20)
			t.near("inner stays at top", s.inner.CanvasPosition.Y, s.edge, 2)
			t.check("touch release restores inner", s.inner.ScrollingEnabled)
		end,
		bottom = function(t: LiveTest, s: Handoff)
			s.inner:ResetScrollVelocity()
			s.outer:ResetScrollVelocity()
			s.outer.CanvasPosition = Vector2.new(0, 20)
			for _ = 1, 3 do
				s.inner.CanvasPosition = Vector2.new(0, 1000000)
				t.settle(10)
			end
			t.near(
				"inner starts at bottom",
				s.inner.CanvasPosition.Y,
				s.inner.AbsoluteCanvasSize.Y - s.inner.AbsoluteWindowSize.Y,
				2
			)
			s.before = s.outer.CanvasPosition.Y
			s.edge = s.inner.CanvasPosition.Y
			t.check(
				"outer has room toward bottom",
				s.outer.AbsoluteCanvasSize.Y - s.outer.AbsoluteWindowSize.Y > s.before + 20
			)
		end,
		downstream = function(t: LiveTest, s: Handoff)
			t.settle(30)
			t.check("swipe over file tile scrolls outer toward bottom", s.outer.CanvasPosition.Y > s.before + 20)
			t.near("inner stays at bottom", s.inner.CanvasPosition.Y, s.edge, 2)
			t.check("touch release restores inner", s.inner.ScrollingEnabled)
		end,
	},
})

add("selected-scroll-rows", {}, function(t)
	local gui = game:GetService("GuiService")
	local select: (GuiObject) -> ()
	local stage = t.mount(function(UI: FacetControls, _: RobloxHost, C)
		local target = C.cell(nil :: GuiObject?)
		C.watch(function(use)
			gui.SelectedObject = use(target)
		end)
		select = function(node: GuiObject)
			target:set(node)
		end
		local rows: { Instance } = {}
		for index = 1, 16 do
			table.insert(rows, UI.Button("Row" .. index)({ label = "Row " .. index, Size = UDim2.fromOffset(260, 44) }))
		end
		return UI.ScrollView "List" { Size = UDim2.fromOffset(300, 200), gap = 8, table.unpack(rows) }
	end, { size = Vector2.new(400, 400), frames = 30 })
	require(game:GetService("ReplicatedStorage").FacetLive).press({ "LeftShift" })
	local list = t.get(stage, "List", "ScrollingFrame")
	for _, index in { 1, 5, 10, 16, 10, 5, 1 } do
		local row = t.get(list, "Row" .. index, "TextButton")
		select(row)
		local samples = {}
		for frame = 1, 6 do
			t.settle(1)
			local top = row.AbsolutePosition.Y - list.AbsolutePosition.Y
			table.insert(samples, { top = top, canvas = list.CanvasPosition.Y })
			t.check(
				"row " .. index .. " frame " .. frame,
				top >= -1 and top + row.AbsoluteSize.Y <= list.AbsoluteWindowSize.Y + 1,
				samples
			)
		end
		t.note("row " .. index, samples)
	end
	gui.SelectedObject = nil
end)

add("compact-gallery-selected-rects", {}, function(t)
	local gui = game:GetService("GuiService")
	for _, page in { "garage", "hud" } do
		local stage, context = t.gallery({ size = Vector2.new(390, 400), demo = page })
		context.dispatch("input", "Gamepad")
		t.settle(30)
		require(game:GetService("ReplicatedStorage").FacetLive).press({ "LeftShift" })
		local nodes: { GuiObject } = {}
		for _, node in stage:GetDescendants() do
			if
				node:IsA("GuiButton")
				and node.Selectable
				and t.visible(node)
				and node:FindFirstAncestorWhichIsA("ScrollingFrame")
			then
				table.insert(nodes, node)
			end
		end
		table.sort(nodes, function(a: GuiObject, b: GuiObject)
			return a.AbsolutePosition.Y < b.AbsolutePosition.Y
		end)
		for _, node in nodes do
			gui.SelectedObject = node
			local samples = {}
			for frame = 1, 6 do
				t.settle(1)
				local ancestor = assert(node:FindFirstAncestorWhichIsA("ScrollingFrame"))
				local top = node.AbsolutePosition.Y - ancestor.AbsolutePosition.Y
				table.insert(samples, {
					top = top,
					h = node.AbsoluteSize.Y,
					window = ancestor.AbsoluteWindowSize.Y,
					canvas = ancestor.CanvasPosition.Y,
					path = node:GetFullName(),
				})
				t.check(
					page .. " " .. node.Name .. " frame " .. frame,
					top >= -1 and top + node.AbsoluteSize.Y <= ancestor.AbsoluteWindowSize.Y + 1,
					samples
				)
			end
			t.note(page .. " " .. node.Name, samples)
		end
		gui.SelectedObject = nil
	end
end)

add("sipworks-native-selection-reveals-cards", {}, function(t)
	local gui = game:GetService("GuiService")
	for _, sample in
		{
			{ size = Vector2.new(1688, 792), distance = "ten-foot" },
			{ size = Vector2.new(390, 400), distance = "near" },
		}
	do
		local size = sample.size
		local stage, context = t.gallery({ size = size, demo = "sipworks" })
		context.viewingDistance:set(sample.distance)
		context.dispatch("input", "Gamepad")
		t.settle(30)
		local viewport = context.environmentFacts.viewportSize:peek()
		t.near(`{size} preview viewport width`, viewport.X, size.X, 0.5)
		t.near(`{size} preview viewport height`, viewport.Y, size.Y, 0.5)
		require(game:GetService("ReplicatedStorage").FacetLive).press({ "LeftShift" })
		local seen: { [Instance]: boolean } = {}
		local count = 0
		for _ = 1, 20 do
			local nodes: { GuiObject } = {}
			for _, node in stage:GetDescendants() do
				if
					node.Name == "Body"
					and node:IsA("GuiButton")
					and node.Selectable
					and t.visible(node)
					and not seen[node]
				then
					table.insert(nodes, node)
				end
			end
			table.sort(nodes, function(a: GuiObject, b: GuiObject)
				return a.AbsolutePosition.Y < b.AbsolutePosition.Y
			end)
			local node = nodes[1]
			if not node then
				break
			end
			seen[node] = true
			count += 1
			gui.SelectedObject = node
			for frame = 1, 8 do
				t.settle(1)
				local clipped = t.clipped(node)
				t.check(
					`{size} card {count} frame {frame} stays visible and selected`,
					t.visible(node) and gui.SelectedObject == node and clipped ~= nil,
					{ path = node:GetFullName(), rect = t.rect(node), clipped = clipped }
				)
			end
		end
		t.check("the probe reaches recipe cards", count >= 5, count)
		gui.SelectedObject = nil
		t.cleanup()
	end
	local errors = {}
	for _, message in game:GetService("LogService"):GetLogHistory() do
		if
			message.messageType == Enum.MessageType.MessageError and string.find(message.message, "LayoutUnit", 1, true)
		then
			table.insert(errors, message.message)
		end
	end
	t.check("screens release layout probes without native errors", #errors == 0, errors)
end)

add("table-header-uses-native-scroll-window", {}, function(t)
	local stage = t.mount(function(UI: FacetControls)
		local columns389: { EntryColumn } = {
			{ id = "name", label = "Name", width = 260 },
			{ id = "id", label = "Identifier", width = 140 },
		}
		return UI.Table "Data" {
			from = { { id = "one", name = "First" } },
			key = "id",
			Size = UDim2.fromOffset(180, 200),
			columns = columns389,
		}
	end, { size = Vector2.new(400, 300), frames = 60 })
	local tableNode: Instance = assert(stage:FindFirstChild("Data"))
	assert(tableNode)
	local body = assert(tableNode:FindFirstChild("Body")) :: ScrollingFrame
	local header = assert(tableNode:FindFirstChild("Header")) :: ScrollingFrame
	t.check("the header uses a native scroll window", header:IsA("ScrollingFrame"))
	t.near("the header window matches the body window", header.AbsoluteWindowSize.X, body.AbsoluteWindowSize.X, 1)
	t.check("the columns keep their full width", header.AbsoluteCanvasSize.X >= 400)
	body.CanvasPosition = Vector2.new(10000, 0)
	t.settle(6)
	t.check("the body scrolls sideways", body.CanvasPosition.X > 0)
	t.near("the header follows the body", header.CanvasPosition.X, body.CanvasPosition.X, 0.5)
	body.CanvasPosition = Vector2.zero
	t.settle(6)
	local last = assert(header:FindFirstChild("id")):FindFirstChild("Sort") :: GuiObject
	game:GetService("GuiService").SelectedObject = last
	t.settle(12)
	t.near("native selection keeps both windows aligned", header.CanvasPosition.X, body.CanvasPosition.X, 0.5)
	t.check("the selected heading is visible", t.clipped(last) ~= nil)
	game:GetService("GuiService").SelectedObject = nil
end)

add("table-columns-stay-stable-when-vertical-overflow-changes", {}, function(t)
	local setRows: ((number) -> ())? = nil
	local stage = t.mount(function(UI: FacetControls, _Host: RobloxHost, Compose: ComposeModule)
		local count = Compose.cell(1)
		local columns427: { EntryColumn } = {
			{ id = "name", label = "Name", minWidth = 220 },
			{ id = "id", label = "Rating", minWidth = 130, priority = 1 },
		}
		setRows = function(value: number)
			count:set(value)
		end
		return UI.Table "Data" {
			from = function(use: Use)
				local rows = {}
				for index = 1, use(count) do
					table.insert(rows, { id = tostring(index), name = "Track" })
				end
				return rows
			end,
			key = "id",
			Size = UDim2.fromOffset(354, 200),
			columns = columns427,
		}
	end, { size = Vector2.new(400, 300), frames = 60 })
	local tableNode: Instance = assert(stage:FindFirstChild("Data"))
	assert(tableNode)
	local body = assert(tableNode:FindFirstChild("Body")) :: ScrollingFrame
	local ratingHeader = assert(tableNode:FindFirstChild("Header"))
	local rating = assert(ratingHeader:FindFirstChild("id")) :: GuiObject
	local shown = rating.Visible
	t.check("the first collection fits vertically", body.AbsoluteCanvasSize.Y <= body.AbsoluteWindowSize.Y)
	assert(setRows)(20)
	t.settle(60)
	t.check("the expanded collection scrolls vertically", body.AbsoluteCanvasSize.Y > body.AbsoluteWindowSize.Y)
	t.check("vertical overflow preserves the responsive columns", rating.Visible == shown)
	assert(setRows)(1)
	t.settle(60)
	t.check("removing vertical overflow preserves the responsive columns", rating.Visible == shown)
end)

add("keyboard-selection-keeps-pointer-drag-surfaces-out-of-navigation", {}, function(t)
	local stage = t.mount(
		function(
			UI: FacetControls,
			_Host: RobloxHost,
			Compose: typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
		)
			local columns466: { EntryColumn } = {
				{ id = "name", label = "Name", width = 180 },
				{ id = "id", label = "Identifier", width = 140 },
			}
			local entries: { Entry } = { { id = "one", name = "First" }, { id = "two", name = "Second" } }
			local selection: SelectionCell = Compose.cell({})
			local spec: IdNameTableSpec = {
				Name = "Data",
				from = entries,
				key = "id",
				Size = UDim2.fromOffset(400, 250),
				columns = columns466,
				selection = selection,
				selectionMode = "single" :: "single",
				reorderable = true,
				onReorder = function() end,
				rowActions = function(): typeof(require("@repo/tools/typecheck/aliases").RowActionsOptions)
					return { trailing = { { id = "delete", label = "Delete", onActivate = function() end } } }
				end,
			}
			return UI.Table(spec)
		end,
		{ size = Vector2.new(500, 400), frames = 60 }
	)
	local gui = game:GetService("GuiService")
	local input = game:GetService("UserInputService")
	type Virtual = { SendMousePosition: (Virtual, Vector2) -> () }
	local virtual = ((input :: unknown) :: { CreateVirtualInput: (unknown) -> Virtual }):CreateVirtualInput()
	local live = require(game:GetService("ReplicatedStorage").FacetLive)
	local first = assert(stage:FindFirstChild("one", true)):FindFirstChild("RowHit", true) :: GuiObject
	local second = assert(stage:FindFirstChild("two", true)):FindFirstChild("RowHit", true) :: GuiObject
	local detector = assert(stage:FindFirstChild("FacetCollectionDrag", true)) :: UIDragDetector
	local inset = gui:GetGuiInset()
	for index, key in { "Up", "Down", "Left", "Right" } do
		virtual:SendMousePosition(stage.AbsolutePosition + inset + Vector2.new(8 + index, 8))
		t.settle(3)
		t.check("pointer movement enables native drag", detector.Enabled)
		gui.SelectedObject = first
		t.settle(2)
		live.press({ key })
		t.settle(3)
		local selected = gui.SelectedObject
		t.check("keyboard selection uses a selectable target", selected ~= nil and selected.Selectable, selected)
		t.check("keyboard navigation disables pointer drag", not detector.Enabled)
		if key == "Down" then
			t.check("Down reaches the next row", selected == second, selected)
		end
	end
	local data: Instance = assert(stage:FindFirstChild("Data"))
	assert(data)
	local header = assert(data:FindFirstChild("Header"))
	local firstColumn = assert(header:FindFirstChild("name")) :: GuiObject
	local firstHeading = assert(firstColumn:FindFirstChild("Sort")) :: GuiObject
	local secondHeading = assert(assert(header:FindFirstChild("id")):FindFirstChild("Sort")) :: GuiObject
	gui.SelectedObject = firstHeading
	live.press({ "Right" })
	t.settle(3)
	t.check("Right reaches the next heading", gui.SelectedObject == secondHeading)
	local lastColumn = secondHeading.Parent :: GuiObject
	local width = lastColumn.AbsoluteSize.X
	live.press({ "Period" })
	t.settle(3)
	t.check("a heading keeps keyboard resize", lastColumn.AbsoluteSize.X > width)
	live.press({ "Comma" })
	t.settle(3)
	t.near("keyboard resize can restore the width", lastColumn.AbsoluteSize.X, width, 1)
	virtual:SendMousePosition(stage.AbsolutePosition + inset + Vector2.new(20, 8))
	t.settle(3)
	t.check("pointer drag resumes after keyboard navigation", detector.Enabled)
	gui.SelectedObject = nil
end)

add("inline-color-picker-keeps-keyboard-selection-in-the-page", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _Host: RobloxHost, Compose: ComposeModule)
		local modes: { ColorPickerMode } = { "spectrum" }
		return UI.ScrollView "Page" {
			Size = UDim2.fromOffset(380, 190),
			gap = 16,
			UI.Toggle "Before" { label = "Refuse changes", value = Compose.cell(false) },
			UI.ColorPicker "Accent" {
				label = "Accent",
				style = "inline" :: "inline",
				modes = modes,
				value = Color3.new(1, 0, 0),
				onChange = function() end,
			},
		}
	end, { size = Vector2.new(500, 400), frames = 60 })
	local gui = game:GetService("GuiService")
	local live = require(game:GetService("ReplicatedStorage").FacetLive)
	local before = assert(stage:FindFirstChild("Before", true)) :: GuiObject
	local plane = assert(assert(stage:FindFirstChild("Plane", true)):FindFirstChild("Surface")) :: GuiObject
	live.press({ "LeftShift" })
	gui.SelectedObject = plane
	t.settle(10)
	live.press({ "Up" })
	t.settle(10)
	t.check("Up leaves the inline technique for the previous page control", gui.SelectedObject == before)
	live.press({ "Down" })
	t.settle(10)
	t.check("Down returns to the inline technique", gui.SelectedObject == plane)
	gui.SelectedObject = nil
end)

return cases
