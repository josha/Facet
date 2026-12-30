--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	type Use = FixtureComposeTypes.Use
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local pointerInput = require("./lib/pointer_input")
	type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
	type PickerOption = typeof(require("@repo/tools/typecheck/aliases").PickerOption)
	local engineLib = require("./lib/native_engine")
	local Compose = require("./native_navigation_menu_fixtures").Compose
	local setup = require("./native_navigation_menu_fixtures").setup
	local find = require("./native_navigation_menu_fixtures").find
	local V2 = require("./native_navigation_menu_fixtures").V2

	describe("Segmented Picker overflow", function()
		local case = Cases.bdd(it, "native_navigation::Segmented Picker overflow::")
		local categories: { Navigation.PickerOption<string> } = {
			{ value = "all", label = "All" },
			{ value = "motors", label = "Motors" },
			{ value = "boosts", label = "Boosts" },
			{ value = "wheels", label = "Wheels" },
			{ value = "cosmetics", label = "Cosmetics" },
		}
		case("scrolls a strip that does not fit on one row and keeps the chosen segment in view", function()
			local selected = Compose.cell("all")
			local world = setup(function(UI)
				local controlProps: NavigationProps.SinglePickerSpec<string> = {
					style = "segmented",
					selected = selected,
					options = categories,
				}
				return UI.Picker "Category"(controlProps)
			end)
			local types = world.engine.types
			local poke = world.engine.environment.poke
			local picker = Nodes.as(find(world.root, "Category"), "ScrollingFrame")
			local layout = assert(picker:FindFirstChildWhichIsA("UIListLayout"))
			expect(picker.ClassName):toBe("ScrollingFrame")
			expect(picker:HasTag("facet-segmented")):toBe(true)
			expect(layout.Wraps):toBe(false)
			expect(picker.ScrollingDirection):toBe(types.Enum.ScrollingDirection.X)
			expect(picker.Selectable):toBe(false)
			expect(picker.ScrollBarThickness):toBe(0)
			expect(
				assert(Nodes.as(find(picker, "cosmetics"), "TextButton"):FindFirstChildWhichIsA("UIFlexItem")).FlexMode
			):toBe(types.Enum.UIFlexMode.Grow)
			local function place(shift: number)
				for index, option in categories do
					local segment = Nodes.as(find(picker, option.value), "TextButton")
					poke(segment, "AbsolutePosition", V2(world, 3 + (index - 1) * 94 - shift, 3))
					poke(segment, "AbsoluteSize", V2(world, 90, 44))
				end
			end
			place(0)
			poke(picker, "AbsoluteSize", V2(world, 401, 50))
			poke(picker, "AbsoluteWindowSize", V2(world, 401, 50))
			poke(picker, "AbsoluteCanvasSize", V2(world, 472, 50))
			poke(layout, "AbsoluteContentSize", V2(world, 395, 44))
			expect(picker.ScrollingEnabled):toBe(false)
			expect(picker.ClipsDescendants):toBe(false)
			expect(picker.CanvasSize):toBe(types.UDim2.new(0, 401, 1, 0))
			expect(picker:GetAttribute("FacetOverflow")):toBe(nil)
			expect(picker.ScrollBarThickness):toBe(0)
			poke(layout, "AbsoluteContentSize", V2(world, 466, 44))
			expect(picker.ScrollBarThickness):toBe(2)
			expect(picker.ScrollingEnabled):toBe(true)
			expect(picker.ClipsDescendants):toBe(true)
			expect(picker.CanvasSize):toBe(types.UDim2.new(0, 472, 1, 0))
			expect(picker:GetAttribute("FacetOverflow")):toBe(true)
			expect(picker.CanvasPosition.X):toBe(0)
			selected:set("cosmetics")
			expect(picker.CanvasPosition.X):toBe(71)
			place(71)
			expect(picker.CanvasPosition.X):toBe(71)
			selected:set("all")
			expect(picker.CanvasPosition.X):toBe(0)
			place(0)
			selected:set("cosmetics")
			expect(picker.CanvasPosition.X):toBe(71)
			poke(picker, "AbsoluteWindowSize", V2(world, 600, 50))
			expect(picker.CanvasPosition.X):toBe(0)
			expect(picker.ScrollingEnabled):toBe(false)
			expect(picker.CanvasSize):toBe(types.UDim2.new(0, 600, 1, 0))
			expect(picker:GetAttribute("FacetOverflow")):toBe(nil)
			world.stop()
		end)
		case("scrolls an overflowing tab bar without a scroll bar and hands a vertical drag to the page", function()
			local world = setup(function(UI)
				local tabs: { Navigation.Tab } = {}
				for _, option in categories do
					table.insert(
						tabs,
						{ id = option.value, label = option.label, content = UI.Text { text = option.label } }
					)
				end
				return UI.ScrollView "Page" {
					UI.TabView "Shop" { selection = Compose.cell("all"), tabs = tabs },
				}
			end)
			local types = world.engine.types
			local poke = world.engine.environment.poke
			local page = Nodes.as(find(world.root, "Page"), "ScrollingFrame")
			local bar = Nodes.as(find(page, "Tabs"), "ScrollingFrame")
			poke(page, "AbsoluteWindowSize", V2(world, 401, 300))
			poke(page, "AbsoluteCanvasSize", V2(world, 401, 900))
			page.CanvasPosition = V2(world, 0, 100)
			poke(bar, "AbsoluteSize", V2(world, 401, 50))
			poke(bar, "AbsoluteWindowSize", V2(world, 401, 50))
			expect(bar.ScrollBarThickness):toBe(0)
			poke(
				assert(Nodes.as(find(bar, "Strip"), "Frame"):FindFirstChildWhichIsA("UIListLayout")),
				"AbsoluteContentSize",
				V2(world, 520, 44)
			)
			expect(bar.ScrollBarThickness):toBe(0)
			expect(bar.ScrollingEnabled):toBe(true)
			local touch = pointerInput.object(world.engine, {
				UserInputType = types.Enum.UserInputType.Touch,
				UserInputState = types.Enum.UserInputState.Begin,
				Position = types.Vector3.new(50, 20, 0),
			})
			Nodes.fire(bar.InputBegan, touch)
			touch.UserInputState = types.Enum.UserInputState.Change
			touch.Position = types.Vector3.new(50, 60, 0)
			expect(bar.ScrollingEnabled):toBe(false)
			expect(page.ScrollingEnabled):toBe(true)
			touch.UserInputState = types.Enum.UserInputState.End
			expect(bar.ScrollingEnabled):toBe(true)
			world.stop()
		end)
		case("keeps hugging segments at their natural widths", function()
			local sizing = Compose.cell<<"fill" | "hug">>("fill")
			local world = setup(function(UI)
				local controlProps: NavigationProps.SinglePickerSpec<string> = {
					style = "segmented",
					sizing = sizing,
					selected = Compose.cell("all"),
					options = categories,
				}
				return UI.Picker "Category"(controlProps)
			end)
			local Enum = world.engine.types.Enum
			local grow = assert(
				Nodes.as(find(find(world.root, "Category"), "all"), "TextButton"):FindFirstChildWhichIsA("UIFlexItem")
			)
			expect(grow.FlexMode):toBe(Enum.UIFlexMode.Grow)
			sizing:set("hug")
			expect(grow.FlexMode):toBe(Enum.UIFlexMode.None)
			world.stop()
		end)
		case("lets ViewThatFits show the next candidate while the strip scrolls", function()
			local selected = Compose.cell("all")
			local world = setup(function(UI)
				return UI.ViewThatFits "Categories" {
					UI.Picker "Tabs" { style = "segmented", selected = selected, options = categories },
					UI.Picker "Dropdown" { style = "menu", selected = selected, options = categories },
				}
			end)
			local poke = world.engine.environment.poke
			local fits = Nodes.as(find(world.root, "Categories"), "Frame")
			local tabs, menu = Nodes.as(find(fits, "Tabs"), "ScrollingFrame"), Nodes.as(find(fits, "Dropdown"), "Frame")
			poke(fits, "AbsoluteSize", V2(world, 401, 60))
			poke(tabs, "AbsoluteSize", V2(world, 401, 50))
			poke(menu, "AbsoluteSize", V2(world, 160, 44))
			expect(tabs.Visible):toBe(true)
			expect(menu.Visible):toBe(false)
			poke(tabs, "AbsoluteWindowSize", V2(world, 401, 50))
			poke(assert(tabs:FindFirstChildWhichIsA("UIListLayout")), "AbsoluteContentSize", V2(world, 466, 44))
			expect(tabs.Visible):toBe(false)
			expect(menu.Visible):toBe(true)
			poke(tabs, "AbsoluteWindowSize", V2(world, 600, 50))
			expect(tabs.Visible):toBe(true)
			expect(menu.Visible):toBe(false)
			world.stop()
		end)
		case("marks the row of a labelled strip while its options scroll", function()
			local world = setup(function(UI)
				local controlProps: NavigationProps.SinglePickerSpec<string> = {
					label = "Handling",
					style = "segmented",
					selected = Compose.cell("a"),
					options = {
						{ value = "a", label = "Arcade handling" },
						{ value = "b", label = "Simulation handling" },
						{ value = "c", label = "Drift assist" },
						{ value = "d", label = "Rally gravel" },
					},
				}
				return UI.Picker "Handling"(controlProps)
			end)
			local poke = world.engine.environment.poke
			local row = Nodes.as(find(world.root, "Handling"), "Frame")
			local options = Nodes.as(find(row, "Options"), "ScrollingFrame")
			expect(options.ClassName):toBe("ScrollingFrame")
			expect(options:HasTag("facet-segmented")):toBe(true)
			expect(row:GetAttribute("FacetOverflow")):toBe(nil)
			local layout = assert(options:FindFirstChildWhichIsA("UIListLayout", true))
			poke(options, "AbsoluteWindowSize", V2(world, 390, 50))
			poke(layout, "AbsoluteContentSize", V2(world, 600, 44))
			expect(options.ScrollingEnabled):toBe(true)
			expect(row:GetAttribute("FacetOverflow")):toBe(true)
			expect(options:GetAttribute("FacetOverflow")):toBe(nil)
			poke(options, "AbsoluteWindowSize", V2(world, 640, 50))
			expect(options.ScrollingEnabled):toBe(false)
			expect(row:GetAttribute("FacetOverflow")):toBe(nil)
			world.stop()
		end)
		case("hands a vertical touch drag on a scrolling strip to the page around it", function()
			local world = setup(function(UI)
				return UI.ScrollView "Page" {
					UI.Picker "Category" {
						style = "segmented",
						selected = Compose.cell("all"),
						options = categories,
					},
				}
			end)
			local types = world.engine.types
			local poke = world.engine.environment.poke
			local page = Nodes.as(find(world.root, "Page"), "ScrollingFrame")
			local strip = Nodes.as(find(page, "Category"), "ScrollingFrame")
			poke(page, "AbsoluteWindowSize", V2(world, 401, 300))
			poke(page, "AbsoluteCanvasSize", V2(world, 401, 900))
			page.CanvasPosition = V2(world, 0, 100)
			poke(strip, "AbsoluteWindowSize", V2(world, 401, 50))
			poke(assert(strip:FindFirstChildWhichIsA("UIListLayout")), "AbsoluteContentSize", V2(world, 466, 44))
			expect(strip.ScrollingEnabled):toBe(true)
			local touch = pointerInput.object(world.engine, {
				UserInputType = types.Enum.UserInputType.Touch,
				UserInputState = types.Enum.UserInputState.Begin,
				Position = types.Vector3.new(50, 20, 0),
			})
			Nodes.fire(strip.InputBegan, touch)
			touch.UserInputState = types.Enum.UserInputState.Change
			touch.Position = types.Vector3.new(50, 60, 0)
			expect(strip.ScrollingEnabled):toBe(false)
			expect(page.ScrollingEnabled):toBe(true)
			touch.UserInputState = types.Enum.UserInputState.End
			expect(strip.ScrollingEnabled):toBe(true)
			world.stop()
		end)
	end)

	describe("Sheet and Popover ergonomics", function()
		local case = Cases.bdd(it, "native_navigation::Sheet and Popover ergonomics::")
		case("wraps a Compose.show dynamic child returned from Sheet content without error", function()
			local mode = Compose.cell("browse")
			local open = Compose.cell(true)
			local world = setup(function(UI: FacetControls)
				return UI.Sheet "ShopSheet" {
					title = "Shop",
					placement = "center",
					isPresented = open,
					content = function()
						return Compose.show(function(use)
							return use(mode) == "codes"
						end, function()
							return UI.Text "CodesLabel" { text = "Redeem" }
						end, function()
							return UI.Text "BrowseLabel" { text = "Parts" }
						end)
					end,
				}
			end)
			expect(find(world.root, "BrowseLabel") ~= nil):toBe(true)
			mode:set("codes")
			expect(find(world.root, "CodesLabel") ~= nil):toBe(true)
			world.stop()
		end)

		case("keeps an already-mounted Popover trigger inside its original parent", function()
			local open = Compose.cell(false)
			local world = setup(function(UI: FacetControls)
				local trigger = UI.Button "MoreMenuBtn" { name = "Menu", icon = "menu" }
				local holder = UI.HStack "CompactBar" {
					Visible = false,
					trigger,
				}
				local pop = UI.Popover "MoreMenu" {
					isPresented = open,
					onPresentedChange = function(v)
						open:set(v)
					end,
					trigger = trigger,
					content = function()
						return UI.Text "MenuItem" { text = "Shop" }
					end,
				}
				return UI.ZStack "AppRoot" {
					holder,
					pop,
				}
			end)
			local compactBar = Nodes.as(find(world.root, "CompactBar"), "Frame")
			local trigger = Nodes.as(find(world.root, "MoreMenuBtn"), "TextButton")
			expect(trigger ~= nil):toBe(true)
			expect(trigger.Parent):toBe(compactBar)
			world.stop()
		end)

		case("accepts a GuiObject directly as Popover source and accepts a Facet app in Facet.host", function()
			local open = Compose.cell(true)
			local world = setup(function(UI: FacetControls)
				local anchor = UI.Button "AnchorBtn" { name = "Anchor", icon = "car" }
				local pop = UI.Popover "DirectSourcePop" {
					isPresented = open,
					source = anchor,
					content = function()
						return UI.Text "DirectTip" { text = "Step 1" }
					end,
				}
				return UI.ZStack "AppRoot" {
					anchor,
					pop,
				}
			end)
			expect(find(world.root, "DirectTip") ~= nil):toBe(true)
			world.stop()

			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local app = Facet.app({ runtime = runtime, types = engine.types, motionLevel = "none" })
			expect(Facet.host(app)):toBe(Facet.host(app.runtime))
			app.dispose()
			runtime:dispose()
		end)

		case("accepts a read-only boolean source on Sheet when onPresentedChange is provided", function()
			local activeModal = Compose.cell("none")
			local isShopOpen = Compose.formula(function(use: Compose.Use)
				return use(activeModal) == "shop"
			end)
			local world = setup(function(UI: FacetControls)
				return UI.Sheet "ShopSheet" {
					title = "Shop",
					placement = "center",
					isPresented = isShopOpen,
					onPresentedChange = function(open: boolean)
						if not open and activeModal:peek() == "shop" then
							activeModal:set("none")
						end
					end,
					content = function()
						return UI.Text "ShopBody" { text = "Parts" }
					end,
				}
			end, { motionLevel = "none" })
			expect(find(world.root, "ShopBody")):toBeNil()
			activeModal:set("shop")
			expect(find(world.root, "ShopBody") ~= nil):toBe(true)
			local closeButton = Nodes.as(find(world.root, "Close"), "TextButton")
			expect(closeButton ~= nil):toBe(true)
			Nodes.fire(closeButton.Activated, nil, 1)
			expect(activeModal:peek()):toBe("none")
			expect(find(world.root, "ShopBody")):toBeNil()
			world.stop()
		end)
	end)
end
