--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local overlap = Kit.overlap
local Phones = require(game:GetService("ReplicatedStorage").FacetLive.parts.needs_live_c_phones)
type TextRole = typeof(require("@repo/tools/typecheck/aliases").TextRole)
type LiveModule = typeof(require("@repo/tools/studio/live"))
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RadialItem = typeof(require("@repo/tools/typecheck/aliases").RadialItem)
type StringRadialItem = typeof(require("@repo/tools/typecheck/aliases").StringRadialItem)
type StringRadialAction = typeof(require("@repo/tools/typecheck/aliases").StringRadialAction)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type IdRowsCell = typeof(require("@repo/src/vendor/compose/src/core").cell({ { id = "" } }))
type IdReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").IdReadOnlyValue)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = Kit.joined({ Phones.cases })

local add = Kit.add(cases)

local interactive = Kit.interactive(cases)

type Rect = { x: number, y: number, w: number, h: number, r: number, b: number }
type PlaylistBuild = {
	screen: () -> unknown,
	baseRows: { peek: (unknown) -> { { id: string } } },
	ratingFor: (string) -> { peek: (unknown) -> number },
}

local PICKER_STYLES = { "automatic", "segmented", "inline", "radioGroup", "navigationLink", "menu" }
local PICKER_SIZES = {
	Vector2.new(390, 844),
	Vector2.new(844, 390),
	Vector2.new(1080, 810),
	Vector2.new(1280, 720),
	Vector2.new(1920, 1080),
}

add("radial-retiring-branch-refuses-selection", {}, function(t)
	local live = (require :: (Instance) -> LiveModule)(assert(script.Parent).Parent)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local leaves: { StringRadialItem } = {
			{ id = "Leaf", label = "Leaf", completion = "stay" },
			{ id = "Twig", label = "Twig", completion = "stay" },
		}
		local branch: StringRadialAction = { id = "Branch", label = "Branch", children = leaves }
		local other: StringRadialAction = { id = "Other", label = "Other", completion = "stay" }
		local items: { RadialItem } = { branch, other }
		return UI.RadialMenu "RadialMenu" {
			isPresented = Compose.cell(true),
			items = items,
		}
	end, { size = Vector2.new(900, 700), motionLevel = "normal", frames = 30 })
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local retiring = visibleNamed(t, assert(gui), "Sector-Branch")
	local button = retiring and retiring:FindFirstChild("Branch", true)
	if not (retiring and button) then
		t.check("the Branch sector and its button were found", false)
		return
	end
	GuiService.SelectedObject = t.as(button, "TextButton")
	t.settle(2)
	t.check("the Branch button holds the selection", GuiService.SelectedObject == button, selectedName())
	local pressed = live.press({ "ButtonA" }, 2)
	t.note("activation", pressed)
	t.check("ButtonA keeps the retiring sector mounted while it fades", retiring.Parent ~= nil)
	t.check(
		"the retiring sector stops taking input",
		retiring.Parent and not t.as(retiring.Parent, "Frame").Interactable
	)
	GuiService.SelectedObject = t.as(button, "TextButton")
	t.note("a script can still set the selection on the retiring button", selectedName())
	local away = game:GetService("HttpService"):JSONDecode(live.press({ "DPadRight" }, 2))
	t.check(
		"one real D-pad press moves the selection off the retiring button",
		GuiService.SelectedObject ~= button,
		away.selections
	)
	local walked = live.press({ "DPadRight", "DPadDown", "DPadLeft", "DPadRight", "DPadDown" }, 2)
	t.note("walk", walked)
	local shared = game:GetService("HttpService"):JSONDecode(walked)
	local landed = false
	for _, entry in shared.selections do
		if string.find(entry, ">Branch$") then
			landed = true
		end
	end
	t.check("real D-pad presses never land on the retiring button", not landed, shared.selections)
	t.settle(40)
	t.check("the retiring sector is released after its fade", retiring.Parent == nil)
	GuiService.SelectedObject = nil
end)

add("playlist-pad-reorder-and-tray-walk", {}, function(t)
	local live = (require :: (Instance) -> LiveModule)(assert(script.Parent).Parent)
	local built: PlaylistBuild
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		local ctx = t.context(UI, Host, Compose, env)
		local folder = game:GetService("ReplicatedStorage"):WaitForChild("FacetExamples")
		built = (require :: (Instance) -> typeof(require("@repo/examples/gallery/examples/02_playlist_table")))(
			folder:WaitForChild("02_playlist_table")
		).build(ctx)
		return built.screen()
	end, { size = Vector2.new(1100, 700), frames = 30 })
	local function ids(): string
		local out = {}
		for _, track in built.baseRows:peek() do
			table.insert(out, track.id)
		end
		return table.concat(out, ",")
	end
	local body = t.maybe(t.find(stage, "Body"), "GuiBase2d")
	local edit = t.maybe(visibleNamed(t, stage, "Edit"), "TextButton")
	if edit then
		GuiService.SelectedObject = edit
		t.settle(2)
		t.note("edit", live.press({ "ButtonA" }))
		t.settle(10)
	end
	local neon = body and body:FindFirstChild("neon", true)
	local handle = neon and neon:FindFirstChild("Move", true)
	if not handle then
		t.check("the neon row Move handle was found", false)
		return
	end
	GuiService.SelectedObject = t.as(handle, "GuiObject")
	t.settle(2)
	local grabbed = live.press({ "ButtonA" })
	t.note("grab", grabbed)
	t.check("ButtonA on the Move handle grabs the row", selectedName() == "Drop", selectedName())
	local moved = live.press({ "DPadDown", "DPadDown", "ButtonA" })
	t.note("move and drop", moved)
	t.check("DPadDown twice then ButtonA drops neon two rows lower", ids() == "drift,turbo,neon,pit,photo,apex", ids())
	GuiService.SelectedObject = edit
	t.settle(2)
	t.note("leave edit", live.press({ "ButtonA" }))
	t.settle(10)
	t.check(
		"Done returns the table to browse mode",
		edit ~= nil and edit.ContentText == "Edit",
		edit and edit.ContentText
	)
	GuiService.SelectedObject = nil
	t.settle(6)
	local first = built.baseRows:peek()[1].id
	local row = t.maybe(assert(assert(body):FindFirstChild(first, true)), "GuiBase2d")
	local hit = row and row:FindFirstChild("RowHit", true)
	if not (row and hit) then
		t.check("the first row and its hit were found", false)
		return
	end
	local rating = built.ratingFor(first)
	local before = rating:peek()
	GuiService.SelectedObject = t.as(hit, "GuiObject")
	t.settle(2)
	local walk = live.press({
		"DPadRight",
		"DPadRight",
		"DPadRight",
		"DPadRight",
		"DPadRight",
		"DPadRight",
		"DPadRight",
		"DPadRight",
	})
	t.note("walk", walk)
	t.note("rating before and after", { before, rating:peek() })
	t.check("the pad walk pushes the rating to its maximum", rating:peek() == 5, rating:peek())
	GuiService.SelectedObject = t.as(hit, "GuiObject")
	t.settle(2)
	t.note("reveal actions", live.press({ "ButtonX" }))
	t.settle(20)
	local layer = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local panel = layer and visibleNamed(t, layer, "MenuPanel")
	local remove = panel and panel:FindFirstChild("trailing:remove", true)
	t.check("ButtonX opens the row actions menu with Remove", remove ~= nil and t.visible(remove))
	t.note("walk actions", live.press({ "DPadDown" }))
	t.check("DPadDown reaches Remove after Top", GuiService.SelectedObject == remove, selectedName())
	t.note("remove", live.press({ "ButtonA" }))
	t.settle(20)
	t.check("ButtonA on Remove deletes the selected track", ids() == "turbo,neon,pit,photo,apex", ids())
	t.note(
		"input policy",
		"Gamepad uses ButtonX and the actions menu; pointer swipe is disabled while Gamepad is preferred"
	)
	GuiService.SelectedObject = nil
end)

local SHORT_OPTIONS: { StringPickerOption } = {
	{ value = "a", label = "Open" },
	{ value = "b", label = "Club" },
}

add("picker-style-sweep", {}, function(t)
	local options = {
		{ value = "a", label = "Arcade handling" },
		{ value = "b", label = "Simulation handling" },
		{ value = "c", label = "Drift assist" },
		{ value = "d", label = "Rally gravel" },
	}
	for _, theme in t.themes do
		for _, size in PICKER_SIZES do
			for _, style in PICKER_STYLES do
				local where = `{theme.name} {size.X}x{size.Y} {style}`
				local opened: BooleanCell
				local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
					opened = Compose.cell(false)
					return Host.Frame "Column" {
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						BackgroundTransparency = 1,
						Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
						UI.Picker "Handling" {
							label = "Handling",
							style = style :: (
								"automatic" | "segmented" | "inline" | "radioGroup" | "navigationLink" | "menu"
							),
							selected = Compose.cell("b"),
							options = if style == "segmented" then SHORT_OPTIONS else options,
							isPresented = opened,
							query = if style == "navigationLink" then Compose.cell("") else nil,
							LayoutOrder = 1,
						},
						UI.Text "Below" { text = "Neighbour", LayoutOrder = 2 },
					}
				end, { theme = theme.package, size = size, frames = 12 })
				local picker, below = t.as(t.find(stage, "Handling"), "GuiBase2d"), t.get(stage, "Below", "GuiBase2d")
				t.stable(picker)
				t.check(where .. " closed picker clear of its neighbour", not overlap(t.rect(picker), t.rect(below)), {
					picker = t.rect(picker),
					below = t.rect(below),
				})
				local found = t.offenders(picker, stage)
				t.check(where .. " closed picker inside the screen", #found.lateral == 0, found.lateral)
				t.check(where .. " closed picker text not clipped", #found.clipped == 0, found.clipped)
				if style == "menu" then
					opened:set(true)
					t.settle(20)
					local panel = visibleNamed(t, stage, "MenuPanel") or visibleNamed(t, stage, "SheetPanel")
					t.check(where .. " open panel shows", panel ~= nil)
					if panel then
						t.stable(panel)
						t.inside(where .. " open panel inside the screen", panel, stage, 1)
						local rows: { Rect } = {}
						for _, node in panel:GetDescendants() do
							if node:IsA("TextButton") and t.visible(node) and node.ContentText ~= "" then
								rows[#rows + 1] = t.rect(node)
							end
						end
						local crossed = 0
						for i = 1, #rows do
							for j = i + 1, #rows do
								if overlap(rows[i], rows[j]) then
									crossed += 1
								end
							end
						end
						t.check(where .. " open rows do not overlap", crossed == 0, crossed)
					end
				end
				t.cleanup()
			end
		end
	end
end)

interactive("grabber-activation-cycles-detents", {}, function(t)
	local value = {}
	t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		value.detent = Compose.cell("medium")
		value.shown = Compose.cell(true)
		return UI.Sheet {
			isPresented = value.shown,
			detent = value.detent,
			detents = { "medium", "large", { id = "short", height = 260 } } :: { SheetDetent },
			title = "Loadout",
			content = function(): Instance
				return UI.Text { text = "Pick a loadout" }
			end,
		}
	end, { frames = 20 })
	local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	value.grabber = visibleNamed(t, gui, "Grabber")
	t.check("the grabber shows", value.grabber ~= nil)
	GuiService.SelectedObject = value.grabber
	t.check("the grabber accepts selection", selectedName() == "Grabber", selectedName())
	return value
end, {
	afterFirst = function(t, value)
		t.check("the first press moves to large", value.detent:peek() == "large", value.detent:peek())
	end,
	afterLower = function(t, value)
		t.check("Left selects the next shorter detent", value.detent:peek() == "medium", value.detent:peek())
	end,
	afterShortest = function(t, value)
		t.check("Left reaches the authored short detent", value.detent:peek() == "short", value.detent:peek())
	end,
	afterGrow = function(t, value)
		t.check("A grows the short detent to medium", value.detent:peek() == "medium", value.detent:peek())
	end,
	afterLargest = function(t, value)
		t.check("A grows medium to large", value.detent:peek() == "large", value.detent:peek())
		t.check(
			"the largest detent names the Close action",
			value.grabber:GetAttribute("AccessibleLabel") == "Close sheet"
		)
	end,
	afterClose = function(t, value)
		t.check("A at the largest detent dismisses the sheet", value.shown:peek() == false)
		GuiService.SelectedObject = nil
	end,
})

add("nested-tabs-fit-a-short-screen", {}, function(t)
	local stage, context = t.gallery({ size = Vector2.new(640, 320), demo = "all-controls" })
	t.settle(10)
	local navigation = visibleNamed(t, stage, "navigation")
	if navigation then
		navigation:SetAttribute("FacetLiveProbe", true)
	end
	t.check("the Navigation category exists", navigation ~= nil)
	local report = context.dispatch("report")
	t.note("report", report and report.current)
	local found = t.offenders(stage, stage)
	t.check("no tab label is clipped at 640x320", #found.clipped == 0, found.clipped)
	t.check("nothing crosses a lateral edge at 640x320", #found.lateral == 0, found.lateral)
	local body = t.find(stage, "Page") or t.find(stage, "Content")
	t.note("page body", body and t.as(body, "Frame").AbsoluteSize)
	t.note("preferred text size", t.environment.preferredTextSize)
end)

add("virtual-list-clamps-across-tabs", {}, function(t)
	local rows: IdRowsCell
	local selection: StringCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		rows = Compose.cell((function()
			local list: { { id: string } } = {}
			for index = 1, 100 do
				list[index] = { id = tostring(index) }
			end
			return list
		end)())
		selection = Compose.cell("a")
		return UI.TabView "Tabs" {
			selection = selection,
			Size = UDim2.fromOffset(400, 360),
			tabs = {
				{
					id = "a",
					label = "List",
					content = function()
						return UI.VirtualList "List" {
							from = rows,
							key = "id",
							itemSize = 100,
							Size = UDim2.fromOffset(300, 300),
							render = function(current: IdReadOnlyValue)
								return UI.Text { text = "Row " .. current:peek().id, Size = UDim2.fromScale(1, 1) }
							end,
						}
					end,
				} :: Tab,
				{
					id = "b",
					label = "Other",
					content = function()
						return Host.Frame { Size = UDim2.fromOffset(10, 10) }
					end,
				} :: Tab,
			},
		}
	end, { size = Vector2.new(600, 500), frames = 20 })
	local list = t.maybe(visibleNamed(t, stage, "List"), "ScrollingFrame")
	if not list then
		t.check("the list mounts", false)
		return
	end
	list.CanvasPosition = Vector2.new(0, 2050)
	t.settle(6)
	t.near("the list scrolled to 2050", list.CanvasPosition.Y, 2050, 1)
	selection:set("b")
	t.settle(6)
	local eight = {}
	for index = 1, 8 do
		eight[index] = { id = tostring(index) }
	end
	rows:set(eight)
	t.settle(6)
	selection:set("a")
	t.settle(12)
	list = visibleNamed(t, stage, "List")
	local maximum = t.as(list, "ScrollingFrame").AbsoluteCanvasSize.Y
		- t.as(list, "ScrollingFrame").AbsoluteWindowSize.Y
	t.near("shorter data clamps to the new maximum", t.as(list, "ScrollingFrame").CanvasPosition.Y, maximum, 1)
	selection:set("b")
	t.settle(6)
	rows:set({})
	t.settle(6)
	selection:set("a")
	t.settle(12)
	list = t.maybe(visibleNamed(t, stage, "List"), "ScrollingFrame")
	t.near("empty data returns to the top", list and list.CanvasPosition.Y or -1, 0, 0.5)
end)

add("type-roles-compile-to-native-fonts", {}, function(t)
	local roles = t.Facet.themes.TYPE_ROLES
	for _, theme in t.themes do
		local labels: { [string]: GuiObject } = {}
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			local children: { Instance } = { Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder } }
			for index, role in roles do
				local label =
					UI.Text { Name = role, text = "Sample " .. role, textRole = role :: TextRole, LayoutOrder = index }
				labels[role] = label
				table.insert(children, label)
			end
			return Host.Frame {
				Size = UDim2.fromOffset(600, 600),
				BackgroundTransparency = 1,
				table.unpack(children),
			}
		end, { theme = theme.package, size = Vector2.new(600, 600), frames = 10 })
		local typography = theme.package.metrics.typography
		for _, role in roles do
			local label = labels[role]
			local spec = typography[role]
			if label and spec and label:IsA("TextLabel") then
				t.check(
					`{theme.name} {role} carries its role tag`,
					label:HasTag("facet-type-" .. role),
					label:GetTags()
				)
				t.near(`{theme.name} {role} TextSize`, label:GetStyled("TextSize"), spec.size, 0.01)
				local face = label:GetStyled("FontFace")
				t.check(`{theme.name} {role} FontFace weight`, face.Weight.Name ~= "", tostring(face))
				t.check(
					`{theme.name} {role} TextBounds follow the size`,
					label.TextBounds.Y >= spec.size * 0.9,
					label.TextBounds
				)
			end
		end
		t.cleanup()
	end
end)

return cases
