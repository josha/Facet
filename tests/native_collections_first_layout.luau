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
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local FixtureEngineTypes = require("../src/ui/engine_types")
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local context = require("../src/ui/context")
	local engineLib = require("./lib/native_engine")
	local setup = require("./native_collections_fixtures").setup

	describe("Table first column layout", function()
		local scenario = Cases.bdd(it, "native_collections::Table first column layout::")
		scenario("checks first row layout before a deferred root-size observation publishes", function()
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Roblox.createRuntime(engine)
			local ctx = context(Compose, runtime, { types = engine.types })
			local Host = Facet.host(runtime)
			local stale = Compose.cell(engine.types.Vector2.zero)
			ctx.observe.AbsoluteSize = function(_node: Instance)
				return stale
			end
			local root: Frame? = nil
			local ready: FixtureComposeTypes.ReadOnlyValue<boolean>? = nil
			local stop = runtime.mount(function()
				local frame = Host.Frame { Host.TextLabel "Name" { Text = "Material" } }
				root = frame
				ready = require("../src/ui/collection_paint")(ctx, frame)
				return frame
			end, engine.new("ScreenGui"))
			local node = assert(root)
			expect(assert(ready):peek()):toBe(false)
			local geometry = node
			engine.environment.poke(
				VerifyRoblox.assertInstance(geometry),
				"AbsoluteSize",
				engine.types.Vector2.new(390, 44)
			)
			local text = (assert(node:FindFirstChild("Name")))
			engine.environment.poke(
				VerifyRoblox.assertInstance(text),
				"AbsoluteSize",
				engine.types.Vector2.new(200, 44)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(text), "TextBounds", engine.types.Vector2.new(100, 20))
			expect(assert(ready):peek()):toBe(false)
			engine.heartbeat:Fire(1 / 60)
			expect(assert(ready):peek()):toBe(true)
			expect(stale:peek()):toBe(engine.types.Vector2.zero)
			stop()
			runtime:dispose()
		end)

		scenario("allocates every Table column before its first native viewport sample after a branch swap", function()
			local engine, runtime, UI, target = setup()
			local container = engine.new("Frame")
			engine.environment.poke(
				VerifyRoblox.assertInstance(container),
				"AbsoluteSize",
				engine.types.Vector2.new(390, 200)
			)
			container.Parent = target
			local Host = Facet.host(runtime)
			local mode = Compose.cell("grid")
			type Row = { id: string, name: string, kind: string }
			local rows: { Row } =
				{ { id = "one", name = "One", kind = "Material" }, { id = "two", name = "Two", kind = "Image" } }
			local stop, mounted = Nodes.mount(runtime, function()
				return Host.Frame {
					Compose.keyed {
						from = function(use)
							return { use(mode) }
						end,
						render = function(current: Compose.ReadOnlyValue<string>): GuiObject
							if current:peek() == "table" then
								local tableSpec: FixtureCollectionProps.KeyedTableSpec<Row, string> = {
									Name = "Data",
									from = rows,
									key = "id",
									columns = {
										{ id = "name", label = "Name" },
										{ id = "kind", label = "Kind", width = 100 },
									},
								}
								return UI.Table(tableSpec)
							end
							local spec: FixtureCollectionProps.KeyedCollectionSpec<Row, string> = {
								Name = "Data",
								from = rows,
								key = "id",
								render = function(current: FixtureComposeTypes.ReadOnlyValue<Row>): GuiObject
									return Host.TextLabel { Text = current:peek().name }
								end,
							}
							return if current:peek() == "grid" then UI.VirtualGrid(spec) else UI.VirtualList(spec)
						end,
					},
				}
			end, container, "Frame")
			local root = Nodes.as(mounted, "GuiObject")
			for _, value in { "grid", "list", "table", "grid", "table", "list", "table" } do
				mode:set(value)
				if value ~= "table" then
					continue
				end
				local data = assert(root:FindFirstChild("Data", true))
				local items = assert(data:FindFirstChild("Items", true))
				local header = assert(data:FindFirstChild("Header", true))
				for _, row in items:GetChildren() do
					for _, id in { "name", "kind" } do
						local cell = Nodes.as(assert(row:FindFirstChild(id, true)), "GuiObject")
						local heading = Nodes.as(assert(header:FindFirstChild(id)), "GuiObject")
						expect(cell.Size.X.Offset > 0):toBe(true)
						expect(cell.Size.X.Offset):toBe(heading.Size.X.Offset)
					end
				end
				for _, node in data:GetDescendants() do
					if node:IsA("GuiObject") then
						local geometry = node
						engine.environment.poke(
							VerifyRoblox.assertInstance(geometry),
							"AbsoluteSize",
							engine.types.Vector2.new(math.max(1, Nodes.as(node, "GuiObject").Size.X.Offset), 44)
						)
						if
							Nodes.as(node, "GuiObject"):IsA("TextLabel")
							or Nodes.as(node, "GuiObject"):IsA("TextButton")
						then
							engine.environment.poke(
								VerifyRoblox.assertInstance(geometry),
								"TextBounds",
								engine.types.Vector2.new(40, 20)
							)
						end
					end
				end
				engine.heartbeat:Fire(0)
				local painted = 0
				for _, row in items:GetChildren() do
					local content = Nodes.as(row:FindFirstChild("Content"), "CanvasGroup")
					expect(content.GroupTransparency):toBe(0)
					painted += 1
				end
				expect(painted):toBe(2)
			end
			stop()
		end)
	end)

	describe("collection first layout", function()
		it("reserves the native automatic button height in a list row", {
			id = "native_collections::automatic-button-extent",
			run = function()
				local engine, runtime, UI, target = setup()
				local Host = Facet.host(runtime)
				local controls: FixtureComposeTypes.OrderedCollectionControls<string> = {}
				local spec: FixtureCollectionProps.KeyedCollectionSpec<string, string> = {
					from = { "all", "motors" },
					key = function(item)
						return item
					end,
					itemSize = 48,
					mode = "all",
					controls = controls,
					render = function()
						return Host.TextButton "Category" { AutomaticSize = engine.types.Enum.AutomaticSize.XY }
					end,
				}
				local stop, node = Nodes.mount(runtime, function()
					return UI.VirtualList(spec)
				end, target, "ScrollingFrame")
				local button = assert((Nodes.as(node, "Instance")):FindFirstChild("Category", true))
				local geometry = button
				engine.environment.poke(
					VerifyRoblox.assertInstance(geometry),
					"AbsoluteSize",
					engine.types.Vector2.new(90, 66)
				)
				expect(assert(controls.placementOf)(2).offset):toBe(66)
				stop()
				runtime:dispose()
			end,
		})
		it("grows automatic list layouts past the estimate without shrinking fixed rows", {
			id = "native_collections::automatic-row-extent",
			run = function()
				for _, measure in { "default", "fixed" } do
					local engine, runtime, UI, target = setup()
					local Host = Facet.host(runtime)
					local controls: FixtureComposeTypes.OrderedCollectionControls<string> = {}
					local spec: FixtureCollectionProps.KeyedCollectionSpec<string, string> = {
						from = { "one", "two" },
						key = function(item)
							return item
						end,
						itemSize = 64,
						mode = "all",
						controls = controls,
						measure = if measure == "fixed" then false else nil,
						render = function()
							return Host.Frame "Row" {
								Size = engine.types.UDim2.new(1, 0, 0, 0),
								AutomaticSize = engine.types.Enum.AutomaticSize.Y,
								Host.UIListLayout {},
							}
						end,
					}
					local stop, node = Nodes.mount(runtime, function()
						return UI.VirtualList(spec)
					end, target, "ScrollingFrame")
					local row = Nodes.as(assert((Nodes.as(node, "Instance")):FindFirstChild("Row", true)), "GuiObject")
					local geometry = row
					engine.environment.poke(
						VerifyRoblox.assertInstance(geometry),
						"AbsoluteSize",
						engine.types.Vector2.new(300, 140)
					)
					expect(assert(controls.placementOf)(2).offset):toBe(if measure == "fixed" then 64 else 140)
					engine.environment.poke(
						VerifyRoblox.assertInstance(geometry),
						"AbsoluteSize",
						engine.types.Vector2.new(300, 32)
					)
					expect(assert(controls.placementOf)(2).offset):toBe(64)
					stop()
					runtime:dispose()
				end
			end,
		})
		it("paints complete rows on the first layout of an ordinary grid list table branch", {
			id = "native_collections::collection first layout::paints complete rows on the first layout of an ordinary grid list table branch",
			run = function()
				local engine, runtime, UI, target = setup()
				local V2 = engine.types.Vector2
				local container = engine.new("Frame")
				engine.environment.poke(VerifyRoblox.assertInstance(container), "AbsoluteSize", V2.new(390, 200))
				container.Parent = target
				local Host = Facet.host(runtime)
				local mode = Compose.cell("grid")
				local rows = { { id = "one", label = "One" }, { id = "two", label = "Two" } }
				local function text(
					current: FixtureComposeTypes.ReadOnlyValue<{ id: string, label: string }>
				): GuiObject
					return Nodes.as(Host.TextLabel "Name" { Text = current:peek().label }, "GuiObject")
				end
				local stop, mountedRoot = Nodes.mount(runtime, function()
					local contents: FixtureEngineTypes.FrameNativeProps = {
						UI.Picker "Selector" {
							selected = mode,
							style = "segmented",
							options = {
								{ value = "grid", label = "Grid" },
								{ value = "list", label = "List" },
								{ value = "table", label = "Table" },
							},
						},
						Compose.keyed {
							from = function(use)
								return { use(mode) }
							end,
							render = function(current: Compose.ReadOnlyValue<string>): GuiObject
								if current:peek() == "table" then
									local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: string, label: string }, string> =
										{
											Name = "Data",
											from = rows,
											key = "id",
											itemSize = 44,
											columns = {
												{ id = "name", label = "Name", width = 180, render = text },
												{
													id = "kind",
													label = "Kind",
													width = 100,
													render = function(
														_current: FixtureComposeTypes.ReadOnlyValue<{ id: string, label: string }>
													): GuiObject
														return Host.TextLabel "Kind" { Text = "Material" }
													end,
												},
											},
										}
									return UI.Table(tableSpec)
								end
								local props: FixtureCollectionProps.KeyedCollectionSpec<{ id: string, label: string }, string> =
									{
										Name = "Data",
										from = rows,
										key = "id",
										itemSize = 44,
										columns = 2,
										render = text,
									}
								return if current:peek() == "grid" then UI.VirtualGrid(props) else UI.VirtualList(props)
							end,
						},
					}
					return Host.Frame(contents)
				end, container, "Frame")
				local root = Nodes.as(mountedRoot, "Frame")
				local function layout()
					local data = assert(root:FindFirstChild("Data", true))
					for _ = 1, 2 do
						local nodes = data:GetDescendants()
						table.insert(nodes, data)
						for _, node in nodes do
							if node:IsA("GuiObject") then
								engine.environment.poke(
									VerifyRoblox.assertInstance(node),
									"AbsoluteSize",
									engine.types.Vector2.new(390, 200)
								)
								if node:IsA("ScrollingFrame") then
									engine.environment.poke(
										VerifyRoblox.assertInstance(node),
										"AbsoluteWindowSize",
										engine.types.Vector2.new(390, 200)
									)
								end
								if node:IsA("TextLabel") or node:IsA("TextButton") then
									engine.environment.poke(
										VerifyRoblox.assertInstance(node),
										"TextBounds",
										engine.types.Vector2.new(60, 20)
									)
								end
							end
						end
					end
				end
				for _, value in
					{ "grid", "list", "table", "grid", "table", "list", "grid", "list", "table", "list", "grid" }
				do
					local selector = Nodes.as(
						(assert(assert(root:FindFirstChild("Selector", true)):FindFirstChild(value, true))),
						"TextButton"
					)
					local activationSignal = selector.Activated
					Nodes.fire(activationSignal)
					expect(mode:peek()):toBe(value)
					expect(selector:HasTag("facet-selected")):toBe(true)
					local mounted =
						Nodes.as(assert(root:FindFirstChild("Data", true)):FindFirstChild("Items", true), "Frame")
					expect(`{value} Items mounted {mounted ~= nil}`):toBe(`{value} Items mounted true`)
					expect(#assert(mounted):GetChildren() >= 2):toBe(true)
					layout()
					for _ = 1, 4 do
						engine.heartbeat:Fire(1 / 60)
						local painted = 0
						local data = assert(root:FindFirstChild("Data", true))
						for _, node in data:GetDescendants() do
							if
								node:IsA("CanvasGroup")
								and node:GetAttribute("FacetCollectionRow")
								and node.GroupTransparency == 0
							then
								local name = Nodes.as(assert(node:FindFirstChild("Name", true)), "TextLabel")
								expect(name.AbsoluteSize.X > 0 and name.TextBounds.X > 0):toBe(true)
								if value == "table" then
									local kind = Nodes.as(assert(node:FindFirstChild("Kind", true)), "TextLabel")
									expect(kind.AbsoluteSize.X > 0 and kind.TextBounds.X > 0):toBe(true)
									expect(data:FindFirstChild("Header", true) ~= nil):toBe(true)
								end
								painted += 1
							end
						end
						expect(`{value} painted rows {painted}`):toBe(`{value} painted rows 2`)
					end
				end
				stop()
				runtime:dispose()
			end,
		})
	end)

	describe("collection data presentation", function()
		it("paints filtered roots at full extent without an expansion entrance", {
			id = "native_collections::collection data presentation::paints filtered roots at full extent without an expansion entrance",
			run = function()
				type Row = { id: string, label: string }
				for _, kind in { "Outline", "Table" } do
					local engine, runtime, UI, target = setup({ motionLevel = "normal" })
					local Host = Facet.host(runtime)
					local children: { Row } = { { id = "two", label = "Two" }, { id = "three", label = "Three" } }
					local rows = Compose.cell<<{ Row }>>({ { id = "folder", label = "Folder" } })
					local status = require("./lib/cells").collectionStatus()
					local controls: FixtureComposeTypes.OrderedCollectionControls<string> = {}
					local stop = runtime.mount(function(): GuiObject
						local spec: FixtureCollectionProps.KeyedOutlineSpec<Row, string> = {
							from = rows,
							key = function(item: Row): string
								return item.id
							end,
							mode = "all",
							itemSize = 44,
							status = status,
							controls = controls,
							children = function(item: Row): { Row }?
								return if item.id == "folder" then children else nil
							end,
							render = function(current: FixtureComposeTypes.ReadOnlyValue<Row>): GuiObject
								return Nodes.as(Host.TextLabel { Text = current:peek().label }, "TextLabel")
							end,
						}
						if kind == "Outline" then
							return UI.Outline(spec)
						end
						local tableSpec: FixtureCollectionProps.KeyedTableSpec<Row, string> = {
							from = rows,
							key = function(item: Row): string
								return item.id
							end,
							mode = "all",
							itemSize = 44,
							status = status,
							controls = controls,
							children = spec.children,
							columns = {
								{
									id = "label",
									label = "Name",
									value = function(item: Row): string
										return item.label
									end,
								},
							},
						}
						return UI.Table(tableSpec)
					end, target)
					expect(status:peek().retained):toBe(1)
					for _, nextRows in { children, { children[2], children[1] }, { { id = "new", label = "New" } } } do
						rows:set(nextRows)
						expect(status:peek().retained):toBe(#nextRows)
						for index = 1, #nextRows do
							expect(assert(controls.placementOf)(index).size):toBe(44)
						end
						engine.heartbeat:Fire(1 / 60)
						expect(status:peek().retained):toBe(#nextRows)
					end
					stop()
					runtime:dispose()
				end
			end,
		})
	end)
end
