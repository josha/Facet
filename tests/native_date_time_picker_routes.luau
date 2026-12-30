--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
	type DateRangePreset = typeof(require("@repo/tools/typecheck/aliases").DateRangePreset)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Compose = require("../src/vendor/compose/src/core")
	local StandardIcons = require("../examples/standard_icons")
	local Facet = require("../src")
	local civil = require("../src/ui/civil_date")
	local expect = require("./native_date_time_picker_fixtures").expect
	local clock = require("./native_date_time_picker_fixtures").clock
	local D = require("./native_date_time_picker_fixtures").D
	local find = require("./native_date_time_picker_fixtures").find
	local must = require("./native_date_time_picker_fixtures").must
	local shown = require("./native_date_time_picker_fixtures").shown
	local caller = require("./native_date_time_picker_fixtures").caller
	local rangeCaller = require("./native_date_time_picker_fixtures").rangeCaller
	local world = require("./native_date_time_picker_fixtures").world
	local mount = require("./native_date_time_picker_fixtures").mount

	verifyHarness:suite("DateTimePicker: layout, routes and refusals", function()
		local case =
			Cases.harness(verifyHarness, "native_date_time_picker::DateTimePicker: layout, routes and refusals::")
		case("holds the calendar presentation while keyboard entry changes preferred input", function()
			local initial = D(2026, 9, 16)
			initial.hour, initial.minute = 10, 30
			local cell, _, change = caller(initial)
			local w = mount(
				{ value = cell, onChange = change, draft = true, time = true },
				{ input = "touch", viewport = { w = 390, h = 844 } }
			)
			w.open()
			local panel = w.panel()
			expect(w.attr("route")):toBe("sheet")
			w.engine.environment.poke(w.input, "PreferredInput", w.E.PreferredInput.KeyboardAndMouse)
			expect(w.attr("route")):toBe("sheet")
			expect(w.panel()):toBe(panel)
			Nodes.fire(Nodes.as(must(panel, "Cancel"), "TextButton").Activated)
			w.open()
			expect(w.attr("route")):toBe("popover")
			w.stop()
		end)

		case(
			"a wide screen shows two consecutive months, and they stay consecutive through paging and bounds",
			function()
				local single, _, changeSingle = caller(D(2026, 12, 5))
				local one = mount({ value = single, onChange = changeSingle, style = "inline" })
				one.engine.environment.poke(one.picker(), "AbsoluteSize", one.V2.new(1000, 700))
				expect((one.attr("dual"))):toBe(false)
				one.stop()
				local cell, _, change = rangeCaller({ start = D(2026, 12, 5) })
				local bound = Compose.cell<<CivilDate?>>(nil)
				local w = mount({
					selection = "range",
					range = cell,
					onRangeChange = change,
					style = "inline",
					min = function(use: Facet.Use): CivilDate?
						return use(bound)
					end,
				}, { input = "pad" })
				w.engine.environment.poke(w.picker(), "AbsoluteSize", w.V2.new(1000, 700))
				expect((w.attr("dual"))):toBe(true)
				local function titles(): string
					local panel = w.panel()
					return `{Nodes.as(must(Nodes.as(must(panel, "Pane1"), "Frame"), "Title"), "TextLabel").Text} | {Nodes.as(
						must(Nodes.as(must(panel, "Pane2"), "Frame"), "Title"),
						"TextLabel"
					).Text}`
				end
				expect((titles())):toBe("December 2026 | January 2027")
				expect((shown(Nodes.as(must(Nodes.as(must(w.panel(), "Pane1"), "Frame"), "Title"), "TextLabel")))):toBe(
					true
				)
				w.select(w.cellOf(D(2026, 12, 30)))
				w.press("CalendarDown")
				expect((w.selected())):toBe(w.cellOf(D(2027, 1, 6), 2))
				w.select(w.cellOf(D(2027, 1, 27), 2))
				expect((w.enabled("CalendarDown"))):toBe(false)
				expect(Nodes.as(w.selected(), "TextButton").NextSelectionDown):toBeNil()
				expect((titles())):toBe("December 2026 | January 2027")
				Nodes.fire(Nodes.as(must(w.panel(), "Next"), "TextButton").Activated)
				expect((titles())):toBe("January 2027 | February 2027")
				bound:set(D(2027, 3, 1))
				expect((titles())):toBe("January 2027 | February 2027")
				expect(Nodes.as(must(w.panel(), "Previous"), "TextButton").Interactable):toBe(false)
				w.stop()
				local narrow = mount({
					selection = "range",
					range = cell,
					onRangeChange = change,
					style = "inline",
				})
				narrow.engine.environment.poke(narrow.picker(), "AbsoluteSize", narrow.V2.new(390, 700))
				expect((narrow.attr("dual"))):toBe(false)
				expect((find(narrow.picker(), "Pane2"))):toBeNil()
				expect((shown(Nodes.as(must(Nodes.as(must(narrow.panel(), "Pane1"), "Frame"), "Title"), "TextLabel")))):toBe(
					false
				)
				narrow.stop()
			end
		)

		case("two time pickers on one page: Down from a picker's last week reaches ITS OWN hour field", function()
			local w = world(function(UI: FacetControls, Host: RobloxHost)
				local function picker(id: string)
					local cell, _, change = caller({ year = 2026, month = 9, day = 16, hour = 9, minute = 30 })
					return UI.DateTimePicker(id)({
						value = cell,
						onChange = change,
						time = true,
						style = "inline",
						clock = clock,
					})
				end
				return Host.Frame { Name = "Col", Host.UIListLayout {}, picker("A"), picker("B") }
			end, { input = "pad" })
			for _, id in { "A", "B" } do
				local last = 0
				for i, day in civil.monthGrid(2026, 9, 1) do
					if day.month == 9 then
						last = i
					end
				end
				local cell = w.cellAt(last, 1, id)
				w.select(cell)
				expect(cell.NextSelectionDown):toBe(must(Nodes.as(must(w.picker(id), "Hour"), "Frame"), "Field"))
				expect(w.cellAt(last - 7, 1, id).NextSelectionDown):toBeNil()
			end
			w.stop()
		end)

		case("calendar preparation keeps the phone content and footer rectangle", function()
			local cell, _, change = caller(D(2026, 9, 16))
			local w = mount({ value = cell, onChange = change, draft = true }, {
				input = "touch",
				viewport = { w = 390, h = 844 },
			})
			Nodes.fire(Nodes.as(must(w.picker(), "Show"), "TextButton").Activated)
			local surface = Nodes.as(must(w.screen, "CalendarSurface"), "Frame")
			local scroll = Nodes.as(must(surface, "CalendarScroll"), "ScrollingFrame")
			local panel = w.panel()
			w.engine.environment.poke(panel, "AbsoluteSize", w.V2.new(366, 600))
			expect(surface.Size):toBe(w.engine.types.UDim2.new(1, -24, 0, 600))
			expect(surface:HasTag("facet-panel")):toBe(false)
			expect(surface:FindFirstChildWhichIsA("UIPadding")):toBe(nil)
			expect(scroll:HasTag("facet-panel")):toBe(true)
			expect(scroll:HasTag("facet-calendar-scroll")):toBe(true)
			expect(scroll.Size):toBe(w.engine.types.UDim2.fromScale(1, 1))
			expect(panel.Size.X.Scale):toBe(1)
			expect(panel.Size.X.Offset):toBe(0)
			expect(Nodes.as(must(panel, "Actions"), "Frame").Size.X.Scale):toBe(1)
			expect(Nodes.as(must(panel, "Apply"), "TextButton").Size.Y.Offset):toBe(44)
			w.stop()
		end)

		case(
			"phone portrait and landscape: the calendar fits, every day keeps the floor, Apply is on screen",
			function()
				for _, view in { { w = 390, h = 844 }, { w = 844, h = 390 } } do
					for _, range in { false, true } do
						local presets: { DateRangePreset } = {
							{
								id = "week",
								label = "This week",
								range = function(today: CivilDate)
									return { start = today, finish = civil.addDays(today, 6) }
								end,
							},
						}
						local function picker(): Facet.DateTimePickerProps
							if range then
								local cell, _, change = rangeCaller({ start = D(2026, 9, 1) })
								return {
									selection = "range",
									range = cell,
									onRangeChange = change,
									draft = true,
									presets = presets,
								}
							end
							local cell, _, change = caller(D(2026, 9, 16))
							return { value = cell, onChange = change, draft = true }
						end
						local w = mount(picker(), { input = "touch", viewport = view })
						local where = `{view.w}x{view.h} {if range then "range" else "single"}`
						Nodes.fire(Nodes.as(must(w.picker(), "Show"), "TextButton").Activated)
						local compact = view.w < 600
						expect(`{where} {w.attr("route")}`):toBe(`{where} {if compact then "sheet" else "popover"}`)
						for i = 1, 42 do
							local size = w.cellAt(i).Size
							expect(`{where} {size.X.Offset} {size.Y.Offset}`):toBe(`{where} 44 44`)
						end
						expect(`{where} {w.attr("dual")}`):toBe(`{where} {range and not compact}`)
						local panel = w.panel()
						local surface = Nodes.as(must(w.screen, "CalendarSurface"), "Frame")
						w.engine.environment.poke(panel, "AbsoluteSize", w.V2.new(340, 900))
						local height = view.h - 16
						expect(`{where} {surface.Size}`):toBe(
							`{where} {if compact
								then w.engine.types.UDim2.new(1, -24, 0, height)
								else w.engine.types.UDim2.fromOffset(
									if range then 2 * 7 * 44 + 24 + 32 else 7 * 44 + 32,
									height
								)}`
						)
						expect(must(panel, "Apply") ~= nil):toBe(true)
						w.stop()
					end
				end
			end
		)

		case(
			"the week starts where the caller says; a compact touch field opens a sheet with Done, ten feet (a TV or a large pad-only display) a centred sheet",
			function()
				local cell, _, change = caller(D(2026, 9, 16))
				local w = mount(
					{ value = cell, onChange = change, weekStart = 2 },
					{ input = "touch", viewport = { w = 390, h = 844 } }
				)
				local show = Nodes.as(must(w.picker(), "Show"), "TextButton")
				expect((find(w.picker(), "Entry"))):toBeNil()
				expect(show.TextXAlignment):toBe(w.E.TextXAlignment.Left)
				Nodes.fire(show.Activated)
				expect((w.attr("route"))):toBe("sheet")
				expect(Nodes.as(must(Nodes.as(must(w.panel(), "Weekdays"), "Frame"), "W1"), "TextLabel").Text):toBe(
					"Mo"
				)
				local done = Nodes.as(must(Nodes.as(must(w.panel(), "Actions"), "Frame"), "Done"), "TextButton")
				expect((shown(done))):toBe(true)
				expect((find(Nodes.as(must(w.panel(), "Header"), "Frame"), "Close"))):toBeNil()
				Nodes.fire(done.Activated)
				expect((w.attr("presented"))):toBe(false)
				w.stop()
				local tv = mount({ value = cell, onChange = change }, {
					input = "pad",
					tenFoot = true,
					theme = StandardIcons.apply(Facet.themes.neutralPackage()),
				})
				tv.select(tv.opener())
				tv.open()
				expect((tv.attr("route"))):toBe("sheet")
				local surface = Nodes.as(must(tv.screen, "CalendarSurface"), "Frame")
				tv.engine.environment.poke(tv.panel(), "AbsoluteSize", tv.V2.new(340, 400))
				expect(surface.Size):toBe(tv.engine.types.UDim2.fromOffset(340, 400))
				expect(surface.Position):toBe(tv.engine.types.UDim2.fromOffset(130, 250))
				tv.engine.environment.poke(surface, "AbsoluteSize", tv.V2.new(340, 200))
				expect(surface.Position):toBe(tv.engine.types.UDim2.fromOffset(130, 250))
				local icon = Nodes.as(must(tv.opener(), "LeadingIcon"), "ImageLabel")
				expect(icon.Image):toBe(StandardIcons.CONTENT.calendar)
				tv.stop()
				local lounge = mount({ value = cell, onChange = change }, { input = "pad" })
				lounge.engine.environment.poke(lounge.gui, "ViewportDisplaySize", lounge.E.DisplaySize.Large)
				lounge.select(lounge.opener())
				lounge.open()
				local centred = Nodes.as(must(lounge.screen, "CalendarSurface"), "Frame")
				lounge.engine.environment.poke(lounge.panel(), "AbsoluteSize", lounge.V2.new(340, 400))
				expect(centred.Size):toBe(lounge.engine.types.UDim2.fromOffset(340, 400))
				expect(centred.Position):toBe(lounge.engine.types.UDim2.fromOffset(130, 250))
				lounge.stop()
			end
		)
	end)
end
