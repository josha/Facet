--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local Facet = require("../src")
	local setup = require("./native_focus_model_fixtures").setup

	describe("Tab traversal priority and the keyboard opt-in", function()
		local case = Cases.bdd(it, "native_focus_model::Tab traversal priority and the keyboard opt-in::")
		case("only the runtime that owns selection handles a shared native Tab binding", function()
			local w = setup(function(UI)
				return UI.Screen "First" {
					UI.Button "OldA" { label = "Old A" },
					UI.Button "OldB" { label = "Old B" },
				}
			end)
			local first = Nodes.as(w.find("FacetTraversal", w.parent), "InputContext")
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(w.engine)
			local UI = Facet.controls(runtime, {
				types = w.engine.types,
				guiService = w.gui,
				inputParent = w.parent,
				services = { GuiService = w.gui, UserInputService = w.input },
			})
			local Host = Facet.host(runtime)
			local stop, screen = Nodes.mount(runtime, function()
				return Host.ScreenGui {
					UI.Button "A" { label = "A" },
					UI.Button "B" { label = "B" },
					UI.Button "C" { label = "C" },
				}
			end, w.parent, "ScreenGui")
			local contexts = {}
			for _, node in w.parent:GetChildren() do
				if node.Name == "FacetTraversal" then
					table.insert(contexts, node)
				end
			end
			expect(contexts):toHaveLength(2)
			w.gui.SelectedObject = Nodes.as(w.find("A", screen), "TextButton")
			expect(first.Enabled):toBe(false)
			w.tab()
			expect(w.selected()):toBe("B")
			w.gui.SelectedObject = Nodes.as(w.find("OldA"), "TextButton")
			expect(first.Enabled):toBe(true)
			w.tab()
			expect(w.selected()):toBe("OldB")
			stop()
			runtime:dispose()
			w.stop()
		end)
		case("keeps native buttons inside an explicit responder in its Tab scope", function()
			local w = setup(function(UI, Host)
				local panel = Host.Frame "NativeResponder" {
					Host.TextButton "NativeA" { Text = "A", Selectable = true },
					Host.TextButton "NativeB" { Text = "B", Selectable = true },
				}
				UI.responder(panel, { passive = false })
				return Host.Frame {
					panel,
					UI.Button "Outside" { label = "Outside" },
				}
			end)
			w.gui.SelectedObject = Nodes.as(w.find("NativeA"), "TextButton")
			expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(true)
			w.tab()
			expect(w.selected()):toBe("NativeB")
			w.stop()
		end)

		case("walks Tab by SelectionOrder tier, then document order within a tier", function()
			local w = setup(function(UI)
				return UI.Screen "Page" {
					UI.Button "A" { label = "A" },
					UI.Button "Late" { label = "Late", SelectionOrder = 5 },
					UI.Button "B" { label = "B" },
					UI.Button "First" { label = "First", SelectionOrder = -1 },
				}
			end)
			local names = {}
			for _ = 1, 4 do
				w.tab()
				table.insert(names, w.selected())
			end
			expect(names):toEqual({ "First", "A", "B", "Late" })
			w.tab()
			expect((w.selected())):toBe("First")
			w.stop()
		end)
		case("Tab steps once through the reserved dispatcher, the Traverse action, or both", function()
			local w = setup(function(UI)
				return UI.Screen "Page" {
					UI.Button "A" { label = "A" },
					UI.Button "B" { label = "B" },
					UI.Button "C" { label = "C" },
					UI.Button "D" { label = "D" },
					UI.Button "F" { label = "F" },
				}
			end)
			local E = w.engine.types.Enum
			local context = Nodes.as(w.find("FacetTraversal", w.parent), "InputContext")
			expect(`{context.Priority} {context.Sink}`):toBe("1500 true")
			local traverse = Nodes.as(w.find("Traverse", context), "InputAction")
			local keys = {}
			for _, binding in traverse:GetChildren() do
				table.insert(keys, Nodes.as(binding, "InputBinding").KeyCode.Name)
			end
			expect(table.concat(keys, ",")):toBe("Tab")
			local held = false
			local modifier: Enum.KeyCode? = nil
			w.engine.environment.fakeOn(w.input, "IsKeyDown", function(_: unknown, code: Enum.KeyCode): boolean
				return held and code == E.KeyCode.Tab or code == modifier
			end)
			local event = { KeyCode = E.KeyCode.Tab, UserInputType = E.UserInputType.Keyboard }
			local function down()
				held = true
				Nodes.fire(w.input.InputBegan, event, false)
			end
			local function up()
				held = false
				Nodes.fire(w.input.InputEnded, event, false)
			end
			Nodes.fire(traverse.Pressed)
			Nodes.fire(traverse.Released)
			expect((w.selected())):toBe("A")
			down()
			Nodes.fire(traverse.Pressed)
			Nodes.fire(traverse.Released)
			up()
			expect((w.selected())):toBe("B")
			held = true
			Nodes.fire(traverse.Pressed)
			Nodes.fire(w.input.InputBegan, event, false)
			up()
			Nodes.fire(traverse.Released)
			expect((w.selected())):toBe("C")
			down()
			held = false
			expect((w.selected())):toBe("D")
			Nodes.fire(traverse.Pressed)
			Nodes.fire(traverse.Released)
			expect((w.selected())):toBe("F")
			for _, name in { "LeftControl", "RightAlt", "LeftMeta" } do
				modifier = E.KeyCode:FromName(name)
				Nodes.fire(traverse.Pressed)
				Nodes.fire(traverse.Released)
				expect(`{name} {w.selected()}`):toBe(`{name} F`)
			end
			w.stop()
		end)
		case("Shift+Tab reads Shift from the Tab InputObject, not from the keyboard state", function()
			local w = setup(function(UI)
				return UI.Screen "Page" {
					UI.Button "A" { label = "A" },
					UI.Button "B" { label = "B" },
					UI.Button "C" { label = "C" },
				}
			end)
			w.engine.environment.fakeOn(w.input, "IsKeyDown", function()
				return true
			end)
			w.tab()
			expect((w.selected())):toBe("A")
			w.tab()
			expect((w.selected())):toBe("B")
			w.engine.environment.fakeOn(w.input, "IsKeyDown", function()
				return false
			end)
			w.tab(true)
			expect((w.selected())):toBe("A")
			w.tab(true)
			expect((w.selected())):toBe("C")
			w.stop()
		end)
		case("binds Tab only while a keyboard is live and keyboardNavigation is not false", function()
			local w = setup(function(UI)
				return UI.Button "A" { label = "A" }
			end)
			local context = Nodes.as(w.find("FacetTraversal", w.parent), "InputContext")
			expect(context.Enabled):toBe(true)
			w.engine.environment.poke(w.input, "KeyboardEnabled", false)
			expect(context.Enabled):toBe(false)
			w.engine.environment.poke(w.input, "KeyboardEnabled", true)
			expect(context.Enabled):toBe(true)
			w.stop()
			local off = setup(function(UI)
				return UI.Button "A" { label = "A" }
			end, { keyboardNavigation = false })
			expect(Nodes.as(off.find("FacetTraversal", off.parent), "InputContext").Enabled):toBe(false)
			off.stop()
		end)
	end)

	describe("stick entry", function()
		local case = Cases.bdd(it, "native_focus_model::stick entry::")
		case("a left-stick push enters the selection like a D-pad press; a drift does not", function()
			local w = setup(function(UI)
				return UI.Screen "Page" {
					UI.Button "A" { label = "A" },
					UI.Button "B" { label = "B" },
				}
			end)
			w.stick(0.2, -0.1)
			expect((w.selected())):toBe("nil")
			w.stick(0, -1)
			expect((w.selected())):toBe("A")
			w.stop()
		end)

		case("the D-pad enters through the selected-control fallback; FacetEntry.Enter keeps only the stick", function()
			for _, direction: "Up" | "Down" | "Left" | "Right" in { "Up", "Down", "Left", "Right" } do
				local w = setup(function(UI)
					return UI.Screen "Page" {
						UI.Button "A" { label = "A" },
						UI.Button "B" { label = "B" },
					}
				end)
				local E = w.engine.types.Enum
				local entry = Nodes.as(w.find("FacetEntry", w.parent), "InputContext")
				expect(`{entry.Priority} {entry.Sink}`):toBe("30 false")
				local enter = Nodes.as(w.find("Enter", entry), "InputAction")
				expect(enter.Type):toBe(E.InputActionType.Direction2D)
				local bound = {}
				for _, binding in enter:GetChildren() do
					table.insert(bound, Nodes.as(binding, "InputBinding").KeyCode.Name)
				end
				expect(table.concat(bound, ",")):toBe("Thumbstick1")
				local code = if direction == "Up"
					then E.KeyCode.DPadUp
					elseif direction == "Down" then E.KeyCode.DPadDown
					elseif direction == "Left" then E.KeyCode.DPadLeft
					else E.KeyCode.DPadRight
				local event = { UserInputType = E.UserInputType.Gamepad1, KeyCode = code }
				Nodes.fire(w.input.InputBegan, event, false)
				Nodes.fire(w.input.InputEnded, event, false)
				expect((w.selected())):toBe("A")
				Nodes.fire(w.input.InputBegan, event, true)
				Nodes.fire(w.input.InputEnded, event, true)
				expect((w.selected())):toBe("A")
				w.stop()
			end
		end)
		case("the D-pad enters past a stale selection whose screen is disabled", function()
			local w = setup(function(UI, Host)
				return Host.Frame {
					Host.ScreenGui {
						Name = "Gone",
						UI.Button "Old" { label = "Old" },
					},
					UI.Screen "Page" {
						UI.Button "A" { label = "A" },
					},
				}
			end)
			local E = w.engine.types.Enum
			local old = Nodes.as(w.find("Old"), "TextButton")
			w.gui.SelectedObject = old
			Nodes.as(w.find("Gone"), "ScreenGui").Enabled = false
			w.engine.environment.poke(w.gui, "SelectedObject", old)
			expect((w.selected())):toBe("Old")
			Nodes.fire(
				w.input.InputBegan,
				{ UserInputType = E.UserInputType.Gamepad1, KeyCode = E.KeyCode.DPadDown },
				true
			)
			expect((w.selected())):toBe("A")
			w.stop()
		end)
		case("the D-pad enters in a host with no input parent, where no FacetEntry exists", function()
			local w = setup(function(UI)
				return UI.Screen "Page" {
					UI.Button "A" { label = "A" },
				}
			end, nil, true)
			local E = w.engine.types.Enum
			expect(w.find("FacetEntry", w.parent)):toBeNil()
			Nodes.fire(
				w.input.InputBegan,
				{ UserInputType = E.UserInputType.Gamepad1, KeyCode = E.KeyCode.DPadDown },
				false
			)
			expect((w.selected())):toBe("A")
			w.stop()
		end)

		case("a moving stick over a resting HUD enters nothing and takes no key from the game", function()
			local w = setup(function(UI)
				return UI.Screen "Page" {
					UI.Composition "Hud" {
						UI.Region "Wallet" {
							zone = "topLeft",
							rank = 1,
							UI.Button "Shop" { label = "Shop" },
						},
					},
				}
			end, { keyboardNavigation = false })
			local E = w.engine.types.Enum
			local function made(): ({ string }, { string })
				local enabled, analog = {}, {}
				local function walk(at: Instance)
					for _, child in at:GetChildren() do
						if child:IsA("InputContext") and child.Enabled ~= false then
							table.insert(enabled, `{child.Name}:{child.Priority}:{child.Sink}`)
						elseif child:IsA("InputAction") and child.Type ~= E.InputActionType.Bool then
							table.insert(analog, child.Name)
						end
						walk(child)
					end
				end
				walk(w.parent)
				return enabled, analog
			end
			local enabled, analog = made()
			expect(table.concat(analog, ",")):toBe("Enter")
			expect(table.concat(enabled, ",")):toBe("FacetEntry:30:false")
			for frame = 1, 60 do
				w.stick(math.sin(frame / 10), -math.cos(frame / 10))
			end
			expect((w.selected())):toBe("nil")
			enabled, analog = made()
			expect(table.concat(analog, ",")):toBe("Enter")
			expect(table.concat(enabled, ",")):toBe("FacetEntry:30:false")
			w.stop()
		end)
	end)

	require("./native_focus_model_scroll_entry")(verifyHarness)

	require("./native_focus_model_responder")(verifyHarness)

	require("./native_focus_model_traversal")(verifyHarness)

	require("./native_focus_model_stick_press")(verifyHarness)
end
