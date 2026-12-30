--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local ComposeCore = require("../src/vendor/compose/src/core")
	type ReadOnlyValue<T> = ComposeCore.ReadOnlyValue<T>
	type Use = <T>(ReadOnlyValue<T>) -> T
	local screens = require("../examples/virtual_monitors/screens")
	local theme = require("../examples/virtual_monitors/theme")
	local find = require("./native_virtual_monitors_fixtures").find
	local rule = require("./native_virtual_monitors_fixtures").rule
	local withScreens = require("./native_virtual_monitors_fixtures").withScreens
	local case = Cases.harness(verifyHarness, "native_virtual_monitors::native virtual monitors::")

	case("NVM-16 permits only the active presentation to publish native scrolling", function()
		withScreens(function(world)
			local model, types = world.model, world.types
			local spatial = Nodes.as(find(world.Discover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(spatial, "AbsoluteWindowSize", types.Vector2.new(820, 260))
			spatial.CanvasPosition = types.Vector2.new(0, 800)
			local views = screens.create(
				require("../src"),
				world.runtime,
				{ model = model, types = types, spatial = false, motionLevel = "none" }
			)
			local stop, desktop = Nodes.mount(world.runtime, views.Discover, world.target, "Frame")
			local flat = Nodes.as(find(desktop, "Games"), "ScrollingFrame")
			world.engine.environment.poke(flat, "AbsoluteWindowSize", types.Vector2.new(600, 400))
			flat.CanvasPosition = types.Vector2.new(0, 120)
			Verify.expect((model.discoveryScroll:peek())):toBe(800)
			model.mode:set("Screen")
			spatial.CanvasPosition = types.Vector2.new(0, 160)
			Verify.expect((model.discoveryScroll:peek())):toBe(800)
			flat.CanvasPosition = types.Vector2.new(0, 400)
			Verify.expect((model.discoveryScroll:peek())):toBe(400)
			stop()
		end, { spatial = true })
	end)

	case("NVM-Accent swaps the native accent paint from the Accent picker and the quick accent menu", function()
		withScreens(function(world)
			local model, types = world.model, world.types
			local package = theme.create(Facet, "Avatar")
			local sheet: StyleSheet
			local stop = world.runtime.mount(function()
				sheet = Facet.themes.createStyleSheet(world.runtime, package, {
					types = types,
					motionLevel = "none",
					theme = function(use: Use): string
						return theme.paletteName(use(model.palette), use(model.dark))
					end,
				})
				return sheet
			end, world.target)
			local function expectAccent(id: string, dark: boolean)
				for _, entry in theme.ACCENTS do
					if entry.id == id then
						local value = if dark then entry.dark else entry.light
						local expected = types.Color3.new(value.r, value.g, value.b)
						Verify.expect(rule(sheet, ".facet-accent").BackgroundColor3):toBe(expected)
						Verify.expect(rule(sheet, ".facet-selected").BackgroundColor3):toBe(expected)
						Verify.expect(rule(sheet, ".facet-toggle-on").BackgroundColor3):toBe(expected)
					end
				end
			end
			local avatar = world.Avatar
			Verify.expect(Nodes.as(find(avatar, "PaletteLabel"), "TextLabel").Text):toBe("Accent")
			for _, dark in { true, false } do
				model.dark:set(dark)
				model.palette:set("sage")
				expectAccent("sage", dark)
				Nodes.fire(Nodes.as(find(assert(find(avatar, "Palette")), "clay"), "TextButton").Activated)
				Verify.expect((model.palette:peek())):toBe("clay")
				expectAccent("clay", dark)
				model.palette:set("iris")
				expectAccent("iris", dark)
			end
			model.hatTint:set({ 46, 52, 64 })
			model.palette:set("clay")
			Verify.expect(model.hatTint:peek()[1]):toBe(46)
			Nodes.fire(Nodes.as(find(avatar, "Summary"), "TextButton").Activated)
			local fact = Nodes.as(find(world.target, "SummaryPalette"), "Frame")
			Verify.expect(Nodes.as(find(fact, "Label"), "TextLabel").Text):toBe("Accent")
			Verify.expect(Nodes.as(find(fact, "Value"), "TextLabel").Text):toBe("Clay")
			Nodes.fire(Nodes.as(find(world.target, "Done"), "TextButton").Activated)
			model.resetAvatarPresented:set(true)
			Nodes.fire(Nodes.as(find(world.target, "reset"), "TextButton").Activated)
			Verify.expect((model.palette:peek())):toBe("sage")
			expectAccent("sage", false)
			Nodes.fire(Nodes.as(find(assert(find(avatar, "QuickPalette")), "Launcher"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(assert(find(world.target, "RadialPanel")), "iris"), "TextButton").Activated)
			Verify.expect((model.palette:peek())):toBe("iris")
			expectAccent("iris", false)
			stop()
		end)
	end)
end
