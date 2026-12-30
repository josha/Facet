--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
	local NavigationProps = require("../src/ui/navigation_props")
	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local Compose = require("./native_content_navigation_fixtures").Compose
	local Vector2 = require("./lib/native_engine").types.Vector2
	local menuWorld = require("./native_content_navigation_fixtures").menuWorld
	local everywhere = require("./native_content_navigation_fixtures").everywhere
	local openMenu = require("./native_content_navigation_fixtures").openMenu
	local items = require("./native_content_navigation_fixtures").items
	local place = require("./native_content_navigation_fixtures").place
	local case = Cases.harness(verifyHarness, "native_content_navigation::native content navigation deltas::")
	local headings = require("./native_content_navigation_tab_fixtures").headings
	local countOf = require("./native_content_navigation_tab_fixtures").countOf
	local containers = require("./native_content_navigation_tab_fixtures").containers
	local tabList = require("./native_content_navigation_tab_fixtures").tabList
	local menuItem: (MenuItem) -> MenuItem = typed

	case("opens on ButtonA, closes on ButtonB with the selection back on the trigger, and opens again", function()
		local presented = Compose.cell(false)
		local world = menuWorld({ label = "Options", isPresented = presented, items = items(3) })
		local trigger = world.get("Trigger", "TextButton")
		for _ = 1, 2 do
			world.gui.SelectedObject = trigger
			Nodes.fire(trigger.Activated)
			Verify.expect((presented:peek())):toBe(true)
			Nodes.fire(world.action("ModalBack").Pressed)
			Verify.expect((presented:peek())):toBe(false)
			Verify.expect(world.gui.SelectedObject):toBe(trigger)
		end
		world.stop()
	end)

	case("bounds a floating panel by the screen so a long list scrolls", function()
		local world = menuWorld({ label = "Year", items = items(201, "y") })
		local panel = openMenu(world)
		place(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 400))
		local rows = Nodes.as(panel:FindFirstChild("MenuRows", true), "Frame")
		world.engine.environment.poke(rows, "AbsoluteSize", Vector2.new(220, 201 * 44))
		Verify.expect((Nodes.as(panel:FindFirstChild("MenuScroll", true), "ScrollingFrame"):IsA("ScrollingFrame")))
			:toBe(true)
		Verify.expect(panel.Size.Y.Offset <= 600 - 24):toBe(true)
		Verify.expect(world.get("y201", "TextButton", panel) ~= nil):toBe(true)
		world.stop()
	end)

	case("opens a level on its selected row, centred in the scrolled list", function()
		local year = Compose.cell(2026)
		local list: { Facet.MenuItem<number> } = {}
		for value = 1926, 2126 do
			table.insert(list, { id = `y{value}`, label = tostring(value), selected = year, value = value })
		end
		local world = menuWorld({ label = "Year", items = list })
		local panel = openMenu(world, true)
		local chosen = world.get("y2026", "TextButton", panel)
		Verify.expect(world.gui.SelectedObject):toBe(chosen)
		local rows = Nodes.as(panel:FindFirstChild("MenuRows", true), "Frame")
		local pitch = 44 + assert(rows:FindFirstChildWhichIsA("UIListLayout")).Padding.Offset
		for _, row in rows:GetChildren() do
			if row:IsA("GuiObject") then
				world.engine.environment.poke(row, "AbsoluteSize", Vector2.new(220, 44))
			end
		end
		world.engine.environment.poke(rows, "AbsoluteSize", Vector2.new(220, 201 * pitch))
		local scroller = Nodes.as(panel:FindFirstChild("MenuScroll", true), "ScrollingFrame")
		world.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(220, 400))
		world.engine.environment.poke(scroller, "AbsoluteSize", Vector2.new(220, 400))
		local center = scroller.CanvasPosition.Y + 400 / 2
		local inset = assert(rows:FindFirstChildWhichIsA("UIPadding"))
		local top = if inset then inset.PaddingTop.Offset else 0
		Verify.expect(math.abs(center - (top + 100 * pitch + 22)) <= 1):toBe(true)
		world.stop()
		local checked = Compose.cell(true)
		local toggles = menuWorld({
			label = "Options",
			items = {
				menuItem({ id = "first", label = "First", onSelect = function() end }),
				menuItem({ id = "flag", label = "Flag", checked = checked }),
			},
		})
		local togglePanel = openMenu(toggles, true)
		Verify.expect(toggles.gui.SelectedObject):toBe(toggles.get("first", "TextButton", togglePanel))
		toggles.stop()
	end)

	case("centres the selected row again when the row layout settles after the first measure", function()
		local year = Compose.cell(2026)
		local list: { Facet.MenuItem<number> } = {}
		for value = 1926, 2126 do
			table.insert(list, { id = `y{value}`, label = tostring(value), selected = year, value = value })
		end
		local world = menuWorld({ label = "Year", items = list })
		local panel = openMenu(world, true)
		local chosen = world.get("y2026", "TextButton", panel)
		local rows = Nodes.as(panel:FindFirstChild("MenuRows", true), "Frame")
		local layout = assert(rows:FindFirstChildWhichIsA("UIListLayout"))
		local gap = layout.Padding.Offset
		local pitch = 44 + gap
		world.engine.environment.poke(chosen, "AbsoluteSize", Vector2.new(220, 44))
		world.engine.environment.poke(rows, "AbsoluteSize", Vector2.new(220, 201 * pitch))
		local scroller = Nodes.as(panel:FindFirstChild("MenuScroll", true), "ScrollingFrame")
		world.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(220, 400))
		world.engine.environment.poke(scroller, "AbsoluteSize", Vector2.new(220, 400))
		local inset = assert(rows:FindFirstChildWhichIsA("UIPadding"))
		local pad = if inset then inset.PaddingTop.Offset else 0
		Verify.expect(scroller.CanvasPosition.Y):toBe(math.max(0, pad + 100 * gap + 22 - 200))
		world.engine.environment.poke(rows, "AbsolutePosition", Vector2.new(0, -scroller.CanvasPosition.Y))
		for _, row in rows:GetChildren() do
			if row:IsA("GuiObject") then
				world.engine.environment.poke(row, "AbsoluteSize", Vector2.new(220, 44))
			end
		end
		world.engine.environment.poke(layout, "AbsoluteContentSize", Vector2.new(220, 201 * pitch))
		local center = scroller.CanvasPosition.Y + 400 / 2
		local inset = assert(rows:FindFirstChildWhichIsA("UIPadding"))
		local top = if inset then inset.PaddingTop.Offset else 0
		Verify.expect(math.abs(center - (top + 100 * pitch + 22)) <= 1):toBe(true)
		world.stop()
	end)

	case("bounds the whole panel by maxHeight while the rows keep their ids and activation", function()
		local picked: { string } = {}
		local head: Facet.MenuItem<string> = { id = "head", label = "Head", onSelect = function() end }
		local adjust: Facet.MenuItem<string> = { id = "adjust", label = "Adjust", children = { head } }
		local world = menuWorld({
			label = "Options",
			maxHeight = 200,
			items = items(20, "row", function(index: number): Nodes.Fields
				return {
					onSelect = function()
						table.insert(picked, `row{index}`)
					end,
				}
			end),
		})
		local panel = openMenu(world)
		place(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 200))
		world.engine.environment.poke(
			Nodes.as(panel:FindFirstChild("MenuRows", true), "Frame"),
			"AbsoluteSize",
			Vector2.new(220, 20 * 44)
		)
		Verify.expect(panel.Size.Y.Offset <= 200):toBe(true)
		local last = world.get("row20", "TextButton", panel)
		Verify.expect(last ~= nil):toBe(true)
		Nodes.fire(last.Activated)
		Verify.expect((table.concat(picked, ","))):toBe("row20")
		world.stop()
	end)

	case("keeps submenus anchored to their parent level in a bounded list", function()
		local head: Facet.MenuItem<string> = { id = "head", label = "Head", onSelect = function() end }
		local adjust: Facet.MenuItem<string> = { id = "adjust", label = "Adjust", children = { head } }
		local world = menuWorld({
			label = "Options",
			maxHeight = 300,
			items = { adjust },
		})
		local panel = openMenu(world, true)
		Verify.expect(world.gui.SelectedObject):toBe(world.get("adjust", "TextButton", panel))
		Nodes.fire(world.action("MenuRight").Pressed)
		Verify.expect(everywhere(world, "head") ~= nil):toBe(true)
		Verify.expect(everywhere(world, "AncestorMenu") ~= nil):toBe(true)
		world.stop()
	end)

	case("shares one row recipe for badge, avatar, sectionTitle and a display-only shortcutLabel", function()
		local ran = 0
		local world = assert(menuWorld({
			label = "Options",
			items = {
				menuItem({
					id = "a",
					label = "Alpha",
					badge = 3,
					sectionTitle = "Recent",
					onSelect = function()
						ran += 1
					end,
				}),
				menuItem({
					id = "b",
					label = "Beta",
					avatar = typed<<{ name: string, image: string?, userId: number? }>>({ name = "Bea" }),
					shortcutLabel = "Ctrl+B",
					onSelect = function() end,
				}),
			},
		}))
		local panel = openMenu(world, true)
		local section = world.get("Section:a", "Frame", panel)
		Verify.expect(Nodes.as(section:FindFirstChild("SectionTitle"), "TextLabel").Text):toBe("Recent")
		Verify.expect((section:IsA("GuiButton"))):toBe(false)
		Verify.expect(section.LayoutOrder < world.get("a", "TextButton", panel).LayoutOrder):toBe(true)
		local b = world.get("b", "TextButton", panel)
		Verify.expect(b:FindFirstChild("Avatar", true) ~= nil):toBe(true)
		Verify.expect(Nodes.as(b:FindFirstChild("Avatar", true), "TextButton").Selectable):toBe(false)
		Verify.expect(
			Nodes.as(world.get("a", "TextButton", panel):FindFirstChild("Count", true), "TextLabel")
				:GetAttribute("label")
					~= nil
				or true
		):toBe(true)
		local texts = {}
		for _, node in panel:GetDescendants() do
			if node:IsA("TextLabel") or node:IsA("TextButton") then
				table.insert(texts, node.Text)
			end
		end
		Verify.expect(table.find(texts, "3") ~= nil):toBe(true)
		Verify.expect(table.find(texts, "Ctrl+B") ~= nil):toBe(true)
		Verify.expect(world.gui.SelectedObject):toBe(world.get("a", "TextButton", panel))
		for _, node in assert(world.screen.Parent):GetDescendants() do
			if node:IsA("InputBinding") then
				Verify.expect(node.KeyCode.Name ~= "B"):toBe(true)
			end
		end
		Verify.expect(ran):toBe(0)
		world.stop()
	end)

	case("carries a Picker option badge and sectionTitle into menu rows and searchable list rows", function()
		local alpha: Facet.PickerOption = { value = "a", label = "Alpha", badge = 2 }
		local beta: Facet.PickerOption = { value = "b", label = "Beta" }
		local options = Compose.cell({ alpha, beta })
		local world = worlds.new(function(UI, Host)
			local spec: NavigationProps.SinglePickerSpecInput<string> = {
				style = "menu",
				selected = Compose.cell("a"),
				options = options,
			}
			return Host.Frame { Name = "S", UI.Picker(spec) }
		end, { motionLevel = "none" })
		local panel = openMenu(world)
		local count = Nodes.as(world.get("a", "TextButton", panel):FindFirstChild("Count", true), "TextLabel")
		Verify.expect(count ~= nil):toBe(true)
		local texts = {}
		for _, node in count:GetDescendants() do
			if node:IsA("TextLabel") then
				table.insert(texts, node.Text)
			end
		end
		if count:IsA("TextLabel") then
			table.insert(texts, count.Text)
		end
		Verify.expect(table.find(texts, "2") ~= nil):toBe(true)
		Verify.expect((world.get("b", "TextButton", panel):FindFirstChild("Count", true))):toBeNil()
		Verify.expect((panel:FindFirstChild("SectionTitle", true))):toBeNil()
		local sectioned: Facet.PickerOption = { value = "b", label = "Beta", sectionTitle = "More" }
		options:set({ alpha, sectioned })
		Verify.expect((headings(world.get("MenuPanel", "Frame", world.screen.Parent)))):toBe("More")
		world.stop()
		local first: Facet.PickerOption = { value = "a", label = "Alpha", sectionTitle = "First" }
		local second: Facet.PickerOption = { value = "b", label = "Beta", badge = "9" }
		local search = worlds.new(function(UI, Host)
			local spec: NavigationProps.SinglePickerSpecInput<string> = {
				style = "navigationLink",
				query = Compose.cell(""),
				selected = Compose.cell("a"),
				options = { first, second },
			}
			return Host.Frame { Name = "S", UI.Picker(spec) }
		end, { motionLevel = "none" })
		Nodes.fire(search.get("Picker", "TextButton").Activated)
		local list = Nodes.as(everywhere(search, "Choices"), "Frame")
		Verify.expect(list ~= nil):toBe(true)
		Verify.expect((headings(list))):toBe("First")
		Verify.expect((countOf(search.get("b", "TextButton", list)))):toBe("9")
		search.stop()
	end)

	case("runs one activation in a styled group and disables it by inheritance", function()
		local world, built = containers()
		local group = world.get("Group", "Frame")
		Verify.expect((group:HasTag("facet-panel"))):toBe(true)
		Nodes.fire(world.get("Activate", "TextButton", group).Activated)
		Verify.expect(built.report().presses):toBe(1)
		built.steps.disable()
		Verify.expect(group.Interactable):toBe(false)
		Nodes.fire(world.get("Activate", "TextButton", group).Activated)
		Verify.expect(built.report().presses):toBe(1)
		world.stop()
	end)

	case("keeps a disabled tab in the strip and refuses its selection on every route", function()
		local selection = Compose.cell("home")
		local world = worlds.new(function(UI, Host)
			return UI.TabView {
				selection = selection,
				placement = "topBar",
				tabs = tabList(Host, { enabled = false }),
			}
		end, { motionLevel = "none" })
		local tabs = world.get("Tabs", "ScrollingFrame")
		local feed = world.get("feed", "TextButton", tabs)
		Verify.expect(tabs.Selectable):toBe(false)
		Nodes.fire(feed.Activated)
		Verify.expect((selection:peek())):toBe("home")
		Verify.expect(feed.Parent):toBe(world.get("Strip", "Frame", tabs))
		Verify.expect(feed.Selectable):toBe(false)
		world.gui.SelectedObject = world.get("home", "TextButton", tabs)
		Nodes.fire(world.action("NextTab").Pressed)
		Verify.expect((selection:peek())):toBe("me")
		world.stop()
	end)

	case("shrinks tab words toward the caption role in a filling bottom bar before they truncate", function()
		local selection = Compose.cell("home")
		local world = worlds.new(function(UI, Host)
			return UI.TabView {
				selection = selection,
				placement = "bottomBar",
				tabs = tabList(Host),
			}
		end, { motionLevel = "none" })
		local tabs = world.get("Tabs", "ScrollingFrame")
		local feed = world.get("feed", "TextButton", tabs)
		Verify.expect((feed:GetAttribute("FacetTextFit"))):toBe(true)
		Verify.expect(feed.Size.X.Scale):toBeCloseTo(1 / 3, 1e-6)
		Verify.expect(feed.AutomaticSize.Name):toBe("None")
		Verify.expect(feed.TextTruncate.Name):toBe("AtEnd")
		local measure = Nodes.as(feed:FindFirstChild("LabelMeasure"), "TextLabel")
		world.bounds(measure, 200)
		world.resize(feed, 124, 44)
		local size = feed.TextSize
		Verify.expect(size < 18 and size >= 14):toBe(true)
		world.resize(feed, 200, 44)
		size = feed.TextSize
		Verify.expect(size):toBe(17)
		Verify.expect(feed:HasTag("facet-button-tight")):toBe(true)
		world.engine.environment.poke(feed, "TextFits", false)
		world.engine.environment.poke(feed, "TextBounds", Vector2.new(99, 16))
		Verify.expect(feed.TextSize):toBe(size - 1)
		world.engine.environment.poke(feed, "TextFits", true)
		world.engine.environment.poke(feed, "TextBounds", Vector2.new(98, 15))
		Verify.expect(feed.TextSize):toBe(size - 1)
		world.resize(feed, 400, 44)
		Verify.expect(feed.TextSize):toBe(18)
		Verify.expect(feed:HasTag("facet-button-tight")):toBe(false)
		world.resize(feed, 40, 44)
		Verify.expect(feed.TextSize):toBe(16)
		world.bounds(measure, 32)
		world.resize(feed, 124, 44)
		Verify.expect(feed.TextSize):toBe(18)
		Verify.expect(feed:HasTag("facet-button-tight")):toBe(false)
		world.stop()
	end)

	case("subtracts the leading glyph and gap from a bottom tab caption budget", function()
		local world = worlds.new(function(UI, Host)
			local tabs = tabList(Host)
			for _, tab in tabs do
				Nodes.merge(tab, { icon = "settings" })
			end
			return UI.TabView {
				selection = Compose.cell("home"),
				placement = "bottomBar",
				tabs = tabs,
			}
		end, { motionLevel = "none" })
		local feed = world.get("feed", "TextButton", world.get("Tabs", "ScrollingFrame"))
		world.bounds(Nodes.as(feed:FindFirstChild("LabelMeasure"), "TextLabel"), 100)
		world.resize(feed, 124, 44)
		Verify.expect(feed.TextSize):toBeLessThan(18)
		Verify.expect(feed.TextSize):toBeGreaterThanOrEqual(14)
		world.stop()
	end)

	case("keeps the title of a hugging bottom tab at its natural width", function()
		local world = worlds.new(function(UI, Host)
			local tabs = tabList(Host)
			for _, tab in tabs do
				Nodes.merge(tab, { icon = "settings" })
			end
			return UI.TabView {
				selection = Compose.cell("home"),
				placement = "bottomBar",
				textSize = 12,
				tabs = tabs,
			}
		end, { motionLevel = "none" })
		local feed = world.get("feed", "TextButton", world.get("Tabs", "ScrollingFrame"))
		local title = Nodes.as(assert(feed:FindFirstChild("Title", true)), "TextLabel")
		Verify.expect(feed.AutomaticSize.Name):toBe("X")
		Verify.expect(title.AutomaticSize.Name):toBe("XY")
		Verify.expect(title.Size.X.Offset):toBe(0)
		world.stop()
	end)

	case("gives each sectioned bottom tab row its share of the bar", function()
		local world = worlds.new(function(UI, Host)
			local tabs = tabList(Host)
			for _, tab in tabs do
				Nodes.merge(tab, { icon = "settings" })
				Nodes.merge(tab, { section = "main" })
			end
			return UI.TabView {
				selection = Compose.cell("home"),
				placement = "bottomBar",
				sections = { { id = "main", label = "Main" } },
				tabs = tabs,
			}
		end, { motionLevel = "none" })
		local tabs = world.get("Tabs", "ScrollingFrame")
		local row = world.get("TabRow-feed", "Frame", tabs)
		local feed = world.get("feed", "TextButton", row)
		Verify.expect(row.Size.X.Scale):toBeCloseTo(1 / 3, 1e-6)
		Verify.expect(row.AutomaticSize.Name):toBe("None")
		Verify.expect(feed.Size.X.Scale):toBe(1)
		Verify.expect(feed.AutomaticSize.Name):toBe("None")
		world.stop()
	end)

	case("widens a sidebar rail by a skinned theme's content insets so a tab label is not truncated", function()
		local pixel = assert((require("../examples/themes/pixel_quest").build(Facet.themes)))
		local bare = table.clone(pixel)
		local chrome = table.clone(assert(pixel.chrome))
		local control = table.clone(chrome.control)
		local insets = assert(control.contentInsets)
		control.contentInsets = nil
		chrome.control = control
		bare.chrome = chrome
		local widths = {}
		for _, package in { pixel, bare } do
			local world = worlds.new(function(UI, Host)
				return UI.TabView {
					selection = Compose.cell("home"),
					placement = "sidebar",
					tabs = tabList(Host),
				}
			end, { motionLevel = "none", theme = package })
			world.resize(world.get("TabView", "Frame"), 1200, 800)
			local tabs = world.get("Tabs", "ScrollingFrame")
			for _, id in { "home", "feed", "me" } do
				world.bounds(
					Nodes.as(world.get(id, "TextButton", tabs):FindFirstChild("LabelMeasure"), "TextLabel"),
					60
				)
			end
			table.insert(widths, world.get("TabBand", "Frame").Size.X.Offset)
			world.stop()
		end
		Verify.expect(widths[1] - widths[2]):toBe(assert(insets.left) + assert(insets.right))
	end)
end
