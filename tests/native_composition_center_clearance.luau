--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local Facet = require("../src")
	local make = require("./native_composition_fixtures").make
	local sized = require("./native_composition_fixtures").sized
	local scenario = Cases.bdd(it, "native_composition::Composition::")

	scenario("keeps a center region clear of a wider side zone that cannot give way", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local dock: Declared = { zone = "topRight", rank = 1, mayDrop = false, sizes = { { x = 270, y = 44 } } }
		local pill: Declared = {
			zone = "top",
			rank = 3,
			mayDrop = true,
			sizes = { { x = 120, y = 40 }, { x = 80, y = 30 } },
		}
		local forms = resolver.resolve(385, 700, 8, { dock, pill })
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(0)
		local fixed: Declared = { zone = "top", rank = 3, mayDrop = false, sizes = { { x = 80, y = 30 } } }
		local kept, _, shift = resolver.resolve(385, 700, 8, { dock, fixed })
		expect(kept[2]):toBe(1)
		expect(shift.leanTop < 0):toBe(true)
		local right = (385 - 80) / 2 + shift.leanTop + 80
		expect(right <= 385 - 270):toBe(true)
	end)

	scenario("puts the right top corner under the left one when the two cannot share the row", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local weapon: Declared = { zone = "topLeft", rank = 1, mayDrop = false, sizes = { { x = 250, y = 32 } } }
		local menus: Declared = { zone = "topRight", rank = 3, mayDrop = false, sizes = { { x = 207, y = 150 } } }
		local forms, _, shift, overflow = resolver.resolve(353, 700, 8, { weapon, menus })
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(1)
		expect(shift.lift[13]):toBe(40)
		expect(#overflow):toBe(0)
		local wide, _, loose = resolver.resolve(700, 400, 8, { weapon, menus })
		expect(wide[2]):toBe(1)
		expect(loose.lift[13] or 0):toBe(0)
		local short: Declared = {
			zone = "topRight",
			rank = 3,
			mayDrop = false,
			sizes = { { x = 207, y = 150 }, { x = 90, y = 44 } },
		}
		local stepped, _, level = resolver.resolve(353, 700, 8, { weapon, short })
		expect(stepped[2]):toBe(2)
		expect(level.lift[13] or 0):toBe(0)
		local status: Declared = { zone = "top", rank = 2, mayDrop = false, sizes = { { x = 160, y = 40 } } }
		local column: Declared = {
			zone = "topRight",
			rank = 3,
			mayDrop = false,
			sizes = { { x = 330, y = 44 }, { x = 121, y = 150 } },
		}
		local open = resolver.resolve(749, 323, 8, { weapon, status, column })
		expect(open[3]):toBe(2)
		local ring = { { left = 551, right = 749, reach = 197 } }
		local kept, _, moved, missed = resolver.resolve(749, 323, 8, { weapon, status, column }, nil, nil, nil, ring)
		expect(kept[1]):toBe(1)
		expect(kept[2]):toBe(1)
		expect(kept[3]):toBe(1)
		expect(moved.top):toBe(52)
		expect(moved.leanTop):toBe((160 - 749) / 2)
		expect(#missed):toBe(0)
		local panel: Declared = {
			zone = "topLeft",
			rank = 1,
			mayDrop = false,
			sizes = { { x = 221, y = 44 }, { x = 114, y = 84 } },
		}
		local stack: Declared = {
			zone = "topRight",
			rank = 2,
			mayDrop = false,
			sizes = { { x = 313, y = 52 }, { x = 133, y = 148 } },
		}
		local narrow, _, under, unfit = resolver.resolve(358, 812, 8, { panel, status, stack })
		expect(narrow[1]):toBe(2)
		expect(narrow[3]):toBe(2)
		expect(under.top):toBe(156)
		expect(#unfit):toBe(0)
		local pillar: Declared = { zone = "topRight", rank = 1, mayDrop = false, sizes = { { x = 200, y = 300 } } }
		local jump = { { left = 664, right = 736, reach = 132 } }
		local _, _, level = resolver.resolve(796, 342, 8, { pillar, status }, nil, nil, nil, jump)
		expect(level.top):toBe(0)
		local slab: Declared = {
			zone = "bottomRight",
			rank = 1,
			mayDrop = false,
			sizes = { { x = 560, y = 200 } },
		}
		local low: Declared = { zone = "bottom", rank = 1, mayDrop = false, sizes = { { x = 250, y = 60 } } }
		local phone = { { left = 0, right = 325, reach = 111 }, { left = 680, right = 752, reach = 132 } }
		local _, _, held, flagged = resolver.resolve(812, 358, 8, { slab, low }, nil, nil, nil, phone)
		expect(held.bottom):toBe(0)
		expect(#flagged > 0):toBe(true)
		local bar: Declared = { zone = "top", rank = 2, mayDrop = false, sizes = { { x = 300, y = 40 } } }
		local _, _, centered = resolver.resolve(749, 323, 8, { weapon, bar, column }, nil, nil, nil, ring)
		expect(centered.top):toBe(52)
		expect(centered.leanTop):toBe(0)
	end)

	scenario("backs a bare topbar readout, outlines bare text in other zones and honors plate = false", function()
		local engine, runtime, UI = make()
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local status: Frame
		local menu: Frame
		local stance: Frame
		local raw: Frame
		local lone: Frame
		runtime.mount(function()
			lone = UI.Region {
				Name = "Lone",
				zone = "topbar",
				rank = 5,
				UI.Text { text = "120" },
			}
			status = UI.Region {
				Name = "Status",
				zone = "topbar",
				rank = 1,
				UI.HStack "Full" { UI.Text { text = "100" } },
			}
			menu = UI.Region {
				Name = "Menu",
				zone = "topbar",
				rank = 2,
				trailing = true,
				UI.HStack "Row" { UI.Button { label = "Bag", onActivate = function() end } },
			}
			stance = UI.Region {
				Name = "Stance",
				zone = "left",
				rank = 3,
				UI.VStack "Column" { UI.Text { text = "STANDING" } },
			}
			raw = UI.Region {
				Name = "Raw",
				zone = "topbar",
				rank = 4,
				plate = false,
				UI.HStack "Plain" { UI.Text { text = "4:59" } },
			}
			return UI.Composition { gap = 8, padding = 0, status, menu, stance, raw, lone }
		end, layer)
		local readout = Nodes.as(status:FindFirstChild("Readout", true), "Frame")
		expect(readout ~= nil):toBeTrueWith("the bare readout has no plate stack")
		expect(assert(readout):HasTag("facet-panel")):toBeTrueWith("the plate stack has no panel surface")
		expect(menu:FindFirstChild("Readout", true)):toBe(nil)
		expect(lone:FindFirstChild("Readout", true) ~= nil):toBeTrueWith("a Region of one bare Text has no plate")
		expect(raw:FindFirstChild("Readout", true)):toBe(nil)
		local label = assert(stance:FindFirstChildWhichIsA("TextLabel", true))
		expect(label:HasTag("facet-over-world")):toBeTrueWith("bare text has no over-world tag")
		local plain = assert(raw:FindFirstChildWhichIsA("TextLabel", true))
		expect(plain:HasTag("facet-over-world")):toBe(false)
	end)

	scenario("recovers from option mistakes in a live build and rejects them in a strict build", function()
		local notes: { unknown } = {}
		local engine, runtime, UI = make({
			strictBuild = false,
			onError = function(failure: unknown)
				table.insert(notes, failure)
			end,
		})
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local text: TextLabel
		local stack: Frame
		local region: Frame
		local shown = Facet.Compose.cell(true)
		runtime.mount(function()
			text = Nodes.as(UI.Text { text = "Pot", maxHeight = 120 }, "TextLabel")
			stack = Nodes.named(UI.VStack "Seat", {
				surface = function()
					return "panel"
				end,
				UI.Text { text = "Dex" },
			})
			region = UI.Region {
				Name = "Car",
				zone = "topLeft",
				rank = 1,
				Facet.Compose.show(shown, function()
					return UI.HStack "Full" { surface = "panel", UI.Text { text = "Comet" } }
				end),
			}
			return UI.Composition { region, UI.Region { Name = "Pot", zone = "top", rank = 2, text } }
		end, layer)
		expect(text.ClassName):toBe("TextLabel")
		expect(text:GetAttribute("FacetError")):toBe(nil)
		expect(stack:GetAttribute("FacetError")):toBe(nil)
		expect(stack:HasTag("facet-panel")):toBe(true)
		expect(region:GetAttribute("FacetError")):toBe(nil)
		expect(region:FindFirstChild("Full", true) ~= nil):toBe(true)
		expect(#notes):toBe(3)
		local _, strictRuntime, strict = make()
		local strictLayer = engine.new("ScreenGui")
		strictLayer.Parent = engine.new("Folder")
		expect(function()
			strictRuntime.mount(function()
				return strict.Text { text = "Pot", maxHeight = 120 }
			end, strictLayer)
		end):toThrow("unknown option 'maxHeight'")
	end)

	scenario("keeps a hugging row form on one line and lets a row form with a width wrap", function()
		local engine, runtime, UI = make()
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local wide: Frame
		local narrow: Frame
		runtime.mount(function()
			wide = UI.HStack "Wide" { wrap = true, UI.Text { text = "Hoe" }, UI.Text { text = "Can" } }
			narrow = UI.HStack "Narrow" {
				width = 120,
				wrap = true,
				UI.Text { text = "Hoe" },
				UI.Text { text = "Can" },
			}
			return UI.Composition {
				UI.Region { Name = "Hotbar", zone = "bottom", rank = 1, wide, narrow },
			}
		end, layer)
		expect(assert(wide:FindFirstChildWhichIsA("UIListLayout")).Wraps):toBe(false)
		expect(assert(narrow:FindFirstChildWhichIsA("UIListLayout")).Wraps):toBe(true)
	end)

	scenario("reaches past the touch padding of the Screen that holds it", function()
		local engine, runtime, UI = make()
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local hud: Frame
		local screen: Frame
		runtime.mount(function()
			hud = UI.Composition "HUD" {
				UI.Region {
					Name = "Status",
					zone = "topLeft",
					rank = 1,
					UI.HStack "Full" { UI.Text { text = "100" } },
				},
			}
			screen = UI.Screen "Root" { hud }
			return screen
		end, layer)
		expect(screen:GetAttribute("FacetTouchClearance")):toBe(0)
		expect(hud.Size.Y.Scale):toBe(1)
		expect(hud.Size.Y.Offset):toBe(0)
		screen:SetAttribute("FacetTouchClearance", 120)
		expect(hud.Size.Y.Offset):toBe(120)
		screen:SetAttribute("FacetTouchClearance", 0)
		expect(hud.Size.Y.Offset):toBe(0)
	end)

	scenario("steps a lower-rank side region down before a center region that its row squeezes", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local function wide(x: number, y: number)
			return { x = x, y = y }
		end
		local bar: Declared = { zone = "top", rank = 1, mayDrop = false, sizes = { wide(200, 90), wide(170, 80) } }
		local radio: Declared = { zone = "topLeft", rank = 3, mayDrop = true, sizes = { wide(120, 50), wide(60, 50) } }
		local forms = resolver.resolve(390, 800, 8, { bar, radio })
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(2)
		local score: Declared = { zone = "topLeft", rank = 1, mayDrop = false, sizes = { wide(120, 50) } }
		local tip: Declared = { zone = "top", rank = 2, mayDrop = true, sizes = { wide(200, 90), wide(120, 60) } }
		forms = resolver.resolve(390, 800, 8, { tip, score })
		expect(forms[1]):toBe(2)
		expect(forms[2]):toBe(1)
		local banner: Declared = { zone = "top", rank = 1, mayDrop = false, sizes = { wide(500, 90) } }
		forms = resolver.resolve(390, 800, 8, { banner, radio })
		expect(forms[2]):toBe(1)
	end)

	scenario("lets a center-lane zone use the full width when both side zones of its row are empty", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local function wide(x: number, y: number)
			return { x = x, y = y }
		end
		local bar: Declared = { zone = "bottom", rank = 3, mayDrop = false, sizes = { wide(361, 46) } }
		local forms, _, shift, overflow = resolver.resolve(369, 687, 8, { bar })
		expect(forms[1]):toBe(1)
		expect(#overflow):toBe(0)
		expect(shift.bottom):toBe(0)
		local corner: Declared = { zone = "bottomRight", rank = 1, mayDrop = false, sizes = { wide(60, 60) } }
		forms, _, shift, overflow = resolver.resolve(369, 687, 8, { bar, corner })
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(1)
		expect(shift.bottom):toBe(68)
		expect(#overflow):toBe(0)
		local chip: Declared = { zone = "bottomLeft", rank = 4, mayDrop = true, sizes = { wide(60, 60) } }
		forms, _, shift, overflow = resolver.resolve(369, 687, 8, { bar, chip })
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(0)
		expect(shift.bottom):toBe(0)
		expect(#overflow):toBe(0)

		local declared: { Declared } = {
			bar,
			{
				zone = "bottom",
				rank = 2,
				mayDrop = false,
				sizes = { wide(1256, 73), wide(375, 50), wide(244, 73) },
			},
			{
				zone = "center",
				rank = 1,
				mayDrop = false,
				sizes = { wide(560, 140), wide(300, 140) },
			},
			{ zone = "topLeft", rank = 2, mayDrop = false, sizes = { wide(52, 52) } },
			{ zone = "topLeft", rank = 1, mayDrop = false, sizes = { wide(100, 39) } },
			{
				zone = "topRight",
				rank = 2,
				mayDrop = true,
				sizes = { wide(96, 96), wide(60, 60) },
			},
			{ zone = "topbar", rank = 1, mayDrop = false, sizes = { wide(0, 0) } },
		}
		forms, _, shift, overflow = resolver.resolve(369, 687, 8, declared, { x = 221, y = 44 })
		expect(#overflow):toBe(0)
		expect(shift.bottom):toBe(0)
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(3)
		expect(forms[3] > 0):toBe(true)
	end)

	scenario("lays the top and bottom zones out side by side and wraps a region only when the row is full", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local function wide(x: number, y: number)
			return { x = x, y = y }
		end
		local planet: Declared = { zone = "top", rank = 1, mayDrop = false, sizes = { wide(230, 60), wide(110, 30) } }
		local order: Declared = { zone = "top", rank = 3, mayDrop = true, sizes = { wide(240, 60), wide(120, 30) } }
		local wallet: Declared = { zone = "topLeft", rank = 1, mayDrop = false, sizes = { wide(150, 90) } }
		local menu: Declared = { zone = "topRight", rank = 2, mayDrop = false, sizes = { wide(44, 44) } }
		local forms, _, _, overflow, rows = resolver.resolve(1280, 720, 8, { planet, order, wallet, menu })
		expect(rows.top):toBe(478)
		expect(rows.bottom):toBe(0)
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(1)
		expect(#overflow):toBe(0)
		local _, _, _, _, narrow = resolver.resolve(400, 900, 8, { planet, order })
		expect(narrow.top):toBe(240)
		local view: Declared = { zone = "center", rank = 2, mayDrop = false, sizes = { wide(300, 200) } }
		forms = resolver.resolve(1280, 400, 8, { planet, order, wallet, menu, view })
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(1)
		local hint: Declared = { zone = "bottom", rank = 4, mayDrop = true, sizes = { wide(300, 24) } }
		local notice: Declared = { zone = "bottom", rank = 5, mayDrop = true, sizes = { wide(200, 40) } }
		local _, _, _, _, bottom = resolver.resolve(1280, 720, 8, { hint, notice })
		expect(bottom.bottom):toBe(508)

		local engine, runtime, UI = make()
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local root: Frame
		runtime.mount(function()
			local Host = Facet.host(runtime)
			root = UI.Composition {
				gap = 8,
				padding = 0,
				topbar = false,
				UI.Region { Name = "Planet", zone = "top", rank = 1, Host.Frame { Name = "PlanetFull" } },
				UI.Region { Name = "Duel", zone = "top", rank = 2, Host.Frame { Name = "DuelFull" } },
				UI.Region { Name = "Order", zone = "top", rank = 3, Host.Frame { Name = "OrderFull" } },
				UI.Region { Name = "Wallet", zone = "topLeft", rank = 1, Host.Frame { Name = "WalletFull" } },
			}
			return root
		end, layer)
		sized(engine, Nodes.as(root:FindFirstChild("PlanetFull", true), "Frame"), 230, 60)
		sized(engine, Nodes.as(root:FindFirstChild("OrderFull", true), "Frame"), 240, 60)
		sized(engine, Nodes.as(root:FindFirstChild("WalletFull", true), "Frame"), 150, 90)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1280, 720)
		local top = Nodes.as(root:FindFirstChild("Top", true), "Frame")
		local list = Nodes.as(top:FindFirstChildWhichIsA("UIListLayout"), "UIListLayout")
		local T = engine.types
		expect(list.FillDirection):toBe(T.Enum.FillDirection.Horizontal)
		expect(list.Wraps):toBe(true)
		expect(top.Size):toBe(T.UDim2.fromOffset(478, 60))
		expect(top.AutomaticSize):toBe(T.Enum.AutomaticSize.Y)
		local duel = Nodes.as(top:FindFirstChild("Duel"), "Frame")
		expect(duel.Visible):toBe(false)
		expect((Nodes.as(top:FindFirstChild("Planet"), "Frame")).Visible):toBe(true)
		sized(engine, Nodes.as(root:FindFirstChild("DuelFull", true), "Frame"), 100, 40)
		expect(duel.Visible):toBe(true)
		sized(engine, Nodes.as(root:FindFirstChild("DuelFull", true), "Frame"), 0, 0)
		expect(duel.Visible):toBe(false)
		local left = Nodes.as(root:FindFirstChild("TopLeft", true), "Frame")
		local column = Nodes.as(left:FindFirstChildWhichIsA("UIListLayout"), "UIListLayout")
		expect(column.FillDirection):toBe(T.Enum.FillDirection.Vertical)
		expect(column.Wraps):toBe(false)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 600, 900)
		expect(top.Size):toBe(T.UDim2.fromOffset(240, 0))
		runtime:dispose()
	end)
end
