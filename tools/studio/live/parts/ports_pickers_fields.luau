--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local partOf = Kit.partOf
local found = Kit.found
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type CellFactory = { cell: typeof(require("@repo/src/vendor/compose/src/core").cell) }
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

local function sameRect(a: LiveRect, b: LiveRect, tolerance: number?): boolean
	local margin = tolerance or 0.5
	return math.abs(a.x - b.x) <= margin
		and math.abs(a.y - b.y) <= margin
		and math.abs(a.w - b.w) <= margin
		and math.abs(a.h - b.h) <= margin
end

local function point(node: GuiObject?, dx: number?, dy: number?): { number }
	local plate = assert(node)
	local at, size = plate.AbsolutePosition, plate.AbsoluteSize
	local x = at.X + (if dx then dx else size.X / 2)
	local y = at.Y + (if dy then dy else size.Y / 2)
	return { math.floor(x + 0.5), math.floor(y + 0.5) }
end

local function styled(node: Instance, property: string): unknown
	local ok, value = pcall(function()
		return node:GetStyled(property)
	end)
	if ok and value ~= nil then
		return value
	end
	return ((node :: unknown) :: { [string]: unknown })[property]
end

local function numberOf(node: Instance, property: string): number
	local value = styled(node, property)
	assert(type(value) == "number", `{node.Name} {property} is not a number`)
	return value
end

local function themeNamed(t: LiveTest, name: string): LiveTheme?
	local wanted = string.lower((string.gsub(name, "_", "")))
	for _, entry in t.themes do
		if string.lower((string.gsub(entry.name, "_", ""))) == wanted then
			return entry.package
		end
	end
	return nil
end

local function pointerScreen(t: LiveTest, width: number, height: number)
	t.device({ device = "generic_handheld_720", width = width, height = height })
	local tenFoot = GuiService:IsTenFootInterface()
	if tenFoot then
		t.device({ device = "xbox", frames = 1 })
		pcall(function()
			game:GetService("StudioDeviceSimulatorService"):StopSimulationAsync()
		end)
		t.settle(30)
	end
	t.note(`screen for {width}x{height}`, {
		viewport = workspace.CurrentCamera.ViewportSize,
		preferred = tostring(game:GetService("UserInputService").PreferredInput),
		handheldWasTenFoot = tenFoot,
	})
	t.check(
		`the {width}x{height} pointer screen is not a ten-foot interface`,
		not GuiService:IsTenFootInterface(),
		GuiService:IsTenFootInterface()
	)
end

local function layerOf(stage: Frame)
	return stage:FindFirstAncestorWhichIsA("ScreenGui")
end

export type Walk = { visited: { string }, connection: RBXScriptConnection? }

local function watchSelection(value: Walk)
	local visited: { string } = {}
	value.visited = visited
	if value.connection then
		value.connection:Disconnect()
	end
	value.connection = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		local selected = GuiService.SelectedObject
		if selected then
			table.insert(visited, selected.Name)
		end
	end)
end

local opening: { BooleanCell } = {}

local function openLater(Compose: CellFactory): BooleanCell
	local cell = Compose.cell(false)
	table.insert(opening, cell)
	return cell
end

local function openNow(t: LiveTest)
	t.settle(4)
	for _, cell in opening do
		cell:set(true)
	end
	table.clear(opening)
	t.settle(12)
end

local LABELLED = { "Handle", "JoinCode", "Briefing", "Fee", "Speed" }

add("fields-label-above", {}, function(t)
	for _, size in { Vector2.new(1280, 720), Vector2.new(320, 800) } do
		local where = `{size.X}x{size.Y}`
		local stage = t.openScenario("text_controls", { size = size })
		for _, name in LABELLED do
			local field = t.find(stage, name)
			local label = partOf(field, "Label")
			local title = t.as(partOf(label, "Title"), "TextLabel")
			local input = partOf(field, "Input")
			if
				not found(
					t,
					`{where} {name} has Label, Title and Input`,
					{ "label", "title", "input" },
					{ label = label, title = title, input = input }
				)
			then
				continue
			end
			t.stable(input)
			t.stable(label)
			t.stable(title)
			t.settle(4)
			local l, ti, i = t.rect(assert(label)), t.rect(title), t.rect(assert(input))
			t.check(`{where} {name} label sits above its Input`, l.b <= i.y + 0.5, { label = l.b, input = i.y })
			t.near(`{where} {name} label is as tall as its title text`, l.h, ti.h, 1)
			t.check(`{where} {name} title bottom meets the label bottom`, math.abs(ti.b - l.b) <= 1, {
				title = { ti.y, ti.h, ti.b },
				label = { l.y, l.h, l.b },
				bounds = title.TextBounds,
			})
			t.check(`{where} {name} title stays inside the label width`, ti.x >= l.x - 0.5 and ti.r <= l.r + 0.5, {
				title = { ti.x, ti.r },
				label = { l.x, l.r },
			})
			t.check(`{where} {name} title text fits its box`, t.fits(title), { title.TextBounds, title.AbsoluteSize })
		end
		t.cleanup()
	end
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.TextInput "Long" {
			value = Compose.cell(""),
			label = "Your full racing name as it appears on the season leaderboard",
			requiredMark = "required" :: "required",
		}
	end, { size = Vector2.new(320, 400), frames = 20 })
	local label = partOf(t.find(stage, "Long"), "Label")
	local title = t.as(partOf(label, "Title"), "TextLabel")
	if not found(t, "the long label has Label and Title", { "label", "title" }, { label = label, title = title }) then
		return
	end
	t.stable(title)
	local l, ti = t.rect(assert(label)), t.rect(title)
	t.check("the long title wraps inside the 320 px label", ti.r <= l.r + 0.5 and ti.w <= 320.5, { ti.w, l.w })
	t.check("the long title text fits its wrapped box", t.fits(title), { title.TextBounds, title.AbsoluteSize })
	t.check("the long title wraps onto more than one line", title.TextBounds.Y > title.TextSize * 1.5, {
		bounds = title.TextBounds,
		size = title.TextSize,
	})
	t.check(
		"the required mark is part of the label words",
		string.sub(title.ContentText, -2) == " *",
		title.ContentText
	)
	t.check("the label grows with its wrapped title", l.h >= ti.h - 0.5, { l.h, ti.h })
	t.note("not checked", "a tap on the label putting the caret in the field is not driven here")
end)

add("fields-error-still", {}, function(t)
	local stage, built = t.openScenario("text_controls", { size = Vector2.new(1280, 720) })
	local field = t.find(stage, "Handle")
	local input = partOf(field, "Input")
	local mark = partOf(field, "MessageMark")
	local words = partOf(field, "Validation")
	if
		not found(
			t,
			"Handle has Input, MessageMark and Validation",
			{ "input", "mark", "words" },
			{ input = input, mark = mark, words = words }
		)
	then
		return
	end
	t.stable(input)
	local rest = t.rect(assert(input))
	t.near("the hint starts at the Input left edge at rest", assert(words).AbsolutePosition.X, rest.x, 1)
	for round = 1, 2 do
		local result = built.steps.nameError()
		t.settle(6)
		t.stable(input)
		local now = t.rect(assert(input))
		local shown = result.error ~= ""
		t.check(
			`round {round} ({if shown then "error on" else "error off"}): the Input keeps its position and size`,
			sameRect(now, rest),
			{ rest = { rest.x, rest.y, rest.w, rest.h }, now = { now.x, now.y, now.w, now.h } }
		)
		t.check(
			`round {round}: the error mark shows only with the error`,
			assert(mark).Visible == shown,
			assert(mark).Visible
		)
		if shown then
			t.stable(mark)
			t.settle(4)
			t.check(
				"the error mark is as tall as its message line",
				math.abs(assert(mark).AbsoluteSize.Y - assert(words).AbsoluteSize.Y) <= 1,
				{
					mark = assert(mark).AbsoluteSize,
					size = assert(mark).Size,
					styledSize = styled(assert(mark), "Size"),
					line = assert(words).AbsoluteSize,
					message = if assert(mark).Parent then t.as(mark.Parent, "Frame").AbsoluteSize else nil,
				}
			)
			local points = numberOf(assert(words), "TextSize")
			t.check("the error text is on one line at 1280 px", assert(words).AbsoluteSize.Y <= points * 1.6, {
				assert(words).AbsoluteSize,
				points,
			})
		else
			t.near("the hint returns to the Input left edge", assert(words).AbsolutePosition.X, rest.x, 1)
		end
	end
end)

add("fields-accessories", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Column" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.UIListLayout { Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder },
			UI.TextInput "Kitted" {
				LayoutOrder = 1,
				value = Compose.cell("Ada"),
				label = "Racer",
				clearButtonMode = "always" :: "always",
				leading = Host.Frame "Glyph" { Size = UDim2.fromOffset(20, 20) },
				trailing = UI.Button "Go" { label = "Go", onActivate = function() end },
			},
			UI.TextInput "Find" {
				LayoutOrder = 2,
				value = Compose.cell("coast"),
				label = "Search tracks",
				presentation = "search" :: "search",
				trailing = UI.Button "Filter" { label = "Filter", onActivate = function() end },
			},
		}
	end, { size = Vector2.new(600, 400), frames = 20 })
	local input = partOf(t.find(stage, "Kitted"), "Input")
	local parts: { [string]: GuiObject? } = {}
	for _, name in { "Leading", "Field", "Clear", "Trailing" } do
		parts[name] = if input then t.as(input:FindFirstChild(name), "GuiObject") else nil
	end
	if
		found(
			t,
			"the kitted field has Input, Leading, Field, Clear and Trailing",
			{ "input", "leading", "field", "clear", "trailing" },
			{
				input = input,
				leading = parts.Leading,
				field = parts.Field,
				clear = parts.Clear,
				trailing = parts.Trailing,
			}
		)
	then
		t.stable(input)
		local previous = nil
		for _, name in { "Leading", "Field", "Clear", "Trailing" } do
			local node = parts[name]
			t.check(`{name} is visible`, t.visible(assert(node)), assert(node).Visible)
			t.inside(`{name} lies inside the Input plate`, assert(node), assert(input), 1)
			if previous then
				local a, b = t.rect(assert(parts[previous])), t.rect(assert(node))
				t.check(`{previous} ends before {name} starts`, a.r <= b.x + 0.5, { a.r, b.x })
			end
			previous = name
		end
	end
	local search = partOf(t.find(stage, "Find"), "Input")
	local icon = partOf(search, "SearchIcon")
	local field = t.maybe(search and search:FindFirstChild("Field"), "TextBox")
	local trailing = t.maybe(search and search:FindFirstChild("Trailing"), "Frame")
	if
		found(
			t,
			"the search field has Input, SearchIcon, Field and Trailing",
			{ "input", "icon", "field", "trailing" },
			{
				input = search,
				icon = icon,
				field = field,
				trailing = trailing,
			}
		)
	then
		local i, f, s = t.rect(assert(icon)), t.rect(assert(field)), t.rect(assert(search))
		t.inside("SearchIcon lies inside the search Input", assert(icon), assert(search), 1)
		t.check("SearchIcon is left of the Field", i.r <= f.x + 0.5, { i.r, f.x })
		t.check("SearchIcon sits less than 40 px from the Input left edge", i.x - s.x < 40, i.x - s.x)
		t.inside("the search Trailing lies inside the Input", assert(trailing), assert(search), 1)
		t.check(
			"the search Trailing is right of the Field",
			t.rect(assert(trailing)).x >= f.r - 0.5,
			{ f.r, assert(trailing.AbsolutePosition).X }
		)
	end
end)

interactive(
	"fields-control-size",
	{},
	"afterClick: left-click once at the screen point noted as click (the middle of the compact Input plate)",
	function(t)
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			return UI.TextInput "Compact" {
				value = Compose.cell("Ada"),
				label = "Name",
				controlSize = "compact" :: "compact",
				Position = UDim2.fromOffset(40, 40),
				Size = UDim2.fromOffset(360, 0),
			}
		end, { size = Vector2.new(600, 300), frames = 20 })
		local root = t.find(stage, "Compact")
		local input = partOf(root, "Input")
		local target = partOf(root, "Input+target")
		local field = partOf(input, "Field")
		local value = { field = field }
		if
			not found(
				t,
				"the compact field has Input, Input+target and Field",
				{ "input", "target", "field" },
				{ input = input, target = target, field = field }
			)
		then
			return value
		end
		t.stable(input)
		t.check(
			"the compact Input plate is shorter than 44 px",
			assert(input).AbsoluteSize.Y < 44,
			assert(input).AbsoluteSize.Y
		)
		t.check(
			"Input+target keeps a 44 px target",
			assert(target).AbsoluteSize.Y >= 43.5,
			assert(target).AbsoluteSize.Y
		)
		t.inside("the plate sits inside its target", assert(input), assert(target), 0.5)
		t.note("click", point(input))
		return value
	end,
	{
		afterClick = function(t, value)
			local field = value.field
			t.check(
				"the click on the Input focuses Field",
				field ~= nil and field:IsFocused(),
				field and field:IsFocused()
			)
			if field and field:IsFocused() then
				field:ReleaseFocus()
			end
		end,
	}
)

return {
	cases = cases,
	layerOf = layerOf,
	numberOf = numberOf,
	openLater = openLater,
	openNow = openNow,
	opening = opening,
	point = point,
	pointerScreen = pointerScreen,
	sameRect = sameRect,
	styled = styled,
	themeNamed = themeNamed,
	watchSelection = watchSelection,
}
