--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type ScreenGuiConstructor = typeof(require("@repo/tools/typecheck/aliases").ScreenGuiConstructor)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
	type DateRangePreset = typeof(require("@repo/tools/typecheck/aliases").DateRangePreset)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

	local Compose = require("../src/vendor/compose/src/core")
	local StandardIcons = require("../examples/standard_icons")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local Facet = require("../src")
	local controls = require("../src/ui")
	local themes = require("../src/ui/themes")
	local civil = require("../src/ui/civil_date")
	local engines = require("./lib/native_engine")
	local pointerInput = require("./lib/pointer_input")
	local styleProperties = require("./lib/style_properties")
	local expect = Verify.expect

	local TODAY: CivilDate = { year = 2026, month = 9, day = 23 }
	local function clock(): CivilDate
		return TODAY
	end
	local function D(y: number, m: number, d: number): CivilDate
		return { year = y, month = m, day = d }
	end
	local function iso(d: CivilDate?): string
		if d == nil then
			return "nil"
		end
		local out = string.format("%04d-%02d-%02d", d.year, d.month, d.day)
		if d.hour ~= nil then
			out ..= string.format(" %02d:%02d", d.hour, assert(d.minute))
		end
		return out
	end
	local function span(cell: Facet.Value<Facet.CivilRange>): string
		local r = cell:peek()
		return `{iso(r.start)}..{iso(r.finish)}`
	end

	local find = Nodes.find
	local function must(root: Instance, name: string): Instance
		local found = find(root, name)
		assert(found ~= nil, `nothing named {name}`)
		return found
	end
	local function shown(node: GuiObject): boolean
		local at: Instance? = node
		while at do
			if at:IsA("GuiObject") and at.Visible == false then
				return false
			end
			at = at.Parent
		end
		return true
	end

	local function recorder<T>(initial: T, accept: boolean?): (Facet.Value<T>, { T }, (T) -> ())
		local cell = Compose.cell(initial)
		local seen: { T } = {}
		return cell,
			seen,
			function(next: T)
				table.insert(seen, next)
				if accept ~= false then
					cell:set(next)
				end
			end
	end

	local function caller(
		initial: CivilDate?,
		accept: boolean?
	): (Facet.Value<CivilDate?>, { CivilDate? }, (CivilDate?) -> ())
		return recorder(initial, accept)
	end

	local function rangeCaller(
		initial: Facet.CivilRange,
		accept: boolean?
	): (Facet.Value<Facet.CivilRange>, { Facet.CivilRange }, (Facet.CivilRange) -> ())
		return recorder(initial, accept)
	end

	local PREFERRED: { [string]: string } = { pointer = "KeyboardAndMouse", touch = "Touch", pad = "Gamepad" }

	type WorldOptions = {
		read input: string?,
		read tenFoot: boolean?,
		read pointer: boolean?,
		read theme: Facet.Input<Facet.ReadOnlyThemePackage>?,
		read viewport: { read w: number, read h: number }?,
	}

	local function world(build: (FacetControls, RobloxHost) -> Instance, options: WorldOptions?)
		local o: WorldOptions = options or {}
		local engine = engines.new()
		local gui = engine.new("GuiService")
		local input = engine.new("UserInputService")
		local E = engine.types.Enum
		engine.environment.poke(
			input,
			"PreferredInput",
			assert(E.PreferredInput:FromName(PREFERRED[o.input or "pointer"]))
		)
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		if o.tenFoot then
			engine.environment.fakeOn(gui, "IsTenFootInterface", function()
				return true
			end)
		end
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local errors: { unknown } = {}
		local inputParent = if o.pointer then pointerInput.parent(engine) else nil
		local UI: FacetControls = controls(Compose, runtime, {
			types = engine.types,
			theme = o.theme,
			services = { GuiService = gui, UserInputService = input },
			inputParent = inputParent,
			onError = function(message: unknown)
				table.insert(errors, message)
			end,
		})
		local target = engine.new("Folder")
		local view = o.viewport or { w = 600, h = 900 }
		local Host = Facet.host(runtime)
		local stop, screen = Nodes.mount(runtime, function()
			local content: Instance = build(UI, Host)
			return Host.ScreenGui { content }
		end, target, "ScreenGui")
		engine.environment.poke(screen, "AbsoluteSize", engine.types.Vector2.new(view.w, view.h))
		local w = {
			engine = engine,
			gui = gui,
			input = input,
			runtime = runtime,
			screen = screen,
			E = E,
			errors = errors,
			inputParent = inputParent,
			V2 = engine.types.Vector2,
			V3 = engine.types.Vector3,
			weekStart = 1,
		}
		function w.stop()
			stop()
			runtime:dispose()
		end
		function w.picker(name: string?): Frame
			return Nodes.as(must(screen, name or "P"), "Frame")
		end
		function w.attr(key: string, name: string?): unknown
			return w.picker(name):GetAttribute(key)
		end
		function w.month(name: string?): string
			return tostring(w.attr("month", name))
		end
		function w.opener(name: string?): TextButton
			return Nodes.as(must(must(w.picker(name), "Field"), "Open"), "TextButton")
		end
		function w.open(name: string?)
			Nodes.fire(w.opener(name).Activated)
		end
		function w.panel(name: string?): GuiObject
			if w.attr("route", name) == "inline" then
				return Nodes.as(must(w.picker(name), "Calendar"), "Frame")
			end
			return Nodes.as(must(must(screen, "CalendarModal"), "Calendar"), "Frame")
		end
		function w.cellAt(i: number, k: number?, name: string?): TextButton
			return Nodes.as(must(must(must(w.panel(name), `Pane{k or 1}`), "Days"), `D{i}`), "TextButton")
		end
		function w.cellOf(d: CivilDate, k: number?, name: string?): TextButton
			local y, m = string.match(w.month(name), "^(%d+)%-(%d+)$")
			local first = civil.addMonths(D(tonumber(y) :: number, tonumber(m) :: number, 1), (k or 1) - 1)
			for i, day in civil.monthGrid(first.year, first.month, w.weekStart) do
				if civil.compare(day, d) == 0 then
					return w.cellAt(i, k, name)
				end
			end
			error(`{iso(d)} is not on pane {k or 1}`)
		end
		function w.press(name: string, within: Instance?)
			Nodes.fire(Nodes.as(must(within or screen, name), "InputAction").Pressed)
		end
		function w.enabled(name: string, within: Instance?): boolean
			return Nodes.as(must(within or screen, "Facet" .. name), "InputContext").Enabled
		end
		function w.selected(): GuiObject?
			return gui.SelectedObject
		end
		function w.select(node: GuiObject?)
			gui.SelectedObject = node
		end
		return w
	end

	type World = typeof(world(nil :: never))

	local function mount(
		spec: typeof(require("@repo/tools/typecheck/aliases").DateTimePickerProps),
		options: WorldOptions?
	): World
		local full: typeof(require("@repo/tools/typecheck/aliases").DateTimePickerProps) = table.clone(spec)
		full.clock = full.clock or clock
		local w = world(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				Name = "Col",
				Host.UIListLayout {},
				UI.DateTimePicker "P"(full),
				UI.Button "Other" { label = "Other" },
			}
		end, options)
		w.weekStart = full.weekStart or 1
		return w
	end

	local function disc(cell: TextButton): boolean
		return shown(Nodes.as(must(cell, "Disc"), "Frame"))
	end

	local function typeInto(w: World, box: TextBox, text: string)
		box:CaptureFocus()
		box.Text = text
		box:ReleaseFocus(true)
	end

	verifyHarness:suite("DateTimePicker: a single date", function()
		verifyHarness:case("the calendar opens anchored on the chosen day's month; a pick commits once and closes", {
			id = "native_date_time_picker::DateTimePicker: a single date::the calendar opens anchored on the chosen day's month; a pick commits once and closes",
			run = function()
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
			end,
		})

		verifyHarness:case("the year and month menus open on the shown ones and honour min/max", {
			id = "native_date_time_picker::DateTimePicker: a single date::the year and month menus open on the shown ones and honour min/max",
			run = function()
				local cell, _, change = caller(D(2026, 9, 5))
				local w = mount({
					value = cell,
					onChange = change,
					style = "inline" :: "inline",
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
			end,
		})

		verifyHarness:case(
			"the year menu is a short bounded window on the shown year, never thousands of blurred rows",
			{
				id = "native_date_time_picker::DateTimePicker: a single date::the year menu is a short bounded window on the shown year, never thousands of blurred rows",
				run = function()
					local cell, _, change = caller(D(2026, 9, 5))
					local w = mount(
						{ value = cell, onChange = change, style = "inline" :: "inline", min = D(1, 1, 1) },
						{ input = "pad" }
					)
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
				end,
			}
		)

		verifyHarness:case("a skinned panel's calendar surface adds the art carve around the calendar", {
			id = "native_date_time_picker::DateTimePicker: a single date::a skinned panel's calendar surface adds the art carve around the calendar",
			run = function()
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
				local carved = assert(
					Nodes.as(must(surface, "CalendarScroll"), "ScrollingFrame"):FindFirstChildWhichIsA("UIPadding")
				)
				expect(
					`{carved.PaddingLeft.Offset} {carved.PaddingRight.Offset} {carved.PaddingTop.Offset} {carved.PaddingBottom.Offset}`
				):toBe("24 24 24 24")
				w.engine.environment.poke(surface, "AbsoluteSize", w.V2.new(388, 461))
				expect(surface.Position):toBe(w.engine.types.UDim2.fromOffset(100, 700 - 461 - 4))
				w.stop()
			end,
		})

		verifyHarness:case("a themed panel without art pads the calendar surface by its carve alone", {
			id = "native_date_time_picker::DateTimePicker: a single date::a themed panel without art pads the calendar surface by its carve alone",
			run = function()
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
				local padding = assert(
					Nodes.as(must(surface, "CalendarScroll"), "ScrollingFrame"):FindFirstChildWhichIsA("UIPadding")
				)
				expect(
					`{padding.PaddingLeft.Offset} {padding.PaddingRight.Offset} {padding.PaddingTop.Offset} {padding.PaddingBottom.Offset}`
				):toBe("0 0 0 0")
				w.stop()
			end,
		})

		verifyHarness:case(
			"a refused pick paints nothing; a disabled or out-of-bounds day is focusable, inert and struck",
			{
				id = "native_date_time_picker::DateTimePicker: a single date::a refused pick paints nothing; a disabled or out-of-bounds day is focusable, inert and struck",
				run = function()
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
						expect(string.find(tostring(node:GetAttribute("label")), "unavailable", 1, true) ~= nil):toBe(
							true
						)
						Nodes.fire(node.Activated)
					end
					expect(#seen):toBe(1)
					expect((shown(Nodes.as(must(w.cellOf(D(2026, 9, 12)), "Strike"), "Frame")))):toBe(false)
					w.stop()
				end,
			}
		)

		verifyHarness:case("typed entry commits a date; a refused text stays with its error and commits nothing", {
			id = "native_date_time_picker::DateTimePicker: a single date::typed entry commits a date; a refused text stays with its error and commits nothing",
			run = function()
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
				expect((Nodes.as(must(surface, "CalendarScroll"), "ScrollingFrame"):HasTag("facet-floating"))):toBe(
					true
				)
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
			end,
		})

		verifyHarness:case(
			"keyboard and pad: the arrows walk the grid with its contribution attached, a row's end continues, L1/R1 page",
			{
				id = "native_date_time_picker::DateTimePicker: a single date::keyboard and pad: the arrows walk the grid with its contribution attached, a row's end continues, L1/R1 page",
				run = function()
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
				end,
			}
		)

		verifyHarness:case(
			"the grid is one selection group; the arrows walk days across months; grey days are no stop; paging stops at the bounds",
			{
				id = "native_date_time_picker::DateTimePicker: a single date::the grid is one selection group; the arrows walk days across months; grey days are no stop; paging stops at the bounds",
				run = function()
					local cell, _, change = caller(D(2026, 9, 16))
					local w = mount(
						{ value = cell, onChange = change, draft = true, max = D(2026, 10, 31) },
						{ input = "pad" }
					)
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
				end,
			}
		)

		verifyHarness:case(
			"a draft on a TV: Down from any day leaves the months below; Up from the first row reaches the header",
			{
				id = "native_date_time_picker::DateTimePicker: a single date::a draft on a TV: Down from any day leaves the months below; Up from the first row reaches the header",
				run = function()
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
					local w = mount(
						{ value = cell, onChange = change, draft = true },
						{ input = "pad", tenFoot = true }
					)
					w.select(w.opener())
					w.open()
					w.select(w.cellOf(D(2026, 9, 3)))
					expect((w.enabled("CalendarUp"))):toBe(false)
					expect(Nodes.as(w.selected(), "TextButton").NextSelectionUp):toBe(must(w.panel(), "Month"))
					expect((w.month())):toBe("2026-09")
					w.stop()
				end,
			}
		)

		verifyHarness:case(
			"a pad sets a date and time: each pick commits, B keeps it and returns focus; a draft's B restores",
			{
				id = "native_date_time_picker::DateTimePicker: a single date::a pad sets a date and time: each pick commits, B keeps it and returns focus; a draft's B restores",
				run = function()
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
				end,
			}
		)

		verifyHarness:case(
			"time: hour and minute fields step on the minute grid, AM/PM flips, and a touch list sets both",
			{
				id = "native_date_time_picker::DateTimePicker: a single date::time: hour and minute fields step on the minute grid, AM/PM flips, and a touch list sets both",
				run = function()
					local cell, _, change = caller({ year = 2026, month = 9, day = 16, hour = 9, minute = 30 })
					local w = mount({
						value = cell,
						onChange = change,
						time = true,
						minuteStep = 15,
						style = "inline" :: "inline",
					})
					Nodes.fire(
						Nodes.as(must(Nodes.as(must(w.picker(), "Half"), "ScrollingFrame"), "PM"), "TextButton").Activated
					)
					expect((iso(cell:peek()))):toBe("2026-09-16 21:30")
					local minute = Nodes.as(must(w.picker(), "Minute"), "Frame")
					Nodes.fire(Nodes.as(must(minute, "Increment"), "TextButton").Activated)
					expect((iso(cell:peek()))):toBe("2026-09-16 21:45")
					expect(Nodes.as(must(minute, "Increment"), "TextButton").Interactable):toBe(false)
					Nodes.fire(Nodes.as(must(minute, "Increment"), "TextButton").Activated)
					expect((iso(cell:peek()))):toBe("2026-09-16 21:45")
					expect(Nodes.as(must(Nodes.as(must(w.picker(), "Hour"), "Frame"), "Field"), "TextBox").Text):toBe(
						"09"
					)
					expect((find(w.picker(), "Times"))):toBeNil()
					w.stop()
					local touch = mount(
						{ value = cell, onChange = change, time = true, minuteStep = 30, style = "inline" :: "inline" },
						{ input = "touch" }
					)
					local times = Nodes.as(must(touch.picker(), "Times"), "ScrollingFrame")
					touch.engine.environment.poke(times, "AbsoluteWindowSize", touch.V2.new(300, 176))
					expect(times.CanvasPosition.Y):toBe(43 * 44)
					expect((find(times, "0:0"))):toBeNil()
					Nodes.fire(Nodes.as(must(Nodes.as(must(times, "22:0"), "Frame"), "Time"), "TextButton").Activated)
					expect((iso(cell:peek()))):toBe("2026-09-16 22:00")
					touch.stop()
				end,
			}
		)
	end)

	verifyHarness:suite("DateTimePicker: ranges, presets and drafts", function()
		local function presets(): { DateRangePreset }
			return {
				{
					id = "week",
					label = "This week",
					range = function(today: CivilDate)
						local start = civil.addDays(today, -(civil.weekday(today) - 1))
						return { start = start, finish = civil.addDays(start, 6) }
					end,
				},
				{
					id = "lastYear",
					label = "Last year",
					range = function(today: CivilDate)
						return { start = D(today.year - 1, 1, 1), finish = D(today.year - 1, 12, 31) }
					end,
				},
				{
					id = "month",
					label = "This month",
					range = function(today: CivilDate)
						return { start = D(today.year, today.month, 1), finish = D(today.year, today.month, 30) }
					end,
				},
			}
		end

		verifyHarness:case(
			"the first pick anchors, an earlier second pick swaps, and onRangeCommit waits for both ends",
			{
				id = "native_date_time_picker::DateTimePicker: ranges, presets and drafts::the first pick anchors, an earlier second pick swaps, and onRangeCommit waits for both ends",
				run = function()
					local cell, seen, change = rangeCaller({})
					local commits = {}
					local w = mount({
						selection = "range" :: "range",
						range = cell,
						onRangeChange = change,
						onRangeCommit = function(r: Facet.CivilRange)
							table.insert(commits, `{iso(r.start)}..{iso(r.finish)}`)
						end,
						referenceDate = D(2026, 12, 1),
					})
					w.open()
					Nodes.fire(w.cellOf(D(2026, 12, 20)).Activated)
					expect(#commits):toBe(0)
					expect((iso(cell:peek().start))):toBe("2026-12-20")
					Nodes.fire(w.cellOf(D(2026, 12, 5)).Activated)
					expect((span(cell))):toBe("2026-12-05..2026-12-20")
					expect((table.concat(commits, ","))):toBe("2026-12-05..2026-12-20")
					expect(#seen):toBe(2)
					expect((w.attr("presented"))):toBe(false)
					w.open()
					expect((shown(Nodes.as(must(w.cellOf(D(2026, 12, 12)), "Band"), "Frame")))):toBe(true)
					expect((shown(Nodes.as(must(w.cellOf(D(2026, 12, 21)), "Band"), "Frame")))):toBe(false)
					local function parts(d: CivilDate): string
						local function v(name: string): string
							return if shown(Nodes.as(must(w.cellOf(d), name), "Frame")) then "1" else "0"
						end
						return v("Leading") .. v("Trailing") .. v("Cap")
					end
					expect(
						`{parts(D(2026, 12, 9))} {parts(D(2026, 12, 6))} {parts(D(2026, 12, 12))} {parts(D(2026, 12, 5))}`
					):toBe("110 011 101 000")
					local ends = Nodes.as(must(w.cellOf(D(2026, 12, 20)), "Disc"), "Frame")
					expect(ends:HasTag("facet-calendar-disc") and ends:HasTag("facet-calendar-end")):toBe(true)
					expect(
						(
							Nodes.as(must(w.cellOf(D(2026, 12, 20)), "Day"), "TextLabel")
								:HasTag("facet-calendar-chosen-end")
						)
					):toBe(true)
					local inMonth = Nodes.as(must(w.cellOf(D(2026, 12, 9)), "Day"), "TextLabel")
					local neighbour = Nodes.as(must(w.cellAt(1), "Day"), "TextLabel")
					expect(`{inMonth:HasTag("facet-calendar-dim")} {neighbour:HasTag("facet-calendar-dim")}`):toBe(
						"false true"
					)
					local engine = engines.new()
					local runtime: ComposeRuntime = Roblox.createRuntime(engine)
					local stop, sheet = Nodes.mount(runtime, function()
						return themes(Compose).createStyleSheet(runtime, nil, { types = engine.types })
					end, engine.new("Folder"), "StyleSheet")
					local rules: { [string]: styleProperties.Resolved } = {}
					for _, child in sheet:GetChildren() do
						local rule = Nodes.as(child, "StyleRule")
						rules[rule.Selector] = styleProperties(rule)
					end
					expect(rules[".facet-calendar-end"].BackgroundColor3):toBe(rules[".facet-text"].TextColor3)
					expect(rules[".facet-calendar-number"].FontFace.Weight):toBe(engine.types.Enum.FontWeight.SemiBold)
					expect(rules[".facet-calendar-dim"].FontFace.Weight):toBe(engine.types.Enum.FontWeight.Regular)
					expect(rules[".facet-calendar-dim"].TextColor3):toBe(rules[".facet-secondary"].TextColor3)
					stop()
					Nodes.fire(Nodes.as(must(w.panel(), "Previous"), "TextButton").Activated)
					local grey = w.cellAt(35)
					expect(Nodes.as(must(grey, "Day"), "TextLabel").Text):toBe("5")
					expect((shown(Nodes.as(must(grey, "Disc"), "Frame")))):toBe(false)
					expect((shown(Nodes.as(must(grey, "Band"), "Frame")))):toBe(false)
					w.stop()
				end,
			}
		)

		verifyHarness:case(
			"presets clip to the bounds: outside is shown disabled, overlapping is clamped and enabled",
			{
				id = "native_date_time_picker::DateTimePicker: ranges, presets and drafts::presets clip to the bounds: outside is shown disabled, overlapping is clamped and enabled",
				run = function()
					local cell, _, change = rangeCaller({})
					local w = mount({
						selection = "range" :: "range",
						range = cell,
						onRangeChange = change,
						presets = presets(),
						min = D(2026, 9, 10),
						max = D(2026, 12, 31),
					})
					w.open()
					expect(Nodes.as(must(w.panel(), "Preset-lastYear"), "TextButton").Interactable):toBe(false)
					expect(Nodes.as(must(w.panel(), "Preset-month"), "TextButton").Interactable):toBe(true)
					Nodes.fire(Nodes.as(must(w.panel(), "Preset-month"), "TextButton").Activated)
					expect((span(cell))):toBe("2026-09-10..2026-09-30")
					w.stop()
				end,
			}
		)

		verifyHarness:case(
			"draft: picks and presets propose live, only Apply commits, Cancel restores, Reset all clears",
			{
				id = "native_date_time_picker::DateTimePicker: ranges, presets and drafts::draft: picks and presets propose live, only Apply commits, Cancel restores, Reset all clears",
				run = function()
					local cell, _, change = rangeCaller({ start = D(2026, 9, 1), finish = D(2026, 9, 3) })
					local commits = {}
					local w = mount({
						selection = "range" :: "range",
						range = cell,
						onRangeChange = change,
						presets = presets(),
						draft = true,
						onRangeCommit = function(r: Facet.CivilRange)
							table.insert(commits, `{iso(r.start)}..{iso(r.finish)}`)
						end,
					})
					w.open()
					local panel = w.panel()
					local actions = Nodes.as(must(panel, "Actions"), "Frame")
					local reset, commitRow =
						Nodes.as(must(actions, "ResetAll"), "TextButton"), Nodes.as(must(actions, "Commit"), "Frame")
					local cancel, apply =
						Nodes.as(must(commitRow, "Cancel"), "TextButton"),
						Nodes.as(must(commitRow, "Apply"), "TextButton")
					expect(
						`{reset:HasTag("facet-accent")} {reset:HasTag("facet-appearance-link")} {apply:HasTag(
							"facet-accent"
						)}`
					):toBe("false true true")
					expect(reset.Parent == actions and commitRow.Parent == actions):toBe(true)
					expect(reset.LayoutOrder < commitRow.LayoutOrder and cancel.LayoutOrder < apply.LayoutOrder):toBe(
						true
					)
					expect(assert(actions:FindFirstChildWhichIsA("UIListLayout")).HorizontalFlex):toBe(
						w.E.UIFlexAlignment.SpaceBetween
					)
					expect(find(panel, "FooterRule") ~= nil and find(panel, "HeaderRule") ~= nil):toBe(true)
					expect((Nodes.as(must(panel, "Preset-week"), "TextButton"):GetAttribute("controlSize"))):toBe(
						"compact"
					)
					Nodes.fire(Nodes.as(must(panel, "Preset-week"), "TextButton").Activated)
					expect((span(cell))):toBe("2026-09-20..2026-09-26")
					expect(#commits):toBe(0)
					Nodes.fire(cancel.Activated)
					expect((span(cell))):toBe("2026-09-01..2026-09-03")
					expect((w.attr("presented"))):toBe(false)
					w.open()
					Nodes.fire(Nodes.as(must(w.panel(), "ResetAll"), "TextButton").Activated)
					expect(cell:peek().start):toBeNil()
					Nodes.fire(w.cellOf(D(2026, 9, 7)).Activated)
					Nodes.fire(w.cellOf(D(2026, 9, 9)).Activated)
					expect(#commits):toBe(0)
					Nodes.fire(Nodes.as(must(w.panel(), "Apply"), "TextButton").Activated)
					expect((table.concat(commits, ","))):toBe("2026-09-07..2026-09-09")
					expect((w.attr("presented"))):toBe(false)
					w.stop()
				end,
			}
		)

		verifyHarness:case("a caller write during an open draft re-bases what Cancel restores", {
			id = "native_date_time_picker::DateTimePicker: ranges, presets and drafts::a caller write during an open draft re-bases what Cancel restores",
			run = function()
				local cell, _, change = rangeCaller({ start = D(2026, 9, 1), finish = D(2026, 9, 3) })
				local w = mount({ selection = "range" :: "range", range = cell, onRangeChange = change, draft = true })
				w.open()
				cell:set({ start = D(2026, 10, 1), finish = D(2026, 10, 2) })
				Nodes.fire(w.cellOf(D(2026, 9, 14)).Activated)
				Nodes.fire(Nodes.as(must(w.panel(), "Cancel"), "TextButton").Activated)
				expect((span(cell))):toBe("2026-10-01..2026-10-02")
				w.stop()
			end,
		})

		local function layout(w: World, panes: number)
			for k = 1, panes do
				for i = 1, 42 do
					local node = w.cellAt(i, k)
					w.engine.environment.poke(
						node,
						"AbsolutePosition",
						w.V2.new((k - 1) * 332 + ((i - 1) % 7) * 44, 100 + ((i - 1) // 7) * 44)
					)
					w.engine.environment.poke(node, "AbsoluteSize", w.V2.new(44, 44))
				end
			end
		end
		local function centre(w: World, d: CivilDate, k: number?)
			local node = w.cellOf(d, k)
			return w.V3.new(node.AbsolutePosition.X + 22, node.AbsolutePosition.Y + 22, 0)
		end
		type Stop = { day: CivilDate, pane: number? }
		local function drag(w: World, from: CivilDate, to: { Stop }, finish: string?, fromPane: number?)
			local touch = pointerInput.object(
				w.engine,
				{ UserInputType = w.E.UserInputType.Touch, Position = centre(w, from, fromPane) }
			)
			Nodes.fire(w.cellOf(from, fromPane).InputBegan, touch)
			for _, step in to do
				touch.UserInputState = w.E.UserInputState.Change
				touch.Position = centre(w, step.day, step.pane)
			end
			touch.UserInputState = if finish == "cancel" then w.E.UserInputState.Cancel else w.E.UserInputState.End
		end

		verifyHarness:case("a range's end drags across days and panes, crossing swaps, release commits once", {
			id = "native_date_time_picker::DateTimePicker: ranges, presets and drafts::a range's end drags across days and panes, crossing swaps, release commits once",
			run = function()
				local cell, _, change = rangeCaller({ start = D(2026, 9, 10), finish = D(2026, 9, 15) })
				local commits: { string } = {}
				local w = mount({
					selection = "range" :: "range",
					range = cell,
					onRangeChange = change,
					onRangeCommit = function(r: Facet.CivilRange)
						table.insert(commits, `{iso(r.start)}..{iso(r.finish)}`)
					end,
					style = "inline" :: "inline",
				}, { viewport = { w = 900, h = 900 } })
				w.engine.environment.poke(w.picker(), "AbsoluteSize", w.V2.new(900, 700))
				expect((w.attr("dual"))):toBe(true)
				layout(w, 2)
				drag(w, D(2026, 9, 15), { { day = D(2026, 9, 22), pane = 1 }, { day = D(2026, 10, 6), pane = 2 } })
				expect((span(cell))):toBe("2026-09-10..2026-10-06")
				expect((table.concat(commits, ","))):toBe("2026-09-10..2026-10-06")
				Nodes.fire(w.cellOf(D(2026, 10, 6), 2).Activated)
				expect((span(cell))):toBe("2026-09-10..2026-10-06")
				drag(w, D(2026, 9, 10), { { day = D(2026, 10, 8), pane = 2 } })
				expect((span(cell))):toBe("2026-10-06..2026-10-08")
				drag(w, D(2026, 10, 8), { { day = D(2026, 10, 20), pane = 2 } }, "cancel", 2)
				expect((span(cell))):toBe("2026-10-06..2026-10-08")
				expect(#commits):toBe(2)
				local cancel = Nodes.as(must(w.screen, "CalendarDragCancel"), "InputAction")
				local cancelContext = Nodes.as(cancel.Parent, "InputContext")
				expect(cancelContext.Enabled):toBe(false)
				local held = pointerInput.object(
					w.engine,
					{ UserInputType = w.E.UserInputType.Touch, Position = centre(w, D(2026, 10, 8), 2) }
				)
				Nodes.fire(w.cellOf(D(2026, 10, 8), 2).InputBegan, held)
				held.UserInputState = w.E.UserInputState.Change
				held.Position = centre(w, D(2026, 10, 20), 2)
				expect((span(cell))):toBe("2026-10-06..2026-10-20")
				Nodes.fire(cancel.Pressed)
				expect((span(cell))):toBe("2026-10-06..2026-10-08")
				held.UserInputState = w.E.UserInputState.End
				expect((span(cell))):toBe("2026-10-06..2026-10-08")
				expect(#commits):toBe(2)
				expect(cancelContext.Enabled):toBe(false)
				local between = w.cellOf(D(2026, 10, 7), 2)
				local tap = pointerInput.object(w.engine, {
					UserInputType = w.E.UserInputType.Touch,
					Position = centre(w, D(2026, 10, 7), 2),
				})
				Nodes.fire(between.InputBegan, tap)
				tap.UserInputState = w.E.UserInputState.End
				Nodes.fire(between.Activated)
				expect((span(cell))):toBe("2026-10-07..nil")
				w.stop()
			end,
		})

		verifyHarness:case("a drafted range drags live but commits only on Apply", {
			id = "native_date_time_picker::DateTimePicker: ranges, presets and drafts::a drafted range drags live but commits only on Apply",
			run = function()
				local cell, _, change = rangeCaller({ start = D(2026, 9, 10), finish = D(2026, 9, 15) })
				local commits = 0
				local w = mount({
					selection = "range" :: "range",
					range = cell,
					onRangeChange = change,
					onRangeCommit = function()
						commits += 1
					end,
					draft = true,
					style = "inline" :: "inline",
				})
				layout(w, 1)
				drag(w, D(2026, 9, 15), { { day = D(2026, 9, 18) } })
				expect((span(cell))):toBe("2026-09-10..2026-09-18")
				expect(commits):toBe(0)
				Nodes.fire(Nodes.as(must(w.picker(), "Apply"), "TextButton").Activated)
				expect(commits):toBe(1)
				w.stop()
			end,
		})

		verifyHarness:case("a mouse drag follows the pointer off the cell and commits at a release over the world", {
			id = "native_date_time_picker::DateTimePicker: ranges, presets and drafts::a mouse drag follows the pointer off the cell and commits at a release over the world",
			run = function()
				local cell, _, change = rangeCaller({ start = D(2026, 9, 10), finish = D(2026, 9, 15) })
				local commits = 0
				local props: typeof(require("@repo/tools/typecheck/aliases").DateTimePickerProps) = {
					selection = "range",
					range = cell,
					onRangeChange = change,
					onRangeCommit = function()
						commits += 1
					end,
					style = "inline",
				}
				local w = mount(props, { pointer = true })
				layout(w, 1)
				local press = pointerInput.object(w.engine, {
					UserInputType = w.E.UserInputType.MouseButton1,
					Position = centre(w, D(2026, 9, 15)),
				})
				Nodes.fire(w.cellOf(D(2026, 9, 15)).InputBegan, press)
				local target = centre(w, D(2026, 9, 18))
				pointerInput.mouse(assert(w.inputParent), w.V2.new(target.X, target.Y))
				expect((span(cell))):toBe("2026-09-10..2026-09-18")
				pointerInput.mouse(assert(w.inputParent), w.V2.new(2000, 2000))
				press.Position = w.V3.new(2000, 2000, 0)
				press.UserInputState = w.E.UserInputState.End
				expect(`{span(cell)} {commits}`):toBe("2026-09-10..2026-09-18 1")
				press.UserInputState = w.E.UserInputState.Begin
				pointerInput.mouse(assert(w.inputParent), w.V2.new(target.X + 44, target.Y))
				press.UserInputState = w.E.UserInputState.End
				expect(`{span(cell)} {commits}`):toBe("2026-09-10..2026-09-18 1")
				w.stop()
			end,
		})

		verifyHarness:case("window focus loss cancels a range drag and its later release changes nothing", {
			id = "native_date_time_picker::DateTimePicker: ranges, presets and drafts::window focus loss cancels a range drag and its later release changes nothing",
			run = function()
				local cell, _, change = rangeCaller({ start = D(2026, 9, 10), finish = D(2026, 9, 15) })
				local commits = 0
				local props: typeof(require("@repo/tools/typecheck/aliases").DateTimePickerProps) = {
					selection = "range",
					range = cell,
					onRangeChange = change,
					onRangeCommit = function()
						commits += 1
					end,
					style = "inline",
				}
				local w = mount(props)
				layout(w, 1)
				local touch = pointerInput.object(w.engine, {
					UserInputType = w.E.UserInputType.Touch,
					Position = centre(w, D(2026, 9, 15)),
				})
				Nodes.fire(w.cellOf(D(2026, 9, 15)).InputBegan, touch)
				touch.Position = centre(w, D(2026, 9, 18))
				expect((span(cell))):toBe("2026-09-10..2026-09-18")
				Nodes.fire(w.input.WindowFocusReleased)
				expect((span(cell))):toBe("2026-09-10..2026-09-15")
				touch.Position = centre(w, D(2026, 9, 22))
				touch.UserInputState = w.E.UserInputState.End
				expect(`{span(cell)} {commits}`):toBe("2026-09-10..2026-09-15 0")
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("DateTimePicker: the gallery tab", function()
		verifyHarness:case(
			"the Pickers scenario's window applies a preset only on Apply, and a refusal changes nothing",
			{
				id = "native_date_time_picker::DateTimePicker: the gallery tab::the Pickers scenario's window applies a preset only on Apply, and a refusal changes nothing",
				run = function()
					local refuse = Compose.cell(false)
					local committed = Compose.cell("nothing yet")
					local raceDay = Compose.cell<<CivilDate?>>(D(2026, 10, 4))
					local initialRange: Facet.CivilRange = {}
					local window = Compose.cell(initialRange)
					local function accept<T>(cell: Facet.Value<T>): (T) -> ()
						return function(next: T)
							if not refuse:peek() then
								cell:set(next)
							end
						end
					end
					local w = world(function(UI: FacetControls, Host: RobloxHost)
						local presets: { DateRangePreset } = {
							{
								id = "week",
								label = "This week",
								range = function(today: CivilDate)
									local start = civil.addDays(today, -((civil.weekday(today) + 5) % 7))
									return { start = start, finish = civil.addDays(start, 6) }
								end,
							},
						}
						return Host.Frame {
							Name = "Pickers",
							Host.UIListLayout {},
							UI.Toggle "Refuse" { label = "Refuse changes", value = refuse },
							UI.Text "Committed" {
								text = function(use: Facet.Use): string
									return `Committed: {use(committed)}`
								end,
							},
							UI.DateTimePicker "RaceDay" {
								label = "Race day",
								value = raceDay,
								onChange = accept(raceDay),
								clock = clock,
							},
							UI.DateTimePicker "Window" {
								label = "Season window",
								selection = "range" :: "range",
								range = window,
								onRangeChange = accept(window),
								onRangeCommit = function(r: Facet.CivilRange)
									committed:set(
										`{civil.format(assert(r.start))} – {civil.format(assert(r.finish))}`
									)
								end,
								draft = true,
								weekStart = 2,
								placeholder = "Choose a start and an end",
								clock = clock,
								presets = presets,
							},
						}
					end, { input = "touch" })
					local line = Nodes.as(must(w.screen, "Committed"), "TextLabel")
					local text = if line:IsA("TextLabel") then line else line:FindFirstChildWhichIsA("TextLabel", true)
					expect(Nodes.as(must(w.picker("Window"), "Show"), "TextButton").Text):toBe(
						"Choose a start and an end"
					)
					w.open("Window")
					Nodes.fire(Nodes.as(must(w.panel("Window"), "Preset-week"), "TextButton").Activated)
					expect(text.Text):toBe("Committed: nothing yet")
					expect((w.attr("text", "Window"))):toBe("09/21/2026 – 09/27/2026")
					Nodes.fire(Nodes.as(must(w.panel("Window"), "Apply"), "TextButton").Activated)
					expect(text.Text):toBe("Committed: 09/21/2026 – 09/27/2026")
					Nodes.fire(Nodes.as(must(w.screen, "Refuse"), "TextButton").Activated)
					expect((refuse:peek())):toBe(true)
					w.open("RaceDay")
					Nodes.fire(w.cellAt(20, 1, "RaceDay").Activated)
					expect((w.attr("text", "RaceDay"))):toBe("10/04/2026")
					w.stop()
				end,
			}
		)
	end)

	verifyHarness:suite("DateTimePicker: layout, routes and refusals", function()
		verifyHarness:case("holds the calendar presentation while keyboard entry changes preferred input", {
			id = "native_date_time_picker::DateTimePicker: layout, routes and refusals::holds the calendar presentation while keyboard entry changes preferred input",
			run = function()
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
			end,
		})

		verifyHarness:case(
			"a wide screen shows two consecutive months, and they stay consecutive through paging and bounds",
			{
				id = "native_date_time_picker::DateTimePicker: layout, routes and refusals::a wide screen shows two consecutive months, and they stay consecutive through paging and bounds",
				run = function()
					local single, _, changeSingle = caller(D(2026, 12, 5))
					local one = mount({ value = single, onChange = changeSingle, style = "inline" :: "inline" })
					one.engine.environment.poke(one.picker(), "AbsoluteSize", one.V2.new(1000, 700))
					expect((one.attr("dual"))):toBe(false)
					one.stop()
					local cell, _, change = rangeCaller({ start = D(2026, 12, 5) })
					local bound = Compose.cell<<CivilDate?>>(nil)
					local w = mount({
						selection = "range" :: "range",
						range = cell,
						onRangeChange = change,
						style = "inline" :: "inline",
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
						selection = "range" :: "range",
						range = cell,
						onRangeChange = change,
						style = "inline" :: "inline",
					})
					narrow.engine.environment.poke(narrow.picker(), "AbsoluteSize", narrow.V2.new(390, 700))
					expect((narrow.attr("dual"))):toBe(false)
					expect((find(narrow.picker(), "Pane2"))):toBeNil()
					expect(
						(shown(Nodes.as(must(Nodes.as(must(narrow.panel(), "Pane1"), "Frame"), "Title"), "TextLabel")))
					):toBe(false)
					narrow.stop()
				end,
			}
		)

		verifyHarness:case("two time pickers on one page: Down from a picker's last week reaches ITS OWN hour field", {
			id = "native_date_time_picker::DateTimePicker: layout, routes and refusals::two time pickers on one page: Down from a picker's last week reaches ITS OWN hour field",
			run = function()
				local w = world(function(UI: FacetControls, Host: RobloxHost)
					local function picker(id: string)
						local cell, _, change = caller({ year = 2026, month = 9, day = 16, hour = 9, minute = 30 })
						return UI.DateTimePicker(id)({
							value = cell,
							onChange = change,
							time = true,
							style = "inline" :: "inline",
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
			end,
		})

		verifyHarness:case("calendar preparation keeps the phone content and footer rectangle", {
			id = "native_date_time_picker::DateTimePicker: layout, routes and refusals::calendar preparation keeps the phone content and footer rectangle",
			run = function()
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
			end,
		})

		verifyHarness:case(
			"phone portrait and landscape: the calendar fits, every day keeps the floor, Apply is on screen",
			{
				id = "native_date_time_picker::DateTimePicker: layout, routes and refusals::phone portrait and landscape: the calendar fits, every day keeps the floor, Apply is on screen",
				run = function()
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
				end,
			}
		)

		verifyHarness:case(
			"the week starts where the caller says; a compact touch field opens a sheet with Done, ten feet (a TV or a large pad-only display) a centred sheet",
			{
				id = "native_date_time_picker::DateTimePicker: layout, routes and refusals::the week starts where the caller says; a compact touch field opens a sheet with Done, ten feet (a TV or a large pad-only display) a centred sheet",
				run = function()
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
				end,
			}
		)
	end)
end
