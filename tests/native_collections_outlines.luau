--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local cells = require("./lib/cells")
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local FixtureEnvironmentTypes = require("../src/ui/environment_types")
	type Use = FixtureComposeTypes.Use
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local button = require("./native_collections_fixtures").button
	type OutlineRecord = { id: string, label: string?, children: { OutlineRecord }? }

	describe("outline collections", function()
		local scenario = Cases.bdd(it, "native_collections::outline collections::")
		scenario("resolves content height from external overrides observed sizes and the minimum", function(_own, t)
			local engine, runtime, UI, target, _, ctx = setup()
			local fixtureTarget = VerifyRoblox.assertInstance(target)
			t:defer(function()
				runtime:dispose()
			end)
			local external: FixtureComposeTypes.Value<{ [string]: number }> = Compose.cell({ child = 90 })
			local minimum = Compose.cell(20)
			local Host = ctx.Host
			runtime.mount(function()
				local spec: FixtureCollectionProps.KeyedOutlineSpec<OutlineRecord, string> = {
					Name = "MeasuredOutline",
					from = { { id = "folder", children = { { id = "child" } } } },
					key = "id",
					children = "children",
					expanded = Compose.cell({ folder = true }),
					mode = "all",
					itemSize = minimum,
					measure = true,
					measured = external,
					render = function(): Frame
						return Host.Frame { Size = engine.types.UDim2.fromOffset(100, 35) }
					end,
				}
				return UI.Outline(spec)
			end, target)
			local root = assert(fixtureTarget:FindFirstChild("MeasuredOutline"))
			local row = assert(root:FindFirstChild("child", true))
			local content = assert(row:FindFirstChild("Content"))
			local function height(): number
				local size = content.Size
				assert(typeof(size) == "UDim2")
				return size.Y.Offset
			end
			local observed = assert(row:FindFirstChild("OutlineRow", true))
			expect(height()):toBe(90)
			engine.environment.poke(observed, "AbsoluteSize", engine.types.Vector2.new(100, 70))
			expect(height()):toBe(90)
			external:set({ child = 0 })
			expect(height()):toBe(20)
			external:set({})
			expect(height()):toBe(70)
			minimum:set(80)
			expect(height()):toBe(80)
			external:set({ child = 100 })
			expect(height()):toBe(100)
			expect(root:FindFirstChild("child", true) == row):toBe(true)
		end)
		scenario("shares hierarchy, selection and controlled expansion across lists and tables", function()
			for _, kind in { "Outline", "VirtualList", "Table" } do
				local engine, runtime, UI, target = setup()
				local rows: Compose.Value<{ OutlineRecord }> = Compose.cell<<{ OutlineRecord }>>({
					{ id = "folder", label = "Folder", children = { { id = "child", label = "Child" } } },
					{ id = "empty", label = "Empty", children = {} },
					{ id = "leaf", label = "Leaf" },
				})
				local expanded, selection = Compose.cell({}), Compose.cell({ child = true })
				local requests = 0
				local focus: FixtureCollectionTypes.FocusControls<string> = {}
				local stop, node = Nodes.mount(runtime, function()
					local spec: { [string]: unknown } = {
						from = rows,
						key = "id",
						children = "children",
						expanded = expanded,
						selection = selection,
						selectionMode = "multiple",
						focus = focus,
						mode = "all",
						itemSize = 60,
						onExpansionChange = function(value: { [string]: boolean })
							requests += 1
							expanded:set(value)
						end,
						render = function(current: Compose.ReadOnlyValue<OutlineRecord>)
							return Facet.host(runtime).TextLabel {
								Text = function(use: Use): string
									return assert(use(current).label)
								end,
								Size = engine.types.UDim2.new(1, 0, 0, 40),
							}
						end,
					}
					if kind == "Table" then
						spec.columns = { { id = "label", label = "Name", width = 240 } }
						spec.render = nil
					end
					return Nodes.method(UI, kind)(spec)
				end, target, "GuiObject")
				local function row(key: string)
					return node:FindFirstChild(key, true)
				end
				expect((row("child"))):toBe(nil)
				expect(selection:peek().child):toBe(true)
				expect(
					Nodes.as(assert(Nodes.as(row("empty"), "Frame"):FindFirstChild("Disclosure", true)), "TextButton").Visible
				):toBe(true)
				local leafDisclosure =
					Nodes.maybe(Nodes.as(row("leaf"), "Frame"):FindFirstChild("Disclosure", true), "GuiObject")
				expect(leafDisclosure == nil or not leafDisclosure.Visible):toBe(true)
				Nodes.fire(
					Nodes.as(assert(Nodes.as(row("folder"), "Frame"):FindFirstChild("Disclosure", true)), "TextButton").Activated
				)
				expect(requests):toBe(1)
				expect(row("child") ~= nil):toBe(true)
				expect(
					(
						Nodes.as(Nodes.as(row("child"), "Frame"):FindFirstChild("OutlineRow", true), "Frame")
							:GetAttribute("FacetOutlineDepth")
					)
				):toBe(1)
				assert(focus.focus)("child")
				expect((assert(focus.current):peek())):toBe("child")
				Nodes.fire(
					Nodes.as(Nodes.as(row("folder"), "Frame"):FindFirstChild("Disclosure", true), "TextButton").Activated
				)
				expect((row("child"))):toBe(nil)
				expect(selection:peek().child):toBe(true)
				expect((assert(focus.current):peek())):toBe("folder")
				stop()
				runtime:dispose()
			end
		end)
		scenario("keeps large animated branches windowed and preserves extent when expansion reverses", function()
			local now = 0
			local engine, runtime, UI, target = setup({
				motionLevel = "normal",
				clock = function()
					return now
				end,
			})
			local children: { OutlineRecord } = {}
			for index = 1, 1000 do
				table.insert(children, { id = tostring(index) })
			end
			local expanded = Compose.cell({})
			local status = cells.collectionStatus()
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedOutlineSpec<OutlineRecord, string> = {
					from = typed<<{ OutlineRecord }>>({ { id = "folder", children = children }, { id = "last" } }),
					key = "id",
					children = "children",
					expanded = expanded,
					itemSize = 40,
					status = status,
					render = function(): GuiObject
						return Facet.host(runtime).Frame {
							Size = engine.types.UDim2.new(1, 0, 0, 40),
						}
					end,
				}
				return UI.Outline(listSpec)
			end, target, "ScrollingFrame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(node),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(400, 240)
			)
			expanded:set({ folder = true })
			for _ = 1, 4 do
				now += 0.01
				engine.heartbeat:Fire(0.01)
				expect(status:peek().retained <= 12):toBe(true)
			end
			local before = status:peek().extent
			expanded:set({})
			expect(math.abs(status:peek().extent - before) < 0.001):toBe(true)
			for _ = 1, 20 do
				now += 0.02
				engine.heartbeat:Fire(0.02)
				expect(status:peek().retained <= 12):toBe(true)
			end
			expect(status:peek().total):toBe(2)
			stop()
			runtime:dispose()
		end)

		it("prepares new outline rows before opening their space", function(_own, t)
			local now = 0
			local engine, runtime, UI, target, _, ctx = setup({
				motionLevel = "normal",
				clock = function()
					return now
				end,
			})
			ctx.config.services.RunService =
				Nodes.service({ PreRender = engine.heartbeat, Heartbeat = engine.heartbeat }, "RunService")
			local expanded = Compose.cell<<{ [string]: boolean }>>({})
			local controls: FixtureComposeTypes.OrderedCollectionControls<string> = {}
			local release: (() -> ())? = nil
			local stop, root = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedOutlineSpec<OutlineRecord, string> = {
					from = typed<<{ OutlineRecord }>>({
						{ id = "folder", children = { { id = "child" } } },
						{ id = "last" },
					}),
					key = "id",
					children = "children",
					expanded = expanded,
					mode = "all",
					itemSize = 80,
					controls = controls,
					render = function(current): GuiObject
						local caption = Facet.host(runtime).TextLabel {
							Text = current:peek().id,
							Size = engine.types.UDim2.new(1, 0, 0, 40),
						}
						if current:peek().id == "child" then
							release = require("../src/ui/text_measure").hold(caption)
						end
						return caption
					end,
				}
				return UI.Outline(listSpec)
			end, target, "ScrollingFrame")
			t:defer(function()
				stop()
				runtime:dispose()
			end)
			local function step()
				for _, node in (Nodes.as(root, "ScrollingFrame")):GetDescendants() do
					if node:IsA("GuiObject") then
						engine.environment.poke(
							VerifyRoblox.assertInstance(node),
							"AbsoluteSize",
							engine.types.Vector2.new(400, 40)
						)
					end
					if node:IsA("TextLabel") then
						engine.environment.poke(
							VerifyRoblox.assertInstance(node),
							"TextBounds",
							engine.types.Vector2.new(80, 20)
						)
					end
				end
				now += 1 / 60
				engine.heartbeat:Fire(1 / 60)
			end
			for _ = 1, 4 do
				step()
			end
			expanded:set({ folder = true })
			for _ = 1, 8 do
				step()
				expect(assert(controls.placementOf)(2).size):toBe(0)
				expect(assert(controls.placementOf)(3).offset):toBe(80)
			end
			assert(release)()
			for _ = 1, 20 do
				step()
			end
			expect(assert(controls.placementOf)(2).size):toBe(80)
		end)

		scenario("animates row extent on expansion and collapse and honors reduced motion", function()
			for _, reduced in { false, true } do
				local now = 0
				local engine, runtime, UI, target = setup({
					motionLevel = if reduced then "none" else "normal",
					clock = function()
						return now
					end,
				})
				local expanded = Compose.cell({})
				local controls: Compose.OrderedCollectionControls<string> = {}
				local stop, node = Nodes.mount(runtime, function()
					local listSpec: FixtureCollectionProps.KeyedOutlineSpec<OutlineRecord, string> = {
						from = typed<<{ OutlineRecord }>>({
							{ id = "folder", children = { { id = "child" } } },
							{ id = "last" },
						}),
						key = "id",
						children = "children",
						expanded = expanded,
						mode = "all",
						itemSize = 80,
						controls = controls,
						render = function(): GuiObject
							return Facet.host(runtime).Frame {
								Size = engine.types.UDim2.new(1, 0, 0, 40),
							}
						end,
					}
					return UI.Outline(listSpec)
				end, target, "ScrollingFrame")
				expanded:set({ folder = true })
				if not reduced then
					now += 0.025
					engine.heartbeat:Fire(0.025)
					local size = assert(controls.placementOf)(2).size
					expect(size > 0 and size < 80):toBe(true)
				end
				now += 1
				engine.heartbeat:Fire(1)
				expect(assert(controls.placementOf)(2).size):toBe(80)
				expanded:set({})
				if not reduced then
					now += 0.025
					engine.heartbeat:Fire(0.025)
					local size = assert(controls.placementOf)(2).size
					expect(size > 0 and size < 80):toBe(true)
					expect(Nodes.as(node:FindFirstChild("child", true), "Frame").Interactable):toBe(false)
				end
				now += 1
				engine.heartbeat:Fire(1)
				expect((node:FindFirstChild("child", true))):toBe(nil)
				stop()
				runtime:dispose()
			end
		end)
	end)

	describe("collection row destinations", function()
		it("routes row centers to item drops, edges to insertion, and armed focus to collapsed folders", {
			id = "native_collections::collection row destinations::routes row centers to item drops, edges to insertion, and armed focus to collapsed folders",
			run = function()
				for _, kind in { "VirtualList", "VirtualGrid", "Outline", "Table" } do
					local engine, runtime, UI, target, gui, ctx = setup({ userInputService = {} })
					local drops, reorders = {}, {}
					local stop, node = Nodes.mount(runtime, function()
						local spec: { [string]: unknown } = {
							from = {
								{ id = 1, label = "File" },
								{ id = 2, label = "Folder", children = { { id = 4, label = "Child" } } },
								{ id = 3, label = "File" },
							},
							key = function(item: { id: number }): number
								return item.id
							end,
							itemSize = 60,
							editing = true,
							reorderable = true,
							collectionId = "library",
							drag = function(items: { Record }, keys: { number })
								return {
									payload = { collection = "library", items = items, keys = keys },
									operations = {
										"move",
									},
								}
							end,
							onReorder = function(keys: { number }, slot: number)
								table.insert(reorders, { keys = keys, slot = slot })
							end,
							rowDrop = function(_current: unknown, key: number): FixtureEnvironmentTypes.DropTargetSpec?
								if key ~= 2 then
									return nil
								end
								return {
									accepts = function(payload: unknown)
										return (Nodes.fields(payload)).kind ~= "blocked", "Cannot put this in a folder"
									end,
									onDrop = function(payload: unknown)
										table.insert(drops, { key, payload })
										return true
									end,
								}
							end,
							render = function(current: Compose.ReadOnlyValue<Record>)
								return button(UI, current)
							end,
						}
						if kind == "Table" then
							spec.render = nil
							spec.columns = { { id = "label", label = "Name" } }
						end
						if kind == "Outline" then
							spec.children = "children"
						end
						return Nodes.method(UI, kind)(spec)
					end, target, "GuiObject")
					local body =
						Nodes.as(if kind == "Table" then node:FindFirstChild("Body") else node, "ScrollingFrame")
					local V2 = engine.types.Vector2
					engine.environment.poke(VerifyRoblox.assertInstance(body), "AbsolutePosition", V2.new(0, 0))
					engine.environment.poke(VerifyRoblox.assertInstance(body), "AbsoluteWindowSize", V2.new(300, 240))
					nativeDrag.measure(body, engine.environment)
					local outer = Nodes.as(body:FindFirstChild("2", true), "Frame")
					engine.environment.poke(VerifyRoblox.assertInstance(outer), "AbsolutePosition", V2.new(0, 60))
					engine.environment.poke(VerifyRoblox.assertInstance(outer), "AbsoluteSize", V2.new(300, 60))
					local row = Nodes.as(outer:FindFirstChild("Content"), "GuiObject")
					engine.environment.poke(VerifyRoblox.assertInstance(row), "AbsolutePosition", V2.new(0, 60))
					engine.environment.poke(VerifyRoblox.assertInstance(row), "AbsoluteSize", V2.new(300, 60))
					local session = require("../src/ui/drag_session")(ctx)
					local source = engine.new("TextButton")
					source.Parent = target
					session.begin(source, { payload = { collection = "library", keys = { 1 } } }, "pointer", nil, false)
					session.update(V2.new(150, 90))
					expect(assert(session.state:peek()).target):toBe(row)
					expect((row:GetAttribute("FacetDropState"))):toBe("accepted")
					session.update(if kind == "VirtualGrid" then V2.new(5, 90) else V2.new(150, 61))
					expect(assert(session.state:peek()).target):toBe(body)
					expect((row:GetAttribute("FacetDropState"))):toBeNil()
					session.update(V2.new(150, 90))
					session.commit(nil)
					expect(#drops):toBe(1)
					expect(#reorders):toBe(0)
					session.begin(source, { payload = { kind = "blocked" } }, "pointer", nil, false)
					session.update(V2.new(150, 90))
					expect((row:GetAttribute("FacetDropState"))):toBe("rejected")
					expect((row:GetAttribute("FacetDropReason"))):toBe("Cannot put this in a folder")
					session.commit(nil)
					expect(#drops):toBe(1)
					session.begin(source, { payload = { kind = "file" } }, "armed", nil, false)
					local hit = Nodes.as(row:FindFirstChild("RowHit", true), "TextButton")
					expect((session.targetOf(hit))):toBe(row)
					Nodes.fire(hit.Activated, { UserInputType = engine.types.Enum.UserInputType.Touch }, 1)
					expect(#drops):toBe(2)
					expect((session.state:peek())):toBeNil()
					stop()
					runtime:dispose()
				end
			end,
		})
	end)

	local function registerRowActionScenarios(verifyHarness: Verify.Harness): ()
		require("./native_collections_table_parity")(verifyHarness)
	end

	registerRowActionScenarios(verifyHarness)
end
