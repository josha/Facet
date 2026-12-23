--!strict
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FrameConstructor = typeof(require("@repo/tools/typecheck/aliases").FrameConstructor)

	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local engineLib = require("./lib/native_engine")
	local expect = Verify.expect

	local find = Nodes.find

	type Band = { lower: number, upper: number }
	type Options = { engine: engineLib.Engine?, preferred: Enum.PreferredInput? }

	local function world(spec: Nodes.Fields, options: Options?)
		local o: Options = options or {}
		local engine = o.engine or engineLib.new()
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local gui, input = engine.new("GuiService"), engine.new("UserInputService")
		local E = engine.types.Enum
		engine.environment.poke(input, "PreferredInput", o.preferred or E.PreferredInput.KeyboardAndMouse)
		engine.environment.fakeOn(input, "GetLastInputType", function()
			return E.UserInputType.MouseMovement
		end)
		local held: { [string]: boolean } = {}
		engine.environment.fakeOn(input, "IsKeyDown", function(_: unknown, key: Enum.KeyCode)
			return held[key.Name] == true
		end)
		engine.environment.fakeOn(input, "IsGamepadButtonDown", function(_: unknown, _pad: unknown, key: Enum.KeyCode)
			return held[key.Name] == true
		end)
		local UI = Facet.controls(runtime, {
			types = engine.types,
			services = { GuiService = gui, UserInputService = input },
			guiService = gui,
		})
		local commits: { string } = {}
		local visible = Compose.cell(true)
		local merged: { [string]: unknown } = {}
		Nodes.merge(merged, spec)
		merged.min = merged.min or 0
		merged.max = merged.max or 100
		if merged.range and merged.value == nil then
			merged.value = Compose.cell({ lower = 20, upper = 60 })
		elseif merged.value == nil then
			merged.value = Compose.cell(50)
		end
		if merged.onCommit == nil then
			merged.onCommit = function(value: number | Band, info: { thumb: string }?)
				local text = if type(value) == "table" then `{value.lower}-{value.upper}` else tostring(value)
				table.insert(commits, if info then `{info.thumb}:{text}` else text)
			end
		end
		local screen = engine.new("ScreenGui")
		local props = (merged :: unknown) :: Facet.SliderProps
		local stop = runtime.mount(function()
			return Facet.host(runtime).Frame({
				Name = "Host",
				Compose.show(visible, function()
					return UI.Slider "Vol"(props)
				end),
			})
		end, screen)
		local node = Nodes.get(screen, "Vol", "Frame")
		local track = Nodes.get(node, "Track", "Frame")
		engine.environment.poke(
			track,
			"AbsoluteSize",
			engine.types.Vector2.new(if merged.axis == "y" then 44 else 200, if merged.axis == "y" then 200 else 44)
		)
		engine.environment.poke(track, "AbsolutePosition", engine.types.Vector2.new(0, 0))
		return {
			engine = engine,
			runtime = runtime,
			gui = gui,
			input = input,
			held = held,
			E = E,
			commits = commits,
			visible = visible,
			value = merged.value :: Compose.Value<unknown>,
			screen = screen,
			stop = stop,
			node = node,
			track = track,
		}
	end

	type World = typeof(world(nil :: never))

	local function v(w: World, x: number, y: number)
		return w.engine.types.Vector2.new(x, y)
	end

	local function action(w: World, name: string): InputAction?
		for _, child in w.screen:GetChildren() do
			if child:IsA("InputContext") and child.Enabled then
				local found = child:FindFirstChild(name)
				if found then
					return Nodes.as(found, "InputAction")
				end
			end
		end
		return nil
	end

	local function press(w: World, name: string): boolean
		local found = action(w, name)
		if found == nil then
			return false
		end
		Nodes.fire(found.Pressed)
		Nodes.fire(found.Released)
		return true
	end

	local function bindings(w: World, name: string): string
		local found = action(w, name)
		local keys = {}
		for _, binding in if found then found:GetChildren() else {} do
			table.insert(keys, Nodes.as(binding, "InputBinding").KeyCode.Name)
		end
		table.sort(keys)
		return table.concat(keys, " ")
	end

	local function drag(w: World, node: Frame, from: Vector2, to: { Vector2 }?)
		local detector = assert(node:FindFirstChildWhichIsA("UIDragDetector"))
		Nodes.fire(detector.DragStart, from)
		local points: { Vector2 } = to or {}
		for _, point in points do
			Nodes.fire(detector.DragContinue, point)
		end
		Nodes.fire(detector.DragEnd)
	end

	local function band(w: World): Band
		local value = w.value:peek()
		assert(type(value) == "table", "the value is not a band")
		return value :: Band
	end

	local function pair(w: World): string
		local value = band(w)
		return `{value.lower}/{value.upper}`
	end

	verifyHarness:suite("native Slider axis", function()
		verifyHarness:case(
			"keyboard navigation removes drag detector focus stops and pointer input restores dragging",
			{
				id = "native_slider_shapes::native Slider axis::keyboard navigation removes drag detector focus stops and pointer input restores dragging",
				run = function()
					for _, spec in { {}, { range = true } } do
						local w = world(spec)
						local function enabled(value: boolean)
							for _, node in w.node:GetDescendants() do
								if node:IsA("UIDragDetector") then
									expect(node.Enabled):toBe(value)
								end
							end
						end
						enabled(true)
						Nodes.fire(w.input.LastInputTypeChanged, w.E.UserInputType.Keyboard)
						enabled(false)
						Nodes.fire(w.input.LastInputTypeChanged, w.E.UserInputType.MouseMovement)
						enabled(true)
						w.stop()
					end
				end,
			}
		)
		verifyHarness:case("a vertical track fills from the bottom edge and the thumb climbs as the value rises", {
			id = "native_slider_shapes::native Slider axis::a vertical track fills from the bottom edge and the thumb climbs as the value rises",
			run = function()
				local w = world({ axis = "y" :: "y", step = 10 })
				local fill, thumb =
					Nodes.as(find(w.track, "Fill"), "Frame"), Nodes.as(find(w.track, "ThumbStop"), "Frame")
				expect(w.track.Size.Y.Scale):toBe(1)
				expect(w.track.Size.X.Offset):toBe(44)
				expect(fill.AnchorPoint.Y):toBe(1)
				expect(fill.Position.Y.Scale):toBe(1)
				expect(fill.Size.Y.Scale):toBe(0.5)
				local before = thumb.Position.Y.Scale
				w.value:set(90)
				expect(thumb.Position.Y.Scale < before):toBe(true)
				expect(fill.Size.Y.Scale):toBeCloseTo(0.9, 1e-4)
				drag(w, w.track, v(w, 22, 29.6))
				expect((w.value:peek())):toBe(90)
				drag(w, w.track, v(w, 22, 135.2))
				expect((w.value:peek())):toBe(30)
				w.stop()
			end,
		})

		verifyHarness:case("Up and Down adjust a vertical track and Left and Right do not", {
			id = "native_slider_shapes::native Slider axis::Up and Down adjust a vertical track and Left and Right do not",
			run = function()
				local w = world({ axis = "y" :: "y", step = 10 })
				w.gui.SelectedObject = w.node
				expect((bindings(w, "IncreaseArrow"))):toBe("DPadUp Up")
				expect((bindings(w, "DecreaseArrow"))):toBe("DPadDown Down")
				press(w, "IncreaseArrow")
				expect((w.value:peek())):toBe(60)
				press(w, "DecreaseArrow")
				expect((w.value:peek())):toBe(50)
				w.stop()
				local x = world({ step = 10 })
				x.gui.SelectedObject = x.node
				expect((bindings(x, "IncreaseArrow"))):toBe("DPadRight Right")
				x.stop()
			end,
		})

		verifyHarness:case("the arrow that lands the ring is not a value step; the next arrow is", {
			id = "native_slider_shapes::native Slider axis::the arrow that lands the ring is not a value step; the next arrow is",
			run = function()
				for _, key in { "Up", "DPadUp" } do
					local w = world({ axis = "y" :: "y", step = 10 })
					w.held[key] = true
					w.gui.SelectedObject = w.node
					local increase = Nodes.as(action(w, "IncreaseArrow"), "InputAction")
					Nodes.fire(increase.Pressed)
					expect(`{key} landed {w.value:peek()}`):toBe(`{key} landed 50`)
					w.held[key] = nil
					Nodes.fire(increase.Released)
					Nodes.fire(increase.Pressed)
					Nodes.fire(increase.Released)
					expect(`{key} next {w.value:peek()}`):toBe(`{key} next 60`)
					w.stop()
				end
				local tabbed = world({ axis = "y" :: "y", step = 10 })
				tabbed.gui.SelectedObject = tabbed.node
				press(tabbed, "IncreaseArrow")
				expect((tabbed.value:peek())):toBe(60)
				tabbed.stop()
			end,
		})

		verifyHarness:case(
			"the arrow that lands the ring is not a value step when its InputBegan arrives after selection moved",
			{
				id = "native_slider_shapes::native Slider axis::the arrow that lands the ring is not a value step when its InputBegan arrives after selection moved",
				run = function()
					for _, key in { "Up", "DPadUp" } do
						local w = world({ axis = "y", step = 10 })
						local event = {
							KeyCode = assert(w.E.KeyCode:FromName(key)),
							UserInputType = if key == "DPadUp"
								then w.E.UserInputType.Gamepad1
								else w.E.UserInputType.Keyboard,
						}
						w.held[key] = true
						w.gui.SelectedObject = w.node
						Nodes.fire(w.input.InputBegan, event, false)
						expect(`{key} landed {w.value:peek()}`):toBe(`{key} landed 50`)
						w.held[key] = nil
						Nodes.fire(w.input.InputEnded, event, false)
						w.held[key] = true
						Nodes.fire(w.input.InputBegan, event, false)
						w.held[key] = nil
						Nodes.fire(w.input.InputEnded, event, false)
						expect(`{key} next {w.value:peek()}`):toBe(`{key} next 60`)
						w.stop()
					end
				end,
			}
		)

		verifyHarness:case("the first arrow along the track steps the value after an arrow across it lands the ring", {
			id = "native_slider_shapes::native Slider axis::the first arrow along the track steps the value after an arrow across it lands the ring",
			run = function()
				type Arrival = { axis: "x" | "y", start: number, by: string, keys: { string }, reads: { number } }
				local arrivals: { Arrival } = {
					{ axis = "x", start = 50, by = "Down", keys = { "Right", "Right" }, reads = { 60, 70 } },
					{ axis = "x", start = 50, by = "Up", keys = { "Left" }, reads = { 40 } },
					{ axis = "x", start = 50, by = "DPadDown", keys = { "DPadRight" }, reads = { 60 } },
					{ axis = "y", start = 50, by = "Right", keys = { "Up" }, reads = { 60 } },
					{ axis = "x", start = 50, by = "Right", keys = { "Right" }, reads = { 60 } },
					{ axis = "x", start = 100, by = "Right", keys = { "Left" }, reads = { 90 } },
					{ axis = "x", start = 0, by = "DPadLeft", keys = { "DPadRight" }, reads = { 10 } },
				}
				for _, arrival in arrivals do
					local w = world({ axis = arrival.axis, step = 10, value = Compose.cell(arrival.start) })
					local function key(name: string, down: boolean)
						w.held[name] = if down then true else nil
						local signal = if down then w.input.InputBegan else w.input.InputEnded
						Nodes.fire(signal, {
							KeyCode = assert(w.E.KeyCode:FromName(name)),
							UserInputType = if string.sub(name, 1, 4) == "DPad"
								then w.E.UserInputType.Gamepad1
								else w.E.UserInputType.Keyboard,
						}, false)
					end
					local label = `{arrival.axis} at {arrival.start} by {arrival.by}`
					w.held[arrival.by] = true
					w.gui.SelectedObject = w.node
					key(arrival.by, true)
					expect(`{label} lands on {w.value:peek()}`):toBe(`{label} lands on {arrival.start}`)
					key(arrival.by, false)
					for index, name in arrival.keys do
						key(name, true)
						key(name, false)
						expect(`{label}, {name} reads {w.value:peek()}`):toBe(
							`{label}, {name} reads {arrival.reads[index]}`
						)
					end
					w.stop()
				end
			end,
		})
	end)

	verifyHarness:suite("native Slider rotation", function()
		local function pressAt(w: World, degrees: number, f: number)
			local size = w.track.AbsoluteSize
			local at = w.track.AbsolutePosition
			local cx, cy = at.X + size.X / 2, at.Y + size.Y / 2
			local ux, uy = at.X + size.X * f, cy
			local a = math.rad(degrees)
			local dx, dy = ux - cx, uy - cy
			local px = cx + dx * math.cos(a) - dy * math.sin(a)
			local py = cy + dx * math.sin(a) + dy * math.cos(a)
			drag(w, w.track, v(w, px, py))
		end

		verifyHarness:case("every eighth of a turn reads the value the upright track would", {
			id = "native_slider_shapes::native Slider rotation::every eighth of a turn reads the value the upright track would",
			run = function()
				for _, degrees in { 45, 90, 135, 180, 225, 270, 315 } do
					local w = world({ rotation = degrees, step = 25 })
					expect(w.track.Rotation):toBe(degrees)
					pressAt(w, degrees, 0.75)
					expect(`{degrees}deg -> {w.value:peek()}`):toBe(`{degrees}deg -> 75`)
					w.stop()
				end
			end,
		})

		verifyHarness:case("a press on a scrolled track reads the painted position", {
			id = "native_slider_shapes::native Slider rotation::a press on a scrolled track reads the painted position",
			run = function()
				local w = world({ rotation = 90, step = 25, value = Compose.cell(0) })
				w.engine.environment.poke(w.track, "AbsolutePosition", v(w, 40, -260))
				pressAt(w, 90, 0.25)
				expect((w.value:peek())):toBe(25)
				w.stop()
			end,
		})

		verifyHarness:case("a bound angle turns the paint live and the label and readout stay upright", {
			id = "native_slider_shapes::native Slider rotation::a bound angle turns the paint live and the label and readout stay upright",
			run = function()
				local angle = Compose.cell(0)
				local w = world({ rotation = angle, step = 25, label = "Tilt" })
				expect(w.track.Rotation):toBe(0)
				drag(w, w.track, v(w, 200, 22))
				expect((w.value:peek())):toBe(100)
				angle:set(180)
				expect(w.track.Rotation):toBe(180)
				expect(Nodes.as(find(w.node, "Label"), "TextLabel").Rotation):toBe(0)
				expect(Nodes.as(find(w.node, "Value"), "TextLabel").Rotation):toBe(0)
				drag(w, w.track, v(w, 150, 22))
				expect((w.value:peek())):toBe(25)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native Slider range", function()
		verifyHarness:case("a thumb stops at the other one, and minGap holds them apart", {
			id = "native_slider_shapes::native Slider range::a thumb stops at the other one, and minGap holds them apart",
			run = function()
				local w = world({ range = true, minGap = 10 })
				drag(w, Nodes.as(find(w.track, "HandleLower"), "Frame"), v(w, 40, 22), { v(w, 200, 22) })
				expect((pair(w))):toBe("50/60")
				w.stop()
			end,
		})

		verifyHarness:case("an arrow a thumb cannot use against its partner keeps the ring on that thumb", {
			id = "native_slider_shapes::native Slider range::an arrow a thumb cannot use against its partner keeps the ring on that thumb",
			run = function()
				local w = world({ range = true, minGap = 10, value = Compose.cell({ lower = 50, upper = 60 }) })
				w.gui.SelectedObject = w.node
				local increase = Nodes.as(action(w, "IncreaseArrow"), "InputAction")
				expect(increase ~= nil):toBe(true)
				expect(Nodes.as(increase.Parent, "InputContext").Sink):toBe(true)
				Nodes.fire(increase.Pressed)
				expect(`{w.gui.SelectedObject == w.node} {w.node:GetAttribute("adjusting")} {band(w).lower}`):toBe(
					"true lower 50"
				)
				w.stop()
			end,
		})

		verifyHarness:case(
			"a press left of a coincident pair takes the lower thumb, and a press right takes the upper",
			{
				id = "native_slider_shapes::native Slider range::a press left of a coincident pair takes the lower thumb, and a press right takes the upper",
				run = function()
					for _, case in { { at = 0.2, moves = "lower" }, { at = 0.8, moves = "upper" } } do
						local w = world({ range = true, step = 1, value = Compose.cell({ lower = 50, upper = 50 }) })
						drag(w, w.track, v(w, 200 * case.at, 22))
						local value = band(w)
						local moved = if value.lower ~= 50 then "lower" else "upper"
						expect(`at {case.at} -> {moved}`):toBe(`at {case.at} -> {case.moves}`)
						w.stop()
					end
				end,
			}
		)

		verifyHarness:case("a drag keeps the thumb it started with, even dragged past the other one", {
			id = "native_slider_shapes::native Slider range::a drag keeps the thumb it started with, even dragged past the other one",
			run = function()
				local w = world({ range = true, minGap = 0 })
				drag(w, Nodes.as(find(w.track, "HandleUpper"), "Frame"), v(w, 120, 22), { v(w, 0, 22) })
				expect((pair(w))):toBe("20/20")
				w.stop()
			end,
		})

		verifyHarness:case("one commit per completed gesture, and it names the thumb that moved", {
			id = "native_slider_shapes::native Slider range::one commit per completed gesture, and it names the thumb that moved",
			run = function()
				local changes = {}
				local value = Compose.cell({ lower = 20, upper = 60 })
				local w = world({
					range = true,
					step = 10,
					value = value,
					onChange = function(next: Band, info: { thumb: string })
						table.insert(changes, `{info.thumb}:{next.upper}`)
						value:set(next)
					end,
				})
				drag(
					w,
					Nodes.as(find(w.track, "HandleUpper"), "Frame"),
					v(w, 117.6, 22),
					{ v(w, 135.2, 22), v(w, 152.8, 22), v(w, 170.4, 22) }
				)
				expect(#w.commits):toBe(1)
				expect(w.commits[1]):toBe("upper:20-90")
				expect((table.concat(changes, " "))):toBe("upper:70 upper:80 upper:90")
				w.stop()
			end,
		})

		verifyHarness:case(
			"keyboard and gamepad: the range is one stop and Return or A switches the handle the arrows move",
			{
				id = "native_slider_shapes::native Slider range::keyboard and gamepad: the range is one stop and Return or A switches the handle the arrows move",
				run = function()
					for _, preferred in
						{ false, engineLib.new().types.Enum.PreferredInput.Gamepad } :: { false | Enum.PreferredInput }
					do
						local w =
							world({ range = true, step = 5 }, if preferred then { preferred = preferred } else nil)
						w.gui.SelectedObject = w.node
						expect((press(w, "IncreaseArrow"))):toBe(true)
						expect((pair(w))):toBe("25/60")
						expect((press(w, "SwitchThumb"))):toBe(true)
						expect((press(w, "IncreaseArrow"))):toBe(true)
						expect((pair(w))):toBe("25/65")
						expect((bindings(w, "IncreaseArrow"))):toBe("DPadRight Right")
						expect((bindings(w, "SwitchThumb"))):toBe("ButtonA Return")
						w.stop()
					end
				end,
			}
		)

		verifyHarness:case("a range Slider has no pad Engage action", {
			id = "native_slider_shapes::native Slider range::a range Slider has no pad Engage action",
			run = function()
				local w = world(
					{ range = true, step = 5 },
					{ preferred = engineLib.new().types.Enum.PreferredInput.Gamepad }
				)
				w.gui.SelectedObject = w.node
				expect((action(w, "Engage"))):toBeNil()
				w.stop()
			end,
		})

		verifyHarness:case(
			"losing the input class mid-drag restores both numbers, and the later move and release commit nothing",
			{
				id = "native_slider_shapes::native Slider range::losing the input class mid-drag restores both numbers, and the later move and release commit nothing",
				run = function()
					local w = world({ range = true })
					local detector =
						assert(Nodes.as(find(w.track, "HandleLower"), "Frame"):FindFirstChildWhichIsA("UIDragDetector"))
					Nodes.fire(detector.DragStart, v(w, 40, 22))
					Nodes.fire(detector.DragContinue, v(w, 0, 22))
					expect(band(w).lower):toBe(0)
					w.engine.environment.poke(w.input, "PreferredInput", w.E.PreferredInput.Gamepad)
					expect((pair(w))):toBe("20/60")
					Nodes.fire(detector.DragContinue, v(w, 80, 22))
					Nodes.fire(detector.DragEnd)
					expect(`{pair(w)} commits={#w.commits}`):toBe("20/60 commits=0")
					w.stop()
				end,
			}
		)

		verifyHarness:case("an illegal pair arriving at run time keeps the last legal band and stays driveable", {
			id = "native_slider_shapes::native Slider range::an illegal pair arriving at run time keeps the last legal band and stays driveable",
			run = function()
				for _, bad in { { lower = 90, upper = 10 }, 5, false, { lower = 50, upper = 52 } } :: { unknown } do
					local w = world({ range = true, minGap = 10, step = 10 })
					w.value:set(bad)
					expect(Nodes.as(find(w.track, "HandleLower"), "Frame").Position.X.Scale):toBeCloseTo(0.2, 1e-4)
					expect(Nodes.as(find(w.track, "HandleUpper"), "Frame").Position.X.Scale):toBeCloseTo(0.6, 1e-4)
					expect(w.node:GetAttribute("diagnostics") ~= ""):toBe(true)
					expect(type(w.value:peek()) ~= "table" or band(w).lower ~= 20):toBe(true)
					drag(w, Nodes.as(find(w.track, "HandleLower"), "Frame"), v(w, 47.2, 22), { v(w, 64.8, 22) })
					expect((pair(w))):toBe("30/60")
					w.stop()
				end
				local ok = pcall(function()
					return world({ range = true, minGap = 10, value = Compose.cell({ lower = 50, upper = 52 }) })
				end)
				expect(ok):toBe(false)
			end,
		})

		verifyHarness:case("an initial NaN, a bad type and a bad gap are build errors", {
			id = "native_slider_shapes::native Slider range::an initial NaN, a bad type and a bad gap are build errors",
			run = function()
				local refused: { Nodes.Fields } = {
					{ range = true, value = Compose.cell({ lower = 0 / 0, upper = 10 }) },
					{ range = true, value = Compose.cell("wide") },
					{ range = true, minGap = -1 },
					{ range = true, minGap = 500 },
				}
				for _, spec in refused do
					expect((pcall(function()
						return world(spec)
					end))):toBe(false)
				end
				local w = world({ range = true })
				w.value:set({ lower = 0 / 0, upper = 10 })
				expect(Nodes.as(find(w.track, "HandleLower"), "Frame").Position.X.Scale):toBeCloseTo(0.2, 1e-4)
				w.value:set({ lower = 10, upper = 30 })
				expect(Nodes.as(find(w.track, "HandleLower"), "Frame").Position.X.Scale):toBeCloseTo(0.1, 1e-4)
				drag(w, Nodes.as(find(w.track, "HandleUpper"), "Frame"), v(w, 60, 22), { v(w, 100, 22) })
				expect((pair(w))):toBe("10/50")
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native Slider thumb modes and custom art", function()
		verifyHarness:case("thumb none paints no handle and leaves every route open", {
			id = "native_slider_shapes::native Slider thumb modes and custom art::thumb none paints no handle and leaves every route open",
			run = function()
				local w = world({ thumb = "none", step = 10 })
				expect(Nodes.as(find(w.track, "Thumb"), "Frame").Visible):toBe(false)
				expect(Nodes.as(find(w.node, "Value"), "TextLabel").Text):toBe("50")
				drag(w, w.track, v(w, 200, 22))
				expect((w.value:peek())):toBe(100)
				w.gui.SelectedObject = w.node
				press(w, "Decrease")
				press(w, "DecreaseArrow")
				expect((w.value:peek())):toBe(80)
				w.stop()
			end,
		})

		verifyHarness:case("thumb auto hides the handle at rest and shows it on focus, hover, drag and touch", {
			id = "native_slider_shapes::native Slider thumb modes and custom art::thumb auto hides the handle at rest and shows it on focus, hover, drag and touch",
			run = function()
				local w = world({ thumb = "auto" })
				local thumb = Nodes.as(find(w.track, "Thumb"), "Frame")
				expect(thumb.Visible):toBe(false)
				w.gui.SelectedObject = w.node
				expect(thumb.Visible):toBe(true)
				w.gui.SelectedObject = nil
				expect(thumb.Visible):toBe(false)
				w.engine.environment.poke(w.track, "GuiState", w.E.GuiState.Hover)
				expect(thumb.Visible):toBe(true)
				w.engine.environment.poke(w.track, "GuiState", w.E.GuiState.Idle)
				expect(thumb.Visible):toBe(false)
				local detector = assert(w.track:FindFirstChildWhichIsA("UIDragDetector"))
				Nodes.fire(detector.DragStart, v(w, 20, 22))
				expect(thumb.Visible):toBe(true)
				Nodes.fire(detector.DragEnd)
				expect(thumb.Visible):toBe(false)
				w.stop()
				local touch = world({ thumb = "auto" }, { preferred = engineLib.new().types.Enum.PreferredInput.Touch })
				expect(Nodes.as(find(touch.track, "Thumb"), "Frame").Visible):toBe(true)
				touch.stop()
			end,
		})

		verifyHarness:case("a custom knob is built once per thumb, is told its value and rides it", {
			id = "native_slider_shapes::native Slider thumb modes and custom art::a custom knob is built once per thumb, is told its value and rides it",
			run = function()
				type Knob = {
					thumb: string,
					value: ReadOnlyValue<number>,
					fraction: ReadOnlyValue<number>,
					dragging: ReadOnlyValue<boolean>,
					enabled: ReadOnlyValue<boolean>,
				}
				local builds = 0
				local given: Knob? = nil
				local engine = engineLib.new()
				local w = world({
					step = 10,
					thumbContent = function(knob: Knob)
						builds += 1
						given = knob
						return engine.new("Frame")
					end,
				}, { engine = engine })
				expect(builds):toBe(1)
				local info = assert(given)
				expect(
					`{info.thumb}:{info.value:peek()}:{info.fraction:peek()}:{info.dragging:peek()}:{info.enabled:peek()}`
				):toBe("value:50:0.5:false:true")
				local thumb = Nodes.as(find(w.track, "Thumb"), "Frame")
				local before = thumb.Position.X.Scale
				w.value:set(100)
				expect(builds):toBe(1)
				expect((info.value:peek())):toBe(100)
				expect(thumb.Position.X.Scale > before):toBe(true)
				local detector = assert(w.track:FindFirstChildWhichIsA("UIDragDetector"))
				Nodes.fire(detector.DragStart, v(w, 20, 22))
				expect((info.dragging:peek())):toBe(true)
				Nodes.fire(detector.DragEnd)
				expect((info.dragging:peek())):toBe(false)
				w.stop()
			end,
		})

		verifyHarness:case("a track content replaces the rail and the fill and fills the track", {
			id = "native_slider_shapes::native Slider thumb modes and custom art::a track content replaces the rail and the fill and fills the track",
			run = function()
				local builds = 0
				local engine = engineLib.new()
				local w = world({
					trackContent = function()
						builds += 1
						return engine.new("Frame")
					end,
				}, { engine = engine })
				expect(builds):toBe(1)
				expect((find(w.track, "Rail"))):toBeNil()
				expect((find(w.track, "Fill"))):toBeNil()
				local content = Nodes.as(find(w.track, "TrackContent"), "Frame")
				expect(content.Size.X.Scale):toBe(1)
				expect(content.Size.Y.Scale):toBe(1)
				drag(w, w.track, v(w, 144, 22))
				expect((w.value:peek())):toBe(75)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native Slider knob travel", function()
		local function span(node: Frame, extent: number): (number, number)
			local centre = node.Position.X.Scale * 200 + node.Position.X.Offset
			return centre - extent / 2, centre + extent / 2
		end

		verifyHarness:case(
			"the default knob stops flush with each end of the rail and the fill ends under its centre",
			{
				id = "native_slider_shapes::native Slider knob travel::the default knob stops flush with each end of the rail and the fill ends under its centre",
				run = function()
					local w = world({ value = Compose.cell(0) })
					local thumb, fill =
						Nodes.as(find(w.track, "ThumbStop"), "Frame"), Nodes.as(find(w.track, "Fill"), "Frame")
					local left = span(thumb, 24)
					expect(left):toBeCloseTo(0, 1e-4)
					expect(fill.Size.X.Scale * 200 + fill.Size.X.Offset):toBeCloseTo(12, 1e-4)
					w.value:set(100)
					local _, right = span(thumb, 24)
					expect(right):toBeCloseTo(200, 1e-4)
					expect(fill.Size.X.Scale * 200 + fill.Size.X.Offset):toBeCloseTo(188, 1e-4)
					drag(w, w.track, v(w, 100, 22))
					expect((w.value:peek())):toBeCloseTo(50, 1e-4)
					drag(w, w.track, v(w, 12, 22))
					expect((w.value:peek())):toBeCloseTo(0, 1e-4)
					w.stop()
				end,
			}
		)

		verifyHarness:case("each range handle travels by the size of its own art", {
			id = "native_slider_shapes::native Slider knob travel::each range handle travels by the size of its own art",
			run = function()
				local sides: { [string]: number } = { lower = 12, upper = 40 }
				local engine = engineLib.new()
				local w = world({
					range = true,
					value = Compose.cell({ lower = 0, upper = 100 }),
					thumbContent = function(info: { thumb: string })
						local art = engine.new("Frame")
						local side = sides[info.thumb]
						art.Name = "Art_" .. info.thumb
						engine.environment.poke(art, "AbsoluteSize", engine.types.Vector2.new(side, side))
						return art
					end,
				}, { engine = engine })
				local lower, upper =
					Nodes.as(find(w.track, "HandleLower"), "Frame"), Nodes.as(find(w.track, "HandleUpper"), "Frame")
				local lowerLeft = span(lower, sides.lower)
				local _, upperRight = span(upper, sides.upper)
				expect(lowerLeft):toBeCloseTo(0, 1e-4)
				expect(upperRight):toBeCloseTo(200, 1e-4)
				local fill = Nodes.as(find(w.track, "Fill"), "Frame")
				local fillLeft = fill.Position.X.Scale * 200 + fill.Position.X.Offset
				expect(fillLeft):toBeCloseTo(6, 1e-4)
				expect(fillLeft + fill.Size.X.Scale * 200 + fill.Size.X.Offset):toBeCloseTo(180, 1e-4)
				drag(w, upper, v(w, 180, 22), { v(w, 20 + 80, 22) })
				expect(band(w).upper):toBeCloseTo(50, 1e-4)
				drag(w, lower, v(w, 6, 22), { v(w, 6 + 188 * 0.25, 22) })
				expect(band(w).lower):toBeCloseTo(25, 1e-4)
				w.stop()
			end,
		})

		verifyHarness:case("a vertical and a rotated knob stop flush with the rail ends", {
			id = "native_slider_shapes::native Slider knob travel::a vertical and a rotated knob stop flush with the rail ends",
			run = function()
				local w = world({ axis = "y" :: "y", value = Compose.cell(0) })
				local thumb = Nodes.as(find(w.track, "ThumbStop"), "Frame")
				local function centre(): number
					return thumb.Position.Y.Scale * 200 + thumb.Position.Y.Offset
				end
				expect(centre() + 12):toBeCloseTo(200, 1e-4)
				w.value:set(100)
				expect(centre() - 12):toBeCloseTo(0, 1e-4)
				drag(w, w.track, v(w, 22, 100))
				expect((w.value:peek())):toBeCloseTo(50, 1e-4)
				w.stop()
				local turned = world({ rotation = 90, value = Compose.cell(50) })
				drag(turned, turned.track, v(turned, 100, 22 + 88))
				expect((turned.value:peek())):toBeCloseTo(100, 1e-4)
				local _, right = span(Nodes.as(find(turned.track, "ThumbStop"), "Frame"), 24)
				expect(right):toBeCloseTo(200, 1e-4)
				turned.stop()
			end,
		})
	end)

	verifyHarness:suite("native Slider controlSize", function()
		verifyHarness:case("building, driving and disposing a shaped slider leaves no connection behind", {
			id = "native_slider_shapes::native Slider controlSize::building, driving and disposing a shaped slider leaves no connection behind",
			run = function()
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Roblox.createRuntime(engine)
				local UI = Facet.controls(runtime, { types = engine.types })
				local before = engine.census()
				local value = Compose.cell({ lower = 10, upper = 90 })
				local band: Facet.SliderRangeProps = {
					value = value,
					min = 0,
					max = 100,
					range = true,
					minGap = 5,
					thumb = "auto",
					rotation = 45,
					thumbContent = function(): Frame
						return engine.new("Frame")
					end,
				}
				local stop = runtime.mount(function()
					return UI.Slider "Band"(band)
				end, engine.new("ScreenGui"))
				value:set({ lower = 20, upper = 80 })
				stop()
				local after = engine.census()
				expect(after.connections):toBe(before.connections)
				runtime:dispose()
			end,
		})
	end)
end
