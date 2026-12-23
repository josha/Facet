--!strict
local Nodes = require("./lib/nodes")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
	type Use = <T>(ReadOnlyValue<T>) -> T

	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local overlay = require("./lib/overlay_world")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local Compose: ComposeModule = Facet.Compose

	local PREVIEW = 0.62

	local function checkWrappingRow(test: Verify.Context, secondVisible: boolean)
		local roots: { VerifyRoblox.Instance } = {}
		local world = assert(worlds.new(
			function(UI, Host, engine)
				local size = engine.types.UDim2.fromOffset(80, 48)
				return Host.Frame "Container" {
					Size = engine.types.UDim2.fromOffset(320, 160),
					Host.UIScale "Zoom" { Scale = 1.25 },
					UI.HStack "Row" {
						width = "fill",
						wrap = true,
						Host.Frame "First" { AutomaticSize = engine.types.Enum.AutomaticSize.Y, Size = size },
						Host.Frame "Second" { Visible = secondVisible, Size = size },
					},
				}
			end,
			nil,
			{
				layout = {
					roots = function()
						return roots
					end,
					viewport = function()
						return { X = 800, Y = 600 }
					end,
				},
			}
		))
		test:defer(world.stop)
		local row, first = world.get("Row", "Frame"), world.get("First", "Frame")
		local container = world.get("Container", "Frame")
		local offset = world.engine.types.UDim2.fromOffset
		local excluded = Nodes.maybe(row:FindFirstChild("WrapUnit"), "GuiObject")
		if excluded and not excluded.Visible then
			excluded.Size = offset(0, 0)
		end
		local peak = 0
		local writes = world.engine.onWrite(function(node, property, value)
			if property == "MinSize" and node:IsA("UISizeConstraint") then
				assert(typeof(value) == "Vector2")
				peak = math.max(peak, value.Y)
			end
		end)
		test:defer(function()
			writes:Disconnect()
		end)
		table.insert(roots, VerifyRoblox.assertInstance(world.screen))
		local layout = assert(world.layout)
		for pass = 1, 12 do
			container.Size = offset(320 + pass, 160)
			layout.step()
			test:expect(row.AbsoluteSize.Y):toBe(60)
			test:expect(first.AbsoluteSize.Y):toBe(60)
			test:expect(first:FindFirstChild("Lift")):toBeNil()
			test:expect(Nodes.as(row:FindFirstChild("Lift"), "UISizeConstraint").MinSize.Y):toBe(48)
		end
		test:expect(peak):toBe(48)
		if secondVisible then
			container.Size = offset(120, 160)
			layout.step()
			test:expect(row.AbsoluteSize.Y):toBe(120)
			test:expect(Nodes.as(row:FindFirstChild("Lift"), "UISizeConstraint").MinSize.Y):toBe(96)
			Nodes.as(world.find("Second"), "Frame").Visible = false
			layout.step()
			test:expect(row.AbsoluteSize.Y):toBe(60)
			test:expect(Nodes.as(row:FindFirstChild("Lift"), "UISizeConstraint").MinSize.Y):toBe(48)
		end
		Nodes.as(world.find("Zoom"), "UIScale").Scale = 0.75
		layout.step()
		test:expect(row.AbsoluteSize.Y):toBe(36)
		test:expect(Nodes.as(row:FindFirstChild("Lift"), "UISizeConstraint").MinSize.Y):toBe(48)
		test:expect(first:FindFirstChild("Lift")):toBeNil()
	end

	verifyHarness:case("one visible child stays stable under UIScale", {
		id = "native_layout_unit::one visible child stays stable under UIScale",
		run = function(test)
			checkWrappingRow(test, false)
		end,
	})

	verifyHarness:case("two visible children keep the unscaled wrap floor", {
		id = "native_layout_unit::two visible children keep the unscaled wrap floor",
		run = function(test)
			checkWrappingRow(test, true)
		end,
	})

	verifyHarness:case(
		"segmented picker measurements survive initially unmeasured hidden layout children",
		function(check)
			for _, factor in { 1, 1.25 } do
				local measured: Facet.ReadOnlyValue<Vector2>? = nil
				local world = worlds.new(function(UI, _Host)
					local picker = UI.Picker "ScaledChoices" {
						style = "segmented",
						selected = Compose.cell("first"),
						options = {
							{ value = "first", label = "First" },
							{ value = "second", label = "Second" },
						},
					}
					measured = UI.environment().layoutSize(picker)
					return picker
				end)
				check:defer(world.stop)
				local picker = world.get("ScaledChoices", "ScrollingFrame")
				for _, node in picker:GetDescendants() do
					if node.Name == "LayoutUnit" or node.Name == "Unit" then
						local parent = assert(node.Parent)
						local excluded = parent:IsA("ScrollingFrame")
							and parent:FindFirstChildWhichIsA("UIListLayout") ~= nil
						local unit = if excluded then 0 else factor
						world.resize(
							node,
							Nodes.as(node, "Frame").Size.X.Offset * unit,
							Nodes.as(node, "Frame").Size.Y.Offset * unit
						)
					end
				end
				world.resize(picker, 400 * factor, 48 * factor)
				world.engine.environment.poke(picker, "AbsoluteWindowSize", world.V2(400 * factor, 48 * factor))
				Verify.expect(assert(measured):peek().X):toBe(400)
				Verify.expect(picker.CanvasSize.X.Offset):toBe(400)
				local first = world.get("first", "TextButton", picker)
				Verify.expect(assert(first:FindFirstChildWhichIsA("UISizeConstraint")).MaxSize.X):toBe(394)
			end
		end
	)

	local function scaleProbes(world: worlds.World, factor: number)
		for _, node in world.screen:GetDescendants() do
			if node.Name == "LayoutUnit" then
				world.engine.environment.poke(node, "AbsoluteSize", world.V2(100 * factor, factor))
			end
		end
	end

	local function both(label: string, run: (factor: number) -> string)
		local plain, scaled = run(1), run(PREVIEW)
		Verify.expect(`{label} at {PREVIEW}: {scaled}`):toBe(`{label} at {PREVIEW}: {plain}`)
	end

	verifyHarness:suite("layout decisions under a preview UIScale", function()
		verifyHarness:case("a nested TabView collapses and places its strip as it does unscaled", {
			id = "native_layout_unit::layout decisions under a preview UIScale::a nested TabView collapses and places its strip as it does unscaled",
			run = function()
				for _, height in { 360, 240 } do
					both(`TabView {height}`, function(factor)
						local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
							return UI.TabView {
								selection = Compose.cell("a"),
								tabs = {
									{
										id = "a",
										content = function(): Instance
											return UI.TabView "Inner" {
												selection = Compose.cell("x"),
												tabs = {
													{
														id = "x",
														label = "Swipe actions",
														content = Host.Frame "X" {},
													} :: FixtureNavigationTypes.Tab,
													{ id = "y", label = "Permissions", content = Host.Frame "Y" {} } :: FixtureNavigationTypes.Tab,
												},
											}
										end,
									} :: FixtureNavigationTypes.Tab,
								},
							}
						end)
						local nested = world.get("Inner", "Frame")
						scaleProbes(world, factor)
						world.engine.environment.poke(nested, "AbsoluteSize", world.V2(705 * factor, height * factor))
						local out = `menu {world.get("TabsMenu", "Frame", nested) ~= nil}`
						world.stop()
						return out
					end)
				end
			end,
		})

		verifyHarness:case("an environment read from a scaled frame keeps its size class", {
			id = "native_layout_unit::layout decisions under a preview UIScale::an environment read from a scaled frame keeps its size class",
			run = function()
				for _, width in { 389, 700, 1200 } do
					both(`environment {width}`, function(factor)
						local class = "?"
						local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
							local frame = Host.Frame "Region" {}
							local env = UI.environment(frame)
							Compose.watch(function(use: Use)
								class = use(env.sizeClass)
							end)
							return frame
						end)
						scaleProbes(world, factor)
						world.engine.environment.poke(
							world.get("Region", "Frame"),
							"AbsoluteSize",
							world.V2(width * factor, 800 * factor)
						)
						local out = class
						world.stop()
						return out
					end)
				end
			end,
		})

		verifyHarness:case("a Toast with an action places it beside or below the copy as it does unscaled", {
			id = "native_layout_unit::layout decisions under a preview UIScale::a Toast with an action places it beside or below the copy as it does unscaled",
			run = function()
				for _, copy in { 120, 250 } do
					both(`Toast {copy}`, function(factor)
						local w = overlay.new(function(UI: FacetControls)
							return UI.Toast "Saved" {
								isPresented = Compose.cell(true),
								onPresentedChange = function() end,
								message = "Saved to garage",
								action = { label = "Undo", onActivate = function() end },
							}
						end, { motionLevel = "none" }, { size = Vector2.new(390 * factor, 844 * factor) })
						for _, node in w.screen:GetDescendants() do
							if node.Name == "LayoutUnit" then
								w.engine.environment.poke(node, "AbsoluteSize", w.Vector2.new(100 * factor, factor))
							end
						end
						local row = w.get("Snack", "Frame")
						w.engine.environment.poke(
							Nodes.as(Nodes.find(row, "Action"), "TextButton"),
							"AbsoluteSize",
							w.Vector2.new(100 * factor, 44 * factor)
						)
						w.engine.environment.poke(
							Nodes.as(Nodes.find(row, "MessageMeasure"), "TextLabel"),
							"TextBounds",
							w.Vector2.new(copy * factor, 18 * factor)
						)
						local out = tostring(
							assert(Nodes.as(Nodes.find(row, "Body"), "Frame"):FindFirstChildWhichIsA("UIListLayout")).FillDirection
						)
						w.stop()
						return out
					end)
				end
			end,
		})
	end)
end
