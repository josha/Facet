--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	local Vector3 = require("./lib/native_engine").types.Vector3
	local Facet = require("../src")
	local engines = require("./lib/native_engine")
	local pointerInput = require("./lib/pointer_input")
	local scrollLock = require("../src/ui/scroll_lock")
	type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)

	local function world()
		local engine = engines.new()
		local input = engine.new("UserInputService")
		local runtime: Runtime = Facet.Roblox.createRuntime(engine)
		local UI = Facet.controls(runtime, { types = engine.types, services = { UserInputService = input } })
		local standing = {
			began = engines.connections(input.InputBegan),
			changed = engines.connections(input.InputChanged),
		}
		local screen = engine.new("ScreenGui")
		local playerGui = engine.new("PlayerGui")
		screen.Parent = playerGui
		local root: ScrollingFrame
		local stop = runtime.mount(function()
			root = UI.ScrollView { Name = "Outer", UI.ScrollView { Name = "Middle", UI.ScrollView { Name = "Inner" } } }
			return root
		end, screen)
		local middle = Nodes.as(root:FindFirstChild("Middle"), "ScrollingFrame")
		local inner = Nodes.as(middle:FindFirstChild("Inner"), "ScrollingFrame")
		for _, frame in { root, middle, inner } do
			engine.environment.poke(frame, "AbsoluteWindowSize", engine.types.Vector2.new(100, 100))
			engine.environment.poke(frame, "AbsoluteCanvasSize", engine.types.Vector2.new(100, 300))
			frame.CanvasPosition = engine.types.Vector2.new(0, 100)
		end
		local tile = engine.new("TextButton")
		tile.Parent = inner
		local hits: { Instance } = { tile, inner, middle, root }
		engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
			return hits
		end)
		local function begin(under: { Instance }?, panes: { GuiObject }?): InputObject
			local touch = pointerInput.object(engine, {
				UserInputType = engine.types.Enum.UserInputType.Touch,
				UserInputState = engine.types.Enum.UserInputState.Begin,
				Position = Vector3.new(50, 50, 0),
			})
			hits = under or { tile, inner, middle, root }
			Nodes.fire(input.InputBegan, touch, true)
			for _, pane in panes or {} do
				Nodes.fire(pane.InputBegan, touch)
			end
			return touch
		end
		local function move(touch: InputObject, x: number, y: number)
			touch.UserInputState = engine.types.Enum.UserInputState.Change
			touch.Position = Vector3.new(x, y, 0)
		end
		local function lift(touch: InputObject)
			touch.UserInputState = engine.types.Enum.UserInputState.End
		end
		local function following(touch: InputObject): number
			return engines.connections(touch:GetPropertyChangedSignal("Position"))
				+ engines.connections(touch:GetPropertyChangedSignal("UserInputState"))
		end
		return {
			engine = engine,
			input = input,
			root = root,
			middle = middle,
			inner = inner,
			screen = screen,
			playerGui = playerGui,
			begin = begin,
			move = move,
			lift = lift,
			following = following,
			tile = tile,
			standing = standing,
			stop = stop,
		}
	end

	verifyHarness:suite("native nested scroll handoff", function()
		for _, touch in { false, true } do
			verifyHarness:case(
				`a Sheet shield blocks {if touch then "touch" else "wheel"} input to nested background panes until it closes`,
				function(check)
					local w = require("./lib/modal_scroll_world")("Sheet")
					check:defer(w.stop)
					local before = w.list.CanvasPosition.Y
					w.open:set(true)
					w.settle()
					w.scroll(touch)
					Verify.expect(w.list.CanvasPosition.Y):toBe(before)
					Verify.expect(w.page.CanvasPosition.Y):toBe(0)
					Verify.expect(w.open:peek()):toBe(true)
					w.open:set(false)
					w.settle()
					w.scroll(touch)
					Verify.expect(w.list.CanvasPosition.Y > before):toBe(true)
					Verify.expect(w.page.CanvasPosition.Y):toBe(0)
				end
			)
		end
		verifyHarness:case("overlapping gesture holds retain each scroller's original state", function()
			local w = world()
			w.middle.Active = false
			w.root.ScrollingEnabled = false
			local first = scrollLock.holdAncestors(w.inner)
			local second = scrollLock.holdAncestors(w.inner)
			Verify.expect(w.root.Active):toBe(true)
			Verify.expect(w.middle.ScrollingEnabled):toBe(false)
			first()
			Verify.expect(w.root.Active):toBe(true)
			Verify.expect(w.middle.ScrollingEnabled):toBe(false)
			second()
			Verify.expect(w.root.Active):toBe(true)
			Verify.expect(w.root.ScrollingEnabled):toBe(false)
			Verify.expect(w.middle.Active):toBe(false)
			Verify.expect(w.middle.ScrollingEnabled):toBe(true)
			w.stop()
		end)
		verifyHarness:case("keeps a moving inner pane, then yields at either edge until touch release", {
			id = "native_scroll_chain::native nested scroll handoff::keeps a moving inner pane, then yields at either edge until touch release",
			run = function()
				for _, bottom in { false, true } do
					local w = world()
					local touch = w.begin()
					local direction = if bottom then -1 else 1
					w.move(touch, 50, 50 + direction * 20)
					Verify.expect(w.inner.ScrollingEnabled):toBe(true)
					w.inner.CanvasPosition = w.engine.types.Vector2.new(0, if bottom then 200 else 0)
					w.move(touch, 50, 50 + direction * 40)
					Verify.expect(w.inner.ScrollingEnabled):toBe(false)
					Verify.expect(w.middle.ScrollingEnabled and w.root.ScrollingEnabled):toBe(true)
					w.lift(touch)
					Verify.expect(w.inner.ScrollingEnabled):toBe(true)
					w.stop()
				end
			end,
		})

		verifyHarness:case("passes an exhausted intermediate pane and respects the scroll axis", {
			id = "native_scroll_chain::native nested scroll handoff::passes an exhausted intermediate pane and respects the scroll axis",
			run = function()
				local w = world()
				w.root.ScrollingDirection = w.engine.types.Enum.ScrollingDirection.X
				w.engine.environment.poke(w.root, "AbsoluteCanvasSize", w.engine.types.Vector2.new(300, 100))
				w.root.CanvasPosition = w.engine.types.Vector2.new(100, 0)
				local touch = w.begin()
				w.move(touch, 20, 50)
				Verify.expect(w.inner.ScrollingEnabled or w.middle.ScrollingEnabled):toBe(false)
				Verify.expect(w.root.ScrollingEnabled):toBe(true)
				w.lift(touch)
				Verify.expect(w.inner.ScrollingEnabled and w.middle.ScrollingEnabled):toBe(true)
				w.stop()
			end,
		})

		verifyHarness:case("keeps root elasticity when no ancestor can move and yields empty panes", {
			id = "native_scroll_chain::native nested scroll handoff::keeps root elasticity when no ancestor can move and yields empty panes",
			run = function()
				local w = world()
				local frames: { ScrollingFrame } = { w.inner, w.middle, w.root }
				for _, frame in frames do
					frame.CanvasPosition = w.engine.types.Vector2.zero
				end
				w.engine.environment.poke(w.inner, "AbsoluteCanvasSize", w.inner.AbsoluteWindowSize)
				local touch = w.begin()
				w.move(touch, 50, 80)
				Verify.expect(w.inner.ScrollingEnabled and w.middle.ScrollingEnabled):toBe(true)
				w.root.CanvasPosition = w.engine.types.Vector2.new(0, 100)
				w.move(touch, 50, 100)
				Verify.expect(w.inner.ScrollingEnabled or w.middle.ScrollingEnabled):toBe(false)
				w.lift(touch)
				w.stop()
			end,
		})

		verifyHarness:case("does not escape a disabled ancestor or release a concurrent gesture hold", {
			id = "native_scroll_chain::native nested scroll handoff::does not escape a disabled ancestor or release a concurrent modal lock",
			run = function()
				local w = world()
				w.inner.CanvasPosition = w.engine.types.Vector2.zero
				w.middle.ScrollingEnabled = false
				local touch = w.begin()
				w.move(touch, 50, 80)
				Verify.expect(w.inner.ScrollingEnabled):toBe(true)
				w.middle.ScrollingEnabled = true
				w.move(touch, 50, 100)
				Verify.expect(w.inner.ScrollingEnabled):toBe(false)
				local release = scrollLock.holdAncestors(w.inner)
				w.lift(touch)
				Verify.expect(w.inner.ScrollingEnabled):toBe(true)
				Verify.expect(w.middle.ScrollingEnabled or w.root.ScrollingEnabled):toBe(false)
				release()
				Verify.expect(w.inner.ScrollingEnabled and w.middle.ScrollingEnabled and w.root.ScrollingEnabled)
					:toBe(true)
				w.stop()
			end,
		})

		verifyHarness:case("does not scroll through an overlay or an unowned scrolling frame", {
			id = "native_scroll_chain::native nested scroll handoff::does not scroll through an overlay or an unowned scrolling frame",
			run = function()
				for _, className in { "TextButton", "ScrollingFrame" } do
					local w = world()
					w.inner.CanvasPosition = w.engine.types.Vector2.zero
					local blocker = w.engine.new(className)
					blocker.Parent = w.screen
					local touch = w.begin({ blocker, w.inner, w.middle, w.root })
					Verify.expect((w.following(touch))):toBe(0)
					w.move(touch, 50, 80)
					Verify.expect(w.inner.ScrollingEnabled and w.middle.ScrollingEnabled):toBe(true)
					w.lift(touch)
					w.stop()
				end
			end,
		})

		verifyHarness:case(
			"a touch reported on a child and on its pane chains once; one inside an unowned pane does not chain",
			{
				id = "native_scroll_chain::native nested scroll handoff::a touch reported on a child and on its pane chains once; one inside an unowned pane does not chain",
				run = function()
					local w = world()
					w.inner.CanvasPosition = w.engine.types.Vector2.zero
					local label = w.engine.new("TextLabel")
					label.Parent = w.inner
					local touch = w.begin({ label, w.inner, w.middle, w.root }, { w.inner, w.middle, w.root })
					Verify.expect((w.following(touch))):toBe(2)
					w.move(touch, 50, 80)
					Verify.expect(w.inner.ScrollingEnabled):toBe(false)
					w.lift(touch)
					Verify.expect(w.inner.ScrollingEnabled and w.middle.ScrollingEnabled):toBe(true)
					local unowned = w.engine.new("ScrollingFrame")
					unowned.Parent = w.inner
					local tile = w.engine.new("TextButton")
					tile.Parent = unowned
					local nested = w.begin({ tile, unowned, w.inner, w.middle, w.root })
					Verify.expect((w.following(nested))):toBe(0)
					w.move(nested, 50, 80)
					Verify.expect(w.inner.ScrollingEnabled and w.middle.ScrollingEnabled):toBe(true)
					w.lift(nested)
					w.stop()
				end,
			}
		)

		verifyHarness:case("descendants add no listeners, and a moved node chains for its new pane", {
			id = "native_scroll_chain::native nested scroll handoff::descendants add no listeners, and a moved node chains for its new pane",
			run = function()
				local w = world()
				w.inner.CanvasPosition = w.engine.types.Vector2.zero
				local base = w.engine.census().connections
				local labels: { Instance } = {}
				for index = 1, 200 do
					local label = w.engine.new("TextLabel")
					label.Name = `Row{index}`
					label.Parent = w.inner
					labels[index] = label
				end
				Verify.expect(w.engine.census().connections):toBe(base)
				local listened = 0
				for _, label in labels do
					if label:IsA("GuiObject") then
						listened += engines.connections(label.InputBegan)
					end
				end
				Verify.expect(listened):toBe(0)
				for _, label in labels do
					label.Parent = nil
				end
				Verify.expect(w.engine.census().connections):toBe(base)
				local label = w.engine.new("TextLabel")
				label.Parent = w.inner
				local touch = w.begin({ label, w.inner, w.middle, w.root })
				Verify.expect((w.following(touch))):toBe(2)
				w.lift(touch)
				local unowned = w.engine.new("ScrollingFrame")
				unowned.Parent = w.inner
				label.Parent = unowned
				local moved = w.begin({ label, unowned, w.inner, w.middle, w.root })
				Verify.expect((w.following(moved))):toBe(0)
				w.lift(moved)
				w.stop()
			end,
		})

		verifyHarness:case("releases gesture connections on cancellation, focus loss and disposal", {
			id = "native_scroll_chain::native nested scroll handoff::releases gesture connections on cancellation, focus loss and disposal",
			run = function()
				for _, reason in { "cancel", "blur", "dispose" } do
					local w = world()
					w.inner.CanvasPosition = w.engine.types.Vector2.zero
					local baseline = engines.connections(w.input.InputChanged)
					local focus = engines.connections(w.input.WindowFocusReleased)
					local touch = w.begin()
					w.move(touch, 50, 80)
					Verify.expect(w.inner.ScrollingEnabled):toBe(false)
					Verify.expect(w.following(touch) > 0):toBe(true)
					if reason == "cancel" then
						touch.UserInputState = w.engine.types.Enum.UserInputState.Cancel
					elseif reason == "blur" then
						Nodes.fire(w.input.WindowFocusReleased)
					else
						w.stop()
					end
					if reason ~= "dispose" then
						Verify.expect(w.inner.ScrollingEnabled):toBe(true)
						Verify.expect((engines.connections(w.input.InputChanged))):toBe(baseline)
						Verify.expect((engines.connections(w.input.WindowFocusReleased))):toBe(focus)
						w.stop()
					end
					Verify.expect((w.following(touch))):toBe(0)
					Verify.expect((engines.connections(w.input.InputChanged))):toBe(w.standing.changed)
					Verify.expect((engines.connections(w.input.InputBegan))):toBe(w.standing.began)
				end
			end,
		})
	end)
end
