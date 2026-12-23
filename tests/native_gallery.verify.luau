--!strict
type Value<T> = typeof(require("@repo/src/vendor/compose/src/core").cell<<T>>(nil :: never))
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local task = require("@std/task")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Facet = require("../src")
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local galleryModules = require("./lib/gallery_modules")
	type Use = Facet.Use

	local engineLib = require("./lib/native_engine")
	local catalogue = require("../examples/gallery/client/demo_picker")
	local gallery = require("../examples/gallery/client/screen")
	local Compose: ComposeModule = Facet.Compose

	local function configureControls(ctx: ExampleContext): ()
		ctx.UI = Facet.controls(ctx.runtime, {
			types = ctx.types,
			viewport = ctx.viewport,
			guiService = ctx.guiService,
			motionLevel = Compose.formula(function(use: Use): "normal" | "limited" | "none"
				return if ctx.reducedMotion and use(ctx.reducedMotion) then "none" else "normal"
			end),
		})
	end

	local function nativeContext(width: number?, height: number?)
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local viewport = Compose.cell({ width = width or 1280, height = height or 720 })
		local target = engine.new("Folder")
		local guiService = engine.new("GuiService")
		local ctx = Nodes.context {
			Facet = Facet,
			Compose = Compose,
			runtime = runtime,
			Host = Facet.host(runtime),
			types = engine.types,
			viewport = viewport,
			inputTarget = target,
			worldTarget = engine.new("Folder"),
			guiService = guiService,
			runService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService"),
		}
		configureControls(ctx)
		return ctx, engine, target, viewport
	end

	local load = galleryModules.load

	local find = Nodes.find

	local function capture<G>(build: (ExampleContext) -> G)
		local current: G? = nil
		return function(ctx: ExampleContext): G
			local result = build(ctx)
			current = result
			return result
		end, function(): G
			return assert(current)
		end
	end

	type Screen = { read screen: () -> Instance, read dispose: (() -> ())? }
	local function mountExample<G>(definition: { read build: (ExampleContext) -> G & Screen })
		local ctx, engine, target = nativeContext()
		local built: (G & Screen)? = nil
		local scope: ExampleContext = ctx
		local runtime: Facet.Runtime = ctx.runtime
		local stop, node = Nodes.mount(runtime, function(): Instance
			gallery.configure(scope)
			configureControls(scope)
			local result = definition.build(scope)
			built = result
			if result.dispose then
				Compose.cleanup(result.dispose)
			end
			return result.screen()
		end, target, "GuiObject")
		return assert(built), node, stop, ctx, engine, target
	end

	describe("native gallery", function()
		it("recreates Sipworks ingredients after collapse without losing gathered state", function(own)
			local built, root, stop, ctx, engine = mountExample(require("../examples/gallery/examples/14_sipworks"))
			own(function()
				stop()
				ctx.runtime:dispose()
			end)
			built.open("lantern-oolong")
			for _ = 1, 60 do
				engine.heartbeat:Fire(1 / 60)
			end
			local original = Nodes.as(find(root, "Gather_oolong"), "TextButton")
			local header = Nodes.as(find(Nodes.as(find(root, "Ingredients"), "Frame"), "Header"), "TextButton")
			Nodes.fire(original.Activated)
			Nodes.fire(header.Activated)
			for _ = 1, 60 do
				engine.heartbeat:Fire(1 / 60)
			end
			Nodes.fire(header.Activated)
			for _ = 1, 60 do
				engine.heartbeat:Fire(1 / 60)
			end
			local replacement = Nodes.as(find(root, "Gather_oolong"), "TextButton")
			expect(replacement == original):toBe(false)
			expect(find(root, "FacetError")):toBe(nil)
			expect(replacement:GetAttribute("selected")):toBe(true)
		end)
		it("styles a route load failure with the theme text role", {
			id = "native_gallery::native gallery::styles a route load failure with the theme text role",
			run = function()
				local ctx, engine, target = nativeContext()
				ctx.selection = Compose.cell("broken")
				ctx.demos = { { id = "broken", title = "Missing demo", kind = "example", module = "missing" } }
				local theme = Compose.cell(Facet.themes.neutralPackage())
				ctx.theme = theme
				ctx.themeMode = Compose.cell("dark")
				ctx.packages = { Neutral = theme:peek() }
				ctx.load = function(): never
					error("module is not shipped")
				end
				local scope: ExampleContext = ctx
				local runtime: Facet.Runtime = ctx.runtime
				local stop, root = Nodes.mount(runtime, function(): Instance
					return scope.Host.ScreenGui { gallery.build(scope) }
				end, target, "ScreenGui")
				local failure = Nodes.as(find(root, "DemoFailure"), "TextLabel")
				expect((failure:HasTag("facet-type-body"))):toBe(true)
				expect(string.find(failure.Text, "could not load", 1, true) ~= nil):toBe(true)
				stop()
				ctx.runtime:dispose()
			end,
		})
		it("numbered places list and load only their own shipped demo", {
			id = "native_gallery::native gallery::numbered places list and load only their own shipped demo",
			run = function()
				for number = 1, 7 do
					local demos = catalogue.list(number)
					expect(#demos):toBe(1)
					local selected = catalogue.boot(nil, nil, number)
					expect(demos[1].id):toBe(selected)
					for _, demo in demos do
						expect(demo.kind):toBe("example")
						local definition: { read build: (ExampleContext) -> Screen } = load("example", demo.module)
						local built, _, stop = mountExample(definition)
						expect(built ~= nil):toBe(true)
						stop()
					end
				end
			end,
		})
		it("switches the entire gallery catalogue through one native root", {
			id = "native_gallery::native gallery::switches the entire gallery catalogue through one native root",
			run = function()
				for _, size in { { 389, 762 }, { 430, 932 }, { 1280, 720 } } do
					local ctx, engine, target = nativeContext(size[1], size[2])
					ctx.selection = Compose.cell("garage")
					ctx.themeMode = Compose.cell("light")
					local theme = Compose.cell(Facet.themes.neutralPackage())
					ctx.theme = theme
					ctx.packages = { Neutral = theme:peek() }
					ctx.load = load
					local sheet: StyleSheet? = nil
					local scope: ExampleContext = ctx
					local runtime: Facet.Runtime = ctx.runtime
					local stop, gui = Nodes.mount(runtime, function(): Instance
						sheet = Facet.themes.createStyleSheet(
							ctx.runtime,
							ctx.theme,
							{ types = ctx.types, theme = ctx.themeMode }
						)
						return scope.Host.ScreenGui "FacetGallery" {
							sheet,
							scope.Host.StyleLink { StyleSheet = Compose.static(sheet) },
							require("../examples/gallery/client/screen").build(scope),
						}
					end, target, "ScreenGui")
					local root = Nodes.as(find(gui, "Gallery"), "Frame")
					expect(assert(sheet).Parent):toBe(gui)
					expect(Nodes.as(find(gui, "StyleLink"), "StyleLink").StyleSheet):toBe(sheet)
					local navigation = Nodes.as(find(root, "Demos"), "Frame")
					expect(Nodes.as(find(navigation, "Tabs"), "ScrollingFrame").Visible):toBe(false)
					local button = Nodes.as(find(Nodes.as(find(root, "Toolbar"), "Frame"), "Showcase"), "TextButton")
					for _, node in Nodes.as(find(root, "Toolbar"), "Frame"):GetDescendants() do
						expect(node:IsA("TextLabel") and node.Text == "Facet gallery"):toBe(false)
					end
					local function pick(id: string)
						Nodes.fire(button.Activated)
						local row = Nodes.as(find(gui, "Demo-" .. id), "TextButton")
						if row == nil then
							error("no demo row " .. id)
						end
						Nodes.fire(row.Activated)
					end
					for _, demo in catalogue.list() do
						pick(demo.id)
						Verify.awaitValue(
							function()
								return if assert(ctx.active):peek() == demo.id
										or assert(ctx.errorMessage):peek() ~= nil
									then true
									else nil
							end,
							5,
							0.01,
							{
								now = os.clock,
								sleep = function(seconds)
									task.wait(seconds)
								end,
							}
						)
						engine.heartbeat:Fire(1 / 60)
						expect(`selected {assert(ctx.selection):peek()}`):toBe(`selected {demo.id}`)
						expect(`active {assert(ctx.active):peek()}; error {assert(ctx.errorMessage):peek()}`):toBe(
							`active {demo.id}; error nil`
						)
						expect((assert(ctx.errorMessage):peek())):toBe(nil)
					end
					pick("garage")
					expect((assert(ctx.active):peek())):toBe("garage")
					Nodes.fire(button.Activated)
					expect(find(gui, "Section") ~= nil):toBe(true)
					expect(find(gui, "DemoList") ~= nil):toBe(true)
					Nodes.fire(
						Nodes.as(find(Nodes.as(find(gui, "Section"), "ScrollingFrame"), "settings"), "TextButton").Activated
					)
					expect(find(gui, "Packages") ~= nil):toBe(true)
					expect((find(gui, "DemoList"))):toBe(nil)
					Nodes.fire(
						Nodes.as(find(Nodes.as(find(gui, "Section"), "ScrollingFrame"), "demos"), "TextButton").Activated
					)
					expect(#Nodes.as(find(gui, "DemoList"), "Frame"):GetChildren() > #catalogue.list()):toBe(true)
					expect(Nodes.as(find(gui, "Demo-garage"), "TextButton").Parent):toBe(find(gui, "DemoList"))
					expect((find(gui, "SectionTitle"))):toBe(nil)
					stop()
					expect(#target:GetChildren()):toBe(0)
					ctx.runtime:dispose()
				end
			end,
		})
		it("types, submits and restarts the retained word game through native input", {
			id = "native_gallery::native gallery::types, submits and restarts the retained word game through native input",
			run = function()
				local built, node, stop, ctx, _, target =
					mountExample(require("../examples/gallery/examples/05_word_game"))
				local answer = built.solution()
				for i = 1, #answer do
					Nodes.fire(Nodes.as(find(target, "Type_" .. answer:sub(i, i)), "InputAction").Pressed)
				end
				Nodes.fire(Nodes.as(find(target, "Submit"), "InputAction").Pressed)
				expect((built.won())):toBe(true)
				expect((built.resultsOpen())):toBe(true)
				expect((built.state(1, 1))):toBe("correct")
				expect(
					(
						Nodes.as(find(Nodes.as(find(node, "tile1_1"), "Frame"), "fill"), "Frame")
							:HasTag("facet-status-success")
					)
				):toBe(true)
				built.restart()
				expect((built.phase())):toBe("playing")
				expect((built.row(1))):toBe("")
				stop()
				expect(#target:GetChildren()):toBe(0)
				ctx.runtime:dispose()
			end,
		})
		it("places and undoes a crossword rack tile without losing the rack", {
			id = "native_gallery::native gallery::places and undoes a crossword rack tile without losing the rack",
			run = function()
				local built, node, stop, ctx, engine =
					mountExample(require("../examples/gallery/examples/06_tile_game"))
				local letter = built.rackLetter(1)
				Nodes.fire(Nodes.as(find(node, "rt1"), "TextButton").Activated)
				Nodes.fire(Nodes.as(find(Nodes.as(find(node, "cell4_4"), "Frame"), "tap"), "TextButton").Activated)
				expect((built.pendingAt(4, 4))):toBe(letter)
				expect((built.rackCount())):toBe(6)
				built.undo()
				expect((built.pendingAt(4, 4))):toBe(nil)
				expect((built.rackCount())):toBe(7)
				stop()
				ctx.runtime:dispose()
			end,
		})
		it("runs a match-three drag and releases its native frame subscription", {
			id = "native_gallery::native gallery::runs a match-three drag and releases its native frame subscription",
			run = function()
				local built, node, stop, ctx, engine = mountExample(require("../examples/gallery/examples/07_match3"))
				local tile = Nodes.as(find(node, "tile" .. assert(built.tileIdAt(1, 1))), "CanvasGroup")
				local drag = Nodes.as(find(tile, "SwapDrag"), "UIDragDetector")
				Nodes.fire(drag.DragStart, ctx.types.Vector2.zero)
				Nodes.fire(drag.DragContinue, ctx.types.Vector2.new(30, 0))
				Nodes.fire(drag.DragEnd)
				expect((built.isResolving())):toBe(true)
				for _ = 1, 240 do
					engine.heartbeat:Fire(1 / 30)
				end
				expect((built.isResolving())):toBe(false)
				expect((built.hasLegalMove())):toBe(true)
				expect((built.tickHookActive())):toBe(false)
				built.swap(1, 1, 1, 2)
				expect((built.tickHookActive())):toBe(true)
				stop()
				expect((built.tickHookActive())):toBe(false)
				ctx.runtime:dispose()
			end,
		})
		it("retains optimistic settings and rolls back rejected server data", {
			id = "native_gallery::native gallery::retains optimistic settings and rolls back rejected server data",
			run = function()
				local built, node, stop, ctx, engine =
					mountExample(require("../examples/gallery/examples/03_settings_sync"))
				Nodes.fire(Nodes.as(find(node, "Music"), "TextButton").Activated)
				expect(built.report().draft.music):toBe(true)
				expect(built.report().server.music):toBe(false)
				Nodes.fire(Nodes.as(find(node, "Deliver"), "TextButton").Activated)
				expect(built.report().server.music):toBe(true)
				Nodes.fire(Nodes.as(find(node, "Invalid"), "TextButton").Activated)
				expect(built.report().draft.volume):toBe(99)
				Nodes.fire(Nodes.as(find(node, "Deliver"), "TextButton").Activated)
				expect(built.report().status):toBe("rejected")
				expect(built.report().draft.volume):toBe(10)
				stop()
				ctx.runtime:dispose()
			end,
		})

		it("selects a playlist row on one click and plays it on a double click or Return", {
			id = "native_gallery::native gallery::selects a playlist row on one click and plays it on a double click or Return",
			run = function()
				local built, node, stop, ctx, engine =
					mountExample(require("../examples/gallery/examples/02_playlist_table"))
				engine.environment.poke(
					Nodes.as(find(node, "Body"), "ScrollingFrame"),
					"AbsoluteWindowSize",
					ctx.types.Vector2.new(600, 400)
				)
				local hit = Nodes.as(find(node, "RowHit"), "TextButton")
				local row = Nodes.as(find(assert(hit.Parent), "Row"), "Frame")
				local E = ctx.types.Enum
				local mouse = { UserInputType = E.UserInputType.MouseButton1, KeyCode = E.KeyCode:FromValue(0) }
				Nodes.fire(hit.Activated, mouse, 1)
				expect((built.nowPlaying:peek())):toBe(nil)
				expect((row:GetAttribute("FacetSelected"))):toBe(true)
				Nodes.fire(hit.Activated, mouse, 1)
				expect((built.nowPlaying:peek())):toBe(nil)
				Nodes.fire(hit.Activated, mouse, 2)
				local playing = built.nowPlaying:peek()
				expect(playing ~= nil):toBe(true)
				built.nowPlaying:set(nil)
				Nodes.fire(hit.Activated, { UserInputType = E.UserInputType.Keyboard, KeyCode = E.KeyCode.Return }, 1)
				expect((built.nowPlaying:peek())):toBe(playing)
				built.nowPlaying:set(nil)
				Nodes.fire(
					hit.Activated,
					{ UserInputType = E.UserInputType.Touch, KeyCode = E.KeyCode:FromValue(0) },
					1
				)
				expect((built.nowPlaying:peek())):toBe(playing)
				stop()
				ctx.runtime:dispose()
			end,
		})

		it("updates and removes the standalone consumer through its controls", {
			id = "native_gallery::native gallery::updates and removes the standalone consumer through its controls",
			run = function()
				local ctx, engine, target = nativeContext()
				local app =
					Facet.app({ runtime = ctx.runtime, types = ctx.types, parent = target, name = "FacetConsumer" })
				local stop, node: ScreenGui = app.mount(function()
					return require("../examples/consumer/src/screen").build(Facet, app.UI)
				end)
				expect(node.Name):toBe("FacetConsumer")
				expect(Nodes.as(find(node, "Panel"), "Frame").BackgroundTransparency):toBe(0)
				expect((Nodes.as(find(node, "Panel"), "Frame"):HasTag("facet-surface"))):toBe(true)
				expect(assert(assert(node):FindFirstChildWhichIsA("StyleLink")).StyleSheet.Parent):toBe(target)
				Nodes.fire(Nodes.as(find(node, "Bump"), "TextButton").Activated)
				expect(Nodes.as(find(node, "Count"), "TextLabel").Text):toBe("1 tap")
				Nodes.fire(Nodes.as(find(node, "Close"), "TextButton").Activated)
				expect((find(node, "Panel"))):toBe(nil)
				stop()
				expect(target:FindFirstChildWhichIsA("ScreenGui")):toBe(nil)
				app.dispose()
				expect(#target:GetChildren()):toBe(0)
				ctx.runtime:dispose()
			end,
		})
		it("requests native haptics and releases effects when the screen closes", {
			id = "native_gallery::native gallery::requests native haptics and releases effects when the screen closes",
			run = function()
				local ctx, engine, target = nativeContext()
				local waveforms: { [unknown]: { FloatCurveKey } } = {}
				engine.environment.onCreate(function(effect)
					if effect:IsA("HapticEffect") then
						engine.environment.fakeOn(
							VerifyRoblox.assertInstance(effect),
							"SetWaveformKeys",
							function(_, keys: { FloatCurveKey })
								waveforms[effect] = keys
							end
						)
					end
				end)
				local build, result = capture(require("../examples/gallery/scenarios/sensory_feedback").build)
				local scope: ExampleContext = ctx
				local runtime: Facet.Runtime = ctx.runtime
				local stop, node = Nodes.mount(runtime, function(): Instance
					local built = build(scope)
					return built.screen()
				end, target, "ScrollingFrame")
				local built = result()
				local plays: { [unknown]: number } = {}
				local stops: { [unknown]: number } = {}
				for _, effect in built.effects do
					engine.environment.fakeOn(VerifyRoblox.assertInstance(effect), "Play", function()
						plays[effect] = (plays[effect] or 0) + 1
					end)
					engine.environment.fakeOn(VerifyRoblox.assertInstance(effect), "Stop", function()
						stops[effect] = (stops[effect] or 0) + 1
					end)
				end
				expect(Nodes.as(find(node, "Press"), "TextButton").PressHapticEffect):toBe(built.effects.press)
				Nodes.fire(Nodes.as(find(node, "Release"), "TextButton").Activated)
				expect(plays[built.effects.release]):toBe(1)
				expect((built.requests:peek())):toBe(1)
				Nodes.fire(Nodes.as(find(node, "Selection"), "TextButton").Activated)
				expect(plays[built.effects.selection]):toBe(1)
				Nodes.fire(Nodes.as(find(node, "Custom"), "TextButton").Activated)
				expect(plays[built.effects.custom]):toBe(1)
				expect(#waveforms[built.effects.custom]):toBe(5)
				expect((built.requests:peek())):toBe(3)
				built.playHaptics:set(false)
				for _, effect in built.effects do
					expect(stops[effect]):toBe(1)
				end
				expect(Nodes.as(find(node, "Press"), "TextButton").PressHapticEffect):toBe(nil)
				Nodes.fire(Nodes.as(find(node, "Release"), "TextButton").Activated)
				expect(plays[built.effects.release]):toBe(1)
				expect((built.requests:peek())):toBe(3)
				expect(built.report().motorConfirmed):toBe(false)
				stop()
				for _, effect in built.effects do
					expect(stops[effect]):toBe(2)
					expect(engine.environment.isAlive(VerifyRoblox.assertInstance(effect))):toBe(false)
				end
				ctx.runtime:dispose()
			end,
		})

		it("selects a nested all-controls tab by path through the showcase API", {
			id = "native_gallery::native gallery::selects a nested all-controls tab by path through the showcase API",
			run = function()
				local ctx, engine, target = nativeContext()
				local build, result = capture(require("../examples/gallery/scenarios/all_controls").build)
				local scope: ExampleContext = ctx
				local runtime: Facet.Runtime = ctx.runtime
				local stop = runtime.mount(function(): Instance
					local built = build(scope)
					return built.screen()
				end, target)
				local built = result()
				expect((built.select("actions"))):toBe(true)
				expect((built.select("actions/menus"))):toBe(true)
				expect(built.report().active):toBe("menus")
				expect((built.select("actions/nope"))):toBe(false)
				stop()
				ctx.runtime:dispose()
			end,
		})
		it("reserves the measured shell toolbar height above the demos", {
			id = "native_gallery::native gallery::reserves the measured shell toolbar height above the demos",
			run = function()
				local ctx, engine, target = nativeContext()
				ctx.selection = Compose.cell("garage")
				ctx.themeMode = Compose.cell("light")
				local theme = Compose.cell(Facet.themes.neutralPackage())
				ctx.theme = theme
				ctx.packages = { Neutral = theme:peek() }
				ctx.load = load
				local scope: ExampleContext = ctx
				local runtime: Facet.Runtime = ctx.runtime
				local stop, gui = Nodes.mount(runtime, function(): Instance
					return scope.Host.ScreenGui "FacetGallery" {
						require("../examples/gallery/client/screen").build(scope),
					}
				end, target, "ScreenGui")
				local root = Nodes.as(find(gui, "Gallery"), "Frame")
				local toolbar, demos =
					Nodes.as(root:FindFirstChild("Toolbar"), "Frame"), Nodes.as(root:FindFirstChild("Demos"), "Frame")
				local row = Nodes.as(find(toolbar, "Row"), "Frame")
				expect(demos.Position.Y.Offset):toBe(56)
				engine.environment.poke(row, "AbsoluteSize", ctx.types.Vector2.new(390, 68))
				expect(demos.Position.Y.Offset):toBe(80)
				expect(demos.Size.Y.Offset):toBe(-80)
				expect(toolbar.Size.Y.Offset):toBe(80)
				engine.environment.poke(row, "AbsoluteSize", ctx.types.Vector2.new(390, 28))
				expect(demos.Position.Y.Offset):toBe(56)
				stop()
				ctx.runtime:dispose()
			end,
		})
		it("keeps action controls ordered responsive and interactive through native layout properties", {
			id = "native_gallery::native gallery::keeps action controls ordered responsive and interactive through native layout properties",
			run = function()
				local ctx, engine, target, viewport = nativeContext()
				local build, result = capture(require("../examples/gallery/scenarios/action_controls").build)
				local scope: ExampleContext = ctx
				local runtime: Facet.Runtime = ctx.runtime
				local stop, root = Nodes.mount(runtime, function(): Instance
					local built = build(scope)
					return built.screen()
				end, target, "Frame")
				local built = result()
				local toolbar = Nodes.as(find(root, "Toolbar"), "Frame")
				expect(Nodes.as(find(root, "Reset"), "TextButton").Parent):toBe(toolbar)
				expect(Nodes.as(find(root, "Enable"), "TextButton").Parent):toBe(toolbar)
				expect(assert(toolbar:FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(
					ctx.types.Enum.FillDirection.Horizontal
				)
				local sections = Nodes.as(find(root, "Sections"), "Frame")
				local layout = assert(sections:FindFirstChildWhichIsA("UIListLayout"))
				expect(layout.FillDirection):toBe(ctx.types.Enum.FillDirection.Horizontal)
				expect(Nodes.as(find(root, "Showroom"), "Frame").Size.X.Scale):toBe(0.5)
				expect(Nodes.as(find(root, "Showroom"), "Frame").LayoutOrder):toBe(1)
				expect(Nodes.as(find(root, "RaceSetup"), "Frame").LayoutOrder):toBe(2)
				expect(Nodes.as(find(root, "Hero"), "ImageLabel").AutomaticSize):toBe(ctx.types.Enum.AutomaticSize.Y)
				expect(
					assert(Nodes.as(find(root, "Hero"), "ImageLabel"):FindFirstChildWhichIsA("UISizeConstraint")).MinSize.Y
				):toBe(240)
				expect(Nodes.as(find(root, "Driver1"), "TextButton").AutomaticSize):toBe(
					ctx.types.Enum.AutomaticSize.None
				)
				expect(
					assert(Nodes.as(find(root, "Drivers"), "Frame"):FindFirstChildWhichIsA("UIGridLayout")).CellSize.Y.Offset
				):toBe(240)
				expect(
					assert(Nodes.as(find(root, "Backgrounds"), "Frame"):FindFirstChildWhichIsA("UIGridLayout")).CellSize.Y.Offset
				):toBe(260)
				expect(
					assert(
						Nodes.as(Nodes.as(find(root, "Driver1"), "TextButton"):FindFirstChild("Content"), "Frame")
							:FindFirstChildWhichIsA("UIListLayout")
					).FillDirection
				):toBe(ctx.types.Enum.FillDirection.Vertical)
				viewport:set({ width = 600, height = 720 })
				expect(layout.FillDirection):toBe(ctx.types.Enum.FillDirection.Vertical)
				expect(Nodes.as(find(root, "Showroom"), "Frame").Size.X.Scale):toBe(1)
				expect(
					assert(Nodes.as(find(root, "Drivers"), "Frame"):FindFirstChildWhichIsA("UIGridLayout")).CellSize.X.Scale
				):toBe(1)
				expect((Nodes.as(find(root, "Driver1"), "TextButton"):GetAttribute("selected"))):toBe(false)
				Nodes.fire(Nodes.as(find(root, "Driver1"), "TextButton").Activated)
				expect(assert(built.report()).status):toBe("Classic driver selected.")
				expect((Nodes.as(find(root, "Driver1"), "TextButton"):GetAttribute("selected"))):toBe(true)
				expect((Nodes.as(find(root, "Driver2"), "TextButton"):GetAttribute("selected"))):toBe(false)
				Nodes.fire(Nodes.as(find(root, "Enable"), "TextButton").Activated)
				expect(Nodes.as(find(root, "Save"), "TextButton").Interactable):toBe(false)
				Nodes.fire(Nodes.as(find(root, "Reset"), "TextButton").Activated)
				Nodes.fire(Nodes.as(find(root, "Save"), "TextButton").Activated)
				expect(assert(built.report()).busy):toBe(true)
				engine.heartbeat:Fire(2)
				expect(assert(built.report()).busy):toBe(false)
				expect(assert(built.report()).status):toBe("Your race is ready.")
				Nodes.fire(Nodes.as(find(root, "OverMediaAction"), "TextButton").Activated)
				expect(assert(built.report()).status):toBe("Replay opened.")
				Nodes.fire(Nodes.as(find(root, "RungLarge"), "TextButton").Activated)
				expect(assert(built.report()).controlSize):toBe("large")
				stop()
				expect((built.report())):toBe(nil)
				ctx.runtime:dispose()
			end,
		})
	end)

	describe("Lab container editing", function()
		it("changes the model on every container page and restores deleted selections with Undo", {
			id = "native_gallery::Lab container editing::changes the model on every container page and restores deleted selections with Undo",
			run = function()
				local build = require("../examples/facet-lab/src/collection_editing")
				for _, kind in { "Table", "VirtualList", "VirtualGrid" } do
					local ctx, engine, target = nativeContext()
					type EditingRow = { id: string, name: string, kind: string, parent: string? }
					local values: { [string]: unknown } = {}
					local function cell<T>(name: string, initial: T): Value<T>
						values[name] = values[name] or Compose.cell(initial)
						return values[name] :: Value<T>
					end
					local scope: ExampleContext = ctx
					local runtime: Facet.Runtime = ctx.runtime
					local stop, root = Nodes.mount(runtime, function(): Instance
						return build({
							UI = ctx.UI,
							Compose = Compose,
							Facet = Facet,
							Host = ctx.Host,
							types = ctx.types,
							ctx = ctx,
							cell = cell,
							log = function()
								return function() end
							end,
						}, kind)
					end, target, "Frame")
					local function press(name: string)
						Nodes.fire(Nodes.as(find(root, name), "TextButton").Activated, nil, 1)
					end
					local none: { EditingRow } = {}
					local rows = cell("editingRows", none)
					local selection = cell("editingSelection", {} :: { [string]: boolean })
					press("NewItem")
					expect(#rows:peek()):toBe(7)
					selection:set({ ["1"] = true, ["3"] = true })
					press("DeleteSelected")
					expect(#rows:peek()):toBe(5)
					expect(selection:peek()["1"]):toBeNil()
					press("UndoEdit")
					expect(#rows:peek()):toBe(7)
					expect(selection:peek()["3"]):toBe(true)
					cell("editingEnabled", true):set(false)
					press("DeleteSelected")
					expect(#rows:peek()):toBe(7)
					stop()
					ctx.runtime:dispose()
				end
			end,
		})
	end)
end
