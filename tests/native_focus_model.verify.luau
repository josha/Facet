--!strict
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local Roblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

	local Facet = require("../src")
	local EnvironmentTypes = require("../src/ui/environment_types")
	local engineLib = require("./lib/native_engine")
	local Compose: ComposeModule = Facet.Compose

	local function setup(
		build: (Facet.Controls, RobloxHost) -> Facet.Child,
		options: Facet.ControlOptions?,
		withoutInputParent: boolean?
	)
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local gui = engine.new("GuiService")
		local input = engine.new("UserInputService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		engine.environment.fakeOn(input, "IsKeyDown", function()
			return false
		end)
		engine.environment.poke(input, "KeyboardEnabled", true)
		local parent = engine.new("Folder")
		local config: ControlOptions = {
			types = engine.types,
			guiService = gui,
			inputParent = parent,
			services = { GuiService = gui, UserInputService = input },
		}
		Nodes.merge(config, options)
		if withoutInputParent then
			config.inputParent = nil
		end
		local UI = Facet.controls(runtime, config)
		local Host = Facet.host(runtime)
		local stop, screen = Nodes.mount(runtime, function()
			return Host.ScreenGui { build(UI, Host) }
		end, parent, "ScreenGui")
		local world = { engine = engine, runtime = runtime, gui = gui, input = input, screen = screen, parent = parent }
		function world.find(name: string, root: Instance?): Instance?
			return Nodes.find(root or screen, name)
		end
		function world.tab(shift: boolean?)
			local E = engine.types.Enum
			local event = {
				KeyCode = E.KeyCode.Tab,
				UserInputType = E.UserInputType.Keyboard,
				IsModifierKeyDown = function(_: unknown, modifier: Enum.ModifierKey): boolean
					return shift == true and modifier == E.ModifierKey.Shift
				end,
			}
			Nodes.fire(input.InputBegan, event, false)
			Nodes.fire(input.InputEnded, event, false)
		end
		function world.stick(x: number, y: number)
			Nodes.fire(
				Nodes.as(world.find("Enter", world.find("FacetEntry", parent)), "InputAction").StateChanged,
				engine.types.Vector2.new(x, y)
			)
		end
		function world.press(key: Enum.KeyCode): { string }
			local contexts = {}
			local function walk(at: Instance)
				for _, child in at:GetChildren() do
					if child:IsA("InputContext") then
						table.insert(contexts, child)
					else
						walk(child)
					end
				end
			end
			walk(parent)
			table.sort(contexts, function(a: InputContext, b: InputContext): boolean
				return a.Priority > b.Priority
			end)
			local hits: { InputAction } = {}
			for _, context in contexts do
				if context.Enabled then
					local took = false
					for _, action in context:GetChildren() do
						if action:IsA("InputAction") and action.Enabled then
							for _, binding in action:GetChildren() do
								if binding:IsA("InputBinding") and binding.KeyCode == key then
									table.insert(hits, action)
									took = true
									break
								end
							end
						end
					end
					if took and context.Sink then
						break
					end
				end
			end
			local names = {}
			for _, action in hits do
				local owner = action.Parent
				table.insert(names, if owner then owner.Name else action.Name)
				engine.environment.fire(Roblox.assertInstance(action), "Pressed")
			end
			for _, action in hits do
				engine.environment.fire(Roblox.assertInstance(action), "Released")
			end
			return names
		end
		function world.selected(): string
			return if gui.SelectedObject then gui.SelectedObject.Name else "nil"
		end
		function world.activateKeys(): { string }
			local keys = {}
			local context = Nodes.as(world.find("FacetActivate", parent), "InputContext")
			if context and context.Enabled then
				for _, binding in Nodes.as(context:FindFirstChild("Activate"), "InputAction"):GetChildren() do
					table.insert(keys, Nodes.as(binding, "InputBinding").KeyCode.Name)
				end
			end
			table.sort(keys)
			return keys
		end
		function world.stop()
			stop()
			runtime:dispose()
		end
		return world
	end

	describe("Tab traversal priority and the keyboard opt-in", function()
		it("only the runtime that owns selection handles a shared native Tab binding", {
			id = "native_focus_model::Tab traversal priority and the keyboard opt-in::only the runtime that owns selection handles a shared native Tab binding",
			run = function()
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
			end,
		})
		it("keeps native buttons inside an explicit responder in its Tab scope", {
			id = "native_focus_model::Tab traversal priority and the keyboard opt-in::keeps native buttons inside an explicit responder in its Tab scope",
			run = function()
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
			end,
		})

		it("walks Tab by SelectionOrder tier, then document order within a tier", {
			id = "native_focus_model::Tab traversal priority and the keyboard opt-in::walks Tab by SelectionOrder tier, then document order within a tier",
			run = function()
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
			end,
		})
		it("Tab steps once through the reserved dispatcher, the Traverse action, or both", {
			id = "native_focus_model::Tab traversal priority and the keyboard opt-in::Tab steps once through the reserved dispatcher, the Traverse action, or both",
			run = function()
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
			end,
		})
		it("Shift+Tab reads Shift from the Tab InputObject, not from the keyboard state", {
			id = "native_focus_model::Tab traversal priority and the keyboard opt-in::Shift+Tab reads Shift from the Tab InputObject, not from the keyboard state",
			run = function()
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
			end,
		})
		it("binds Tab only while a keyboard is live and keyboardNavigation is not false", {
			id = "native_focus_model::Tab traversal priority and the keyboard opt-in::binds Tab only while a keyboard is live and keyboardNavigation is not false",
			run = function()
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
			end,
		})
	end)

	describe("stick entry", function()
		it("a left-stick push enters the selection like a D-pad press; a drift does not", {
			id = "native_focus_model::stick entry::a left-stick push enters the selection like a D-pad press; a drift does not",
			run = function()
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
			end,
		})

		it("the D-pad enters through the selected-control fallback; FacetEntry.Enter keeps only the stick", {
			id = "native_focus_model::stick entry::the D-pad enters through the selected-control fallback; FacetEntry.Enter keeps only the stick",
			run = function()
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
			end,
		})
		it("the D-pad enters past a stale selection whose screen is disabled", {
			id = "native_focus_model::stick entry::the D-pad enters past a stale selection whose screen is disabled",
			run = function()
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
			end,
		})
		it("the D-pad enters in a host with no input parent, where no FacetEntry exists", {
			id = "native_focus_model::stick entry::the D-pad enters in a host with no input parent, where no FacetEntry exists",
			run = function()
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
			end,
		})

		it("a moving stick over a resting HUD enters nothing and takes no key from the game", {
			id = "native_focus_model::stick entry::a moving stick over a resting HUD enters nothing and takes no key from the game",
			run = function()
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
			end,
		})
	end)

	describe("scroll entry", function()
		it("settles when a pager enters a page whose scroller holds nothing selectable", {
			id = "native_focus_model::scroll entry::settles when a pager enters a page whose scroller holds nothing selectable",
			run = function()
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
			end,
		})
		it("a pager page with nothing selectable still lets the player turn pages and leave", {
			id = "native_focus_model::scroll entry::a pager page with nothing selectable still lets the player turn pages and leave",
			run = function()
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
			end,
		})
		it("Tab walks through a pager whose page is a text-only scroller and on to the next control", {
			id = "native_focus_model::scroll entry::Tab walks through a pager whose page is a text-only scroller and on to the next control",
			run = function()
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
			end,
		})
		it("forwards a scrolling frame selected during a non-interactable presentation once the presentation ends", {
			id = "native_focus_model::scroll entry::forwards a scrolling frame selected during a non-interactable presentation once the presentation ends",
			run = function()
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
			end,
		})
	end)

	describe("leaving the gamepad", function()
		it("drops a pad selection when the preferred input leaves the gamepad, so the engine cannot eat typed WASD", {
			id = "native_focus_model::leaving the gamepad::drops a pad selection when the preferred input leaves the gamepad, so the engine cannot eat typed WASD",
			run = function()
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
			end,
		})

		it("keeps a first Tab that lands before the preferred input leaves the gamepad", {
			id = "native_focus_model::leaving the gamepad::keeps a first Tab that lands before the preferred input leaves the gamepad",
			run = function()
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
			end,
		})

		it("drops a selection from before the first press too, but keeps one made after a pointer was used", {
			id = "native_focus_model::leaving the gamepad::drops a selection from before the first press too, but keeps one made after a pointer was used",
			run = function()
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
			end,
		})

		it("leaves a game's own pad selection outside Facet alone", {
			id = "native_focus_model::leaving the gamepad::leaves a game's own pad selection outside Facet alone",
			run = function()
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
			end,
		})
	end)

	describe("focusSection entry rules", function()
		it("restores native neighbours when the list changes or its panel hides", {
			id = "native_focus_model::focusSection entry rules::restores native neighbours when the list changes or its panel hides",
			run = function()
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
			end,
		})
		it("links rows to the first action and returns to the preferred row", {
			id = "native_focus_model::focusSection entry rules::links rows to the first action and returns to the preferred row",
			run = function()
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
			end,
		})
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
		it("restores the remembered item, and a preferred item wins the first entry", {
			id = "native_focus_model::focusSection entry rules::restores the remembered item, and a preferred item wins the first entry",
			run = function()
				local w = sections({ preferred = "Two" })
				w.gui.SelectedObject = Nodes.as(w.find("Outside"), "TextButton")
				w.gui.SelectedObject = Nodes.as(w.find("Three"), "TextButton")
				expect((w.selected())):toBe("Two")
				w.gui.SelectedObject = Nodes.as(w.find("One"), "TextButton")
				w.gui.SelectedObject = Nodes.as(w.find("Outside"), "TextButton")
				w.gui.SelectedObject = Nodes.as(w.find("Three"), "TextButton")
				expect((w.selected())):toBe("One")
				w.stop()
			end,
		})
		it("entry first lands on the first item every time; nearest leaves the engine's choice", {
			id = "native_focus_model::focusSection entry rules::entry first lands on the first item every time; nearest leaves the engine's choice",
			run = function()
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
			end,
		})
	end)

	describe("focusSection focusOnAppear and returnFocus", function()
		it("lands on the appearing branch and returns to the row that opened it", {
			id = "native_focus_model::focusSection focusOnAppear and returnFocus::lands on the appearing branch and returns to the row that opened it",
			run = function()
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
			end,
		})
		it("does not take the selection when nothing is selected (a touch or mouse player)", {
			id = "native_focus_model::focusSection focusOnAppear and returnFocus::does not take the selection when nothing is selected (a touch or mouse player)",
			run = function()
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
			end,
		})
		it("without the keys the selection stays where the engine left it", {
			id = "native_focus_model::focusSection focusOnAppear and returnFocus::without the keys the selection stays where the engine left it",
			run = function()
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
			end,
		})
	end)

	describe("responder: engage, resign and the gameplay guard (DK-13/DK-15)", function()
		type Responder = typeof(((nil :: never) :: FacetControls).responder(nil :: never))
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
		it("a passive surface at rest binds no Tab and no guard: the game keeps the keys", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::a passive surface at rest binds no Tab and no guard: the game keeps the keys",
			run = function()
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
			end,
		})
		it("engage() binds Tab and the guard; the first Tab enters, resign() gives the keys back", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::engage() binds Tab and the guard; the first Tab enters, resign() gives the keys back",
			run = function()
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
			end,
		})
		it("a tap on the surface engages on the tapped control; a tap outside resigns", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::a tap on the surface engages on the tapped control; a tap outside resigns",
			run = function()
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
			end,
		})
		it("a press outside the surface over another control resigns it through the outside-press fallback", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::a press outside the surface over another control resigns it through the outside-press fallback",
			run = function()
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
			end,
		})
		it("the selection entering the surface engages it; Cancel resigns it", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::the selection entering the surface engages it; Cancel resigns it",
			run = function()
				local w, formState = form()
				w.gui.SelectedObject = Nodes.as(w.find("Two"), "TextButton")
				expect((formState.responder.state:peek())):toBe("engaged")
				local E = w.engine.types.Enum
				expect(table.concat(w.press(E.KeyCode.ButtonB), ",")):toBe("FacetResponderCancel")
				expect((formState.responder.state:peek())):toBe("passive")
				expect((w.selected())):toBe("nil")
				w.stop()
			end,
		})
		it("Cancel is a low, non-sinking B action and an Escape dispatch: both resign only an engaged surface", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::Cancel is a low, non-sinking B action and an Escape dispatch: both resign only an engaged surface",
			run = function()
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
			end,
		})
		it("escapeNavigation = false leaves Escape unbound on responders while ButtonB still resigns", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::escapeNavigation = false leaves Escape unbound on responders while ButtonB still resigns",
			run = function()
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
			end,
		})
		it("a hidden engaged surface still resigns on B and on Escape, and its guard turns off", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::a hidden engaged surface still resigns on B and on Escape, and its guard turns off",
			run = function()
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
			end,
		})
		it("a surface engaged while B is held resigns on the very next B press", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::a surface engaged while B is held resigns on the very next B press",
			run = function()
				local w, formState = form()
				local E = w.engine.types.Enum
				w.gui.SelectedObject = Nodes.as(w.find("Two"), "TextButton")
				expect((formState.responder.state:peek())):toBe("engaged")
				expect(table.concat(w.press(E.KeyCode.ButtonB), ",")):toBe("FacetResponderCancel")
				expect((formState.responder.state:peek())):toBe("passive")
				expect((w.selected())):toBe("nil")
				w.stop()
			end,
		})
		it("one B press does one thing: a control's own cancel takes it before the responder resigns", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::one B press does one thing: a control's own cancel takes it before the responder resigns",
			run = function()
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
			end,
		})

		it("resignOnActivate gives the selection back to the game after an A press on a button", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::resignOnActivate gives the selection back to the game after an A press on a button",
			run = function()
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
			end,
		})
		it("resignOnActivate follows Activated on buttons added later, by ButtonA, on the selected button only", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::resignOnActivate follows Activated on buttons added later, by ButtonA, on the selected button only",
			run = function()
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
			end,
		})
		it("a Composition HUD button returns the selection to the game after A", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::a Composition HUD button returns the selection to the game after A",
			run = function()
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
			end,
		})

		it("gameplayGuard = false binds neither the guard nor Space on its buttons", {
			id = "native_focus_model::responder: engage, resign and the gameplay guard (DK-13/DK-15)::gameplayGuard = false binds neither the guard nor Space on its buttons",
			run = function()
				local w, formState = form({ gameplayGuard = false })
				formState.responder.engage()
				expect((formState.guard())):toBe(false)
				w.gui.SelectedObject = Nodes.as(w.find("One"), "TextButton")
				expect((w.activateKeys())):toEqual({ "Return" })
				w.stop()
			end,
		})
	end)

	describe("a passive HUD (Composition)", function()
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
		it("engageOnPress = false: a tap on the surface leaves it at rest and selects nothing", {
			id = "native_focus_model::a passive HUD (Composition)::engageOnPress = false: a tap on the surface leaves it at rest and selects nothing",
			run = function()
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
			end,
		})
		it("the movement stick and the D-pad drive the game: neither enters a Composition HUD", {
			id = "native_focus_model::a passive HUD (Composition)::the movement stick and the D-pad drive the game: neither enters a Composition HUD",
			run = function()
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
			end,
		})
		it("passive = false makes a Composition an ordinary screen the D-pad enters", {
			id = "native_focus_model::a passive HUD (Composition)::passive = false makes a Composition an ordinary screen the D-pad enters",
			run = function()
				local w = hud(false)
				local E = w.engine.types.Enum
				Nodes.fire(
					w.input.InputBegan,
					{ UserInputType = E.UserInputType.Gamepad1, KeyCode = E.KeyCode.DPadDown },
					false
				)
				expect((w.selected())):toBe("Shop")
				w.stop()
			end,
		})
		it("a resting HUD beside an always-engaged screen keeps Tab, and the D-pad enters that screen", {
			id = "native_focus_model::a passive HUD (Composition)::a resting HUD beside an always-engaged screen keeps Tab, and the D-pad enters that screen",
			run = function()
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
			end,
		})
		it("the game puts the selection in a Composition HUD; Space still reaches the game", {
			id = "native_focus_model::a passive HUD (Composition)::the game puts the selection in a Composition HUD; Space still reaches the game",
			run = function()
				local w = hud()
				w.gui.SelectedObject = Nodes.as(w.find("Shop"), "TextButton")
				expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(true)
				expect((w.activateKeys())):toEqual({ "Return" })
				local guard = Nodes.maybe(w.find("FacetGameplayGuard", w.parent), "UIStroke")
				expect(guard == nil or not guard.Enabled):toBe(true)
				w.stop()
			end,
		})
	end)

	describe("traversalWrap (DK-3)", function()
		it("traversalWrap = false stops Tab at the last control and Shift+Tab at the first", {
			id = "native_focus_model::traversalWrap (DK-3)::traversalWrap = false stops Tab at the last control and Shift+Tab at the first",
			run = function()
				local w = setup(function(UI)
					local page = UI.Screen "Page" {
						UI.Button "A" { label = "A" },
						UI.Button "B" { label = "B" },
					}
					UI.responder(page, { passive = false, traversalWrap = false })
					return page
				end)
				w.tab()
				w.tab()
				expect((w.selected())):toBe("B")
				w.tab()
				expect((w.selected())):toBe("B")
				w.tab(true)
				expect((w.selected())):toBe("A")
				w.tab(true)
				expect((w.selected())):toBe("A")
				w.stop()
			end,
		})
	end)

	describe("keyboardNavigation = false", function()
		it("binds no Tab and no Space; Return still activates", {
			id = "native_focus_model::keyboardNavigation = false::binds no Tab and no Space; Return still activates",
			run = function()
				local w = setup(function(UI)
					return UI.Screen "Page" { UI.Button "A" { label = "A" } }
				end, { keyboardNavigation = false })
				w.gui.SelectedObject = Nodes.as(w.find("A"), "TextButton")
				expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(false)
				expect((w.activateKeys())):toEqual({ "Return" })
				w.stop()
			end,
		})
		it("true (and the default) binds Tab, and Space next to Return on a selected Button", {
			id = "native_focus_model::keyboardNavigation = false::true (and the default) binds Tab, and Space next to Return on a selected Button",
			run = function()
				local options: { Facet.ControlOptions } = { {}, { keyboardNavigation = true } }
				for _, options in options do
					local w = setup(function(UI)
						return UI.Screen "Page" { UI.Button "A" { label = "A" } }
					end, options)
					expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(true)
					w.gui.SelectedObject = Nodes.as(w.find("A"), "TextButton")
					expect((w.activateKeys())):toEqual({ "Return", "Space" })
					w.stop()
				end
			end,
		})
	end)
end
