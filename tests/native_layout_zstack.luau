--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local ThemeTypes = require("../src/ui/theme_types")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local ComposeTypes = require("../src/vendor/compose/src/core")
	type Use = ComposeTypes.Use
	local engineLib = require("./lib/native_engine")
	local Compose = require("./native_layout_fixtures").Compose
	local build = require("./native_layout_fixtures").build
	local child = require("./native_layout_fixtures").child

	describe("ZStack", function()
		local scenario = Cases.bdd(it, "native_layout::ZStack::")
		scenario("aligns children by offset along a hugging axis", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.ZStack {
					width = 60,
					alignH = "end",
					alignV = "end",
					Host.Frame { Name = "Card" },
					Host.Frame { Name = "Dot" },
				}
			end)
			local V2, D2 = engine.types.Vector2, engine.types.UDim2
			local card, dot =
				Nodes.as(root:FindFirstChild("Card"), "Frame"), Nodes.as(root:FindFirstChild("Dot"), "Frame")
			engine.environment.poke(card, "AbsoluteSize", V2.new(60, 40))
			engine.environment.poke(dot, "AbsoluteSize", V2.new(16, 16))
			expect(dot.AnchorPoint):toBe(V2.new(1, 0))
			expect(dot.Position):toBe(D2.new(1, 0, 0, 24))
			expect(card.Position):toBe(D2.new(1, 0, 0, 0))
			engine.environment.poke(dot, "AbsoluteSize", V2.new(16, 50))
			expect(card.Position):toBe(D2.new(1, 0, 0, 10))
			expect(dot.Position):toBe(D2.new(1, 0, 0, 0))
			stop()
		end)
		scenario("aligns the glyphs of a one-line text with alignH unless the text sets its own alignment", function()
			local root, engine, stop = build(nil, function(UI)
				return UI.ZStack {
					width = 120,
					height = 40,
					alignH = "end",
					UI.Text "Plain" { text = "Score" },
					UI.Text "Own" { text = "Score", textAlign = "start" },
					UI.Text "Paragraph" { text = "A longer line", wrap = true },
				}
			end)
			local E = engine.types.Enum
			local V2 = engine.types.Vector2
			engine.environment.poke(root, "AbsoluteSize", V2.new(120, 40))
			expect((Nodes.as(root:FindFirstChild("Plain"), "TextLabel")).TextXAlignment):toBe(E.TextXAlignment.Right)
			expect((Nodes.as(root:FindFirstChild("Own"), "TextLabel")).TextXAlignment):toBe(E.TextXAlignment.Left)
			expect((Nodes.as(root:FindFirstChild("Paragraph"), "TextLabel")).TextXAlignment):toBe(E.TextXAlignment.Left)
			stop()
		end)
		scenario("shrinks a one-line text that is wider than its box toward a floor", function()
			local Vector2 = engineLib.types.Vector2
			local textService = {
				GetTextBoundsAsync = function(): Vector2
					return Vector2.new(64, 15)
				end,
			}
			local root, engine, stop = build({ services = { TextService = textService } }, function(UI)
				return UI.ZStack {
					width = 55,
					height = 77,
					alignH = "center",
					alignV = "center",
					UI.Text "Caption" { text = "DEALER", textSize = 15 },
				}
			end, {
				getStyled = function(node, property)
					return Nodes.double(node)[property]
				end,
			})
			local V2 = engine.types.Vector2
			local label = assert(root:FindFirstChild("Caption"))
			engine.environment.poke(root, "AbsoluteSize", V2.new(55, 77))
			engine.environment.poke(label, "AbsoluteSize", V2.new(64, 15))
			local fit = Nodes.as(assert(label:FindFirstChild("TextFit")), "UIScale")
			expect(math.abs(fit.Scale - 55 / 64) < 0.01):toBe(true)
			expect((Nodes.as(label, "TextLabel")).TextXAlignment):toBe(engine.types.Enum.TextXAlignment.Center)
			engine.environment.poke(label, "AbsoluteSize", V2.new(55, 13))
			expect(math.abs(fit.Scale - 55 / 64) < 0.01):toBe(true)
			engine.environment.poke(root, "AbsoluteSize", V2.new(20, 77))
			expect(fit.Scale >= 0.7 - 1e-6):toBe(true)
			expect(fit.Scale < 0.75):toBe(true)
			engine.environment.poke(root, "AbsoluteSize", V2.new(200, 77))
			expect(fit.Scale):toBe(1)
			expect((Nodes.as(label, "TextLabel")).TextXAlignment):toBe(engine.types.Enum.TextXAlignment.Center)
			stop()
		end)
		scenario("shrinks a one-line text that fills a narrow stack", function()
			local Vector2 = engineLib.types.Vector2
			local root, engine, stop = build({}, function(UI)
				return UI.VStack { width = 80, UI.Text "Caption" { text = "Ready to race", textSize = 15 } }
			end, {
				getStyled = function(node, property)
					return Nodes.double(node)[property]
				end,
			})
			local label = assert(root:FindFirstChild("Caption"))
			engine.environment.poke(root, "AbsoluteSize", Vector2.new(80, 20))
			engine.environment.poke(label, "TextBounds", Vector2.new(100, 15))
			engine.environment.poke(label, "AbsoluteSize", Vector2.new(80, 15))
			engine.environment.poke(label, "TextFits", false)
			local fit = Nodes.as(assert(label:FindFirstChild("TextFit")), "UIScale")
			expect(math.abs(fit.Scale - 0.8) < 0.01):toBe(true)
			expect(math.abs((Nodes.as(label, "TextLabel")).Size.X.Scale - 1.25) < 0.02):toBe(true)
			stop()
		end)
		scenario("keeps a larger text size that the player chooses", function()
			local Vector2 = engineLib.types.Vector2
			local textService = {
				GetTextBoundsAsync = function(): Vector2
					return Vector2.new(64, 15)
				end,
			}
			local other = engineLib.new()
			local gui = other.new("GuiService")
			other.environment.poke(gui, "PreferredTextSize", other.types.Enum.PreferredTextSize.Larger)
			local root, engine, stop = build(
				{ services = { TextService = textService }, guiService = gui },
				function(UI)
					return UI.ZStack {
						width = 55,
						height = 77,
						alignH = "center",
						UI.Text "Caption" { text = "DEALER", textSize = 15 },
					}
				end,
				{
					getStyled = function(node, property)
						return Nodes.double(node)[property]
					end,
				}
			)
			local V2 = engine.types.Vector2
			local label = assert(root:FindFirstChild("Caption"))
			engine.environment.poke(root, "AbsoluteSize", V2.new(55, 77))
			engine.environment.poke(label, "AbsoluteSize", V2.new(64, 15))
			expect(label:FindFirstChild("TextFit")):toBe(nil)
			other.environment.poke(gui, "PreferredTextSize", other.types.Enum.PreferredTextSize.Medium)
			engine.environment.poke(label, "AbsoluteSize", V2.new(64, 16))
			local fit = Nodes.as(assert(label:FindFirstChild("TextFit")), "UIScale")
			expect(fit.Scale < 1):toBe(true)
			stop()
		end)
		scenario("centres a child inside an authored Size that is larger than the child", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.ZStack {
					Name = "Ring",
					Size = engineLib.types.UDim2.fromOffset(100, 100),
					alignH = "center",
					alignV = "center",
					Host.Frame { Name = "Chip" },
				}
			end)
			local V2, D2 = engine.types.Vector2, engine.types.UDim2
			local ring = root
			local chip = Nodes.as(ring:FindFirstChild("Chip"), "Frame")
			engine.environment.poke(chip, "AbsoluteSize", V2.new(82, 82))
			engine.environment.poke(ring, "AbsoluteSize", V2.new(100, 100))
			expect(chip.AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(chip.Position):toBe(D2.new(0.5, 0, 0.5, 0))
			engine.environment.poke(ring, "AbsoluteSize", V2.new(82, 82))
			expect(chip.AnchorPoint):toBe(V2.new(0, 0))
			expect(chip.Position):toBe(D2.new(0, 0, 0, 0))
			stop()
		end)
	end)

	describe("ScrollView", function()
		local scenario = Cases.bdd(it, "native_layout::ScrollView::")
		scenario("keeps room inside its canvas for the theme's plate glow and edge", function()
			local edge: ThemeTypes.AuthoredRuleProperties = { Thickness = 2 }
			local definition: Facet.ThemeDefinition = {
				identity = { id = "glowing" },
				chrome = {
					panel = {
						kind = "native",
						shadow = {
							blurRadius = { scale = 0, offset = 18 },
							offset = { y = { scale = 0, offset = 4 } },
						},
					},
				},
				rules = { { selector = ".facet-panel::UIStroke", properties = edge } },
			}
			local glowing = assert((Nodes.invoke(Facet.themes.define, definition)))
			local root, _, stop = build({ theme = glowing }, function(UI)
				return UI.ScrollView { UI.VStack { width = "fill", surface = "panel" } }
			end)
			local padding = Nodes.as(child(root, "UIPadding"), "UIPadding")
			expect(padding ~= nil):toBe(true)
			expect(padding.PaddingLeft.Offset):toBe(22)
			expect(padding.PaddingTop.Offset):toBe(22)
			stop()
			root, _, stop = build({ theme = glowing }, function(UI)
				return UI.ScrollView { padding = 8 }
			end)
			expect(Nodes.as(child(root, "UIPadding"), "UIPadding").PaddingRight.Offset):toBe(30)
			stop()
			root, _, stop = build(nil, function(UI)
				return UI.ScrollView {}
			end)
			expect(child(root, "UIPadding")):toBe(nil)
			stop()
		end)

		scenario(
			"keeps a horizontal canvas floor at the native layout extent and respects an authored canvas",
			function()
				local root, engine, stop = build(nil, function(UI)
					return UI.ScrollView { axis = "x", padding = { left = 4, right = 6 } }
				end)
				local V2 = engine.types.Vector2
				engine.environment.poke(root, "AbsoluteWindowSize", V2.new(353, 44))
				engine.environment.poke(assert(child(root, "UIListLayout")), "AbsoluteContentSize", V2.new(376, 40))
				expect(Nodes.as(root, "ScrollingFrame").AutomaticCanvasSize):toBe(engine.types.Enum.AutomaticSize.X)
				expect(Nodes.as(root, "ScrollingFrame").CanvasSize.X.Offset):toBe(386)
				engine.environment.poke(assert(root:FindFirstChild("LayoutUnit", true)), "AbsoluteSize", V2.new(200, 2))
				engine.environment.poke(root, "AbsoluteWindowSize", V2.new(706, 88))
				engine.environment.poke(assert(child(root, "UIListLayout")), "AbsoluteContentSize", V2.new(752, 80))
				expect(Nodes.as(root, "ScrollingFrame").CanvasSize.X.Offset):toBe(386)
				engine.environment.poke(assert(root:FindFirstChild("LayoutUnit", true)), "AbsoluteSize", V2.new(100, 1))
				engine.environment.poke(assert(child(root, "UIListLayout")), "AbsoluteContentSize", V2.new(250, 40))
				expect(Nodes.as(root, "ScrollingFrame").CanvasSize.X.Offset):toBe(260)
				stop()
				root, engine, stop = build(nil, function(UI)
					return UI.ScrollView {
						axis = "x",
						CanvasSize = engine.types.UDim2.fromOffset(500, 0),
					}
				end)
				engine.environment.poke(
					assert(child(root, "UIListLayout")),
					"AbsoluteContentSize",
					engine.types.Vector2.new(700, 40)
				)
				expect(Nodes.as(root, "ScrollingFrame").CanvasSize.X.Offset):toBe(500)
				stop()
			end
		)

		scenario("restores an initial offset after native canvas bounds arrive without overriding input", function()
			local frame, engine, stop = build(nil, function(UI)
				return UI.ScrollView {
					CanvasPosition = require("./lib/native_engine").types.Vector2.new(130, 0),
					axis = "x",
				}
			end)
			local V2 = engine.types.Vector2
			Nodes.as(frame, "ScrollingFrame").CanvasPosition = V2.zero
			engine.environment.poke(frame, "AbsoluteWindowSize", V2.new(365, 220))
			expect(Nodes.as(frame, "ScrollingFrame").CanvasPosition):toBe(V2.zero)
			engine.environment.poke(frame, "AbsoluteCanvasSize", V2.new(624, 220))
			expect(Nodes.as(frame, "ScrollingFrame").CanvasPosition):toBe(V2.new(130, 0))
			Nodes.as(frame, "ScrollingFrame").CanvasPosition = V2.new(20, 0)
			engine.environment.poke(frame, "AbsoluteCanvasSize", V2.new(800, 220))
			expect(Nodes.as(frame, "ScrollingFrame").CanvasPosition):toBe(V2.new(20, 0))
			stop()
			frame, engine, stop = build(nil, function(UI)
				return UI.ScrollView { CanvasPosition = V2.new(130, 0), axis = "x" }
			end)
			Nodes.as(frame, "ScrollingFrame").CanvasPosition = V2.zero
			Nodes.fire(frame.InputBegan, { UserInputType = engine.types.Enum.UserInputType.Touch })
			engine.environment.poke(frame, "AbsoluteWindowSize", V2.new(365, 220))
			engine.environment.poke(frame, "AbsoluteCanvasSize", V2.new(624, 220))
			expect(Nodes.as(frame, "ScrollingFrame").CanvasPosition):toBe(V2.zero)
			stop()
		end)

		scenario("gives a fill-height child the padded window as a floor so its bottom stays reachable", function()
			local roblox = require("./lib/native_engine").types
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.ScrollView "Page" {
					padding = 16,
					Host.Frame {
						Name = "Body",
						Size = roblox.UDim2.fromScale(1, 1),
						AutomaticSize = roblox.Enum.AutomaticSize.Y,
					},
				}
			end)
			local V2 = engine.types.Vector2
			local body = Nodes.as(root:FindFirstChild("Body"), "Frame")
			expect(body.Size):toBe(engine.types.UDim2.new(1, 0, 0, 0))
			engine.environment.poke(root, "AbsoluteSize", V2.new(389, 648))
			expect(Nodes.as(child(body, "UISizeConstraint"), "UISizeConstraint").MinSize):toBe(V2.new(0, 616))
			stop()
		end)

		scenario("lets a fill-height stack grow its scroll canvas around constrained content", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.ScrollView {
					UI.VStack {
						Name = "Page",
						width = "fill",
						height = "fill",
						UI.fill(),
						Host.Frame { Size = require("./lib/native_engine").types.UDim2.new(1, 0, 0, 500) },
						UI.VStack {
							Name = "Pane",
							height = "fill",
							UI.fill(),
							Host.UISizeConstraint {
								MinSize = require("./lib/native_engine").types.Vector2.new(0, 320),
							},
						},
					},
				}
			end)
			local page = Nodes.as(root:FindFirstChild("Page"), "Frame")
			expect(page.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
			expect(assert(page:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(engine.types.Enum.UIFlexMode.Grow)
			engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(390, 600))
			expect(assert(page:FindFirstChildWhichIsA("UISizeConstraint")).MinSize.Y):toBe(600)
			stop()
		end)

		scenario("lets a grown fill-height child shrink back when the padded window shrinks", function()
			local roblox = require("./lib/native_engine").types
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local gui = engine.new("GuiService")
			local UI = Facet.controls(runtime, {
				types = engine.types,
				guiService = gui,
				services = {
					GuiService = gui,
					RunService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService"),
				},
			})
			local root: ScrollingFrame
			runtime.mount(function()
				root = UI.ScrollView "Page" {
					padding = 16,
					Facet.host(runtime).Frame {
						Name = "Body",
						Size = roblox.UDim2.fromScale(1, 1),
						AutomaticSize = roblox.Enum.AutomaticSize.Y,
					},
				}
				return root
			end, engine.new("ScreenGui"))
			local V2, E = engine.types.Vector2, engine.types.Enum
			local body = Nodes.as(root:FindFirstChild("Body"), "Frame")
			engine.environment.poke(root, "AbsoluteSize", V2.new(389, 648))
			expect(Nodes.as(child(body, "UISizeConstraint"), "UISizeConstraint").MinSize):toBe(V2.new(0, 616))
			engine.environment.poke(root, "AbsoluteSize", V2.new(749, 300))
			expect(Nodes.as(child(body, "UISizeConstraint"), "UISizeConstraint").MinSize):toBe(V2.new(0, 268))
			expect(body.AutomaticSize):toBe(E.AutomaticSize.None)
			expect(body.Size.Y.Offset):toBe(268)
			engine.heartbeat:Fire(1 / 60)
			expect(body.AutomaticSize):toBe(E.AutomaticSize.Y)
			expect(body.Size):toBe(engine.types.UDim2.new(1, 0, 0, 0))
			engine.environment.poke(root, "AbsoluteSize", V2.new(389, 648))
			expect(body.AutomaticSize):toBe(E.AutomaticSize.Y)
			runtime:dispose()
		end)

		scenario("a fill-height child's shrink keeps the scroll, its own size constraint and a bound size", function()
			local roblox = require("./lib/native_engine").types
			local height = Compose.cell(0)
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.ScrollView "Page" {
					padding = 16,
					Host.Frame {
						Name = "Body",
						Size = roblox.UDim2.fromScale(1, 1),
						AutomaticSize = roblox.Enum.AutomaticSize.Y,
						Host.UISizeConstraint { MinSize = roblox.Vector2.new(10, 700) },
					},
					Host.Frame {
						Name = "Bound",
						Size = function(use: Use)
							return roblox.UDim2.new(1, 0, if use(height) > 0 then 0 else 1, use(height))
						end,
						AutomaticSize = roblox.Enum.AutomaticSize.Y,
					},
				}
			end)
			local V2, E = engine.types.Vector2, engine.types.Enum
			local body, bound =
				Nodes.as(root:FindFirstChild("Body"), "Frame"), Nodes.as(root:FindFirstChild("Bound"), "Frame")
			local constraints = 0
			for _, node in body:GetChildren() do
				if node:IsA("UISizeConstraint") then
					constraints += 1
				end
			end
			expect(constraints):toBe(1)
			engine.environment.poke(root, "AbsoluteSize", V2.new(389, 648))
			expect(Nodes.as(child(body, "UISizeConstraint"), "UISizeConstraint").MinSize):toBe(V2.new(10, 700))
			engine.environment.poke(root, "AbsoluteSize", V2.new(389, 1000))
			expect(Nodes.as(child(body, "UISizeConstraint"), "UISizeConstraint").MinSize):toBe(V2.new(10, 968))
			height:set(120)
			Nodes.as(root, "ScrollingFrame").CanvasPosition = V2.new(0, 200)
			engine.environment.poke(root, "AbsoluteSize", V2.new(749, 300))
			expect(bound.AutomaticSize):toBe(E.AutomaticSize.Y)
			expect(bound.Size.Y.Offset):toBe(120)
			expect(body.AutomaticSize):toBe(E.AutomaticSize.None)
			Nodes.as(root, "ScrollingFrame").CanvasPosition = V2.new(0, 0)
			engine.heartbeat:Fire(1 / 60)
			expect(body.AutomaticSize):toBe(E.AutomaticSize.Y)
			engine.heartbeat:Fire(1 / 60)
			expect(Nodes.as(root, "ScrollingFrame").CanvasPosition):toBe(V2.new(0, 200))
			stop()
		end)

		scenario("runs a horizontal axis as a horizontal list with a horizontal canvas", function()
			local root, engine, stop = build(nil, function(UI)
				return UI.ScrollView { axis = "x" }
			end)
			local E = engine.types.Enum
			expect(Nodes.as(child(root, "UIListLayout"), "UIListLayout").FillDirection):toBe(E.FillDirection.Horizontal)
			expect(Nodes.as(root, "ScrollingFrame").AutomaticCanvasSize):toBe(E.AutomaticSize.X)
			expect(Nodes.as(root, "ScrollingFrame").ScrollingDirection):toBe(E.ScrollingDirection.X)
			expect(Nodes.as(root, "ScrollingFrame").HorizontalScrollBarInset):toBe(E.ScrollBarInset.ScrollBar)
			expect(root.AutomaticSize):toBe(E.AutomaticSize.Y)
			expect(root.Size.Y.Scale == 0 and root.Size.X.Scale == 1):toBe(true)
			stop()
			local filled = build(nil, function(UI)
				return UI.ScrollView {
					axis = "x",
					UI.VStack { height = "fill", UI.Text { text = "A" } },
				}
			end)
			expect(filled.AutomaticSize):toBe(E.AutomaticSize.None)
			expect(filled.Size.Y.Scale):toBe(1)
			local both = Nodes.as(
				build(nil, function(UI)
					return UI.ScrollView { axis = "xy" }
				end),
				"ScrollingFrame"
			)
			expect(both.AutomaticCanvasSize):toBe(E.AutomaticSize.XY)
			expect(both.ScrollingDirection):toBe(E.ScrollingDirection.XY)
		end)
	end)
end
