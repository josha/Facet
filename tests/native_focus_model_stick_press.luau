--!strict
local Bdd = require("@verify/src/bdd")
local Cases = require("./lib/cases")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Facet = require("../src")
	local setup = require("./native_focus_model_fixtures").setup

	describe("stick press", function()
		local case = Cases.bdd(it, "native_focus_model::stick press::")
		local function page(options: Facet.ControlOptions?)
			local pressed: { string } = {}
			local w = setup(function(UI)
				local function button(name: string, disabled: boolean?)
					return UI.Button(name) {
						label = name,
						disabled = disabled,
						onActivate = function()
							table.insert(pressed, name)
						end,
					}
				end
				return UI.Screen "Page" { button("A"), button("B"), button("Off", true) }
			end, options)
			local function select(name: string)
				w.gui.SelectedObject = Nodes.as(w.find(name), "TextButton")
			end
			local function press(): string
				table.clear(pressed)
				w.press(w.engine.types.Enum.KeyCode.ButtonL3)
				return table.concat(pressed, ",")
			end
			return w, select, press
		end
		case("a press of the left stick activates the selected control once", function()
			local w, select, press = page()
			expect((press())):toBe("")
			select("A")
			w.wait(1)
			expect((press())):toBe("A")
			select("B")
			w.wait(1)
			expect((press())):toBe("B")
			w.stop()
		end)
		case("a press that tilted the stick activates the control that was selected before the tilt", function()
			local w, select, press = page()
			select("A")
			w.wait(1)
			select("B")
			w.gui.SelectedObject = nil
			select("B")
			w.wait(0.05)
			expect((press())):toBe("A")
			expect((w.selected())):toBe("A")
			w.stop()
		end)
		case("a tilt that the game takes back leaves the control that was selected", function()
			local w, select, press = page()
			select("A")
			w.wait(1)
			select("B")
			select("A")
			w.wait(0.05)
			expect((press())):toBe("A")
			w.stop()
		end)
		case("a native button in a Facet container keeps the press for the game", function()
			local w = setup(function(UI)
				return UI.VStack "Page" { UI.Button "A" { label = "A" } }
			end)
			local native = w.engine.new("TextButton")
			native.Name = "Native"
			native.Selectable = true
			native.Parent = w.find("Page")
			w.gui.SelectedObject = Nodes.as(w.find("A"), "TextButton")
			w.wait(1)
			w.gui.SelectedObject = native
			expect(#w.press(w.engine.types.Enum.KeyCode.ButtonL3)):toBe(0)
			expect((w.selected())):toBe("Native")
			w.stop()
		end)
		case("a Composition HUD button returns the selection to the game after the press", function()
			local boosts = 0
			local w = setup(function(UI)
				return UI.Composition "Hud" {
					UI.Region "Boost" {
						zone = "bottomRight",
						rank = 1,
						UI.Button "BoostButton" {
							label = "Boost",
							onActivate = function()
								boosts += 1
							end,
						},
					},
				}
			end)
			w.gui.SelectedObject = Nodes.as(w.find("BoostButton"), "TextButton")
			w.wait(1)
			w.press(w.engine.types.Enum.KeyCode.ButtonL3)
			expect(boosts):toBe(1)
			expect((w.selected())):toBe("nil")
			w.stop()
		end)
		case("the press plays the control's own press haptic", function()
			local w, select, press = page()
			local played = 0
			local effect = w.engine.new("HapticEffect")
			w.engine.environment.fakeOn(effect, "Play", function()
				played += 1
			end)
			Nodes.as(w.find("A"), "TextButton").PressHapticEffect = effect
			select("A")
			w.wait(1)
			expect((press())):toBe("A")
			expect(played):toBe(1)
			w.stop()
		end)
		case("a disabled control ignores the press", function()
			local w, select, press = page()
			select("Off")
			w.wait(1)
			expect((press())):toBe("")
			w.stop()
		end)
		case("stickPress = false leaves the button to the game, live", function()
			local on = Facet.Compose.cell(false)
			local w, select, press = page({ stickPress = on })
			select("A")
			w.wait(1)
			expect((press())):toBe("")
			expect(#w.press(w.engine.types.Enum.KeyCode.ButtonL3)):toBe(0)
			on:set(true)
			expect((press())):toBe("A")
			w.stop()
		end)
		case("a collection row and a Toggle take the press", function()
			local rows, value = {}, Facet.Compose.cell(false)
			local w = setup(function(UI)
				return UI.Screen "Page" {
					UI.Toggle "Switch" { label = "Switch", value = value },
					UI.VirtualList "Rows" {
						from = { "one", "two" },
						key = function(item: string)
							return item
						end,
						itemSize = 40,
						onActivate = function(item: string)
							table.insert(rows, item)
						end,
						render = function()
							return UI.Text { text = "row" }
						end,
					},
				}
			end)
			local L3 = w.engine.types.Enum.KeyCode.ButtonL3
			w.gui.SelectedObject = Nodes.as(w.find("Switch"), "TextButton")
			w.press(L3)
			expect(value:peek()):toBe(true)
			local list = Nodes.as(w.find("Rows"), "ScrollingFrame")
			w.engine.environment.poke(list, "AbsoluteWindowSize", w.engine.types.Vector2.new(200, 100))
			local row: TextButton? = nil
			for _, node in list:GetDescendants() do
				if row == nil and node:IsA("TextButton") and node.Selectable then
					row = node
				end
			end
			w.gui.SelectedObject = assert(row, "no selectable row")
			w.wait(1)
			w.press(L3)
			expect(table.concat(rows, ",")):toBe("one")
			w.stop()
		end)
	end)
end
