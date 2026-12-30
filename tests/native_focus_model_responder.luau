--!strict

type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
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

	describe("responder: engage, resign and the gameplay guard (DK-13/DK-15)", function()
		local case =
			Cases.bdd(it, "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::")
		type Responder = EnvironmentTypes.Responder
		local function form(options: EnvironmentTypes.ResponderOptions?, controlOptions: Facet.ControlOptions?)
			local responder: Responder? = nil
			local presses: { [string]: number } = {}
			local w = setup(function(UI)
				local hud = UI.Screen "Hud" {
					UI.Button "One" {
						label = "One",
						onActivate = function()
							presses.one = (presses.one or 0) + 1
						end,
					},
					UI.Button "Two" {
						label = "Two",
						onActivate = function()
							presses.two = (presses.two or 0) + 1
						end,
					},
					UI.Button "Three" { label = "Three" },
				}
				responder = UI.responder(hud, options)
				return hud
			end, controlOptions)
			local function traversal(): boolean
				return Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled
			end
			local function guard(): boolean
				local guard = Nodes.maybe(w.find("FacetGameplayGuard", w.parent), "InputContext")
				return guard ~= nil and guard.Enabled
			end
			local function tap(hits: { Instance }, kind: string?)
				w.engine.environment.fakeOn(w.parent, "GetGuiObjectsAtPosition", function()
					return hits
				end)
				local E = w.engine.types.Enum
				Nodes.fire(w.input.InputBegan, {
					UserInputType = if kind == "touch" then E.UserInputType.Touch else E.UserInputType.MouseButton1,
					KeyCode = E.KeyCode:FromValue(0),
					Position = w.engine.types.Vector3.new(10, 10, 0),
				}, true)
			end
			return w,
				{ responder = assert(responder), presses = presses, traversal = traversal, guard = guard, tap = tap }
		end
		case("a passive surface at rest binds no Tab and no guard: the game keeps the keys", function()
			local w, formState = form()
			expect((formState.responder.state:peek())):toBe("passive")
			expect((formState.traversal())):toBe(false)
			expect((formState.guard())):toBe(false)
			local E = w.engine.types.Enum
			Nodes.fire(
				w.input.InputBegan,
				{ UserInputType = E.UserInputType.Gamepad1, KeyCode = E.KeyCode.DPadDown },
				false
			)
			expect((w.selected())):toBe("nil")
			w.stop()
		end)
		case("engage() binds Tab and the guard; the first Tab enters, resign() gives the keys back", function()
			local w, formState = form()
			formState.responder.engage()
			expect((formState.responder.state:peek())):toBe("engaged")
			expect((formState.traversal())):toBe(true)
			expect((formState.guard())):toBe(true)
			w.tab()
			expect((w.selected())):toBe("One")
			w.tab()
			expect((w.selected())):toBe("Two")
			formState.responder.resign()
			expect((formState.responder.state:peek())):toBe("passive")
			expect((w.selected())):toBe("nil")
			expect((formState.traversal())):toBe(false)
			expect((formState.guard())):toBe(false)
			w.stop()
		end)
		case("a tap on the surface engages on the tapped control; a tap outside resigns", function()
			local w, formState = form()
			formState.tap({ assert(w.find("One")) })
			expect((formState.responder.state:peek())):toBe("engaged")
			expect((w.selected())):toBe("One")
			w.tab()
			expect((w.selected())):toBe("Two")
			formState.tap({}, "touch")
			expect((formState.responder.state:peek())):toBe("passive")
			expect((w.selected())):toBe("nil")
			expect((formState.traversal())):toBe(false)
			w.stop()
		end)
		case(
			"a press outside the surface over another control resigns it through the outside-press fallback",
			function()
				local w, formState = form()
				formState.tap({ assert(w.find("Two")) })
				expect((formState.responder.state:peek())):toBe("engaged")
				expect((w.selected())):toBe("Two")
				local other = w.engine.new("TextButton")
				other.Name = "Other"
				formState.tap({ other })
				expect((formState.responder.state:peek())):toBe("passive")
				expect((w.selected())):toBe("nil")
				w.stop()
			end
		)
		case("the selection entering the surface engages it; Cancel resigns it", function()
			local w, formState = form()
			w.gui.SelectedObject = Nodes.as(w.find("Two"), "TextButton")
			expect((formState.responder.state:peek())):toBe("engaged")
			local E = w.engine.types.Enum
			expect(table.concat(w.press(E.KeyCode.ButtonB), ",")):toBe("FacetResponderCancel")
			expect((formState.responder.state:peek())):toBe("passive")
			expect((w.selected())):toBe("nil")
			w.stop()
		end)
		case(
			"Cancel is a low, non-sinking B action and an Escape dispatch: both resign only an engaged surface",
			function()
				local w, formState = form()
				local E = w.engine.types.Enum
				local cancel = Nodes.as(w.find("FacetResponderCancel", w.parent), "InputContext")
				expect(`{cancel.Priority} {cancel.Sink}`):toBe("30 false")
				local keys = {}
				for _, binding in Nodes.as(w.find("Cancel", cancel), "InputAction"):GetChildren() do
					table.insert(keys, Nodes.as(binding, "InputBinding").KeyCode.Name)
				end
				table.sort(keys)
				expect(table.concat(keys, ",")):toBe("ButtonB")
				expect(cancel.Enabled):toBe(false)
				expect(#w.press(E.KeyCode.ButtonB)):toBe(0)
				expect((formState.responder.state:peek())):toBe("passive")
				w.gui.SelectedObject = Nodes.as(w.find("One"), "TextButton")
				expect((formState.responder.state:peek())):toBe("engaged")
				expect(cancel.Enabled):toBe(true)
				w.press(E.KeyCode.ButtonA)
				expect((w.selected())):toBe("One")
				Nodes.fire(
					w.input.InputBegan,
					{ UserInputType = E.UserInputType.Keyboard, KeyCode = E.KeyCode.Escape },
					false
				)
				expect((formState.responder.state:peek())):toBe("passive")
				expect((w.selected())):toBe("nil")
				expect(cancel.Enabled):toBe(false)
				Nodes.fire(
					w.input.InputEnded,
					{ UserInputType = E.UserInputType.Keyboard, KeyCode = E.KeyCode.Escape },
					false
				)
				w.gui.SelectedObject = Nodes.as(w.find("Two"), "TextButton")
				w.press(E.KeyCode.ButtonB)
				expect((formState.responder.state:peek())):toBe("passive")
				expect((w.selected())):toBe("nil")
				w.stop()
			end
		)
		case("escapeNavigation = false leaves Escape unbound on responders while ButtonB still resigns", function()
			local w, formState = form(nil, { escapeNavigation = false })
			local E = w.engine.types.Enum
			w.gui.SelectedObject = Nodes.as(w.find("One"), "TextButton")
			expect((formState.responder.state:peek())):toBe("engaged")
			Nodes.fire(
				w.input.InputBegan,
				{ UserInputType = E.UserInputType.Keyboard, KeyCode = E.KeyCode.Escape },
				false
			)
			Nodes.fire(
				w.input.InputEnded,
				{ UserInputType = E.UserInputType.Keyboard, KeyCode = E.KeyCode.Escape },
				false
			)
			expect((formState.responder.state:peek())):toBe("engaged")
			expect((w.selected())):toBe("One")
			expect(table.concat(w.press(E.KeyCode.ButtonB), ",")):toBe("FacetResponderCancel")
			expect((formState.responder.state:peek())):toBe("passive")
			expect((w.selected())):toBe("nil")
			w.stop()
		end)
		case("a hidden engaged surface still resigns on B and on Escape, and its guard turns off", function()
			local w, formState = form()
			local E = w.engine.types.Enum
			w.gui.SelectedObject = Nodes.as(w.find("One"), "TextButton")
			expect((formState.responder.state:peek())):toBe("engaged")
			Nodes.as(w.find("Hud"), "Frame").Visible = false
			w.gui.SelectedObject = nil
			expect((formState.responder.state:peek())):toBe("engaged")
			expect((formState.guard())):toBe(true)
			expect(table.concat(w.press(E.KeyCode.ButtonB), ",")):toBe("FacetResponderCancel")
			expect((formState.responder.state:peek())):toBe("passive")
			expect((formState.guard())):toBe(false)
			formState.responder.engage()
			expect((formState.guard())):toBe(true)
			Nodes.fire(
				w.input.InputBegan,
				{ UserInputType = E.UserInputType.Keyboard, KeyCode = E.KeyCode.Escape },
				false
			)
			Nodes.fire(
				w.input.InputEnded,
				{ UserInputType = E.UserInputType.Keyboard, KeyCode = E.KeyCode.Escape },
				false
			)
			expect((formState.responder.state:peek())):toBe("passive")
			expect((formState.guard())):toBe(false)
			w.stop()
		end)
		case("a surface engaged while B is held resigns on the very next B press", function()
			local w, formState = form()
			local E = w.engine.types.Enum
			w.gui.SelectedObject = Nodes.as(w.find("Two"), "TextButton")
			expect((formState.responder.state:peek())):toBe("engaged")
			expect(table.concat(w.press(E.KeyCode.ButtonB), ",")):toBe("FacetResponderCancel")
			expect((formState.responder.state:peek())):toBe("passive")
			expect((w.selected())):toBe("nil")
			w.stop()
		end)
		case("one B press does one thing: a control's own cancel takes it before the responder resigns", function()
			local value = Compose.cell(5)
			local responder: EnvironmentTypes.Responder? = nil
			local w = setup(function(UI)
				local hud = UI.Screen "Hud" {
					UI.Slider "Volume" {
						label = "Volume",
						value = value,
						min = 0,
						max = 10,
					},
					UI.Button "Done" { label = "Done" },
				}
				responder = UI.responder(hud)
				return hud
			end)
			local E = w.engine.types.Enum
			local slider = w.find("Volume")
			while slider and not slider:GetAttribute("axis") do
				slider = slider:FindFirstChild("Volume", true)
			end
			w.gui.SelectedObject = Nodes.as(slider, "Frame")
			local surface = assert(responder)
			expect((surface.state:peek())):toBe("engaged")
			expect(table.concat(w.press(E.KeyCode.ButtonB), ",")):toBe("FacetCancel")
			expect((surface.state:peek())):toBe("engaged")
			expect(w.gui.SelectedObject):toBe(slider)
			w.gui.SelectedObject = Nodes.as(w.find("Done"), "TextButton")
			expect(table.concat(w.press(E.KeyCode.ButtonB), ",")):toBe("FacetResponderCancel")
			expect((surface.state:peek())):toBe("passive")
			expect((w.selected())):toBe("nil")
			w.stop()
		end)

		case("resignOnActivate gives the selection back to the game after an A press on a button", function()
			local E
			for _, wanted in { false, true } do
				local w, formState = form(if wanted then { resignOnActivate = true } else nil)
				E = w.engine.types.Enum
				w.gui.SelectedObject = Nodes.as(w.find("Two"), "TextButton")
				Nodes.fire(Nodes.as(w.find("Two"), "TextButton").Activated, {
					UserInputType = E.UserInputType.Gamepad1,
					KeyCode = E.KeyCode.ButtonX,
					UserInputState = E.UserInputState.End,
				}, 0)
				expect((w.selected())):toBe("Two")
				Nodes.fire(Nodes.as(w.find("Two"), "TextButton").Activated, {
					UserInputType = E.UserInputType.Gamepad1,
					KeyCode = E.KeyCode.ButtonA,
					UserInputState = E.UserInputState.End,
				}, 0)
				expect((w.selected())):toBe(if wanted then "nil" else "Two")
				expect((formState.responder.state:peek())):toBe(if wanted then "passive" else "engaged")
				w.stop()
			end
		end)
		case(
			"resignOnActivate follows Activated on buttons added later, by ButtonA, on the selected button only",
			function()
				local w, formState = form({ resignOnActivate = true })
				local E = w.engine.types.Enum
				local pad = {
					UserInputType = E.UserInputType.Gamepad1,
					KeyCode = E.KeyCode.ButtonA,
					UserInputState = E.UserInputState.End,
				}
				local late = w.engine.new("TextButton")
				late.Name = "Late"
				late.Selectable = true
				late.Parent = w.find("Hud")
				w.gui.SelectedObject = late
				expect((formState.responder.state:peek())):toBe("engaged")
				Nodes.fire(Nodes.as(w.find("One"), "TextButton").Activated, pad, 0)
				expect((w.selected())):toBe("Late")
				Nodes.fire(late.Activated, {
					UserInputType = E.UserInputType.MouseButton1,
					KeyCode = E.KeyCode:FromValue(0),
					UserInputState = E.UserInputState.End,
				}, 0)
				expect((w.selected())):toBe("Late")
				Nodes.fire(late.Activated, pad, 0)
				expect((w.selected())):toBe("nil")
				expect((formState.responder.state:peek())):toBe("passive")
				w.stop()
			end
		)
		case("a Composition HUD button returns the selection to the game after A", function()
			local boosts = 0
			local w = setup(function(UI)
				return UI.Composition "Hud" {
					UI.Region "Boost" {
						zone = "bottomRight",
						rank = 1,
						UI.Button "Boost" {
							label = "Boost",
							onActivate = function()
								boosts += 1
							end,
						},
					},
				}
			end)
			local E = w.engine.types.Enum
			local at = w.find("Boost", w.find("Hud"))
			while at and not at:IsA("GuiButton") do
				at = at:FindFirstChild("Boost", true)
			end
			local boost = Nodes.as(at, "TextButton")
			w.gui.SelectedObject = boost
			Nodes.fire(boost.Activated, {
				UserInputType = E.UserInputType.Gamepad1,
				KeyCode = E.KeyCode.ButtonA,
				UserInputState = E.UserInputState.End,
			}, 0)
			expect(w.gui.SelectedObject):toBeNil()
			w.stop()
		end)

		case("gameplayGuard = false binds neither the guard nor Space on its buttons", function()
			local w, formState = form({ gameplayGuard = false })
			formState.responder.engage()
			expect((formState.guard())):toBe(false)
			w.gui.SelectedObject = Nodes.as(w.find("One"), "TextButton")
			expect((w.activateKeys())):toEqual({ "Return" })
			w.stop()
		end)
	end)

	describe("a passive HUD (Composition)", function()
		local case = Cases.bdd(it, "native_focus_model::a passive HUD (Composition)::")
		local function hud(passive: boolean?)
			return setup(function(UI)
				return UI.Screen "Page" {
					UI.Composition "Hud" {
						passive = passive,
						UI.Region "Wallet" {
							zone = "topLeft",
							rank = 1,
							UI.Button "Shop" { label = "Shop" },
						},
					},
				}
			end)
		end
		case("engageOnPress = false: a tap on the surface leaves it at rest and selects nothing", function()
			local state = function(): string
				return "none"
			end
			local w = setup(function(UI)
				local surface = UI.Screen "Hud" {
					UI.Button "One" { label = "One" },
					UI.Button "Two" { label = "Two" },
				}
				local responder = UI.responder(surface, { engageOnPress = false })
				state = function(): string
					return responder.state:peek()
				end
				return surface
			end)
			w.engine.environment.fakeOn(w.parent, "GetGuiObjectsAtPosition", function()
				return { w.find("One") }
			end)
			local E = w.engine.types.Enum
			Nodes.fire(w.input.InputBegan, {
				UserInputType = E.UserInputType.MouseButton1,
				KeyCode = E.KeyCode:FromValue(0),
				Position = w.engine.types.Vector3.new(10, 10, 0),
			}, true)
			expect(state()):toBe("passive")
			expect((w.selected())):toBe("nil")
			w.gui.SelectedObject = Nodes.as(w.find("One"), "TextButton")
			expect(state()):toBe("engaged")
			w.engine.environment.fakeOn(w.parent, "GetGuiObjectsAtPosition", function()
				return { w.find("Two") }
			end)
			Nodes.fire(w.input.InputBegan, {
				UserInputType = E.UserInputType.MouseButton1,
				KeyCode = E.KeyCode:FromValue(0),
				Position = w.engine.types.Vector3.new(10, 10, 0),
			}, true)
			expect((w.selected())):toBe("Two")
			w.stop()
		end)
		case("the movement stick and the D-pad drive the game: neither enters a Composition HUD", function()
			local w = hud()
			local E = w.engine.types.Enum
			Nodes.fire(
				w.input.InputBegan,
				{ UserInputType = E.UserInputType.Gamepad1, KeyCode = E.KeyCode.DPadDown },
				false
			)
			expect((w.selected())):toBe("nil")
			w.stick(0, -1)
			expect((w.selected())):toBe("nil")
			expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(false)
			w.stop()
		end)
		case("passive = false makes a Composition an ordinary screen the D-pad enters", function()
			local w = hud(false)
			local E = w.engine.types.Enum
			Nodes.fire(
				w.input.InputBegan,
				{ UserInputType = E.UserInputType.Gamepad1, KeyCode = E.KeyCode.DPadDown },
				false
			)
			expect((w.selected())):toBe("Shop")
			w.stop()
		end)
		case("a resting HUD beside an always-engaged screen keeps Tab, and the D-pad enters that screen", function()
			local w = setup(function(UI)
				local page = UI.Screen "Page" {
					UI.Composition "Hud" {
						UI.Region "Wallet" { zone = "topLeft", rank = 1, UI.Button "Shop" { label = "Shop" } },
					},
					UI.Button "Play" { label = "Play" },
				}
				UI.responder(page, { passive = false })
				return page
			end)
			expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(true)
			local E = w.engine.types.Enum
			Nodes.fire(
				w.input.InputBegan,
				{ UserInputType = E.UserInputType.Gamepad1, KeyCode = E.KeyCode.DPadDown },
				false
			)
			expect((w.selected())):toBe("Play")
			w.stop()
		end)
		case("the game puts the selection in a Composition HUD; Space still reaches the game", function()
			local w = hud()
			w.gui.SelectedObject = Nodes.as(w.find("Shop"), "TextButton")
			expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(true)
			expect((w.activateKeys())):toEqual({ "Return" })
			local guard = Nodes.maybe(w.find("FacetGameplayGuard", w.parent), "UIStroke")
			expect(guard == nil or not guard.Enabled):toBe(true)
			w.stop()
		end)
	end)
end
