--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local fadeKit = require("./lib/fade")
	type PickerOption = typeof(require("@repo/tools/typecheck/aliases").PickerOption)
	local Compose = require("./native_navigation_menu_fixtures").Compose
	local themes = require("./native_navigation_menu_fixtures").themes
	local setup = require("./native_navigation_menu_fixtures").setup
	local find = require("./native_navigation_menu_fixtures").find
	local V2 = require("./native_navigation_menu_fixtures").V2

	describe("native parity weaker menus", function()
		it("fits an explicit segmented strip inside the width of its labelled row: one constraint, shared width", {
			id = "native_navigation::native parity weaker menus::fits an explicit segmented strip inside the width of its labelled row: one constraint, shared width",
			run = function()
				local world = setup(function(UI, Host)
					local pickerProps1: NavigationProps.SinglePickerSpec<string> = {
						label = "Handling",
						style = "segmented",
						selected = Compose.cell("a"),
						options = {
							typed<<FixtureNavigationTypes.PickerOption<string>>>({
								value = "a",
								label = "Arcade handling",
							}),
							typed<<FixtureNavigationTypes.PickerOption<string>>>({
								value = "b",
								label = "Simulation handling",
							}),
							typed<<FixtureNavigationTypes.PickerOption<string>>>({
								value = "c",
								label = "Drift assist",
							}),
							typed<<FixtureNavigationTypes.PickerOption<string>>>({
								value = "d",
								label = "Rally gravel",
							}),
						},
					}
					return Host.Frame {
						UI.Picker "Handling"(pickerProps1),
					}
				end)
				local row = Nodes.as(find(world.root, "Handling"), "Frame")
				local options = Nodes.as(find(row, "Options"), "ScrollingFrame")

				expect(options.ClassName):toBe("ScrollingFrame")
				expect(assert(options:FindFirstChildWhichIsA("UIListLayout", true)).Wraps):toBe(false)
				local floor = Nodes.as(options:FindFirstChild("TargetFloor"), "UISizeConstraint")
				expect(floor.MinSize.Y):toBe(50)
				local constraints = 0
				for _, child in options:GetChildren() do
					if child.ClassName == "UISizeConstraint" then
						constraints += 1
					end
				end
				expect(constraints):toBe(1)
				world.engine.environment.poke(row, "AbsoluteSize", V2(world, 390, 100))
				expect(floor.MaxSize.X):toBe(390)
				world.engine.environment.poke(row, "AbsoluteSize", V2(world, 1280, 100))
				expect(floor.MaxSize.X):toBe(1280)
				world.stop()
			end,
		})
	end)

	describe("Segmented Picker caption geometry", function()
		local case = Cases.bdd(it, "native_navigation::Segmented Picker caption geometry::")
		case("shares one horizontal height and keeps compact touch targets", function()
			for _, touch in { false, true } do
				local world = setup(function(UI: FacetControls)
					local controlProps: NavigationProps.SinglePickerSpec<string> = {
						style = "segmented",
						controlSize = "compact",
						selected = Compose.cell("a"),
						options = { { value = "a", label = "Device" }, { value = "b", label = "Theme" } },
					}
					return UI.Picker "Mode"(controlProps)
				end)
				world.engine.environment.poke(
					world.input,
					"PreferredInput",
					if touch
						then world.engine.types.Enum.PreferredInput.Touch
						else world.engine.types.Enum.PreferredInput.KeyboardAndMouse
				)
				local picker, segment =
					Nodes.as(find(world.root, "Mode"), "ScrollingFrame"), Nodes.as(find(world.root, "a"), "TextButton")
				expect(picker.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
				expect(picker.Size.Y.Offset):toBe(segment.Size.Y.Offset + 6)
				if touch then
					assert(segment.Size.Y.Offset >= 44, `Touch segment height {segment.Size.Y.Offset} is below 44`)
				end
				world.stop()
			end
		end)
		case("paints a segmented field label only with its settled options", function()
			local world = setup(function(UI)
				local controlProps: NavigationProps.SinglePickerSpec<string> = {
					label = "Motion",
					style = "segmented",
					selected = Compose.cell("device"),
					options = { { value = "device", label = "Device" }, { value = "none", label = "None" } },
				}
				return UI.Picker "Motion"(controlProps)
			end)
			local paint = Nodes.as(Nodes.as(find(world.root, "Motion"), "Frame"):FindFirstChild("Label"), "TextLabel")
			expect(paint:FindFirstChild("FadePaint") ~= nil):toBe(true)
			local options = Nodes.as(find(world.root, "Options"), "ScrollingFrame")
			local function opacity(node: GuiObject)
				return fadeKit.of(node)
			end
			expect(opacity(paint)):toBe(opacity(options))
			expect(opacity(paint)):toBe(1)
			for _, node in options:GetDescendants() do
				if node:IsA("GuiObject") then
					world.engine.environment.poke(node, "AbsoluteSize", V2(world, 70, 44))
				end
			end
			world.engine.environment.poke(options, "AbsoluteSize", V2(world, 160, 50))
			world.step(0.05)
			expect(opacity(paint)):toBe(1)
			world.engine.environment.poke(paint, "AbsoluteSize", V2(world, 44, 16))
			world.engine.environment.poke(paint, "TextBounds", V2(world, 44, 16))
			world.step(0.1)
			expect(opacity(paint)):toBe(opacity(options))
			expect(opacity(paint)):toBe(0)
			world.stop()
		end)
		case("keeps a touch segment target inside an authored 44-point format strip", function()
			local world = setup(function(UI, Host, engine)
				local controlProps: NavigationProps.SinglePickerSpec<string> = {
					style = "segmented",
					selected = Compose.cell("rgb"),
					options = { { value = "rgb", label = "RGB" }, { value = "hsv", label = "HSV" } },
					Size = engine.types.UDim2.fromOffset(0, 44),
					AutomaticSize = engine.types.Enum.AutomaticSize.X,
				}
				return UI.Picker "Format"(controlProps)
			end)
			world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Touch)
			local picker, segment =
				Nodes.as(find(world.root, "Format"), "ScrollingFrame"), Nodes.as(find(world.root, "rgb"), "TextButton")
			expect(segment.Size.Y.Offset >= 44):toBe(true)
			expect(
				Nodes.as(picker:FindFirstChild("TargetFloor"), "UISizeConstraint").MinSize.Y
					>= segment.Size.Y.Offset + 6
			):toBe(true)
			world.stop()
		end)
		case("fits compact skinned segment captions when the painted font is taller", function()
			local samples = {
				{
					package = require("../examples/themes/compact_pointer").build(themes),
					base = 12,
					painted = 13,
					chrome = 4,
				},
				{
					package = require("../examples/themes/pixel_quest").build(themes),
					base = 14,
					painted = 16,
					chrome = 16,
				},
			}
			for _, sample in samples do
				local world = setup(function(UI: FacetControls)
					local controlProps: NavigationProps.SinglePickerSpec<string> = {
						style = "segmented",
						controlSize = "compact",
						selected = Compose.cell("3"),
						options = {
							{ value = "3", label = "3" },
							{ value = "5", label = "5" },
							{ value = "10", label = "10" },
						},
					}
					return UI.Picker "Laps"(controlProps)
				end, { theme = sample.package })
				local picker = Nodes.as(find(world.root, "Laps"), "ScrollingFrame")
				for _, name in { "3", "5", "10" } do
					local segment = Nodes.as(find(picker, name), "TextButton")
					local caption = assert(segment:FindFirstChild("Label", true))
					world.engine.environment.poke(segment, "TextBounds", V2(world, 11, sample.base))
					world.engine.environment.poke(caption, "TextBounds", V2(world, 11, sample.painted))
					expect(segment.Size.Y.Offset >= sample.painted + sample.chrome):toBe(true)
					expect(picker.Size.Y.Offset >= sample.painted + sample.chrome + 6):toBe(true)
				end
				world.stop()
			end
		end)
		case("reserves the caption and both native padding edges", function()
			local world = setup(function(UI)
				local controlProps: NavigationProps.SinglePickerSpec<string> = {
					style = "segmented",
					selected = Compose.cell("a"),
					options = { { value = "a", label = "Device" }, { value = "b", label = "Theme" } },
				}
				return UI.Picker "Device"(controlProps)
			end)
			local segment = Nodes.as(find(world.root, "a"), "TextButton")
			world.runtime.mount(function()
				return world.runtime.constructors.UIPadding {
					PaddingLeft = world.engine.types.UDim.new(0, 17),
					PaddingRight = world.engine.types.UDim.new(0, 19),
				}
			end, segment)
			local padding = assert(segment:FindFirstChildWhichIsA("UIPadding"))
			local floor = assert(segment:FindFirstChildWhichIsA("UISizeConstraint"))
			local minimum = floor.MinSize
			world.engine.environment.poke(segment, "TextBounds", V2(world, 68, 16))
			expect(segment.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.X)
			expect(padding.PaddingLeft.Offset + padding.PaddingRight.Offset):toBe(36)
			expect(floor.MinSize):toBe(minimum)
			world.stop()
		end)
		case("uses logical caption height without reading its own painted height", function()
			local world = setup(function(UI: FacetControls, Host: RobloxHost)
				local pickerProps1: NavigationProps.SinglePickerSpec<string> = {
					style = "segmented",
					selected = Compose.cell("a"),
					options = { { value = "a", label = "Device" }, { value = "b", label = "Theme" } },
				}
				return Host.Frame {
					Host.UIScale { Scale = 2 },
					UI.Picker "Mode"(pickerProps1),
				}
			end, { theme = require("../examples/themes/glossy_touch").build(themes) })
			local picker, segment =
				Nodes.as(find(world.root, "Mode"), "ScrollingFrame"), Nodes.as(find(world.root, "a"), "TextButton")
			for _, node in picker:GetDescendants() do
				if node.Name == "LayoutUnit" then
					world.engine.environment.poke(node, "AbsoluteSize", V2(world, 200, 2))
				end
			end
			local caption = segment:FindFirstChild("Title", true) or segment:FindFirstChild("Label", true) or segment
			world.engine.environment.poke(caption, "TextBounds", V2(world, 136, 80))
			expect(picker.Size.Y.Offset):toBe(62)
			local height = picker.Size.Y.Offset
			for frame = 1, 30 do
				world.engine.environment.poke(segment, "AbsoluteSize", V2(world, 140, 80 + frame * 10))
				world.step(1 / 30)
				expect(picker.Size.Y.Offset):toBe(height)
			end
			world.stop()
		end)
	end)
end
