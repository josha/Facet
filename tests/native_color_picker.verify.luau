--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local Facet = require("../src")
	local Roblox = require("./lib/native_engine").types
	local engineLib = require("./lib/native_engine")
	local Compose = require("./native_color_picker_fixtures").Compose
	local expect = require("./native_color_picker_fixtures").expect
	local Color3 = require("./native_color_picker_fixtures").Color3
	local V2 = require("./native_color_picker_fixtures").V2
	local hex = require("./native_color_picker_fixtures").hex
	local under = require("./native_color_picker_fixtures").under
	local caller = require("./native_color_picker_fixtures").caller
	type WorldOptions = {
		tenFoot: boolean?,
		preferred: Enum.PreferredInput?,
		theme: typeof(require("@repo/tools/typecheck/aliases").ThemePackage)?,
		build: ((FacetControls, RobloxHost) -> Instance)?,
	}
	local world = require("./native_color_picker_fixtures").world
	type World = typeof(world(error("type only")))

	verifyHarness:suite("native ColorPicker colour values", function()
		local scenario = Cases.harness(verifyHarness, "native_color_picker::native ColorPicker colour values::")
		verifyHarness:case("named swatches show their labels and update the same native preview draft", function(t)
			local red, blue = Color3.fromRGB(220, 50, 40), Color3.fromRGB(35, 90, 220)
			local paint = Compose.cell(red)
			local palette = Compose.cell<<{ Facet.ColorSwatch }>>({
				{ color = red, label = "Vermilion" },
				{ color = blue, label = "Cobalt" },
			})
			local w = world({ value = paint }, {
				build = function(UI, Host)
					return Host.Frame {
						UI.ColorPicker "P" {
							value = paint,
							modes = { "swatches" },
							style = "inline",
							swatches = palette,
						},
						UI.Stage "ItemPreview" {
							Size = Roblox.UDim2.fromScale(1, 1),
							Ambient = Color3.new(1, 1, 1),
							LightColor = Color3.new(1, 1, 1),
							content = function(runtime, scene)
								local Host = Facet.host(runtime)
								Host.Part "Subject" { Parent = Compose.static(scene), Anchored = true, Color = paint }
								return nil
							end,
						},
					}
				end,
			})
			t:defer(w.stop)
			local cells = w.cells()
			for index, label in { "Vermilion", "Cobalt" } do
				local text = Nodes.as(cells[index]:FindFirstChild("Label"), "TextLabel")
				t:expect(text.Text):toBe(label)
				t:expect(text.Visible):toBe(true)
				t:expect(cells[index].Size.X.Offset > 44):toBe(true)
				t:expect(Nodes.as(cells[index]:FindFirstChild("Swatch"), "Frame").Size.Y.Offset):toBe(44)
			end
			local preview = Nodes.as(w.find("ItemPreview"), "ViewportFrame")
			t:expect(preview.ClassName):toBe("ViewportFrame")
			t:expect(Nodes.as(preview:FindFirstChild("World"), "WorldModel").ClassName):toBe("WorldModel")
			t:expect(preview.CurrentCamera ~= nil):toBe(true)
			Nodes.fire(cells[2].Activated)
			t:expect(hex(paint:peek())):toBe(hex(blue))
			t:expect(hex(Nodes.as(w.find("Subject"), "Part").Color)):toBe(hex(blue))
			t:expect(cells[2]:FindFirstChild("Check") ~= nil):toBe(true)
			palette:set({ { color = red, label = "Vermilion" } })
			t:expect(#w.cells()):toBe(1)
			t:expect(Nodes.as(w.cells()[1]:FindFirstChild("Label"), "TextLabel").Text):toBe("Vermilion")
		end)
		scenario("a saturation round trip through the Sliders tab returns to the hue the player set", function()
			local set = Color3.fromHSV(200 / 360, 1, 1)
			local cell, _, change = caller(set)
			local w = world({ value = cell, onChange = change, style = "inline", modes = { "sliders" } })
			w.gui.SelectedObject = Nodes.as(w.find("Saturation"), "Frame")
			expect((w.press("DecreaseArrow", 100))):toBe(100)
			expect((hex(cell:peek()))):toBe("#FFFFFF")
			expect((math.floor(w.level("hue") + 0.5))):toBe(200)
			w.press("IncreaseArrow", 100)
			expect((math.floor(w.level("hue") + 0.5))):toBe(200)
			expect((hex(cell:peek()))):toBe(hex(set))
			w.gui.SelectedObject = Nodes.as(w.find("Brightness"), "Frame")
			w.press("DecreaseArrow", 100)
			expect((hex(cell:peek()))):toBe("#000000")
			w.press("IncreaseArrow", 100)
			expect((hex(cell:peek()))):toBe(hex(set))
			w.stop()
		end)

		scenario(
			"the readout format segments fill a fixed row height, so the row cannot grow with its own segments",
			function()
				local cell, _, change = caller(Color3.new(1, 0, 0))
				local w = world({ value = cell, onChange = change, style = "inline", modes = { "sliders" } })
				local format = Nodes.as(w.find("Format"), "ScrollingFrame")
				expect(format.AutomaticSize.Name):toBe("None")
				expect(assert(format:FindFirstChildWhichIsA("UIFlexItem")).FlexMode.Name):toBe("Fill")
				expect(format.Size.Y.Scale):toBe(0)
				expect(format.Size.Y.Offset >= 44):toBe(true)
				local segment = Nodes.as(w.find("Format/hex"), "TextButton")
				expect(segment.Size.Y.Scale):toBe(0)
				expect(segment.Size.Y.Offset):toBe(format.Size.Y.Offset - 6)
				w.stop()
			end
		)

		scenario(
			"switching the readout twenty times never moves canonical, and a hex commit is the only write",
			function()
				local start = Color3.fromHSV(0.61, 0.37, 0.83)
				local cell, seen, change = caller(start)
				local w = world({ value = cell, onChange = change, style = "inline", modes = { "sliders" } })
				local before = `{w.attr("hue")},{w.attr("saturation")},{w.attr("brightness")}`
				for _ = 1, 20 do
					for _, word in { "hsv", "hex", "rgb" } do
						Nodes.fire(Nodes.as(w.find("Format/" .. word), "TextButton").Activated)
					end
				end
				expect(`{w.attr("hue")},{w.attr("saturation")},{w.attr("brightness")}`):toBe(before)
				expect(#seen):toBe(0)
				Nodes.fire(Nodes.as(w.find("Format/hex"), "TextButton").Activated)
				expect((w.attr("format"))):toBe("hex")
				local field = Nodes.as(w.find("FieldHex/Field"), "TextBox")
				w.typeInto(field, "#zz0")
				expect(#seen):toBe(0)
				expect(w.attr("hexError") ~= ""):toBe(true)
				expect(field.Text):toBe("#zz0")
				expect(Nodes.as(w.find("FieldHex/Validation"), "TextLabel").Text):toBe(w.attr("hexError"))
				w.typeInto(field, "#0f0")
				expect((hex(cell:peek()))):toBe("#00FF00")
				expect((w.attr("hexError"))):toBe("")
				expect(field.Text):toBe("#00FF00")
				w.stop()
			end
		)
	end)

	verifyHarness:suite("native ColorPicker well and panel", function()
		require("./native_color_picker_phone_palette")(verifyHarness)
	end)

	verifyHarness:suite("native ColorPicker spectrum plane", function()
		local scenario = Cases.harness(verifyHarness, "native_color_picker::native ColorPicker spectrum plane::")
		local function spectrum(options: WorldOptions?): (World, Facet.Value<Color3>, { string })
			local cell, _, change = caller(Color3.fromHSV(0.5, 0.5, 0.5))
			local commits: { string } = {}
			local w = world({
				value = cell,
				onChange = change,
				style = "inline",
				modes = { "spectrum" },
				onCommit = function(c: Color3)
					table.insert(commits, hex(c))
				end,
			}, options)
			w.size(w.find("Plane"), 200, 176, 0, 0)
			w.size(w.find("Plane/Surface"), 200, 176, 0, 0)
			return w, cell, commits
		end

		scenario("a drag tracks 1:1 in saturation and value, keeps the hue, and commits once at release", function()
			local w, cell, commits = spectrum()
			local gradient = Nodes.as(w.find("Plane/Field/Hue/Gradient"), "UIGradient")
			local changes = 0
			local connection = gradient:GetPropertyChangedSignal("Color"):Connect(function()
				changes += 1
			end)
			local drag = assert(Nodes.as(w.find("Plane/Surface"), "Frame"):FindFirstChildWhichIsA("UIDragDetector"))
			expect(drag.ResponseStyle.Name):toBe("CustomOffset")
			Nodes.fire(drag.DragStart, V2(50, 88))
			Nodes.fire(drag.DragContinue, V2(150, 44))
			expect((w.hsv())):toBe("180,75,75")
			expect(#commits):toBe(0)
			Nodes.fire(drag.DragEnd)
			expect(#commits):toBe(1)
			expect(commits[1]):toBe(hex(cell:peek()))
			local mark = Nodes.as(w.find("Plane/Ring"), "Frame")
			expect(`{mark.Position.X.Offset},{mark.Position.Y.Offset}`):toBe("150,44")
			Nodes.fire(drag.DragStart, V2(200, 0))
			Nodes.fire(drag.DragEnd)
			expect(`{mark.Position.X.Offset},{mark.Position.Y.Offset}`):toBe("190,10")
			expect(`{mark.AnchorPoint.X},{mark.Size.X.Offset}`):toBe("0.5,20")
			expect(changes):toBe(0)
			cell:set(Color3.fromHSV(0.37, 0.5, 0.5))
			expect(changes > 0):toBe(true)
			local before = changes
			Nodes.fire(drag.DragStart, V2(40, 123))
			for i = 1, 20 do
				Nodes.fire(drag.DragContinue, V2(40 + 5 * i, 123 - 4 * i))
			end
			Nodes.fire(drag.DragEnd)
			expect(changes):toBe(before)
			connection:Disconnect()
			w.stop()
		end)

		scenario("a gamepad A on the selected plane is not a drag: the colour stays until the stick steers", function()
			local w, _, commits = spectrum({ preferred = Roblox.Enum.PreferredInput.Gamepad })
			local before = w.hsv()
			local surface = Nodes.as(w.find("Plane/Surface"), "Frame")
			w.gui.SelectedObject = surface
			local drag = assert(surface:FindFirstChildWhichIsA("UIDragDetector"))
			Nodes.fire(drag.DragStart, V2(100, 88))
			Nodes.fire(drag.DragEnd)
			expect((w.hsv())):toBe(before)
			expect(#commits):toBe(0)
			w.stop()
		end)

		scenario("the native drag detector follows the plane through a tab round trip", function()
			local cell, _, change = caller(Color3.fromHSV(0.5, 0.5, 0.5))
			local w = world({
				value = cell,
				onChange = change,
				style = "inline",
				modes = { "spectrum", "sliders" },
			})
			local surface = Nodes.as(w.find("Plane/Surface"), "Frame")
			w.size(surface, 200, 176)
			local function driveTo(fx: number)
				local drag = assert(Nodes.as(w.find("Plane/Surface"), "Frame"):FindFirstChildWhichIsA("UIDragDetector"))
				Nodes.fire(drag.DragStart, V2(200 * fx, 88))
				Nodes.fire(drag.DragEnd)
			end
			driveTo(0.2)
			expect((math.floor(w.level("saturation") + 0.5))):toBe(20)
			Nodes.fire(Nodes.as(w.find("Modes/sliders"), "TextButton").Activated)
			expect(Nodes.as(w.find("ShowSpectrum"), "Frame").Visible):toBe(false)
			expect(Nodes.as(w.find("ShowSliders"), "Frame").Visible):toBe(true)
			Nodes.fire(Nodes.as(w.find("Modes/spectrum"), "TextButton").Activated)
			expect((w.find("Plane/Surface"))):toBe(surface)
			driveTo(0.8)
			expect((math.floor(w.level("saturation") + 0.5))):toBe(80)
			w.stop()
		end)

		scenario("losing the pointer class mid-drag restores where the drag began", function()
			local w, cell, commits = spectrum()
			local before = hex(cell:peek())
			local drag = assert(Nodes.as(w.find("Plane/Surface"), "Frame"):FindFirstChildWhichIsA("UIDragDetector"))
			Nodes.fire(drag.DragStart, V2(5, 5))
			expect(hex(cell:peek()) ~= before):toBe(true)
			w.engine.environment.poke(w.input, "PreferredInput", w.E.PreferredInput.Gamepad)
			expect((hex(cell:peek()))):toBe(before)
			Nodes.fire(drag.DragContinue, V2(100, 100))
			Nodes.fire(drag.DragEnd)
			expect((hex(cell:peek()))):toBe(before)
			expect(#commits):toBe(0)
			w.stop()
		end)

		scenario(
			"on touch the preview leads the panel, and a drag shows the colour in a bubble above the finger",
			function()
				local probe = world({ value = Compose.cell(Color3.new(1, 0, 0)), onChange = function() end })
				local E = probe.E
				probe.stop()
				local w, cell = spectrum({ preferred = E.PreferredInput.Touch })
				expect(Nodes.as(w.find("Readout"), "Frame").LayoutOrder < Nodes.as(w.find("Body"), "Frame").LayoutOrder):toBe(
					true
				)
				expect(
					Nodes.as(w.find("Body"), "Frame"):IsA("Frame")
						and Nodes.as(w.find("Body"), "Frame").Size.X.Scale == 1
				):toBe(true)
				expect((w.screen:FindFirstChild("Bubble"))):toBe(nil)
				local drag = assert(Nodes.as(w.find("Plane/Surface"), "Frame"):FindFirstChildWhichIsA("UIDragDetector"))
				Nodes.fire(drag.DragStart, V2(100, 88))
				Nodes.fire(drag.DragContinue, V2(120, 106))
				local bubble = Nodes.as(w.screen:FindFirstChild("Bubble"), "Frame")
				expect(bubble.Visible):toBe(true)
				expect(bubble.Parent):toBe(w.screen)
				expect(bubble.ZIndex > Nodes.as(w.find("Plane/Surface"), "Frame").ZIndex):toBe(true)
				expect(bubble.AnchorPoint.Y):toBe(1)
				expect(bubble.Position.Y.Offset < 106):toBe(true)
				expect(`{bubble.Position.X.Offset},{bubble.Position.Y.Offset}`):toBe("120,88")
				expect((hex(bubble.BackgroundColor3))):toBe(hex(cell:peek()))
				Nodes.fire(drag.DragContinue, V2(100, 20))
				expect(`{bubble.Position.X.Offset},{bubble.Position.Y.Offset}`):toBe("100,2")
				expect(bubble.Position.Y.Offset - 44 < 0):toBe(true)
				Nodes.fire(drag.DragEnd)
				expect((w.screen:FindFirstChild("Bubble"))):toBe(nil)
				Nodes.fire(drag.DragStart, V2(5, 170))
				expect(Nodes.as(w.screen:FindFirstChild("Bubble"), "Frame").Visible):toBe(true)
				Nodes.fire(drag.DragEnd)
				for _, point in { V2(0, 0), V2(40, 12), V2(100, 30), V2(160, 20), V2(200, 0), V2(200, 176), V2(0, 176) } do
					Nodes.fire(drag.DragStart, point)
					bubble = Nodes.as(w.screen:FindFirstChild("Bubble"), "Frame")
					local left = bubble.Position.X.Offset - 22
					local top = bubble.Position.Y.Offset - 44
					local inside = left >= 0 and left + 44 <= 200
					local ring = Nodes.as(w.find("Plane/Ring"), "Frame")
					local rx, ry = ring.Position.X.Offset, ring.Position.Y.Offset
					local covers = rx > left - 10 and rx < left + 54 and ry > top - 10 and ry < top + 54
					expect(`{point} {inside} {covers}`):toBe(`{point} true false`)
					expect(bubble.Position.Y.Offset + 8 <= ry - 10 + 1):toBe(true)
					Nodes.fire(drag.DragEnd)
				end
				Nodes.fire(drag.DragStart, V2(5, 170))
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Gamepad)
				expect((w.screen:FindFirstChild("Bubble"))):toBe(nil)
				w.stop()
				local h = spectrum({ preferred = E.PreferredInput.Touch })
				local hueSlider = Nodes.as(Nodes.as(h.find("Spectrum"), "Frame"):FindFirstChild("Hue"), "Frame")
				local track = Nodes.as(under(hueSlider, "Track"), "Frame")
				h.size(track, 200, 44)
				local hueBubble = Nodes.as(under(hueSlider, "Mark/Bubble"), "Frame")
				expect(hueBubble.Visible):toBe(false)
				local hueDrag = assert(track:FindFirstChildWhichIsA("UIDragDetector"))
				Nodes.fire(hueDrag.DragStart, V2(60, 22))
				Nodes.fire(hueDrag.DragContinue, V2(82.4, 22))
				expect(hueBubble.Visible):toBe(true)
				expect(`{hueBubble.AnchorPoint.Y} {hueBubble.Position.Y.Offset}`):toBe("1 -8")
				expect((math.floor(h.level("hue") + 0.5))):toBe(144)
				Nodes.fire(hueDrag.DragEnd)
				expect(hueBubble.Visible):toBe(false)
				h.stop()
				local p = spectrum()
				local pointerDrag =
					assert(Nodes.as(p.find("Plane/Surface"), "Frame"):FindFirstChildWhichIsA("UIDragDetector"))
				Nodes.fire(pointerDrag.DragStart, V2(10, 10))
				expect((p.screen:FindFirstChild("Bubble"))):toBe(nil)
				expect(
					Nodes.as(p.find("Readout"), "Frame").LayoutOrder
						> Nodes.as(p.find("Technique"), "Frame").LayoutOrder
				):toBe(true)
				Nodes.fire(pointerDrag.DragEnd)
				p.stop()
			end
		)

		scenario(
			"the touch bubble follows screen geometry and scaling outside clipped ancestors, and leaves with its owner",
			function()
				local E = Roblox.Enum
				local w = spectrum({ preferred = E.PreferredInput.Touch })
				local plane = Nodes.as(w.find("Plane"), "Frame")
				Nodes.as(w.find("Body"), "Frame").ClipsDescendants = true
				Nodes.as(w.find("Panel"), "Frame").ClipsDescendants = true
				w.size(w.screen, 600, 600, 10, 20)
				w.size(plane, 400, 352, 60, 120)
				w.size(w.find("Plane/Surface"), 400, 352, 60, 120)
				local drag = assert(Nodes.as(w.find("Plane/Surface"), "Frame"):FindFirstChildWhichIsA("UIDragDetector"))
				Nodes.fire(drag.DragStart, V2(260, 180))
				local bubble = Nodes.as(w.screen:FindFirstChild("Bubble"), "Frame")
				w.size(plane:FindFirstChild("LayoutUnit"), 200, 2)
				w.size(w.screen:FindFirstChild("LayoutUnit"), 100, 1)
				expect(bubble.Parent):toBe(w.screen)
				expect(assert(bubble:FindFirstChildWhichIsA("UIScale")).Scale):toBe(2)
				expect(`{bubble.Position.X.Offset},{bubble.Position.Y.Offset}`):toBe("250,124")
				w.size(plane, 400, 352, 80, 90)
				expect(`{bubble.Position.X.Offset},{bubble.Position.Y.Offset}`):toBe("270,94")
				w.size(w.screen:FindFirstChild("LayoutUnit"), 50, 1)
				expect(assert(bubble:FindFirstChildWhichIsA("UIScale")).Scale):toBe(4)
				expect(`{bubble.Position.X.Offset},{bubble.Position.Y.Offset}`):toBe("540,188")
				w.stop()
				expect(bubble.Parent):toBe(nil)
			end
		)

		scenario(
			"the touch bubble goes beside the finger only when the screen has no room above, and stays within its edges",
			function()
				local w = spectrum({ preferred = Roblox.Enum.PreferredInput.Touch })
				w.size(w.screen, 200, 300)
				local plane = Nodes.as(w.find("Plane"), "Frame")
				local surface = Nodes.as(w.find("Plane/Surface"), "Frame")
				w.size(plane, 200, 176, 0, 100)
				w.size(surface, 200, 176, 0, 100)
				local drag = assert(surface:FindFirstChildWhichIsA("UIDragDetector"))
				Nodes.fire(drag.DragStart, V2(100, 100))
				local bubble = Nodes.as(w.screen:FindFirstChild("Bubble"), "Frame")
				expect(`{bubble.Position.X.Offset},{bubble.Position.Y.Offset}`):toBe("100,92")
				w.size(plane, 200, 176)
				w.size(surface, 200, 176)
				for _, point in { V2(0, 0), V2(100, 0), V2(200, 0) } do
					Nodes.fire(drag.DragContinue, point)
					local left, top = bubble.Position.X.Offset - 22, bubble.Position.Y.Offset - 44
					expect(left >= 0 and top >= 0 and left + 44 <= 200):toBe(true)
					local ring = Nodes.as(w.find("Plane/Ring"), "Frame")
					expect(math.abs(bubble.Position.X.Offset - ring.Position.X.Offset) >= 40):toBe(true)
				end
				Nodes.fire(drag.DragEnd)
				expect((w.screen:FindFirstChild("Bubble"))):toBe(nil)
				w.stop()
			end
		)

		scenario("the right stick steers the plane only while it holds focus, and a live hint says so", function()
			local probe = world({ value = Compose.cell(Color3.new(1, 0, 0)), onChange = function() end })
			local E = probe.E
			probe.stop()
			local w, cell, commits = spectrum({ preferred = E.PreferredInput.Gamepad })
			local surface = Nodes.as(w.find("Plane/Surface"), "Frame")
			expect(surface.Selectable):toBe(true)
			expect((surface:GetAttribute("AccessibleLabel"))):toBe("Saturation and brightness")
			local before = w.hsv()
			w.gui.SelectedObject = Nodes.as(w.find("Other"), "TextButton")
			expect((w.action("ColorPlaneSteer"))):toBeNil()
			expect(Nodes.as(w.find("StickHint"), "Frame").Visible):toBe(false)
			w.engine.heartbeat:Fire(1)
			expect((w.hsv())):toBe(before)
			w.gui.SelectedObject = surface
			expect(Nodes.as(w.find("StickHint"), "Frame").Visible):toBe(true)
			local steer = Nodes.as(w.action("ColorPlaneSteer"), "InputAction")
			expect(steer.Type.Name):toBe("Direction2D")
			expect(Nodes.as(steer.Parent, "InputContext").Sink):toBe(true)
			expect(assert(steer:FindFirstChildWhichIsA("InputBinding")).KeyCode.Name):toBe("Thumbstick2")
			local s0 = w.level("saturation")
			local v0 = w.level("brightness")
			local listeners = engineLib.connections(w.engine.heartbeat)
			Nodes.fire(steer.StateChanged, V2(1, 0))
			w.engine.heartbeat:Fire(0.5)
			Nodes.fire(steer.StateChanged, V2(0, 0))
			expect(w.level("saturation") > s0 + 10):toBe(true)
			expect((math.floor(w.level("brightness") + 0.5))):toBe(math.floor(v0 + 0.5))
			expect(#commits):toBe(1)
			for _ = 1, 5 do
				Nodes.fire(steer.StateChanged, V2(0, 1))
				w.engine.heartbeat:Fire(0.1)
				Nodes.fire(steer.StateChanged, V2(0, 0))
			end
			expect((engineLib.connections(w.engine.heartbeat))):toBe(listeners)
			expect(#commits):toBe(6)
			Nodes.fire(steer.StateChanged, V2(-1, 0))
			w.engine.heartbeat:Fire(0.1)
			w.gui.SelectedObject = Nodes.as(w.find("Other"), "TextButton")
			expect(#commits):toBe(7)
			expect(commits[7]):toBe(hex(cell:peek()))
			expect((engineLib.connections(w.engine.heartbeat))):toBe(listeners)
			w.stop()
		end)
	end)

	require("./native_color_picker_composition")(verifyHarness)
end
