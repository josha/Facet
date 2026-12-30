--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local Shared = require("../src/ui/types")
local engineLib = require("./lib/native_engine")
local travelEngine = require("../src/ui/travel_engine")
local context = require("../src/ui/context")
local NavigationProps = require("../src/ui/navigation_props")

return function(harness: Verify.Harness)
	harness:case("Travel owns style links added after the portal mounts", function(t)
		local native, fixture = engineLib.new()
		local tracking = fixture.track()
		t:defer(tracking.stop)
		local runtime = Facet.Roblox.createRuntime(native)
		local screen = native.new("ScreenGui")
		screen.Parent = native.new("Folder")
		local slot = native.new("Frame")
		slot.Parent = screen
		native.environment.poke(slot, "AbsoluteSize", native.types.Vector2.new(60, 60))
		local visual: Frame? = nil
		local stop = runtime.mount(function()
			local UI = Facet.controls(runtime, { types = native.types, overlayParent = screen })
			local Host = Facet.host(runtime)
			return UI.Travel {
				destination = slot,
				content = function(): GuiObject
					local face = Host.Frame {}
					visual = face
					return face
				end,
			}
		end, screen)
		t:defer(function()
			stop()
			runtime:dispose()
		end)
		local holder: Folder? = nil
		for _, node in tracking.created do
			if node:IsA("Folder") then
				local folder = Nodes.as(node, "Folder")
				if folder.Name == "TravelPortal" then
					holder = folder
				end
			end
		end
		local source = native.new("StyleLink")
		local first, second = native.new("StyleSheet"), native.new("StyleSheet")
		source.StyleSheet = first
		source.Parent = assert(holder)
		local copy = Nodes.as(assert(assert(visual):FindFirstChildWhichIsA("StyleLink")), "StyleLink")
		t:expect(copy.StyleSheet):toBe(first)
		source.StyleSheet = second
		t:expect(copy.StyleSheet):toBe(second)
		stop()
		t:expect(engineLib.connections(source.Changed)):toBe(0)
	end)

	harness:case("arc travel escapes clipping above a shared slot container", function(t)
		for _, clipAt in { "rack", "items" } do
			local native = engineLib.new()
			local runtime = Facet.Roblox.createRuntime(native)
			local screen: ScreenGui = native.new("ScreenGui")
			screen.Parent = native.new("Folder")
			local rack: ScrollingFrame = native.new("ScrollingFrame")
			local items: Frame = native.new("Frame")
			local first: GuiObject = native.new("Frame")
			local second: GuiObject = native.new("Frame")
			rack.Parent, items.Parent = screen, rack
			first.Parent, second.Parent = items, items
			rack.ClipsDescendants = clipAt == "rack"
			items.ClipsDescendants = clipAt == "items"
			native.environment.poke(
				FixtureRoblox.assertInstance(first),
				"AbsolutePosition",
				native.types.Vector2.new(20, 70)
			)
			native.environment.poke(
				FixtureRoblox.assertInstance(second),
				"AbsolutePosition",
				native.types.Vector2.new(180, 70)
			)
			native.environment.poke(
				FixtureRoblox.assertInstance(first),
				"AbsoluteSize",
				native.types.Vector2.new(44, 44)
			)
			native.environment.poke(
				FixtureRoblox.assertInstance(second),
				"AbsoluteSize",
				native.types.Vector2.new(44, 44)
			)
			local destination = Facet.Compose.cell(first)
			local visual: GuiObject? = nil
			local starts = 0
			local stop = runtime.mount(function()
				local UI = Facet.controls(runtime, { types = native.types })
				return UI.Travel {
					destination = destination,
					path = "arc",
					lift = true,
					stagger = 2,
					onStarted = function()
						starts += 1
					end,
					content = function(): GuiObject
						local face = UI.Text { text = "E" }
						visual = face
						return face
					end,
				}
			end, items)
			t:defer(function()
				stop()
				runtime:dispose()
			end)
			destination:set(second)
			local face = assert(visual)
			t:expect(face:IsDescendantOf(rack)):toBe(false)
			t:expect(face.Parent ~= first and face.Parent ~= second):toBe(true)
			first.Visible = false
			native.heartbeat:Fire(0.001)
			t:expect(starts):toBe(0)
			t:expect(face.Visible):toBe(true)
			native.heartbeat:Fire(0.12)
			t:expect(face.Position.Y.Offset < 70):toBe(true)
			for _ = 1, 60 do
				native.heartbeat:Fire(1 / 60)
			end
			t:expect(face.Parent == second):toBe(true)
		end
	end)

	harness:case("Travel keeps automatic text at the slot size throughout motion", function(t)
		local native = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(native)
		local screen = native.new("ScreenGui")
		local first, second = native.new("Frame"), native.new("Frame")
		first.Parent, second.Parent = screen, screen
		native.environment.poke(FixtureRoblox.assertInstance(first), "AbsoluteSize", native.types.Vector2.new(48, 48))
		native.environment.poke(FixtureRoblox.assertInstance(second), "AbsoluteSize", native.types.Vector2.new(64, 64))
		native.environment.poke(second, "AbsolutePosition", native.types.Vector2.new(200, 100))
		local destination = Facet.Compose.cell<<GuiObject>>(first)
		local visual: GuiObject? = nil
		local stop = runtime.mount(function()
			local UI = Facet.controls(runtime, { types = native.types, overlayParent = screen })
			return UI.Travel {
				destination = destination,
				content = function(): GuiObject
					local text = UI.Text { text = "E" }
					visual = text
					return text
				end,
			}
		end, screen)
		t:defer(function()
			stop()
			runtime:dispose()
		end)
		destination:set(second)
		for _ = 1, 60 do
			native.heartbeat:Fire(1 / 60)
			t:expect(assert(visual).AutomaticSize):toBe(native.types.Enum.AutomaticSize.None)
			t:expect(assert(visual).Size.Y.Offset >= 48):toBe(true)
		end
	end)

	harness:case("segmented controls reserve the native wrapped line extent", function(t)
		local native = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(native)
		local stop, root = Nodes.mount(runtime, function()
			local UI = Facet.controls(runtime, { types = native.types })
			local swatches: Facet.PickerOption = { value = "a", label = "Swatches" }
			local spectrum: Facet.PickerOption = { value = "b", label = "Spectrum" }
			local sliders: Facet.PickerOption = { value = "c", label = "Sliders" }
			local bricks: Facet.PickerOption = { value = "d", label = "Bricks" }
			local spec: NavigationProps.SinglePickerSpecInput<string> = {
				style = "segmented",
				selected = Facet.Compose.cell("a"),
				Size = native.types.UDim2.fromOffset(341, 44),
				options = { swatches, spectrum, sliders, bricks },
			}
			return UI.Picker(spec)
		end, native.new("ScreenGui"), "ScrollingFrame")
		t:defer(function()
			stop()
			runtime:dispose()
		end)
		local picker = root
		local layout = Nodes.as(assert(picker:FindFirstChildWhichIsA("UIListLayout")), "UIListLayout")
		local measured = layout
		for _, height in { 92, 140, 44 } do
			native.environment.poke(
				FixtureRoblox.assertInstance(measured),
				"AbsoluteContentSize",
				native.types.Vector2.new(341, height)
			)
			t:expect(picker.Size.Y.Offset >= height):toBe(true)
			t:expect(picker.Size.Y.Offset < height + 20):toBe(true)
		end
	end)

	harness:case("64 spring carriers share one clock and preserve interruption velocity", function(t)
		local native, fixture = engineLib.new()
		local tracking = fixture.track()
		t:defer(tracking.stop)
		local C = Facet.Compose
		local runtime = Facet.Roblox.createRuntime(native)
		local Host = Facet.host(runtime)
		local handles: { travelEngine.Handle } = {}
		local positions: { number } = {}
		local targets: { number } = {}
		local stop = runtime.mount(function()
			local ctx = context(C, runtime, { types = native.types })
			for index = 1, 64 do
				positions[index], targets[index] = index, index + 100
				handles[index] = travelEngine(ctx, {
					initial = { index },
					target = function()
						return { targets[index] }
					end,
					sample = function(values)
						positions[index] = values[1]
					end,
					reduced = function()
						return false
					end,
					motion = "spring",
					duration = ctx.metric("motion.durations.travel"),
					ease = ctx.motionEase("travel"),
					spring = ctx.motionSpring("travel"),
				})
			end
			return Host.Folder {}
		end, native.new("Folder"))
		t:defer(function()
			stop()
			runtime:dispose()
		end)
		t:expect(engineLib.connections(native.heartbeat)):toBe(1)
		local count = #tracking.created
		for _ = 1, 6 do
			local previous = table.clone(positions)
			native.heartbeat:Fire(1 / 120)
			for index = 1, 64 do
				t:expect(positions[index] >= previous[index] and positions[index] <= targets[index]):toBe(true)
			end
		end
		local position, velocity = positions[1], handles[1].velocity()[1]
		t:expect(velocity > 0):toBe(true)
		targets[1] += 100
		handles[1].retarget()
		t:expect(positions[1]):toBe(position)
		t:expect(handles[1].velocity()[1]):toBe(velocity)
		for _ = 1, 100 do
			native.heartbeat:Fire(1 / 120)
		end
		for index = 1, 64 do
			t:expect(positions[index]):toBe(targets[index])
		end
		t:expect(#tracking.created):toBe(count)
	end)

	harness:case("64 slots move in place without overlay parents or move allocations", function(t)
		local native, fixture = engineLib.new()
		local tracking = fixture.track()
		t:defer(tracking.stop)
		local C = Facet.Compose
		local runtime = Facet.Roblox.createRuntime(native)
		local Host = Facet.host(runtime)
		local screen, board = native.new("ScreenGui"), native.new("Frame")
		screen.Parent = native.new("Folder")
		board.Parent = screen
		local slots: { Frame } = {}
		for index = 1, 128 do
			local slot = native.new("Frame")
			slot.Parent = board
			native.environment.poke(slot, "AbsolutePosition", native.types.Vector2.new((index - 1) * 20, 0))
			native.environment.poke(slot, "AbsoluteSize", native.types.Vector2.new(16, 16))
			slots[index] = slot
		end
		local cells: { Facet.Value<GuiObject> } = {}
		local nodes: { Frame } = {}
		local stop = runtime.mount(function()
			local UI = Facet.controls(runtime, { types = native.types, overlayParent = screen })
			local children: Shared.FrameProps = { BackgroundTransparency = 1 }
			for index = 1, 64 do
				cells[index] = C.cell<<GuiObject>>(slots[index])
				children[#children + 1] = UI.Travel {
					destination = cells[index],
					motion = "spring",
					content = function(): GuiObject
						nodes[index] = Host.Frame {}
						return nodes[index]
					end,
				}
			end
			return Host.Frame(children)
		end, board)
		t:defer(function()
			stop()
			runtime:dispose()
		end)
		local count = #tracking.created
		for index = 1, 64 do
			t:expect(nodes[index].Parent == board):toBe(true)
			cells[index]:set(slots[index + 64])
		end
		for _ = 1, 60 do
			local previous: { number } = {}
			for index = 1, 64 do
				previous[index] = nodes[index].Position.X.Offset
			end
			native.heartbeat:Fire(1 / 60)
			for index = 1, 64 do
				t:expect(nodes[index].Parent == board):toBe(true)
				t:expect(nodes[index].Position.X.Offset >= previous[index]):toBe(true)
			end
		end
		t:expect(#tracking.created):toBe(count)
	end)

	harness:case("seven shuffled slots stagger arcs and lift and retarget without allocations", function(t)
		local native, fixture = engineLib.new()
		local tracking = fixture.track()
		t:defer(tracking.stop)
		local C = Facet.Compose
		local runtime = Facet.Roblox.createRuntime(native)
		local Host = Facet.host(runtime)
		local screen, row = native.new("ScreenGui"), native.new("Frame")
		screen.Parent, row.Parent = native.new("Folder"), screen
		local slots: { Frame } = {}
		local nodes: { Frame } = {}
		local cells: { Facet.Value<GuiObject> } = {}
		local starts: { number } = {}
		local lands = 0
		local lifted: { boolean } = {}
		local arced: { boolean } = {}
		local reduced: Facet.Value<Shared.MotionLevel>
		for index = 1, 7 do
			slots[index] = native.new("Frame")
			slots[index].Parent = row
			native.environment.poke(
				FixtureRoblox.assertInstance(slots[index]),
				"AbsolutePosition",
				native.types.Vector2.new((index - 1) * 56, 70)
			)
			native.environment.poke(
				FixtureRoblox.assertInstance(slots[index]),
				"AbsoluteSize",
				native.types.Vector2.new(44, 44)
			)
		end
		local step = 0
		local stop = runtime.mount(function()
			reduced = C.cell<<Shared.MotionLevel>>("normal")
			local UI = Facet.controls(runtime, { types = native.types, overlayParent = screen, motionLevel = reduced })
			step = context(C, runtime, { types = native.types }).metric("motion.durations.travelStagger")
			local children: Shared.FrameProps = {}
			for index = 1, 7 do
				cells[index] = C.cell<<GuiObject>>(slots[index])
				children[#children + 1] = UI.Travel {
					destination = cells[index],
					path = "arc",
					lift = true,
					stagger = function()
						return index - 1
					end,
					onStarted = function()
						table.insert(starts, index)
					end,
					onLanded = function()
						lands += 1
					end,
					content = function(): GuiObject
						nodes[index] = Host.Frame { ZIndex = 1 }
						return nodes[index]
					end,
				}
			end
			return Host.Frame(children)
		end, row)
		t:defer(function()
			stop()
			runtime:dispose()
		end)
		local count = #tracking.created
		local function shuffle(offset: number)
			for index = 1, 7 do
				cells[index]:set(slots[(index - 1 + offset) % 7 + 1])
			end
		end
		shuffle(3)
		for frame = 1, 18 do
			native.heartbeat:Fire(1 / 120)
			local elapsed = frame / 120
			for order, index in starts do
				t:expect(index):toBe(order)
				t:expect(elapsed + 0.000001 >= (index - 1) * step):toBe(true)
			end
			for index = 1, 7 do
				local node = nodes[index]
				t:expect(node.Parent == row):toBe(true)
				local scale = Nodes.as(node:FindFirstChild("TravelLift"), "UIScale")
				lifted[index] = lifted[index] or scale.Scale > 1
				arced[index] = arced[index] or node.Position.Y.Offset < 70
				for other = index + 1, 7 do
					local neighbor = nodes[other]
					if math.abs(node.Position.X.Offset - neighbor.Position.X.Offset) < 44 then
						t:expect(node.ZIndex ~= neighbor.ZIndex):toBe(true)
					end
				end
			end
		end
		local positions: { UDim2 } = {}
		local scales: { number } = {}
		for index = 1, 7 do
			positions[index] = nodes[index].Position
			scales[index] = (Nodes.as(nodes[index]:FindFirstChild("TravelLift"), "UIScale")).Scale
		end
		shuffle(5)
		for index = 1, 7 do
			t:expect(nodes[index].Position):toBe(positions[index])
			t:expect((Nodes.as(nodes[index]:FindFirstChild("TravelLift"), "UIScale")).Scale):toBe(scales[index])
		end
		for _ = 1, 90 do
			native.heartbeat:Fire(1 / 120)
			for index = 1, 7 do
				lifted[index] = lifted[index]
					or (Nodes.as(nodes[index]:FindFirstChild("TravelLift"), "UIScale")).Scale > 1
				arced[index] = arced[index] or nodes[index].Position.Y.Offset < 70
				for other = index + 1, 7 do
					if math.abs(nodes[index].Position.X.Offset - nodes[other].Position.X.Offset) < 44 then
						t:expect(nodes[index].ZIndex ~= nodes[other].ZIndex):toBe(true)
					end
				end
			end
		end
		for index = 1, 7 do
			t:expect(nodes[index].Position.X.Offset):toBe(slots[(index - 1 + 5) % 7 + 1].AbsolutePosition.X)
			t:expect(nodes[index].Position.Y.Offset):toBe(70)
			t:expect(nodes[index].ZIndex):toBe(1)
			t:expect((Nodes.as(nodes[index]:FindFirstChild("TravelLift"), "UIScale")).Scale):toBe(1)
			t:expect(lifted[index] and arced[index]):toBe(true)
		end
		t:expect(lands):toBe(14)
		t:expect(#tracking.created):toBe(count)
		reduced:set("none")
		shuffle(0)
		t:expect(lands):toBe(21)
		for index = 1, 7 do
			t:expect(nodes[index].Position.X.Offset):toBe(slots[index].AbsolutePosition.X)
		end
	end)

	require("./travel_convergence_landing")(harness)
end
