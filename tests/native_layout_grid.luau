--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = Facet.Controls
	local build = require("./native_layout_fixtures").build
	local child = require("./native_layout_fixtures").child
	local refusal = require("./native_layout_fixtures").refusal
	local mentions = require("./native_layout_fixtures").mentions

	describe("Grid", function()
		local scenario = Cases.bdd(it, "native_layout::Grid::")
		scenario(
			"sets the cell height from the measured cell width so aspect cells cannot collapse a hugging grid",
			function()
				local root, engine, stop = build(nil, function(UI, Host)
					return UI.Grid "Board" { columns = 4, aspectRatio = 1.5, Host.Frame { Name = "A" } }
				end)
				local grid = Nodes.as(child(root, "UIGridLayout"), "UIGridLayout")
				expect(grid:FindFirstChildWhichIsA("UIAspectRatioConstraint")):toBe(nil)
				engine.environment.poke(grid, "AbsoluteCellSize", engine.types.Vector2.new(90, grid.CellSize.Y.Offset))
				expect(grid.CellSize.X.Scale):toBe(0.25)
				expect(grid.CellSize.Y.Scale):toBe(0)
				expect(grid.CellSize.Y.Offset):toBe(60)
				stop()
			end
		)
		scenario("sizes its cells to the tallest Card and follows the cards", function()
			local root, engine, stop = build(nil, function(UI)
				return UI.Grid "Bag" {
					columns = 2,
					UI.Card "Tall" { title = "Wand", caption = "A long caption" },
					UI.Card "Short" { title = "Seed" },
				}
			end)
			local V2 = engine.types.Vector2
			local grid = Nodes.as(child(root, "UIGridLayout"), "UIGridLayout")
			local tall = Nodes.as(root:FindFirstChild("Tall"), "Frame")
			local short = Nodes.as(root:FindFirstChild("Short"), "Frame")
			local function settle()
				engine.environment.poke(grid, "AbsoluteCellSize", V2.new(100, grid.CellSize.Y.Offset))
			end
			settle()
			engine.environment.poke(assert(tall:FindFirstChild("Body")), "AbsoluteSize", V2.new(120, 80))
			settle()
			engine.environment.poke(assert(short:FindFirstChild("Body")), "AbsoluteSize", V2.new(120, 50))
			expect(grid.CellSize.Y.Offset):toBe(80)
			engine.environment.poke(assert(tall:FindFirstChild("Body")), "AbsoluteSize", V2.new(120, 66))
			settle()
			expect(grid.CellSize.Y.Offset):toBe(66)
			local row = engine.new("Frame")
			row.Name = "Reveal"
			row.Parent = short
			engine.environment.poke(row, "AbsolutePosition", V2.new(0, 58))
			engine.environment.poke(row, "AbsoluteSize", V2.new(120, 44))
			settle()
			expect(grid.CellSize.Y.Offset):toBe(102)
			row.Parent = nil
			tall.Parent = nil
			settle()
			engine.environment.poke(assert(short:FindFirstChild("Body")), "AbsoluteSize", V2.new(120, 50))
			expect(grid.CellSize.Y.Offset):toBe(50)
			engine.environment.poke(assert(short:FindFirstChild("Body")), "AbsoluteSize", V2.new(120, 70))
			engine.environment.poke(assert(short:FindFirstChild("Body")), "AbsoluteSize", V2.new(120, 60))
			expect(grid.CellSize.Y.Offset):toBe(60)
			short.Visible = false
			expect(grid.CellSize.Y.Offset < 60):toBe(true)
			stop()
		end)
		scenario(
			"sizes its cells to a hugging child that wraps a Card, and leaves a grid of Buttons at the control height",
			function()
				local root, engine, stop = build(nil, function(UI)
					return UI.Grid "Shop" { columns = 2 }
				end)
				local V2 = engine.types.Vector2
				local grid = Nodes.as(child(root, "UIGridLayout"), "UIGridLayout")
				local rest = grid.CellSize.Y.Offset
				engine.environment.poke(grid, "AbsoluteCellSize", V2.new(100, rest))
				local slot = engine.new("Frame")
				slot.Name = "Slot"
				slot.AutomaticSize = engine.types.Enum.AutomaticSize.Y
				slot.Size = engine.types.UDim2.fromScale(1, 0)
				local inner = engine.new("Frame")
				inner.Name = "Inner"
				inner.Size = engine.types.UDim2.fromScale(1, 0)
				inner.Parent = slot
				slot.Parent = root
				local wide = engine.new("Frame")
				wide.AutomaticSize = engine.types.Enum.AutomaticSize.XY
				wide.Parent = root
				expect(wide.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
				wide.Parent = nil
				engine.environment.poke(assert(slot:FindFirstChild("Inner")), "AbsoluteSize", V2.new(100, 104))
				expect(grid.CellSize.Y.Offset):toBe(104)
				engine.environment.poke(grid, "AbsoluteCellSize", V2.new(100, 104))
				local padding = engine.new("UIPadding")
				padding.PaddingBottom = engine.types.UDim.new(0, 8)
				padding.Parent = slot
				engine.environment.poke(assert(slot:FindFirstChild("Inner")), "AbsoluteSize", V2.new(100, 100))
				for _ = 1, 4 do
					engine.environment.poke(grid, "AbsoluteCellSize", V2.new(100, grid.CellSize.Y.Offset))
				end
				expect(grid.CellSize.Y.Offset):toBe(108)
				padding.Parent = nil
				engine.environment.poke(assert(slot:FindFirstChild("Inner")), "AbsoluteSize", V2.new(100, 10))
				expect(grid.CellSize.Y.Offset):toBe(rest)
				stop()
				local buttons, engine2, stop2 = build(nil, function(UI)
					return UI.Grid "Keys" { columns = 2, UI.Button { label = "A" }, UI.Button { label = "B" } }
				end)
				local keys = Nodes.as(child(buttons, "UIGridLayout"), "UIGridLayout")
				local before = keys.CellSize.Y.Offset
				for _, button in buttons:GetChildren() do
					if button:IsA("GuiButton") then
						for _, part in button:GetChildren() do
							if part:IsA("GuiObject") then
								engine2.environment.poke(part, "AbsoluteSize", engine2.types.Vector2.new(100, 300))
							end
						end
					end
				end
				expect(keys.CellSize.Y.Offset):toBe(before)
				stop2()
			end
		)
		scenario("fits as many columns as minCellWidth allows, with columns as the most", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.Grid "Tiles" {
					minCellWidth = 100,
					gap = 0,
					cellHeight = 40,
					Host.Frame { Name = "A" },
					Host.Frame { Name = "B" },
				}
			end)
			local V2 = engine.types.Vector2
			local grid = Nodes.as(child(root, "UIGridLayout"), "UIGridLayout")
			engine.environment.poke(grid, "AbsoluteCellSize", V2.new(100, 40))
			engine.environment.poke(root, "AbsoluteSize", V2.new(430, 40))
			expect(grid.FillDirectionMaxCells):toBe(4)
			expect(grid.CellSize.X.Scale):toBeCloseTo(1 / 4, 1e-4)
			engine.environment.poke(root, "AbsoluteSize", V2.new(90, 40))
			expect(grid.FillDirectionMaxCells):toBe(1)
			stop()
			local capped, engine2, stop2 = build(nil, function(UI, Host)
				return UI.Grid "Tiles" {
					minCellWidth = 100,
					columns = 3,
					gap = 0,
					cellHeight = 40,
					Host.Frame { Name = "A" },
				}
			end)
			local layout = Nodes.as(child(capped, "UIGridLayout"), "UIGridLayout")
			engine2.environment.poke(layout, "AbsoluteCellSize", engine2.types.Vector2.new(100, 40))
			engine2.environment.poke(capped, "AbsoluteSize", engine2.types.Vector2.new(900, 40))
			expect(layout.FillDirectionMaxCells):toBe(3)
			stop2()
			expect((mentions(
				refusal(function(UI: FacetControls)
					return UI.Grid { UI.Text { text = "A" } }
				end),
				"without it, set minCellWidth"
			))):toBe(true)
		end)
		scenario("fills columns first with flow column and follows the child count", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.Grid "Board" {
					columns = 2,
					flow = "column",
					Host.Frame { Name = "A" },
					Host.Frame { Name = "B" },
					Host.Frame { Name = "C" },
					Host.Frame { Name = "D" },
					Host.Frame { Name = "E" },
				}
			end)
			local E = engine.types.Enum
			local grid = Nodes.as(child(root, "UIGridLayout"), "UIGridLayout")
			expect(grid.FillDirection):toBe(E.FillDirection.Vertical)
			expect(grid.FillDirectionMaxCells):toBe(3)
			expect(grid.CellSize.X.Scale):toBeCloseTo(1 / 2, 1e-4)
			local extra = engine.new("Frame")
			extra.Parent = root
			local more = engine.new("Frame")
			more.Parent = root
			expect(grid.FillDirectionMaxCells):toBe(4)
			more.Parent = nil
			extra.Parent = nil
			expect(grid.FillDirectionMaxCells):toBe(3)
			stop()
			expect((mentions(
				refusal(function(UI: FacetControls)
					local grid: Facet.GridProps = { columns = 2 }
					Nodes.merge(grid, { flow = "diagonal" })
					return UI.Grid(grid)
				end),
				"flow must be row or column"
			))):toBe(true)
		end)
	end)
end
