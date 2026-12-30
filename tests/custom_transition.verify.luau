--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local worlds = require("./lib/content_world")
local fade = require("./lib/fade")
local transitions = require("../src/ui/transition")
local context = require("../src/ui/context")
local engines = require("./lib/native_engine")
local VerifyRoblox = require("@verify/src/roblox")
local function stack(UI: Facet.Controls, spec: Facet.NavigationStackSpec<string>): Frame
	return UI.NavigationStack(spec)
end
local function defineTheme(definition: Facet.ThemeDefinition): Facet.ThemePackage
	local package = Nodes.invoke(Facet.themes.define, definition)
	return assert(package)
end

return function(h: Verify.Harness)
	local play = require("./custom_transition_fixtures").play
	local zoomOf = require("./custom_transition_fixtures").zoomOf
	local near = require("./custom_transition_fixtures").near
	local textStable = require("./custom_transition_fixtures").textStable
	local stackWorld = require("./custom_transition_fixtures").stackWorld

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

	for _, variant in { "default", "crossfade", "zoom" } do
		h:case(`a {variant} push yields focus that another surface claims before the page arrives`, function()
			local path = Facet.Compose.cell<<{ Facet.NavigationEntry<string> }>>({})
			local w = worlds.new(function(UI: Facet.Controls)
				return UI.VStack {
					Nodes.as(UI.Button "Start" { label = "Start" }, "Instance"),
					Nodes.as(UI.Button "Hud" { label = "Hud" }, "Instance"),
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
		local plate = Nodes.as(assert(page:FindFirstChild("TransitionPlate", true)), "Frame")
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
		local column = Facet.Compose.cell<<"sidebar" | "detail">>("sidebar")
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
		local column = Facet.Compose.cell<<"sidebar" | "detail">>("sidebar")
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
		local column = Facet.Compose.cell<<"sidebar" | "detail">>("sidebar")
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
								return Nodes.as(
									Host.Frame "Cells" {
										Size = engine.types.UDim2.fromOffset(400, 400),
									},
									"GuiObject"
								)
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
			return if scale then scale.Scale else nil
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

	require("./custom_transition_split_page")(h)

	require("./custom_transition_sheet")(h)
end
