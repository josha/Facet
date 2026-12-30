--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local ThemeTypes = require("../src/ui/theme_types")
local MediaProps = require("../src/ui/media_props")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local nativeDecoration = require("../src/ui/native_decoration")
local Nodes = require("./lib/nodes")
local World = require("./lib/world")
local engineLib = require("./lib/native_engine")
type Use = Compose.Use

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local fresh = require("./native_themes_media_fixtures").fresh
	local mediaUI = require("./native_themes_media_fixtures").mediaUI
	local themeCell = require("./native_themes_media_fixtures").themeCell
	local c3 = require("./native_themes_media_fixtures").c3
	local style = require("./native_themes_media_fixtures").style
	local motionToggle = require("./native_themes_media_fixtures").motionToggle
	local case = Cases.bdd(it, "native_themes_media::native themes and media::")

	case("rotates a smooth native circular arc with reduced motion and themed stroke colors", function()
		local w = World.create()
		local reduced, level = motionToggle()
		local pkg = themeCell(themes.neutralPackage())
		local UI = mediaUI(w, { theme = pkg, motionLevel = level })
		local sheet: StyleSheet, meter: Frame
		local stop = w.runtime.mount(function()
			sheet = themes.createStyleSheet(w.runtime, pkg, { types = w.types })
			meter = UI.ProgressView { presentation = "circular", diameter = 120, thickness = 4 }
			return w.Host.Frame { sheet, meter }
		end, w.engine.new("Folder"))
		local arc = Nodes.get(meter, "RingFill", "Path2D")
		expect(arc.Thickness):toBe(4)
		expect(#arc:GetControlPoints()):toBe(3)
		expect(#Nodes.get(meter, "Indicator", "Frame"):GetDescendants()):toBe(2)
		local before = arc:GetControlPoints()[1].Position
		w.engine.heartbeat:Fire(0.1)
		expect(arc:GetControlPoints()[1].Position ~= before):toBe(true)
		reduced:set(true)
		before = arc:GetControlPoints()[1].Position
		w.engine.heartbeat:Fire(0.1)
		expect(arc:GetControlPoints()[1].Position):toBe(before)
		w.engine.heartbeat:Fire(0.1)
		expect(arc:GetControlPoints()[1].Position ~= before):toBe(true)
		local nextPkg = themes.neutralPackage()
		nextPkg.style.themes[1].colors.accent = { r = 0.7, g = 0.2, b = 0.1 }
		nextPkg.style.themes[1].colors.control = { r = 0.3, g = 0.4, b = 0.5 }
		nextPkg.style.themes[1].colors.contentSecondary = { r = 0.6, g = 0.6, b = 0.65 }
		pkg:set(nextPkg)
		expect(style(sheet, ".facet-progress-ring-fill").Color3):toBe(w.C3.new(0.7, 0.2, 0.1))
		expect(style(sheet, ".facet-progress-ring-track").Color3):toBe(w.C3.new(0.3, 0.4, 0.5))
		expect(style(sheet, ".facet-type-caption").TextColor3):toBe(
			c3(w, nextPkg.style.themes[1].colors.contentSecondary)
		)
		expect((meter:FindFirstChild("RingFill", true))):toBe(arc)
		stop()
		expect((Nodes.isDestroyed(arc))):toBe(true)
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		w.stop()
	end)

	case("draws a gauge arc and a needle that follow the value across the sweep", function(own)
		local w = fresh(own)
		local pkg, value = themeCell(themes.neutralPackage()), Compose.cell(0)
		local UI = mediaUI(w, { theme = pkg })
		local sheet: StyleSheet, meter: Frame
		local stop = w.runtime.mount(function()
			sheet = themes.createStyleSheet(w.runtime, pkg, { types = w.types })
			meter = UI.ProgressView {
				presentation = "gauge",
				value = value,
				max = 100,
				sweep = 180,
				diameter = 100,
				thickness = 6,
			}
			return w.Host.Frame { sheet, meter }
		end, w.engine.new("Folder"))
		w.track(stop)
		local track = Nodes.get(meter, "GaugeTrack", "Path2D")
		local fill = Nodes.get(meter, "GaugeFill", "Path2D")
		local needle = Nodes.get(meter, "GaugeNeedle", "Path2D")
		local hub = Nodes.get(meter, "GaugeHub", "Frame")
		expect(track ~= nil and fill ~= nil and needle ~= nil and hub ~= nil):toBe(true)
		expect((meter:FindFirstChild("RingTrack", true))):toBe(nil)
		local function tip(): (number, number)
			local pts = needle:GetControlPoints()
			local p = pts[#pts].Position
			return p.X.Scale, p.Y.Scale
		end
		local x0, y0 = tip()
		expect(x0 < 0.2 and math.abs(y0 - 0.5) < 0.01):toBe(true)
		value:set(50)
		local x1, y1 = tip()
		expect(math.abs(x1 - 0.5) < 0.01 and y1 < 0.2):toBe(true)
		value:set(100)
		local x2, y2 = tip()
		expect(x2 > 0.8 and math.abs(y2 - 0.5) < 0.01):toBe(true)
		local tPts = track:GetControlPoints()
		expect(tPts[1].Position.X.Scale < 0.1):toBe(true)
		expect(tPts[#tPts].Position.X.Scale > 0.9):toBe(true)
		expect(style(sheet, ".facet-progress-gauge-needle").Color3 ~= nil):toBe(true)
	end)

	case("refuses a needle or a sweep outside the gauge", function()
		local bad: { { spec: MediaProps.ProgressViewProps, msg: string } } = {
			{
				spec = { presentation = "circular", value = 0.5, sweep = 180 },
				msg = "sweep requires the gauge presentation",
			},
			{ spec = { presentation = "gauge", value = 0.5, sweep = 20 }, msg = "sweep must be" },
			{ spec = { presentation = "gauge" }, msg = "gauge requires a value" },
		}
		for _, item in bad do
			local msg = World.refusal(function(UI: Facet.Controls)
				return UI.ProgressView(item.spec)
			end)
			expect(function()
				error(msg or "the spec was accepted", 0)
			end):toThrow(item.msg)
		end
	end)

	case("bounds idle skin slots and disposes every retained native owner", function()
		local w = World.create()
		local pkg = themes.neutralPackage()
		assert(pkg.assets).image = { content = "rbxassetid://99" }
		local layers: { ThemeTypes.SkinLayer } = {}
		for _ = 1, 24 do
			local layer: ThemeTypes.SkinLayer = { kind = "fill", asset = "image" }
			table.insert(layers, layer)
		end
		assert(pkg.chrome).control = { kind = "layered", layers = layers }
		local selected = themeCell(pkg)
		local stop, root = Nodes.mount(w.runtime, function()
			return themes.skin(w.runtime, selected, "control", { types = w.types })
		end, w.engine.new("Folder"), "Frame")
		local initial = root:GetChildren()
		expect(#initial):toBe(24)
		selected:set(themes.neutralPackage())
		expect(#root:GetChildren()):toBe(16)
		local retained = 0
		for _, image in initial do
			if not Nodes.isDestroyed(image) then
				retained += 1
				expect(image.Parent):toBe(root)
				expect(Nodes.as(image, "ImageLabel").Visible):toBe(false)
			end
		end
		expect(retained):toBe(16)
		Nodes.invoke(selected.set, selected, pkg)
		local active, reused = root:GetChildren(), 0
		for _, image in active do
			if table.find(initial, image) then
				reused += 1
			end
			expect(Nodes.as(image, "ImageLabel").Image):toBe("rbxassetid://99")
			expect(Nodes.as(image, "ImageLabel").Visible):toBe(true)
		end
		expect(reused):toBe(16)
		stop()
		for _, image in initial do
			expect((Nodes.isDestroyed(image))):toBe(true)
		end
		for _, image in active do
			expect((Nodes.isDestroyed(image))):toBe(true)
		end
		selected:set(themes.neutralPackage())
		Nodes.invoke(selected.set, selected, pkg)
		w.stop()
	end)

	case("retains bounded skin slots across frozen recipes while mutable art stays reactive", function()
		local w = World.create()
		local pkg: ThemeTypes.ThemePackage = themes.neutralPackage()
		local assets, chrome = assert(pkg.assets), assert(pkg.chrome)
		assets.image = { content = "rbxassetid://99" }
		chrome.control = { kind = "fill", asset = "image" }
		local frozen, neutral = assert((themes.define(pkg))), themes.neutralPackage()
		local selected, rev = themeCell(frozen), Compose.cell(0)
		local stop, root = Nodes.mount(w.runtime, function()
			return themes.skin(w.runtime, function(use: Use)
				use(rev)
				return use(selected)
			end, "control", { types = w.types })
		end, w.engine.new("Folder"), "Frame")
		local image = Nodes.get(root, "control1", "ImageLabel")
		for _ = 1, 50 do
			selected:set(neutral)
			expect(image.Visible):toBe(false)
			selected:set(frozen)
			expect((root:FindFirstChild("control1"))):toBe(image)
			expect(image.Visible):toBe(true)
		end
		expect(#root:GetChildren()):toBe(1)
		table.freeze(pkg)
		Nodes.invoke(selected.set, selected, pkg)
		assets.image.content = "rbxassetid://100"
		chrome.control.kind = "tile"
		chrome.control.tileSize = { w = 11, h = 12 }
		rev:set(1)
		expect(image.Image):toBe("rbxassetid://100")
		expect(image.ScaleType):toBe(w.E.ScaleType.Tile)
		expect(image.TileSize):toBe(w.D2.fromOffset(11, 12))
		selected:set(frozen)
		expect(image.Image):toBe("rbxassetid://99")
		expect(image.ScaleType):toBe(w.E.ScaleType.Stretch)
		stop()
		expect((Nodes.isDestroyed(image))):toBe(true)
		w.stop()
	end)

	case("skin art follows a host inset that code writes, not only one a style rule writes", function(own)
		local w = fresh(own, { engine = { styleOnlySignals = true } })
		local stop, host = Nodes.mount(w.runtime, function()
			return w.Host.Frame { Name = "Panel", w.Host.UIPadding {} }
		end, w.engine.new("Folder"), "Frame")
		w.track(stop)
		local boundary: GuiObject? = nil
		w.runtime.mount(function()
			boundary = nativeDecoration(Compose, w.runtime, w.types, host, w.Host.Frame { Name = "Skin" })
			return boundary
		end, host)
		local box = assert(boundary)
		w.size(host, 200, 100)
		w.size(box, 1, 1)
		local pad = assert(host:FindFirstChildWhichIsA("UIPadding"))
		pad.PaddingRight = w.types.UDim.new(0, 24)
		pad.PaddingBottom = w.types.UDim.new(0, 24)
		w.at(box, 175, 75)
		local bounds = Nodes.get(box, "SkinBounds", "Frame")
		expect(`{bounds.Position.X.Offset} {bounds.Position.Y.Offset}`):toBe("25 25")
	end)

	case("skin art on a scrolling host stays pinned to the window, not the scrolled canvas", function(own)
		local w = fresh(own)
		local stop, host = Nodes.mount(w.runtime, function()
			return w.Host.ScrollingFrame { Name = "Surface" }
		end, w.engine.new("Folder"), "ScrollingFrame")
		w.track(stop)
		local boundary: GuiObject? = nil
		w.runtime.mount(function()
			boundary = nativeDecoration(Compose, w.runtime, w.types, host, w.Host.Frame { Name = "Skin" })
			return boundary
		end, host)
		local box = assert(boundary)
		w.size(host, 300, 400)
		w.size(box, 1, 1)
		host.CanvasPosition = w.V2.new(0, 48)
		expect(`{box.Position.X.Offset} {box.Position.Y.Offset} {box.Position.Y.Scale}`):toBe("300 448 0")
	end)
end
