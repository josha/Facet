--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")
local context = require("../src/ui/context")
local sessionOf = require("../src/ui/drag_session")
local engineLib = require("./lib/native_engine")
local ComposeTypes = require("../src/vendor/compose/src/core")
local function list(UI: Facet.Controls, props: Facet.KeyedCollectionSpec<string, string>, name: string?): ScrollingFrame
	return UI.VirtualList(props, name)
end
local function grid(UI: Facet.Controls, props: Facet.KeyedCollectionSpec<{ id: number }, number>): ScrollingFrame
	return UI.VirtualGrid(props)
end

return function(harness: Verify.Harness)
	local case = Cases.harness(harness, "container_transfer::")

	harness:case("hover opens a collection slot with sampled spring reflow and restores it on leave", function()
		local engine = engineLib.new()
		local C, V2 = Facet.Compose, engine.types.Vector2
		local runtime = Facet.Roblox.createRuntime(engine)
		local screen, playerGui = engine.new("ScreenGui"), engine.new("PlayerGui")
		screen.Parent = playerGui
		local rows = C.cell({ { id = 1 }, { id = 2 }, { id = 3 } })
		local controls: ComposeTypes.OrderedCollectionControls<number> = {}
		local UI = table.clone(Facet.controls(runtime, { types = engine.types }))
		local ctx = context(C, runtime, { types = engine.types })
		require("../src/ui/collections")(ctx, UI)
		local stop, mounted = Nodes.mount(runtime, function()
			return grid(UI, {
				from = rows,
				key = function(item: { id: number }): number
					return item.id
				end,
				mode = "all",
				columns = 3,
				itemSize = 40,
				controls = controls,
				drop = {
					onDrop = function()
						return true
					end,
				},
				render = function(current: Facet.ReadOnlyValue<{ id: number }>): GuiObject
					return UI.Button { label = tostring(current:peek().id) }
				end,
			})
		end, screen, "ScrollingFrame")
		local rack = Nodes.as(mounted, "ScrollingFrame")
		engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteSize", V2.new(300, 80))
		engine.environment.poke(FixtureRoblox.assertInstance(rack), "AbsoluteWindowSize", V2.new(300, 80))
		local second = Nodes.as(assert(rack:FindFirstChild("2", true)), "GuiObject")
		for _ = 1, 240 do
			engine.heartbeat:Fire(1 / 60)
		end
		local initial = second.Position.X.Offset
		local source = engine.new("TextButton")
		source.Parent = screen
		engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsolutePosition", V2.new(400, 100))
		engine.environment.poke(FixtureRoblox.assertInstance(source), "AbsoluteSize", V2.new(40, 40))
		engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
			return { rack }
		end)
		local session = sessionOf(ctx)
		session.begin(
			source,
			{ payload = { collection = "other", keys = { 9 } } },
			"pointer",
			nil,
			nil,
			{ position = V2.new(420, 120), source = source }
		)
		local at = assert(controls.placementOf)(2)
		session.update(V2.new(at.crossOffset + 1, at.offset + 1))
		session.hover(rack, nil)
		assert(assert(session.state:peek()).accepted == true, "hover target must accept")
		local moved = false
		local samples: { number } = {}
		for _ = 1, 30 do
			engine.heartbeat:Fire(1 / 60)
			table.insert(samples, second.Position.X.Offset)
			moved = moved or second.Position.X.Offset ~= initial
		end
		assert(moved, "hover neighbour did not move: " .. tostring(initial) .. " -> " .. tostring(samples[30]))
		assert(samples[1] ~= samples[30], "hover must move over multiple frames")
		Verify.expect(#rows:peek()):toBe(3)
		engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
			return {}
		end)
		session.update(V2.new(420, 120))
		session.hover(nil, nil)
		for _ = 1, 240 do
			engine.heartbeat:Fire(1 / 60)
		end
		assert(
			math.abs(second.Position.X.Offset - initial) < 0.001,
			"leave restores placement: " .. tostring(initial) .. " -> " .. tostring(second.Position.X.Offset)
		)
		stop()
		runtime:dispose()
	end)

	case("unreserved collections retain dense output from sparse sources", function(t)
		local engine = engineLib.new()
		local C = Facet.Compose
		local runtime = Facet.Roblox.createRuntime(engine)
		t:defer(function()
			runtime:dispose()
		end)
		local Host = Facet.host(runtime)
		local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none" })
		type Row = { id: number, name: string }
		local initial: { Row } = { [1] = { id = 1, name = "First" }, [3] = { id = 3, name = "Third" } }
		local rows = C.cell(initial)
		local controls: ComposeTypes.OrderedCollectionControls<number> = {}
		local labels: { [number]: TextLabel } = {}
		local stop = runtime.mount(function()
			local spec: Facet.KeyedCollectionSpec<Row, number> = {
				from = rows,
				key = function(item: Row): number
					return item.id
				end,
				mode = "all",
				itemSize = 40,
				controls = controls,
				render = function(current, _placement, key)
					local label = Host.TextLabel {
						Text = function(use: Facet.Use): string
							return use(current).name
						end,
					}
					assert(label:IsA("TextLabel"))
					Facet.Compose.watch(function(use: Facet.Use)
						labels[use(key)] = label
					end)
					return label
				end,
			}
			return UI.VirtualList(spec)
		end, engine.new("ScreenGui"))
		t:expect(assert(controls.indexOfKey)(1)):toBe(1)
		t:expect(assert(controls.indexOfKey)(3)):toBe(2)
		t:expect(labels[3].Text):toBe("Third")
		rows:set({ [1] = { id = 3, name = "Changed" }, [4] = { id = 1, name = "First" } })
		t:expect(assert(controls.indexOfKey)(3)):toBe(1)
		t:expect(assert(controls.indexOfKey)(1)):toBe(2)
		t:expect(labels[3].Text):toBe("Changed")
		stop()
	end)

	case("reserved slots share item lookup and retain live row records", function(t)
		local engine = engineLib.new()
		local C = Facet.Compose
		local runtime = Facet.Roblox.createRuntime(engine)
		t:defer(function()
			runtime:dispose()
		end)
		local Host = Facet.host(runtime)
		local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none" })
		type Row = { id: number, name: string }
		local initial: { Row } = {}
		local slots: { number } = {}
		for index = 1, 64 do
			initial[index] = { id = index, name = `Row {index}` }
			slots[index] = index
		end
		local rows = C.cell(initial)
		local labels: { [number]: TextLabel } = {}
		local calls, builds = 0, 0
		local anchors: Facet.SlotControls<number> = {}
		local stop = runtime.mount(function()
			local spec: Facet.KeyedCollectionSpec<Row, number> = {
				from = rows,
				key = function(item: Row): number
					calls += 1
					return item.id
				end,
				slots = slots,
				slotControls = anchors,
				mode = "all",
				itemSize = 40,
				render = function(current, _placement, key)
					builds += 1
					local label = Host.TextLabel {
						Text = function(use: Facet.Use): string
							return use(current).name
						end,
					}
					assert(label:IsA("TextLabel"))
					Facet.Compose.watch(function(use: Facet.Use)
						labels[use(key)] = label
					end)
					return label
				end,
			}
			return UI.VirtualList(spec)
		end, engine.new("ScreenGui"))
		local label = labels[64]
		local anchor = assert(anchors.nodeOfKey)(64)
		calls = 0
		local updated = table.clone(initial)
		updated[64] = { id = 64, name = "Changed" }
		rows:set(updated)
		t:expect(label.Text):toBe("Changed")
		t:expect(labels[64]):toBe(label)
		t:expect(builds):toBe(64)
		t:expect(calls < #initial * 10):toBe(true)
		table.remove(updated, 64)
		rows:set(table.clone(updated))
		local recess = Nodes.as(assert(anchor):FindFirstChild("ReservedSlot"), "Frame")
		assert(recess ~= nil and recess:IsA("Frame"))
		t:expect(recess.Visible):toBe(true)
		table.insert(updated, 1, { id = 64, name = "Recalled" })
		rows:set(table.clone(updated))
		t:expect(labels[64].Text):toBe("Recalled")
		t:expect(recess.Visible):toBe(false)
		t:expect(assert(anchors.nodeOfKey)(64)):toBe(anchor)
		t:expect(labels[1].Text):toBe("Row 1")
		stop()
		t:expect(anchors.nodeOfKey):toBe(nil)
	end)

	harness:case("a growing slot list exposes new slot nodes to items rendered in the same settle", function()
		local engine = engineLib.new()
		local C = Facet.Compose
		local runtime = Facet.Roblox.createRuntime(engine)
		local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none" })
		type Model = { order: { number } }
		local model = C.cell<<Model>>({ order = { 11, 12, 13 } })
		local anchors: Facet.SlotControls<string> = {}
		local missing: { string } = {}
		local stop = runtime.mount(function()
			local spec = {
				from = function(use: Facet.Use): { number }
					return use(model).order
				end,
				key = function(_id: number, index: number): string
					return tostring(index)
				end,
				slots = function(use: Facet.Use): { string }
					local keys: { string } = {}
					for index in use(model).order do
						table.insert(keys, tostring(index))
					end
					return keys
				end,
				slotControls = anchors,
				mode = "all",
				direction = "horizontal",
				itemSize = 40,
				render = function(current: Facet.ReadOnlyValue<number>): GuiObject
					local id = current:peek()
					C.watch(function(use: Facet.Use)
						for index, entry in use(model).order do
							if entry == id and assert(anchors.nodeOfKey)(tostring(index)) == nil then
								table.insert(missing, tostring(index))
							end
						end
					end)
					return UI.Button { label = tostring(current:peek()) }
				end,
			}
			return UI.VirtualList(spec)
		end, engine.new("ScreenGui"))
		model:set({ order = { 14, 15, 11, 16, 12, 17, 13 } })
		Verify.expect(missing):toEqual({})
		model:set({ order = { 12, 17, 13, 18, 19, 20, 21 } })
		Verify.expect(missing):toEqual({})
		stop()
	end)

	harness:case("F-026 reserved collection keys retain gaps, recall and release", function()
		local engine = engineLib.new()
		local C = Facet.Compose
		local runtime = Facet.Roblox.createRuntime(engine)
		local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none" })
		local rows = C.cell({ { id = 1 }, { id = 2 }, { id = 3 } })
		local slots = C.cell({ 1, 2, 3 })
		local anchors: Facet.SlotControls<number> = {}
		local controls: { indexOfKey: ((number) -> number?)?, placementOf: ((number) -> ComposeTypes.Placement)? } = {}
		local stop, rack = Nodes.mount(runtime, function()
			local spec = {
				from = rows,
				key = function(item: { id: number }): number
					return item.id
				end,
				slots = slots,
				slotControls = anchors,
				mode = "all",
				columns = 3,
				itemSize = 40,
				controls = controls,
				render = function(current: Facet.ReadOnlyValue<{ id: number }>): GuiObject
					return UI.Button { label = tostring(current:peek().id) }
				end,
			}
			return Nodes.invoke(UI.VirtualGrid, spec)
		end, engine.new("ScreenGui"), "ScrollingFrame")
		local body = Nodes.as(rack, "ScrollingFrame")
		local function recessFor(key: number): GuiObject
			for _, child in body:GetDescendants() do
				if child:GetAttribute("FacetReservedKey") == tostring(key) then
					local paint = Nodes.as(child:FindFirstChild("ReservedSlot"), "Frame")
					assert(paint and paint:IsA("GuiObject"))
					return paint
				end
			end
			error("missing reserved slot " .. key)
		end
		local original = assert(controls.placementOf)(3)
		rows:set({ { id = 1 }, { id = 3 } })
		Verify.expect(assert(controls.indexOfKey)(3)):toBe(3)
		Verify.expect(assert(controls.placementOf)(3).crossOffset):toBe(original.crossOffset)
		Verify.expect(recessFor(2).Visible):toBe(true)
		local anchor = assert((assert(anchors.nodeOfKey)(2)))
		Verify.expect(anchor):toBe(recessFor(2).Parent)
		Verify.expect(anchor.Visible):toBe(true)
		rows:set({ { id = 1 }, { id = 3 }, { id = 2 } })
		engine.heartbeat:Fire(0.016)
		Verify.expect(assert(controls.indexOfKey)(2)):toBe(2)
		Verify.expect(recessFor(2).Visible):toBe(false)
		Verify.expect(assert(anchors.nodeOfKey)(2)):toBe(anchor)
		Verify.expect(anchor.Visible):toBe(true)
		rows:set({ { id = 1 }, { id = 3 } })
		slots:set({ 1, 3 })
		Verify.expect(assert(controls.indexOfKey)(3)):toBe(2)
		Verify.expect(assert(controls.indexOfKey)(2)):toBe(nil)
		Verify.expect(assert(anchors.nodeOfKey)(2)):toBe(nil)
		stop()
		Verify.expect(anchors.nodeOfKey):toBe(nil)
		runtime:dispose()
	end)

	harness:case("Travel faces stay visible when landing in an occupied reserved slot under clipping", function()
		local engine = engineLib.new()
		local C, V2 = Facet.Compose, engine.types.Vector2
		local runtime = Facet.Roblox.createRuntime(engine)
		local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none" })
		local anchors: Facet.SlotControls<number> = {}
		local rows = C.cell({ { id = 1 } })
		local screen = engine.new("ScreenGui")
		local stop, rack = Nodes.mount(runtime, function()
			local spec: Facet.KeyedCollectionSpec<{ id: number }, number> = {
				from = rows,
				key = "id",
				slots = { 1 },
				slotControls = anchors,
				mode = "all",
				itemSize = 40,
				render = function(): GuiObject
					return UI.ZStack { width = "fill", height = "fill" }
				end,
			}
			return UI.VirtualList(spec)
		end, screen, "ScrollingFrame")
		local anchor = assert((assert(anchors.nodeOfKey)(1)))
		engine.environment.poke(FixtureRoblox.assertInstance(anchor), "AbsolutePosition", V2.new(20, 20))
		engine.environment.poke(FixtureRoblox.assertInstance(anchor), "AbsoluteSize", V2.new(40, 40))
		local stopTravel = runtime.mount(function()
			return UI.Travel {
				destination = anchor,
				content = function(): GuiObject
					return UI.Text "TravelFace" { text = "A" }
				end,
			}
		end, rack)
		engine.heartbeat:Fire(1)
		local face = assert(screen:FindFirstChild("TravelFace", true))
		assert(face.Parent == anchor, "The face must settle into its public slot anchor")
		local function visible()
			local at: Instance? = face
			while at do
				assert(not at:IsA("GuiObject") or at.Visible, "A slot anchor must not hide its Travel content")
				at = at.Parent
			end
		end
		visible()
		rows:set({})
		visible()
		rows:set({ { id = 1 } })
		visible()
		stopTravel()
		stop()
		runtime:dispose()
	end)
end
