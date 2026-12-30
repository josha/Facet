--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local nativeDrag = require("./lib/native_drag")
	local pointerInput = require("./lib/pointer_input")
	local Facet = require("../src")
	local Compose = require("./native_environment_fixtures").Compose
	local world = require("./native_environment_fixtures").world
	local case = Cases.harness(verifyHarness, "native_environment::draggable and dropTarget::")
	local stage = require("./native_environment_drag_fixtures").stage
	local pointer = require("./native_environment_drag_fixtures").pointer

	case("an armOnTap tap runs the source's own activation first, then arms; a mouse click only activates", function()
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
	end)

	case("an armOnTap source hidden by its own activation does not arm", function()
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
	end)

	case(
		"an armOnTap tap whose source InputEnded never comes arms on the next frame, once, and a source disabled before then arms and ends as on main",
		function()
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
				Verify.expect(`{variant}: {table.concat(log, "; ")}`)
					:toBe(if variant == "withEnded" then "withEnded: ACT Card; START armed" else `{variant}: ACT Card`)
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
		end
	)

	case("an armOnTap source disabled by its own activation still arms, then its session ends", function()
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
	end)

	case(
		"leaves a moving finger to the scroller and picks up on the engine's long press, whose press never activates",
		function()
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
				Nodes.as(root:FindFirstChild("Card"), "TextButton"), Nodes.as(root:FindFirstChild("Slot"), "Frame")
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
		end
	)

	case("arms on a tap when armOnTap is set and places on the next tapped target", function()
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
	end)
end
