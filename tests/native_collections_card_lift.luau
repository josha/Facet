--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local cells = require("./lib/cells")

	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	it("reserves Card lift paint in list rows and at both viewport edges", {
		run = function()
			for _, direction in { "vertical", "horizontal" } do
				local engine, runtime, UI, target, _, ctx = setup {
					motionLevel = "normal",
					theme = { metrics = { motion = { materialize = { lift = 1.06 } } } },
				}
				require("../src/ui/card")(ctx, UI)
				local stop, mounted = Nodes.mount(runtime, function()
					local listSpec: FixtureCollectionProps.KeyedCollectionSpec<{ id: string }, string> = {
						from = { { id = "first" }, { id = "last" } },
						key = "id",
						mode = "all",
						direction = direction,
						itemSize = 132,
						gap = 16,
						render = function(): GuiObject
							return UI.Card { Name = "Card", title = "Upgrade" }
						end,
					}
					return UI.VirtualList(listSpec)
				end, target, "ScrollingFrame")
				local list = Nodes.as(mounted, "ScrollingFrame")
				local horizontal = direction == "horizontal"
				engine.environment.poke(
					FixtureRoblox.assertInstance(list),
					"AbsoluteWindowSize",
					engine.types.Vector2.new(if horizontal then 280 else 700, if horizontal then 700 else 280)
				)
				local items = assert(list:FindFirstChild("Items"))
				local padding = Nodes.as(assert(items:FindFirstChildWhichIsA("UIPadding")), "UIPadding")
				local crossEdge = if horizontal then padding.PaddingTop.Offset else padding.PaddingLeft.Offset
				local mainEdge = if horizontal then padding.PaddingLeft.Offset else padding.PaddingTop.Offset
				expect(crossEdge >= 700 * 0.06 / 2):toBe(true)
				expect(mainEdge >= 132 * 0.06 / 2):toBe(true)
				local extent = if horizontal then list.CanvasSize.X.Offset else list.CanvasSize.Y.Offset
				expect(extent):toBe(2 * 132 + 16 + 2 * mainEdge)
				for _, key in { "first", "last" } do
					local slot = Nodes.as(assert(items:FindFirstChild(key)), "Frame")
					local card = Nodes.as(assert(slot:FindFirstChild("Card", true)), "Frame")
					local group = Nodes.as(assert(card:FindFirstAncestor("Content")), "CanvasGroup")
					local inset = Nodes.as(assert(group:FindFirstChildWhichIsA("UIPadding")), "UIPadding")
					local surface = Nodes.as(assert(card.Parent), "Frame")
					local mainAxis = if horizontal
						then engine.types.Enum.AutomaticSize.X
						else engine.types.Enum.AutomaticSize.Y
					expect(surface.AutomaticSize):toBe(mainAxis)
					expect(group.AutomaticSize):toBe(mainAxis)
					expect(group.Position.X.Offset + inset.PaddingLeft.Offset):toBe(0)
					expect(group.Position.Y.Offset + inset.PaddingTop.Offset):toBe(0)
					expect(group.Size.X.Offset):toBe(2 * inset.PaddingLeft.Offset)
					expect(group.Size.Y.Offset):toBe(2 * inset.PaddingTop.Offset)
					expect(inset.PaddingLeft.Offset > 0):toBe(true)
					expect(inset.PaddingTop.Offset > 0):toBe(true)
					expect(if horizontal then slot.Size.X.Offset else slot.Size.Y.Offset):toBe(132)
					local restSize, restPosition = slot.Size, slot.Position
					local paintSize, paintPosition = group.Size, group.Position
					local scale = Nodes.as(assert(card:FindFirstChild("Lift")), "UIScale")
					local events = card
					for _, active in { true, false } do
						if active then
							Nodes.fire(events.MouseEnter)
						else
							Nodes.fire(events.MouseLeave)
						end
						for _ = 1, 120 do
							engine.heartbeat:Fire(1 / 60)
						end
						expect(math.abs(scale.Scale - (if active then 1.06 else 1)) < 0.001):toBe(true)
						expect(slot.Size):toBe(restSize)
						expect(slot.Position):toBe(restPosition)
						expect(group.Size):toBe(paintSize)
						expect(group.Position):toBe(paintPosition)
						expect(if horizontal then list.CanvasSize.X.Offset else list.CanvasSize.Y.Offset):toBe(extent)
					end
				end
				local endOffset = extent - 280
				list.CanvasPosition =
					engine.types.Vector2.new(if horizontal then endOffset else 0, if horizontal then 0 else endOffset)
				expect(if horizontal then list.CanvasPosition.X else list.CanvasPosition.Y):toBe(endOffset)
				list.CanvasPosition = engine.types.Vector2.zero
				expect(list.CanvasPosition):toBe(engine.types.Vector2.zero)
				stop()
				runtime:dispose()
			end
		end,
	})

	it("keeps explicit Card list clipping without reserving lift overflow", {
		run = function()
			local engine, runtime, UI, target, _, ctx = setup()
			require("../src/ui/card")(ctx, UI)
			local stop, mounted = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<number, number> = {
					from = { 1 },
					key = function(value: number): number
						return value
					end,
					mode = "all",
					itemSize = 132,
					contentOverflow = "clip",
					render = function(): GuiObject
						return UI.Card { Name = "Card", title = "Upgrade" }
					end,
				}
				return UI.VirtualList(listSpec)
			end, target, "ScrollingFrame")
			local list = Nodes.as(mounted, "ScrollingFrame")
			local card = assert(list:FindFirstChild("Card", true))
			local group = Nodes.as(assert(card:FindFirstAncestor("Content")), "CanvasGroup")
			expect(group.ClipsDescendants):toBe(true)
			expect(group:FindFirstChildWhichIsA("UIPadding")):toBe(nil)
			expect(list.CanvasSize.Y.Offset):toBe(132)
			stop()
			runtime:dispose()
		end,
	})

	it("reserves both paint edges for an unmeasured Card without changing the row estimate", {
		run = function()
			local engine, runtime, UI, target, _, ctx = setup { motionLevel = "normal" }
			require("../src/ui/card")(ctx, UI)
			local stop, mounted = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<{ id: string }, string> = {
					from = { { id = "card" } },
					key = "id",
					columns = 1,
					itemSize = 132,
					render = function(): GuiObject
						return UI.Card {
							Name = "Card",
							title = "Upgrade",
							caption = "Details",
							primaryAction = { label = "Buy", onActivate = function() end },
						}
					end,
				}
				return UI.VirtualGrid(listSpec)
			end, target, "ScrollingFrame")
			local grid = Nodes.as(mounted, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(grid),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(320, 280)
			)
			local card = Nodes.as(assert(grid:FindFirstChild("Card", true)), "Frame")
			Nodes.as(assert(card:FindFirstChild("Lift")), "UIScale").Scale = 1.04
			engine.environment.poke(
				VerifyRoblox.assertInstance(card),
				"AbsoluteSize",
				engine.types.Vector2.new(300, 520)
			)
			local group = Nodes.as(assert(card:FindFirstAncestor("Content")), "CanvasGroup")
			local padding = Nodes.as(assert(group:FindFirstChildWhichIsA("UIPadding")), "UIPadding")
			expect(padding.PaddingTop.Offset >= 20):toBe(true)
			expect(padding.PaddingBottom.Offset):toBe(padding.PaddingTop.Offset)
			expect(group.Position.Y.Offset + padding.PaddingTop.Offset):toBe(0)
			expect(group.Size.Y.Offset - padding.PaddingTop.Offset - padding.PaddingBottom.Offset):toBe(0)
			expect(group:GetAttribute("FacetCollectionRow")):toBe(true)
			local paintRoots = 0
			for _, node in group:GetDescendants() do
				if node:GetAttribute("FacetCollectionRow") then
					paintRoots += 1
				end
			end
			expect(paintRoots):toBe(0)
			expect((Nodes.as(assert(group.Parent), "Frame")).Size.Y.Offset):toBe(132)
			stop()
			runtime:dispose()
		end,
	})

	scenario("reserves the themed Card lift envelope at every grid corner and the canvas end", function()
		local engine, runtime, UI, target = setup({
			motionLevel = "normal",
			theme = { metrics = { motion = { materialize = { lift = 1.06 } } } },
		})
		local Host = require("../src").host(runtime)
		local stop, mounted = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, string> = {
				from = records(60),
				key = "id",
				columns = 4,
				itemSize = 320,
				mode = "all",
				measure = true,
				gap = 16,
				crossGap = 16,
				onActivate = function() end,
				render = function(): GuiObject
					return Host.Frame {
						Name = "Card",
						Size = engine.types.UDim2.fromScale(1, 0),
						Attributes = { FacetBody = "button" },
						Host.UIScale { Name = "Lift", Scale = 1.06 },
						Host.Frame { Name = "LayoutUnit", Size = engine.types.UDim2.fromOffset(1, 1) },
					}
				end,
			}
			return UI.VirtualGrid(listSpec)
		end, target, "ScrollingFrame")
		local grid = Nodes.as(mounted, "ScrollingFrame")
		local geometry = grid
		engine.environment.poke(
			VerifyRoblox.assertInstance(geometry),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(1242, 648)
		)
		local items = assert(grid:FindFirstChild("Items"))
		local padding = Nodes.as(assert(items:FindFirstChildWhichIsA("UIPadding")), "UIPadding")
		for _, slot in items:GetChildren() do
			local card = slot:FindFirstChild("Card", true)
			if card then
				local unit = (card:FindFirstChild("LayoutUnit"))
				engine.environment.poke(
					VerifyRoblox.assertInstance(unit),
					"AbsoluteSize",
					engine.types.Vector2.new(1.06, 1.06)
				)
				local bounds = card
				local index = assert(tonumber(slot.Name))
				local height = if index <= 4 or index >= 57 then 280.47 elseif index <= 8 then 282 * 1.06 else 280 * 1.06
				engine.environment.poke(
					VerifyRoblox.assertInstance(bounds),
					"AbsoluteSize",
					engine.types.Vector2.new(311.88, height)
				)
			end
		end
		expect(grid.CanvasSize.Y.Offset):toBe(4412 - 16 + 2 * padding.PaddingTop.Offset)
		local endOffset = grid.CanvasSize.Y.Offset - 648
		grid.CanvasPosition = engine.types.Vector2.new(0, endOffset)
		expect(grid.CanvasPosition.Y):toBe(endOffset)
		for _, index in { 1, 4, 57, 60 } do
			local slot = Nodes.as(assert(items:FindFirstChild(tostring(index))), "Frame")
			local scroll = if index > 4 then grid.CanvasSize.Y.Offset - 648 else 0
			local x = 16 + padding.PaddingLeft.Offset + slot.Position.X.Offset
			local y = 40 + padding.PaddingTop.Offset + slot.Position.Y.Offset - scroll
			local width, height = slot.Size.X.Offset, slot.Size.Y.Offset
			for _, restHeight in { height, height + (282.57 - 280.47) / 1.06 } do
				local left, top = x - width * 0.06 / 2, y - restHeight * 0.06 / 2
				expect(left >= 16):toBe(true)
				expect(top >= 40):toBe(true)
				expect(left + width * 1.06 <= 1258):toBe(true)
				expect(top + restHeight * 1.06 <= 688):toBe(true)
			end
		end
		stop()
		runtime:dispose()
	end)

	scenario("measures a slot-filling row in layout units under a scaled ancestor", function()
		local engine, runtime, UI, target = setup()
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(3),
				key = key,
				itemSize = 20,
				measure = true,
				render = function(): GuiObject
					return (Facet.host(runtime).Frame)({
						Size = engine.types.UDim2.fromScale(1, 1),
					}, "Fill")
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		engine.environment.poke(
			VerifyRoblox.assertInstance(node:FindFirstChild("LayoutUnit")),
			"AbsoluteSize",
			engine.types.Vector2.new(1.25, 1.25)
		)
		local slot = Nodes.as(node:FindFirstChild("1", true), "Frame")
		local fill = Nodes.as(slot:FindFirstChild("Fill", true), "Frame")
		local writes = 0
		local function relayout()
			writes += 1
			if writes > 40 then
				return
			end
			local size = engine.types.Vector2.new(200 * 1.25, slot.Size.Y.Offset * 1.25)
			engine.environment.poke(VerifyRoblox.assertInstance(slot), "AbsoluteSize", size)
			engine.environment.poke(VerifyRoblox.assertInstance(fill), "AbsoluteSize", size)
		end
		slot:GetPropertyChangedSignal("Size"):Connect(relayout)
		relayout()
		expect(slot.Size.Y.Offset):toBe(20)
		expect(writes):toBe(1)
		stop()
		runtime:dispose()
	end)

	scenario("follows a readable follow policy while the viewport stays at the end", function()
		local engine, runtime, UI, target = setup()
		local source, follow = Compose.cell(records(10)), Compose.cell<<"end" | "none">>("none")
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = source,
				key = key,
				itemSize = 20,
				overscan = 0,
				follow = follow,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		expect(node.CanvasPosition.Y):toBe(0)
		node.CanvasPosition = engine.types.Vector2.new(0, 100)
		source:set(records(11))
		expect(node.CanvasPosition.Y):toBe(100)
		node.CanvasPosition = engine.types.Vector2.new(0, 120)
		follow:set("end")
		expect(node.CanvasPosition.Y):toBe(120)
		source:set(records(12))
		expect(node.CanvasPosition.Y):toBe(140)
		follow:set("none")
		source:set(records(13))
		expect(node.CanvasPosition.Y):toBe(140)
		stop()
		expect(function()
			runtime.mount(function()
				local build: (FixtureCollectionProps.KeyedCollectionSpec<Record, number>, string?) -> ScrollingFrame =
					UI.VirtualList
				return Nodes.invoke(build, {
					from = source,
					key = key,
					follow = "bottom",
					render = function(current): GuiObject
						return button(UI, current)
					end,
				})
			end, target)
		end):toThrow()
		runtime:dispose()
	end)

	scenario("follows appended rows only while native viewport stays at the end", function()
		local engine, runtime, UI, target = setup()
		local source, status = Compose.cell(records(10)), cells.collectionStatus()
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = source,
				key = key,
				itemSize = 20,
				overscan = 0,
				follow = "end",
				status = status,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		expect(node.CanvasPosition.Y):toBe(100)
		source:set(records(11))
		expect(node.CanvasPosition.Y):toBe(120)
		node.CanvasPosition = engine.types.Vector2.new(0, 0)
		source:set(records(12))
		expect(node.CanvasPosition.Y):toBe(0)
		expect(status:peek().following):toBe(false)
		stop()
		runtime:dispose()
	end)
end
