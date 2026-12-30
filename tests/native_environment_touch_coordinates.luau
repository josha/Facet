--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local nativeDrag = require("./lib/native_drag")
	local pointerInput = require("./lib/pointer_input")
	local activation = require("../src/ui/activation")
	local Facet = require("../src")
	local world = require("./native_environment_fixtures").world
	local owned = require("./native_environment_fixtures").owned
	local case = Cases.harness(verifyHarness, "native_environment::draggable and dropTarget::")
	local stage = require("./native_environment_drag_fixtures").stage
	local pointer = require("./native_environment_drag_fixtures").pointer
	local press = require("./native_environment_drag_fixtures").press

	case("uses the same touch coordinates at long press and movement", function()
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
	end)

	case("picks up a source that is not Active from the screen's long press", function()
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
			w.engine.environment.fire(w.input, "TouchLongPress", { V2.new(10, 20) }, w.Enum.UserInputState.Begin, false)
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
	end)

	case("starts immediate touch pickup after travel and preserves scrolling on the other axis", function()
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
				w.UI.draggable(card, { payload = 1, touchPickup = "immediate", touchDragAxis = "X", armOnTap = true })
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
	end)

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
				Verify.expect(math.abs(left - (20 - 50 * (scale - 1) + (if kind == "Touch" then 0 else 10))) < 0.001)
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

	case("picks a source up after a pointer travels, shows a ghost and drops on the target under it", function()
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
		Verify.expect((table.concat(log, "; "))):toBe("enter sponsor; drop sponsor Open pointer; leave sponsor")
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
	end)

	case(
		"a press on the source releases a mark an earlier press left, even when its object already reads End",
		function()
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
		end
	)

	case("preserves detector GUI coordinates with a top bar before selecting a nested target", function()
		local w, screen, card, open, _, log, stop = stage()
		local V2 = w.engine.types.Vector2
		w.engine.environment.fakeOn(w.gui, "GetGuiInset", function()
			return V2.new(0, 58), V2.zero
		end)
		local outer, inner = w.engine.new("ScrollingFrame"), w.engine.new("ScrollingFrame")
		outer.Parent, inner.Parent, open.Parent = screen, outer, inner
		for _, node in { outer, inner } do
			w.engine.environment.poke(FixtureRoblox.assertInstance(node), "AbsolutePosition", V2.zero)
			w.engine.environment.poke(FixtureRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(300, 300))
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
	end)

	case("keeps the original mouse and touch pickup point as the preview moves", function()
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
			Verify.expect(math.abs(ghost.Position.X.Offset - ghost.AnchorPoint.X * ghost.Size.X.Offset - 15) < 0.0001)
				:toBe(true)
			stop()
			w.stop()
		end
	end)

	case("arms from the keyboard or pad, drops on the selected target and cancels with B", function()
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
	end)

	case("arms a Facet Button source and drops on a Facet Button target through their own activation", function()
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
			Nodes.as(root:FindFirstChild("Card"), "TextButton"), Nodes.as(root:FindFirstChild("Slot"), "TextButton")

		local pad = { UserInputType = w.Enum.UserInputType.Gamepad1, KeyCode = w.Enum.KeyCode.ButtonA }
		Nodes.fire(card.Activated, pad)
		Verify.expect((card:GetAttribute("FacetDragHeld"))):toBe(true)
		Nodes.fire(slot.Activated, pad)
		Verify.expect((table.concat(log, ";"))):toBe("card armed")
		Nodes.fire(card.Activated, { UserInputType = w.Enum.UserInputType.MouseButton1 })
		Verify.expect((card:GetAttribute("FacetDragHeld"))):toBeNil()
		stop()
		w.stop()
	end)
end
