--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Facet = require("../src")
	local EnvironmentTypes = require("../src/ui/environment_types")
	local Compose = require("./native_focus_model_fixtures").Compose
	local setup = require("./native_focus_model_fixtures").setup

	describe("scroll entry", function()
		local case = Cases.bdd(it, "native_focus_model::scroll entry::")
		case("settles when a pager enters a page whose scroller holds nothing selectable", function()
			local w = setup(function(UI)
				return UI.Screen "Page" {
					UI.Button "Before" { label = "Before" },
					UI.PageView "Guide" {
						selection = Compose.cell("one"),
						pages = {
							{
								id = "one",
								label = "One",
								content = function()
									return UI.ScrollView "Empty" {
										UI.Text "Copy" { text = "Nothing here is a button" },
									}
								end,
							},
						},
					},
				}
			end)
			w.engine.environment.poke(w.input, "PreferredInput", w.engine.types.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = Nodes.as(w.find("Before"), "TextButton")
			w.gui.SelectedObject = Nodes.as(w.find("Pages"), "ScrollingFrame")
			expect((w.selected())):toBe("Empty")
			w.stop()
		end)
		case("a pager page with nothing selectable still lets the player turn pages and leave", function()
			type Content = (Facet.Controls) -> Instance
			local kinds: { { name: string, lands: string, content: Content } } = {
				{
					name = "a text-only scroller",
					lands = "Inner",
					content = function(UI)
						return UI.ScrollView "Inner" { UI.Text { text = "Nothing here is a button" } }
					end,
				},
				{
					name = "a scroller of disabled buttons",
					lands = "Inner",
					content = function(UI)
						return UI.ScrollView "Inner" {
							UI.Button "Off" { label = "Off", enabled = false },
							UI.Button "Away" { label = "Away", enabled = false },
						}
					end,
				},
				{
					name = "two text-only scrollers",
					lands = "First",
					content = function(UI)
						return UI.VStack "Inner" {
							UI.ScrollView "First" { UI.Text { text = "One" } },
							UI.ScrollView "Second" { UI.Text { text = "Two" } },
						}
					end,
				},
				{
					name = "a list with no rows",
					lands = "Inner",
					content = function(UI)
						local rows: { { id: number } } = {}
						return UI.VirtualList "Inner" {
							from = rows,
							key = "id",
							render = function()
								return UI.Text { text = "Row" }
							end,
						}
					end,
				},
				{
					name = "text with no scroller",
					lands = "Pages",
					content = function(UI)
						return UI.VStack "Inner" { UI.Text { text = "Only text" } }
					end,
				},
			}
			local inputs: { { preferred: "Gamepad" | "KeyboardAndMouse", turn: "DPadRight" | "Right" } } = {
				{ preferred = "Gamepad", turn = "DPadRight" },
				{ preferred = "KeyboardAndMouse", turn = "Right" },
			}
			for _, kind in kinds do
				for _, input in inputs do
					local page = Compose.cell("one")
					local w = setup(function(UI)
						local function content(): Instance
							return kind.content(UI)
						end
						return UI.Screen "Page" {
							UI.Button "Before" { label = "Before" },
							UI.PageView "Guide" {
								selection = page,
								pages = {
									{ id = "one", label = "One", content = content },
									{ id = "two", label = "Two", content = content },
								},
							},
						}
					end)
					local E = w.engine.types.Enum
					w.engine.environment.poke(
						w.input,
						"PreferredInput",
						if input.preferred == "Gamepad"
							then E.PreferredInput.Gamepad
							else E.PreferredInput.KeyboardAndMouse
					)
					w.gui.SelectedObject = Nodes.as(w.find("Before"), "TextButton")
					w.gui.SelectedObject = Nodes.as(w.find("Pages"), "ScrollingFrame")
					expect((w.selected())):toBe(kind.lands)
					expect(
						table.concat(
							w.press(if input.turn == "DPadRight" then E.KeyCode.DPadRight else E.KeyCode.Right),
							","
						)
					):toBe("FacetPageForward")
					expect(page:peek() == "two"):toBeTrueWith(
						`{kind.name}, {input.preferred}: {input.turn} did not turn the page`
					)
					w.gui.SelectedObject = Nodes.as(w.find("Before"), "TextButton")
					expect(w.selected() == "Before"):toBeTrueWith(
						`{kind.name}, {input.preferred}: the selection did not stay outside`
					)
					w.stop()
				end
			end
		end)
		case("Tab walks through a pager whose page is a text-only scroller and on to the next control", function()
			local page = Compose.cell("one")
			local w = setup(function(UI)
				local function content(): Instance
					return UI.ScrollView "Inner" { UI.Text { text = "Nothing here is a button" } }
				end
				return UI.Screen "Page" {
					UI.Button "Before" { label = "Before" },
					UI.PageView "Guide" {
						selection = page,
						pages = {
							{ id = "one", label = "One", content = content },
							{ id = "two", label = "Two", content = content },
						},
					},
					UI.Button "After" { label = "After" },
				}
			end)
			local E = w.engine.types.Enum
			w.gui.SelectedObject = Nodes.as(w.find("Before"), "TextButton")
			local visited: { string } = {}
			for _ = 1, 6 do
				w.tab()
				table.insert(visited, w.selected())
			end
			expect(table.concat(visited, " ")):toBe("Inner one two Next After Before")
			w.tab()
			expect((w.selected())):toBe("Inner")
			w.tab(true)
			expect((w.selected())):toBe("Before")
			w.tab()
			expect(table.concat(w.press(E.KeyCode.Right), ",")):toBe("FacetPageForward")
			expect(page:peek()):toBe("two")
			w.stop()
		end)
		case(
			"forwards a scrolling frame selected during a non-interactable presentation once the presentation ends",
			function()
				local w = setup(function(UI, Host)
					return UI.Screen "Page" {
						Host.Frame {
							Name = "Presenting",
							Interactable = false,
							Host.ScrollingFrame {
								Name = "Strip",
								UI.Button "First" { label = "First" },
								UI.Button "Second" { label = "Second" },
							},
						},
					}
				end)
				local strip = Nodes.as(w.find("Strip"), "ScrollingFrame")
				w.gui.SelectedObject = strip
				expect((w.selected())):toBe("Strip")
				Nodes.as(w.find("Presenting"), "Frame").Interactable = true
				expect((w.selected())):toBe("First")
				w.stop()
			end
		)
	end)

	describe("leaving the gamepad", function()
		local case = Cases.bdd(it, "native_focus_model::leaving the gamepad::")
		case(
			"drops a pad selection when the preferred input leaves the gamepad, so the engine cannot eat typed WASD",
			function()
				local w = setup(function(UI)
					return UI.Screen "Page" {
						UI.Button "Q" { label = "Q" },
						UI.Button "W" { label = "W" },
					}
				end)
				local E = w.engine.types.Enum
				local last = E.UserInputType.Gamepad1
				w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
					return last
				end)
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Gamepad)
				w.stick(0, -1)
				expect((w.selected())):toBe("Q")
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
				expect((w.selected())):toBe("nil")
				last = E.UserInputType.Keyboard
				w.tab()
				expect((w.selected())):toBe("Q")
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Gamepad)
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
				expect((w.selected())):toBe("Q")
				w.stop()
			end
		)

		case("keeps a first Tab that lands before the preferred input leaves the gamepad", function()
			local w = setup(function(UI)
				return UI.Screen "Page" {
					UI.Button "Q" { label = "Q" },
					UI.Button "W" { label = "W" },
				}
			end)
			local E = w.engine.types.Enum
			w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
				return E.UserInputType.Keyboard
			end)
			w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Gamepad)
			w.tab()
			expect((w.selected())):toBe("Q")
			w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
			expect((w.selected())):toBe("Q")
			w.stop()
		end)

		case(
			"drops a selection from before the first press too, but keeps one made after a pointer was used",
			function()
				for _, moved in { false, true } do
					local w = setup(function(UI)
						return UI.Screen "Page" { UI.Button "Q" { label = "Q" } }
					end)
					local E = w.engine.types.Enum
					w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
						return E.UserInputType.MouseMovement
					end)
					w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Gamepad)
					if moved then
						Nodes.fire(w.input.LastInputTypeChanged, E.UserInputType.MouseMovement)
					end
					w.gui.SelectedObject = Nodes.as(w.find("Q"), "TextButton")
					w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
					expect((w.selected())):toBe(if moved then "Q" else "nil")
					w.stop()
				end
			end
		)

		case("leaves a game's own pad selection outside Facet alone", function()
			local own: TextButton
			local w = setup(function(UI, Host)
				own = Host.TextButton { Name = "GameMenu", Selectable = true }
				return Host.Frame {
					Name = "Legacy",
					own,
					UI.Screen "Page" { UI.Button "Q" { label = "Q" } },
				}
			end)
			local E = w.engine.types.Enum
			w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
				return E.UserInputType.Gamepad1
			end)
			w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Gamepad)
			w.gui.SelectedObject = own
			w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
			expect((w.selected())):toBe("GameMenu")
			w.stop()
		end)
	end)

	describe("focusSection entry rules", function()
		local case = Cases.bdd(it, "native_focus_model::focusSection entry rules::")
		case("restores native neighbours when the list changes or its panel hides", function()
			local expanded = Compose.cell(true)
			local w = setup(function(UI, Host)
				local row = UI.Button "Row" { label = "Row" }
				local outside = UI.Button "Outside" { label = "Outside" }
				local action = UI.Button "Action" { label = "Action" }
				local panel = Host.Frame "Panel" { row, action }
				row.NextSelectionRight = outside
				UI.focusSection(panel, {
					entry = "nearest",
					navigation = function(use)
						return { rows = { row }, actions = if use(expanded) then { action } else {} }
					end,
				})
				return Host.Frame "Page" { panel, outside }
			end)
			local row, action, outside =
				Nodes.as(w.find("Row"), "TextButton"),
				Nodes.as(w.find("Action"), "TextButton"),
				Nodes.as(w.find("Outside"), "TextButton")
			expect(row.NextSelectionRight == action):toBe(true)
			expanded:set(false)
			expect(row.NextSelectionRight == outside):toBe(true)
			expect(action.NextSelectionLeft == nil):toBe(true)
			expanded:set(true)
			expect(row.NextSelectionRight == action):toBe(true)
			Nodes.as(w.find("Panel"), "Frame").Visible = false
			expect(row.NextSelectionRight == outside):toBe(true)
			Nodes.as(w.find("Panel"), "Frame").Visible = true
			expect(row.NextSelectionRight == action):toBe(true)
			action.NextSelectionLeft = outside
			expanded:set(false)
			expect(action.NextSelectionLeft == outside):toBe(true)
			w.stop()
		end)
		case("links rows to the first action and returns to the preferred row", function()
			local w = setup(function(UI, Host)
				local first = UI.Button "First" { label = "First" }
				local second = UI.Button "Second" { label = "Second" }
				local open = UI.Button "Open" { label = "Open" }
				local more = UI.Button "More" { label = "More" }
				local panel = Host.Frame "Panel" { first, second, open, more }
				UI.focusSection(panel, {
					entry = "nearest",
					navigation = { rows = { first, second }, actions = { open, more }, preferred = second },
				})
				return panel
			end)
			local first, second, open, more =
				Nodes.as(w.find("First"), "TextButton"),
				Nodes.as(w.find("Second"), "TextButton"),
				Nodes.as(w.find("Open"), "TextButton"),
				Nodes.as(w.find("More"), "TextButton")
			expect(first.NextSelectionRight == open):toBe(true)
			expect(second.NextSelectionRight == open):toBe(true)
			expect(open.NextSelectionLeft == second):toBe(true)
			expect(more.NextSelectionLeft == open):toBe(true)
			expect(first.NextSelectionDown == second):toBe(true)
			expect(more.NextSelectionDown == first):toBe(true)
			expect(first.NextSelectionUp == more):toBe(true)
			second.Visible = false
			expect(open.NextSelectionLeft == first):toBe(true)
			expect(first.NextSelectionDown == open):toBe(true)
			open.Selectable = false
			expect(first.NextSelectionRight == more):toBe(true)
			w.stop()
		end)
		local function sections(options: EnvironmentTypes.FocusSectionOptions?)
			local w = setup(function(UI, Host)
				local shelf = UI.HStack "Shelf" {
					UI.Button "One" { label = "One" },
					UI.Button "Two" { label = "Two" },
					UI.Button "Three" { label = "Three" },
				}
				UI.focusSection(shelf, options)
				return Host.Frame "Page" {
					UI.Button "Outside" { label = "Outside" },
					shelf,
				}
			end)
			return w
		end
		case("restores the remembered item, and a preferred item wins the first entry", function()
			local w = sections({ preferred = "Two" })
			w.gui.SelectedObject = Nodes.as(w.find("Outside"), "TextButton")
			w.gui.SelectedObject = Nodes.as(w.find("Three"), "TextButton")
			expect((w.selected())):toBe("Two")
			w.gui.SelectedObject = Nodes.as(w.find("One"), "TextButton")
			w.gui.SelectedObject = Nodes.as(w.find("Outside"), "TextButton")
			w.gui.SelectedObject = Nodes.as(w.find("Three"), "TextButton")
			expect((w.selected())):toBe("One")
			w.stop()
		end)
		case("entry first lands on the first item every time; nearest leaves the engine's choice", function()
			local first = sections({ entry = "first" })
			first.gui.SelectedObject = Nodes.as(first.find("Outside"), "TextButton")
			first.gui.SelectedObject = Nodes.as(first.find("Three"), "TextButton")
			expect((first.selected())):toBe("One")
			first.gui.SelectedObject = Nodes.as(first.find("Two"), "TextButton")
			first.gui.SelectedObject = Nodes.as(first.find("Outside"), "TextButton")
			first.gui.SelectedObject = Nodes.as(first.find("Three"), "TextButton")
			expect((first.selected())):toBe("One")
			first.stop()
			local nearest = sections({ entry = "nearest", preferred = "Two" })
			nearest.gui.SelectedObject = Nodes.as(nearest.find("One"), "TextButton")
			nearest.gui.SelectedObject = Nodes.as(nearest.find("Outside"), "TextButton")
			nearest.gui.SelectedObject = Nodes.as(nearest.find("Three"), "TextButton")
			expect((nearest.selected())):toBe("Three")
			nearest.stop()
		end)
	end)

	describe("focusSection focusOnAppear and returnFocus", function()
		local case = Cases.bdd(it, "native_focus_model::focusSection focusOnAppear and returnFocus::")
		case("lands on the appearing branch and returns to the row that opened it", function()
			local open = Compose.cell(false)
			local w = setup(function(UI, Host)
				return Host.Frame "Page" {
					UI.Button "Row" { label = "Row" },
					Compose.show(open, function()
						local detail = UI.VStack "Detail" {
							UI.Button "Title" { label = "Title" },
							UI.Button "Back" { label = "Back" },
						}
						UI.focusSection(detail, { focusOnAppear = "Back", returnFocus = true })
						return detail
					end),
				}
			end)
			w.gui.SelectedObject = Nodes.as(w.find("Row"), "TextButton")
			open:set(true)
			expect((w.selected())):toBe("Back")
			open:set(false)
			expect((w.selected())):toBe("Row")
			w.stop()
		end)
		case("does not take the selection when nothing is selected (a touch or mouse player)", function()
			local open = Compose.cell(false)
			local w = setup(function(UI, Host)
				return Host.Frame "Page" {
					UI.Button "Row" { label = "Row" },
					Compose.show(open, function()
						local detail = UI.VStack "Detail" { UI.Button "Back" { label = "Back" } }
						UI.focusSection(detail, { focusOnAppear = true, returnFocus = true })
						return detail
					end),
				}
			end)
			open:set(true)
			expect((w.selected())):toBe("nil")
			open:set(false)
			expect((w.selected())):toBe("nil")
			w.stop()
		end)
		case("without the keys the selection stays where the engine left it", function()
			local open = Compose.cell(false)
			local w = setup(function(UI, Host)
				return Host.Frame "Page" {
					UI.Button "Row" { label = "Row" },
					Compose.show(open, function()
						local detail = UI.VStack "Detail" { UI.Button "Back" { label = "Back" } }
						UI.focusSection(detail)
						return detail
					end),
				}
			end)
			w.gui.SelectedObject = Nodes.as(w.find("Row"), "TextButton")
			open:set(true)
			expect((w.selected())):toBe("Row")
			w.stop()
		end)
	end)
end
