--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local ComposeCore = require("../src/vendor/compose/src/core")
	type ReadOnlyValue<T> = ComposeCore.ReadOnlyValue<T>
	type Use = <T>(ReadOnlyValue<T>) -> T
	local Facet = require("../src")
	local Compose = require("./native_color_picker_fixtures").Compose
	local expect = require("./native_color_picker_fixtures").expect
	local Color3 = require("./native_color_picker_fixtures").Color3
	local V2 = require("./native_color_picker_fixtures").V2
	local hex = require("./native_color_picker_fixtures").hex
	local deep = require("./native_color_picker_fixtures").deep
	local caller = require("./native_color_picker_fixtures").caller
	local world = require("./native_color_picker_fixtures").world
	type World = typeof(world(error("type only")))

	verifyHarness:suite("native ColorPicker composed in a screen", function()
		verifyHarness:case("a committed line follows a commit, and a refusal changes nothing", {
			id = "native_color_picker::native ColorPicker composed in a screen::a committed line follows a commit, and a refusal changes nothing",
			run = function()
				local trim = Compose.cell(Color3.fromRGB(230, 57, 70))
				local committed = Compose.cell("nothing yet")
				local refuse = Compose.cell(false)
				local swatches: { Facet.ColorSwatch } = {
					{ color = Color3.fromRGB(230, 57, 70), label = "Red" },
					{ color = Color3.fromRGB(255, 196, 0), label = "Gold" },
					{ color = Color3.fromRGB(46, 125, 255), label = "Blue" },
					{ color = Color3.fromRGB(0, 170, 140), label = "Teal" },
				}
				local team = Compose.cell(swatches)
				local w = world({}, {
					build = function(UI: FacetControls, Host: RobloxHost)
						return Host.Frame "Pickers" {
							UI.ColorPicker "P" {
								label = "Trim",
								value = trim,
								swatches = team,
								onChange = function(c: Color3)
									if not refuse:peek() then
										trim:set(c)
									end
								end,
								onCommit = function(c: Color3)
									committed:set(hex(c))
								end,
								onSaveSwatch = function(c: Color3)
									local nextList = table.clone(team:peek())
									table.insert(nextList, c)
									team:set(nextList)
								end,
							},
							Host.TextLabel "Committed" {
								Text = function(use: Use)
									return "Committed: " .. use(committed)
								end,
							},
						}
					end,
				})
				local line = Nodes.as(w.find("Committed"), "TextLabel")
				expect(line.Text):toBe("Committed: nothing yet")
				w.open()
				local cells = w.cells()
				expect(#cells):toBe(5)
				Nodes.fire(cells[4].Activated)
				expect(line.Text):toBe("Committed: #00AA8C")
				expect((hex(Nodes.as(w.find("Well/Swatch"), "Frame").BackgroundColor3))):toBe("#00AA8C")
				Nodes.fire(Nodes.as(w.find("DismissTarget"), "TextButton").Activated)
				refuse:set(true)
				w.open()
				Nodes.fire(w.cells()[2].Activated)
				expect((hex(Nodes.as(w.find("Well/Swatch"), "Frame").BackgroundColor3))):toBe("#00AA8C")
				expect(line.Text):toBe("Committed: #00AA8C")
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native ColorPicker alpha, empty, disabled and refusals", function()
		local scenario = Cases.harness(
			verifyHarness,
			"native_color_picker::native ColorPicker alpha, empty, disabled and refusals::"
		)
		scenario("alpha mounts opacity, writes #RRGGBBAA, and shows the checker under a translucent colour", function()
			local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
			local a = Compose.cell(0.5)
			local w = world({
				value = cell,
				onChange = change,
				alpha = a,
				onAlphaChange = function(n: number)
					a:set(n)
				end,
				label = "Tint",
			})
			expect(Nodes.as(w.find("Well/Value"), "TextLabel").Text):toBe("#FF000080")
			expect(Nodes.as(w.find("Well/Swatch/Checker"), "Frame").Visible):toBe(true)
			expect(Nodes.as(w.find("Well/Swatch/Plate"), "Frame").BackgroundTransparency):toBeCloseTo(0.5, 1e-4)
			w.open()
			local swatches: { Instance } = { assert(w.find("Well/Swatch")), assert(w.find("Readout/Head/Preview")) }
			for _, swatch in swatches do
				local paint = Nodes.as(swatch:FindFirstChild("Paint"), "CanvasGroup")
				assert(paint)
				expect((paint:IsA("CanvasGroup"))):toBe(true)
				expect(paint:FindFirstChildWhichIsA("UICorner") ~= nil):toBe(true)
				expect(paint:FindFirstChild("Checker") ~= nil):toBe(true)
				expect(paint:FindFirstChild("Plate") ~= nil):toBe(true)
			end
			local track = Nodes.as(w.find("Opacity/Track"), "Frame")
			expect((track:GetAttribute("AccessibleLabel"))):toBe("Opacity")
			w.gui.SelectedObject = Nodes.as(w.find("Opacity"), "Frame")
			w.press("IncreaseArrow", 60)
			expect((a:peek())):toBe(1)
			expect(w.find("Well/Swatch/Paint")):toBeNil()
			expect(w.find("Well/Swatch/Checker")):toBeNil()
			expect(Nodes.as(w.find("Well/Swatch"), "Frame").BackgroundTransparency):toBe(0)
			expect(hex(Nodes.as(w.find("Well/Swatch"), "Frame").BackgroundColor3)):toBe("#FF0000")
			a:set(0.5)
			expect((Nodes.as(w.find("Well/Swatch/Paint"), "CanvasGroup"):IsA("CanvasGroup"))):toBe(true)
			expect(#Nodes.as(w.find("Well/Swatch/Checker"), "Frame"):GetChildren()):toBe(4)
			a:set(1)
			expect(Nodes.as(w.find("Well/Value"), "TextLabel").Text):toBe("#FF0000")
			Nodes.fire(Nodes.as(w.find("Format/hex"), "TextButton").Activated)
			expect(Nodes.as(w.find("FieldHex/Field"), "TextBox").Text):toBe("#FF0000FF")
			w.typeInto(Nodes.as(w.find("FieldHex/Field"), "TextBox"), "zz")
			expect(string.find(tostring(w.attr("hexError")), "#RRGGBBAA", 1, true) ~= nil):toBe(true)
			w.typeInto(Nodes.as(w.find("FieldHex/Field"), "TextBox"), "#00FF0040")
			expect((hex(cell:peek()))):toBe("#00FF00")
			expect((math.floor(a:peek() * 255 + 0.5))):toBe(64)
			w.stop()
			local plain = world({ value = cell, onChange = change })
			plain.open()
			expect((plain.find("Opacity"))):toBeNil()
			plain.stop()
		end)

		scenario("Bricks mounts on first visit and refreshes selection after a hidden color change", function()
			local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
			local w = world({ value = cell, onChange = change, modes = { "swatches", "brick" } })
			w.open()
			expect(w.find("BrickGrid")):toBeNil()
			Nodes.fire(Nodes.as(w.find("Modes/brick"), "TextButton").Activated)
			local grid = Nodes.as(w.find("BrickGrid"), "Frame")
			local cells = w.cells("BrickGrid")
			expect(#cells):toBe(128)
			Nodes.fire(cells[1].Activated)
			expect(deep(cells[1], "Check") ~= nil):toBe(true)
			Nodes.fire(Nodes.as(w.find("Modes/swatches"), "TextButton").Activated)
			cell:set(Nodes.as(deep(cells[2], "Swatch"), "Frame").BackgroundColor3)
			expect(w.find("BrickGrid")):toBe(grid)
			expect(deep(cells[1], "Check")):toBeNil()
			expect(deep(cells[2], "Check")):toBeNil()
			Nodes.fire(Nodes.as(w.find("Modes/brick"), "TextButton").Activated)
			expect(w.find("BrickGrid")):toBe(grid)
			expect(deep(cells[1], "Check")):toBeNil()
			expect(deep(cells[2], "Check") ~= nil):toBe(true)
			w.stop()
		end)

		scenario("the Bricks tab names the chosen brick in a field above its grid", function()
			local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
			local w = world({ value = cell, onChange = change, style = "inline", modes = { "brick" } })
			local cells = w.cells("BrickGrid")
			expect(#cells):toBe(128)
			Nodes.fire(cells[1].Activated)
			local name = Nodes.as(w.find("Brick/NameField/BrickName"), "TextLabel")
			expect(name.Text):toBe(cells[1].Name)
			expect(
				Nodes.as(w.find("Brick/NameField"), "Frame").LayoutOrder
					< Nodes.as(w.find("Brick/BrickGrid"), "Frame").LayoutOrder
			):toBe(true)
			expect(Nodes.as(w.root, "Frame"):GetAttribute("text")):toBe(hex(cell:peek()))
			w.stop()
		end)
	end)

	verifyHarness:suite("native ColorPicker phone sheet", function()
		local function sheet(): (World, Facet.Value<Color3>, { Color3 })
			local probe = world({ value = Compose.cell(Color3.new(1, 0, 0)), onChange = function() end })
			local Touch = probe.E.PreferredInput.Touch
			probe.stop()
			local cell, seen, change = caller(Color3.fromRGB(218, 195, 145))
			local w = world({
				label = "Hat colour",
				value = cell,
				onChange = change,
				modes = { "swatches", "spectrum" },
				swatches = {
					{ color = Color3.fromRGB(218, 195, 145), label = "Straw" },
					{ color = Color3.fromRGB(176, 58, 46), label = "Brick" },
				},
			}, { preferred = Touch })
			w.size(w.screen, 390, 844)
			w.size(w.find("Well"), 44, 44)
			w.open()
			return w, cell, seen
		end

		verifyHarness:case("a tapped swatch in the sheet calls onChange, and Done closes with the colour kept", {
			id = "native_color_picker::native ColorPicker phone sheet::a tapped swatch in the sheet calls onChange, and Done closes with the colour kept",
			run = function()
				local w, cell, seen = sheet()
				local cells = w.cells("Swatches")
				Nodes.fire(cells[#cells].Activated)
				expect(#seen):toBe(1)
				expect((hex(cell:peek()))):toBe("#B03A2E")
				local done = Nodes.as(w.find("Actions/Done"), "TextButton")
				expect(done ~= nil):toBe(true)
				Nodes.fire(done.Activated)
				expect((w.attr("placement"))):toBe("closed")
				expect((hex(cell:peek()))):toBe("#B03A2E")
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native ColorPicker cells, tabs and readout", function()
		local scenario =
			Cases.harness(verifyHarness, "native_color_picker::native ColorPicker cells, tabs and readout::")
		scenario("modes and formats mount on first visit and release on close", function()
			local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
			local opened = Compose.cell(false)
			local w = world({
				value = cell,
				onChange = change,
				isPresented = opened,
				modes = { "swatches", "spectrum", "sliders", "brick" },
			})
			local closed = w.engine.census()
			opened:set(true)
			local swatches, rgb = Nodes.as(w.find("Swatches"), "Frame"), Nodes.as(w.find("FieldR"), "Frame")
			expect(swatches ~= nil and rgb ~= nil):toBe(true)
			for _, path in { "ShowSpectrum", "ShowSliders", "ShowBricks", "FieldsHSV", "FieldsHex" } do
				expect(#Nodes.as(w.find(path), "GuiObject"):GetChildren()):toBe(0)
			end
			for _, mode in { "spectrum", "sliders", "brick" } do
				Nodes.fire(Nodes.as(w.find("Modes/" .. mode), "TextButton").Activated)
				local labels: { [string]: string } = { spectrum = "Spectrum", sliders = "Sliders", brick = "Bricks" }
				local label = labels[mode]
				expect(#Nodes.as(w.find("Show" .. assert(label)), "Frame"):GetChildren() > 0):toBe(true)
			end
			for _, format in { "hsv", "hex" } do
				Nodes.fire(Nodes.as(w.find("Format/" .. format), "TextButton").Activated)
				expect(w.find(if format == "hsv" then "FieldH" else "FieldHex") ~= nil):toBe(true)
			end
			Nodes.fire(Nodes.as(w.find("Modes/swatches"), "TextButton").Activated)
			Nodes.fire(Nodes.as(w.find("Format/rgb"), "TextButton").Activated)
			expect(w.find("Swatches")):toBe(swatches)
			expect(w.find("FieldR")):toBe(rgb)
			Nodes.fire(Nodes.as(w.find("Modes/sliders"), "TextButton").Activated)
			Nodes.fire(Nodes.as(w.find("Format/hex"), "TextButton").Activated)
			opened:set(false)
			expect(w.find("Panel")):toBe(nil)
			local released = w.engine.census()
			expect(released.live):toBe(closed.live)
			expect(released.connections):toBe(closed.connections)
			opened:set(true)
			expect(w.find("Sliders") ~= nil and w.find("FieldHex") ~= nil):toBe(true)
			expect(w.find("Swatches")):toBe(nil)
			expect(w.find("FieldR")):toBe(nil)
			w.stop()
		end)
		scenario("the readout leads with a wide preview and lays its fields out in equal columns", function()
			local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
			local w = world({
				value = cell,
				onChange = change,
				style = "inline",
				modes = { "swatches", "brick" },
			})
			local E = w.E
			local preview = Nodes.as(w.find("Readout/Head/Preview"), "Frame")
			expect(preview.Size.X.Offset > preview.Size.Y.Offset):toBe(true)
			expect(preview.Size.Y.Offset):toBe(44)
			local format = Nodes.as(w.find("Readout/Head/Format"), "ScrollingFrame")
			expect(assert(format:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(E.UIFlexMode.Fill)
			local rgbLayer = Nodes.as(w.find("Readout/Values/FieldsRGB"), "CanvasGroup")
			local fields = assert(rgbLayer:FindFirstChild("Content"))
			expect(assert(fields:FindFirstChildWhichIsA("UIListLayout")).HorizontalFlex):toBe(E.UIFlexAlignment.Fill)
			for _, name in { "FieldR", "FieldG", "FieldB" } do
				local size = Nodes.as(fields:FindFirstChild(name), "Frame").Size
				expect(`{name} {size.X.Scale} {size.X.Offset}`):toBe(`{name} 0 0`)
			end
			local rgb = Nodes.as(w.find("FieldR"), "Frame")
			local hsv = Nodes.as(w.find("FieldsHSV"), "CanvasGroup")
			local values = Nodes.as(w.find("Readout/Values"), "Frame")
			expect(values.AutomaticSize):toBe(E.AutomaticSize.Y)
			expect(rgbLayer.AutomaticSize):toBe(E.AutomaticSize.Y)
			expect(hsv.GroupTransparency):toBe(1)
			expect(hsv.Interactable):toBe(false)
			Nodes.fire(Nodes.as(w.find("Format/hsv"), "TextButton").Activated)
			expect(hsv.GroupTransparency):toBe(0)
			expect(hsv.Interactable):toBe(true)
			expect(rgbLayer.GroupTransparency):toBe(1)
			Nodes.fire(Nodes.as(w.find("Format/rgb"), "TextButton").Activated)
			expect(w.find("FieldR")):toBe(rgb)
			expect(rgbLayer.GroupTransparency):toBe(0)
			Nodes.fire(Nodes.as(w.find("Readout/Head/Format/hex"), "TextButton").Activated)
			expect(Nodes.as(w.find("Readout/Values/FieldsHex/Content/FieldHex"), "Frame").Size.X.Scale):toBe(1)
			expect(values.AutomaticSize):toBe(E.AutomaticSize.Y)
			w.stop()
		end)
	end)

	verifyHarness:suite("native ColorPicker panel fit", function()
		local scenario = Cases.harness(verifyHarness, "native_color_picker::native ColorPicker panel fit::")
		scenario("the technique fits the scroll window, never the width under the scrollbar", function()
			local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
			local w = world({ value = cell, onChange = change, modes = { "swatches", "brick" } })
			w.size(w.screen, 1200, 900)
			w.size(w.find("Well"), 44, 44)
			w.open()
			local body = Nodes.as(w.find("Body"), "ScrollingFrame")
			expect(body.VerticalScrollBarInset):toBe(w.E.ScrollBarInset.ScrollBar)
			w.engine.environment.poke(body, "AbsoluteWindowSize", V2(376, 300))
			local size = Nodes.as(w.find("Technique"), "Frame").Size
			expect(`{size.X.Scale} {size.X.Offset}`):toBe("0 376")
			local probe = assert(Nodes.as(w.find("Technique"), "Frame"):FindFirstChild("LayoutUnit"))
			w.engine.environment.poke(probe, "AbsoluteSize", V2(50, 0.5))
			size = Nodes.as(w.find("Technique"), "Frame").Size
			expect(`under a 0.5 UIScale {size.X.Scale} {size.X.Offset}`):toBe("under a 0.5 UIScale 0 752")
			w.engine.environment.poke(body, "AbsoluteWindowSize", V2(340, 300))
			expect(Nodes.as(w.find("Technique"), "Frame").Size.X.Offset):toBe(680)
			w.stop()
		end)

		scenario("the Sliders tracks start at one x: the labels share the widest label's column", function()
			local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
			local w = world({ value = cell, onChange = change, style = "inline", modes = { "sliders" } })
			local widths: { [string]: number } = { Hue = 24, Saturation = 70, Brightness = 76 }
			for name, width in widths do
				w.engine.environment.poke(assert(w.find(`Sliders/{name}/Label`)), "TextBounds", V2(width, 18))
			end
			for name in widths do
				local label = Nodes.as(w.find(`Sliders/{name}/Label`), "TextLabel")
				local pad = assert(label:FindFirstChildWhichIsA("UIPadding"))
				local inset = pad.PaddingLeft.Offset + pad.PaddingRight.Offset
				expect(`{name} {label.Size.X.Offset}`):toBe(`{name} {76 + inset}`)
			end
			w.stop()
		end)

		scenario("swatch columns follow the native target floor when input and width change", function()
			local value = Compose.cell(Color3.fromRGB(255, 0, 0))
			local w = world({ value = value, style = "inline", modes = { "swatches" } }, { tenFoot = true })
			w.engine.environment.poke(w.input, "GamepadEnabled", true)
			w.size(w.find("Body"), 556, 400)
			expect(w.cells()[1].Size.X.Offset):toBe(66)
			expect(w.cells()[1].Size.Y.Offset):toBe(66)
			expect(Nodes.as(w.find("Swatches"), "Frame").Size.X.Offset):toBe(556)
			expect(#w.cells()):toBe(48)
			w.size(w.find("Body"), 276, 400)
			expect(Nodes.as(w.find("Swatches"), "Frame").Size.X.Offset):toBe(276)
			expect(#w.cells()):toBe(24)
			w.engine.environment.poke(w.input, "GamepadEnabled", false)
			expect(w.cells()[1].Size.X.Offset):toBe(44)
			expect(Nodes.as(w.find("Swatches"), "Frame").Size.X.Offset):toBe(236)
			expect(#w.cells()):toBe(30)
			w.stop()
		end)

		scenario("an inactive technique reserves at most the body's room, so a short one never scrolls", function()
			local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
			local w = world({ value = cell, onChange = change, modes = { "swatches", "brick" } })
			w.size(w.screen, 1200, 700)
			w.size(w.find("Well"), 44, 44, 0, 0)
			w.open()
			w.size(w.find("Modes"), 380, 44)
			w.size(w.find("Readout"), 380, 140)
			w.size(w.find("ShowSwatches"), 380, 180)
			w.size(w.find("ShowBricks"), 380, 800)
			local body = Nodes.as(w.find("Body"), "ScrollingFrame").Size.Y.Offset
			expect(body < 800):toBe(true)
			expect(Nodes.as(w.find("Technique"), "Frame").Size.Y.Offset):toBe(180)
			Nodes.fire(Nodes.as(w.find("Modes/brick"), "TextButton").Activated)
			expect(Nodes.as(w.find("Technique"), "Frame").Size.Y.Offset):toBe(800)
			expect(Nodes.as(w.find("Body"), "ScrollingFrame").Size.Y.Offset):toBe(body)
			w.stop()
		end)
	end)

	return nil
end
