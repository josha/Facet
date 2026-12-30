--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local build = require("./native_layout_fixtures").build
	local refusal = require("./native_layout_fixtures").refusal
	local mentions = require("./native_layout_fixtures").mentions

	describe("native composition rest measurements", function()
		local scenario = Cases.bdd(it, "native_layout::native composition rest measurements::")
		scenario("sizes a simplified Region without an automatic parent and hit target feedback loop", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.Composition {
					UI.Region "Health" {
						zone = "bottomLeft",
						rank = 1,
						Host.Frame "Full" {},
						Host.Frame "Compact" {},
					},
				}
			end)
			local region = Nodes.as(root:FindFirstChild("Health", true), "Frame")
			local full, compact =
				Nodes.as(region:FindFirstChild("Full", true), "Frame"),
				Nodes.as(region:FindFirstChild("Compact", true), "Frame")
			local V2 = engine.types.Vector2
			engine.environment.poke(full, "AbsoluteSize", V2.new(147, 26))
			engine.environment.poke(compact, "AbsoluteSize", V2.new(32, 20))
			engine.environment.poke(assert(root:FindFirstChild("Zones")), "AbsoluteSize", V2.new(80, 200))
			expect(region:GetAttribute("FacetForm")):toBe(2)
			engine.environment.poke(compact, "AbsoluteSize", V2.new(39, 26))
			expect(region.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.None)
			expect(region.Size):toBe(engine.types.UDim2.fromOffset(44, 44))
			local trigger = assert(region:FindFirstChildWhichIsA("TextButton", true))
			expect(trigger.Size):toBe(engine.types.UDim2.fromScale(1, 1))
			engine.environment.poke(assert(root:FindFirstChild("Zones")), "AbsoluteSize", V2.new(1079, 745))
			engine.environment.poke(assert(root:FindFirstChild("Zones")), "AbsoluteSize", V2.new(80, 200))
			expect(region.Size):toBe(engine.types.UDim2.fromOffset(44, 44))
			stop()
		end)
		scenario("sizes wrapped Text to its text in a hugging row and to the width of a stack", function()
			local root, engine, stop = build(nil, function(UI)
				return UI.VStack "Page" {
					UI.HStack "Hud" { UI.Text "Menu" { text = "Menu", wrap = true } },
					UI.VStack "Body" { UI.Text "Copy" { text = "A longer paragraph", wrap = true } },
				}
			end)
			local E, D2 = engine.types.Enum, engine.types.UDim2
			local menu = Nodes.as(root:FindFirstChild("Menu", true), "TextLabel")
			local copy = Nodes.as(root:FindFirstChild("Copy", true), "TextLabel")
			expect(menu.Size):toBe(D2.fromScale(0, 0))
			expect(menu.AutomaticSize):toBe(E.AutomaticSize.XY)
			expect(menu.TextWrapped):toBe(true)
			expect(copy.Size):toBe(D2.fromScale(1, 0))
			expect(copy.AutomaticSize):toBe(E.AutomaticSize.Y)
			stop()
		end)
		scenario("lets wrapped Text shrink into the room that a bounded row leaves", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.VStack "Page" {
					UI.HStack "Row" {
						width = "fill",
						Host.Frame "Mark" {},
						UI.Text "Name" { text = "A name that can wrap", wrap = true },
						UI.Text "Filler" { text = "A filler that can wrap", wrap = true, UI.fill() },
						UI.Text "Value" { text = "12" },
					},
				}
			end)
			local E, D2 = engine.types.Enum, engine.types.UDim2
			local name = Nodes.as(root:FindFirstChild("Name", true), "TextLabel")
			local bend = assert(name:FindFirstChildWhichIsA("UIFlexItem"))
			expect(name.Size):toBe(D2.fromScale(0, 0))
			expect(name.AutomaticSize):toBe(E.AutomaticSize.XY)
			expect(name.TextWrapped):toBe(true)
			expect(bend ~= nil):toBe(true)
			expect(bend.FlexMode):toBe(E.UIFlexMode.Shrink)
			local filler = Nodes.as(root:FindFirstChild("Filler", true), "TextLabel")
			expect(filler.Size):toBe(D2.fromScale(1, 0))
			expect(filler.AutomaticSize):toBe(E.AutomaticSize.Y)
			expect(assert(filler:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(E.UIFlexMode.Fill)
			local value = Nodes.as(root:FindFirstChild("Value", true), "TextLabel")
			expect(value:FindFirstChildWhichIsA("UIFlexItem")):toBe(nil)
			stop()
		end)
		scenario("shrinks wrapped Text that moves into a filling row after mount under the Text's owner", function()
			local root, _engine, stop = build(nil, function(UI)
				return UI.VStack "Page" {
					UI.VStack "Body" { UI.Text "Note" { text = "A longer paragraph", wrap = true } },
					UI.HStack "Row" { width = "fill" },
				}
			end)
			local note = Nodes.as(root:FindFirstChild("Note", true), "TextLabel")
			expect(note:FindFirstChildWhichIsA("UIFlexItem")):toBe(nil)
			note.Parent = root:FindFirstChild("Row", true)
			local bend = assert(note:FindFirstChildWhichIsA("UIFlexItem"))
			expect(bend ~= nil):toBe(true)
			expect(bend.Name):toBe("Bend")
			stop()
			expect(bend.Parent):toBe(nil)
		end)
		scenario("wraps a bounded row only while its children do not fit on one line", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.VStack "Page" {
					UI.HStack "Row" {
						width = "fill",
						Host.Frame "A" {},
						Host.Frame "B" {},
					},
					UI.HStack "Kept" {
						width = "fill",
						wrap = false,
						Host.Frame "C" {},
						Host.Frame "D" {},
					},
					UI.HStack "Hug" {
						Host.Frame "E" {},
					},
				}
			end)
			local V2 = engine.types.Vector2
			local row, kept =
				Nodes.as(root:FindFirstChild("Row"), "Frame"), Nodes.as(root:FindFirstChild("Kept"), "Frame")
			local list = assert(row:FindFirstChildWhichIsA("UIListLayout"))
			engine.environment.poke(list, "AbsoluteContentSize", V2.new(200, 20))
			for _, name in { "A", "B", "C", "D" } do
				engine.environment.poke(assert(root:FindFirstChild(name, true)), "AbsoluteSize", V2.new(100, 20))
			end
			engine.environment.poke(row, "AbsoluteSize", V2.new(250, 20))
			expect(list.Wraps):toBe(false)
			engine.environment.poke(row, "AbsoluteSize", V2.new(150, 20))
			expect(list.Wraps):toBe(true)
			engine.environment.poke(row, "AbsoluteSize", V2.new(250, 40))
			expect(list.Wraps):toBe(false)
			engine.environment.poke(kept, "AbsoluteSize", V2.new(150, 20))
			expect(assert(kept:FindFirstChildWhichIsA("UIListLayout")).Wraps):toBe(false)
			expect(
				assert(Nodes.as(root:FindFirstChild("Hug"), "Frame"):FindFirstChildWhichIsA("UIListLayout")).Wraps
					== true
			):toBe(false)
			stop()
		end)
		scenario("grows a container along its parent's axis with grow", function()
			local root, _, stop = build(nil, function(UI)
				return UI.HStack "Row" {
					width = "fill",
					UI.ZStack "Meter" { grow = 1 },
					UI.VStack "Shared" { grow = 2 },
					UI.Group "Mask" { grow = 1 },
					UI.HStack "Fixed" {},
				}
			end)
			local function flex(name: string): UIFlexItem?
				return assert(root:FindFirstChild(name)):FindFirstChildWhichIsA("UIFlexItem")
			end
			local meter = assert(flex("Meter"))
			local shared = assert(flex("Shared"))
			expect(meter.Name):toBe("Grow")
			expect(meter.FlexMode.Name):toBe("Custom")
			expect(meter.GrowRatio):toBe(1)
			expect(shared.GrowRatio):toBe(2)
			expect(shared.ShrinkRatio):toBe(2)
			expect(flex("Mask") ~= nil):toBe(true)
			expect(flex("Fixed")):toBe(nil)
			stop()
			local still, _, stopStill = build(nil, function(UI)
				return UI.HStack "Row" { UI.VStack "Zero" { grow = 0 } }
			end)
			expect(assert(still:FindFirstChild("Zero")):FindFirstChildWhichIsA("UIFlexItem")):toBe(nil)
			stopStill()
			local negative = refusal(function(UI): Instance
				return UI.VStack "Negative" { grow = -1 }
			end)
			expect(mentions(negative, "Facet grow must be a finite number, 0 or more")):toBe(true)
		end)
		scenario("grows and limits leaf controls with grow, minWidth and maxWidth", function()
			local root, _, stop = build(nil, function(UI)
				return UI.HStack "Row" {
					width = "fill",
					UI.Text "Body" { text = "Long words", wrap = true, grow = 3, minWidth = 40, maxWidth = 160 },
					UI.Label "Caption" { title = "Mail", maxWidth = 90 },
					UI.Button "Go" { label = "Go", grow = 1 },
					UI.Text "Plain" { text = "Plain" },
				}
			end)
			local function flexOf(name: string): UIFlexItem?
				return assert(root:FindFirstChild(name)):FindFirstChildWhichIsA("UIFlexItem")
			end
			local function limitsOf(name: string): UISizeConstraint?
				local found = assert(root:FindFirstChild(name)):FindFirstChild("SizeLimits")
				return if found and found:IsA("UISizeConstraint") then found else nil
			end
			local grow = assert(flexOf("Body"))
			expect(grow.Name):toBe("Grow")
			expect(grow.GrowRatio):toBe(3)
			local limit = assert(limitsOf("Body"))
			expect(limit.MinSize.X):toBe(40)
			expect(limit.MaxSize.X):toBe(160)
			expect(assert(limitsOf("Caption")).MaxSize.X):toBe(90)
			expect(flexOf("Caption")):toBe(nil)
			expect(assert(flexOf("Go")).Name):toBe("Grow")
			expect(limitsOf("Plain")):toBe(nil)
			stop()
			local negative = refusal(function(UI): Instance
				return UI.Text "Negative" { text = "Negative", grow = -1 }
			end)
			expect(mentions(negative, "Facet grow must be a finite number, 0 or more")):toBe(true)
		end)
		scenario("lets width-fill children inside a multi-item HStack flex instead of shoving siblings out", function()
			local root, _, stop = build(nil, function(UI)
				return UI.HStack "Row" {
					width = "fill",
					UI.VStack "Body" { width = "fill" },
					UI.Button "Inspect" { label = "Inspect" },
				}
			end)
			local body = assert(root:FindFirstChild("Body"))
			local flex = assert(body:FindFirstChildWhichIsA("UIFlexItem"))
			expect(flex ~= nil):toBe(true)
			expect(flex.Name):toBe("RowFill")
			expect(flex.FlexMode.Name):toBe("Fill")
			stop()
		end)
		scenario("spills a row when the fixed content of its fill child does not fit beside the next part", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.VStack "Page" {
					width = "fill",
					UI.HStack "Row" {
						width = "fill",
						gap = 0,
						UI.HStack "Terms" {
							UI.fill(),
							wrap = true,
							gap = 0,
							UI.VStack "Objective" { width = 260 },
							UI.VStack "Reward" { width = 150 },
						},
						Host.Frame "Stamp" {},
					},
					UI.HStack "Derived" {
						width = "fill",
						gap = 0,
						UI.VStack "Room" {
							UI.fill(),
							UI.VStack "Tracks" {
								width = function(): number
									return 260
								end,
							},
						},
						Host.Frame "Side" {},
					},
					UI.HStack "Titled" {
						width = "fill",
						gap = 0,
						UI.VStack "Copy" {
							UI.fill(),
							UI.Text "Title" { text = "A title that does not wrap" },
							UI.Text "Body" { text = "A body that wraps", wrap = true },
						},
						Host.Frame "Action" {},
					},
				}
			end)
			local V2 = engine.types.Vector2
			local function wraps(name: string): boolean
				return assert(Nodes.as(root:FindFirstChild(name), "Frame"):FindFirstChildWhichIsA("UIListLayout")).Wraps
			end
			local function size(name: string, width: number)
				engine.environment.poke(assert(root:FindFirstChild(name, true)), "AbsoluteSize", V2.new(width, 20))
			end
			size("Stamp", 115)
			size("Row", 400)
			expect(wraps("Row")):toBe(false)
			size("Row", 273)
			expect(wraps("Row")):toBe(true)
			local floor = Nodes.as(
				Nodes.as(root:FindFirstChild("Terms", true), "Frame"):FindFirstChild("Lift"),
				"UISizeConstraint"
			)
			expect(floor ~= nil and floor.MinSize.X):toBe(260)
			size("Row", 200)
			expect(floor.MinSize.X):toBe(200)
			size("Row", 376)
			expect(wraps("Row")):toBe(false)
			expect(floor.MinSize.X):toBe(0)
			size("Row", 374)
			expect(wraps("Row")):toBe(true)
			size("Row", 700)
			expect(wraps("Row")):toBe(false)
			size("Side", 115)
			size("Tracks", 260)
			size("Derived", 273)
			expect(wraps("Derived")):toBe(false)
			size("Action", 115)
			engine.environment.poke(assert(root:FindFirstChild("Title", true)), "TextBounds", V2.new(300, 20))
			engine.environment.poke(assert(root:FindFirstChild("Body", true)), "TextBounds", V2.new(900, 20))
			size("Titled", 500)
			expect(wraps("Titled")):toBe(false)
			size("Titled", 400)
			expect(wraps("Titled")):toBe(true)
			stop()
		end)
		scenario(
			"keeps a padded row whose children fit on one line when its content reads wider than the row",
			function()
				local root, engine, stop = build(nil, function(UI, Host)
					return UI.VStack "Page" {
						UI.HStack "Header" {
							width = "fill",
							Host.Frame "Title" {},
							Host.Frame "Balance" {},
						},
					}
				end)
				local V2 = engine.types.Vector2
				local row = Nodes.as(root:FindFirstChild("Header"), "Frame")
				local list = assert(row:FindFirstChildWhichIsA("UIListLayout"))
				local pad = engine.new("UIPadding")
				pad.PaddingLeft = engine.types.UDim.new(0, 8)
				pad.PaddingRight = engine.types.UDim.new(0, 8)
				pad.Parent = row
				for _, name in { "Title", "Balance" } do
					engine.environment.poke(assert(root:FindFirstChild(name, true)), "AbsoluteSize", V2.new(100, 20))
				end
				engine.environment.poke(list, "AbsoluteContentSize", V2.new(250, 20))
				engine.environment.poke(row, "AbsoluteSize", V2.new(250, 20))
				expect(list.Wraps):toBe(false)
				engine.environment.poke(row, "AbsoluteSize", V2.new(251, 20))
				expect(list.Wraps):toBe(false)
				stop()
			end
		)
		scenario("keeps a simplified Region rectangle after a scaled viewport round trip", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.Composition {
					UI.Region "Health" {
						zone = "bottomLeft",
						rank = 1,
						Host.Frame "Full" {},
						Host.Frame "Compact" {},
					},
				}
			end)
			local region = Nodes.as(root:FindFirstChild("Health", true), "Frame")
			local full, compact =
				Nodes.as(region:FindFirstChild("Full", true), "Frame"),
				Nodes.as(region:FindFirstChild("Compact", true), "Frame")
			local V2 = engine.types.Vector2
			engine.environment.poke(
				assert(Nodes.as(root:FindFirstChild("Zones"), "Frame"):FindFirstChild("LayoutUnit")),
				"AbsoluteSize",
				V2.new(100, 1)
			)
			engine.environment.poke(full, "AbsoluteSize", V2.new(90, 35))
			engine.environment.poke(compact, "AbsoluteSize", V2.new(41.5, 35))
			engine.environment.poke(assert(root:FindFirstChild("Zones")), "AbsoluteSize", V2.new(80, 200))
			expect(region:GetAttribute("FacetForm")):toBe(2)
			local trigger = assert(region:FindFirstChildWhichIsA("TextButton", true))
			local initial = trigger.Size
			for _, unit in { 0.94, 0.5, 1 } do
				local a, b =
					Nodes.as(full:FindFirstChild("LayoutUnit"), "Frame"),
					Nodes.as(compact:FindFirstChild("LayoutUnit"), "Frame")
				if a then
					engine.environment.poke(a, "AbsoluteSize", V2.new(100 * unit, unit))
				end
				if b then
					engine.environment.poke(b, "AbsoluteSize", V2.new(100 * unit, unit))
				end
				engine.environment.poke(full, "AbsoluteSize", V2.new(90 * unit, 35 * unit))
				engine.environment.poke(compact, "AbsoluteSize", V2.new(41.5 * unit, 35 * unit))
				expect(region:GetAttribute("FacetForm")):toBe(2)
				expect(trigger.Size):toBe(initial)
			end
			stop()
		end)
	end)

	require("./native_layout_surfaces")(verifyHarness)

	require("./native_layout_corners")(verifyHarness)

	require("./native_layout_phone")(verifyHarness)
end
