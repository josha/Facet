--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")

	local function build(body: (Facet.Controls, Facet.Host) -> Instance): (GuiObject, engineLib.Engine, () -> ())
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local gui = engine.new("GuiService")
		local UI = Facet.controls(runtime, { types = engine.types, guiService = gui, services = { GuiService = gui } })
		local _, root = Nodes.mount(runtime, function()
			return body(UI, Facet.host(runtime))
		end, engine.new("ScreenGui"), "GuiObject")
		return root, engine, function()
			runtime:dispose()
		end
	end

	local function list(root: Instance)
		return root:FindFirstChildWhichIsA("UIListLayout")
	end

	local function sized(engine: engineLib.Engine, node: Instance?, width: number, height: number)
		engine.environment.poke(assert(node), "AbsoluteSize", engine.types.Vector2.new(width, height))
	end

	verifyHarness:suite("adaptive layout", function()
		verifyHarness:case("a console interface is ten-foot with a mouse; a large display needs no pointer", {
			id = "native_adaptive_layout::adaptive layout::a console interface is ten-foot with a mouse; a large display needs no pointer",
			run = function()
				local isTenFoot = Facet.adaptive.isTenFoot
				Verify.expect(isTenFoot({ tenFootInterface = true, mouse = true, displaySize = "Large" })):toBe(true)
				Verify.expect(isTenFoot({ tenFootInterface = true })):toBe(true)
				Verify.expect(isTenFoot({ displaySize = "Large", mouse = true })):toBe(false)
				Verify.expect(isTenFoot({ displaySize = "Large", touch = true })):toBe(false)
				Verify.expect(isTenFoot({ displaySize = "Large" })):toBe(true)
				Verify.expect(isTenFoot({ displaySize = "Medium", mouse = true })):toBe(false)
				Verify.expect(isTenFoot({ tenFootInterface = true, viewingDistance = "near" })):toBe(false)
			end,
		})
		verifyHarness:suite("AdaptiveStack that fits", function()
			local function toolbar(
				align: ("center" | "end" | "start" | "stretch")?
			): (GuiObject, engineLib.Engine, () -> ())
				local root, engine, stop = build(function(UI, Host)
					return UI.AdaptiveStack {
						gap = 20,
						align = align,
						Host.Frame { Name = "A" },
						Host.Frame { Name = "B" },
						Host.Frame { Name = "C" },
					}
				end)
				for _, name in { "A", "B", "C" } do
					sized(engine, Nodes.as(root:FindFirstChild(name), "Frame"), 100, 40)
				end
				return root, engine, stop
			end

			verifyHarness:case("fills the width, stays a row while the row fits and stacks when it does not", {
				id = "native_adaptive_layout::AdaptiveStack that fits::fills the width, stays a row while the row fits and stacks when it does not",
				run = function()
					local root, engine, stop = toolbar()
					local E, V2 = engine.types.Enum, engine.types.Vector2
					local layout = Nodes.as(list(root), "UIListLayout")
					Verify.expect(root.Size):toBe(engine.types.UDim2.fromScale(1, 0))
					sized(engine, root, 400, 40)
					engine.environment.poke(layout, "AbsoluteContentSize", V2.new(340, 40))
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					sized(engine, root, 340, 40)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					sized(engine, root, 339, 40)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					engine.environment.poke(layout, "AbsoluteContentSize", V2.new(100, 160))
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, root, 347, 160)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, root, 348, 160)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					stop()
				end,
			})

			verifyHarness:case("returns to a row when a child narrows while stacked", {
				id = "native_adaptive_layout::AdaptiveStack that fits::returns to a row when a child narrows while stacked",
				run = function()
					local root, engine, stop = toolbar()
					local E, V2 = engine.types.Enum, engine.types.Vector2
					local layout = Nodes.as(list(root), "UIListLayout")
					sized(engine, root, 300, 40)
					engine.environment.poke(layout, "AbsoluteContentSize", V2.new(340, 40))
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, Nodes.as(root:FindFirstChild("C"), "Frame"), 40, 40)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					stop()
				end,
			})

			verifyHarness:case("keeps the row width it measured when stretched children fill the column", {
				id = "native_adaptive_layout::AdaptiveStack that fits::keeps the row width it measured when stretched children fill the column",
				run = function()
					local root, engine, stop = toolbar("stretch")
					local E, V2 = engine.types.Enum, engine.types.Vector2
					local layout = Nodes.as(list(root), "UIListLayout")
					sized(engine, root, 300, 40)
					engine.environment.poke(layout, "AbsoluteContentSize", V2.new(340, 40))
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					for _, name in { "A", "B", "C" } do
						sized(engine, Nodes.as(root:FindFirstChild(name), "Frame"), 300, 40)
					end
					engine.environment.poke(layout, "AbsoluteContentSize", V2.new(300, 160))
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, root, 340, 160)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, root, 348, 160)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					stop()
				end,
			})

			verifyHarness:case("measures the row again when a stretched column loses a child", {
				id = "native_adaptive_layout::AdaptiveStack that fits::measures the row again when a stretched column loses a child",
				run = function()
					local root, engine, stop = toolbar("stretch")
					local E, V2 = engine.types.Enum, engine.types.Vector2
					local layout = Nodes.as(list(root), "UIListLayout")
					sized(engine, root, 300, 40)
					engine.environment.poke(layout, "AbsoluteContentSize", V2.new(340, 40))
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					Nodes.as(root:FindFirstChild("C"), "Frame").Parent = nil
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					stop()
				end,
			})

			verifyHarness:case("counts no width for a Divider or a filling child in either axis", {
				id = "native_adaptive_layout::AdaptiveStack that fits::counts no width for a Divider or a filling child in either axis",
				run = function()
					local root, engine, stop = build(function(UI, Host)
						return UI.AdaptiveStack {
							gap = 20,
							Host.Frame { Name = "A" },
							UI.Divider "Line" {},
							Host.Frame { Name = "B", UI.fill() },
							Host.Frame { Name = "C" },
						}
					end)
					local E, V2 = engine.types.Enum, engine.types.Vector2
					local layout = Nodes.as(list(root), "UIListLayout")
					for _, name in { "A", "B", "C" } do
						sized(engine, Nodes.as(root:FindFirstChild(name), "Frame"), 100, 40)
					end
					sized(engine, Nodes.as(root:FindFirstChild("Line"), "Frame"), 1, 40)
					sized(engine, root, 300, 40)
					engine.environment.poke(layout, "AbsoluteContentSize", V2.new(400, 40))
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					sized(engine, root, 260, 40)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, Nodes.as(root:FindFirstChild("Line"), "Frame"), 260, 1)
					engine.environment.poke(layout, "AbsoluteContentSize", V2.new(260, 200))
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, root, 268, 200)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					stop()
				end,
			})

			verifyHarness:case("keeps a column after a refused row until the width holds the row it measured", {
				id = "native_adaptive_layout::AdaptiveStack that fits::keeps a column after a refused row until the width holds the row it measured",
				run = function()
					local root, engine, stop = toolbar()
					local E = engine.types.Enum
					local layout = Nodes.as(list(root), "UIListLayout")
					local C = Nodes.as(root:FindFirstChild("C"), "Frame")
					sized(engine, root, 300, 40)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, C, 40, 40)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					sized(engine, C, 120, 40)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, C, 40, 40)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					for width = 301, 367 do
						sized(engine, root, width, 160)
						Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					end
					sized(engine, root, 368, 160)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					stop()
				end,
			})

			verifyHarness:case("turns once each way while a row with a Spacer is dragged narrower and wider", {
				id = "native_adaptive_layout::AdaptiveStack that fits::turns once each way while a row with a Spacer is dragged narrower and wider",
				run = function()
					local root, engine, stop = build(function(UI, Host)
						return UI.AdaptiveStack {
							gap = 20,
							Host.Frame { Name = "A" },
							UI.Spacer "Push" {},
							Host.Frame { Name = "B" },
							Host.Frame { Name = "C" },
						}
					end)
					local E, V2 = engine.types.Enum, engine.types.Vector2
					local layout = Nodes.as(list(root), "UIListLayout")
					for _, name in { "A", "B", "C" } do
						sized(engine, Nodes.as(root:FindFirstChild(name), "Frame"), 100, 40)
					end
					sized(engine, root, 420, 40)
					engine.environment.poke(layout, "AbsoluteContentSize", V2.new(420, 40))
					local direction = layout.FillDirection
					Verify.expect(direction):toBe(E.FillDirection.Horizontal)
					local turns: { number } = {}
					local previous = 420
					local function drag(width: number)
						sized(engine, root, width, 40)
						engine.environment.poke(layout, "AbsoluteContentSize", V2.new(previous, 40))
						previous = width
						if layout.FillDirection ~= direction then
							direction = layout.FillDirection
							table.insert(turns, width)
						end
					end
					for width = 419, 300, -1 do
						drag(width)
					end
					for width = 301, 420 do
						drag(width)
					end
					Verify.expect(turns):toEqual({ 359, 368 })
					stop()
				end,
			})

			verifyHarness:case("measures against the width inside its padding", {
				id = "native_adaptive_layout::AdaptiveStack that fits::measures against the width inside its padding",
				run = function()
					local root, engine, stop = build(function(UI, Host)
						return UI.AdaptiveStack { padding = 10, Host.Frame { Name = "A" } }
					end)
					local E = engine.types.Enum
					local layout = Nodes.as(list(root), "UIListLayout")
					sized(engine, Nodes.as(root:FindFirstChild("A"), "Frame"), 100, 40)
					sized(engine, root, 115, 40)
					engine.environment.poke(layout, "AbsoluteContentSize", engine.types.Vector2.new(100, 40))
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, root, 127, 60)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
					sized(engine, root, 128, 60)
					Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
					stop()
				end,
			})

			verifyHarness:case("stays a row along a horizontal scroll axis, where the width is unbounded", {
				id = "native_adaptive_layout::AdaptiveStack that fits::stays a row along a horizontal scroll axis, where the width is unbounded",
				run = function()
					local root, engine, stop = build(function(UI)
						return UI.ScrollView { axis = "x" :: "x", UI.AdaptiveStack "Row" {} }
					end)
					local row = Nodes.as(root:FindFirstChild("Row"), "Frame")
					sized(engine, row, 100, 40)
					engine.environment.poke(assert(list(row)), "AbsoluteContentSize", engine.types.Vector2.new(500, 40))
					Verify.expect(Nodes.as(list(row), "UIListLayout").FillDirection)
						:toBe(engine.types.Enum.FillDirection.Horizontal)
					stop()
				end,
			})

			verifyHarness:case(
				"shares width-fill panes horizontally on wide screens and stacks vertically when narrow",
				{
					id = "native_adaptive_layout::AdaptiveStack that fits::shares width-fill panes horizontally on wide screens and stacks vertically when narrow",
					run = function()
						local root, engine, stop = build(function(UI)
							return UI.AdaptiveStack {
								width = "fill",
								gap = 12,
								UI.VStack "Preview" { width = "fill", height = 180 },
								UI.VStack "Details" { width = "fill", UI.Text { text = "Balanced racer", wrap = true } },
							}
						end)
						local E = engine.types.Enum
						local layout = Nodes.as(list(root), "UIListLayout")
						local preview = Nodes.as(root:FindFirstChild("Preview"), "Frame")
						sized(engine, root, 760, 200)
						Verify.expect(layout.FillDirection):toBe(E.FillDirection.Horizontal)
						local flex = preview and preview:FindFirstChild("FacetAdaptiveFill")
						Verify.expect(flex ~= nil and Nodes.as(flex, "UIFlexItem").FlexMode == E.UIFlexMode.Fill)
							:toBe(true)
						sized(engine, root, 460, 200)
						Verify.expect(layout.FillDirection):toBe(E.FillDirection.Vertical)
						Verify.expect(flex ~= nil and Nodes.as(flex, "UIFlexItem").FlexMode == E.UIFlexMode.None)
							:toBe(true)
						stop()
					end,
				}
			)

			verifyHarness:case("authored Size on VStack clears AutomaticSize on fixed axes", {
				id = "native_adaptive_layout::AdaptiveStack that fits::authored Size on VStack clears AutomaticSize on fixed axes",
				run = function()
					local root, engine, stop = build(function(UI)
						return UI.VStack "StageWrap" {
							width = "fill",
							Size = engineLib.types.UDim2.new(1, 0, 0, 185),
							UI.Text { text = "Inside" },
						}
					end)
					Verify.expect(root.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.None)
					stop()
				end,
			})
		end)
	end)
end
