--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local ComposeCore = require("../src/vendor/compose/src/core")
	type ReadOnlyValue<T> = ComposeCore.ReadOnlyValue<T>
	type Use = <T>(ReadOnlyValue<T>) -> T
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Compose = require("./native_environment_fixtures").Compose
	local world = require("./native_environment_fixtures").world
	local owned = require("./native_environment_fixtures").owned
	local case =
		Cases.harness(verifyHarness, "native_environment::focus ring: the engine draws the theme's focus look::")
	local ring = require("./native_environment_focus_fixtures").ring
	local define = require("./native_environment_focus_fixtures").define

	case("owns the input subscription and keeps keyboard and pointer visibility", function()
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
	end)

	case("hides the ring after pointer input while a gamepad stays preferred", function()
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
	end)

	case("shows the ring before any press when a gamepad is preferred and the last input was a pointer", function()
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
					return if pointer == "mouse" then w.Enum.UserInputType.MouseMovement else w.Enum.UserInputType.Touch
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
	end)

	case("hands the engine one selection object with a thicker ring at ten feet", function()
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
	end)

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
		local _, chosen, stopChosen = ring(define({ halo = { r = 1, g = 0.5, b = 0 } }), { preferredInput = "Gamepad" })
		t:defer(stopChosen)
		t:expect(Nodes.as(chosen:FindFirstChild("Halo"), "UIStroke").Color):toBe(C.new(1, 0.5, 0))
		local _, bare, stopBare = ring(define({ halo = false }), { preferredInput = "Gamepad" })
		t:defer(stopBare)
		t:expect(Nodes.as(bare:FindFirstChild("Halo"), "UIStroke").Enabled):toBe(false)
		local _, brackets, stopBrackets = ring(define({ kind = "brackets" }), { preferredInput = "Gamepad" })
		t:defer(stopBrackets)
		t:expect(Nodes.as(brackets:FindFirstChild("Halo"), "UIStroke").Enabled):toBe(false)
	end)

	case("keeps focus glow inside the border of a control at a clipped viewport edge", function()
		local glowing = define({ kind = "glow", blurRadius = { offset = 26 }, transparency = 0.25 })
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
	end)

	verifyHarness:case("native selection artwork replaces the theme glow", function(t)
		local glowing = define({ kind = "glow", blurRadius = { offset = 26 }, transparency = 0.25 })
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

	case("takes the shape of the selected control: its own corner, a pill, or the theme's square", function()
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
		local square = define({ kind = "ring", corner = "square", thickness = 3 })
		w, template, stop = ring(square, { preferredInput = "Gamepad" })
		w.gui.SelectedObject = chip
		Verify.expect(assert(template:FindFirstChildWhichIsA("UICorner")).CornerRadius):toBe(D.new(0, 0))
		Verify.expect(assert(template:FindFirstChildWhichIsA("UIStroke")).Thickness):toBe(3)
		stop()
		Verify.expect(E ~= nil):toBe(true)
	end)

	case(
		"draws Pixel Quest's square corner brackets, Fantasy Ornate's gold frame and a lifted ring at ten feet",
		function()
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
			Verify.expect(Nodes.as(framed, "ImageLabel").Image):toBe(assert(ornate.assets).ornate_panel_frame.content)
			Verify.expect(Nodes.as(framed, "ImageLabel").SliceScale < 1):toBe(true)
			Verify.expect(assert(framed:FindFirstChildWhichIsA("UICorner")).CornerRadius)
				:toBe(w.engine.types.UDim.new(0, 0))
			stopFramed()
		end
	)

	case(
		"pulses a theme that asks for it with an engine tween, only while shown and never under reduced motion",
		function()
			local package = define({ kind = "ring", pulse = true })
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
				end)),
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
		end
	)

	case("keeps the next control in reach: a keyboard or pad selection scrolls one row of room into view", function()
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
	end)

	case(
		"keeps the next segment in reach: a pad selection in a horizontal strip scrolls one segment of room into view",
		function()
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
		end
	)

	case(
		"makes room for a selection from before the first press on a gamepad device, until a pointer is used",
		function()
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
		end
	)

	case("never scrolls a tall selection out of view to make room around it", function()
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
	end)
end
