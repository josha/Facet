--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Verify = (require :: (ModuleScript) -> typeof(require("@verify/src/core")))(
	game.ReplicatedStorage.FacetVerify.core
)
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local partOf = Kit.partOf
local found = Kit.found
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_fields)
type CivilRangeCell = typeof(require("@repo/tools/typecheck/aliases").CivilRangeCell)
type CivilRange = typeof(require("@repo/tools/typecheck/aliases").CivilRange)
type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
type CivilDateCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<CivilDate?>>(nil))
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type CellFactory = { cell: typeof(require("@repo/src/vendor/compose/src/core").cell) }
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type DateTimePickerProps = typeof(require("@repo/tools/typecheck/aliases").DateTimePickerProps)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Walk = Fields.Walk

local point = Fields.point
local pointerScreen = Fields.pointerScreen
local layerOf = Fields.layerOf
local watchSelection = Fields.watchSelection
local opening = Fields.opening
local openLater = Fields.openLater
local openNow = Fields.openNow
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

local function gridIndex(t: LiveTest, year: number, month: number, day: number, weekStart: number?): number
	for index, date in t.Facet.civilDate.monthGrid(year, month, weekStart or 1) do
		if date.year == year and date.month == month and date.day == day then
			return index
		end
	end
	return 0
end

local function sequence(value: Walk): string
	return table.concat(value.visited, ",")
end

local SEP16: CivilDate = { year = 2026, month = 9, day = 16 }
local TODAY: CivilDate = { year = 2026, month = 9, day = 23 }

type SharedExtra = {
	read today: CivilDate?,
	read isPresented: index<DateTimePickerProps, "isPresented">,
	read onDismiss: index<DateTimePickerProps, "onDismiss">,
	read draft: index<DateTimePickerProps, "draft">,
	read style: index<DateTimePickerProps, "style">,
	read time: index<DateTimePickerProps, "time">,
	read min: index<DateTimePickerProps, "min">,
	read presets: index<DateTimePickerProps, "presets">,
	read LayoutOrder: number?,
}
type SingleExtra = SharedExtra & { read value: CivilDate? }
type RangeExtra = SharedExtra & { read range: CivilRange? }

local function sharedSpec(label: string, extra: SharedExtra): DateTimePickerProps
	return {
		label = label,
		clock = function()
			return extra.today or TODAY
		end,
		isPresented = extra.isPresented,
		onDismiss = extra.onDismiss,
		draft = extra.draft,
		style = extra.style,
		time = extra.time,
		min = extra.min,
		presets = extra.presets,
		LayoutOrder = extra.LayoutOrder,
	}
end

local function singleSpec(Compose: CellFactory, extra: SingleExtra): DateTimePickerProps
	local value: CivilDateCell = Compose.cell<<CivilDate?>>(extra.value or SEP16)
	local spec = sharedSpec("Race day", extra)
	spec.value = value
	spec.onChange = function(next: CivilDate?)
		value:set(next)
	end
	return spec
end

local function rangeSpec(Compose: CellFactory, extra: RangeExtra): DateTimePickerProps
	local range: CivilRangeCell = Compose.cell<<CivilRange>>(extra.range or {})
	local spec = sharedSpec("Season window", extra)
	spec.selection = "range"
	spec.range = range
	spec.onRangeChange = function(next: CivilRange?)
		range:set(assert(next))
	end
	return spec
end

type Holder = { read position: UDim2?, read anchor: Vector2?, read size: UDim2? }

local function datePicker(
	t: LiveTest,
	make: (CellFactory) -> DateTimePickerProps,
	holder: Holder?
): (Frame, Instance?, LayerCollector?)
	local config: Holder = holder or {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Holder" {
			BackgroundTransparency = 1,
			Position = config.position or UDim2.fromOffset(40, 40),
			AnchorPoint = config.anchor or Vector2.zero,
			Size = config.size or UDim2.fromOffset(360, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			UI.DateTimePicker((make(Compose)), "Date"),
		}
	end, { frames = 20 })
	openNow(t)
	return stage, t.find(stage, "Date"), layerOf(stage)
end

local function surfaceOf(t: LiveTest, layer: Instance?)
	local surface = visibleNamed(t, assert(layer), "CalendarSurface")
	if surface then
		t.stable(surface)
	end
	return surface
end

add("dtp-anchor-below", {}, function(t)
	for _, place in
		{
			{ name = "top", position = UDim2.fromOffset(40, 40), anchor = Vector2.zero },
			{ name = "bottom", position = UDim2.new(0, 40, 1, -40), anchor = Vector2.new(0, 1) },
		}
	do
		pointerScreen(t, 1280, 720)
		local _, root, layer = datePicker(t, function(Compose: CellFactory)
			return singleSpec(Compose, { isPresented = openLater(Compose) })
		end, { position = place.position, anchor = place.anchor })
		local plate = partOf(root, "Field")
		local surface = surfaceOf(t, layer)
		if
			found(
				t,
				`{place.name}: the Field plate and CalendarSurface were found`,
				{ "plate", "surface" },
				{ plate = plate, surface = surface }
			)
		then
			local p, s, l = t.rect(assert(plate)), t.rect(assert(surface)), t.rect(assert(layer))
			t.note(`{place.name} route`, t.as(root, "Frame"):GetAttribute("route"))
			t.check(
				`{place.name}: the calendar left edge is the plate left edge or 8 px from the screen edge`,
				math.abs(s.x - p.x) <= 1 or math.abs(s.x - (l.x + 8)) <= 1,
				{
					surface = s.x,
					plate = p.x,
				}
			)
			t.inside(`{place.name}: the calendar stays inside the screen`, assert(surface), layer, 1)
			if place.name == "top" then
				t.near("top: the calendar hangs 4 px below the plate", s.y, p.b + 4, 1)
			else
				t.check("bottom: the calendar does not fit below the plate", p.b + 4 + s.h > l.b - 8, { p.b, s.h, l.b })
				t.near("bottom: the calendar flips above the plate", s.b, p.y - 4, 1)
			end
		end
		t.cleanup()
	end
end)

interactive(
	"dtp-icon-toggle",
	{},
	"afterOpen: left-click once at the screen point noted as icon; afterClose: left-click once more at the same point noted as icon; afterReopen: left-click once more at the same point noted as icon",
	function(t)
		local reasons: { string } = {}
		local stage, root = datePicker(t, function(Compose: CellFactory)
			return singleSpec(Compose, {
				onDismiss = function(reason: unknown)
					table.insert(reasons, tostring(reason))
				end,
			})
		end)
		local value = { reasons = reasons, root = assert(root) }
		local icon = partOf(root, "Open")
		if not found(t, "the calendar icon Open was found", { "root", "icon" }, { root = root, icon = icon }) then
			return value
		end
		t.stable(icon)
		t.check(
			"the picker starts closed",
			t.as(root, "Frame"):GetAttribute("presented") == false,
			t.as(root, "Frame"):GetAttribute("presented")
		)
		t.note("icon", point(icon))
		t.note("stage", stage:GetFullName())
		return value
	end,
	{
		afterOpen = function(t: LiveTest, value: { reasons: { string }, root: Instance })
			t.settle(6)
			t.check(
				"the first click on the icon opens the calendar",
				value.root:GetAttribute("presented") == true,
				value.root:GetAttribute("presented")
			)
			local screen: LayerCollector? = value.root:FindFirstAncestorWhichIsA("LayerCollector")
			local ready = Verify.waitUntil({
				name = "calendar presentation",
				deadlineSeconds = 4,
				pollSeconds = 1 / 60,
				probe = function(): (boolean, unknown)
					local surface: Instance? = if screen then screen:FindFirstChild("CalendarSurface", true) else nil
					local at: Instance? = surface
					while at and at ~= screen do
						if at:IsA("GuiObject") and (not at.Visible or not at.Interactable) then
							return false, at.Name
						end
						if at:IsA("CanvasGroup") and at.GroupTransparency >= 1 then
							return false, at.Name
						end
						at = at.Parent
					end
					return surface ~= nil, "CalendarSurface"
				end,
			}, { now = os.clock, sleep = task.wait })
			t.check("the calendar becomes visible and interactive before the next click", ready.ok, ready)
		end,
		afterClose = function(t: LiveTest, value: { reasons: { string }, root: Instance })
			t.settle(6)
			t.check(
				"a click on the icon while open closes it",
				value.root:GetAttribute("presented") == false,
				value.root:GetAttribute("presented")
			)
			t.check("the close reports onDismiss outside", table.find(value.reasons, "outside") ~= nil, value.reasons)
		end,
		afterReopen = function(t: LiveTest, value: { reasons: { string }, root: Instance })
			t.settle(6)
			t.check(
				"the next click opens it again",
				value.root:GetAttribute("presented") == true,
				value.root:GetAttribute("presented")
			)
		end,
	}
)

add("dtp-grid-layout", {}, function(t)
	local _, root = datePicker(t, function(Compose: CellFactory)
		return rangeSpec(Compose, {
			style = "inline" :: "inline",
			range = { start = { year = 2026, month = 9, day = 10 }, finish = { year = 2026, month = 9, day = 15 } },
		})
	end, { size = UDim2.fromOffset(1000, 0) })
	if not found(t, "the inline range picker was found", { "root" }, { root = root }) then
		return
	end
	t.check(
		"a 1000 px range shows two months",
		t.as(root, "Frame"):GetAttribute("dual") == true,
		assert(root):GetAttribute("dual")
	)
	local panes = {}
	for k = 1, 2 do
		local pane = partOf(root, `Pane{k}`)
		local days = partOf(pane, "Days")
		local weekdays = partOf(pane, "Weekdays")
		if
			not found(
				t,
				`Pane{k} has Days and Weekdays`,
				{ "pane", "days", "weekdays" },
				{ pane = pane, days = days, weekdays = weekdays }
			)
		then
			continue
		end
		panes[k] = pane
		t.stable(days)
		local origin = t.rect(assert(days))
		local wrong: { string | { unknown } } = {}
		for i = 1, 42 do
			local cell = t.maybe(assert(days):FindFirstChild(`D{i}`), "TextButton")
			if not cell then
				table.insert(wrong, `D{i} missing`)
				continue
			end
			local c = t.rect(cell)
			local column, row = (i - 1) % 7, math.floor((i - 1) / 7)
			if
				math.abs(c.w - 44) > 0.5
				or math.abs(c.h - 44) > 0.5
				or math.abs(c.x - (origin.x + column * 44)) > 0.5
				or math.abs(c.y - (origin.y + row * 44)) > 0.5
			then
				table.insert(wrong, { `D{i}`, c.x - origin.x, c.y - origin.y, c.w, c.h })
			end
		end
		t.check(`Pane{k} lays 42 cells as six rows of seven 44x44 cells`, #wrong == 0, wrong)
		local misaligned: { string | { number } } = {}
		for c = 1, 7 do
			local name = t.maybe(assert(weekdays):FindFirstChild(`W{c}`), "TextLabel")
			local cell = t.maybe(assert(days):FindFirstChild(`D{c}`), "TextButton")
			if name and cell then
				local a = name.AbsolutePosition.X + name.AbsoluteSize.X / 2
				local b = cell.AbsolutePosition.X + cell.AbsoluteSize.X / 2
				if math.abs(a - b) > 1 then
					table.insert(misaligned, { c, a, b })
				end
			else
				table.insert(misaligned, `W{c} or D{c} missing`)
			end
		end
		t.check(`Pane{k} weekday names sit over their columns`, #misaligned == 0, misaligned)
	end
	if panes[1] and panes[2] then
		local a, b = t.rect(assert(panes[1])), t.rect(assert(panes[2]))
		t.check("the two panes sit side by side", math.abs(a.y - b.y) <= 1 and b.x > a.r, { a.y, b.y })
		t.near("the panes are 24 px apart", b.x - a.r, 24, 1)
	end
end)

type NavigationWalk = Walk & { open: BooleanCell, start: number, days: GuiObject? }

interactive(
	"dtp-native-navigation",
	{},
	"afterUpWalk: press the Up arrow key 3 times; afterDownWalk: press the Down arrow key 3 times; afterDraftDown: press the Down arrow key 3 times; afterInlineDown: press the Down arrow key 3 times",
	function(t: LiveTest): NavigationWalk
		local open: BooleanCell = t.Facet.Compose.cell(false)
		table.insert(opening, open)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Holder" {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(40, 40),
				Size = UDim2.fromOffset(360, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				UI.DateTimePicker(
					singleSpec(Compose, {
						value = { year = 2026, month = 9, day = 16, hour = 14, minute = 30 },
						time = true,
						draft = true,
						isPresented = open,
					}),
					"Date"
				),
			}
		end, { frames = 20 })
		openNow(t)
		local layer = layerOf(stage)
		surfaceOf(t, layer)
		local days = partOf(visibleNamed(t, assert(layer), "Pane1"), "Days")
		local value: NavigationWalk = { open = open, start = gridIndex(t, 2026, 9, 16), days = days, visited = {} }
		if not found(t, "the open calendar Days grid was found", { "days" }, { days = days }) then
			return value
		end
		GuiService.SelectedObject = t.as(assert(days):FindFirstChild(`D{value.start}`), "TextButton")
		t.settle(4)
		t.check("Sep 16 holds the selection at the start", selectedName() == `D{value.start}`, selectedName())
		watchSelection(value)
		t.note("expected up walk", { `D{value.start - 7}`, `D{value.start - 14}`, "Month" })
		t.note("input", "The report records the native input delivered by the driver.")
		return value
	end,
	{
		afterUpWalk = function(t: LiveTest, value: NavigationWalk)
			local s = value.start
			t.note("up walk", value.visited)
			t.check(
				"Up walks Sep 9, Sep 2, then leaves the first week for the Month menu, one step per press",
				sequence(value) == `D{s - 7},D{s - 14},Month`,
				value.visited
			)
			GuiService.SelectedObject = t.as(assert(value.days):FindFirstChild(`D{s}`), "TextButton")
			t.settle(2)
			watchSelection(value)
		end,
		afterDownWalk = function(t: LiveTest, value: NavigationWalk)
			local s = value.start
			local selected = GuiService.SelectedObject
			t.note("down walk", value.visited)
			t.check(
				"Down walks Sep 23, Sep 30, then leaves the last week for the Hour field",
				sequence(value) == `D{s + 7},D{s + 14},Field`
					and selected ~= nil
					and selected:FindFirstAncestor("Hour") ~= nil,
				value.visited
			)
			value.open:set(false)
			t.settle(6)
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
				local reopened = openLater(Compose)
				value.open = reopened
				return Host.Frame "Holder" {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(40, 40),
					Size = UDim2.fromOffset(360, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					UI.DateTimePicker(singleSpec(Compose, { draft = true, isPresented = reopened }), "Date"),
				}
			end, { frames = 20 })
			openNow(t)
			local layer = layerOf(stage)
			surfaceOf(t, layer)
			value.days = partOf(visibleNamed(t, assert(layer), "Pane1"), "Days")
			GuiService.SelectedObject = t.maybe(value.days and value.days:FindFirstChild(`D{s}`), "TextButton")
			t.settle(4)
			watchSelection(value)
		end,
		afterDraftDown = function(t: LiveTest, value: NavigationWalk)
			local s = value.start
			t.note("draft down walk", value.visited)
			t.check(
				"without time, Down from the last week reaches the first action ResetAll",
				sequence(value) == `D{s + 7},D{s + 14},ResetAll`,
				value.visited
			)
			value.open:set(false)
			t.settle(6)
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
				return Host.Frame "Column" {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(40, 40),
					Size = UDim2.fromOffset(360, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Host.UIListLayout { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder },
					UI.DateTimePicker(singleSpec(Compose, { style = "inline" :: "inline", LayoutOrder = 1 }), "Date"),
					UI.Button "Below" { label = "Below", LayoutOrder = 2, onActivate = function() end },
				}
			end, { frames = 20 })
			value.days = partOf(t.find(stage, "Pane1"), "Days")
			GuiService.SelectedObject = t.maybe(value.days and value.days:FindFirstChild(`D{s}`), "TextButton")
			t.settle(4)
			watchSelection(value)
		end,
		afterInlineDown = function(t: LiveTest, value: NavigationWalk)
			local s = value.start
			t.note("inline down walk", value.visited)
			t.check(
				"inline without draft, Down from the last week reaches the next control below",
				sequence(value) == `D{s + 7},D{s + 14},Below`,
				value.visited
			)
			if value.connection then
				value.connection:Disconnect()
			end
			GuiService.SelectedObject = nil
		end,
	}
)

return { cases = cases, datePicker = datePicker, rangeSpec = rangeSpec, singleSpec = singleSpec, surfaceOf = surfaceOf }
