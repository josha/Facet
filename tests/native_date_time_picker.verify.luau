--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
	type DateRangePreset = typeof(require("@repo/tools/typecheck/aliases").DateRangePreset)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local Facet = require("../src")
	local themes = require("../src/ui/themes")
	local civil = require("../src/ui/civil_date")
	local engines = require("./lib/native_engine")
	local pointerInput = require("./lib/pointer_input")
	local styleProperties = require("./lib/style_properties")
	local expect = require("./native_date_time_picker_fixtures").expect
	local clock = require("./native_date_time_picker_fixtures").clock
	local D = require("./native_date_time_picker_fixtures").D
	local iso = require("./native_date_time_picker_fixtures").iso
	local span = require("./native_date_time_picker_fixtures").span
	local find = require("./native_date_time_picker_fixtures").find
	local must = require("./native_date_time_picker_fixtures").must
	local shown = require("./native_date_time_picker_fixtures").shown
	local rangeCaller = require("./native_date_time_picker_fixtures").rangeCaller
	local world = require("./native_date_time_picker_fixtures").world
	type World = typeof(world(error("type only")))
	local mount = require("./native_date_time_picker_fixtures").mount

	verifyHarness:suite("DateTimePicker: a single date", function()
		require("./native_date_time_picker_calendar")(verifyHarness)
	end)

	verifyHarness:suite("DateTimePicker: ranges, presets and drafts", function()
		local case =
			Cases.harness(verifyHarness, "native_date_time_picker::DateTimePicker: ranges, presets and drafts::")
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

		case("the first pick anchors, an earlier second pick swaps, and onRangeCommit waits for both ends", function()
			local cell, seen, change = rangeCaller({})
			local commits = {}
			local w = mount({
				selection = "range",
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
			expect(`{parts(D(2026, 12, 9))} {parts(D(2026, 12, 6))} {parts(D(2026, 12, 12))} {parts(D(2026, 12, 5))}`):toBe(
				"110 011 101 000"
			)
			local ends = Nodes.as(must(w.cellOf(D(2026, 12, 20)), "Disc"), "Frame")
			expect(ends:HasTag("facet-calendar-disc") and ends:HasTag("facet-calendar-end")):toBe(true)
			expect((Nodes.as(must(w.cellOf(D(2026, 12, 20)), "Day"), "TextLabel"):HasTag("facet-calendar-chosen-end"))):toBe(
				true
			)
			local inMonth = Nodes.as(must(w.cellOf(D(2026, 12, 9)), "Day"), "TextLabel")
			local neighbour = Nodes.as(must(w.cellAt(1), "Day"), "TextLabel")
			expect(`{inMonth:HasTag("facet-calendar-dim")} {neighbour:HasTag("facet-calendar-dim")}`):toBe("false true")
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
		end)

		case("presets clip to the bounds: outside is shown disabled, overlapping is clamped and enabled", function()
			local cell, _, change = rangeCaller({})
			local w = mount({
				selection = "range",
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
		end)

		case("draft: picks and presets propose live, only Apply commits, Cancel restores, Reset all clears", function()
			local cell, _, change = rangeCaller({ start = D(2026, 9, 1), finish = D(2026, 9, 3) })
			local commits = {}
			local w = mount({
				selection = "range",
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
				Nodes.as(must(commitRow, "Cancel"), "TextButton"), Nodes.as(must(commitRow, "Apply"), "TextButton")
			expect(
				`{reset:HasTag("facet-accent")} {reset:HasTag("facet-appearance-link")} {apply:HasTag("facet-accent")}`
			):toBe("false true true")
			expect(reset.Parent == actions and commitRow.Parent == actions):toBe(true)
			expect(reset.LayoutOrder < commitRow.LayoutOrder and cancel.LayoutOrder < apply.LayoutOrder):toBe(true)
			expect(assert(actions:FindFirstChildWhichIsA("UIListLayout")).HorizontalFlex):toBe(
				w.E.UIFlexAlignment.SpaceBetween
			)
			expect(find(panel, "FooterRule") ~= nil and find(panel, "HeaderRule") ~= nil):toBe(true)
			expect((Nodes.as(must(panel, "Preset-week"), "TextButton"):GetAttribute("controlSize"))):toBe("compact")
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
		end)

		case("a caller write during an open draft re-bases what Cancel restores", function()
			local cell, _, change = rangeCaller({ start = D(2026, 9, 1), finish = D(2026, 9, 3) })
			local w = mount({ selection = "range", range = cell, onRangeChange = change, draft = true })
			w.open()
			cell:set({ start = D(2026, 10, 1), finish = D(2026, 10, 2) })
			Nodes.fire(w.cellOf(D(2026, 9, 14)).Activated)
			Nodes.fire(Nodes.as(must(w.panel(), "Cancel"), "TextButton").Activated)
			expect((span(cell))):toBe("2026-10-01..2026-10-02")
			w.stop()
		end)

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

		case("a range's end drags across days and panes, crossing swaps, release commits once", function()
			local cell, _, change = rangeCaller({ start = D(2026, 9, 10), finish = D(2026, 9, 15) })
			local commits: { string } = {}
			local w = mount({
				selection = "range",
				range = cell,
				onRangeChange = change,
				onRangeCommit = function(r: Facet.CivilRange)
					table.insert(commits, `{iso(r.start)}..{iso(r.finish)}`)
				end,
				style = "inline",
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
		end)

		case("a drafted range drags live but commits only on Apply", function()
			local cell, _, change = rangeCaller({ start = D(2026, 9, 10), finish = D(2026, 9, 15) })
			local commits = 0
			local w = mount({
				selection = "range",
				range = cell,
				onRangeChange = change,
				onRangeCommit = function()
					commits += 1
				end,
				draft = true,
				style = "inline",
			})
			layout(w, 1)
			drag(w, D(2026, 9, 15), { { day = D(2026, 9, 18) } })
			expect((span(cell))):toBe("2026-09-10..2026-09-18")
			expect(commits):toBe(0)
			Nodes.fire(Nodes.as(must(w.picker(), "Apply"), "TextButton").Activated)
			expect(commits):toBe(1)
			w.stop()
		end)

		case("a mouse drag follows the pointer off the cell and commits at a release over the world", function()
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
		end)

		case("window focus loss cancels a range drag and its later release changes nothing", function()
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
		end)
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
								selection = "range",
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

	require("./native_date_time_picker_routes")(verifyHarness)
end
