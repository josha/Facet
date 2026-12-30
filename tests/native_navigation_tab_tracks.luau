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
	type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local Compose = require("../src/vendor/compose/src/core")
	local noop = require("./native_navigation_fixtures").noop
	local menuCommand = require("./native_navigation_fixtures").menuCommand
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("places floating tab tracks and marks inside phone and landscape bounds", function()
		local selected = Compose.cell("games")
		local placement = Compose.cell<<Navigation.Placement>>("bottomBar")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local spec: NavigationProps.TabViewSpec = {
				selection = selected,
				placement = placement,
				track = "floating",
				indicator = "mark",
				labelPlacement = "belowIcon",
				controlSize = "compact",
				railWidth = 140,
				tabs = {
					typed<<Navigation.Tab>>({
						id = "games",
						label = "Games",
						icon = "view.grid",
						badge = 1,
						badgeAnchor = "topLeading",
						content = function()
							return Host.Frame {}
						end,
					}),
					typed<<Navigation.Tab>>({
						id = "profile",
						label = "Profile",
						icon = "person",
						content = function()
							return Host.Frame {}
						end,
					}),
				},
			}
			return UI.TabView "Floating"(spec)
		end, { motionLevel = "none" })
		local root = Nodes.as(find(world.screen, "Floating"), "Frame")
		local Vector2, UDim2 = world.engine.types.Vector2, world.engine.types.UDim2
		for _, size in { Vector2.new(320, 640), Vector2.new(390, 844) } do
			world.engine.environment.poke(VerifyRoblox.assertInstance(root), "AbsoluteSize", size)
			local track, tabs = Nodes.as(find(root, "Track"), "Frame"), Nodes.as(find(root, "Tabs"), "ScrollingFrame")
			expect(track.Visible):toBe(true)
			expect(track.Position):toBe(UDim2.new(0, 16, 1, -76))
			expect(track.Size):toBe(UDim2.new(1, -32, 0, 64))
			expect(Nodes.as(find(root, "TabBand"), "Frame").Position):toBe(track.Position)
			expect(Nodes.as(find(root, "TabBand"), "Frame").Size):toBe(track.Size)
			expect(tabs.Size):toBe(UDim2.fromScale(1, 1))
			expect(assert(track:FindFirstChildWhichIsA("UICorner")).CornerRadius.Offset):toBe(20)
			local button = Nodes.as(find(tabs, "games"), "TextButton")
			expect(button:HasTag("facet-selected")):toBe(false)
			expect(button:HasTag("facet-tab-filled")):toBe(false)
			local mark = Nodes.as(find(button, "SelectionIndicator"), "Frame")
			expect(mark ~= nil):toBe(true)
			expect(mark.Size):toBe(UDim2.fromOffset(20, 4))
			expect(mark.AnchorPoint):toBe(Vector2.new(0.5, 1))
			expect(mark.Position):toBe(UDim2.new(0.5, 0, 0, -4))
			expect(assert(mark:FindFirstChildWhichIsA("UICorner")).CornerRadius.Offset):toBe(2)
			expect(Nodes.as(find(button, "Corner"), "Frame").Position):toBe(UDim2.fromScale(0, 0))
			expect((Nodes.as(assert(root:FindFirstChild("Content")), "Frame")).Size.Y.Offset):toBe(-84)
		end
		placement:set("sidebar")
		world.engine.environment.poke(VerifyRoblox.assertInstance(root), "AbsoluteSize", Vector2.new(844, 390))
		local track = Nodes.as(find(root, "Track"), "Frame")
		expect(track.Position):toBe(UDim2.fromOffset(8, 8))
		expect(track.Size):toBe(UDim2.new(0, 124, 1, -16))
		local mark = Nodes.as(find(find(root, "games"), "SelectionIndicator"), "Frame")
		expect(mark.Position):toBe(UDim2.fromOffset(8, 4))
		expect(mark.Size):toBe(UDim2.new(1, -16, 1, -8))
		selected:set("profile")
		expect(find(find(root, "games"), "SelectionIndicator")):toBeNil()
		expect(find(find(root, "profile"), "SelectionIndicator") ~= nil):toBe(true)
		world.stop()
	end)

	case("keeps large icon tabs inside the bottom band", function()
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local tab: Navigation.Tab = {
				id = "games",
				label = "Games",
				icon = "star",
				content = function()
					return Host.Frame {}
				end,
			}
			local spec: NavigationProps.TabViewSpec = {
				selection = Compose.cell("games"),
				placement = "bottomBar",
				controlSize = "large",
				iconOnly = true,
				tabs = { tab },
			}
			return UI.TabView "LargeTabs"(spec)
		end)
		local root = Nodes.as(find(world.screen, "LargeTabs"), "Frame")
		local band = Nodes.as(find(root, "TabBand"), "Frame")
		expect(Nodes.as(find(root, "games"), "TextButton").Size.Y.Offset):toBe(56)
		expect(band.Size.Y.Offset):toBe(56)
		expect(band.Position.Y.Offset):toBe(-56)
		expect(Nodes.as(root:FindFirstChild("Content"), "Frame").Size.Y.Offset):toBe(-64)
		world.stop()
	end)

	case("slides the tab bar out before the content grows and back in when placement returns", function()
		local placement = Compose.cell<<Navigation.Placement>>("bottomBar")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local spec: NavigationProps.TabViewSpec = {
				selection = Compose.cell("games"),
				placement = placement,
				tabs = {
					typed<<Navigation.Tab>>({
						id = "games",
						label = "Games",
						content = function()
							return Host.Frame {}
						end,
					}),
					typed<<Navigation.Tab>>({
						id = "profile",
						label = "Profile",
						content = function()
							return Host.Frame {}
						end,
					}),
				},
			}
			return UI.TabView "Chrome"(spec)
		end, { motionLevel = "normal" })
		local root = Nodes.as(find(world.screen, "Chrome"), "Frame")
		world.engine.environment.poke(
			VerifyRoblox.assertInstance(root),
			"AbsoluteSize",
			world.engine.types.Vector2.new(390, 760)
		)
		world.settle()
		local band, content =
			Nodes.as(find(root, "TabBand"), "Frame"), Nodes.as(assert(root:FindFirstChild("Content")), "Frame")
		local rest, inset = band.Position, content.Size
		placement:set("none")
		expect(band.Position):toBe(rest)
		expect(content.Size):toBe(inset)
		world.engine.heartbeat:Fire(1 / 60)
		world.engine.heartbeat:Fire(1 / 60)
		expect(band.Position.Y.Offset > rest.Y.Offset):toBe(true)
		expect(content.Size):toBe(inset)
		world.settle()
		expect(Nodes.as(find(root, "Tabs"), "ScrollingFrame").Visible):toBe(false)
		expect(content.Size):toBe(world.engine.types.UDim2.fromScale(1, 1))
		placement:set("bottomBar")
		expect(Nodes.as(find(root, "Tabs"), "ScrollingFrame").Visible):toBe(true)
		expect(content.Size):toBe(inset)
		expect(band.Position.Y.Offset > rest.Y.Offset):toBe(true)
		world.settle()
		expect(band.Position):toBe(rest)
		world.stop()
	end)

	case("uses themed mark spacing and all badge corners without changing the default track", function()
		local themes = require("../src/ui/themes")(Compose)
		local package = themes.neutralPackage()
		local metrics = assert(package.metrics.controls)
		metrics.tabBottomTrack = { height = 96, sideInset = 20, bottomInset = 18, radius = 0, contentGap = 10 }
		metrics.tabMark = { width = 24, height = 6, gap = 5, radius = 0 }
		local track = Compose.cell<<"automatic" | "floating">>("floating")
		local indicator = Compose.cell<<Navigation.TabSelectionIndicator>>("mark")
		local anchor = Compose.cell<<"topLeading" | "topTrailing" | "bottomLeading" | "bottomTrailing">>("topTrailing")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local spec: NavigationProps.TabViewSpec = {
				selection = Compose.cell("one"),
				placement = "bottomBar",
				track = track,
				indicator = indicator,
				indicatorPlacement = "belowIcon",
				labelPlacement = "belowIcon",
				controlSize = "compact",
				tabs = {
					typed<<Navigation.Tab>>({
						id = "one",
						label = "One",
						icon = "person",
						badge = 1,
						badgeAnchor = anchor,
						content = function()
							return Host.Frame {}
						end,
					}),
				},
			}
			return UI.TabView "ThemedTabs"(spec)
		end, { theme = assert((themes.define(package))), motionLevel = "none" })
		local root = Nodes.as(find(world.screen, "ThemedTabs"), "Frame")
		local D2, V2 = world.engine.types.UDim2, world.engine.types.Vector2
		for _, size in { V2.new(320, 640), V2.new(390, 844), V2.new(844, 390) } do
			world.engine.environment.poke(VerifyRoblox.assertInstance(root), "AbsoluteSize", size)
			local plate = Nodes.as(find(root, "Track"), "Frame")
			expect(plate.Position):toBe(D2.new(0, 20, 1, -114))
			expect(plate.Size):toBe(D2.new(1, -40, 0, 96))
			expect(size.X + plate.Size.X.Offset > 0):toBe(true)
			expect(size.Y + plate.Position.Y.Offset >= 0):toBe(true)
			expect(assert(plate:FindFirstChildWhichIsA("UICorner")).CornerRadius.Offset):toBe(0)
			expect(Nodes.as(root:FindFirstChild("Content"), "Frame").Size.Y.Offset):toBe(-124)
		end
		local button = Nodes.as(find(root, "one"), "TextButton")
		local mark = Nodes.as(find(button, "SelectionIndicator"), "Frame")
		expect(mark.Position):toBe(D2.new(0.5, 0, 1, 5))
		expect(mark.AnchorPoint):toBe(V2.new(0.5, 0))
		expect(mark.Size):toBe(D2.fromOffset(24, 6))
		local flow = assert(Nodes.as(find(button, "Content"), "Frame"):FindFirstChildWhichIsA("UIListLayout"))
		expect(flow.Padding.Offset >= 16):toBe(true)
		local function checkCorner(
			choice: "topLeading" | "topTrailing" | "bottomLeading" | "bottomTrailing",
			x: number,
			y: number
		)
			anchor:set(choice)
			expect(Nodes.as(find(button, "Corner"), "Frame").Position):toBe(D2.fromScale(x, y))
		end
		checkCorner("topLeading", 0, 0)
		checkCorner("topTrailing", 1, 0)
		checkCorner("bottomLeading", 0, 1)
		checkCorner("bottomTrailing", 1, 1)
		anchor:set("topTrailing")
		track:set("automatic")
		indicator:set("automatic")
		expect(find(button, "SelectionIndicator")):toBeNil()
		expect(Nodes.as(find(root, "Track"), "Frame").Visible):toBe(false)
		expect(Nodes.as(find(root, "Tabs"), "ScrollingFrame").Position.X.Offset):toBe(0)
		expect(Nodes.as(find(root, "Tabs"), "ScrollingFrame").Size.X.Offset):toBe(0)
		expect(button:HasTag("facet-tab-filled")):toBe(true)
		world.stop()
	end)

	case("bounds bottom tab captions and ellipsizes them inside every phone slot", function()
		for _, width in { 320, 360, 375, 389, 430 } do
			local world = setup(function(UI: FacetControls, Host: RobloxHost)
				local tabs: { Navigation.Tab } = {}
				for _, label in { "Discover", "Avatar", "Chat", "Flap" } do
					table.insert(tabs, {
						id = label,
						label = label,
						icon = "person",
						content = function()
							return Host.Frame {}
						end,
					})
				end
				return UI.TabView {
					selection = Compose.cell("Discover"),
					placement = "bottomBar",
					tabs = tabs,
				}
			end)
			local bar = Nodes.as(find(world.screen, "Tabs"), "ScrollingFrame")
			world.engine.environment.poke(bar, "AbsoluteSize", world.engine.types.Vector2.new(width, 70))
			local button = Nodes.as(find(bar, "Discover"), "TextButton")
			world.engine.environment.poke(button, "AbsoluteSize", world.engine.types.Vector2.new(width / 4 - 4, 44))
			world.engine.environment.poke(
				assert(find(button, "Content")),
				"AbsoluteSize",
				world.engine.types.Vector2.new(width / 4 - 4, 44)
			)
			local title = Nodes.as(find(button, "Title"), "TextLabel")
			expect(title.Size.X.Scale):toBe(0)
			expect(title.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
			expect(title.TextTruncate):toBe(world.engine.types.Enum.TextTruncate.AtEnd)
			expect(title.Size.X.Offset > 0 and title.Size.X.Offset < width / 4 - 4):toBe(true)
			world.stop()
		end
	end)

	case("stacks destination labels below icons in an equal phone bar", function()
		local choice = Compose.cell<<"belowIcon" | "besideIcon">>("belowIcon")
		local selection = Compose.cell("games")
		local textSize = Compose.cell(32)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local function page(): Instance
				return Host.Frame {}
			end
			local tabs: { Navigation.Tab } = {
				{ id = "games", label = "Games", icon = "view.list", badge = 3, content = page },
				{ id = "profile", label = "Profile", icon = "person", content = page },
				{ id = "settings", label = "Settings", icon = "settings", content = page },
			}
			local props: NavigationProps.TabViewSpec = {
				selection = selection,
				labelPlacement = choice,
				textSize = textSize,
				placement = "bottomBar",
				tabs = tabs,
			}
			return UI.TabView(props)
		end)
		local bar = Nodes.as(find(world.screen, "Tabs"), "ScrollingFrame")
		world.engine.environment.poke(bar, "AbsoluteSize", world.engine.types.Vector2.new(389, 80))
		for _, id in { "games", "profile", "settings" } do
			local button = Nodes.as(find(bar, id), "TextButton")
			expect(button.Size.X.Scale):toBe(world.engine.types.UDim.new(1 / 3, 0).Scale)
			expect(Nodes.as(find(button, "Title"), "TextLabel").Size.Y.Offset >= 32):toBe(true)
			expect(button.Size.Y.Offset >= 72):toBe(true)
			expect(
				assert(Nodes.as(find(button, "Content"), "Frame"):FindFirstChildWhichIsA("UIListLayout")).FillDirection
			):toBe(world.engine.types.Enum.FillDirection.Vertical)
			expect(Nodes.as(find(button, "Title"), "TextLabel").Size.X.Scale):toBe(1)
		end
		textSize:set(16)
		expect(Nodes.as(find(find(bar, "games"), "Title"), "TextLabel").Size.Y.Offset >= 16):toBe(true)
		expect(Nodes.as(find(bar, "games"), "TextButton").Size.Y.Offset < 72):toBe(true)
		Nodes.fire(Nodes.as(find(bar, "profile"), "TextButton").Activated)
		expect(selection:peek()):toBe("profile")
		choice:set("besideIcon")
		expect(
			assert(Nodes.as(find(find(bar, "games"), "Content"), "Frame"):FindFirstChildWhichIsA("UIListLayout")).FillDirection
		):toBe(world.engine.types.Enum.FillDirection.Horizontal)
		world.stop()
	end)

	case("keeps five lower phone commands and Close inside the safe modal room", function()
		local opened = Compose.cell(true)
		local world = setup(function(UI: FacetControls)
			local items: { Navigation.MenuItem<string> } = {}
			for _, id in { "swap", "pass", "zoom", "help", "resign" } do
				local command: Navigation.MenuCommand = { id = id, label = id, onSelect = noop }
				table.insert(items, command)
			end
			local controlProps: NavigationProps.MenuSpec<string> = { isPresented = opened, items = items }
			return UI.Menu(controlProps)
		end)
		world.engine.environment.poke(world.screen, "AbsoluteSize", world.engine.types.Vector2.new(389, 704))
		world.engine.environment.poke(world.input, "TouchEnabled", true)
		world.engine.environment.poke(world.input, "MouseEnabled", false)
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Touch)
		local panel = Nodes.as(find(world.screen, "MenuPanel"), "Frame")
		world.engine.environment.poke(assert(panel.Parent), "AbsoluteSize", world.engine.types.Vector2.new(389, 704))
		world.engine.environment.poke(
			assert(find(panel, "MenuRows")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(349, 320)
		)
		world.engine.environment.poke(panel, "AbsoluteSize", world.engine.types.Vector2.new(365, panel.Size.Y.Offset))
		expect(panel.Size.Y.Offset):toBeLessThanOrEqual(704 - 24)
		expect(panel.Size.X.Scale):toBe(1)
		expect(find(panel, "CloseCommand") ~= nil):toBe(true)
		Nodes.fire(Nodes.as(find(panel, "resign"), "TextButton").Activated)
		expect(opened:peek()):toBe(false)
		world.stop()
	end)

	case("limits the default menu Close to sheets and retains explicit overrides", function()
		local opened = Compose.cell(true)
		local world = setup(function(UI: FacetControls)
			local command: Navigation.MenuCommand = menuCommand("action", "Action")
			local spec: NavigationProps.MenuSpec<string> = {
				isPresented = opened,
				items = { command },
			}
			return UI.Menu(spec)
		end)
		local command = Nodes.maybe(find(world.screen, "CloseCommand"), "TextButton")
		expect(command == nil or not command.Visible):toBe(true)
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Touch)
		command = Nodes.as(find(world.screen, "CloseCommand"), "TextButton")
		expect(command ~= nil):toBe(true)
		expect(command.Visible):toBe(true)
		expect(command.Text):toBe("")
		expect(command:GetAttribute("label")):toBe("Close")
		Nodes.fire(command.Activated)
		expect(opened:peek()):toBe(false)
		world.stop()
		for _, override in { true, false } do
			opened:set(true)
			local explicit = setup(function(UI: FacetControls)
				local command: Navigation.MenuCommand = menuCommand("action", "Action")
				local spec: NavigationProps.MenuSpec<string> = {
					isPresented = opened,
					closeButton = override,
					items = { command },
				}
				return UI.Menu(spec)
			end)
			local close = Nodes.maybe(find(explicit.screen, "CloseCommand"), "TextButton")
			expect(close ~= nil and close.Visible):toBe(override)
			explicit.engine.environment.poke(
				explicit.input,
				"PreferredInput",
				explicit.engine.types.Enum.PreferredInput.Touch
			)
			close = Nodes.maybe(find(explicit.screen, "CloseCommand"), "TextButton")
			expect(close ~= nil and close.Visible):toBe(override)
			explicit.stop()
		end
		opened:set(true)
		world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.Sheet {
				isPresented = opened,
				detent = Compose.cell("medium"),
				placement = "center",
				content = function(): Instance
					return Host.Frame {}
				end,
			}
		end)
		Nodes.fire(Nodes.as(find(world.screen, "Close"), "TextButton").Activated)
		expect(opened:peek()):toBe(false)
		world.stop()
	end)
end
