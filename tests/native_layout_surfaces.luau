--!strict
local Nodes = require("./lib/nodes")
type Sides = typeof(require("@repo/tools/typecheck/aliases").Sides)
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

	describe("stack surfaces", function()
		local scenario = Cases.bdd(it, "native_layout::stack surfaces::")
		scenario("paints a stack with the named theme plate and rejects an unknown surface", function()
			local root, _, stop = build(nil, function(UI)
				return UI.VStack "Readouts" { surface = "panel", padding = "s" }
			end)
			expect(table.find(root:GetTags(), "facet-panel") ~= nil):toBe(true)
			stop()
			local plain, _, stopPlain = build(nil, function(UI)
				return UI.HStack "Row" {}
			end)
			expect(table.find(plain:GetTags(), "facet-panel")):toBe(nil)
			stopPlain()
			local ok, problem = true, ""
			local _, _, stopBad = build(nil, function(UI)
				ok, problem = pcall(function()
					Nodes.invoke(UI.VStack, { surface = "glass" })
				end)
				return UI.VStack {}
			end)
			stopBad()
			expect(ok):toBe(false)
			expect(string.find(tostring(problem), "surface must be", 1, true) ~= nil):toBe(true)
		end)
		scenario("gives a stack the line and the shadow of a plate that the theme names", function()
			local definition: Facet.ThemeDefinition = {
				identity = { id = "plated" },
				finish = {
					look = "hard",
					plates = { row = { edge = { width = 2 }, depth = { lift = 3 } } },
				},
			}
			local package = assert((Nodes.invoke(Facet.themes.define, definition)))
			local root, _, stop = build({ theme = package }, function(UI)
				return UI.VStack "Drink" { surface = "panel", plate = "row", padding = "s" }
			end)
			expect(table.find(root:GetTags(), "facet-panel") ~= nil):toBe(true)
			expect(table.find(root:GetTags(), "facet-plate-row") ~= nil):toBe(true)
			expect(Nodes.as(root:FindFirstChild("ChromeShadow"), "UIShadow").Offset.Y.Offset):toBe(3)
			stop()
			local plain, _, stopPlain = build({ theme = package }, function(UI)
				return UI.VStack "Menu" { surface = "panel", padding = "s" }
			end)
			expect(table.find(plain:GetTags(), "facet-plate-row")):toBe(nil)
			expect(Nodes.as(plain:FindFirstChild("ChromeShadow"), "UIShadow").Offset.Y.Offset):toBe(6)
			stopPlain()
			for _, case in
				{
					{ options = { surface = "panel", plate = "card" }, text = "no plate named card. It has: row" },
					{ options = { surface = "panel", plate = 4 }, text = "plate is the name of a plate" },
					{
						options = { surface = "panel", plate = "row", tail = "bottom" },
						text = "a stack with a tail",
					},
					{ options = { plate = "row" }, text = 'plate needs surface = "panel"' },
				}
			do
				local ok, problem = true, ""
				local _, _, stopBad = build({ theme = package }, function(UI)
					ok, problem = pcall(function()
						Nodes.invoke(UI.VStack, case.options)
					end)
					return UI.VStack {}
				end)
				stopBad()
				expect(ok):toBe(false)
				expect(string.find(tostring(problem), case.text, 1, true) ~= nil):toBe(true)
			end

			local other: Facet.ThemeDefinition = { identity = { id = "plain" }, finish = { look = "raised" } }
			local selected = Facet.Compose.cell(package)
			local live, _, stopLive = build({ theme = selected }, function(UI)
				return UI.VStack "Drink" { surface = "panel", plate = "row", padding = "s" }
			end)
			expect(Nodes.as(live:FindFirstChild("ChromeShadow"), "UIShadow").Offset.Y.Offset):toBe(3)
			selected:set(assert((Facet.themes.define(other))))
			local swapped = Nodes.as(live:FindFirstChild("ChromeShadow"), "UIShadow")
			expect(swapped.Enabled):toBe(true)
			expect(swapped.Offset.Y.Offset):toBe(8)
			selected:set(package)
			expect(Nodes.as(live:FindFirstChild("ChromeShadow"), "UIShadow").Offset.Y.Offset):toBe(3)
			stopLive()
		end)

		scenario("gives the shadow of a Button a shade of the fill of that Button", function()
			local definition: Facet.ThemeDefinition = {
				identity = { id = "keys" },
				finish = { look = "hard", depth = { controls = { shade = 0.4 } } },
			}
			local package = assert((Facet.themes.define(definition)))
			local button, engine, stop = build({ theme = package }, function(UI)
				return UI.Button "Buy" { label = "Buy", onActivate = function() end }
			end)
			local shadow = Nodes.as(button:FindFirstChild("ChromeShadow"), "UIShadow")
			local black = engine.types.Color3.new(0, 0, 0)
			local wanted = (button:GetStyled("BackgroundColor3")):Lerp(black, 0.4)
			expect(wanted.R > 0):toBe(true)
			expect(shadow.Color.R):toBeCloseTo(wanted.R, 5)
			expect(shadow.Color.G):toBeCloseTo(wanted.G, 5)
			expect(shadow.Color.B):toBeCloseTo(wanted.B, 5)
			expect(shadow.Offset.Y.Offset):toBe(4)
			stop()
			local plain: Facet.ThemeDefinition = { identity = { id = "plain-keys" }, finish = { look = "hard" } }
			local unshaded, _, stopPlain = build({ theme = assert((Facet.themes.define(plain))) }, function(UI)
				return UI.Button "Buy" { label = "Buy", onActivate = function() end }
			end)
			expect(Nodes.as(unshaded:FindFirstChild("ChromeShadow"), "UIShadow").Color.R):toBe(0)
			stopPlain()
		end)
	end)

	describe("stack stretch matching", function()
		local scenario = Cases.bdd(it, "native_layout::stack stretch matching::")
		scenario("gives the children of a hugging stretch stack the width of the widest one", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.VStack {
					align = "stretch",
					Host.Frame { Name = "Row", Host.Frame { Name = "RowInner" } },
					Host.Frame { Name = "Other", Host.Frame { Name = "OtherInner" } },
				}
			end, {})
			local E, V = engine.types.Enum, engine.types.Vector2
			local list = Nodes.as(child(root, "UIListLayout"), "UIListLayout")
			local row, other =
				Nodes.as(root:FindFirstChild("Row"), "Frame"), Nodes.as(root:FindFirstChild("Other"), "Frame")
			row.AutomaticSize, other.AutomaticSize = E.AutomaticSize.XY, E.AutomaticSize.XY
			local function floor(node: Instance): number
				local match = Nodes.maybe(node:FindFirstChild("Lift"), "UISizeConstraint")
				return if match then match.MinSize.X else 0
			end
			local inners: { [Instance]: number } = {}
			local function place(node: Instance, width: number)
				local holder = Nodes.as(node, "GuiObject")
				if holder.AbsoluteSize.X ~= width then
					engine.environment.poke(node, "AbsoluteSize", V.new(width, 20))
				end
			end
			local function size(node: Instance, inner: number, outer: number)
				local holder = Nodes.as(node, "Frame")
				local content = Nodes.as(holder:FindFirstChildWhichIsA("Frame"), "Frame")
				inners[node] = inner
				engine.environment.poke(content, "AbsoluteSize", V.new(inner, 20))
				place(node, outer)
			end
			local function settle()
				for _ = 1, 8 do
					engine.heartbeat:Fire(1 / 60)
					for node, inner in inners do
						place(node, math.max(inner, floor(node)))
					end
				end
			end
			expect(list.HorizontalFlex):toBe(E.UIFlexAlignment.None)
			size(row, 80, 80)
			size(other, 50, 50)
			settle()
			expect(floor(other)):toBe(80)
			expect(floor(row)):toBe(0)
			size(other, 50, 80)
			settle()
			expect(floor(other)):toBe(80)
			size(row, 30, 30)
			settle()
			expect(floor(row)):toBe(50)
			expect(floor(other)):toBe(0)
			stop()
		end)
		scenario("matches lifted children from settled readings through growth and shrinking", function()
			local extentMatch = require("../src/ui/extent_match")
			type Member = { content: number, padding: number, overshoot: number, lift: number, shown: number }
			local function layout(m: Member): number
				return math.max(m.content + m.padding, if m.lift > 0 then m.lift + m.overshoot else 0)
			end
			local state = extentMatch.new()
			local coin: Member = { content = 91, padding = 0, overshoot = 36, lift = 0, shown = 91 }
			local button: Member = { content = 87.5, padding = 16, overshoot = 16, lift = 0, shown = 40 }
			local padding = button.padding
			button.padding = -15.5
			local members = { coin, button }
			local widest = 0
			local function settle(): number
				for frame = 1, 80 do
					local measured: { [unknown]: number } = {}
					local content: { [unknown]: number } = {}
					for _, m in members do
						measured[m] = m.shown
						content[m] = m.content
					end
					local mins, settled = extentMatch.step(state, members, measured, content)
					for _, m in members do
						m.shown = layout(m)
						m.lift = mins[m] or 0
						widest = math.max(widest, m.shown)
					end
					if settled and frame > 4 then
						return frame
					end
				end
				return math.huge
			end
			expect(settle() < 80):toBe(true)
			button.padding = padding
			expect(settle() < 80):toBe(true)
			expect(layout(coin)):toBe(103.5)
			expect(layout(button)):toBe(103.5)
			coin.content = 178
			expect(settle() < 80):toBe(true)
			expect(layout(coin)):toBe(178)
			expect(layout(button)):toBe(178)
			expect(widest < 200):toBe(true)
			coin.content = 30
			expect(settle() < 80):toBe(true)
			expect(layout(coin)):toBe(103.5)
			expect(layout(button)):toBe(103.5)
			button.content = 140
			expect(settle() < 80):toBe(true)
			expect(layout(coin)):toBe(156)
			expect(layout(button)):toBe(156)
			expect(widest < 200):toBe(true)
		end)
		scenario("matches the steady children while another one keeps changing", function()
			local extentMatch = require("../src/ui/extent_match")
			local state = extentMatch.new()
			local narrow, wide, pulsing = {}, {}, {}
			local members = { narrow, wide, pulsing }
			local lift = 0
			for frame = 1, 40 do
				local mins = extentMatch.step(
					state,
					members,
					{ [narrow] = math.max(50, lift), [wide] = 80, [pulsing] = 10 + frame % 2 },
					{ [narrow] = 50, [wide] = 80, [pulsing] = 10 + frame % 2 }
				)
				lift = mins[narrow] or 0
			end
			expect(lift):toBe(80)
		end)
		scenario("stretches a fixed-width stack natively", function()
			local root, engine, stop = build(nil, function(UI, Host)
				return UI.VStack { align = "stretch", width = 200, Host.Frame { Name = "Row" } }
			end, {})
			expect(Nodes.as(child(root, "UIListLayout"), "UIListLayout").HorizontalFlex):toBe(
				engine.types.Enum.UIFlexAlignment.Fill
			)
			stop()
		end)
	end)

	describe("stack surface corners", function()
		local scenario = Cases.bdd(it, "native_layout::stack surface corners::")
		local function insets(make: (FacetControls) -> Instance): string
			local root, _, stop = build(nil, function(UI)
				return make(UI)
			end)
			local padding = Nodes.maybe(child(root, "UIPadding"), "UIPadding")
			local function side(value: UDim): string
				return if value.Scale ~= 0 then tostring(value.Scale) else tostring(value.Offset)
			end
			local text = if padding
				then `{side(padding.PaddingTop)} {side(padding.PaddingRight)} {side(padding.PaddingBottom)} {side(
					padding.PaddingLeft
				)}`
				else "none"
			stop()
			return text
		end
		local function pill(UI: FacetControls): Instance
			local padding: Sides = { top = 4, bottom = 4, left = 8, right = 8 }
			return UI.VStack "Tag" {
				surface = "panel",
				padding = padding,
			}
		end

		scenario(
			"widens a rounded surface's longer padding to its corner radius so content clears the curve",
			function()
				expect(insets(pill)):toBe("4 12 4 12")
				expect(insets(function(UI): Instance
					return UI.HStack "Steps" {
						surface = "panel",
						padding = { top = "xs", bottom = "xs", left = "s", right = "s" },
					}
				end)):toBe("4 12 4 12")
				expect(insets(function(UI): Instance
					return UI.HStack "Square" { surface = "panel", padding = 6 }
				end)):toBe("6 12 6 12")
				expect(insets(function(UI): Instance
					local padding: Sides = { top = 8, bottom = 8, left = 4, right = 4 }
					return UI.VStack "Tall" {
						surface = "panel",
						padding = padding,
					}
				end)):toBe("12 4 12 4")
				expect(insets(function(UI): Instance
					return UI.HStack "Chip" { surface = "surface", padding = 4 }
				end)):toBe("4 8 4 8")
			end
		)

		scenario("keeps the padding of a surface that already clears its corners, bleeds or has no corners", function()
			local cases: { [string]: (FacetControls) -> Instance } = {
				["12 12 12 12"] = function(UI): Instance
					return UI.VStack "Roomy" { surface = "panel", padding = 12 }
				end,
				["16 4 16 4"] = function(UI): Instance
					local padding: Sides = { top = 16, bottom = 16, left = 4, right = 4 }
					return UI.VStack "Deep" {
						surface = "panel",
						padding = padding,
					}
				end,
				["0 0 0 0"] = function(UI): Instance
					return UI.VStack "Bleed" { surface = "panel", padding = 0 }
				end,
				["4 4 4 4"] = function(UI): Instance
					return UI.VStack "Pane" { surface = "pane", padding = 4 }
				end,
				none = function(UI): Instance
					return UI.VStack "Bare" { surface = "panel" }
				end,
			}
			for expected, make in cases do
				expect(insets(make)):toBe(expected)
			end
			expect(insets(function(UI): Instance
				return UI.VStack "Plain" { padding = 4 }
			end)):toBe("4 4 4 4")
		end)
	end)
end
