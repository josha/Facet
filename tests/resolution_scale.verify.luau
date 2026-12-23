--!strict

local Verify = require("@verify/src/core")
local Facet = require("../src")

local function theme(): Facet.ThemePackage
	local definition: Facet.ThemeDefinition = {
		identity = { id = "resolution-test", displayName = "Resolution Test" },
		metrics = { typography = { caption = { size = 10 } } },
		chrome = {
			panel = {
				kind = "layered",
				contentInsets = { top = 12 },
				layers = { { kind = "plaque", size = { w = 160, h = 40 }, overhang = 8 } },
			},
		},
	}
	local package, report = Facet.themes.define(definition)
	assert(package ~= nil and report.ok)
	return package
end

local function unchecked<T>(value: unknown): T
	return value :: T
end

return function(harness: Verify.Harness)
	harness:case("an extra table inside colors names its place beside colors", {
		id = "theme-define-extra-inside-colors",
		run = function()
			local written: unknown = {
				identity = { id = "extra-placement-test", displayName = "Extra Placement Test" },
				style = {
					defaultTheme = "Dark",
					themes = {
						{
							name = "Dark",
							colors = {
								accent = { r = 0, g = 0.8, b = 1 },
								extra = { control = { r = 0.1, g = 0.1, b = 0.2 } },
							},
						},
					},
				},
			}
			local definition = unchecked<<Facet.ThemeDefinition>>(written)
			local package, report = Facet.themes.define(definition)
			Verify.expect(package == nil):toBe(true)
			local message: string? = nil
			for _, entry in report.errors do
				if entry.field == "colors.extra" then
					message = entry.message
				end
			end
			Verify.expect(message):toBe("'extra' belongs beside 'colors' in the palette, not inside 'colors'")
		end,
	})
	harness:case("resolution scale follows the short display edge without shrinking compact UI", {
		id = "resolution-scale-display-room",
		run = function()
			for _, size in { { 390, 844 }, { 844, 390 }, { 1024, 1366 }, { 1920, 1080 }, { 3440, 1080 } } do
				Verify.expect(Facet.adaptive.resolutionScale(size[1], size[2])):toBe(1)
			end
			Verify.expect(Facet.adaptive.resolutionScale(2560, 1440)):toBe(4 / 3)
			Verify.expect(Facet.adaptive.resolutionScale(3840, 2160)):toBe(2)
			Verify.expect(Facet.adaptive.resolutionScale(2160, 3840)):toBe(2)
			Verify.expect(Facet.adaptive.resolutionScale(0, 0)):toBe(1)
			Verify.expect(Facet.adaptive.resolutionScale(math.huge, 2160)):toBe(1)
			Verify.expect(Facet.adaptive.resolutionScale(0 / 0, 2160)):toBe(1)
		end,
	})
	harness:case("resolution scaling keeps the reading floor before enlarging text and targets", {
		id = "resolution-scale-reading-floor",
		run = function()
			local base = theme()
			local scaled = Facet.themes.forResolution(base, 3840, 2160)
			Verify.expect(scaled.metrics.typography.caption.size):toBe(32)
			Verify.expect(scaled.metrics.typography.body.size):toBe(base.metrics.typography.body.size * 2)
			Verify.expect(scaled.metrics.controlSizes.regular.height):toBe(base.metrics.controlSizes.regular.height * 2)
			Verify.expect(scaled.metrics.targetSizes.minimum):toBe(base.metrics.targetSizes.minimum * 2)
		end,
	})
	harness:case("resolution scaling is cached idempotent and reversible across display changes", {
		id = "resolution-scale-display-change",
		run = function()
			local base = theme()
			local scaled = Facet.themes.forResolution(base, 3840, 2160)
			Verify.expect(Facet.themes.forResolution(scaled, 3840, 2160) == scaled):toBe(true)
			Verify.expect(Facet.themes.forResolution(scaled, 1920, 1080) == base):toBe(true)
			Verify.expect(Facet.themes.forResolution(base, 390, 844) == base):toBe(true)
		end,
	})
	harness:case("resolution and viewing distance compose in either order without compounding", {
		id = "resolution-scale-ten-foot",
		run = function()
			local base = theme()
			local far = Facet.themes.forDistance(base, "ten-foot")
			local distant4k = Facet.themes.forResolution(far, 3840, 2160)
			local wide = Facet.themes.forResolution(base, 3840, 2160)
			Verify.expect(Facet.themes.forDistance(wide, "ten-foot") == distant4k):toBe(true)
			Verify.expect(distant4k.metrics.typography.caption.size):toBe(far.metrics.typography.caption.size * 2)
			Verify.expect(Facet.themes.forDistance(distant4k, "near") == wide):toBe(true)
			Verify.expect(Facet.themes.forResolution(distant4k, 1920, 1080) == far):toBe(true)
		end,
	})
	harness:case("resolution scaling keeps fantasy chrome content clearances proportional", {
		id = "resolution-scale-chrome",
		run = function()
			local base = theme()
			local scaled = Facet.themes.forResolution(base, 3840, 2160)
			local panel = assert(assert(scaled.chrome).panel)
			Verify.expect(assert(panel.contentInsets).top):toBe(24)
			local plaque = assert(panel.layers)[1]
			local size = plaque.size
			assert(type(size) == "table")
			Verify.expect(size.w):toBe(320)
			Verify.expect(size.h):toBe(80)
			Verify.expect(plaque.overhang):toBe(16)
			Verify.expect(scaled.metrics.motion.normal):toBe(base.metrics.motion.normal)
		end,
	})
	harness:case("authored pixel lengths follow the theme scale and computed lengths stay as given", {
		id = "resolution-scale-authored-lengths",
		run = function()
			local engine = require("./lib/native_engine").new()
			local runtime = Facet.Roblox.createRuntime(engine)
			local distance = Facet.Compose.cell<<("automatic" | "near" | "ten-foot")?>>("ten-foot")
			local literal: GuiObject?, computed: GuiObject?, picture: GuiObject?, spaced: GuiObject? =
				nil, nil, nil, nil
			local plate: GuiObject?, given: GuiObject? = nil, nil
			local stop = runtime.mount(function()
				local UI = Facet.controls(
					runtime,
					{ types = engine.types, theme = theme(), environment = { viewingDistance = distance } }
				)
				literal = UI.VStack "Literal" { width = 220, height = 40 }
				computed = UI.VStack "Computed" { width = UI.environment().scaled(220) }
				picture = UI.Image { image = "rbxassetid://1", width = 200, height = 112 }
				spaced = UI.VStack "Spaced" { padding = 8, gap = 8 }
				plate = UI.VStack "Plate" { surface = "panel", padding = "m" }
				given = UI.VStack "Given" { padding = UI.environment().scaled(8) }
				return Facet.host(runtime).Folder({ literal, computed, picture, spaced, plate, given })
			end, engine.new("ScreenGui"))
			Verify.expect(assert(literal).Size.X.Offset):toBe(330)
			Verify.expect(assert(literal).Size.Y.Offset):toBe(60)
			Verify.expect(assert(computed).Size.X.Offset):toBe(330)
			Verify.expect(assert(picture).Size.X.Offset):toBe(300)
			Verify.expect(assert(picture).Size.Y.Offset):toBe(168)
			local list = assert(assert(spaced):FindFirstChildWhichIsA("UIListLayout"))
			Verify.expect(list.Padding.Offset):toBe(12)
			local function inset(node: GuiObject?): number
				return assert(assert(node):FindFirstChildWhichIsA("UIPadding")).PaddingLeft.Offset
			end
			Verify.expect(inset(spaced)):toBe(12)
			Verify.expect(inset(plate)):toBe(24)
			Verify.expect(inset(given)):toBe(12)
			distance:set("near")
			Verify.expect(list.Padding.Offset):toBe(8)
			Verify.expect(inset(spaced)):toBe(8)
			Verify.expect(inset(plate)):toBe(16)
			Verify.expect(inset(given)):toBe(8)
			Verify.expect(assert(literal).Size.X.Offset):toBe(220)
			Verify.expect(assert(computed).Size.X.Offset):toBe(220)
			Verify.expect(assert(picture).Size.X.Offset):toBe(200)
			stop()
			runtime:dispose()
		end,
	})
	harness:case("corner-clearing padding with a scale side and a theme-less tree still scale literal lengths", {
		id = "resolution-scale-literal-edges",
		run = function()
			local engine = require("./lib/native_engine").new()
			local runtime = Facet.Roblox.createRuntime(engine)
			local plate: GuiObject?, bare: GuiObject? = nil, nil
			local stop = runtime.mount(function()
				local UI = Facet.controls(
					runtime,
					{ types = engine.types, theme = theme(), environment = { viewingDistance = "ten-foot" } }
				)
				plate = UI.VStack "Plate" {
					surface = "panel",
					padding = unchecked<<Facet.Padding>>({
						top = engine.types.UDim.new(0.05, 0),
						left = 8,
						right = 8,
						bottom = 8,
					}),
				}
				return Facet.host(runtime).Folder({ plate })
			end, engine.new("ScreenGui"))
			local inset = assert(assert(plate):FindFirstChildWhichIsA("UIPadding"))
			Verify.expect(inset.PaddingLeft.Offset):toBe(12)
			Verify.expect(inset.PaddingTop.Scale):toBeCloseTo(0.05)
			stop()
			local stopBare = runtime.mount(function()
				local UI =
					Facet.controls(runtime, { types = engine.types, environment = { viewingDistance = "ten-foot" } })
				bare = UI.VStack "Bare" { width = 100, padding = 8 }
				return Facet.host(runtime).Folder({ bare })
			end, engine.new("ScreenGui"))
			Verify.expect(assert(bare).Size.X.Offset):toBe(150)
			Verify.expect(assert(assert(bare):FindFirstChildWhichIsA("UIPadding")).PaddingLeft.Offset):toBe(12)
			stopBare()
			runtime:dispose()
		end,
	})
	harness:case("custom geometry follows the same reactive resolution scale as controls", {
		id = "resolution-scale-environment",
		run = function()
			local engine = require("./lib/native_engine").new()
			local runtime = Facet.Roblox.createRuntime(engine)
			local base = theme()
			local package = Facet.Compose.cell(Facet.themes.forResolution(base, 3840, 2160))
			local geometry: Facet.ReadOnlyValue<number>? = nil
			local stop = runtime.mount(function()
				local UI = Facet.controls(runtime, { types = engine.types, theme = package })
				geometry = UI.environment().scaled(52)
				return Facet.host(runtime).Folder({})
			end, engine.new("ScreenGui"))
			Verify.expect(assert(geometry):peek()):toBe(104)
			package:set(Facet.themes.forResolution(base, 1920, 1080))
			Verify.expect(assert(geometry):peek()):toBe(52)
			stop()
			runtime:dispose()
		end,
	})
	harness:case("a theme whose scaled metrics hold a non-number fails at define and names the key", {
		id = "resolution-scale-numeric-metrics",
		run = function()
			local written: unknown = {
				identity = { id = "numeric-metrics-test", displayName = "Numeric Metrics Test" },
				metrics = {
					controls = { toy = { minDepth = 4, shineImage = "rbxassetid://1" } },
					iconSizes = { small = "big" },
				},
			}
			local definition = unchecked<<Facet.ThemeDefinition>>(written)
			local package, report = Facet.themes.define(definition)
			Verify.expect(package == nil):toBe(true)
			local fields: { [string]: boolean } = {}
			for _, entry in report.errors do
				fields[entry.field] = true
			end
			Verify.expect(fields["metrics.controls.toy.shineImage"]):toBe(true)
			Verify.expect(fields["metrics.iconSizes.small"]):toBe(true)
			Verify.expect(fields["metrics.controls.toy.minDepth"] == nil):toBe(true)
			local base = theme()
			Verify.expect(Facet.themes.forDistance(base, "ten-foot").metrics.iconSizes.small)
				:toBe(base.metrics.iconSizes.small * Facet.adaptive.TEN_FOOT_SCALE)
		end,
	})
end
