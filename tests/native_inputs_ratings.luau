--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local world = require("./native_inputs_fixtures").world
	local find = require("./native_inputs_fixtures").find
	local scenario = Cases.bdd(it, "native_inputs::native input controls::")

	scenario("keeps ten large rating marks inside a bounded phone cell and accepts the final mark", function()
		local value = Compose.cell(3)
		local root, stop, engine = world(function(UI: FacetControls, engine, runtime)
			return Facet.host(runtime).Frame({
				Size = engine.types.UDim2.fromOffset(353, 44),
				UI.Rating "Stars" { value = value, count = 10, starSize = "large" },
			})
		end)
		local V = engine.types.Vector2
		engine.environment.poke(root, "AbsoluteSize", V.new(353, 44))
		local node, marks = Nodes.as(find(root, "Stars"), "TextButton"), Nodes.as(find(root, "Marks"), "Frame")
		engine.environment.poke(node, "AbsoluteSize", V.new(353, 44))
		local spacing = assert(marks:FindFirstChildWhichIsA("UIListLayout")).Padding.Offset
		local width = 0
		for index = 1, 10 do
			local mark = Nodes.as(find(marks, "Level" .. index), "TextLabel")
			expect(mark.Visible):toBe(true)
			expect(mark.Size.X.Offset > 0):toBe(true)
			expect(mark.TextSize <= mark.Size.X.Offset):toBe(true)
			width += mark.Size.X.Offset
		end
		width += 9 * spacing
		expect(width <= 353):toBe(true)
		engine.environment.poke(marks, "AbsolutePosition", V.new(10, 10))
		engine.environment.poke(marks, "AbsoluteSize", V.new(width, 36))
		local detector = Nodes.as(find(node, "Scrub"), "UIDragDetector")
		Nodes.fire(detector.DragStart, V.new(10 + width - 1, 20))
		Nodes.fire(detector.DragEnd)
		expect(value:peek()):toBe(10)
		stop()
	end)

	scenario("a touch rating tightens its spacing to fit a fixed-width holder, such as a Table column", function()
		local input
		local root, stop, engine = world(function(UI: FacetControls, engine, runtime)
			return Facet.host(runtime).Frame({
				Name = "Column",
				Size = engine.types.UDim2.fromOffset(144, 44),
				UI.Rating "Stars" { value = Compose.cell(3) },
			})
		end, function(engine)
			input = engine.new("UserInputService")
			engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", true)
			return { services = { UserInputService = input } }
		end)
		local V = engine.types.Vector2
		local node = Nodes.as(find(root, "Stars"), "TextButton")
		expect(node.Size.X.Offset):toBe(5 * 20 + 4 * 24)
		local mark = assert(Nodes.as(find(node, "Marks"), "Frame"):FindFirstChildWhichIsA("GuiObject"))
		engine.environment.poke(mark, "AbsoluteSize", V.new(20, 20))
		engine.environment.poke(root, "AbsoluteSize", V.new(144, 44))
		expect(node.Size.X.Offset):toBe(5 * 20 + 4 * 11)
		engine.environment.poke(mark, "AbsoluteSize", V.new(40, 40))
		engine.environment.poke(Nodes.as(find(node, "LayoutUnit"), "Frame"), "AbsoluteSize", V.new(200, 2))
		expect(node.Size.X.Offset):toBe(5 * 20 + 4 * 2)
		engine.environment.poke(root, "AbsoluteSize", V.new(800, 88))
		expect(node.Size.X.Offset):toBe(5 * 20 + 4 * 24)
		stop()
	end)

	scenario(
		"a touch level picker shrinks beside a sibling in a row and spaces its marks to the width it is drawn at",
		function()
			local input
			local root, stop, engine = world(function(UI: FacetControls, engine, runtime)
				return Facet.host(runtime).Frame({
					Name = "Pair",
					Size = engine.types.UDim2.fromOffset(337, 44),
					UI.LevelPicker "Bars" { value = Compose.cell(2), count = 10 },
				})
			end, function(engine)
				input = engine.new("UserInputService")
				engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", true)
				return { services = { UserInputService = input } }
			end)
			local V = engine.types.Vector2
			local node = Nodes.as(find(root, "Bars"), "TextButton")
			local flex = assert(node:FindFirstChildWhichIsA("UIFlexItem"))
			expect(flex and flex.FlexMode):toBe(engine.types.Enum.UIFlexMode.Shrink)
			local mark = assert(Nodes.as(find(node, "Marks"), "Frame"):FindFirstChildWhichIsA("GuiObject"))
			local spacing = assert(Nodes.as(find(node, "Marks"), "Frame"):FindFirstChildWhichIsA("UIListLayout"))
			engine.environment.poke(mark, "AbsoluteSize", V.new(20, 20))
			engine.environment.poke(root, "AbsoluteSize", V.new(337, 44))
			expect(node.Size.X.Offset):toBe(10 * 20 + 9 * 15)
			engine.environment.poke(node, "AbsoluteSize", V.new(10 * 20 + 9 * 15, 44))
			expect(spacing.Padding.Offset):toBe(15)
			engine.environment.poke(node, "AbsoluteSize", V.new(10 * 20 + 9 * 6, 44))
			expect(spacing.Padding.Offset):toBe(6)
			stop()
		end
	)
end
