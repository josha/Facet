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
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local NavigationFixtures = require("../src/ui/navigation_types")
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local SharedTypes = require("../src/ui/control_types")
	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local StandardIcons = require("../examples/standard_icons")
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")
	local menuItem: (FixtureNavigationTypes.MenuItem<string>) -> FixtureNavigationTypes.MenuItem<string> = typed

	case("accepts a fresh route object after departure and during reversal", function()
		local path = Compose.cell({})
		local world = setup(function(UI)
			local controlProps: NavigationProps.NavigationStackSpec<number> = {
				path = path,
				root = typed<<NavigationFixtures.NavigationDestination<number>>>({
					content = function()
						return UI.Button { label = "Root" }
					end,
				}),
				destinations = {
					match = typed<<NavigationFixtures.NavigationDestination<number>>>({
						content = function()
							return UI.Button "Counter" { label = "Counter" }
						end,
					}),
				},
			}
			return UI.NavigationStack(controlProps)
		end)
		for _, completed in { true, false } do
			path:set({ { id = "match", value = 1 } })
			world.settle()
			path:set({})
			if completed then
				world.settle()
			else
				world.engine.heartbeat:Fire(1 / 60)
			end
			path:set({ { id = "match", value = 1 } })
			world.settle()
			local panels = 0
			for _, node in world.screen:GetDescendants() do
				if node.Name == "match" then
					panels += 1
					expect(Nodes.as(node, "Frame").Interactable):toBe(true)
					expect(Nodes.as(node, "Frame").Visible):toBe(true)
				end
			end
			expect(panels):toBe(1)
		end
		world.stop()
	end)

	case("prepares CollapsibleView chrome before content paints without travel", function()
		for _, level in { "normal", "limited", "none" } do
			local expanded = Compose.cell(false)
			local world = setup(function(UI: FacetControls, _, engine)
				return UI.CollapsibleView "Summary" {
					expanded = expanded,
					label = "Summary",
					content = function(): Instance
						return UI.Text "Copy" {
							text = "The copy must keep its final content width.",
							Size = engine.types.UDim2.new(1, 0, 0, 0),
							AutomaticSize = engine.types.Enum.AutomaticSize.Y,
							TextWrapped = true,
						}
					end,
				}
			end, { motionLevel = level })
			world.engine.environment.poke(world.screen, "AbsoluteSize", world.engine.types.Vector2.new(960, 720))
			world.engine.environment.poke(
				assert(find(world.screen, "Summary")),
				"AbsoluteSize",
				world.engine.types.Vector2.new(240, 44)
			)
			expanded:set(true)
			local panel, fade =
				Nodes.as(find(world.screen, "Expanded"), "Frame"), Nodes.as(find(world.screen, "ExpandedFade"), "Frame")
			local content = Nodes.as(find(panel, "ContentBox"), "Frame")
			local V2 = world.engine.types.Vector2.new
			world.engine.environment.poke(panel, "AbsoluteSize", V2(360, 200))
			world.engine.environment.poke(content, "AbsoluteSize", V2(360, 200))
			expect(fadeKit.of(panel)):toBe(1)
			world.engine.heartbeat:Fire(1 / 60)
			world.engine.environment.poke(content, "AbsoluteSize", V2(328, 168))
			world.engine.environment.poke(assert(find(panel, "Copy")), "AbsoluteSize", V2(296, 48))
			world.engine.heartbeat:Fire(1 / 60)
			expect(fadeKit.of(panel)):toBe(1)
			for _ = 1, 6 do
				world.engine.heartbeat:Fire(1 / 60)
				expect(panel.Size.X.Offset):toBe(360)
				expect(panel.Size.Y.Offset):toBe(44)
			end
			world.settle()
			expect(fadeKit.of(panel)):toBe(0)
			expect(fade.Size.X.Offset):toBe(328)
			expanded:set(false)
			world.settle()
			expect(find(world.screen, "Expanded")):toBe(nil)
			world.stop()
		end
	end)

	case("selects enabled picker values once and honors changing veto", function()
		local selected, changes = Compose.cell("one"), 0
		local world = setup(function(UI: FacetControls)
			local spec: NavigationProps.SinglePickerSpec<string> = {
				selected = selected,
				style = "segmented",
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "one", label = "One" }),
					typed<<Navigation.PickerOption<string>>>({ value = "two", label = "Two" }),
					typed<<Navigation.PickerOption<string>>>({ value = "three", label = "Three", enabled = false }),
				},
				onChanging = function(value: string)
					return value ~= "one"
				end,
				onChange = function()
					changes += 1
				end,
			}
			return UI.Picker(spec)
		end)
		Nodes.fire(Nodes.as(find(world.screen, "three"), "TextButton").Activated)
		expect((selected:peek())):toBe("one")
		Nodes.fire(Nodes.as(find(world.screen, "two"), "TextButton").Activated)
		Nodes.fire(Nodes.as(find(world.screen, "two"), "TextButton").Activated)
		Nodes.fire(Nodes.as(find(world.screen, "one"), "TextButton").Activated)
		expect((selected:peek())):toBe("two")
		expect(changes):toBe(1)
		world.stop()
	end)

	case("shows a labelled segmented picker beside its label and a labelled list above it", function()
		local selected = Compose.cell("one")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local pickerProps1: NavigationProps.SinglePickerSpec<string> = {
				label = "Mode",
				LayoutOrder = 3,
				selected = selected,
				style = "segmented",
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "one", label = "One", icon = "edit" }),
					typed<<Navigation.PickerOption<string>>>({ value = "two", label = "Two", icon = "edit" }),
				},
			}
			local pickerProps2: NavigationProps.SinglePickerSpec<string> = {
				label = "Group",
				selected = selected,
				style = "inline",
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "one", label = "One", icon = "edit" }),
					typed<<Navigation.PickerOption<string>>>({ value = "two", label = "Two", icon = "edit" }),
				},
			}
			return Host.Frame {
				UI.Picker "Segments"(pickerProps1),
				UI.Picker "List"(pickerProps2),
			}
		end)
		local segments = Nodes.as(find(world.screen, "Segments"), "Frame")
		expect(segments.LayoutOrder):toBe(3)
		expect(Nodes.as(segments:FindFirstChild("Label"), "TextLabel").Text):toBe("Mode")
		local options = Nodes.as(segments:FindFirstChild("Options"), "ScrollingFrame")
		expect((options:HasTag("facet-segmented"))):toBe(true)
		expect(
			assert(Nodes.as(segments:FindFirstChild("Label"), "TextLabel"):FindFirstChildWhichIsA("UIFlexItem")).FlexMode
		):toBe(world.engine.types.Enum.UIFlexMode.Grow)
		expect(assert(segments:FindFirstChildWhichIsA("UIListLayout")).Wraps):toBe(true)
		expect(options.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.X)
		expect(options.Size.Y.Offset):toBe(50)
		expect(Nodes.as(find(options, "one"), "TextButton").Size.Y.Offset + 6):toBe(options.Size.Y.Offset)
		expect(assert(segments:FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(
			world.engine.types.Enum.FillDirection.Horizontal
		)
		local list = Nodes.as(find(world.screen, "List"), "Frame")
		expect(Nodes.as(list:FindFirstChild("Label"), "TextLabel").Text):toBe("Group")
		expect(assert(list:FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(
			world.engine.types.Enum.FillDirection.Vertical
		)
		local Horizontal = world.engine.types.Enum.HorizontalAlignment
		local function alignment(button: Instance?)
			return assert(
				Nodes.as(assert(Nodes.as(button, "TextButton"):FindFirstChild("Content")), "Frame")
					:FindFirstChildWhichIsA("UIListLayout")
			).HorizontalAlignment
		end
		expect((alignment(Nodes.as(find(segments, "one"), "TextButton")))):toBe(Horizontal.Center)
		expect((alignment(Nodes.as(find(list, "one"), "TextButton")))):toBe(Horizontal.Left)
		Nodes.fire(Nodes.as(find(segments, "two"), "TextButton").Activated)
		expect((selected:peek())):toBe("two")
		world.stop()
	end)

	case("mounts menus in the native layer, traverses submenus and closes after action", function()
		local opened, count = Compose.cell(false), 0
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.MenuSpec<string> = {
				isPresented = opened,
				items = {
					menuItem({
						id = "Nested",
						label = "Nested",
						children = typed<<{ FixtureNavigationTypes.MenuItem<string> }>>({
							{
								id = "Run",
								label = "Run",
								onSelect = function()
									count += 1
								end,
							},
						}),
					}),
				},
			}
			return UI.Menu(controlProps)
		end)
		opened:set(true)
		local panel = Nodes.as(find(world.screen, "MenuPanel"), "Frame")
		expect(assert(panel.Parent).Parent):toBe(world.screen)
		Nodes.fire(Nodes.as(find(world.screen, "Nested"), "TextButton").Activated)
		Nodes.fire(Nodes.as(find(world.screen, "Run"), "TextButton").Activated)
		expect(count):toBe(1)
		expect((opened:peek())):toBe(false)
		world.settle()
		expect((find(world.screen, "MenuPanel"))):toBe(nil)
		world.stop()
	end)

	case("traps all modal selection directions and restores surviving focus on Back", function()
		local presented = Compose.cell(false)
		local cancelled = 0
		local world = setup(function(UI: FacetControls, Host: RobloxHost, _, gui)
			local button = UI.Button "Original" { label = "Original" }
			gui.SelectedObject = button
			local alertProps1: NavigationProps.AlertSpec<unknown> = {
				isPresented = presented,
				title = "Confirm",
				actions = {
					{ id = "Disabled", label = "No", enabled = false },
					{
						id = "Cancel",
						label = "Cancel",
						role = "cancel",
						onActivate = function()
							cancelled += 1
						end,
					},
					{ id = "Accept", label = "Accept" },
				},
			}
			return Host.Frame {
				button,
				UI.Alert(alertProps1),
			}
		end)
		presented:set(true)
		local panel = Nodes.as(find(world.screen, "AlertPanel"), "Frame")
		local modal = Nodes.as(find(world.screen, "AlertModal"), "Frame")
		expect(panel:IsDescendantOf(modal)):toBe(true)
		for _, direction in { "Up", "Down", "Left", "Right" } do
			expect(Nodes.selectionBehavior(modal)[direction]):toBe(world.engine.types.Enum.SelectionBehavior.Stop)
		end
		expect(assert(world.gui.SelectedObject).Name):toBe("Cancel")
		local back = Nodes.as(find(world.screen, "ModalBack"), "InputAction")
		expect(assert(back.Parent).Parent):toBe(world.screen)
		Nodes.fire(back.Pressed)
		expect((presented:peek())):toBe(false)
		expect(cancelled):toBe(1)
		expect(assert(world.gui.SelectedObject).Name):toBe("Original")
		world.settle()
		expect((not world.engine.environment.isAlive(back))):toBe(true)
		world.stop()
	end)

	case("captures alert payload and closes before invoking its action", function()
		local item = Compose.cell<<{ id: string }?>>({ id = "payload" })
		local result: { id: string, item: { id: string }? }? = nil
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.AlertSpec<{ id: string }> = {
				item = item,
				title = function(payload)
					return payload.id
				end,
				actions = {
					{
						id = "Accept",
						label = "Accept",
						onActivate = function(payload)
							result = { id = payload.id, item = item:peek() }
						end,
					},
				},
			}
			local Alert: SharedTypes.AlertBuilder = UI.Alert
			return Alert<<{ id: string }>>(controlProps)
		end)
		Nodes.fire(Nodes.as(find(world.screen, "Accept"), "TextButton").Activated)
		expect((item:peek())):toBe(nil)
		expect(assert(result).id):toBe("payload")
		expect(assert(result).item):toBe(nil)
		world.stop()
	end)

	case("owns disclosure content only while expanded", function()
		for _, appearance in typed<<{ "contained" | "divided" | "plain" }>>({ "plain", "contained", "divided" }) do
			local expanded, built, disposed = Compose.cell(false), 0, 0
			local world = setup(function(UI: FacetControls, Host: RobloxHost)
				return UI.DisclosureGroup {
					expanded = expanded,
					label = "Details",
					appearance = appearance,
					content = function(): Instance
						built += 1
						Compose.cleanup(function()
							disposed += 1
						end)
						return Host.Frame "Details" { LayoutOrder = -10 }
					end,
				}
			end, { theme = StandardIcons.apply(Facet.themes.neutralPackage()) })
			local header = Nodes.as(find(world.screen, "Header"), "TextButton")
			expect(built):toBe(0)
			local function checkOrder()
				local content = Nodes.as(find(world.screen, "Details"), "Frame")
				local wrapped = assert(if appearance == "divided" then content.Parent else content)
				local body = Nodes.as(Nodes.as(fadeKit.layer(wrapped), "Frame").Parent, "Frame")
				expect(body.Name):toBe("Reveal")
				expect(Nodes.as(fadeKit.layer(wrapped), "Frame").Name):toBe("RevealFade")
				expect(body.Parent):toBe(header.Parent)
				expect(header.LayoutOrder < body.LayoutOrder):toBe(true)
				expect(assert(assert(header.Parent):FindFirstChildWhichIsA("UIListLayout")).SortOrder):toBe(
					world.engine.types.Enum.SortOrder.LayoutOrder
				)
				if appearance == "divided" then
					expect(Nodes.as(find(wrapped, "Divider"), "Frame").LayoutOrder < content.LayoutOrder):toBe(true)
				end
				return content
			end
			local caret = Nodes.as(find(header, "LeadingIcon"), "ImageLabel")
			local closedIcon = caret.Image
			expanded:set(true)
			expect(caret.Image ~= closedIcon):toBe(true)
			local old = checkOrder()
			expanded:set(false)
			expect(caret.Image):toBe(closedIcon)
			expect((not world.engine.environment.isAlive(old))):toBe(true)
			expect(disposed):toBe(1)
			expanded:set(true)
			expect(checkOrder() ~= old):toBe(true)
			expect((find(world.screen, "Header"))):toBe(header)
			expect(built):toBe(2)
			world.stop()
			expect(disposed):toBe(2)
		end
	end)

	case("retains visited tab state across selection and declaration reorders", function()
		local selected, built, disposed = Compose.cell("one"), 0, 0
		local tabs: FixtureComposeTypes.Value<{ FixtureNavigationTypes.Tab }>? = nil
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local function content()
				built += 1
				Compose.cleanup(function()
					disposed += 1
				end)
				return Host.Frame "ContentState" {}
			end
			local entries: { Navigation.Tab } = {
				{ id = "one", label = "One", content = content },
				{ id = "two", label = "Two", content = content },
			}
			local source = Compose.cell(entries)
			tabs = source
			return UI.TabView { selection = selected, tabs = source }
		end)
		selected:set("two")
		selected:set("one")
		local activeTabs = assert(tabs)
		local old = activeTabs:peek()
		activeTabs:set({ old[2], old[1] })
		expect(built):toBe(2)
		expect(disposed):toBe(0)
		expect((selected:peek())):toBe("one")
		world.stop()
		expect(disposed):toBe(2)
	end)

	case("retains covered navigation destinations and disposes popped pages", function()
		local path, built, disposed = Compose.cell({}), 0, 0
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local function content(entry: unknown): Instance
				built += 1
				Compose.cleanup(function()
					disposed += 1
				end)
				return Host.Frame { Name = if entry then "Detail" else "Root" }
			end
			local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
				path = path,
				root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({ title = "Root", content = content }),
				destinations = {
					detail = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
						title = "Detail",
						content = content,
					}),
				},
			}
			return UI.NavigationStack(controlProps)
		end)
		path:set({ { id = "detail" } })
		expect(built):toBe(2)
		expect(disposed):toBe(0)
		Nodes.fire(Nodes.as(find(world.screen, "Back"), "TextButton").Activated)
		expect(#path:peek()):toBe(0)
		expect(disposed):toBe(1)
		world.stop()
		expect(disposed):toBe(2)
	end)

	case("uses native canvas scrolling for model navigation and completed swipes", function()
		local selection = Compose.cell("one")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.PageView {
				selection = selection,
				pages = {
					{ id = "one", title = "One", content = Host.Frame {} },
					{ id = "two", title = "Two", content = Host.Frame {} },
				},
			}
		end)
		local pages = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
		world.engine.environment.poke(pages, "AbsoluteWindowSize", world.engine.types.Vector2.new(320, 160))
		world.engine.environment.poke(pages, "AbsoluteCanvasSize", world.engine.types.Vector2.new(640, 160))
		Nodes.fire(Nodes.as(find(world.screen, "Next"), "TextButton").Activated)
		expect((selection:peek())):toBe("two")
		expect(pages.CanvasPosition.X):toBe(320)
		pages.CanvasPosition = world.engine.types.Vector2.zero
		expect((selection:peek())):toBe("one")
		world.stop()
	end)
end
