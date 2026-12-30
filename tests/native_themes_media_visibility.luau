--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local FixtureRoblox = require("@verify/src/roblox")
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local ThemeTypes = require("../src/ui/theme_types")
local MediaProps = require("../src/ui/media_props")
local context = require("../src/ui/context")
local controls = require("../src/ui")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local mediaAsyncImage = require("../src/ui/media_async_image")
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
	local motionToggle = require("./native_themes_media_fixtures").motionToggle
	local function stubTask(own: (() -> ()) -> (), target: unknown): ({ thread }, () -> ())
		assert(type(target) == "function")
		local env = getfenv(target)
		local original = env.task
		local pending: { thread } = {}
		env.task = {
			defer = function(callback: () -> ()): thread
				local co = coroutine.create(callback)
				table.insert(pending, co)
				return co
			end,
			cancel = function(co: thread)
				coroutine.close(co)
			end,
		}
		own(function()
			env.task = original
		end)
		return pending,
			function()
				for _, co in pending do
					if coroutine.status(co) == "suspended" then
						expect((coroutine.resume(co))):toBe(true)
					end
				end
			end
	end
	local case = Cases.bdd(it, "native_themes_media::native themes and media::")

	case("keeps the visibility option on reactive art that a theme adds later", function(own)
		local w = fresh(own)
		local selected, shown = themeCell(themes.neutralPackage()), Compose.cell(false)
		local ctx = context(Compose, w.runtime, { types = w.types, theme = selected })
		local stop, node = Nodes.mount(w.runtime, function()
			local frame = ctx.Host.Frame { Size = w.D2.fromOffset(200, 44) }
			ctx.skin(frame, "field", {
				visible = function(use: Use): boolean
					return use(shown)
				end,
			})
			return frame
		end, w.engine.new("Folder"), "Frame")
		w.track(stop)
		local art = themes.neutralPackage()
		assert(art.assets).image = { content = "rbxassetid://31" }
		assert(art.chrome).field = { kind = "nineSlice", asset = "image" }
		selected:set(art)
		local host = Nodes.get(node, "SkinHost", "Frame")
		expect(host.Visible):toBe(false)
		shown:set(true)
		expect(host.Visible):toBe(true)
	end)

	case("shares one theme watch across unskinned controls of one context", function()
		local function themeWork(count: number): number
			local w = World.create()
			local selected = themeCell(themes.neutralPackage())
			local UI = controls(Compose, w.runtime, { types = w.types, theme = selected })
			local stop = w.runtime.mount(function()
				local children: { Instance } = {}
				for i = 1, count do
					table.insert(children, UI.Button("Action" .. i) { label = `Action {i}` })
				end
				return w.runtime.constructors.Frame(children)
			end, w.engine.new("Folder"))
			local quiet = themes.neutralPackage()
			assert(quiet.chrome).toggleTrack = { kind = "native" }
			Compose.setWorkCounters(true)
			Compose.resetWorkCounters()
			selected:set(quiet)
			local runs = Compose.readWorkCounters().watchRuns
			Compose.setWorkCounters(false)
			stop()
			w.stop()
			return runs
		end
		expect(themeWork(8)):toBe(themeWork(1))
	end)

	case("skips static empty skin graphs while retaining later reactive art and shadows", function(own)
		local w = fresh(own)
		local function measureStatic(pkg: ThemeTypes.ReadOnlyThemePackage?)
			Compose.setWorkCounters(true)
			Compose.resetWorkCounters()
			local stop, root = Nodes.mount(w.runtime, function()
				return themes.skin(w.runtime, pkg, "control", { types = w.types })
			end, w.engine.new("Folder"), "Frame")
			local counters = Compose.readWorkCounters()
			Compose.setWorkCounters(false)
			expect(counters.watchRuns):toBe(0)
			expect(counters.formulaRecomputations):toBe(0)
			return stop, root
		end
		local stop, root = measureStatic(nil)
		expect(#root:GetChildren()):toBe(0)
		stop()
		local static = themes.neutralPackage()
		assert(static.chrome).control = { kind = "native", shadow = "raised" }
		stop, root = measureStatic(static)
		expect(Nodes.get(root, "ChromeShadow", "UIShadow").BlurRadius.Offset):toBe(14)
		stop()
		local selected = themeCell(themes.neutralPackage())
		stop, root = Nodes.mount(w.runtime, function()
			return themes.skin(w.runtime, selected, "control", { types = w.types })
		end, w.engine.new("Folder"), "Frame")
		w.track(stop)
		expect(#root:GetChildren()):toBe(0)
		local art = themes.neutralPackage()
		assert(art.assets).image = { content = "rbxassetid://30" }
		assert(art.chrome).control = { kind = "nineSlice", asset = "image", shadow = "raised" }
		selected:set(art)
		expect(Nodes.get(root, "control1", "ImageLabel").Image):toBe("rbxassetid://30")
		expect(root:FindFirstChild("ChromeShadow") ~= nil):toBe(true)
		selected:set(themes.neutralPackage())
		expect(#root:GetChildren()):toBe(2)
		expect(Nodes.get(root, "control1", "ImageLabel").Visible):toBe(false)
		expect(Nodes.get(root, "ChromeShadow", "UIShadow").Enabled):toBe(false)
	end)

	case("preloads the Compose owned ImageLabel after its source binding settles", function(own)
		local pending = stubTask(own, mediaAsyncImage)
		local w = fresh(own)
		local preloaded: { { read Image: string } } = {}
		local UI = mediaUI(w, {
			services = {
				ContentProvider = Nodes.service({
					PreloadAsync = function(
						_: unknown,
						instances: { { read Image: string } },
						cb: (string, Enum.AssetFetchStatus) -> ()
					)
						table.insert(preloaded, instances[1])
						cb(instances[1].Image, w.E.AssetFetchStatus.Success)
					end,
				}, "ContentProvider"),
			},
		})
		local source = Compose.cell<<string?>>("rbxassetid://10")
		local stop, root = Nodes.mount(w.runtime, function()
			return UI.AsyncImage { source = source }
		end, w.engine.new("Folder"), "Frame")
		expect(#preloaded):toBe(0)
		expect((coroutine.resume(pending[1]))):toBe(true)
		local image = Nodes.get(root, "Image", "ImageLabel")
		expect(preloaded[1]):toBe(image)
		expect(image.Image):toBe("rbxassetid://10")
		expect(image.Visible):toBe(true)
		source:set("rbxassetid://20")
		expect((coroutine.resume(pending[2]))):toBe(true)
		expect(preloaded[2]):toBe(image)
		expect(image.Image):toBe("rbxassetid://20")
		stop()
		expect((Nodes.isDestroyed(image))):toBe(true)
	end)

	it("shows a remembered AsyncImage source at once when it mounts again", function(own)
		local _, flush = stubTask(own, mediaAsyncImage)
		local w = fresh(own)
		local statuses = w.E.AssetFetchStatus
		local outcome = statuses.Success
		local provider = w.engine.new("ContentProvider")
		w.engine.environment.fakeOn(provider, "GetAssetFetchStatus", function()
			return statuses.None
		end)
		w.engine.environment.fakeOn(
			provider,
			"PreloadAsync",
			function(_: unknown, instances: { ImageLabel }, cb: (string, Enum.AssetFetchStatus) -> ())
				cb(instances[1].Image, outcome)
			end
		)
		local UI = mediaUI(w, { services = { ContentProvider = provider } })
		local function show(): (() -> (), ImageLabel)
			local stop, root = Nodes.mount(w.runtime, function()
				return UI.AsyncImage { source = "rbxassetid://10" }
			end, w.engine.new("Folder"), "Frame")
			return stop, Nodes.get(root, "Image", "ImageLabel")
		end
		local stopFirst, first = show()
		expect(first.Visible):toBe(false)
		flush()
		expect(first.Visible):toBe(true)
		stopFirst()
		local stopSecond, second = show()
		expect(second.Visible):toBe(true)
		outcome = statuses.Failure
		flush()
		expect(second.Visible):toBe(false)
		stopSecond()
		local stopThird, third = show()
		expect(third.Visible):toBe(false)
		flush()
		expect(third.Visible):toBe(false)
		stopThird()
	end)

	case(
		"restyles simultaneous semantic progress fills and trails while preserving default paint and text",
		function(own)
			local first, second = themes.neutralPackage(), themes.neutralPackage()
			second.style.themes[1].colors.success = { r = 0.2, g = 0.7, b = 0.6 }
			second.style.themes[1].colors.danger = { r = 0.8, g = 0.3, b = 0.5 }
			local theme, value = themeCell(first), Compose.cell(1)
			local w = fresh(own, { theme = theme })
			local styles = assert(w.bridge.ui)
			local stop, root = Nodes.mount(w.runtime, function()
				local sheet = themes.createStyleSheet(w.runtime, theme, { types = w.types, motionLevel = "none" })
				return w.Host.Frame {
					w.Host.StyleLink { StyleSheet = Compose.static(sheet) },
					w.UI.ProgressView "Success" {
						value = value,
						role = "success",
						segments = 3,
						trail = {},
						label = "Ready",
						showValue = true,
					},
					w.UI.ProgressView "Danger" {
						value = value,
						role = "danger",
						trail = {},
						label = "Risk",
						showValue = true,
					},
					w.UI.ProgressView "Default" { value = value, trail = {}, label = "Progress", showValue = true },
				}
			end, w.engine.new("ScreenGui"), "Frame")
			w.track(stop)
			local roles: { [string]: string } = { Success = "success", Danger = "danger", Default = "accent" }
			local function paint(pkg: ThemeTypes.ThemePackage)
				local colors = pkg.style.themes[1].colors
				for name, role in roles do
					local meter = assert(root:FindFirstChild(name))
					local tint = c3(w, colors[role])
					for _, node in meter:GetDescendants() do
						if node:HasTag("facet-fill") then
							expect(styles.styled(FixtureRoblox.assertInstance(node), "BackgroundColor3")):toBe(tint)
						end
					end
					local trail = Nodes.get(meter, "Trail", "Frame")
					expect(trail:IsA("Frame")):toBe(true)
					expect(trail.BackgroundTransparency):toBe(0.6)
					expect(trail.Size.X.Scale):toBe(1)
					local text = Nodes.get(meter, "Value", "TextLabel")
					expect(styles.styled(FixtureRoblox.assertInstance(text), "TextColor3")):toBe(c3(w, colors.content))
					expect(text.Text):toBe("50%")
				end
			end
			value:set(0.5)
			paint(first)
			theme:set(second)
			paint(second)
			theme:set(first)
			paint(first)
		end,
		"native_themes_media::semantic-progress-theme-swap"
	)

	case("updates progress role tags for every presentation", function(own)
		for _, presentation in { "bar", "circular", "gauge", "spinner" } do
			local pkg = themes.neutralPackage()
			local w = fresh(own, { theme = pkg })
			local styles = assert(w.bridge.ui)
			local role = Compose.cell<<"accent" | "success" | "warning" | "danger">>("warning")
			local props: MediaProps.ProgressViewProps = {
				value = 0.5,
				role = role,
				presentation = presentation,
			}
			local stop, meter = Nodes.mount(w.runtime, function()
				local node = w.UI.ProgressView(props)
				local sheet = themes.createStyleSheet(w.runtime, pkg, { types = w.types, motionLevel = "none" })
				local link = Nodes.as(w.Host.StyleLink { StyleSheet = Compose.static(sheet) }, "StyleLink")
				link.Parent = node
				return node
			end, w.engine.new("Folder"), "Frame")
			w.track(stop)
			local function check(active: string, prev: string?)
				if prev then
					expect(meter:HasTag("facet-progress-role-" .. prev)):toBe(false)
				end
				expect(meter:HasTag("facet-progress-role-" .. active)):toBe(true)
				local tint = c3(w, pkg.style.themes[1].colors[active])
				local fills = 0
				for _, node in meter:GetDescendants() do
					if node:HasTag("facet-fill") or node:HasTag("facet-progress-ring-fill") then
						local prop = if node:IsA("Path2D") then "Color3" else "BackgroundColor3"
						expect(styles.styled(FixtureRoblox.assertInstance(node), prop)):toBe(tint)
						fills += 1
					end
				end
				expect(fills > 0):toBe(true)
			end
			check("warning")
			role:set("danger")
			check("danger", "warning")
			role:set("accent")
			check("accent", "danger")
		end
	end, "native_themes_media::reactive-progress-roles")

	case("rejects unknown progress semantic roles", function()
		local msg = World.refusal(function(UI: Facet.Controls)
			return Nodes.invoke(UI.ProgressView, { value = 0.5, role = "health" })
		end)
		expect(msg == nil):toBe(false)
		expect(World.mentions(msg, "role must be accent, success, warning or danger")):toBe(true)
	end, "native_themes_media::invalid-progress-role")

	case("holds damage trails then settles and snaps immediately on healing", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local value = Compose.cell(1)
		local stop, meter = Nodes.mount(w.runtime, function()
			return UI.ProgressView { value = value, trail = { delay = 0.2, duration = 0.3 } }
		end, w.engine.new("Folder"), "Frame")
		w.track(stop)
		local trail = Nodes.get(meter, "Trail", "Frame")
		value:set(0.5)
		w.engine.heartbeat:Fire(0.1)
		expect(trail.Size.X.Scale):toBe(1)
		w.engine.heartbeat:Fire(0.25)
		expect(trail.Size.X.Scale):toBeCloseTo(0.75, 1e-4)
		w.engine.heartbeat:Fire(0.2)
		expect(trail.Size.X.Scale):toBeCloseTo(0.5, 1e-4)
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		value:set(0.25)
		value:set(0.4)
		expect(trail.Size.X.Scale):toBeCloseTo(0.4, 1e-4)
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		value:set(0.1)
		w.engine.heartbeat:Fire(0.35)
		expect(trail.Size.X.Scale):toBeCloseTo(0.25, 1e-4)
		value:set(0.2)
		expect(trail.Size.X.Scale):toBeCloseTo(0.2, 1e-4)
	end)

	case("centers circular readouts when native text bounds fit the ring", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local value = Compose.cell(0.75)
		local stop, meter = Nodes.mount(w.runtime, function()
			return UI.ProgressView { value = value, presentation = "circular", diameter = 120, showValue = true }
		end, w.engine.new("Folder"), "Frame")
		w.track(stop)
		local readout, gauge = Nodes.get(meter, "Value", "TextLabel"), Nodes.get(meter, "Gauge", "Frame")
		w.bounds(readout, 38, 20)
		expect(readout.Text):toBe("75%")
		expect(readout.Parent):toBe(gauge)
		expect(readout.Position):toBe(w.D2.new(0.5, 0, 0, 60))
		expect(readout.AnchorPoint):toBe(w.V2.new(0.5, 0.5))
		expect(gauge.Size):toBe(w.D2.fromOffset(120, 120))
		expect(gauge.ClipsDescendants):toBe(false)
		value:set(1)
		expect(readout.Text):toBe("100%")
	end)

	case("keeps the value and end label of an unlabelled bar on the bar's row", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local stop, meter = Nodes.mount(w.runtime, function()
			return UI.ProgressView { value = 0.4, showValue = true, endLabel = "mowed" }
		end, w.engine.new("Folder"), "Frame")
		w.track(stop)
		local row, track = Nodes.get(meter, "Line", "Frame"), Nodes.get(meter, "Track", "Frame")
		expect(row ~= nil):toBe(true)
		expect(track.Parent):toBe(row)
		expect(assert(track:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(w.E.UIFlexMode.Fill)
		expect(assert(meter:FindFirstChild("Value", true)).Parent):toBe(row)
		expect(assert(meter:FindFirstChild("EndLabel", true)).Parent):toBe(row)
		expect(assert(row:FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(w.E.FillDirection.Horizontal)
	end)

	case("cancels pending damage trails for reduced motion and releases their clock", function()
		local w = World.create()
		local reduced, level = motionToggle()
		local value = Compose.cell(1)
		local UI = mediaUI(w, { motionLevel = level })
		local stop, meter = Nodes.mount(w.runtime, function()
			return UI.ProgressView { value = value, trail = { delay = 0.2, duration = 0.3 } }
		end, w.engine.new("Folder"), "Frame")
		local trail = Nodes.get(meter, "Trail", "Frame")
		value:set(0.4)
		expect((engineLib.connections(w.engine.heartbeat))):toBe(1)
		reduced:set(true)
		expect(trail.Size.X.Scale):toBeCloseTo(0.4, 1e-4)
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		reduced:set(false)
		expect(trail.Size.X.Scale):toBeCloseTo(0.4, 1e-4)
		value:set(0.2)
		expect((engineLib.connections(w.engine.heartbeat))):toBe(1)
		stop()
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		value:set(0.8)
		expect((Nodes.isDestroyed(trail))):toBe(true)
		w.stop()
	end)

	case("moves oversized circular readouts below the ring using native text bounds", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local stop, meter = Nodes.mount(w.runtime, function()
			return UI.ProgressView {
				value = 1,
				presentation = "circular",
				diameter = 80,
				showValue = true,
				label = "Shield",
				format = function()
					return "10000 / 10000"
				end,
			}
		end, w.engine.new("Folder"), "Frame")
		w.track(stop)
		local readout, gauge = Nodes.get(meter, "Value", "TextLabel"), Nodes.get(meter, "Gauge", "Frame")
		w.bounds(readout, 190, 32)
		expect(readout.Text):toBe("10000 / 10000")
		expect(readout.Position):toBe(w.D2.new(0.5, 0, 0, 88))
		expect(readout.AnchorPoint):toBe(w.V2.new(0.5, 0))
		expect(readout.TextWrapped):toBe(false)
		expect(readout.TextXAlignment):toBe(w.E.TextXAlignment.Center)
		expect(gauge.Size):toBe(w.D2.fromOffset(190, 120))
		w.bounds(readout, 40, 18)
		expect(readout.Position.Y.Offset):toBe(40)
		expect(gauge.Size):toBe(w.D2.fromOffset(80, 80))
	end)
end
