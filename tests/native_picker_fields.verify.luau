--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local Navigation = require("../src/ui/navigation_props")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type ScreenGuiConstructor = typeof(require("@repo/tools/typecheck/aliases").ScreenGuiConstructor)

	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local controls = require("../src/ui")
	local engines = require("./lib/native_engine")
	local expect = Verify.expect

	local THREE = {
		{ value = "easy", label = "Easy" },
		{ value = "normal", label = "Normal" },
		{ value = "hard", label = "Hard" },
	}

	local find = Nodes.find

	local function all(root: ScreenGui, name: string): { GuiObject }
		local out: { GuiObject } = {}
		for _, node in root:GetDescendants() do
			if node:IsA("GuiObject") and node.Name == name then
				table.insert(out, node)
			end
		end
		return out
	end

	local function world(spec: Nodes.Fields, preferred: string?, tenFoot: boolean?)
		local engine = engines.new()
		local gui = engine.new("GuiService")
		if tenFoot then
			engine.environment.fakeOn(gui, "IsTenFootInterface", function()
				return true
			end)
		end
		local input = engine.new("UserInputService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		engine.environment.poke(
			input,
			"PreferredInput",
			assert(engine.types.Enum.PreferredInput:FromName(preferred or "KeyboardAndMouse"))
		)
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local UI = controls(Compose, runtime, {
			types = engine.types,
			services = { GuiService = gui, UserInputService = input },
		})
		local selected = Compose.cell("normal")
		local built: Facet.SinglePickerSpec<string> = { selected = selected, options = THREE }
		Nodes.merge(built, spec)
		local target = engine.new("Folder")
		local stop, screen = Nodes.mount(runtime, function()
			return Facet.host(runtime).ScreenGui({
				UI.Picker "P"(built),
			})
		end, target, "ScreenGui")
		return {
			engine = engine,
			gui = gui,
			input = input,
			runtime = runtime,
			screen = screen,
			selected = built.selected,
			E = engine.types.Enum,
			stop = function()
				stop()
				runtime:dispose()
			end,
		}
	end

	type World = typeof(world(nil :: never))

	local function open(w: World)
		Nodes.fire(Nodes.as(find(w.screen, "Trigger"), "TextButton").Activated)
	end

	verifyHarness:case("single selection uses value equality with fixed and rebuilt options", function(check)
		local engine, bridge = engines.new()
		check:defer(function()
			bridge.close()
		end)
		local runtime = Roblox.createRuntime(engine)
		check:defer(function()
			runtime:dispose()
		end)
		local Host = runtime.constructors
		local UI = Facet.controls(runtime, { types = engine.types })
		local equality = {
			__eq = function(a: { chosen: boolean }, b: { chosen: boolean }): boolean
				return a.chosen == b.chosen
			end,
		}
		local factories: { (boolean) -> unknown } = {
			function(chosen)
				return engine.types.Color3.new(if chosen then 0 else 1, if chosen then 1 else 0, 0)
			end,
			function(chosen)
				return engine.types.Vector2.new(if chosen then 1 else 0, 0)
			end,
			function(chosen)
				return engine.types.UDim2.fromScale(if chosen then 1 else 0, 0)
			end,
			function(chosen)
				return setmetatable({ chosen = chosen }, equality)
			end,
		}
		for _, make in factories do
			for _, dynamic in { false, true } do
				local selected = Compose.cell(make(true))
				local revision = Compose.cell(0)
				local function options(): { Facet.PickerOption<unknown> }
					return {
						{ id = "red", value = make(false), label = "Red" },
						{ id = "green", value = make(true), label = "Green" },
					}
				end
				local values: Facet.Input<{ Facet.PickerOption<unknown> }> = options()
				if dynamic then
					values = function(use: Facet.Use)
						use(revision)
						return options()
					end
				end
				local spec: Navigation.SinglePickerSpec<unknown> = {
					style = "radioGroup",
					selected = selected,
					options = values,
				}
				local target = engine.new("Folder")
				local stop = runtime.mount(function()
					return Host.ScreenGui { UI.Picker "Paint"(spec) }
				end, target)
				check:defer(stop)
				for step = 0, 8 do
					if step > 0 then
						revision:set(step)
					end
					for _, chosen in { true, false } do
						selected:set(make(chosen))
						local red = Nodes.as(
							Nodes.as(target:FindFirstChild("red", true), "TextButton"):FindFirstChild("Dot", true),
							"Frame"
						)
						local green = Nodes.as(
							Nodes.as(target:FindFirstChild("green", true), "TextButton"):FindFirstChild("Dot", true),
							"Frame"
						)
						check:expect(red.Visible):toBe(not chosen)
						check:expect(green.Visible):toBe(chosen)
					end
				end
				stop()
			end
		end
	end)

	verifyHarness:suite("native Picker menu field", function()
		verifyHarness:case("the hint line belongs to the picker: disposal releases it for every style", {
			id = "native_picker_fields::native Picker menu field::the hint line belongs to the picker: disposal releases it for every style",
			run = function()
				for _, style in { "menu", "segmented", "cards", "inline" } do
					local engine = engines.new()
					local runtime: ComposeRuntime = Roblox.createRuntime(engine)
					local UI = controls(Compose, runtime, { types = engine.types })
					local before = engine.census()
					local stop = runtime.mount(function()
						return UI.Picker "P" {
							style = style,
							selected = Compose.cell("normal"),
							options = THREE,
							hint = "Change it any time",
						}
					end, engine.new("ScreenGui"))
					stop()
					expect(`{style} {engine.census().connections - before.connections}`):toBe(`{style} 0`)
					runtime:dispose()
				end
			end,
		})
	end)

	verifyHarness:suite("native Picker menu panel", function()
		local LONG = {}
		for i = 1, 30 do
			table.insert(LONG, { value = `v{i}`, label = `Option {i}` })
		end

		verifyHarness:case("maxHeight bounds the whole panel, ordinary and searchable, and a bad cap is refused", {
			id = "native_picker_fields::native Picker menu panel::maxHeight bounds the whole panel, ordinary and searchable, and a bad cap is refused",
			run = function()
				local w = world({ style = "menu", options = LONG, maxHeight = 96, selected = Compose.cell("v1") })
				open(w)
				local panel = Nodes.as(find(w.screen, "MenuPanel"), "Frame")
				w.engine.environment.poke(
					assert(find(panel, "MenuRows")),
					"AbsoluteSize",
					w.engine.types.Vector2.new(280, 30 * 44)
				)
				expect(panel.Size.Y.Offset <= 96):toBe(true)
				w.stop()
				local searchable = world({
					style = "navigationLink",
					options = LONG,
					query = Compose.cell(""),
					maxHeight = 96,
					selected = Compose.cell("v1"),
				})
				searchable.engine.environment.poke(
					searchable.screen,
					"AbsoluteSize",
					searchable.engine.types.Vector2.new(800, 600)
				)
				Nodes.fire(Nodes.as(find(searchable.screen, "P"), "TextButton").Activated)
				local body = Nodes.as(find(assert(find(searchable.screen, "PopoverModal")), "Body"), "ScrollingFrame")
				expect(find(body, "Choices") ~= nil):toBe(true)
				searchable.engine.environment.poke(
					assert(find(body, "Flow")),
					"AbsoluteSize",
					searchable.engine.types.Vector2.new(400, 1320)
				)
				expect(body.Size.Y.Offset):toBe(96 - 16)
				searchable.stop()
				local tiny = world({ style = "menu", options = LONG, maxHeight = 10 })
				open(tiny)
				local tinyPanel = Nodes.as(find(tiny.screen, "MenuPanel"), "Frame")
				tiny.engine.environment.poke(
					assert(find(tinyPanel, "MenuRows")),
					"AbsoluteSize",
					tiny.engine.types.Vector2.new(280, 30 * 44)
				)
				expect(tinyPanel.Size.Y.Offset >= 44):toBe(true)
				tiny.stop()
				for _, bad in { 0, math.huge, 0 / 0, "96" } do
					expect((pcall(function()
						return world({ style = "menu", maxHeight = bad })
					end))):toBe(false)
				end
				expect((pcall(function()
					return world({ style = "segmented", maxHeight = 96 })
				end))):toBe(false)
			end,
		})

		verifyHarness:case("opening lands on the selected row with gamepad or keyboard selection", {
			id = "native_picker_fields::native Picker menu panel::opening lands on the selected row with gamepad or keyboard selection",
			run = function()
				for _, preferred in { "Gamepad", "KeyboardAndMouse" } do
					local w = world(
						{ style = "menu", options = LONG, maxHeight = 200, selected = Compose.cell("v25") },
						preferred
					)
					w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
						return w.engine.types.Enum.UserInputType.Keyboard
					end)
					w.gui.SelectedObject = Nodes.as(find(w.screen, "Trigger"), "TextButton")
					open(w)
					local target = w.gui.SelectedObject
					expect(`{preferred} {target and target.Name}`):toBe(`{preferred} v25`)
					w.stop()
				end
			end,
		})
	end)

	verifyHarness:suite("native Picker menu rows", function()
		verifyHarness:case(
			"an avatar leads its row without a second stop or press, and a disabled row is unreachable",
			{
				id = "native_picker_fields::native Picker menu rows::an avatar leads its row without a second stop or press, and a disabled row is unreachable",
				run = function()
					local selected = Compose.cell("a")
					local w = world({
						style = "menu",
						selected = selected,
						options = {
							{ value = "a", label = "Ada", avatar = { name = "Ada" } },
							{ value = "b", label = "Bo", avatar = { name = "Bo" }, badge = 2 },
							{ value = "c", label = "Cy", avatar = { name = "Cy" }, enabled = false },
						},
					})
					open(w)
					local row = Nodes.as(find(w.screen, "b"), "TextButton")
					local avatar = Nodes.as(find(row, "Avatar"), "TextButton")
					expect(avatar ~= nil):toBe(true)
					expect(avatar.Selectable):toBe(false)
					expect(avatar.Active):toBe(false)
					expect(avatar.Interactable):toBe(false)
					expect(
						avatar.LayoutOrder
							< assert(
									Nodes.as(find(row, "Content"), "Frame"):FindFirstChildWhichIsA("TextLabel", true)
								).LayoutOrder
								+ 100
					):toBe(true)
					expect(Nodes.as(find(assert(find(row, "Accessories")), "Count"), "TextLabel").Text):toBe("2")
					local disabled = Nodes.as(find(w.screen, "c"), "TextButton")
					expect(disabled.Interactable):toBe(false)
					Nodes.fire(disabled.Activated)
					expect((selected:peek())):toBe("a")
					Nodes.fire(row.Activated)
					expect((selected:peek())):toBe("b")
					w.stop()
				end,
			}
		)

		verifyHarness:case("badge, meta and sectionTitle reach the menu engine from an automatic picker", {
			id = "native_picker_fields::native Picker menu rows::badge, meta and sectionTitle reach the menu engine from an automatic picker",
			run = function()
				local w = world({
					options = {
						{ value = "easy", label = "Easy", sectionTitle = "Casual" },
						{ value = "normal", label = "Normal", badge = 3, meta = "Crew" },
						{ value = "hard", label = "Hard", sectionTitle = "Ranked", badge = "New" },
					},
				})
				w.engine.environment.poke(
					assert(find(w.screen, "LabelMeasure")),
					"TextBounds",
					w.engine.types.Vector2.new(190, 18)
				)
				w.engine.environment.poke(
					assert(find(w.screen, "P")),
					"AbsoluteSize",
					w.engine.types.Vector2.new(200, 44)
				)
				open(w)
				expect(
					Nodes.as(find(assert(find(assert(find(w.screen, "normal")), "Accessories")), "Count"), "TextLabel").Text
				):toBe("3")
				expect(Nodes.as(find(assert(find(w.screen, "normal")), "Meta"), "TextLabel").Text):toBe("Crew")
				local headings = {}
				for _, node in all(w.screen, "SectionTitle") do
					table.insert(headings, Nodes.as(node, "TextLabel").Text)
					expect(node.ClassName):toBe("TextLabel")
				end
				table.sort(headings)
				expect((table.concat(headings, " "))):toBe("Casual Ranked")
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native Picker segmented vocabulary and the radio mark", function()
		verifyHarness:case("an automatic picker keeps its appearance intent across a live family switch", {
			id = "native_picker_fields::native Picker segmented vocabulary and the radio mark::an automatic picker keeps its appearance intent across a live family switch",
			run = function()
				local w = world({ appearance = "contrast" }, "KeyboardAndMouse")
				w.engine.environment.poke(
					assert(find(w.screen, "LabelMeasure")),
					"TextBounds",
					w.engine.types.Vector2.new(190, 18)
				)
				w.engine.environment.poke(
					assert(find(w.screen, "P")),
					"AbsoluteSize",
					w.engine.types.Vector2.new(200, 44)
				)
				local presentation = Nodes.as(find(w.screen, "Presentation"), "Frame")
				local trigger = Nodes.as(find(presentation, "Trigger"), "TextButton")
				expect(trigger ~= nil and trigger:HasTag("facet-accent")):toBe(true)
				w.engine.environment.poke(
					assert(find(w.screen, "P")),
					"AbsoluteSize",
					w.engine.types.Vector2.new(800, 44)
				)
				local strip = Nodes.as(find(w.screen, "Presentation"), "ScrollingFrame")
				expect((strip:HasTag("facet-segmented-stroke"))):toBe(true)
				w.stop()
			end,
		})

		verifyHarness:case(
			"automatic modes use segments on a phone when the measured labels fit and keep selection through fallback",
			{
				id = "native_picker_fields::native Picker segmented vocabulary and the radio mark::automatic modes use segments on a phone when the measured labels fit and keep selection through fallback",
				run = function()
					local w = world({
						options = {
							{ value = "swatches", label = "Swatches" },
							{ value = "spectrum", label = "Spectrum" },
							{ value = "sliders", label = "Sliders" },
							{ value = "brick", label = "Bricks" },
						},
						selected = Compose.cell("swatches"),
					}, "Touch")
					local picker, measure =
						Nodes.as(find(w.screen, "P"), "Frame"), Nodes.as(find(w.screen, "LabelMeasure"), "TextLabel")
					w.engine.environment.poke(measure, "TextBounds", w.engine.types.Vector2.new(220, 18))
					w.engine.environment.poke(picker, "AbsoluteSize", w.engine.types.Vector2.new(341, 44))
					expect((Nodes.as(find(w.screen, "Presentation"), "ScrollingFrame"):HasTag("facet-segmented"))):toBe(
						true
					)
					Nodes.fire(Nodes.as(find(w.screen, "spectrum"), "TextButton").Activated)
					expect((w.selected:peek())):toBe("spectrum")
					w.engine.environment.poke(picker, "AbsoluteSize", w.engine.types.Vector2.new(330, 44))
					expect(Nodes.as(find(w.screen, "Trigger"), "TextButton").Text):toBe("Spectrum")
					local trigger = Nodes.as(find(w.screen, "Trigger"), "TextButton")
					w.engine.environment.poke(picker, "AbsoluteSize", w.engine.types.Vector2.zero)
					expect(find(w.screen, "Trigger")):toBe(trigger)
					w.engine.environment.poke(picker, "AbsoluteSize", w.engine.types.Vector2.new(330, 44))
					expect(find(w.screen, "Trigger")):toBe(trigger)
					w.engine.environment.poke(picker, "AbsoluteSize", w.engine.types.Vector2.new(341, 44))
					w.engine.environment.poke(measure, "TextBounds", w.engine.types.Vector2.new(300, 24))
					expect(Nodes.as(find(w.screen, "Trigger"), "TextButton").Text):toBe("Spectrum")
					w.engine.environment.poke(measure, "TextBounds", w.engine.types.Vector2.new(220, 18))
					expect((Nodes.as(find(w.screen, "Presentation"), "ScrollingFrame"):HasTag("facet-segmented"))):toBe(
						true
					)
					expect((w.selected:peek())):toBe("spectrum")
					w.stop()
				end,
			}
		)

		verifyHarness:case("corners reach the strip, and a rung shrinks the segments", {
			id = "native_picker_fields::native Picker segmented vocabulary and the radio mark::corners reach the strip, and a rung shrinks the segments",
			run = function()
				local pill = world({ style = "segmented", corners = "pill" })
				expect(Nodes.as(find(pill.screen, "Corners"), "UICorner").CornerRadius.Scale):toBe(1)
				pill.stop()
				local square = world({ style = "segmented", corners = "square" })
				expect(Nodes.as(find(square.screen, "Corners"), "UICorner").CornerRadius.Scale):toBe(0)
				square.stop()
				local compact = world({ style = "segmented", controlSize = "compact" })
				expect(Nodes.as(find(compact.screen, "P"), "ScrollingFrame").Size.Y.Offset):toBe(36)
				for _, key in { "easy", "normal", "hard" } do
					expect(Nodes.as(find(compact.screen, key), "TextButton").Size.Y.Scale):toBe(0)
					expect(Nodes.as(find(compact.screen, key), "TextButton").Size.Y.Offset):toBe(30)
				end
				compact.stop()
			end,
		})
		verifyHarness:case("a rung reaches each segment, so its padding and its minimum width agree", {
			id = "native_picker_fields::native Picker segmented vocabulary and the radio mark::a rung reaches each segment, so its padding and its minimum width agree",
			run = function()
				local chrome: { [string]: number } = { xsmall = 8, compact = 16, regular = 24, large = 32 }
				for rung, sides in chrome do
					local w = world({ style = "segmented", controlSize = rung })
					for _, key in { "easy", "normal", "hard" } do
						local segment = Nodes.as(find(w.screen, key), "TextButton")
						expect((segment:HasTag("facet-size-" .. rung))):toBe(true)
						local floor = assert(segment:FindFirstChildWhichIsA("UISizeConstraint"))
						expect(floor.MinSize.X + sides):toBe(44)
					end
					w.stop()
				end
				local plain = world({ style = "segmented" })
				for _, tag in Nodes.as(find(plain.screen, "easy"), "TextButton"):GetTags() do
					expect(string.sub(tag, 1, 11) == "facet-size-"):toBe(false)
				end
				plain.stop()
			end,
		})
		verifyHarness:case("authored heights keep segments inside the track floor", {
			id = "native_picker_fields::native Picker segmented vocabulary and the radio mark::authored heights keep segments inside the track floor",
			run = function()
				local size = Compose.cell<<UDim2?>>(nil)
				local w = world({ style = "segmented", Size = size })
				for _, height in { 44, 80, 20 } do
					size:set(w.engine.types.UDim2.fromOffset(360, height))
					local minimum = Nodes.as(find(w.screen, "TargetFloor"), "UISizeConstraint").MinSize.Y
					for _, key in { "easy", "normal", "hard" } do
						expect(Nodes.as(find(w.screen, key), "TextButton").Size.Y.Offset):toBe(
							math.max(minimum, height) - 6
						)
					end
				end
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native Picker cards", function()
		local CARDS = {
			{ value = "sprint", label = "Sprint", description = "Three short laps", meta = "3 laps", icon = "flag" },
			{ value = "endurance", label = "Endurance", description = "A long race", meta = "20 laps", icon = "flag" },
			{
				value = "locked",
				label = "Night",
				description = "Unlocks at level 10",
				meta = "Soon",
				icon = "flag",
				enabled = false,
			},
		}

		verifyHarness:case("each option is a bordered card with its meta, the chosen one plated, on every input", {
			id = "native_picker_fields::native Picker cards::each option is a bordered card with its meta, the chosen one plated, on every input",
			run = function()
				local selected = Compose.cell("sprint")
				local w = world({ style = "cards", options = CARDS, selected = selected })
				local card = Nodes.as(find(w.screen, "Card-endurance"), "TextButton")
				expect((card:HasTag("facet-card-option"))):toBe(true)
				expect((Nodes.as(find(w.screen, "Card-sprint"), "TextButton"):HasTag("facet-accent"))):toBe(true)
				expect((card:HasTag("facet-accent"))):toBe(false)
				expect(Nodes.as(find(card, "Meta"), "TextLabel").Text):toBe("20 laps")
				Nodes.fire(card.Activated)
				expect((selected:peek())):toBe("endurance")
				expect((card:HasTag("facet-accent"))):toBe(true)
				local locked = Nodes.as(find(w.screen, "Card-locked"), "TextButton")
				expect(locked.Selectable):toBe(false)
				Nodes.fire(locked.Activated)
				expect((selected:peek())):toBe("endurance")
				w.stop()
			end,
		})

		verifyHarness:case("choosing the chosen card again clears it only when the selection is not required", {
			id = "native_picker_fields::native Picker cards::choosing the chosen card again clears it only when the selection is not required",
			run = function()
				local optional = Compose.cell("sprint")
				local w = world({ style = "cards", options = CARDS, selected = optional, required = false })
				Nodes.fire(Nodes.as(find(w.screen, "Card-sprint"), "TextButton").Activated)
				expect((optional:peek())):toBeNil()
				w.stop()
				local kept = Compose.cell("sprint")
				local w2 = world({ style = "cards", options = CARDS, selected = kept })
				Nodes.fire(Nodes.as(find(w2.screen, "Card-sprint"), "TextButton").Activated)
				expect((kept:peek())):toBe("sprint")
				w2.stop()
			end,
		})

		verifyHarness:case("a long radio or card label wraps inside its row instead of running past it", {
			id = "native_picker_fields::native Picker cards::a long radio or card label wraps inside its row instead of running past it",
			run = function()
				local LONG = { { value = "a", label = string.rep("A long label ", 12) }, { value = "b", label = "B" } }
				for _, style in { "radioGroup", "cards" } do
					local w = world({ style = style, options = LONG, selected = Compose.cell("b") })
					local button = Nodes.as(find(w.screen, if style == "cards" then "Card-a" else "a"), "TextButton")
					local box = if style == "cards" then button else Nodes.as(find(w.screen, "P"), "Frame")
					w.engine.environment.poke(box, "AbsoluteSize", w.engine.types.Vector2.new(300, 44))
					local title = Nodes.as(find(button, "Title"), "TextLabel")
					expect(`{style} {title.TextWrapped}`):toBe(`{style} true`)
					local limit = assert(title:FindFirstChildWhichIsA("UISizeConstraint"))
					expect(`{style} {limit ~= nil and limit.MaxSize.X < 300}`):toBe(`{style} true`)
					w.stop()
				end
			end,
		})
	end)

	verifyHarness:suite("native Picker option indicator and search rows", function()
		verifyHarness:case("a searchable list's chosen row paints no wash and wears a check instead", {
			id = "native_picker_fields::native Picker option indicator and search rows::a searchable list's chosen row paints no wash and wears a check instead",
			run = function()
				local w = world({ label = "Track", query = Compose.cell("") }, "Touch")
				Nodes.fire(Nodes.as(find(w.screen, "Presentation"), "TextButton").Activated)
				local row = Nodes.as(find(assert(find(w.screen, "Choices")), "normal"), "TextButton")
				expect((row:HasTag("facet-selected"))):toBe(false)
				expect((row:HasTag("facet-choice-current"))):toBe(false)
				expect(Nodes.as(find(row, "TrailingIcon"), "ImageLabel").Visible):toBe(true)
				expect(
					Nodes.as(
						find(assert(find(assert(find(w.screen, "Choices")), "easy")), "TrailingIcon"),
						"ImageLabel"
					).Visible
				):toBe(false)
				w.stop()
			end,
		})

		verifyHarness:case("an automatic picker lists its options as rows at ten feet, whatever the pointer", {
			id = "native_picker_fields::native Picker option indicator and search rows::an automatic picker lists its options as rows at ten feet, whatever the pointer",
			run = function()
				local five = table.clone(THREE)
				table.insert(five, { value = "expert", label = "Expert" })
				table.insert(five, { value = "master", label = "Master" })
				local near = world({ options = five }, "KeyboardAndMouse")
				near.engine.environment.poke(near.screen, "AbsoluteSize", near.engine.types.Vector2.new(300, 600))
				expect(find(near.screen, "Trigger") ~= nil):toBe(true)
				near.stop()
				local far = world({ options = five }, "KeyboardAndMouse", true)
				expect((find(far.screen, "Trigger"))):toBeNil()
				expect(find(far.screen, "master") ~= nil):toBe(true)
				far.stop()
			end,
		})
		verifyHarness:case(
			"a navigation link opens its list in a panel attached to the control, without dimming the page",
			{
				id = "native_picker_fields::native Picker option indicator and search rows::a navigation link opens its list in a panel attached to the control, without dimming the page",
				run = function()
					local w = world({ label = "Track", style = "navigationLink" })
					w.engine.environment.poke(w.screen, "AbsoluteSize", w.engine.types.Vector2.new(800, 600))
					local trigger = Nodes.as(find(w.screen, "P"), "TextButton")
					w.engine.environment.poke(trigger, "AbsolutePosition", w.engine.types.Vector2.new(100, 100))
					w.engine.environment.poke(trigger, "AbsoluteSize", w.engine.types.Vector2.new(300, 44))
					Nodes.fire(trigger.Activated)
					local modal = Nodes.as(find(w.screen, "PopoverModal"), "Frame")
					expect(modal ~= nil):toBe(true)
					local backdrop = Nodes.as(find(modal, "Scrim"), "ScrollingFrame")
					expect(backdrop.BackgroundTransparency):toBe(1)
					expect((backdrop:HasTag("facet-scrim"))):toBe(false)
					local panel = Nodes.as(find(modal, "Panel"), "Frame")
					expect((panel:HasTag("facet-panel"))):toBe(true)
					w.engine.environment.poke(panel, "AbsoluteSize", w.engine.types.Vector2.new(344, 200))
					local left = panel.Position.X.Offset - panel.AnchorPoint.X * 344
					local top = panel.Position.Y.Offset - panel.AnchorPoint.Y * 200
					expect(math.abs(left + 344 - 400) < 1):toBe(true)
					expect(top > 144):toBe(true)
					expect(find(panel, "PickerSearch") ~= nil):toBe(true)
					expect(find(modal, "Tail") ~= nil):toBe(true)
					Nodes.fire(Nodes.as(find(assert(find(panel, "Choices")), "hard"), "TextButton").Activated)
					expect((w.selected:peek())):toBe("hard")
					expect((find(w.screen, "PopoverModal"))):toBeNil()
					w.stop()
				end,
			}
		)

		verifyHarness:case("normalizes options that supply id without value", {
			id = "native_picker_fields::native Picker option indicator and search rows::normalizes options that supply id without value",
			run = function()
				local rawOptions = {
					{ id = "all", label = "All" },
					{ id = "motors", label = "Motors" },
				}
				local w = world({ options = rawOptions, style = "segmented" })
				w.selected:set("all")
				Nodes.fire(Nodes.as(find(w.screen, "motors"), "TextButton").Activated)
				expect((w.selected:peek())):toBe("motors")
				w.stop()
			end,
		})
	end)
end
