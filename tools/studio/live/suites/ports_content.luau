--!strict
type Step = typeof(require("@repo/tools/typecheck/aliases").Step)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type LiveEnvironment = typeof(require("@repo/tools/typecheck/live").MountEnvironment)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type MenuSpec = typeof(require("@repo/tools/typecheck/aliases").MenuSpec)
type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
type NumberMenuSpec = typeof(require("@repo/tools/typecheck/aliases").NumberMenuSpec)
type NumberMenuChoice = typeof(require("@repo/tools/typecheck/aliases").NumberMenuChoice)
type NumberMenuItem = typeof(require("@repo/tools/typecheck/aliases").NumberMenuItem)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringMenuItem = typeof(require("@repo/tools/typecheck/aliases").StringMenuItem)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type FrameProps = typeof(require("@repo/tools/typecheck/aliases").FrameProps)

type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type StringReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").StringReadOnlyValue)
type NumberReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").NumberReadOnlyValue)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run })
end

add("stage-draft-preview", {}, function(t)
	local color = t.Facet.Compose.cell(Color3.fromRGB(40, 210, 230))
	local root = t.mount(function(UI)
		return UI.Stage "Preview" {
			Size = UDim2.fromOffset(320, 180),
			camera = CFrame.lookAt(Vector3.new(4, 3, 6), Vector3.zero),
			content = function(runtime, world)
				local Host = runtime.constructors
				Host.Part "Object" {
					Parent = t.Facet.Compose.static(world),
					Anchored = true,
					Size = Vector3.new(2, 2, 2),
					Color = color,
				}
				return nil
			end,
		}
	end, { frames = 30 })
	local preview = t.get(root, "Preview", "ViewportFrame")
	local camera = preview.CurrentCamera
	local part = t.maybe(t.find(root, "Object"), "Part")
	t.check("stage owns its native camera", camera ~= nil and camera.Parent == preview)
	t.check("preview object belongs to the world", part ~= nil and t.as(part.Parent, "WorldModel"):IsA("WorldModel"))
	color:set(Color3.fromRGB(235, 50, 70))
	t.settle(4)
	t.check(
		"draft changes update the retained preview",
		assert(part).Color == color:peek() and t.find(root, "Object") == part
	)
end)

add("screen-header-and-scroll-share-height", {}, function(t)
	for _, size in { Vector2.new(900, 650), Vector2.new(390, 700), Vector2.new(740, 300) } do
		local root = t.mount(function(UI)
			return UI.Screen "Inventory" {
				UI.NavBar "Header" {
					title = "Inventory and equipment customization",
					onBack = function() end,
				},
				UI.ScrollView "Body" {
					UI.fill(),
					UI.Text { text = string.rep("Choose an item. ", 200), wrap = true },
				},
			}
		end, { size = size, frames = 40 })
		local page = t.rect(t.get(root, "Inventory", "Frame"))
		local header = t.rect(t.get(root, "Header", "Frame"))
		local body = t.rect(t.get(root, "Body", "ScrollingFrame"))
		t.note("page geometry", { size = size, page = page, header = header, body = body })
		t.check("header stays inside page width", header.x >= page.x and header.x + header.w <= page.x + page.w + 1)
		t.check("scroll body starts below header", body.y >= header.y + header.h - 1)
		t.check("scroll body fits remaining height", body.h > 0 and body.y + body.h <= page.y + page.h + 1)
	end
end)

add("card-list-lift-keeps-layout-stable", {}, function(t)
	local width = t.Facet.Compose.cell(420)
	local caption = t.Facet.Compose.cell("Fast coastal circuit")
	local votes = 0
	local stage = t.mount(function(UI)
		return UI.VStack "TrackVotes" {
			width = width,
			gap = "m",
			UI.Card "Harbor" {
				title = "Harbor Sprint",
				caption = caption,
				primaryAction = {
					label = "Vote Harbor",
					onActivate = function()
						votes += 1
					end,
				},
			},
			UI.Card "Midnight" {
				title = "Midnight Circuit",
				caption = "Technical city circuit",
				primaryAction = { label = "Vote Midnight", onActivate = function() end },
			},
		}
	end, { size = Vector2.new(900, 600), motionLevel = "normal", frames = 40 })
	local card = t.get(stage, "Harbor", "GuiBase2d")
	local neighbor = t.get(stage, "Midnight", "GuiBase2d")
	local before, neighborBefore = t.rect(card), t.rect(neighbor)
	GuiService.SelectedObject = t.get(card, "Primary", "GuiObject")
	t.settle(60)
	local after, neighborAfter = t.rect(card), t.rect(neighbor)
	t.check("focused card engages the shared lift", card:GetAttribute("FacetLifting") == true)
	t.note("card before and after lift", { before = before, after = after })
	t.note("neighbor before and after lift", { before = neighborBefore, after = neighborAfter })
	t.near("lift preserves the horizontal center", after.x + after.w / 2, before.x + before.w / 2, 0.5)
	t.near("lift preserves the vertical center", after.y + after.h / 2, before.y + before.h / 2, 0.5)
	t.near("lift does not move the next card beyond native pixel rounding", neighborAfter.y, neighborBefore.y, 1)
	local paint = card:FindFirstChild("FeedbackPaint", true) or card
	local visual = t.rect(t.as(paint, "GuiBase2d"))
	t.check("engagement still visually enlarges the card", visual.w > before.w + 1)
	t.near("lifted paint stays centered horizontally", visual.x + visual.w / 2, before.x + before.w / 2, 0.5)
	t.near("lifted paint stays centered vertically", visual.y + visual.h / 2, before.y + before.h / 2, 0.5)
	width:set(320)
	t.settle(60)
	t.near("engaged card follows a narrower parent", t.rect(card).w, 320, 0.5)
	local compact = t.rect(card)
	caption:set(string.rep("Fast coastal circuit with tight corners. ", 8))
	t.settle(60)
	t.check("engaged card grows for longer content", t.rect(card).h > compact.h + 10)
	caption:set("Fast coastal circuit")
	t.settle(60)
	t.near("engaged card shrinks when content returns", t.rect(card).h, compact.h, 1)
	GuiService.SelectedObject = nil
	t.settle(60)
	t.near("card keeps the new width after leaving", t.rect(card).w, 320, 0.5)
	local virtual = UserInputService:CreateVirtualInput()
	assert(virtual:IsA("VirtualInput"))
	local inset = GuiService:GetGuiInset()
	local body = t.get(card, "Body", "GuiBase2d")
	local rested, nextRested = t.rect(card), t.rect(neighbor)
	local displacement = 0
	local watch = game:GetService("RunService").PreRender:Connect(function()
		displacement = math.max(displacement, math.abs(neighbor.AbsolutePosition.Y - nextRested.y))
	end)
	virtual:SendMousePosition(body.AbsolutePosition + body.AbsoluteSize / 2 + inset)
	t.settle(60)
	t.check("native pointer hover engages the card", card:GetAttribute("FacetHovered") == true)
	t.near("hover keeps the layout width", t.rect(card).w, rested.w, 1)
	t.near("hover keeps the next card in place", t.rect(neighbor).y, nextRested.y, 1)
	local primary = t.get(card, "Primary", "GuiBase2d")
	local target = primary.AbsolutePosition + primary.AbsoluteSize / 2 + inset
	virtual:SendMousePosition(target)
	virtual:SendMouseButton(target, Enum.UserInputType.MouseButton1, true)
	t.settle(2)
	virtual:SendMouseButton(target, Enum.UserInputType.MouseButton1, false)
	t.settle(8)
	t.check("lifted primary action accepts one native click", votes == 1, votes)
	virtual:SendMousePosition(Vector2.new(800, 550) + inset)
	t.settle(60)
	watch:Disconnect()
	t.check("hover animation keeps neighboring layout stable", displacement <= 1, displacement)
	t.check("native pointer exit releases hover", card:GetAttribute("FacetHovered") == false)
	t.note("card after pointer exit", {
		selected = if GuiService.SelectedObject then GuiService.SelectedObject:GetFullName() else "none",
		engaged = card:GetAttribute("FacetEngaged"),
		focused = card:GetAttribute("FacetFocusWithin"),
		lifting = card:GetAttribute("FacetLifting"),
	})
	GuiService.SelectedObject = nil
	t.settle(60)
	t.check("card leaves engagement after focus clears", card:GetAttribute("FacetEngaged") == false)
	t.check("idle card releases its temporary paint layer", card:FindFirstChild("FeedbackLayer", true) == nil)
end)

add("hug-sheet-card-hover-keeps-layout-stable", {}, function(t)
	local shown = t.Facet.Compose.cell(true)
	local stage = t.mount(function(UI)
		return UI.Sheet {
			title = "Upgrades",
			isPresented = shown,
			placement = "center",
			detents = { "hug" },
			width = "wide",
			content = function()
				return UI.AdaptiveStack "UpgradeCards" {
					gap = "m",
					width = "fill",
					UI.Card "Blade" {
						title = "Blade Width",
						caption = "Level 1 of 5  ·  6 > 7.5 studs",
						Size = UDim2.fromOffset(210, 0),
						primaryAction = { label = "60", onActivate = function() end },
					},
					UI.Card "Speed" {
						title = "Speed",
						caption = "Level 1 of 5  ·  24 > 27.5 speed",
						Size = UDim2.fromOffset(210, 0),
						primaryAction = { label = "60", onActivate = function() end },
					},
				}
			end,
		}
	end, { size = Vector2.new(900, 650), motionLevel = "normal", frames = 80 })
	local layer = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local panel, card = t.get(assert(layer), "SheetPanel", "GuiBase2d"), t.get(assert(layer), "Speed", "GuiBase2d")
	GuiService.SelectedObject = nil
	local virtual = UserInputService:CreateVirtualInput()
	assert(virtual:IsA("VirtualInput"))
	local inset = GuiService:GetGuiInset()
	virtual:SendMousePosition(Vector2.new(5, 5) + inset)
	t.settle(80)
	local before, rested = t.rect(panel), t.rect(card)
	local movement = 0
	local watch = game:GetService("RunService").PreRender:Connect(function()
		movement = math.max(movement, math.abs(panel.AbsoluteSize.Y - before.h))
	end)
	local body = t.get(card, "Body", "GuiBase2d")
	virtual:SendMousePosition(body.AbsolutePosition + body.AbsoluteSize / 2 + inset)
	t.settle(80)
	t.check("pointer engages card", card:GetAttribute("FacetHovered") == true)
	t.note("hover geometry", { before = before, after = t.rect(panel), cardBefore = rested, cardAfter = t.rect(card) })
	t.near("hover preserves hugging sheet height", t.rect(panel).h, before.h, 1)
	t.near("hover preserves card layout height", t.rect(card).h, rested.h, 1)
	virtual:SendMousePosition(Vector2.new(5, 5) + inset)
	t.settle(80)
	watch:Disconnect()
	t.check("hover and exit keep sheet stable on every frame", movement <= 1, movement)
end)

local function interactive<V>(
	id: string,
	contracts: { string },
	plan: string,
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () }
)
	table.insert(cases, { id = id, contracts = contracts, plan = plan, setup = setup, steps = steps })
end

local function selectedName(): string
	local selected = GuiService.SelectedObject
	return if selected then selected.Name else "nil"
end

local function within(node: Instance?, root: Instance?): boolean
	return node ~= nil and root ~= nil and (node == root or node:IsDescendantOf(root))
end

local function visibleNamed(t: LiveTest, root: Instance, name: string): GuiObject?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiObject") and t.visible(node) then
			return node
		end
	end
	return nil
end

local function buttonNamed(root: Instance, name: string): TextButton?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("TextButton") then
			return node
		end
	end
	return nil
end

local function overlap(a: LiveRect, b: LiveRect): boolean
	local w = math.min(a.r, b.r) - math.max(a.x, b.x)
	local h = math.min(a.b, b.b) - math.max(a.y, b.y)
	return w > 0.5 and h > 0.5
end

type NamedRect = { name: string, rect: LiveRect }

local function crossings(named: { NamedRect }): { string }
	local out: { string } = {}
	for i = 1, #named do
		for j = i + 1, #named do
			if overlap(named[i].rect, named[j].rect) then
				table.insert(out, `{named[i].name} x {named[j].name}`)
			end
		end
	end
	return out
end

local function centre(rect: LiveRect): Vector2
	return Vector2.new(rect.x + rect.w / 2, rect.y + rect.h / 2)
end

local function screenPoint(x: number, y: number): { number }
	return { math.floor(x + 0.5), math.floor(y + 0.5) }
end

local function windowRect(frame: GuiObject): LiveRect
	local inner = if frame:IsA("ScrollingFrame") then frame else frame:FindFirstChild("MenuScroll", true) or frame
	assert(inner:IsA("GuiObject"))
	local at = inner.AbsolutePosition
	local size = if inner:IsA("ScrollingFrame") then inner.AbsoluteWindowSize else inner.AbsoluteSize
	return { x = at.X, y = at.Y, w = size.X, h = size.Y, r = at.X + size.X, b = at.Y + size.Y }
end

local function edges(rect: LiveRect): { [string]: number }
	return { x = rect.x, y = rect.y, w = rect.w, h = rect.h }
end

for _, direction in { "vertical", "horizontal" } do
	add(`card-virtual-list-{direction}-lift-containment`, {}, function(t)
		local horizontal = direction == "horizontal"
		local stage = t.mount(function(UI)
			return UI.VirtualList "Cards" {
				Position = UDim2.fromOffset(40, 40),
				Size = UDim2.fromOffset(620, 220),
				from = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 },
				key = function(value: number): number
					return value
				end,
				mode = "all",
				direction = direction,
				itemSize = if horizontal then 240 else 140,
				gap = 20,
				render = function(current: NumberReadOnlyValue)
					return UI.Card(`Card{current:peek()}`)({
						title = `Vehicle {current:peek()}`,
						caption = "Compare handling and speed",
						primaryAction = { label = "Inspect", onActivate = function() end },
					})
				end,
			}
		end, { size = Vector2.new(900, 600), motionLevel = "normal", frames = 40 })
		local list = t.get(stage, "Cards", "ScrollingFrame")
		local virtual = UserInputService:CreateVirtualInput()
		assert(virtual:IsA("VirtualInput"))
		local inset = GuiService:GetGuiInset()
		GuiService.SelectedObject = nil
		for _, index in { 1, 12 } do
			virtual:SendMousePosition(Vector2.new(850, 550) + inset)
			list.CanvasPosition = if index == 1
				then Vector2.zero
				else Vector2.new(
					if horizontal then math.max(0, list.AbsoluteCanvasSize.X - list.AbsoluteWindowSize.X) else 0,
					if horizontal then 0 else math.max(0, list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y)
				)
			t.stable(list, 12, 600)
			local card = t.get(list, `Card{index}`, "Frame")
			local group = t.as(card:FindFirstAncestor("Content"), "CanvasGroup")
			local row = t.as(group.Parent, "Frame")
			local before, rowBefore, groupBefore = t.rect(card), t.rect(row), t.rect(group)
			local canvasBefore = list.AbsoluteCanvasSize
			local body = t.get(card, "Body", "Frame")
			virtual:SendMousePosition(body.AbsolutePosition + body.AbsoluteSize / 2 + inset)
			local deadline = os.clock() + 3
			repeat
				t.settle(1)
			until card:GetAttribute("FacetHovered") == true or os.clock() >= deadline
			t.stable(card, 12, 600)
			t.check(`{index} native pointer engages lift`, card:GetAttribute("FacetHovered") == true)
			local paint = card:FindFirstChild("FeedbackPaint", true) or card
			t.check(`{index} hover visibly enlarges the card`, t.rect(t.as(paint, "Frame")).w > before.w + 1)
			t.inside(`{index} hovered paint stays inside CanvasGroup`, t.as(paint, "Frame"), group, 0.5)
			t.inside(`{index} hovered paint stays inside viewport`, t.rect(t.as(paint, "Frame")), windowRect(list), 0.5)
			local held: { { node: GuiBase2d, rest: LiveRect } } =
				{ { node = row, rest = rowBefore }, { node = group, rest = groupBefore } }
			for _, pair in held do
				local actual, rest = edges(t.rect(pair.node)), edges(pair.rest)
				for _, axis in { "x", "y", "w", "h" } do
					t.near(`{index} hover preserves {pair.node.Name}.{axis}`, actual[axis], rest[axis], 1)
				end
			end
			t.check(`{index} hover preserves canvas extent`, list.AbsoluteCanvasSize == canvasBefore)
			virtual:SendMousePosition(Vector2.new(850, 550) + inset)
			deadline = os.clock() + 3
			repeat
				t.settle(1)
			until card:GetAttribute("FacetHovered") == false or os.clock() >= deadline
			t.stable(card, 12, 600)
			t.check(`{index} native pointer releases hover`, card:GetAttribute("FacetHovered") == false)
			for _, axis in { "x", "y", "w", "h" } do
				t.near(`{index} exit restores card.{axis}`, edges(t.rect(card))[axis], edges(before)[axis], 1)
			end
			t.note(`{index} containment`, { rest = before, hoveredClip = t.rect(group), viewport = windowRect(list) })
		end
	end)
end

local function paginationItems(root: Instance?): { GuiObject }
	local row = root and root:FindFirstChild("Row")
	local items: { GuiObject } = {}
	if not row then
		return items
	end
	for _, child in row:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			table.insert(items, child)
		end
	end
	table.sort(items, function(a: GuiObject, b: GuiObject): boolean
		return a.LayoutOrder < b.LayoutOrder
	end)
	return items
end

local function paginationText(root: Instance?): string
	local out: { string } = {}
	for _, item in paginationItems(root) do
		local page = string.match(item.Name, "^Slot%-(%d+)$")
		if page then
			table.insert(out, page)
		elseif string.match(item.Name, "^gap%-") then
			table.insert(out, "…")
		elseif item.Name == "Label" then
			table.insert(out, if item:IsA("TextLabel") then item.ContentText else "")
		else
			table.insert(out, string.lower(item.Name))
		end
	end
	return table.concat(out, " ")
end

local function settledText(t: LiveTest, root: Instance?): string
	local last = ""
	for index = 1, 12 do
		t.settle(1)
		local now = paginationText(root)
		if index >= 3 and now == last then
			return now
		end
		last = now
	end
	return last
end

local function hasPage(text: string, page: string): boolean
	return string.find(" " .. text .. " ", " " .. page .. " ", 1, true) ~= nil
end

local ARROWS = { First = true, Previous = true, Next = true, Last = true }

add("pagination-fit-narrows-in-order", {}, function(t)
	local width: NumberCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		width = Compose.cell(800)
		local page = Compose.cell(5000)
		return Host.Frame "Holder" {
			BackgroundTransparency = 1,
			Size = function(use: Use)
				return UDim2.fromOffset(use(width), 60)
			end,
			UI.Pagination "Results" {
				page = page,
				pageCount = 9999,
				onChange = function(nextPage: number)
					page:set(nextPage)
				end,
			},
		}
	end, { size = Vector2.new(1280, 720), frames = 12 })
	local root = t.find(stage, "Results")
	t.check("the Results pagination mounts", root ~= nil)
	if not root then
		return
	end
	local states: { string }, widths: { number } = {}, {}
	local narrowest, narrowArrow = math.huge, math.huge
	local overflow = {}
	for w = 800, 100, -5 do
		width:set(w)
		local text = settledText(t, root)
		table.insert(states, text)
		table.insert(widths, w)
		local label = string.find(text, "Page ", 1, true) ~= nil
		for _, item in paginationItems(root) do
			if string.match(item.Name, "^Slot%-") then
				narrowest = math.min(narrowest, item.AbsoluteSize.X)
			elseif ARROWS[item.Name] then
				narrowArrow = math.min(narrowArrow, item.AbsoluteSize.X)
			end
		end
		local row = t.maybe(root:FindFirstChild("Row"), "ScrollingFrame")
		if row and not label and row.AbsoluteCanvasSize.X > w + 1 then
			table.insert(overflow, { w, row.AbsoluteCanvasSize.X })
		end
	end
	local distinct, previous = {}, nil
	for index, text in states do
		if text ~= previous then
			table.insert(distinct, `{widths[index]}: {text}`)
			previous = text
		end
	end
	t.note("states as the width narrows", distinct)
	local function firstMissing(page: string): number
		for index, text in states do
			if string.find(text, "Page ", 1, true) == nil and not hasPage(text, page) then
				return index
			end
		end
		return math.huge
	end
	local labelAt = math.huge
	for index, text in states do
		if string.find(text, "Page 5000 of 9999", 1, true) then
			labelAt = index
			break
		end
	end
	local order = {
		firstMissing("9999"),
		firstMissing("1"),
		firstMissing("5001"),
		firstMissing("4999"),
		labelAt,
	}
	t.note("first width index without 9999, 1, 5001, 4999, and with the label", order)
	t.check(
		"at 800 px the row shows 1 … 4999 5000 5001 … 9999",
		states[1] == "previous 1 … 4999 5000 5001 … 9999 next",
		states[1]
	)
	t.check("9999 drops first", order[1] < order[2], order)
	t.check("then 1", order[2] < order[3], order)
	t.check("then 5001", order[3] < order[4], order)
	t.check("then 4999", order[4] < order[5], order)
	t.check("the label Page 5000 of 9999 shows last", order[5] < math.huge, states[#states])
	t.check("no page slot is narrower than 44 px", narrowest >= 43.5, narrowest)
	t.check("no arrow is narrower than 44 px", narrowArrow >= 43.5, narrowArrow)
	t.check("every numbers row fits its offered width", #overflow == 0, overflow)
end)

local PAGINATIONS = { "Results", "Feed", "Label", "Rtl" }

local function findSection(stage: Frame): Frame?
	for _, node in stage:GetDescendants() do
		if node.Name == "Paging" and node:IsA("Frame") and node:FindFirstChild("Results") then
			return node
		end
	end
	return nil
end

local function sectionPaginations(stage: Frame): (Frame?, { [string]: GuiObject })
	local section = findSection(stage)
	local found: { [string]: GuiObject } = {}
	if section then
		for _, name in PAGINATIONS do
			local root = section:FindFirstChild(name)
			if root and root:IsA("GuiObject") then
				found[name] = root
			end
		end
	end
	return section, found
end

add("pagination-hug-matches-fill", {}, function(t)
	local stage = t.openScenario("paging", { size = Vector2.new(1280, 720) })
	local section, found = sectionPaginations(stage)
	t.check("the Paging section and its four paginations mount", section ~= nil and found.Rtl ~= nil)
	if not section then
		return
	end
	local before: { [string]: { text: string, width: number } } = {}
	for _, name in PAGINATIONS do
		local root = found[name]
		before[name] = { text = settledText(t, root), width = root.AbsoluteSize.X }
	end
	section.AutomaticSize = Enum.AutomaticSize.XY
	t.settle(10)
	for _, name in PAGINATIONS do
		local root = found[name]
		local text = settledText(t, root)
		t.check(`{name} shows the same window in a hugging section`, text == before[name].text, {
			fill = before[name].text,
			hug = text,
		})
		t.check(`{name} keeps a width above zero in a hugging section`, root.AbsoluteSize.X > 44, root.AbsoluteSize)
		t.near(`{name} keeps its width in a hugging section`, root.AbsoluteSize.X, before[name].width, 1)
	end
	t.cleanup()
	local roots: { [string]: GuiObject } = {}
	t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local children: { Child } = {
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
		}
		for index, w in { 360, 330, 240, 190 } do
			for _, kind in { "Fill", "Hug" } :: { "Fill" | "Hug" } do
				local page = Compose.cell(5000)
				local pagination = UI.Pagination {
					Name = `{kind}{w}`,
					page = page,
					pageCount = 9999,
					onChange = function(nextPage: number)
						page:set(nextPage)
					end,
				}
				roots[`{kind}{w}`] = pagination
				table.insert(
					children,
					Host.Frame {
						Name = `{kind}Holder{w}`,
						LayoutOrder = index * 2 + (if kind == "Hug" then 1 else 0),
						BackgroundTransparency = 1,
						Size = if kind == "Fill" then UDim2.fromOffset(w, 44) else UDim2.fromOffset(w, 0),
						AutomaticSize = if kind == "Fill" then Enum.AutomaticSize.None else Enum.AutomaticSize.XY,
						pagination,
					}
				)
			end
		end
		local zero = Compose.cell(5000)
		local hugZero = UI.Pagination {
			Name = "HugZero",
			page = zero,
			pageCount = 9999,
			onChange = function(nextPage: number)
				zero:set(nextPage)
			end,
		}
		roots.HugZero = hugZero
		table.insert(
			children,
			Host.Frame {
				Name = "HugZeroHolder",
				LayoutOrder = 100,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(0, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				hugZero,
			}
		)
		return Host.Frame {
			Name = "Column",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(600, 700),
			table.unpack(children),
		}
	end, { size = Vector2.new(1280, 720), frames = 12 })
	for _, w in { 360, 330, 240, 190 } do
		local fill, hug = roots[`Fill{w}`], roots[`Hug{w}`]
		local a, b = settledText(t, fill), settledText(t, hug)
		t.check(`{w} px: a hugging parent shows the filling window`, a == b and a ~= "", { fill = a, hug = b })
		t.near(`{w} px: the hugged pagination keeps the offered width`, hug.AbsoluteSize.X, w, 1)
	end
	t.note("a zero-offset hugging parent gives the pagination this width", roots.HugZero.AbsoluteSize.X)
end)

interactive(
	"pagination-neighbours-arrive-and-land",
	{},
	"afterDown: with the Refuse toggle selected, press Down once",
	function(t)
		local value = {}
		local alive: BooleanCell, count: NumberCell
		local fixture = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			alive = Compose.cell(true)
			count = Compose.cell(3)
			local page = Compose.cell(2)
			return Host.Frame "ZeroHost" {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Compose.show(alive, function()
					return Host.Frame "ZeroCase" {
						BackgroundTransparency = 1,
						Position = UDim2.fromOffset(700, 40),
						Size = UDim2.fromOffset(500, 300),
						Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
						UI.Button { Name = "Before", label = "Before", LayoutOrder = 1 },
						UI.Pagination {
							Name = "Zero",
							LayoutOrder = 2,
							page = page,
							pageCount = count,
							onChange = function(nextPage: number)
								page:set(nextPage)
							end,
						},
						UI.Button { Name = "After", label = "After", LayoutOrder = 3 },
					}
				end),
			}
		end, { size = Vector2.new(1280, 720), frames = 12 })
		local zero = t.find(fixture, "Zero")
		local target = zero and t.find(zero, "Page-3")
		t.check("the zero-count fixture shows Page-3", target ~= nil)
		if zero and target then
			GuiService.SelectedObject = t.as(target, "TextButton")
			t.settle(2)
			count:set(0)
			t.settle(12)
			local selected = GuiService.SelectedObject
			t.note("selection after the count drops to zero", selectedName())
			t.check("the row shows No pages", paginationText(zero) == "No pages", paginationText(zero))
			local buttons = 0
			for _, node in zero:GetDescendants() do
				if node:IsA("GuiButton") then
					buttons += 1
				end
			end
			t.check("no stop is left inside the row", buttons == 0, buttons)
			t.check(
				"the selection lands on a live neighbour",
				selected ~= nil
					and not within(selected, zero)
					and (selected.Name == "Before" or selected.Name == "After")
					and t.visible(selected),
				selectedName()
			)
		end
		GuiService.SelectedObject = nil
		alive:set(false)
		t.settle(4)
		local stage = t.openScenario("paging", { size = Vector2.new(1280, 720) })
		local section, found = sectionPaginations(stage)
		value.results = found.Results
		value.refuse = section and section:FindFirstChild("Refuse")
		t.check("the Refuse toggle and the Results row are found", value.refuse ~= nil and value.results ~= nil)
		GuiService.SelectedObject = t.as(value.refuse, "TextButton")
		t.check("the Refuse toggle holds the selection", selectedName() == "Refuse", selectedName())
		t.note("input", "The report records the native Down arrow delivered by the driver.")
		return value
	end,
	{
		afterDown = function(t, value)
			local selected = GuiService.SelectedObject
			t.note("selection after Down", selected and selected:GetFullName())
			t.check("Down from Refuse lands inside the Results row", within(selected, value.results), selectedName())
			GuiService.SelectedObject = nil
		end,
	}
)

local function targetsOf(t: LiveTest, root: Instance, where: string, named: { NamedRect })
	for _, item in paginationItems(root) do
		if string.match(item.Name, "^Slot%-") then
			local slot = t.rect(item)
			table.insert(named, { name = `{root.Name}/{item.Name}`, rect = slot })
			t.check(`{where} {root.Name} {item.Name} is at least 44 px`, slot.w >= 43.5 and slot.h >= 43.5, {
				slot.w,
				slot.h,
			})
			local plate = item:FindFirstChildWhichIsA("TextButton")
			if plate then
				local box = t.rect(plate)
				local a, b = centre(box), centre(slot)
				t.check(
					`{where} {root.Name} {item.Name} plate is centred in its slot`,
					math.abs(a.X - b.X) <= 0.75 and math.abs(a.Y - b.Y) <= 0.75,
					{ plate = { box.x, box.y, box.w, box.h }, slot = { slot.x, slot.y, slot.w, slot.h } }
				)
				t.inside(`{where} {root.Name} {item.Name} plate inside its slot`, box, slot, 0.5)
			else
				t.check(`{where} {root.Name} {item.Name} has a plate`, false)
			end
		elseif ARROWS[item.Name] then
			local arrow = t.rect(item)
			table.insert(named, { name = `{root.Name}/{item.Name}`, rect = arrow })
			t.check(`{where} {root.Name} {item.Name} arrow is at least 44 px`, arrow.w >= 43.5 and arrow.h >= 43.5, {
				arrow.w,
				arrow.h,
			})
		end
	end
end

add("pagination-targets-separate-and-centred", {}, function(t)
	for _, size in { Vector2.new(1280, 720), Vector2.new(390, 844) } do
		local where = `{size.X}x{size.Y}`
		local stage = t.openScenario("paging", { size = size })
		local _, found = sectionPaginations(stage)
		for _, name in PAGINATIONS do
			local root = found[name]
			t.check(`{where} {name} found`, root ~= nil)
			if root then
				settledText(t, root)
				local named: { NamedRect } = {}
				targetsOf(t, root, where, named)
				t.note(`{where} {name} row`, paginationText(root))
				local crossed = crossings(named)
				t.check(`{where} {name} targets do not overlap`, #crossed == 0, crossed)
			end
		end
		t.cleanup()
	end
end)

type PaginationExtra = {
	read pageCount: number?,
	read form: "label"?,
	read direction: "rtl"?,
	read hasNext: boolean?,
	read hasPrevious: boolean?,
}

add("pagination-arrows-hold-still", {}, function(t)
	local specs: { { name: string, extra: PaginationExtra, from: number, to: number } } = {
		{ name = "KnownLtr", extra = { pageCount = 12, form = "label" }, from = 9, to = 10 },
		{ name = "KnownRtl", extra = { pageCount = 12, form = "label", direction = "rtl" }, from = 9, to = 10 },
		{ name = "UnknownLtr", extra = { hasNext = true, hasPrevious = true }, from = 9, to = 10 },
		{
			name = "UnknownRtl",
			extra = { hasNext = true, hasPrevious = true, direction = "rtl" },
			from = 99,
			to = 100,
		},
	}
	local pages: { [string]: NumberCell } = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local children: { Child } = {
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
		}
		for index, entry in specs do
			local initialPage: number = entry.from
			local page = Compose.cell(initialPage)
			pages[entry.name] = page
			local extra = entry.extra
			table.insert(
				children,
				UI.Pagination {
					Name = entry.name,
					LayoutOrder = index,
					page = page,
					pageCount = extra.pageCount,
					form = extra.form,
					direction = extra.direction,
					hasNext = extra.hasNext,
					hasPrevious = extra.hasPrevious,
					onChange = function(nextPage: number)
						page:set(nextPage)
					end,
				}
			)
		end
		return Host.Frame {
			Name = "Column",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(600, 400),
			table.unpack(children),
		}
	end, { size = Vector2.new(1280, 720), frames = 12 })
	for _, entry in specs do
		local root = t.find(stage, entry.name)
		t.check(`{entry.name} mounts`, root ~= nil)
		if root then
			settledText(t, root)
			local row = t.maybe(root:FindFirstChild("Row"), "ScrollingFrame")
			local nextArrow, previousArrow = row and row:FindFirstChild("Next"), row and row:FindFirstChild("Previous")
			t.check(`{entry.name} has Next and Previous`, nextArrow ~= nil and previousArrow ~= nil)
			if nextArrow and previousArrow then
				local beforeText = paginationText(root)
				local a, b =
					t.as(nextArrow, "TextButton").AbsolutePosition.X,
					t.as(previousArrow, "TextButton").AbsolutePosition.X
				pages[entry.name]:set(entry.to)
				local afterText = settledText(t, root)
				t.note(`{entry.name} label`, { beforeText, afterText })
				t.near(
					`{entry.name} Next holds still from {entry.from} to {entry.to}`,
					t.as(nextArrow, "TextButton").AbsolutePosition.X,
					a,
					0.5
				)
				t.near(
					`{entry.name} Previous holds still from {entry.from} to {entry.to}`,
					t.as(previousArrow, "TextButton").AbsolutePosition.X,
					b,
					0.5
				)
				local label = t.maybe(assert(assert(row):FindFirstChild("Label")), "TextLabel")
				if label then
					t.check(`{entry.name} label text fits its reservation`, label.TextFits == true, {
						label.ContentText,
						label.TextBounds,
						label.AbsoluteSize,
					})
				end
			end
		end
	end
end)

local STEP_IDS = { "cart", "ship", "pay", "review" }

local function stepCells(t: LiveTest, indicator: Instance): { [string]: GuiObject? }
	local out: { [string]: GuiObject? } = {}
	for _, id in STEP_IDS do
		out[id] = t.maybe(t.find(indicator, "Step-" .. id), "GuiObject")
	end
	return out
end

local function underlineCheck(t: LiveTest, where: string, indicator: Instance, id: string)
	local cells = stepCells(t, indicator)
	local cell, line, strip =
		cells[id], t.maybe(t.find(indicator, "Underline"), "Frame"), t.maybe(t.find(indicator, "Strip"), "Frame")
	t.check(`{where} {id} cell and underline found`, cell ~= nil and line ~= nil and strip ~= nil)
	if not (cell and line and strip) then
		return
	end
	local c, u, s = t.rect(cell), t.rect(line), t.rect(strip)
	t.check(`{where} the underline shows`, line.Visible == true)
	t.near(`{where} the underline starts under {id}`, u.x, c.x, 1)
	t.near(`{where} the underline spans {id}`, u.w, c.w, 1)
	t.near(`{where} the underline sits on the strip's bottom line under {id}`, u.b, s.b, 1)
	t.check(
		`{where} the underline sits in the band under {id}'s column`,
		u.x >= c.x - 1 and u.r <= c.r + 1 and u.y >= c.b - 0.5 and u.b <= s.b + 1,
		{
			underline = { u.x, u.y, u.w, u.h },
			cell = { c.x, c.y, c.w, c.h },
			strip = { s.x, s.y, s.w, s.h },
		}
	)
end

add("steps-underline-follows-and-springs", {}, function(t)
	local stage, built = t.openScenario("steps", { size = Vector2.new(1280, 720), motionLevel = "normal" })
	local indicator = t.find(stage, "Checkout")
	t.check("the Checkout indicator mounts", indicator ~= nil)
	if not indicator then
		return
	end
	t.check(
		"Checkout shows the row at 1280 px",
		indicator:GetAttribute("FacetForm") == "row",
		indicator:GetAttribute("FacetForm")
	)
	local cells = stepCells(t, indicator)
	local first = cells.cart and t.rect(cells.cart)
	for _, id in STEP_IDS do
		local cell = cells[id]
		t.check(`{id} cell found`, cell ~= nil)
		if cell and first then
			local r = t.rect(cell)
			t.near(`{id} shares the row's top edge`, r.y, first.y, 0.5)
			t.near(`{id} shares the row's height`, r.h, first.h, 0.5)
		end
	end
	local spring = assert(t.themes[1].package.metrics.motion.springs).control
	local function settledUnderline(where: string, id: string)
		local line, cell = t.maybe(t.find(indicator, "Underline"), "Frame"), cells[id]
		local started, calm, frames = os.clock(), 0, 0
		local limit = spring.period * 8 * math.max(spring.damping, 1 / spring.damping)
		repeat
			t.settle(1)
			frames += 1
			local aligned = line ~= nil
				and cell ~= nil
				and math.abs(line.AbsolutePosition.X - cell.AbsolutePosition.X) <= 0.5
				and math.abs(line.AbsoluteSize.X - cell.AbsoluteSize.X) <= 0.5
			calm = if aligned then calm + 1 else 0
		until calm >= 4 or os.clock() - started >= limit
		t.note(
			`{where} {id} underline settlement`,
			{ seconds = os.clock() - started, frames = frames, spring = spring }
		)
		t.check(`{where} {id} underline reaches its native target within the theme spring deadline`, calm >= 4)
	end
	for _, id in STEP_IDS do
		built.steps.select(id)
		settledUnderline("motion on", id)
		underlineCheck(t, "motion on", indicator, id)
	end
	local line = t.maybe(t.find(indicator, "Underline"), "Frame")
	if GuiService.ReducedMotionEnabled then
		t.note("not checked", "the spring: GuiService.ReducedMotionEnabled is on in this session")
	elseif line and cells.cart and cells.review then
		local start, finish = line.AbsolutePosition.X, cells.cart.AbsolutePosition.X
		built.steps.select("cart")
		local between = {}
		for _ = 1, 40 do
			t.settle(1)
			local x = line.AbsolutePosition.X
			if math.abs(x - start) > 1 and math.abs(x - finish) > 1 then
				between[math.floor(x + 0.5)] = true
			end
		end
		local count = 0
		for _ in between do
			count += 1
		end
		t.note("underline positions between review and cart", count)
		t.check("the underline passes through several positions on its way to Cart", count >= 3, count)
		settledUnderline("after the spring", "cart")
		underlineCheck(t, "after the spring", indicator, "cart")
	end
	t.cleanup()
	local reducedStage, reducedBuilt = t.openScenario("steps", { size = Vector2.new(1280, 720) })
	local reduced = t.find(reducedStage, "Checkout")
	local reducedLine = reduced and t.find(reduced, "Underline")
	local reducedCells = reduced and stepCells(t, reduced)
	t.check("the reduced-motion copy mounts", reducedLine ~= nil and reducedCells ~= nil)
	if reducedLine and reducedCells and reducedCells.pay then
		reducedBuilt.steps.select("pay")
		t.settle(3)
		local reducedPay = reducedCells.pay :: GuiObject
		t.near(
			"under reduced motion the underline lands under Payment at once",
			t.as(reducedLine, "Frame").AbsolutePosition.X,
			reducedPay.AbsolutePosition.X,
			1
		)
		t.near(
			"under reduced motion the underline takes Payment's width at once",
			t.as(reducedLine, "Frame").AbsoluteSize.X,
			reducedPay.AbsoluteSize.X,
			1
		)
		reducedBuilt.steps.refuse()
		local x = t.as(reducedLine, "Frame").AbsolutePosition.X
		reducedBuilt.steps.select("cart")
		t.settle(6)
		t.near(
			"a refused selection leaves the underline where it was",
			t.as(reducedLine, "Frame").AbsolutePosition.X,
			x,
			0.5
		)
	end
end)

add("steps-number-marker-is-a-circle", {}, function(t)
	local stage = t.openScenario("steps", { size = Vector2.new(1280, 720) })
	local indicator = t.find(stage, "Checkout")
	t.check("the Checkout indicator mounts", indicator ~= nil)
	if not indicator then
		return
	end
	t.note("preferred text size", t.environment.preferredTextSize)
	if t.environment.preferredTextSize ~= "Enum.PreferredTextSize.Largest" then
		t.note(
			"not checked",
			"the largest preferred text size: scripts cannot set it; this run checks the circle at the current size"
		)
	end
	local circles = 0
	for _, id in STEP_IDS do
		local cell = t.find(indicator, "Step-" .. id)
		local cue = cell and t.find(cell, "Cue")
		t.check(`{id} marker found`, cue ~= nil)
		if cue then
			local side = t.as(cue, "Frame").AbsoluteSize
			t.note(`{id} marker size`, side)
			t.near(`{id} marker is square`, side.X, side.Y, 0.5)
			local circle = t.maybe(cue:FindFirstChild("Circle"), "Frame")
			local number = circle and circle:FindFirstChild("Number")
			if circle and circle.Visible and number then
				circles += 1
				t.near(`{id} circle is round`, circle.AbsoluteSize.X, circle.AbsoluteSize.Y, 0.5)
				local bounds = t.as(number, "TextLabel").TextBounds
				t.note(`{id} cue declared`, {
					size = tostring(t.as(cue, "Frame").Size),
					textSize = t.as(number, "TextLabel").TextSize,
					styled = number:GetStyled("TextSize"),
					bounds = bounds,
					circle = circle.AbsoluteSize,
					parent = cue.Parent and t.as(cue.Parent, "GuiObject").AbsoluteSize,
				})
				t.check(`{id} circle holds its number with room`, side.X >= math.max(bounds.X, bounds.Y) + 7.5, {
					side = side,
					bounds = bounds,
				})
			end
		end
	end
	t.check("at least one numbered circle shows", circles >= 1, circles)
end)

local function checkoutSteps(): { Step }
	return {
		{ id = "cart", label = "Cart", state = "complete", navigable = true },
		{ id = "ship", label = "Shipping", description = "Address and speed", navigable = true },
		{ id = "pay", label = "Payment", description = "Card declined", state = "error", navigable = true },
		{ id = "review", label = "Review" },
	}
end

add("steps-form-fits-the-offer", {}, function(t)
	for _, entry in
		{ { size = Vector2.new(1280, 720), form = "row" }, { size = Vector2.new(390, 844), form = "summary" } }
	do
		local where = `{entry.size.X}x{entry.size.Y}`
		local stage = t.openScenario("steps", { size = entry.size })
		local checkout, compact = t.find(stage, "Checkout"), t.find(stage, "Compact")
		t.check(`{where} Checkout and Compact mount`, checkout ~= nil and compact ~= nil)
		if checkout and compact then
			local form = checkout:GetAttribute("FacetForm")
			t.note(`{where} Checkout form`, form)
			if entry.form == "row" then
				t.check(`{where} Checkout shows the row`, form == "row", form)
			end
			local strip, summary =
				t.maybe(t.find(checkout, "Strip"), "Frame"), t.maybe(t.find(checkout, "SummaryRow"), "Frame")
			if form == "row" then
				t.check(
					`{where} the row shows and the summary hides`,
					strip and strip.Visible and summary and not summary.Visible
				)
				for _, id in STEP_IDS do
					local cell = t.find(checkout, "Step-" .. id)
					local label = cell and t.find(cell, "Label")
					t.check(
						`{where} the row shows {id}'s label whole`,
						label ~= nil and t.as(label, "TextLabel").TextFits == true,
						label
							and {
								t.as(label, "TextLabel").ContentText,
								t.as(label, "TextLabel").TextBounds,
								t.as(label, "TextLabel").AbsoluteSize,
							}
					)
				end
			else
				t.check(
					`{where} the summary shows and the row hides`,
					strip and not strip.Visible and summary and summary.Visible
				)
			end
			t.note(`{where} Narrow copy form`, compact:GetAttribute("FacetForm"))
			if entry.form == "summary" then
				t.check("the Narrow copy shows the summary", compact:GetAttribute("FacetForm") == "summary")
				local menu = t.find(compact, "ShowSteps")
				t.check("the Narrow copy shows its Steps menu", menu ~= nil and t.visible(menu))
			end
			local section = t.as(checkout.Parent, "Frame")
			local forms = { checkout:GetAttribute("FacetForm"), compact:GetAttribute("FacetForm") }
			section.AutomaticSize = Enum.AutomaticSize.XY
			t.settle(12)
			t.check(
				`{where} a hugging section shows the same Checkout form`,
				checkout:GetAttribute("FacetForm") == forms[1],
				{
					forms[1],
					checkout:GetAttribute("FacetForm"),
				}
			)
			t.check(
				`{where} a hugging section shows the same Narrow form`,
				compact:GetAttribute("FacetForm") == forms[2],
				{
					forms[2],
					compact:GetAttribute("FacetForm"),
				}
			)
		end
		t.cleanup()
	end
	local width: NumberCell, probe: NumberCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		width = Compose.cell(900)
		probe = Compose.cell(900)
		local current = Compose.cell("ship")
		local children: { Child } = {
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
		}
		for index, kind in { "Fill", "Hug" } :: { "Fill" | "Hug" } do
			table.insert(
				children,
				Host.Frame {
					Name = kind .. "Holder",
					LayoutOrder = index,
					BackgroundTransparency = 1,
					Size = function(use: Use)
						return UDim2.fromOffset(use(width), if kind == "Fill" then 120 else 0)
					end,
					AutomaticSize = if kind == "Fill" then Enum.AutomaticSize.None else Enum.AutomaticSize.XY,
					UI.StepIndicator {
						Name = kind :: "Fill" | "Hug",
						steps = checkoutSteps(),
						current = current,
						onSelect = function(id: string)
							current:set(id)
						end,
					},
				}
			)
		end
		table.insert(
			children,
			Host.Frame {
				Name = "SizedHolder",
				LayoutOrder = 3,
				BackgroundTransparency = 1,
				Size = function(use: Use)
					return UDim2.fromOffset(use(width), 120)
				end,
				UI.StepIndicator {
					Name = "Sized",
					sizing = "hug" :: "hug",
					steps = checkoutSteps(),
					current = current,
					onSelect = function(id: string)
						current:set(id)
					end,
				},
			}
		)
		table.insert(
			children,
			Host.Frame {
				Name = "ProbeHolder",
				LayoutOrder = 4,
				BackgroundTransparency = 1,
				Size = function(use: Use)
					return UDim2.fromOffset(use(probe), 120)
				end,
				UI.StepIndicator {
					Name = "Probe",
					steps = checkoutSteps(),
					current = current,
					onSelect = function(id: string)
						current:set(id)
					end,
				},
			}
		)
		return Host.Frame {
			Name = "Column",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1000, 700),
			table.unpack(children),
		}
	end, { size = Vector2.new(1280, 720), frames = 12 })
	local fill, hug, sized, probed =
		t.find(stage, "Fill"), t.maybe(t.find(stage, "Hug"), "Frame"), t.find(stage, "Sized"), t.find(stage, "Probe")
	t.check("the fixture indicators mount", fill ~= nil and hug ~= nil and sized ~= nil and probed ~= nil)
	if not (fill and hug and sized and probed) then
		return
	end
	local seen: { string } = {}
	for _, w in { 900, 250, 900 } do
		width:set(w)
		t.settle(12)
		local settled = t.as(hug.Parent, "Frame").AbsoluteSize.X
		probe:set(settled)
		t.settle(12)
		t.note(`{w} px forms`, {
			fill = fill:GetAttribute("FacetForm"),
			hug = hug:GetAttribute("FacetForm"),
			hugWidth = settled,
		})
		t.check(
			`{w} px: a hugging parent shows the form a filling one shows at the hug's settled width`,
			probed:GetAttribute("FacetForm") == hug:GetAttribute("FacetForm"),
			{ probe = probed:GetAttribute("FacetForm"), hug = hug:GetAttribute("FacetForm"), width = settled }
		)
		local form = sized:GetAttribute("FacetForm")
		assert(type(form) == "string")
		table.insert(seen, form)
	end
	t.check(
		"hug sizing narrows to the summary and widens back to the row",
		seen[1] == "row" and seen[2] == "summary" and seen[3] == "row",
		seen
	)
end)

type VoteParts = {
	votes: GuiObject,
	track: Instance?,
	trackUp: GuiObject?,
	trackDown: GuiObject?,
	pastUp: GuiObject?,
	pastDown: GuiObject?,
	chip: GuiObject?,
}

local function voteParts(t: LiveTest, stage: Frame): VoteParts?
	local votes = t.maybe(t.find(stage, "Votes"), "Frame")
	if not votes then
		return nil
	end
	local track, past = votes:FindFirstChild("TrackVote"), votes:FindFirstChild("PastVote")
	return {
		votes = votes,
		track = track,
		trackUp = t.maybe(track and t.find(track, "Opt1"), "TextButton"),
		trackDown = t.maybe(track and t.find(track, "Opt2"), "TextButton"),
		pastUp = t.maybe(past and t.find(past, "Opt1"), "Frame"),
		pastDown = t.maybe(past and t.find(past, "Opt2"), "Frame"),
		chip = t.maybe(votes:FindFirstChild("VoteTag"), "TextButton"),
	}
end

interactive(
	"vote-pad-reaches-and-proposes",
	{},
	"afterRight: with the TrackVote Upvote side selected, press Right once; afterReturn: press Return once",
	function(t)
		local value = {}
		local stage, built = t.openScenario("selection_controls", { size = Vector2.new(1280, 720) })
		value.built = built
		value.parts = voteParts(t, stage)
		local parts = value.parts
		t.check("the TrackVote sides are found", parts ~= nil and parts.trackUp ~= nil and parts.trackDown ~= nil)
		if parts and parts.trackUp then
			GuiService.SelectedObject = parts.trackUp
		end
		t.check(
			"the Upvote side holds the selection",
			parts ~= nil and GuiService.SelectedObject == parts.trackUp,
			selectedName()
		)
		t.check("the vote starts at none", built.report().vote == "none", built.report().vote)
		t.note("input", "The interactive runner checks real Gamepad1 delivery for DPadRight and ButtonA")
		return value
	end,
	{
		afterRight = function(t, value)
			t.check(
				"Right reaches the Downvote side",
				GuiService.SelectedObject == value.parts.trackDown,
				selectedName()
			)
		end,
		afterReturn = function(t, value)
			t.check(
				"one activation on Downvote proposes down once",
				value.built.report().vote == "down",
				value.built.report().vote
			)
			GuiService.SelectedObject = nil
		end,
	}
)

add("vote-targets-separate", {}, function(t)
	for _, size in { Vector2.new(1280, 720), Vector2.new(390, 844) } do
		local where = `{size.X}x{size.Y}`
		local stage = t.openScenario("selection_controls", { size = size })
		local parts = voteParts(t, stage)
		t.check(
			`{where} the vote row parts are found`,
			parts ~= nil
				and parts.trackUp ~= nil
				and parts.trackDown ~= nil
				and parts.pastUp ~= nil
				and parts.pastDown ~= nil
				and parts.chip ~= nil
		)
		if parts and parts.trackUp and parts.trackDown and parts.pastUp and parts.pastDown and parts.chip then
			local named = {
				{ name = "TrackVote up", rect = t.rect(parts.trackUp) },
				{ name = "TrackVote down", rect = t.rect(parts.trackDown) },
				{ name = "PastVote up", rect = t.rect(parts.pastUp) },
				{ name = "PastVote down", rect = t.rect(parts.pastDown) },
				{ name = "Rally chip", rect = t.rect(parts.chip) },
			}
			local crossed = crossings(named)
			t.check(`{where} no two vote targets overlap`, #crossed == 0, crossed)
			for index = 1, 2 do
				local r = named[index].rect
				t.check(`{where} {named[index].name} is at least 44 px`, r.w >= 43.5 and r.h >= 43.5, { r.w, r.h })
			end
			local summary = t.maybe(parts.track and parts.track:FindFirstChild("Summary"), "TextLabel")
			t.check(
				`{where} the TrackVote summary shows`,
				summary ~= nil and summary.Visible and summary.ContentText ~= ""
			)
			if summary then
				t.note(`{where} summary fits`, { summary.TextFits, summary.ContentText })
			end
			local found = t.offenders(parts.votes, stage)
			t.note(`{where} vote row lateral offenders`, found.lateral)
		end
		t.cleanup()
	end
end)

local function cardsMount(t: LiveTest, reducedMotion: boolean?)
	local stage, built = t.openScenario(
		"cards",
		{ size = Vector2.new(1280, 720), motionLevel = if reducedMotion == false then "normal" else nil, frames = 30 }
	)
	local games = t.maybe(t.find(stage, "Games"), "ScrollingFrame")
	if games then
		t.stable(games)
		t.settle(10)
	end
	return stage, built, games
end

type CardParts = {
	cell: GuiObject,
	card: GuiObject?,
	hit: GuiObject?,
	body: GuiObject?,
	reveal: GuiObject?,
	primary: GuiObject?,
	more: GuiObject?,
}

local function cardIn(t: LiveTest, games: Instance?, key: string): CardParts?
	local items = games and games:FindFirstChild("Items")
	local cell = t.maybe(items and t.find(items, key), "Frame")
	if not cell then
		return nil
	end
	local card = t.maybe(t.find(cell, "Card"), "Frame")
	return {
		cell = cell,
		card = card,
		hit = t.maybe(t.find(cell, "RowHit"), "TextButton"),
		body = t.maybe(card and card:FindFirstChild("Body"), "Frame"),
		reveal = t.maybe(card and card:FindFirstChild("Reveal", true), "Frame"),
		primary = t.maybe(card and t.find(card, "Primary"), "TextButton"),
		more = t.maybe(card and t.find(card, "More"), "TextButton"),
	}
end

local function sameRect(a: LiveRect, b: LiveRect): boolean
	return math.abs(a.x - b.x) <= 0.5
		and math.abs(a.y - b.y) <= 0.5
		and math.abs(a.w - b.w) <= 0.5
		and math.abs(a.h - b.h) <= 0.5
end

type CardsBuilt = typeof(require("@repo/tools/typecheck/live").ScenarioBuilds.cards)
type CardsValue = {
	built: CardsBuilt,
	parts: { [string]: CardParts? },
	rects: { [string]: LiveRect },
}

interactive(
	"card-hover-reveals-inside-the-envelope",
	{},
	"afterHover: move the mouse without clicking to the point noted as 'hover point'",
	function(t: LiveTest): CardsValue
		local _, built, games = cardsMount(t)
		local value: CardsValue = { built = built, parts = {}, rects = {} }
		t.check("the Games grid mounts", games ~= nil)
		if not games then
			return value
		end
		for _, key in { "g1", "g2", "g3", "g6" } do
			local parts = cardIn(t, games, key)
			value.parts[key] = parts
			t.check(`{key} card found`, parts ~= nil and parts.card ~= nil)
			if parts and parts.card then
				value.rects[key] = t.rect(parts.card)
			end
		end
		local target = value.parts.g2
		if target and target.card then
			t.check(
				"g2 is not revealed at rest",
				target.card:GetAttribute("FacetRevealed") == false,
				target.card:GetAttribute("FacetRevealed")
			)
			local controls = built.controls.g2
			local extent = controls and controls.revealExtent and controls.revealExtent:peek()
			t.check("g2 has a revealExtent", extent ~= nil)
			if extent then
				t.near("revealExtent.body equals the card height at rest", extent.body, target.card.AbsoluteSize.Y, 0.5)
			end
			local body = t.rect(assert(target.body))
			local point = screenPoint(body.x + body.w / 2, body.y + body.h / 3)
			t.note("hover point", point)
		end
		t.note(
			"motion",
			"reduced motion is on in this fixture, so the lift scale stays 1 and rectangles compare exactly"
		)
		t.note("not checked", "the envelope at the largest text size: scripts cannot set the preferred text size")
		return value
	end,
	{
		afterHover = function(t: LiveTest, value: CardsValue)
			local target = value.parts and value.parts.g2
			if not (target and target.card) then
				t.check("g2 card found", false)
				return
			end
			t.settle(10)
			t.check("the hovered card reports hover", target.card:GetAttribute("FacetHovered") == true)
			t.check("the hovered card reveals", target.card:GetAttribute("FacetRevealed") == true)
			local plate = target.reveal and target.reveal:FindFirstChild("Plate", true)
			local fade = target.reveal and target.reveal:FindFirstChild("Fade")
			local paint = target.reveal and target.reveal:FindFirstChild("FadePaint")
			local transparency = if fade and fade:IsA("CanvasGroup")
				then fade.GroupTransparency
				elseif paint and paint:IsA("UIGradient") then paint.Transparency.Keypoints[1].Value
				else 0
			t.check(
				"the plate paints",
				plate ~= nil
					and t.visible(plate)
					and plate:GetStyled("BackgroundTransparency") < 1
					and transparency < 0.01,
				transparency
			)
			local card, body = t.rect(target.card), t.rect(assert(target.body))
			t.near("the card height matches its body", card.h, body.h, 0.5)
			if target.reveal then
				t.near("the reveal is anchored to the card bottom", t.rect(target.reveal).b, card.b, 0.5)
			end
			for _, pair in { { name = "Play", node = target.primary }, { name = "More", node = target.more } } do
				local node = pair.node
				t.check(`{pair.name} found`, node ~= nil)
				if node then
					local r = t.rect(node)
					t.inside(`{pair.name} sits inside the card`, r, card, 0.5)
					t.check(`{pair.name} overlays the body`, r.y < body.b, { action = r.y, body = body.b })
				end
			end
			for key, before in value.rects do
				local parts = value.parts[key]
				t.check(`{key} did not move or resize`, sameRect(t.rect(assert(parts and parts.card)), before), {
					before = { before.x, before.y, before.w, before.h },
					after = t.rect(assert(parts and parts.card)),
				})
			end
			local extent = assert(value.built.controls.g2.revealExtent):peek()
			t.near("revealExtent.body still equals the card height", extent.body, target.card.AbsoluteSize.Y, 0.5)
		end,
	}
)

type CardWalk = { built: CardsBuilt, parts: CardParts? }

interactive(
	"card-keys-enter-and-stay-inside",
	{},
	"afterReturn: with the g1 cell selected, press Return or ButtonA once; afterRight: press Right once; afterRightAgain: press Right once; afterDown: press Down once; afterBack: press ButtonB; then press ButtonA and Right to reach More; afterMenuY: press ButtonY; afterMenuBack: press ButtonB",
	function(t)
		local _, built, games = cardsMount(t)
		local parts = cardIn(t, games, "g1")
		t.check(
			"the g1 cell, Play and More are found",
			parts ~= nil and parts.hit ~= nil and parts.primary ~= nil and parts.more ~= nil
		)
		if parts and parts.hit then
			GuiService.SelectedObject = parts.hit
		end
		t.check("the g1 cell holds the selection", selectedName() == "RowHit", selectedName())
		t.note("input", "The driver must deliver native Gamepad1 buttons and D-pad events.")
		return { built = built, parts = parts }
	end,
	{
		afterReturn = function(t: LiveTest, value: CardWalk)
			local parts = assert(value.parts)
			t.check("Return on the cell enters Play", GuiService.SelectedObject == parts.primary, selectedName())
			t.check("the card reports entered", assert(parts.card):GetAttribute("FacetEntered") == true)
		end,
		afterRight = function(t: LiveTest, value: CardWalk)
			t.check("Right moves to More", GuiService.SelectedObject == assert(value.parts).more, selectedName())
		end,
		afterRightAgain = function(t: LiveTest, value: CardWalk)
			t.check("Right again stays on More", GuiService.SelectedObject == assert(value.parts).more, selectedName())
		end,
		afterDown = function(t: LiveTest, value: CardWalk)
			local parts = assert(value.parts)
			t.check("Down stays inside the card", within(GuiService.SelectedObject, parts.card), selectedName())
		end,
		afterBack = function(t: LiveTest, value: CardWalk)
			local parts = assert(value.parts)
			t.check("ButtonB leaves the actions for the cell", GuiService.SelectedObject == parts.hit, selectedName())
			t.check("the cell stays revealed after Back", assert(parts.card):GetAttribute("FacetRevealed") == true)
			t.check("the card reports it left the actions", assert(parts.card):GetAttribute("FacetEntered") ~= true)
		end,
		afterMenuY = function(t: LiveTest, value: CardWalk)
			local parts = assert(value.parts)
			t.check("ButtonY on More opens the card menu", assert(parts.card):GetAttribute("FacetMenuOpen") == true)
			t.check(
				"the selection leaves the card for the menu",
				not within(GuiService.SelectedObject, parts.card),
				selectedName()
			)
			t.check(
				"the card stays revealed while its menu is open",
				assert(parts.card):GetAttribute("FacetRevealed") == true
			)
		end,
		afterMenuBack = function(t: LiveTest, value: CardWalk)
			local parts = assert(value.parts)
			t.check("ButtonB closes the card menu", assert(parts.card):GetAttribute("FacetMenuOpen") ~= true)
			t.check("ButtonB returns the selection to More", GuiService.SelectedObject == parts.more, selectedName())
			t.check(
				"the card stays revealed after the menu closes",
				assert(parts.card):GetAttribute("FacetRevealed") == true
			)
			GuiService.SelectedObject = nil
		end,
	}
)

add("card-grid-lines-and-corners", {}, function(t)
	local _, _, games = cardsMount(t, false)
	t.check("the Games grid mounts", games ~= nil)
	if not games then
		return
	end
	local items = games:FindFirstChild("Items")
	local lines = 0
	if items then
		for _, cell in items:GetDescendants() do
			if cell:IsA("GuiObject") and string.match(cell.Name, "^g%d+$") and cell:FindFirstChild("Content") then
				local card = t.maybe(t.find(cell, "Card"), "GuiBase2d")
				local plate = card and card:FindFirstChild("Reveal", true)
				if card and plate then
					lines += 1
					t.inside(`{cell.Name} card inside its cell`, card, cell, 0.5)
					t.inside(`{cell.Name} plate inside its cell`, t.as(plate, "GuiBase2d"), cell, 0.5)
				end
			end
		end
	end
	t.check("mounted cells were checked", lines >= 4, lines)
	if GuiService.ReducedMotionEnabled then
		t.note("motion", "GuiService.ReducedMotionEnabled is on, so the lift stays at scale 1")
	end
	local function corner(key: string)
		local parts = cardIn(t, games, key)
		t.check(`{key} cell found`, parts ~= nil and parts.hit ~= nil and parts.card ~= nil)
		if not (parts and parts.hit and parts.card) then
			return
		end
		GuiService.SelectedObject = parts.hit
		t.settle(40)
		local clip = windowRect(games)
		local hit, card = t.rect(parts.hit), t.rect(parts.card)
		t.note(`{key} lift scale`, parts.card.AbsoluteSize.X / math.max(1, parts.cell.AbsoluteSize.X))
		t.check(`{key} selected card is engaged`, parts.card:GetAttribute("FacetEngaged") == true)
		t.inside(`{key} lifted card inside the grid clip`, card, clip, 0.5)
		t.inside(`{key} selected cell ring box inside the grid clip`, hit, clip, 0.5)
		t.note(`{key} margins to the clip`, {
			left = math.min(hit.x, card.x) - clip.x,
			top = math.min(hit.y, card.y) - clip.y,
			right = clip.r - math.max(hit.r, card.r),
			bottom = clip.b - math.max(hit.b, card.b),
		})
		GuiService.SelectedObject = nil
		t.settle(20)
	end
	corner("g1")
	corner("g4")
	local passes = 0
	for pass = 1, 30 do
		passes = pass
		local target = math.max(0, games.AbsoluteCanvasSize.Y - games.AbsoluteWindowSize.Y)
		games.CanvasPosition = Vector2.new(0, target)
		t.settle(8)
		local last = cardIn(t, games, "g60")
		if
			last
			and last.card
			and math.abs(games.CanvasPosition.Y - (games.AbsoluteCanvasSize.Y - games.AbsoluteWindowSize.Y)) <= 1
		then
			break
		end
	end
	t.settle(20)
	t.note("canvas at the end", {
		position = games.CanvasPosition,
		canvas = games.AbsoluteCanvasSize,
		passes = passes,
	})
	corner("g57")
	corner("g60")
	t.note(
		"ring",
		"the engine draws the selection ring around RowHit; its outset is not readable, so the margins are noted"
	)
end)

local noSelection: () -> () = function() end

local function menuCommand(item: MenuCommand): StringMenuItem
	return item
end

local function menu(UI: FacetControls, spec: MenuSpec): GuiObject
	return UI.Menu(spec)
end

local function menuItems(count: number, prefix: string): { StringMenuItem }
	local list: { StringMenuItem } = {}
	for index = 1, count do
		local command: MenuCommand = { id = `{prefix}{index}`, label = `Row {index}`, onSelect = noSelection }
		table.insert(list, command)
	end
	return list
end

local PLACEMENTS: { { name: string, edge: "trailing" | "top", x: number, y: number, expect: string } } = {
	{ name = "Trailing", edge = "trailing" :: "trailing", x = 200, y = 300, expect = "trailing" },
	{ name = "Top", edge = "top" :: "top", x = 600, y = 400, expect = "top" },
	{ name = "TrailingFlip", edge = "trailing" :: "trailing", x = 1170, y = 300, expect = "leading" },
	{ name = "TopFlip", edge = "top" :: "top", x = 600, y = 12, expect = "bottom" },
}

add("menu-edge-and-align-place-the-panel", {}, function(t)
	local cells: { [string]: BooleanCell } = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local children: { Child } = {}
		for _, entry in PLACEMENTS do
			local open = Compose.cell(false)
			cells[entry.name] = open
			table.insert(
				children,
				menu(UI, {
					Name = entry.name,
					label = entry.name,
					items = menuItems(3, entry.name),
					edge = entry.edge,
					align = "center" :: "center",
					isPresented = open,
					Position = UDim2.fromOffset(entry.x, entry.y),
				})
			)
		end
		return Host.Frame {
			Name = "Board",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			table.unpack(children),
		}
	end, { size = Vector2.new(1280, 720), frames = 12 })
	for _, entry in PLACEMENTS do
		local menu = t.find(stage, entry.name)
		local trigger = menu and menu:FindFirstChild("Trigger")
		t.check(`{entry.name} trigger found`, trigger ~= nil)
		if trigger then
			cells[entry.name]:set(true)
			t.settle(20)
			local panel = visibleNamed(t, stage, "MenuPanel")
			t.check(`{entry.name} panel opens`, panel ~= nil)
			if panel then
				t.stable(panel)
				local p, g = t.rect(panel), t.rect(t.as(trigger, "TextButton"))
				local pc, gc = centre(p), centre(g)
				t.note(`{entry.name} rects`, { panel = { p.x, p.y, p.w, p.h }, trigger = { g.x, g.y, g.w, g.h } })
				if entry.expect == "trailing" then
					t.near(`{entry.name} opens beside the trigger's trailing edge`, p.x, g.r + 4, 1.5)
					t.near(`{entry.name} is vertically centred on the trigger`, pc.Y, gc.Y, 1.5)
				elseif entry.expect == "leading" then
					t.near(`{entry.name} flips to the leading side near the screen edge`, p.r, g.x - 4, 1.5)
					t.near(`{entry.name} stays vertically centred on the trigger`, pc.Y, gc.Y, 1.5)
				elseif entry.expect == "top" then
					t.near(`{entry.name} opens above the trigger`, p.b, g.y - 4, 1.5)
					t.near(`{entry.name} is horizontally centred on the trigger`, pc.X, gc.X, 1.5)
				else
					t.near(`{entry.name} flips below the trigger near the top edge`, p.y, g.b + 4, 1.5)
					t.near(`{entry.name} stays horizontally centred on the trigger`, pc.X, gc.X, 1.5)
				end
				t.inside(`{entry.name} panel inside the screen`, p, stage, 1)
			end
			cells[entry.name]:set(false)
			t.settle(20)
		end
	end
	GuiService.SelectedObject = nil
end)

add("menu-rows-floor-and-lead", {}, function(t)
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		open = Compose.cell(false)
		local list: { StringMenuItem } = {
			menuCommand({ id = "all", label = "All tracks", badge = 3, onSelect = noSelection }),
			menuCommand({ id = "fav", label = "Favourites", shortcutLabel = "Ctrl+F", onSelect = noSelection }),
			menuCommand({ id = "recent", label = "Recent", meta = "12 tracks", onSelect = noSelection }),
		}
		for index = 1, 4 do
			table.insert(list, menuCommand({ id = `p{index}`, label = `Track {index}`, onSelect = noSelection }))
		end
		return Host.Frame "Board" {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			menu(UI, {
				Name = "Bounded",
				label = "Tracks",
				items = list,
				maxHeight = 260,
				isPresented = open,
				Position = UDim2.fromOffset(200, 100),
			}),
		}
	end, { size = Vector2.new(1280, 720), frames = 12 })
	open:set(true)
	t.settle(20)
	local panel = visibleNamed(t, stage, "MenuPanel")
	t.check("the bounded menu opens", panel ~= nil)
	if not panel then
		return
	end
	t.stable(panel)
	t.check("the panel honours maxHeight", panel.AbsoluteSize.Y <= 260.5, panel.AbsoluteSize.Y)
	local named, lead = {}, nil
	for _, id in { "all", "fav", "recent", "p1", "p2", "p3", "p4" } do
		local row = buttonNamed(panel, id)
		t.check(`{id} row found`, row ~= nil)
		if row then
			local r = t.rect(row)
			table.insert(named, { name = id, rect = r })
			t.check(`{id} row is at least 44 px tall`, r.h >= 43.5, r.h)
			local title: (TextButton | TextLabel)? = if row.ContentText ~= ""
				then row
				else t.maybe(t.find(row, "Title"), "TextLabel")
			if title then
				t.check(`{id} label is drawn and fits`, t.fits(title))
				local padding = title:FindFirstChildWhichIsA("UIPadding")
				local inset = if padding
					then padding.PaddingLeft.Offset + padding.PaddingLeft.Scale * title.AbsoluteSize.X
					else 0
				local x = title.AbsolutePosition.X - row.AbsolutePosition.X + inset
				lead = lead or x
				t.near(`{id} label starts where the badge row's label starts`, x, lead, 0.5)
			else
				t.check(`{id} has a text label`, false)
			end
		end
	end
	local crossed = crossings(named)
	t.check("no two rows overlap", #crossed == 0, crossed)
	open:set(false)
	t.settle(10)
	GuiService.SelectedObject = nil
end)

interactive(
	"menu-lands-on-selected-and-walks-bounded",
	{},
	"afterDown: with the first row of the bounded menu selected, press Down 11 times",
	function(t)
		local value = {}
		local yearOpen: BooleanCell, boundedOpen: BooleanCell
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			yearOpen, boundedOpen = Compose.cell(false), Compose.cell(false)
			local year = Compose.cell(2026)
			local years: { NumberMenuItem } = {}
			for item = 1926, 2126 do
				local choice: NumberMenuChoice =
					{ id = `y{item}`, label = tostring(item), selected = year, value = item }
				table.insert(years, choice)
			end
			local yearSpec: NumberMenuSpec = {
				Name = "Year",
				label = "Year",
				items = years,
				isPresented = yearOpen,
				Position = UDim2.fromOffset(200, 60),
			}
			return Host.Frame "Board" {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				UI.Menu(yearSpec),
				menu(UI, {
					Name = "Bounded",
					label = "Options",
					items = menuItems(12, "r"),
					maxHeight = 200,
					isPresented = boundedOpen,
					Position = UDim2.fromOffset(700, 60),
				}),
			}
		end, { size = Vector2.new(1280, 720), frames = 12 })
		local yearTrigger = t.find(stage, "Year") and assert(t.get(stage, "Year", "Frame"):FindFirstChild("Trigger"))
		local boundedTrigger = t.find(stage, "Bounded")
			and assert(t.get(stage, "Bounded", "Frame"):FindFirstChild("Trigger"))
		t.check("both triggers found", yearTrigger ~= nil and boundedTrigger ~= nil)
		if not (yearTrigger and boundedTrigger) then
			return value
		end
		GuiService.SelectedObject = t.as(yearTrigger, "TextButton")
		yearOpen:set(true)
		t.settle(30)
		local panel = visibleNamed(t, stage, "MenuPanel")
		t.check("the year menu opens", panel ~= nil)
		if panel then
			t.stable(panel)
			t.settle(6)
			t.check("the year menu opens with 2026 selected", selectedName() == "y2026", selectedName())
			local row = buttonNamed(panel, "y2026")
			if row then
				local w = windowRect(panel)
				local rowCentre = row.AbsolutePosition.Y + row.AbsoluteSize.Y / 2
				t.near("2026 is centred in the scrolled list", rowCentre, w.y + w.h / 2, 2)
				t.inside("2026 is inside the list window", t.rect(row), w, 0.5)
			else
				t.check("the 2026 row exists", false)
			end
		end
		yearOpen:set(false)
		t.settle(20)
		GuiService.SelectedObject = t.as(boundedTrigger, "TextButton")
		boundedOpen:set(true)
		t.settle(30)
		value.panel = visibleNamed(t, stage, "MenuPanel")
		t.check("the bounded menu opens", value.panel ~= nil)
		if value.panel then
			t.stable(value.panel)
			t.check("maxHeight bounds the whole panel", value.panel.AbsoluteSize.Y <= 200.5, value.panel.AbsoluteSize.Y)
			t.note("selection at open", selectedName())
			if selectedName() ~= "r1" then
				local first = buttonNamed(value.panel, "r1")
				if first then
					GuiService.SelectedObject = first
				end
			end
			t.check("the first row holds the selection", selectedName() == "r1", selectedName())
		end
		value.boundedOpen = boundedOpen
		return value
	end,
	{
		afterDown = function(t, value)
			local panel = t.maybe(value.panel and value.panel:FindFirstChild("MenuScroll", true), "ScrollingFrame")
			t.settle(10)
			t.check("Down walks to the last row", selectedName() == "r12", selectedName())
			if panel then
				local last = buttonNamed(panel, "r12")
				if last then
					t.inside("the last row scrolled into view", t.rect(last), windowRect(panel), 0.5)
				end
				t.check("the list scrolled", panel.CanvasPosition.Y > 0, panel.CanvasPosition)
			end
			value.boundedOpen:set(false)
			GuiService.SelectedObject = nil
		end,
	}
)

local CATEGORIES: { [string]: string } =
	{ inputs = "Inputs", actions = "Actions", indicators = "Status", navigation = "Menus" :: "Menus" }
local INNER = { "basics", "writing", "leaves", "choices", "pickers" }

add("category-bar-fits-phone-words", {}, function(t)
	local caption = t.themes[1].package.metrics.typography.caption.size
	t.note("caption size", caption)
	local viewport = t.device({
		device = "iphone_14",
		input = Enum.PreferredInput.Touch,
		orientation = Enum.ScreenOrientation.Portrait,
	})
	for _ = 1, 60 do
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			break
		end
		t.settle(1)
	end
	t.note("device viewport", viewport)
	t.check(
		"the phone device reports touch as the preferred input",
		UserInputService.PreferredInput == Enum.PreferredInput.Touch,
		tostring(UserInputService.PreferredInput)
	)
	local screen = t.Facet.Compose.cell(Vector2.new(320, 568))
	local stage = t.openScenario("all_controls", { size = screen, frames = 30 })
	for _, size in { Vector2.new(320, 568), Vector2.new(389, 844) } do
		local where = `{size.X} px`
		screen:set(size)
		t.settle(30)
		t.note(`{where} preferred input`, tostring(UserInputService.PreferredInput))
		local categories = t.find(stage, "Categories")
		t.check(`{where} the category TabView mounts`, categories ~= nil)
		if categories then
			local stageRect = t.rect(stage)
			for id, word in CATEGORIES do
				local button = buttonNamed(categories, id)
				t.check(`{where} {word} tab found`, button ~= nil and t.visible(button))
				if button then
					local label = button:FindFirstChild("Label")
					local text = if label and label:IsA("TextLabel") then label else button
					local ok, styled = pcall(function()
						return text:GetStyled("TextSize")
					end)
					local textSize = if ok and type(styled) == "number" then styled else text.TextSize
					local r = t.rect(button)
					t.check(
						`{where} {word} sits in the bottom bar`,
						r.y > stageRect.y + stageRect.h * 0.6,
						{ r.y, stageRect.h }
					)
					t.check(
						`{where} {word} tab is inside the screen`,
						r.x >= stageRect.x - 0.5 and r.r <= stageRect.r + 0.5,
						{
							r.x,
							r.r,
						}
					)
					t.check(`{where} {word} shows whole`, text.ContentText == word and text.TextFits == true, {
						text.ContentText,
						text.TextFits,
						text.TextBounds,
						text.AbsoluteSize,
					})
					t.check(`{where} {word} text is at least the caption size`, textSize >= caption - 0.01, textSize)
				end
			end
			for _, id in INNER do
				local button = buttonNamed(categories, id)
				if button and t.visible(button) then
					local label = button:FindFirstChild("Label")
					local text = if label and label:IsA("TextLabel") then label else button
					t.check(
						`{where} inner tab {id} widens to its words`,
						text.TextFits == true and text.ContentText ~= "",
						{
							text.ContentText,
							text.TextBounds,
							button.AbsoluteSize,
						}
					)
				else
					t.note(`{where} inner tab {id}`, "not visible")
				end
			end
		end
	end
	t.note(
		"scope",
		"the all-controls scenario mounts standalone in a stage of each phone size on the iphone_14 device for touch; inside the gallery shell its category bar is nested and uses the top bar"
	)
end)

interactive(
	"choices-vote-row-inside-the-page",
	{},
	"afterReturn: with the Choices tab selected, press Return once",
	function(t)
		local value = {}
		local stage = t.gallery({ size = Vector2.new(1542, 1067), demo = "all-controls" })
		value.stage = stage
		t.settle(20)
		local tab = buttonNamed(stage, "choices")
		t.check("the Choices tab is found", tab ~= nil and t.visible(tab))
		if tab then
			GuiService.SelectedObject = tab
		end
		t.check("the Choices tab holds the selection", selectedName() == "choices", selectedName())
		t.note("preferred input", tostring(UserInputService.PreferredInput))
		return value
	end,
	{
		afterReturn = function(t: LiveTest, value: { stage: Frame })
			t.settle(30)
			local page = visibleNamed(t, value.stage, "SelectionControls")
			t.check("the Choices page shows", page ~= nil)
			if not page then
				GuiService.SelectedObject = nil
				return
			end
			local scroller = t.maybe(page:FindFirstChild("Content"), "ScrollingFrame")
			local votes = scroller and t.find(scroller, "Votes")
			t.check("the page scroller and the Vote row are found", scroller ~= nil and votes ~= nil)
			if scroller and votes then
				local window = windowRect(scroller)
				t.inside("the page scroller is inside the window", window, value.stage, 1)
				scroller.CanvasPosition =
					Vector2.new(0, math.max(0, scroller.AbsoluteCanvasSize.Y - scroller.AbsoluteWindowSize.Y))
				t.settle(10)
				t.inside(
					"the Vote row is inside the page scroller at its end",
					t.rect(t.as(votes, "Frame")),
					windowRect(scroller),
					1
				)
				t.note("scroller window", window)
			end
			GuiService.SelectedObject = nil
		end,
	}
)

add("outline-section-closes-up", {}, function(t)
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		open = Compose.cell(true)
		local children: { Child } = {
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
		}
		for index = 1, 2 do
			table.insert(
				children,
				UI.DisclosureGroup {
					Name = "G" .. index,
					LayoutOrder = index,
					label = "Group " .. index,
					expanded = if index == 1 then open else Compose.cell(true),
					content = function()
						local rows: { Child } = {
							Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
						}
						for row = 1, 8 do
							table.insert(rows, UI.Button { Name = `B{row}`, label = `Row {row}`, LayoutOrder = row })
						end
						return Host.Frame {
							Name = "Rows",
							BackgroundTransparency = 1,
							Size = UDim2.new(1, 0, 0, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
							table.unpack(rows),
						}
					end,
				}
			)
		end
		return Host.ScrollingFrame {
			Name = "Sc",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(400, 300),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			table.unpack(children),
		}
	end, { size = Vector2.new(600, 500), frames = 12 })
	local scroller, first, second =
		t.maybe(t.find(stage, "Sc"), "ScrollingFrame"),
		t.maybe(t.find(stage, "G1"), "Frame"),
		t.maybe(t.find(stage, "G2"), "Frame")
	t.check("the scroller and both groups mount", scroller ~= nil and first ~= nil and second ~= nil)
	if not (scroller and first and second) then
		return
	end
	local function measure(): { number }
		return { second.AbsolutePosition.Y, scroller.AbsoluteCanvasSize.Y, first.AbsoluteSize.Y }
	end
	local open1 = measure()
	open:set(false)
	t.settle(6)
	t.stable(second)
	local closed = measure()
	local moved, shrank, lost = open1[1] - closed[1], open1[2] - closed[2], open1[3] - closed[3]
	t.note("second group moved up, canvas shrank, first group lost", { moved, shrank, lost })
	t.check("the second group moves up", moved > 40, moved)
	t.near("the canvas shrinks by the same amount", shrank, moved, 1)
	t.near("the first group loses that height", lost, moved, 1)
	open:set(true)
	t.settle(6)
	t.stable(second)
	local reopened = measure()
	t.near("expanding restores the second group", reopened[1], open1[1], 1)
	t.near("expanding restores the canvas", reopened[2], open1[2], 1)
end)

local ALIGN_OFFSET = { start = 0, center = 16, ["end"] = 32 }

add("containers-recipes-draw-as-described", {}, function(t)
	local stage, built = t.openScenario("containers", { size = Vector2.new(1280, 720) })
	local function node(name: string, root: Instance?)
		local found = t.find(root or stage, name)
		t.check(`{name} found`, found ~= nil)
		return found
	end
	local group, activate = t.maybe(node("Group"), "GuiBase2d"), t.maybe(node("Activate"), "GuiObject")
	if group and activate then
		local g, a = t.rect(group), t.rect(activate)
		t.near("01 the group insets its button by 8 on the left", a.x - g.x, 8, 1)
		t.near("01 the group insets its button by 8 on the top", a.y - g.y, 8, 1)
		t.near("01 the group insets its button by 8 on the right", g.r - a.r, 8, 1)
		t.near("01 the group insets its button by 8 on the bottom", g.b - a.b, 8, 1)
		built.steps.disable()
		t.settle(4)
		GuiService.SelectedObject = activate
		t.settle(2)
		local refused = GuiService.SelectedObject ~= activate
		t.note("01 disabled button state", { state = tostring(activate.GuiState), refused = refused })
		t.check(
			"01 disabling the group disables its button by inheritance",
			activate.GuiState == Enum.GuiState.NonInteractable or refused,
			tostring(activate.GuiState)
		)
		GuiService.SelectedObject = nil
	end
	local sizing = t.maybe(node("Sizing"), "GuiBase2d")
	if sizing then
		local fixed, quarter, fill =
			t.maybe(node("Fixed", sizing), "GuiBase2d"),
			t.maybe(node("Quarter", sizing), "GuiBase2d"),
			t.maybe(node("Fill", sizing), "GuiBase2d")
		if fixed and quarter and fill then
			local s = t.rect(sizing)
			t.near("02 the fixed tile is 64 wide", fixed.AbsoluteSize.X, 64, 0.5)
			t.near("02 the quarter tile is a quarter of the row", quarter.AbsoluteSize.X, s.w * 0.25, 1.5)
			t.near("02 the fill tile reaches the row's end", t.rect(fill).r, s.r, 1)
			t.check("02 the fill tile has room", fill.AbsoluteSize.X > 16, fill.AbsoluteSize.X)
		end
	end
	for index, want in { Vector2.new(96, 96), Vector2.new(96, 54), Vector2.new(54, 96) } do
		local offer = t.maybe(node(`Offer{index}`), "GuiBase2d")
		local subject = offer and node("Subject", offer)
		if offer and subject then
			local o, s = t.rect(offer), t.rect(t.as(subject, "GuiBase2d"))
			t.near(`03 offer {index} is 96 wide`, o.w, 96, 0.5)
			t.near(`03 offer {index} is 96 tall`, o.h, 96, 0.5)
			t.near(`03 subject {index} width`, s.w, want.X, 1)
			t.near(`03 subject {index} height`, s.h, want.Y, 1)
			t.inside(`03 subject {index} fits its offer`, s, o, 0.5)
			local a, b = centre(s), centre(o)
			t.check(`03 subject {index} is centred`, math.abs(a.X - b.X) <= 1 and math.abs(a.Y - b.Y) <= 1, { a, b })
		end
	end
	local lefts = {}
	for index, scale in { 0.75, 1, 1.5 } do
		local holder = t.maybe(node(`Scale{index}`), "GuiBase2d")
		local tileNode = holder and node("Tile", holder)
		if holder and tileNode then
			t.near(`04 tile {index} paints at scale {scale}`, t.as(tileNode, "GuiBase2d").AbsoluteSize.X, 32 * scale, 1)
			lefts[index] = holder.AbsolutePosition.X
		end
	end
	if lefts[1] and lefts[2] and lefts[3] then
		t.note("04 slot left edges", lefts)
		t.near("04 the scaled tiles keep evenly spaced slots", lefts[3] - lefts[2], lefts[2] - lefts[1], 1)
	end
	local fadeSize: Vector2? = nil
	for index = 1, 5 do
		local fade = t.maybe(node(`Fade{index}`), "GuiBase2d")
		if fade then
			local fadeRest = fadeSize or fade.AbsoluteSize
			fadeSize = fadeRest
			t.near(`05 fade {index} keeps the group's width`, fade.AbsoluteSize.X, fadeRest.X, 0.5)
			t.near(`05 fade {index} keeps the group's height`, fade.AbsoluteSize.Y, fadeRest.Y, 0.5)
		end
	end
	local kept, removed, after =
		t.maybe(node("Kept"), "GuiBase2d"), t.maybe(node("Removed"), "GuiBase2d"), t.maybe(node("After"), "GuiBase2d")
	if kept and removed and after then
		local k, rm, a = t.rect(kept), t.rect(removed), t.rect(after)
		local gap = rm.x - k.r
		built.steps.hide()
		t.settle(6)
		t.check(
			"05 the transparent group keeps its space",
			sameRect(t.rect(kept), k),
			{ before = k, after = t.rect(kept) }
		)
		t.near("05 the removed node gives its space back", after.AbsolutePosition.X, a.x - rm.w - gap, 1)
	end
	for _, v in { "start", "center", "end" } do
		for _, h in { "start", "center", "end" } do
			local spot = t.maybe(node(`{h}-{v}`), "GuiBase2d")
			local dot = spot and node("Dot", spot)
			if spot and dot then
				local s, d = t.rect(spot), t.rect(t.as(dot, "GuiBase2d"))
				t.near(`06 {h}-{v} dot x`, d.x - s.x, ALIGN_OFFSET[h], 1)
				t.near(`06 {h}-{v} dot y`, d.y - s.y, ALIGN_OFFSET[v], 1)
			end
		end
	end
	local gapRow = t.maybe(node("Gap"), "GuiBase2d")
	if gapRow then
		local a, b, c =
			t.maybe(node("A", gapRow), "GuiBase2d"),
			t.maybe(node("B", gapRow), "GuiBase2d"),
			t.maybe(node("C", gapRow), "GuiBase2d")
		if a and b and c then
			local ra, rb, rc = t.rect(a), t.rect(b), t.rect(c)
			t.check("07 the gap spaces siblings", rb.x - ra.r > 4, rb.x - ra.r)
			t.near("07 the gaps are equal", rc.x - rb.r, rb.x - ra.r, 0.5)
			t.near("07 the gap does not inset the first sibling", ra.x, t.rect(gapRow).x, 0.5)
		end
	end
	local padded = t.maybe(node("Padding"), "GuiBase2d")
	local inset = padded and node("Inset", padded)
	if padded and inset then
		local p, i = t.rect(padded), t.rect(t.as(inset, "GuiBase2d"))
		t.near("07 the left padding moves the child 32", i.x - p.x, 32, 1)
		t.near("07 the top padding moves the child 8", i.y - p.y, 8, 1)
	end
	local wrap = t.maybe(node("Wrap"), "GuiBase2d")
	if wrap then
		local one, two, three =
			t.maybe(node("One", wrap), "GuiBase2d"),
			t.maybe(node("Two", wrap), "GuiBase2d"),
			t.maybe(node("Three", wrap), "GuiBase2d")
		if one and two and three then
			t.near("08 wrap keeps One and Two on the first line", two.AbsolutePosition.Y, one.AbsolutePosition.Y, 0.5)
			t.check("08 wrap moves Three to a second line", three.AbsolutePosition.Y > one.AbsolutePosition.Y + 10, {
				one.AbsolutePosition.Y,
				three.AbsolutePosition.Y,
			})
			t.inside("08 wrapped children stay inside 180 px", t.rect(three), t.rect(wrap), 0.5)
		end
	end
	local noWrap = t.maybe(node("NoWrap"), "GuiBase2d")
	if noWrap then
		local one, three = t.maybe(node("One", noWrap), "GuiBase2d"), t.maybe(node("Three", noWrap), "GuiObject")
		local outer = noWrap:FindFirstAncestorWhichIsA("ScrollingFrame")
		if outer then
			local offset = noWrap.AbsolutePosition.Y - outer.AbsolutePosition.Y + outer.CanvasPosition.Y - 100
			outer.CanvasPosition = Vector2.new(outer.CanvasPosition.X, math.max(0, offset))
			t.settle(6)
		end
		if one and three then
			local w = windowRect(t.as(noWrap, "GuiObject"))
			t.near("08 no wrap keeps one line", three.AbsolutePosition.Y, one.AbsolutePosition.Y, 0.5)
			t.check("08 no wrap overruns 180 px", t.rect(three).r > w.r + 1, { t.rect(three).r, w.r })
			local seen = t.clipped(three)
			t.check("08 the scroller clips at its edge", seen ~= nil and seen.r <= w.r + 0.5, seen)
		end
	end
	local styled = t.maybe(node("Styled"), "GuiBase2d")
	if styled then
		t.near("09 the plate is 120 wide", styled.AbsoluteSize.X, 120, 0.5)
		t.near("09 the plate is 56 tall", styled.AbsoluteSize.Y, 56, 0.5)
		local corner = styled:FindFirstChildWhichIsA("UICorner")
		local stroke = styled:FindFirstChildWhichIsA("UIStroke")
		local radii = corner
			and {
				corner.TopLeftRadius.Offset,
				corner.TopRightRadius.Offset,
				corner.BottomLeftRadius.Offset,
				corner.BottomRightRadius.Offset,
			}
		t.check(
			"09 the plate rounds its top-left and bottom-right corners by 16 and keeps the other two square",
			radii ~= nil and radii[1] == 16 and radii[2] == 0 and radii[3] == 0 and radii[4] == 16,
			radii
		)
		t.check("09 the plate has a 2 px stroke", stroke ~= nil and stroke.Thickness == 2)
		t.check("09 the plate has a shadow", styled:FindFirstChild("Shadow") ~= nil)
		t.note("09 CornerRadius beside the per-corner radii", corner and tostring(corner.CornerRadius))
	end
	t.cleanup()
	local stageTwo = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Fixtures" {
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(600, 400),
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12) },
			UI.HStack {
				Name = "FixedRow",
				LayoutOrder = 1,
				width = 100,
				height = 24,
				Host.Frame { Name = "Wide", Size = UDim2.fromOffset(160, 24), BorderSizePixel = 0 },
			},
			UI.ZStack {
				Name = "HugZ",
				LayoutOrder = 2,
				alignH = "end" :: "end",
				alignV = "end" :: "end",
				Host.Frame { Name = "Dot", Size = UDim2.fromOffset(16, 16), BorderSizePixel = 0 },
			},
			Host.CanvasGroup {
				Name = "Faded",
				LayoutOrder = 3,
				GroupTransparency = 1,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(200, 50),
				UI.Button { Name = "FadedButton", label = "Faded" },
			},
			Host.CanvasGroup {
				Name = "Hidden",
				LayoutOrder = 4,
				Visible = false,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(200, 50),
				UI.Button { Name = "HiddenButton", label = "Hidden" },
			},
		}
	end, { size = Vector2.new(1280, 720), frames = 12 })
	local fixed, wide =
		t.maybe(t.find(stageTwo, "FixedRow"), "GuiBase2d"), t.maybe(t.find(stageTwo, "Wide"), "GuiBase2d")
	if fixed and wide then
		t.near("02 a fixed axis keeps 100 px", fixed.AbsoluteSize.X, 100, 0.5)
		t.check("02 a fixed axis lets its child overflow", t.rect(wide).r > t.rect(fixed).r + 50, {
			row = t.rect(fixed).r,
			child = t.rect(wide).r,
		})
	else
		t.check("02 the fixed row fixture mounts", false)
	end
	local hug = t.maybe(t.find(stageTwo, "HugZ"), "GuiBase2d")
	local dot = hug and t.find(hug, "Dot")
	if hug and dot then
		t.check("06 a hugging parent has no spare room", sameRect(t.rect(hug), t.rect(t.as(dot, "GuiBase2d"))), {
			parent = t.rect(hug),
			dot = t.rect(t.as(dot, "GuiBase2d")),
		})
	else
		t.check("06 the hugging fixture mounts", false)
	end
	local faded, hidden =
		t.maybe(t.find(stageTwo, "FadedButton"), "GuiObject"), t.maybe(t.find(stageTwo, "HiddenButton"), "GuiObject")
	if faded then
		GuiService.SelectedObject = faded
		t.settle(2)
		t.check("05 a fully faded group still takes the selection", GuiService.SelectedObject == faded, selectedName())
	end
	if hidden then
		GuiService.SelectedObject = hidden
		t.settle(2)
		t.check("05 a hidden group never takes the selection", GuiService.SelectedObject ~= hidden, selectedName())
	end
	GuiService.SelectedObject = nil
end)

interactive(
	"badge-seal-sits-on-the-corner",
	{},
	"afterInbox: click the point noted as 'Inbox seal point'; afterAlerts: click the point noted as 'Alerts seal point'",
	function(t)
		local presses: { [string]: number } = { Inbox = 0, Alerts = 0 }
		local connections: { RBXScriptConnection } = {}
		local value = { presses = presses, connections = connections }
		local stage = t.openScenario("status_family", { size = Vector2.new(1280, 720) })
		local scroller: ScrollingFrame? = nil
		for _, node in stage:GetDescendants() do
			if node.Name == "Content" and node:IsA("ScrollingFrame") and t.find(node, "Inbox+badge") then
				scroller = node
				break
			end
		end
		local anchor = scroller and t.find(scroller, "Inbox+badge")
		t.check("the badge hosts are found", scroller ~= nil and anchor ~= nil)
		if not (scroller and anchor) then
			return value
		end
		local top = t.as(anchor, "Frame").AbsolutePosition.Y
			- scroller.AbsolutePosition.Y
			+ scroller.CanvasPosition.Y
			- 120
		scroller.CanvasPosition = Vector2.new(0, math.max(0, top))
		t.settle(10)
		for _, name in { "Inbox", "Alerts", "Friend" } do
			local wrapper = t.maybe(t.find(scroller, name .. "+badge"), "Frame")
			local host = wrapper and wrapper:FindFirstChild(name)
			local folder = wrapper and wrapper:FindFirstChild("Seal")
			local cornerFrame = folder and folder:FindFirstChild("Corner")
			local seal = cornerFrame and t.find(cornerFrame, if name == "Alerts" then "CornerDot" else "CornerBadge")
			t.check(`{name} host and seal found`, host ~= nil and seal ~= nil)
			if host and seal and cornerFrame then
				local h, s = t.rect(t.as(host, "GuiObject")), t.rect(t.as(seal, "GuiObject"))
				local c = centre(s)
				t.near(`{name} seal is centred on the host's right edge`, c.X, h.r, 1.5)
				t.near(`{name} seal is centred on the host's top edge`, c.Y, h.y, 1.5)
				t.check(
					`{name} seal draws above its host`,
					t.as(cornerFrame, "GuiObject").ZIndex > t.as(host, "GuiObject").ZIndex
						and t.as(seal, "GuiObject").ZIndex > t.as(host, "GuiObject").ZIndex,
					{
						corner = t.as(cornerFrame, "Frame").ZIndex,
						seal = t.as(seal, "TextLabel").ZIndex,
						host = t.as(host, "TextButton").ZIndex,
					}
				)
				t.near(`{name} wrapper keeps the host's width`, assert(wrapper).AbsoluteSize.X, h.w, 0.5)
				t.near(`{name} wrapper keeps the host's height`, assert(wrapper).AbsoluteSize.Y, h.h, 0.5)
				local sinks = 0
				for _, part in cornerFrame:GetDescendants() do
					if part:IsA("GuiButton") or (part:IsA("GuiObject") and (part.Active or part.Selectable)) then
						sinks += 1
					end
				end
				t.check(`{name} seal takes no input`, sinks == 0, sinks)
				if name ~= "Friend" then
					local point = screenPoint(h.r - 3, h.y + 3)
					t.check(
						`{name} press point lies on the seal`,
						h.r - 3 >= s.x and h.r - 3 <= s.r and h.y + 3 >= s.y and h.y + 3 <= s.b,
						{ seal = { s.x, s.y, s.w, s.h } }
					)
					t.note(`{name} seal point`, point)
					local connection: RBXScriptConnection = t.as(host, "TextButton").Activated:Connect(function()
						value.presses[name] = (value.presses[name] or 0) + 1
					end)
					table.insert(value.connections, connection)
				end
			end
		end
		return value
	end,
	{
		afterInbox = function(t, value)
			t.settle(4)
			t.check("a click on the Inbox seal presses Inbox", value.presses.Inbox == 1, value.presses)
		end,
		afterAlerts = function(t, value)
			t.settle(4)
			t.check("a click on the Alerts seal presses Alerts", value.presses.Alerts == 1, value.presses)
			for _, connection in value.connections do
				connection:Disconnect()
			end
			GuiService.SelectedObject = nil
		end,
	}
)

add("recipe-dividers-start-at-the-text", {}, function(t)
	local stage = t.openScenario("recipes_common", { size = Vector2.new(390, 844), frames = 30 })
	local card = t.maybe(t.find(stage, "Dividers"), "Frame")
	t.check("the divider card mounts", card ~= nil)
	if not card then
		return
	end
	local scroller = card:FindFirstAncestorWhichIsA("ScrollingFrame")
	if scroller then
		scroller.CanvasPosition = Vector2.new(
			0,
			math.max(0, card.AbsolutePosition.Y - scroller.AbsolutePosition.Y + scroller.CanvasPosition.Y - 40)
		)
		t.settle(10)
	end
	local box = t.rect(card)
	t.check("one bounded card holds every line: at most 360 wide", box.w <= 360.5, box.w)
	t.check("the card is on the 390 px screen", box.x >= -0.5 and box.r <= 390.5, box)
	local function line(name: string)
		local divider = t.find(card, name)
		return divider and t.find(divider, "Line")
	end
	local full, leading, trailing, both, heavy =
		t.maybe(line("DividerFull"), "Frame"),
		t.maybe(line("DividerLeading"), "Frame"),
		t.maybe(line("DividerTrailing"), "Frame"),
		t.maybe(line("DividerBoth"), "Frame"),
		t.maybe(line("DividerHeavy"), "Frame")
	local leadingRow = t.maybe(t.find(card, "DividerLeading"), "Frame")
	local text = leadingRow and t.find(assert(t.find(leadingRow, "Row")), "Title")
	t.check(
		"every line and the leading title are found",
		(full and leading and trailing and both and heavy and text) ~= nil
	)
	if not (full and leading and trailing and both and heavy and text) then
		return
	end
	local f, l, r, b, h = t.rect(full), t.rect(leading), t.rect(trailing), t.rect(both), t.rect(heavy)
	local inset = t.rect(t.as(text, "GuiObject")).x - t.rect(t.get(assert(leadingRow), "Row", "GuiObject")).x
	local function nativeInset(name: string): number
		local row = t.get(assert(t.find(card, name)), "Row", "Frame")
		local title = t.get(row, "Title", "TextLabel")
		return UDim.new(0, math.max(0, title.AbsolutePosition.X - row.AbsolutePosition.X)).Offset
	end
	local leadingInset, trailingInset, bothInset =
		nativeInset("DividerLeading"), nativeInset("DividerTrailing"), nativeInset("DividerBoth")
	t.note("text inset", inset)
	t.note("native text offsets", { leading = leadingInset, trailing = trailingInset, both = bothInset })
	t.check("the inset is the icon and its gap, not zero", inset > 8, inset)
	t.near(
		"a leading inset starts at the native text offset",
		l.x,
		t.rect(t.get(assert(leadingRow), "Row", "Frame")).x + leadingInset,
		0.5
	)
	t.near("a leading inset starts one native icon and gap in", l.x - f.x, leadingInset, 0.5)
	t.near("a leading inset keeps the full trailing end", l.r, f.r, 0.5)
	t.near("a trailing inset keeps the full leading start", r.x, f.x, 0.5)
	t.near("a trailing inset stops one native icon and gap short", r.r, f.r - trailingInset, 0.5)
	t.near("both insets start at their row's native text offset", b.x, f.x + bothInset, 0.5)
	t.near("both insets end at their row's native trailing offset", b.r, f.r - bothInset, 0.5)
	t.check("the full line sits inside the card", f.x >= box.x - 0.5 and f.r <= box.r + 0.5, { f, box })
	t.near("the heavy line is three hairlines", h.h, 3 * f.h, 0.5)
end)

return cases
