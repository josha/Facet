--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local Lifts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_lifts)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type NamedRect = Lifts.NamedRect

local within = Lifts.within
local crossings = Lifts.crossings
local centre = Lifts.centre
local paginationItems = Lifts.paginationItems
local paginationText = Lifts.paginationText
local settledText = Lifts.settledText
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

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

return { cases = cases }
