--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local visibleNamed = Kit.visibleNamed
local sameColor = Kit.sameColor
local partOf = Kit.partOf
local found = Kit.found
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_fields)
local Dates = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_dates)
type Palette = typeof(require("@repo/tools/typecheck/live").ThemePackage.style.themes[1])
type DateRangePreset = typeof(require("@repo/tools/typecheck/aliases").DateRangePreset)
type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type CellFactory = { cell: typeof(require("@repo/src/vendor/compose/src/core").cell) }
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local styled = Fields.styled
local pointerScreen = Fields.pointerScreen
local openLater = Fields.openLater
local singleSpec = Dates.singleSpec
local rangeSpec = Dates.rangeSpec
local datePicker = Dates.datePicker
local surfaceOf = Dates.surfaceOf
local cases: { Case } = {}

local add = Kit.add(cases)

local function weightOf(node: Instance): Enum.FontWeight
	local value = styled(node, "FontFace")
	assert(typeof(value) == "Font", `{node.Name} has no font`)
	return value.Weight
end

local function phoneChecks(t: LiveTest, where: string, picker: Instance?, screen: LayerCollector?, portrait: boolean)
	local root, layer = assert(picker), assert(screen)
	local surface = surfaceOf(t, layer)
	local apply = if surface then visibleNamed(t, surface, "Apply") else nil
	local days = if surface then partOf(visibleNamed(t, surface, "Pane1"), "Days") else nil
	if
		not found(
			t,
			`{where}: the CalendarSurface, Days and Apply were found`,
			{ "surface", "apply", "days" },
			{ surface = surface, apply = apply, days = days }
		)
	then
		return
	end
	local l, s = t.rect(layer), t.rect(assert(surface))
	t.note(`{where} route`, root:GetAttribute("route"))
	t.inside(`{where}: the calendar stays inside the screen`, assert(surface), layer, 1)
	if portrait then
		t.check(
			`{where}: the calendar opens as a sheet`,
			root:GetAttribute("route") == "sheet",
			root:GetAttribute("route")
		)
		t.near(`{where}: the sheet spans the screen width minus 24 px`, s.w, l.w - 24, 1)
		local bad = {}
		for i = 1, 42 do
			local cell = t.maybe(assert(days):FindFirstChild(`D{i}`), "TextButton")
			if cell and cell.Selectable then
				local seen = t.clipped(cell)
				local c = t.rect(cell)
				if
					c.w < 43.5
					or c.h < 43.5
					or seen == nil
					or math.abs(seen.w - c.w) > 0.5
					or math.abs(seen.h - c.h) > 0.5
					or c.x < l.x - 0.5
					or c.r > l.r + 0.5
					or c.y < l.y - 0.5
					or c.b > l.b + 0.5
				then
					table.insert(bad, { cell.Name, c.w, c.h, seen ~= nil })
				end
			end
		end
		t.check(`{where}: every day cell is at least 44x44 and fully on screen`, #bad == 0, bad)
		local seen = t.clipped(assert(apply))
		t.check(
			`{where}: Apply is fully on screen without scrolling`,
			seen ~= nil and math.abs(seen.h - assert(apply).AbsoluteSize.Y) <= 0.5,
			seen
		)
		t.inside(`{where}: Apply inside the screen`, assert(apply), layer, 1)
	else
		local scroll = t.as(partOf(surface, "CalendarScroll"), "ScrollingFrame")
		if not found(t, `{where}: the CalendarScroll was found`, { "scroll" }, { scroll = scroll }) then
			return
		end
		t.check(
			`{where}: the calendar scroll is native`,
			assert(scroll):IsA("ScrollingFrame"),
			assert(scroll).ClassName
		)
		if not assert(scroll):IsA("ScrollingFrame") then
			return
		end
		local small = {}
		for i = 1, 42 do
			local cell = t.maybe(assert(days):FindFirstChild(`D{i}`), "TextButton")
			if cell and cell.Selectable then
				local c = t.rect(cell)
				if c.w < 43.5 or c.h < 43.5 or c.x < l.x - 0.5 or c.r > l.r + 0.5 then
					table.insert(small, { cell.Name, c.w, c.h, c.x, c.r })
				end
			end
		end
		t.check(`{where}: every day cell is at least 44x44 and inside the screen width`, #small == 0, small)
		t.check(`{where}: the calendar is capped to the screen height`, s.h <= l.h - 16 + 1, { s.h, l.h })
		scroll.CanvasPosition = Vector2.new(0, scroll.AbsoluteCanvasSize.Y)
		t.settle(4)
		local seen = t.clipped(assert(apply))
		t.check(
			`{where}: Apply is reachable by scrolling the CalendarScroll`,
			seen ~= nil and math.abs(seen.h - assert(apply).AbsoluteSize.Y) <= 0.5,
			{ seen = seen, canvas = scroll.CanvasPosition }
		)
		t.inside(`{where}: Apply inside the screen after scrolling`, assert(apply), layer, 1)
	end
end

add("dtp-phone-fit", {}, function(t)
	local preset: { DateRangePreset } = {
		{
			id = "week",
			label = "This week",
			range = function(day: CivilDate)
				return { start = day, finish = t.Facet.civilDate.addDays(day, 6) }
			end,
		},
	}
	for _, turn in
		{
			{ name = "portrait", orientation = Enum.ScreenOrientation.Portrait },
			{ name = "landscape", orientation = Enum.ScreenOrientation.LandscapeRight },
		}
	do
		t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, orientation = turn.orientation })
		t.note(`{turn.name} viewport`, workspace.CurrentCamera.ViewportSize)
		t.note(`{turn.name} preferred input`, tostring(game:GetService("UserInputService").PreferredInput))
		local _, root, layer = datePicker(t, function(Compose: CellFactory)
			return singleSpec(Compose, { draft = true, isPresented = openLater(Compose) })
		end, { position = UDim2.fromOffset(16, 16), size = UDim2.new(1, -32, 0, 0) })
		phoneChecks(t, `{turn.name} single`, root, layer, turn.name == "portrait")
		t.cleanup()
		t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, orientation = turn.orientation })
		local _, rangeRoot, rangeLayer = datePicker(t, function(Compose: CellFactory)
			return rangeSpec(Compose, { draft = true, presets = preset, isPresented = openLater(Compose) })
		end, { position = UDim2.fromOffset(16, 16), size = UDim2.new(1, -32, 0, 0) })
		phoneChecks(t, `{turn.name} range`, rangeRoot, rangeLayer, turn.name == "portrait")
		t.cleanup()
	end
	t.note("opened by", "isPresented = true rather than a tap on the Show button")
end)

add("dtp-panel-hugs", {}, function(t)
	pointerScreen(t, 1280, 720)
	local _, root, layer = datePicker(t, function(Compose: CellFactory)
		return singleSpec(Compose, { isPresented = openLater(Compose) })
	end)
	local surface = surfaceOf(t, layer)
	local calendar = if surface then partOf(surface, "Calendar") else nil
	local header = partOf(calendar, "Header")
	local panes = partOf(calendar, "Panes")
	if
		not found(
			t,
			"the Calendar, Header and Panes were found",
			{ "calendar", "header", "panes" },
			{ calendar = calendar, header = header, panes = panes }
		)
	then
		return
	end
	t.note("route", t.as(root, "Frame"):GetAttribute("route"))
	t.note("preferred input", tostring(game:GetService("UserInputService").PreferredInput))
	local c = t.rect(assert(calendar))
	t.near("the header is one 44 px line", assert(header).AbsoluteSize.Y, 44, 0.5)
	local rule = partOf(calendar, "HeaderRule")
	local weekdays = partOf(partOf(panes, "Pane1"), "Weekdays")
	local column = assert(calendar):FindFirstChildWhichIsA("UIListLayout")
	if rule and weekdays and column then
		t.near(
			"no caption sits between the rule and the weekdays",
			weekdays.AbsolutePosition.Y - (rule.AbsolutePosition.Y + rule.AbsoluteSize.Y),
			column.Padding.Offset,
			1
		)
	else
		t.check("the HeaderRule and the weekdays were found", false)
	end
	t.near("the side inset is 16 px", assert(panes).AbsolutePosition.X - c.x, 16, 1)
	local lowest, shown = -math.huge, {}
	for _, child in assert(calendar):GetChildren() do
		if child:IsA("GuiObject") and child.Visible and child.AbsoluteSize.Y > 0.5 then
			table.insert(shown, child.Name)
			lowest = math.max(lowest, child.AbsolutePosition.Y + child.AbsoluteSize.Y)
		end
	end
	t.note("visible calendar parts", shown)
	t.near("the bottom inset equals the side inset", c.b - lowest, 16, 1)
	t.check("no time section is built", partOf(calendar, "Time") == nil)
	t.check("no presets row is built", partOf(calendar, "Presets") == nil)
	local actions = t.maybe(assert(calendar):FindFirstChild("Actions"), "Frame")
	t.check(
		"no footer shows for a single date without draft",
		actions == nil or not actions.Visible,
		actions and actions.Visible
	)
end)

local function paletteNamed(package: LiveTheme, name: string): Palette?
	for _, entry in package.style.themes do
		if entry.name == name then
			return entry
		end
	end
	return nil
end

add("dtp-paint", {}, function(t)
	local package = t.themes[1].package
	for _, name in { "Dark", "Light" } do
		local palette = paletteNamed(package, name)
		if not palette then
			t.check(`{name} palette exists in the Standard theme`, false)
			continue
		end
		local colors, extra = palette.colors, palette.extra
		local function tone(key: string): Color3
			local authored: unknown = colors[key] or (extra and (extra :: { read [string]: unknown })[key])
			local rgb = authored :: { read r: number, read g: number, read b: number }
			return Color3.new(rgb.r, rgb.g, rgb.b)
		end
		local today: CivilDate = { year = 2026, month = 12, day = 9 }
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Column" {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(40, 40),
				Size = UDim2.fromOffset(760, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Host.UIListLayout {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, 24),
					SortOrder = Enum.SortOrder.LayoutOrder,
				},
				Host.Frame "SpanBox" {
					LayoutOrder = 1,
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(360, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					UI.DateTimePicker(
						rangeSpec(Compose, {
							style = "inline" :: "inline",
							today = today,
							min = { year = 2026, month = 12, day = 2 },
							range = {
								start = { year = 2026, month = 12, day = 5 },
								finish = { year = 2026, month = 12, day = 20 },
							},
						}),
						"Span"
					),
				},
				Host.Frame "SingleBox" {
					LayoutOrder = 2,
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(360, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					UI.DateTimePicker(
						singleSpec(Compose, {
							style = "inline" :: "inline",
							today = today,
							value = { year = 2026, month = 12, day = 12 },
						}),
						"Single"
					),
				},
			}
		end, { palette = name, frames = 20 })
		local spanDays = partOf(partOf(t.find(stage, "Span"), "Pane1"), "Days")
		local singleDays = partOf(partOf(t.find(stage, "Single"), "Pane1"), "Days")
		if
			not found(
				t,
				`{name}: both day grids were found`,
				{ "span", "single" },
				{ span = spanDays, single = singleDays }
			)
		then
			t.cleanup()
			continue
		end
		local function cell(days: Instance?, day: number, month: number?): GuiObject?
			for index, date in t.Facet.civilDate.monthGrid(2026, 12, 1) do
				if date.month == (month or 12) and date.day == day then
					return t.maybe(assert(days):FindFirstChild(`D{index}`), "TextButton")
				end
			end
			return nil
		end
		local function layer(days: Instance?, day: number, part: string, month: number?): GuiObject?
			local node = cell(days, day, month)
			return if node then partOf(node, part) else nil
		end
		for _, day in { 5, 20 } do
			local disc, number = layer(spanDays, day, "Disc"), layer(spanDays, day, "Day")
			t.check(
				`{name} Dec {day}: the range end shows its disc`,
				disc ~= nil and disc.Visible,
				disc and disc.Visible
			)
			if disc and number then
				t.check(
					`{name} Dec {day}: the end disc is content coloured`,
					sameColor(styled(disc, "BackgroundColor3"), tone("content")),
					styled(disc, "BackgroundColor3")
				)
				t.check(
					`{name} Dec {day}: the end numeral is surface coloured`,
					sameColor(styled(number, "TextColor3"), tone("surface")),
					styled(number, "TextColor3")
				)
			end
		end
		local band = layer(spanDays, 9, "Band")
		if band then
			t.check(`{name} Dec 9: the band shows inside the range`, band.Visible, band.Visible)
			local leading, trailing =
				t.maybe(band:FindFirstChild("Leading"), "Frame"), t.maybe(band:FindFirstChild("Trailing"), "Frame")
			t.check(
				`{name} Dec 9: both band halves show mid-week`,
				leading and trailing and leading.Visible and trailing.Visible,
				{
					leading and leading.Visible,
					trailing and trailing.Visible,
				}
			)
			if leading then
				t.check(
					`{name} Dec 9: the band is controlSelected`,
					sameColor(styled(leading, "BackgroundColor3"), tone("controlSelected")),
					styled(leading, "BackgroundColor3")
				)
			end
		else
			t.check(`{name} Dec 9 band found`, false)
		end
		for _, edge in
			{
				{ day = 6, half = "Leading" },
				{ day = 12, half = "Trailing" },
				{ day = 13, half = "Leading" },
				{ day = 19, half = "Trailing" },
			}
		do
			local cap = layer(spanDays, edge.day, "Cap")
			local b = layer(spanDays, edge.day, "Band")
			local half = t.maybe(b and b:FindFirstChild(edge.half), "Frame")
			t.check(
				`{name} Dec {edge.day}: the band rounds at the week edge`,
				cap ~= nil and cap.Visible and half ~= nil and not half.Visible,
				{
					cap = cap and cap.Visible,
					half = half and half.Visible,
				}
			)
		end
		local inMonth, outside = layer(spanDays, 9, "Day"), layer(spanDays, 29, "Day", 11)
		if inMonth and outside then
			local strong, dim = weightOf(inMonth), weightOf(outside)
			t.check(
				`{name}: days of the shown month are SemiBold`,
				strong == Enum.FontWeight.SemiBold,
				tostring(strong)
			)
			t.check(`{name}: a neighbour's days are Regular`, dim == Enum.FontWeight.Regular, tostring(dim))
			t.check(
				`{name}: a neighbour's days are dim`,
				sameColor(styled(outside, "TextColor3"), tone("contentSecondary")),
				styled(outside, "TextColor3")
			)
		else
			t.check(`{name}: Dec 9 and Nov 29 numerals found`, false)
		end
		local strike = layer(spanDays, 1, "Strike")
		t.check(
			`{name} Dec 1: an unavailable day shows the strike line`,
			strike ~= nil and strike.Visible,
			strike and strike.Visible
		)
		local ring = layer(spanDays, 9, "Today")
		t.check(`{name} Dec 9: today shows its ring`, ring ~= nil and ring.Visible, ring and ring.Visible)
		if ring then
			local stroke = ring:FindFirstChildWhichIsA("UIStroke")
			t.note(
				`{name} today ring stroke colour`,
				if stroke then tostring(styled(stroke, "Color")) else "no UIStroke child"
			)
		end
		local disc, number = layer(singleDays, 12, "Disc"), layer(singleDays, 12, "Day")
		t.check(
			`{name} single Dec 12: the chosen day shows its disc`,
			disc ~= nil and disc.Visible,
			disc and disc.Visible
		)
		if disc and number then
			t.check(
				`{name} single: the chosen disc is accent`,
				sameColor(styled(disc, "BackgroundColor3"), tone("accent")),
				styled(disc, "BackgroundColor3")
			)
			t.check(
				`{name} single: the chosen numeral is onAccent`,
				sameColor(styled(number, "TextColor3"), tone("onAccent")),
				styled(number, "TextColor3")
			)
		end
		t.cleanup()
	end
end)

return { cases = cases }
