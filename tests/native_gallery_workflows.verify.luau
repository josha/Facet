--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type Environment = typeof(require("@repo/tools/typecheck/aliases").ControlOptions.environment)
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Compose: ComposeModule = Facet.Compose

	local function nativeContext(environment: Environment)
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local viewport = Compose.cell({ width = 1280, height = 720 })
		local target = engine.new("Folder")
		local guiService = engine.new("GuiService")
		local ctx = Nodes.context {
			Facet = Facet,
			Compose = Compose,
			runtime = runtime,
			Host = Facet.host(runtime),
			types = engine.types,
			viewport = viewport,
			inputTarget = target,
			worldTarget = engine.new("Folder"),
			guiService = guiService,
			runService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService"),
			UI = Facet.controls(runtime, {
				types = engine.types,
				viewport = viewport,
				guiService = guiService,
				services = { GuiService = guiService },
				inputParent = target,
				motionLevel = "none",
				environment = environment,
			}),
		}
		return ctx, engine, target, viewport
	end

	local find = Nodes.find

	type Screen = { read screen: () -> Instance, read dispose: (() -> ())? }
	local function mount<G>(definition: { read build: (ExampleContext) -> G & Screen }, environment: Environment)
		local ctx, engine, target, viewport = nativeContext(environment)
		local built: (G & Screen)? = nil
		local scope: ExampleContext = ctx
		local runtime: Facet.Runtime = ctx.runtime
		local stop, node = Nodes.mount(runtime, function(): Instance
			local result = definition.build(scope)
			built = result
			if result.dispose then
				Compose.cleanup(result.dispose)
			end
			return scope.Host.ScreenGui "DemoScreen" { result.screen() }
		end, target, "ScreenGui")
		return assert(built), node, function()
			stop()
			ctx.runtime:dispose()
		end, ctx, engine, viewport
	end

	describe("native gallery workflows", function()
		it("keeps restored search results between Search and the next field", {
			id = "native_gallery_workflows::native gallery workflows::keeps restored search results between Search and the next field",
			run = function()
				local built, node, stop = mount(require("../examples/gallery/scenarios/text_controls"), nil)
				local search = Nodes.as(find(node, "Search"), "Frame")
				local body = Nodes.as(find(node, "Body"), "Frame")
				local function result(): TextLabel?
					for _, child in body:GetChildren() do
						if child:IsA("TextLabel") and child.Text == "Coastal circuit" then
							return child
						end
					end
					return nil
				end
				expect(assert(result()).LayoutOrder > search.LayoutOrder):toBe(true)
				local field = assert(search:FindFirstChildWhichIsA("TextBox", true))
				field:CaptureFocus()
				field.Text = "no matching record"
				field:ReleaseFocus()
				Nodes.fire(Nodes.as(find(search, "Clear"), "TextButton").Activated)
				local restored = Nodes.as(result(), "TextLabel")
				expect(restored ~= nil):toBe(true)
				expect(restored.LayoutOrder > search.LayoutOrder):toBe(true)
				expect(restored.LayoutOrder < Nodes.as(find(node, "Laps"), "Frame").LayoutOrder):toBe(true)
				stop()
			end,
		})
		it("allocates a natural rail slot", {
			id = "native_gallery_workflows::native gallery workflows::allocates a natural rail slot",
			run = function()
				local _, node, stop, ctx, engine =
					mount(require("../examples/gallery/scenarios/adaptive_controls"), nil)
				local row = Nodes.as(find(node, "NavRailRow"), "Frame")
				expect(assert(row:FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(
					ctx.types.Enum.FillDirection.Horizontal
				)
				expect(Nodes.as(find(node, "NavRail"), "Frame").Size.X.Offset):toBe(0)
				expect(Nodes.as(find(node, "NavRail"), "Frame").Size.X.Scale):toBe(0)
				expect(Nodes.as(find(node, "NavRail"), "Frame").AutomaticSize):toBe(ctx.types.Enum.AutomaticSize.XY)
				local option = Nodes.as(Nodes.as(find(node, "NavRail"), "Frame"):FindFirstChild("browse"), "TextButton")
				expect(option.Size.X.Scale):toBe(0)
				expect(option.AutomaticSize):toBe(ctx.types.Enum.AutomaticSize.XY)
				expect(
					assert(Nodes.as(find(node, "NavReadout"), "TextLabel"):FindFirstChildWhichIsA("UIFlexItem")).FlexMode
				):toBe(ctx.types.Enum.UIFlexMode.Fill)
				stop()
			end,
		})
		it("bounds fixed Lab previews to their room", {
			id = "native_gallery_workflows::native gallery workflows::bounds fixed Lab previews to their room",
			run = function()
				local ctx, engine = nativeContext(nil)
				local available = Compose.cell(365)
				local factory = require("../examples/facet-lab/src/variant_cell")
				local root: Frame? = nil
				local scope: ExampleContext = ctx
				local runtime: Facet.Runtime = ctx.runtime
				local close = runtime.mount(function(): Instance
					local result = factory(scope.UI, { width = 460, height = 200 }, available)
					root = result
					return result
				end, engine.new("ScreenGui"))
				local bounds = assert(assert(root):FindFirstChildWhichIsA("UISizeConstraint"))
				expect(bounds.MaxSize.X):toBe(365)
				available:set(300)
				expect(bounds.MaxSize.X):toBe(300)
				close()
				ctx.runtime:dispose()
			end,
		})
		it("fits every word keyboard key and crossword rack slot in a narrow row", {
			id = "native_gallery_workflows::native gallery workflows::fits every word keyboard key and crossword rack slot in a narrow row",
			run = function()
				local word, node, stop, ctx = mount(require("../examples/gallery/examples/05_word_game"), nil)
				for row = 1, 2 do
					local keys = Nodes.as(find(node, "kbrow" .. row), "Frame")
					local layout = assert(keys:FindFirstChildWhichIsA("UIListLayout"))
					for _, width in { 240, 288, 369, 472 } do
						local total, count = 0, 0
						for _, key in keys:GetChildren() do
							if key:IsA("GuiButton") then
								expect(key.AutomaticSize):toBe(ctx.types.Enum.AutomaticSize.None)
								local extent = key.Size.X.Scale * width + key.Size.X.Offset
								expect(extent >= 20):toBe(true)
								total += extent
								count += 1
							end
						end
						expect(count):toBe(if row == 1 then 10 else 9)
						total += (count - 1) * layout.Padding.Offset
						expect(total <= width + 0.001 and total >= width - 10):toBe(true)
					end
				end
				local cap = assert(Nodes.as(find(node, "kb"), "Frame"):FindFirstChildWhichIsA("UISizeConstraint"))
				expect(cap.MaxSize.X):toBe(640)
				expect(cap.MinSize.X):toBe(0)
				local finalRow = Nodes.as(find(node, "kbrow3"), "Frame")
				expect(finalRow.Size.X.Scale):toBe(1)
				local count = 0
				for _, key in finalRow:GetChildren() do
					if key:IsA("GuiButton") then
						local command = key.Name == "key_Enter" or key.Name == "key_Back"
						expect(key.AutomaticSize):toBe(ctx.types.Enum.AutomaticSize.None)
						local flex = assert(key:FindFirstChildWhichIsA("UIFlexItem"))
						if command then
							expect(`{flex.FlexMode.Name} {flex.GrowRatio}`):toBe("Custom 1.5")
						else
							expect(flex.FlexMode):toBe(ctx.types.Enum.UIFlexMode.Fill)
						end
						expect(Nodes.as(key, "TextButton").TextWrapped):toBe(false)
						expect(key.Size.Y.Offset):toBe(44)
						count += 1
					end
				end
				expect(count):toBe(9)

				Nodes.fire(Nodes.as(find(node, "key_O"), "TextButton").Activated)
				Nodes.fire(Nodes.as(find(node, "key_P"), "TextButton").Activated)
				expect((word.row(1))):toBe("OP")
				Nodes.fire(Nodes.as(find(node, "key_Back"), "TextButton").Activated)
				expect((word.row(1))):toBe("O")
				Nodes.fire(Nodes.as(find(node, "key_Enter"), "TextButton").Activated)
				expect((word.activeRow())):toBe(1)
				expect(word.status():find("Not enough letters", 1, true) ~= nil):toBe(true)
				stop()
				local crossword, cross, close, crossCtx =
					mount(require("../examples/gallery/examples/06_tile_game"), nil)
				local rack = Nodes.as(find(cross, "rack"), "Frame")
				local grid = assert(rack:FindFirstChildWhichIsA("UIGridLayout"))
				for _, width in { 240, 288, 360 } do
					local total = 7 * (grid.CellSize.X.Scale * width + grid.CellSize.X.Offset)
						+ 6 * grid.CellPadding.X.Offset
					expect(total <= width + 0.001 and total >= width - 10):toBe(true)
				end
				for _, name in { "Stats", "Actions" } do
					local row = Nodes.as(find(cross, name), "Frame")
					expect((row:FindFirstChildWhichIsA("UIGridLayout"))):toBe(nil)
					expect(row:FindFirstChildWhichIsA("UIListLayout") ~= nil):toBe(true)
					expect(row.AutomaticSize):toBe(crossCtx.types.Enum.AutomaticSize.Y)
				end
				local letter = crossword.rackLetter(7)
				Nodes.fire(Nodes.as(find(rack, "rt7"), "TextButton").Activated)
				Nodes.fire(Nodes.as(find(assert(find(cross, "cell4_4")), "tap"), "TextButton").Activated)
				expect((crossword.pendingAt(4, 4))):toBe(letter)
				Nodes.fire(Nodes.as(find(assert(find(cross, "Actions")), "Undo"), "TextButton").Activated)
				expect((crossword.rackLetter(7))):toBe(letter)
				close()
			end,
		})

		it("keeps Basics settings and numeric layout order across viewport changes", {
			id = "native_gallery_workflows::native gallery workflows::keeps Basics settings and numeric layout order across viewport changes",
			run = function()
				local built, node, stop, ctx, engine, viewport =
					mount(require("../examples/gallery/scenarios/adaptive_controls"), nil)
				local volume = Nodes.as(find(node, "Volume"), "Frame")
				Nodes.fire(Nodes.as(find(volume, "Increase"), "TextButton").Activated)
				local current = built.report().volume
				for _, width in { 390, 1280, 800, 1280 } do
					viewport:set({ width = width, height = 720 })
					expect((find(node, "Volume"))):toBe(volume)
					expect(built.report().volume):toBe(current)
					expect(Nodes.as(find(node, "Settings"), "Frame").Size.X.Scale):toBe(if width >= 900 then 0.5 else 1)
				end
				for i = 1, 12 do
					expect(Nodes.as(find(node, "Stat" .. i), "Frame").LayoutOrder):toBe(i)
				end
				local footer = Nodes.as(find(node, "Actions"), "Frame")
				expect(
					Nodes.as(find(footer, "Save"), "TextButton").LayoutOrder
						< Nodes.as(find(footer, "Reset"), "TextButton").LayoutOrder
				):toBe(true)
				Nodes.fire(Nodes.as(find(node, "Save"), "TextButton").Activated)
				expect(built.report().saved):toBe(true)
				Nodes.fire(Nodes.as(find(node, "Reset"), "TextButton").Activated)
				expect(built.report().volume):toBe(6)
				stop()
			end,
		})
		it("sizes the Basics action row from its buttons, not a fixed band (owner M6: TV clipped them)", {
			id = "native_gallery_workflows::native gallery workflows::sizes the Basics action row from its buttons, not a fixed band (owner M6: TV clipped them)",
			run = function()
				local distances: { "near" | "ten-foot" } = { "near", "ten-foot" }
				for _, distance in distances do
					local _, node, stop, ctx = mount(
						require("../examples/gallery/scenarios/adaptive_controls"),
						{ viewingDistance = distance }
					)
					local Enum = ctx.types.Enum
					local footer = Nodes.as(find(node, "Actions"), "Frame")
					local cap = assert(footer:FindFirstChildWhichIsA("UISizeConstraint"))
					expect(footer.AutomaticSize):toBe(Enum.AutomaticSize.Y)
					expect((footer:FindFirstChildWhichIsA("UIGridLayout"))):toBe(nil)
					local floor = if distance == "ten-foot" then 66 else 44
					for _, name in { "Save", "Reset", "Delete" } do
						local button = Nodes.as(find(footer, name), "TextButton")
						local height = button.Size.Y.Offset
						local room = math.max(footer.Size.Y.Offset, if cap then cap.MaxSize.Y else math.huge)
						expect(`{distance} {name} {height} fits {room >= height}`):toBe(
							`{distance} {name} {floor} fits true`
						)
					end
					local body = Nodes.as(find(node, "BodyScroll"), "ScrollingFrame")
					expect(body.Size.Y.Offset):toBe(0)
					expect(body:FindFirstChildWhichIsA("UIFlexItem") ~= nil):toBe(true)
					stop()
				end
			end,
		})

		it("reflows one recipe action set and preserves controlled checks and keyed chips", {
			id = "native_gallery_workflows::native gallery workflows::reflows one recipe action set and preserves controlled checks and keyed chips",
			run = function()
				local built, node, stop, ctx, engine =
					mount(require("../examples/gallery/scenarios/recipes_common"), nil)
				local actions = Nodes.as(find(node, "Actions"), "Frame")
				local save = Nodes.as(find(actions, "Save"), "TextButton")
				engine.environment.poke(actions, "AbsoluteSize", ctx.types.Vector2.new(700, 44))
				for name, width in { Cancel = 48, Save = 200, Delete = 80 } :: { [string]: number } do
					engine.environment.poke(
						assert(find(assert(find(actions, name)), "NaturalWidth")),
						"TextBounds",
						ctx.types.Vector2.new(width, 20)
					)
				end
				for _, form in { "column", "row", "column" } :: { "column" | "row" } do
					if form == "column" then
						built.steps.narrowActions()
					else
						built.steps.wideActions()
					end
					expect(built.report().actionsForm):toBe(form)
					expect((find(actions, "Save"))):toBe(save)
					expect(Nodes.as(find(actions, "UIListLayout"), "UIListLayout").FillDirection):toBe(
						if form == "row"
							then ctx.types.Enum.FillDirection.Horizontal
							else ctx.types.Enum.FillDirection.Vertical
					)
					Nodes.fire(save.Activated)
				end
				expect(built.report().activations):toBe(3)
				built.steps.wideActions()
				engine.environment.poke(actions, "AbsoluteSize", ctx.types.Vector2.new(309, 44))
				engine.environment.poke(
					assert(find(save, "NaturalWidth")),
					"TextBounds",
					ctx.types.Vector2.new(324, 32)
				)
				expect(built.report().actionsForm):toBe("column")
				expect(save.Size.X.Scale):toBe(1)
				expect(save.Size.X.Offset):toBe(0)
				expect(save.AutomaticSize):toBe(ctx.types.Enum.AutomaticSize.Y)
				expect(save.TextWrapped):toBe(true)
				expect(save.Text):toBe("Save changes to this profile")
				engine.environment.poke(actions, "AbsoluteSize", ctx.types.Vector2.new(700, 44))
				expect(built.report().actionsForm):toBe("row")
				engine.environment.poke(
					assert(find(save, "NaturalWidth")),
					"TextBounds",
					ctx.types.Vector2.new(700, 32)
				)
				expect(built.report().actionsForm):toBe("column")
				engine.environment.poke(
					assert(find(save, "NaturalWidth")),
					"TextBounds",
					ctx.types.Vector2.new(200, 20)
				)
				expect(built.report().actionsForm):toBe("row")
				expect((find(actions, "Save"))):toBe(save)
				local fuel = Nodes.as(find(assert(find(node, "CheckboxGroup")), "fuel"), "TextButton")
				Nodes.fire(fuel.Activated)
				expect(built.report().checks.fuel):toBe(true)
				built.steps.rejectChecks()
				Nodes.fire(fuel.Activated)
				expect(built.report().checks.fuel):toBe(true)
				expect(built.report().requests):toBe(2)
				built.steps.disableChecks()
				Nodes.fire(fuel.Activated)
				expect(built.report().requests):toBe(2)
				local rain = Nodes.as(find(assert(find(node, "WrapChips")), "Rain"), "TextButton")
				Nodes.fire(rain.Activated)
				built.steps.reorderTags()
				expect((find(assert(find(node, "WrapChips")), "Rain"))):toBe(rain)
				expect(built.report().wrapSelected.Rain):toBe(true)
				expect(rain.LayoutOrder):toBe(2)
				local actions: { { name: string, counter: "createCount" | "clearCount" | "retryCount" } } = {
					{ name = "EmptyCollection", counter = "createCount" },
					{ name = "NoResults", counter = "clearCount" },
					{ name = "LoadFailed", counter = "retryCount" },
				}
				for _, action in actions do
					Nodes.fire(Nodes.as(find(assert(find(node, action.name)), "Action"), "TextButton").Activated)
					local report = built.report()
					local count = if action.counter == "createCount"
						then report.createCount
						elseif action.counter == "clearCount" then report.clearCount
						else report.retryCount
					expect(count):toBe(1)
				end
				stop()
			end,
		})
		it("opens one recipe accordion body at a time and restores its header focus", {
			id = "native_gallery_workflows::native gallery workflows::opens one recipe accordion body at a time and restores its header focus",
			run = function()
				local built, node, stop, ctx, engine =
					mount(require("../examples/gallery/scenarios/recipes_common"), nil)
				local accordion = Nodes.as(find(node, "Accordion"), "Frame")
				local names = { "Rules", "Setup", "Rewards" }
				local text = {
					Rules = "Standard lap count, no shortcuts, collisions on.",
					Setup = "Tire compound, gear ratio and ride height for this track.",
					Rewards = "Podium finishes bank currency toward the next kart unlock.",
				}
				local headers: { [string]: TextButton } = {}
				for _, name in names do
					headers[name] = Nodes.as(find(find(accordion, name), "Header"), "TextButton")
					expect(headers[name].Selectable):toBe(true)
					expect((find(assert(find(accordion, name)), "Body"))):toBe(nil)
				end
				local previousBody
				for _, name in { "Rules", "Setup", "Rewards", "Rewards" } do
					local expected = if built.report().openSection == name then nil else name
					assert(ctx.guiService).SelectedObject = headers[name]
					Nodes.fire(headers[name].Activated)
					expect(built.report().openSection):toBe(expected)
					expect(assert(ctx.guiService).SelectedObject):toBe(headers[name])
					if previousBody then
						expect((Nodes.isDestroyed(previousBody))):toBe(true)
					end
					for _, other in names do
						local section = Nodes.as(find(accordion, other), "Frame")
						expect((find(section, "Header"))):toBe(headers[other])
						local body = Nodes.maybe(find(section, "Body"), "TextLabel")
						expect(body ~= nil):toBe(other == expected)
						if body then
							expect(body.Text):toBe(text[other])
							expect(body.TextWrapped):toBe(true)
							expect(body.AutomaticSize):toBe(ctx.types.Enum.AutomaticSize.Y)
							previousBody = body
						end
					end
				end
				Nodes.fire(headers.Rules.Activated)
				local body = Nodes.as(find(assert(find(accordion, "Rules")), "Body"), "TextLabel")
				body.Selectable = true
				assert(ctx.guiService).SelectedObject = body
				expect(assert(ctx.guiService).SelectedObject):toBe(body)
				Nodes.fire(headers.Rules.Activated)
				expect(assert(ctx.guiService).SelectedObject):toBe(headers.Rules)
				expect((Nodes.isDestroyed(body))):toBe(true)
				Nodes.fire(headers.Setup.Activated)
				built.reset()
				expect(built.report().openSection):toBe(nil)
				expect((find(accordion, "Body"))):toBe(nil)
				stop()
				for _, header in headers do
					expect((Nodes.isDestroyed(header))):toBe(true)
				end
				expect(#assert(Nodes.as(ctx.inputTarget, "Folder"):GetChildren())):toBe(0)
			end,
		})

		it("applies shared and per-plate CanvasGroup opacity and owns the arrival tween", {
			id = "native_gallery_workflows::native gallery workflows::applies shared and per-plate CanvasGroup opacity and owns the arrival tween",
			run = function()
				local built, node, stop, ctx, engine = mount(require("../examples/gallery/scenarios/canvas_group"), nil)
				for _, opacity in { 1, 0.7, 0.15 } do
					built.opacity:set(opacity)
					expect(Nodes.as(find(node, "OneGroup"), "CanvasGroup").GroupTransparency):toBe(1 - opacity)
					for i = 1, 3 do
						expect(
							Nodes.as(find(assert(find(node, "OneGroup")), "Plate" .. i), "CanvasGroup").GroupTransparency
						):toBe(0)
						expect(
							Nodes.as(find(assert(find(node, "ManyGroups")), "Plate" .. i), "CanvasGroup").GroupTransparency
						):toBe(1 - opacity)
					end
				end
				Nodes.fire(Nodes.as(find(node, "Show"), "TextButton").Activated)
				for _ = 1, 30 do
					engine.heartbeat:Fire(1 / 30)
				end
				expect(Nodes.as(find(node, "Arrival"), "CanvasGroup").GroupTransparency):toBe(0)
				stop()
			end,
		})
		it("expires passive toasts while retaining access to the underlying action", {
			id = "native_gallery_workflows::native gallery workflows::expires passive toasts while retaining access to the underlying action",
			run = function()
				local built, node, stop, _, engine = mount(require("../examples/gallery/scenarios/sponsor_toast"), nil)
				Nodes.fire(Nodes.as(find(node, "Send"), "TextButton").Activated)
				expect(built.report().messages):toBe(1)
				local toast = Nodes.as(find(node, "Toast"), "Frame")
				expect(toast.Active):toBe(false)
				expect(toast.Selectable):toBe(false)
				Nodes.fire(Nodes.as(find(node, "Beneath"), "TextButton").Activated)
				expect(built.report().presses):toBe(1)
				engine.heartbeat:Fire(4.1)
				expect(built.report().messages):toBe(0)
				engine.heartbeat:Fire(0.3)
				expect((Nodes.isDestroyed(toast))):toBe(true)
				Nodes.fire(Nodes.as(find(node, "Send"), "TextButton").Activated)
				Nodes.fire(Nodes.as(find(node, "Clear"), "TextButton").Activated)
				expect(built.report().messages):toBe(0)
				stop()
			end,
		})
		it("moves and hides native map markers without remounting their controls", {
			id = "native_gallery_workflows::native gallery workflows::moves and hides native map markers without remounting their controls",
			run = function()
				local built, node, stop, ctx, engine =
					mount(require("../examples/gallery/scenarios/world_markers"), nil)
				local map = Nodes.as(find(node, "Map"), "Frame")
				engine.environment.poke(map, "AbsoluteSize", ctx.types.Vector2.new(309, 360))
				local objective, supplies =
					Nodes.as(find(map, "A"), "TextButton"), Nodes.as(find(map, "C"), "TextButton")
				Nodes.fire(objective.Activated)
				expect(built.report().selected):toBe("Objective")
				Nodes.fire(Nodes.as(find(node, "Move"), "TextButton").Activated)
				expect((find(map, "A"))):toBe(objective)
				expect(Nodes.as(find(objective, "Direction"), "ImageLabel").Visible):toBe(true)
				expect(objective.Position.X.Offset + objective.Size.X.Offset <= map.AbsoluteSize.X):toBe(true)
				Nodes.fire(Nodes.as(find(node, "Hide"), "TextButton").Activated)
				expect(supplies.Visible):toBe(false)
				expect(objective.Visible):toBe(true)
				stop()
				expect((Nodes.isDestroyed(objective))):toBe(true)
				expect((Nodes.isDestroyed(supplies))):toBe(true)
				expect(#assert(ctx.worldTarget):GetChildren()):toBe(0)
			end,
		})

		it("swipes the native mail list and deletes exactly the chosen message", {
			id = "native_gallery_workflows::native gallery workflows::swipes the native mail list and deletes exactly the chosen message",
			run = function()
				local _, node, stop, ctx, engine = mount(require("../examples/gallery/scenarios/row_actions"), nil)
				local row = Nodes.as(find(node, "Row_m1"), "Frame")
				engine.environment.poke(row, "AbsoluteSize", ctx.types.Vector2.new(300, 64))
				local detector = assert(
					Nodes.as(row:FindFirstChild("SwipeGrip", true), "TextButton")
						:FindFirstChildWhichIsA("UIDragDetector")
				)
				Nodes.fire(detector.DragStart, ctx.types.Vector2.new(250, 20))
				Nodes.fire(detector.DragContinue, ctx.types.Vector2.new(10, 20))
				Nodes.fire(detector.DragEnd)
				expect((find(node, "Row_m1"))):toBe(nil)
				expect(find(node, "Row_m2") ~= nil):toBe(true)
				stop()
			end,
		})
		it("honors locked selection pinned movement and protected deletion in RunSheet", {
			id = "native_gallery_workflows::native gallery workflows::honors locked selection pinned movement and protected deletion in RunSheet",
			run = function()
				local built, node, stop, ctx, engine =
					mount(require("../examples/gallery/scenarios/row_capabilities"), nil)
				local body = Nodes.as(find(assert(find(node, "RunSheet")), "Body"), "ScrollingFrame")
				engine.environment.poke(body, "AbsoluteWindowSize", ctx.types.Vector2.new(500, 400))
				Nodes.fire(Nodes.as(find(assert(find(body, "warmup")), "RowHit"), "TextButton").Activated)
				expect(built.report().selection.warmup):toBe(true)
				Nodes.fire(Nodes.as(find(assert(find(body, "notes")), "RowHit"), "TextButton").Activated)
				expect(built.report().selection.warmup):toBe(true)
				expect(built.report().selection.notes):toBe(nil)
				for _, name in { "grid", "main" } do
					local detector = assert(
						Nodes.as(find(assert(find(body, name)), "SwipeGrip"), "TextButton")
							:FindFirstChildWhichIsA("UIDragDetector")
					)
					Nodes.fire(detector.DragStart, ctx.types.Vector2.new(250, 20))
					Nodes.fire(detector.DragContinue, ctx.types.Vector2.new(200, 20))
					Nodes.fire(detector.DragEnd)
				end
				expect(Nodes.as(find(assert(find(body, "grid")), "Move"), "TextButton").Interactable):toBe(false)
				local protected = Nodes.as(find(assert(find(body, "main")), "delete"), "TextButton")
				expect(protected.Interactable):toBe(false)
				Nodes.fire(protected.Activated)
				expect(#built.report().rows):toBe(5)
				stop()
			end,
		})
	end)
end
