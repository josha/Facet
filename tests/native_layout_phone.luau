--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local EnvironmentTypes = require("../src/ui/environment_types")
local SharedTypes = require("../src/ui/types")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Compose = require("./native_layout_fixtures").Compose
	local build = require("./native_layout_fixtures").build

	describe("phone layout policy", function()
		local scenario = Cases.bdd(it, "native_layout::phone layout policy::")
		scenario("reserves a visible horizontal scroll hint below overflowing genre chips", function()
			for _, width in { 320, 360, 375, 389, 430 } do
				local root, engine, stop = build(nil, function(UI)
					local chip: Facet.ChipCellProps = { label = "Adventure", selected = Compose.cell(false) }
					return UI.ScrollView {
						axis = "x",
						ScrollBarThickness = 2,
						UI.Chip(chip),
					}
				end)
				engine.environment.poke(root, "AbsoluteWindowSize", engine.types.Vector2.new(width, 36))
				engine.environment.poke(
					assert(root:FindFirstChildWhichIsA("UIListLayout")),
					"AbsoluteContentSize",
					engine.types.Vector2.new(750, 36)
				)
				local hint = Nodes.as(root:FindFirstChild("ScrollBarRoom"), "UISizeConstraint")
				expect(hint ~= nil):toBe(true)
				expect(hint.MinSize.Y):toBe(38)
				expect(Nodes.as(root, "ScrollingFrame").HorizontalScrollBarInset):toBe(
					engine.types.Enum.ScrollBarInset.ScrollBar
				)
				expect(Nodes.as(root, "ScrollingFrame").CanvasSize.X.Offset):toBe(750)
				expect(Nodes.as(root, "ScrollingFrame").ScrollBarThickness):toBe(2)
				stop()
			end
		end)

		scenario("a scroll view that holds a control is not itself a gamepad stop", function()
			local shown = Compose.cell(true)
			local root, engine, stop = build(nil, function(UI)
				return UI.ScrollView {
					UI.Text { text = "Rules" },
					Compose.show(shown, function()
						return UI.Button { label = "Retry" }
					end),
				}
			end)
			expect(root.Selectable):toBe(false)
			shown:set(false)
			for _ = 1, 3 do
				engine.heartbeat:Fire(1 / 60)
			end
			expect(root.Selectable):toBe(true)
			shown:set(true)
			for _ = 1, 3 do
				engine.heartbeat:Fire(1 / 60)
			end
			expect(root.Selectable):toBe(false)
			stop()
		end)

		scenario("a scroll view rechecks its gamepad stop when hidden content appears", function()
			local visible = Compose.cell(false)
			local root, engine, stop = build(nil, function(UI)
				return UI.ScrollView {
					UI.Button "Retry" { label = "Retry", Visible = visible },
				}
			end)
			expect(root.Selectable):toBe(true)
			visible:set(true)
			engine.environment.poke(root, "AbsoluteCanvasSize", engine.types.Vector2.new(200, 44))
			for _ = 1, 3 do
				engine.heartbeat:Fire(1 / 60)
			end
			expect(root.Selectable):toBe(false)
			stop()
		end)

		scenario("a single fitting candidate keeps its authored visibility on phone widths", function()
			local outcomes: { string } = {}
			for _, width in { 320, 360, 375, 389, 430 } do
				local visible = Compose.cell(false)
				local root, engine, stop = build(nil, function(UI)
					return UI.ViewThatFits {
						width = "hug",
						UI.HStack { Visible = visible, UI.Button { label = "Spatial mode" } },
					}
				end)
				engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(width, 44))
				local candidate = assert(root:FindFirstChildWhichIsA("Frame"))
				local initiallyHidden = candidate.Visible == false
				visible:set(true)
				expect(candidate.Visible):toBe(true)
				visible:set(false)
				engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(width - 1, 44))
				table.insert(outcomes, `{width}:{initiallyHidden and candidate.Visible == false}`)
				stop()
			end
			expect(table.concat(outcomes, ",")):toBe("320:true,360:true,375:true,389:true,430:true")
		end)
	end)

	describe("world marker", function()
		it("follows its anchor on screen and clamps to the edge with an arrow off screen", {
			id = "native_layout::world marker::follows its anchor on screen and clamps to the edge with an arrow off screen",
			run = function()
				local point = Compose.cell<<EnvironmentTypes.WorldAnchorPoint>>({
					visible = true,
					x = 400,
					y = 300,
					onscreen = true,
				})
				local edge = Compose.cell<<"clamp" | "hide">>("clamp")
				local margin = Compose.cell<<SharedTypes.Padding>>(10)
				local holder, engine, stop = build(nil, function(UI, Host)
					return Host.Frame {
						Name = "Holder",
						UI.WorldMarker "Marker" {
							anchor = point,
							edge = edge,
							margin = margin,
							Host.Frame { Name = "Pin" },
						},
					}
				end)
				local V = engine.types.Vector2
				engine.environment.poke(holder, "AbsoluteSize", V.new(800, 600))
				local marker = Nodes.as(holder:FindFirstChild("Marker"), "Frame")
				local arrow = Nodes.as(marker:FindFirstChild("Arrow", true), "Frame")
				engine.environment.poke(marker, "AbsoluteSize", V.new(40, 20))
				local function at(): (number, number)
					return marker.Position.X.Offset, marker.Position.Y.Offset
				end
				local x, y = at()
				expect(marker.Visible):toBe(true)
				expect(x):toBe(400)
				expect(y):toBe(300)
				expect(marker:GetAttribute("Clamped")):toBe(false)
				expect(arrow.Visible):toBe(false)
				point:set({ visible = true, x = 400.4, y = 300.3, onscreen = true })
				x, y = at()
				expect(x):toBe(400)
				expect(y):toBe(300)
				point:set({ visible = true, x = 1600, y = 300, onscreen = false })
				x, y = at()
				expect(x):toBe(770)
				expect(y):toBe(300)
				expect(marker:GetAttribute("Clamped")):toBe(true)
				expect(arrow.Visible):toBe(true)
				expect(arrow.Rotation):toBe(0)
				point:set({ visible = true, x = 1600, y = 310, onscreen = false })
				expect(arrow.Rotation):toBe(0)
				point:set({ visible = true, x = 400, y = -900, onscreen = false })
				x, y = at()
				expect(x):toBe(400)
				expect(y):toBe(20)
				expect(arrow.Rotation):toBe(-90)
				point:set({ visible = true, x = 795, y = 300, onscreen = true })
				x = at()
				expect(x):toBe(770)
				expect(marker:GetAttribute("Clamped")):toBe(true)
				margin:set({ top = 60 })
				point:set({ visible = true, x = 400, y = -900, onscreen = false })
				x, y = at()
				expect(y):toBe(70)
				edge:set("hide")
				expect(marker.Visible):toBe(false)
				point:set({ visible = true, x = 300, y = 200, onscreen = true })
				expect(marker.Visible):toBe(true)
				point:set({ visible = false })
				expect(marker.Visible):toBe(false)
				stop()
			end,
		})
	end)

	describe("native text layout", function()
		require("./native_layout_glyphs")(verifyHarness)
	end)

	describe("native layout primitives", function()
		require("./native_layout_stacks")(verifyHarness)
		require("./native_layout_zstack")(verifyHarness)
		require("./native_layout_grid")(verifyHarness)
	end)
end
