--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local overlap = Kit.overlap
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type NumberReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").NumberReadOnlyValue)

local cases: { Case } = {}

local add = Kit.add(cases)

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

local function within(node: Instance?, root: Instance?): boolean
	return node ~= nil and root ~= nil and (node == root or node:IsDescendantOf(root))
end

local function buttonNamed(root: Instance, name: string): TextButton?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("TextButton") then
			return node
		end
	end
	return nil
end

export type NamedRect = { name: string, rect: LiveRect }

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

return {
	buttonNamed = buttonNamed,
	cases = cases,
	centre = centre,
	crossings = crossings,
	paginationItems = paginationItems,
	paginationText = paginationText,
	screenPoint = screenPoint,
	settledText = settledText,
	windowRect = windowRect,
	within = within,
}
