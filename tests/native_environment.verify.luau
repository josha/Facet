--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	local nativeDrag = require("./lib/native_drag")
	local pointerInput = require("./lib/pointer_input")
	local activation = require("../src/ui/activation")

	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FrameConstructor = typeof(require("@repo/tools/typecheck/aliases").FrameConstructor)
	type ScrollingFrameConstructor = typeof(require("@repo/tools/typecheck/aliases").ScrollingFrameConstructor)
	type MotionLevel = typeof(require("@repo/tools/typecheck/aliases").MotionLevel)
	type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
	type Use = <T>(ReadOnlyValue<T>) -> T

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Roblox = require("./lib/native_engine").types
	local EnvironmentTypes = require("../src/ui/environment_types")
	local Compose: ComposeModule = Facet.Compose
	local adaptive = Facet.adaptive

	local function world(
		services: Nodes.Fields?,
		options: Nodes.Fields?,
		engineOptions: engineLib.Options?,
		setup: { phases: boolean }?
	)
		local engine = engineLib.new(engineOptions)
		if setup and not setup.phases then
			engine.phase = nil
		end
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local gui = engine.new("GuiService")
		local input = engine.new("UserInputService")
		local frames = { Heartbeat = engine.environment.newSignal() }
		local config: ControlOptions = {
			types = engine.types,
			guiService = gui,
			userInputService = input,
			services = { GuiService = gui, UserInputService = input, RunService = Nodes.service(frames, "RunService") },
		}
		Nodes.merge(config.services, services)
		Nodes.merge(config, options)
		local UI = Facet.controls(runtime, config)
		return {
			engine = engine,
			runtime = runtime,
			UI = UI,
			gui = gui,
			input = input,
			frames = frames,
			Enum = engine.types.Enum,
			stop = function()
				runtime:dispose()
			end,
		}
	end

	local function owned(runtime: ComposeRuntime, body: () -> ()): () -> ()
		local owner = Compose.createRootOwner(function()
			body()
		end, runtime.reactor)
		return function()
			owner.dispose()
		end
	end

	verifyHarness:suite("environment: reactive facts from engine sources", function()
		verifyHarness:case("shares window focus across viewports until the last owner leaves", {
			id = "native_environment::environment: reactive facts from engine sources::shares window focus across viewports until the last owner leaves",
			run = function()
				local w = world()
				local gained, lost = w.input.WindowFocused, w.input.WindowFocusReleased
				local beforeGain, beforeLoss = engineLib.connections(gained), engineLib.connections(lost)
				local first: ReadOnlyValue<boolean>?
				local second: ReadOnlyValue<boolean>?
				local stop = owned(w.runtime, function()
					first = w.UI.environment().windowFocused
				end)
				Verify.expect(assert(first):peek()):toBe(true)
				Nodes.fire(lost)
				Verify.expect(assert(first):peek()):toBe(false)
				local release = owned(w.runtime, function()
					second = w.UI.environment(w.engine.new("ScreenGui")).windowFocused
				end)
				Verify.expect(assert(second):peek()):toBe(false)
				Verify.expect(engineLib.connections(gained)):toBe(beforeGain + 1)
				Verify.expect(engineLib.connections(lost)):toBe(beforeLoss + 1)
				stop()
				Nodes.fire(gained)
				Verify.expect(assert(second):peek()):toBe(true)
				release()
				Verify.expect(engineLib.connections(gained)):toBe(beforeGain)
				Verify.expect(engineLib.connections(lost)):toBe(beforeLoss)
				w.stop()
			end,
		})
		verifyHarness:case("takes window focus from a plugin widget instead of the game", {
			id = "native_environment::environment: reactive facts from engine sources::takes window focus from a plugin widget instead of the game",
			run = function()
				local w = world()
				local widget = w.engine.new("DockWidgetPluginGui")
				local UI = Facet.controls(
					w.runtime,
					{ inputParent = widget, userInputService = w.input, types = w.engine.types }
				)
				local stop = owned(w.runtime, function()
					local focused = UI.environment().windowFocused
					Nodes.fire(w.input.WindowFocusReleased)
					Verify.expect(focused:peek()):toBe(true)
					w.engine.environment.fire(widget, "WindowFocusReleased")
					Verify.expect(focused:peek()):toBe(false)
					Nodes.fire(w.input.WindowFocused)
					Verify.expect(focused:peek()):toBe(false)
					w.engine.environment.fire(widget, "WindowFocused")
					Verify.expect(focused:peek()):toBe(true)
				end)
				stop()
				w.stop()
			end,
		})
		verifyHarness:case("exposes the size class and its boolean tests as readables that follow the viewport", {
			id = "native_environment::environment: reactive facts from engine sources::exposes the size class and its boolean tests as readables that follow the viewport",
			run = function()
				local w = world()
				local screen = w.engine.new("ScreenGui")
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(390, 844))
				local env: Facet.Environment
				local reads = 0
				local stop = owned(w.runtime, function()
					env = w.UI.environment(screen)
					Compose.watch(function(use: Use)
						use(env.sizeClass)
						reads += 1
					end)
				end)
				Verify.expect((env.sizeClass:peek())):toBe("compact")
				Verify.expect((env.isCompact:peek())):toBe(true)
				Verify.expect((env.isRegularOrWider:peek())):toBe(false)
				Verify.expect((env.orientation:peek())):toBe("portrait")
				Verify.expect((env.isLandscape:peek())):toBe(false)
				Verify.expect((env.heightClass:peek())):toBe("medium")
				Verify.expect((env.axis:peek())):toBe("y")
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(1280, 720))
				Verify.expect((env.viewportWidth:peek())):toBe(1280)
				Verify.expect((env.sizeClass:peek())):toBe("wide")
				Verify.expect((env.isWide:peek())):toBe(true)
				Verify.expect((env.isRegular:peek())):toBe(false)
				Verify.expect((env.isRegularOrWider:peek())):toBe(true)
				Verify.expect((env.atLeast("regular"):peek())):toBe(true)
				Verify.expect((env.orientation:peek())):toBe("landscape")
				Verify.expect((env.axis:peek())):toBe("x")
				local before = reads
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(1300, 700))
				Verify.expect(reads):toBe(before)
				Verify.expect((pcall(env.atLeast, "huge" :: never))):toBe(false)
				stop()
				w.stop()
			end,
		})

		verifyHarness:case("publishes the engine topbar rectangle without scaling and releases its observation", {
			id = "native_environment::environment: reactive facts from engine sources::publishes the engine topbar rectangle without scaling and releases its observation",
			run = function()
				local w = world()
				local screen = w.engine.new("ScreenGui")
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(390, 844))
				local nativeConsole = false
				w.gui.IsTenFootInterface = function()
					return nativeConsole
				end
				local env: { topbarInset: ReadOnlyValue<Rect>, topbarControlDiameter: ReadOnlyValue<number> }? = nil
				local reads = 0
				local stop = owned(w.runtime, function()
					local facts = w.UI.environment(screen)
					env = facts
					Compose.watch(function(use: Use)
						use(facts.topbarInset)
						reads += 1
					end)
				end)
				local facts = assert(env)
				w.engine.environment.poke(w.gui, "TopbarInset", Roblox.Rect.new(164, 0, 390, 58))
				local inset = facts.topbarInset:peek()
				Verify.expect(inset.Min.X):toBe(164)
				Verify.expect(inset.Height):toBe(58)
				Verify.expect(facts.topbarControlDiameter:peek()):toBe(44)
				nativeConsole = true
				w.engine.environment.poke(w.gui, "TopbarInset", Roblox.Rect.new(193, 0, 1920, 87))
				Verify.expect(facts.topbarControlDiameter:peek()):toBe(44)
				nativeConsole = false
				local initialReads = reads
				w.engine.environment.poke(w.gui, "TopbarInset", Roblox.Rect.new(200, 24, 844, 96))
				w.engine.environment.poke(w.input, "GamepadEnabled", true)
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
				inset = facts.topbarInset:peek()
				Verify.expect(inset.Min.Y):toBe(24)
				Verify.expect(inset.Height):toBe(72)
				Verify.expect(facts.topbarControlDiameter:peek()):toBe(54)
				Verify.expect(reads > initialReads):toBe(true)
				local before = reads
				stop()
				w.engine.environment.poke(w.gui, "TopbarInset", Roblox.Rect.new())
				Verify.expect(reads):toBe(before)
				w.stop()
			end,
		})

		verifyHarness:case("returns an empty topbar rectangle without GuiService", {
			id = "native_environment::environment: reactive facts from engine sources::returns an empty topbar rectangle without GuiService",
			run = function()
				local w = world()
				local UI = Facet.controls(w.runtime, { types = w.engine.types })
				local stop = owned(w.runtime, function()
					local facts = UI.environment()
					local inset = facts.topbarInset:peek()
					Verify.expect(facts.topbarControlDiameter:peek()):toBe(0)
					Verify.expect(inset.Min.X):toBe(0)
					Verify.expect(inset.Min.Y):toBe(0)
					Verify.expect(inset.Width):toBe(0)
					Verify.expect(inset.Height):toBe(0)
				end)
				stop()
				w.stop()
			end,
		})

		verifyHarness:case("publishes safe insets, display size, preferred text size and reduced motion", {
			id = "native_environment::environment: reactive facts from engine sources::publishes safe insets, display size, preferred text size and reduced motion",
			run = function()
				local w = world()
				local E = w.Enum
				local topLeft, bottomRight = Roblox.Vector2.new(0, 58), Roblox.Vector2.new(0, 0)
				w.engine.environment.fakeOn(w.gui, "GetGuiInset", function()
					return topLeft, bottomRight
				end)
				local screen = w.engine.new("ScreenGui")
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(844, 390))
				local env: Facet.Environment
				local stop = owned(w.runtime, function()
					env = w.UI.environment(screen)
				end)
				local insets = env.safeInsets:peek()
				Verify.expect(insets.top):toBe(58)
				Verify.expect(insets.left):toBe(0)
				topLeft, bottomRight = Roblox.Vector2.new(47, 0), Roblox.Vector2.new(47, 21)
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(852, 393))
				insets = env.safeInsets:peek()
				Verify.expect(insets.left):toBe(47)
				Verify.expect(insets.right):toBe(47)
				Verify.expect(insets.bottom):toBe(21)
				Verify.expect(insets.top):toBe(0)
				Verify.expect((env.displaySize:peek())):toBe("Medium")
				Verify.expect((env.isTenFoot:peek())):toBe(false)
				Verify.expect((env.navPlacement:peek())):toBe("bottomBarCompact")
				w.engine.environment.poke(w.gui, "ViewportDisplaySize", E.DisplaySize.Large)
				w.engine.environment.poke(w.input, "MouseEnabled", false)
				w.engine.environment.poke(w.input, "GamepadEnabled", true)
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Gamepad)
				Verify.expect((env.isTenFoot:peek())):toBe(true)
				Verify.expect((env.navPlacement:peek())):toBe("topBar")
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(1920, 1080))
				Verify.expect((env.sizeClass:peek())):toBe("regular")
				Verify.expect((env.heightClass:peek())):toBe("medium")
				w.engine.environment.poke(w.input, "MouseEnabled", true)
				Verify.expect((env.isTenFoot:peek())):toBe(true)
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
				Verify.expect((env.isTenFoot:peek())):toBe(false)
				Verify.expect((env.sizeClass:peek())):toBe("wide")
				Verify.expect((env.heightClass:peek())):toBe("tall")
				Verify.expect((env.preferredTextSize:peek())):toBe("Medium")
				w.engine.environment.poke(w.gui, "PreferredTextSize", E.PreferredTextSize.Largest)
				Verify.expect((env.preferredTextSize:peek())):toBe("Largest")
				Verify.expect((env.reducedMotion:peek())):toBe(false)
				w.engine.environment.poke(w.gui, "ReducedMotionEnabled", true)
				Verify.expect((env.reducedMotion:peek())):toBe(true)
				stop()
				w.stop()
			end,
		})
		verifyHarness:case("measures safe insets from the full screen to the core UI safe area on every side", {
			id = "native_environment::environment: reactive facts from engine sources::measures safe insets from the full screen to the core UI safe area on every side",
			run = function()
				local w = world()
				local E = w.Enum
				w.engine.environment.fakeOn(w.gui, "GetGuiInset", function()
					return Roblox.Vector2.new(0, 36), Roblox.Vector2.new(0, 0)
				end)
				local full: Rect, safe: Rect = Roblox.Rect.new(0, -36, 412, 879), Roblox.Rect.new(0, 0, 412, 831)
				w.engine.environment.fakeOn(w.gui, "GetInsetArea", function(_, inset: Enum.ScreenInsets): Rect
					return (if inset == E.ScreenInsets.None then full else safe) :: Rect
				end)
				local screen = w.engine.new("ScreenGui")
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(412, 915))
				local insets: () -> { top: number, left: number, bottom: number, right: number } = function()
					return { top = -1, left = -1, bottom = -1, right = -1 }
				end
				local stop = owned(w.runtime, function()
					local env = w.UI.environment(screen)
					insets = function()
						return env.safeInsets:peek()
					end
				end)
				Verify.expect(insets()):toEqual({ top = 36, left = 0, bottom = 48, right = 0 })
				full, safe = Roblox.Rect.new(-48, -36, 867, 376), Roblox.Rect.new(0, 0, 819, 376)
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(915, 412))
				Verify.expect(insets()):toEqual({ top = 36, left = 48, bottom = 0, right = 48 })
				stop()
				w.stop()
			end,
		})
		verifyHarness:case(
			"widens safe insets with the status, bottom and side bars and the safe zone a core script reads",
			{
				id = "native_environment::environment: reactive facts from engine sources::widens safe insets with the status, bottom and side bars and the safe zone a core script reads",
				run = function()
					local w = world(nil, nil, { robloxScript = true })
					w.engine.environment.fakeOn(w.gui, "GetGuiInset", function()
						return Roblox.Vector2.new(0, 36), Roblox.Vector2.new(0, 0)
					end)
					local zone = { top = 0, left = 0, bottom = 0, right = 0 }
					w.engine.environment.fakeOn(w.gui, "GetSafeZoneOffsets", function()
						return zone
					end)
					w.engine.environment.poke(w.input, "StatusBarSize", Roblox.Vector2.new(412, 40))
					w.engine.environment.poke(w.input, "BottomBarSize", Roblox.Vector2.new(412, 24))
					w.engine.environment.poke(w.input, "NavBarSize", Roblox.Vector2.new(412, 48))
					local screen = w.engine.new("ScreenGui")
					w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(412, 915))
					local insets: () -> { top: number, left: number, bottom: number, right: number } = function()
						return { top = -1, left = -1, bottom = -1, right = -1 }
					end
					local stop = owned(w.runtime, function()
						local env = w.UI.environment(screen)
						insets = function()
							return env.safeInsets:peek()
						end
					end)
					Verify.expect(insets()):toEqual({ top = 40, left = 0, bottom = 48, right = 0 })
					w.engine.environment.poke(w.input, "NavBarSize", Roblox.Vector2.new(0, 0))
					w.engine.environment.poke(w.input, "RightBarSize", Roblox.Vector2.new(42, 412))
					Verify.expect(insets()):toEqual({ top = 40, left = 0, bottom = 24, right = 42 })
					zone = { top = 27, left = 48, bottom = 27, right = 48 }
					w.engine.environment.fire(w.gui, "SafeZoneOffsetsChanged")
					Verify.expect(insets()):toEqual({ top = 40, left = 48, bottom = 27, right = 48 })
					stop()
					w.stop()
				end,
			}
		)
		verifyHarness:case("shares one camera environment, also with a property function that reruns", {
			id = "native_environment::environment: reactive facts from engine sources::shares one camera environment, also with a property function that reruns",
			run = function()
				local base = world()
				local scene = base.engine.new("Workspace")
				local camera = base.engine.new("Camera")
				camera.Parent = scene
				base.engine.environment.poke(camera, "ViewportSize", Roblox.Vector2.new(390, 844))
				scene.CurrentCamera = camera
				local w = {
					engine = base.engine,
					runtime = base.runtime,
					stop = base.stop,
					UI = Facet.controls(base.runtime, {
						types = base.engine.types,
						guiService = base.gui,
						userInputService = base.input,
						services = {
							Workspace = scene,
							GuiService = base.gui,
							UserInputService = base.input,
							RunService = Nodes.service(base.frames, "RunService"),
						},
					}),
				}
				local first: unknown, second: unknown
				local widths: { number } = {}
				local failures = 0
				local stop = owned(w.runtime, function()
					first = w.UI.environment()
					second = w.UI.environment()
					local width = Compose.formula(function(use: Use): number
						local ok, value = pcall(function()
							return use(w.UI.environment().viewportWidth)
						end)
						if not ok then
							failures += 1
							return -1
						end
						return value
					end)
					Compose.watch(function(use: Use)
						table.insert(widths, use(width))
					end)
				end)
				Verify.expect(first == second):toBe(true)
				Verify.expect(w.UI.environment() == first):toBe(true)
				w.engine.environment.poke(camera, "ViewportSize", Roblox.Vector2.new(1280, 720))
				Verify.expect(failures):toBe(0)
				Verify.expect(widths[#widths]):toBe(1280)
				stop()
				Verify.expect((pcall(w.UI.environment, nil))):toBe(false)
				w.stop()
			end,
		})

		verifyHarness:case("requires an owner and stops observing when the owner ends", {
			id = "native_environment::environment: reactive facts from engine sources::requires an owner and stops observing when the owner ends",
			run = function()
				local w = world()
				Verify.expect((pcall(w.UI.environment, nil))):toBe(false)
				local screen = w.engine.new("ScreenGui")
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(400, 800))
				local env: Facet.Environment
				local stop = owned(w.runtime, function()
					env = w.UI.environment(screen)
				end)
				stop()
				w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(1400, 800))
				Verify.expect((pcall(function()
					return env.viewportWidth:peek()
				end))):toBe(false)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("environment: viewing distance, metric scale and overscan", function()
		local function console(options: Nodes.Fields?, touch: boolean?)
			local w = world(nil, options)
			local E = w.Enum
			w.engine.environment.poke(w.gui, "ViewportDisplaySize", E.DisplaySize.Large)
			w.engine.environment.poke(w.input, "MouseEnabled", false)
			w.engine.environment.poke(w.input, "TouchEnabled", touch == true)
			w.engine.environment.poke(w.input, "GamepadEnabled", true)
			w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Gamepad)
			local screen = w.engine.new("ScreenGui")
			w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(1920, 1080))
			local env: Facet.Environment
			local stop = owned(w.runtime, function()
				env = w.UI.environment(screen)
			end)
			return w, env, function()
				stop()
				w.stop()
			end, screen
		end
		verifyHarness:case(
			"a console-shaped display is ten-foot at 1.5x with the console overscan; a touch handheld is near",
			{
				id = "native_environment::environment: viewing distance, metric scale and overscan::a console-shaped display is ten-foot at 1.5x with the console overscan; a touch handheld is near",
				run = function()
					local _, env, stop = console()
					Verify.expect((env.isTenFoot:peek())):toBe(true)
					Verify.expect((env.metricScale:peek())):toBe(1.5)
					Verify.expect((env.overscanInsets:peek())):toEqual({ top = 60, left = 90, bottom = 60, right = 90 })
					Verify.expect((env.viewingDistanceSource:peek())):toBe("inferred")
					Verify.expect((env.sizeClass:peek())):toBe("regular")
					stop()
					local _, handheld, stopHandheld = console(nil, true)
					Verify.expect((handheld.isTenFoot:peek())):toBe(false)
					Verify.expect((handheld.metricScale:peek())):toBe(1)
					Verify.expect((handheld.overscanInsets:peek()))
						:toEqual({ top = 0, left = 0, bottom = 0, right = 0 })
					Verify.expect((handheld.sizeClass:peek())):toBe("wide")
					stopHandheld()
				end,
			}
		)
		verifyHarness:case("overscan is a proportion of the viewport; authored margins win and none opts out", {
			id = "native_environment::environment: viewing distance, metric scale and overscan::overscan is a proportion of the viewport; authored margins win and none opts out",
			run = function()
				local authored = Compose.cell<<(Facet.SafeInsets | "none")?>>(nil)
				local _, env, stop, screen = console({ environment = { overscanInsets = authored } })
				_.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(1280, 720))
				Verify.expect((env.overscanInsets:peek())):toEqual({ top = 40, left = 60, bottom = 40, right = 60 })
				authored:set({ top = 10, left = 20, bottom = 10, right = 20 })
				Verify.expect((env.overscanInsets:peek())):toEqual({ top = 10, left = 20, bottom = 10, right = 20 })
				authored:set("none")
				Verify.expect((env.overscanInsets:peek())):toEqual({ top = 0, left = 0, bottom = 0, right = 0 })
				stop()
			end,
		})
		verifyHarness:case("scaled follows the metric scale for a number and the effective theme for a metric path", {
			id = "native_environment::environment: viewing distance, metric scale and overscan::scaled follows the metric scale for a number and the effective theme for a metric path",
			run = function()
				local distance = Compose.cell("near")
				local w, env, stop = console({ environment = { viewingDistance = distance } })
				local made: { typeof(env.scaled(0)) } = {}
				local stopScaled = owned(w.runtime, function()
					table.insert(made, (env.scaled(64)))
					table.insert(made, (env.scaled("space.m")))
				end)
				local portrait, gap = made[1], made[2]
				Verify.expect((portrait:peek())):toBe(64)
				local near = gap:peek()
				distance:set("ten-foot")
				Verify.expect((portrait:peek())):toBe(96)
				Verify.expect((gap:peek()) > near):toBe(true)
				Verify.expect((pcall(function()
					return env.scaled(math.huge)
				end))):toBe(false)
				stopScaled()
				stop()
			end,
		})
		verifyHarness:case("native pointer changes keep metric paths aligned with viewing distance", {
			id = "native_environment::environment: viewing distance, metric scale and overscan::native pointer changes keep metric paths aligned with viewing distance",
			run = function()
				for _, options in { {}, { theme = Facet.themes.neutralPackage() } } do
					local w, env, stop = console(options)
					local made: { typeof(env.scaled(0)) } = {}
					local stopScaled = owned(w.runtime, function()
						table.insert(made, (env.scaled("controlSizes.regular.height")))
					end)
					local height = made[1]
					Verify.expect((env.metricScale:peek())):toBe(1.5)
					local distant = height:peek()
					local connections = w.engine.census().connections
					w.engine.environment.poke(w.input, "MouseEnabled", true)
					Verify.expect((env.metricScale:peek())):toBe(1.5)
					w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
					Verify.expect((env.metricScale:peek())):toBe(1)
					Verify.expect((height:peek())):toBe(distant / 1.5)
					w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
					w.engine.environment.poke(w.input, "MouseEnabled", false)
					Verify.expect((env.metricScale:peek())):toBe(1.5)
					Verify.expect((height:peek())):toBe(distant)
					Verify.expect(w.engine.census().connections):toBe(connections)
					stopScaled()
					stop()
					Verify.expect(w.engine.census().connections):toBe(0)
				end
			end,
		})
		verifyHarness:case("scaled relative to a type role follows the player's text size like that role", {
			id = "native_environment::environment: viewing distance, metric scale and overscan::scaled relative to a type role follows the player's text size like that role",
			run = function()
				local boost = 1
				local textService = {
					GetTextSize = function(_, _text: string, size: number): Vector2
						return Roblox.Vector2.new(size, size * boost)
					end,
				}
				local w = world({ TextService = textService })
				local made: { typeof(w.UI.environment().scaled(0)) } = {}
				local refused = false
				local stop = owned(w.runtime, function()
					local env = w.UI.environment()
					table.insert(made, (env.scaled(64, "body")))
					table.insert(made, (env.scaled(64)))
					refused = not pcall(env.scaled, 64, "shout")
				end)
				local face, plain = made[1], made[2]
				Verify.expect((face:peek())):toBe(64)
				boost = 1.5
				w.engine.environment.poke(w.gui, "PreferredTextSize", w.Enum.PreferredTextSize.Largest)
				Verify.expect((face:peek())):toBe(96)
				Verify.expect((plain:peek())):toBe(64)
				Verify.expect(refused):toBe(true)
				stop()
				w.stop()
			end,
		})
		verifyHarness:case("scaled relative to a type role follows a text size preview", {
			id = "native_environment::environment: viewing distance, metric scale and overscan::scaled relative to a type role follows a text size preview",
			run = function()
				local preview = Compose.cell("Medium")
				local w = world(nil, { environment = { preferredTextSize = preview } })
				local made: { typeof(w.UI.environment().scaled(0)) } = {}
				local stop = owned(w.runtime, function()
					table.insert(made, (w.UI.environment().scaled(64, "body")))
				end)
				local face = made[1]
				Verify.expect((face:peek())):toBe(64)
				preview:set("Largest")
				Verify.expect((face:peek()) > 64):toBe(true)
				stop()
				w.stop()
			end,
		})
		verifyHarness:case("an authored viewingDistance outranks the inference and says so", {
			id = "native_environment::environment: viewing distance, metric scale and overscan::an authored viewingDistance outranks the inference and says so",
			run = function()
				local distance = Compose.cell("automatic")
				local w, env, stop = console({ environment = { viewingDistance = distance } })
				distance:set("near")
				Verify.expect((env.isTenFoot:peek())):toBe(false)
				Verify.expect((env.metricScale:peek())):toBe(1)
				Verify.expect((env.viewingDistanceSource:peek())):toBe("authored")
				Verify.expect(env.overscanInsets:peek().left):toBe(0)
				distance:set("ten-foot")
				w.engine.environment.poke(w.input, "MouseEnabled", true)
				w.engine.environment.poke(w.gui, "ViewportDisplaySize", w.Enum.DisplaySize.Medium)
				Verify.expect((env.isTenFoot:peek())):toBe(true)
				Verify.expect((env.metricScale:peek())):toBe(1.5)
				Verify.expect((env.navPlacement:peek())):toBe("topBar")
				distance:set("automatic")
				Verify.expect((env.isTenFoot:peek())):toBe(false)
				Verify.expect((env.viewingDistanceSource:peek())):toBe("inferred")
				distance:set("far")
				Verify.expect((pcall(function()
					return env.isTenFoot:peek()
				end))):toBe(false)
				stop()
				Verify.expect(
					(
						pcall(
							Facet.controls,
							w.runtime,
							{ types = w.engine.types, environment = { distance = "near" } } :: never
						)
					)
				):toBe(false)
			end,
		})
	end)

	type World = typeof(world())

	local function renderStep(w: World)
		return assert(w.engine.phase)("RenderStep", w.Enum.RenderPriority.Last.Value)
	end

	local function fixture(setup: { phases: boolean }?)
		local state = { live = true }
		local camera = Nodes.service({
			NearPlaneZ = -0.5,
			ViewportSize = Roblox.Vector2.new(800, 600),
			WorldToViewportPoint = function(_: unknown, p: Vector3)
				return { X = 400 + p.X * 100 / -p.Z, Y = 300 - p.Y * 100 / -p.Z, Z = -p.Z }
			end,
		}, "Camera")
		local scene = Nodes.service({ CurrentCamera = camera }, "Workspace")
		local part = Nodes.service({
			CFrame = Roblox.CFrame.new(0, 0, -10),
			Size = Roblox.Vector3.new(4, 2, 2),
			IsA = function(_: unknown, name: string)
				return name == "BasePart"
			end,
			IsDescendantOf = function(_: unknown, root: Instance)
				return root == scene and state.live
			end,
		}, "Part")
		local w = world({ Workspace = scene }, nil, nil, setup)
		return w, scene, part, state
	end

	verifyHarness:suite("worldAnchor: proximity anchors around world objects", function()
		verifyHarness:case("samples in the render step after the camera, on one shared binding", {
			id = "native_environment::worldAnchor: proximity anchors around world objects::samples in the render step after the camera, on one shared binding",
			run = function()
				local w, scene, part = fixture()
				local step = renderStep(w)
				Verify.expect((w.engine.environment.connectionsOf(step))):toBe(0)
				local first = w.UI.worldAnchor({ target = part })
				local second = w.UI.worldAnchor({ target = part, offscreen = "retain" })
				Verify.expect((w.engine.environment.connectionsOf(step))):toBe(1)
				Verify.expect((w.engine.environment.connectionsOf(w.frames.Heartbeat))):toBe(0)
				local before = assert(first.anchor:peek().x)
				Nodes.merge(scene.CurrentCamera, {
					WorldToViewportPoint = function(_: unknown, p: Vector3)
						return { X = 500 + p.X * 100 / -p.Z, Y = 300 - p.Y * 100 / -p.Z, Z = -p.Z }
					end,
				})
				w.frames.Heartbeat:Fire()
				w.engine.heartbeat:Fire(1 / 60)
				w.engine.stepPhase("PreRender", 1 / 60)
				Verify.expect(first.anchor:peek().x):toBe(before)
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(first.anchor:peek().x):toBe(before + 100)
				Verify.expect(second.anchor:peek().x):toBe(before + 100)
				first.dispose()
				Verify.expect((w.engine.environment.connectionsOf(step))):toBe(1)
				second.dispose()
				Verify.expect((w.engine.environment.connectionsOf(step))):toBe(0)
				local third = w.UI.worldAnchor({ target = part })
				Verify.expect((w.engine.environment.connectionsOf(step))):toBe(1)
				third.dispose()
				Verify.expect((w.engine.environment.connectionsOf(step))):toBe(0)
				w.stop()
			end,
		})
		verifyHarness:case("follows the shared frame clock on a host without frame phases", {
			id = "native_environment::worldAnchor: proximity anchors around world objects::follows the shared frame clock on a host without frame phases",
			run = function()
				local w, _, part = fixture({ phases = false })
				local binding = w.UI.worldAnchor({ target = part })
				local before = assert(binding.anchor:peek().x)
				part.CFrame = Roblox.CFrame.new(2, 0, -10)
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().x):toBe(before)
				w.engine.heartbeat:Fire(1 / 60)
				Verify.expect(assert(binding.anchor:peek().x) > before):toBe(true)
				local connected = w.engine.environment.connectionsOf(w.engine.heartbeat)
				binding.dispose()
				Verify.expect((w.engine.environment.connectionsOf(w.engine.heartbeat))):toBe(connected - 1)
				w.stop()
			end,
		})
		verifyHarness:case("retains offscreen directions for markers and can suppress occluded targets", {
			id = "native_environment::worldAnchor: proximity anchors around world objects::retains offscreen directions for markers and can suppress occluded targets",
			run = function()
				local w, scene, part = fixture()
				local hit: { Instance: unknown }? = nil
				assert(scene.CurrentCamera).CFrame = Roblox.CFrame.new()
				Nodes.merge(scene, {
					Raycast = function()
						return hit
					end,
				})
				part.CFrame = Roblox.CFrame.new(100, 0, -10)
				local binding = w.UI.worldAnchor({ target = part, offscreen = "retain", occlusion = true })
				Verify.expect(binding.anchor:peek().visible):toBe(true)
				Verify.expect(binding.anchor:peek().onscreen):toBe(false)
				Verify.expect(assert(binding.anchor:peek().x) > 800):toBe(true)
				part.CFrame = Roblox.CFrame.new(100, 0, 10)
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(assert(binding.anchor:peek().x) > 400):toBe(true)
				hit = {
					Instance = {
						IsDescendantOf = function()
							return false
						end,
					},
				}
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().visible):toBe(false)
				Verify.expect(binding.anchor:peek().occluded):toBe(true)
				hit = { Instance = part }
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().visible):toBe(true)
				binding.dispose()
				w.stop()
			end,
		})
		verifyHarness:case("encloses projected corners with padding and updates on the frame", {
			id = "native_environment::worldAnchor: proximity anchors around world objects::encloses projected corners with padding and updates on the frame",
			run = function()
				local w, _, part = fixture()
				local binding = w.UI.worldAnchor({ target = part, padding = 0.15 })
				local a = binding.anchor:peek()
				Verify.expect(a.visible):toBe(true)
				Verify.expect(a.x):toBe(400)
				Verify.expect(a.y):toBe(300)
				Verify.expect(math.abs(assert(a.clearance) - (math.sqrt(20 * 20 + 10 * 10) / 0.9 * 1.15)) < 0.001)
					:toBe(true)
				part.CFrame = Roblox.CFrame.new(2, 0, -5) * Roblox.CFrame.Angles(0, 0.5, 0.3)
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(assert(binding.anchor:peek().x) > assert(a.x)):toBe(true)
				Verify.expect(assert(binding.anchor:peek().clearance) > assert(a.clearance)):toBe(true)
				binding.dispose()
				w.stop()
			end,
		})
		verifyHarness:case("uses relative padding at every distance and defaults to fifteen percent", {
			id = "native_environment::worldAnchor: proximity anchors around world objects::uses relative padding at every distance and defaults to fifteen percent",
			run = function()
				for _, padding in { false, 0, 0.15, 0.5, 1 } :: { false | number } do
					local w, _, part = fixture()
					local binding = w.UI.worldAnchor({
						target = part,
						padding = if padding ~= false then padding else nil,
					})
					for _, distance in { 5, 10, 20 } do
						part.CFrame = Roblox.CFrame.new(0, 0, -distance)
						w.engine.stepPhase("RenderStep", 1 / 60)
						local radius = math.sqrt(200 ^ 2 + 100 ^ 2) / (distance - 1)
						local fraction = if type(padding) == "number" then padding else 0.15
						Verify.expect(
							math.abs(assert(binding.anchor:peek().clearance) / radius - (1 + fraction)) < 0.00001
						)
							:toBe(true)
					end
					binding.dispose()
					w.stop()
				end
			end,
		})
		verifyHarness:case("tracks models, avatar respawns, camera replacement and unavailable targets", {
			id = "native_environment::worldAnchor: proximity anchors around world objects::tracks models, avatar respawns, camera replacement and unavailable targets",
			run = function()
				local w, scene, part = fixture()
				local model = Nodes.service({
					IsA = function(_: unknown, name: string)
						return name == "Model"
					end,
					IsDescendantOf = function(_: unknown, root: Instance)
						return root == scene
					end,
					FindFirstChildWhichIsA = function()
						return part
					end,
					GetBoundingBox = function()
						return part.CFrame, part.Size
					end,
				}, "Model")
				local player = Nodes.service({
					Character = model,
					IsA = function(_: unknown, name: string)
						return name == "Player"
					end,
				}, "Player")
				local target = Compose.cell<<Player?>>(player)
				local binding = w.UI.worldAnchor({ target = target })
				Verify.expect(assert(binding.anchor:peek().clearance) > 0):toBe(true)
				player.Character = nil
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().visible):toBe(false)
				player.Character = model
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().visible):toBe(true)
				target:set(nil)
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().visible):toBe(false)
				target:set(player)
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().visible):toBe(true)
				Nodes.double(scene).CurrentCamera = nil
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().visible):toBe(false)
				binding.dispose()
				binding.dispose()
				Verify.expect((w.engine.environment.connectionsOf(renderStep(w)))):toBe(0)
				w.stop()
			end,
		})
		verifyHarness:case("rejects near-plane intersections and offscreen or removed objects", {
			id = "native_environment::worldAnchor: proximity anchors around world objects::rejects near-plane intersections and offscreen or removed objects",
			run = function()
				local w, _, part, state = fixture()
				local binding = w.UI.worldAnchor({ target = part })
				for _, frame in
					{ Roblox.CFrame.new(0, 0, -1), Roblox.CFrame.new(0, 0, 10), Roblox.CFrame.new(100, 0, -10) }
				do
					part.CFrame = frame
					w.engine.stepPhase("RenderStep", 1 / 60)
					Verify.expect(binding.anchor:peek().visible):toBe(false)
				end
				part.CFrame = Roblox.CFrame.new(0, 0, -10)
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().visible):toBe(true)
				state.live = false
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().visible):toBe(false)
				binding.dispose()
				w.stop()
			end,
		})

		verifyHarness:case("feeds a RadialMenu anchor and releases with its owner", {
			id = "native_environment::worldAnchor: proximity anchors around world objects::feeds a RadialMenu anchor and releases with its owner",
			run = function()
				local w, _, part = fixture()
				local binding: Facet.WorldAnchor
				local stop = owned(w.runtime, function()
					binding = w.UI.worldAnchor({ target = part })
				end)
				Verify.expect((w.engine.environment.connectionsOf(renderStep(w)))):toBe(1)
				Verify.expect(binding.anchor:peek().visible):toBe(true)
				stop()
				Verify.expect((w.engine.environment.connectionsOf(renderStep(w)))):toBe(0)
				Verify.expect(binding.anchor:peek().visible):toBe(false)
				w.stop()
			end,
		})
	end)

	local function box(w: World, parent: Instance, position: Vector2, size: Vector2)
		local node = w.engine.new("Frame")
		w.engine.environment.poke(node, "AbsolutePosition", position)
		w.engine.environment.poke(node, "AbsoluteSize", size)
		node.Parent = parent
		return node
	end

	verifyHarness:suite("scrollTo and scrollToVisible over native ScrollingFrame", function()
		verifyHarness:case("scrolls a mounted ScrollView and animates with the view", {
			id = "native_environment::scrollTo and scrollToVisible over native ScrollingFrame::scrolls a mounted ScrollView and animates with the view",
			run = function()
				local w = world(nil, { motionLevel = "none" })
				local UI = w.UI
				local node: ScrollingFrame
				local stop, root = Nodes.mount(w.runtime, function()
					node = UI.ScrollView "Feed" { UI.VStack "Rows" {} }
					return node
				end, w.engine.new("Folder"), "ScrollingFrame")
				w.engine.environment.poke(root, "AbsoluteWindowSize", Roblox.Vector2.new(100, 100))
				w.engine.environment.poke(root, "AbsoluteCanvasSize", Roblox.Vector2.new(100, 500))
				Verify.expect((UI.scrollTo(node, "bottom"))):toBe(true)
				Verify.expect(root.CanvasPosition.Y):toBe(400)
				stop()
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("focusSection", function()
		verifyHarness:case(
			"returns the selection to the item last selected in the section when it enters from outside",
			{
				id = "native_environment::focusSection::returns the selection to the item last selected in the section when it enters from outside",
				run = function()
					local w = world()
					local screen = w.engine.new("ScreenGui")
					local function button(name: string, parent: Frame)
						local node = w.engine.new("TextButton")
						node.Name = name
						node.Selectable = true
						node.Parent = parent
						return node
					end
					local outline, detail = w.engine.new("Frame"), w.engine.new("Frame")
					outline.Parent, detail.Parent = screen, screen
					local rows = { button("Row1", outline), button("Row2", outline), button("Row3", outline) }
					local field = Nodes.as(button("Field", detail), "TextButton")
					local stop = owned(w.runtime, function()
						w.UI.focusSection(outline)
					end)
					w.gui.SelectedObject = rows[1]
					w.gui.SelectedObject = rows[3]
					w.gui.SelectedObject = field
					w.gui.SelectedObject = rows[1]
					Verify.expect(w.gui.SelectedObject):toBe(rows[3])
					w.gui.SelectedObject = rows[2]
					Verify.expect(w.gui.SelectedObject):toBe(rows[2])
					rows[2].Parent = nil
					w.gui.SelectedObject = field
					w.gui.SelectedObject = rows[1]
					Verify.expect(w.gui.SelectedObject):toBe(rows[1])
					stop()
					w.gui.SelectedObject = field
					w.gui.SelectedObject = rows[3]
					Verify.expect(w.gui.SelectedObject):toBe(rows[3])
					w.stop()
				end,
			}
		)
	end)

	verifyHarness:suite("host selection seam", function()
		local function section(new: (string) -> unknown, parent: Instance): (Frame, { TextButton }, TextButton)
			local screen = new("ScreenGui") :: ScreenGui
			screen.Parent = parent
			local function button(name: string, into: Instance): TextButton
				local node = new("TextButton") :: TextButton
				node.Name = name
				node.Selectable = true
				node.Parent = into
				return node
			end
			local outline, detail = new("Frame") :: Frame, new("Frame") :: Frame
			outline.Parent, detail.Parent = screen, screen
			local rows = { button("Row1", outline), button("Row2", outline), button("Row3", outline) }
			return outline, rows, button("Field", detail)
		end
		verifyHarness:case("moves gamepad focus through SelectedCoreObject for a section mounted under CoreGui", {
			id = "native_environment::host selection seam::moves gamepad focus through SelectedCoreObject for a section mounted under CoreGui",
			run = function()
				local w = world(nil, nil, { robloxScript = true })
				local outline, rows, field = section(w.engine.new, w.engine.new("CoreGui"))
				local stop = owned(w.runtime, function()
					w.UI.focusSection(outline)
				end)
				Nodes.double(w.gui).SelectedCoreObject = rows[1]
				Nodes.double(w.gui).SelectedCoreObject = rows[3]
				Nodes.double(w.gui).SelectedCoreObject = field
				Nodes.double(w.gui).SelectedCoreObject = rows[1]
				Verify.expect(Nodes.double(w.gui).SelectedCoreObject):toBe(rows[3])
				Verify.expect(w.gui.SelectedObject):toBe(nil)
				stop()
				w.stop()
			end,
		})
		verifyHarness:case(
			"keeps a PlayerGui section on SelectedObject when the script can also reach SelectedCoreObject",
			{
				id = "native_environment::host selection seam::keeps a PlayerGui section on SelectedObject when the script can also reach SelectedCoreObject",
				run = function()
					local w = world(nil, nil, { robloxScript = true })
					local outline, rows, field = section(w.engine.new, w.engine.new("PlayerGui"))
					local stop = owned(w.runtime, function()
						w.UI.focusSection(outline)
					end)
					w.gui.SelectedObject = rows[1]
					w.gui.SelectedObject = rows[3]
					w.gui.SelectedObject = field
					w.gui.SelectedObject = rows[1]
					Verify.expect(w.gui.SelectedObject):toBe(rows[3])
					Verify.expect(Nodes.double(w.gui).SelectedCoreObject):toBe(nil)
					stop()
					w.stop()
				end,
			}
		)
		verifyHarness:case(
			"falls back to SelectedObject under CoreGui when the script cannot reach SelectedCoreObject",
			{
				id = "native_environment::host selection seam::falls back to SelectedObject under CoreGui when the script cannot reach SelectedCoreObject",
				run = function()
					local w = world()
					local outline, rows, field = section(w.engine.new, w.engine.new("CoreGui"))
					local stop = owned(w.runtime, function()
						w.UI.focusSection(outline)
					end)
					w.gui.SelectedObject = rows[1]
					w.gui.SelectedObject = rows[3]
					w.gui.SelectedObject = field
					w.gui.SelectedObject = rows[1]
					Verify.expect(w.gui.SelectedObject):toBe(rows[3])
					stop()
					w.stop()
				end,
			}
		)
	end)

	verifyHarness:suite("draggable and dropTarget", function()
		verifyHarness:case("uses the same touch coordinates at long press and movement", {
			id = "native_environment::draggable and dropTarget::uses the same touch coordinates at long press and movement",
			run = function()
				local w = world()
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				local screen, card = w.engine.new("ScreenGui"), w.engine.new("TextButton")
				local V2, V3 = w.engine.types.Vector2, w.engine.types.Vector3
				card.Parent = screen
				w.engine.environment.poke(FixtureRoblox.assertInstance(card), "AbsolutePosition", V2.new(0, 64))
				w.engine.environment.poke(FixtureRoblox.assertInstance(card), "AbsoluteSize", V2.new(56, 64))
				local stop = owned(w.runtime, function()
					w.UI.draggable(card, { payload = 1 })
				end)
				local touch = pointerInput.object(w.engine, {
					UserInputType = w.Enum.UserInputType.Touch,
					UserInputState = w.Enum.UserInputState.Begin,
					Position = V3.new(10, 80, 0),
				})
				nativeDrag.press(card, touch)
				Nodes.fire(card.TouchLongPress, { V2.new(10, 138) }, w.Enum.UserInputState.Begin)
				local ghost = Nodes.as(screen:FindFirstChild("DragGhost"), "TextButton")
				Verify.expect(ghost.Position.Y.Offset):toBe(80)
				touch.Position = V3.new(11, 81, 0)
				nativeDrag.move(w.input, touch)
				Verify.expect(ghost.Position.Y.Offset):toBe(81)
				stop()
				w.stop()
			end,
		})
		verifyHarness:case("picks up a source that is not Active from the screen's long press", {
			id = "native_environment::draggable and dropTarget::picks up a source that is not Active from the screen's long press",
			run = function()
				local w = world()
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				local screen, tile = w.engine.new("ScreenGui"), w.engine.new("Frame")
				local V2, V3 = w.engine.types.Vector2, w.engine.types.Vector3
				tile.Parent = screen
				w.engine.environment.poke(FixtureRoblox.assertInstance(tile), "AbsoluteSize", V2.new(56, 64))
				local stop = owned(w.runtime, function()
					w.UI.draggable(tile, { payload = 1 })
				end)
				local function hold()
					w.engine.environment.fire(
						w.input,
						"TouchLongPress",
						{ V2.new(10, 20) },
						w.Enum.UserInputState.Begin,
						false
					)
				end
				hold()
				Verify.expect(screen:FindFirstChild("DragGhost")):toBeNil()
				nativeDrag.press(
					tile,
					pointerInput.object(w.engine, {
						UserInputType = w.Enum.UserInputType.Touch,
						UserInputState = w.Enum.UserInputState.Begin,
						Position = V3.new(10, 20, 0),
					})
				)
				hold()
				Verify.expect(screen:FindFirstChild("DragGhost") ~= nil):toBe(true)
				stop()
				w.stop()
			end,
		})
		verifyHarness:case("starts immediate touch pickup after travel and preserves scrolling on the other axis", {
			id = "native_environment::draggable and dropTarget::starts immediate touch pickup after travel and preserves scrolling on the other axis",
			run = function()
				for _, scrolling in { false, true } do
					local w = world()
					w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
					local screen, scroll, card =
						w.engine.new("ScreenGui"), w.engine.new("ScrollingFrame"), w.engine.new("TextButton")
					local V2, V3 = w.engine.types.Vector2, w.engine.types.Vector3
					scroll.Parent, card.Parent = screen, scroll
					scroll.ScrollingEnabled = true
					w.engine.environment.poke(FixtureRoblox.assertInstance(card), "AbsolutePosition", V2.new(0, 64))
					w.engine.environment.poke(FixtureRoblox.assertInstance(card), "AbsoluteSize", V2.new(56, 64))
					local stop = owned(w.runtime, function()
						w.UI.draggable(
							card,
							{ payload = 1, touchPickup = "immediate", touchDragAxis = "X", armOnTap = true }
						)
					end)
					local touch = pointerInput.object(w.engine, {
						UserInputType = w.Enum.UserInputType.Touch,
						UserInputState = w.Enum.UserInputState.Begin,
						Position = V3.new(10, 80, 0),
					})
					nativeDrag.press(card, touch)
					Verify.expect(screen:FindFirstChild("DragGhost")):toBeNil()
					touch.Position = V3.new(12, 81, 0)
					nativeDrag.move(w.input, touch)
					Verify.expect(screen:FindFirstChild("DragGhost")):toBeNil()
					touch.Position = if scrolling then V3.new(12, 90, 0) else V3.new(20, 81, 0)
					nativeDrag.move(w.input, touch)
					local ghost = Nodes.maybe(screen:FindFirstChild("DragGhost"), "TextButton")
					if scrolling then
						Verify.expect(ghost):toBeNil()
						Verify.expect(scroll.ScrollingEnabled):toBe(true)
						touch.Position = V3.new(30, 91, 0)
						nativeDrag.move(w.input, touch)
						Verify.expect(screen:FindFirstChild("DragGhost")):toBeNil()
					else
						Verify.expect(ghost ~= nil):toBe(true)
						assert(ghost)
						Verify.expect(ghost.Position):toBe(w.engine.types.UDim2.fromOffset(20, 81))
						Verify.expect(ghost.AnchorPoint.Y):toBe(0.25)
						Verify.expect(scroll.ScrollingEnabled):toBe(false)
					end
					touch.UserInputState = w.Enum.UserInputState.End
					nativeDrag.finish(w.input, touch)
					Verify.expect(scroll.ScrollingEnabled):toBe(true)
					Verify.expect(card:GetAttribute("FacetDragHeld")):toBeNil()
					stop()
					w.stop()
				end
			end,
		})
		local function stage()
			local w = world()
			local screen = w.engine.new("ScreenGui")
			local function box(name: string, y: number)
				local node = w.engine.new("TextButton")
				node.Name, node.Selectable, node.Parent = name, true, screen
				w.engine.environment.poke(
					FixtureRoblox.assertInstance(node),
					"AbsolutePosition",
					w.engine.types.Vector2.new(0, y)
				)
				w.engine.environment.poke(
					FixtureRoblox.assertInstance(node),
					"AbsoluteSize",
					w.engine.types.Vector2.new(100, 40)
				)
				return node
			end
			local card, open, closed =
				Nodes.as(box("Card", 0), "TextButton"),
				Nodes.as(box("Open", 100), "TextButton"),
				Nodes.as(box("Closed", 200), "TextButton")
			local log = {}
			local stop = owned(w.runtime, function()
				w.UI.draggable(card, { payload = "sponsor", armOnTap = true })
				w.UI.dropTarget(open, {
					onDrop = function(payload, info)
						table.insert(log, `drop {payload} {info.target.Name} {info.mode}`)
					end,
					onEnter = function(payload)
						table.insert(log, `enter {payload}`)
					end,
					onLeave = function(payload)
						table.insert(log, `leave {payload}`)
					end,
				})
				w.UI.dropTarget(closed, {
					accepts = function()
						return false, "FULL"
					end,
					onDrop = function()
						table.insert(log, "dropped on a full slot")
					end,
					onReject = function(payload, reason)
						table.insert(log, `reject {payload} {reason}`)
					end,
				})
			end)
			return w, screen, card, open, closed, log, stop
		end
		local function pointer(w: World, kind: string, y: number, held: boolean?): InputObject
			if kind == "MouseMovement" then
				return Nodes.service({
					UserInputType = assert(w.Enum.UserInputType:FromName(kind)),
					UserInputState = w.Enum.UserInputState.End,
					Position = w.engine.types.Vector3.new(50, y, 0),
				}, "InputObject")
			end
			return pointerInput.object(w.engine, {
				UserInputType = assert(w.Enum.UserInputType:FromName(kind)),
				UserInputState = if held then w.Enum.UserInputState.Begin else w.Enum.UserInputState.End,
				Position = w.engine.types.Vector3.new(50, y, 0),
			})
		end
		local function press(screen: ScreenGui, name: string): boolean
			for _, node in screen:GetDescendants() do
				if node:IsA("InputContext") and node.Name == "Facet" .. name and node.Enabled then
					Nodes.fire(Nodes.as(node:FindFirstChild(name), "InputAction").Pressed)
					return true
				end
			end
			return false
		end
		for _, kind in { "MouseButton1", "Touch", "Gamepad", "Keyboard" } do
			for _, reduced in { false, true } do
				verifyHarness:case("press lift " .. kind .. (if reduced then " reduced" else " animated"), {
					id = "native_environment::press lift::" .. kind .. (if reduced then " reduced" else " animated"),
					run = function()
						local w = world(nil, { motionLevel = if reduced then "none" else "normal" })
						local screen, card = w.engine.new("ScreenGui"), w.engine.new("TextButton")
						local V2, V3, D2 = w.engine.types.Vector2, w.engine.types.Vector3, w.engine.types.UDim2
						card.Parent, card.Selectable, card.Size = screen, true, D2.fromOffset(100, 40)
						w.engine.environment.poke(card, "AbsolutePosition", V2.new(20, 30))
						w.engine.environment.poke(card, "AbsoluteSize", V2.new(100, 40))
						local stop = owned(w.runtime, function()
							w.UI.draggable(card, { payload = "tile", previewScale = 1.25 })
						end)
						local scaler = Nodes.as(card:FindFirstChild("PressLift", true), "UIScale")
						local paint = Nodes.as(scaler.Parent, "TextLabel")
						w.engine.environment.poke(
							Nodes.as(card:FindFirstChild("FeedbackUnit"), "Frame"),
							"AbsoluteSize",
							V2.new(100, 1)
						)
						local armed = kind == "Gamepad" or kind == "Keyboard"
						local value = Nodes.as(pointer(w, if armed then "Touch" else kind, 40), "InputObject")
						value.Position, value.UserInputState = V3.new(40, 40, 0), w.Enum.UserInputState.Begin
						if armed then
							w.engine.environment.poke(
								w.input,
								"PreferredInput",
								if kind == "Gamepad"
									then w.Enum.PreferredInput.Gamepad
									else w.Enum.PreferredInput.KeyboardAndMouse
							)
							w.gui.SelectedObject = card
							Verify.expect(press(screen, "DragPickUp")):toBe(true)
						else
							nativeDrag.press(card, value)
							Verify.expect(screen:FindFirstChild("DragGhost")):toBeNil()
						end
						if reduced then
							Verify.expect(scaler.Scale):toBe(1.25)
						else
							Verify.expect(scaler.Scale):toBe(1)
							w.engine.environment.step(0.04)
							Verify.expect(scaler.Scale > 1 and scaler.Scale < 1.25):toBe(true)
						end
						Verify.expect(card.Size):toBe(D2.fromOffset(100, 40))
						if armed then
							local ghost = Nodes.as(screen:FindFirstChild("DragGhost"), "TextButton")
							Verify.expect(assert(ghost:FindFirstChildWhichIsA("UIScale")).Scale):toBe(scaler.Scale)
							w.engine.environment.step(0.1)
							Verify.expect(assert(ghost:FindFirstChildWhichIsA("UIScale")).Scale):toBe(1.25)
							w.engine.environment.step(1)
							Verify.expect(scaler.Scale):toBe(1.25)
							Verify.expect(press(screen, "DragCancel")):toBe(true)
						else
							w.engine.environment.step(0.1)
							Verify.expect(scaler.Scale):toBe(1.25)
							w.frames.Heartbeat.Fire(0)
							Verify.expect(paint.Visible):toBe(true)
							w.engine.environment.step(1)
							Verify.expect(scaler.Scale):toBe(1.25)
							value.UserInputState = w.Enum.UserInputState.End
							nativeDrag.finish(w.input, value)
							Verify.expect(screen:FindFirstChild("DragGhost")):toBeNil()
						end
						if reduced then
							Verify.expect(scaler.Scale):toBe(1)
						else
							w.engine.environment.step(0.04)
							Verify.expect(scaler.Scale > 1 and scaler.Scale < 1.25):toBe(true)
							w.engine.environment.step(0.1)
							Verify.expect(scaler.Scale):toBe(1)
						end
						stop()
						w.stop()
						Verify.expect(w.engine.environment.connectionsOf(w.frames.Heartbeat)):toBe(0)
						Verify.expect(w.engine.census().connections):toBe(0)
					end,
				})
			end
		end
		for _, kind in { "MouseButton1", "Touch" } do
			verifyHarness:case("press lift carries into the ghost " .. kind, {
				id = "native_environment::press lift::handoff " .. kind,
				run = function()
					local w = world()
					local screen, card = w.engine.new("ScreenGui"), w.engine.new("TextButton")
					local V2, V3, D2 = w.engine.types.Vector2, w.engine.types.Vector3, w.engine.types.UDim2
					card.Parent, card.Size = screen, D2.fromOffset(100, 40)
					w.engine.environment.poke(card, "AbsolutePosition", V2.new(20, 30))
					w.engine.environment.poke(card, "AbsoluteSize", V2.new(100, 40))
					local stop = owned(w.runtime, function()
						w.runtime.connect(card, "AttributeChanged", function(name)
							if name == "FacetDragHeld" then
								card.TextTransparency = if card:GetAttribute("FacetDragHeld") then 1 else 0
							end
						end)
						w.UI.draggable(card, { payload = "tile", previewScale = 1.25 })
					end)
					w.engine.environment.poke(
						Nodes.as(card:FindFirstChild("FeedbackUnit"), "Frame"),
						"AbsoluteSize",
						V2.new(100, 1)
					)
					local value = Nodes.as(pointer(w, kind, 40), "InputObject")
					value.Position, value.UserInputState = V3.new(40, 40, 0), w.Enum.UserInputState.Begin
					nativeDrag.press(card, value)
					w.engine.environment.step(0.04)
					w.frames.Heartbeat.Fire(0)
					local scale = Nodes.as(card:FindFirstChild("PressLift", true), "UIScale").Scale
					Verify.expect(scale > 1 and scale < 1.25):toBe(true)
					if kind == "Touch" then
						Nodes.fire(card.TouchLongPress, { V2.new(40, 40) }, w.Enum.UserInputState.Begin)
					else
						local movement = pointer(w, "MouseMovement", 40)
						movement.Position = V3.new(50, 40, 0)
						nativeDrag.move(w.input, movement)
					end
					local ghost = Nodes.as(screen:FindFirstChild("DragGhost"), "TextLabel")
					local transform = assert(ghost:FindFirstChildWhichIsA("UIScale"))
					Verify.expect(ghost.Visible):toBe(true)
					Verify.expect(ghost.TextTransparency):toBe(0)
					Verify.expect(card.TextTransparency):toBe(1)
					Verify.expect(transform.Scale):toBe(scale)
					Verify.expect(ghost.Size):toBe(D2.fromOffset(100, 40))
					Verify.expect(Nodes.as(card:FindFirstChild("PressLift", true), "UIScale").Scale):toBe(1)
					local left = ghost.Position.X.Offset - ghost.AnchorPoint.X * 100 * scale
					local top = ghost.Position.Y.Offset - ghost.AnchorPoint.Y * 40 * scale
					Verify.expect(
						math.abs(left - (20 - 50 * (scale - 1) + (if kind == "Touch" then 0 else 10))) < 0.001
					)
						:toBe(true)
					Verify.expect(math.abs(top - (30 - 20 * (scale - 1))) < 0.001):toBe(true)
					w.engine.environment.step(0.1)
					Verify.expect(transform.Scale):toBe(1.25)
					Verify.expect(card.Size):toBe(D2.fromOffset(100, 40))
					Verify.expect(Nodes.as(card:FindFirstChild("PressLift", true), "UIScale").Scale):toBe(1)
					stop()
					w.stop()
				end,
			})
		end

		verifyHarness:case(
			"picks a source up after a pointer travels, shows a ghost and drops on the target under it",
			{
				id = "native_environment::draggable and dropTarget::picks a source up after a pointer travels, shows a ghost and drops on the target under it",
				run = function()
					local w, screen, card, _, _, log, stop = stage()
					local mouse = Nodes.as(pointer(w, "MouseButton1", 20, true), "InputObject")
					nativeDrag.press(card, mouse)
					nativeDrag.move(w.input, pointer(w, "MouseMovement", 23))
					Verify.expect((screen:FindFirstChild("DragGhost"))):toBeNil()
					nativeDrag.move(w.input, pointer(w, "MouseMovement", 120))
					local ghost = Nodes.as(screen:FindFirstChild("DragGhost"), "TextButton")
					Verify.expect(ghost ~= nil):toBe(true)
					Verify.expect(ghost.Position.Y.Offset):toBe(120)
					w.engine.environment.poke(screen, "AbsolutePosition", w.engine.types.Vector2.new(0, -58))
					nativeDrag.move(w.input, pointer(w, "MouseMovement", 121))

					Verify.expect(ghost.Position.Y.Offset):toBe(121 + 58)
					Verify.expect((card:GetAttribute("FacetDragHeld"))):toBe(true)
					Verify.expect((card:HasTag("facet-drag-held"))):toBe(true)
					mouse.Position = w.engine.types.Vector3.new(50, 120, 0)
					nativeDrag.finish(w.input, mouse)
					Verify.expect((table.concat(log, "; ")))
						:toBe("enter sponsor; drop sponsor Open pointer; leave sponsor")
					for _ = 1, 60 do
						w.engine.heartbeat:Fire(1 / 120)
					end
					Verify.expect((screen:FindFirstChild("DragGhost"))):toBeNil()
					Verify.expect((card:GetAttribute("FacetDragHeld"))):toBeNil()
					table.clear(log)
					mouse.Position = w.engine.types.Vector3.new(50, 20, 0)
					mouse.UserInputState = w.Enum.UserInputState.Begin
					nativeDrag.press(card, mouse)
					nativeDrag.move(w.input, pointer(w, "MouseMovement", 220))
					mouse.Position = w.engine.types.Vector3.new(50, 220, 0)
					nativeDrag.finish(w.input, mouse)
					Verify.expect((table.concat(log, "; "))):toBe("reject sponsor FULL")
					stop()
					w.stop()
				end,
			}
		)
		verifyHarness:case(
			"a press on the source releases a mark an earlier press left, even when its object already reads End",
			{
				id = "native_environment::draggable and dropTarget::a press on the source releases a mark an earlier press left, even when its object already reads End",
				run = function()
					local w, _, card, _, _, _, stop = stage()
					local mouse = Nodes.as(pointer(w, "MouseButton1", 20, false), "InputObject")
					activation.consume(mouse)
					Verify.expect(activation.consumed(mouse)):toBe(true)
					nativeDrag.press(card, mouse)
					Verify.expect(activation.consumed(mouse)):toBe(false)
					local held = Nodes.as(pointer(w, "MouseButton1", 20, true), "InputObject")
					activation.consume(held)
					nativeDrag.press(card, held)
					Verify.expect(activation.consumed(held)):toBe(true)
					activation.release(held)
					stop()
					w.stop()
				end,
			}
		)
		verifyHarness:case("preserves detector GUI coordinates with a top bar before selecting a nested target", {
			id = "native_environment::draggable and dropTarget::preserves detector GUI coordinates with a top bar before selecting a nested target",
			run = function()
				local w, screen, card, open, _, log, stop = stage()
				local V2 = w.engine.types.Vector2
				w.engine.environment.fakeOn(w.gui, "GetGuiInset", function()
					return V2.new(0, 58), V2.zero
				end)
				local outer, inner = w.engine.new("ScrollingFrame"), w.engine.new("ScrollingFrame")
				outer.Parent, inner.Parent, open.Parent = screen, outer, inner
				for _, node in { outer, inner } do
					w.engine.environment.poke(FixtureRoblox.assertInstance(node), "AbsolutePosition", V2.zero)
					w.engine.environment.poke(
						FixtureRoblox.assertInstance(node),
						"AbsoluteWindowSize",
						V2.new(300, 300)
					)
				end
				local detector = Nodes.as(card:FindFirstChild("FacetDragDetector"), "UIDragDetector")
				Nodes.fire(detector.DragStart, V2.new(50, 20))
				Nodes.fire(card.InputBegan, pointer(w, "MouseButton1", 20, true))
				Nodes.fire(detector.DragContinue, V2.new(50, 120))
				Verify.expect(Nodes.as(screen:FindFirstChild("DragGhost"), "TextButton").Position.Y.Offset):toBe(120)
				Nodes.fire(detector.DragEnd, V2.new(50, 120))
				Verify.expect(table.concat(log, "; ")):toBe("enter sponsor; drop sponsor Open pointer; leave sponsor")
				for _ = 1, 60 do
					w.engine.heartbeat:Fire(1 / 120)
				end
				stop()
				w.stop()
			end,
		})

		verifyHarness:case("keeps the original mouse and touch pickup point as the preview moves", {
			id = "native_environment::draggable and dropTarget::keeps the original mouse and touch pickup point as the preview moves",
			run = function()
				for _, kind in { "MouseButton1", "Touch" } do
					local w, screen, card, _, _, _, stop = stage()
					local V2, V3 = w.engine.types.Vector2, w.engine.types.Vector3
					local value = Nodes.as(pointer(w, kind, 30), "InputObject")
					value.Position = V3.new(10, 30, 0)
					value.UserInputState = w.Enum.UserInputState.Begin
					nativeDrag.press(card, value)
					if kind == "Touch" then
						value.Position = V3.new(12, 31, 0)
						Nodes.fire(card.TouchLongPress, { V2.new(12, 31) }, w.Enum.UserInputState.Begin)
						value.Position = V3.new(25, 32, 0)
					else
						value.Position = V3.new(25, 32, 0)
						local movement = pointer(w, "MouseMovement", 32)
						movement.Position = value.Position
						nativeDrag.move(w.input, movement)
					end
					local ghost = Nodes.as(screen:FindFirstChild("DragGhost"), "TextButton")
					Verify.expect(math.abs(ghost.AnchorPoint.X - 0.1) < 0.0001):toBe(true)
					Verify.expect(ghost.AnchorPoint.Y):toBe(0.75)
					Verify.expect(ghost.Position):toBe(w.engine.types.UDim2.fromOffset(25, 32))
					Verify.expect(
						math.abs(ghost.Position.X.Offset - ghost.AnchorPoint.X * ghost.Size.X.Offset - 15) < 0.0001
					)
						:toBe(true)
					stop()
					w.stop()
				end
			end,
		})

		verifyHarness:case("arms from the keyboard or pad, drops on the selected target and cancels with B", {
			id = "native_environment::draggable and dropTarget::arms from the keyboard or pad, drops on the selected target and cancels with B",
			run = function()
				local w, screen, card, open, _, log, stop = stage()
				Verify.expect((press(screen, "DragPickUp"))):toBe(false)
				w.gui.SelectedObject = card
				Verify.expect((press(screen, "DragPickUp"))):toBe(true)
				Verify.expect((card:GetAttribute("FacetDragHeld"))):toBe(true)
				w.gui.SelectedObject = open
				Verify.expect((press(screen, "DragDrop"))):toBe(true)
				Verify.expect((table.concat(log, "; "))):toBe("enter sponsor; drop sponsor Open armed; leave sponsor")
				table.clear(log)
				w.gui.SelectedObject = card
				press(screen, "DragPickUp")
				Verify.expect((press(screen, "DragCancel"))):toBe(true)
				Verify.expect((card:GetAttribute("FacetDragHeld"))):toBeNil()
				Verify.expect(#log):toBe(0)
				stop()
				w.stop()
			end,
		})

		verifyHarness:case(
			"arms a Facet Button source and drops on a Facet Button target through their own activation",
			{
				id = "native_environment::draggable and dropTarget::arms a Facet Button source and drops on a Facet Button target through their own activation",
				run = function()
					local w = world()
					local screen = w.engine.new("ScreenGui")
					local log = {}
					local stop, root = Nodes.mount(w.runtime, function()
						local card = w.UI.Button "Card" { label = "Card" }
						local slot = w.UI.Button "Slot" { label = "Slot" }
						w.UI.draggable(card, { payload = "card" })
						w.UI.dropTarget(slot, {
							onDrop = function(payload, info)
								table.insert(log, `{payload} {info.mode}`)
							end,
						})
						return Facet.host(w.runtime).Frame({ card, slot })
					end, screen, "Frame")
					local card, slot =
						Nodes.as(root:FindFirstChild("Card"), "TextButton"),
						Nodes.as(root:FindFirstChild("Slot"), "TextButton")

					local pad = { UserInputType = w.Enum.UserInputType.Gamepad1, KeyCode = w.Enum.KeyCode.ButtonA }
					Nodes.fire(card.Activated, pad)
					Verify.expect((card:GetAttribute("FacetDragHeld"))):toBe(true)
					Nodes.fire(slot.Activated, pad)
					Verify.expect((table.concat(log, ";"))):toBe("card armed")
					Nodes.fire(card.Activated, { UserInputType = w.Enum.UserInputType.MouseButton1 })
					Verify.expect((card:GetAttribute("FacetDragHeld"))):toBeNil()
					stop()
					w.stop()
				end,
			}
		)

		verifyHarness:case(
			"an armOnTap tap runs the source's own activation first, then arms; a mouse click only activates",
			{
				id = "native_environment::draggable and dropTarget::an armOnTap tap runs the source's own activation first, then arms; a mouse click only activates",
				run = function()
					for _, kind in { "Touch", "MouseButton1" } do
						local w = world()
						local screen = w.engine.new("ScreenGui")
						local log = {}
						local stop = w.runtime.mount(function()
							local card = w.UI.Button "Card" {
								label = "Card",
								onActivate = function()
									table.insert(log, "ACT Card")
								end,
							}
							w.UI.draggable(card, {
								payload = "card",
								armOnTap = true,
								onStart = function(_, mode)
									table.insert(log, `START {mode}`)
								end,
							})
							return card
						end, screen)
						local card = Nodes.as(screen:FindFirstChild("Card", true), "TextButton")
						local press = pointerInput.object(w.engine, {
							UserInputType = assert(w.Enum.UserInputType:FromName(kind)),
							Position = w.engine.types.Vector3.new(10, 10, 0),
						})
						nativeDrag.press(card, press)
						press.UserInputState = w.Enum.UserInputState.End
						Nodes.fire(card.Activated, press, 0)
						Nodes.fire(card.InputEnded, press)
						if kind == "Touch" then
							Verify.expect(`{kind}: {table.concat(log, "; ")}`):toBe("Touch: ACT Card; START armed")
							Verify.expect((card:GetAttribute("FacetDragHeld"))):toBe(true)
						else
							Verify.expect(`{kind}: {table.concat(log, "; ")}`):toBe("MouseButton1: ACT Card")
							Verify.expect((card:GetAttribute("FacetDragHeld"))):toBeNil()
						end
						stop()
						w.stop()
					end
				end,
			}
		)

		verifyHarness:case("an armOnTap source hidden by its own activation does not arm", {
			id = "native_environment::draggable and dropTarget::an armOnTap source hidden by its own activation does not arm",
			run = function()
				local w = world()
				local screen = w.engine.new("ScreenGui")
				local starts = 0
				local stop = w.runtime.mount(function()
					local card: TextButton
					card = w.UI.Button "Card" {
						label = "Card",
						onActivate = function()
							card.Visible = false
						end,
					}
					w.UI.draggable(card, {
						payload = "card",
						armOnTap = true,
						onStart = function()
							starts += 1
						end,
					})
					return card
				end, screen)
				local card = Nodes.as(screen:FindFirstChild("Card", true), "TextButton")
				local touch = pointerInput.object(w.engine, {
					UserInputType = w.Enum.UserInputType.Touch,
					Position = w.engine.types.Vector3.new(10, 10, 0),
				})
				nativeDrag.press(card, touch)
				touch.UserInputState = w.Enum.UserInputState.End
				Nodes.fire(card.Activated, touch, 0)
				Nodes.fire(card.InputEnded, touch)
				Verify.expect(card.Visible):toBe(false)
				Verify.expect(starts):toBe(0)
				Verify.expect((card:GetAttribute("FacetDragHeld"))):toBeNil()
				stop()
				w.stop()
			end,
		})

		verifyHarness:case(
			"an armOnTap tap whose source InputEnded never comes arms on the next frame, once, and a source disabled before then arms and ends as on main",
			{
				id = "native_environment::draggable and dropTarget::an armOnTap tap whose source InputEnded never comes arms on the next frame, once, and a source disabled before then arms and ends as on main",
				run = function()
					for _, variant in { "noEnded", "withEnded", "ineligible", "unmounted" } do
						local w = world(nil, { motionLevel = "none" })
						local screen = w.engine.new("ScreenGui")
						local log = {}
						local allowed = Compose.cell(true)
						local stop = w.runtime.mount(function()
							local card = w.UI.Button "Card" {
								label = "Card",
								onActivate = function()
									table.insert(log, "ACT Card")
								end,
							}
							w.UI.draggable(card, {
								payload = "card",
								armOnTap = true,
								previewScale = 1.25,
								enabled = allowed,
								onStart = function(_, mode)
									table.insert(log, `START {mode}`)
								end,
								onEnd = function(accepted, reason)
									table.insert(log, `END {accepted} {reason}`)
								end,
							})
							return card
						end, screen)
						local card = Nodes.as(screen:FindFirstChild("Card", true), "TextButton")
						local scaler = Nodes.as(card:FindFirstChild("PressLift", true), "UIScale")
						local press = pointerInput.object(w.engine, {
							UserInputType = w.Enum.UserInputType.Touch,
							Position = w.engine.types.Vector3.new(10, 10, 0),
						})
						nativeDrag.press(card, press)
						Verify.expect(`{variant}: {scaler.Scale}`):toBe(`{variant}: 1.25`)
						press.UserInputState = w.Enum.UserInputState.End
						Nodes.fire(card.Activated, press, 0)
						if variant == "withEnded" then
							Nodes.fire(card.InputEnded, press)
						elseif variant == "ineligible" then
							allowed:set(false)
						elseif variant == "unmounted" then
							stop()
						end
						Verify.expect(`{variant}: {table.concat(log, "; ")}`):toBe(
							if variant == "withEnded" then "withEnded: ACT Card; START armed" else `{variant}: ACT Card`
						)
						w.engine.heartbeat:Fire(1 / 60)
						local armed = variant == "noEnded" or variant == "withEnded"
						local started = armed or variant == "ineligible"
						local expected = if started then `{variant}: ACT Card; START armed` else `{variant}: ACT Card`
						Verify.expect(`{variant}: {table.concat(log, "; ")}`):toBe(expected)
						w.engine.heartbeat:Fire(1 / 60)
						if variant == "noEnded" then
							Nodes.fire(card.InputEnded, press)
						end
						if variant == "ineligible" then
							expected ..= "; END false The source changed"
						end
						Verify.expect(`{variant}: {table.concat(log, "; ")}`):toBe(expected)
						if variant ~= "unmounted" then
							Verify.expect(`{variant}: {card:GetAttribute("FacetDragHeld")}`)
								:toBe(if armed then `{variant}: true` else `{variant}: nil`)
							if not armed then
								Verify.expect(`{variant}: {scaler.Scale}`):toBe(`{variant}: 1`)
							end
							stop()
						end
						w.stop()
					end
				end,
			}
		)

		verifyHarness:case("an armOnTap source disabled by its own activation still arms, then its session ends", {
			id = "native_environment::draggable and dropTarget::an armOnTap source disabled by its own activation still arms, then its session ends",
			run = function()
				local w = world(nil, { motionLevel = "none" })
				local screen = w.engine.new("ScreenGui")
				local log = {}
				local allowed = Compose.cell(true)
				local stop = w.runtime.mount(function()
					local card = w.UI.Button "Card" {
						label = "Card",
						onActivate = function()
							table.insert(log, "ACT Card")
							allowed:set(false)
						end,
					}
					w.UI.draggable(card, {
						payload = "card",
						armOnTap = true,
						previewScale = 1.25,
						enabled = allowed,
						onStart = function(_, mode)
							table.insert(log, `START {mode}`)
						end,
						onEnd = function(accepted, reason)
							table.insert(log, `END {accepted} {reason}`)
						end,
					})
					return card
				end, screen)
				local card = Nodes.as(screen:FindFirstChild("Card", true), "TextButton")
				local scaler = Nodes.as(card:FindFirstChild("PressLift", true), "UIScale")
				local press = pointerInput.object(w.engine, {
					UserInputType = w.Enum.UserInputType.Touch,
					Position = w.engine.types.Vector3.new(10, 10, 0),
				})
				nativeDrag.press(card, press)
				press.UserInputState = w.Enum.UserInputState.End
				Nodes.fire(card.Activated, press, 0)
				Nodes.fire(card.InputEnded, press)
				Nodes.fire(w.input.InputEnded, press, false)
				local atRelease = `{table.concat(log, "; ")} | {card:GetAttribute("FacetDragHeld")} | {scaler.Scale}`
				w.engine.heartbeat:Fire(1 / 60)
				w.engine.heartbeat:Fire(1 / 60)
				local after = `{table.concat(log, "; ")} | {card:GetAttribute("FacetDragHeld")} | {scaler.Scale}`
				Verify.expect(atRelease):toBe("ACT Card; START armed | true | 1.25")
				Verify.expect(after):toBe("ACT Card; START armed; END false The source changed | nil | 1")
				stop()
				w.stop()
			end,
		})

		verifyHarness:case(
			"leaves a moving finger to the scroller and picks up on the engine's long press, whose press never activates",
			{
				id = "native_environment::draggable and dropTarget::leaves a moving finger to the scroller and picks up on the engine's long press, whose press never activates",
				run = function()
					local w = world()
					local screen = w.engine.new("ScreenGui")
					local V2, V3 = w.engine.types.Vector2, w.engine.types.Vector3
					local log, opened = {}, 0
					local stop, root = Nodes.mount(w.runtime, function()
						local card = w.UI.Button "Card" {
							label = "Card",
							onActivate = function()
								opened += 1
							end,
						}
						local slot = Facet.host(w.runtime).Frame({ Name = "Slot" })
						w.UI.draggable(card, { payload = "card" })
						w.UI.dropTarget(slot, {
							onDrop = function(payload, info)
								table.insert(log, `{payload} {info.mode}`)
							end,
						})
						return Facet.host(w.runtime).ScrollingFrame({
							Name = "List",
							card,
							slot,
						})
					end, screen, "ScrollingFrame")
					local card, slot =
						Nodes.as(root:FindFirstChild("Card"), "TextButton"),
						Nodes.as(root:FindFirstChild("Slot"), "Frame")
					w.engine.environment.poke(root, "AbsoluteWindowSize", V2.new(100, 200))
					w.engine.environment.poke(root, "AbsoluteSize", V2.new(100, 200))
					w.engine.environment.poke(FixtureRoblox.assertInstance(card), "AbsolutePosition", V2.new(0, 0))
					w.engine.environment.poke(FixtureRoblox.assertInstance(card), "AbsoluteSize", V2.new(100, 40))
					w.engine.environment.poke(FixtureRoblox.assertInstance(slot), "AbsolutePosition", V2.new(0, 100))
					w.engine.environment.poke(FixtureRoblox.assertInstance(slot), "AbsoluteSize", V2.new(100, 40))
					local function finger(y: number)
						local value = w.engine.new("InputObject")
						value.UserInputType = w.Enum.UserInputType.Touch
						value.UserInputState = w.Enum.UserInputState.Begin
						value.Position = V3.new(50, y, 0)
						return value
					end
					local flick = Nodes.as(finger(20), "InputObject")
					nativeDrag.press(card, flick)
					flick.Position = V3.new(50, 120, 0)
					nativeDrag.move(w.input, flick)
					Verify.expect((screen:FindFirstChild("DragGhost", true))):toBeNil()
					flick.UserInputState = w.Enum.UserInputState.End
					nativeDrag.finish(w.input, flick)
					Verify.expect(#log):toBe(0)
					local hold = Nodes.as(finger(20), "InputObject")
					nativeDrag.press(card, hold)
					Nodes.fire(card.TouchLongPress, { V2.new(50, 20) }, w.Enum.UserInputState.Begin)
					Verify.expect(screen:FindFirstChild("DragGhost", true) ~= nil):toBe(true)
					Verify.expect(root.ScrollingEnabled):toBe(false)
					hold.Position = V3.new(50, 120, 0)
					nativeDrag.move(w.input, hold)
					hold.UserInputState = w.Enum.UserInputState.End
					nativeDrag.finish(w.input, hold)
					Verify.expect((table.concat(log, ";"))):toBe("card pointer")
					Verify.expect(root.ScrollingEnabled):toBe(true)
					Nodes.fire(card.Activated, hold)
					Verify.expect(opened):toBe(0)
					Nodes.fire(card.Activated, finger(20))
					Verify.expect(opened):toBe(1)

					local mouse = w.engine.new("InputObject")
					mouse.UserInputType, mouse.Position = w.Enum.UserInputType.MouseButton1, V3.new(50, 20, 0)
					nativeDrag.press(card, mouse)
					nativeDrag.move(w.input, {
						UserInputType = w.Enum.UserInputType.MouseMovement,
						Position = V3.new(50, 120, 0),
					})
					mouse.UserInputState, mouse.Position = w.Enum.UserInputState.End, V3.new(50, 120, 0)
					nativeDrag.finish(w.input, mouse)
					Nodes.fire(card.Activated, mouse)
					Verify.expect(opened):toBe(1)
					w.engine.heartbeat:Fire(1 / 60)
					Nodes.fire(card.Activated, mouse)
					Verify.expect(opened):toBe(2)
					stop()
					w.stop()
				end,
			}
		)

		verifyHarness:case("arms on a tap when armOnTap is set and places on the next tapped target", {
			id = "native_environment::draggable and dropTarget::arms on a tap when armOnTap is set and places on the next tapped target",
			run = function()
				local w, _, card, open, _, log, stop = stage()
				local tap = Nodes.as(pointer(w, "Touch", 20, true), "InputObject")
				nativeDrag.press(card, tap)
				nativeDrag.finish(w.input, tap)
				Nodes.fire(card.InputEnded, tap)
				Verify.expect((card:GetAttribute("FacetDragHeld"))):toBe(true)
				nativeDrag.press(open, pointer(w, "Touch", 120))
				Verify.expect((table.concat(log, "; "))):toBe("drop sponsor Open armed")
				stop()
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("focusSection focusOnAppear / returnFocus (restored from 0.11)", function()
		type SectionOptions = EnvironmentTypes.FocusSectionOptions
		local function scene()
			local w = world()
			local screen = w.engine.new("ScreenGui")
			local function button(name: string, parent: Frame)
				local node = w.engine.new("TextButton")
				node.Name = name
				node.Selectable = true
				node.Parent = parent
				return node
			end
			w.engine.environment.fakeOn(w.gui, "Select", function(_, parent: ScreenGui)
				for _, node in parent:GetDescendants() do
					if node:IsA("GuiObject") and node.Selectable then
						w.gui.SelectedObject = node
						return
					end
				end
			end)
			local list = w.engine.new("Frame")
			list.Parent = screen
			local rows = { button("Row1", list), button("Row2", list), button("Row3", list) }
			local detail = w.engine.new("Frame")
			detail.Name = "Detail"
			button("Back", detail)
			button("Save", detail)
			local function open(options: SectionOptions?): () -> ()
				return owned(w.runtime, function()
					detail.Parent = screen
					w.UI.focusSection(detail, options)
				end)
			end
			return w, rows, detail, open, screen
		end

		verifyHarness:case("focusOnAppear = true lands the selection on the branch's first stop", {
			id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::focusOnAppear = true lands the selection on the branch's first stop",
			run = function()
				local w, rows, detail, open = scene()
				w.gui.SelectedObject = rows[2]
				open({ focusOnAppear = true })
				Verify.expect(w.gui.SelectedObject):toBe(detail:FindFirstChild("Back"))
				w.stop()
			end,
		})

		verifyHarness:case("focusOnAppear names a descendant", {
			id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::focusOnAppear names a descendant",
			run = function()
				local w, rows, detail, open = scene()
				w.gui.SelectedObject = rows[1]
				open({ focusOnAppear = "Save" })
				Verify.expect(w.gui.SelectedObject):toBe(detail:FindFirstChild("Save"))
				w.stop()
			end,
		})

		verifyHarness:case("a branch that mounts before it is parented claims when it arrives", {
			id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::a branch that mounts before it is parented claims when it arrives",
			run = function()
				local w, rows, detail = scene()
				w.gui.SelectedObject = rows[1]
				local stop = owned(w.runtime, function()
					w.UI.focusSection(detail, { focusOnAppear = true })
				end)
				Verify.expect(w.gui.SelectedObject):toBe(rows[1])
				detail.Parent = assert(rows[1].Parent).Parent
				Verify.expect(w.gui.SelectedObject):toBe(detail:FindFirstChild("Back"))
				stop()
				w.stop()
			end,
		})

		verifyHarness:case("does not take the selection from a pointer or touch player", {
			id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::does not take the selection from a pointer or touch player",
			run = function()
				local w, _, _, open = scene()
				open({ focusOnAppear = true, returnFocus = true })()
				Verify.expect(w.gui.SelectedObject):toBeNil()
				w.stop()
			end,
		})

		verifyHarness:case("returnFocus puts the selection back on what held it before the claim", {
			id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::returnFocus puts the selection back on what held it before the claim",
			run = function()
				local w, rows, detail, open = scene()
				w.gui.SelectedObject = rows[3]
				local close = open({ focusOnAppear = "Save", returnFocus = true })
				Verify.expect(w.gui.SelectedObject):toBe(detail:FindFirstChild("Save"))
				detail.Parent = nil
				close()
				Verify.expect(w.gui.SelectedObject):toBe(rows[3])
				w.stop()
			end,
		})

		verifyHarness:case(
			"returns the selection when the engine reselects as the branch leaves, before its owner ends",
			{
				id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::returns the selection when the engine reselects as the branch leaves, before its owner ends",
				run = function()
					local w, rows, detail, open = scene()
					w.gui.SelectedObject = rows[3]
					local close = open({ focusOnAppear = "Save", returnFocus = true })
					detail.Parent = nil
					w.gui.SelectedObject = rows[1]
					Verify.expect(w.gui.SelectedObject):toBe(rows[3])
					close()
					Verify.expect(w.gui.SelectedObject):toBe(rows[3])
					w.stop()
				end,
			}
		)

		verifyHarness:case("leaves a selection the player moved outside the branch alone", {
			id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::leaves a selection the player moved outside the branch alone",
			run = function()
				local w, rows, _, open = scene()
				w.gui.SelectedObject = rows[3]
				local close = open({ focusOnAppear = true, returnFocus = true })
				w.gui.SelectedObject = rows[1]
				close()
				Verify.expect(w.gui.SelectedObject):toBe(rows[1])
				w.stop()
			end,
		})

		verifyHarness:case("skips an opener beneath a hidden panel when returning focus", {
			id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::skips an opener beneath a hidden panel when returning focus",
			run = function()
				local w, rows, detail, open, screen = scene()
				local panel = w.engine.new("Frame")
				panel.Parent = screen
				rows[3].Parent = panel
				w.gui.SelectedObject = rows[3]
				local close = open({ focusOnAppear = true, returnFocus = true })
				panel.Visible = false
				w.gui.SelectedObject = nil
				detail.Parent = nil
				close()
				Verify.expect(w.gui.SelectedObject):toBe(rows[1])
				w.stop()
			end,
		})

		verifyHarness:case("returns to an available stop when the opener is no longer selectable", {
			id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::returns to an available stop when the opener is no longer selectable",
			run = function()
				local w, rows, detail, open = scene()
				w.gui.SelectedObject = rows[3]
				local close = open({ focusOnAppear = true, returnFocus = true })
				Verify.expect(w.gui.SelectedObject):toBe(detail:FindFirstChild("Back"))
				rows[3].Selectable = false
				w.gui.SelectedObject = nil
				detail.Parent = nil
				close()
				Verify.expect(w.gui.SelectedObject):toBe(rows[1])
				w.stop()
			end,
		})

		verifyHarness:case("a remembered target that is gone falls through to the screen rather than blanking", {
			id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::a remembered target that is gone falls through to the screen rather than blanking",
			run = function()
				local w, rows, detail, open = scene()
				w.gui.SelectedObject = rows[3]
				local close = open({ focusOnAppear = true, returnFocus = true })
				rows[3].Parent = nil
				w.gui.SelectedObject = nil
				detail.Parent = nil
				close()
				Verify.expect(w.gui.SelectedObject):toBe(rows[1])
				w.stop()
			end,
		})

		verifyHarness:case("refuses a misspelled option", {
			id = "native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::refuses a misspelled option",
			run = function()
				local w, _, detail = scene()
				local ok, err = pcall(function()
					owned(w.runtime, function()
						w.UI.focusSection(detail, { focusOnApear = true } :: never)
					end)
				end)
				Verify.expect(ok):toBe(false)
				Verify.expect(string.find(tostring(err), "focusOnApear", 1, true) ~= nil):toBe(true)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("focus ring: the engine draws the theme's focus look", function()
		verifyHarness:case("owns the input subscription and keeps keyboard and pointer visibility", {
			id = "native_environment::focus ring: the engine draws the theme's focus look::owns the input subscription and keeps keyboard and pointer visibility",
			run = function()
				local w = world(nil, { environment = { preferredInput = "Touch" } })
				w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
					return w.Enum.UserInputType.Keyboard
				end)
				local inputChanged = w.input.LastInputTypeChanged
				local before = engineLib.connections(inputChanged)
				local playerGui = w.engine.new("PlayerGui")
				local stop = owned(w.runtime, function()
					w.UI.focusRing(playerGui)
				end)
				local stroke = assert(playerGui.SelectionImageObject:FindFirstChildWhichIsA("UIStroke"))
				Verify.expect(engineLib.connections(inputChanged)):toBe(before + 2)
				Verify.expect(stroke.Transparency):toBe(0)
				Nodes.fire(inputChanged, w.Enum.UserInputType.MouseMovement)
				Verify.expect(stroke.Transparency):toBe(1)
				Nodes.fire(inputChanged, w.Enum.UserInputType.Gamepad1)
				Verify.expect(stroke.Transparency):toBe(0)
				Nodes.fire(inputChanged, w.Enum.UserInputType.Touch)
				Verify.expect(stroke.Transparency):toBe(1)
				Nodes.fire(inputChanged, w.Enum.UserInputType.Keyboard)
				Verify.expect(stroke.Transparency):toBe(0)
				stop()
				Verify.expect(engineLib.connections(inputChanged)):toBe(before)
				Nodes.fire(inputChanged, w.Enum.UserInputType.MouseMovement)
				w.stop()
			end,
		})
		verifyHarness:case("hides the ring after pointer input while a gamepad stays preferred", {
			id = "native_environment::focus ring: the engine draws the theme's focus look::hides the ring after pointer input while a gamepad stays preferred",
			run = function()
				local w = world(nil, { environment = { preferredInput = "Gamepad" } })
				w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
					return w.Enum.UserInputType.Gamepad1
				end)
				local inputChanged = w.input.LastInputTypeChanged
				local playerGui = w.engine.new("PlayerGui")
				local stop = owned(w.runtime, function()
					w.UI.focusRing(playerGui)
				end)
				local stroke = assert(playerGui.SelectionImageObject:FindFirstChildWhichIsA("UIStroke"))
				Verify.expect(stroke.Transparency):toBe(0)
				Nodes.fire(inputChanged, w.Enum.UserInputType.MouseWheel)
				Verify.expect(stroke.Transparency):toBe(1)
				Nodes.fire(inputChanged, w.Enum.UserInputType.Gamepad1)
				Verify.expect(stroke.Transparency):toBe(0)
				Nodes.fire(inputChanged, w.Enum.UserInputType.Touch)
				Verify.expect(stroke.Transparency):toBe(1)
				stop()
				w.stop()
			end,
		})
		verifyHarness:case(
			"shows the ring before any press when a gamepad is preferred and the last input was a pointer",
			{
				id = "native_environment::focus ring: the engine draws the theme's focus look::shows the ring before any press when a gamepad is preferred and the last input was a pointer",
				run = function()
					for _, pointer in { "mouse", "touch" } do
						for _, preferred in { "Gamepad", "Touch", "KeyboardAndMouse" } do
							local w = world()
							local kinds = w.Enum.PreferredInput
							w.engine.environment.poke(
								w.input,
								"PreferredInput",
								if preferred == "Gamepad"
									then kinds.Gamepad
									elseif preferred == "Touch" then kinds.Touch
									else kinds.KeyboardAndMouse
							)
							w.engine.environment.poke(w.input, "MouseEnabled", true)
							w.engine.environment.poke(w.input, "GamepadEnabled", true)
							w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
								return if pointer == "mouse"
									then w.Enum.UserInputType.MouseMovement
									else w.Enum.UserInputType.Touch
							end)
							local playerGui = w.engine.new("PlayerGui")
							local stop = owned(w.runtime, function()
								w.UI.focusRing(playerGui)
							end)
							local stroke = assert(playerGui.SelectionImageObject:FindFirstChildWhichIsA("UIStroke"))
							Verify.expect(stroke.Transparency):toBe(if preferred == "Gamepad" then 0 else 1)
							w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
							Verify.expect(stroke.Transparency):toBe(1)
							stop()
							w.stop()
						end
					end
				end,
			}
		)
		local function ring(package: ThemePackage?, environment: Nodes.Fields?)
			local w = world(nil, { theme = package, environment = environment })
			local playerGui = w.engine.new("PlayerGui")
			local stop = owned(w.runtime, function()
				w.UI.focusRing(playerGui)
			end)
			local template = playerGui.SelectionImageObject
			return w, template, function()
				stop()
				w.stop()
			end
		end
		type ThemeAsset = typeof(assert(Facet.themes.neutralPackage().assets).panel)
		local function define(focus: Facet.SkinLayerPatch, assets: { [string]: ThemeAsset }?)
			local definition: Facet.ThemeDefinition = {
				base = Facet.themes.neutralPackage(),
				identity = { id = "focus-test" },
				chrome = { focus = focus },
				assets = assets,
			}
			local package, report = Facet.themes.define(definition)
			assert(package, report and report.errors[1] and report.errors[1].message)
			return package
		end

		verifyHarness:case("hands the engine one selection object with a thicker ring at ten feet", {
			id = "native_environment::focus ring: the engine draws the theme's focus look::hands the engine one selection object with a thicker ring at ten feet",
			run = function()
				local distance = Compose.cell("near")
				local w, template, stop = ring(nil, { viewingDistance = distance, preferredInput = "Gamepad" })
				Verify.expect(template.Name):toBe("FacetFocusRing")
				local stroke = assert(template:FindFirstChildWhichIsA("UIStroke"))
				Verify.expect(stroke.Enabled):toBe(true)
				Verify.expect(stroke.Thickness):toBe(2)
				Verify.expect(stroke.Transparency):toBe(0)
				Verify.expect(Nodes.as(template:FindFirstChild("Glow"), "UIShadow").Enabled):toBe(false)
				Verify.expect(Nodes.as(template, "ImageLabel").ImageTransparency):toBe(1)
				Verify.expect(#template:GetChildren()):toBe(4)
				local halo = Nodes.as(template:FindFirstChild("Halo"), "UIStroke")
				Verify.expect(halo.Enabled):toBe(true)
				Verify.expect(halo.Thickness):toBe(1)
				for _, child in template:GetDescendants() do
					Verify.expect((child:IsA("GuiObject"))):toBe(false)
				end
				Verify.expect(template.Size):toBe(w.engine.types.UDim2.new(1, 4, 1, 4))
				distance:set("ten-foot")
				Verify.expect(stroke.Thickness):toBe(4)
				Verify.expect(halo.Thickness):toBe(2)
				Verify.expect(template.Size):toBe(w.engine.types.UDim2.new(1, 14, 1, 14))
				Verify.expect(template.Position):toBe(w.engine.types.UDim2.fromOffset(-7, -7))
				stop()
				Verify.expect(w ~= nil):toBe(true)
			end,
		})

		verifyHarness:case("edges the ring with a contrasting halo so it reads over any scene", function(t)
			local w = world(nil, { environment = { preferredInput = "Gamepad" } })
			local playerGui = w.engine.new("PlayerGui")
			local paint: Frame? = nil
			local stop = owned(w.runtime, function()
				paint = w.UI.focusRing(playerGui)
			end)
			t:defer(function()
				stop()
				w.stop()
			end)
			local template = playerGui.SelectionImageObject
			local halo = Nodes.as(template:FindFirstChild("Halo"), "UIStroke")
			local C = w.engine.types.Color3
			t:expect(halo:IsA("UIStroke")):toBe(true)
			t:expect(halo.BorderStrokePosition):toBe(w.engine.types.Enum.BorderStrokePosition.Outer)
			t:expect(halo.ZIndex < assert(template:FindFirstChildWhichIsA("UIStroke")).ZIndex):toBe(true)
			local probe = assert(paint)
			probe.BackgroundColor3 = C.new(0.55, 0.85, 0.35)
			t:expect(halo.Color):toBe(C.new(0, 0, 0))
			probe.BackgroundColor3 = C.new(0.1, 0.1, 0.3)
			t:expect(halo.Color):toBe(C.new(1, 1, 1))
			local _, chosen, stopChosen =
				ring(define({ halo = { r = 1, g = 0.5, b = 0 } }), { preferredInput = "Gamepad" })
			t:defer(stopChosen)
			t:expect(Nodes.as(chosen:FindFirstChild("Halo"), "UIStroke").Color):toBe(C.new(1, 0.5, 0))
			local _, bare, stopBare = ring(define({ halo = false }), { preferredInput = "Gamepad" })
			t:defer(stopBare)
			t:expect(Nodes.as(bare:FindFirstChild("Halo"), "UIStroke").Enabled):toBe(false)
			local _, brackets, stopBrackets =
				ring(define({ kind = "brackets" :: "brackets" }), { preferredInput = "Gamepad" })
			t:defer(stopBrackets)
			t:expect(Nodes.as(brackets:FindFirstChild("Halo"), "UIStroke").Enabled):toBe(false)
		end)

		verifyHarness:case("keeps focus glow inside the border of a control at a clipped viewport edge", {
			id = "native_environment::focus ring: the engine draws the theme's focus look::keeps focus glow inside the border of a control at a clipped viewport edge",
			run = function()
				local glowing = define({ kind = "glow" :: "glow", blurRadius = { offset = 26 }, transparency = 0.25 })
				local w, template, stop = ring(glowing, { preferredInput = "Gamepad" })
				local viewport = w.engine.new("ScrollingFrame")
				viewport.ClipsDescendants = true
				viewport.Parent = w.engine.new("ScreenGui")
				local target = w.engine.new("TextButton")
				target.Parent = viewport
				w.gui.SelectedObject = target
				Verify.expect(Nodes.as(template:FindFirstChild("Glow"), "UIShadow").Enabled):toBe(false)
				local shadow = Nodes.as(target:FindFirstChild("FacetFocusGlow"), "UIStroke")
				Verify.expect(shadow ~= nil):toBe(true)
				Verify.expect(shadow.Enabled):toBe(true)
				Verify.expect(shadow:IsA("UIStroke")):toBe(true)
				Verify.expect(shadow.ApplyStrokeMode):toBe(w.engine.types.Enum.ApplyStrokeMode.Border)
				Verify.expect(shadow.BorderStrokePosition):toBe(w.engine.types.Enum.BorderStrokePosition.Inner)
				Verify.expect(shadow.Thickness):toBe(2)
				w.gui.SelectedObject = nil
				Verify.expect(target:FindFirstChild("FacetFocusGlow")):toBeNil()
				stop()
			end,
		})

		verifyHarness:case("native selection artwork replaces the theme glow", function(t)
			local glowing = define({ kind = "glow" :: "glow", blurRadius = { offset = 26 }, transparency = 0.25 })
			local w, _, stop = ring(glowing, { preferredInput = "Gamepad" })
			t:defer(stop)
			local target = w.engine.new("TextButton")
			target.Parent = w.engine.new("ScreenGui")
			w.gui.SelectedObject = target
			t:expect(target:FindFirstChild("FacetFocusGlow") ~= nil):toBe(true)
			local custom = w.engine.new("Frame")
			target.SelectionImageObject = custom
			t:expect(target:FindFirstChild("FacetFocusGlow")):toBeNil()
			t:expect(target.SelectionImageObject):toBe(custom)
			Nodes.double(target).SelectionImageObject = nil
			t:expect(target:FindFirstChild("FacetFocusGlow") ~= nil):toBe(true)
		end)

		verifyHarness:case("takes the shape of the selected control: its own corner, a pill, or the theme's square", {
			id = "native_environment::focus ring: the engine draws the theme's focus look::takes the shape of the selected control: its own corner, a pill, or the theme's square",
			run = function()
				local w, template, stop = ring(nil, { preferredInput = "Gamepad" })
				local E, D = w.Enum, w.engine.types.UDim
				local screen = w.engine.new("ScreenGui")
				local round = w.engine.new("TextButton")
				local own = w.engine.new("UICorner")
				own.CornerRadius = D.new(0, 5)
				own.Parent = round
				local chip = w.engine.new("TextButton")
				chip:AddTag("facet-chip")
				local plain = w.engine.new("TextButton")
				local nodes: { GuiObject } = { round, chip, plain }
				for _, node in nodes do
					node.Parent = screen
				end
				local corner = assert(template:FindFirstChildWhichIsA("UICorner"))
				w.gui.SelectedObject = round
				Verify.expect(corner.CornerRadius):toBe(D.new(0, 7))
				own.CornerRadius = D.new(0, 9)
				Verify.expect(corner.CornerRadius):toBe(D.new(0, 11))
				w.gui.SelectedObject = chip
				own.CornerRadius = D.new(0, 3)
				Verify.expect(corner.CornerRadius):toBe(D.new(0, 1001))
				Verify.expect(template.Size.Y.Scale):toBe(1)
				chip:SetAttribute("FacetFocusHeight", 1.5)
				Verify.expect(template.Size.Y.Scale):toBe(1.5)
				Verify.expect(corner.CornerRadius):toBe(D.new(0, 1001))
				w.gui.SelectedObject = plain
				Verify.expect(template.Size.Y.Scale):toBe(1)
				Verify.expect(corner.CornerRadius.Scale):toBe(0)
				stop()
				local square = define({ kind = "ring" :: "ring", corner = "square", thickness = 3 })
				w, template, stop = ring(square, { preferredInput = "Gamepad" })
				w.gui.SelectedObject = chip
				Verify.expect(assert(template:FindFirstChildWhichIsA("UICorner")).CornerRadius):toBe(D.new(0, 0))
				Verify.expect(assert(template:FindFirstChildWhichIsA("UIStroke")).Thickness):toBe(3)
				stop()
				Verify.expect(E ~= nil):toBe(true)
			end,
		})

		verifyHarness:case(
			"draws Pixel Quest's square corner brackets, Fantasy Ornate's gold frame and a lifted ring at ten feet",
			{
				id = "native_environment::focus ring: the engine draws the theme's focus look::draws Pixel Quest's square corner brackets, Fantasy Ornate's gold frame and a lifted ring at ten feet",
				run = function()
					local pixel = require("../examples/themes/pixel_quest").build(Facet.themes)
					local distance = Compose.cell("near")
					local w, template, stop = ring(pixel, { viewingDistance = distance, preferredInput = "Gamepad" })
					local U = w.engine.types.UDim2
					local screen = w.engine.new("ScreenGui")
					local button = w.engine.new("TextButton")
					button.Parent = screen
					w.engine.environment.poke(button, "AbsoluteSize", w.engine.types.Vector2.new(100, 44))
					w.gui.SelectedObject = button
					local stroke = assert(template:FindFirstChildWhichIsA("UIStroke"))
					local mask = Nodes.as(stroke:FindFirstChild("Brackets"), "UIGradient")
					Verify.expect(stroke.Enabled):toBe(true)
					Verify.expect(stroke.Thickness):toBe(4)
					Verify.expect(mask.Enabled):toBe(true)
					local keys = mask.Transparency.Keypoints
					Verify.expect(keys[1].Value == 0 and keys[3].Value == 1 and keys[#keys].Value == 0):toBe(true)
					Verify.expect(math.abs(keys[2].Time - 12 / 112) < 0.001):toBe(true)
					w.engine.environment.poke(button, "AbsoluteSize", w.engine.types.Vector2.new(200, 44))
					Verify.expect(math.abs(mask.Transparency.Keypoints[2].Time - 12 / 212) < 0.001):toBe(true)
					w.engine.environment.poke(button, "AbsoluteSize", w.engine.types.Vector2.new(100, 44))
					Verify.expect(assert(template:FindFirstChildWhichIsA("UICorner")).CornerRadius)
						:toBe(w.engine.types.UDim.new(0, 0))
					Verify.expect(template.Size):toBe(U.new(1, 12, 1, 12))
					distance:set("ten-foot")
					Verify.expect(stroke.Thickness):toBe(6)
					Verify.expect(template.Size):toBe(U.new(1, 24, 1, 24))
					Verify.expect(template.Position):toBe(U.fromOffset(-12, -12))
					stop()
					local ornate = assert((require("../examples/themes/fantasy_ornate").build(Facet.themes)))
					local _, framed, stopFramed = ring(ornate, { preferredInput = "Gamepad" })
					Verify.expect(Nodes.as(framed, "ImageLabel").ImageTransparency):toBe(0)
					Verify.expect(Nodes.as(framed, "ImageLabel").Image)
						:toBe(assert(ornate.assets).ornate_panel_frame.content)
					Verify.expect(Nodes.as(framed, "ImageLabel").SliceScale < 1):toBe(true)
					Verify.expect(assert(framed:FindFirstChildWhichIsA("UICorner")).CornerRadius)
						:toBe(w.engine.types.UDim.new(0, 0))
					stopFramed()
				end,
			}
		)

		verifyHarness:case(
			"pulses a theme that asks for it with an engine tween, only while shown and never under reduced motion",
			{
				id = "native_environment::focus ring: the engine draws the theme's focus look::pulses a theme that asks for it with an engine tween, only while shown and never under reduced motion",
				run = function()
					local package = define({ kind = "ring" :: "ring", pulse = true })
					local motionOff = Compose.cell(false)
					type Goal = { Value: number }
					type Record = {
						instance: NumberValue,
						info: TweenInfo,
						goal: Goal,
						played: number,
						cancelled: number,
						Play: () -> (),
						Cancel: () -> (),
					}
					local created: { Record } = {}
					local tweens = {
						Create = function(_: unknown, instance: NumberValue, info: TweenInfo, goal: Goal): Record
							local record: Record = {
								instance = instance,
								info = info,
								goal = goal,
								played = 0,
								cancelled = 0,
								Play = function() end,
								Cancel = function() end,
							}
							function record.Play()
								record.played += 1
							end
							function record.Cancel()
								record.cancelled += 1
							end
							table.insert(created, record)
							return record
						end,
					}
					local w = world({ TweenService = tweens }, {
						theme = package,
						motionLevel = (Compose.formula(function(use: Use): "normal" | "limited" | "none"
							return if use(motionOff) then "none" else "normal"
						end) :: unknown) :: MotionLevel,
						environment = { preferredInput = "Gamepad" },
					})
					local playerGui = w.engine.new("PlayerGui")
					local stop = owned(w.runtime, function()
						w.UI.focusRing(playerGui)
					end)
					local stroke = assert(playerGui.SelectionImageObject:FindFirstChildWhichIsA("UIStroke"))
					Verify.expect(stroke.Transparency):toBe(0)
					Verify.expect(#created):toBe(1)
					local tween = created[1]
					Verify.expect(tween.instance.ClassName):toBe("NumberValue")
					Verify.expect(tween.played):toBe(1)
					Verify.expect(tween.goal.Value):toBe(1)
					Verify.expect(tween.info.RepeatCount):toBe(-1)
					Verify.expect(tween.info.Reverses):toBe(true)
					tween.instance.Value = 0.5
					Verify.expect(math.abs(stroke.Transparency - 0.175) < 1e-6):toBe(true)
					motionOff:set(true)
					Verify.expect(tween.cancelled):toBe(1)
					Verify.expect(stroke.Transparency):toBe(0)
					Verify.expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
					stop()
					w.stop()
				end,
			}
		)

		verifyHarness:case(
			"keeps the next control in reach: a keyboard or pad selection scrolls one row of room into view",
			{
				id = "native_environment::focus ring: the engine draws the theme's focus look::keeps the next control in reach: a keyboard or pad selection scrolls one row of room into view",
				run = function()
					local w, _, stop = ring(nil, { preferredInput = "Gamepad" })
					w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
						return w.Enum.UserInputType.Gamepad1
					end)
					local V = w.engine.types.Vector2
					local screen = w.engine.new("ScreenGui")
					local list = w.engine.new("ScrollingFrame")
					list.Parent = screen
					w.engine.environment.poke(FixtureRoblox.assertInstance(list), "AbsolutePosition", V.new(0, 0))
					w.engine.environment.poke(FixtureRoblox.assertInstance(list), "AbsoluteWindowSize", V.new(300, 200))
					w.engine.environment.poke(list, "AbsoluteCanvasSize", V.new(300, 1000))
					local row = w.engine.new("TextButton")
					row.Parent = list
					w.engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsolutePosition", V.new(0, 150))
					w.engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V.new(300, 44))
					w.gui.SelectedObject = row
					Verify.expect(list.CanvasPosition.Y):toBe(38)
					stop()
				end,
			}
		)

		verifyHarness:case(
			"keeps the next segment in reach: a pad selection in a horizontal strip scrolls one segment of room into view",
			{
				id = "native_environment::focus ring: the engine draws the theme's focus look::keeps the next segment in reach: a pad selection in a horizontal strip scrolls one segment of room into view",
				run = function()
					local w, _, stop = ring(nil, { preferredInput = "Gamepad" })
					w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
						return w.Enum.UserInputType.Gamepad1
					end)
					local V = w.engine.types.Vector2
					local screen = w.engine.new("ScreenGui")
					local strip = w.engine.new("ScrollingFrame")
					strip.Parent = screen
					strip.ScrollingDirection = w.Enum.ScrollingDirection.X
					w.engine.environment.poke(strip, "AbsolutePosition", V.new(0, 0))
					w.engine.environment.poke(strip, "AbsoluteWindowSize", V.new(400, 50))
					w.engine.environment.poke(strip, "AbsoluteCanvasSize", V.new(700, 50))
					local segment = w.engine.new("TextButton")
					segment.Parent = strip
					w.engine.environment.poke(segment, "AbsolutePosition", V.new(320, 3))
					w.engine.environment.poke(segment, "AbsoluteSize", V.new(80, 44))
					w.gui.SelectedObject = segment
					Verify.expect(strip.CanvasPosition.X):toBe(80)
					Verify.expect(strip.CanvasPosition.Y):toBe(0)
					stop()
				end,
			}
		)

		verifyHarness:case(
			"makes room for a selection from before the first press on a gamepad device, until a pointer is used",
			{
				id = "native_environment::focus ring: the engine draws the theme's focus look::makes room for a selection from before the first press on a gamepad device, until a pointer is used",
				run = function()
					for _, sample in
						{
							{ preferred = "Gamepad", moved = false, room = 38 },
							{ preferred = "KeyboardAndMouse", moved = false, room = 0 },
							{ preferred = "Gamepad", moved = true, room = 0 },
						}
					do
						local w, _, stop = ring(nil, { preferredInput = "Gamepad" })
						local kinds = w.Enum.PreferredInput
						w.engine.environment.poke(
							w.input,
							"PreferredInput",
							if sample.preferred == "Gamepad" then kinds.Gamepad else kinds.KeyboardAndMouse
						)
						w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
							return w.Enum.UserInputType.MouseMovement
						end)
						local V = w.engine.types.Vector2
						local screen = w.engine.new("ScreenGui")
						local list = w.engine.new("ScrollingFrame")
						list.Parent = screen
						w.engine.environment.poke(list, "AbsolutePosition", V.zero)
						w.engine.environment.poke(list, "AbsoluteWindowSize", V.new(300, 200))
						w.engine.environment.poke(list, "AbsoluteCanvasSize", V.new(300, 1000))
						local row = w.engine.new("TextButton")
						row.Parent = list
						w.engine.environment.poke(row, "AbsolutePosition", V.new(0, 150))
						w.engine.environment.poke(row, "AbsoluteSize", V.new(300, 44))
						if sample.moved then
							Nodes.fire(w.input.LastInputTypeChanged, w.Enum.UserInputType.MouseMovement)
						end
						w.gui.SelectedObject = row
						Verify.expect(list.CanvasPosition.Y):toBe(sample.room)
						stop()
					end
				end,
			}
		)

		verifyHarness:case("never scrolls a tall selection out of view to make room around it", {
			id = "native_environment::focus ring: the engine draws the theme's focus look::never scrolls a tall selection out of view to make room around it",
			run = function()
				local w, _, stop = ring(nil, { preferredInput = "Gamepad" })
				w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
					return w.Enum.UserInputType.Gamepad1
				end)
				local V = w.engine.types.Vector2
				local screen = w.engine.new("ScreenGui")
				local list = w.engine.new("ScrollingFrame")
				list.Parent = screen
				w.engine.environment.poke(FixtureRoblox.assertInstance(list), "AbsolutePosition", V.new(0, 0))
				w.engine.environment.poke(FixtureRoblox.assertInstance(list), "AbsoluteWindowSize", V.new(300, 200))
				w.engine.environment.poke(list, "AbsoluteCanvasSize", V.new(300, 2000))
				list.CanvasPosition = V.new(0, 300)
				local card = w.engine.new("TextButton")
				card.Parent = list
				w.engine.environment.poke(FixtureRoblox.assertInstance(card), "AbsolutePosition", V.new(0, 100))
				w.engine.environment.poke(FixtureRoblox.assertInstance(card), "AbsoluteSize", V.new(300, 160))
				w.gui.SelectedObject = card
				local top = 100 - (list.CanvasPosition.Y - 300)
				Verify.expect(top >= 0 and top + 160 <= 200):toBe(true)
				stop()
			end,
		})

		verifyHarness:case("keeps native selection scrolling ahead of a reactive batch", {
			id = "native_environment::focus ring: the engine draws the theme's focus look::keeps native selection scrolling ahead of a reactive batch",
			run = function()
				local w, _, stop = ring(nil, { preferredInput = "Gamepad" })
				w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
					return w.Enum.UserInputType.Gamepad1
				end)
				local V = w.engine.types.Vector2
				local screen = w.engine.new("ScreenGui")
				local list = w.engine.new("ScrollingFrame")
				list.Parent = screen
				w.engine.environment.poke(FixtureRoblox.assertInstance(list), "AbsolutePosition", V.zero)
				w.engine.environment.poke(FixtureRoblox.assertInstance(list), "AbsoluteWindowSize", V.new(300, 200))
				w.engine.environment.poke(list, "AbsoluteCanvasSize", V.new(300, 2000))
				local row = w.engine.new("TextButton")
				row.Parent = list
				w.engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsolutePosition", V.new(0, 800))
				w.engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V.new(300, 44))
				Compose.reactor.batch(w.runtime.reactor, function()
					w.gui.SelectedObject = row
					list.CanvasPosition = V.new(0, 644)
				end)
				Verify.expect(list.CanvasPosition.Y):toBe(644)
				stop()
			end,
		})

		verifyHarness:case("shares the one engine selection object among apps and gives back what was there before", {
			id = "native_environment::focus ring: the engine draws the theme's focus look::shares the one engine selection object among apps and gives back what was there before",
			run = function()
				local w = world(nil, { environment = { preferredInput = "Gamepad" } })
				local playerGui = w.engine.new("PlayerGui")
				local own = w.engine.new("Frame")
				playerGui.SelectionImageObject = own
				local stopA = owned(w.runtime, function()
					w.UI.focusRing(playerGui)
				end)
				local first = playerGui.SelectionImageObject
				local stopB = owned(w.runtime, function()
					w.UI.focusRing(playerGui)
				end)
				local second = playerGui.SelectionImageObject
				Verify.expect(first ~= own and second ~= own):toBe(true)
				stopB()
				Verify.expect(playerGui.SelectionImageObject):toBe(first)
				stopA()
				Verify.expect(playerGui.SelectionImageObject):toBe(own)
				w.stop()
			end,
		})

		verifyHarness:case("an app with focusRing = false leaves a game's own selection object alone", {
			id = "native_environment::focus ring: the engine draws the theme's focus look::an app with focusRing = false leaves a game's own selection object alone",
			run = function()
				for _, wanted in { true, false } do
					local engine = require("./lib/native_engine").new()
					local gui, input = engine.new("GuiService"), engine.new("UserInputService")
					engine.environment.fakeOn(input, "GetFocusedTextBox", function()
						return nil
					end)
					local playerGui = engine.new("PlayerGui")
					local own = engine.new("Frame")
					playerGui.SelectionImageObject = own
					local app = Facet.app({
						runtime = Facet.Roblox.createRuntime(engine),
						types = engine.types,
						parent = playerGui,
						guiService = gui,
						services = { GuiService = gui, UserInputService = input },
						focusRing = if wanted then nil else false,
					})
					local stop = app.mount(function()
						return app.UI.Button "Play" { label = "Play" }
					end)
					Verify.expect(`{wanted} {playerGui.SelectionImageObject == own}`):toBe(`{wanted} {not wanted}`)
					stop()
					Verify.expect(playerGui.SelectionImageObject):toBe(own)
				end
			end,
		})
	end)

	verifyHarness:suite("theme specimen", function()
		verifyHarness:case("an app mounts a specimen of its theme and removes it", {
			id = "native_environment::theme specimen::an app mounts a specimen of its theme and removes it",
			run = function()
				local engine = require("./lib/native_engine").new()
				local gui, input = engine.new("GuiService"), engine.new("UserInputService")
				engine.environment.fakeOn(input, "GetFocusedTextBox", function()
					return nil
				end)
				local playerGui = engine.new("PlayerGui")
				local app = Facet.app({
					runtime = Facet.Roblox.createRuntime(engine),
					types = engine.types,
					parent = playerGui,
					guiService = gui,
					services = { GuiService = gui, UserInputService = input },
				})
				local stop, screen = app.specimen()
				local sheet = Nodes.as(screen:FindFirstChild("Specimen", true), "Frame")
				Verify.expect(sheet ~= nil):toBe(true)
				local plates: { string } = {}
				for _, plate in Nodes.as(sheet:FindFirstChild("Plates"), "Frame"):GetChildren() do
					if plate:IsA("Frame") and plate:HasTag("facet-panel") then
						table.insert(plates, plate.Name)
					end
				end
				table.sort(plates)
				Verify.expect(plates):toEqual({ "Actions", "Records", "Type" })
				local roles: { [string]: boolean } = {}
				for _, node in sheet:GetDescendants() do
					for _, role in { "title", "heading", "numeral", "strong", "label", "caption" } do
						if node:HasTag("facet-type-" .. role) then
							roles[role] = true
						end
					end
				end
				Verify.expect(roles):toEqual({
					title = true,
					heading = true,
					numeral = true,
					strong = true,
					label = true,
					caption = true,
				})
				stop()
				Verify.expect(screen.Parent):toBe(nil)
				app.dispose()
			end,
		})
	end)

	verifyHarness:suite("failed drop feedback", function()
		verifyHarness:case(
			"returns a rejected preview through shared travel, skips motion when reduced, and cleans up on unmount",
			{
				id = "native_environment::failed drop feedback::returns a rejected preview through shared travel, skips motion when reduced, and cleans up on unmount",
				run = function()
					local w = world()
					local screen = w.engine.new("ScreenGui")
					local stop, source = Nodes.mount(w.runtime, function()
						local node = w.UI.Button { label = "Asset" }
						w.UI.draggable(node, { payload = "asset" })
						return node
					end, screen, "TextButton")
					w.engine.environment.poke(
						FixtureRoblox.assertInstance(source),
						"AbsolutePosition",
						Roblox.Vector2.new(20, 30)
					)
					w.engine.environment.poke(
						FixtureRoblox.assertInstance(source),
						"AbsoluteSize",
						Roblox.Vector2.new(80, 40)
					)
					local function fail()
						local press = pointerInput.object(w.engine, {
							UserInputType = w.Enum.UserInputType.MouseButton1,
							Position = Roblox.Vector3.new(28, 60, 0),
						})
						nativeDrag.press(source, press)
						nativeDrag.move(w.input, {
							UserInputType = w.Enum.UserInputType.MouseMovement,
							Position = Roblox.Vector3.new(300, 400, 0),
						})
						press.Position, press.UserInputState =
							Roblox.Vector3.new(300, 400, 0), w.Enum.UserInputState.End
						nativeDrag.finish(w.input, press)
					end
					fail()
					local returningGhost = assert(screen:FindFirstChild("DragGhost")) :: GuiObject
					local previous = returningGhost.Position
					Verify.expect(returningGhost.Parent):toBe(screen)
					for _ = 1, 60 do
						w.engine.heartbeat:Fire(1 / 120)
						if returningGhost.Parent then
							Verify.expect(returningGhost.Position.X.Offset <= previous.X.Offset):toBe(true)
							Verify.expect(returningGhost.Position.Y.Offset <= previous.Y.Offset):toBe(true)
							previous = returningGhost.Position
						end
					end
					Verify.expect(previous):toBe(Roblox.UDim2.fromOffset(28, 60))
					Verify.expect(screen:FindFirstChild("DragGhost")):toBe(nil)
					local dropped = 0
					local stopTarget, destination = Nodes.mount(w.runtime, function()
						local node = Facet.host(w.runtime).Frame {}
						w.UI.dropTarget(node, {
							onDrop = function()
								dropped += 1
							end,
						})
						return node
					end, screen, "Frame")
					w.engine.environment.poke(destination, "AbsolutePosition", Roblox.Vector2.new(280, 380))
					w.engine.environment.poke(destination, "AbsoluteSize", Roblox.Vector2.new(80, 80))
					fail()
					Verify.expect(dropped):toBe(1)
					local acceptedGhost = assert(screen:FindFirstChild("DragGhost")) :: GuiObject
					local scale = assert(acceptedGhost:FindFirstChildWhichIsA("UIScale"))
					local previousScale = scale.Scale
					for _ = 1, 60 do
						w.engine.heartbeat:Fire(1 / 120)
						Verify.expect(scale.Scale <= previousScale and scale.Scale >= 0):toBe(true)
						previousScale = scale.Scale
					end
					Verify.expect(scale.Scale):toBe(0)
					Verify.expect(screen:FindFirstChild("DragGhost")):toBe(nil)
					stopTarget()
					w.engine.environment.poke(w.gui, "ReducedMotionEnabled", true)
					fail()
					Verify.expect((screen:FindFirstChild("DragGhost"))):toBe(nil)
					w.engine.environment.poke(w.gui, "ReducedMotionEnabled", false)
					fail()
					stop()
					Verify.expect((screen:FindFirstChild("DragGhost"))):toBe(nil)
					w.stop()
				end,
			}
		)
	end)
end
