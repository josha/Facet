--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local Lifts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_lifts)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type MenuSpec = typeof(require("@repo/tools/typecheck/aliases").MenuSpec)
type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
type NumberMenuSpec = typeof(require("@repo/tools/typecheck/aliases").NumberMenuSpec)
type NumberMenuChoice = typeof(require("@repo/tools/typecheck/aliases").NumberMenuChoice)
type NumberMenuItem = typeof(require("@repo/tools/typecheck/aliases").NumberMenuItem)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringMenuItem = typeof(require("@repo/tools/typecheck/aliases").StringMenuItem)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)

local buttonNamed = Lifts.buttonNamed
local crossings = Lifts.crossings
local centre = Lifts.centre
local windowRect = Lifts.windowRect
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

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

return { cases = cases }
