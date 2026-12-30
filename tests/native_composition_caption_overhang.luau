--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local make = require("./native_composition_fixtures").make
	local sized = require("./native_composition_fixtures").sized
	local actionRow = require("./native_composition_fixtures").actionRow
	local hud = require("./native_composition_layout_fixtures").hud
	local covered = require("./native_composition_layout_fixtures").covered

	it("drops the overhang of a caption that leaves the row or hides with its Button", function(_own, t)
		local root, engine, stop = actionRow({ captions = true })
		local T = engine.types
		local right = Nodes.as(root:FindFirstChild("BottomRight", true), "Frame")
		local caption =
			Nodes.as((Nodes.as(root:FindFirstChild("Pass", true), "TextButton")):FindFirstChild("Caption"), "TextLabel")
		caption.Parent = nil
		expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
		local shop = Nodes.as(root:FindFirstChild("Shop", true), "TextButton")
		shop.Visible = false
		expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
		local garage = Nodes.as(root:FindFirstChild("Garage", true), "TextButton")
		garage.Visible = false
		expect(garage.Visible):toBe(false)
		expect(right.Position.Y.Offset):toBe(0)
		stop()
	end)

	it("adds no room under a row whose own bottom padding already holds the captions", function(_own, t)
		local root, engine, stop = actionRow({ captions = true, padding = { bottom = "l" } })
		local T = engine.types
		expect((Nodes.as(root:FindFirstChild("BottomLeft", true), "Frame")).Position):toBe(T.UDim2.new(0, 0, 1, 0))
		expect((Nodes.as(root:FindFirstChild("BottomRight", true), "Frame")).Position):toBe(T.UDim2.new(1, 0, 1, 0))
		local caption =
			Nodes.as((Nodes.as(root:FindFirstChild("Shop", true), "TextButton")):FindFirstChild("Caption"), "TextLabel")
		expect(caption.AbsolutePosition.Y + caption.AbsoluteSize.Y <= 700):toBe(true)
		stop()
	end)

	it("puts the action zone at the bottom centre when portrait and the bottom right otherwise", function(_own, t)
		local engine, runtime, UI = make()
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local root: Frame
		runtime.mount(function()
			root = UI.Composition "Hud" {
				gap = 8,
				padding = 0,
				topbar = false,
				UI.Region "Status" { zone = "topLeft", rank = 2, UI.Text { text = "Level 4" } },
				UI.Region "Go" { zone = "action", rank = 1, UI.Button "Race" { label = "Race" } },
			}
			return root
		end, layer)
		sized(engine, Nodes.as(root:FindFirstChild("Race", true), "TextButton"), 160, 56)
		local go = Nodes.as(root:FindFirstChild("Go", true), "Frame")
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 390, 700)
		expect((Nodes.as(go.Parent, "Instance")).Name):toBe("Bottom")
		expect(go:GetAttribute("FacetForm")):toBe(1)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 844, 390)
		expect((Nodes.as(go.Parent, "Instance")).Name):toBe("BottomRight")
		expect(go:GetAttribute("FacetForm")):toBe(1)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 390, 700)
		expect((Nodes.as(go.Parent, "Instance")).Name):toBe("Bottom")
		runtime:dispose()
	end)

	it("counts the caption overhang when it fits the bottom row under the zone above", function(_own, t)
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local status: Declared = { zone = "topLeft", rank = 1, mayDrop = false, sizes = { { x = 100, y = 44 } } }
		local actions: Declared = {
			zone = "bottomLeft",
			rank = 2,
			mayDrop = false,
			sizes = { { x = 156, y = 44 }, { x = 44, y = 44 } },
			hangs = { 18, 0 },
		}
		local race: Declared = { zone = "bottomRight", rank = 1, mayDrop = false, sizes = { { x = 80, y = 44 } } }
		local forms, _, shift = resolver.resolve(390, 120, 8, { status, actions, race })
		expect(forms[2]):toBe(1)
		expect(shift.hang):toBe(18)
		forms, _, shift = resolver.resolve(390, 110, 8, { status, actions, race })
		expect(forms[2]):toBe(2)
		expect(shift.hang):toBe(0)
		actions.hangs = nil
		forms, _, shift = resolver.resolve(390, 110, 8, { status, actions, race })
		expect(forms[2]):toBe(1)
		expect(shift.hang):toBe(0)
		forms, _, shift = resolver.resolve(390, 110, 8, { status, race })
		expect(shift.hang):toBe(0)
		expect(shift.bottom):toBe(0)
	end)

	it("keeps a Callout in a region clear of the other regions, and its controls and theirs take a tap", function()
		local w = hud(true)
		w.settle()
		local panel, commands, pit = assert(w.find("CalloutPanel")), assert(w.find("Commands")), assert(w.find("Pit"))
		local anchor = assert(w.find("Garage"))
		expect(commands.AbsolutePosition.X):toBe(493)
		expect(panel.AbsolutePosition.X + panel.AbsoluteSize.X):toBe(commands.AbsolutePosition.X - 8)
		expect(panel.AbsolutePosition.Y > anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y):toBe(true)
		expect(panel.AbsolutePosition.Y + panel.AbsoluteSize.Y > commands.AbsolutePosition.Y):toBe(true)
		expect(panel.AbsolutePosition.X < anchor.AbsolutePosition.X + anchor.AbsoluteSize.X / 2):toBe(true)
		expect(covered(w.player, w.viewport)):toBe(0)
		for _, name in { "Skip", "back", "next", "Close" } do
			local inside = assert(w.find(name))
			expect(inside.AbsolutePosition.X >= panel.AbsolutePosition.X):toBe(true)
			expect(inside.AbsolutePosition.X + inside.AbsoluteSize.X <= panel.AbsolutePosition.X + panel.AbsoluteSize.X):toBe(
				true
			)
		end
		w.tap(pit.AbsolutePosition.X + 3, pit.AbsolutePosition.Y + pit.AbsoluteSize.Y / 2)
		expect(w.counts.pit):toBe(1)
		local next = assert(w.find("next"))
		w.tap(next.AbsolutePosition.X + next.AbsoluteSize.X / 2, next.AbsolutePosition.Y + next.AbsoluteSize.Y / 2)
		expect(w.counts.next):toBe(1)
		expect(w.counts.retired):toBe("action")
		expect(w.find("CalloutPanel")):toBe(nil)
		w.tap(pit.AbsolutePosition.X + 3, pit.AbsolutePosition.Y + pit.AbsoluteSize.Y / 2)
		expect(w.counts.pit):toBe(2)
		w.stop()
	end)

	it("suspends a Callout whose region is compact and shows it again from the mark of the region", function()
		local w = hud(true)
		w.viewport.X, w.viewport.Y = 390, 700
		w.settle()
		local tutorial = assert(w.find("Tutorial"))
		expect(tutorial:GetAttribute("FacetForm")):toBe(2)
		expect(w.find("CalloutPanel")):toBe(nil)
		local mark = assert(tutorial:FindFirstChild("Expand", true))
		assert(mark:IsA("GuiButton"))
		w.tap(mark.AbsolutePosition.X + mark.AbsoluteSize.X / 2, mark.AbsolutePosition.Y + mark.AbsoluteSize.Y / 2)
		local panel, anchor = assert(w.find("CalloutPanel")), assert(w.find("Garage"))
		expect(anchor:FindFirstAncestor("ExpandModal") ~= nil):toBe(true)
		expect(panel.AbsolutePosition.X >= 8):toBe(true)
		expect(panel.AbsolutePosition.X + panel.AbsoluteSize.X <= 382):toBe(true)
		expect(panel.AbsolutePosition.Y >= anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y):toBe(true)
		expect(covered(w.player, w.viewport)):toBe(0)
		local close = assert(w.find("Close"))
		w.tap(close.AbsolutePosition.X + close.AbsoluteSize.X / 2, close.AbsolutePosition.Y + close.AbsoluteSize.Y / 2)
		expect(w.counts.retired):toBe("dismissed")
		expect(w.find("CalloutPanel")):toBe(nil)
		w.viewport.X, w.viewport.Y = 749, 331
		w.settle()
		expect(tutorial:GetAttribute("FacetForm")):toBe(1)
		w.stop()
	end)

	it("reports a control that a Callout outside a Composition covers in part", function()
		local w = hud(false)
		w.settle()
		local panel, pit = assert(w.find("CalloutPanel")), assert(w.find("Pit"))
		expect(pit.AbsolutePosition.X < panel.AbsolutePosition.X + panel.AbsoluteSize.X):toBe(true)
		expect(covered(w.player, w.viewport)):toBe(1)
		w.stop()
	end)
end
