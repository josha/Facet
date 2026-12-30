--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local Compose = require("../src/vendor/compose/src/core")
	local engines = require("./lib/native_engine")
	local play = require("./native_navigation_fixtures").play
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	it("overlay indicators reserve their row at the bottom of each page", function()
		local chosen = Compose.cell("one")
		local function build(reserve: boolean?)
			return setup(function(UI: FacetControls)
				return UI.PageView {
					selection = chosen,
					pages = {
						{ id = "one", content = UI.Text { text = "One" } },
						{ id = "two", content = UI.Text { text = "Two" } },
					},
					indicatorPlacement = "overlay",
					indicatorInset = reserve,
					controls = false,
					summary = false,
				}
			end)
		end
		local world = build(nil)
		local V2 = world.engine.types.Vector2
		world.engine.environment.poke(assert(find(world.screen, "Indicators")), "AbsoluteSize", V2.new(48, 44))
		world.settle()
		local pages = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
		for _, id in { "one", "two" } do
			local room = Nodes.as(Nodes.as(find(pages, id), "Frame"):FindFirstChild("IndicatorInset", true), "Frame")
			expect(room.Size.Y.Scale):toBe(1)
			expect(room.Size.Y.Offset):toBe(-44)
			expect(room.ClipsDescendants):toBe(true)
		end
		world.stop()
		local flat = build(false)
		flat.engine.environment.poke(assert(find(flat.screen, "Indicators")), "AbsoluteSize", V2.new(48, 44))
		flat.settle()
		expect(find(find(flat.screen, "Pages"), "IndicatorInset")):toBe(nil)
		flat.stop()
	end)

	it("a hugging PageView adds the overlay indicator row to its tallest page", function()
		local chosen = Compose.cell("one")
		local world = setup(function(UI: FacetControls, _host: RobloxHost, engine: engines.Engine)
			return UI.PageView {
				selection = chosen,
				AutomaticSize = engine.types.Enum.AutomaticSize.Y,
				pages = {
					{ id = "one", content = UI.Text "Short" { text = "One" } },
					{ id = "two", content = UI.Text "Tall" { text = "Two" } },
				},
				indicatorPlacement = "overlay",
				controls = false,
				summary = false,
			}
		end)
		local V2 = world.engine.types.Vector2
		world.engine.environment.poke(assert(find(world.screen, "Short")), "AbsoluteSize", V2.new(320, 60))
		world.engine.environment.poke(assert(find(world.screen, "Tall")), "AbsoluteSize", V2.new(320, 120))
		world.engine.environment.poke(assert(find(world.screen, "Indicators")), "AbsoluteSize", V2.new(48, 44))
		world.settle()
		local pages, dots =
			Nodes.as(find(world.screen, "Pages"), "ScrollingFrame"), Nodes.as(find(world.screen, "Indicators"), "Frame")
		expect(pages.Size.Y.Offset):toBe(164)
		expect(dots.Position.Y.Offset):toBe(164)
		world.stop()
	end)

	it("warns once when a page is taller than the space the PageView gives it", function()
		local env = require("./lib/fenv")(require("../src/ui/nav_page_view"))
		local warnings: { string } = {}
		env.warn = function(message: string)
			table.insert(warnings, message)
		end
		local ok, failure = pcall(function()
			local chosen = Compose.cell("quests")
			local world = setup(function(UI: FacetControls)
				return UI.PageView "Rewards" {
					selection = chosen,
					pages = {
						{ id = "quests", content = UI.Text "Quests" { text = "Win a game" } },
						{ id = "shop", content = UI.Text "Shop" { text = "Shop" } },
					},
					indicatorPlacement = "overlay",
					controls = false,
					summary = false,
				}
			end)
			local V2 = world.engine.types.Vector2
			world.engine.environment.poke(assert(find(world.screen, "Indicators")), "AbsoluteSize", V2.new(48, 44))
			for _, body in { "Quests", "Shop" } do
				world.engine.environment.poke(
					assert(Nodes.as(find(world.screen, body), "TextLabel").Parent),
					"AbsoluteSize",
					V2.new(320, 116)
				)
			end
			world.engine.environment.poke(assert(find(world.screen, "Quests")), "AbsoluteSize", V2.new(320, 110))
			world.engine.environment.poke(assert(find(world.screen, "Shop")), "AbsoluteSize", V2.new(320, 40))
			play(world.engine, 2)
			expect(#warnings):toBe(0)
			world.engine.environment.poke(assert(find(world.screen, "Quests")), "AbsoluteSize", V2.new(320, 150))
			play(world.engine, 2)
			expect(#warnings):toBe(1)
			expect(string.find(warnings[1], "PageView 'Rewards': page 'quests' needs 150", 1, true) ~= nil):toBe(true)
			expect(string.find(warnings[1], "has 116", 1, true) ~= nil):toBe(true)
			world.engine.environment.poke(assert(find(world.screen, "Quests")), "AbsoluteSize", V2.new(320, 155))
			play(world.engine, 2)
			expect(#warnings):toBe(1)
			world.stop()
		end)
		env.warn = nil
		if not ok then
			error(failure, 0)
		end
	end)

	it("keyboard paging keeps focus on pages without an interactive child", function()
		local chosen = Compose.cell("one")
		local world = setup(function(UI: FacetControls)
			return UI.PageView {
				selection = chosen,
				pages = {
					{ id = "one", content = UI.Button "FirstCard" { label = "First" } },
					{ id = "two", content = UI.Text { text = "Read this tip" } },
					{ id = "three", content = UI.Button "LastCard" { label = "Last" } },
				},
			}
		end)
		local pages, V2, E =
			Nodes.as(find(world.screen, "Pages"), "ScrollingFrame"), world.engine.types.Vector2, world.engine.types.Enum
		world.engine.environment.poke(pages, "AbsoluteWindowSize", V2.new(320, 160))
		world.engine.environment.poke(pages, "AbsoluteCanvasSize", V2.new(960, 160))
		world.gui.SelectedObject = Nodes.as(find(world.screen, "FirstCard"), "TextButton")
		for index = 1, 2 do
			local input = world.engine.new("InputObject")
			world.engine.environment.poke(input, "KeyCode", E.KeyCode.Right)
			world.engine.environment.poke(input, "UserInputType", E.UserInputType.Keyboard)
			world.engine.environment.fire(world.input, "InputBegan", input)
			world.engine.environment.fire(world.input, "InputEnded", input)
			expect(chosen:peek()):toBe(if index == 1 then "two" else "three")
			expect(assert(world.gui.SelectedObject).Name):toBe(if index == 1 then "two" else "LastCard")
		end
		world.stop()
	end)

	case("PageView owns automatic advance and restarts after input and pauses", function()
		local chosen = Compose.cell("one")
		local seconds = Compose.cell<<number?>>(20)
		local wheel = Compose.cell(false)
		local world = setup(function(UI: FacetControls)
			local function page(): Instance
				return UI.Text { text = "Card" }
			end
			local tabs: { Navigation.Tab } = {
				{ id = "one", content = page },
				{ id = "two", content = page },
			}
			local props: NavigationProps.PageViewSpec = {
				selection = chosen,
				pages = tabs,
				autoAdvanceSeconds = seconds,
				scrollWheel = wheel,
			}
			return UI.PageView "TimedCards"(props)
		end)
		local viewport = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
		expect(viewport.ScrollingEnabled):toBe(false)
		wheel:set(true)
		expect(viewport.ScrollingEnabled):toBe(true)
		wheel:set(false)
		expect(viewport.ScrollingEnabled):toBe(false)
		world.engine.heartbeat:Fire(19)
		expect(chosen:peek()):toBe("one")
		world.engine.heartbeat:Fire(1)
		expect(chosen:peek()):toBe("two")
		chosen:set("one")
		world.engine.heartbeat:Fire(19)
		expect(chosen:peek()):toBe("one")
		local pages = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
		Nodes.fire(pages.MouseEnter, 0, 0)
		world.engine.heartbeat:Fire(30)
		expect(chosen:peek()):toBe("one")
		Nodes.fire(pages.MouseLeave, 0, 0)
		world.engine.heartbeat:Fire(20)
		expect(chosen:peek()):toBe("two")
		seconds:set(nil)
		world.engine.heartbeat:Fire(60)
		expect(chosen:peek()):toBe("two")
		seconds:set(20)
		world.engine.heartbeat:Fire(20)
		expect(chosen:peek()):toBe("one")
		world.stop()
		world.engine.heartbeat:Fire(60)
		expect(chosen:peek()):toBe("one")
	end)

	it("PageView restores a retained selection without animation when its ancestor returns", function()
		local shown = Compose.cell(true)
		local chosen = Compose.cell("two")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local function page(): Instance
				return UI.Text { text = "Card" }
			end
			return Host.Frame "Retained" {
				Visible = shown,
				UI.PageView {
					selection = chosen,
					pages = { { id = "one", content = page }, { id = "two", content = page } },
				},
			}
		end)
		local pages = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
		world.engine.environment.poke(pages, "AbsoluteWindowSize", world.engine.types.Vector2.new(320, 160))
		world.engine.environment.poke(pages, "AbsoluteCanvasSize", world.engine.types.Vector2.new(640, 160))
		expect(pages.CanvasPosition.X):toBe(320)
		shown:set(false)
		chosen:set("one")
		expect(pages.CanvasPosition.X):toBe(320)
		shown:set(true)
		expect(pages.CanvasPosition.X):toBe(0)
		world.screen.Enabled = false
		chosen:set("two")
		expect(pages.CanvasPosition.X):toBe(0)
		world.screen.Enabled = true
		expect(pages.CanvasPosition.X):toBe(320)
		local connections = world.engine.census().connections
		for _ = 1, 8 do
			shown:set(false)
			shown:set(true)
		end
		expect(world.engine.census().connections):toBe(connections)
		world.stop()
		expect(world.engine.census().connections):toBe(0)
	end)

	case("Button owns its native leading glyph through caption and availability changes", function()
		local label = Compose.cell("Create game")
		local enabled = Compose.cell(true)
		local created, cleaned, invoked = 0, 0, 0
		local world = setup(function(UI: FacetControls)
			local function glyph(): GuiObject
				created += 1
				Compose.cleanup(function()
					cleaned += 1
				end)
				return UI.Path "CreateGlyph" {
					points = {
						{ x = 0.2, y = 0.2, inX = 0, inY = 0, outX = 0, outY = 0 },
						{ x = 0.8, y = 0.8, inX = 0, inY = 0, outX = 0, outY = 0 },
					},
				}
			end
			return UI.Button "Create" {
				glyph = glyph,
				label = label,
				enabled = enabled,
				onActivate = function()
					invoked += 1
				end,
			}
		end)
		local button = Nodes.as(find(world.screen, "Create"), "TextButton")
		local glyph = Nodes.as(find(button, "CreateGlyph"), "Frame")
		expect(assert(glyph.Parent).Name):toBe("LeadingGlyph")
		Nodes.fire(button.Activated, nil, 1)
		expect(invoked):toBe(1)
		label:set("Another game")
		enabled:set(false)
		Nodes.fire(button.Activated, nil, 1)
		expect(invoked):toBe(1)
		expect(Nodes.as(find(button, "Title"), "TextLabel").Text):toBe("Another game")
		expect(find(button, "CreateGlyph")):toBe(glyph)
		expect(created):toBe(1)
		world.stop()
		expect(cleaned):toBe(1)
	end)

	case("owns native glyphs across icon-only and labelled tabs and keeps accessible names", function()
		local chosen = Compose.cell("games")
		local iconOnly = Compose.cell(true)
		type Placement = "bottomBar" | "sidebar"
		local placement = Compose.cell<<Placement>>("bottomBar")
		local created = 0
		local cleaned = 0
		local world = setup(function(UI: FacetControls)
			local function glyph(): GuiObject
				created += 1
				Compose.cleanup(function()
					cleaned += 1
				end)
				return UI.Path "NativeGlyph" {
					points = {
						{ x = 0.2, y = 0.2, inX = 0, inY = 0, outX = 0, outY = 0 },
						{ x = 0.8, y = 0.8, inX = 0, inY = 0, outX = 0, outY = 0 },
					},
				}
			end
			local function page(): Instance
				return UI.Text { text = "Page" }
			end
			local tabs: { Navigation.Tab } = {
				{ id = "games", label = "Games", glyph = glyph, badge = 2, content = page },
				{ id = "profile", label = "Profile", glyph = glyph, content = page },
			}
			local props: NavigationProps.TabViewSpec = {
				selection = chosen,
				placement = placement,
				iconOnly = iconOnly,
				tabs = tabs,
			}
			return UI.TabView "NativeTabs"(props)
		end)
		local button = Nodes.as(find(world.screen, "games"), "TextButton")
		local glyph = Nodes.as(find(button, "NativeGlyph"), "Frame")
		expect(created):toBe(2)
		expect(button.Text):toBe("")
		expect(button:GetAttribute("label")):toBe("Games (2)")
		local leading = Nodes.as(find(button, "LeadingGlyph"), "Frame")
		expect(Nodes.as(find(button, "Content"), "Frame"):FindFirstChild("Title") ~= nil):toBe(true)
		expect(glyph.Parent):toBe(leading)
		expect(glyph.Size.X.Scale):toBe(1)
		expect(leading.Size.X.Offset > 0):toBe(true)
		chosen:set("profile")
		expect(created):toBe(2)
		iconOnly:set(false)
		placement:set("sidebar")
		expect(Nodes.as(find(button, "Title"), "TextLabel").Text):toBe("Games")
		expect(Nodes.as(find(button, "Title"), "TextLabel").Visible):toBe(true)
		expect(find(button, "NativeGlyph")):toBe(glyph)
		expect(created):toBe(2)
		iconOnly:set(true)
		placement:set("bottomBar")
		expect(Nodes.as(find(button, "Title"), "TextLabel").Visible):toBe(false)
		expect(created):toBe(2)
		world.stop()
		expect(cleaned):toBe(2)
	end)

	case("touch never retains selection through command scopes or focus restoration", function()
		local world = setup(function(UI: FacetControls)
			local Commands = require("../src/ui/command_types")
			local primary = UI.Button "Primary" { label = "Rematch" }
			local targets: { Commands.CommandTarget<string> } = { { key = "primary", node = primary } }
			UI.commandScope(primary, { targets = targets, commands = {} })
			return primary
		end)
		local primary = Nodes.as(find(world.screen, "Primary"), "TextButton")
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Touch)
		local touch = world.engine.new("InputObject")
		world.engine.environment.poke(touch, "UserInputType", world.engine.types.Enum.UserInputType.Touch)
		Nodes.fire(primary.InputBegan, touch)
		world.settle()
		expect(world.gui.SelectedObject):toBe(nil)
		world.gui.SelectedObject = primary
		world.settle()
		expect(world.gui.SelectedObject):toBe(nil)
		world.engine.environment.poke(
			world.input,
			"PreferredInput",
			world.engine.types.Enum.PreferredInput.KeyboardAndMouse
		)
		world.gui.SelectedObject = primary
		world.settle()
		expect(world.gui.SelectedObject):toBe(primary)
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Touch)
		world.settle()
		expect(world.gui.SelectedObject):toBe(nil)
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Gamepad)
		world.gui.SelectedObject = primary
		world.settle()
		expect(world.gui.SelectedObject):toBe(primary)
		world.stop()
	end)

	case("lets a destination keep its page when the player asks to go back", function()
		local path = Compose.cell({})
		local dirty = true
		local asked: { Navigation.NavigationEntry<number> } = {}
		local world = setup(function(UI: FacetControls)
			local spec: NavigationProps.NavigationStackSpec<number> = {
				path = path,
				transition = false,
				root = typed<<Navigation.NavigationDestination<number>>>({
					title = "Home",
					content = function()
						return UI.Button "HomeAction" { label = "Open" }
					end,
				}),
				destinations = {
					livery = typed<<Navigation.NavigationDestination<number>>>({
						title = "Livery",
						onBack = function(entry: Navigation.NavigationEntry<number>): boolean
							table.insert(asked, entry)
							return not dirty
						end,
						content = function()
							return UI.Button "Save" { label = "Save" }
						end,
					}),
				},
			}
			return UI.NavigationStack "Stack"(spec)
		end, { motionLevel = "none" })
		local entry: Navigation.NavigationEntry<number> = { id = "livery", value = 7 }
		path:set({ entry })
		world.settle()
		local action = Nodes.as(find(world.screen, "NavigationBack"), "InputAction")
		Nodes.fire(action.Pressed)
		world.settle()
		expect(#path:peek()):toBe(1)
		expect(asked[1]):toBe(entry)
		Nodes.fire(Nodes.as(find(find(world.screen, "Stack"), "Back"), "TextButton").Activated)
		world.settle()
		expect(#path:peek()):toBe(1)
		expect(#asked):toBe(2)
		dirty = false
		Nodes.fire(action.Pressed)
		world.settle()
		expect(#path:peek()):toBe(0)
		path:set({ entry })
		path:set({})
		expect(#asked):toBe(3)
	end)
end
