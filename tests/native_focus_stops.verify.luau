--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")
local InputTypes = require("../src/ui/input_types")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	local galleryModules = require("./lib/gallery_modules")
	local Facet = require("../src")
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_focus_stops_fixtures").setup
	local selectableInside = require("./native_focus_stops_fixtures").selectableInside
	local catalogue = require("../examples/gallery/client/demo_picker")

	describe("an adjustable claims its axis on its own stop only", function()
		require("./native_focus_stops_stepper")(verifyHarness)
	end)

	describe("focus ring part", function()
		local case = Cases.bdd(it, "native_focus_stops::focus ring part::")
		local function ringWorld(scaled: boolean)
			local w = setup(function(_, Host: RobloxHost)
				local row = Host.Frame {
					Name = "Row",
					Selectable = true,
					Host.Frame { Name = "Track", Host.Frame { Name = "Knob" } },
				}
				return if scaled then Host.Frame { Host.UIScale { Scale = 0.5 }, row } else row
			end)
			local playerGui = w.engine.new("PlayerGui")
			local stopRing = Facet.Roblox.createRuntime(w.engine).mount(function()
				return w.UI.focusRing(playerGui)
			end, playerGui)
			return w, playerGui, stopRing
		end

		case("draws on FacetFocusPart and follows it", function()
			local w, playerGui, stopRing = ringWorld(false)
			local V2 = w.engine.types.Vector2
			local row, knob = Nodes.as(w.find("Row"), "Frame"), Nodes.as(w.find("Knob"), "Frame")
			w.engine.environment.poke(row, "AbsolutePosition", V2.new(100, 100))
			w.engine.environment.poke(row, "AbsoluteSize", V2.new(600, 60))
			w.engine.environment.poke(knob, "AbsolutePosition", V2.new(300, 110))
			w.engine.environment.poke(knob, "AbsoluteSize", V2.new(44, 44))
			row:SetAttribute("FacetFocusPart", "Track/Knob")
			w.gui.SelectedObject = row
			local image = playerGui.SelectionImageObject
			expect(image.Position.X.Scale * 600):toBeCloseTo(200, 1e-4)
			expect(image.Position.X.Offset):toBe(-2)
			expect(image.Size.X.Scale * 600):toBeCloseTo(44, 1e-4)
			expect(image.Size.X.Offset):toBe(4)
			w.engine.environment.poke(knob, "AbsolutePosition", V2.new(320, 110))
			expect(image.Position.X.Scale * 600):toBeCloseTo(220, 1e-4)
			stopRing()
			w.stop()
		end)

		case("draws on an ancestor named with .. and covers it", function()
			local w, playerGui, stopRing = ringWorld(false)
			local V2 = w.engine.types.Vector2
			local row, knob = Nodes.as(w.find("Row"), "Frame"), Nodes.as(w.find("Knob"), "Frame")
			w.engine.environment.poke(row, "AbsolutePosition", V2.new(100, 100))
			w.engine.environment.poke(row, "AbsoluteSize", V2.new(600, 60))
			w.engine.environment.poke(knob, "AbsolutePosition", V2.new(300, 110))
			w.engine.environment.poke(knob, "AbsoluteSize", V2.new(44, 44))
			knob.Selectable = true
			knob:SetAttribute("FacetFocusPart", "../..")
			w.gui.SelectedObject = knob
			local image = playerGui.SelectionImageObject
			expect(image.Position.X.Scale * 44):toBeCloseTo(-200, 1e-4)
			expect(image.Size.X.Scale * 44):toBeCloseTo(600, 1e-4)
			expect(image.Size.Y.Scale * 44):toBeCloseTo(60, 1e-4)
			stopRing()
			w.stop()
		end)

		case("a framed field's text box rings its whole plate, icon and all", function()
			local w = setup(function(UI: FacetControls)
				local fieldProps: InputProps.TextInputCellProps = {
					value = Compose.cell(""),
					presentation = "search",
					controlSize = "compact",
					clearButton = true,
				}
				return UI.TextInput(fieldProps)
			end)
			local input = Nodes.as(w.find("Input"), "Frame")
			local box = assert(input:FindFirstChildWhichIsA("TextBox", true))
			local path = box:GetAttribute("FacetFocusPart")
			expect((type(path))):toBe("string")
			local at: Instance? = box
			for name in string.gmatch(tostring(path), "[^/]+") do
				at = if at == nil then nil elseif name == ".." then at.Parent else at:FindFirstChild(name)
			end
			expect(at):toBe(input)
			expect(input:FindFirstChild("SearchIcon", true) ~= nil):toBe(true)
			w.stop()
		end)

		case("stays on the part under a parent UIScale because it is placed in the stop's own proportions", function()
			local w, playerGui, stopRing = ringWorld(true)
			local V2 = w.engine.types.Vector2
			local row, knob = Nodes.as(w.find("Row"), "Frame"), Nodes.as(w.find("Knob"), "Frame")
			w.engine.environment.poke(row, "AbsolutePosition", V2.new(50, 50))
			w.engine.environment.poke(row, "AbsoluteSize", V2.new(300, 30))
			w.engine.environment.poke(knob, "AbsolutePosition", V2.new(150, 55))
			w.engine.environment.poke(knob, "AbsoluteSize", V2.new(22, 22))
			row:SetAttribute("FacetFocusPart", "Track/Knob")
			w.gui.SelectedObject = row
			local image = playerGui.SelectionImageObject
			expect(image.Size.X.Scale * row.AbsoluteSize.X):toBeCloseTo(knob.AbsoluteSize.X, 1e-4)
			expect(image.Size.Y.Scale * row.AbsoluteSize.Y):toBeCloseTo(knob.AbsoluteSize.Y, 1e-4)
			expect(image.Position.X.Scale * row.AbsoluteSize.X):toBeCloseTo(100, 1e-4)
			expect(image.Position.Y.Scale * row.AbsoluteSize.Y):toBeCloseTo(5, 1e-4)
			stopRing()
			w.stop()
		end)
	end)

	describe("the Slider is one stop", function()
		for _, variant: { label: string?, thumb: ("always" | "auto" | "none")?, row: InputTypes.Row?, axis: "y"? } in
			typed<<{ { label: string?, thumb: ("always" | "auto" | "none")?, row: InputTypes.Row?, axis: "y"? } }>>({
				{ label = "Boost" },
				{ label = "Boost", thumb = "auto" },
				{ row = { title = "Boost" } },
				{ axis = "y", label = "Rear" },
			})
		do
			it(
				`one stop for {variant.axis or "horizontal"} {if variant.row then "row" else variant.thumb or "always"}`,
				{
					id = "native_focus_stops::"
						.. "the Slider is one stop"
						.. "::"
						.. `one stop for {variant.axis or "horizontal"} {if variant.row
							then "row"
							else variant.thumb or "always"}`,
					run = function()
						local value = Compose.cell(30)
						local spec: InputProps.SliderCellProps = {
							value = value,
							min = 0,
							max = 100,
							step = 5,
							label = variant.label,
							thumb = variant.thumb,
							row = variant.row,
							axis = variant.axis,
						}
						local w = setup(function(UI: FacetControls, Host: RobloxHost)
							return Host.Frame { UI.Slider "S"(spec) }
						end)
						local slider = Nodes.as(w.find("S"), "Frame")
						expect(slider.Selectable):toBe(true)
						expect((selectableInside(slider))):toEqual({})
						expect((slider:HasTag("facet-adjustable"))):toBe(true)
						expect((slider:GetAttribute("axis"))):toBe(
							if variant.axis == "y" then "vertical" else "horizontal"
						)
						local part = slider:GetAttribute("FacetFocusPart")
						expect((type(part))):toBe("string")
						w.gui.SelectedObject = slider
						w.press(if variant.axis == "y" then "DPadUp" else "DPadRight")
						expect((value:peek())):toBe(35)
						w.stop()
					end,
				}
			)
		end
	end)

	describe("M1: the Stepper", function()
		it("M1 is one stop: Left and the stick change it, the buttons are not stops, Up and Down leave", {
			id = "native_focus_stops::M1: the Stepper::M1 is one stop: Left and the stick change it, the buttons are not stops, Up and Down leave",
			run = function()
				local value = Compose.cell(6)
				local w = setup(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame { UI.Stepper "Volume" { value = value, max = 10 } }
				end)
				local stepper = Nodes.as(w.find("Volume"), "Frame")
				expect((selectableInside(stepper))):toEqual({})
				expect(stepper.Selectable):toBe(true)
				w.gui.SelectedObject = stepper
				w.press("DPadLeft")
				expect((value:peek())):toBe(5)
				w.stick(-1, 0)
				w.stick(0, 0)
				expect((value:peek())):toBe(4)
				expect(stepper.NextSelectionUp):toBe(nil)
				expect(stepper.NextSelectionDown):toBe(nil)
				Nodes.fire(Nodes.as(w.find("Increase", stepper), "TextButton").Activated)
				expect((value:peek())):toBe(5)
				w.stop()
			end,
		})
	end)

	describe("the range Slider is one stop", function()
		local case = Cases.bdd(it, "native_focus_stops::the range Slider is one stop::")
		case("Return does not switch the handle while a TextBox has the keyboard", function()
			local w = setup(function(UI: FacetControls, Host: RobloxHost)
				local rangeProps: InputProps.SliderRangeProps = {
					value = Compose.cell({ lower = 20, upper = 60 }),
					range = true,
					min = 0,
					max = 100,
				}
				return Host.Frame {
					UI.Slider "Tilt"(rangeProps),
				}
			end)
			local slider = Nodes.as(w.find("Tilt"), "Frame")
			w.gui.SelectedObject = slider
			local box = w.engine.new("TextBox")
			w.engine.environment.fakeOn(w.input, "GetFocusedTextBox", function()
				return box
			end)
			w.action("SwitchThumb")
			expect((slider:GetAttribute("adjusting"))):toBe("lower")
			w.engine.environment.fakeOn(w.input, "GetFocusedTextBox", function()
				return nil
			end)
			w.action("SwitchThumb")
			expect((slider:GetAttribute("adjusting"))):toBe("upper")
			w.stop()
		end)

		case("Return switches the handle even beside a dialog's default button", function()
			local w = setup(function(UI: FacetControls, Host: RobloxHost)
				local rangeProps: InputProps.SliderRangeProps = {
					value = Compose.cell({ lower = 20, upper = 60 }),
					range = true,
					min = 0,
					max = 100,
				}
				return Host.Frame {
					UI.Slider "Tilt"(rangeProps),
					UI.Button "Save" {
						label = "Save",
						dialogAction = "default",
						onActivate = function() end,
					},
				}
			end)
			w.gui.SelectedObject = Nodes.as(w.find("Tilt"), "Frame")
			local best, bestPriority = nil, -math.huge
			for _, context in w.parent:GetDescendants() do
				if context:IsA("InputContext") and context.Enabled then
					for _, action in context:GetChildren() do
						for _, binding in action:GetChildren() do
							if
								Nodes.as(binding, "InputBinding").KeyCode == w.engine.types.Enum.KeyCode.Return
								and context.Priority > bestPriority
							then
								best, bestPriority = action.Name, context.Priority
							end
						end
					end
				end
			end
			expect(best):toBe("SwitchThumb")
			w.stop()
		end)

		case("lands on the lower handle, A switches, arrows and stick move the adjusted handle", function()
			local value = Compose.cell({ lower = 20, upper = 60 })
			local w = setup(function(UI: FacetControls, Host: RobloxHost)
				local rangeProps: InputProps.SliderRangeProps =
					{ value = value, range = true, min = 0, max = 100, step = 5 }
				return Host.Frame {
					UI.Slider "Tilt"(rangeProps),
				}
			end)
			local slider = Nodes.as(w.find("Tilt"), "Frame")
			expect(slider.Selectable):toBe(true)
			expect((selectableInside(slider))):toEqual({})
			w.gui.SelectedObject = slider
			expect((slider:GetAttribute("adjusting"))):toBe("lower")
			expect(string.find(tostring(slider:GetAttribute("FacetFocusPart")), "HandleLower", 1, true) ~= nil):toBe(
				true
			)
			w.press("DPadRight")
			expect(value:peek().lower):toBe(25)
			local names = {}
			for _, binding in
				Nodes.as(
					Nodes.as(w.find("FacetSwitchThumb", w.parent), "InputContext"):FindFirstChild("SwitchThumb"),
					"InputAction"
				):GetChildren()
			do
				table.insert(names, Nodes.as(binding, "InputBinding").KeyCode.Name)
			end
			table.sort(names)
			expect(names):toEqual({ "ButtonA", "Return" })
			expect((w.action("SwitchThumb"))):toBe(true)
			expect((slider:GetAttribute("adjusting"))):toBe("upper")
			expect(string.find(tostring(slider:GetAttribute("FacetFocusPart")), "HandleUpper", 1, true) ~= nil):toBe(
				true
			)
			w.stick(1, 0)
			w.stick(0, 0)
			expect(value:peek().upper):toBe(65)
			expect((w.action("SwitchThumb"))):toBe(true)
			expect((slider:GetAttribute("adjusting"))):toBe("lower")
			expect((w.action("SwitchThumb"))):toBe(true)
			w.gui.SelectedObject = nil
			w.gui.SelectedObject = slider
			expect((slider:GetAttribute("adjusting"))):toBe("lower")
			w.stop()
		end)
	end)

	describe("other adjustables are one stop", function()
		local case = Cases.bdd(it, "native_focus_stops::other adjustables are one stop::")
		case("Rating and LevelPicker hold no selectable part", function()
			local w = setup(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					UI.Rating "Stars" { value = Compose.cell(2), count = 5 },
					UI.LevelPicker "Level" { value = Compose.cell(1), count = 4 },
				}
			end)
			for _, name in { "Stars", "Level" } do
				local root = Nodes.as(w.find(name), "TextButton")
				expect(root.Selectable):toBe(true)
				expect((selectableInside(root))):toEqual({})
			end
			w.stop()
		end)

		case("UI.adjustable makes its node the stop", function()
			local steps = {}
			local w = setup(function(UI: FacetControls, Host: RobloxHost)
				local node = Host.Frame { Name = "Dial" }
				UI.adjustable(node, {
					onAdjust = function(direction)
						table.insert(steps, direction)
					end,
				})
				return node
			end)
			local dial = Nodes.as(w.find("Dial"), "Frame")
			expect(dial.Selectable):toBe(true)
			w.gui.SelectedObject = dial
			w.press("DPadLeft")
			w.stick(1, 0)
			w.stick(0, 0)
			expect(steps):toEqual({ -1, 1 })
			w.stop()
		end)
	end)

	describe("every Showcase value control is one stop", function()
		local function check(label: string, build: (ExampleContext) -> unknown) end
		for _, demo in catalogue.list() do
			check("lint " .. demo.id, function(ctx)
				return galleryModules.load(demo.kind, demo.module).build(ctx)
			end)
		end
		for _, groupName in { "all_controls", "collections", "motion_layout" } do
			for _, section in galleryModules.groups(groupName) do
				for _, tab in section.tabs do
					check(`lint {groupName}/{section.id}/{tab.id}`, function(ctx)
						return tab.scenario.build(ctx)
					end)
				end
			end
		end
	end)

	return nil
end
