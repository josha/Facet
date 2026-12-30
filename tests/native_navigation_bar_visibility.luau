--!strict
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
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local SharedTypes = require("../src/ui/control_types")
	local Compose = require("../src/vendor/compose/src/core")
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("hides the bar and gives the content the whole view with placement none", function()
		local selected, placement =
			Compose.cell("one"),
			Compose.cell<<"automatic" | "bottomBar" | "bottomBarCompact" | "none" | "sidebar" | "topBar">>("none")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.TabView {
				selection = selected,
				style = "sidebarAdaptable",
				placement = placement,
				tabs = {
					{
						id = "one",
						content = function(): Instance
							return Host.Frame {}
						end,
					},
					{
						id = "two",
						content = function(): Instance
							return Host.Frame {}
						end,
					},
				},
			}
		end)
		local root = Nodes.as(find(world.screen, "TabView"), "Frame")
		world.engine.environment.poke(
			VerifyRoblox.assertInstance(root),
			"AbsoluteSize",
			world.engine.types.Vector2.new(844, 332)
		)
		local T = world.engine.types
		expect(Nodes.as(find(root, "Tabs"), "ScrollingFrame").Visible):toBe(false)
		expect(Nodes.as(find(root, "Content"), "Frame").Position):toBe(T.UDim2.fromOffset(0, 0))
		expect(Nodes.as(find(root, "Content"), "Frame").Size):toBe(T.UDim2.fromScale(1, 1))
		placement:set("topBar")
		expect(Nodes.as(find(root, "Tabs"), "ScrollingFrame").Visible):toBe(true)
		expect(Nodes.as(find(root, "Content"), "Frame").Position):toBe(T.UDim2.fromOffset(0, 52))
		world.stop()
	end)

	case("removes dynamically deleted tab owners and preserves the selected survivor", function()
		local selection, disposed = Compose.cell("one"), 0
		local tabs: FixtureComposeTypes.Value<{ Navigation.Tab }>
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local function content()
				Compose.cleanup(function()
					disposed += 1
				end)
				return Host.Frame {}
			end
			local entries: { Navigation.Tab } = {
				{ id = "one", content = content },
				{ id = "two", content = content },
			}
			local source = Compose.cell(entries)
			tabs = source
			return UI.TabView { selection = selection, tabs = source }
		end)
		selection:set("two")
		selection:set("one")
		tabs:set({ tabs:peek()[1] })
		expect(disposed):toBe(1)
		expect((selection:peek())):toBe("one")
		world.stop()
	end)

	case("shows button help after a pointer rests on it and never on touch", function()
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame "Screen" {
				UI.Button "Plus" { label = "+", help = "Posts this avatar" },
			}
		end)
		local plus = Nodes.as(find(world.screen, "Plus"), "TextButton")
		local Enum = world.engine.types.Enum
		world.engine.environment.poke(world.input, "PreferredInput", Enum.PreferredInput.KeyboardAndMouse)
		world.engine.environment.poke(plus, "GuiState", Enum.GuiState.Hover)
		expect((find(world.screen, "HelpText"))):toBe(nil)
		world.engine.heartbeat:Fire(0.3)
		expect((find(world.screen, "HelpText"))):toBe(nil)
		world.engine.heartbeat:Fire(0.3)
		expect(Nodes.as(find(world.screen, "HelpText"), "TextLabel").Text):toBe("Posts this avatar")
		world.engine.environment.poke(plus, "GuiState", Enum.GuiState.Idle)
		world.settle()
		expect((find(world.screen, "HelpText"))):toBe(nil)
		world.engine.environment.poke(world.input, "PreferredInput", Enum.PreferredInput.Touch)
		world.engine.environment.poke(plus, "GuiState", Enum.GuiState.Hover)
		world.engine.heartbeat:Fire(0.6)
		expect((find(world.screen, "HelpText"))):toBe(nil)
		world.stop()
	end)

	case("takes selection into a modal only for players navigating by selection", function()
		local presented = Compose.cell(false)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local alertProps1: NavigationProps.AlertSpec<unknown> = {
				isPresented = presented,
				title = "Leave race?",
				actions = {
					{ id = "stay", label = "Stay", role = "cancel" },
				},
			}
			return Host.Frame "Screen" {
				UI.Button "Opener" { label = "Open" },
				UI.Alert(alertProps1),
			}
		end)
		presented:set(true)
		expect(world.gui.SelectedObject):toBe(nil)
		presented:set(false)
		world.gui.SelectedObject = Nodes.as(find(world.screen, "Opener"), "TextButton")
		presented:set(true)
		expect(assert(world.gui.SelectedObject).Name):toBe("stay")
		presented:set(false)
		expect(assert(world.gui.SelectedObject).Name):toBe("Opener")
		world.gui.SelectedObject = nil
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Gamepad)
		presented:set(true)
		expect(assert(world.gui.SelectedObject).Name):toBe("stay")
		world.stop()
	end)

	case("clears background selection when a modal opens after pointer input", function()
		local presented = Compose.cell(false)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local alertProps1: NavigationProps.AlertSpec<unknown> = {
				isPresented = presented,
				title = "Confirm",
				actions = { { id = "stay", label = "Stay", role = "cancel" } },
			}
			return Host.Frame {
				UI.Button "Opener" { label = "Open" },
				UI.Alert(alertProps1),
			}
		end)
		world.gui.SelectedObject = Nodes.as(find(world.screen, "Opener"), "TextButton")
		world.engine.environment.fakeOn(world.input, "GetLastInputType", function()
			return world.engine.types.Enum.UserInputType.MouseMovement
		end)
		presented:set(true)
		expect(world.gui.SelectedObject):toBeNil()
		world.settle()
		world.gui.SelectedObject = Nodes.as(find(world.screen, "Opener"), "TextButton")
		expect(world.gui.SelectedObject):toBeNil()
		world.stop()
	end)

	case("hands selection to the shown tab panel and restores it on return", function()
		local selection = Compose.cell("one")
		local world = setup(function(UI: FacetControls)
			return UI.TabView {
				selection = selection,
				tabs = {
					{ id = "one", content = UI.Button "OneAction" { label = "One" } },
					{ id = "two", content = UI.Button "TwoAction" { label = "Two" } },
				},
			}
		end)
		world.gui.SelectedObject = Nodes.as(find(world.screen, "OneAction"), "TextButton")
		selection:set("two")
		expect(assert(world.gui.SelectedObject).Name):toBe("TwoAction")
		selection:set("one")
		expect(assert(world.gui.SelectedObject).Name):toBe("OneAction")
		expect(#world.engine.rejectedSelections()):toBe(0)
		world.stop()
	end)

	case("collapses a nested tab strip into one menu row when its region is short", function()
		local outer, inner = Compose.cell("a"), Compose.cell("x")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.TabView {
				selection = outer,
				tabs = {
					{
						id = "a",
						content = function(): Instance
							local tabs: { Tab } = {
								{ id = "x", label = "Swipe actions", content = Host.Frame "X" {} },
								{ id = "y", label = "Permissions", content = Host.Frame "Y" {} },
							}
							return UI.TabView "Inner" {
								selection = inner,
								tabs = tabs,
							}
						end,
					},
				},
			}
		end)
		local nested = Nodes.as(find(world.screen, "Inner"), "Frame")
		local strip = Nodes.as(find(nested, "Tabs"), "ScrollingFrame")
		world.engine.environment.poke(nested, "AbsoluteSize", world.engine.types.Vector2.new(705, 200))
		expect(strip.Visible):toBe(false)
		expect(find(nested, "TabsMenu") ~= nil):toBe(true)
		world.engine.environment.poke(nested, "AbsoluteSize", world.engine.types.Vector2.new(705, 600))
		expect(strip.Visible):toBe(true)
		expect((find(nested, "TabsMenu"))):toBe(nil)
		world.engine.environment.poke(
			Nodes.as(nested:FindFirstChild("LayoutUnit"), "Frame"),
			"AbsoluteSize",
			world.engine.types.Vector2.new(60, 0.6)
		)
		world.engine.environment.poke(nested, "AbsoluteSize", world.engine.types.Vector2.new(423, 360))
		expect(strip.Visible):toBe(true)
		expect((find(nested, "TabsMenu"))):toBe(nil)
		world.engine.environment.poke(nested, "AbsoluteSize", world.engine.types.Vector2.new(423, 240))
		expect(strip.Visible):toBe(false)
		world.stop()
	end)

	case("pauses repeating progress motion while its retained tab is hidden", function()
		local selection = Compose.cell("one")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.TabView {
				selection = selection,
				tabs = {
					{
						id = "one",
						content = UI.ProgressView "Spinner" { presentation = "spinner" },
					},
					{ id = "two", content = Host.Frame "Two" {} },
				},
			}
		end)
		local spinner = Nodes.as(find(world.screen, "Spinner"), "Frame")
		local function snapshot()
			local values: { [Instance]: string } = {}
			for _, node in spinner:GetDescendants() do
				if node:IsA("GuiObject") then
					values[node] = `{node.BackgroundTransparency}|{node.Rotation}|{node.Size}|{node.Position}`
				end
			end
			return values
		end
		local function changed(before: { [Instance]: string }, after: { [Instance]: string })
			local count = 0
			for node, value in before do
				if after[node] ~= value then
					count += 1
				end
			end
			return count
		end
		local function advance()
			for _ = 1, 10 do
				world.engine.heartbeat:Fire(1 / 30)
			end
		end
		local shown = snapshot()
		advance()
		expect(changed(shown, snapshot()) > 0):toBe(true)
		selection:set("two")
		advance()
		local hidden = snapshot()
		advance()
		expect((changed(hidden, snapshot()))):toBe(0)
		selection:set("one")
		local returned = snapshot()
		advance()
		expect(changed(returned, snapshot()) > 0):toBe(true)
		world.stop()
	end)

	case("queues callouts by priority and retires once without writing model facts", function()
		local seen, used, retired = Compose.cell(false), Compose.cell(false), {}
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local anchor = UI.Button "Anchor" { label = "Anchor" }
			return Host.Frame {
				anchor,
				UI.Callout {
					anchor = Nodes.as(anchor, "GuiObject"),
					seen = seen,
					priority = 1,
					content = function(): Instance
						return Host.TextLabel "FirstTip" {}
					end,
					onRetire = function(reason: "action" | "dismissed" | "featureUsed" | "seen" | "tapAway")
						table.insert(retired, "low:" .. reason)
					end,
				},
				UI.Callout {
					anchor = Nodes.as(anchor, "GuiObject"),
					featureUsed = used,
					priority = 2,
					content = function(): Instance
						return Host.TextLabel "PriorityTip" {}
					end,
					onRetire = function(reason: "action" | "dismissed" | "featureUsed" | "seen" | "tapAway")
						table.insert(retired, "high:" .. reason)
					end,
				},
			}
		end)
		expect((find(world.screen, "FirstTip"))):toBe(nil)
		expect(find(world.screen, "PriorityTip") ~= nil):toBe(true)
		used:set(true)
		world.settle()
		expect((find(world.screen, "PriorityTip"))):toBe(nil)
		expect(find(world.screen, "FirstTip") ~= nil):toBe(true)
		Nodes.fire(Nodes.as(find(world.screen, "Dismiss"), "TextButton").Activated)
		expect(#retired):toBe(2)
		expect((seen:peek())):toBe(false)
		world.stop()
		expect(#retired):toBe(2)
	end)

	case("keeps sheet content in a native flex remainder and explicit close operable", function()
		local presented, detent = Compose.cell(true), Compose.cell("medium")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.Sheet {
				isPresented = presented,
				detent = detent,
				title = "Details",
				closeButton = true,
				interactiveDismissDisabled = true,
				content = function(): Instance
					return Host.ScrollingFrame "DetailBody" {}
				end,
			}
		end)
		expect(assert(find(world.screen, "DetailBody")):IsDescendantOf(assert(find(world.screen, "SheetFlow")))):toBe(
			true
		)
		local body = Nodes.as(find(world.screen, "SheetContent"), "ScrollingFrame")
		expect(body.ClassName):toBe("ScrollingFrame")
		expect(body.AutomaticCanvasSize):toBe(world.engine.types.Enum.AutomaticSize.None)
		world.engine.environment.poke(
			assert(find(world.screen, "SheetFlow")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(400, 1800)
		)
		expect(body.CanvasSize.Y.Offset):toBe(1800)
		expect(find(body, "UIListLayout") ~= nil):toBe(true)
		expect(Nodes.as(find(find(world.screen, "SheetContent"), "UIFlexItem"), "UIFlexItem").FlexMode):toBe(
			world.engine.types.Enum.UIFlexMode.Fill
		)
		expect((find(world.screen, "Size"))):toBe(nil)
		expect(assert(assert(find(world.screen, "Close")).Parent).Name):toBe("Header")
		local grabber = Nodes.as(find(world.screen, "Grabber"), "TextButton")
		expect((grabber:GetAttribute("AccessibleLabel"))):toBe("Resize: Medium")
		expect(grabber.Selectable or grabber.Visible):toBe(false)
		expect(grabber.Size.Y.Offset >= 44 and grabber.Size.X.Offset >= 44):toBe(true)
		expect((detent:peek())):toBe("medium")
		Nodes.fire(Nodes.as(find(world.screen, "Close"), "TextButton").Activated)
		expect((presented:peek())):toBe(false)
		world.stop()
	end)

	case("contains failed alert factories and accepts a later valid presentation", function()
		local item, disposed = Compose.cell<<{ id: string }?>>(nil), 0
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local controlProps: NavigationProps.AlertSpec<{ id: string }> = {
				item = item,
				title = function(value)
					return value.id
				end,
				content = function(value): Instance
					Compose.cleanup(function()
						disposed += 1
					end)
					if value.id == "bad" then
						error("invalid content")
					end
					return Host.Frame "Recovered" {}
				end,
			}
			local Alert: SharedTypes.AlertBuilder = UI.Alert
			return Alert<<{ id: string }>>(controlProps)
		end)
		item:set({ id = "bad" })
		expect((item:peek())):toBe(nil)
		expect(disposed):toBe(1)
		item:set({ id = "good" })
		expect(find(world.screen, "Recovered") ~= nil):toBe(true)
		world.stop()
		expect(disposed):toBe(2)
	end)

	case("wraps alert actions and bounds long message scrolling to native measurements", function()
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.AlertSpec<unknown> = {
				isPresented = Compose.cell(true),
				message = string.rep("Long message ", 100),
				actions = {
					{ id = "Cancel", label = "Cancel", role = "cancel" },
					{ id = "Accept", label = "Continue" },
				},
			}
			return UI.Alert(controlProps)
		end)
		world.engine.environment.poke(
			assert(find(world.screen, "AlertModal")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(360, 240)
		)
		world.engine.environment.poke(
			assert(find(world.screen, "Actions")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(320, 96)
		)
		world.engine.environment.poke(
			assert(find(world.screen, "AlertContent")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(320, 1000)
		)
		expect(Nodes.as(find(find(world.screen, "Actions"), "UIListLayout"), "UIListLayout").FillDirection):toBe(
			world.engine.types.Enum.FillDirection.Vertical
		)
		expect(
			Nodes.as(find(world.screen, "Cancel"), "TextButton").LayoutOrder
				> Nodes.as(find(world.screen, "Accept"), "TextButton").LayoutOrder
		):toBe(true)
		local message = Nodes.as(find(world.screen, "AlertMessage"), "ScrollingFrame")
		expect(message.Size.Y.Offset < 100):toBe(true)
		world.stop()
	end)
end
