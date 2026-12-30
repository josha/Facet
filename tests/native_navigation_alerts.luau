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
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local NavigationFixtures = require("../src/ui/navigation_types")
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local SharedTypes = require("../src/ui/control_types")
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local Facet = require("../src")
	local engines = require("./lib/native_engine")
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("gives the one default alert action the emphasis appearance and refuses a second default", function()
		type Action = FixtureNavigationTypes.AlertAction<unknown>
		local function act(id: string, role: ("default" | "cancel" | "destructive")?): Action
			return { id = id, label = id, role = role }
		end
		local list = { act("Stay", "cancel"), act("Sell", "destructive"), act("Gift"), act("Buy", "default") }
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.AlertSpec<unknown> =
				{ isPresented = Compose.cell(true), title = "Buy Turbo Boost?", actions = list }
			return UI.Alert(controlProps)
		end)
		local appearances = {}
		for _, id in { "Stay", "Sell", "Gift", "Buy" } do
			table.insert(
				appearances,
				`{id}={Nodes.as(find(world.screen, id), "TextButton"):GetAttribute("appearance")}`
			)
		end
		local expected = "Stay=standard,Sell=standard,Gift=standard,Buy=emphasis"
		expect((table.concat(appearances, ","))):toBe(expected)
		expect((Nodes.as(find(world.screen, "Buy"), "TextButton"):HasTag("facet-accent"))):toBe(true)
		expect((Nodes.as(find(world.screen, "Sell"), "TextButton"):HasTag("facet-role-destructive"))):toBe(true)
		expect((Nodes.as(find(world.screen, "Stay"), "TextButton"):HasTag("facet-role-cancel"))):toBe(true)
		world.stop()
		local twice = Compose.cell(true)
		local doubledList = { act("Buy", "default"), act("Gift", "default") }
		local doubled = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.AlertSpec<unknown> =
				{ isPresented = twice, title = "Buy?", actions = doubledList }
			return UI.Alert(controlProps)
		end)
		doubled.settle()
		local failure = tostring(Nodes.as(find(doubled.screen, "Alert"), "Frame"):GetAttribute("FacetError"))
		expect((string.find(failure, "one default action", 1, true) ~= nil)):toBe(true)
		expect((twice:peek())):toBe(false)
		doubled.stop()
	end)

	case("keeps the alert card inside the screen when the theme chrome adds to its height", function()
		local themes = require("../src/ui/themes")(Compose)
		local package = themes.neutralPackage()
		package.chrome = package.chrome or {}
		assert(package.chrome).panel =
			{ kind = "native", contentInsets = { top = 18, bottom = 18, left = 18, right = 18 } }
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.AlertSpec<unknown> = {
				isPresented = Compose.cell(true),
				message = string.rep("Long message ", 100),
				actions = {
					{ id = "Stay", label = "Stay", role = "cancel" },
					{ id = "Save", label = "Save and leave" },
					{ id = "Leave", label = "Leave without saving", role = "destructive" },
				},
			}
			return UI.Alert(controlProps)
		end, { theme = assert((themes.define(package))) })
		local V2 = world.engine.types.Vector2.new
		world.engine.environment.poke(assert(find(world.screen, "AlertModal")), "AbsoluteSize", V2(667, 375))
		world.engine.environment.poke(assert(find(world.screen, "Actions")), "AbsoluteSize", V2(400, 148))
		world.engine.environment.poke(
			assert(Nodes.as(find(world.screen, "AlertContent"), "Frame").Parent),
			"AbsoluteSize",
			V2(400, 1000)
		)
		local message = Nodes.as(find(world.screen, "AlertMessage"), "ScrollingFrame")
		local card = message.Size.Y.Offset + 148 + 20 * 2 + 8 + 18 * 2
		expect(message.Size.Y.Offset):toBe(375 - 148 - (20 * 2 + 8 + 18 * 2) - 32)
		expect(card <= 375 - 32):toBe(true)
		expect(message.CanvasSize.Y.Offset):toBe(1000)
		world.engine.environment.poke(
			assert(Nodes.as(find(world.screen, "AlertContent"), "Frame").Parent),
			"AbsoluteSize",
			V2(400, 40)
		)
		expect(message.Size.Y.Offset):toBe(40)
		expect(message.CanvasSize.Y.Offset):toBe(0)
		world.stop()
	end)

	case("grows a segmented strip at a larger text size so its caption fits inside the theme control insets", function()
		local themes = require("../src/ui/themes")(Compose)
		local package = themes.neutralPackage()
		package.chrome = package.chrome or {}
		assert(package.chrome).control =
			{ kind = "fill", contentInsets = { top = 10, bottom = 10, left = 12, right = 12 } }
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.SinglePickerSpec<string> = {
				style = "segmented",
				selected = Compose.cell("a"),
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Open" }),
					typed<<Navigation.PickerOption<string>>>({ value = "b", label = "Club" }),
				},
			}
			return UI.Picker(controlProps)
		end, { theme = assert((themes.define(package))) })
		local V2 = world.engine.types.Vector2.new
		local picker = Nodes.as(find(world.screen, "Picker"), "ScrollingFrame")
		world.engine.environment.poke(assert(find(find(world.screen, "a"), "Label")), "TextBounds", V2(56, 31))
		expect(picker.Size.Y.Offset):toBe(31 + 20 + 6)
		world.engine.environment.poke(assert(find(find(world.screen, "a"), "Label")), "TextBounds", V2(48, 16))
		world.engine.environment.poke(
			VerifyRoblox.assertInstance(world.gui),
			"PreferredTextSize",
			world.engine.types.Enum.PreferredTextSize.Largest
		)
		expect(picker.Size.Y.Offset):toBe(50)
		world.engine.environment.poke(assert(find(find(world.screen, "a"), "Label")), "TextBounds", V2(56, 31))
		world.engine.environment.poke(assert(find(find(world.screen, "b"), "Label")), "TextBounds", V2(48, 29))
		expect(picker.Size.Y.Offset):toBe(31 + 20 + 6)
		world.engine.environment.poke(assert(find(find(world.screen, "a"), "Label")), "TextBounds", V2(56, 20))
		expect(picker.Size.Y.Offset):toBe(29 + 20 + 6)
		world.stop()
	end)

	case("reserves segmented caption width and keeps one row instead of clipping whole words", function()
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.SinglePickerSpec<string> = {
				style = "segmented",
				selected = Compose.cell("normal"),
				options = {
					{ value = "normal", label = "Normal" },
					{ value = "limited", label = "Limited" },
				},
			}
			return UI.Picker "Motion"(controlProps)
		end)
		local picker, button =
			Nodes.as(find(world.screen, "Motion"), "ScrollingFrame"),
			Nodes.as(find(world.screen, "normal"), "TextButton")
		local floor = assert(button:FindFirstChildWhichIsA("UISizeConstraint"))
		local minimum = floor.MinSize
		world.engine.environment.poke(button, "TextBounds", world.engine.types.Vector2.new(54, 16))
		expect(button.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.X)
		expect(floor.MinSize):toBe(minimum)
		expect(assert(picker:FindFirstChildWhichIsA("UIListLayout")).Wraps):toBe(false)
		world.stop()
	end)

	case("fits segmented glyphs inside compact chrome at the default text preference", function()
		local themes = require("../src/ui/themes")(Compose)
		local package = themes.neutralPackage()
		package.metrics.controlSizes.compact.height = 22
		package.chrome = { control = { kind = "fill", contentInsets = { top = 2, bottom = 2 } } }
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.SinglePickerSpec<string> = {
				style = "segmented",
				controlSize = "compact",
				selected = Compose.cell("3"),
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "3", label = "3" }),
					typed<<Navigation.PickerOption<string>>>({ value = "10", label = "10" }),
				},
			}
			return UI.Picker "Laps"(controlProps)
		end, { theme = assert((themes.define(package))) })
		local picker = Nodes.as(find(world.screen, "Laps"), "ScrollingFrame")
		world.engine.environment.poke(
			assert(find(find(picker, "3"), "Label")),
			"TextBounds",
			world.engine.types.Vector2.new(8, 13)
		)
		world.engine.environment.poke(
			assert(find(find(picker, "10"), "Label")),
			"TextBounds",
			world.engine.types.Vector2.new(16, 13)
		)
		expect(picker.Size.Y.Offset):toBe(13 + 4 + 6)
		world.engine.environment.poke(
			assert(find(find(picker, "10"), "Label")),
			"TextBounds",
			world.engine.types.Vector2.new(16, 18)
		)
		expect(picker.Size.Y.Offset):toBe(18 + 4 + 6)
		world.engine.environment.poke(
			assert(find(find(picker, "10"), "Label")),
			"TextBounds",
			world.engine.types.Vector2.new(16, 13)
		)
		expect(picker.Size.Y.Offset):toBe(13 + 4 + 6)
		world.stop()
	end)

	case("keeps split primary activation separate from touch long-press alternatives", function()
		local primary, alternative = 0, 0
		local world = setup(function(UI: FacetControls, _, engine)
			local controlProps: NavigationProps.SplitButtonSpec<string> = {
				Size = engine.types.UDim2.fromOffset(148, 44),
				AutomaticSize = engine.types.Enum.AutomaticSize.None,
				label = "Run",
				onActivate = function()
					primary += 1
				end,
				items = {
					typed<<FixtureNavigationTypes.MenuItem<string>>>({
						id = "Alternate",
						label = "Alternate",
						onSelect = function()
							alternative += 1
						end,
					}),
				},
			}
			return UI.SplitButton(controlProps)
		end)
		Nodes.fire(Nodes.as(find(world.screen, "Primary"), "TextButton").Activated)
		expect(primary):toBe(1)
		local chevron = Nodes.as(find(world.screen, "Alternatives"), "TextButton")
		expect((chevron:HasTag("facet-button"))):toBe(true)
		expect((chevron:FindFirstChildWhichIsA("UISizeConstraint"))):toBe(nil)
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Touch)
		local trigger = Nodes.as(find(world.screen, "Primary"), "TextButton")
		expect(trigger.Size):toBe(world.engine.types.UDim2.fromScale(1, 1))
		expect(trigger.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
		Nodes.fire(trigger.TouchLongPress, {}, world.engine.types.Enum.UserInputState.Begin)
		Nodes.fire(trigger.Activated)
		expect(primary):toBe(1)
		expect(find(world.screen, "MenuPanel") ~= nil):toBe(true)
		Nodes.fire(Nodes.as(find(world.screen, "Alternate"), "TextButton").Activated)
		expect(alternative):toBe(1)
		world.stop()
	end)

	case("opens searchable picker content only when presented and commits filtered results", function()
		local selection, query, opened = Compose.cell("a"), Compose.cell(""), Compose.cell(false)
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.SinglePickerSpec<string> = {
				selected = selection,
				query = query,
				isPresented = opened,
				style = "navigationLink",
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha" }),
					typed<<Navigation.PickerOption<string>>>({ value = "b", label = "Beta" }),
				},
			}
			return UI.Picker(controlProps)
		end)
		expect((find(world.screen, "PickerSearch"))):toBe(nil)
		opened:set(true)
		query:set("Bet")
		expect((find(find(world.screen, "Choices"), "a"))):toBe(nil)
		Nodes.fire(Nodes.as(find(find(world.screen, "Choices"), "b"), "TextButton").Activated)
		expect((selection:peek())):toBe("b")
		expect((opened:peek())):toBe(false)
		world.stop()
	end)

	case("titles the navigation bar from its width once the framed observation publishes", function()
		local engine = engines.new()
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local ctx = require("../src/ui/context")(Compose, runtime, { types = engine.types })
		local UI = require("./lib/control_families").blank()
		require("../src/ui/layout")(ctx, UI)
		require("./lib/control_families").inputs(ctx, UI)
		require("./lib/control_families").pages(ctx, UI, require("../src/ui/nav_modal")(ctx))
		local observeSize = ctx.observe.AbsoluteSize
		local framed = Compose.cell(engine.types.Vector2.zero)
		ctx.observe.AbsoluteSize = function(node: GuiBase2d)
			return if node.Name == "NavigationBar" then framed else observeSize(node)
		end
		local Host = Facet.host(runtime)
		local path = Compose.cell<<{ NavigationFixtures.NavigationEntry<unknown> }>>({})
		local stop, mounted = Nodes.mount(runtime, function()
			return Host.ScreenGui {
				UI.NavigationStack {
					path = path,
					root = {
						title = "Recipe book",
						content = function(): GuiBase2d
							return Host.Frame {}
						end,
					},
					destinations = {},
				},
			}
		end, engine.new("Folder"), "ScreenGui")
		local screen = Nodes.as(mounted, "ScreenGui")
		local bar = Nodes.as(assert(screen:FindFirstChild("NavigationBar", true)), "Frame")
		local title = Nodes.as(assert(bar:FindFirstChild("Title")), "TextLabel")
		local geometry = VerifyRoblox.assertInstance(bar)
		engine.environment.poke(geometry, "AbsoluteSize", engine.types.Vector2.new(1024, 44))
		expect(title:HasTag("facet-type-heading")):toBe(true)
		expect(title:HasTag("facet-type-title")):toBe(false)
		framed:set(engine.types.Vector2.new(1024, 44))
		expect(title:HasTag("facet-type-title")):toBe(true)
		expect(title:HasTag("facet-type-heading")):toBe(false)
		stop()
		runtime:dispose()
	end)

	case("reveals a Composition in a host that never lays out", function()
		local world = setup(function(UI: SharedTypes.Controls)
			return UI.Composition "HUD" {
				UI.Region "Status" { zone = "topRight", rank = 1, UI.Text { text = "Ready" } },
			}
		end, { preRender = true })
		local root = Nodes.as(assert(world.screen:FindFirstChild("HUD", true)), "Instance")
		expect(root:GetAttribute("FacetPreparing")):toBe(true)
		for _ = 1, 30 do
			world.engine.heartbeat:Fire(1 / 60)
		end
		expect(root:GetAttribute("FacetPreparing")):toBe(true)
		for _ = 1, 60 do
			world.engine.heartbeat:Fire(1 / 60)
		end
		expect(root:GetAttribute("FacetPreparing")):toBe(false)
		world.stop()
	end)

	case("resolves an automatic picker from width and text bounds once framed observations publish", function()
		local engine = engines.new()
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local input = engine.new("UserInputService")
		engine.environment.fakeOn(input, "GetLastInputType", function()
			return engine.types.Enum.UserInputType.Keyboard
		end)
		for _, method in { "IsKeyDown", "IsGamepadButtonDown" } do
			engine.environment.fakeOn(input, method, function()
				return false
			end)
		end
		for _, method in { "GetNavigationGamepads", "GetKeysPressed", "GetMouseButtonsPressed", "GetGamepadState" } do
			engine.environment.fakeOn(input, method, function()
				return {}
			end)
		end
		engine.environment.poke(input, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
		local ctx = require("../src/ui/context")(Compose, runtime, {
			types = engine.types,
			services = { UserInputService = input },
		})
		local UI = require("./lib/control_families").blank()
		require("../src/ui/layout")(ctx, UI)
		require("./lib/control_families").inputs(ctx, UI)
		require("../src/ui/nav_menu")(ctx, UI, require("../src/ui/nav_modal")(ctx))
		local observeSize, observeBounds = ctx.observe.AbsoluteSize, ctx.observe.TextBounds
		local size = Compose.cell(engine.types.Vector2.zero)
		local bounds = Compose.cell(engine.types.Vector2.zero)
		ctx.observe.AbsoluteSize = function(node: GuiBase2d)
			return if node.Name == "Auto" then size else observeSize(node)
		end
		ctx.observe.TextBounds = function(node: TextBox | TextButton | TextLabel)
			return if node.Name == "LabelMeasure" then bounds else observeBounds(node)
		end
		local stop, mounted = Nodes.mount(runtime, function()
			local controlProps: NavigationProps.SinglePickerSpec<string> = {
				selected = Compose.cell("a"),
				options = { { value = "a", label = "Alpha" }, { value = "b", label = "Beta" } },
			}
			return UI.Picker "Auto"(controlProps)
		end, engine.new("ScreenGui"), "Frame")
		local picker = Nodes.as(mounted, "Frame")
		local measure = Nodes.as(assert(picker:FindFirstChild("LabelMeasure")), "TextLabel")
		local geometry = VerifyRoblox.assertInstance(picker)
		local metrics = VerifyRoblox.assertInstance(measure)
		local function publish(width: number, label: number)
			local wide, measured = engine.types.Vector2.new(width, 44), engine.types.Vector2.new(label, 18)
			engine.environment.poke(geometry, "AbsoluteSize", wide)
			engine.environment.poke(metrics, "TextBounds", measured)
			size:set(wide)
			bounds:set(measured)
		end
		publish(120, 500)
		expect(picker:FindFirstChild("Trigger", true) ~= nil):toBe(true)
		engine.environment.poke(geometry, "AbsoluteSize", engine.types.Vector2.new(1000, 44))
		expect(picker:FindFirstChild("Trigger", true) ~= nil):toBe(true)
		publish(1000, 500)
		expect(picker:FindFirstChild("Trigger", true) == nil):toBe(true)
		publish(1000, 1200)
		expect(picker:FindFirstChild("Trigger", true) ~= nil):toBe(true)
		stop()
		runtime:dispose()
	end)
end
