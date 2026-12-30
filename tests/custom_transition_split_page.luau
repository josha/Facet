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
local VerifyRoblox = require("@verify/src/roblox")
local function stack(UI: Facet.Controls, spec: Facet.NavigationStackSpec<string>): Frame
	return UI.NavigationStack(spec)
end

return function(h: Verify.Harness)
	local play = require("./custom_transition_fixtures").play
	local zoomOf = require("./custom_transition_fixtures").zoomOf
	local stallTheme = require("./custom_transition_fixtures").stallTheme
	local preparedSplit = require("./custom_transition_fixtures").preparedSplit

	h:case(
		"a zoom split page grows its detail from the zoom around its center and leaves the sidebar unscaled",
		function()
			local column = Facet.Compose.cell<<"sidebar" | "detail">>("sidebar")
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
		local column = Facet.Compose.cell<<"sidebar" | "detail">>("sidebar")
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
		local held = C.cell<<number?>>(nil)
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
		local path = Facet.Compose.cell<<{ Facet.NavigationEntry<string> }>>({})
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
		local held = Facet.Compose.cell<<number?>>(nil)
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
		local wrapper = Nodes.as(a.Parent, "GuiObject")
		Verify.expect(assert(progress[wrapper]).progress:peek()):toBe(1)
		selection:set("b")
		local b = w.get("B", "TextButton")
		Verify.expect((Nodes.as(b:FindFirstAncestor("b"), "GuiObject")).Interactable):toBe(false)
		play(w.engine, 0.1)
		Verify.expect(fade.of(Nodes.as(b:FindFirstAncestor("b"), "Frame"))):toBe(0)
		Verify.expect((Nodes.as(b:FindFirstAncestor("b"), "GuiObject")).Interactable):toBe(false)
		local partial = progress[wrapper].progress:peek()
		Verify.expect(partial > 0 and partial < 1):toBe(true)
		selection:set("a")
		Verify.expect(w.get("A", "TextButton")):toBe(a)
		Verify.expect(progress[wrapper].progress:peek()):toBe(partial)
		play(w.engine, 0.5)
		Verify.expect((Nodes.as(a:FindFirstAncestor("a"), "GuiObject")).Interactable):toBe(true)
		held:set(1)
		Verify.expect((Nodes.as(a:FindFirstAncestor("a"), "GuiObject")).Interactable):toBe(false)
		held:set(nil)
		Verify.expect((Nodes.as(a:FindFirstAncestor("a"), "GuiObject")).Interactable):toBe(true)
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
end
