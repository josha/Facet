--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = Facet.Controls

	local ComposeTypes = require("../src/vendor/compose/src/core")
	type Use = ComposeTypes.Use
	local Compose = require("./native_layout_fixtures").Compose
	local build = require("./native_layout_fixtures").build
	local child = require("./native_layout_fixtures").child
	local refusal = require("./native_layout_fixtures").refusal
	local painted = require("./native_layout_fixtures").painted

	describe("VStack and HStack", function()
		local scenario = Cases.bdd(it, "native_layout::VStack and HStack::")
		scenario("overlaps its children by a negative gap in pixels", function()
			local root, engine, stop = build(nil, function(UI)
				return UI.HStack { gap = -30, UI.Text { text = "A" }, UI.Text { text = "B" } }
			end)
			expect(Nodes.as(child(root, "UIListLayout"), "UIListLayout").Padding):toBe(engine.types.UDim.new(0, -30))
			stop()
			local column, _, stopColumn = build(nil, function(UI)
				return UI.VStack { gap = "s", UI.Text { text = "A" }, UI.Text { text = "B" } }
			end)
			expect(Nodes.as(child(column, "UIListLayout"), "UIListLayout").Padding):toBe(engine.types.UDim.new(0, 8))
			stopColumn()
		end)

		scenario("maps align and distribute to the native list alignment and flex", function()
			local align = Compose.cell<<"center" | "end" | "start" | "stretch">>("center")
			local root, engine, stop = build(nil, function(UI)
				return UI.HStack {
					align = align,
					height = 40,
					distribute = "spaceBetween",
					UI.Text { text = "A" },
				}
			end)
			local E = engine.types.Enum
			local layout = Nodes.as(child(root, "UIListLayout"), "UIListLayout")
			expect(layout.VerticalAlignment):toBe(E.VerticalAlignment.Center)
			expect(layout.ItemLineAlignment):toBe(E.ItemLineAlignment.Automatic)
			expect(layout.HorizontalFlex):toBe(E.UIFlexAlignment.SpaceBetween)
			expect(layout.HorizontalAlignment):toBe(E.HorizontalAlignment.Left)
			expect(layout.VerticalFlex):toBe(E.UIFlexAlignment.None)
			align:set("stretch")
			expect(layout.ItemLineAlignment):toBe(E.ItemLineAlignment.Stretch)
			expect(layout.VerticalFlex):toBe(E.UIFlexAlignment.Fill)
			expect(layout.HorizontalFlex):toBe(E.UIFlexAlignment.SpaceBetween)
			expect(layout.VerticalAlignment):toBe(E.VerticalAlignment.Top)
			align:set("end")
			expect(layout.VerticalAlignment):toBe(E.VerticalAlignment.Bottom)
			expect(layout.VerticalFlex):toBe(E.UIFlexAlignment.None)
			stop()
			local column = build(nil, function(UI)
				return UI.VStack { align = "end", distribute = "center" }
			end)
			local list = Nodes.as(child(column, "UIListLayout"), "UIListLayout")
			expect(list.HorizontalAlignment):toBe(E.HorizontalAlignment.Right)
			expect(list.VerticalAlignment):toBe(E.VerticalAlignment.Center)
			expect(list.VerticalFlex):toBe(E.UIFlexAlignment.None)
		end)

		scenario("turns off auto localization only for text the author binds", function()
			local words = Compose.cell("Coins 10")
			local root, _engine, stop = build(nil, function(UI)
				return UI.VStack {
					UI.Text "Static" { text = "Play" },
					UI.Text "Bound" { text = words },
					UI.Text "Chosen" { text = words, AutoLocalize = true },
					UI.Picker "Language" {
						label = "Word language",
						options = { { value = "en", label = "English" } },
						selected = Compose.cell("en"),
						style = "cards",
					},
				}
			end)
			expect((Nodes.as(root:FindFirstChild("Static", true), "TextLabel")).AutoLocalize):toBe(true)
			expect((Nodes.as(root:FindFirstChild("Bound", true), "TextLabel")).AutoLocalize):toBe(false)
			expect((Nodes.as(root:FindFirstChild("Chosen", true), "TextLabel")).AutoLocalize):toBe(true)
			local found = {}
			for _, node in root:GetDescendants() do
				if
					(node:IsA("TextLabel") or node:IsA("TextButton"))
					and (node.Text == "Word language" or node.Text == "English")
				then
					table.insert(found, `{node.Text}={node.AutoLocalize}`)
				end
			end
			local joined = table.concat(found, ",")
			expect(string.find(joined, "Word language=true", 1, true) ~= nil):toBe(true)
			expect((string.find(joined, "=false", 1, true))):toBeNil()
			stop()
		end)

		scenario("treats a transiently negative computed extent as zero pixels", function()
			local viewport = Compose.cell(0)
			local root, _engine, stop = build(nil, function(UI)
				return UI.VStack {
					width = function(use: Use): number
						return use(viewport) - 80
					end,
					height = 40,
				}
			end)
			expect(root.Size.X.Offset):toBe(0)
			viewport:set(400)
			expect(root.Size.X.Offset):toBe(320)
			stop()
		end)

		it("reserves wrapped row height in a hugging parent and releases it after reflow", function(_own, t)
			local root, engine, stop = build(nil, function(UI)
				local filter: Facet.TextInputCellProps = { placeholder = "Filter files", value = Compose.cell("") }
				return UI.VStack "FilterArea" {
					width = "fill",
					UI.HStack "Filters" {
						width = "fill",
						wrap = true,
						UI.TextInput(filter),
						UI.Button { label = "Clear filter" },
					},
					UI.Text { text = "18 of 27 items" },
				}
			end)
			t:defer(stop)
			local filters = assert(root:FindFirstChild("Filters"))
			local list = assert(filters:FindFirstChildWhichIsA("UIListLayout"))
			for _, height in { 44, 96, 44 } do
				engine.environment.poke(
					VerifyRoblox.assertInstance(list),
					"AbsoluteContentSize",
					engine.types.Vector2.new(320, height)
				)
				t:expect(Nodes.as(filters:FindFirstChild("Lift"), "UISizeConstraint").MinSize.Y):toBe(height)
			end
		end)

		scenario("lets a hugging fill stack take its size along a bounded parent row from the flex", function()
			local types = require("./lib/native_engine").types
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.VStack {
					UI.HStack {
						Name = "Row",
						width = "fill",
						Host.Frame { Name = "List", Size = types.UDim2.fromOffset(380, 100) },
						UI.VStack { Name = "Detail", UI.fill() },
						UI.VStack {
							Name = "Authored",
							AutomaticSize = types.Enum.AutomaticSize.XY,
							UI.fill(),
						},
					},
					UI.HStack {
						Name = "Hug",
						UI.VStack { Name = "Grown", UI.fill() },
					},
				}
			end)
			local AutomaticSize = engine.types.Enum.AutomaticSize
			local row = Nodes.as(root:FindFirstChild("Row"), "Frame")
			local detail = Nodes.as(row:FindFirstChild("Detail"), "Frame")
			expect(detail.AutomaticSize):toBe(AutomaticSize.Y)
			expect(Nodes.as(row:FindFirstChild("Authored"), "Frame").AutomaticSize):toBe(AutomaticSize.XY)
			expect(
				Nodes.as(Nodes.as(root:FindFirstChild("Hug"), "Frame"):FindFirstChild("Grown"), "Frame").AutomaticSize
			):toBe(AutomaticSize.XY)
			assert(row:FindFirstChildWhichIsA("UIListLayout")).FillDirection = engine.types.Enum.FillDirection.Vertical
			expect(detail.AutomaticSize):toBe(AutomaticSize.XY)
			stop()
		end)

		scenario(
			"keeps a keyed child's rows in keyed order between their siblings, and a row's own LayoutOrder wins",
			function()
				local items = Compose.cell({ "A", "B", "C" })
				local root, _, stop = build(nil, function(UI)
					return UI.VStack {
						UI.Text { text = "Top" },
						Compose.keyed({
							from = items,
							render = function(
								value: ComposeTypes.ReadOnlyValue<string>,
								index: ComposeTypes.ReadOnlyValue<number>
							): GuiObject
								return UI.Text {
									text = value,
									LayoutOrder = index,
								}
							end,
						}),
						Compose.keyed({
							from = items,
							render = function(value: ComposeTypes.ReadOnlyValue<string>): GuiObject
								return UI.Text {
									text = function(use: Use)
										return string.lower(use(value))
									end,
								}
							end,
						}),
						UI.Text { text = "End" },
					}
				end)
				expect((painted(Nodes.as(root, "Frame")))):toBe("Top A B C a b c End")
				items:set({ "B", "C", "A" })
				expect((painted(Nodes.as(root, "Frame")))):toBe("Top B C A b c a End")
				items:set({ "C", "D", "B" })
				expect((painted(Nodes.as(root, "Frame")))):toBe("Top C D B c d b End")
				stop()
			end
		)
		scenario("grows a padded stack's padding to hold its children's shadows", function()
			local root, engine, stop = build(nil, function(UI: FacetControls, C)
				return UI.HStack {
					padding = { top = 3, bottom = 3, left = 8, right = 8 },
					(C.Frame) { Name = "Plated" },
				}
			end)
			local T = engine.types
			local padding = Nodes.as(child(root, "UIPadding"), "UIPadding")
			expect(padding.PaddingBottom):toBe(T.UDim.new(0, 3))
			local plated = Nodes.as(root:FindFirstChild("Plated"), "Frame")
			local plate = engine.new("UIShadow")
			plate.Offset = T.UDim2.new(0, 0, 0, 5)
			plate.Parent = plated
			expect(padding.PaddingBottom):toBe(T.UDim.new(0, 8))
			expect(padding.PaddingTop):toBe(T.UDim.new(0, 3))
			expect(padding.PaddingLeft):toBe(T.UDim.new(0, 8))
			plate.Spread = T.UDim2.new(0, 1, 0, 1)
			plate.BlurRadius = T.UDim.new(0, 2)
			expect(padding.PaddingBottom):toBe(T.UDim.new(0, 11))
			expect(padding.PaddingTop):toBe(T.UDim.new(0, 3))
			expect(padding.PaddingRight):toBe(T.UDim.new(0, 11))
			plated.Visible = false
			expect(padding.PaddingBottom):toBe(T.UDim.new(0, 3))
			plated.Visible = true
			plate.Enabled = false
			expect(padding.PaddingBottom):toBe(T.UDim.new(0, 3))
			plate.Enabled = true
			expect(padding.PaddingBottom):toBe(T.UDim.new(0, 11))
			plate.Parent = nil
			expect(padding.PaddingBottom):toBe(T.UDim.new(0, 3))
			expect(padding.PaddingRight):toBe(T.UDim.new(0, 8))
			stop()
		end)
		scenario("grows a padded AdaptiveStack's padding to hold its children's shadows", function()
			local root, engine, stop = build(nil, function(UI: FacetControls, C)
				return UI.AdaptiveStack {
					padding = 4,
					(C.Frame) { Name = "Plated" },
				}
			end)
			local padding = Nodes.as(child(root, "UIPadding"), "UIPadding")
			local plate = engine.new("UIShadow")
			plate.Offset = engine.types.UDim2.new(0, 0, 0, 5)
			plate.Parent = root:FindFirstChild("Plated")
			expect(padding.PaddingBottom):toBe(engine.types.UDim.new(0, 9))
			expect(padding.PaddingTop):toBe(engine.types.UDim.new(0, 4))
			stop()
		end)
		scenario("leaves a stack without padding unpadded under shadowed children", function()
			local root, engine, stop = build(nil, function(UI: FacetControls, C)
				return UI.VStack { (C.Frame) { Name = "Plated" } }
			end)
			local plate = engine.new("UIShadow")
			plate.Offset = engine.types.UDim2.new(0, 0, 0, 5)
			plate.Parent = root:FindFirstChild("Plated")
			expect((child(root, "UIPadding"))):toBe(nil)
			stop()
		end)
	end)

	describe("Screen", function()
		require("./native_layout_overscan")(verifyHarness)
	end)

	describe("stack tail", function()
		local scenario = Cases.bdd(it, "native_layout::stack tail::")
		scenario("draws a tail on a panel stack and one outline around the plate and the tail", function()
			local where = Compose.cell<<Facet.StackTail>>("bottom")
			local root, engine, stop = build(nil, function(UI)
				return UI.VStack "Bubble" { surface = "panel", width = 200, height = 200, tail = where }
			end)
			local V2 = engine.types.Vector2
			engine.environment.poke(root, "AbsoluteSize", V2.new(200, 200))
			local tail = Nodes.as(root:FindFirstChild("Tail", true), "Frame")
			expect(root:HasTag("facet-outlined")):toBe(true)
			expect(tail:HasTag("facet-tail")):toBe(true)
			expect(tail:HasTag("facet-tail-edge-top")):toBe(true)
			expect(tail.Position.X.Offset):toBe(100)
			expect(tail.Position.Y.Offset):toBe(200)
			expect(root:FindFirstChild("Outline", true) ~= nil):toBe(true)
			expect(root:FindFirstChildWhichIsA("Folder") ~= nil):toBe(true)
			where:set({ side = "left", at = 0.75 })
			expect(tail:HasTag("facet-tail-edge-right")):toBe(true)
			expect(tail.Position.X.Offset):toBe(0)
			expect(tail.Position.Y.Offset):toBe(150)
			stop()
		end)
		scenario("keeps the tail art of a theme out of the list of the stack", function()
			local ornate = assert((require("../examples/themes/fantasy_ornate").build(Facet.themes)))
			local root, _, stop = build({ theme = ornate }, function(UI)
				return UI.VStack "Bubble" {
					surface = "panel",
					gap = 8,
					tail = "bottom",
					UI.Text "Say" { text = "Hello" },
				}
			end)
			local listed = {}
			for _, item in root:GetChildren() do
				if item:IsA("GuiObject") and item.Visible and item.Name ~= "Say" then
					table.insert(listed, item.Name)
				end
			end
			expect(table.concat(listed, ",")):toBe("")
			stop()
		end)
		scenario("draws no tail and keeps running when a bound tail becomes invalid", function()
			local where = Compose.cell<<Facet.StackTail>>("bottom")
			local root, engine, stop = build(nil, function(UI)
				return UI.VStack { surface = "panel", width = 200, height = 200, tail = where }
			end)
			engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(200, 200))
			local tail = Nodes.as(root:FindFirstChild("Tail", true), "Frame")
			expect(tail.Size.X.Offset > 0):toBe(true)
			local unknown: unknown = "under"
			local ok = pcall(function()
				Nodes.invoke(where.set, where, unknown)
			end)
			expect(ok):toBe(true)
			expect(tail.Size.X.Offset):toBe(0)
			where:set("top")
			expect(tail.Size.X.Offset > 0):toBe(true)
			stop()
		end)
		scenario("refuses a tail without a panel surface and an unknown side", function()
			expect(refusal(function(UI)
				return UI.VStack { tail = "bottom" }
			end) ~= nil):toBe(true)
			expect(refusal(function(UI)
				local unknown: unknown = "under"
				return Nodes.invoke(UI.VStack, { surface = "panel", tail = unknown })
			end) ~= nil):toBe(true)
			expect(refusal(function(UI)
				return UI.VStack { surface = "panel", tail = { side = "top", at = 2 } }
			end) ~= nil):toBe(true)
		end)
	end)

	describe("stack gaps", function()
		it("widens the gap by the hard shadows of the children in a theme that draws them", {
			id = "native_layout::stack gaps::widens the gap by the hard shadows of the children in a theme that draws them",
			run = function()
				local definition: Facet.ThemeDefinition = {
					identity = { id = "lifted" },
					finish = {
						edge = { width = 0 },
						depth = { lift = 6, side = 4, glow = 0, sheen = 0, controls = true },
					},
				}
				local lifted = assert((Nodes.invoke(Facet.themes.define, definition)))
				local root, engine, stop = build({ theme = lifted }, function(UI)
					return UI.VStack { gap = 4, UI.Button "A" { label = "Buy" }, UI.Button "B" { label = "Sell" } }
				end)
				local T = engine.types
				local list = Nodes.as(child(root, "UIListLayout"), "UIListLayout")
				expect(list.Padding):toBe(T.UDim.new(0, 10))
				stop()
				root, engine, stop = build(nil, function(UI)
					return UI.VStack { gap = 4, UI.Button "A" { label = "Buy" }, UI.Button "B" { label = "Sell" } }
				end)
				T = engine.types
				expect(Nodes.as(child(root, "UIListLayout"), "UIListLayout").Padding):toBe(T.UDim.new(0, 4))
				stop()
				root, engine, stop = build({ theme = lifted }, function(UI)
					return UI.HStack { gap = -6, UI.Button "A" { label = "Buy" }, UI.Button "B" { label = "Sell" } }
				end)
				T = engine.types
				expect(Nodes.as(child(root, "UIListLayout"), "UIListLayout").Padding):toBe(T.UDim.new(0, -6))
				stop()
			end,
		})
	end)

	describe("Stepper", function()
		it("keeps the shadows of its keys inside its own box", {
			id = "native_layout::Stepper::keeps the shadows of its keys inside its own box",
			run = function()
				local definition: Facet.ThemeDefinition = {
					identity = { id = "lifted" },
					finish = {
						edge = { width = 0 },
						depth = { lift = 6, side = 4, blur = 0, glow = 0, sheen = 0, controls = true },
					},
				}
				local lifted = assert((Facet.themes.define(definition)))
				local root, engine, stop = build({ theme = lifted }, function(UI)
					return UI.Stepper "Quantity" { value = Compose.cell(1), max = 9 }
				end)
				local T = engine.types
				local content = Nodes.as(root:FindFirstChild("Content"), "Frame")
				local padding = Nodes.as(child(content, "UIPadding"), "UIPadding")
				expect(content.Size):toBe(T.UDim2.fromOffset(0, 50))
				expect(padding.PaddingBottom):toBe(T.UDim.new(0, 6))
				expect(padding.PaddingRight):toBe(T.UDim.new(0, 4))
				expect(padding.PaddingTop):toBe(T.UDim.new(0, 0))
				stop()
				local soft: Facet.ThemeDefinition = {
					identity = { id = "soft" },
					finish = { edge = { width = 0 }, depth = { lift = 6, glow = 0, sheen = 0, controls = true } },
				}
				local blurred = assert((Facet.themes.define(soft)))
				root, engine, stop = build({ theme = blurred }, function(UI)
					return UI.Stepper "Quantity" { value = Compose.cell(1), max = 9, label = "Jars" }
				end)
				T = engine.types
				content = Nodes.as(root:FindFirstChild("Content"), "Frame")
				padding = Nodes.as(child(content, "UIPadding"), "UIPadding")
				expect(content.Size):toBe(T.UDim2.new(1, 0, 0, 50))
				expect(padding.PaddingBottom):toBe(T.UDim.new(0, 6))
				expect(padding.PaddingLeft):toBe(T.UDim.new(0, 0))
				expect(padding.PaddingTop):toBe(T.UDim.new(0, 0))
				stop()
				root, engine, stop = build(nil, function(UI)
					return UI.Stepper "Quantity" { value = Compose.cell(1), max = 9, label = "Jars" }
				end)
				T = engine.types
				content = Nodes.as(root:FindFirstChild("Content"), "Frame")
				expect(content.Size):toBe(T.UDim2.new(1, 0, 0, 44))
				expect(Nodes.as(child(content, "UIPadding"), "UIPadding").PaddingBottom):toBe(T.UDim.new(0, 0))
				stop()
			end,
		})
	end)
end
