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
	local it, expect = test.it, test.expect
	local cells = require("./lib/cells")
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	type Use = FixtureComposeTypes.Use
	type Record = { id: number, label: string }
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key
	local button = require("./native_collections_fixtures").button
	local scenario = Cases.bdd(it, "native_collections::Compose native collections::")

	scenario("keeps block tables fully mounted and discloses collapsed columns without losing cell state", function()
		local engine, runtime, UI, target = setup()
		local builds = 0
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<
				{ id: number, first: string, second: string, third: string },
				number
			> =
				{
					from = { { id = 1, first = "One", second = "Two", third = "Full hidden value" } },
					key = key,
					scrolls = false,
					itemSize = 40,
					columns = {
						{ id = "first", width = 100 },
						{ id = "second", width = 100 },
						{
							id = "third",
							label = "Third",
							width = 100,
							priority = 3,
							render = function(): GuiObject
								builds += 1
								return Facet.host(runtime).TextBox({
									Text = "Local edit",
								})
							end,
						},
					},
				}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
		expect(body.ScrollingEnabled):toBe(false)
		expect(node.Size.Y.Offset):toBe(80)
		local row = Nodes.as(body:FindFirstChild("1", true), "Frame")
		local cell = Nodes.as(row:FindFirstChild("third", true), "Frame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(250, 40)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		expect(cell.Visible):toBe(false)
		local menu = Nodes.as(row:FindFirstChild("Details", true), "TextButton")
		Nodes.fire(menu.Activated)
		local fullValue =
			Nodes.as(Nodes.as(target:FindFirstChild("Popup", true), "Frame"):FindFirstChild("third", true), "Frame")
		expect(fullValue ~= nil):toBe(true)
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(400, 40)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		expect((row:FindFirstChild("third", true))):toBe(cell)
		expect(cell.Visible):toBe(true)
		expect(builds):toBe(1)
		stop()
		runtime:dispose()
	end)

	scenario("uses new grid neighbors when responsive columns change without changing total extent", function()
		local engine, runtime, UI, target = setup()
		local columns, focus: FixtureCollectionTypes.FocusControls<number> = Compose.cell(4), {}
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = records(12),
				key = key,
				itemSize = 20,
				columns = columns,
				focus = focus,
				render = function(current): GuiObject
					return button(UI, current)
				end,
			}
			return UI.VirtualGrid(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		assert(focus.focus)(2)
		columns:set(5)
		assert(focus.move)("down")
		expect((assert(focus.current):peek())):toBe(7)
		stop()
		runtime:dispose()
	end)

	scenario("drops removed measurements and refreshes current-item row actions under stable keys", function()
		local engine, runtime, UI, target = setup()
		local source, status = Compose.cell(records(2)), cells.collectionStatus()
		local invoked = ""
		local stop, node = Nodes.mount(runtime, function()
			local listSpec: FixtureCollectionProps.KeyedCollectionSpec<Record, number> = {
				from = source,
				key = key,
				itemSize = 20,
				status = status,
				measure = true,
				render = function(current): GuiObject
					return UI.RowActions {
						open = Compose.cell<<"leading" | "trailing" | nil>>("trailing"),
						content = button(UI, current),
						trailing = function(use: Use): { FixtureCollectionTypes.RowAction }
							local item = use(current)
							return {
								{
									id = "Save",
									label = item.label,
									onActivate = function()
										invoked = item.label
									end,
								},
							}
						end,
					}
				end,
			}
			return UI.VirtualList(listSpec)
		end, target, "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		local row = Nodes.as(
			Nodes.as(Nodes.as(node, "GuiObject"):FindFirstChild("1", true), "GuiObject"):FindFirstChild("Content"),
			"CanvasGroup"
		)
			:GetChildren()[1]
		engine.environment.poke(VerifyRoblox.assertInstance(row), "AbsoluteSize", engine.types.Vector2.new(200, 60))
		expect(status:peek().extent):toBe(80)
		local action = Nodes.as(row:FindFirstChild("Save", true), "TextButton")
		source:set({ { id = 1, label = "Latest" }, { id = 2, label = "Second" } })
		expect((row:FindFirstChild("Save", true))):toBe(action)
		expect(action.Text):toBe("Latest")
		Nodes.fire(action.Activated)
		expect(invoked):toBe("Latest")
		source:set({ { id = 2, label = "Second" } })
		source:set(records(2))
		expect(status:peek().extent):toBe(40)
		stop()
		runtime:dispose()
	end)

	scenario("locks vertical gestures, opens short velocity flicks and cancels disabled drags", function()
		local now = 0
		local engine, runtime, UI, target = setup({
			clock = function()
				return now
			end,
		})
		local enabled, open: FixtureComposeTypes.Value<("leading" | "trailing")?>, invoked =
			Compose.cell(true), Compose.cell<<("leading" | "trailing")?>>(nil), 0
		local stop, node = Nodes.mount(runtime, function()
			return UI.RowActions {
				content = Nodes.as(UI.Button "Action" { label = "Row" }, "GuiObject"),
				open = open,
				enabled = enabled,
				trailing = {
					typed<<FixtureCollectionTypes.RowAction>>({
						id = "Save",
						icon = "rbxassetid://1",
						label = "Save",
						onActivate = function()
							invoked += 1
						end,
					}),
				},
			}
		end, target, "Frame")
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(300, 40))
		local detector = assert(
			Nodes.as(node:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
		)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(200, 0))
		now = 0.1
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(195, 60))
		Nodes.fire(detector.DragEnd)
		expect((open:peek())):toBeNil()
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(200, 0))
		now = 0.11
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(188, 0))
		expect(Nodes.as(node:FindFirstChild("trailing"), "Frame").Size.X.Offset):toBe(12)
		expect(Nodes.as(node:FindFirstChild("LeadingIcon", true), "ImageLabel").Image):toBe("rbxassetid://1")
		Nodes.fire(detector.DragEnd)
		expect((open:peek())):toBe("trailing")
		open:set(nil)
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(200, 0))
		now = 0.3
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(-100, 0))
		enabled:set(false)
		Nodes.fire(detector.DragEnd)
		expect((open:peek())):toBeNil()
		expect(invoked):toBe(0)
		expect(detector.Enabled):toBe(false)
		stop()
		runtime:dispose()
	end)

	scenario("ignores stale zero table cell bounds and accepts a real zero height", function()
		local engine, runtime, UI, target, _, ctx = setup()
		local Host = Facet.host(runtime)
		local observed = Compose.cell(engine.types.Vector2.zero)
		local original = ctx.observe.AbsoluteSize
		ctx.observe.AbsoluteSize = function(node: GuiBase2d)
			return if node.Name == "DelayedHeight" then observed else original(node)
		end
		local controls: FixtureComposeTypes.OrderedCollectionControls<number> = {}
		local function delayed(): GuiObject
			return Host.Frame {
				Name = "DelayedHeight",
				Size = engine.types.UDim2.fromOffset(200, 60),
			}
		end
		local column: FixtureCollectionTypes.TableColumn<{ id: number }, number> = {
			id = "content",
			render = delayed,
		}
		local stop, mounted = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: number }, number> = {
				from = { { id = 1 }, { id = 2 } },
				key = function(item: { id: number }): number
					return item.id
				end,
				controls = controls,
				columns = { column },
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local node = Nodes.as(mounted, "Frame")
		local body = (assert(node:FindFirstChild("Body")))
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 200)
		)
		local minimum = assert(controls.placementOf)(2).offset
		local measured = (assert(node:FindFirstChild("DelayedHeight", true)))
		engine.environment.poke(
			VerifyRoblox.assertInstance(measured),
			"AbsoluteSize",
			engine.types.Vector2.new(200, 60)
		)
		observed:set(engine.types.Vector2.new(200, 60))
		expect(assert(controls.placementOf)(2).offset):toBe(76)
		observed:set(engine.types.Vector2.zero)
		expect(assert(controls.placementOf)(2).offset):toBe(76)
		engine.environment.poke(VerifyRoblox.assertInstance(measured), "AbsoluteSize", engine.types.Vector2.zero)
		observed:set(engine.types.Vector2.new(200, 0))
		engine.heartbeat:Fire(1 / 60)
		engine.heartbeat:Fire(1 / 60)
		expect(assert(controls.placementOf)(2).offset):toBe(minimum)
		stop()
		runtime:dispose()
	end)

	scenario("adapts table row and header height from native text bounds and preferred input", function()
		local engine, runtime, UI, target, _, ctx = setup({
			userInputService = {},
			theme = {
				identity = { rendering = "smooth" },
				metrics = { controlSizes = { regular = { height = 32 } } },
			},
		})
		local controls: FixtureComposeTypes.OrderedCollectionControls<number> = {}
		local stop, node = Nodes.mount(runtime, function()
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<Record, number> = {
				from = records(2),
				key = key,
				controls = controls,
				columns = { { id = "label", label = "Label" } },
			}
			return UI.Table(tableSpec)
		end, target, "Frame")
		local body = Nodes.as(node:FindFirstChild("Body"), "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			engine.types.Vector2.new(200, 100)
		)
		engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
		local row = Nodes.as(body:FindFirstChild("1", true), "Frame")
		expect(assert(controls.placementOf)(2).offset):toBe(40)
		engine.environment.poke(
			VerifyRoblox.assertInstance(row:FindFirstChild("Value", true)),
			"TextBounds",
			engine.types.Vector2.new(100, 60)
		)
		expect(assert(controls.placementOf)(2).offset):toBe(76)
		engine.environment.poke(
			VerifyRoblox.assertInstance(node:FindFirstChild("Sort", true)),
			"TextBounds",
			engine.types.Vector2.new(100, 70)
		)
		expect(body.Position.Y.Offset):toBe(86)

		engine.environment.poke(
			VerifyRoblox.assertInstance(node:FindFirstChild("LayoutUnit")),
			"AbsoluteSize",
			engine.types.Vector2.new(2, 2)
		)
		expect(body.Position.Y.Offset):toBe(51)
		expect(assert(controls.placementOf)(2).offset):toBe(46)
		local header = Nodes.as(node:FindFirstChild("Header"), "ScrollingFrame")
		engine.environment.poke(
			VerifyRoblox.assertInstance(header:FindFirstChildWhichIsA("UIListLayout")),
			"AbsoluteContentSize",
			engine.types.Vector2.new(800, 102)
		)
		for _, label in node:GetDescendants() do
			if label.Name == "Undisclosed" then
				engine.environment.poke(VerifyRoblox.assertInstance(label), "TextFits", true)
			end
		end
		expect(body.CanvasSize.X.Offset):toBe(400)
		body.CanvasPosition = engine.types.Vector2.new(80, 0)
		expect(header.Position.X.Offset):toBe(0)
		expect(header:IsA("ScrollingFrame")):toBe(true)
		expect(header.CanvasPosition.X):toBe(80)
		expect(header.CanvasSize.X.Offset):toBe(400)
		header.CanvasPosition = engine.types.Vector2.new(60, 0)
		expect(body.CanvasPosition.X):toBe(60)
		body.CanvasPosition = engine.types.Vector2.zero
		engine.environment.poke(
			VerifyRoblox.assertInstance(node:FindFirstChild("LayoutUnit")),
			"AbsoluteSize",
			engine.types.Vector2.one
		)

		engine.environment.poke(
			VerifyRoblox.assertInstance(assert(ctx.config.userInputService)),
			"PreferredInput",
			engine.types.Enum.PreferredInput.Touch
		)
		engine.environment.poke(
			VerifyRoblox.assertInstance(row:FindFirstChild("Value", true)),
			"TextBounds",
			engine.types.Vector2.new(100, 8)
		)
		expect(assert(controls.placementOf)(2).offset):toBe(60)
		engine.environment.poke(
			VerifyRoblox.assertInstance(row:FindFirstChild("Value", true)),
			"TextBounds",
			engine.types.Vector2.new(100, 60)
		)
		expect(assert(controls.placementOf)(2).offset):toBe(76)
		expect((body:FindFirstChild("1", true))):toBe(row)
		engine.environment.poke(
			VerifyRoblox.assertInstance(node:FindFirstChild("Sort", true)),
			"TextBounds",
			engine.types.Vector2.new(100, 20)
		)
		expect(body.Position.Y.Offset):toBe(44)
		local value = Nodes.as(row:FindFirstChild("Value", true), "TextLabel")
		value.Text = ""
		engine.environment.poke(VerifyRoblox.assertInstance(value), "TextBounds", engine.types.Vector2.zero)
		expect(assert(controls.placementOf)(2).offset):toBe(60)
		value.Text = "Restored"
		engine.environment.poke(VerifyRoblox.assertInstance(value), "TextBounds", engine.types.Vector2.new(100, 60))
		expect(assert(controls.placementOf)(2).offset):toBe(76)
		stop()
		runtime:dispose()
	end)
end
