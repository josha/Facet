--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Facet = require("../src")

	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")

	local function levelWorld(options: ControlOptions?)
		local env: Facet.Environment? = nil
		local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
			env = UI.environment()
			return Host.Frame "Screen" {}
		end, options)
		return w, assert(env)
	end

	local function alertWorld(options: ControlOptions?)
		local shown = Compose.cell(false)
		local w = overlay.new(function(UI: FacetControls)
			local leave: Facet.AlertSpec = {
				isPresented = shown,
				title = "Leave?",
				actions = { { id = "stay", label = "Stay", role = "cancel" } },
			}
			return UI.Alert(leave)
		end, options)
		return w, shown
	end

	verifyHarness:suite("motion levels", function()
		verifyHarness:case(
			"the stronger of the game's level and the device's wins; a game adds reduction, never removes it",
			{
				id = "native_motion_level::motion levels::the stronger of the game's level and the device's wins; a game adds reduction, never removes it",
				run = function()
					local w, env = levelWorld({ motionLevel = "none" })
					Verify.expect((env.motionLevel:peek())):toBe("none")
					w.engine.environment.poke(w.gui, "ReducedMotionEnabled", true)
					Verify.expect((env.motionLevel:peek())):toBe("none")
					w.stop()
					local chosen = Compose.cell("normal" :: "normal" | "limited" | "none")
					local w2, env2 = levelWorld({ motionLevel = chosen })
					Verify.expect((env2.motionLevel:peek())):toBe("normal")
					w2.engine.environment.poke(w2.gui, "ReducedMotionEnabled", true)
					Verify.expect((env2.motionLevel:peek())):toBe("limited")
					Verify.expect((env2.reducedMotion:peek())):toBe(true)
					chosen:set("none")
					Verify.expect((env2.motionLevel:peek())):toBe("none")
					w2.engine.environment.poke(w2.gui, "ReducedMotionEnabled", false)
					chosen:set("limited")
					Verify.expect((env2.motionLevel:peek())):toBe("limited")
					w2.stop()
				end,
			}
		)

		verifyHarness:case("an alert is whole after rest under none and cross-fades in place under normal", {
			id = "native_motion_level::motion levels::an alert is whole after rest under none and cross-fades in place under normal",
			run = function()
				local w, shown = alertWorld({ motionLevel = "none" })
				shown:set(true)
				local panel = Nodes.as(w.find("AlertPanel"), "Frame")
				w.engine.environment.poke(
					assert(Nodes.as(w.find("AlertContent"), "Frame").Parent),
					"AbsoluteSize",
					w.Vector2.new(300, 60)
				)
				w.advance(1 / 60, 2)
				Verify.expect((panel:FindFirstChild("PresentationContent", true))):toBeNil()
				Verify.expect((fadeKit.of(panel))):toBe(0)
				w.stop()
				local w2, shown2 = alertWorld({ motionLevel = "normal" })
				shown2:set(true)
				local panel2 = Nodes.as(w2.find("AlertPanel"), "Frame")
				w2.engine.environment.poke(panel2, "AbsoluteSize", w2.Vector2.new(440, 176))
				w2.engine.environment.poke(
					assert(Nodes.as(w2.find("AlertContent"), "Frame").Parent),
					"AbsoluteSize",
					w2.Vector2.new(300, 60)
				)
				w2.advance(1 / 60, 3)
				Verify.expect(panel2.AbsoluteSize):toBe(w2.Vector2.new(440, 176))
				Verify.expect(w2.find("PresentationPaint")):toBeNil()
				Verify.expect(w2.find("PresentationScale")):toBeNil()
				Verify.expect(fadeKit.of(panel2) > 0 and fadeKit.of(panel2) < 1):toBe(true)
				Verify.expect(
					Nodes.as(w2.find("AlertContent"), "Frame")
						:IsDescendantOf(Nodes.as(panel2:FindFirstChild("Fade"), "CanvasGroup"))
				):toBe(true)
				w2.stop()
			end,
		})
	end);
	(function(verifyHarness: Verify.Harness)
		type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
		type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
		type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
		type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

		local fadeKit = require("./lib/fade")
		local icons = require("../src/ui/icons")
		local engineLib = require("./lib/native_engine")
		local Compose: ComposeModule = Facet.Compose

		local function mount(
			engine: engineLib.Engine,
			runtime: ComposeRuntime,
			build: () -> Instance
		): (() -> (), GuiObject)
			local stop, root = Nodes.mount(runtime, build, engine.new("ScreenGui"), "GuiObject")
			return stop, root
		end

		verifyHarness:suite("native parity media", function()
			verifyHarness:suite("controls", function()
				local function session(
					build: (Facet.Controls, Facet.Host) -> Facet.Child,
					prepare: ((GuiService, UserInputService, engineLib.Engine) -> ())?
				)
					local engine = engineLib.new()
					local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
					local gui = engine.new("GuiService")
					local input = engine.new("UserInputService")
					engine.environment.fakeOn(input, "GetFocusedTextBox", function()
						return nil
					end)
					engine.environment.fakeOn(input, "IsKeyDown", function()
						return false
					end)
					if prepare then
						prepare(gui, input, engine)
					end
					local UI = Facet.controls(runtime, {
						types = engine.types,
						guiService = gui,
						services = { GuiService = gui, UserInputService = input },
					})
					local Host = Facet.host(runtime)
					local stop, screen = Nodes.mount(runtime, function()
						return Host.ScreenGui { build(UI, Host) }
					end, engine.new("Folder"), "ScreenGui")
					return {
						engine = engine,
						runtime = runtime,
						gui = gui,
						input = input,
						screen = screen,
						find = function(name: string)
							return screen:FindFirstChild(name, true)
						end,
						stop = function()
							stop()
							runtime:dispose()
						end,
					}
				end

				local function press(engine: engineLib.Engine, node: TextButton)
					local Enum = engine.types.Enum
					Nodes.fire(node.InputBegan, {
						UserInputType = Enum.UserInputType.MouseButton1,
						KeyCode = Enum.KeyCode:FromValue(0),
					})
				end

				local function release(engine: engineLib.Engine, node: TextButton)
					local Enum = engine.types.Enum
					Nodes.fire(node.InputEnded, {
						UserInputType = Enum.UserInputType.MouseButton1,
						KeyCode = Enum.KeyCode:FromValue(0),
					})
				end

				verifyHarness:case("adds no pop scale without pop and does not re-kick pop on held repeats", {
					id = "native_motion_level::controls::adds no pop scale without pop and does not re-kick pop on held repeats",
					run = function()
						local activations = 0
						local w = session(function(UI: FacetControls, Host: RobloxHost)
							return Host.Frame {
								UI.Button "Plain" { label = "x", onActivate = function() end },
								UI.Button "Held" {
									label = "x",
									pop = true,
									repeatInterval = 0.1,
									onActivate = function()
										activations += 1
									end,
								},
							}
						end)
						Verify.expect((Nodes.as(w.find("Plain"), "TextButton"):FindFirstChild("Pop", true))):toBeNil()
						Verify.expect((Nodes.as(w.find("Plain"), "TextButton"):FindFirstChildWhichIsA("UIScale")))
							:toBeNil()
						local held = Nodes.as(w.find("Held"), "TextButton")
						local pop = Nodes.as(held:FindFirstChild("Pop", true), "UIScale")
						Verify.expect(pop.ClassName):toBe("UIScale")
						Verify.expect(pop.Scale):toBe(1)
						press(w.engine, held)
						w.engine.heartbeat:Fire(0.4)
						Verify.expect(activations):toBe(1)
						Verify.expect(pop.Scale):toBe(1)
						w.engine.heartbeat:Fire(0.1)
						Verify.expect(activations):toBe(2)
						Verify.expect(pop.Scale):toBe(1)
						w.engine.heartbeat:Fire(0.1)
						Verify.expect(activations):toBe(3)
						Verify.expect(pop.Scale):toBe(1)
						release(w.engine, held)
						Nodes.fire(held.Activated)
						Verify.expect(activations):toBe(3)
						Nodes.fire(held.Activated)
						Verify.expect(activations):toBe(4)
						w.engine.heartbeat:Fire(0.1)
						Verify.expect(pop.Scale):toBeGreaterThan(1)
						w.stop()
					end,
				})

				verifyHarness:case("a popping button lets the selection enter the step that its press opens", {
					id = "native_motion_level::controls::a popping button lets the selection enter the step that its press opens",
					run = function()
						for _, arrival in { "while the pop plays", "after the pop ends" } do
							local step, ready = Compose.cell(1), Compose.cell(false)
							local w = session(function(UI: FacetControls, Host: RobloxHost)
								return Host.Frame {
									UI.Button "Next" {
										label = "Next",
										pop = true,
										onActivate = function()
											step:set(2)
										end,
									},
									Compose.show(function(use: Facet.Use): boolean
										return use(step) == 2
									end, function()
										local group = Host.Frame "Step" {
											Interactable = ready,
											UI.Button "First" { label = "First" },
										}
										UI.focusSection(group, { focusOnAppear = true })
										return group
									end),
								}
							end)
							local button = Nodes.as(w.find("Next"), "TextButton")
							w.engine.environment.poke(button, "AbsoluteSize", w.engine.types.Vector2.new(120, 44))
							w.gui.SelectedObject = button
							Nodes.fire(button.Activated)
							for _ = 1, 3 do
								w.engine.heartbeat:Fire(1 / 60)
							end
							Verify.expect(button:FindFirstChild("FeedbackMask") ~= nil):toBe(true)
							Verify.expect(w.gui.SelectedObject == button):toBe(true)
							for _ = 1, if arrival == "after the pop ends" then 60 else 0 do
								w.engine.heartbeat:Fire(1 / 60)
							end
							Verify.expect(button:FindFirstChild("FeedbackMask") == nil)
								:toBe(arrival == "after the pop ends")
							ready:set(true)
							for _ = 1, 3 do
								w.engine.heartbeat:Fire(1 / 60)
							end
							Verify.expect(assert(w.gui.SelectedObject).Name):toBe("First")
							w.stop()
						end
					end,
				})

				verifyHarness:case("follows GuiService reduced motion for button pop, validation pulse and busy dots", {
					id = "native_motion_level::controls::follows GuiService reduced motion for button pop, validation pulse and busy dots",
					run = function()
						local function run(reduced: boolean)
							local value, number = Compose.cell("2"), Compose.cell(2)
							local w = session(function(UI: FacetControls, Host: RobloxHost)
								return Host.Frame {
									UI.Button "Pop" { label = "Pop", pop = true, onActivate = function() end },
									UI.Button "Busy" { label = "Save", busy = true },
									UI.TextInput "Field" {
										value = value,
										numericValue = number,
										presentation = "number" :: "number",
										min = 1,
										max = 10,
									},
								}
							end, function(gui, _, engine)
								engine.environment.poke(gui, "ReducedMotionEnabled", reduced)
							end)
							local button = Nodes.as(w.find("Pop"), "TextButton")
							Nodes.fire(button.Activated)
							local field = Nodes.as(w.find("Field"), "TextBox")
							field:CaptureFocus()
							field.Text = "1.2.3"
							field:ReleaseFocus(true)
							local dot =
								Nodes.as(Nodes.as(w.find("Busy"), "TextButton"):FindFirstChild("Dot1", true), "Frame")
							local before = dot.BackgroundTransparency
							w.engine.heartbeat:Fire(0.1)
							return {
								pop = Nodes.as(button:FindFirstChild("Pop", true), "UIScale").Scale,
								pulse = Nodes.as(field:FindFirstChild("ValidationPulse", true), "UIScale").Scale,
								dotBefore = before,
								dotAfter = dot.BackgroundTransparency,
								invalid = field:GetAttribute("invalid"),
								w = w,
							}
						end
						local full = run(false)
						Verify.expect(full.invalid):toBe(true)
						Verify.expect(full.pop):toBeGreaterThan(1)
						Verify.expect(full.pulse):toBeLessThan(1)
						Verify.expect(full.dotBefore > 0):toBe(true)
						Verify.expect(full.dotAfter ~= full.dotBefore):toBe(true)
						full.w.engine.environment.poke(full.w.gui, "ReducedMotionEnabled", true)
						Verify.expect(
							Nodes.as(Nodes.as(full.w.find("Pop"), "TextButton"):FindFirstChild("Pop", true), "UIScale").Scale
						):toBe(1)
						Verify.expect(
							Nodes.as(
								Nodes.as(full.w.find("Field"), "TextBox"):FindFirstChild("ValidationPulse", true),
								"UIScale"
							).Scale
						):toBe(1)
						Verify.expect(
							Nodes.as(Nodes.as(full.w.find("Busy"), "TextButton"):FindFirstChild("Dot1", true), "Frame").BackgroundTransparency
						):toBe(0)
						full.w.stop()
						local reduced = run(true)
						Verify.expect(reduced.invalid):toBe(true)
						Verify.expect(reduced.pop):toBe(1)
						Verify.expect(reduced.pulse):toBe(1)
						Verify.expect(reduced.dotBefore):toBe(0)
						Verify.expect(reduced.dotAfter):toBe(0)
						reduced.w.engine.environment.poke(reduced.w.gui, "ReducedMotionEnabled", false)
						Nodes.fire(Nodes.as(reduced.w.find("Pop"), "TextButton").Activated)
						reduced.w.engine.heartbeat:Fire(0.1)
						Verify.expect(
							Nodes.as(
								Nodes.as(reduced.w.find("Pop"), "TextButton"):FindFirstChild("Pop", true),
								"UIScale"
							).Scale
						):toBeGreaterThan(1)
						reduced.w.stop()
					end,
				})
			end)
		end)
	end)(verifyHarness)
end
