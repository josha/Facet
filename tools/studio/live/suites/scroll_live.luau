--!strict
type IdNameTableSpec = typeof(require("@repo/tools/typecheck/aliases").IdNameTableSpec)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ColorPickerMode = typeof(require("@repo/tools/typecheck/aliases").ColorPickerMode)
type EntryColumn = typeof(require("@repo/tools/typecheck/aliases").IdNameTableColumn)
type Entry = { id: string, name: string }
local noSelection: { [string]: boolean } = {}
type SelectionCell = typeof(require("@repo/src/vendor/compose/src/core").cell(noSelection))
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = <T>(ReadOnlyValue<T>) -> T
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Handoff = { outer: ScrollingFrame, inner: ScrollingFrame, before: number, edge: number }
local cases: { Case } = {}

local function register(case: Case)
	table.insert(cases, case)
end

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run })
end

local function cell(Host: RobloxHost, name: string, size: UDim2)
	return Host.Frame(name)({ Size = size, BackgroundTransparency = 0.5 })
end

add("play-probe-swipes-inactive-scroller-above-backdrop", {}, function(t)
	local loadProbe: (ModuleScript) -> typeof(require("@repo/tools/play/engine/probe")) = require
	local probe = loadProbe(
		game:GetService("ReplicatedStorage")
			:WaitForChild("FacetPlayProbe")
			:WaitForChild("tools")
			:WaitForChild("play")
			:WaitForChild("engine")
			:WaitForChild("probe") :: ModuleScript
	)
	t.device({ device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait })
	local activated = 0
	local stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
		return Host.Frame "ScrollProbeFixture" {
			Size = UDim2.fromOffset(300, 220),
			Host.Frame { Size = UDim2.fromScale(1, 1), Active = true, ZIndex = 1 },
			Host.ScrollingFrame "InactiveScroll" {
				Size = UDim2.fromScale(1, 1),
				CanvasSize = UDim2.fromOffset(0, 900),
				ScrollingDirection = Enum.ScrollingDirection.Y,
				Active = false,
				ScrollingEnabled = true,
				ZIndex = 2,
				Host.TextButton {
					Text = "Probe last scroll action",
					Size = UDim2.fromOffset(220, 44),
					Position = UDim2.fromOffset(20, 800),
					ZIndex = 3,
					Activated = function()
						activated += 1
					end,
				},
			},
		}
	end, { size = Vector2.new(320, 260) })
	t.settle(10)
	local http = game:GetService("HttpService")
	local query = { exact = "Probe last scroll action", role = "button" }
	local revealed = http:JSONDecode(probe.call(http:JSONEncode({ command = "reveal", query = query, mode = "touch" })))
	t.check("touch reveals the action above the backdrop", revealed.ok and revealed.value.revealed, revealed)
	local list = t.get(stage, "InactiveScroll", "ScrollingFrame")
	t.check("native scrolling moved without changing Active", list.CanvasPosition.Y > 0 and list.Active == false)
	local tapped = http:JSONDecode(probe.call(http:JSONEncode({ command = "tap", query = query })))
	t.check("the revealed action receives native input", tapped.ok and activated == 1, tapped)
end)

add("scroll-view-canvas-covers-rows-and-gaps", {}, function(t: LiveTest)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return UI.ScrollView "List" {
			gap = 10,
			Size = UDim2.fromOffset(300, 100),
			cell(Host, "A", UDim2.fromOffset(300, 40)),
			cell(Host, "B", UDim2.fromOffset(300, 40)),
			cell(Host, "C", UDim2.fromOffset(300, 40)),
		}
	end, { size = Vector2.new(400, 400) })
	t.settle(10)
	local list = t.get(stage, "List", "ScrollingFrame")
	local a, c = t.get(list, "A", "Frame"), t.get(list, "C", "Frame")
	local padding = list:FindFirstChildWhichIsA("UIPadding")
	local vertical = if padding
		then padding:GetStyled("PaddingTop").Offset + padding:GetStyled("PaddingBottom").Offset
		else 0
	t.near("the canvas holds three rows and two gaps", list.AbsoluteCanvasSize.Y, 140 + vertical, 1)
	t.near("rows advance by their height plus the gap", c.AbsolutePosition.Y - a.AbsolutePosition.Y, 100, 1)
	t.check("the overflowing list scrolls", list.AbsoluteCanvasSize.Y > list.AbsoluteWindowSize.Y)
end)

add("horizontal-scroll-view-steps-along-x", {}, function(t: LiveTest)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local cells: { Instance } = {}
		for index = 1, 5 do
			table.insert(cells, cell(Host, "Cell" .. index, UDim2.new(0, 60, 1, 0)))
		end
		return UI.ScrollView "Rail" {
			axis = "x" :: "x",
			gap = 10,
			Size = UDim2.fromOffset(200, 120),
			table.unpack(cells),
		}
	end, { size = Vector2.new(400, 400) })
	t.settle(10)
	local rail = t.get(stage, "Rail", "ScrollingFrame")
	local first, second = t.get(rail, "Cell1", "Frame"), t.get(rail, "Cell2", "Frame")
	local padding = rail:FindFirstChildWhichIsA("UIPadding")
	local horizontal = if padding
		then padding:GetStyled("PaddingLeft").Offset + padding:GetStyled("PaddingRight").Offset
		else 0
	t.near("cells advance along x by width plus gap", second.AbsolutePosition.X - first.AbsolutePosition.X, 70, 1)
	t.near("the canvas extent is horizontal", rail.AbsoluteCanvasSize.X, 340 + horizontal, 1)
	t.near("a full-height cell fills the window height", first.AbsoluteSize.Y, rail.AbsoluteWindowSize.Y, 1)
	t.check("the rail scrolls sideways, not down", rail.AbsoluteCanvasSize.Y <= rail.AbsoluteWindowSize.Y + 1, {
		canvas = rail.AbsoluteCanvasSize,
		window = rail.AbsoluteWindowSize,
	})
end)

add("fill-stack-preserves-overflow-and-recovers", {}, function(t: LiveTest)
	for _, theme in t.themes do
		local C = t.Facet.Compose
		local size = C.cell(Vector2.new(390, 600))
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return UI.ScrollView "Viewport" {
				UI.VStack "Page" {
					width = "fill" :: "fill",
					height = "fill" :: "fill",
					gap = 0,
					UI.fill(),
					Host.Frame { Name = "Header", Size = UDim2.new(1, 0, 0, 500) },
					UI.VStack "Pane" {
						width = "fill" :: "fill",
						height = "fill" :: "fill",
						UI.fill(),
						Host.UISizeConstraint { MinSize = Vector2.new(0, 320) },
						UI.Button { Name = "Last", label = "Last item" },
					},
				},
			}
		end, { theme = theme.package, size = size })
		local viewport, page, pane =
			t.get(stage, "Viewport", "ScrollingFrame"),
			t.get(stage, "Page", "GuiBase2d"),
			t.get(stage, "Pane", "GuiBase2d")
		for _, height in { 600, 1000, 400, 600 } do
			size:set(Vector2.new(390, height))
			t.settle(30)
			local label = theme.name .. " height " .. height
			t.check(label .. " pane minimum", pane.AbsoluteSize.Y >= 320)
			t.check(label .. " page covers content", page.AbsoluteSize.Y >= 820)
			t.check(label .. " canvas covers page", viewport.AbsoluteCanvasSize.Y >= page.AbsoluteSize.Y - 1)
			local before = page.AbsoluteSize.Y
			t.settle(30)
			t.near(label .. " size settles", page.AbsoluteSize.Y, before)
			viewport.CanvasPosition = Vector2.new(0, 10000)
			t.settle()
			t.check(
				label .. " pane bottom reachable",
				pane.AbsolutePosition.Y + pane.AbsoluteSize.Y
					<= viewport.AbsolutePosition.Y + viewport.AbsoluteWindowSize.Y + 1
			)
		end
	end
end)

add("sheet-content-clears-theme-frame", {}, function(t: LiveTest)
	for _, theme in t.themes do
		if theme.name ~= "Neutral" and theme.name ~= "fantasy_parchment" and theme.name ~= "fantasy_ornate" then
			continue
		end
		for _, placement in { "bottom", "side" } do
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, C: ComposeModule)
				return UI.Sheet {
					title = "Search & options with a title that wraps",
					placement = placement :: "side" | "bottom",
					isPresented = C.cell(true),
					detent = C.cell("large"),
					detents = { "large" :: "large" },
					contentInset = "none" :: "none",
					content = function(): Instance
						return Host.Frame { Size = UDim2.new(1, 0, 0, 1000) }
					end,
					actions = { { id = "Done", label = "Done", onActivate = function() end } },
				}
			end, { theme = theme.package, size = Vector2.new(390, 640) })
			t.settle(20)
			local panel = t.get(assert(stage.Parent), "SheetPanel", "Frame")
			local title = t.maybe(t.find(panel, "Title"), "TextLabel")
			if t.visible(assert(title)) then
				assert(title).TextSize = 32
				t.settle(12)
				t.inside(
					theme.name .. placement .. " enlarged title",
					assert(title),
					t.as(assert(title).Parent, "Frame")
				)
			else
				local caption = t.get(panel, "PlaqueCaption", "TextLabel")
				t.check(
					theme.name .. placement .. " skin paints the title",
					t.visible(caption) and caption.Text == assert(title).Text
				)
				t.check(theme.name .. placement .. " skin title fits", t.fits(caption))
				t.inside(theme.name .. placement .. " skin title stays on screen", caption, stage)
			end
			local chrome = theme.package.chrome
			local skin = chrome and chrome.panel
			local carve: { left: number?, right: number? } = if skin then skin.contentInsets or {} else {}
			for _, name in { "Header", "SheetContent", "Actions" } do
				local node = t.get(panel, name, "GuiObject")
				local label = theme.name .. " " .. placement .. " " .. name
				t.check(
					label .. " clears left art and spacing",
					node.AbsolutePosition.X - panel.AbsolutePosition.X >= (carve.left or 0) + 16 - 1
				)
				t.check(
					label .. " clears right art and spacing",
					node.AbsolutePosition.X + node.AbsoluteSize.X
						<= panel.AbsolutePosition.X + panel.AbsoluteSize.X - (carve.right or 0) - 16 + 1
				)
				t.inside(label .. " stays in panel", node, panel)
			end
		end
	end
end)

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
