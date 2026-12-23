--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local worlds = require("./lib/content_world")
local fade = require("./lib/fade")
local transitions = require("../src/ui/transition")
local context = require("../src/ui/context")
local pageLayers = require("../src/ui/nav_page_layers")
local engines = require("./lib/native_engine")
local overlay = require("./lib/overlay_world")
local VerifyRoblox = require("@verify/src/roblox")

local function stack(UI: Facet.Controls, spec: Facet.NavigationStackSpec<string>): Frame
	return UI.NavigationStack(spec)
end

local function defineTheme(definition: Facet.ThemeDefinition): Facet.ThemePackage
	local package = Facet.themes.define(definition)
	return assert(package)
end

return function(h: Verify.Harness)
	h:case("steady chrome excludes a delayed heartbeat interval that predates its frame", function()
		local engine = engines.new()
		local now = 0
		engine.clock = function()
			return now
		end
		local runtime = Facet.Roblox.createRuntime(engine)
		local source = Facet.Compose.cell(0)
		local progress: Facet.ReadOnlyValue<number>?
		local root = Facet.Compose.createRootOwner(function()
			local ctx = context(Facet.Compose, runtime, { types = engine.types })
			progress = transitions.paced(
				ctx,
				function(use)
					return use(source)
				end,
				Facet.Compose.cell(false),
				function()
					return 0.3
				end,
				function(value)
					return value
				end,
				true
			)
		end, runtime.reactor)
		source:set(1)
		now = 0.01
		engine.heartbeat:Fire(0.01)
		now = 0.02
		engine.heartbeat:Fire(0.25)
		Verify.expect(math.abs(assert(progress):peek() - 0.02 / 0.3) < 0.00001):toBe(true)
		root.dispose()
		runtime:dispose()
	end)
	local function play(engine: engines.Engine, seconds: number)
		local steps = math.ceil(seconds * 60)
		for _ = 1, steps do
			engine.heartbeat:Fire(seconds / steps)
		end
	end
	for _, variant in { "default", "crossfade", "zoom" } do
		h:case(`a {variant} push yields focus that another surface claims before the page arrives`, function()
			local path = Facet.Compose.cell({} :: { Facet.NavigationEntry<string> })
			local w = worlds.new(function(UI: Facet.Controls)
				return UI.VStack {
					UI.Button "Start" { label = "Start" } :: Instance,
					UI.Button "Hud" { label = "Hud" } :: Instance,
					stack(UI, {
						path = path,
						chrome = "hidden",
						transition = if variant == "zoom"
							then { scale = 0.5 }
							elseif variant == "crossfade" then { seconds = 0.3 }
							else nil,
						root = {
							content = function(): Instance
								return UI.Button "HomeAction" { label = "Home" }
							end,
						},
						destinations = {
							match = {
								content = function(): Instance
									return UI.Button "MatchAction" { label = "Match" }
								end,
							},
						},
					}),
				}
			end)
			w.gui.SelectedObject = w.get("Start", "TextButton")
			path:set({ { id = "match", value = "one" } })
			w.gui.SelectedObject = w.get("Hud", "TextButton")
			for _ = 1, 60 do
				w.engine.heartbeat:Fire(1 / 60)
			end
			local selected = w.gui.SelectedObject
			Verify.expect(if selected then selected.Name else "nil"):toBe("Hud")
			w.stop()
		end)
	end
	local function zoomOf(node: Instance): UIScale?
		local found = node:FindFirstChild("TransitionScale", true)
		return if found and found:IsA("UIScale") then found else nil
	end
	local function near(value: number, expected: number): boolean
		return math.abs(value - expected) < 0.001
	end
	local function textStable(page: Instance): boolean
		local texts = 0
		for _, node in page:GetDescendants() do
			if node:IsA("TextLabel") or node:IsA("TextButton") then
				texts += 1
				local at: Instance? = node
				while at and at ~= page.Parent do
					if at:FindFirstChildWhichIsA("UIScale") then
						return false
					end
					at = at.Parent
				end
			end
		end
		return texts > 0
	end
	local function stackWorld(transition: Facet.Transition, opaque: boolean, theme: Facet.ThemePackage?)
		local path = Facet.Compose.cell({} :: { Facet.NavigationEntry<string> })
		local w = worlds.new(function(UI: Facet.Controls, Host, engine)
			return Host.Frame {
				Name = "Backdrop",
				BackgroundTransparency = if opaque then 0 else 1,
				BackgroundColor3 = engine.types.Color3.new(0.2, 0.3, 0.4),
				Size = engine.types.UDim2.fromScale(1, 1),
				stack(UI, {
					path = path,
					chrome = "hidden",
					transition = transition,
					root = {
						content = function(): Instance
							return UI.Button "HomeAction" { label = "Home" }
						end,
					},
					destinations = {
						details = {
							content = function(): Instance
								return UI.Button "DetailAction" { label = "Detail" }
							end,
						},
					},
				}),
			}
		end, if theme then { theme = theme } else nil)
		return w, path
	end
	h:case("a zoom scales only the page backdrop plate while the content fades at full size", function()
		local w, path = stackWorld({
			scale = 0.5,
			seconds = 0.4,
			ease = function(t: number): number
				return t
			end,
		}, true)
		path:set({ { id = "details", value = "item" } })
		local detail = w.get("DetailAction", "TextButton")
		local page = Nodes.as(detail:FindFirstAncestor("details"), "Frame")
		local plate = assert(page:FindFirstChild("TransitionPlate", true)) :: Frame
		local scale = assert(zoomOf(page))
		Verify.expect(scale.Parent):toBe(plate)
		Verify.expect(near(plate.BackgroundColor3.R, 0.2) and near(plate.BackgroundColor3.B, 0.4)):toBe(true)
		Verify.expect(plate.BackgroundTransparency):toBe(0)
		Verify.expect(plate.AnchorPoint.X + plate.AnchorPoint.Y):toBe(1)
		Verify.expect(textStable(page)):toBe(true)
		Verify.expect(scale.Scale):toBe(0.5)
		play(w.engine, 0.2)
		Verify.expect(near(scale.Scale, 0.75)):toBe(true)
		Verify.expect(near(fade.of(page), 0.5)):toBe(true)
		Verify.expect(textStable(page)):toBe(true)
		Verify.expect(page.Interactable):toBe(false)
		play(w.engine, 0.3)
		Verify.expect(zoomOf(page)):toBe(nil)
		Verify.expect(page:FindFirstChild("TransitionPlate", true)):toBe(nil)
		Verify.expect(fade.groups(page)):toBe(0)
		Verify.expect(fade.of(page)):toBe(0)
		Verify.expect(page.Interactable):toBe(true)
		path:set({})
		play(w.engine, 0.2)
		Verify.expect(w.get("DetailAction", "TextButton")):toBe(detail)
		local leaving = assert(zoomOf(page))
		Verify.expect(near(leaving.Scale, 0.75)):toBe(true)
		Verify.expect(near(fade.of(page), 0.5)):toBe(true)
		Verify.expect(textStable(page)):toBe(true)
		play(w.engine, 0.3)
		Verify.expect(w.find("DetailAction")):toBe(nil)
		Verify.expect(zoomOf(w.screen)):toBe(nil)
		Verify.expect(fade.groups(w.screen)):toBe(0)
		w.stop()
	end)
	h:case("a zoom without an opaque backdrop is a pure fade", function()
		local w, path = stackWorld({ scale = 0.5, seconds = 0.4 }, false)
		path:set({ { id = "details", value = "item" } })
		local page = Nodes.as(w.get("DetailAction", "TextButton"):FindFirstAncestor("details"), "Frame")
		play(w.engine, 0.2)
		Verify.expect(zoomOf(w.screen)):toBe(nil)
		Verify.expect(w.screen:FindFirstChild("TransitionPlate", true)):toBe(nil)
		Verify.expect(fade.of(page) > 0 and fade.of(page) < 1):toBe(true)
		play(w.engine, 0.3)
		Verify.expect(fade.of(page)):toBe(0)
		Verify.expect(fade.groups(w.screen)):toBe(0)
		w.stop()
	end)
	h:case("the default zoom takes its plate range, duration and fade-led curves from theme tokens", function()
		local package = defineTheme({
			metrics = {
				motion = {
					durations = { zoomPresent = 0.5 },
					easing = { zoomFade = "linear", zoomScale = "inQuad" },
					materialize = { zoom = 0.8 },
				},
			},
		})
		local w, path = stackWorld({ scale = true }, true, package)
		path:set({ { id = "details", value = "item" } })
		local page = Nodes.as(w.get("DetailAction", "TextButton"):FindFirstAncestor("details"), "Frame")
		local scale = assert(zoomOf(page))
		Verify.expect(near(scale.Scale, 0.8)):toBe(true)
		play(w.engine, 0.25)
		Verify.expect(near(fade.of(page), 0.5)):toBe(true)
		Verify.expect(near(scale.Scale, 0.85)):toBe(true)
		Verify.expect(textStable(page)):toBe(true)
		play(w.engine, 0.2)
		Verify.expect(zoomOf(page) ~= nil):toBe(true)
		play(w.engine, 0.06)
		Verify.expect(zoomOf(page)):toBe(nil)
		Verify.expect(fade.of(page)):toBe(0)
		w.stop()
	end)
	h:case("the neutral zoom leads with opacity and keeps a small scale range", function()
		local motionTokens = assert(Facet.themes.neutralPackage().metrics.motion)
		local ease = Facet.Compose.easing
		local names: { [string]: (number) -> number } = { outCubic = ease.outCubic, outSine = ease.outSine }
		local fadeEase = assert(names[assert(assert(motionTokens.easing).zoomFade)])
		local scaleEase = assert(names[assert(assert(motionTokens.easing).zoomScale)])
		local from = assert(assert(motionTokens.materialize).zoom)
		local seconds = assert(assert(motionTokens.durations).zoomPresent)
		Verify.expect(from >= 0.85 and from < 1):toBe(true)
		Verify.expect(seconds > 0.22):toBe(true)
		for frame = 1, math.ceil(seconds * 30) do
			local t = math.min(1, frame / 30 / seconds)
			local previous = math.max(0, (frame - 1) / 30 / seconds)
			Verify.expect(fadeEase(t) >= scaleEase(t)):toBe(true)
			Verify.expect((1 - from) * (scaleEase(t) - scaleEase(previous)) < 0.03):toBe(true)
		end
	end)
	h:case("a compact split view zooms only the incoming pane plate while the outgoing pane fades in place", function()
		local column = Facet.Compose.cell("sidebar" :: "sidebar" | "detail")
		local shown = Facet.Compose.cell(true)
		local w = worlds.new(function(UI: Facet.Controls, Host, engine)
			return Host.Frame {
				Name = "Backdrop",
				BackgroundTransparency = 0,
				Size = engine.types.UDim2.fromScale(1, 1),
				UI.NavigationSplitView {
					preferredCompactColumn = column,
					detailVisible = shown,
					detailLabel = false,
					transition = { scale = 0.5 },
					sidebar = function(): Instance
						return UI.Button "File" { label = "File" }
					end,
					detail = function(): Instance
						return UI.Button "Inspector" { label = "Inspector" }
					end,
				},
			}
		end)
		local split = w.get("NavigationSplitView", "Frame")
		w.engine.environment.poke(split, "AbsoluteSize", w.engine.types.Vector2.new(400, 600))
		local sidebar, detail = w.get("Sidebar", "Frame"), w.get("Detail", "Frame")
		local inspector = w.get("Inspector", "TextButton")
		local function scaleOf(pane: Instance): number
			local found = zoomOf(pane)
			return if found then found.Scale else 1
		end
		Verify.expect(sidebar.Visible and zoomOf(sidebar) == nil):toBe(true)
		Verify.expect(detail.Visible):toBe(false)
		column:set("detail")
		Verify.expect(detail.Visible):toBe(true)
		Verify.expect(scaleOf(detail)):toBe(0.5)
		for _ = 1, 5 do
			w.engine.heartbeat:Fire(0.03)
			Verify.expect(scaleOf(sidebar)):toBe(1)
			Verify.expect(textStable(detail)):toBe(true)
			Verify.expect(textStable(sidebar)):toBe(true)
		end
		Verify.expect(scaleOf(detail) > 0.5 and scaleOf(detail) < 1):toBe(true)
		Verify.expect(sidebar.Visible and fade.of(sidebar) > 0):toBe(true)
		play(w.engine, 0.2)
		Verify.expect(zoomOf(detail)):toBe(nil)
		Verify.expect(fade.groups(detail)):toBe(0)
		Verify.expect(sidebar.Visible):toBe(false)
		shown:set(false)
		for _ = 1, 5 do
			w.engine.heartbeat:Fire(0.03)
			Verify.expect(scaleOf(detail)):toBe(1)
			Verify.expect(textStable(detail)):toBe(true)
			Verify.expect(textStable(sidebar)):toBe(true)
		end
		Verify.expect(w.get("Inspector", "TextButton")):toBe(inspector)
		Verify.expect(scaleOf(sidebar) > 0.5 and scaleOf(sidebar) < 1):toBe(true)
		Verify.expect(sidebar.Visible):toBe(true)
		play(w.engine, 0.2)
		Verify.expect(w.find("Inspector")):toBe(nil)
		Verify.expect(zoomOf(split)):toBe(nil)
		Verify.expect(fade.groups(split)):toBe(0)
		w.stop()
	end)
	h:case("a compact split view holds the leaving pane geometry while a tab bar placement flips at push", function()
		local column = Facet.Compose.cell("sidebar" :: "sidebar" | "detail")
		local shown = Facet.Compose.cell(false)
		local roots: { VerifyRoblox.Instance } = {}
		local w = worlds.new(
			function(UI: Facet.Controls, _Host, engine)
				return UI.TabView {
					selection = Facet.Compose.cell("games"),
					placement = function(use: Facet.Use): Facet.TabPlacement
						return if use(shown) then "none" else "bottomBar"
					end,
					tabs = {
						{
							id = "games",
							label = "Games",
							content = function(): Instance
								return UI.NavigationSplitView {
									preferredCompactColumn = column,
									detailVisible = shown,
									detailLabel = false,
									compactBack = Facet.Compose.cell(false),
									transition = { scale = true },
									sidebar = function(): Instance
										return UI.Button "Row" {
											label = "Row",
											Size = engine.types.UDim2.fromScale(1, 0.5),
										}
									end,
									detail = function(): Instance
										return UI.Button "Board" { label = "Board" }
									end,
								}
							end,
						},
						{
							id = "other",
							label = "Other",
							content = function(): Instance
								return UI.Button "Other" { label = "Other" }
							end,
						},
					},
				}
			end,
			nil,
			{
				layout = {
					roots = function()
						return roots
					end,
					viewport = function()
						return { X = 400, Y = 700 }
					end,
				},
			}
		)
		table.insert(roots, VerifyRoblox.assertInstance(w.screen))
		local layout = assert(w.layout)
		layout.step()
		local sidebar, row = w.get("Sidebar", "Frame"), w.get("Row", "TextButton")
		local split = w.get("NavigationSplitView", "Frame")
		local size, at, rowSize, rowAt =
			sidebar.AbsoluteSize, sidebar.AbsolutePosition, row.AbsoluteSize, row.AbsolutePosition
		local before = split.AbsoluteSize
		Verify.expect(size.X > 0 and size.Y > 0 and rowSize.Y > 0):toBe(true)
		w.runtime:batch(function()
			shown:set(true)
			column:set("detail")
		end)
		layout.step()
		Verify.expect(split.AbsoluteSize):toBe(before)
		local frames = 0
		while sidebar.Visible and frames < 60 do
			Verify.expect(sidebar.AbsoluteSize):toBe(size)
			Verify.expect(sidebar.AbsolutePosition):toBe(at)
			Verify.expect(row.AbsoluteSize):toBe(rowSize)
			Verify.expect(row.AbsolutePosition):toBe(rowAt)
			frames += 1
			w.engine.heartbeat:Fire(1 / 60)
			layout.step()
		end
		Verify.expect(frames > 3 and not sidebar.Visible):toBe(true)
		local grown = 0
		while split.AbsoluteSize.Y <= before.Y and grown < 60 do
			grown += 1
			w.engine.heartbeat:Fire(1 / 60)
			layout.step()
		end
		Verify.expect(split.AbsoluteSize.Y > before.Y):toBe(true)
		column:set("sidebar")
		shown:set(false)
		play(w.engine, 0.5)
		layout.step()
		Verify.expect(sidebar.Visible):toBe(true)
		Verify.expect(sidebar.AbsoluteSize):toBe(size)
		Verify.expect(split.AbsoluteSize):toBe(before)
		w.stop()
	end)
	h:case("a following ZoomView grows with the zoom of a revealing split page and shrinks as it leaves", function()
		local column = Facet.Compose.cell("sidebar" :: "sidebar" | "detail")
		local shown = Facet.Compose.cell(false)
		local roots: { VerifyRoblox.Instance } = {}
		local w = worlds.new(
			function(UI: Facet.Controls, Host, engine)
				return UI.NavigationSplitView {
					preferredCompactColumn = column,
					detailVisible = shown,
					detailLabel = false,
					compactBack = Facet.Compose.cell(false),
					transition = { scale = 0.5 },
					sidebar = function(): Instance
						return UI.Button "Row" { label = "Row" }
					end,
					detail = function(): Instance
						return UI.ZoomView "Board" {
							contentSize = engine.types.Vector2.new(400, 400),
							followTransition = true,
							Size = engine.types.UDim2.fromScale(1, 1),
							content = function(): GuiObject
								return Host.Frame "Cells" {
									Size = engine.types.UDim2.fromOffset(400, 400),
								} :: GuiObject
							end,
						}
					end,
				}
			end,
			nil,
			{
				layout = {
					roots = function()
						return roots
					end,
					viewport = function()
						return { X = 400, Y = 700 }
					end,
				},
			}
		)
		table.insert(roots, VerifyRoblox.assertInstance(w.screen))
		local layout = assert(w.layout)
		layout.step()
		w.runtime:batch(function()
			shown:set(true)
			column:set("detail")
		end)
		local function shownScale(): number?
			local board = w.get("Board", "ScrollingFrame")
			local scale = if board then w.get("ZoomScale", "UIScale", board) else nil
			return if scale then scale.Scale :: number else nil
		end
		local samples: { number } = {}
		for _ = 1, 90 do
			w.engine.heartbeat:Fire(1 / 60)
			layout.step()
			local value = shownScale()
			if value then
				table.insert(samples, value)
			end
		end
		local settled = samples[#samples]
		Verify.expect(settled ~= nil and settled > 0):toBe(true)
		local smallest = math.huge
		for _, value in samples do
			smallest = math.min(smallest, value)
		end
		Verify.expect(smallest < settled * 0.75):toBe(true)
		Verify.expect(smallest >= settled * 0.5 - 1e-3):toBe(true)
		column:set("sidebar")
		shown:set(false)
		local leaving = settled
		for _ = 1, 12 do
			w.engine.heartbeat:Fire(1 / 60)
			layout.step()
			leaving = shownScale() or leaving
		end
		Verify.expect(leaving < settled):toBe(true)
		w.stop()
	end)
	h:case(
		"a zoom split page grows its detail from the zoom around its center and leaves the sidebar unscaled",
		function()
			local column = Facet.Compose.cell("sidebar" :: "sidebar" | "detail")
			local shown = Facet.Compose.cell(false)
			local roots: { VerifyRoblox.Instance } = {}
			local w = worlds.new(
				function(UI: Facet.Controls)
					return UI.NavigationSplitView {
						preferredCompactColumn = column,
						detailVisible = shown,
						detailLabel = false,
						compactBack = Facet.Compose.cell(false),
						transition = { zoom = 0.5 },
						sidebar = function(): Instance
							return UI.Button "Row" { label = "Row" }
						end,
						detail = function(): Instance
							return UI.Button "Board" { label = "Board" }
						end,
					}
				end,
				nil,
				{
					layout = {
						roots = function()
							return roots
						end,
						viewport = function()
							return { X = 400, Y = 700 }
						end,
					},
				}
			)
			table.insert(roots, VerifyRoblox.assertInstance(w.screen))
			local layout = assert(w.layout)
			layout.step()
			w.runtime:batch(function()
				shown:set(true)
				column:set("detail")
			end)
			local function zoomIn(name: string): number?
				local pane = w.get(name, "Frame")
				local scale = Nodes.maybe(w.find("TransitionZoom", pane), "UIScale")
				return if scale then scale.Scale else nil
			end
			local smallest = math.huge
			for _ = 1, 90 do
				w.engine.heartbeat:Fire(1 / 60)
				layout.step()
				smallest = math.min(smallest, zoomIn("Detail") or math.huge)
				Verify.expect(zoomIn("Sidebar")):toBe(nil)
			end
			Verify.expect(math.abs(smallest - 0.5) < 0.05):toBe(true)
			Verify.expect(zoomIn("Detail")):toBe(1)
			local content = assert(w.get("TransitionContent", "Frame", w.get("Detail", "Frame")))
			Verify.expect(content.AnchorPoint):toBe(w.engine.types.Vector2.new(0.5, 0.5))
			column:set("sidebar")
			shown:set(false)
			local leaving = 1
			for _ = 1, 12 do
				w.engine.heartbeat:Fire(1 / 60)
				layout.step()
				leaving = math.min(leaving, zoomIn("Detail") or leaving)
			end
			Verify.expect(leaving < 0.9):toBe(true)
			w.stop()
		end
	)
	local stallTheme = defineTheme({ metrics = { motion = { frameLimit = 0.05 } } })
	local function preparedSplit(stalls: boolean?)
		local column = Facet.Compose.cell("sidebar" :: "sidebar" | "detail")
		local shown = Facet.Compose.cell(false)
		local w = overlay.new(function(UI, Host, engine)
			return Host.Frame {
				Name = "Backdrop",
				BackgroundTransparency = 0,
				Size = engine.types.UDim2.fromScale(1, 1),
				UI.NavigationSplitView {
					preferredCompactColumn = column,
					detailVisible = shown,
					detailLabel = false,
					transition = { scale = true },
					sidebar = function(): Instance
						return UI.Button "Row" { label = "Row" }
					end,
					detail = function(): Instance
						return UI.Button "Board" { label = "Board" }
					end,
				},
			}
		end, if stalls then { theme = stallTheme } else nil, { runService = true, preRender = true })
		w.size(w.get("NavigationSplitView", "Frame"), 400, 600)
		w.size(w.get("Sidebar", "Frame"), 400, 600)
		w.advance(0.2, 12)
		w.runtime:batch(function()
			shown:set(true)
			column:set("detail")
		end)
		return w, w.get("Detail", "Frame")
	end
	h:case("a compact split view reveals the incoming pane only after its layout settles", function()
		local w, detail = preparedSplit(true)
		w.size(detail, 360, 600)
		w.advance(0.3)
		local widths = { 380, 400 }
		local revealed = 0
		for frame = 1, 40 do
			if fade.of(detail) < 1 then
				revealed = if revealed == 0 then frame else revealed
				Verify.expect(detail.AbsoluteSize.X):toBe(400)
			end
			w.size(detail, widths[frame] or 400, 600)
			w.advance(1 / 60)
		end
		Verify.expect(revealed > 2):toBe(true)
		Verify.expect(fade.of(detail)):toBe(0)
		w.stop()
	end)
	h:case("a compact split view caps only the first zoom frame after a slow mount", function()
		local w, detail = preparedSplit(true)
		w.size(detail, 400, 600)
		local motion = assert(stallTheme.metrics.motion)
		local seconds, limit = assert(assert(motion.durations).zoomPresent), assert(motion.frameLimit)
		local function opacity(): number
			return 1 - fade.of(detail)
		end
		local waited = 0
		while opacity() == 0 and waited < 2 do
			w.advance(0.25)
			waited += 0.25
		end
		Verify.expect(opacity() > 0 and opacity() < 0.5):toBe(true)
		Verify.expect(zoomOf(detail) ~= nil):toBe(true)
		local remaining = 0
		while opacity() < 1 and remaining < 2 do
			w.advance(1 / 60)
			remaining += 1 / 60
		end
		Verify.expect(remaining >= seconds - limit - 1 / 60):toBe(true)
		Verify.expect(opacity()):toBe(1)
		Verify.expect(w.find("TransitionScale")):toBe(nil)
		w.stop()
	end)
	h:case("a compact split view finishes its zoom on one large step after the first frame", function()
		local w, detail = preparedSplit()
		w.size(detail, 400, 600)
		local function opacity(): number
			return 1 - fade.of(detail)
		end
		local waited = 0
		while opacity() == 0 and waited < 2 do
			w.advance(1 / 60)
			waited += 1 / 60
		end
		Verify.expect(opacity() > 0):toBe(true)
		w.advance(1)
		Verify.expect(opacity()):toBe(1)
		Verify.expect(w.find("TransitionScale")):toBe(nil)
		w.stop()
	end)
	h:case("a split view without a transition changes its compact column at once", function()
		local column = Facet.Compose.cell("sidebar" :: "sidebar" | "detail")
		local w = worlds.new(function(UI: Facet.Controls)
			return UI.NavigationSplitView {
				preferredCompactColumn = column,
				detailLabel = false,
				sidebar = function(): Instance
					return UI.Button "File" { label = "File" }
				end,
				detail = function(): Instance
					return UI.Button "Inspector" { label = "Inspector" }
				end,
			}
		end)
		w.engine.environment.poke(
			w.get("NavigationSplitView", "Frame"),
			"AbsoluteSize",
			w.engine.types.Vector2.new(400, 600)
		)
		column:set("detail")
		Verify.expect(w.get("Detail", "Frame").Visible):toBe(true)
		Verify.expect(w.get("Sidebar", "Frame").Visible):toBe(false)
		Verify.expect(w.get("Detail", "Frame"):IsA("CanvasGroup")):toBe(false)
		Verify.expect(w.find("TransitionScale")):toBe(nil)
		w.stop()
	end)
	h:case("a departing custom page waits for the destination's native preparation", function()
		local C = Facet.Compose
		local engine = engines.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local ctx = context(C, runtime, { types = engine.types, motionLevel = "normal" })
		local ready = C.cell(true)
		local state = C.cell({ index = 1, depthFromTop = 0, top = true, covered = false })
		local phase: Facet.TransitionContext? = nil
		local stop = runtime.mount(function()
			return pageLayers(ctx).layer({}, state, {
				seconds = 0.4,
				ease = function(t: number): number
					return t
				end,
				apply = function(_node: GuiObject, value: Facet.TransitionContext)
					phase = value
				end,
			}, nil, true, nil, ready)
		end, engine.new("Folder"))
		ready:set(false)
		state:set({ index = 1, depthFromTop = 1, top = false, covered = true })
		play(engine, 0.5)
		Verify.expect(assert(phase).isPresented:peek()):toBe(false)
		Verify.expect(assert(phase).progress:peek()):toBe(1)
		ready:set(true)
		play(engine, 0.2)
		Verify.expect(math.abs(assert(phase).progress:peek() - 0.5) < 0.001):toBe(true)
		stop()
		runtime:dispose()
	end)
	h:case("interactive progress follows the pointer, holds endpoints and settles without a jump", function()
		local C = Facet.Compose
		local engine = engines.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local ctx = context(C, runtime, { types = engine.types, motionLevel = "normal" })
		local held = C.cell(nil :: number?)
		local presented = C.cell(true)
		local current: transitions.Motion? = nil
		local stop = runtime.mount(function()
			local moving = transitions.create(ctx, {
				seconds = 0.4,
				progress = held,
				ease = function(t: number): number
					return t
				end,
			}, presented, true)
			current = moving
			local node = ctx.Host.Frame {}
			moving.apply(node)
			return node
		end, engine.new("Folder"))
		local moving = assert(current)
		held:set(0.3)
		Verify.expect(moving.progress:peek()):toBe(0.3)
		play(engine, 2)
		Verify.expect(moving.progress:peek()):toBe(0.3)
		held:set(0.7)
		Verify.expect(moving.progress:peek()):toBe(0.7)
		held:set(nil)
		Verify.expect(moving.progress:peek()):toBe(0.7)
		play(engine, 0.2)
		Verify.expect(math.abs(moving.progress:peek() - 0.85) < 0.001):toBe(true)
		play(engine, 0.3)
		Verify.expect(moving.progress:peek()):toBe(1)
		runtime:batch(function()
			held:set(0)
			presented:set(false)
		end)
		Verify.expect(moving.progress:peek()):toBe(1)
		held:set(1)
		Verify.expect(moving.progress:peek()):toBe(0)
		Verify.expect(moving.completed:peek()):toBe(false)
		runtime:batch(function()
			presented:set(true)
			held:set(nil)
		end)
		Verify.expect(moving.progress:peek()):toBe(0)
		play(engine, 0.5)
		Verify.expect(moving.progress:peek()):toBe(1)
		stop()
		runtime:dispose()
	end)
	h:case("custom transforms stay at rest during hidden native preparation", function()
		local C = Facet.Compose
		local engine = engines.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local ctx = context(C, runtime, { types = engine.types, motionLevel = "normal" })
		local ready = C.cell(false)
		local current: transitions.Motion? = nil
		local stop = runtime.mount(function()
			local moving = transitions.create(ctx, { seconds = 0.4 }, C.cell(true), false, ready)
			current = moving
			local node = ctx.Host.Frame {}
			moving.apply(node)
			return node
		end, engine.new("Folder"))
		local moving = assert(current)
		play(engine, 1)
		Verify.expect(moving.progress:peek()):toBe(1)
		Verify.expect(moving.opacity:peek()):toBe(0)
		ready:set(true)
		Verify.expect(moving.progress:peek()):toBe(0)
		play(engine, 0.5)
		Verify.expect(moving.progress:peek()):toBe(1)
		stop()
		runtime:dispose()
	end)
	h:case("a custom navigation pop retains its page until progress reaches zero", function()
		local path = Facet.Compose.cell({} :: { Facet.NavigationEntry<string> })
		local calls = 0
		local phases: { Facet.TransitionContext } = {}
		local w = worlds.new(function(UI: Facet.Controls)
			return stack(UI, {
				path = path,
				transition = {
					seconds = 0.4,
					apply = function(_node: GuiObject, phase: Facet.TransitionContext)
						calls += 1
						table.insert(phases, phase)
					end,
				},
				root = {
					title = "Home",
					content = function(): Instance
						return UI.Button "HomeAction" { label = "Home" }
					end,
				},
				destinations = {
					details = {
						title = "Details",
						content = function(): Instance
							return UI.Button "DetailAction" { label = "Detail" }
						end,
					},
				},
			})
		end)
		path:set({ { id = "details", value = "item" } })
		play(w.engine, 0.5)
		local detail = w.get("DetailAction", "TextButton")
		local page = Nodes.as(detail:FindFirstAncestor("details"), "Frame")
		local phase = phases[2]
		Verify.expect(phase.progress:peek()):toBe(1)
		path:set({})
		Verify.expect(w.get("DetailAction", "TextButton")):toBe(detail)
		Verify.expect(phase.isPresented:peek()):toBe(false)
		Verify.expect(page.Interactable):toBe(false)
		play(w.engine, 0.2)
		Verify.expect(w.get("DetailAction", "TextButton")):toBe(detail)
		Verify.expect(phase.progress:peek() > 0 and phase.progress:peek() < 1):toBe(true)
		play(w.engine, 0.3)
		Verify.expect(w.find("DetailAction")):toBe(nil)
		Verify.expect(w.get("HomeAction", "TextButton") ~= nil):toBe(true)
		Verify.expect(calls):toBe(2)
		w.stop()
	end)
	h:case("retargets custom tab motion on the same content and restores input at rest", function()
		local selection = Facet.Compose.cell("a")
		local held = Facet.Compose.cell(nil :: number?)
		local calls = 0
		local progress: { [GuiObject]: Facet.TransitionContext } = {}
		local w = worlds.new(function(UI: Facet.Controls)
			return UI.TabView {
				selection = selection,
				placement = "none",
				transition = {
					seconds = 0.4,
					fade = false,
					progress = held,
					ease = function(t: number): number
						return t
					end,
					apply = function(node: GuiObject, phase: Facet.TransitionContext)
						calls += 1
						progress[node] = phase
					end,
				},
				tabs = {
					{
						id = "a",
						content = function(): Instance
							return UI.Button "A" { label = "A" }
						end,
					},
					{
						id = "b",
						content = function(): Instance
							return UI.Button "B" { label = "B" }
						end,
					},
				},
			}
		end)
		local a = w.get("A", "TextButton")
		local wrapper = a.Parent :: GuiObject
		Verify.expect(assert(progress[wrapper]).progress:peek()):toBe(1)
		selection:set("b")
		local b = w.get("B", "TextButton")
		Verify.expect((b:FindFirstAncestor("b") :: GuiObject).Interactable):toBe(false)
		play(w.engine, 0.1)
		Verify.expect(fade.of(Nodes.as(b:FindFirstAncestor("b"), "Frame"))):toBe(0)
		Verify.expect((b:FindFirstAncestor("b") :: GuiObject).Interactable):toBe(false)
		local partial = progress[wrapper].progress:peek()
		Verify.expect(partial > 0 and partial < 1):toBe(true)
		selection:set("a")
		Verify.expect(w.get("A", "TextButton")):toBe(a)
		Verify.expect(progress[wrapper].progress:peek()):toBe(partial)
		play(w.engine, 0.5)
		Verify.expect((a:FindFirstAncestor("a") :: GuiObject).Interactable):toBe(true)
		held:set(1)
		Verify.expect((a:FindFirstAncestor("a") :: GuiObject).Interactable):toBe(false)
		held:set(nil)
		Verify.expect((a:FindFirstAncestor("a") :: GuiObject).Interactable):toBe(true)
		Verify.expect(calls):toBe(2)
		w.stop()
	end)
	h:case("rests custom transforms under live reduced motion and removes a departed tab", function()
		local selection = Facet.Compose.cell("a")
		local phase: Facet.TransitionContext? = nil
		local w = worlds.new(function(UI: Facet.Controls)
			return UI.TabView {
				selection = selection,
				retention = "top",
				transition = {
					seconds = 0.3,
					fade = false,
					apply = function(_node: GuiObject, value: Facet.TransitionContext)
						phase = value
					end,
				},
				tabs = {
					{
						id = "a",
						content = function(): Instance
							return UI.Button "A" { label = "A" }
						end,
					},
					{
						id = "b",
						content = function(): Instance
							return UI.Button "B" { label = "B" }
						end,
					},
				},
			}
		end)
		selection:set("b")
		w.engine.heartbeat:Fire(0.05)
		w.engine.environment.poke(w.gui, "ReducedMotionEnabled", true)
		Verify.expect(assert(phase).progress:peek()):toBe(1)
		local opacity = fade.of(Nodes.as(w.get("B", "TextButton"):FindFirstAncestor("b"), "Frame"))
		Verify.expect(opacity > 0 and opacity < 1):toBe(true)
		play(w.engine, 0.5)
		Verify.expect(w.find("A")):toBe(nil)
		Verify.expect(w.get("B", "TextButton") ~= nil):toBe(true)
		w.stop()
	end)
	h:case("retains a custom sheet until its own exit finishes and reverses a dismissed sheet", function()
		local shown = Facet.Compose.cell(true)
		local calls = 0
		local w = worlds.new(function(UI: Facet.Controls)
			return UI.Sheet {
				isPresented = shown,
				transition = {
					seconds = 0.8,
					fade = false,
					apply = function(_node: GuiObject, _phase: Facet.TransitionContext)
						calls += 1
					end,
				},
				content = function(): Instance
					return UI.Button "Kept" { label = "Kept" }
				end,
			}
		end)
		w.engine.environment.poke(assert(w.find("Modal")), "AbsoluteSize", w.engine.types.Vector2.new(800, 720))
		for _ = 1, 90 do
			w.engine.heartbeat:Fire(1 / 60)
		end
		local content = w.find("Kept")
		Verify.expect(fade.of(Nodes.as(w.find("SheetTransition"), "Frame"))):toBe(0)
		shown:set(false)
		play(w.engine, 0.3)
		Verify.expect(w.find("Kept")):toBe(content)
		Verify.expect(fade.of(Nodes.as(w.find("SheetTransition"), "Frame"))):toBe(0)
		Verify.expect((w.find("SheetTransition") :: GuiObject).Interactable):toBe(false)
		shown:set(true)
		play(w.engine, 0.9)
		Verify.expect(w.find("Kept")):toBe(content)
		Verify.expect(calls):toBe(1)
		shown:set(false)
		play(w.engine, 0.9)
		Verify.expect(w.find("Kept")):toBe(nil)
		w.stop()
	end)
end
