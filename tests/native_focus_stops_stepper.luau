--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type Attributes = typeof(require("@repo/tools/typecheck/aliases").Attributes)
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local engineLib = require("./lib/native_engine")
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_focus_stops_fixtures").setup
	local case = Cases.bdd(it, "native_focus_stops::an adjustable claims its axis on its own stop only::")
	local function pair(
		w: { read engine: engineLib.Engine, read find: (string, Instance?) -> Instance? }
	): (Frame, Frame)
		local V = w.engine.types.Vector2
		local a, b = Nodes.as(w.find("A"), "Frame"), Nodes.as(w.find("B"), "Frame")
		w.engine.environment.poke(FixtureRoblox.assertInstance(a), "AbsolutePosition", V.new(0, 0))
		w.engine.environment.poke(FixtureRoblox.assertInstance(a), "AbsoluteSize", V.new(200, 44))
		w.engine.environment.poke(FixtureRoblox.assertInstance(b), "AbsolutePosition", V.new(220, 0))
		w.engine.environment.poke(FixtureRoblox.assertInstance(b), "AbsoluteSize", V.new(200, 44))
		return a, b
	end

	case("a selected child of a Stepper does not pin its own links", function()
		local value = Compose.cell(6)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame { UI.Stepper "Volume" { value = value, max = 10 } }
		end)
		local stepper = Nodes.as(w.find("Volume"), "Frame")
		expect((stepper:HasTag("facet-adjustable"))):toBe(true)
		local plus = Nodes.as(w.find("Increase", stepper), "TextButton")
		w.gui.SelectedObject = plus
		expect(plus.NextSelectionLeft):toBe(nil)
		expect(plus.NextSelectionRight):toBe(nil)
		w.press("DPadLeft")
		expect((value:peek())):toBe(6)
		w.stop()
	end)

	case("at a limit the stop frees that direction for the engine; a held press stops at the limit", function()
		local left, right = Compose.cell(8), Compose.cell(3)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				UI.Stepper "A" { value = left, max = 10 },
				UI.Stepper "B" { value = right, max = 10 },
			}
		end)
		local V = w.engine.types.Vector2
		local a, b = Nodes.as(w.find("A"), "Frame"), Nodes.as(w.find("B"), "Frame")
		w.engine.environment.poke(FixtureRoblox.assertInstance(a), "AbsolutePosition", V.new(0, 0))
		w.engine.environment.poke(FixtureRoblox.assertInstance(a), "AbsoluteSize", V.new(200, 44))
		w.engine.environment.poke(FixtureRoblox.assertInstance(b), "AbsolutePosition", V.new(220, 0))
		w.engine.environment.poke(FixtureRoblox.assertInstance(b), "AbsoluteSize", V.new(200, 44))
		w.gui.SelectedObject = a
		w.stick(1, 0)
		expect((left:peek())):toBe(9)
		for _ = 1, 6 do
			w.engine.heartbeat:Fire(0.41)
		end
		expect((left:peek())):toBe(10)
		expect(w.gui.SelectedObject):toBe(a)
		w.stickEnded()
		expect(a.NextSelectionRight):toBe(nil)
		expect(a.NextSelectionLeft):toBe(a)
		w.press("DPadRight")
		expect((left:peek())):toBe(10)
		w.gui.SelectedObject = b
		expect(b.NextSelectionLeft):toBe(b)
		expect(b.NextSelectionRight):toBe(b)
		w.press("DPadLeft")
		w.press("DPadLeft")
		w.press("DPadLeft")
		expect((right:peek())):toBe(0)
		expect(w.gui.SelectedObject):toBe(b)
		expect(b.NextSelectionLeft):toBe(nil)
		expect(b.NextSelectionRight):toBe(b)
		w.stop()
	end)

	case("R1 and Period at the maximum keep the selection and the value; only a direction passes on", function()
		local left, right = Compose.cell(10), Compose.cell(3)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				UI.Stepper "A" { value = left, max = 10 },
				UI.Stepper "B" { value = right, max = 10 },
			}
		end)
		local a = pair(w)
		w.gui.SelectedObject = a
		expect((w.action("Increase"))):toBe(true)
		expect(w.gui.SelectedObject):toBe(a)
		expect((left:peek())):toBe(10)
		expect((right:peek())):toBe(3)
		w.stop()
	end)

	case("at a limit the stop keeps the game's own NextSelection link, so the engine moves the selection", function()
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				UI.Stepper "A" { value = Compose.cell(10), max = 10 },
				UI.Stepper "B" { value = Compose.cell(3), max = 10 },
				UI.Button "C" { label = "C" },
			}
		end)
		local a = pair(w)
		local c = Nodes.as(w.find("C"), "TextButton")
		w.engine.environment.poke(
			FixtureRoblox.assertInstance(c),
			"AbsolutePosition",
			w.engine.types.Vector2.new(0, 300)
		)
		w.engine.environment.poke(FixtureRoblox.assertInstance(c), "AbsoluteSize", w.engine.types.Vector2.new(200, 44))
		a.NextSelectionRight = c
		w.gui.SelectedObject = a
		expect(a.NextSelectionRight):toBe(c)
		expect(a.NextSelectionLeft):toBe(a)
		w.press("DPadRight")
		expect(a.NextSelectionRight):toBe(c)
		w.stop()
	end)

	case("the D-pad moves through a collection row instead of adjusting a control in it", function()
		local inside, outside = Compose.cell(3), Compose.cell(3)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame "Holder" {
				Host.Frame "Row" {
					Attributes = typed<<Attributes>>({ FacetCollectionRow = true }),
					UI.Rating "Stars" {
						value = inside,
						onChange = function(value: number)
							inside:set(value)
						end,
					},
				},
				UI.Stepper "Loose" { value = outside, max = 10 },
			}
		end)
		w.gui.SelectedObject = Nodes.as(w.find("Stars"), "TextButton")
		w.press("DPadRight")
		expect((inside:peek())):toBe(3)
		w.gui.SelectedObject = Nodes.as(w.find("Loose"), "Frame")
		w.press("DPadRight")
		expect((outside:peek())):toBe(4)
		w.stop()
	end)

	case("the stick, like the D-pad, leaves a stop under a non-interactable ancestor alone", function()
		local value = Compose.cell(3)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame "Holder" { UI.Stepper "A" { value = value, max = 10 } }
		end)
		w.gui.SelectedObject = Nodes.as(w.find("A"), "Frame")
		Nodes.as(w.find("Holder"), "Frame").Interactable = false
		w.press("DPadRight")
		w.stick(1, 0)
		expect((value:peek())):toBe(3)
		w.stop()
	end)

	case("a press whose release was lost does not block the D-pad after the action switches off and on", function()
		local value = Compose.cell(3)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame "Holder" { UI.Stepper "A" { value = value, max = 10 } }
		end)
		w.gui.SelectedObject = Nodes.as(w.find("A"), "Frame")
		expect((w.action("IncreaseArrow"))):toBe(true)
		expect((value:peek())):toBe(4)
		Nodes.as(w.find("Holder"), "Frame").Interactable = false
		Nodes.as(w.find("Holder"), "Frame").Interactable = true
		w.press("DPadRight")
		expect((value:peek())):toBe(5)
		w.stop()
	end)

	case("only a navigation gamepad's stick adjusts the selection", function()
		local value = Compose.cell(3)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame { UI.Stepper "A" { value = value, max = 10 } }
		end)
		local E = w.engine.types.Enum
		local function push(pad: Enum.UserInputType, x: number)
			Nodes.fire(w.input.InputChanged, {
				KeyCode = E.KeyCode.Thumbstick1,
				UserInputType = pad,
				Position = w.engine.types.Vector3.new(x, 0, 0),
			}, true)
		end
		w.gui.SelectedObject = Nodes.as(w.find("A"), "Frame")
		push(E.UserInputType.Gamepad2, 1)
		expect((value:peek())):toBe(3)
		w.stick(1, 0)
		expect((value:peek())):toBe(4)
		w.stickEnded()
		w.engine.environment.fakeOn(w.input, "GetNavigationGamepads", function()
			return { E.UserInputType.Gamepad2 }
		end)
		w.stick(1, 0)
		expect((value:peek())):toBe(4)
		push(E.UserInputType.Gamepad2, 0)
		push(E.UserInputType.Gamepad2, 1)
		expect((value:peek())):toBe(5)
		push(E.UserInputType.Gamepad2, 0)
		w.engine.environment.fakeOn(w.input, "GetNavigationGamepads", function()
			return {}
		end)
		w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
			return E.UserInputType.Gamepad2
		end)
		push(E.UserInputType.Gamepad2, 1)
		expect((value:peek())):toBe(6)
		w.stop()
	end)

	case("at the minimum Left changes nothing and is free for the engine; Right stays on the axis", function()
		local value = Compose.cell(0)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame { UI.Stepper "Volume" { value = value, max = 10 } }
		end)
		local stepper = Nodes.as(w.find("Volume"), "Frame")
		w.gui.SelectedObject = stepper
		expect(stepper.NextSelectionLeft):toBe(nil)
		expect(stepper.NextSelectionRight):toBe(stepper)
		expect(stepper.NextSelectionUp):toBe(nil)
		w.press("DPadLeft")
		expect((value:peek())):toBe(0)
		w.press("DPadRight")
		expect((value:peek())):toBe(1)
		expect(stepper.NextSelectionLeft):toBe(stepper)
		w.gui.SelectedObject = nil
		expect(stepper.NextSelectionLeft):toBe(nil)
		w.stop()
	end)

	case("the stick adjusts on the control's axis and repeats only while held", function()
		local value = Compose.cell(5)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame { UI.Stepper "Volume" { value = value, max = 10 } }
		end)
		w.gui.SelectedObject = Nodes.as(w.find("Volume"), "Frame")
		w.stick(-0.9, 0.1)
		expect((value:peek())):toBe(4)
		w.stick(-0.95, 0)
		expect((value:peek())):toBe(4)
		w.stick(0, 0)
		w.stick(0.2, 0.9)
		expect((value:peek())):toBe(4)
		w.stick(0.8, 0)
		expect((value:peek())):toBe(5)
		expect(engineLib.connections(w.engine.heartbeat) > 0):toBe(true)
		w.stick(0, 0)
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		w.stop()
	end)

	case("a vertical adjustable takes the stick's Y axis", function()
		local value = Compose.cell(50)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				UI.Slider "Rear" { value = value, min = 0, max = 100, step = 10, axis = "y" },
			}
		end)
		w.gui.SelectedObject = Nodes.as(w.find("Rear"), "Frame")
		w.stick(0, 0.9)
		expect((value:peek())):toBe(60)
		w.stop()
	end)

	case("a held push that wobbles around half-way steps once, then repeats on the repeat timer", function()
		local value = Compose.cell(5)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame { UI.Stepper "Volume" { value = value, max = 20 } }
		end)
		w.gui.SelectedObject = Nodes.as(w.find("Volume"), "Frame")
		for _, x in { 0.51, 0.49, 0.51, 0.45, 0.52, 0.4, 0.51 } do
			w.stick(x, 0.01)
		end
		expect((value:peek())):toBe(6)
		w.engine.heartbeat:Fire(0.41)
		expect((value:peek())):toBe(7)
		w.stick(0.3, 0)
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		for _, push in { { 0.6, 0.59 }, { 0.59, 0.6 }, { 0.6, 0.59 }, { 0.62, 0.6 } } do
			w.stick(push[1], push[2])
		end
		expect((value:peek())):toBe(7)
		w.stick(0, 0)
		w.stick(-0.9, 0)
		expect((value:peek())):toBe(6)
		w.stop()
	end)

	case("a stick already pushed when the selection lands waits for a release first", function()
		local value = Compose.cell(5)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame { UI.Stepper "Volume" { value = value, max = 20 } }
		end)
		local E = w.engine.types.Enum
		w.engine.environment.fakeOn(w.input, "GetGamepadState", function()
			return { { KeyCode = E.KeyCode.Thumbstick1, Position = w.engine.types.Vector3.new(0.9, 0, 0) } }
		end)
		w.gui.SelectedObject = Nodes.as(w.find("Volume"), "Frame")
		w.stick(0.9, 0)
		w.stick(0.8, 0)
		expect((value:peek())):toBe(5)
		w.stick(0, 0)
		w.stick(0.9, 0)
		expect((value:peek())):toBe(6)
		w.stop()
	end)

	case("a stick that arrived mostly across the axis adjusts once it rolls onto the axis, without centring", function()
		local value = Compose.cell(5)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame { UI.Stepper "Volume" { value = value, max = 20 } }
		end)
		local E = w.engine.types.Enum
		w.engine.environment.fakeOn(w.input, "GetGamepadState", function()
			return { { KeyCode = E.KeyCode.Thumbstick1, Position = w.engine.types.Vector3.new(0.4, 0.9, 0) } }
		end)
		w.gui.SelectedObject = Nodes.as(w.find("Volume"), "Frame")
		for _, push in { { 0.4, 0.9 }, { 0.7, 0.6 }, { 0.95, 0.1 } } do
			w.stick(push[1], push[2])
		end
		expect((value:peek())):toBe(6)
		w.stop()
	end)

	case("a busy UI.adjustable keeps its stop and ignores presses until it is idle", function()
		local steps, busy = {}, Compose.cell(false)
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			local dial = Host.Frame { Name = "Dial" }
			UI.adjustable(dial, {
				busy = busy,
				onAdjust = function(direction)
					table.insert(steps, direction)
				end,
			})
			return dial
		end)
		local dial = Nodes.as(w.find("Dial"), "Frame")
		w.gui.SelectedObject = dial
		busy:set(true)
		expect(`{dial.Selectable} {dial:GetAttribute("disabled")}`):toBe("true false")
		w.press("DPadRight")
		expect(#steps):toBe(0)
		busy:set(false)
		w.press("DPadRight")
		expect(steps):toEqual({ 1 })
		w.stop()
	end)

	case(
		"the stick is read from UserInputService: no input context, other sticks and unselected stops ignored",
		function()
			local value = Compose.cell(5)
			local w = setup(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame { UI.Stepper "Volume" { value = value, max = 10 } }
			end)
			w.stick(-1, 0)
			w.stickEnded()
			expect((value:peek())):toBe(5)
			w.gui.SelectedObject = Nodes.as(w.find("Volume"), "Frame")
			expect((w.find("FacetStickAdjust", w.parent))):toBe(nil)
			w.stick(-1, 0, "Thumbstick2")
			expect((value:peek())):toBe(5)
			w.stick(-1, 0)
			expect((value:peek())):toBe(4)
			w.stickEnded()
			expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
			w.stick(-1, 0)
			expect((value:peek())):toBe(3)
			w.stop()
		end
	)

	case("a row swipe ends without opening its tray when the detector switches off mid-drag", function()
		local w = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.RowActions {
				content = Nodes.as(Host.TextLabel { Text = "Row" }, "GuiObject"),
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Save",
						label = "Save",
						onActivate = function() end,
					}),
				},
			}
		end)
		local E, V = w.engine.types.Enum, w.engine.types.Vector2
		w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
		w.engine.environment.poke(w.screen:GetChildren()[1], "AbsoluteSize", V.new(400, 44))
		local detector = assert(
			Nodes.as(w.screen:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
		)
		Nodes.fire(detector.DragStart, V.new(300, 10))
		Nodes.fire(detector.DragContinue, V.new(100, 10))
		w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Gamepad)
		Nodes.fire(detector.DragEnd)
		expect(Nodes.as(w.find("DismissTray"), "TextButton").Visible):toBe(false)
		w.stop()
	end)
end
