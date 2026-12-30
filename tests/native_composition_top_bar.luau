--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local Facet = require("../src")
	local Compose = require("./native_composition_fixtures").Compose
	local make = require("./native_composition_fixtures").make
	local sized = require("./native_composition_fixtures").sized
	local parentOf = require("./native_composition_fixtures").parentOf
	local slotOf = require("./native_composition_fixtures").slotOf
	type Topbar = boolean | typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
	local scenario = Cases.bdd(it, "native_composition::Composition::")

	scenario("keeps a leading top bar region beside the engine buttons while a later region lands", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local gear: Declared = { zone = "topbar", rank = 1, mayDrop = false, sizes = { { x = 44, y = 44 } } }
		local info: Declared = {
			zone = "topbar",
			rank = 1,
			mayDrop = false,
			sizes = { { x = 240, y = 33 }, { x = 187, y = 24 } },
		}
		local forms, landed = resolver.resolve(327, 628, 8, { gear, info }, { x = 195, y = 58 })
		expect(landed[1]):toBe(false)
		expect(landed[2]):toBe(true)
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(1)
		forms, landed = resolver.resolve(673, 290, 8, { gear, info }, { x = 541, y = 58 })
		expect(landed[2]):toBe(false)
		expect(forms[2]):toBe(1)

		local engine, runtime, UI, gui = make()
		local T = engine.types
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local lead: Frame
		local middle: Frame
		local trail: Frame
		runtime.mount(function()
			local Host = Facet.host(runtime)
			lead = UI.Region {
				Name = "Gear",
				zone = "topbar",
				rank = 1,
				leading = true,
				Host.Frame { Name = "GearFull" },
			}
			middle = UI.Region { Name = "Info", zone = "topbar", rank = 1, Host.Frame { Name = "InfoFull" } }
			trail = UI.Region {
				Name = "Menu",
				zone = "topbar",
				rank = 1,
				trailing = true,
				Host.Frame { Name = "MenuFull" },
			}
			return UI.Composition { gap = 8, padding = 0, lead, middle, trail }
		end, layer)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
		expect(parentOf(lead).Name):toBe("Leading")
		expect(parentOf(middle).Name):toBe("Middle")
		expect(parentOf(trail).Name):toBe("Trailing")
		expect(parentOf(parentOf(lead))):toBe(parentOf(parentOf(middle)))
		expect(parentOf(parentOf(trail))):toBe(parentOf(parentOf(middle)))
		expect(slotOf(trail).LayoutOrder > slotOf(middle).LayoutOrder):toBe(true)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(0, 0, 0, 0))
		expect(parentOf(middle).Name):toBe("Landed")
		expect(parentOf(parentOf(middle)).Name):toBe("Top")
		expect(parentOf(trail).Name):toBe("LandedTrailing")
		expect(parentOf(parentOf(trail)).Name):toBe("TopRight")
		expect(slotOf(trail).LayoutOrder):toBe(0)
		expect(parentOf(lead).Name):toBe("LandedLeading")
		expect(parentOf(parentOf(lead)).Name):toBe("TopLeft")
		runtime:dispose()
	end)

	scenario("counts the gap beside an empty strip lane when it fits top bar regions", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local wallet: Declared = {
			zone = "topbar",
			rank = 2,
			mayDrop = false,
			leading = true,
			sizes = { { x = 44, y = 44 } },
		}
		local menu: Declared = {
			zone = "topbar",
			rank = 1,
			mayDrop = false,
			trailing = true,
			sizes = { { x = 44, y = 44 } },
		}
		local _, landed = resolver.resolve(673, 290, 8, { wallet, menu }, { x = 100, y = 44 })
		expect(landed[1]):toBe(false)
		expect(landed[2]):toBe(false)
		_, landed = resolver.resolve(673, 290, 8, { wallet, menu }, { x = 100, y = 44, lanes = 3 })
		expect(landed[1]):toBe(true)
		expect(landed[2]):toBe(false)
		_, landed = resolver.resolve(673, 290, 8, { wallet, menu }, { x = 104, y = 44, lanes = 3 })
		expect(landed[1]):toBe(false)
		expect(landed[2]):toBe(false)
	end)

	scenario("ends the top bar strip at the composition's own edge padding", function()
		local cases: { { padding: Facet.Padding, right: number } } = {
			{ padding = 16, right = 16 },
			{ padding = 0, right = 8 },
			{ padding = { top = 4, right = 24 }, right = 24 },
			{ padding = { left = 30 }, right = 8 },
		}
		for _, case in cases do
			local engine, runtime, UI, gui = make()
			local T = engine.types
			local layer = engine.new("ScreenGui")
			layer.Parent = engine.new("Folder")
			local menu: Frame
			runtime.mount(function()
				local Host = Facet.host(runtime)
				menu = UI.Region {
					Name = "Menu",
					zone = "topbar",
					rank = 1,
					trailing = true,
					Host.Frame { Name = "MenuFull" },
				}
				return UI.Composition { gap = 8, padding = case.padding, menu }
			end, layer)
			engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
			local strip = assert(menu:FindFirstAncestorWhichIsA("ScreenGui"))
			expect(strip.Name):toBe("CompositionTopbar")
			local topbar = assert(strip:FindFirstChild("Topbar"))
			local row = assert(topbar:FindFirstChildWhichIsA("UIPadding"))
			expect(row.PaddingLeft):toBe(T.UDim.new(0, 8))
			expect(row.PaddingRight):toBe(T.UDim.new(0, case.right))
			sized(engine, Nodes.as(menu:FindFirstChild("MenuFull", true), "Frame"), 40, 40)
			sized(engine, Nodes.as(layer:FindFirstChild("Zones", true), "Frame"), 844, 330)
			sized(engine, strip, 56 + case.right, 58)
			expect(parentOf(menu).Name):toBe("Trailing")
			sized(engine, strip, 55 + case.right, 58)
			expect(parentOf(menu).Name):toBe("LandedTrailing")
			runtime:dispose()
		end
	end)

	scenario("hides a landing frame until a top bar region lands in it", function()
		local engine, runtime, UI, gui = make()
		local T = engine.types
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local menu: Frame
		runtime.mount(function()
			local Host = Facet.host(runtime)
			menu = UI.Region {
				Name = "Menu",
				zone = "topbar",
				rank = 1,
				trailing = true,
				Host.Frame { Name = "MenuFull" },
			}
			return UI.Composition { gap = 8, padding = 0, menu }
		end, layer)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
		local strip = assert(menu:FindFirstAncestorWhichIsA("ScreenGui"))
		sized(engine, Nodes.as(menu:FindFirstChild("MenuFull", true), "Frame"), 40, 40)
		sized(engine, Nodes.as(layer:FindFirstChild("Zones", true), "Frame"), 844, 330)
		sized(engine, strip, 64, 58)
		local landing = assert(layer:FindFirstChild("LandedTrailing", true))
		assert(landing:IsA("GuiObject"))
		expect(parentOf(menu).Name):toBe("Trailing")
		expect(landing.Visible):toBe(false)
		sized(engine, strip, 63, 58)
		expect(parentOf(menu).Name):toBe("LandedTrailing")
		expect(landing.Visible):toBe(true)
		runtime:dispose()
	end)

	scenario("lands a top bar region whole before it collapses to its mark", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local status: Declared = {
			zone = "topbar",
			rank = 1,
			mayDrop = false,
			leading = true,
			sizes = { { x = 157, y = 36 }, { x = 85, y = 36 } },
		}
		local menu: Declared = {
			zone = "topbar",
			rank = 2,
			mayDrop = true,
			trailing = true,
			collapses = true,
			sizes = { { x = 96, y = 44 }, { x = 28, y = 20 } },
		}
		local wall: Declared = { zone = "topRight", rank = 1, mayDrop = false, sizes = { { x = 380, y = 690 } } }
		local forms, landed = resolver.resolve(800, 700, 8, { status, menu }, { x = 400, y = 44, lanes = 3 })
		expect(forms[2]):toBe(1)
		expect(landed[2]):toBe(false)
		forms, landed = resolver.resolve(400, 700, 8, { status, menu }, { x = 229, y = 44, lanes = 3 })
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(1)
		expect(landed[2]):toBe(true)
		forms, landed = resolver.resolve(400, 700, 8, { status, menu, wall }, { x = 229, y = 44, lanes = 3 })
		expect(forms[2]):toBe(2)
		expect(landed[2]):toBe(false)
		forms = resolver.resolve(400, 700, 8, { status, menu, wall }, { x = 170, y = 44, lanes = 3 })
		expect(forms[2]):toBe(0)
	end)

	scenario("opens an overlay from a top bar region in the composition's ScreenGui", function()
		local engine, runtime, UI, gui = make()
		local T = engine.types
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local open = Compose.cell(false)
		runtime.mount(function()
			local Host = Facet.host(runtime)
			return UI.Composition {
				gap = 8,
				padding = 0,
				UI.Region {
					Name = "Gear",
					zone = "topbar",
					rank = 1,
					leading = true,
					UI.Popover "Options" {
						isPresented = open,
						trigger = UI.Button "Gear" { label = "Options" },
						content = function()
							return Host.Frame { Name = "OptionsPanel" }
						end,
					},
				},
			}
		end, layer)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
		open:set(true)
		local panel = Nodes.as(layer:FindFirstChild("OptionsPanel", true), "Frame")
		expect(panel ~= nil):toBe(true)
		expect(panel:FindFirstAncestorWhichIsA("ScreenGui")):toBe(layer)
		runtime:dispose()
	end)

	scenario("hides its top bar strip while the composition or one of its ancestors is hidden", function()
		local engine, runtime, UI, gui = make()
		local T = engine.types
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local page = engine.new("Frame")
		page.Parent = layer
		local root: Frame
		local wallet: Frame
		runtime.mount(function()
			local Host = Facet.host(runtime)
			wallet = UI.Region {
				Name = "Wallet",
				zone = "topbar",
				rank = 1,
				Host.Frame { Name = "WalletFull" },
			}
			root = UI.Composition { gap = 8, padding = 0, wallet }
			return root
		end, page)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
		local strip = assert(wallet:FindFirstAncestorWhichIsA("ScreenGui"))
		expect(strip.Name):toBe("CompositionTopbar")
		expect(strip.Enabled):toBe(true)
		page.Visible = false
		expect(strip.Enabled):toBe(false)
		page.Visible = true
		expect(strip.Enabled):toBe(true)
		root.Visible = false
		expect(strip.Enabled):toBe(false)
		root.Visible = true
		expect(strip.Enabled):toBe(true)
		layer.Enabled = false
		expect(strip.Enabled):toBe(false)
		layer.Enabled = true
		expect(strip.Enabled):toBe(true)
		local closed = engine.new("Frame")
		closed.Visible = false
		closed.Parent = layer
		page.Parent = closed
		expect(strip.Enabled):toBe(false)
		expect(wallet:FindFirstAncestorWhichIsA("ScreenGui")):toBe(strip)
		page.Parent = layer
		expect(strip.Enabled):toBe(true)
		closed.Visible = true
		closed.Visible = false
		expect(strip.Enabled):toBe(true)
		runtime:dispose()
	end)

	scenario("slides a side zone clear of its corner zone and lifts only the zones over a touch area", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local function wide(x: number, y: number)
			return { x = x, y = y }
		end
		local coins: Declared = { zone = "topRight", rank = 2, mayDrop = false, sizes = { wide(72, 40) } }
		local menu: Declared = { zone = "right", rank = 1, mayDrop = false, sizes = { wide(98, 96) } }
		local forms, _, shift, overflow = resolver.resolve(733, 400, 8, { coins, menu })
		expect(#overflow):toBe(0)
		expect(shift.lift[14] or 0):toBe(0)
		forms, _, shift, overflow = resolver.resolve(733, 175, 8, { coins, menu })
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(1)
		expect(#overflow):toBe(0)
		expect((175 - 96) / 2 + shift.lift[14]):toBe(48)
		forms, _, shift, overflow = resolver.resolve(733, 140, 8, { coins, menu })
		expect(#overflow):toBe(2)
		local chat: Declared = { zone = "bottomLeft", rank = 1, mayDrop = false, sizes = { wide(160, 40) } }
		local prompt: Declared = { zone = "bottomRight", rank = 1, mayDrop = false, sizes = { wide(120, 48) } }
		local stick = { left = 0, right = 300, reach = 111 }
		local jump = { left = 609, right = 681, reach = 132 }
		forms, _, shift, overflow = resolver.resolve(733, 307, 8, { coins, menu, chat }, nil, nil, nil, { stick, jump })
		expect(#overflow):toBe(0)
		expect(shift.lift[7]):toBe(-111)
		local menuTop = (307 - 96) / 2 + shift.lift[14]
		expect(menuTop >= 48):toBe(true)
		expect(menuTop + 96 <= 307 - 132):toBe(true)
		forms, _, shift, overflow = resolver.resolve(733, 307, 8, { chat, prompt }, nil, nil, nil, { stick })
		expect(#overflow):toBe(0)
		expect(shift.lift[7]):toBe(-111)
		expect(shift.lift[15]):toBe(0)
		forms, _, shift = resolver.resolve(733, 307, 8, { chat, prompt }, nil, nil, nil, { stick, jump })
		expect(shift.lift[15]):toBe(-132)
	end)

	scenario(
		"keeps the reviewed touch-floor cases: center band, center-lane neighbors, top rows and empty corners",
		function()
			local resolver = require("../src/ui/composition_resolve")
			type Declared = resolver.Declared
			local function zone(name: resolver.Zone, x: number, y: number): Declared
				return { zone = name, rank = 1, mayDrop = false, sizes = { { x = x, y = y } } }
			end
			local function controls(width: number): { resolver.Area }
				return {
					{ left = 0, right = width * 0.4, reach = 111 },
					{ left = width - 132, right = width - 60, reach = 132 },
				}
			end
			local _, _, shift, overflow =
				resolver.resolve(790, 340, 8, { zone("center", 200, 120) }, nil, nil, nil, controls(790))
			expect(#overflow):toBe(0)
			expect((340 - 120) / 2 + shift.lift[10] + 120 <= 340 - 132):toBe(true)
			_, _, _, overflow = resolver.resolve(
				790,
				340,
				8,
				{ zone("left", 98, 60), zone("bottom", 600, 40) },
				nil,
				nil,
				nil,
				controls(790)
			)
			expect(#overflow):toBe(0)
			_, _, _, overflow = resolver.resolve(
				790,
				340,
				8,
				{ zone("right", 98, 60), zone("bottom", 700, 40) },
				nil,
				nil,
				nil,
				controls(790)
			)
			expect(#overflow):toBe(0)
			_, _, _, overflow =
				resolver.resolve(921, 292, 8, { zone("topRight", 332, 162) }, nil, nil, nil, controls(921))
			expect(#overflow):toBe(1)
			_, _, _, overflow =
				resolver.resolve(921, 292, 8, { zone("topRight", 332, 150) }, nil, nil, nil, controls(921))
			expect(#overflow):toBe(0)
			_, _, shift = resolver.resolve(790, 340, 8, { zone("topLeft", 98, 40) }, nil, nil, nil, controls(790))
			expect(shift.lift[7]):toBe(-111)
			expect(shift.lift[15]):toBe(0)
			local top: Declared = { zone = "top", rank = 3, mayDrop = false, sizes = { { x = 250, y = 220 } } }
			local side: Declared = { zone = "left", rank = 2, mayDrop = false, sizes = { { x = 394, y = 168 } } }
			local lower: Declared = {
				zone = "bottom",
				rank = 2,
				mayDrop = false,
				sizes = { { x = 333, y = 245 }, { x = 199, y = 171 } },
			}
			local forms = resolver.resolve(350, 541, 8, { top, side, lower })
			expect(forms[3] > 0):toBe(true)
			_, _, _, overflow = resolver.resolve(
				500,
				300,
				8,
				{ zone("topLeft", 150, 100), zone("topRight", 150, 100), zone("top", 300, 120) },
				nil,
				nil,
				nil,
				{ { left = 0, right = 250, reach = 150 }, { left = 400, right = 500, reach = 150 } }
			)
			expect(#overflow > 0):toBe(true)
			local corner = { { left = 700, right = 790, reach = 90 } }
			_, _, shift = resolver.resolve(790, 340, 8, { zone("topLeft", 98, 40) }, nil, nil, nil, corner)
			expect(shift.lift[15]):toBe(-90)
		end
	)
end
