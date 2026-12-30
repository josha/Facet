--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local ThemeTypes = require("../src/ui/theme_types")
local MediaTypes = require("../src/ui/media_types")
local context = require("../src/ui/context")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local nativeDecoration = require("../src/ui/native_decoration")
local Nodes = require("./lib/nodes")
local World = require("./lib/world")
local engineLib = require("./lib/native_engine")
local transitionOf = require("./lib/transition")
local styleProperties = require("./lib/style_properties")
type Use = Compose.Use

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local fresh = require("./native_themes_media_fixtures").fresh
	local mediaUI = require("./native_themes_media_fixtures").mediaUI
	local themeCell = require("./native_themes_media_fixtures").themeCell
	local sheetOf = require("./native_themes_media_fixtures").sheetOf
	local ruleOf = require("./native_themes_media_fixtures").ruleOf
	local style = require("./native_themes_media_fixtures").style
	local motionToggle = require("./native_themes_media_fixtures").motionToggle
	local case = Cases.bdd(it, "native_themes_media::native themes and media::")

	case("pins artwork and captions to the observed automatic layout origin", function(own)
		local w = fresh(own)
		local stop, target = Nodes.mount(w.runtime, function()
			return w.Host.TextButton {
				AutomaticSize = w.E.AutomaticSize.XY,
				w.Host.UIPadding { PaddingLeft = w.types.UDim.new(0, 28), PaddingRight = w.types.UDim.new(0, 28) },
			}
		end, w.engine.new("Folder"), "TextButton")
		w.track(stop)
		local boundary: GuiObject? = nil
		w.runtime.mount(function()
			boundary = nativeDecoration(Compose, w.runtime, w.types, target, w.Host.Frame { Name = "Skin" })
			return boundary
		end, target)
		local box = assert(boundary)
		w.at(target, 1744, 104)
		w.size(target, 65, 38)
		w.size(box, 1, 1)
		w.at(box, 1809, 131)
		local bounds = Nodes.as(box:FindFirstChild("SkinBounds"), "Frame")
		w.size(bounds, 65, 38)
		local origin = box.AbsolutePosition
			+ w.V2.new(bounds.Position.X.Offset, bounds.Position.Y.Offset)
			- bounds.AbsoluteSize
		expect(origin):toBe(target.AbsolutePosition)
	end)

	case("applies a live text preference to every typography role", function(own)
		local w = fresh(own)
		local pref = Compose.cell("Medium")
		context(Compose, w.runtime, { types = w.types, environment = { preferredTextSize = pref } })
		local sheet = sheetOf(w, themes.neutralPackage())
		local base = assert(style(sheet, ".facet-type-body").TextSize)
		pref:set("Largest")
		expect(style(sheet, ".facet-type-body").TextSize):toBe(base + 6)
		expect(style(sheet, ".facet-type-control").TextSize):toBe(
			themes.neutralPackage().metrics.typography.control.size + 6
		)
		pref:set("Medium")
		expect(style(sheet, ".facet-type-body").TextSize):toBe(base)
	end)

	case("keeps native theme rules reactive without writing instance paint", function()
		local w = World.create()
		local UI = mediaUI(w)
		local selected = themeCell(themes.neutralPackage())
		local sheet: StyleSheet, label: TextLabel
		local stop = w.runtime.mount(function()
			sheet = themes.createStyleSheet(w.runtime, selected, { types = w.types })
			label = Nodes.as(UI.Text { text = "Themed" }, "TextLabel")
			return w.Host.Frame {
				sheet,
				w.runtime.constructors.StyleLink { StyleSheet = Compose.static(sheet) },
				label,
			}
		end, w.engine.new("Folder"))
		local nextPkg = themes.neutralPackage()
		nextPkg.style.themes[1].colors.content = { r = 0.1, g = 0.2, b = 0.3 }
		selected:set(nextPkg)
		expect(style(sheet, ".facet-text").TextColor3):toBe(w.C3.new(0.1, 0.2, 0.3))
		expect(label.Text):toBe("Themed")
		stop()
		expect((Nodes.isDestroyed(sheet))):toBe(true)
		w.stop()
	end)

	case("retargets native theme paint with shared timing and disables motion without replacing rules", function()
		local w = World.create()
		local pkg = themes.neutralPackage()
		pkg.metrics.motion.normal = 0.32
		local light = table.clone(pkg.style.themes[1])
		light.name = "Light"
		light.colors = table.clone(light.colors)
		light.colors.surface = { r = 0.9, g = 0.9, b = 0.9 }
		light.colors.content = { r = 0.1, g = 0.1, b = 0.1 }
		light.colors.surfaceStrong = { r = 1, g = 1, b = 1 }
		light.colors.contentStrong = { r = 0, g = 0, b = 0 }
		light.extra = if light.extra then table.clone(light.extra) else {}
		assert(light.extra).onSelected = { r = 1, g = 1, b = 1 }
		assert(light.extra).contentSecondary = nil
		pkg.style.themes = { pkg.style.themes[1], light }
		local defined = assert((themes.define(pkg)))
		local selection, explicit: Compose.Value<(TweenInfo | false)?> =
			Compose.cell("Dark"), Compose.cell<<TweenInfo | false | nil>>(nil)
		local reduced, motionLevel = motionToggle()
		local sheet, stop = sheetOf(w, defined, { theme = selection, motionLevel = motionLevel, transition = explicit })
		local rules = sheet:GetChildren()
		local textRule, surfaceRule = ruleOf(sheet, ".facet-text"), ruleOf(sheet, ".facet-surface")
		local timing = assert(transitionOf(textRule, "TextColor3"))
		expect(timing.Time):toBeFloat32(0.32)
		expect(timing.EasingStyle):toBe(w.E.EasingStyle.Quad)
		expect((transitionOf(surfaceRule, "BackgroundColor3"))):toBe(timing)
		expect((transitionOf(surfaceRule, "BackgroundTransparency"))):toBe(timing)
		expect((transitionOf(textRule, "TextSize"))):toBe(nil)
		selection:set("Light")
		expect(styleProperties(textRule).TextColor3):toBe(w.C3.new(0.1, 0.1, 0.1))
		expect(styleProperties(surfaceRule).BackgroundColor3):toBe(w.C3.new(0.9, 0.9, 0.9))
		selection:set("Dark")
		expect((transitionOf(textRule, "TextColor3"))):toBe(timing)
		expect(styleProperties(textRule).TextColor3):toBe(w.C3.new(236 / 255, 239 / 255, 245 / 255))
		expect(sheet:GetChildren()[1]):toBe(rules[1])
		expect(#sheet:GetChildren()):toBe(#rules)
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		reduced:set(true)
		expect(assert(transitionOf(textRule, "TextColor3")).Time):toBe(0)
		expect(assert(transitionOf(surfaceRule, "BackgroundColor3")).Time):toBe(0)
		selection:set("Light")
		expect(styleProperties(surfaceRule).BackgroundColor3):toBe(w.C3.new(0.9, 0.9, 0.9))
		reduced:set(false)
		local override = w.types.TweenInfo.new(0.6, w.E.EasingStyle.Linear)
		explicit:set(override)
		expect((transitionOf(surfaceRule, "BackgroundColor3"))):toBe(override)
		explicit:set(false)
		expect(assert(transitionOf(textRule, "TextColor3")).Time):toBe(0)
		stop()
		expect((Nodes.isDestroyed(textRule))):toBe(true)
		expect((Nodes.isDestroyed(surfaceRule))):toBe(true)
		selection:set("Dark")
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
		w.stop()
	end)

	case("adds and removes native rules through Compose while shallow-frozen packages stay reactive", function()
		local w = World.create()
		local pkg: ThemeTypes.ThemePackage = themes.neutralPackage()
		local contributed: ThemeTypes.AuthoredRuleProperties = { BackgroundTransparency = 0.25 }
		local rules: { ThemeTypes.Rule } = {}
		pkg.rules = rules
		table.freeze(pkg)
		local rev = Compose.cell(0)
		local sheet, stop = Nodes.invoke(sheetOf, w, function(use: Use)
			use(rev)
			return pkg
		end)
		local initial = sheet:GetChildren()
		table.insert(rules, { selector = ".game-added", properties = contributed })
		rev:set(1)
		expect(#sheet:GetChildren()):toBe(#initial + 1)
		local added = Nodes.as(sheet:GetChildren()[#initial + 1], "StyleRule")
		expect(added.Selector):toBe(".game-added")
		expect(added:GetProperties().BackgroundTransparency):toBe(0.25)
		expect(assert(transitionOf(added, "BackgroundTransparency")).Time):toBeFloat32(0.2)
		contributed.BackgroundTransparency = 0.75
		rev:set(2)
		expect(added:GetProperties().BackgroundTransparency):toBe(0.75)
		expect(sheet:GetChildren()[#initial + 1]):toBe(added)
		table.clear(rules)
		rev:set(3)
		expect((Nodes.isDestroyed(added))):toBe(true)
		expect(#sheet:GetChildren()):toBe(#initial)
		for i, rule in initial do
			expect(sheet:GetChildren()[i]):toBe(rule)
		end
		stop()
		for _, rule in initial do
			expect((Nodes.isDestroyed(rule))):toBe(true)
		end
		w.stop()
	end)

	case("keeps theme skin layers and state asset swaps inside native Compose ownership", function()
		local w = World.create()
		local pkg = themes.neutralPackage()
		pkg.assets = {
			rest = { content = "rbxassetid://1", sliceCenter = { x0 = 4, y0 = 4, x1 = 20, y1 = 20 } },
			pressed = { content = "rbxassetid://2" },
			corner = { content = "rbxassetid://3" },
		}
		local fill: ThemeTypes.AssetVariants = { default = "rest", pressed = "pressed" }
		assert(pkg.chrome).control = {
			kind = "layered",
			layers = {
				{ kind = "fill", asset = fill },
				{ kind = "corners", asset = "corner", topLeft = "corner", topRight = "corner", size = 12 },
			},
		}
		local state = Compose.cell<<ThemeTypes.SkinState>>("default")
		local stop, node = Nodes.mount(w.runtime, function()
			return themes.skin(w.runtime, pkg, "control", { types = w.types, state = state })
		end, w.engine.new("Folder"), "Frame")
		expect(#node:GetChildren()):toBe(5)
		expect(Nodes.get(node, "control2bottomRight", "ImageLabel").Image):toBe("rbxassetid://3")
		local image = Nodes.get(node, "control1", "ImageLabel")
		expect(image.Image):toBe("rbxassetid://1")
		expect(image.ScaleType):toBe(w.E.ScaleType.Slice)
		state:set("pressed")
		expect(image.Image):toBe("rbxassetid://2")
		expect(image.ScaleType):toBe(w.E.ScaleType.Stretch)
		stop()
		expect((Nodes.isDestroyed(image))):toBe(true)
		w.stop()
	end)

	case("shares caller resources directly through Compose and releases the final reference", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local acquired, released = 0, 0
		local resource = Compose.createSharedResource(function(): (MediaTypes.ImageResource, (() -> ())?)
			acquired += 1
			return {
				state = Compose.cell<<"loading" | "ready" | "failed">>("ready"),
				value = Compose.cell("rbxassetid://7"),
			}, function()
				released += 1
			end
		end)
		local function mountOne()
			return w.runtime.mount(function()
				return UI.AsyncImage {
					resource = function()
						return resource()
					end,
				}
			end, w.engine.new("Folder"))
		end
		local first, second = mountOne(), mountOne()
		expect(acquired):toBe(1)
		first()
		expect(released):toBe(0)
		second()
		expect(released):toBe(1)
	end)

	case("keeps async completions stale after a source change or disposal", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local source, requests, states, cancellations = Compose.cell<<string?>>("first"), {}, {}, 0
		local stop, root = Nodes.mount(w.runtime, function()
			return UI.AsyncImage {
				source = source,
				loader = function(content, resolve, reject)
					requests[content] = { resolve = resolve, reject = reject }
					return function()
						cancellations += 1
					end
				end,
				onStatus = function(status)
					table.insert(states, status)
				end,
			}
		end, w.engine.new("Folder"), "Frame")
		local img = Nodes.get(root, "Image", "ImageLabel")
		source:set("second")
		requests.first.resolve("wrong")
		expect(img.Visible):toBe(false)
		requests.second.resolve("right")
		expect(img.Image):toBe("right")
		expect(img.Visible):toBe(true)
		stop()
		local count = #states
		requests.second.reject("late")
		expect(#states):toBe(count)
		expect(cancellations):toBe(2)
	end)

	case("clamps progress, counts badges and releases stage scenes with Compose", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local progress, count, released = Compose.cell(0.25), Compose.cell<<number?>>(120), 0
		local stage: ViewportFrame?, bar: Frame?, badge: TextLabel? = nil, nil, nil
		local stop = w.runtime.mount(function()
			bar = UI.ProgressView { value = progress }
			badge = UI.StatusIndicator { count = count, status = "success" }
			stage = UI.Stage {
				content = function(sceneRuntime: Compose.Runtime, world: WorldModel): (() -> ())?
					local Host = Facet.host(sceneRuntime)
					Host.Part "Direct" { Parent = Compose.static(world) }
					local stopModel = sceneRuntime.mount(function(): Part
						return Host.Part "Model" {}
					end, world)
					return stopModel
				end,
			}
			Compose.cleanup(function()
				released += 1
			end)
			return w.Host.Frame { bar, badge, stage }
		end, w.engine.new("Folder"))
		local stageNode, barNode, badgeNode = assert(stage), assert(bar), assert(badge)
		expect(Nodes.get(barNode, "Fill1", "Frame").Size.X.Scale):toBe(0.25)
		progress:set(2)
		expect(Nodes.get(barNode, "Fill1", "Frame").Size.X.Scale):toBe(1)
		expect(badgeNode.Text):toBe("99+")
		expect(badgeNode.AutomaticSize):toBe(w.E.AutomaticSize.XY)
		expect(assert(badgeNode:FindFirstChildWhichIsA("UISizeConstraint")).MinSize.X):toBe(24)
		expect((badgeNode:FindFirstChildWhichIsA("UIAspectRatioConstraint"))):toBe(nil)
		count:set(3)
		expect(badgeNode.Text):toBe("3")
		local model = Nodes.get(stageNode, "Model", "Part")
		expect(model.ClassName):toBe("Part")
		local direct = assert(stageNode:FindFirstChild("Direct", true))
		expect(direct.Parent):toBe(model.Parent)
		stop()
		expect(direct.Parent):toBe(nil)
		expect((Nodes.isDestroyed(model))):toBe(true)
		expect(released):toBe(1)
	end)

	case("preserves avatar initials presence rung changes and keyed roster identity", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local rung = Compose.cell<<"compact" | "large" | "regular" | "xsmall">>("compact")
		local presence = Compose.cell<<("away" | "busy" | "inExperience" | "offline" | "online")?>>("online")
		local members: { MediaTypes.AvatarMember } = {
			{ id = "a", name = "Émile Noël" },
			{ id = "b", name = "Bo Lane" },
			{ id = "c", name = "Ada Quill" },
		}
		local roster, selected = Compose.cell(members), 0
		local avatar: TextButton?, group: Frame? = nil, nil
		local stop = w.runtime.mount(function()
			avatar = UI.Avatar { name = "Émile Noël", presence = presence, controlSize = rung }
			group = UI.AvatarGroup {
				items = roster,
				max = 2,
				onOverflow = function()
					selected += 1
				end,
			}
			return w.Host.Frame { avatar, group }
		end, w.engine.new("Folder"))
		w.track(stop)
		local av, grp = assert(avatar), assert(group)
		local initials = Nodes.get(av, "Initials", "TextLabel")
		expect(initials.Text):toBe("ÉN")
		expect(initials.TextScaled):toBe(true)
		expect(initials.AutomaticSize):toBe(w.E.AutomaticSize.None)
		expect(av.Size.X.Offset):toBe(36)
		expect(assert(initials:FindFirstChildWhichIsA("UITextSizeConstraint")).MaxTextSize):toBe(14)
		expect(av.Selectable):toBe(false)
		presence:set("busy")
		rung:set("large")
		expect((av:GetAttribute("AccessibleLabel"))):toBe("Émile Noël, busy")
		expect(av.Size.X.Offset):toBe(56)
		expect(assert(initials:FindFirstChildWhichIsA("UITextSizeConstraint")).MaxTextSize):toBe(22)
		expect(Nodes.get(av, "Presence", "TextLabel"):HasTag("facet-status-error")):toBe(true)
		expect((grp:HasTag("facet-avatar-stack"))):toBe(true)
		local first = Nodes.get(grp, "a", "TextButton")
		roster:set({
			{ id = "b", name = "Bo Lane" },
			{ id = "a", name = "Émile Changed" },
			{ id = "c", name = "Ada Quill" },
		})
		expect((grp:FindFirstChild("a"))):toBe(first)
		expect(Nodes.get(first, "Initials", "TextLabel").Text):toBe("ÉC")
		expect(first.LayoutOrder):toBe(2)
		local overflow = Nodes.get(grp, "Overflow", "TextButton")
		expect(overflow.Text):toBe("+1")
		Nodes.fire(overflow.Activated)
		expect(selected):toBe(1)
	end)

	case("pauses the shared shimmer when all skeletons are hidden", function()
		local w = World.create()
		local baseline = engineLib.connections(w.engine.heartbeat)
		local stop, screen = Nodes.mount(w.runtime, function()
			return w.Host.ScreenGui {
				w.Host.Frame "Hidden" { Visible = false, w.UI.Skeleton "One" {} },
				w.Host.Frame "Shown" { w.UI.Skeleton "Two" { Visible = false } },
			}
		end, w.engine.new("Folder"), "ScreenGui")
		local hidden, shown = Nodes.get(screen, "Hidden", "Frame"), Nodes.get(screen, "Shown", "Frame")
		local one, two = Nodes.get(hidden, "One", "Frame"), Nodes.get(shown, "Two", "Frame")
		local shimmer = Nodes.get(one, "Shimmer", "UIGradient")
		expect(engineLib.connections(w.engine.heartbeat)):toBe(baseline)
		two.Visible = true
		expect(engineLib.connections(w.engine.heartbeat) > baseline):toBe(true)
		hidden.Visible = true
		two.Visible = false
		local before = shimmer.Offset
		w.engine.heartbeat:Fire(0.2)
		expect(shimmer.Offset == before):toBe(false)
		hidden.Visible = false
		expect(engineLib.connections(w.engine.heartbeat)):toBe(baseline)
		one.Parent = shown
		expect(engineLib.connections(w.engine.heartbeat) > baseline):toBe(true)
		screen.Enabled = false
		expect(engineLib.connections(w.engine.heartbeat)):toBe(baseline)
		before = shimmer.Offset
		w.engine.heartbeat:Fire(0.2)
		expect(shimmer.Offset):toBe(before)
		screen.Enabled = true
		expect(engineLib.connections(w.engine.heartbeat) > baseline):toBe(true)
		stop()
		w.stop()
		expect(engineLib.connections(w.engine.heartbeat)):toBe(0)
	end)

	case("animates skeletons with one shared Compose clock and honors reduced motion", function()
		local w = World.create()
		local reduced, level = motionToggle()
		local UI = mediaUI(w, { motionLevel = level })
		local first, one = Nodes.mount(w.runtime, function()
			return UI.Skeleton { form = "line", lines = 3 }
		end, w.engine.new("Folder"), "Frame")
		local listeners = engineLib.connections(w.engine.heartbeat)
		local second, two = Nodes.mount(w.runtime, function()
			return UI.Skeleton { form = "circle" }
		end, w.engine.new("Folder"), "Frame")
		expect((engineLib.connections(w.engine.heartbeat))):toBe(listeners)
		expect(Nodes.get(one, "Placeholder3", "Frame").Size.X.Scale):toBeCloseTo(0.6, 1e-4)
		w.engine.heartbeat:Fire(0.4)
		local gradient = Nodes.get(two, "Shimmer", "UIGradient")
		local previous = gradient.Offset.X
		first()
		w.engine.heartbeat:Fire(0.2)
		expect(gradient.Offset.X > previous):toBe(true)
		reduced:set(true)
		expect(gradient.Enabled):toBe(false)
		previous = gradient.Offset.X
		w.engine.heartbeat:Fire(0.3)
		expect(gradient.Offset.X):toBe(previous)
		reduced:set(false)
		w.engine.heartbeat:Fire(0.2)
		expect(gradient.Enabled):toBe(true)
		expect(gradient.Offset.X ~= previous):toBe(true)
		second()
		w.stop()
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
	end)

	case("keeps indeterminate progress stepping and trails determinate decreases", function()
		local w = World.create()
		local UI = mediaUI(w, { motionLevel = "none" })
		local value = Compose.cell(0.8)
		local bar: Frame?, busy: Frame? = nil, nil
		local stop = w.runtime.mount(function()
			bar = UI.ProgressView { value = value, trail = { delay = 0.2, duration = 0.4 } }
			busy = UI.ProgressView { presentation = "spinner" }
			return w.Host.Frame { bar, busy }
		end, w.engine.new("Folder"))
		local dot = Nodes.get(assert(busy), "Segment1", "Frame")
		local before = dot.BackgroundTransparency
		w.engine.heartbeat:Fire(0.1)
		expect(dot.BackgroundTransparency):toBe(before)
		w.engine.heartbeat:Fire(0.2)
		expect(dot.BackgroundTransparency ~= before):toBe(true)
		value:set(0.2)
		expect(Nodes.get(assert(bar), "Trail", "Frame").Size.X.Scale):toBeCloseTo(0.2, 1e-4)
		stop()
		w.stop()
		expect((engineLib.connections(w.engine.heartbeat))):toBe(0)
	end)
end
