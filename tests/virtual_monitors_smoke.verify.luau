--!strict
local Nodes = require("./lib/nodes")
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local Facet = require("../src")
local engineModule = require("./lib/native_engine")
local modelModule = require("../examples/virtual_monitors/model")
local screens = require("../examples/virtual_monitors/screens")
local overlay = require("./lib/overlay_world")
local nativeDrag = require("./lib/native_drag")
local pointerInput = require("./lib/pointer_input")
local spatial = require("../examples/virtual_monitors/spatial")

local function hasPaintedRow(feed: ScrollingFrame): boolean
	local layer = assert(feed:FindFirstChild("Items"))
	for _, slot in layer:GetChildren() do
		if slot:IsA("Frame") then
			local offset = slot.Position.Y.Offset - feed.CanvasPosition.Y
			if offset < feed.AbsoluteWindowSize.Y and offset + slot.Size.Y.Offset > 0 then
				return true
			end
		end
	end
	return false
end

return function(harness: Verify.Harness)
	harness:case("a ScrollView sinks input before a monitor ClickDetector", {
		id = "virtual_monitors_smoke::a ScrollView sinks input before a monitor ClickDetector",
		run = function()
			local world = overlay.new(function(UI)
				return UI.ScrollView { Name = "MonitorViewport" }
			end)
			Verify.expect(Nodes.as(Nodes.find(world.screen, "MonitorViewport"), "ScrollingFrame").Active):toBe(true)
			world.stop()
		end,
	})
	harness:case("sorting at the top keeps a painted row in the native viewport", {
		id = "virtual_monitors_smoke::sorting at the top keeps a painted row in the native viewport",
		run = function()
			local rows = Compose.cell({ "a", "b", "c", "d", "e", "f", "g", "h" })
			local world = overlay.new(function(UI, Host)
				local spec: Facet.KeyedCollectionSpec<string, string> = {
					Name = "Feed",
					from = rows,
					key = function(value)
						return value
					end,
					itemSize = 100,
					CanvasPosition = function()
						return require("./lib/native_engine").types.Vector2.zero
					end,
					render = function(current)
						return Host.Frame { Name = current:peek() }
					end,
				}
				return UI.VirtualList(spec)
			end)
			local feed = Nodes.as(Nodes.find(world.screen, "Feed"), "ScrollingFrame")
			world.engine.environment.poke(feed, "AbsoluteWindowSize", world.Vector2.new(389, 100))
			world.advance(0.1, 6)
			rows:set({ "h", "g", "f", "e", "d", "c", "b", "a" })
			world.advance(0.1, 6)
			local visible = false
			for _, slot in assert(Nodes.get(feed, "Items", "Frame"):GetChildren()) do
				if slot:IsA("Frame") then
					local offset = slot.Position.Y.Offset - feed.CanvasPosition.Y
					visible = visible or (offset < 100 and offset + slot.Size.Y.Offset > 0)
				end
			end
			Verify.expect(visible):toBe(true)
			world.stop()
		end,
	})
	harness:case("a compact Spatial monitor keeps its mode toolbar when scrolled", {
		id = "virtual_monitors_smoke::a compact Spatial monitor keeps its mode toolbar when scrolled",
		run = function()
			local engine = engineModule.new()
			local runtime = Roblox.createRuntime(engine)
			local target = engine.new("ScreenGui")
			local owner = Compose.createRootOwner(function()
				local model = modelModule.new(Compose)
				Compose.cleanup(model.dispose)
				local views = screens.create(
					Facet,
					runtime,
					{ model = model, types = engine.types, spatial = true, motionLevel = "none" }
				)
				local stop, mounted = Nodes.mount(runtime, views.Discover, target, "Frame")
				local node = mounted :: Frame
				engine.environment.poke(
					FixtureRoblox.assertInstance(node),
					"AbsoluteSize",
					engine.types.Vector2.new(389, 271)
				)
				model.discoveryScroll:set(200)
				Verify.expect((node:FindFirstChild("Header", true) :: GuiObject).Visible):toBe(true)
				stop()
			end, runtime.reactor)
			owner.dispose()
			runtime:dispose()
		end,
	})
	harness:case("a new collection scroll request overrides sorting anchor retention", {
		id = "virtual_monitors_smoke::a new collection scroll request overrides sorting anchor retention",
		run = function()
			local rows = Compose.cell({ "a", "b", "c", "d", "e", "f" })
			local request = Compose.cell(0)
			local world = overlay.new(function(UI, Host)
				local spec: Facet.IdentityCollectionSpec<string> = {
					Name = "Feed",
					from = rows,
					itemSize = 100,
					CanvasPosition = function(use)
						use(request)
						return require("./lib/native_engine").types.Vector2.zero
					end,
					render = function()
						return Host.Frame {}
					end,
				}
				return UI.VirtualList(spec)
			end)
			local feed = Nodes.as(Nodes.find(world.screen, "Feed"), "ScrollingFrame")
			world.engine.environment.poke(feed, "AbsoluteWindowSize", world.Vector2.new(389, 200))
			world.advance(0.1, 6)
			feed.CanvasPosition = world.Vector2.new(0, 200)
			rows:set({ "f", "e", "d", "c", "b", "a" })
			request:set(1)
			world.advance(0.1, 6)
			Verify.expect(feed.CanvasPosition.Y):toBe(0)
			world.stop()
		end,
	})
	harness:case("an attached count badge sits on the corner of its host", {
		id = "virtual_monitors_smoke::an attached count badge sits on the corner of its host",
		run = function()
			local world = overlay.new(function(UI)
				return UI.badged(UI.Button { Name = "Saved", label = "Saved" }, 1)
			end)
			local seal = Nodes.as(Nodes.find(world.screen, "CornerBadge"), "TextLabel")
			Verify.expect(seal.AnchorPoint):toBe(world.engine.types.Vector2.new(0.5, 0.5))
			Verify.expect(Nodes.as(seal.Parent, "Frame").Position.Y.Scale):toBe(0)
			world.stop()
		end,
	})
	harness:case("a stationary press on draggable card artwork activates its card once", {
		id = "virtual_monitors_smoke::a stationary press on draggable card artwork activates its card once",
		run = function()
			local activations = 0
			local world = overlay.new(function(UI, Host)
				return UI.Card {
					title = "Afterlight",
					onActivate = function()
						activations += 1
					end,
					artwork = function()
						local artwork = Host.Frame { Name = "Artwork" }
						UI.draggable(artwork, { payload = "1" })
						return artwork
					end,
				}
			end)
			local artwork =
				Nodes.as(Nodes.as(Nodes.find(world.screen, "FacetDragDetector"), "UIDragDetector").Parent, "Frame")
			world.engine.environment.poke(artwork, "AbsolutePosition", world.Vector2.zero)
			world.engine.environment.poke(artwork, "AbsoluteSize", world.Vector2.new(100, 100))
			nativeDrag.measure(artwork, world.engine.environment)
			local press = pointerInput.object(world.engine, {
				UserInputType = world.Enum.UserInputType.MouseButton1,
				UserInputState = world.Enum.UserInputState.Begin,
				Position = world.engine.types.Vector3.new(50, 50, 0),
			})
			nativeDrag.press(artwork, press)
			press.UserInputState = world.Enum.UserInputState.End
			nativeDrag.finish(world.input, press)
			Verify.expect(activations):toBe(1)
			Nodes.fire(Nodes.as(Nodes.find(world.screen, "Body"), "TextButton").Activated, press, 1)
			Verify.expect(activations):toBe(1)
			press.UserInputState = world.Enum.UserInputState.Begin
			press.UserInputState = world.Enum.UserInputState.End
			Nodes.fire(Nodes.as(Nodes.find(world.screen, "Body"), "TextButton").Activated, press, 1)
			Verify.expect(activations):toBe(2)
			world.stop()
		end,
	})
	harness:case("Discover requests another batch at the displayed result end", {
		id = "virtual_monitors_smoke::Discover requests another batch at the displayed result end",
		run = function()
			local owner = Compose.createRootOwner(function()
				local model = modelModule.new(Compose)
				Compose.cleanup(model.dispose)
				model.catalog.seen(3, 36)
				model.catalog.step()
				Verify.expect(#model.catalog.items:peek()):toBe(36)
				model.catalog.seen(35, 36)
				model.catalog.step()
				Verify.expect(#model.catalog.items:peek()):toBe(72)
			end)
			owner.dispose()
		end,
	})
	harness:case("sorted Discover does not load while the top viewport is idle", {
		id = "virtual_monitors_smoke::sorted Discover does not load while the top viewport is idle",
		run = function()
			local engine = engineModule.new()
			local runtime = Roblox.createRuntime(engine)
			local target = engine.new("ScreenGui")
			local owner = Compose.createRootOwner(function()
				local model = modelModule.new(Compose)
				Compose.cleanup(model.dispose)
				model.mode:set("Screen")
				local views =
					screens.create(Facet, runtime, { model = model, types = engine.types, motionLevel = "none" })
				local stop, node = Nodes.mount(runtime, views.Discover, target, "Frame")
				local grid = (node :: Instance):FindFirstChild("Games", true) :: ScrollingFrame
				engine.environment.poke(
					FixtureRoblox.assertInstance(grid),
					"AbsoluteWindowSize",
					engine.types.Vector2.new(389, 350)
				)
				model.step(1 / 60, false)
				model.sort:set("rating")
				for _ = 1, 10 do
					model.step(1 / 60, false)
					engine.heartbeat:Fire(1 / 60)
				end
				local count = #model.catalog.items:peek()
				for _ = 1, 60 do
					model.step(1 / 60, false)
					engine.heartbeat:Fire(1 / 60)
					Verify.expect(#model.catalog.items:peek()):toBe(count)
				end
				grid.CanvasPosition = engine.types.Vector2.new(0, 500)
				model.sort:set("recommended")
				for _ = 1, 10 do
					model.step(1 / 60, false)
					engine.heartbeat:Fire(1 / 60)
					grid = (node :: Instance):FindFirstChild("Games", true) :: ScrollingFrame
					Verify.expect(grid.CanvasPosition.Y):toBe(0)
					Verify.expect(hasPaintedRow(grid)):toBe(true)
				end
				grid.CanvasPosition = engine.types.Vector2.new(0, 500)
				model.genre:set("Adventure")
				for _ = 1, 10 do
					model.step(1 / 60, false)
					engine.heartbeat:Fire(1 / 60)
				end
				grid = (node :: Instance):FindFirstChild("Games", true) :: ScrollingFrame
				Verify.expect(grid.CanvasPosition.Y):toBe(0)
				Verify.expect(hasPaintedRow(grid)):toBe(true)
				for _, query in { "Afterlight", "" } do
					grid.CanvasPosition = engine.types.Vector2.new(0, 500)
					model.query:set(query)
					for _ = 1, 10 do
						model.step(1 / 60, false)
						engine.heartbeat:Fire(1 / 60)
						Verify.expect(grid.CanvasPosition.Y):toBe(0)
						Verify.expect(hasPaintedRow(grid)):toBe(true)
					end
				end
				stop()
			end, runtime.reactor)
			owner.dispose()
			runtime:dispose()
		end,
	})
end
