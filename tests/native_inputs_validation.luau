--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)

	local ComposeTypes = require("../src/vendor/compose/src/core")
	type Use = ComposeTypes.Use
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local fixtureTheme = require("./native_inputs_fixtures").fixtureTheme
	local engineLib = require("./lib/native_engine")
	local world = require("./native_inputs_fixtures").world
	local find = require("./native_inputs_fixtures").find
	local scenario = Cases.bdd(it, "native_inputs::native input controls::")

	scenario("shows numeric validation text with interruptible reduced-motion-aware feedback", function()
		local value, number, reduced = Compose.cell("2"), Compose.cell(2), Compose.cell(false)
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.TextInputNumberCellProps = {
				value = value,
				numericValue = number,
				presentation = "number",
				min = 1,
				max = 10,
			}
			return UI.TextInput(props)
		end, function()
			return {
				motionLevel = (Compose.formula(function(use: Use): "normal" | "limited" | "none"
					return if use(reduced) then "none" else "normal"
				end)),
			}
		end)
		engine.environment.poke(node, "TextBounds", engine.types.Vector2.new(20, 20))
		local label = Nodes.as(find(node, "ValidationMessage"), "TextLabel")
		engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(200, 18))
		Nodes.as(node, "TextBox"):CaptureFocus()
		Nodes.as(node, "TextBox").Text = "1.2.3"
		Nodes.as(node, "TextBox"):ReleaseFocus(true)
		expect(label.Text):toBe("Enter a valid number.")
		expect(label.Visible):toBe(true)
		expect(node.Size.Y.Offset >= 54):toBe(true)
		engine.heartbeat:Fire(0.08)
		expect(Nodes.as(find(node, "ValidationPulse"), "UIScale").Scale < 1):toBe(true)
		reduced:set(true)
		expect(Nodes.as(find(node, "ValidationPulse"), "UIScale").Scale):toBe(1)
		Nodes.as(node, "TextBox"):CaptureFocus()
		Nodes.as(node, "TextBox").Text = "3"
		Nodes.as(node, "TextBox"):ReleaseFocus(true)
		expect((number:peek())):toBe(3)
		expect(label.Visible):toBe(false)
		stop()
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
	end)

	scenario("reflects external invalid state and rejects malformed invalid and numeric declarations", function()
		local invalid, value = Compose.cell(false), Compose.cell("ready")
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.TextInputCellProps = { value = value, invalid = invalid }
			return UI.TextInput(props)
		end)
		invalid:set(true)
		expect(Nodes.as(find(node, "ValidationMessage"), "TextLabel").Visible):toBe(true)
		invalid:set(false)
		expect(Nodes.as(find(node, "ValidationMessage"), "TextLabel").Visible):toBe(false)
		stop()
		expect(function()
			world(function(UI: FacetControls)
				local construct = UI.TextInput
				return Nodes.invoke(construct, { value = value, invalid = true })
			end)
		end):toThrow()
		expect(function()
			world(function(UI: FacetControls)
				local construct = UI.TextInput
				return Nodes.invoke(construct, { value = value, presentation = "number" })
			end)
		end):toThrow()
	end)

	scenario("honors every clear-button mode and ends disabled edits without a commit", function()
		for _, mode in
			typed<<{ "always" | "never" | "unlessEditing" | "whileEditing" }>>({
				"never",
				"always",
				"whileEditing",
				"unlessEditing",
			})
		do
			local value, enabled, commits = Compose.cell("text"), Compose.cell(true), 0
			local node, stop = world(function(UI: FacetControls)
				local props: InputProps.TextInputCellProps = {
					value = value,
					enabled = enabled,
					clearButtonMode = mode,
					onCommit = function()
						commits += 1
					end,
				}
				return UI.TextInput(props)
			end)
			local clear = Nodes.maybe(find(node, "Clear"), "TextButton")
			if mode == "never" then
				expect(clear):toBe(nil)
			else
				expect(assert(clear).Visible):toBe(mode ~= "whileEditing")
			end
			Nodes.as(node, "TextBox"):CaptureFocus()
			if clear then
				expect(clear.Visible):toBe(mode ~= "unlessEditing")
			end
			expect(Nodes.as(find(assert(node.Parent), "FacetTextEditing"), "InputContext").Enabled):toBe(true)
			enabled:set(false)
			expect((Nodes.as(node, "TextBox"):IsFocused())):toBe(false)
			expect(node.Selectable):toBe(false)
			expect(Nodes.as(find(assert(node.Parent), "FacetTextEditing"), "InputContext").Enabled):toBe(false)
			expect(commits):toBe(0)
			if clear then
				expect(clear.Visible):toBe(false)
			end
			stop()
		end
	end)

	scenario("removes keyed chips toward the next then previous native target and caller fallback", function()
		local items = Compose.cell({ "A", "B", "C" })
		local gui: GuiService
		local fallback: TextButton
		local node, stop = world(function(UI: FacetControls, engine, runtime)
			fallback = Facet.host(runtime).TextButton({}, "Fallback")
			return Facet.host(runtime).Frame({
				fallback,
				Compose.keyed({
					from = items,
					render = function(current, index): GuiObject
						local id = current:peek()
						local props: InputProps.ChipRemovableProps = {
							Name = id,
							label = id,
							LayoutOrder = index,
							removeFocusFallback = Nodes.as(fallback, "GuiObject"),
							onRemove = function()
								items:update(function(before)
									local after = {}
									for _, value in before do
										if value ~= id then
											table.insert(after, value)
										end
									end
									return after
								end)
							end,
						}
						return UI.Chip(props)
					end,
				}),
			})
		end, function(engine)
			gui = engine.new("GuiService")
			return { services = { GuiService = gui } }
		end)
		local function remove(id: string)
			local target = Nodes.as(find(node, id), "TextButton")
			gui.SelectedObject = target
			Nodes.fire(target.Activated)
		end
		remove("B")
		expect(gui.SelectedObject):toBe(find(node, "C"))
		remove("C")
		expect(gui.SelectedObject):toBe(find(node, "A"))
		remove("A")
		expect(gui.SelectedObject):toBe(fallback)
		stop()
	end)

	scenario("does not steal focus after a delayed chip removal request", function()
		local show = Compose.cell(true)
		local gui: GuiService
		local fallback: TextButton
		local other: TextButton
		local node, stop = world(function(UI: FacetControls, engine, runtime)
			fallback = Facet.host(runtime).TextButton({}, "Fallback")
			other = Facet.host(runtime).TextButton({}, "Other")
			return Facet.host(runtime).Frame({
				fallback,
				other,
				Compose.show(show, function()
					local props: InputProps.ChipRemovableProps = {
						label = "Delayed",
						removeFocusFallback = Nodes.as(fallback, "GuiObject"),
						onRemove = function() end,
					}
					return UI.Chip "Delayed"(props)
				end),
			})
		end, function(engine)
			gui = engine.new("GuiService")
			return { services = { GuiService = gui } }
		end)
		local remove = Nodes.as(find(node, "Delayed"), "TextButton")
		gui.SelectedObject = remove
		Nodes.fire(remove.Activated)
		expect(gui.SelectedObject):toBe(remove)
		gui.SelectedObject = other
		show:set(false)
		expect(gui.SelectedObject):toBe(other)
		stop()
	end)

	scenario("keeps mixed checkbox geometry live and validates presentation-specific options", function()
		local value, mixed = Compose.cell(false), Compose.cell(true)
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.ToggleCellProps = {
				value = value,
				mixed = mixed,
				presentation = "checkbox",
				indicatorPosition = "trailing",
				row = { title = "Mode", description = "Use the current setting" },
			}
			return UI.Toggle(props)
		end)
		expect(Nodes.as(find(node, "Mark"), "Frame").Size.Y.Offset):toBe(4)
		expect(Nodes.as(find(node, "Mark"), "Frame").Visible):toBe(true)
		expect(Nodes.as(find(node, "Check"), "ImageLabel").Visible):toBe(false)
		mixed:set(false)
		expect(Nodes.as(find(node, "Mark"), "Frame").Visible):toBe(false)
		expect(Nodes.as(find(node, "Check"), "ImageLabel").Visible):toBe(false)
		value:set(true)
		expect(Nodes.as(find(node, "Mark"), "Frame").Visible):toBe(false)
		expect(Nodes.as(find(node, "Check"), "ImageLabel").Visible):toBe(true)
		stop()
		expect(function()
			world(function(UI: FacetControls)
				local props: InputProps.ToggleCellProps = { value = value, mixed = mixed, presentation = "switch" }
				return UI.Toggle(props)
			end)
		end):toThrow()
	end)

	scenario(
		"a switch knob glides between its ends, reverses mid-flight without a jump, and lands at once under none",
		function()
			local value = Compose.cell(false)
			local node, stop, engine = world(function(UI: FacetControls)
				local props: InputProps.ToggleCellProps = { label = "Music", value = value, presentation = "switch" }
				return UI.Toggle(props)
			end)
			local mark = Nodes.as(find(node, "Mark"), "Frame")
			expect(mark.Position.X.Scale):toBeCloseTo(0.3, 1e-3)
			value:set(true)
			engine.heartbeat:Fire(1 / 60)
			local first = mark.Position.X.Scale
			expect(first > 0.3 and first < 0.7):toBe(true)
			engine.heartbeat:Fire(1 / 60)
			engine.heartbeat:Fire(1 / 60)
			local before = mark.Position.X.Scale
			value:set(false)
			engine.heartbeat:Fire(1 / 60)
			expect(math.abs(mark.Position.X.Scale - before) < 0.1):toBe(true)
			for _ = 1, 60 do
				engine.heartbeat:Fire(1 / 60)
			end
			expect(mark.Position.X.Scale):toBeCloseTo(0.3, 1e-3)
			value:set(true)
			for _ = 1, 60 do
				engine.heartbeat:Fire(1 / 60)
			end
			expect(mark.Position.X.Scale):toBeCloseTo(0.7, 1e-3)
			expect((engineLib.connections(engine.heartbeat))):toBe(0)
			stop()
			local snapped = Compose.cell(false)
			local snapNode, stopSnap = world(function(UI: FacetControls)
				local props: InputProps.ToggleCellProps = { label = "Music", value = snapped, presentation = "switch" }
				return UI.Toggle(props)
			end, function()
				return { motionLevel = "none" }
			end)
			snapped:set(true)
			expect(Nodes.as(find(snapNode, "Mark"), "Frame").Position.X.Scale):toBeCloseTo(0.7, 1e-3)
			stopSnap()
		end
	)

	scenario("maps the named feedback kinds onto pooled engine haptic effects", function()
		local kind = Compose.cell<<"error" | "impact" | "selection" | "success" | "warning" | boolean>>("error")
		local UIref: FacetControls
		local waveforms: { [unknown]: { FloatCurveKey } } = {}
		local node, stop, engine = world(function(UI: FacetControls, _, runtime)
			UIref = UI
			return Facet.host(runtime).Frame({
				UI.Button "Saved" { label = "Save", haptic = "success" },
				UI.Button "Again" { label = "Save", haptic = "success" },
				UI.Button "Careful" { label = "Sell", haptic = "warning" },
				UI.Button "Live" { label = "Try", haptic = kind },
				UI.Button "Plain" { label = "Go", haptic = true },
				UI.Toggle "Sound" { value = Compose.cell(true), label = "Sound" },
			})
		end, function(engine)
			engine.environment.onCreate(function(effect)
				if effect:IsA("HapticEffect") then
					engine.environment.fakeOn(effect, "SetWaveformKeys", function(_, keys: { FloatCurveKey })
						waveforms[effect] = keys
					end)
				end
			end)
			return { pressHaptic = "selection" }
		end)
		local E = engine.types.Enum
		local saved = Nodes.as(find(node, "Saved"), "TextButton").PressHapticEffect
		local plays = 0
		engine.environment.fakeOn(saved, "Play", function()
			plays += 1
		end)
		expect(saved.ClassName):toBe("HapticEffect")
		expect(saved.Type):toBe(E.HapticEffectType.UINotification)
		expect(Nodes.as(find(node, "Again"), "TextButton").PressHapticEffect):toBe(saved)
		local warning = Nodes.as(find(node, "Careful"), "TextButton").PressHapticEffect
		expect(warning.Type):toBe(E.HapticEffectType.Custom)
		expect(#waveforms[warning] >= 4):toBe(true)
		for _, key in waveforms[warning] do
			expect(key.Value == 0 or key.Value >= 0.3):toBe(true)
		end
		local live = Nodes.as(find(node, "Live"), "TextButton")
		expect(live.PressHapticEffect.Type):toBe(E.HapticEffectType.Custom)
		expect(live.PressHapticEffect == warning):toBe(false)
		kind:set("impact")
		expect(live.PressHapticEffect.Type):toBe(E.HapticEffectType.GameplayCollision)
		kind:set(false)
		expect(live.PressHapticEffect):toBe(nil)
		expect(Nodes.as(find(node, "Plain"), "TextButton").PressHapticEffect.Type):toBe(E.HapticEffectType.UIClick)
		expect(Nodes.as(find(node, "Sound"), "TextButton").PressHapticEffect):toBe(
			Nodes.as(find(node, "Plain"), "TextButton").PressHapticEffect
		)
		UIref.feedback("success")
		expect(plays):toBe(1)
		expect(function()
			Nodes.invoke(UIref.feedback, "boom")
		end):toThrow()
		expect(function()
			world(function(UI: FacetControls)
				return Nodes.invoke(UI.Button, { label = "Bad", haptic = "boom" })
			end)
		end):toThrow()
		stop()
		node, stop = world(function(UI: FacetControls)
			return UI.Button "Bare" { label = "Go", haptic = true }
		end)
		expect(Nodes.as(node, "TextButton").PressHapticEffect):toBe(nil)
		stop()
	end)

	scenario("puts the icon of a slider row on the title line and the track on its own line", function()
		local volume = Compose.cell(0.5)
		local node, stop = world(function(UI: FacetControls)
			return UI.Slider "Volume" { row = { title = "Volume", icon = "volume" }, value = volume }
		end)
		local header = Nodes.as(find(node, "Header"), "Frame")
		local icon = Nodes.as(find(header, "LeadingIcon"), "ImageLabel")
		expect(icon.Parent):toBe(header)
		expect(header:FindFirstChild("Title") ~= nil):toBe(true)
		local captions = assert(header.Parent)
		expect(captions.Name):toBe("Captions")
		expect((assert(captions.Parent):FindFirstChild("LeadingIcon"))):toBe(nil)
		expect(Nodes.as(find(node, "Track"), "Frame"):IsDescendantOf(captions)):toBe(true)
		expect(Nodes.as(find(node, "Track"), "Frame"):IsDescendantOf(header)):toBe(false)
		stop()
	end)

	scenario("plays the press haptic once for each slider detent and never for a continuous slider", function()
		local stepped, continuous, plays = Compose.cell(25), Compose.cell(0.5), 0
		local effect: HapticEffect
		local node, stop, engine = world(function(UI: FacetControls, _, runtime)
			return Facet.host(runtime).Frame({
				UI.Slider "Stepped" { value = stepped, min = 0, max = 100, step = 25 },
				UI.Slider "Continuous" { value = continuous },
			})
		end, function(engine)
			effect = engine.new("HapticEffect")
			engine.environment.fakeOn(VerifyRoblox.assertInstance(effect), "Play", function()
				plays += 1
			end)
			return { pressHaptic = effect }
		end)
		local V = engine.types.Vector2
		local track, drag =
			Nodes.as(find(Nodes.as(find(node, "Stepped"), "Frame"), "Track"), "Frame"),
			Nodes.as(find(Nodes.as(find(node, "Stepped"), "Frame"), "Drag"), "UIDragDetector")
		engine.environment.poke(track, "AbsoluteSize", V.new(200, 44))
		engine.environment.poke(track, "AbsolutePosition", V.new(0, 0))
		Nodes.fire(drag.DragStart, V.new(50, 0))
		expect((stepped:peek())):toBe(25)
		expect(plays):toBe(0)
		for x = 51, 150 do
			Nodes.fire(drag.DragContinue, V.new(x, 0))
		end
		expect((stepped:peek())):toBe(75)
		expect(plays):toBe(2)
		Nodes.fire(drag.DragEnd)
		local free, freeDrag =
			Nodes.as(find(Nodes.as(find(node, "Continuous"), "Frame"), "Track"), "Frame"),
			Nodes.as(find(Nodes.as(find(node, "Continuous"), "Frame"), "Drag"), "UIDragDetector")
		engine.environment.poke(free, "AbsoluteSize", V.new(200, 44))
		engine.environment.poke(free, "AbsolutePosition", V.new(0, 0))
		Nodes.fire(freeDrag.DragStart, V.new(10, 0))
		for x = 11, 190 do
			Nodes.fire(freeDrag.DragContinue, V.new(x, 0))
		end
		Nodes.fire(freeDrag.DragEnd)
		expect(continuous:peek() > 0.9):toBe(true)
		expect(plays):toBe(2)
		stop()
	end)

	scenario("mirrors native caption alignment and typography without a text geometry solver", function()
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button { label = "Centered" }
		end, function()
			return {
				theme = fixtureTheme({
					identity = { id = "native-input-fixture" },
					chrome = { control = { kind = "nineSlice", asset = "control" } },
					assets = { control = { content = "rbxassetid://123" } },
				}),
			}
		end)
		local caption = Nodes.as(find(node, "Label"), "TextLabel")
		expect(caption.TextXAlignment):toBe(Nodes.as(node, "TextButton").TextXAlignment)
		expect(caption.TextYAlignment):toBe(Nodes.as(node, "TextButton").TextYAlignment)
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(67, 44))
		engine.environment.poke(assert(assert(caption.Parent).Parent), "AbsoluteSize", engine.types.Vector2.new(1, 1))
		expect(Nodes.as(caption.Parent, "Frame").Size):toBe(engine.types.UDim2.fromOffset(67, 44))
		expect(Nodes.as(assert(caption.Parent).Parent, "Frame").Size):toBe(engine.types.UDim2.fromOffset(1, 1))
		expect(Nodes.as(assert(caption.Parent).Parent, "Frame").AutomaticSize):toBe(
			engine.types.Enum.AutomaticSize.None
		)
		Nodes.as(node, "TextButton").TextSize = 44
		Nodes.as(node, "TextButton").TextXAlignment = engine.types.Enum.TextXAlignment.Right
		expect(caption.TextSize):toBe(44)
		expect(caption.TextXAlignment):toBe(engine.types.Enum.TextXAlignment.Right)
		expect(node.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.XY)
		stop()
	end)

	scenario("bounds a button to a reactive authored width", function()
		local width = Compose.cell(103)
		local node, stop, engine = world(function(UI: FacetControls, host)
			return UI.Button {
				label = "Boost Board",
				Size = function(use)
					return host.types.UDim2.fromOffset(use(width), 0)
				end,
			}
		end)
		expect(node.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
		expect(Nodes.as(node, "TextButton").TextWrapped):toBe(true)
		expect(node.Size.X.Offset):toBe(103)
		width:set(0)
		expect(node.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.XY)
		expect(Nodes.as(node, "TextButton").TextWrapped):toBe(false)
		width:set(120)
		expect(node.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
		stop()
	end)
end
