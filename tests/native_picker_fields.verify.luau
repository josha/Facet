--!strict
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

	local function find(root: any, name: string): any
		if root.Name == name then
			return root
		end
		for _, child in root:GetChildren() do
			local found = find(child, name)
			if found then
				return found
			end
		end
		return nil
	end

	local function all(root: any, name: string): { any }
		local out = {}
		for _, node in root:GetDescendants() do
			if node.Name == name then
				table.insert(out, node)
			end
		end
		return out
	end

	local function world(spec: any, preferred: string?, tenFoot: boolean?): any
		local engine: any = engines.new()
		local gui = engine.new("GuiService")
		if tenFoot then
			gui.IsTenFootInterface = function()
				return true
			end
		end
		local input = engine.new("UserInputService")
		input.GetFocusedTextBox = function()
			return nil
		end
		engine.environment.poke(
			input,
			"PreferredInput",
			engine.types.Enum.PreferredInput[preferred or "KeyboardAndMouse"]
		)
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local UI: any = controls(Compose, runtime, {
			types = engine.types,
			services = { GuiService = gui, UserInputService = input },
		})
		local built = table.clone(spec)
		built.selected = built.selected or Compose.cell("normal")
		built.options = built.options or THREE
		local target = engine.new("Folder")
		local stop, screen: any = runtime.mount(function()
			return Facet.host(runtime).ScreenGui({
				UI.Picker "P"(built),
			})
		end, target)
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

	local function open(w: any)
		find(w.screen, "Trigger").Activated:Fire()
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
						local red: Frame = assert(target:FindFirstChild("red", true):FindFirstChild("Dot", true))
						local green: Frame = assert(target:FindFirstChild("green", true):FindFirstChild("Dot", true))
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
					local engine: any = engines.new()
					local runtime: ComposeRuntime = Roblox.createRuntime(engine)
					local UI: any = controls(Compose, runtime, { types = engine.types })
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
				local panel = find(w.screen, "MenuPanel")
				w.engine.environment.poke(
					find(panel, "MenuRows"),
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
				find(searchable.screen, "P").Activated:Fire()
				local body = find(find(searchable.screen, "PopoverModal"), "Body")
				expect(find(body, "Choices") ~= nil):toBe(true)
				searchable.engine.environment.poke(
					find(body, "Flow"),
					"AbsoluteSize",
					searchable.engine.types.Vector2.new(400, 1320)
				)
				expect(body.Size.Y.Offset):toBe(96 - 16)
				searchable.stop()
				local tiny = world({ style = "menu", options = LONG, maxHeight = 10 })
				open(tiny)
				local tinyPanel = find(tiny.screen, "MenuPanel")
				tiny.engine.environment.poke(
					find(tinyPanel, "MenuRows"),
					"AbsoluteSize",
					tiny.engine.types.Vector2.new(280, 30 * 44)
				)
				expect(tinyPanel.Size.Y.Offset >= 44):toBe(true)
				tiny.stop()
				for _, bad in { 0, math.huge, 0 / 0, "96" } do
					expect((pcall(world, { style = "menu", maxHeight = bad }))):toBe(false)
				end
				expect((pcall(world, { style = "segmented", maxHeight = 96 }))):toBe(false)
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
					w.input.GetLastInputType = function()
						return w.engine.types.Enum.UserInputType.Keyboard
					end
					w.gui.SelectedObject = find(w.screen, "Trigger")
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
					local row = find(w.screen, "b")
					local avatar = find(row, "Avatar")
					expect(avatar ~= nil):toBe(true)
					expect(avatar.Selectable):toBe(false)
					expect(avatar.Active):toBe(false)
					expect(avatar.Interactable):toBe(false)
					expect(
						avatar.LayoutOrder
							< find(row, "Content"):FindFirstChildWhichIsA("TextLabel", true).LayoutOrder + 100
					):toBe(true)
					expect(find(find(row, "Accessories"), "Count").Text):toBe("2")
					local disabled = find(w.screen, "c")
					expect(disabled.Interactable):toBe(false)
					disabled.Activated:Fire()
					expect((selected:peek())):toBe("a")
					row.Activated:Fire()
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
					find(w.screen, "LabelMeasure"),
					"TextBounds",
					w.engine.types.Vector2.new(190, 18)
				)
				w.engine.environment.poke(find(w.screen, "P"), "AbsoluteSize", w.engine.types.Vector2.new(200, 44))
				open(w)
				expect(find(find(find(w.screen, "normal"), "Accessories"), "Count").Text):toBe("3")
				expect(find(find(w.screen, "normal"), "Meta").Text):toBe("Crew")
				local headings = {}
				for _, node in all(w.screen, "SectionTitle") do
					table.insert(headings, node.Text)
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
					find(w.screen, "LabelMeasure"),
					"TextBounds",
					w.engine.types.Vector2.new(190, 18)
				)
				w.engine.environment.poke(find(w.screen, "P"), "AbsoluteSize", w.engine.types.Vector2.new(200, 44))
				local presentation = find(w.screen, "Presentation")
				local trigger = find(presentation, "Trigger")
				expect(trigger ~= nil and trigger:HasTag("facet-accent")):toBe(true)
				w.engine.environment.poke(find(w.screen, "P"), "AbsoluteSize", w.engine.types.Vector2.new(800, 44))
				local strip = find(w.screen, "Presentation")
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
					local picker, measure = find(w.screen, "P"), find(w.screen, "LabelMeasure")
					w.engine.environment.poke(measure, "TextBounds", w.engine.types.Vector2.new(220, 18))
					w.engine.environment.poke(picker, "AbsoluteSize", w.engine.types.Vector2.new(341, 44))
					expect((find(w.screen, "Presentation"):HasTag("facet-segmented"))):toBe(true)
					find(w.screen, "spectrum").Activated:Fire()
					expect((w.selected:peek())):toBe("spectrum")
					w.engine.environment.poke(picker, "AbsoluteSize", w.engine.types.Vector2.new(330, 44))
					expect(find(w.screen, "Trigger").Text):toBe("Spectrum")
					local trigger = find(w.screen, "Trigger")
					w.engine.environment.poke(picker, "AbsoluteSize", w.engine.types.Vector2.zero)
					expect(find(w.screen, "Trigger")):toBe(trigger)
					w.engine.environment.poke(picker, "AbsoluteSize", w.engine.types.Vector2.new(330, 44))
					expect(find(w.screen, "Trigger")):toBe(trigger)
					w.engine.environment.poke(picker, "AbsoluteSize", w.engine.types.Vector2.new(341, 44))
					w.engine.environment.poke(measure, "TextBounds", w.engine.types.Vector2.new(300, 24))
					expect(find(w.screen, "Trigger").Text):toBe("Spectrum")
					w.engine.environment.poke(measure, "TextBounds", w.engine.types.Vector2.new(220, 18))
					expect((find(w.screen, "Presentation"):HasTag("facet-segmented"))):toBe(true)
					expect((w.selected:peek())):toBe("spectrum")
					w.stop()
				end,
			}
		)

		verifyHarness:case("corners reach the strip, and a rung shrinks the segments", {
			id = "native_picker_fields::native Picker segmented vocabulary and the radio mark::corners reach the strip, and a rung shrinks the segments",
			run = function()
				local pill = world({ style = "segmented", corners = "pill" })
				expect(find(pill.screen, "Corners").CornerRadius.Scale):toBe(1)
				pill.stop()
				local square = world({ style = "segmented", corners = "square" })
				expect(find(square.screen, "Corners").CornerRadius.Scale):toBe(0)
				square.stop()
				local compact = world({ style = "segmented", controlSize = "compact" })
				expect(find(compact.screen, "P").Size.Y.Offset):toBe(36)
				for _, key in { "easy", "normal", "hard" } do
					expect(find(compact.screen, key).Size.Y.Scale):toBe(0)
					expect(find(compact.screen, key).Size.Y.Offset):toBe(30)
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
						local segment = find(w.screen, key)
						expect((segment:HasTag("facet-size-" .. rung))):toBe(true)
						local floor = segment:FindFirstChildWhichIsA("UISizeConstraint")
						expect(floor.MinSize.X + sides):toBe(44)
					end
					w.stop()
				end
				local plain = world({ style = "segmented" })
				for _, tag in find(plain.screen, "easy"):GetTags() do
					expect(string.sub(tag, 1, 11) == "facet-size-"):toBe(false)
				end
				plain.stop()
			end,
		})
		verifyHarness:case("names the option to enter after each change of selection and options", {
			id = "native_picker_fields::native Picker segmented vocabulary and the radio mark::names the option to enter after each change of selection and options",
			run = function()
				for _, style in { "segmented", "radioGroup" } do
					local fixed = world({ style = style })
					local function entry(w: typeof(fixed)): unknown
						return (find(w.screen, "P"):GetAttribute("FacetEntry"))
					end
					expect(entry(fixed)):toBe("normal")
					for _, key in { "hard", "easy", "absent", "normal" } do
						fixed.selected:set(key)
						expect(entry(fixed)):toBe(if key == "absent" then nil else key)
					end
					fixed.stop()

					local offered = Compose.cell(THREE)
					local changing = world({ style = style, options = offered })
					offered:set({ THREE[1], THREE[3] })
					expect(entry(changing)):toBe(nil)
					offered:set({ THREE[3], THREE[2], THREE[1] })
					expect(entry(changing)):toBe("normal")
					changing.selected:set("easy")
					expect(entry(changing)):toBe("easy")
					changing.stop()

					local several = world({
						style = style,
						multiple = true,
						selected = Compose.cell({ normal = true, hard = true }),
					})
					expect(entry(several)):toBe("normal")
					several.selected:set({ normal = true, hard = true, easy = true })
					expect(entry(several)):toBe("easy")
					several.selected:set({ hard = true })
					expect(entry(several)):toBe("hard")
					several.selected:set({})
					expect(entry(several)):toBe(nil)
					several.stop()
				end
			end,
		})
		verifyHarness:case("authored heights keep segments inside the track floor", {
			id = "native_picker_fields::native Picker segmented vocabulary and the radio mark::authored heights keep segments inside the track floor",
			run = function()
				local size = Compose.cell<<UDim2?>>(nil)
				local w = world({ style = "segmented", Size = size })
				for _, height in { 44, 80, 20 } do
					size:set(w.engine.types.UDim2.fromOffset(360, height))
					local minimum = find(w.screen, "TargetFloor").MinSize.Y
					for _, key in { "easy", "normal", "hard" } do
						expect(find(w.screen, key).Size.Y.Offset):toBe(math.max(minimum, height) - 6)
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
				local card = find(w.screen, "Card-endurance")
				expect((card:HasTag("facet-card-option"))):toBe(true)
				expect((find(w.screen, "Card-sprint"):HasTag("facet-accent"))):toBe(true)
				expect((card:HasTag("facet-accent"))):toBe(false)
				expect(find(card, "Meta").Text):toBe("20 laps")
				card.Activated:Fire()
				expect((selected:peek())):toBe("endurance")
				expect((card:HasTag("facet-accent"))):toBe(true)
				local locked = find(w.screen, "Card-locked")
				expect(locked.Selectable):toBe(false)
				locked.Activated:Fire()
				expect((selected:peek())):toBe("endurance")
				w.stop()
			end,
		})

		verifyHarness:case("choosing the chosen card again clears it only when the selection is not required", {
			id = "native_picker_fields::native Picker cards::choosing the chosen card again clears it only when the selection is not required",
			run = function()
				local optional = Compose.cell("sprint")
				local w = world({ style = "cards", options = CARDS, selected = optional, required = false })
				find(w.screen, "Card-sprint").Activated:Fire()
				expect((optional:peek())):toBeNil()
				w.stop()
				local kept = Compose.cell("sprint")
				local w2 = world({ style = "cards", options = CARDS, selected = kept })
				find(w2.screen, "Card-sprint").Activated:Fire()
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
					local button = find(w.screen, if style == "cards" then "Card-a" else "a")
					local box = if style == "cards" then button else find(w.screen, "P")
					w.engine.environment.poke(box, "AbsoluteSize", w.engine.types.Vector2.new(300, 44))
					local title = find(button, "Title")
					expect(`{style} {title.TextWrapped}`):toBe(`{style} true`)
					local limit = title:FindFirstChildWhichIsA("UISizeConstraint")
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
				find(w.screen, "Presentation").Activated:Fire()
				local row = find(find(w.screen, "Choices"), "normal")
				expect((row:HasTag("facet-selected"))):toBe(false)
				expect((row:HasTag("facet-choice-current"))):toBe(false)
				expect(find(row, "TrailingIcon").Visible):toBe(true)
				expect(find(find(find(w.screen, "Choices"), "easy"), "TrailingIcon").Visible):toBe(false)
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
					local trigger = find(w.screen, "P")
					w.engine.environment.poke(trigger, "AbsolutePosition", w.engine.types.Vector2.new(100, 100))
					w.engine.environment.poke(trigger, "AbsoluteSize", w.engine.types.Vector2.new(300, 44))
					trigger.Activated:Fire()
					local modal = find(w.screen, "PopoverModal")
					expect(modal ~= nil):toBe(true)
					local backdrop = find(modal, "Scrim")
					expect(backdrop.BackgroundTransparency):toBe(1)
					expect((backdrop:HasTag("facet-scrim"))):toBe(false)
					local panel = find(modal, "Panel")
					expect((panel:HasTag("facet-panel"))):toBe(true)
					w.engine.environment.poke(panel, "AbsoluteSize", w.engine.types.Vector2.new(344, 200))
					local left = panel.Position.X.Offset - panel.AnchorPoint.X * 344
					local top = panel.Position.Y.Offset - panel.AnchorPoint.Y * 200
					expect(math.abs(left + 344 - 400) < 1):toBe(true)
					expect(top > 144):toBe(true)
					expect(find(panel, "PickerSearch") ~= nil):toBe(true)
					expect(find(modal, "Tail") ~= nil):toBe(true)
					find(find(panel, "Choices"), "hard").Activated:Fire()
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
				find(w.screen, "motors").Activated:Fire()
				expect((w.selected:peek())):toBe("motors")
				w.stop()
			end,
		})
	end)
end
