--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
	type Use = <T>(ReadOnlyValue<T>) -> T

	local Facet = require("../src")
	local Roblox = require("./lib/native_engine").types
	local engineLib = require("./lib/native_engine")
	local Compose: ComposeModule = Facet.Compose
	local expect = Verify.expect
	local Color3 = Roblox.Color3
	local V2 = Roblox.Vector2.new
	local colorValue = require("../src/ui/color_value")({ Color3 = Color3, BrickColor = Roblox.BrickColor })

	local function hex(c: Color3): string
		return if c == nil then "nil" else colorValue.hex(c)
	end

	local deep = Nodes.find

	local function under(root: Instance, path: string): Instance?
		local at: Instance? = root
		for name in string.gmatch(path, "[^/]+") do
			if at == nil then
				return nil
			end
			at = deep(at, name)
		end
		return at
	end

	local function caller(initial: Color3, accept: boolean?): (Facet.Value<Color3>, { Color3 }, (Color3) -> ())
		local cell = Compose.cell(initial)
		local seen: { Color3 } = {}
		return cell,
			seen,
			function(next: Color3)
				table.insert(seen, next)
				if accept ~= false then
					cell:set(next)
				end
			end
	end

	type WorldOptions = {
		tenFoot: boolean?,
		preferred: Enum.PreferredInput?,
		theme: typeof(require("@repo/tools/typecheck/aliases").ThemePackage)?,
		build: ((FacetControls, RobloxHost) -> Instance)?,
	}

	local function world(
		spec: typeof(require("@repo/tools/typecheck/aliases").ColorPickerProps),
		options: WorldOptions?
	)
		local o: WorldOptions = options or {}
		local engine: engineLib.Engine = engineLib.new()
		local E = engine.types.Enum
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local gui = engine.new("GuiService")
		if o.tenFoot then
			engine.environment.fakeOn(gui, "IsTenFootInterface", function()
				return true
			end)
		end
		local input = engine.new("UserInputService")
		engine.environment.poke(input, "PreferredInput", o.preferred or E.PreferredInput.KeyboardAndMouse)
		engine.environment.fakeOn(input, "IsKeyDown", function()
			return false
		end)
		engine.environment.fakeOn(input, "IsGamepadButtonDown", function()
			return false
		end)
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)

		local types = engine.types
		local UI: FacetControls = Facet.controls(runtime, {
			types = types,
			services = { GuiService = gui, UserInputService = input },
			guiService = gui,
			theme = o.theme,
		})
		local target = engine.new("Folder")
		local Host = Facet.host(runtime)
		local stop, screen = Nodes.mount(runtime, function()
			return Host.ScreenGui {
				Host.Frame "Col" {
					if o.build then o.build(UI, Host) else UI.ColorPicker "P"(spec),
					UI.Button "Other" { label = "Other" },
				},
			}
		end, target, "ScreenGui")
		local root = deep(screen, "P")
		local w = {
			engine = engine,
			runtime = runtime,
			gui = gui,
			input = input,
			screen = screen,
			E = E,
			UI = UI,
			root = root,
		}
		function w.find(name: string): Instance?
			return under(screen, name)
		end
		function w.attr(name: string): unknown
			return assert(root):GetAttribute(name)
		end
		function w.level(name: string): number
			return assert(tonumber(w.attr(name)))
		end
		local function whole(name: string): number
			return math.floor(w.level(name) + 0.5)
		end
		function w.hsv(): string
			return `{whole("hue")},{whole("saturation")},{whole("brightness")}`
		end
		function w.open()
			Nodes.fire(Nodes.as(w.find("Well"), "TextButton").Activated)
		end
		function w.cells(name: string?): { GuiButton }
			local grid = Nodes.as(w.find(name or "Swatches"), "Frame")
			local out: { GuiButton } = {}
			for _, child in grid:GetChildren() do
				if child:IsA("GuiButton") and child.Name ~= "LayoutUnit" then
					table.insert(out, child)
				end
			end
			table.sort(out, function(a: { LayoutOrder: number }, b: { LayoutOrder: number })
				return a.LayoutOrder < b.LayoutOrder
			end)
			return out
		end
		function w.action(name: string): InputAction?
			for _, context in screen:GetChildren() do
				if context:IsA("InputContext") and context.Enabled then
					local found = context:FindFirstChild(name)
					if found then
						return Nodes.as(found, "InputAction")
					end
				end
			end
			return nil
		end
		function w.press(name: string, count: number?): number
			local pressed = 0
			for _ = 1, count or 1 do
				local found = w.action(name)
				if found then
					Nodes.fire(found.Pressed)
					Nodes.fire(found.Released)
					pressed += 1
				end
			end
			return pressed
		end
		function w.size(node: Instance?, width: number, height: number, x: number?, y: number?)
			w.engine.environment.poke(assert(node), "AbsoluteSize", V2(width, height))
			w.engine.environment.poke(assert(node), "AbsolutePosition", V2(x or 0, y or 0))
		end
		function w.typeInto(field: TextBox, text: string)
			field:CaptureFocus()
			field.Text = text
			field:ReleaseFocus(true)
		end
		function w.stop()
			stop()
			runtime:dispose()
		end
		return w
	end

	type World = typeof(world(nil :: never))

	verifyHarness:suite("native ColorPicker colour values", function()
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
		verifyHarness:case("a saturation round trip through the Sliders tab returns to the hue the player set", {
			id = "native_color_picker::native ColorPicker colour values::a saturation round trip through the Sliders tab returns to the hue the player set",
			run = function()
				local set = Color3.fromHSV(200 / 360, 1, 1)
				local cell, _, change = caller(set)
				local w =
					world({ value = cell, onChange = change, style = "inline" :: "inline", modes = { "sliders" } })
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
			end,
		})

		verifyHarness:case(
			"the readout format segments fill a fixed row height, so the row cannot grow with its own segments",
			{
				id = "native_color_picker::native ColorPicker colour values::the readout format segments fill a fixed row height, so the row cannot grow with its own segments",
				run = function()
					local cell, _, change = caller(Color3.new(1, 0, 0))
					local w =
						world({ value = cell, onChange = change, style = "inline" :: "inline", modes = { "sliders" } })
					local format = Nodes.as(w.find("Format"), "ScrollingFrame")
					expect(format.AutomaticSize.Name):toBe("None")
					expect(assert(format:FindFirstChildWhichIsA("UIFlexItem")).FlexMode.Name):toBe("Fill")
					expect(format.Size.Y.Scale):toBe(0)
					expect(format.Size.Y.Offset >= 44):toBe(true)
					local segment = Nodes.as(w.find("Format/hex"), "TextButton")
					expect(segment.Size.Y.Scale):toBe(0)
					expect(segment.Size.Y.Offset):toBe(format.Size.Y.Offset - 6)
					w.stop()
				end,
			}
		)

		verifyHarness:case(
			"switching the readout twenty times never moves canonical, and a hex commit is the only write",
			{
				id = "native_color_picker::native ColorPicker colour values::switching the readout twenty times never moves canonical, and a hex commit is the only write",
				run = function()
					local start = Color3.fromHSV(0.61, 0.37, 0.83)
					local cell, seen, change = caller(start)
					local w =
						world({ value = cell, onChange = change, style = "inline" :: "inline", modes = { "sliders" } })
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
				end,
			}
		)
	end)

	verifyHarness:suite("native ColorPicker well and panel", function()
		verifyHarness:case("starts the phone palette at its available width and retains it through zero geometry", {
			id = "native_color_picker::native ColorPicker well and panel::starts the phone palette at its available width and retains it through zero geometry",
			run = function()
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
			end,
		})
		verifyHarness:case(
			"the well opens an anchored panel on a roomy pointer screen; a refused swatch never paints",
			{
				id = "native_color_picker::native ColorPicker well and panel::the well opens an anchored panel on a roomy pointer screen; a refused swatch never paints",
				run = function()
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
				end,
			}
		)

		verifyHarness:case(
			"every technique shares a bounded height and a long brick list scrolls inside it, on a pointer panel and a phone sheet",
			{
				id = "native_color_picker::native ColorPicker well and panel::every technique shares a bounded height and a long brick list scrolls inside it, on a pointer panel and a phone sheet",
				run = function()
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
				end,
			}
		)

		verifyHarness:case("the panel's height follows its room, never a height it once measured", {
			id = "native_color_picker::native ColorPicker well and panel::the panel's height follows its room, never a height it once measured",
			run = function()
				local cell, _, change = caller(Color3.fromRGB(46, 125, 255))
				local modes = { "swatches", "spectrum", "sliders", "brick" }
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
			end,
		})

		verifyHarness:case("a single mode keeps its natural height without reserving unused tabs", {
			id = "native_color_picker::native ColorPicker well and panel::a single mode keeps its natural height without reserving unused tabs",
			run = function()
				local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
				local w = world({ value = cell, onChange = change, modes = { "sliders" } })
				w.size(w.screen, 900, 900)
				w.size(w.find("Well"), 44, 44)
				w.open()
				w.size(w.find("ShowSliders"), 380, 148)
				expect(w.find("Modes")):toBe(nil)
				expect(Nodes.as(w.find("Body"), "ScrollingFrame").Size.Y.Offset):toBe(148)
				w.stop()
			end,
		})

		verifyHarness:case(
			"an accepted swatch commits once, marks the cell, and the swatch grid lays out rows of eight",
			{
				id = "native_color_picker::native ColorPicker well and panel::an accepted swatch commits once, marks the cell, and the swatch grid lays out rows of eight",
				run = function()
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
					expect(`{layout.Wraps} {layout.FillDirection.Name} {layout.Padding.Offset}`):toBe(
						"true Horizontal 4"
					)
					for index, node in cells do
						expect(node.LayoutOrder):toBe(index)
						expect(node.Selectable):toBe(true)
					end
					w.engine.environment.poke(assert(w.find("Body")), "AbsoluteWindowSize", V2(300, 0))
					expect((w.attr("columns"))):toBe(6)
					expect(#w.cells()):toBe(36)
					w.stop()
				end,
			}
		)

		verifyHarness:case("a stated palette proposes its own Color3 and has no entry fields", {
			id = "native_color_picker::native ColorPicker well and panel::a stated palette proposes its own Color3 and has no entry fields",
			run = function()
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
				local open = world({ value = Compose.cell(red), style = "inline" :: "inline", modes = { "swatches" } })
				expect(open.screen:FindFirstChild("Readout", true) ~= nil):toBe(true)
				open.stop()
			end,
		})

		verifyHarness:case(
			"saved colours: + proposes the current colour once; Edit removes by activate or Delete and hands the ring on",
			{
				id = "native_color_picker::native ColorPicker well and panel::saved colours: + proposes the current colour once; Edit removes by activate or Delete and hands the ring on",
				run = function()
					local cell, _, change = caller(Color3.fromRGB(10, 200, 30))
					local initialList: { Color3 | Facet.ColorSwatch } =
						{ Color3.fromRGB(255, 0, 0), Color3.fromRGB(0, 0, 255) }
					local list = Compose.cell(initialList)
					local saved, removed = {}, {}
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
				end,
			}
		)

		verifyHarness:case("without draft every change commits live and B or an outside tap only closes, keeping it", {
			id = "native_color_picker::native ColorPicker well and panel::without draft every change commits live and B or an outside tap only closes, keeping it",
			run = function()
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
			end,
		})

		verifyHarness:case(
			"draft: B and an outside tap discard, restoring the open-time colour; a caller write re-bases it",
			{
				id = "native_color_picker::native ColorPicker well and panel::draft: B and an outside tap discard, restoring the open-time colour; a caller write re-bases it",
				run = function()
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
				end,
			}
		)

		verifyHarness:case("draft: gestures propose live but commit nothing; Apply commits once and Cancel restores", {
			id = "native_color_picker::native ColorPicker well and panel::draft: gestures propose live but commit nothing; Apply commits once and Cancel restores",
			run = function()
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
			end,
		})

		verifyHarness:case(
			"opens as a sheet with Done on a compact touch screen, and a centred sheet at ten feet with the plane",
			{
				id = "native_color_picker::native ColorPicker well and panel::opens as a sheet with Done on a compact touch screen, and a centred sheet at ten feet with the plane",
				run = function()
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
				end,
			}
		)
	end)

	verifyHarness:suite("native ColorPicker spectrum plane", function()
		local function spectrum(options: WorldOptions?): (World, Facet.Value<Color3>, { string })
			local cell, _, change = caller(Color3.fromHSV(0.5, 0.5, 0.5))
			local commits: { string } = {}
			local w = world({
				value = cell,
				onChange = change,
				style = "inline" :: "inline",
				modes = { "spectrum" },
				onCommit = function(c: Color3)
					table.insert(commits, hex(c))
				end,
			}, options)
			w.size(w.find("Plane"), 200, 176, 0, 0)
			w.size(w.find("Plane/Surface"), 200, 176, 0, 0)
			return w, cell, commits
		end

		verifyHarness:case("a drag tracks 1:1 in saturation and value, keeps the hue, and commits once at release", {
			id = "native_color_picker::native ColorPicker spectrum plane::a drag tracks 1:1 in saturation and value, keeps the hue, and commits once at release",
			run = function()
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
			end,
		})

		verifyHarness:case("a gamepad A on the selected plane is not a drag: the colour stays until the stick steers", {
			id = "native_color_picker::native ColorPicker spectrum plane::a gamepad A on the selected plane is not a drag: the colour stays until the stick steers",
			run = function()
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
			end,
		})

		verifyHarness:case("the native drag detector follows the plane through a tab round trip", {
			id = "native_color_picker::native ColorPicker spectrum plane::the native drag detector follows the plane through a tab round trip",
			run = function()
				local cell, _, change = caller(Color3.fromHSV(0.5, 0.5, 0.5))
				local w = world({
					value = cell,
					onChange = change,
					style = "inline" :: "inline",
					modes = { "spectrum", "sliders" },
				})
				local surface = Nodes.as(w.find("Plane/Surface"), "Frame")
				w.size(surface, 200, 176)
				local function driveTo(fx: number)
					local drag =
						assert(Nodes.as(w.find("Plane/Surface"), "Frame"):FindFirstChildWhichIsA("UIDragDetector"))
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
			end,
		})

		verifyHarness:case("losing the pointer class mid-drag restores where the drag began", {
			id = "native_color_picker::native ColorPicker spectrum plane::losing the pointer class mid-drag restores where the drag began",
			run = function()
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
			end,
		})

		verifyHarness:case(
			"on touch the preview leads the panel, and a drag shows the colour in a bubble above the finger",
			{
				id = "native_color_picker::native ColorPicker spectrum plane::on touch the preview leads the panel, and a drag shows the colour in a bubble above the finger",
				run = function()
					local probe = world({ value = Compose.cell(Color3.new(1, 0, 0)), onChange = function() end })
					local E = probe.E
					probe.stop()
					local w, cell = spectrum({ preferred = E.PreferredInput.Touch })
					expect(
						Nodes.as(w.find("Readout"), "Frame").LayoutOrder < Nodes.as(w.find("Body"), "Frame").LayoutOrder
					):toBe(true)
					expect(
						Nodes.as(w.find("Body"), "Frame"):IsA("Frame")
							and Nodes.as(w.find("Body"), "Frame").Size.X.Scale == 1
					):toBe(true)
					expect((w.screen:FindFirstChild("Bubble"))):toBe(nil)
					local drag =
						assert(Nodes.as(w.find("Plane/Surface"), "Frame"):FindFirstChildWhichIsA("UIDragDetector"))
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
					for _, point in
						{ V2(0, 0), V2(40, 12), V2(100, 30), V2(160, 20), V2(200, 0), V2(200, 176), V2(0, 176) }
					do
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
				end,
			}
		)

		verifyHarness:case(
			"the touch bubble follows screen geometry and scaling outside clipped ancestors, and leaves with its owner",
			{
				id = "native_color_picker::native ColorPicker spectrum plane::the touch bubble follows screen geometry and scaling outside clipped ancestors, and leaves with its owner",
				run = function()
					local E = Roblox.Enum
					local w = spectrum({ preferred = E.PreferredInput.Touch })
					local plane = Nodes.as(w.find("Plane"), "Frame")
					Nodes.as(w.find("Body"), "Frame").ClipsDescendants = true
					Nodes.as(w.find("Panel"), "Frame").ClipsDescendants = true
					w.size(w.screen, 600, 600, 10, 20)
					w.size(plane, 400, 352, 60, 120)
					w.size(w.find("Plane/Surface"), 400, 352, 60, 120)
					local drag =
						assert(Nodes.as(w.find("Plane/Surface"), "Frame"):FindFirstChildWhichIsA("UIDragDetector"))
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
				end,
			}
		)

		verifyHarness:case(
			"the touch bubble goes beside the finger only when the screen has no room above, and stays within its edges",
			{
				id = "native_color_picker::native ColorPicker spectrum plane::the touch bubble goes beside the finger only when the screen has no room above, and stays within its edges",
				run = function()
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
				end,
			}
		)

		verifyHarness:case("the right stick steers the plane only while it holds focus, and a live hint says so", {
			id = "native_color_picker::native ColorPicker spectrum plane::the right stick steers the plane only while it holds focus, and a live hint says so",
			run = function()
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
			end,
		})
	end)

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
		verifyHarness:case("alpha mounts opacity, writes #RRGGBBAA, and shows the checker under a translucent colour", {
			id = "native_color_picker::native ColorPicker alpha, empty, disabled and refusals::alpha mounts opacity, writes #RRGGBBAA, and shows the checker under a translucent colour",
			run = function()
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
			end,
		})

		verifyHarness:case("Bricks mounts on first visit and refreshes selection after a hidden color change", {
			id = "native_color_picker::native ColorPicker alpha, empty, disabled and refusals::Bricks mounts on first visit and refreshes selection after a hidden color change",
			run = function()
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
			end,
		})

		verifyHarness:case("the Bricks tab names the chosen brick in a field above its grid", {
			id = "native_color_picker::native ColorPicker alpha, empty, disabled and refusals::the Bricks tab names the chosen brick in a field above its grid",
			run = function()
				local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
				local w = world({ value = cell, onChange = change, style = "inline" :: "inline", modes = { "brick" } })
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
			end,
		})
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
		verifyHarness:case("modes and formats mount on first visit and release on close", {
			id = "native_color_picker::native ColorPicker cells, tabs and readout::modes and formats mount on first visit and release on close",
			run = function()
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
					local labels: { [string]: string } =
						{ spectrum = "Spectrum", sliders = "Sliders", brick = "Bricks" }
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
			end,
		})
		verifyHarness:case("the readout leads with a wide preview and lays its fields out in equal columns", {
			id = "native_color_picker::native ColorPicker cells, tabs and readout::the readout leads with a wide preview and lays its fields out in equal columns",
			run = function()
				local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
				local w = world({
					value = cell,
					onChange = change,
					style = "inline" :: "inline",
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
				expect(assert(fields:FindFirstChildWhichIsA("UIListLayout")).HorizontalFlex):toBe(
					E.UIFlexAlignment.Fill
				)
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
			end,
		})
	end)

	verifyHarness:suite("native ColorPicker panel fit", function()
		verifyHarness:case("the technique fits the scroll window, never the width under the scrollbar", {
			id = "native_color_picker::native ColorPicker panel fit::the technique fits the scroll window, never the width under the scrollbar",
			run = function()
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
			end,
		})

		verifyHarness:case("the Sliders tracks start at one x: the labels share the widest label's column", {
			id = "native_color_picker::native ColorPicker panel fit::the Sliders tracks start at one x: the labels share the widest label's column",
			run = function()
				local cell, _, change = caller(Color3.fromRGB(255, 0, 0))
				local w =
					world({ value = cell, onChange = change, style = "inline" :: "inline", modes = { "sliders" } })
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
			end,
		})

		verifyHarness:case("swatch columns follow the native target floor when input and width change", {
			id = "native_color_picker::native ColorPicker panel fit::swatch columns follow the native target floor when input and width change",
			run = function()
				local value = Compose.cell(Color3.fromRGB(255, 0, 0))
				local w = world(
					{ value = value, style = "inline" :: "inline", modes = { "swatches" } },
					{ tenFoot = true }
				)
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
			end,
		})

		verifyHarness:case("an inactive technique reserves at most the body's room, so a short one never scrolls", {
			id = "native_color_picker::native ColorPicker panel fit::an inactive technique reserves at most the body's room, so a short one never scrolls",
			run = function()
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
			end,
		})
	end)

	return nil
end
