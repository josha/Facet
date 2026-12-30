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
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local cells = require("./lib/cells")
	local Compose = require("../src/vendor/compose/src/core")
	local noop = require("./native_navigation_fixtures").noop
	local menuCommand = require("./native_navigation_fixtures").menuCommand
	local submenu = require("./native_navigation_fixtures").submenu
	local corner = require("./native_navigation_fixtures").corner
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("blocks background shortcuts until the top modal leaves", function()
		local presented, count = Compose.cell(false), 0
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local alertProps1: NavigationProps.AlertSpec<unknown> = { isPresented = presented, title = "Modal" }
			return Host.Frame {
				UI.Button "Background" {
					label = "Background",
					shortcut = { keyCode = "K" },
					onActivate = function()
						count += 1
					end,
				},
				UI.Alert(alertProps1),
			}
		end)
		local shortcut = Nodes.as(find(world.screen, "Shortcut"), "InputAction")
		Nodes.fire(shortcut.Pressed)
		expect(count):toBe(1)
		presented:set(true)
		expect(Nodes.as(shortcut.Parent, "InputContext").Enabled):toBe(false)
		Nodes.fire(shortcut.Pressed)
		expect(count):toBe(1)
		presented:set(false)
		expect(Nodes.as(shortcut.Parent, "InputContext").Enabled):toBe(true)
		Nodes.fire(shortcut.Pressed)
		expect(count):toBe(2)
		world.stop()
	end)

	case("lets Back dismiss a disabled cancel action without invoking it", function()
		local presented, count = Compose.cell(true), 0
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.AlertSpec<unknown> = {
				isPresented = presented,
				actions = {
					{
						id = "Cancel",
						label = "Cancel",
						role = "cancel",
						enabled = false,
						onActivate = function()
							count += 1
						end,
					},
					{ id = "Continue", label = "Continue", shortcut = "defaultAction" },
				},
			}
			return UI.Alert(controlProps)
		end)
		Nodes.fire(Nodes.as(find(world.screen, "ModalBack"), "InputAction").Pressed)
		expect((presented:peek())):toBe(false)
		expect(count):toBe(0)
		world.stop()
	end)

	case("runs a cancelAction action on Back and refuses a non-table transition", function()
		local presented, stayed = Compose.cell(true), 0
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.AlertSpec<unknown> = {
				isPresented = presented,
				title = "Leave?",
				actions = {
					{
						id = "Stay",
						label = "Stay",
						shortcut = "cancelAction",
						onActivate = function()
							stayed += 1
						end,
					},
					{ id = "Leave", label = "Leave" },
				},
			}
			return UI.Alert(controlProps)
		end)
		Nodes.fire(Nodes.as(find(world.screen, "ModalBack"), "InputAction").Pressed)
		expect(stayed):toBe(1)
		expect((presented:peek())):toBe(false)
		world.stop()
		expect(function()
			setup(function(UI: FacetControls)
				local controlProps: NavigationProps.AlertSpec<unknown> = {
					isPresented = Compose.cell(true),
					title = "Leave?",
					transition = "instant",
				}
				return UI.Alert(controlProps)
			end)
		end):toThrow()
	end)

	case("a disclosure given an Instance as content shows it again after a collapse", function()
		for _, sample in { { collapsible = false, label = "Details" }, { collapsible = true, label = "Summary" } } do
			local expanded = Compose.cell(true)
			local inside: TextLabel
			local world = setup(function(UI: FacetControls, Host: RobloxHost)
				inside = Host.TextLabel "Inside" { Text = "Inside" }
				return if sample.collapsible
					then UI.CollapsibleView { expanded = expanded, label = sample.label, content = inside }
					else UI.DisclosureGroup { expanded = expanded, label = sample.label, content = inside }
			end)
			world.engine.environment.poke(VerifyRoblox.assertInstance(world.gui), "ReducedMotionEnabled", true)
			expect((inside:IsDescendantOf(world.screen))):toBe(true)
			expanded:set(false)
			world.engine.heartbeat:Fire(1)
			expect((not world.engine.environment.isAlive(VerifyRoblox.assertInstance(inside)))):toBe(false)
			expanded:set(true)
			expect((inside:IsDescendantOf(world.screen))):toBe(true)
			world.stop()
		end
	end)

	case("pins a collapsible view's Close below its scrolling content", function()
		local expanded = Compose.cell(true)
		local world = setup(function(UI: FacetControls, Host: RobloxHost, engine)
			return UI.CollapsibleView {
				expanded = expanded,
				label = "Summary",
				content = Host.Frame "Tall" { Size = engine.types.UDim2.fromOffset(200, 2000) },
			}
		end)
		local scroll = Nodes.as(find(world.screen, "ExpandedScroll"), "ScrollingFrame")
		local footer = Nodes.as(find(world.screen, "ExpandedFooter"), "Frame")
		local close = Nodes.as(find(footer, "Close"), "TextButton")
		expect(close:IsDescendantOf(scroll)):toBe(false)
		expect(footer.AnchorPoint):toBe(world.engine.types.Vector2.new(0, 1))
		world.engine.environment.poke(footer, "AbsoluteSize", world.engine.types.Vector2.new(320, 60))
		expect(scroll.Size):toBe(world.engine.types.UDim2.new(1, 0, 1, -60))
		Nodes.fire(close.Activated)
		expect(expanded:peek()):toBe(false)
		world.stop()
	end)

	case("returns disclosure focus before unmounting its content", function()
		local expanded = Compose.cell(true)
		local world = setup(function(UI: FacetControls)
			return UI.DisclosureGroup {
				expanded = expanded,
				label = "Details",
				content = function(): Instance
					return UI.Button "Inside" { label = "Inside" }
				end,
			}
		end)
		world.gui.SelectedObject = Nodes.as(find(world.screen, "Inside"), "TextButton")
		expanded:set(false)
		expect(assert(world.gui.SelectedObject).Name):toBe("Header")
		world.stop()
	end)

	case("draws the ancestor column of a cascade as menu rows in item order", function()
		local presented, follow = Compose.cell(true), Compose.cell(true)
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.MenuSpec<string> = {
				isPresented = presented,
				items = {
					submenu("Parent", "Parent", { menuCommand("Leaf", "Leaf") }),
					typed<<FixtureNavigationTypes.MenuItem<string>>>({
						id = "Follow",
						label = "Follow",
						checked = follow,
						onSelect = noop,
					}),
					typed<<FixtureNavigationTypes.MenuItem<string>>>({ divider = true }),
					typed<<FixtureNavigationTypes.MenuItem<string>>>({
						id = "Clear",
						label = "Clear",
						role = "destructive",
						onSelect = noop,
					}),
				},
			}
			return UI.Menu(controlProps)
		end)
		local modal = Nodes.as(find(world.screen, "Modal"), "Frame")
		world.engine.environment.poke(modal, "AbsoluteSize", world.engine.types.Vector2.new(1000, 720))
		Nodes.fire(Nodes.as(find(world.screen, "Parent"), "TextButton").Activated)
		local ancestor = Nodes.as(find(world.screen, "AncestorMenu"), "ScrollingFrame")
		expect(ancestor ~= nil):toBe(true)
		local order: { GuiObject } = {}
		for _, child in ancestor:GetChildren() do
			if child:IsA("GuiObject") then
				table.insert(order, child)
			end
		end
		table.sort(order, function(a: GuiObject, b: GuiObject)
			return a.LayoutOrder < b.LayoutOrder
		end)
		local names = {}
		for _, child in order do
			table.insert(names, if child:IsA("GuiButton") then child.Name else "-")
		end
		expect((table.concat(names, ","))):toBe("Parent,Follow,-,Clear")
		for _, name in { "Parent", "Follow", "Clear" } do
			expect((assert(ancestor:FindFirstChild(name)):HasTag("facet-menu-item"))):toBe(true)
		end
		expect((assert(ancestor:FindFirstChild("Clear")):HasTag("facet-menu-destructive"))):toBe(true)
		expect(find(ancestor:FindFirstChild("Parent"), "TrailingIcon") ~= nil):toBe(true)
		expect(Nodes.as(find(ancestor:FindFirstChild("Follow"), "TrailingIcon"), "ImageLabel").Visible):toBe(true)
		follow:set(false)
		expect(Nodes.as(find(ancestor:FindFirstChild("Follow"), "TrailingIcon"), "ImageLabel").Visible):toBe(false)
		world.stop()
	end)

	case("keeps a right-edge cascade inside the room with disjoint ancestor and child columns", function()
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.MenuSpec<string> = {
				isPresented = Compose.cell(true),
				trigger = UI.Button "Anchor" { label = "Anchor" },
				items = {
					submenu("Parent", "Parent", { menuCommand("Leaf", "Leaf") }),
				},
			}
			return UI.Menu "Cascade"(controlProps)
		end)
		local V2 = world.engine.types.Vector2
		world.engine.environment.poke(assert(find(world.screen, "Modal")), "AbsoluteSize", V2.new(920, 640))
		world.engine.environment.poke(assert(find(world.screen, "Cascade")), "AbsolutePosition", V2.new(760, 100))
		world.engine.environment.poke(assert(find(world.screen, "Cascade")), "AbsoluteSize", V2.new(0, 40))
		Nodes.fire(Nodes.as(find(world.screen, "Parent"), "TextButton").Activated)
		local panel, ancestor =
			Nodes.as(find(world.screen, "MenuPanel"), "Frame"),
			Nodes.as(find(world.screen, "AncestorMenu"), "ScrollingFrame")
		world.engine.environment.poke(panel, "AbsoluteSize", V2.new(220, 96))
		world.engine.environment.poke(ancestor, "AbsoluteSize", V2.new(280, 141))
		world.settle()
		local x = corner(panel)
		expect(ancestor.Position.X.Offset):toBeGreaterThanOrEqual(8)
		expect(ancestor.Position.X.Offset + 280):toBeLessThanOrEqual(x - 8)
		expect(x + 220):toBeLessThanOrEqual(912)
		expect(ancestor.Position.Y.Offset + 141):toBeLessThanOrEqual(632)
		world.stop()
	end)

	case("adapts an open menu to a compact sheet without losing its branch", function()
		local presented = Compose.cell(true)
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.MenuSpec<string> = {
				isPresented = presented,
				items = {
					submenu("Parent", "Parent", { menuCommand("Leaf", "Leaf") }),
				},
			}
			return UI.Menu(controlProps)
		end)
		local modal = Nodes.as(find(world.screen, "Modal"), "Frame")
		world.engine.environment.poke(modal, "AbsoluteSize", world.engine.types.Vector2.new(1000, 720))
		Nodes.fire(Nodes.as(find(world.screen, "Parent"), "TextButton").Activated)
		expect(find(world.screen, "AncestorMenu") ~= nil):toBe(true)
		world.engine.environment.poke(modal, "AbsoluteSize", world.engine.types.Vector2.new(360, 640))
		expect((find(world.screen, "AncestorMenu"))):toBe(nil)
		expect(find(world.screen, "Leaf") ~= nil):toBe(true)
		Nodes.fire(Nodes.as(find(world.screen, "Back"), "TextButton").Activated)
		expect(find(world.screen, "Parent") ~= nil):toBe(true)
		world.stop()
	end)

	case("keeps checked menu state and required radio values while honoring dismissal", function()
		local presented, checked, selected = Compose.cell(true), Compose.cell(false), Compose.cell("a")
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.MenuSpec<string> = {
				isPresented = presented,
				items = {
					typed<<FixtureNavigationTypes.MenuItem<string>>>({
						id = "Check",
						label = "Check",
						checked = checked,
						dismiss = false,
					}),
					typed<<FixtureNavigationTypes.MenuItem<string>>>({
						id = "Radio",
						label = "Radio",
						selected = selected,
						value = "b",
						dismiss = false,
					}),
					menuCommand("Finish", "Finish"),
				},
			}
			return UI.Menu(controlProps)
		end)
		Nodes.fire(Nodes.as(find(world.screen, "Check"), "TextButton").Activated)
		Nodes.fire(Nodes.as(find(world.screen, "Radio"), "TextButton").Activated)
		expect((checked:peek())):toBe(true)
		expect((selected:peek())):toBe("b")
		expect((presented:peek())):toBe(true)
		Nodes.fire(Nodes.as(find(world.screen, "Finish"), "TextButton").Activated)
		expect((presented:peek())):toBe(false)
		world.stop()
	end)

	it("links enabled tabs to selectable accessory controls across placement changes", {
		id = "native_navigation::tab accessory focus",
		run = function()
			local placement = cells.placement("topBar")
			local active, lastEnabled = Compose.cell(false), Compose.cell(true)
			local world = setup(function(UI: FacetControls, Host: RobloxHost)
				local function content(): Instance
					return Host.Frame {}
				end
				return UI.TabView {
					selection = Compose.cell("one"),
					placement = placement,
					tabs = {
						{ id = "one", content = content },
						{ id = "two", content = content, enabled = lastEnabled },
					},
					accessories = {
						trailing = function(): Instance
							return Host.Frame {
								UI.Button "First" { label = "First", enabled = active },
								UI.Button "NextCategory" { label = "Next" },
							}
						end,
						head = function(): Instance
							return UI.Button "Previous" { label = "Previous" }
						end,
						foot = function(): Instance
							return UI.Button "Next" { label = "Next" }
						end,
					},
				}
			end)
			local function tab(id: string): TextButton
				return Nodes.as(find(assert(find(world.screen, "Tabs")), id), "TextButton")
			end
			local first, last = tab("one"), tab("two")
			local nextCategory = Nodes.as(find(world.screen, "NextCategory"), "TextButton")
			local other = Nodes.as(find(world.screen, "First"), "TextButton")
			expect(first.NextSelectionRight):toBe(last)
			expect(last.NextSelectionRight):toBe(nextCategory)
			expect(nextCategory.NextSelectionLeft):toBe(last)
			lastEnabled:set(false)
			expect(last.NextSelectionRight):toBe(nil)
			expect(first.NextSelectionRight):toBe(nextCategory)
			expect(nextCategory.NextSelectionLeft):toBe(first)
			active:set(true)
			expect(first.NextSelectionRight):toBe(other)
			expect(other.NextSelectionLeft):toBe(first)
			expect(nextCategory.NextSelectionLeft):toBe(nil)
			other.Visible = false
			expect(first.NextSelectionRight):toBe(nextCategory)
			lastEnabled:set(true)
			placement:set("sidebar")
			local head = Nodes.as(find(world.screen, "Previous"), "TextButton")
			local foot = Nodes.as(find(world.screen, "Next"), "TextButton")
			expect(tab("one").NextSelectionRight):toBe(nil)
			expect(tab("one").NextSelectionUp):toBe(head)
			expect(head.NextSelectionDown):toBe(tab("one"))
			expect(tab("two").NextSelectionDown):toBe(foot)
			expect(foot.NextSelectionUp):toBe(tab("two"))
			world.stop()
		end,
	})

	case("rehomes tab accessories with native measured space and owner cleanup", function()
		local selected, retired, built = Compose.cell("one"), 0, 0
		local preference, placement = cells.sidebar("automatic"), cells.placement("automatic")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local function accessory(): Instance
				built += 1
				Compose.cleanup(function()
					retired += 1
				end)
				return Host.Frame {}
			end
			return UI.TabView {
				selection = selected,
				style = "sidebarAdaptable",
				sidebarPreference = preference,
				placement = placement,
				tabs = {
					{
						id = "one",
						content = function(): Instance
							return Host.Frame {}
						end,
					},
				},
				accessories = { head = accessory, foot = accessory, trailing = accessory, aboveBar = accessory },
			}
		end)
		local root = Nodes.as(find(world.screen, "TabView"), "Frame")
		expect(Nodes.as(find(root, "Tabs"), "ScrollingFrame").ZIndex > Nodes.as(find(root, "Content"), "Frame").ZIndex):toBe(
			true
		)
		world.engine.environment.poke(
			VerifyRoblox.assertInstance(root),
			"AbsoluteSize",
			world.engine.types.Vector2.new(1200, 800)
		)
		expect(find(world.screen, "Accessory-head") ~= nil):toBe(true)
		expect((find(world.screen, "Accessory-trailing"))):toBe(nil)
		local foot = Nodes.as(find(world.screen, "Accessory-foot"), "Frame")
		expect(foot.AnchorPoint.Y):toBe(1)
		local footPosition = foot.Position
		world.engine.environment.poke(foot, "AbsoluteSize", world.engine.types.Vector2.new(180, 52))
		expect(foot.Position):toBe(footPosition)
		world.engine.environment.poke(
			assert(find(world.screen, "Accessory-head")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(180, 52)
		)
		expect(Nodes.as(find(world.screen, "TabBand"), "Frame").Position.Y.Offset):toBe(52)
		preference:set("topBar")
		expect((find(world.screen, "Accessory-head"))):toBe(nil)
		expect(find(world.screen, "Accessory-trailing") ~= nil):toBe(true)
		local trailing = Nodes.as(find(world.screen, "Accessory-trailing"), "Frame")
		expect(trailing.AnchorPoint.X):toBe(1)
		local trailingPosition = trailing.Position
		world.engine.environment.poke(trailing, "AbsoluteSize", world.engine.types.Vector2.new(75, 44))
		expect(trailing.Position):toBe(trailingPosition)
		world.engine.environment.poke(
			VerifyRoblox.assertInstance(root),
			"AbsoluteSize",
			world.engine.types.Vector2.new(401, 777)
		)
		expect((find(world.screen, "Accessory-head"))):toBe(nil)
		expect(find(world.screen, "Accessory-aboveBar") ~= nil):toBe(true)
		expect(Nodes.as(find(world.screen, "TabBand"), "Frame").Position.Y.Scale):toBe(1)
		preference:set("sidebar")
		expect((find(world.screen, "Accessory-head"))):toBe(nil)
		expect(find(world.screen, "Accessory-aboveBar") ~= nil):toBe(true)
		placement:set("topBar")
		expect(find(world.screen, "Accessory-trailing") ~= nil):toBe(true)
		expect((find(world.screen, "Accessory-aboveBar"))):toBe(nil)
		placement:set("automatic")
		world.engine.environment.poke(
			VerifyRoblox.assertInstance(root),
			"AbsoluteSize",
			world.engine.types.Vector2.new(1200, 800)
		)
		expect(find(world.screen, "Accessory-head") ~= nil):toBe(true)
		world.stop()
		expect(retired):toBe(built)
	end)
end
