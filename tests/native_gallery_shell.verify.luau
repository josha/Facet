--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local task = require("@std/task")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
	type Use = <T>(ReadOnlyValue<T>) -> T
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	type Built = typeof(require("@repo/examples/types").Built)
	type DemoTab = typeof(require("@repo/examples/types").DemoTab)

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local gallery = require("../examples/gallery/client/screen")
	local demoTabs = require("../examples/gallery/scenarios/demo_tabs")
	local Compose: ComposeModule = Facet.Compose

	local function find(root: Instance?, name: string, class: string?): Instance?
		if root == nil then
			return nil
		end
		if root.Name == name and (not class or root:IsA(class)) and not root:GetAttribute("FacetTabPage") then
			return root
		end
		for _, child in root:GetChildren() do
			local found = find(child, name, class)
			if found then
				return found
			end
		end
		return nil
	end

	local function fixture(build: (ExampleContext) -> Instance)
		local engine = engineLib.new()
		local hapticCapture = engine.environment.onCreate(function(effect)
			if effect:IsA("HapticEffect") then
				for _, method in { "Play", "Stop", "SetWaveformKeys" } do
					engine.environment.fakeOn(effect, method, function() end)
				end
			end
		end)
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local target, gui = engine.new("Folder"), engine.new("GuiService")
		local input = engine.new("UserInputService")
		engine.environment.poke(input, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
		engine.environment.fakeOn(input, "GetFocusedTextBox", function(): TextBox?
			return nil
		end)
		local theme = Facet.themes.neutralPackage()
		local ctx: ExampleContext = {
			Facet = Facet,
			Compose = Compose,
			runtime = runtime,
			Host = Facet.host(runtime),
			UI = Facet.controls(runtime, { types = engine.types }),
			types = engine.types,
			viewport = Compose.cell({ width = 1280, height = 720 }),
			inputTarget = target,
			guiService = gui,
			runService = ({ Heartbeat = engine.heartbeat } :: unknown) :: RunService,
			selection = Compose.cell("first"),
			theme = Compose.cell(theme),
			themeMode = Compose.cell("light"),
			packages = { Neutral = theme },
		}
		local stop, root = Nodes.mount(runtime, function()
			gallery.configure(ctx)
			ctx.UI = Facet.controls(runtime, {
				types = engine.types,
				viewport = ctx.viewport,
				inputParent = target,
				services = { GuiService = gui, UserInputService = input },
				theme = ctx.theme,
				motionLevel = function(use: Use): "normal" | "limited" | "none"
					return if ctx.reducedMotion and use(ctx.reducedMotion) then "none" else "normal"
				end,
				environment = ctx.environment,
				overlayParent = ctx.overlayParent,
			})
			return ctx.Host.ScreenGui "GalleryTest" { build(ctx) }
		end, target, "ScreenGui")
		return ctx, root, function()
			stop()
			runtime:dispose()
			hapticCapture:Disconnect()
		end, engine
	end

	type GroupScenario = { read build: (ExampleContext) -> { read screen: () -> Instance }, read groups: { DemoTab } }

	local scenarios: { [string]: GroupScenario } = {
		all_controls = require("../examples/gallery/scenarios/all_controls"),
		collections = require("../examples/gallery/scenarios/collections"),
		motion_layout = require("../examples/gallery/scenarios/motion_layout"),
	}

	local function scenarioGroup(scenario: GroupScenario, name: string): boolean
		for _, group in scenario.groups do
			if group.id == name then
				return true
			end
		end
		return false
	end

	type Leaf = { read screen: () -> Instance, read report: () -> { active: string, selected: { [string]: string } } }

	verifyHarness:suite("native gallery shell parity", function()
		verifyHarness:case("reports the selected retained leaf and propagates ancestor page visibility", {
			id = "native_gallery_shell::native gallery shell parity::reports the selected retained leaf and propagates ancestor page visibility",
			run = function()
				local built: typeof(demoTabs(nil :: never, "", {}))? = nil
				local contexts: { [string]: ExampleContext } = {}
				local counts: { [string]: number } = {}
				local function entry(id: string): DemoTab
					return {
						id = id,
						label = id,
						scenario = {
							build = function(ctx: ExampleContext): Built
								counts[id] = (counts[id] or 0) + 1
								contexts[id] = ctx
								local clicks = Compose.cell(0)
								return {
									screen = function(): Instance
										return ctx.UI.Button {
											Name = id .. "Action",
											label = id,
											onActivate = function()
												clicks:update(function(value)
													return value + 1
												end)
											end,
										}
									end,
									report = function(): unknown
										return { clicks = clicks:peek() }
									end,
								}
							end,
						},
					}
				end
				local pageVisible = Compose.cell(true)
				local ctx, root, stop, engine = fixture(function(context)
					context.pageVisible = pageVisible
					local tabs = demoTabs(context, "TabsTest", {
						{ id = "group", label = "Group", tabs = { entry("a"), entry("b") } },
						entry("other"),
					})
					built = tabs
					return tabs.screen()
				end)
				local tabs = assert(built)
				local button = Nodes.as(find(root, "aAction"), "TextButton")
				Nodes.fire(button.Activated)
				Nodes.fire(Nodes.as(find(root, "b", "TextButton"), "TextButton").Activated)
				Verify.expect(tabs.report().active):toBe("b")
				Verify.expect((assert(contexts.a.pageVisible):peek())):toBe(false)
				Nodes.fire(Nodes.as(find(root, "a", "TextButton"), "TextButton").Activated)
				Verify.expect(tabs.report().active):toBe("a")
				Verify.expect((tabs.report().example :: { clicks: number }).clicks):toBe(1)
				Verify.expect((find(root, "aAction"))):toBe(button)
				Verify.expect(counts.a):toBe(1)
				Verify.expect((assert(contexts.a.pageVisible):peek())):toBe(true)
				Nodes.fire(Nodes.as(find(root, "other", "TextButton"), "TextButton").Activated)
				Verify.expect((assert(contexts.a.pageVisible):peek())):toBe(false)
				Verify.expect(tabs.report().active):toBe("other")
				pageVisible:set(false)
				Verify.expect((assert(contexts.other.pageVisible):peek())):toBe(false)
				stop()
			end,
		})

		verifyHarness:case("toggles the combined menu with one bumper and keeps the chosen section", {
			id = "native_gallery_shell::native gallery shell parity::toggles the combined menu with one bumper and keeps the chosen section",
			run = function()
				local ctx, root, stop, engine = fixture(function(context)
					context.demos = { { id = "first", title = "First", kind = "fixture", module = "first" } }
					context.load = function()
						return {
							build = function(page: ExampleContext)
								return demoTabs(page, "TabsTest", {
									{
										id = "one",
										label = "One",
										scenario = {
											build = function(inner: ExampleContext)
												return {
													screen = function()
														return inner.Host.Frame { Name = "OnePage" }
													end,
												}
											end,
										},
									},
									{
										id = "two",
										label = "Two",
										scenario = {
											build = function(inner: ExampleContext)
												return {
													screen = function()
														return inner.Host.Frame { Name = "TwoPage" }
													end,
												}
											end,
										},
									},
								})
							end,
						}
					end
					return gallery.build(context)
				end)
				engine.environment.poke(
					assert(find(root, "Categories")),
					"AbsoluteSize",
					ctx.types.Vector2.new(1200, 640)
				)
				local toolbar = Nodes.as(find(root, "Toolbar"), "Frame")
				local lb = Nodes.as(find(toolbar, "MenuHint"), "TextLabel")
				Verify.expect(lb.Text):toBe("LB")
				Verify.expect((find(toolbar, "SettingsHint"))):toBe(nil)
				Verify.expect(lb.Visible):toBe(false)
				assert(ctx.inputPreview):set("Gamepad")
				Verify.expect(lb.Visible):toBe(true)
				assert(ctx.inputPreview):set("KeyboardAndMouse")
				local choice = Nodes.as(find(toolbar, "ToggleSidebar", "TextButton"), "TextButton")
				Verify.expect(choice ~= nil):toBe(true)
				Verify.expect((find(find(root, "Categories"), "UseTopTabs"))):toBe(nil)
				Verify.expect((find(find(root, "Categories"), "UseSidebar"))):toBe(nil)
				Verify.expect(choice:GetAttribute("FacetLabel") or choice.Text):toBe("Use top tabs")
				Nodes.fire(choice.Activated)
				Verify.expect(choice:GetAttribute("FacetLabel") or choice.Text):toBe("Use sidebar")
				Verify.expect((assert(ctx.categoryPlacement):peek())):toBe("top")
				Nodes.fire(choice.Activated)
				Verify.expect((assert(ctx.categoryPlacement):peek())):toBe("side")
				Verify.expect((find(root, "ShowcasePanel"))):toBe(nil)
				local toggle = Nodes.as(find(ctx.inputTarget, "ShowcaseChromeGamepad"), "InputContext")
				Verify.expect(toggle.Priority < 250):toBe(true)
				Verify.expect(
					(
						Nodes.as(find(ctx.inputTarget, "ShowcaseChromeToggle"), "InputContext")
							:FindFirstChild("ActivateSettings")
					)
				):toBe(nil)
				Verify.expect(#toggle:GetChildren()):toBe(1)
				Nodes.fire(Nodes.as(toggle:FindFirstChild("Activate"), "InputAction").Pressed)
				Verify.expect((assert(ctx.panelSection):peek())):toBe("demos")
				Nodes.fire(Nodes.as(find(find(root, "Section"), "settings"), "TextButton").Activated)
				Nodes.fire(Nodes.as(toggle:FindFirstChild("Activate"), "InputAction").Pressed)
				Verify.expect((assert(ctx.panelOpen):peek())):toBe(false)
				Nodes.fire(Nodes.as(toggle:FindFirstChild("Activate"), "InputAction").Pressed)
				Verify.expect((assert(ctx.panelSection):peek())):toBe("settings")
				local panel = Nodes.as(find(root, "ShowcasePanel"), "Frame")
				Verify.expect(panel ~= nil and panel:IsDescendantOf(assert(ctx.overlayParent))):toBe(true)
				Verify.expect(panel.ClassName):toBe("Frame")
				local expanded = Nodes.as(find(root, "Expanded"), "Frame")
				local scrolling = Nodes.as(find(expanded, "ExpandedScroll"), "ScrollingFrame")
				Verify.expect(scrolling.ClassName):toBe("ScrollingFrame")
				Verify.expect((scrolling:HasTag("facet-panel"))):toBe(false)
				Verify.expect(scrolling.VerticalScrollBarInset):toBe(ctx.types.Enum.ScrollBarInset.Always)
				local inset =
					assert(Nodes.as(find(expanded, "ExpandedBody"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
				Verify.expect(inset.PaddingTop.Offset > 0 and inset.PaddingLeft.Offset > 0):toBe(true)
				Verify.expect((find(root, "Popover"))):toBe(nil)
				for _, name in { "Preview", "Orientation", "Input", "ResetAll", "MotionMode", "Packages" } do
					Verify.expect(`{name}: {find(panel, name) ~= nil}`):toBe(`{name}: true`)
				end
				for _, name in { "ViewingDistance", "CategoryPlacement", "TextPreview" } do
					Verify.expect(`{name}: {find(panel, name) ~= nil}`):toBe(`{name}: false`)
				end
				local preview = Nodes.as(find(panel, "Preview"), "Frame")
				Verify.expect(find(preview, "Trigger") ~= nil):toBe(true)
				Verify.expect(expanded:HasTag("facet-floating") and expanded.ClipsDescendants):toBe(true)

				assert(ctx.viewingDistance):set("ten-foot")
				preview = find(panel, "Preview")
				Verify.expect(find(preview, "Trigger") == nil and find(preview, "desktop") ~= nil):toBe(true)
				assert(ctx.viewingDistance):set("automatic")
				assert(ctx.devicePreview):set("phone")
				assert(ctx.inputPreview):set("Touch")
				Nodes.fire(Nodes.as(find(panel, "ResetAll"), "TextButton").Activated)
				Verify.expect((assert(ctx.devicePreview):peek())):toBe("automatic")
				Verify.expect((assert(ctx.inputPreview):peek())):toBe("automatic")
				Verify.expect(#toggle:GetChildren()):toBe(1)
				Nodes.fire(Nodes.as(toggle:FindFirstChild("Activate"), "InputAction").Pressed)
				Verify.expect((assert(ctx.panelOpen):peek())):toBe(false)
				Verify.expect((find(root, "ShowcasePanel"))):toBe(nil)
				Nodes.fire(Nodes.as(toggle:FindFirstChild("Activate"), "InputAction").Pressed)
				Verify.expect((assert(ctx.panelSection):peek())):toBe("settings")
				Nodes.fire(Nodes.as(find(find(root, "Section"), "demos"), "TextButton").Activated)
				Verify.expect(find(root, "Demo-first") ~= nil):toBe(true)
				Nodes.fire(Nodes.as(find(root, "DismissTarget"), "TextButton").Activated)
				Verify.expect((find(root, "ShowcasePanel"))):toBe(nil)
				Nodes.fire(
					Nodes.as(
						Nodes.as(find(ctx.inputTarget, "ShowcaseChromeToggle"), "InputContext")
							:FindFirstChild("Activate"),
						"InputAction"
					).Pressed
				)
				Verify.expect(find(root, "ShowcasePanel") ~= nil):toBe(true)
				stop()
			end,
		})

		verifyHarness:case(
			"names the Status and Menus categories on the category bar and visits every inner tab through its own bar",
			{
				id = "native_gallery_shell::native gallery shell parity::names the Status and Menus categories on the category bar and visits every inner tab through its own bar",
				run = function()
					for _, name in { "all_controls", "collections", "motion_layout" } do
						local scenario = scenarios[name]
						local built: Leaf? = nil
						local ctx, root, stop, engine = fixture(function(context)
							context.pageVisible = Compose.cell(true)
							local made = scenario.build(context)
							built = (made :: unknown) :: Leaf
							return made.screen()
						end)
						local shown = assert(built)
						local categories = Nodes.as(find(root, "Categories", "Frame"), "Frame")
						local function tabViewOf(node: TextButton)
							local at = node.Parent
							while
								at
								and not (
									at:IsA("Frame")
									and not at:GetAttribute("FacetTabPage")
									and (at.Name == "Categories" or scenarioGroup(scenario, at.Name))
								)
							do
								at = at.Parent
							end
							return at
						end
						local function labelOf(button: TextButton): string
							local label = button:GetAttribute("FacetLabel")
							return if type(label) == "string" then label else button.Text
						end
						local visited = 0
						for _, group in scenario.groups do
							local category = Nodes.as(find(categories, group.id, "TextButton"), "TextButton")
							Verify.expect(`{group.id} on the category bar: {tabViewOf(category) == categories}`)
								:toBe(`{group.id} on the category bar: true`)
							Verify.expect((labelOf(category))):toBe(group.label)
							Nodes.fire(category.Activated)
							Verify.expect(shown.report().selected.Categories):toBe(group.id)
							local bar = assert(
								Verify.awaitValue(
									function()
										return find(categories, group.id, "Frame")
									end,
									5,
									0.01,
									{
										now = os.clock,
										sleep = function(seconds: number)
											task.wait(seconds)
										end,
									}
								),
								`Missing {name} group {group.id}`
							)
							for _, tab in assert(group.tabs) do
								local button = Nodes.as(find(bar, tab.id, "TextButton"), "TextButton")
								Verify.expect(`{tab.id} on the {group.id} bar: {tabViewOf(button) == bar}`)
									:toBe(`{tab.id} on the {group.id} bar: true`)
								Verify.expect((labelOf(button))):toBe(tab.label)
								Nodes.fire(button.Activated)
								Verify.expect(shown.report().active):toBe(tab.id)
								Verify.expect(shown.report().selected.Categories):toBe(group.id)
								visited += 1
							end
						end
						local expected = 0
						for _, group in scenario.groups do
							expected += #assert(group.tabs)
						end
						Verify.expect(visited):toBe(expected)
						if name == "all_controls" then
							Verify.expect(expected):toBe(24)
							local labels = {}
							for _, group in scenario.groups do
								labels[group.id] = group.label
							end
							Verify.expect(labels.indicators):toBe("Status")
							Verify.expect(labels.navigation):toBe("Menus")
							local statusCategory = Nodes.as(find(categories, "indicators", "TextButton"), "TextButton")
							local statusTab = Nodes.as(
								find(find(categories, "indicators", "Frame"), "status", "TextButton"),
								"TextButton"
							)
							Verify.expect(statusCategory ~= statusTab and labelOf(statusCategory) == labelOf(statusTab))
								:toBe(true)
							Nodes.fire(Nodes.as(find(categories, "navigation", "TextButton"), "TextButton").Activated)
							local menus = Nodes.as(find(categories, "navigation", "Frame"), "Frame")
							Nodes.fire(Nodes.as(find(menus, "journey", "TextButton"), "TextButton").Activated)
							Verify.expect(built.report().active):toBe("journey")
							assert(ctx.guiService).SelectedObject =
								Nodes.as(find(menus, "journey", "TextButton"), "TextButton")
							local shoulder: InputContext?
							for _, node in assert(ctx.inputTarget):GetDescendants() do
								if
									node:IsA("InputContext")
									and node.Name == "FacetNextTab"
									and node.Enabled
									and (shoulder == nil or node.Priority > shoulder.Priority)
								then
									shoulder = node
								end
							end
							assert(shoulder, "the Menus tabs bind ButtonR1")
							engine.environment.fire(
								VerifyRoblox.assertInstance(assert(shoulder:FindFirstChild("NextTab"))),
								"Pressed"
							)
							Verify.expect(shown.report().selected.Categories):toBe("navigation")
							Verify.expect(built.report().active):toBe("pages")
						end
						stop()
					end
				end,
			}
		)
	end)
end
