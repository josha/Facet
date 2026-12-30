--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local overlay = require("./lib/overlay_world")
	local themes = require("./native_sheet_parts_fixtures").themes
	local fantasy = assert((require("../examples/themes/fantasy_ornate").build(themes)))
	local V2 = require("./lib/native_engine").types.Vector2
	local expect = require("./native_sheet_parts_fixtures").expect
	local LONG = require("./native_sheet_parts_fixtures").LONG
	local noop = require("./native_sheet_parts_fixtures").noop
	local mount = require("./native_sheet_parts_fixtures").mount
	local function suite(title: string, body: (c: (name: string, run: (Verify.Context) -> (), id: string?) -> ()) -> ())
		local prefix = `native_sheet_parts::{title}::`
		verifyHarness:suite(title, function()
			body(function(name: string, run: (Verify.Context) -> (), id: string?)
				if id == "" then
					verifyHarness:case(name, run)
				else
					verifyHarness:case(name, { id = id or (prefix .. name), run = run })
				end
			end)
		end)
	end

	suite("native panels: the theme title plaque carries the surface title", function(c)
		local PLAQUE = assert(fantasy.assets).ornate_plaque.content
		local function plaque(root: Instance): ImageLabel
			for _, node in root:GetDescendants() do
				if node:IsA("ImageLabel") and node.Image == PLAQUE then
					return node
				end
			end
			error("missing plaque")
		end

		c("a titled Sheet paints its title in the plaque, and the header title steps aside", function()
			local w = mount({ title = "Filters" }, { theme = fantasy })
			local art = plaque(w.panel())
			expect(art.Visible):toBe(true)
			expect(w.get("PlaqueCaption", "TextLabel", art).Text):toBe("Filters")
			expect(w.panel():HasTag("facet-skin-caption")):toBe(true)
			expect(w.get("Title", "TextLabel").Visible):toBe(false)
			w.stop()
		end)

		c("a surface without a title draws no plaque", function()
			local w = overlay.new(function(UI, Host)
				return UI.Dialog "Plain" {
					isPresented = Compose.cell(true),
					onPresentedChange = noop,
					content = function(): Instance
						return Host.TextLabel "Line" { Text = "Body" }
					end,
				}
			end, { theme = fantasy })
			local panel = w.get("Panel", "Frame")
			local art = plaque(panel)
			expect(art.Visible):toBe(false)
			expect(Nodes.find(art, "PlaqueCaption")):toBeNil()
			expect(panel:HasTag("facet-skin-caption")):toBe(false)
			w.stop()
		end)

		c("the plaque grows around its title, centred on its edge, and never shrinks below its art", function()
			local w = mount({ title = "Filters" }, { theme = fantasy })
			local art, D2 = plaque(w.panel()), w.engine.types.UDim2
			expect(art.AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(art.Position):toBe(D2.new(0.5, 0, 0, 0))
			local caption = w.get("PlaqueCaption", "TextLabel", art)
			local insets = assert(caption:FindFirstChildWhichIsA("UIPadding"))
			local across = insets.PaddingLeft.Offset + insets.PaddingRight.Offset
			local down = insets.PaddingTop.Offset + insets.PaddingBottom.Offset
			expect(art.ScaleType):toBe(w.Enum.ScaleType.Slice)
			expect(insets.PaddingTop.Offset >= 13 and insets.PaddingBottom.Offset >= 15):toBe(true)
			w.poke(caption, "TextBounds", V2.new(300.4, 38))
			expect(art.Size):toBe(D2.fromOffset(301 + across, 38 + down))
			w.poke(caption, "TextBounds", V2.new(20, 10))
			expect(art.Size):toBe(D2.fromOffset(176, 40))
			w.stop()
		end)

		c(
			"a centered sheet opens at hug height when detents are omitted",
			function()
				for _, item in
					{
						{ name = "CenteredDefault", detents = nil, tall = false },
						{ name = "CenteredLarge", detents = typed<<{ SheetDetent }?>>({ "large" }), tall = true },
					}
				do
					local w = overlay.new(function(UI, Host)
						return UI.Sheet(item.name) {
							isPresented = Compose.cell(true),
							placement = "center",
							detents = item.detents,
							title = "Shop",
							content = function()
								return Host.TextLabel "Copy" { Text = LONG, TextWrapped = true }
							end,
						}
					end, { motionLevel = "none" })
					w.size(w.get("Modal", "Frame"), 1200, 800)
					w.advance(1 / 300, 2)
					local height = w.get("SheetPanel", "Frame").Size.Y.Offset
					expect(if item.tall then height > 650 else height < 650):toBe(true)
					w.stop()
				end
			end,
			"native_sheet_parts::native panels: the theme title plaque carries the surface title::a centered sheet opens at large height when detents are omitted"
		)

		c("a read-only Compose.formula for isPresented closes via onPresentedChange", function()
			local active = Compose.cell<<string?>>("shop")
			local presented = Compose.formula(function(use: Facet.Use)
				return use(active) == "shop"
			end)
			local w = overlay.new(function(UI, Host)
				return UI.Sheet "FormulaSheet" {
					isPresented = presented,
					onPresentedChange = function(open: boolean)
						if not open and active:peek() == "shop" then
							active:set(nil)
						end
					end,
					closeButton = true,
					title = "Shop",
					content = function()
						return Host.TextLabel "Copy" { Text = "Body" }
					end,
				}
			end, { motionLevel = "none" })
			expect(w.find("SheetPanel") ~= nil):toBe(true)
			Nodes.fire(w.get("Close", "TextButton").Activated)
			expect(active:peek()):toBeNil()
			w.stop()
		end)
	end)
end
