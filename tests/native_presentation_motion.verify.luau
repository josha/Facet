--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FrameConstructor = typeof(require("@repo/tools/typecheck/aliases").FrameConstructor)

	local materialize = require("./lib/materialize")
	local fadeKit = require("./lib/fade")
	local Facet = require("../src")
	local Types = require("../src/ui/types")
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local UserInputType = require("./lib/native_engine").types.Enum.UserInputType
	local textMeasure = require("../src/ui/text_measure")

	verifyHarness:case("presents settled text overflow without hiding unrelated HUD controls", {
		id = "native_presentation_motion::settled text overflow does not hide the HUD",
		run = function(context)
			local w = overlay.new(function(UI)
				return UI.Composition "HUD" {
					UI.Region "Commands" {
						zone = "topRight",
						rank = 1,
						UI.Button "Open" { label = "Open", onActivate = function() end },
					},
					UI.Region "Readout" {
						zone = "topLeft",
						rank = 2,
						UI.Text "Overflow" { text = "A constrained readout", wrap = true },
					},
				}
			end, { motionLevel = "none" }, { runService = true, preRender = true })
			context:defer(w.stop)
			w.size(w.get("Commands", "Frame"), 120, 44)
			w.size(w.get("Readout", "Frame"), 16, 44)
			local label = w.get("Overflow", "TextLabel")
			w.size(label, 0, 18)
			w.engine.environment.poke(label, "TextFits", false)
			local release = textMeasure.hold(label)
			context:defer(release)
			w.advance(0.1, 6)
			Verify.expect(w.get("HUD", "Frame"):GetAttribute("FacetPreparing")):toBe(true)
			release()
			w.advance(0.1, 6)
			Verify.expect(label.TextFits):toBe(false)
			Verify.expect(w.get("HUD", "Frame"):GetAttribute("FacetPreparing")):toBe(false)
			Verify.expect(fadeKit.of(w.get("HUD", "Frame"))):toBe(0)
		end,
	})

	verifyHarness:case("uses native core safe insets without fullscreen content expansion", {
		id = "native_presentation_motion::native app safe screen defaults",
		run = function()
			local world = require("../bench/native_app")()
			local app = Facet.app({ runtime = world.runtime, types = world.types, parent = world.target })
			local stop, screen = app.mount(function()
				return app.UI.NavigationStack {
					path = Compose.cell({}),
					root = {
						content = function()
							return app.UI.Text { text = "Home" }
						end,
					},
					destinations = {},
				}
			end)
			Verify.expect(screen.ScreenInsets):toBe(world.types.Enum.ScreenInsets.CoreUISafeInsets)
			Verify.expect(screen.SafeAreaCompatibility):toBe(world.types.Enum.SafeAreaCompatibility.None)
			stop()
			app.dispose()
			world.dispose()
		end,
	})

	verifyHarness:case("keeps modal input safe while scrim paint covers core UI and cutouts", {
		id = "native_presentation_motion::safe modal input and fullscreen paint",
		run = function()
			for _, top in { 58, 106 } do
				local w = overlay.new(function(UI, _, engine, gui)
					local T = engine.types
					engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 800, top))
					gui.GetGuiInset = function()
						return T.Vector2.new(0, top), T.Vector2.new(0, 34)
					end
					gui.GetInsetArea = function(_, inset)
						return if inset == T.Enum.ScreenInsets.None
							then T.Rect.new(0, 0, 800, 844)
							else T.Rect.new(0, top, 800, 810)
					end
					return UI.Composition {
						UI.Region {
							zone = "center",
							rank = 1,
							UI.Sheet {
								isPresented = Compose.cell(true),
								title = "Shop",
								content = function()
									return UI.Text { text = "Coins" }
								end,
							},
						},
					}
				end, { motionLevel = "none" })
				w.screen.ScreenInsets = w.Enum.ScreenInsets.CoreUISafeInsets
				w.advance(0.1)
				local catcher, scrim = w.get("DismissTarget", "GuiObject"), w.get("Scrim", "GuiObject")
				Verify.expect(catcher.Position):toBe(w.engine.types.UDim2.new())
				Verify.expect(catcher.Size):toBe(w.engine.types.UDim2.fromScale(1, 1))
				Verify.expect(catcher.BackgroundTransparency):toBe(1)
				Verify.expect(scrim:IsA("GuiButton")):toBe(false)
				Verify.expect(scrim:IsA("ScrollingFrame")):toBe(true)
				Verify.expect(scrim.Active):toBe(true)
				Verify.expect(scrim.Position.Y.Offset):toBe(-top)
				Verify.expect(scrim.Size.Y.Offset):toBe(top + 34)
				w.stop()
			end
		end,
	})

	verifyHarness:case("presents a Sheet from an empty region that its zone hides", {
		id = "native_presentation_motion::presents a Sheet from an empty region that its zone hides",
		run = function()
			local w = overlay.new(function(UI, Host)
				return UI.Composition {
					gap = 8,
					padding = 0,
					topbar = false,
					UI.Region "Planet" { zone = "top", rank = 1, Host.Frame { Name = "PlanetFull" } },
					UI.Region "Shop" {
						zone = "top",
						rank = 2,
						UI.Sheet {
							isPresented = Compose.cell(true),
							title = "Shop",
							content = function()
								return UI.Text { text = "Coins" }
							end,
						},
					},
				}
			end, { motionLevel = "none" })
			w.engine.environment.poke(w.get("PlanetFull", "Frame"), "AbsoluteSize", w.engine.types.Vector2.new(200, 40))
			w.engine.environment.poke(w.get("Zones", "Frame"), "AbsoluteSize", w.engine.types.Vector2.new(800, 600))
			w.advance(0.1)
			Verify.expect(w.get("Shop", "Frame").Visible):toBe(false)
			Verify.expect(w.get("Planet", "Frame").Visible):toBe(true)
			Verify.expect(w.get("DismissTarget", "TextButton") ~= nil):toBe(true)
			w.stop()
		end,
	})

	verifyHarness:suite("native fade ownership", function()
		verifyHarness:case("collects late Picker paint after the parent assignment finishes", {
			id = "native_presentation_motion::native fade ownership::collects late Picker paint after the parent assignment finishes",
			run = function()
				local w = overlay.new(function(UI: FacetControls)
					return UI.Picker "Modes" {
						label = "Mode",
						style = "segmented" :: "segmented",
						selected = Compose.cell("a"),
						options = { { value = "a", label = "A" }, { value = "b", label = "B" } },
					}
				end, nil, { runService = true })
				local picker = assert(w.get("Fade", "CanvasGroup").Parent)
				local late = w.engine.new("Folder")
				late.Name = "LateSlide"
				late.Parent = picker
				Verify.expect(late.Parent):toBe(picker)
				w.advance(1 / 60)
				Verify.expect(late.Parent):toBe(Nodes.as(picker:FindFirstChild("Fade"), "CanvasGroup"))
				w.stop()
			end,
		})
	end)

	local FRAME = 1 / 60

	local function within(node: Instance, ancestor: Instance): boolean
		local at: Instance? = node
		while at do
			if at == ancestor then
				return true
			end
			at = at.Parent
		end
		return false
	end

	local function dialogWorld(options: Types.Config?, setup: overlay.Setup?)
		local open = Compose.cell(false)
		local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, _, gui)
			local opener = UI.Button "Opener" { label = "About" }
			gui.SelectedObject = opener
			local done: Facet.DialogAction = {
				id = "Done",
				label = "Done",
				role = "cancel",
				onActivate = function()
					open:set(false)
				end,
			}
			return Host.Frame {
				opener,
				UI.Dialog "About" {
					isPresented = open,
					onPresentedChange = function(value: boolean)
						open:set(value)
					end,
					title = "About",
					content = function(): Instance
						return Host.TextLabel "Line" { Text = "Three apps." }
					end,
					actions = { done },
				},
			}
		end, options, setup)
		return w, open
	end

	local function saveMenu(UI: FacetControls, presentation: "sheet"?): Facet.Child
		local save: Facet.MenuCommand = { id = "save", label = "Save", onSelect = function() end }
		local spec: Facet.MenuSpec = { label = "Actions", presentation = presentation, items = { save } }
		return UI.Menu "Commands"(spec)
	end

	local function fadeOf(w: overlay.World): number
		local fade = Nodes.maybe(w.find("ScrimFade"), "UIGradient")
		return if fade then fade.Transparency.Keypoints[1].Value else 0
	end

	verifyHarness:suite("presentation motion: Calendar", function()
		local configurations: { Types.Config } = {
			{ motionLevel = "normal" },
			{ motionLevel = "limited" },
			{ motionLevel = "none" },
		}
		for _, config in configurations do
			local level = config.motionLevel
			verifyHarness:case(`prepares calendar layout and masks panel and scrim together in {level} motion`, {
				id = `native_presentation_motion::presentation motion: Calendar::prepares calendar layout and masks panel and scrim together in {level} motion`,
				run = function()
					local initial: Facet.CivilDate? = { year = 2026, month = 10, day = 7, hour = 9, minute = 0 }
					local value = Compose.cell(initial)
					local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
						return Host.Frame {
							UI.DateTimePicker "Session" {
								value = value,
								onChange = function(nextValue: Facet.CivilDate?)
									value:set(nextValue)
								end,
								time = true,
								clock = function(): Facet.CivilDate
									return { year = 2026, month = 10, day = 7 }
								end,
							},
						}
					end, config, { size = Vector2.new(389, 762) })
					w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
					Nodes.fire(w.get("Open", "TextButton").Activated)
					local surface = w.get("CalendarSurface", "Frame")
					local function scrimOpacity(): number
						return (1 - w.get("Scrim", "ScrollingFrame").BackgroundTransparency) / 0.5
					end
					Verify.expect(fadeKit.of(surface)):toBe(1)
					Verify.expect(scrimOpacity()):toBe(0)
					w.size(surface, 365, 0)
					w.advance(FRAME)
					Verify.expect(fadeKit.of(surface)):toBe(1)
					w.size(surface, 365, 540)
					w.size(w.get("Calendar", "Frame"), 365, 540)
					w.advance(FRAME)
					Verify.expect(fadeKit.of(surface)):toBe(1)
					w.advance(FRAME)
					local last = fadeKit.of(surface)
					local intermediate = last > 0 and last < 1
					for _ = 1, 30 do
						w.advance(FRAME)
						local alpha = fadeKit.of(surface)
						Verify.expect(alpha <= last):toBe(true)
						Verify.expect(scrimOpacity()):toBeCloseTo(1 - alpha, 1e-6)
						intermediate = intermediate or (alpha > 0 and alpha < 1)
						last = alpha
					end
					Verify.expect(last):toBe(0)
					Verify.expect(intermediate):toBe(level ~= "none")
					Verify.expect(w.get("CalendarScroll", "ScrollingFrame").AutomaticCanvasSize)
						:toBe(w.Enum.AutomaticSize.Y)
					Nodes.fire(w.get("DismissTarget", "TextButton").Activated)
					Verify.expect(w.get("Session", "Frame"):GetAttribute("presented")):toBe(false)
					w.advance(1, 60)
					Verify.expect(w.find("CalendarSurface")):toBe(nil)
					w.stop()
				end,
			})
		end
	end)

	verifyHarness:suite("presentation motion: Dialog and CollapsibleView", function()
		verifyHarness:case("keeps native surface style roles on the stationary alert group", {
			id = "native_presentation_motion::presentation motion: Dialog and CollapsibleView::keeps native surface style roles on the stationary alert group",
			run = function()
				local open = Compose.cell(false)
				local w = overlay.new(function(UI: FacetControls)
					local reset: Facet.AlertSpec = {
						isPresented = open,
						title = "Reset look?",
						actions = { { id = "cancel", label = "Cancel" } },
					}
					return UI.Alert "Reset"(reset)
				end)
				open:set(true)
				local panel = w.get("AlertPanel", "Frame")
				Verify.expect("panel role " .. tostring(panel:HasTag("facet-panel"))):toBe("panel role true")
				Verify.expect(panel:FindFirstChildWhichIsA("UICorner")):toBe(nil)
				w.size(panel, 357, 243)
				w.size(assert(w.get("AlertContent", "Frame").Parent), 293, 60)
				w.advance(FRAME * 3, 3)
				local parent = w.get("AlertContent", "Frame").Parent
				for _ = 1, 30 do
					Verify.expect(panel:FindFirstChild("PresentationPaint", true)):toBeNil()
					Verify.expect(panel:HasTag("facet-panel")):toBe(true)
					Verify.expect(panel:HasTag("facet-alert")):toBe(true)
					Verify.expect(materialize.of(panel).Scale):toBe(1)
					Verify.expect(w.get("AlertContent", "Frame").Parent):toBe(parent)
					w.advance(FRAME)
				end
				open:set(false)
				w.advance(FRAME)
				Verify.expect(panel:HasTag("facet-panel")):toBe(true)
				Verify.expect(panel:FindFirstChild("PresentationPaint", true)):toBeNil()
				w.stop()
			end,
		})

		verifyHarness:case("a dialog cross-fades in place with its scrim without changing live content geometry", {
			id = "native_presentation_motion::presentation motion: Dialog and CollapsibleView::a dialog cross-fades in place with its scrim without changing live content geometry",
			run = function()
				local w, open = dialogWorld()
				open:set(true)
				local panel = w.get("Panel", "Frame")
				local scale = materialize.of(panel)
				Verify.expect(panel.ClassName):toBe("Frame")
				Verify.expect(scale.Scale):toBe(1)
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(560, 300))
				w.advance(FRAME)
				w.advance(FRAME)
				Verify.expect(scale.Scale):toBe(1)
				Verify.expect(fadeKit.of(panel) > 0.5):toBe(true)
				Verify.expect((fadeOf(w))):toBeCloseTo(fadeKit.of(panel), 1e-6)
				local parent = w.get("Line", "TextLabel").Parent
				local lastFade = fadeKit.of(panel)
				for _ = 1, 11 do
					w.advance(FRAME)
					Verify.expect(scale.Scale):toBe(1)
					Verify.expect(panel:FindFirstChild("PresentationPaint", true)):toBeNil()
					Verify.expect(w.get("Line", "TextLabel").Parent):toBe(parent)
					Verify.expect(fadeKit.of(panel) <= lastFade):toBe(true)
					Verify.expect((fadeOf(w))):toBeCloseTo(fadeKit.of(panel), 1e-6)
					lastFade = fadeKit.of(panel)
				end
				w.advance(0.05, 3)
				Verify.expect(scale.Scale):toBe(1)
				Verify.expect((fadeKit.of(panel))):toBe(0)
				Verify.expect((fadeOf(w))):toBe(0)
				w.stop()
			end,
		})

		verifyHarness:case("clears background selection while a modal prepares for pointer input", {
			id = "native_presentation_motion::presentation motion: Dialog and CollapsibleView::clears background selection while a modal prepares for pointer input",
			run = function()
				local w, open = dialogWorld()
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
					return w.Enum.UserInputType.Touch
				end)
				open:set(true)
				Verify.expect(w.gui.SelectedObject):toBeNil()
				w.gui.SelectedObject = w.get("Opener", "TextButton")
				Verify.expect(w.gui.SelectedObject):toBeNil()
				w.advance(0.3, 18)
				w.gui.SelectedObject = w.get("Opener", "TextButton")
				Verify.expect(w.gui.SelectedObject):toBeNil()
				open:set(false)
				w.advance(0.3, 18)
				Verify.expect(w.gui.SelectedObject):toBeNil()
				w.stop()
			end,
		})

		verifyHarness:case("updates modal focus ownership when keyboard input changes to a pointer", {
			id = "native_presentation_motion::presentation motion: Dialog and CollapsibleView::updates modal focus ownership when keyboard input changes to a pointer",
			run = function()
				local w, open = dialogWorld()
				w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
					return w.Enum.UserInputType.Keyboard
				end)
				open:set(true)
				w.advance(0.3, 18)
				Verify.expect(within(Nodes.as(w.gui.SelectedObject, "TextButton"), w.get("DialogModal", "Frame")))
					:toBe(true)
				Nodes.fire(w.input.LastInputTypeChanged, w.Enum.UserInputType.MouseMovement)
				w.gui.SelectedObject = w.get("Opener", "TextButton")
				Verify.expect(w.gui.SelectedObject):toBe(nil)
				open:set(false)
				w.advance(0.3, 18)
				Verify.expect(w.gui.SelectedObject):toBe(w.get("Opener", "TextButton"))
				w.stop()
			end,
		})

		verifyHarness:case("lands keyboard selection when a fixed modal's first target becomes ready", {
			id = "native_presentation_motion::presentation motion: Dialog and CollapsibleView::lands keyboard selection when a fixed modal's first target becomes ready",
			run = function()
				local open, ready = Compose.cell(false), Compose.cell(false)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, _, gui)
					local opener = UI.Button "Opener" { label = "Open" }
					gui.SelectedObject = opener
					return Host.Frame {
						opener,
						UI.Dialog "Late" {
							isPresented = open,
							closeButton = false,
							content = function(): Instance
								return Host.Frame {
									Compose.show(ready, function(): Instance
										return UI.Button "Target" { label = "Ready" }
									end),
								}
							end,
						},
					}
				end, { motionLevel = "none" })
				w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
					return w.Enum.UserInputType.Keyboard
				end)
				open:set(true)
				w.size(w.get("Panel", "Frame"), 560, 300)
				w.advance(0.3, 18)
				Verify.expect(w.gui.SelectedObject == nil):toBe(true)
				ready:set(true)
				local target = w.get("Target", "TextButton")
				w.size(target, 80, 44)
				w.advance(FRAME, 3)
				Verify.expect(w.gui.SelectedObject == target):toBe(true)
				w.stop()
			end,
		})

		verifyHarness:case(
			"a dismissed dialog reverses faster, stops taking input and hands the selection back at once",
			{
				id = "native_presentation_motion::presentation motion: Dialog and CollapsibleView::a dismissed dialog reverses faster, stops taking input and hands the selection back at once",
				run = function()
					local w, open = dialogWorld(nil, { lastInputType = UserInputType.Keyboard })
					open:set(true)
					w.advance(0.25, 15)
					local panel = w.get("Panel", "Frame")
					Verify.expect((within(Nodes.as(w.gui.SelectedObject, "TextButton"), panel))):toBe(true)
					open:set(false)
					Verify.expect(w.get("DialogModal", "Frame").Interactable):toBe(false)
					Verify.expect(w.gui.SelectedObject):toBe(w.get("Opener", "TextButton"))
					local last = fadeKit.of(panel)
					for _ = 1, 6 do
						w.advance(FRAME)
						Verify.expect(fadeKit.of(panel) >= last):toBe(true)
						last = fadeKit.of(panel)
						Verify.expect((Nodes.isDestroyed(panel))):toBe(false)
					end
					Verify.expect(last):toBe(1)
					w.advance(0.06, 4)
					Verify.expect((Nodes.isDestroyed(panel))):toBe(true)
					Verify.expect(w.gui.SelectedObject):toBe(w.get("Opener", "TextButton"))
					w.stop()
				end,
			}
		)

		verifyHarness:case("reduced motion presents a dialog whole once it has rested and dismisses it at once", {
			id = "native_presentation_motion::presentation motion: Dialog and CollapsibleView::reduced motion presents a dialog whole once it has rested and dismisses it at once",
			run = function()
				local w, open = dialogWorld({ motionLevel = "none" })
				open:set(true)
				local panel = w.get("Panel", "Frame")
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(560, 300))
				w.advance(FRAME, 2)
				Verify.expect(materialize.of(panel).Scale):toBe(1)
				Verify.expect((fadeKit.of(panel))):toBe(0)
				w.advance(0.1, 6)
				open:set(false)
				Verify.expect((Nodes.isDestroyed(panel))):toBe(true)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("CollapsibleView in place", function()
		verifyHarness:case("keeps selection input available while its prepared panel reveals", function()
			local expanded = Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls)
				return UI.CollapsibleView "Tips" {
					expanded = expanded,
					content = function(): Instance
						return UI.VStack {
							UI.Button "First" { label = "First" },
							UI.Button "Second" { label = "Second" },
						}
					end,
				}
			end, nil, { runService = true, preRender = true, inputs = true })
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			expanded:set(true)
			local panel, first = w.get("Expanded", "Frame"), w.get("First", "TextButton")
			w.size(panel, 360, 200)
			w.size(w.get("ExpandedBody", "Frame"), 360, 200)
			w.size(first, 328, 44)
			Verify.expect(fadeKit.of(panel)):toBe(1)
			w.advance(1 / 60, 1)
			Verify.expect(fadeKit.of(panel)):toBe(1)
			for _ = 1, 6 do
				for _, node in panel:GetDescendants() do
					if node:IsA("GuiObject") then
						w.engine.environment.poke(node, "AbsolutePosition", node.AbsolutePosition + w.Vector2.new(0, 1))
					end
				end
				w.engine.environment.poke(panel, "AbsolutePosition", panel.AbsolutePosition + w.Vector2.new(0, 1))
				w.advance(1 / 60, 1)
			end
			w.gui.SelectedObject = first
			local at: Instance? = first
			while at and not at:IsA("LayerCollector") do
				if at:IsA("GuiObject") then
					Verify.expect(at.Interactable):toBe(true)
				end
				at = at.Parent
			end
			Nodes.fire(
				w.input.InputBegan,
				{ KeyCode = w.Enum.KeyCode.DPadDown, UserInputType = w.Enum.UserInputType.Gamepad1 }
			)
			Verify.expect(w.gui.SelectedObject):toBe(first)
			w.advance(1, 60)
			Verify.expect(fadeKit.of(panel)):toBe(0)
			Nodes.fire(w.get("Close", "TextButton").Activated)
			Verify.expect(expanded:peek()):toBe(false)
			w.stop()
		end)
		local function tipsWorld(
			options: Types.Config?,
			outsideDismiss: boolean | Compose.ReadOnlyValue<boolean>?,
			setup: overlay.Setup?
		)
			local expanded = Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, _, gui)
				local view = UI.CollapsibleView "Tips" {
					label = "Turn step sets the increment for Rotation and both Turn buttons.",
					expanded = expanded,
					outsideDismiss = outsideDismiss,
					content = function(): Instance
						return UI.Button "Detail" { label = "Detail" }
					end,
				}
				gui.SelectedObject = view
				return Host.Frame { view, UI.Button "Other" { label = "Other" } }
			end, options, setup)
			return w, expanded
		end

		verifyHarness:case("takes the content fade's share of the reveal from the theme's motion tokens", {
			id = "native_presentation_motion::CollapsibleView in place::takes the content fade's share of the reveal from the theme's motion tokens",
			run = function()
				local package = Facet.themes.neutralPackage()
				Verify.expect(package.metrics.motion.revealFadeShare):toBe(0.5)
				package.metrics.motion.revealFadeShare = 1
				local w, expanded = tipsWorld({ theme = package })
				expanded:set(true)
				local fade = w.get("Expanded", "Frame")
				w.engine.environment.poke(w.get("ExpandedBody", "Frame"), "AbsoluteSize", w.Vector2.new(360, 200))
				w.engine.environment.poke(fade, "AbsoluteSize", w.Vector2.new(360, 200))
				Verify.expect((fadeKit.of(fade))):toBe(1)
				w.advance(FRAME * 2, 2)
				w.advance(0.15, 9)
				Verify.expect(fadeKit.of(fade) > 0):toBe(true)
				w.advance(0.15, 9)
				Verify.expect((fadeKit.of(fade))):toBe(0)
				w.stop()
			end,
		})

		verifyHarness:case(
			"expands from its trigger into a panel over the page, inside the safe area, without a page dim",
			{
				id = "native_presentation_motion::CollapsibleView in place::expands from its trigger into a panel over the page, inside the safe area, without a page dim",
				run = function()
					local w, expanded = tipsWorld(
						{ motionLevel = "none" },
						nil,
						{ lastInputType = UserInputType.Keyboard }
					)
					local trigger = w.get("Tips", "TextButton")
					w.engine.environment.poke(
						FixtureRoblox.assertInstance(trigger),
						"AbsolutePosition",
						w.Vector2.new(700, 500)
					)
					w.engine.environment.poke(
						FixtureRoblox.assertInstance(trigger),
						"AbsoluteSize",
						w.Vector2.new(120, 44)
					)
					Nodes.fire(trigger.Activated)
					Verify.expect((expanded:peek())):toBe(true)
					local plate = w.get("Expanded", "Frame")
					w.engine.environment.poke(w.get("ExpandedBody", "Frame"), "AbsoluteSize", w.Vector2.new(360, 200))
					Verify.expect((within(plate, trigger))):toBe(false)
					Verify.expect((within(w.get("Detail", "TextButton"), plate))):toBe(true)
					Verify.expect((within(Nodes.as(w.gui.SelectedObject, "TextButton"), plate))):toBe(true)
					Verify.expect((plate:HasTag("facet-panel"))):toBe(true)
					Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
					Verify.expect(plate.Position):toBe(w.engine.types.UDim2.fromOffset(800 - 8 - 360, 600 - 8 - 200))
					local backdrop = w.get("Scrim", "ScrollingFrame")
					Verify.expect(backdrop.BackgroundTransparency):toBe(1)
					Verify.expect((backdrop:HasTag("facet-scrim"))):toBe(false)
					Verify.expect(trigger:FindFirstChildWhichIsA("UICorner", true) ~= nil):toBe(true)
					w.stop()
				end,
			}
		)

		verifyHarness:case("fades in at its open rectangle without travelling from the trigger", {
			id = "native_presentation_motion::CollapsibleView in place::fades in at its open rectangle without travelling from the trigger",
			run = function()
				local w, expanded = tipsWorld(nil, nil, { lastInputType = UserInputType.Keyboard })
				local trigger = w.get("Tips", "TextButton")
				w.engine.environment.poke(
					FixtureRoblox.assertInstance(trigger),
					"AbsolutePosition",
					w.Vector2.new(700, 500)
				)
				w.engine.environment.poke(FixtureRoblox.assertInstance(trigger), "AbsoluteSize", w.Vector2.new(120, 44))
				expanded:set(true)
				local plate = w.get("Expanded", "Frame")
				w.engine.environment.poke(w.get("ExpandedBody", "Frame"), "AbsoluteSize", w.Vector2.new(360, 200))
				local open = w.engine.types.UDim2.fromOffset(800 - 8 - 360, 600 - 8 - 200)
				for _ = 1, 8 do
					w.advance(FRAME)
					Verify.expect(plate.Position):toBe(open)
				end
				w.advance(0.3, 18)
				Verify.expect(plate.Position):toBe(open)
				w.stop()
			end,
		})

		verifyHarness:case("collapses by an outside tap, Cancel and the trigger, and hands focus back", {
			id = "native_presentation_motion::CollapsibleView in place::collapses by an outside tap, Cancel and the trigger, and hands focus back",
			run = function()
				local w, expanded = tipsWorld({ motionLevel = "none" }, nil, { lastInputType = UserInputType.Keyboard })
				local trigger = w.get("Tips", "TextButton")
				Nodes.fire(trigger.Activated)
				Nodes.fire(w.get("DismissTarget", "TextButton").Activated)
				Verify.expect((expanded:peek())):toBe(false)
				Verify.expect((w.find("Expanded"))):toBeNil()
				Verify.expect(w.gui.SelectedObject):toBe(trigger)
				Nodes.fire(trigger.Activated)
				Verify.expect((within(Nodes.as(w.gui.SelectedObject, "TextButton"), w.get("Expanded", "Frame"))))
					:toBe(true)
				Nodes.fire(w.action("ModalBack").Pressed)
				Verify.expect((expanded:peek())):toBe(false)
				Verify.expect(w.gui.SelectedObject):toBe(trigger)
				Nodes.fire(trigger.Activated)
				Verify.expect((expanded:peek())):toBe(true)
				Nodes.fire(w.get("Close", "TextButton").Activated)
				Verify.expect((expanded:peek())):toBe(false)
				w.stop()
			end,
		})

		verifyHarness:case("dismisses just outside the panel while keeping inside clicks open", {
			id = "native_presentation_motion::CollapsibleView in place::dismisses just outside the panel while keeping inside clicks open",
			run = function()
				for _, kind in { "MouseButton1", "Touch" } do
					local w, expanded = tipsWorld({ motionLevel = "none" })
					Nodes.fire(w.get("Tips", "TextButton").Activated)
					local plate = w.get("Expanded", "Frame")
					w.engine.environment.poke(plate, "AbsolutePosition", w.Vector2.new(100, 100))
					w.engine.environment.poke(plate, "AbsoluteSize", w.Vector2.new(360, 200))
					local catcher = w.get("DismissTarget", "TextButton")
					Nodes.fire(catcher.Activated, {
						UserInputType = assert(w.engine.types.Enum.UserInputType:FromName(kind)),
						Position = w.Vector2.new(450, 150),
					})
					Verify.expect(expanded:peek()):toBe(true)
					Nodes.fire(catcher.Activated, {
						UserInputType = assert(w.engine.types.Enum.UserInputType:FromName(kind)),
						Position = w.Vector2.new(461, 150),
					})
					Verify.expect(expanded:peek()):toBe(false)
					w.stop()
				end
			end,
		})

		verifyHarness:case("outside dismissal can change while open without disabling Close or Cancel", {
			id = "native_presentation_motion::CollapsibleView in place::outside dismissal can change while open without disabling Close or Cancel",
			run = function()
				for _, value in { false, Compose.cell(false) } :: { boolean | Compose.Value<boolean> } do
					local w, expanded = tipsWorld({ motionLevel = "none" }, value)
					local function outside()
						Nodes.fire(w.get("DismissTarget", "TextButton").Activated, {
							UserInputType = w.Enum.UserInputType.MouseButton1,
							Position = w.Vector2.new(10000, 10000),
						})
					end
					expanded:set(true)
					outside()
					Verify.expect(expanded:peek()):toBe(true)
					Nodes.fire(w.get("Close", "TextButton").Activated)
					Verify.expect(expanded:peek()):toBe(false)
					expanded:set(true)
					Nodes.fire(w.action("ModalBack").Pressed)
					Verify.expect(expanded:peek()):toBe(false)
					if type(value) == "table" then
						expanded:set(true)
						value:set(true)
						outside()
						Verify.expect(expanded:peek()):toBe(false)
					end
					w.stop()
				end
			end,
		})

		verifyHarness:case("the plate travels at its rest size; the content fades over the first half of it", {
			id = "native_presentation_motion::CollapsibleView in place::the plate travels at its rest size; the content fades over the first half of it",
			run = function()
				local w, expanded = tipsWorld()
				local trigger = w.get("Tips", "TextButton")
				w.engine.environment.poke(
					FixtureRoblox.assertInstance(trigger),
					"AbsolutePosition",
					w.Vector2.new(100, 100)
				)
				w.engine.environment.poke(FixtureRoblox.assertInstance(trigger), "AbsoluteSize", w.Vector2.new(120, 44))
				expanded:set(true)
				local plate, fade = w.get("Expanded", "Frame"), w.get("ExpandedFade", "Frame")
				w.engine.environment.poke(w.get("ExpandedBody", "Frame"), "AbsoluteSize", w.Vector2.new(360, 200))
				w.engine.environment.poke(plate, "AbsoluteSize", w.Vector2.new(360, 200))
				Verify.expect(plate.ClipsDescendants):toBe(true)
				Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
				Verify.expect((fadeKit.of(plate))):toBe(1)
				w.advance(FRAME * 2, 2)
				Verify.expect(plate.Position):toBe(w.engine.types.UDim2.fromOffset(100, 100))
				Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
				Verify.expect(fade.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
				Verify.expect((fadeKit.of(plate))):toBe(1)
				w.advance(0.05, 3)
				Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
				Verify.expect(fadeKit.of(plate) > 0 and fadeKit.of(plate) < 1):toBe(true)
				w.advance(0.1, 6)
				Verify.expect((fadeKit.of(plate))):toBe(0)
				Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
				w.advance(0.15, 9)
				Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
				expanded:set(false)
				w.advance(0.05, 3)
				Verify.expect(fadeKit.of(plate) > 0 and fadeKit.of(plate) < 1):toBe(true)
				w.advance(0.05, 3)
				Verify.expect((Nodes.isDestroyed(plate))):toBe(false)
				Verify.expect((fadeKit.of(plate))):toBe(1)
				Verify.expect(plate.Size):toBe(w.engine.types.UDim2.fromOffset(360, 200))
				w.advance(0.2, 12)
				Verify.expect((Nodes.isDestroyed(plate))):toBe(true)
				w.stop()
			end,
		})

		verifyHarness:case("reduced motion expands and collapses at once", {
			id = "native_presentation_motion::CollapsibleView in place::reduced motion expands and collapses at once",
			run = function()
				local w, expanded = tipsWorld({ motionLevel = "none" })
				expanded:set(true)
				local plate = w.get("Expanded", "Frame")
				w.engine.environment.poke(w.get("ExpandedBody", "Frame"), "AbsoluteSize", w.Vector2.new(360, 200))
				w.engine.environment.poke(plate, "AbsoluteSize", w.Vector2.new(360, 200))
				Verify.expect((fadeKit.of(plate))):toBe(1)
				w.advance(FRAME * 2, 2)
				Verify.expect((fadeKit.of(plate))):toBe(0)
				expanded:set(false)
				Verify.expect((Nodes.isDestroyed(plate))):toBe(true)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("presentation motion: DisclosureGroup", function()
		local function disclosureWorld(options: ControlOptions?)
			local expanded = Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls)
				return UI.DisclosureGroup "Settings" {
					label = "Appearance",
					expanded = expanded,
					content = function(): Instance
						return UI.Button "Palette" { label = "Palette" }
					end,
				}
			end, options)
			return w, expanded
		end

		verifyHarness:case(
			"reveals the height, fades the content in its first half and turns the chevron, frame by frame",
			{
				id = "native_presentation_motion::presentation motion: DisclosureGroup::reveals the height, fades the content in its first half and turns the chevron, frame by frame",
				run = function()
					local w, expanded = disclosureWorld()
					local caret = Nodes.as(Nodes.find(w.get("Header", "TextButton"), "LeadingIcon"), "ImageLabel")
					Verify.expect(caret.Rotation):toBe(0)
					expanded:set(true)
					local reveal, fade = Nodes.as(w.find("Reveal"), "Frame"), Nodes.as(w.find("RevealFade"), "Frame")
					Verify.expect(fade:FindFirstChild("FadeStroke")):toBeNil()
					w.engine.environment.poke(fade, "AbsoluteSize", Vector2.new(300, 120))
					Verify.expect(reveal.ClipsDescendants):toBe(true)
					Verify.expect(reveal.AutomaticSize):toBe(w.Enum.AutomaticSize.None)
					Verify.expect(reveal.Size.Y.Offset):toBe(0)
					Verify.expect((fadeKit.of(fade))):toBe(1)
					Verify.expect(caret.Rotation):toBe(-90)
					local height, rotation = 0, -90
					for _ = 1, 12 do
						w.advance(FRAME)
						Verify.expect(reveal.Size.Y.Offset >= height):toBe(true)
						Verify.expect(caret.Rotation > rotation):toBe(true)
						height, rotation = reveal.Size.Y.Offset, caret.Rotation
					end
					Verify.expect(height > 0 and height < 120):toBe(true)
					Verify.expect((fadeKit.of(fade))):toBe(0)
					w.advance(0.1, 6)
					Verify.expect(reveal.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
					Verify.expect(reveal.Size.Y.Offset):toBe(0)
					Verify.expect((fadeKit.of(fade))):toBe(0)
					Verify.expect(caret.Rotation):toBe(0)
					w.stop()
				end,
			}
		)

		verifyHarness:case("collapsing content leaves the selection ring at once and disposes after the motion", {
			id = "native_presentation_motion::presentation motion: DisclosureGroup::collapsing content leaves the selection ring at once and disposes after the motion",
			run = function()
				local w, expanded = disclosureWorld()
				expanded:set(true)
				w.advance(0.3, 18)
				local reveal, fade = w.get("Reveal", "Frame"), w.get("RevealFade", "Frame")
				w.engine.environment.poke(fade, "AbsoluteSize", Vector2.new(300, 120))
				local palette = w.get("Palette", "TextButton")
				w.gui.SelectedObject = palette
				expanded:set(false)
				Verify.expect(reveal.Interactable):toBe(false)
				Verify.expect(w.gui.SelectedObject):toBe(w.get("Header", "TextButton"))
				w.advance(FRAME)
				local height = reveal.Size.Y.Offset
				Verify.expect(height > 0 and height < 120):toBe(true)
				for _ = 1, 5 do
					w.advance(FRAME)
					Verify.expect(reveal.Size.Y.Offset <= height):toBe(true)
					height = reveal.Size.Y.Offset
				end
				Verify.expect((Nodes.isDestroyed(palette))):toBe(false)
				w.advance(0.2, 12)
				Verify.expect((Nodes.isDestroyed(palette))):toBe(true)
				Verify.expect((w.find("Reveal"))):toBeNil()
				Verify.expect(w.gui.SelectedObject):toBe(w.get("Header", "TextButton"))
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("presentation motion: Toast with an action, and Notice", function()
		verifyHarness:case("an action toast row slides up and fades in, then slides down and fades out", {
			id = "native_presentation_motion::presentation motion: Toast with an action, and Notice::an action toast row slides up and fades in, then slides down and fades out",
			run = function()
				local shown = Compose.cell(false)
				local w = overlay.new(function(UI: FacetControls)
					return UI.Toast "Saved" {
						isPresented = shown,
						message = "Saved",
						action = { label = "Undo", onActivate = function() end },
						closeButton = false,
					}
				end)
				shown:set(true)
				local row = w.get("Snack", "Frame")
				w.engine.environment.poke(row, "AbsoluteSize", Vector2.new(300, 48))
				Verify.expect(row.ClassName):toBe("Frame")
				Verify.expect((fadeKit.of(row))):toBe(1)
				local function top(): number
					return row.Position.Y.Offset - row.AnchorPoint.Y * row.AbsoluteSize.Y
				end
				local travel, fade = top(), fadeKit.of(row)
				for _ = 1, 8 do
					w.advance(FRAME)
					Verify.expect(top() < travel):toBe(true)
					Verify.expect(fadeKit.of(row) < fade):toBe(true)
					travel, fade = top(), fadeKit.of(row)
				end
				w.advance(0.2, 12)
				Verify.expect((fadeKit.of(row))):toBe(0)
				Verify.expect(row.Position.Y.Offset):toBe(-16)
				Verify.expect(top()):toBe(-64)
				shown:set(false)
				Verify.expect(row.Interactable):toBe(false)
				w.advance(0.1, 6)
				Verify.expect(fadeKit.of(row) > 0):toBe(true)
				Verify.expect(top() > -64):toBe(true)
				w.advance(0.15, 9)
				Verify.expect((Nodes.isDestroyed(row))):toBe(true)
				w.stop()
			end,
		})

		local function noticeWorld(options: ControlOptions?): (overlay.World, Compose.Value<boolean>, { number })
			local shown = Compose.cell(true)
			local closes: { number } = {}
			local w = overlay.new(function(UI: FacetControls)
				return Compose.show(shown, function()
					return UI.Notice "Offline" {
						message = "You are offline",
						onDismiss = function()
							table.insert(closes, 1)
						end,
					}
				end)
			end, options)
			return w, shown, closes
		end

		verifyHarness:case("a notice unrolls its height on arrival", {
			id = "native_presentation_motion::presentation motion: Toast with an action, and Notice::a notice unrolls its height on arrival",
			run = function()
				local w = noticeWorld()
				local notice = w.get("Offline", "Frame")
				w.engine.environment.poke(w.get("Body", "Frame"), "AbsoluteSize", Vector2.new(300, 40))
				Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.None)
				Verify.expect(notice.ClipsDescendants):toBe(true)
				Verify.expect(notice.Size.Y.Offset):toBe(0)
				local height = 0
				for _ = 1, 10 do
					w.advance(FRAME)
					Verify.expect(notice.Size.Y.Offset >= height):toBe(true)
					height = notice.Size.Y.Offset
				end
				Verify.expect(height > 0 and height < 60):toBe(true)
				w.advance(0.2, 12)
				Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				Verify.expect(notice.Size):toBe(w.engine.types.UDim2.new(1, 0, 0, 0))
				Verify.expect(notice.ClipsDescendants):toBe(false)
				w.stop()
			end,
		})

		verifyHarness:case(
			"a notice in a stack measures while laid out at zero height and arrives without waiting for its timeout",
			{
				id = "native_presentation_motion::presentation motion: Toast with an action, and Notice::a notice in a stack measures while laid out at zero height and arrives without waiting for its timeout",
				run = function()
					local w = overlay.new(function(UI: FacetControls)
						return UI.VStack "Terms" {
							UI.Notice "Short" { message = "You can't afford this yet." },
						}
					end, nil, { runService = true, preRender = true })
					local notice = w.get("Short", "Frame")
					Verify.expect(notice.Visible):toBe(true)
					Verify.expect(notice.Size.Y.Offset):toBe(0)
					Verify.expect(notice.ClipsDescendants):toBe(true)
					Verify.expect(notice.Interactable):toBe(false)
					w.engine.environment.poke(notice, "AbsoluteSize", Vector2.new(300, 0))
					w.engine.environment.poke(w.get("Body", "Frame"), "AbsoluteSize", Vector2.new(276, 36))
					w.advance(0.3, 18)
					Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
					Verify.expect(notice.Interactable):toBe(true)
					w.stop()
				end,
			}
		)

		verifyHarness:case("the close collapses the notice first, then reports; a notice the caller keeps comes back", {
			id = "native_presentation_motion::presentation motion: Toast with an action, and Notice::the close collapses the notice first, then reports; a notice the caller keeps comes back",
			run = function()
				local w, shown, closes = noticeWorld()
				w.advance(0.3, 18)
				local notice = w.get("Offline", "Frame")
				w.engine.environment.poke(w.get("Body", "Frame"), "AbsoluteSize", Vector2.new(300, 40))
				local close = Nodes.as(Nodes.find(notice, "Close"), "TextButton")
				w.gui.SelectedObject = close
				Nodes.fire(close.Activated)
				Verify.expect(#closes):toBe(0)
				Verify.expect(notice.Interactable):toBe(false)
				Verify.expect(w.gui.SelectedObject):toBe(nil)
				w.advance(0.1, 6)
				Verify.expect(notice.Size.Y.Offset > 0 and notice.Size.Y.Offset < 60):toBe(true)
				Verify.expect(#closes):toBe(0)
				w.advance(0.15, 9)
				Verify.expect(#closes):toBe(1)
				Verify.expect(notice.Interactable):toBe(true)
				w.advance(0.3, 18)
				Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				Nodes.fire(close.Activated)
				w.advance(0.25, 15)
				Verify.expect(#closes):toBe(2)
				shown:set(false)
				Verify.expect((Nodes.isDestroyed(notice))):toBe(true)
				w.stop()
			end,
		})

		verifyHarness:case("at limited a notice lands its height at once and fades its content in and out", {
			id = "native_presentation_motion::presentation motion: Toast with an action, and Notice::at limited a notice lands its height at once and fades its content in and out",
			run = function()
				local w, _, closes = noticeWorld({ motionLevel = "limited" })
				local notice = w.get("Offline", "Frame")
				local body = w.get("Body", "Frame")
				Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				Verify.expect(fadeKit.of(body) > 0):toBe(true)
				w.advance(FRAME)
				Verify.expect(fadeKit.of(body) > 0 and fadeKit.of(body) < 1):toBe(true)
				w.advance(0.2, 12)
				Verify.expect((fadeKit.of(body))):toBe(0)
				Nodes.fire(Nodes.as(Nodes.find(notice, "Close"), "TextButton").Activated)
				Verify.expect(#closes):toBe(0)
				Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				w.advance(FRAME)
				Verify.expect(fadeKit.of(body) > 0):toBe(true)
				w.advance(0.2, 12)
				Verify.expect(#closes):toBe(1)
				w.stop()
			end,
		})

		verifyHarness:case("reduced motion shows a notice at rest and reports the close at once", {
			id = "native_presentation_motion::presentation motion: Toast with an action, and Notice::reduced motion shows a notice at rest and reports the close at once",
			run = function()
				local w, _, closes = noticeWorld({ motionLevel = "none" })
				local notice = w.get("Offline", "Frame")
				Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				w.advance(0.1, 6)
				Nodes.fire(Nodes.as(Nodes.find(notice, "Close"), "TextButton").Activated)
				Verify.expect(#closes):toBe(1)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("presentation motion: the Popover compact sheet", function()
		verifyHarness:case("titles the sheet, hugs the content and slides up on a portrait phone", {
			id = "native_presentation_motion::presentation motion: the Popover compact sheet::titles the sheet, hugs the content and slides up on a portrait phone",
			run = function()
				local open = Compose.cell(false)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.Popover "Status" {
						source = { rect = { x = 300, y = 20, w = 40, h = 40 } },
						isPresented = open,
						onPresentedChange = function(value: boolean)
							open:set(value)
						end,
						title = "Status",
						content = function(): Instance
							return Host.TextLabel "Presence" { Text = "Online" }
						end,
					}
				end)
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(390, 800))
				open:set(true)
				local panel = w.get("SheetPanel", "Frame")
				Verify.expect(panel ~= nil):toBe(true)
				local header = Nodes.find(panel, "Header")
				Verify.expect(Nodes.as(Nodes.find(header, "Title"), "TextLabel").Text):toBe("Status")
				Verify.expect(Nodes.as(Nodes.find(header, "Close"), "TextButton").Visible):toBe(false)
				Verify.expect((Nodes.as(Nodes.find(panel, "Grabber"), "TextButton"):GetAttribute("AccessibleLabel")))
					:toBe("Close sheet")
				Verify.expect(panel.Size.Y.Offset < 400):toBe(true)
				local modal = w.find("Modal")
				if modal then
					w.engine.environment.poke(modal, "AbsoluteSize", Vector2.new(390, 800))
				end
				w.advance(FRAME)
				w.advance(FRAME)
				local travel = panel.Position.Y.Offset
				Verify.expect(travel > 0):toBe(true)
				for _ = 1, 6 do
					w.advance(FRAME)
					Verify.expect(panel.Position.Y.Offset < travel):toBe(true)
					travel = panel.Position.Y.Offset
				end
				w.stop()
			end,
		})

		verifyHarness:case("an untitled popover still shows an empty title beside Done", {
			id = "native_presentation_motion::presentation motion: the Popover compact sheet::an untitled popover still shows an empty title beside Done",
			run = function()
				local open = Compose.cell(true)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.Popover "Plain" {
						source = { rect = { x = 300, y = 20, w = 40, h = 40 } },
						isPresented = open,
						onPresentedChange = function(value: boolean)
							open:set(value)
						end,
						content = function(): Instance
							return Host.TextLabel "Presence" { Text = "Online" }
						end,
					}
				end)
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(390, 800))
				local header = Nodes.find(w.get("SheetPanel", "Frame"), "Header")
				Verify.expect(Nodes.as(Nodes.find(header, "Title"), "TextLabel").Text):toBe("")
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("ctx.fade group warm-up", function()
		local Roblox = require("../src/vendor/compose/src/roblox")
		local context = require("../src/ui/context")
		local engines = require("./lib/native_engine")
		local function world(theme: Facet.Input<Facet.ReadOnlyThemePackage>?)
			local engine = engines.new()
			local runtime: ComposeRuntime = Roblox.createRuntime(engine)
			local ctx = context(Compose, runtime, {
				types = engine.types,
				theme = theme,
				services = { RunService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService") },
			})
			local amount = Compose.cell(0)
			local stop, node = Nodes.mount(runtime, function()
				local node = ctx.fade({
					Name = "Faded",
					GroupTransparency = amount,
					Facet.host(runtime).Frame({}, "Child"),
				})
				ctx.skin(node, "panel")
				return node
			end, engine.new("Folder"), "Frame")
			return engine, runtime, amount, stop, node
		end
		verifyHarness:case("theme shadows trail the panel fade through closing and reopening", {
			id = "native_presentation_motion::ctx.fade group warm-up::theme shadows trail the panel fade through closing and reopening",
			run = function()
				for _, reactive in { false, true } do
					local package = Facet.themes.neutralPackage()
					assert(package.chrome).panel = { kind = "native" :: "native", shadow = { transparency = 0.3 } }
					local engine, runtime, amount, stop, node =
						world(if reactive then Compose.cell(package) else package)
					local shadow = Nodes.as(node:FindFirstChild("ChromeShadow"), "UIShadow")
					for _, value in { 0, 0.25, 0.75, 1, 0.5, 0 } do
						amount:set(value)
						engine.heartbeat:Fire(FRAME)
						local seen = 1 - value
						Verify.expect(shadow.Transparency):toBeCloseTo(1 - 0.7 * seen * seen * seen, 5)
						if value > 0 and value < 1 then
							Verify.expect(shadow.Transparency > 1 - 0.7 * seen):toBe(true)
						end
					end
					stop()
					runtime:dispose()
				end
			end,
		})

		verifyHarness:case("a fade out puts all content on the plate schedule at once", {
			id = "native_presentation_motion::ctx.fade group warm-up::a fade out puts all content on the plate schedule at once",
			run = function()
				local engine, runtime, amount, stop, node = world()
				amount:set(0.1)
				local group = Nodes.as(node:FindFirstChild("Fade"), "CanvasGroup")
				Verify.expect(group ~= nil):toBe(true)
				Verify.expect(Nodes.as(group:FindFirstChild("Child"), "Frame").Parent):toBe(group)
				Verify.expect(group.GroupTransparency):toBe(0.1)
				local late = engine.new("TextLabel")
				late.Parent = node
				Verify.expect(late.Parent):toBe(node)
				engine.heartbeat:Fire(0)
				Verify.expect(late.Parent):toBe(group)
				Verify.expect(fadeKit.of(node)):toBeCloseTo(group.GroupTransparency, 1e-6)
				engine.heartbeat:Fire(1 / 60)
				Verify.expect(group:FindFirstChild("Child") ~= nil):toBe(true)
				stop()
				runtime:dispose()
			end,
		})
		verifyHarness:case("a fade in moves its content into the group at once and hides the first frame", {
			id = "native_presentation_motion::ctx.fade group warm-up::a fade in moves its content into the group at once and hides the first frame",
			run = function()
				local engine, runtime, amount, stop, node = world()
				amount:set(0.9)
				local group = Nodes.as(node:FindFirstChild("Fade"), "CanvasGroup")
				Verify.expect(group:FindFirstChild("Child") ~= nil):toBe(true)
				Verify.expect(group.GroupTransparency):toBe(1)
				engine.heartbeat:Fire(1 / 60)
				Verify.expect(group.GroupTransparency):toBe(0.9)
				stop()
				runtime:dispose()
			end,
		})
	end)
	verifyHarness:suite("presentation motion: Menu measurement", function()
		verifyHarness:case("reveals a menu with settled overflowing text after measurement completes", {
			id = "native_presentation_motion::menu overflow does not block presentation",
			run = function(context)
				local w = overlay.new(function(UI: FacetControls)
					return saveMenu(UI, nil)
				end, nil, { runService = true, preRender = true })
				context:defer(w.stop)
				Nodes.fire(w.get("Trigger", "TextButton").Activated)
				local panel, row = w.get("MenuPanel", "Frame"), w.get("save", "TextButton")
				w.size(w.get("Modal", "Frame"), 800, 600)
				w.size(panel, 220, 104)
				w.size(w.get("MenuRows", "Frame"), 220, 104)
				w.size(row, 0, 44)
				row.AutomaticSize = w.Enum.AutomaticSize.Y
				row.TextWrapped = true
				w.engine.environment.poke(row, "TextFits", false)
				local group = w.get("MenuGroup", "Frame")
				local release = textMeasure.hold(row)
				context:defer(release)
				w.advance(1, 60)
				Verify.expect(fadeKit.of(group)):toBe(1)
				release()
				w.advance(1, 60)
				Verify.expect(row.TextFits):toBe(false)
				Verify.expect(fadeKit.of(group)):toBe(0)
			end,
		})
		verifyHarness:case("holds panel height through a one-frame row measurement handoff and accepts stable reflow", {
			id = "native_presentation_motion::presentation motion: Menu measurement::holds panel height through a one-frame row measurement handoff and accepts stable reflow",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame { saveMenu(UI, nil) }
				end)
				Nodes.fire(w.get("Trigger", "TextButton").Activated)
				local panel, rows = w.get("MenuPanel", "Frame"), w.get("MenuRows", "Frame")
				w.size(w.get("Modal", "Frame"), 800, 600)
				w.size(panel, 220, 104)
				w.size(rows, 220, 104)
				w.advance(1, 60)
				local height = panel.Size.Y.Offset
				w.size(rows, 220, 103)
				w.advance(FRAME)
				Verify.expect(panel.Size.Y.Offset):toBe(height)
				w.size(rows, 220, 104)
				w.advance(FRAME)
				Verify.expect(panel.Size.Y.Offset):toBe(height)
				w.size(rows, 220, 140)
				w.advance(FRAME)
				Verify.expect(panel.Size.Y.Offset):toBe(height)
				w.advance(FRAME)
				Verify.expect(panel.Size.Y.Offset):toBe(height + 36)
				w.stop()
			end,
		})
	end)
	verifyHarness:suite("presentation motion: disabled modal opener", function()
		verifyHarness:case("keeps a SurfaceGui menu and scrim until its sheet departure completes", {
			id = "native_presentation_motion::presentation motion: disabled modal opener::keeps a SurfaceGui menu and scrim until its sheet departure completes",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.SurfaceGui "WorldUI" { saveMenu(UI, "sheet") }
				end)
				local layer = w.get("WorldUI", "SurfaceGui")
				w.size(layer, 390, 844)
				Nodes.fire(w.get("Trigger", "TextButton").Activated)
				local panel, modal = w.get("MenuPanel", "Frame"), w.get("Modal", "Frame")
				w.size(modal, 390, 844)
				w.size(panel, 366, 140)
				w.size(w.get("MenuRows", "Frame"), 350, 124)
				w.advance(1, 60)
				w.get("Commands", "Frame").Interactable = false
				Nodes.fire(w.get("DismissTarget", "TextButton").Activated)
				Verify.expect(Nodes.isDestroyed(panel)):toBe(false)
				local previous = panel.Position.Y.Offset
				w.advance(0.05, 3)
				Verify.expect(Nodes.isDestroyed(panel)):toBe(false)
				Verify.expect(panel.Position.Y.Offset > previous):toBe(true)
				Verify.expect(w.get("Scrim", "ScrollingFrame").BackgroundTransparency > 0.5):toBe(true)
				w.advance(0.3, 18)
				Verify.expect(Nodes.isDestroyed(panel)):toBe(true)
				w.stop()
			end,
		})
		verifyHarness:case("clips a SurfaceGui to its canvas while a presentation is on it", {
			id = "native_presentation_motion::presentation motion: disabled modal opener::clips a SurfaceGui to its canvas while a presentation is on it",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.SurfaceGui "WorldUI" {
						ClipsDescendants = false,
						saveMenu(UI, "sheet"),
					}
				end)
				local layer = w.get("WorldUI", "SurfaceGui")
				w.size(layer, 390, 271)
				Nodes.fire(w.get("Trigger", "TextButton").Activated)
				local panel, modal = w.get("MenuPanel", "Frame"), w.get("Modal", "Frame")
				w.size(modal, 390, 271)
				w.size(panel, 366, 140)
				w.advance(1, 60)
				Verify.expect(layer.ClipsDescendants):toBe(true)
				Nodes.fire(w.get("DismissTarget", "TextButton").Activated)
				local resting = panel.Position.Y.Offset
				w.advance(0.05, 3)
				Verify.expect(panel.Position.Y.Offset > resting):toBe(true)
				Verify.expect(layer.ClipsDescendants):toBe(true)
				w.stop()
			end,
		})
	end)
end
