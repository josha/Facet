--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local visibleNamed = Kit.visibleNamed
local partOf = Kit.partOf
local found = Kit.found
local overlap = Kit.overlap
local Panels = require(game:GetService("ReplicatedStorage").FacetLive.parts.weak3_surfaces_panels)
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type PickerOption = typeof(require("@repo/tools/typecheck/aliases").PickerOption)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local picker = Panels.picker
local textSizeOf = Panels.textSizeOf
local midline = Panels.midline
local host = Panels.host
local unemulated = Panels.unemulated
local cases: { Case } = {}

local add = Kit.add(cases)

local function emulate(t: LiveTest, device: string, input: Enum.PreferredInput?, orientation: Enum.ScreenOrientation?)
	local ok, problem = pcall(t.device, { device = device, input = input, orientation = orientation })
	if not ok then
		t.note(`device {device} failed`, tostring(problem))
	end
	return host(t)
end

local function dense(t: LiveTest)
	local themes = t.Facet.themes
	local definition: ThemeDefinition = {
		base = themes.neutralPackage(),
		identity = { id = "dense", displayName = "Dense", schemaVersion = themes.SCHEMA, version = "1.0.0" },
		metrics = { targetSizes = { minimum = 44, pointer = 28 } },
	}
	local package, report = themes.define(definition)
	return assert(package, report.errors[1] and report.errors[1].message)
end

local function rowsOf(t: LiveTest, panel: Instance?, ids: { string }): ({ GuiObject }, { LiveRect })
	local rows: { GuiObject }, rects: { LiveRect } = {}, {}
	for _, id in ids do
		local row = partOf(panel, id)
		if row then
			table.insert(rows, row)
			table.insert(rects, t.rect(row))
		end
	end
	return rows, rects
end

local function pitch(t: LiveTest, where: string, panel: Instance?, ids: { string }, want: number?, atLeast: number?)
	local rows, rects = rowsOf(t, panel, ids)
	local heights, collide, missing = {}, false, {}
	for index, rect in rects do
		if rect == nil then
			table.insert(missing, ids[index])
			continue
		end
		table.insert(heights, math.round(rect.h))
		local previous = rects[index - 1]
		if previous and overlap(previous, rect) then
			collide = true
		end
		local row = rows[index]
		t.check(
			`{where}: the {ids[index]} row is its own hit target`,
			row:IsA("GuiButton") and row.Active ~= false,
			{ row.ClassName, row.Active }
		)
	end
	t.check(`{where}: every row was found`, #missing == 0, missing)
	local text = table.concat(heights, ",")
	if want then
		t.check(`{where}: rows are {want} px`, text == `{want},{want},{want}`, text)
	end
	if atLeast then
		local ok = #heights == #ids
		for _, h in heights do
			ok = ok and h >= atLeast
		end
		t.check(`{where}: rows are at least {atLeast} px`, ok, text)
	end
	t.check(`{where}: neighbouring rows do not overlap`, not collide, rects)
end

local MENU_IDS = { "a", "b", "c" }

local function denseMenu(t: LiveTest, theme: LiveTheme)
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		open = Compose.cell(false)
		return UI.Menu "M" {
			Position = UDim2.fromOffset(40, 40),
			label = "Options",
			isPresented = open,
			items = {
				{ id = "a", label = "Alpha", onSelect = function() end } :: MenuItem,
				{ id = "b", label = "Beta", onSelect = function() end } :: MenuItem,
				{ id = "c", label = "Gamma", onSelect = function() end } :: MenuItem,
			},
		}
	end, { size = Vector2.new(800, 600), theme = theme, frames = 20 })
	open:set(true)
	t.settle(20)
	return stage, visibleNamed(t, stage, "MenuPanel")
end

add("menu-dense-pointer-rows-live", {}, function(t)
	unemulated(t)
	local pointer = host(t)
	t.note("pointer host", pointer)
	t.check("the Studio window is pointer-only", pointer.mouse and not pointer.touch and not pointer.gamepad, pointer)
	local stage, panel = denseMenu(t, dense(t))
	if not found(t, "the dense menu opened", { "panel" }, { panel = panel }) then
		return
	end
	t.stable(panel)
	pitch(t, "pointer-only", panel, MENU_IDS, 28)
	emulate(t, "iphone_14", Enum.PreferredInput.Touch, Enum.ScreenOrientation.Portrait)
	t.note("touch host", host(t))
	t.settle(10)
	panel = visibleNamed(t, stage, "MenuPanel") or panel
	pitch(t, "touch arrives", panel, MENU_IDS, 44)
	unemulated(t)
	t.note("pointer again host", host(t))
	panel = visibleNamed(t, stage, "MenuPanel") or panel
	pitch(t, "back to pointer-only", panel, MENU_IDS, 28)
	emulate(t, "xbox", Enum.PreferredInput.Gamepad)
	t.note("gamepad host", host(t))
	t.settle(10)
	panel = visibleNamed(t, stage, "MenuPanel") or panel
	pitch(t, "a gamepad arrives", panel, MENU_IDS, if GuiService:IsTenFootInterface() then 44 * 1.5 else 44)
	unemulated(t)
	panel = visibleNamed(t, stage, "MenuPanel") or panel
	pitch(t, "the gamepad leaves", panel, MENU_IDS, 28)
	t.cleanup()
	unemulated(t)
	local _, neutral = denseMenu(t, t.themes[1].package)
	if found(t, "the Neutral menu opened", { "panel" }, { panel = neutral }) then
		t.stable(neutral)
		pitch(t, "Neutral under pointer-only", neutral, MENU_IDS, 44)
	end
end)

add("picker-dense-pointer-rows-live", {}, function(t)
	unemulated(t)
	t.note("pointer host", host(t))
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		open = Compose.cell(false)
		return picker(UI, {
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(240, 0),
			style = "menu" :: "menu",
			selected = Compose.cell("normal"),
			isPresented = open,
			options = {
				{ value = "slow", label = "Slow" } :: PickerOption,
				{ value = "normal", label = "Normal" } :: PickerOption,
				{ value = "fast", label = "Fast" } :: PickerOption,
			},
		}, "P")
	end, { size = Vector2.new(800, 600), theme = dense(t), frames = 20 })
	open:set(true)
	t.settle(20)
	local ids = { "slow", "normal", "fast" }
	local panel = visibleNamed(t, stage, "MenuPanel")
	if not found(t, "the dense picker menu opened", { "panel" }, { panel = panel }) then
		return
	end
	t.stable(panel)
	pitch(t, "pointer-only", panel, ids, 28)
	emulate(t, "iphone_14", Enum.PreferredInput.Touch, Enum.ScreenOrientation.Portrait)
	t.note("touch host", host(t))
	t.settle(10)
	panel = visibleNamed(t, stage, "MenuPanel") or panel
	pitch(t, "touch arrives", panel, ids, nil, 44)
	unemulated(t)
	panel = visibleNamed(t, stage, "MenuPanel") or panel
	pitch(t, "back to pointer-only", panel, ids, 28)
	open:set(false)
end)

add("outline-disclosure-indent", {}, function(t)
	t.note("host", host(t))
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Tree" {
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(390, 400),
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
			UI.DisclosureGroup "G" {
				label = "Inputs",
				appearance = "outline" :: "outline",
				textSize = "label" :: "label",
				indent = "m" :: "m",
				expanded = Compose.cell(true),
				content = function(): Instance
					return UI.Text { Name = "Row", text = "Button", AutomaticSize = Enum.AutomaticSize.XY }
				end,
			},
		}
	end, { size = Vector2.new(390, 400), frames = 20 })
	local group = t.get(stage, "G", "Frame")
	local header = partOf(group, "Header")
	local row = partOf(group, "Row")
	local title = header and (partOf(header, "Title") or partOf(header, "Label"))
	if
		found(t, "the group, header, title and row were found", { "group", "header", "title", "row" }, {
			group = group,
			header = header,
			title = title,
			row = row,
		})
	then
		t.stable(row)
		t.note("rects", { group = t.rect(group), header = t.rect(assert(header)), row = t.rect(assert(row)) })
		t.near(
			"the body row solves 16 px (space m) in from the group",
			assert(row.AbsolutePosition).X - group.AbsolutePosition.X,
			16,
			0.5
		)
		t.check(
			"the expanded header wears no selected wash",
			not assert(header):HasTag("facet-selected"),
			assert(header):GetTags()
		)
		t.check("the group is an outline", group:HasTag("facet-disclosure-outline"), group:GetTags())
		local typography = t.Facet.themes.neutralPackage().metrics.typography
		t.near("the title draws at the label role", textSizeOf(t.as(title, "TextLabel")), typography.label.size, 0.01)
		t.check("the row is below the header", assert(row).AbsolutePosition.Y >= t.rect(assert(header)).b - 0.5)
	end
end)

add("picker-start-inline-hug", {}, function(t)
	t.note("host", host(t))
	local function build(theme: LiveTheme?)
		return t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Strip" {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(40, 40),
				Size = UDim2.fromOffset(0, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				Host.UIListLayout { FillDirection = Enum.FillDirection.Horizontal },
				picker(UI, {
					label = "Motion",
					style = "menu" :: "menu",
					valueAlignment = "start" :: "start",
					sizing = "hug" :: "hug",
					controlSize = "compact" :: "compact",
					selected = Compose.cell("normal"),
					options = {
						{ value = "slow", label = "Slow" } :: PickerOption,
						{ value = "normal", label = "Normal" } :: PickerOption,
						{ value = "fast", label = "Fast" } :: PickerOption,
					},
				}, "P"),
			}
		end, { size = Vector2.new(1280, 700), theme = theme, frames = 20 })
	end
	local function parts(stage: Frame)
		local root = t.find(stage, "P")
		local label = root and root:FindFirstChild("Label")
		local trigger = root and partOf(root, "Trigger")
		return root, label, trigger
	end
	local stage = build(nil)
	local root, label, trigger = parts(stage)
	if
		found(t, "the picker row, label and trigger were found", { "root", "label", "trigger" }, {
			root = root,
			label = label,
			trigger = trigger,
		})
	then
		t.stable(trigger)
		local l, g = t.rect(t.as(label, "TextLabel")), t.rect(assert(trigger))
		t.note("rects", { label = l, trigger = g, root = t.rect(t.as(root, "Frame")) })
		t.near("the title and trigger midlines meet", midline(l), midline(g), 1)
		t.check("the trigger follows the title within 32 px", g.x >= l.r - 0.5 and g.x - l.r < 32, { l.r, g.x })
		t.check(
			"the hugging pair is narrower than 400 px",
			t.as(root, "Frame").AbsoluteSize.X < 400,
			t.as(root, "Frame").AbsoluteSize.X
		)
		t.check(
			"the title fits on its line",
			t.fits(t.as(label, "TextLabel")),
			{ t.as(label, "TextLabel").TextBounds, t.as(label, "TextLabel").AbsoluteSize }
		)
	end
end)

add("picker-touch-inline-hug", {}, function(t)
	local phone = emulate(t, "iphone_14", Enum.PreferredInput.Touch, Enum.ScreenOrientation.LandscapeRight)
	t.note("host", phone)
	t.check("the preferred input is touch", phone.preferred == tostring(Enum.PreferredInput.Touch), phone.preferred)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Strip" {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			Host.UIListLayout { FillDirection = Enum.FillDirection.Horizontal },
			picker(UI, {
				label = "Motion",
				style = "menu" :: "menu",
				valueAlignment = "start" :: "start",
				sizing = "hug" :: "hug",
				controlSize = "compact" :: "compact",
				selected = Compose.cell("normal"),
				options = {
					{ value = "slow", label = "Slow" } :: PickerOption,
					{ value = "normal", label = "Normal" } :: PickerOption,
					{ value = "fast", label = "Fast" } :: PickerOption,
				},
			}, "P"),
		}
	end, { frames = 20 })
	local root = t.maybe(t.find(stage, "P"), "Frame")
	local trigger = root and partOf(root, "Trigger")
	local label = root and root:FindFirstChild("Label")
	if
		found(t, "the row, label and trigger were found", { "trigger", "label" }, { trigger = trigger, label = label })
	then
		t.stable(trigger)
		local g, l = t.rect(assert(trigger)), t.rect(t.as(label, "TextLabel"))
		t.note("rects", { trigger = g, label = l, root = t.rect(assert(root)) })
		t.check("under touch the trigger hugs its value wider than 48 px", g.w > 48, g.w)
		t.check("the title keeps its line beside the trigger", g.x >= l.r - 0.5, { l.r, g.x })
		local value: (TextLabel | TextButton)? = nil
		if trigger and trigger:IsA("TextButton") and trigger.ContentText == "Normal" then
			value = trigger
		end
		for _, node in assert(trigger):GetDescendants() do
			if (node:IsA("TextLabel") or node:IsA("TextButton")) and node.ContentText == "Normal" then
				value = node
			end
		end
		t.note(
			"trigger texts",
			(function()
				local out = {}
				for _, node in assert(trigger):GetDescendants() do
					if node:IsA("TextLabel") or node:IsA("TextButton") then
						table.insert(out, { node.Name, node.ContentText })
					end
				end
				return out
			end)()
		)
		t.check("the value word is drawn whole", value ~= nil and t.fits(value), value and {
			value.TextBounds,
			value.AbsoluteSize,
		})
	end
end)

add("sheet-adaptive-side-edge", {}, function(t)
	unemulated(t)
	t.note("pointer host", host(t))
	local function sheet(size: Vector2, reduced: boolean)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Room" {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				UI.Sheet "Inspector" {
					isPresented = Compose.cell(true),
					detent = Compose.cell("medium"),
					placement = "adaptive" :: "adaptive",
					title = "Inspector",
					content = function(): Instance
						return UI.Text { Name = "Copy", text = "Details", AutomaticSize = Enum.AutomaticSize.XY }
					end,
				},
			}
		end, { size = size, motionLevel = if reduced then "none" else "normal", frames = 2 })
		return stage, nil
	end
	local stage = sheet(Vector2.new(1200, 800), false)
	local samples: { number } = {}
	local panel: GuiObject? = nil
	for _ = 1, 90 do
		t.settle(1)
		panel = panel or visibleNamed(t, stage, "SheetPanel")
		if panel then
			table.insert(samples, math.round(panel.AbsolutePosition.X - stage.AbsolutePosition.X))
		end
	end
	if found(t, "desktop: the sheet panel was found", { "panel" }, { panel = panel }) then
		t.stable(panel)
		local p, room = t.rect(t.as(panel, "Frame")), t.rect(stage)
		t.note("desktop rects", { panel = p, room = room, samples = samples })
		t.check(
			"desktop: the placement is side",
			t.as(panel, "Frame"):GetAttribute("FacetPlacement") == "side",
			t.as(panel, "Frame"):GetAttribute("FacetPlacement")
		)
		t.near("desktop: the sheet's right edge is the room's right edge", p.r, room.r, 1)
		t.check("desktop: the sheet is narrower than the room", p.w < room.w - 100, { p.w, room.w })
		local first, last = samples[1], samples[#samples]
		t.check(
			"desktop: the sheet slides in from the right edge",
			first ~= nil and last ~= nil and first > last + 8,
			{ first = first, last = last, count = #samples }
		)
	end
	t.cleanup()
	stage = sheet(Vector2.new(390, 800), true)
	panel = visibleNamed(t, stage, "SheetPanel")
	if found(t, "compact: the sheet panel was found", { "panel" }, { panel = panel }) then
		t.stable(panel)
		t.check(
			"compact width keeps the bottom",
			t.as(panel, "Frame"):GetAttribute("FacetPlacement") == "bottom",
			assert(panel):GetAttribute("FacetPlacement")
		)
		t.near("compact: the sheet sits on the bottom edge", t.rect(t.as(panel, "Frame")).b, t.rect(stage).b, 1)
	end
	t.cleanup()
	local phone = emulate(t, "iphone_14", Enum.PreferredInput.Touch, Enum.ScreenOrientation.LandscapeRight)
	t.note("touch host", phone)
	stage = sheet(Vector2.new(1200, 800), true)
	panel = visibleNamed(t, stage, "SheetPanel")
	if found(t, "touch: the sheet panel was found", { "panel" }, { panel = panel }) then
		t.stable(panel)
		t.check(
			"touch keeps the bottom",
			t.as(panel, "Frame"):GetAttribute("FacetPlacement") == "bottom",
			t.as(panel, "Frame"):GetAttribute("FacetPlacement")
		)
		t.near("touch: the sheet sits on the bottom edge", t.rect(t.as(panel, "Frame")).b, t.rect(stage).b, 1)
	end
end)

return { cases = cases }
