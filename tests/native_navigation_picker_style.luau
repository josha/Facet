--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local NavigationFixtures = require("../src/ui/navigation_types")
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local Compose = require("../src/vendor/compose/src/core")
	local menuCommand = require("./native_navigation_fixtures").menuCommand
	local submenu = require("./native_navigation_fixtures").submenu
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("retains styled automatic picker forms and disables hidden choices", function()
		local selected, opened = Compose.cell("a"), Compose.cell(false)
		local initial: { Navigation.PickerOption<string> } =
			{ { value = "a", label = "Alpha" }, { value = "b", label = "Beta" } }
		local options = Compose.cell<<{ Navigation.PickerOption<string> }>>(initial)
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.SinglePickerSpec<string> = {
				selected = selected,
				isPresented = opened,
				options = options,
			}
			return UI.Picker "Auto"(controlProps)
		end, { runService = true })
		local picker = Nodes.as(find(world.screen, "Auto"), "Frame")
		local segmented, menu, inline
		local count = 0
		for _, child in picker:GetChildren() do
			if child.Name == "Presentation" then
				count += 1
				if child:HasTag("facet-segmented") then
					segmented = child
				elseif find(child, "Trigger") then
					menu = child
				else
					inline = child
				end
			end
		end
		expect(count):toBe(3)
		expect(Nodes.as(segmented, "ScrollingFrame").Visible):toBe(true)
		expect(Nodes.as(menu, "Frame").Visible):toBe(false)
		expect(Nodes.as(inline, "Frame").Visible):toBe(false)
		local hidden = Nodes.as(find(inline, "b"), "TextButton")
		expect(hidden.Interactable):toBe(false)
		Nodes.fire(hidden.Activated)
		expect(selected:peek()):toBe("a")
		world.engine.environment.poke(
			world.input,
			"PreferredInput",
			world.engine.types.Enum.PreferredInput.KeyboardAndMouse
		)
		world.engine.environment.poke(picker, "AbsoluteSize", world.engine.types.Vector2.new(120, 44))
		world.engine.environment.poke(
			assert(find(picker, "LabelMeasure")),
			"TextBounds",
			world.engine.types.Vector2.new(500, 18)
		)
		expect(Nodes.as(menu, "Frame").Visible):toBe(true)
		expect(Nodes.as(segmented, "ScrollingFrame").Visible):toBe(false)
		Nodes.fire(Nodes.as(find(menu, "Trigger"), "TextButton").Activated)
		expect(opened:peek()):toBe(true)
		world.engine.environment.poke(picker, "AbsoluteSize", world.engine.types.Vector2.new(1000, 44))
		expect(Nodes.as(segmented, "ScrollingFrame").Visible):toBe(true)
		expect(Nodes.as(menu, "Frame").Visible):toBe(false)
		expect(opened:peek()):toBe(false)
		world.engine.environment.poke(picker, "AbsoluteSize", world.engine.types.Vector2.new(120, 44))
		Nodes.fire(Nodes.as(find(menu, "Trigger"), "TextButton").Activated)
		expect(opened:peek()):toBe(true)
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Gamepad)
		expect(Nodes.as(inline, "Frame").Visible):toBe(true)
		expect(Nodes.as(menu, "Frame").Visible):toBe(false)
		expect(opened:peek()):toBe(false)
		Nodes.fire(hidden.Activated)
		expect(selected:peek()):toBe("b")
		world.engine.environment.poke(picker, "AbsoluteSize", world.engine.types.Vector2.new(1000, 44))
		expect(Nodes.as(segmented, "ScrollingFrame").Visible):toBe(true)
		expect(Nodes.as(segmented, "ScrollingFrame").Parent):toBe(picker)
		expect(hidden.Interactable):toBe(false)
		local many: { Navigation.PickerOption<string> } = {}
		for index = 1, 7 do
			table.insert(many, { value = tostring(index), label = "Choice " .. tostring(index) })
		end
		options:set(many)
		count = 0
		for _, child in picker:GetChildren() do
			if child.Name == "Presentation" then
				count += 1
			end
		end
		expect(count):toBe(1)
		expect(Nodes.as(menu, "Frame").Parent):toBe(picker)
		expect(Nodes.as(menu, "Frame").Visible):toBe(true)
		world.stop()
		expect(world.engine.census().connections):toBe(0)
	end)

	case("shows a menu when the automatic segmented strip would scroll", function()
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.SinglePickerSpec<string> = {
				selected = Compose.cell("a"),
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha" }),
					typed<<Navigation.PickerOption<string>>>({ value = "b", label = "Beta" }),
					typed<<Navigation.PickerOption<string>>>({ value = "c", label = "Gamma" }),
				},
			}
			return UI.Picker "Auto"(controlProps)
		end, { runService = true })
		local Vector2 = world.engine.types.Vector2
		local poke = world.engine.environment.poke
		local picker = Nodes.as(find(world.screen, "Auto"), "Frame")
		local segmented: Instance?, menu: Instance? = nil, nil
		for _, child in picker:GetChildren() do
			if child.Name == "Presentation" then
				if child:HasTag("facet-segmented") then
					segmented = child
				elseif find(child, "Trigger") then
					menu = child
				end
			end
		end
		poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Touch)
		poke(picker, "AbsoluteSize", Vector2.new(401, 60))
		expect(Nodes.as(segmented, "ScrollingFrame").Visible):toBe(true)
		expect(Nodes.as(menu, "Frame").Visible):toBe(false)
		local layout = assert(assert(segmented):FindFirstChildWhichIsA("UIListLayout"))
		poke(assert(segmented), "AbsoluteWindowSize", Vector2.new(401, 50))
		poke(layout, "AbsoluteContentSize", Vector2.new(470, 44))
		expect(Nodes.as(segmented, "ScrollingFrame"):GetAttribute("FacetOverflow")):toBe(true)
		expect(Nodes.as(segmented, "ScrollingFrame").Visible):toBe(false)
		expect(Nodes.as(menu, "Frame").Visible):toBe(true)
		local flex = {}
		for _, node in assert(Nodes.as(segmented, "ScrollingFrame"):GetDescendants()) do
			if node:IsA("UIFlexItem") then
				table.insert(flex, node)
			end
		end
		expect(#flex):toBe(3)
		for _, item in flex do
			expect(item.FlexMode):toBe(world.engine.types.Enum.UIFlexMode.None)
		end
		poke(layout, "AbsoluteContentSize", Vector2.new(300, 44))
		expect(Nodes.as(segmented, "ScrollingFrame").Visible):toBe(true)
		expect(Nodes.as(menu, "Frame").Visible):toBe(false)
		for _, item in flex do
			expect(item.FlexMode):toBe(world.engine.types.Enum.UIFlexMode.Grow)
		end
		world.stop()
		expect(world.engine.census().connections):toBe(0)
	end)

	case("reveals the navigation title after its initial styled bounds settle", function()
		local path = Compose.cell({})
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
				path = path,
				root = { title = "Recipe book", content = Host.Frame {} },
				destinations = {},
			}
			return UI.NavigationStack(controlProps)
		end, { runService = true })
		local bar = Nodes.as(find(world.screen, "NavigationBar"), "Frame")
		local title = Nodes.as(assert(bar:FindFirstChild("Title")), "TextLabel")
		local box = VerifyRoblox.assertInstance(bar)
		local text = VerifyRoblox.assertInstance(title)
		world.engine.environment.poke(box, "AbsoluteSize", world.engine.types.Vector2.new(1024, 44))
		world.engine.environment.poke(text, "AbsoluteSize", bar.AbsoluteSize)
		expect(title.Visible):toBe(false)
		world.engine.environment.poke(text, "TextBounds", world.engine.types.Vector2.new(100, 20))
		world.engine.heartbeat:Fire(1 / 60)
		world.engine.environment.poke(text, "TextBounds", world.engine.types.Vector2.new(120, 24))
		world.engine.heartbeat:Fire(1 / 60)
		expect(title.Visible):toBe(false)
		for _ = 1, 4 do
			world.engine.heartbeat:Fire(1 / 60)
		end
		expect(title.Visible):toBe(true)
		world.engine.environment.poke(box, "AbsoluteSize", world.engine.types.Vector2.new(390, 44))
		expect(title.Visible):toBe(true)
		world.stop()
	end)

	case("sizes the navigation bar title by the stack's width class", function()
		local path = Compose.cell({})
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
				path = path,
				root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
					title = "Garage",
					content = function(): Instance
						return Host.Frame {}
					end,
				}),
				destinations = {
					detail = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
						title = "Engine",
						content = function(): Instance
							return Host.Frame {}
						end,
					}),
				},
			}
			return UI.NavigationStack(controlProps)
		end)
		local bar = Nodes.as(find(world.screen, "NavigationBar"), "Frame")
		local title = Nodes.as(find(bar, "Title"), "TextLabel")
		world.engine.environment.poke(bar, "AbsoluteSize", world.engine.types.Vector2.new(390, 44))
		expect((title:HasTag("facet-type-heading"))):toBe(true)
		expect((title:HasTag("facet-type-title"))):toBe(false)
		world.engine.environment.poke(bar, "AbsoluteSize", world.engine.types.Vector2.new(1024, 44))
		expect((title:HasTag("facet-type-title"))):toBe(true)
		expect((title:HasTag("facet-type-heading"))):toBe(false)
		local inset = assert(title:FindFirstChildWhichIsA("UIPadding"))
		expect(inset and inset.PaddingLeft.Offset):toBe(12)
		expect(inset and inset.PaddingRight.Offset):toBe(12)
		world.stop()
	end)

	case("restores surviving navigation focus and moves paging focus into the visible page", function()
		local path = Compose.cell({})
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
				path = path,
				root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
					content = function(): Instance
						return UI.Button "RootAction" { label = "Root" }
					end,
				}),
				destinations = {
					detail = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
						content = function(): Instance
							return UI.Button "DetailAction" { label = "Detail" }
						end,
					}),
				},
			}
			return UI.NavigationStack(controlProps)
		end)
		world.gui.SelectedObject = Nodes.as(find(world.screen, "RootAction"), "TextButton")
		path:set({ { id = "detail" } })
		world.settle()
		expect(assert(world.gui.SelectedObject).Name):toBe("DetailAction")
		path:set({})
		world.settle()
		expect(assert(world.gui.SelectedObject).Name):toBe("RootAction")
		world.stop()
		local selection = Compose.cell("one")
		local pager = setup(function(UI: FacetControls)
			return UI.PageView {
				selection = selection,
				pages = {
					{ id = "one", content = UI.Button "PageOne" { label = "One" } },
					{ id = "two", content = UI.Button "PageTwo" { label = "Two" } },
				},
			}
		end)
		local pages = Nodes.as(find(pager.screen, "Pages"), "ScrollingFrame")
		pager.engine.environment.poke(pages, "AbsoluteWindowSize", pager.engine.types.Vector2.new(320, 160))
		pager.engine.environment.poke(pages, "AbsoluteCanvasSize", pager.engine.types.Vector2.new(640, 160))
		pager.gui.SelectedObject = Nodes.as(find(pager.screen, "PageOne"), "TextButton")
		selection:set("two")
		expect(assert(pager.gui.SelectedObject).Name):toBe("PageTwo")
		pager.stop()
	end)

	case("starts a pushed page on its named or first content control before the stack Back", function()
		local path = Compose.cell({})
		local asked = 0
		local rows = Compose.cell(false)
		local function page(UI: FacetControls, named: boolean): Instance
			return UI.VStack {
				UI.NavBar "Header" {
					title = "Shop",
					trailing = UI.Button "Close" {
						label = "Close",
						onActivate = function()
							path:set({})
						end,
					},
				},
				UI.VStack(if named then "Body" else "Content")({ UI.Button "FirstCard" { label = "Card" } }),
			}
		end
		local world = setup(function(UI: FacetControls)
			local spec: NavigationProps.NavigationStackSpec<unknown> = {
				path = path,
				root = typed<<Navigation.NavigationDestination<unknown>>>({
					content = function(): Instance
						return UI.Button "RootAction" { label = "Root" }
					end,
				}),
				destinations = {
					empty = typed<<Navigation.NavigationDestination<unknown>>>({
						title = "Empty",
						content = function(): Instance
							return UI.Text { text = "Nothing to act on" }
						end,
					}),
					missing = typed<<Navigation.NavigationDestination<unknown>>>({
						title = "Missing",
						initialFocus = "Nowhere",
						content = function(): Instance
							return UI.Button "MissingAction" { label = "Missing" }
						end,
					}),
					header = typed<<Navigation.NavigationDestination<unknown>>>({
						chrome = "hidden",
						content = function(): Instance
							return page(UI, false)
						end,
					}),
					late = typed<<Navigation.NavigationDestination<unknown>>>({
						chrome = "hidden",
						content = function(): Instance
							return UI.VStack {
								UI.NavBar "Header" {
									title = "Garage",
									trailing = UI.Button "Close" { label = "Close" },
								},
								UI.VStack "Rows" {
									Compose.show(rows, function()
										return UI.Button "Row" { label = "Row" }
									end),
								},
							}
						end,
					}),
					named = typed<<Navigation.NavigationDestination<unknown>>>({
						chrome = "hidden",
						initialFocus = function(): string?
							asked += 1
							return "Body"
						end,
						content = function(): Instance
							return page(UI, true)
						end,
					}),
				},
			}
			return UI.NavigationStack(spec)
		end, { motionLevel = "none" })
		local function open(id: string): string
			path:set({ { id = id } })
			world.settle()
			return assert(world.gui.SelectedObject).Name
		end
		world.gui.SelectedObject = Nodes.as(find(world.screen, "RootAction"), "TextButton")
		expect(open("empty")):toBe("Back")
		expect(open("missing")):toBe("MissingAction")
		expect(open("header")):toBe("FirstCard")
		expect(open("named")):toBe("FirstCard")
		expect(open("late")):toBe("Close")
		rows:set(true)
		local row = Nodes.as(find(world.screen, "Row"), "TextButton")
		world.engine.environment.poke(row, "AbsoluteSize", world.engine.types.Vector2.new(120, 44))
		world.settle()
		expect(assert(world.gui.SelectedObject).Name):toBe("Row")
		rows:set(false)
		expect(open("header")):toBe("FirstCard")
		expect(open("late")):toBe("Close")
		local moved = world.gui.SelectedObject
		world.gui.SelectedObject = nil
		world.gui.SelectedObject = moved
		rows:set(true)
		world.engine.environment.poke(
			assert(find(world.screen, "Row")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(120, 44)
		)
		world.settle()
		expect(assert(world.gui.SelectedObject).Name):toBe("Close")
		expect(asked):toBe(1)
		path:set({})
		world.settle()
		expect(assert(world.gui.SelectedObject).Name):toBe("RootAction")
		world.stop()
	end)

	case("bounds menu scrolling, prunes removed branches and closes every level on tap away", function()
		local shown, items: FixtureComposeTypes.Value<{ FixtureNavigationTypes.MenuItem<string> }> =
			Compose.cell(true), Compose.cell<<{ Navigation.MenuItem<string> }>>({
				require("./native_navigation_fixtures").submenu("branch", "Branch", { menuCommand("leaf", "Leaf") }),
			})
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.MenuSpec<string> = { isPresented = shown, items = items }
			return UI.Menu(controlProps)
		end)
		local panel = Nodes.as(find(world.screen, "MenuPanel"), "Frame")
		world.engine.environment.poke(assert(panel.Parent), "AbsoluteSize", world.engine.types.Vector2.new(700, 300))
		world.engine.environment.poke(
			assert(find(world.screen, "MenuRows")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(280, 1000)
		)
		expect(Nodes.as(find(panel, "MenuScroll"), "ScrollingFrame").ClassName):toBe("ScrollingFrame")
		expect(panel.Size.Y.Offset):toBe(276)
		Nodes.fire(Nodes.as(find(world.screen, "branch"), "TextButton").Activated)
		items:set({ menuCommand("other", "Other") })
		expect((find(world.screen, "leaf"))):toBe(nil)
		expect(find(world.screen, "other") ~= nil):toBe(true)
		items:set({
			submenu("branch", "Branch", { menuCommand("leaf", "Leaf") }),
		})
		Nodes.fire(Nodes.as(find(world.screen, "branch"), "TextButton").Activated)
		Nodes.fire(Nodes.as(find(world.screen, "DismissTarget"), "TextButton").Activated)
		expect((shown:peek())):toBe(false)
		world.stop()
	end)
end
