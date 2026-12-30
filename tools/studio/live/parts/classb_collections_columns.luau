--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local Players = game:GetService("Players")
local Cards = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_collections_cards)
type RacerColumn = typeof(require("@repo/tools/typecheck/live").RacerColumn)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type NumberMapCell = typeof(require("@repo/tools/typecheck/aliases").NumberMapCell)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local rows = Cards.rows
local racers = Cards.racers
local rowOf = Cards.rowOf
local cases: { Case } = {}

local add = Kit.add(cases)

local function hitOrder(at: Vector2): { GuiObject }
	return (Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):GetGuiObjectsAtPosition(at.X, at.Y)
end

add("fill-column-floors-and-hit-order", {}, function(t)
	local function mount(width: number, columns: { RacerColumn }, widths: NumberMapCell?)
		t.cleanup()
		return t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			return racers(UI, "Racers", {
				from = rows(6),
				key = "id",
				selectionMode = "single" :: "single",
				widths = widths or Compose.cell({}),
				columns = columns,
			})
		end, { size = Vector2.new(width, 400), frames = 20 })
	end
	local function width(stage: Frame, id: string): number
		local header = t.find(stage, "Header")
		local node = header and header:FindFirstChild(id)
		return if node then t.as(node, "Frame").AbsoluteSize.X else -1
	end
	local narrow = mount(300, {
		{ id = "name", label = "Name", minWidth = 120, priority = "always" },
		{ id = "artist", label = "Artist", minWidth = 100, priority = "always" },
		{ id = "laps", label = "Laps", width = 96, priority = "always" },
	})
	t.note("narrow widths", { width(narrow, "name"), width(narrow, "artist"), width(narrow, "laps") })
	t.near("at 300 px the name floor binds at 120", width(narrow, "name"), 120, 0.5)
	t.near("at 300 px the artist floor binds at 100", width(narrow, "artist"), 100, 0.5)
	t.near("the fixed column keeps 96", width(narrow, "laps"), 96, 0.5)
	local mixed = mount(300, {
		{ id = "name", label = "Name", priority = "always" },
		{ id = "artist", label = "Artist", minWidth = 200, priority = "always" },
	})
	local header = t.get(mixed, "Header", "ScrollingFrame")
	t.note("mixed widths", { width(mixed, "name"), width(mixed, "artist"), header.AbsoluteSize.X })
	t.check("the floored fill never goes below its floor", width(mixed, "artist") >= 199.5, width(mixed, "artist"))
	t.near(
		"the two fills take the whole header between them",
		width(mixed, "name") + width(mixed, "artist"),
		header.AbsoluteSize.X,
		0.5
	)
	local primaryFloor = 48
	local textInsets = t.maybe(t.find(mixed, "CellTextInsets"), "TextLabel")
	t.check("the primary column has its native inset probe", textInsets ~= nil)
	local firstRow = nil
	for _, node in t.get(mixed, "Body", "ScrollingFrame"):GetDescendants() do
		if node.Name == "Row" and node:IsA("GuiObject") and t.visible(node) then
			local cell = node:FindFirstChild("name", true)
			local natural = cell and cell:FindFirstChild("Undisclosed", true)
			local value = cell and cell:FindFirstChild("Value", true)
			if natural and value then
				local padding = value:FindFirstChildWhichIsA("UIPadding")
				local inset = if padding
					then padding:GetStyled("PaddingLeft").Offset + padding:GetStyled("PaddingRight").Offset
					else math.max(16, if textInsets then textInsets.AbsoluteSize.X else 0)
				primaryFloor = math.max(primaryFloor, math.ceil(t.as(natural, "TextLabel").TextBounds.X) + inset)
				t.check("primary row text fits before the remaining width is shared", t.as(value, "TextLabel").TextFits)
				firstRow = node
			end
		end
	end
	t.note("measured primary floor", primaryFloor)
	t.check("the primary column has measured row text", firstRow ~= nil)
	t.near(
		"the fills share growth after reserving primary text",
		width(mixed, "artist") - width(mixed, "name"),
		200 - primaryFloor,
		1
	)
	local wide = mount(900, {
		{ id = "name", label = "Name", minWidth = 120, priority = "always" },
		{ id = "artist", label = "Artist", minWidth = 100, priority = "always" },
		{ id = "laps", label = "Laps", width = 96, priority = "always" },
	})
	header = t.get(wide, "Header", "ScrollingFrame")
	t.note("wide widths", { width(wide, "name"), width(wide, "artist"), header.AbsoluteSize.X })
	t.near(
		"wide, the fills and the fixed column fill the header",
		width(wide, "name") + width(wide, "artist") + width(wide, "laps"),
		header.AbsoluteSize.X,
		0.5
	)
	t.near("wide, the fills grow equally from their floors", width(wide, "name") - width(wide, "artist"), 20, 1)
	t.check("wide, both fills are above their floors", width(wide, "artist") > 150, width(wide, "artist"))
	local widths: NumberMapCell
	local sorted = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local columns430: { RacerColumn } = {
			{ id = "name", label = "Name" },
			{ id = "laps", label = "Laps", width = 96 },
		}
		widths = Compose.cell({})
		return racers(UI, "Hits", {
			from = rows(6),
			key = "id",
			selectionMode = "single" :: "single",
			widths = widths,
			columns = columns430,
		})
	end, { size = Vector2.new(600, 400), frames = 20 })
	widths:set({ name = 220 })
	t.settle(8)
	for _, key in { "r1", "r2", "r3" } do
		local row = rowOf(sorted, key)
		local value = row and row:FindFirstChild("name", true)
		value = value and value:FindFirstChild("Value")
		local hit = row and row:FindFirstChild("RowHit", true)
		t.check(`{key} has a value and a hit`, value ~= nil and hit ~= nil)
		if value and hit then
			t.near(
				`{key} resized name column is 220`,
				t.as(t.as(value, "GuiObject").Parent, "GuiObject").AbsoluteSize.X,
				220,
				0.5
			)
			local center = t.as(value, "TextLabel").AbsolutePosition + t.as(value, "TextLabel").AbsoluteSize / 2
			local order = hitOrder(center)
			local valueAt, hitAt =
				table.find(order, t.as(value, "GuiObject")), table.find(order, t.as(hit, "GuiObject"))
			t.check(
				`{key} the cell value is above the row hit`,
				valueAt ~= nil and hitAt ~= nil and valueAt < hitAt,
				{ valueAt, hitAt }
			)
		end
	end
end)

add("cell-insets-and-header-contrast", {}, function(t)
	local stage = t.mount(function(UI: FacetControls)
		local columns465: { RacerColumn } = {
			{ id = "name", label = "Name" },
			{ id = "laps", label = "Laps", width = 120 },
		}
		return racers(UI, "Racers", {
			from = rows(4),
			key = "id",
			columns = columns465,
		})
	end, { size = Vector2.new(600, 400), frames = 20 })
	local header = t.get(stage, "Header", "ScrollingFrame")
	local nameHeader = t.as(header:FindFirstChild("name"), "Frame")
	local row = rowOf(stage, "r1")
	local cell = row and row:FindFirstChild("name", true)
	local value = cell and cell:FindFirstChild("Value")
	local sort = nameHeader:FindFirstChild("Sort")
	t.check("the cell and header title exist", value ~= nil and sort ~= nil)
	if not value or not sort then
		return
	end
	local gui = stage:FindFirstAncestorWhichIsA("ScreenGui")
	local link: StyleLink? = if gui then gui:FindFirstChildWhichIsA("StyleLink") :: StyleLink? else nil
	local sheet: Instance? = if link and link.StyleSheet
		then link.StyleSheet
		elseif gui then gui:FindFirstChildWhichIsA("StyleSheet")
		else nil
	local function rulePadding(node: Instance): UDim?
		local found: UDim? = nil
		for _, rule in if sheet then (sheet :: Instance):GetChildren() else {} do
			if rule:IsA("StyleRule") then
				for selector in string.gmatch(rule.Selector, "[^,]+") do
					local tag = string.match(selector, "^%s*%.([%w%-]+)::UIPadding%s*$")
					local padding = if tag and node:HasTag(tag) then rule:GetProperty("PaddingLeft") else nil
					if typeof(padding) == "UDim" then
						found = padding
					end
				end
			end
		end
		return found
	end
	local function textLeft(node: Instance): number
		assert(node:IsA("GuiObject"))
		local left = node.AbsolutePosition.X
		local component = node:FindFirstChildWhichIsA("UIPadding")
		local padding = if component then component:GetStyled("PaddingLeft") else rulePadding(node)
		if padding then
			left += padding.Offset + padding.Scale * node.AbsoluteSize.X
		end
		return left
	end
	local caption = nil
	for _, node in sort:GetDescendants() do
		if node:IsA("TextLabel") and node.ContentText ~= "" then
			caption = node
		end
	end
	local titleNode = caption or sort
	t.note("value", {
		x = t.as(value, "TextLabel").AbsolutePosition.X,
		w = t.as(value, "TextLabel").AbsoluteSize.X,
		padded = textLeft(value),
	})
	t.check(
		"the cell value takes its inset from a UIPadding component or a UIPadding style rule",
		value:FindFirstChildWhichIsA("UIPadding") ~= nil or rulePadding(value) ~= nil,
		value:GetTags()
	)
	t.note("cell", {
		x = t.as(cell, "Frame").AbsolutePosition.X,
		y = t.as(cell, "Frame").AbsolutePosition.Y,
		h = t.as(cell, "Frame").AbsoluteSize.Y,
	})
	t.note("title", { x = titleNode.AbsolutePosition.X, padded = textLeft(titleNode), name = titleNode.Name })
	t.note(
		"sort children",
		(function()
			local names = {}
			for _, child in sort:GetChildren() do
				table.insert(names, child.ClassName .. ":" .. child.Name)
			end
			return names
		end)()
	)
	local inset = textLeft(value) - t.as(cell, "Frame").AbsolutePosition.X
	t.check("cell text is inset from the cell left edge", inset >= 8, inset)
	t.near(
		"cell text starts where the header title starts",
		textLeft(value) - t.as(cell, "Frame").AbsolutePosition.X,
		textLeft(titleNode) - nameHeader.AbsolutePosition.X,
		0.5
	)
	local top = t.as(value, "TextLabel").AbsolutePosition.Y
		+ (t.as(value, "TextLabel").AbsoluteSize.Y - t.as(value, "TextLabel").TextBounds.Y) / 2
	local bottom = t.as(cell, "Frame").AbsolutePosition.Y
		+ t.as(cell, "Frame").AbsoluteSize.Y
		- (top + t.as(value, "TextLabel").TextBounds.Y)
	t.near("cell text is centred vertically", top - t.as(cell, "Frame").AbsolutePosition.Y, bottom, 1)
	local content = value:GetStyled("TextColor3")
	local title = titleNode:GetStyled("TextColor3")
	t.note("colors", { value = tostring(content), title = tostring(title) })
	t.check(
		"the header title uses the full content color of the cells",
		title == content,
		{ tostring(title), tostring(content) }
	)
end)

add("page-scroll-moves-the-table-body", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local columns566: { RacerColumn } = { { id = "name", label = "Name" } }
		return Host.ScrollingFrame "Page" {
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.fromOffset(0, 1600),
			BackgroundTransparency = 1,
			Host.Frame "Spacer" { Size = UDim2.fromOffset(10, 200), BackgroundTransparency = 1 },
			Host.Frame "Holder" {
				Position = UDim2.fromOffset(0, 200),
				Size = UDim2.fromOffset(500, 600),
				BackgroundTransparency = 1,
				racers(UI, "Racers", {
					from = rows(12),
					key = "id",
					scrolls = false,
					reorderable = true,
					editing = Compose.cell(true),
					onReorder = function() end,
					columns = columns566,
				}),
			},
		}
	end, { size = Vector2.new(600, 500), frames = 20 })
	local page = t.get(stage, "Page", "ScrollingFrame")
	local body = t.maybe(t.find(stage, "Body"), "ScrollingFrame")
	local handle = rowOf(assert(body), "r1")
		and assert(t.as(rowOf(assert(body), "r1"), "Frame"):FindFirstChild("Move", true))
	t.check("the body and a handle mounted", body ~= nil and handle ~= nil)
	if not body or not handle then
		return
	end
	local before, handleBefore = body.AbsolutePosition, t.as(handle, "TextButton").AbsolutePosition
	page.CanvasPosition = Vector2.new(0, 120)
	t.settle(4)
	t.near("the page scrolled 120", page.CanvasPosition.Y, 120, 0.01)
	t.near("the body moved up by exactly the page scroll", body.AbsolutePosition.Y, before.Y - 120, 0.01)
	t.near(
		"the handle moved up by exactly the page scroll",
		t.as(handle, "TextButton").AbsolutePosition.Y,
		handleBefore.Y - 120,
		0.01
	)
	t.near("the body kept its canvas offset", body.CanvasPosition.Y, 0, 0.01)
end)

local function clampCase(t: LiveTest, direction: "horizontal" | "vertical", kind: string)
	local stage = t.mount(function(UI: FacetControls)
		local spec = {
			from = rows(200),
			key = "id",
			itemSize = 40,
			measure = false,
			direction = direction,
			render = function(current)
				return UI.Text { Name = "Text", text = current:peek().name, Size = UDim2.fromScale(1, 1) }
			end,
			Size = if direction == "horizontal" then UDim2.fromOffset(470, 300) else UDim2.fromOffset(300, 190),
		}
		if kind == "grid" then
			spec.columns = 4
			spec.itemSize = 100
			spec.Size = if direction == "horizontal" then UDim2.fromOffset(450, 400) else UDim2.fromOffset(400, 250)
			return UI.VirtualGrid(spec)
		end
		return UI.VirtualList(spec)
	end, { size = Vector2.new(800, 600), frames = 20 })
	local root = assert(stage:FindFirstChildWhichIsA("ScrollingFrame", true))
	local horizontal = direction == "horizontal"
	local where = `{kind} {direction}`
	t.note(where .. " window", root.AbsoluteWindowSize)
	local window = t.rect(root)
	local extent = if kind == "grid" then 100 else 40
	local window_main = if horizontal then root.AbsoluteWindowSize.X else root.AbsoluteWindowSize.Y
	local lastIndex = math.floor(window_main / extent) + 1
	local partialKey = if kind == "grid" then "r" .. ((lastIndex - 1) * 4 + 1) else "r" .. lastIndex
	local partial = t.maybe(rowOf(root, partialKey), "Frame")
	t.check(where .. " the partial line is mounted", partial ~= nil, partialKey)
	if partial then
		local seen = t.clipped(partial)
		local expected = window_main - (lastIndex - 1) * extent
		t.check(where .. " the partial line is visible", seen ~= nil)
		if seen then
			t.near(
				where .. " the partial line is cropped at the window edge",
				if horizontal then seen.w else seen.h,
				expected,
				0.5
			)
			t.inside(where .. " the visible part lies inside the window", seen, {
				x = window.x,
				y = window.y,
				r = window.x + root.AbsoluteWindowSize.X,
				b = window.y + root.AbsoluteWindowSize.Y,
				w = 0,
				h = 0,
			})
		end
	end
	root.CanvasPosition = if horizontal then Vector2.new(-300, 0) else Vector2.new(0, -300)
	t.settle(4)
	t.near(
		where .. " the engine clamps a negative offset to 0",
		if horizontal then root.CanvasPosition.X else root.CanvasPosition.Y,
		0,
		0.01
	)
	t.check(where .. " the first line stays mounted", rowOf(root, "r1") ~= nil)
	local first = t.maybe(rowOf(root, "r1"), "Frame")
	if first then
		t.near(
			where .. " the first line sits at the window start",
			if horizontal then first.AbsolutePosition.X else first.AbsolutePosition.Y,
			if horizontal then window.x else window.y,
			0.5
		)
	end
	root.CanvasPosition = if horizontal then Vector2.new(1e6, 0) else Vector2.new(0, 1e6)
	t.settle(6)
	local max = if horizontal
		then root.AbsoluteCanvasSize.X - root.AbsoluteWindowSize.X
		else root.AbsoluteCanvasSize.Y - root.AbsoluteWindowSize.Y
	t.near(
		where .. " the engine clamps a huge offset to the canvas end",
		if horizontal then root.CanvasPosition.X else root.CanvasPosition.Y,
		max,
		0.5
	)
	t.check(where .. " the last item is mounted at the end", rowOf(root, "r200") ~= nil)
end

add("partial-lines-crop-and-offsets-clamp", {}, function(t)
	clampCase(t, "vertical", "list")
	t.cleanup()
	clampCase(t, "vertical", "grid")
	t.cleanup()
	clampCase(t, "horizontal", "grid")
	t.cleanup()
	clampCase(t, "horizontal", "list")
end)

add("tray-actions-meet-the-touch-floor", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local trailingActions: { RowAction } = {
			{ id = "flag", label = "Flag" },
			{ id = "delete", label = "Delete", role = "destructive" },
		}
		return UI.RowActions "Row" {
			open = Compose.cell("trailing" :: "leading" | "trailing" | nil),
			Size = UDim2.new(0, 400, 0, 44),
			content = UI.Text { text = "Row" },
			trailing = trailingActions,
		}
	end, { size = Vector2.new(600, 300), frames = 30 })
	local row = t.find(stage, "Row")
	local tray = row and row:FindFirstChild("trailing")
	t.check("the tray is open", tray ~= nil and t.as(tray, "Frame").Visible and t.as(tray, "Frame").AbsoluteSize.X > 0)
	if not tray then
		return
	end
	for _, id in { "flag", "delete" } do
		local button = t.maybe(tray:FindFirstChild(id), "TextButton")
		t.check(`{id} is a selectable button`, button ~= nil and button:IsA("GuiButton") and button.Selectable)
		if button then
			t.check(`{id} is at least 44 px tall`, button.AbsoluteSize.Y >= 43.5, button.AbsoluteSize)
			t.check(`{id} label fits`, t.fits(button) or (function()
				for _, node in button:GetDescendants() do
					if node:IsA("TextLabel") and node.ContentText ~= "" then
						return t.fits(node)
					end
				end
				return false
			end)())
		end
	end
	local delete, flag =
		t.maybe(tray:FindFirstChild("delete"), "TextButton"), t.maybe(tray:FindFirstChild("flag"), "TextButton")
	if delete and flag then
		local danger, plain = delete:GetStyled("BackgroundColor3"), flag:GetStyled("BackgroundColor3")
		t.note("plates", {
			delete = { tostring(danger), delete:GetTags(), delete.BackgroundTransparency },
			flag = { tostring(plain), flag:GetTags(), flag.BackgroundTransparency },
		})
		t.check(
			"the destructive plate paints differently from the default plate",
			danger ~= plain,
			{ tostring(danger), tostring(plain) }
		)
	end
end)

return { cases = cases }
