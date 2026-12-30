--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local Roblox = require("./lib/native_engine").types
	local Compose = require("./native_color_picker_fixtures").Compose
	local expect = require("./native_color_picker_fixtures").expect
	local Color3 = require("./native_color_picker_fixtures").Color3
	local V2 = require("./native_color_picker_fixtures").V2
	local hex = require("./native_color_picker_fixtures").hex
	local caller = require("./native_color_picker_fixtures").caller
	local world = require("./native_color_picker_fixtures").world
	local scenario = Cases.harness(verifyHarness, "native_color_picker::native ColorPicker well and panel::")

	scenario("starts the phone palette at its available width and retains it through zero geometry", function()
		local w = world({ value = Compose.cell(Color3.fromRGB(255, 0, 0)) }, {
			preferred = Roblox.Enum.PreferredInput.Touch,
		})
		w.size(w.screen, 390, 844)
		w.open()
		expect(w.attr("columns")):toBe(7)
		local first = w.cells()[2]
		w.engine.environment.poke(assert(w.find("Body")), "AbsoluteWindowSize", V2(342, 264))
		expect(w.cells()[2]):toBe(first)
		w.engine.environment.poke(assert(w.find("Body")), "AbsoluteWindowSize", V2(0, 0))
		expect(w.attr("columns")):toBe(7)
		expect(w.cells()[2]):toBe(first)
		w.engine.environment.poke(assert(w.find("Body")), "AbsoluteWindowSize", V2(300, 264))
		expect(w.attr("columns")):toBe(6)
		expect(#w.cells()):toBe(36)
		w.stop()
	end)

	scenario("the well opens an anchored panel on a roomy pointer screen; a refused swatch never paints", function()
		local cell, seen, change = caller(Color3.fromRGB(255, 0, 0), false)
		local w = world({ value = cell, onChange = change })
		w.size(w.screen, 900, 900)
		w.size(w.find("Well"), 44, 44)
		w.open()
		expect((w.attr("presented"))):toBe(true)
		expect((w.attr("placement"))):toBe("bottom")
		local panel = Nodes.as(w.find("Panel"), "Frame")
		expect((panel:HasTag("facet-panel"))):toBe(true)
		expect(panel.Position.Y.Offset):toBe(48)
		local cells = w.cells()
		expect(#cells):toBe(48)
		local held = w.hsv()
		Nodes.fire(cells[20].Activated)
		expect(#seen):toBe(1)
		expect((w.hsv())):toBe(held)
		expect((hex(cell:peek()))):toBe("#FF0000")
		expect((hex(Nodes.as(w.find("Well/Swatch"), "Frame").BackgroundColor3))):toBe("#FF0000")
		expect((hex(Nodes.as(w.find("Readout/Preview"), "Frame").BackgroundColor3))):toBe("#FF0000")
		expect((cells[20]:GetAttribute("selected"))):toBe(false)
		w.stop()
	end)

	scenario(
		"every technique shares a bounded height and a long brick list scrolls inside it, on a pointer panel and a phone sheet",
		function()
			local cases: { { touch: boolean, w: number, h: number, modes: { "swatches" | "spectrum" | "sliders" | "brick" } } } =
				{
					{ touch = false, w = 900, h = 900, modes = { "swatches", "spectrum", "sliders", "brick" } },
					{ touch = true, w = 390, h = 844, modes = { "swatches", "spectrum", "sliders" } },
				}
			for _, case in cases do
				local cell, _, change = caller(Color3.fromRGB(46, 125, 255))
				local probe = world({ value = cell, onChange = change, modes = case.modes })
				local E = probe.E
				probe.stop()
				local w = world(
					{ value = cell, onChange = change, modes = case.modes },
					{ preferred = if case.touch then E.PreferredInput.Touch else nil }
				)
				w.size(w.screen, case.w, case.h)
				w.size(w.find("Well"), 44, 44)
				w.open()
				expect((w.attr("placement"))):toBe(if case.touch then "sheet" else "bottom")
				local heights = { 180, 300, 240, 500 }
				for index, mode in case.modes do
					local labels: { [string]: string } = {
						swatches = "Swatches",
						spectrum = "Spectrum",
						sliders = "Sliders",
						brick = "Bricks",
					}
					local label = labels[mode]
					w.size(w.find("Show" .. assert(label)), 300, heights[index])
				end
				local reserved = 6 * 44 + 5 * 4
				for index, mode in case.modes do
					Nodes.fire(Nodes.as(w.find("Modes/" .. mode), "TextButton").Activated)
					expect((w.attr("mode"))):toBe(mode)
					expect(`{case.w} {mode} {Nodes.as(w.find("Body"), "ScrollingFrame").Size.Y.Offset}`):toBe(
						`{case.w} {mode} {reserved}`
					)
					expect(Nodes.as(w.find("Technique"), "Frame").Size.Y.Offset):toBe(heights[index])
				end
				w.stop()
			end
		end
	)

	scenario("the panel's height follows its room, never a height it once measured", function()
		local cell, _, change = caller(Color3.fromRGB(46, 125, 255))
		local modes: { Facet.ColorPickerMode } = { "swatches", "spectrum", "sliders", "brick" }
		local w = world({ value = cell, onChange = change, modes = modes })
		w.size(w.screen, 900, 900)
		w.size(w.find("Well"), 44, 44)
		w.open()
		w.size(w.find("Modes"), 404, 44)
		w.size(w.find("Readout"), 404, 140)
		w.size(w.find("ShowSwatches"), 380, 290)
		w.size(w.find("ShowBricks"), 380, 600)
		local function height(): number
			return Nodes.as(w.find("Body"), "ScrollingFrame").Size.Y.Offset
		end
		local before = height()
		expect(before):toBe(6 * 44 + 5 * 4)
		w.size(w.screen, 900, 420)
		expect(height() < before):toBe(true)
		w.size(w.screen, 900, 900)
		for _, mode in modes do
			Nodes.fire(Nodes.as(w.find("Modes/" .. mode), "TextButton").Activated)
			expect(`{mode} {height()}`):toBe(`{mode} {before}`)
		end
		w.stop()
	end)

	scenario("a single mode keeps its natural height without reserving unused tabs", function()
		local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
		local w = world({ value = cell, onChange = change, modes = { "sliders" } })
		w.size(w.screen, 900, 900)
		w.size(w.find("Well"), 44, 44)
		w.open()
		w.size(w.find("ShowSliders"), 380, 148)
		expect(w.find("Modes")):toBe(nil)
		expect(Nodes.as(w.find("Body"), "ScrollingFrame").Size.Y.Offset):toBe(148)
		w.stop()
	end)

	scenario("an accepted swatch commits once, marks the cell, and the swatch grid lays out rows of eight", function()
		local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
		local commits = {}
		local w = world({
			value = cell,
			onChange = change,
			onCommit = function(c: Color3)
				table.insert(commits, hex(c))
			end,
		})
		w.open()
		local cells = w.cells()
		expect((w.attr("columns"))):toBe(8)
		Nodes.fire(cells[3].Activated)
		local chosen = hex(cell:peek())
		expect((table.concat(commits, ","))):toBe(chosen)
		expect(cells[3]:FindFirstChild("Check") ~= nil):toBe(true)
		expect((cells[3]:GetAttribute("selected"))):toBe(true)
		expect(cells[4]:FindFirstChild("Check")):toBeNil()
		local grid = Nodes.as(w.find("Swatches"), "Frame")
		expect(grid.Size.X.Offset):toBe(8 * 44 + 7 * 4)
		local layout = assert(grid:FindFirstChildWhichIsA("UIListLayout"))
		expect(`{layout.Wraps} {layout.FillDirection.Name} {layout.Padding.Offset}`):toBe("true Horizontal 4")
		for index, node in cells do
			expect(node.LayoutOrder):toBe(index)
			expect(node.Selectable):toBe(true)
		end
		w.engine.environment.poke(assert(w.find("Body")), "AbsoluteWindowSize", V2(300, 0))
		expect((w.attr("columns"))):toBe(6)
		expect(#w.cells()):toBe(36)
		w.stop()
	end)

	scenario("a stated palette proposes its own Color3 and has no entry fields", function()
		local red = Color3.new(1, 0.27450981736183169, 0.3529411852359772)
		local cyan = Color3.new(0.1411764770746231, 0.8980392217636108, 1)
		local cell, _, change = caller(cyan)
		local committed: { Color3 } = {}
		local w = world({
			value = cell,
			onChange = change,
			onCommit = function(c: Color3)
				table.insert(committed, c)
			end,
			style = "inline",
			modes = { "swatches" },
			swatches = { { color = red, label = "Red" }, { color = cyan, label = "Cyan" } },
		})
		Nodes.fire(w.cells()[1].Activated)
		expect(cell:peek() == red):toBe(true)
		expect(#committed):toBe(1)
		expect(committed[1] == red):toBe(true)
		expect(w.screen:FindFirstChild("Readout", true)):toBeNil()
		w.stop()
		local open = world({ value = Compose.cell(red), style = "inline", modes = { "swatches" } })
		expect(open.screen:FindFirstChild("Readout", true) ~= nil):toBe(true)
		open.stop()
	end)

	scenario(
		"saved colours: + proposes the current colour once; Edit removes by activate or Delete and hands the ring on",
		function()
			local cell, _, change = caller(Color3.fromRGB(10, 200, 30))
			local initialList: { Color3 | Facet.ColorSwatch } = { Color3.fromRGB(255, 0, 0), Color3.fromRGB(0, 0, 255) }
			local list = Compose.cell(initialList)
			local saved: { string } = {}
			local removed: { string } = {}
			local w = world({
				value = cell,
				onChange = change,
				swatches = list,
				onSaveSwatch = function(c: Color3)
					table.insert(saved, hex(c))
					local nextList = table.clone(list:peek())
					table.insert(nextList, c)
					list:set(nextList)
				end,
				onRemoveSwatch = function(item: { read key: string })
					table.insert(removed, item.key)
					local nextList = {}
					for _, c in list:peek() do
						if typeof(c) ~= "Color3" or hex(c) ~= item.key then
							table.insert(nextList, c)
						end
					end
					list:set(nextList)
				end,
			})
			w.open()
			local cells = w.cells()
			local plus = cells[#cells]
			expect(plus.Name):toBe("Save")
			expect((plus:GetAttribute("label"))):toBe("Save colour")
			expect(plus:FindFirstChild("Plus") ~= nil):toBe(true)
			Nodes.fire(plus.Activated)
			Nodes.fire(w.cells()[4].Activated)
			expect((table.concat(saved, ","))):toBe("#0AC81E")
			expect(#w.cells()):toBe(4)
			expect(w.cells()[4].Interactable):toBe(false)
			Nodes.fire(Nodes.as(w.find("Saved/Edit"), "TextButton").Activated)
			expect(Nodes.as(w.find("Saved/Edit"), "TextButton").Text):toBe("Done")
			local first = w.cells()[1]
			expect(Nodes.as(first:FindFirstChild("Remove"), "ImageLabel").Visible):toBe(true)
			expect((first:GetAttribute("label"))):toBe("Remove #FF0000")
			Nodes.fire(first.Activated)
			expect((table.concat(removed, ","))):toBe("#FF0000")
			expect((hex(cell:peek()))):toBe("#0AC81E")
			w.gui.SelectedObject = w.cells()[1]
			expect((w.press("ColorSwatchRemove"))):toBe(1)
			expect((table.concat(removed, ","))):toBe("#FF0000,#0000FF")
			expect(w.gui.SelectedObject):toBe(w.cells()[1])
			local keys = {}
			for _, binding in Nodes.as(w.action("ColorSwatchRemove"), "InputAction"):GetChildren() do
				table.insert(keys, Nodes.as(binding, "InputBinding").KeyCode.Name)
			end
			table.sort(keys)
			expect((table.concat(keys, " "))):toBe("Backspace ButtonX Delete")
			Nodes.fire(Nodes.as(w.find("Saved/Edit"), "TextButton").Activated)
			expect((w.action("ColorSwatchRemove"))):toBeNil()
			Nodes.fire(w.cells()[1].Activated)
			expect(#removed):toBe(2)
			w.stop()
		end
	)

	scenario("without draft every change commits live and B or an outside tap only closes, keeping it", function()
		local startColor = Color3.fromRGB(10, 20, 30)
		local cell, _, change = caller(startColor)
		local reasons, commits = {}, {}
		local w = world({
			value = cell,
			onChange = change,
			onCommit = function(c: Color3)
				table.insert(commits, hex(c))
			end,
			onDismiss = function(r: string)
				table.insert(reasons, r)
			end,
		})
		w.open()
		Nodes.fire(w.cells()[5].Activated)
		local picked = hex(cell:peek())
		expect(picked ~= hex(startColor)):toBe(true)
		expect((w.press("ModalBack"))):toBe(1)
		expect((w.attr("presented"))):toBe(false)
		expect((w.find("Panel"))):toBeNil()
		expect((hex(cell:peek()))):toBe(picked)
		expect((table.concat(commits, ","))):toBe(picked)
		w.open()
		Nodes.fire(w.cells()[6].Activated)
		local kept = hex(cell:peek())
		Nodes.fire(Nodes.as(w.find("DismissTarget"), "TextButton").Activated)
		expect((w.attr("presented"))):toBe(false)
		expect((hex(cell:peek()))):toBe(kept)
		expect((table.concat(reasons, ","))):toBe("cancel,outside")
		w.stop()
	end)

	scenario(
		"draft: B and an outside tap discard, restoring the open-time colour; a caller write re-bases it",
		function()
			local startColor = Color3.fromRGB(10, 20, 30)
			local cell, seen, change = caller(startColor)
			local w = world({ value = cell, onChange = change, draft = true })
			w.open()
			Nodes.fire(w.cells()[5].Activated)
			expect(hex(cell:peek()) ~= hex(startColor)):toBe(true)
			w.press("ModalBack")
			expect((hex(cell:peek()))):toBe(hex(startColor))
			expect((hex(seen[#seen]))):toBe(hex(startColor))
			w.open()
			Nodes.fire(w.cells()[6].Activated)
			Nodes.fire(Nodes.as(w.find("DismissTarget"), "TextButton").Activated)
			expect((hex(cell:peek()))):toBe(hex(startColor))
			w.open()
			local server = Color3.fromRGB(200, 100, 50)
			cell:set(server)
			Nodes.fire(w.cells()[7].Activated)
			expect(hex(cell:peek()) ~= hex(server)):toBe(true)
			w.press("ModalBack")
			expect((hex(cell:peek()))):toBe(hex(server))
			w.stop()
		end
	)

	scenario("draft: gestures propose live but commit nothing; Apply commits once and Cancel restores", function()
		local startColor = Color3.fromRGB(10, 20, 30)
		local cell, _, change = caller(startColor)
		local commits, reasons = {}, {}
		local w = world({
			value = cell,
			onChange = change,
			draft = true,
			onCommit = function(c: Color3)
				table.insert(commits, hex(c))
			end,
			onDismiss = function(r: string)
				table.insert(reasons, r)
			end,
		})
		w.open()
		expect((Nodes.as(w.find("Actions/Apply"), "TextButton"):HasTag("facet-accent"))):toBe(true)
		expect((Nodes.as(w.find("Actions/Cancel"), "TextButton"):HasTag("facet-accent"))):toBe(false)
		expect(Nodes.as(w.find("Actions"), "Frame").Visible):toBe(true)
		Nodes.fire(w.cells()[9].Activated)
		expect(#commits):toBe(0)
		Nodes.fire(Nodes.as(w.find("Actions/Cancel"), "TextButton").Activated)
		expect((hex(cell:peek()))):toBe(hex(startColor))
		expect(#commits):toBe(0)
		w.open()
		Nodes.fire(w.cells()[9].Activated)
		Nodes.fire(Nodes.as(w.find("Actions/Apply"), "TextButton").Activated)
		expect((table.concat(commits, ","))):toBe(hex(cell:peek()))
		expect((w.attr("presented"))):toBe(false)
		expect((table.concat(reasons, ","))):toBe("cancel,apply")
		w.stop()
	end)

	scenario(
		"opens as a sheet with Done on a compact touch screen, and a centred sheet at ten feet with the plane",
		function()
			local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
			local probe = world({ value = cell, onChange = change })
			local Touch = probe.E.PreferredInput.Touch
			probe.stop()
			local w = world({ value = cell, onChange = change }, { preferred = Touch })
			w.size(w.screen, 390, 844)
			w.size(w.find("Well"), 44, 44)
			w.open()
			expect((w.attr("placement"))):toBe("sheet")
			expect(w.find("Actions/Done") ~= nil):toBe(true)
			expect(Nodes.as(w.find("Actions"), "Frame").Visible):toBe(true)
			expect((w.find("Close"))):toBeNil()
			expect(Nodes.as(w.find("Scrim"), "ScrollingFrame").BackgroundTransparency < 1):toBe(true)
			local panel = Nodes.as(w.find("Panel"), "Frame")
			expect(panel.Size.X.Offset):toBe(390 - 24)
			Nodes.fire(Nodes.as(w.find("Modes/spectrum"), "TextButton").Activated)
			local surface = Nodes.as(w.find("Plane/Surface"), "Frame")
			w.size(surface, 300, 176, 30, 200)
			local top = panel.Position.Y.Offset
			local v0 = w.level("brightness")
			local drag = assert(surface:FindFirstChildWhichIsA("UIDragDetector"))
			Nodes.fire(drag.DragStart, V2(180, 200 + 176 * 0.2))
			for step = 1, 10 do
				Nodes.fire(drag.DragContinue, V2(180, 200 + 176 * (0.2 + step * 0.05)))
			end
			Nodes.fire(drag.DragEnd)
			expect(w.level("brightness") < v0 - 20):toBe(true)
			expect(panel.Position.Y.Offset):toBe(top)
			Nodes.fire(Nodes.as(w.find("Actions/Done"), "TextButton").Activated)
			expect((w.attr("presented"))):toBe(false)
			w.stop()
			local four = world(
				{ value = cell, onChange = change, modes = { "swatches", "spectrum", "sliders", "brick" } },
				{ preferred = Touch }
			)
			four.open()
			expect(four.find("Modes/brick") ~= nil):toBe(true)
			four.size(four.find("Modes"), 300, 44)
			expect(four.find("Modes") ~= nil):toBe(true)
			expect(four.find("Modes/brick") ~= nil):toBe(true)
			four.engine.environment.poke(assert(four.find("Modes/LabelMeasure")), "TextBounds", V2(220, 18))
			expect((four.find("Modes/brick"))):toBeNil()
			four.stop()
			local tv = world(
				{ value = cell, onChange = change, modes = { "spectrum", "swatches" } },
				{ preferred = Touch, tenFoot = true }
			)
			tv.size(tv.screen, 1920, 1080)
			tv.open()
			expect((tv.attr("placement"))):toBe("center")
			expect(tv.find("Plane/Surface") ~= nil):toBe(true)
			expect(Nodes.as(tv.find("Actions"), "Frame").Visible):toBe(true)
			local tvPanel = Nodes.as(tv.find("Panel"), "Frame")
			expect(tvPanel.Position.X.Offset * 2 + tvPanel.Size.X.Offset):toBe(1920)
			tv.stop()
		end
	)
end
