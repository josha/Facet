--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local ComposeCore = require("../src/vendor/compose/src/core")
	type ReadOnlyValue<T> = ComposeCore.ReadOnlyValue<T>
	type Use = <T>(ReadOnlyValue<T>) -> T
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Roblox = require("./lib/native_engine").types
	local Compose = require("./native_environment_fixtures").Compose
	local world = require("./native_environment_fixtures").world
	local owned = require("./native_environment_fixtures").owned

	verifyHarness:suite("environment: reactive facts from engine sources", function()
		local case =
			Cases.harness(verifyHarness, "native_environment::environment: reactive facts from engine sources::")
		case("shares window focus across viewports until the last owner leaves", function()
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
		end)
		case("takes window focus from a plugin widget instead of the game", function()
			local w = world()
			local widget = w.engine.new("DockWidgetPluginGui")
			local UI =
				Facet.controls(w.runtime, { inputParent = widget, userInputService = w.input, types = w.engine.types })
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
		end)
		case("exposes the size class and its boolean tests as readables that follow the viewport", function()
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
			Verify.expect((pcall(Nodes.invoke, env.atLeast, "huge"))):toBe(false)
			stop()
			w.stop()
		end)

		case("publishes the engine topbar rectangle without scaling and releases its observation", function()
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
		end)

		case("returns an empty topbar rectangle without GuiService", function()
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
		end)

		case("publishes safe insets, display size, preferred text size and reduced motion", function()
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
		end)
		case("measures safe insets from the full screen to the core UI safe area on every side", function()
			local w = world()
			local E = w.Enum
			w.engine.environment.fakeOn(w.gui, "GetGuiInset", function()
				return Roblox.Vector2.new(0, 36), Roblox.Vector2.new(0, 0)
			end)
			local full: Rect, safe: Rect = Roblox.Rect.new(0, -36, 412, 879), Roblox.Rect.new(0, 0, 412, 831)
			w.engine.environment.fakeOn(w.gui, "GetInsetArea", function(_, inset: Enum.ScreenInsets): Rect
				return assert(if inset == E.ScreenInsets.None then full else safe)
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
		end)
		case(
			"widens safe insets with the status, bottom and side bars and the safe zone a core script reads",
			function()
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
			end
		)
		case("shares one camera environment, also with a property function that reruns", function()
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
		end)

		case("requires an owner and stops observing when the owner ends", function()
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
		end)
	end)

	require("./native_environment_viewing_distance")(verifyHarness)

	require("./native_environment_host_selection")(verifyHarness)
end
