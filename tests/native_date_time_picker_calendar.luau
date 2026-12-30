--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
	local Compose = require("../src/vendor/compose/src/core")
	local StandardIcons = require("../examples/standard_icons")
	local Facet = require("../src")
	local expect = require("./native_date_time_picker_fixtures").expect
	local D = require("./native_date_time_picker_fixtures").D
	local iso = require("./native_date_time_picker_fixtures").iso
	local find = require("./native_date_time_picker_fixtures").find
	local must = require("./native_date_time_picker_fixtures").must
	local shown = require("./native_date_time_picker_fixtures").shown
	local caller = require("./native_date_time_picker_fixtures").caller
	local world = require("./native_date_time_picker_fixtures").world
	type World = typeof(world(error("type only")))
	local mount = require("./native_date_time_picker_fixtures").mount
	local disc = require("./native_date_time_picker_fixtures").disc
	local typeInto = require("./native_date_time_picker_fixtures").typeInto
	local case = Cases.harness(verifyHarness, "native_date_time_picker::DateTimePicker: a single date::")

	case("the calendar opens anchored on the chosen day's month; a pick commits once and closes", function()
		local cell, _, change = caller(D(2026, 2, 14))
		local commits = {}
		local w = mount({
			value = cell,
			onChange = change,
			onCommit = function(v: CivilDate?)
				table.insert(commits, iso(v))
			end,
		}, { input = "pad" })
		w.select(w.opener())
		w.open()
		expect((w.attr("presented"))):toBe(true)
		expect((w.attr("route"))):toBe("popover")
		expect((w.month())):toBe("2026-02")
		expect((disc(w.cellOf(D(2026, 2, 14))))):toBe(true)
		expect((w.selected())):toBe(w.cellOf(D(2026, 2, 14)))
		Nodes.fire(w.cellOf(D(2026, 2, 20)).Activated)
		expect((iso(cell:peek()))):toBe("2026-02-20")
		expect((table.concat(commits, ","))):toBe("2026-02-20")
		expect((w.attr("presented"))):toBe(false)
		expect((find(w.screen, "CalendarModal"))):toBeNil()
		w.stop()
	end)

	case("the year and month menus open on the shown ones and honour min/max", function()
		local cell, _, change = caller(D(2026, 9, 5))
		local w = mount({
			value = cell,
			onChange = change,
			style = "inline",
			min = D(2020, 3, 10),
			max = D(2030, 6, 1),
		}, { input = "pad" })
		Nodes.fire(Nodes.as(must(w.picker(), "Year"), "TextButton").Activated)
		local rows = Nodes.as(must(w.screen, "MenuRows"), "Frame")
		expect((w.selected())):toBe(must(rows, "2026"))
		expect((Nodes.as(must(rows, "2026"), "TextButton"):GetAttribute("selected"))):toBe(true)
		local listed = `{find(rows, "2019") ~= nil} {find(rows, "2020") ~= nil} `
			.. `{find(rows, "2030") ~= nil} {find(rows, "2031") ~= nil}`
		expect(listed):toBe("false true true false")
		Nodes.fire(Nodes.as(must(rows, "2030"), "TextButton").Activated)
		expect((w.month())):toBe("2030-06")
		expect((find(w.screen, "MenuRows"))):toBeNil()
		Nodes.fire(Nodes.as(must(w.picker(), "Month"), "TextButton").Activated)
		rows = must(w.screen, "MenuRows")
		expect((w.selected())):toBe(must(rows, "6"))
		expect(
			`{Nodes.as(must(rows, "6"), "TextButton").Interactable} {Nodes.as(must(rows, "7"), "TextButton").Interactable}`
		):toBe("true false")
		w.stop()
	end)

	case("the year menu is a short bounded window on the shown year, never thousands of blurred rows", function()
		local cell, _, change = caller(D(2026, 9, 5))
		local w = mount({ value = cell, onChange = change, style = "inline", min = D(1, 1, 1) }, { input = "pad" })
		Nodes.fire(Nodes.as(must(w.picker(), "Year"), "TextButton").Activated)
		local rows = Nodes.as(must(w.screen, "MenuRows"), "Frame")
		local years = {}
		for _, row in rows:GetChildren() do
			if tonumber(row.Name) then
				table.insert(years, tonumber(row.Name))
			end
		end
		table.sort(years)
		expect(`{#years} {years[1]} {years[#years]}`):toBe("101 1976 2076")
		local V2 = w.engine.types.Vector2
		w.engine.environment.poke(rows, "AbsoluteSize", V2.new(200, 101 * 44))
		w.engine.environment.poke(must(w.screen, "Modal"), "AbsoluteSize", V2.new(900, 900))
		expect(Nodes.as(must(w.screen, "MenuPanel"), "Frame").Size.Y.Offset <= 5 * 44):toBe(true)
		expect((w.selected())):toBe(must(rows, "2026"))
		Nodes.fire(Nodes.as(must(rows, "1976"), "TextButton").Activated)
		Nodes.fire(Nodes.as(must(w.picker(), "Year"), "TextButton").Activated)
		rows = must(w.screen, "MenuRows")
		expect(`{find(rows, "1926") ~= nil} {find(rows, "1925") ~= nil} {find(rows, "2026") ~= nil}`):toBe(
			"true false true"
		)
		w.stop()
	end)

	case("a skinned panel's calendar surface adds the art carve around the calendar", function()
		local themeKit = require("../src/ui/themes")(Compose)
		local package = assert((require("../examples/themes/pixel_quest").build(themeKit)))
		local cell, _, change = caller(D(2026, 9, 5))
		local w = mount({ value = cell, onChange = change }, { theme = package })
		local plate = Nodes.as(must(w.picker(), "Field"), "Frame")
		w.engine.environment.poke(plate, "AbsolutePosition", w.V2.new(100, 700))
		w.engine.environment.poke(plate, "AbsoluteSize", w.V2.new(400, 44))
		w.open()
		local panel = w.panel()
		local surface = Nodes.as(must(w.screen, "CalendarSurface"), "Frame")
		w.engine.environment.poke(panel, "AbsoluteSize", w.V2.new(340, 413))
		expect(surface.Size):toBe(w.engine.types.UDim2.fromOffset(7 * 44 + 32 + 48, 413 + 48))
		local carved =
			assert(Nodes.as(must(surface, "CalendarScroll"), "ScrollingFrame"):FindFirstChildWhichIsA("UIPadding"))
		expect(
			`{carved.PaddingLeft.Offset} {carved.PaddingRight.Offset} {carved.PaddingTop.Offset} {carved.PaddingBottom.Offset}`
		):toBe("24 24 24 24")
		w.engine.environment.poke(surface, "AbsoluteSize", w.V2.new(388, 461))
		expect(surface.Position):toBe(w.engine.types.UDim2.fromOffset(100, 700 - 461 - 4))
		w.stop()
	end)

	case("a themed panel without art pads the calendar surface by its carve alone", function()
		local cell, _, change = caller(D(2026, 9, 5))
		local w = mount(
			{ value = cell, onChange = change },
			{ theme = StandardIcons.apply(Facet.themes.neutralPackage()) }
		)
		local plate = Nodes.as(must(w.picker(), "Field"), "Frame")
		w.engine.environment.poke(plate, "AbsolutePosition", w.V2.new(100, 100))
		w.engine.environment.poke(plate, "AbsoluteSize", w.V2.new(400, 44))
		w.open()
		local panel = w.panel()
		local surface = Nodes.as(must(w.screen, "CalendarSurface"), "Frame")
		w.engine.environment.poke(panel, "AbsoluteSize", w.V2.new(340, 413))
		expect(surface.Size):toBe(w.engine.types.UDim2.fromOffset(7 * 44 + 32, 413))
		local padding =
			assert(Nodes.as(must(surface, "CalendarScroll"), "ScrollingFrame"):FindFirstChildWhichIsA("UIPadding"))
		expect(
			`{padding.PaddingLeft.Offset} {padding.PaddingRight.Offset} {padding.PaddingTop.Offset} {padding.PaddingBottom.Offset}`
		):toBe("0 0 0 0")
		w.stop()
	end)

	case("a refused pick paints nothing; a disabled or out-of-bounds day is focusable, inert and struck", function()
		local cell, seen, change = caller(D(2026, 9, 10), false)
		local w = mount({
			value = cell,
			onChange = change,
			min = D(2026, 9, 5),
			isDateDisabled = function(d: CivilDate)
				return d.day == 15
			end,
		})
		w.open()
		Nodes.fire(w.cellOf(D(2026, 9, 12)).Activated)
		expect(#seen):toBe(1)
		expect((disc(w.cellOf(D(2026, 9, 12))))):toBe(false)
		expect((disc(w.cellOf(D(2026, 9, 10))))):toBe(true)
		for _, day in { D(2026, 9, 15), D(2026, 9, 1) } do
			local node = w.cellOf(day)
			expect(node.Selectable):toBe(true)
			w.select(node)
			expect((w.selected())):toBe(node)
			expect((shown(Nodes.as(must(node, "Strike"), "Frame")))):toBe(true)
			expect(string.find(tostring(node:GetAttribute("label")), "unavailable", 1, true) ~= nil):toBe(true)
			Nodes.fire(node.Activated)
		end
		expect(#seen):toBe(1)
		expect((shown(Nodes.as(must(w.cellOf(D(2026, 9, 12)), "Strike"), "Frame")))):toBe(false)
		w.stop()
	end)

	case("typed entry commits a date; a refused text stays with its error and commits nothing", function()
		local cell, seen, change = caller(nil)
		local commits = {}
		local reasons = {}
		local w = mount({
			onDismiss = function(reason: string)
				table.insert(reasons, reason)
			end,
			value = cell,
			onChange = change,
			label = "Race day",
			max = D(2026, 12, 31),
			onCommit = function(v: CivilDate?)
				table.insert(commits, iso(v))
			end,
		})
		local plate = Nodes.as(must(w.picker(), "Field"), "Frame")
		local entry = Nodes.as(must(plate, "Entry"), "TextBox")
		expect(entry.ClassName):toBe("TextBox")
		expect((plate:HasTag("facet-field"))):toBe(true)
		expect(entry:HasTag("facet-field") or entry:HasTag("facet-text-input")):toBe(false)
		expect(w.opener().Parent):toBe(plate)
		expect(w.opener().LayoutOrder > entry.LayoutOrder):toBe(true)
		w.engine.environment.poke(plate, "AbsolutePosition", w.V2.new(0, 100))
		w.engine.environment.poke(plate, "AbsoluteSize", w.V2.new(400, 44))
		w.open()
		local panel = w.panel()
		local surface = Nodes.as(must(w.screen, "CalendarSurface"), "Frame")
		expect((Nodes.as(must(surface, "CalendarScroll"), "ScrollingFrame"):HasTag("facet-panel"))):toBe(true)
		expect((Nodes.as(must(surface, "CalendarScroll"), "ScrollingFrame"):HasTag("facet-floating"))):toBe(true)
		w.engine.environment.poke(panel, "AbsoluteSize", w.V2.new(340, 380))
		expect(surface.Size):toBe(w.engine.types.UDim2.fromOffset(7 * 44 + 32, 380))
		w.engine.environment.poke(surface, "AbsoluteSize", w.V2.new(340, 380))
		expect(surface.Position):toBe(w.engine.types.UDim2.fromOffset(8, 148))
		w.engine.environment.poke(plate, "AbsolutePosition", w.V2.new(100, 700))
		expect(surface.Position):toBe(w.engine.types.UDim2.fromOffset(100, 316))
		w.engine.environment.poke(panel, "AbsoluteSize", w.V2.new(340, 1200))
		expect(surface.Size):toBe(w.engine.types.UDim2.fromOffset(7 * 44 + 32, 900 - 16))
		expect(Nodes.as(must(surface, "CalendarScroll"), "ScrollingFrame").AutomaticCanvasSize):toBe(
			w.E.AutomaticSize.Y
		)
		w.engine.environment.poke(surface, "AbsoluteSize", w.V2.new(340, 884))
		expect(surface.Position):toBe(w.engine.types.UDim2.fromOffset(100, 8))
		w.engine.environment.poke(surface, "AbsoluteSize", w.V2.new(340, 380))
		w.engine.environment.poke(surface, "AbsolutePosition", w.V2.new(100, 316))
		Nodes.fire(
			Nodes.as(must(w.screen, "DismissTarget"), "TextButton").Activated,
			{ Position = w.V3.new(480, 722, 0) }
		)
		expect((w.attr("presented"))):toBe(false)
		expect((table.concat(reasons, ","))):toBe("outside")
		typeInto(w, entry, "02/30/2026")
		expect(#seen):toBe(0)
		expect(w.attr("typedError") ~= ""):toBe(true)
		expect((plate:HasTag("facet-invalid"))):toBe(true)
		expect(Nodes.as(must(w.picker(), "Validation"), "TextLabel").Text):toBe(w.attr("typedError"))
		expect(entry.Text):toBe("02/30/2026")
		typeInto(w, entry, "01/05/2027")
		expect(#seen):toBe(0)
		typeInto(w, entry, "7/4/2026")
		expect((plate:HasTag("facet-invalid"))):toBe(false)
		expect((iso(cell:peek()))):toBe("2026-07-04")
		expect((table.concat(commits, ","))):toBe("2026-07-04")
		expect((w.attr("typedError"))):toBe("")
		expect(entry.Text):toBe("07/04/2026")
		typeInto(w, entry, "12/31/26")
		expect((iso(cell:peek()))):toBe("2026-07-04")
		expect(w.attr("typedError") ~= ""):toBe(true)
		w.stop()
	end)

	case(
		"keyboard and pad: the arrows walk the grid with its contribution attached, a row's end continues, L1/R1 page",
		function()
			local cell, _, change = caller(D(2026, 9, 16))
			local w = mount({ value = cell, onChange = change }, { input = "pad" })
			w.select(w.opener())
			w.open()
			expect((w.selected())):toBe(w.cellOf(D(2026, 9, 16)))
			w.press("CalendarRight")
			expect((w.selected())):toBe(w.cellOf(D(2026, 9, 17)))
			w.press("CalendarDown")
			expect((w.selected())):toBe(w.cellOf(D(2026, 9, 24)))
			w.select(w.cellOf(D(2026, 9, 19)))
			w.press("CalendarRight")
			expect((w.selected())):toBe(w.cellOf(D(2026, 9, 20)))
			local held = w.selected()
			w.press("CalendarNextMonth")
			expect((w.month())):toBe("2026-10")
			expect((w.selected())):toBe(held)
			w.press("CalendarPreviousMonth")
			w.press("CalendarPreviousMonth")
			expect((w.month())):toBe("2026-08")
			Nodes.fire(Nodes.as(w.selected(), "TextButton").Activated)
			expect(assert(cell:peek()).month):toBe(8)
			expect((w.attr("presented"))):toBe(false)
			expect((w.selected())):toBe(w.opener())
			w.stop()
		end
	)

	case(
		"the grid is one selection group; the arrows walk days across months; grey days are no stop; paging stops at the bounds",
		function()
			local cell, _, change = caller(D(2026, 9, 16))
			local w = mount({ value = cell, onChange = change, draft = true, max = D(2026, 10, 31) }, { input = "pad" })
			w.engine.environment.poke(w.input, "PreferredInput", w.E.PreferredInput.KeyboardAndMouse)
			w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
				return w.E.UserInputType.Keyboard
			end)
			w.select(w.opener())
			w.open()
			expect((w.selected())):toBe(w.cellOf(D(2026, 9, 16)))
			expect((find(w.panel(), "PageHint"))):toBeNil()
			w.select(w.cellOf(D(2026, 9, 1)))
			w.press("CalendarLeft")
			expect((w.month())):toBe("2026-08")
			expect((w.selected())):toBe(w.cellOf(D(2026, 8, 31)))
			w.press("CalendarRight")
			expect((w.month())):toBe("2026-09")
			expect((w.selected())):toBe(w.cellOf(D(2026, 9, 1)))
			w.select(w.cellOf(D(2026, 9, 16)))
			w.press("CalendarUp")
			w.press("CalendarUp")
			expect((w.selected())):toBe(w.cellOf(D(2026, 9, 2)))
			expect((w.enabled("CalendarUp"))):toBe(false)
			local month = Nodes.as(must(w.panel(), "Month"), "TextButton")
			expect(Nodes.as(w.selected(), "TextButton").NextSelectionUp):toBe(month)
			expect(w.cellOf(D(2026, 9, 9)).NextSelectionUp):toBeNil()
			expect((w.month())):toBe("2026-09")
			local grey = w.cellAt(1)
			expect((Nodes.as(must(grey, "Day"), "TextLabel"):HasTag("facet-calendar-dim"))):toBe(true)
			expect(grey.Selectable):toBe(false)
			expect(grey.Interactable):toBe(true)
			expect(Nodes.as(must(w.screen, "CalendarSurface"), "Frame").SelectionGroup):toBe(true)
			Nodes.fire(Nodes.as(must(w.panel(), "Next"), "TextButton").Activated)
			expect((w.month())):toBe("2026-10")
			expect(Nodes.as(must(w.panel(), "Next"), "TextButton").Interactable):toBe(false)
			w.select(w.cellOf(D(2026, 10, 28)))
			expect((w.enabled("CalendarNextMonth"))):toBe(false)
			w.press("CalendarNextMonth")
			expect((w.month())):toBe("2026-10")
			expect((w.enabled("CalendarDown"))):toBe(false)
			expect(Nodes.as(w.selected(), "TextButton").NextSelectionDown):toBe(must(w.panel(), "ResetAll"))
			expect((w.month())):toBe("2026-10")
			w.stop()
		end
	)

	case(
		"a draft on a TV: Down from any day leaves the months below; Up from the first row reaches the header",
		function()
			local function walkDown(w: World)
				for _ = 1, 12 do
					local here = Nodes.as(w.selected(), "GuiObject")
					if w.enabled("CalendarDown") then
						w.press("CalendarDown")
					elseif here.NextSelectionDown then
						w.select(here.NextSelectionDown)
					end
					if w.selected() == here then
						break
					end
				end
			end
			for _, withTime in { true, false } do
				for _, start in { D(2026, 9, 1), D(2026, 9, 16), D(2026, 9, 24), D(2026, 9, 30) } do
					local initial: CivilDate = if withTime
						then { year = 2026, month = 9, day = 16, hour = 9, minute = 30 }
						else D(2026, 9, 16)
					local cell, _, change = caller(initial)
					local commits = 0
					local w = mount({
						value = cell,
						onChange = change,
						draft = true,
						time = withTime,
						onCommit = function()
							commits += 1
						end,
					}, { input = "pad", tenFoot = true })
					w.select(w.opener())
					w.open()
					expect((w.attr("route"))):toBe("sheet")
					expect((shown(Nodes.as(must(w.panel(), "PageHint"), "Frame")))):toBe(true)
					w.select(w.cellOf(start))
					walkDown(w)
					local landed = w.selected()
					if withTime then
						expect(landed):toBe(must(Nodes.as(must(w.panel(), "Hour"), "Frame"), "Field"))
					else
						expect(landed):toBe(must(w.panel(), "ResetAll"))
					end
					expect((w.month())):toBe("2026-09")
					Nodes.fire(Nodes.as(must(w.panel(), "Apply"), "TextButton").Activated)
					expect(commits):toBe(1)
					w.stop()
				end
			end
			local cell, _, change = caller(D(2026, 9, 16))
			local w = mount({ value = cell, onChange = change, draft = true }, { input = "pad", tenFoot = true })
			w.select(w.opener())
			w.open()
			w.select(w.cellOf(D(2026, 9, 3)))
			expect((w.enabled("CalendarUp"))):toBe(false)
			expect(Nodes.as(w.selected(), "TextButton").NextSelectionUp):toBe(must(w.panel(), "Month"))
			expect((w.month())):toBe("2026-09")
			w.stop()
		end
	)

	case("a pad sets a date and time: each pick commits, B keeps it and returns focus; a draft's B restores", function()
		for _, draft in { false, true } do
			local cell, _, change = caller({ year = 2026, month = 9, day = 16, hour = 9, minute = 30 })
			local commits = {}
			local w = mount({
				value = cell,
				onChange = change,
				time = true,
				draft = draft,
				onCommit = function(v: CivilDate?)
					table.insert(commits, iso(v))
				end,
			}, { input = "pad" })
			local button = w.opener()
			w.select(button)
			w.open()
			w.select(w.cellOf(D(2026, 9, 18)))
			Nodes.fire(Nodes.as(w.selected(), "TextButton").Activated)
			expect((iso(cell:peek()))):toBe("2026-09-18 09:30")
			expect((w.attr("presented"))):toBe(true)
			w.press("ModalBack")
			expect((w.attr("presented"))):toBe(false)
			expect((w.selected())):toBe(button)
			if draft then
				expect((iso(cell:peek()))):toBe("2026-09-16 09:30")
				expect(#commits):toBe(0)
			else
				expect((iso(cell:peek()))):toBe("2026-09-18 09:30")
				expect((table.concat(commits, ","))):toBe("2026-09-18 09:30")
			end
			w.stop()
		end
	end)

	case("time: hour and minute fields step on the minute grid, AM/PM flips, and a touch list sets both", function()
		local cell, _, change = caller({ year = 2026, month = 9, day = 16, hour = 9, minute = 30 })
		local w = mount({
			value = cell,
			onChange = change,
			time = true,
			minuteStep = 15,
			style = "inline",
		})
		Nodes.fire(Nodes.as(must(Nodes.as(must(w.picker(), "Half"), "ScrollingFrame"), "PM"), "TextButton").Activated)
		expect((iso(cell:peek()))):toBe("2026-09-16 21:30")
		local minute = Nodes.as(must(w.picker(), "Minute"), "Frame")
		Nodes.fire(Nodes.as(must(minute, "Increment"), "TextButton").Activated)
		expect((iso(cell:peek()))):toBe("2026-09-16 21:45")
		expect(Nodes.as(must(minute, "Increment"), "TextButton").Interactable):toBe(false)
		Nodes.fire(Nodes.as(must(minute, "Increment"), "TextButton").Activated)
		expect((iso(cell:peek()))):toBe("2026-09-16 21:45")
		expect(Nodes.as(must(Nodes.as(must(w.picker(), "Hour"), "Frame"), "Field"), "TextBox").Text):toBe("09")
		expect((find(w.picker(), "Times"))):toBeNil()
		w.stop()
		local touch = mount(
			{ value = cell, onChange = change, time = true, minuteStep = 30, style = "inline" },
			{ input = "touch" }
		)
		local times = Nodes.as(must(touch.picker(), "Times"), "ScrollingFrame")
		touch.engine.environment.poke(times, "AbsoluteWindowSize", touch.V2.new(300, 176))
		expect(times.CanvasPosition.Y):toBe(43 * 44)
		expect((find(times, "0:0"))):toBeNil()
		Nodes.fire(Nodes.as(must(Nodes.as(must(times, "22:0"), "Frame"), "Time"), "TextButton").Activated)
		expect((iso(cell:peek()))):toBe("2026-09-16 22:00")
		touch.stop()
	end)
end
