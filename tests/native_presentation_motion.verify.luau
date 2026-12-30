--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local materialize = require("./lib/materialize")
	local fadeKit = require("./lib/fade")
	local Facet = require("../src")
	local Types = require("../src/ui/types")
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local UserInputType = require("./lib/native_engine").types.Enum.UserInputType
	local textMeasure = require("../src/ui/text_measure")
	local FRAME = require("./native_presentation_motion_fixtures").FRAME
	local within = require("./native_presentation_motion_fixtures").within
	local dialogWorld = require("./native_presentation_motion_fixtures").dialogWorld
	local fadeOf = require("./native_presentation_motion_fixtures").fadeOf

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
						style = "segmented",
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
		local case = Cases.harness(
			verifyHarness,
			"native_presentation_motion::presentation motion: Dialog and CollapsibleView::"
		)
		case("keeps native surface style roles on the stationary alert group", function()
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
		end)

		case("a dialog cross-fades in place with its scrim without changing live content geometry", function()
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
		end)

		case("clears background selection while a modal prepares for pointer input", function()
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
		end)

		case("updates modal focus ownership when keyboard input changes to a pointer", function()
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
		end)

		case("lands keyboard selection when a fixed modal's first target becomes ready", function()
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
		end)

		case("a dismissed dialog reverses faster, stops taking input and hands the selection back at once", function()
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
		end)

		case("reduced motion presents a dialog whole once it has rested and dismisses it at once", function()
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
		end)
	end)

	require("./native_presentation_motion_collapsible")(verifyHarness)

	require("./native_presentation_motion_toast")(verifyHarness)
end
