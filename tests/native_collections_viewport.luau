--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records

	describe("collection viewport coherence", function()
		it("selected tabs reveal native content once the framed content size publishes", function(_own, t)
			local engine, runtime, UI, target, _, ctx = setup()
			local V2 = engine.types.Vector2
			local content = Compose.cell(V2.zero)
			ctx.observe.AbsoluteContentSize = function()
				return content
			end
			local selected = Compose.cell("b")
			local tabs: { FixtureNavigationTypes.Tab } = {
				{
					id = "a",
					label = "One",
					content = function(): Instance
						return UI.Button { label = "One" }
					end,
				},
				{
					id = "b",
					label = "Two",
					content = function(): Instance
						return UI.Button { label = "Two" }
					end,
				},
			}
			local stop, root = Nodes.mount(runtime, function()
				return UI.TabView {
					selection = selected,
					placement = "topBar",
					tabs = tabs,
				}
			end, target, "Frame")
			local bar = Nodes.as(assert((Nodes.as(root, "Frame")):FindFirstChild("Tabs", true)), "ScrollingFrame")
			local strip = assert(bar:FindFirstChild("Strip"))
			local button = Nodes.as(assert(strip:FindFirstChild("b")), "TextButton")
			local layout = assert(strip:FindFirstChildWhichIsA("UIListLayout"))
			local scroll = bar:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				engine.environment.poke(
					VerifyRoblox.assertInstance(button),
					"AbsolutePosition",
					V2.new(160 - bar.CanvasPosition.X, 0)
				)
			end)
			engine.environment.poke(VerifyRoblox.assertInstance(bar), "AbsoluteSize", V2.new(100, 44))
			engine.environment.poke(VerifyRoblox.assertInstance(button), "AbsoluteSize", V2.new(80, 44))
			engine.environment.poke(VerifyRoblox.assertInstance(button), "AbsolutePosition", V2.new(160, 0))
			engine.environment.poke(VerifyRoblox.assertInstance(layout), "AbsoluteContentSize", V2.new(240, 44))
			content:set(V2.new(240, 44))
			expect(bar.CanvasPosition.X):toBe(140)
			expect(selected:peek()):toBe("b")
			scroll:Disconnect()
			stop()
			runtime:dispose()
			expect(engine.census().connections):toBe(0)
		end)

		it("row widths follow the scrolling window once its framed size publishes", function(_own, t)
			local engine, runtime, UI, target, _, ctx = setup()
			local V2 = engine.types.Vector2
			local stale = Compose.cell(V2.new(200, 100))
			ctx.observe.AbsoluteWindowSize = function(_node: Instance)
				return stale
			end
			local list: ScrollingFrame? = nil
			local stop = runtime.mount(function()
				local listSpec: FixtureCollectionProps.KeyedCollectionSpec<{ id: string, label: string }, string> = {
					from = { { id = "one", label = "One" } },
					key = "id",
					itemSize = 44,
					render = function(): GuiObject
						return UI.Button { label = "One" }
					end,
				}
				list = UI.VirtualList(listSpec)
				return list
			end, target)
			local node = assert(list)
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(200, 100))
			stale:set(V2.new(200, 120))
			local row = Nodes.as(assert(assert(node:FindFirstChild("Items")):FindFirstChild("one")), "Frame")
			expect(row.Size.X.Offset):toBe(200)
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(194, 100))
			expect(row.Size.X.Offset):toBe(200)
			stale:set(V2.new(194, 100))
			expect(row.Size.X.Offset):toBe(194)
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(200, 100))
			stale:set(V2.new(200, 100))
			expect(row.Size.X.Offset):toBe(200)
			stop()
			runtime:dispose()
			expect(engine.census().connections):toBe(0)
		end)

		it("keeps end-follow when native clamping precedes the size observation", {
			id = "native_collections::collection viewport coherence::keeps end-follow when native clamping precedes the size observation",
			run = function()
				local engine, runtime, UI, target, _, ctx = setup()
				local V2 = engine.types.Vector2
				local observedSize = Compose.cell(V2.zero)
				ctx.observe.AbsoluteWindowSize = function(_node: Instance)
					return observedSize
				end
				local status = Compose.cell<<Compose.OrderedCollectionStatus>> {
					mode = "windowed",
					direction = "vertical",
					total = 0,
					retained = 0,
					first = 0,
					last = 0,
					firstRow = 0,
					lastRow = 0,
					rowCount = 0,
					extent = 0,
					following = false,
					measured = 0,
				}
				local list: ScrollingFrame? = nil
				local function Conversation(): ScrollingFrame
					local spec: Facet.KeyedCollectionSpec<Record, number> = {
						from = records(10),
						key = "id",
						itemSize = 50,
						follow = "end",
						status = status,
						render = function(current): GuiObject
							return UI.Button { label = current:peek().label }
						end,
					}
					local node = UI.VirtualList(spec)
					list = node
					return node
				end
				local stop = runtime.mount(Conversation, target)
				local node = assert(list)
				engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(200, 600))
				observedSize:set(V2.new(200, 600))
				engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(200, 60))
				observedSize:set(V2.new(200, 60))
				expect(node.CanvasPosition.Y):toBe(440)
				engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", V2.new(200, 380))
				node.CanvasPosition = V2.new(0, 120)
				expect(status:peek().following):toBe(true)
				observedSize:set(V2.new(200, 380))
				expect(status:peek().following):toBe(true)
				expect(node.CanvasPosition.Y):toBe(120)
				node.CanvasPosition = V2.new(0, 20)
				expect(status:peek().following):toBe(false)
				stop()
				runtime:dispose()
			end,
		})
	end)

	describe("collection prepared paint", function()
		local scenario = Cases.bdd(it, "native_collections::collection prepared paint::")
		scenario("samples layout changes on a frame instead of inside the property signal", function()
			local engine, runtime, _, target, _, ctx = setup()
			local node = engine.new("Frame")
			local ready: FixtureComposeTypes.ReadOnlyValue<boolean>? = nil
			local stop = runtime.mountFragment(function()
				ready = require("../src/ui/collection_paint")(ctx, node)
				return {}
			end, target)
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteSize",
				engine.types.Vector2.new(240, 44)
			)
			expect(assert(ready):peek()):toBe(false)
			engine.heartbeat:Fire(0)
			expect(assert(ready):peek()):toBe(true)
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.zero)
			expect(assert(ready):peek()):toBe(true)
			engine.heartbeat:Fire(0)
			expect(assert(ready):peek()):toBe(false)
			stop()
			expect(engine.environment.connectionsOfInstance(VerifyRoblox.assertInstance(node))):toBe(0)
			node:Destroy()
		end)
		scenario("waits for a text row's own measurement before paint", function()
			local engine, runtime, _, target, _, ctx = setup()
			local node = engine.new("TextLabel")
			node.Text = "Pending text row"
			node.Parent = target
			local label = VerifyRoblox.assertInstance(node)
			engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(240, 44))
			engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(180, 20))
			local release = require("../src/ui/text_measure").hold(node)
			local ready: FixtureComposeTypes.ReadOnlyValue<boolean>? = nil
			local stop = runtime.mountFragment(function()
				ready = require("../src/ui/collection_paint")(ctx, node)
				return {}
			end, target)
			expect(assert(ready):peek()):toBe(false)
			release()
			engine.heartbeat:Fire(0)
			expect(assert(ready):peek()):toBe(true)
			stop()
			node:Destroy()
		end)
		scenario("waits for row bounds before observing descendant readiness", function()
			local engine, runtime, _, target, _, ctx = setup()
			local V2 = engine.types.Vector2
			local node = engine.new("Frame")
			local text = engine.new("TextLabel")
			text.Text = "Ready later"
			text.Parent = node
			node.Parent = target
			local frame = VerifyRoblox.assertInstance(node)
			local label = VerifyRoblox.assertInstance(text)
			engine.environment.poke(frame, "AbsoluteSize", V2.zero)
			engine.environment.poke(label, "AbsoluteSize", V2.zero)
			engine.environment.poke(label, "TextBounds", V2.zero)
			local ready: FixtureComposeTypes.ReadOnlyValue<boolean>? = nil
			local stop = runtime.mountFragment(function()
				ready = require("../src/ui/collection_paint")(ctx, node)
				return {}
			end, target)
			expect(assert(ready):peek()):toBe(false)
			expect(engine.environment.connectionsOfInstance(label)):toBe(0)
			engine.environment.poke(frame, "AbsoluteSize", V2.new(240, 44))
			expect(assert(ready):peek()):toBe(false)
			engine.environment.poke(label, "AbsoluteSize", V2.new(200, 24))
			engine.environment.poke(label, "TextBounds", V2.new(100, 20))
			engine.heartbeat:Fire(0)
			expect(assert(ready):peek()):toBe(true)
			expect(engine.environment.connectionsOfInstance(label)):toBe(0)
			engine.environment.poke(frame, "AbsoluteSize", V2.zero)
			engine.heartbeat:Fire(0)
			expect(assert(ready):peek()):toBe(false)
			expect(engine.environment.connectionsOfInstance(label)):toBe(0)
			engine.environment.poke(frame, "AbsoluteSize", V2.new(240, 44))
			engine.heartbeat:Fire(0)
			expect(assert(ready):peek()):toBe(true)
			stop()
			expect(engine.environment.connectionsOfInstance(frame)):toBe(0)
			node:Destroy()
		end)
		scenario("the first paint of an unprepared measured cell uses its completed extent", function()
			local engine, runtime, _, target, _, ctx = setup()
			local V2 = engine.types.Vector2
			local node = engine.new("Frame")
			local text = engine.new("TextLabel")
			text.Text = "Measured caption"
			engine.environment.poke(VerifyRoblox.assertInstance(text), "AbsoluteSize", V2.new(200, 24))
			engine.environment.poke(VerifyRoblox.assertInstance(text), "TextBounds", V2.new(180, 20))
			text.Parent = node
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.zero)
			node.Parent = target
			local ready: FixtureComposeTypes.ReadOnlyValue<boolean>? = nil
			local stop = runtime.mountFragment(function()
				ready = require("../src/ui/collection_paint")(ctx, node, nil, true)
				return {}
			end, target)
			local painted: { number } = {}
			local function frame()
				engine.heartbeat:Fire(0)
				if assert(ready):peek() then
					table.insert(painted, node.AbsoluteSize.Y)
				end
			end
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.new(240, 40))
			frame()
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.new(240, 44))
			for _ = 1, 4 do
				frame()
			end
			expect(#painted > 0):toBe(true)
			for _, height in painted do
				expect(height):toBe(44)
			end
			stop()
		end)
		scenario("prepares measured content while its scroll position keeps changing", function()
			local engine, runtime, _, target, _, ctx = setup()
			local V2 = engine.types.Vector2
			local node = engine.new("Frame")
			local text = engine.new("TextLabel")
			text.Text = "Measured caption"
			engine.environment.poke(VerifyRoblox.assertInstance(text), "AbsoluteSize", V2.new(200, 24))
			engine.environment.poke(VerifyRoblox.assertInstance(text), "TextBounds", V2.new(180, 20))
			text.Parent = node
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.zero)
			node.Parent = target
			local ready: FixtureComposeTypes.ReadOnlyValue<boolean>? = nil
			local stop = runtime.mountFragment(function()
				ready = require("../src/ui/collection_paint")(ctx, node, nil, true)
				return {}
			end, target)
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.new(240, 44))
			for index = 1, 4 do
				engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsolutePosition", V2.new(0, -index * 20))
				engine.heartbeat:Fire(0)
			end
			expect(assert(ready):peek()):toBe(true)
			stop()
		end)
		scenario("keeps already measured cells immediate when layout preparation is requested", function()
			local engine, runtime, _, target, _, ctx = setup()
			local node = engine.new("Frame")
			local text = engine.new("TextLabel")
			text.Text = "Measured caption"
			text.TextWrapped = true
			text.AutomaticSize = engine.types.Enum.AutomaticSize.Y
			engine.environment.poke(VerifyRoblox.assertInstance(text), "TextFits", false)
			engine.environment.poke(
				VerifyRoblox.assertInstance(text),
				"AbsoluteSize",
				engine.types.Vector2.new(200, 24)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(text), "TextBounds", engine.types.Vector2.new(180, 20))
			text.Parent = node
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteSize",
				engine.types.Vector2.new(240, 44)
			)
			node.Parent = target
			local ready: FixtureComposeTypes.ReadOnlyValue<boolean>? = nil
			local stop = runtime.mountFragment(function()
				ready = require("../src/ui/collection_paint")(ctx, node, nil, true)
				return {}
			end, target)
			expect(assert(ready):peek()):toBe(true)
			stop()
		end)
		scenario("keeps a cell hidden while its text measurement is pending", function()
			local engine, runtime, _, target, _, ctx = setup()
			local node = engine.new("Frame")
			local text = engine.new("TextLabel")
			text.Text = "Measured caption"
			engine.environment.poke(
				VerifyRoblox.assertInstance(text),
				"AbsoluteSize",
				engine.types.Vector2.new(200, 24)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(text), "TextBounds", engine.types.Vector2.new(180, 20))
			text.Parent = node
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteSize",
				engine.types.Vector2.new(240, 44)
			)
			node.Parent = target
			local release = require("../src/ui/text_measure").hold(text)
			local ready: FixtureComposeTypes.ReadOnlyValue<boolean>? = nil
			local stop = runtime.mountFragment(function()
				ready = require("../src/ui/collection_paint")(ctx, node)
				return {}
			end, target)
			expect(assert(ready):peek()):toBe(false)
			release()
			engine.heartbeat:Fire(0)
			expect(assert(ready):peek()):toBe(true)
			stop()
		end)
		scenario("paints an already measured cell without waiting for another render callback", function()
			local engine, runtime, _, target, _, ctx = setup()
			local node = engine.new("Frame")
			local text = engine.new("TextLabel")
			text.Text = "Measured caption"
			engine.environment.poke(
				VerifyRoblox.assertInstance(text),
				"AbsoluteSize",
				engine.types.Vector2.new(200, 24)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(text), "TextBounds", engine.types.Vector2.new(180, 20))
			text.Parent = node
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteSize",
				engine.types.Vector2.new(240, 44)
			)
			node.Parent = target
			local ready: FixtureComposeTypes.ReadOnlyValue<boolean>? = nil
			local stop = runtime.mountFragment(function()
				ready = require("../src/ui/collection_paint")(ctx, node)
				return {}
			end, target)
			expect(assert(ready):peek()):toBe(true)
			stop()
		end)
	end)
end
