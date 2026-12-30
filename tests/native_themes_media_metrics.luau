--!strict
local function padding(value: unknown): UDim
	assert(typeof(value) == "UDim")
	return value
end
local function gradient(value: unknown): NumberSequence
	assert(typeof(value) == "NumberSequence")
	return value
end
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Compose = require("../src/vendor/compose/src/core")
local ThemeTypes = require("../src/ui/theme_types")
local MediaProps = require("../src/ui/media_props")
local context = require("../src/ui/context")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local mediaReadiness = require("../src/ui/media_readiness")
local Nodes = require("./lib/nodes")
local World = require("./lib/world")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local fresh = require("./native_themes_media_fixtures").fresh
	local mediaUI = require("./native_themes_media_fixtures").mediaUI
	local themeCell = require("./native_themes_media_fixtures").themeCell
	local contrastRatio = require("./native_themes_media_fixtures").contrastRatio
	local sheetOf = require("./native_themes_media_fixtures").sheetOf
	local style = require("./native_themes_media_fixtures").style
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

	case("resolves authored metric rules through distance and theme changes", function(own)
		local w = fresh(own)
		local def = themes.neutralPackage()
		def.metrics.strokes.outline = 3
		def.rules = {
			{ selector = ".toy::UIStroke", properties = { Thickness = { metric = "strokes.outline" } } },
			{ selector = ".toy", properties = { TextSize = { metric = "typography.title.size" }, Rotation = 3 } },
		}
		local pkg = assert((themes.define(def)))
		local chosen, distant = themeCell(pkg), Compose.cell(false)
		local sheet = sheetOf(w, chosen, { tenFoot = distant })
		expect(style(sheet, ".toy::UIStroke").Thickness):toBe(3)
		distant:set(true)
		expect(style(sheet, ".toy::UIStroke").Thickness):toBe(4.5)
		expect(style(sheet, ".toy").TextSize):toBe(themes.forDistance(pkg, "ten-foot").metrics.typography.title.size)
		expect(style(sheet, ".toy").Rotation):toBe(3)
		def.metrics.strokes.outline = 4
		chosen:set(assert((themes.define(def))))
		expect(style(sheet, ".toy::UIStroke").Thickness):toBe(6)
		distant:set(false)
		expect(style(sheet, ".toy::UIStroke").Thickness):toBe(4)
	end)

	case("resolves authored data values for native types when the theme compiles", function(own)
		local w = fresh(own)
		local def = themes.neutralPackage()
		def.rules = {
			{ selector = ".mask::UICorner", properties = { CornerRadius = { udim = { 0.5, 0 } } } },
			{
				selector = ".mask",
				properties = { Size = { udim2 = { 1, -8, 0, 40 } }, AnchorPoint = { vector2 = { 0.5, 0.5 } } },
			},
			{
				selector = ".mask::UIGradient",
				properties = {
					Color = {
						colorSequence = {
							{ time = 0, color = "#ff0000" },
							{ time = 0.5, color = { r = 0, g = 1, b = 0 } },
							{ time = 1, color = { role = "accent" } },
						},
					},
					Transparency = { numberSequence = { { time = 0, value = 0 }, { time = 1, value = 0.75 } } },
				},
			},
		}
		local sheet, stop = sheetOf(w, themeCell(assert((Nodes.invoke(themes.define, def)))))
		expect(style(sheet, ".mask::UICorner").CornerRadius):toEqual(w.types.UDim.new(0.5, 0))
		expect(style(sheet, ".mask").Size):toEqual(w.D2.new(1, -8, 0, 40))
		expect(style(sheet, ".mask").AnchorPoint):toEqual(w.V2.new(0.5, 0.5))
		local grad = style(sheet, ".mask::UIGradient")
		local colors = (grad.Color).Keypoints
		expect(#colors):toBe(3)
		expect(colors[1].Value):toEqual(w.C3.fromRGB(255, 0, 0))
		expect(colors[2].Value):toEqual(w.C3.fromRGB(0, 255, 0))
		expect(colors[3].Time):toBe(1)
		expect(gradient(grad.Transparency).Keypoints[2].Value):toBe(0.75)
		stop()
		local broken = themes.neutralPackage()
		broken.rules = { { selector = ".bad", properties = { Size = { udim2 = { 1, 0 } } } } }
		local ok, problem = pcall(function()
			local _, stopBroken = sheetOf(w, themeCell(assert((themes.define(broken)))))
			stopBroken()
		end)
		expect(ok):toBe(false)
		expect(World.mentions(tostring(problem), "Size.udim2 must be a list of 4 numbers")):toBe(true)
		local unknown = themes.neutralPackage()
		unknown.rules = {
			{
				selector = ".bad",
				properties = { Size = { offset = 4 } },
			},
		}
		local refused, report = themes.define(unknown)
		expect(refused):toBe(nil)
		expect(report.errors[1].field):toBe("rules.1.properties.Size")
	end)

	case("rejects malformed or nonnumeric authored metric references", function()
		for _, path in { "strokes.missing", "strokes", "strokes..hairline", ".strokes.hairline", "motion.easing.fade" } do
			local def = themes.neutralPackage()
			def.rules = { { selector = ".toy::UIStroke", properties = { Thickness = { metric = path } } } }
			local pkg, report = themes.define(def)
			expect(pkg):toBe(nil)
			expect(report.ok):toBe(false)
			expect(report.errors[1].field):toBe("rules.1.properties.Thickness")
		end
	end)

	case("uses an end ellipsis for bounded disclosure text without changing wrap or authored truncation", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local labels: { TextLabel } = {}
		local text = "A deliberately long label that has to wrap or truncate honestly in every theme"
		local stop = w.runtime.mount(function()
			local specs: { MediaProps.TextProps } = {
				{ text = text, disclose = true },
				{ text = text, disclose = true, wrap = true },
				{ text = text, disclose = true, TextTruncate = w.E.TextTruncate.None },
				{ text = text, disclose = true, truncate = "middle" },
			}
			for i, spec in specs do
				local props = table.clone(spec)
				props.Size = w.D2.fromOffset(200, 24)
				labels[i] = Nodes.as(UI.Text(props), "TextLabel")
			end
			return labels
		end, w.engine.new("Frame"))
		w.track(stop)
		expect(labels[1].TextTruncate):toBe(w.E.TextTruncate.AtEnd)
		expect(labels[2].TextWrapped):toBe(true)
		expect(labels[2].TextTruncate):toBe(w.E.TextTruncate.None)
		expect(labels[3].TextTruncate):toBe(w.E.TextTruncate.None)
		expect(labels[4].TextTruncate):toBe(w.E.TextTruncate.None)
	end)

	it("paints a cached image with its prepared row without a second entrance", function(own)
		for _, grouped in { true, false } do
			local w = fresh(own)
			local image: ImageLabel? = nil
			local provider = {
				GetAssetFetchStatus = function(_self: unknown, _content: string): Enum.AssetFetchStatus
					return w.E.AssetFetchStatus.Success
				end,
			}
			local stop = w.runtime.mount(function()
				local ctx = context(Compose, w.runtime, {
					types = w.types,
					motionLevel = "normal",
					services = { ContentProvider = Nodes.service(provider, "ContentProvider") },
				})
				local row = if grouped then w.Host.CanvasGroup { GroupTransparency = 1 } else w.Host.Frame {}
				row:SetAttribute("FacetCollectionRow", true)
				row:SetAttribute("FacetCollectionReady", false)
				local artwork = w.Host.ImageLabel { Image = "rbxassetid://10" }
				image = artwork
				w.size(artwork, 28, 28)
				w.poke(artwork, "IsLoaded", false)
				mediaReadiness(ctx, artwork)
				artwork.Parent = row
				return row
			end, w.engine.new("ScreenGui"))
			w.track(stop)
			expect(assert(image):GetAttribute("FacetMediaReady")):toBe(true)
			expect(assert(image).ImageTransparency):toBe(0)
		end
	end)

	case("keeps cached images ready when a visible row changes its image or parent", function(own)
		local w = fresh(own)
		local image: ImageLabel?, other: Frame? = nil, nil
		local provider = w.engine.new("ContentProvider")
		w.engine.environment.fakeOn(provider, "GetAssetFetchStatus", function(_self: unknown, content: string)
			return if content == "rbxassetid://12" then w.E.AssetFetchStatus.Failure else w.E.AssetFetchStatus.Success
		end)
		local stop = w.runtime.mount(function()
			local ctx = context(Compose, w.runtime, {
				types = w.types,
				motionLevel = "normal",
				services = { ContentProvider = provider },
			})
			local row = w.Host.Frame { Attributes = { FacetCollectionRow = true, FacetCollectionReady = true } }
			other = w.Host.Frame { Parent = Compose.static(row), Attributes = { FacetCollectionRow = true } }
			local artwork = w.Host.ImageLabel { Image = "rbxassetid://10" }
			image = artwork
			w.size(artwork, 28, 28)
			w.poke(artwork, "IsLoaded", true)
			mediaReadiness(ctx, artwork)
			artwork.Parent = row
			return row
		end, w.engine.new("ScreenGui"))
		w.track(stop)
		local artwork = assert(image)
		expect(artwork:GetAttribute("FacetMediaReady")):toBe(true)
		expect(artwork.ImageTransparency):toBe(0)
		artwork.Image = "rbxassetid://11"
		expect(artwork:GetAttribute("FacetMediaReady")):toBe(true)
		expect(artwork.ImageTransparency):toBe(0)
		artwork.Parent = assert(other)
		expect(artwork:GetAttribute("FacetMediaReady")):toBe(true)
		expect(artwork.ImageTransparency):toBe(0)
		w.poke(artwork, "IsLoaded", false)
		artwork.Image = "rbxassetid://12"
		expect(artwork:GetAttribute("FacetMediaReady")):toBe(false)
	end)

	it("reveals a fetched collection image when native IsLoaded stays false", function(own)
		local pending, flush = stubTask(own, mediaReadiness)
		local w = fresh(own)
		local fetched: Instance?, image: ImageLabel? = nil, nil
		local provider = {
			PreloadAsync = function(_self: unknown, instances: { Instance }, cb: (string, Enum.AssetFetchStatus) -> ())
				fetched = instances[1]
				cb("rbxassetid://10", w.E.AssetFetchStatus.Success)
			end,
		}
		local stop = w.runtime.mount(function()
			local ctx = context(Compose, w.runtime, {
				types = w.types,
				motionLevel = "none",
				services = { ContentProvider = Nodes.service(provider, "ContentProvider") },
			})
			local row = w.Host.Frame {}
			row:SetAttribute("FacetCollectionRow", true)
			local artwork = w.Host.ImageLabel { Image = "rbxassetid://10" }
			image = artwork
			w.poke(artwork, "IsLoaded", false)
			mediaReadiness(ctx, artwork)
			artwork.Parent = row
			return row
		end, w.engine.new("ScreenGui"))
		w.track(stop)
		local artwork = assert(image)
		w.size(artwork, 240, 180)
		expect(#pending > 0):toBe(true)
		flush()
		expect(fetched):toBe(artwork)
		for _ = 1, 30 do
			w.step()
			flush()
		end
		expect(artwork.IsLoaded):toBe(false)
		expect(artwork:GetAttribute("FacetMediaReady")):toBe(true)
		expect(artwork.ImageTransparency):toBe(0)
	end)

	it("remembers a preloaded collection image for each ContentProvider and forgets a failed one", function(own)
		local _, flush = stubTask(own, mediaReadiness)
		local w = fresh(own)
		local statuses = w.E.AssetFetchStatus
		local outcomes: { [string]: Enum.AssetFetchStatus } = {}
		local function provider(): ContentProvider
			local made = w.engine.new("ContentProvider")
			w.engine.environment.fakeOn(made, "GetAssetFetchStatus", function()
				return statuses.None
			end)
			w.engine.environment.fakeOn(
				made,
				"PreloadAsync",
				function(_: unknown, instances: { ImageLabel }, cb: (string, Enum.AssetFetchStatus) -> ())
					local content = instances[1].Image
					cb(content, outcomes[content] or statuses.Success)
				end
			)
			return made
		end
		local function show(source: ContentProvider, content: string): ImageLabel
			local image: ImageLabel? = nil
			local stop = w.runtime.mount(function()
				local ctx = context(Compose, w.runtime, {
					types = w.types,
					motionLevel = "normal",
					services = { ContentProvider = source },
				})
				local row = w.Host.Frame { Attributes = { FacetCollectionRow = true, FacetCollectionReady = true } }
				local artwork = w.Host.ImageLabel { Image = content }
				image = artwork
				w.size(artwork, 28, 28)
				w.poke(artwork, "IsLoaded", false)
				mediaReadiness(ctx, artwork)
				artwork.Parent = row
				return row
			end, w.engine.new("ScreenGui"))
			w.track(stop)
			return assert(image)
		end
		local function settle()
			for _ = 1, 60 do
				w.step()
				flush()
			end
		end
		local first = provider()
		local loaded = show(first, "rbxassetid://10")
		expect(loaded:GetAttribute("FacetMediaReady")):toBe(false)
		flush()
		settle()
		expect(loaded:GetAttribute("FacetMediaReady")):toBe(true)
		expect(loaded.ImageTransparency):toBe(0)
		local again = show(first, "rbxassetid://10")
		expect(again:GetAttribute("FacetMediaReady")):toBe(true)
		expect(again.ImageTransparency):toBe(0)
		local elsewhere = show(provider(), "rbxassetid://10")
		expect(elsewhere:GetAttribute("FacetMediaReady")):toBe(false)
		expect(elsewhere.ImageTransparency):toBe(1)
		outcomes["rbxassetid://13"] = statuses.Failure
		local broken = show(first, "rbxassetid://13")
		flush()
		settle()
		expect(broken:GetAttribute("FacetMediaReady")):toBe(false)
		local brokenAgain = show(first, "rbxassetid://13")
		expect(brokenAgain:GetAttribute("FacetMediaReady")):toBe(false)
		expect(brokenAgain.ImageTransparency):toBe(1)
		outcomes["rbxassetid://10"] = statuses.TimedOut
		local stale = show(first, "rbxassetid://10")
		expect(stale:GetAttribute("FacetMediaReady")):toBe(true)
		flush()
		expect(stale:GetAttribute("FacetMediaReady")):toBe(false)
		local forgotten = show(first, "rbxassetid://10")
		expect(forgotten:GetAttribute("FacetMediaReady")):toBe(false)
		flush()
		expect(forgotten:GetAttribute("FacetMediaReady")):toBe(false)
	end)

	case("keeps a newly materialized stage on its current styled colour throughout media reveal", function(own)
		for _, channels in { { 32, 30, 44 }, { 242, 244, 248 } } do
			local w = fresh(own)
			local ctx = context(Compose, w.runtime, { types = w.types })
			local grey = w.C3.fromRGB(163, 162, 165)
			local themed = w.C3.fromRGB(channels[1], channels[2], channels[3])
			local resolved = Compose.cell(grey)
			local observed = ctx.observeStyled.BackgroundColor3
			local stage: ViewportFrame? = nil
			ctx.observeStyled.BackgroundColor3 = function(node: GuiObject)
				return if node == stage then resolved else observed(node)
			end
			local stop = w.runtime.mount(function()
				local row = w.Host.Frame { BackgroundColor3 = themed }
				row:SetAttribute("FacetCollectionRow", true)
				local viewport = w.Host.ViewportFrame { BackgroundColor3 = grey }
				stage = viewport
				w.engine.environment.fakeOn(viewport, "GetStyled", function(_: Instance, prop: string): unknown
					assert(prop == "BackgroundColor3")
					return if viewport.BackgroundColor3 == grey then resolved:peek() else viewport.BackgroundColor3
				end)
				mediaReadiness(ctx, viewport)
				viewport.Parent = row
				return row
			end, w.engine.new("ScreenGui"))
			w.track(stop)
			local node, baseline = assert(stage), w.engine.new("ViewportFrame")
			w.engine.environment.fakeOn(baseline, "GetStyled", function(_: Instance, prop: string): unknown
				assert(prop == "BackgroundColor3")
				return resolved:peek()
			end)
			resolved:set(themed)
			w.size(node, 240, 180)
			for _ = 1, 30 do
				w.step()
				expect(node:GetStyled("BackgroundColor3")):toBe(themed)
				expect(node:GetStyled("BackgroundColor3")):toBe(baseline:GetStyled("BackgroundColor3"))
			end
			baseline:Destroy()
		end
	end)

	case("keeps field ink separate from row selection and uses readable link ink", function(own)
		local w = fresh(own)
		local sheet = sheetOf(w, themes.neutralPackage())
		expect(style(sheet, ".facet-selected >> .facet-text.facet-field").TextColor3):toBe(
			style(sheet, ".facet-text").TextColor3
		)
		local link = style(sheet, ".facet-appearance-link >> .facet-button-caption").TextColor3
		local surface = style(sheet, ".facet-panel").BackgroundColor3
		expect(contrastRatio({ r = link.R, g = link.G, b = link.B }, { r = surface.R, g = surface.G, b = surface.B })):toBeGreaterThanOrEqual(
			4.5
		)
	end)

	case("reserves the full radial target for its native single line label", function(own)
		local w = fresh(own)
		local sheet = sheetOf(w, themes.neutralPackage())
		for _, side in { "Left", "Right", "Top", "Bottom" } do
			expect(padding(style(sheet, ".facet-button.facet-radial-label::UIPadding")["Padding" .. side]).Offset):toBe(
				0
			)
		end
	end)

	case("gives a text badge a native padding child for its status dot inset", function(own)
		local w = fresh(own)
		local stop, badge = Nodes.mount(w.runtime, function()
			return w.UI.Badge "Coins" { label = "120 coins", appearance = "status", status = "warning" }
		end, w.engine.new("Folder"), "GuiObject")
		w.track(stop)
		expect(badge:FindFirstChildWhichIsA("UIPadding") ~= nil):toBe(true)
	end)

	case("calendar scroll padding reserves only the panel artwork", function(own)
		local w = fresh(own)
		for _, inset in { 0, 24 } do
			local pkg = themes.neutralPackage()
			pkg.chrome = { panel = { contentInsets = { left = inset, right = inset, top = inset, bottom = inset } } }
			local sheet, stop = sheetOf(w, pkg)
			for _, side in { "Left", "Right", "Top", "Bottom" } do
				expect(padding(style(sheet, ".facet-panel.facet-calendar-scroll::UIPadding")["Padding" .. side]).Offset):toBe(
					inset
				)
			end
			stop()
		end
	end)
end
