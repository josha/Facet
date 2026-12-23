--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local ComposeTypes = require("../src/vendor/compose/src/core")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local nativeDrag = require("./lib/native_drag")

	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	type Screen = { read screen: () -> Instance }
	local scenarios = {
		table_virtualized = require("../examples/gallery/scenarios/table_virtualized"),
		row_actions = require("../examples/gallery/scenarios/row_actions"),
		virtual_grid = require("../examples/gallery/scenarios/virtual_grid"),
		virtual_hgrid = require("../examples/gallery/scenarios/virtual_hgrid"),
		variable_extents = require("../examples/gallery/scenarios/variable_extents"),
		measured_extents = require("../examples/gallery/scenarios/measured_extents"),
		card_rail = require("../examples/gallery/scenarios/card_rail"),
		collection_workbench = require("../examples/gallery/scenarios/collection_workbench"),
	}

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Compose: ComposeModule = Facet.Compose

	local find = Nodes.find

	local function mount<G>(
		definition: { read build: (ExampleContext) -> G & Screen },
		size: { width: number, height: number }?,
		nativePaint: boolean?
	)
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local target, guiService = engine.new("Folder"), engine.new("GuiService")
		local inputService = engine.new("UserInputService")
		engine.environment.poke(inputService, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
		local keys: { [string]: boolean } = {}
		engine.environment.fakeOn(inputService, "GetFocusedTextBox", function()
			return nil
		end)
		engine.environment.fakeOn(inputService, "IsKeyDown", function(_, code)
			local name = code.Name
			assert(type(name) == "string")
			return keys[name] == true
		end)
		local runService = ({ Heartbeat = engine.heartbeat } :: unknown) :: RunService
		local viewport = Compose.cell(size or { width = 1280, height = 720 })
		local baseline = engine.census()
		local ctx: ExampleContext = {
			Facet = Facet,
			Compose = Compose,
			runtime = runtime,
			Host = Facet.host(runtime),
			types = engine.types,
			viewport = viewport,
			guiService = guiService,
			runService = runService,
			UI = Facet.controls(runtime, {
				types = engine.types,
				viewport = viewport,
				guiService = guiService,
				services = {
					GuiService = guiService,
					UserInputService = inputService,
					RunService = if nativePaint then runService else nil,
				},
				inputParent = target,
				motionLevel = "none",
				environment = {
					viewportSize = function(use)
						local size = use(viewport)
						return engine.types.Vector2.new(size.width, size.height)
					end,
				},
			}),
		}
		local built: (G & Screen)? = nil
		local stop, node = Nodes.mount(runtime, function()
			local result = definition.build(ctx)
			built = result
			return ctx.Host.ScreenGui { result.screen() }
		end, target, "ScreenGui")
		return assert(built),
			node,
			function()
				stop()
				runtime:dispose()
			end,
			engine,
			{
				gui = guiService,
				keys = keys,
				input = inputService,
				target = target,
				baseline = baseline,
				viewport = viewport,
			}
	end

	local function action(root: Instance, name: string): InputAction?
		for _, child in root:GetChildren() do
			if child:IsA("InputContext") and child.Name == "Facet" .. name and child.Enabled then
				local found = Nodes.as(child:FindFirstChild(name), "InputAction")
				if found and found:IsA("InputAction") then
					return found
				end
			end
		end
		return nil
	end

	local function contains(found: Instance?, value: string): boolean
		local node = assert(found)
		if (node:IsA("TextLabel") or node:IsA("TextButton")) and string.find(node.Text, value, 1, true) then
			return true
		end
		for _, child in node:GetChildren() do
			if contains(child, value) then
				return true
			end
		end
		return false
	end

	local function viewport(node: ScrollingFrame, engine: engineLib.Engine, width: number, height: number)
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(width, height))
		engine.environment.poke(node, "AbsoluteWindowSize", engine.types.Vector2.new(width, height))
	end

	local function swipe(row: Frame, engine: engineLib.Engine, startX: number, endX: number)
		engine.environment.poke(row, "AbsoluteSize", engine.types.Vector2.new(320, 112))
		local detector = assert(row:FindFirstChildWhichIsA("UIDragDetector", true))
		Nodes.fire(detector.DragStart, engine.types.Vector2.new(startX, 20))
		Nodes.fire(detector.DragContinue, engine.types.Vector2.new(endX, 20))
		Nodes.fire(detector.DragEnd)
	end

	describe("native gallery collections", function()
		it("mounts table commands while native paint preparation owns the body", {
			id = "native_gallery_collections::native gallery collections::mounts table commands while native paint preparation owns the body",
			run = function()
				local _, node, stop, engine = mount(scenarios.table_virtualized, nil, true)
				local body = Nodes.as(find(node, "Body"), "ScrollingFrame")
				expect(body:IsA("ScrollingFrame")):toBe(true)
				viewport(body, engine, 800, 440)
				expect(find(node, "ToolbarScroll") ~= nil):toBe(true)
				stop()
			end,
		})
		it("reveals distant entrants selects an unmounted range and moves keyed rows", {
			id = "native_gallery_collections::native gallery collections::reveals distant entrants selects an unmounted range and moves keyed rows",
			run = function()
				local built, node, stop, engine, world = mount(scenarios.table_virtualized)
				local tableNode, body =
					Nodes.as(find(node, "Collection"), "Frame"), Nodes.as(find(node, "Body"), "ScrollingFrame")
				engine.environment.poke(tableNode, "AbsoluteSize", engine.types.Vector2.new(800, 440))
				viewport(body, engine, 800, 400)
				nativeDrag.measure(body, engine.environment)
				expect(built.report().count):toBe(2000)
				expect(built.report().status.retained < 30):toBe(true)
				expect(contains(node, "Entrant") and contains(node, "Team") and contains(node, "Best lap")):toBe(true)
				expect(contains(node, "Rustbucket") and contains(node, "#1")):toBe(true)
				expect((find(node, "Columns"))):toBe(nil)
				expect((find(node, "TextSize"))):toBe(nil)
				Nodes.fire(Nodes.as(find(node, "Range"), "TextButton").Activated)
				expect(built.report().selectedCount):toBe(201)
				expect(built.report().selection.e900 and built.report().selection.e1100):toBe(true)
				expect((find(body, "e1500"))):toBe(nil)
				Nodes.fire(Nodes.as(find(node, "Move"), "TextButton").Activated)
				expect(built.report().rows[1499].id):toBe("e1500")
				expect(built.report().moves):toBe(1)
				Nodes.fire(Nodes.as(find(node, "Reveal"), "TextButton").Activated)
				expect(body.CanvasPosition.Y > 40000):toBe(true)
				expect(find(body, "e1500") ~= nil):toBe(true)
				expect(built.report().status.first > 1400):toBe(true)
				expect(
					string.find(
						Nodes.as(find(node, "Status"), "TextLabel").Text,
						tostring(built.report().status.first),
						1,
						true
					) ~= nil
				):toBe(true)
				expect((find(node, "Edit"))):toBeNil()
				engine.environment.poke(world.input, "PreferredInput", engine.types.Enum.PreferredInput.Touch)
				Nodes.fire(Nodes.as(find(node, "Edit"), "TextButton").Activated)
				expect(Nodes.as(find(assert(find(body, "e1500")), "Move"), "TextButton").Visible):toBe(true)
				expect(built.report().selectedCount):toBe(201)
				Nodes.fire(Nodes.as(find(node, "Reset"), "TextButton").Activated)
				expect(built.report().selectedCount):toBe(0)
				expect(built.report().rows[1500].id):toBe("e1500")
				expect(body.CanvasPosition.Y):toBe(0)
				stop()
			end,
		})

		it("shows seeded mail state and applies idempotent read visible flag and chosen deletion", {
			id = "native_gallery_collections::native gallery collections::shows seeded mail state and applies idempotent read visible flag and chosen deletion",
			run = function()
				local built, node, stop, engine = mount(scenarios.row_actions)
				local list = Nodes.as(find(node, "Mail_list"), "Frame")
				local body = Nodes.as(find(list, "Collection"), "ScrollingFrame")
				viewport(body, engine, 700, 240)
				local function mail(row: Instance?)
					return {
						unread = Nodes.as(find(row, "Unread"), "TextLabel").Visible,
						flagged = Nodes.as(find(row, "Flag"), "ImageLabel").Visible,
						from = Nodes.as(find(row, "From"), "TextLabel").Text,
						subject = Nodes.as(find(row, "Subject"), "TextLabel").Text,
						preview = Nodes.as(find(row, "Preview"), "TextLabel").Text,
					}
				end
				expect((mail(find(list, "Row_m1")))):toEqual({
					unread = true,
					flagged = false,
					from = "Ari Foyer",
					subject = "Kickoff notes",
					preview = "Quick recap from the sync — three follow-ups, none urgent.",
				})
				expect(mail(find(list, "Row_m2")).unread):toBe(false)
				expect(mail(find(list, "Row_m3")).flagged):toBe(true)
				expect((contains(find(list, "Row_m1"), "Unread · "))):toBe(false)
				expect((Nodes.as(find(assert(find(list, "Row_m1")), "Flag"), "ImageLabel"):IsA("ImageLabel"))):toBe(
					true
				)
				expect((Nodes.as(find(assert(find(list, "Row_m1")), "Unread"), "TextLabel"):IsA("GuiObject"))):toBe(
					true
				)
				expect(
					(Nodes.as(find(assert(find(list, "Row_m1")), "Subject"), "TextLabel"):HasTag("facet-type-label"))
				):toBe(true)
				expect(
					(Nodes.as(find(assert(find(list, "Row_m1")), "Preview"), "TextLabel"):HasTag("facet-type-caption"))
				):toBe(true)
				expect((Nodes.as(find(assert(find(list, "Row_m1")), "From"), "TextLabel"):HasTag("facet-type-body"))):toBe(
					true
				)
				expect(built.report().surfaces.list.status.extent):toBe(6 * 76 + 5 * 8)
				for _ = 1, 2 do
					swipe(Nodes.as(find(list, "Row_m1"), "Frame"), engine, 10, 300)
				end
				expect(built.report().surfaces.list.read.m1):toBe(true)
				expect(mail(find(list, "Row_m1")).unread):toBe(false)
				local row = Nodes.as(find(list, "Row_m1"), "Frame")
				swipe(row, engine, 240, 100)
				Nodes.fire(Nodes.as(find(row, "flag"), "TextButton").Activated)
				expect(mail(row).flagged):toBe(true)
				Nodes.fire(Nodes.as(find(list, "Jump"), "TextButton").Activated)
				expect(body.CanvasPosition.Y > 0):toBe(true)
				expect(built.report().surfaces.list.status.total):toBe(6)
				expect(built.report().surfaces.list.status.retained):toBe(6)
				expect((find(list, "Columns"))):toBe(nil)
				swipe(Nodes.as(find(list, "Row_m4"), "Frame"), engine, 300, 10)
				expect(built.report().surfaces.list.count):toBe(5)
				expect((find(list, "Row_m4"))):toBe(nil)
				expect(find(list, "Row_m3") ~= nil and find(list, "Row_m5") ~= nil):toBe(true)
				stop()
			end,
		})

		it("uses mail table activation editing and native row reorder with independent state", {
			id = "native_gallery_collections::native gallery collections::uses mail table activation editing and native row reorder with independent state",
			run = function()
				local built, node, stop, engine, world = mount(scenarios.row_actions)
				Nodes.fire(Nodes.as(find(node, "table"), "TextButton").Activated)
				local page = Nodes.as(find(node, "Mail_table"), "Frame")
				local tableNode, body =
					Nodes.as(find(page, "Collection"), "Frame"), Nodes.as(find(page, "Body"), "ScrollingFrame")
				engine.environment.poke(tableNode, "AbsoluteSize", engine.types.Vector2.new(800, 440))
				viewport(body, engine, 800, 400)
				nativeDrag.measure(body, engine.environment)
				expect(contains(page, "From") and contains(page, "Subject")):toBe(true)
				expect((contains(find(body, "m1"), "Ari Foyer"))):toBe(true)
				Nodes.fire(Nodes.as(find(assert(find(body, "m1")), "RowHit"), "TextButton").Activated)
				expect(built.report().surfaces.table.read.m1):toBe(true)
				expect(built.report().surfaces.list.read.m1):toBe(false)
				expect(Nodes.as(find(assert(find(body, "m1")), "Unread"), "TextLabel").Visible):toBe(false)
				expect(Nodes.as(find(assert(find(body, "m2")), "Subject"), "TextLabel").Text):toBe("Order confirmed")
				expect((find(assert(find(body, "m1")), "Move"))):toBeNil()
				expect((find(page, "Edit"))):toBeNil()
				engine.environment.poke(world.input, "PreferredInput", engine.types.Enum.PreferredInput.Touch)
				Nodes.fire(Nodes.as(find(page, "Edit"), "TextButton").Activated)
				local handle = Nodes.as(find(assert(find(body, "m1")), "Move"), "TextButton")
				expect(handle.Visible):toBe(true)
				local detector = assert(handle:FindFirstChildWhichIsA("UIDragDetector"))
				Nodes.fire(detector.DragStart, engine.types.Vector2.new(10, 10))
				Nodes.fire(detector.DragContinue, engine.types.Vector2.new(10, 250))
				Nodes.fire(detector.DragEnd)
				expect(built.report().surfaces.table.moves):toBe(1)
				expect(built.report().surfaces.table.rows[1].id ~= "m1"):toBe(true)
				Nodes.fire(Nodes.as(find(page, "Jump"), "TextButton").Activated)
				expect(body.CanvasPosition.Y > 0):toBe(true)
				expect(built.report().surfaces.table.status.first > 0):toBe(true)
				stop()
			end,
		})

		it("changes grid columns and rendered text through relevant native toolbar actions", {
			id = "native_gallery_collections::native gallery collections::changes grid columns and rendered text through relevant native toolbar actions",
			run = function()
				local entries: { { name: string, definition: typeof(scenarios.virtual_grid) } } = {
					{ name = "virtual_grid", definition = scenarios.virtual_grid },
					{ name = "virtual_hgrid", definition = scenarios.virtual_hgrid },
				}
				for _, entry in entries do
					local name = entry.name
					local built, node, stop, engine = mount(entry.definition)
					local body = Nodes.as(find(node, "Collection"), "ScrollingFrame")
					viewport(body, engine, 640, 320)
					local before = built.report().status.rowCount
					Nodes.fire(Nodes.as(find(node, "Columns"), "TextButton").Activated)
					expect(built.report().status.rowCount):toBe(before * 2)
					local item = Nodes.as(find(body, "Item_1"), "TextButton")
					Nodes.fire(Nodes.as(find(node, "TextSize"), "TextButton").Activated)
					expect(item.TextSize):toBe(24)
					Nodes.fire(Nodes.as(find(node, "Jump"), "TextButton").Activated)
					expect(if name == "virtual_hgrid" then body.CanvasPosition.X > 0 else body.CanvasPosition.Y > 0):toBe(
						true
					)
					expect(built.report().status.retained < 100):toBe(true)
					Nodes.fire(Nodes.as(find(node, "Reverse"), "TextButton").Activated)
					expect(built.report().rows[1].id):toBe("5000")
					stop()
				end
			end,
		})

		it("keeps variable and native measured posts anchored across all text offsets", {
			id = "native_gallery_collections::native gallery collections::keeps variable and native measured posts anchored across all text offsets",
			run = function()
				local entries: { { name: string, definition: typeof(scenarios.variable_extents) } } = {
					{ name = "variable_extents", definition = scenarios.variable_extents },
					{ name = "measured_extents", definition = scenarios.measured_extents },
				}
				for _, entry in entries do
					local name = entry.name
					local built, node, stop, engine = mount(entry.definition)
					local body = Nodes.as(find(node, "Collection"), "ScrollingFrame")
					viewport(body, engine, 600, 320)
					Nodes.fire(Nodes.as(find(node, "Jump"), "TextButton").Activated)
					local first = built.report().status.first
					local originalExtent = built.report().status.extent
					for _, offset in { 4, 10, 14, 0 } do
						Nodes.fire(Nodes.as(find(node, "TextOffset" .. offset), "TextButton").Activated)
						expect(Nodes.as(find(body, "PostTitle"), "TextLabel").TextSize):toBe(15 + offset)
						expect(Nodes.as(find(body, "PostBody"), "TextLabel").TextSize):toBe(13 + offset)
						if name == "measured_extents" then
							local post = Nodes.as(find(body, "Post_" .. first), "Frame")
							engine.environment.poke(
								post,
								"AbsoluteSize",
								engine.types.Vector2.new(600, 100 + offset * 4)
							)
						end
						expect(built.report().status.first):toBe(first)
						expect(built.report().status.retained < 20):toBe(true)
					end
					if name == "variable_extents" then
						Nodes.fire(Nodes.as(find(node, "TextOffset14"), "TextButton").Activated)
						expect(built.report().status.extent > originalExtent):toBe(true)
						Nodes.fire(Nodes.as(find(node, "Mode"), "TextButton").Activated)
						expect(built.report().extents["1"]):toBe(84)
						expect(built.report().status.first):toBe(first)
					else
						expect(built.report().status.measured > 0):toBe(true)
					end
					expect(built.report().built >= built.report().mounted):toBe(true)
					expect(
						assert(Nodes.as(find(node, "Actions"), "Frame"):FindFirstChildWhichIsA("UIListLayout")).Wraps
					):toBe(true)
					expect(Nodes.as(find(node, "Toolbar"), "Frame").AutomaticSize):toBe(
						engine.types.Enum.AutomaticSize.Y
					)
					stop()
				end
			end,
		})

		it("moves the collection toolbar beside the rows when the page is short and wide", {
			id = "native_gallery_collections::native gallery collections::moves the collection toolbar beside the rows when the page is short and wide",
			run = function()
				local _, node, stop, engine = mount(scenarios.measured_extents)
				local scroll = Nodes.as(find(node, "ToolbarScroll"), "ScrollingFrame")
				local page = assert(scroll.Parent)
				local layout = assert(page:FindFirstChildWhichIsA("UIListLayout"))
				local collection = Nodes.as(find(page, "Collection"), "ScrollingFrame")
				expect(layout.FillDirection):toBe(engine.types.Enum.FillDirection.Vertical)
				engine.environment.poke(page, "AbsoluteSize", engine.types.Vector2.new(644, 213))
				expect(layout.FillDirection):toBe(engine.types.Enum.FillDirection.Horizontal)
				expect(math.abs(scroll.Size.X.Scale - 0.4) < 1e-6):toBe(true)
				expect(scroll.Size.Y.Scale):toBe(1)
				expect(scroll.AutomaticCanvasSize):toBe(engine.types.Enum.AutomaticSize.Y)
				expect(collection.Size.Y.Scale):toBe(1)
				engine.environment.poke(page, "AbsoluteSize", engine.types.Vector2.new(401, 560))
				expect(layout.FillDirection):toBe(engine.types.Enum.FillDirection.Vertical)
				expect(scroll.Size.X.Scale):toBe(1)
				expect(scroll.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
				expect(collection.Size.X.Scale):toBe(1)
				stop()
			end,
		})

		it("renders three racing shelves with measured widths track art and native selection", {
			id = "native_gallery_collections::native gallery collections::renders three racing shelves with measured widths track art and native selection",
			run = function()
				local built, node, stop, engine = mount(scenarios.card_rail)
				for _, name in { "Rail", "WeekendRail", "RecommendedRail" } do
					local rail = Nodes.as(find(node, name), "ScrollingFrame")
					viewport(rail, engine, 400, 300)
					expect(built.report().rails[name].itemExtent):toBe(352)
					expect(built.report().rails[name].status.total):toBe(400)
					expect(built.report().rails[name].status.retained < 12):toBe(true)
					expect(contains(rail, "Livery 001") and contains(rail, "Rally")):toBe(true)
					local preview = Nodes.as(find(rail, "Preview"), "Frame")
					expect(assert(preview:FindFirstChildWhichIsA("UIAspectRatioConstraint")).AspectRatio):toBe(16 / 9)
					expect(#Nodes.as(find(preview, "Track"), "Path2D"):GetControlPoints()):toBe(17)
					Nodes.fire(Nodes.as(find(rail, "Card_c1"), "TextButton").Activated)
					expect(built.report().selectedKey):toBe("c1")
				end
				viewport(Nodes.get(node, "Rail", "ScrollingFrame"), engine, 1000, 300)
				expect(built.report().rails.Rail.itemExtent):toBe(244)
				expect(built.report().rails.WeekendRail.itemExtent):toBe(352)
				expect((contains(find(node, "Selected"), "Selected: Livery 001 · Rally"))):toBe(true)
				expect(built.report().shelves):toBe(3)
				stop()
			end,
		})

		it("opens the mail row menu with Shift+Return on a selected row and runs a chosen item", {
			id = "native_gallery_collections::native gallery collections::opens the mail row menu with Shift+Return on a selected row and runs a chosen item",
			run = function()
				local built, node, stop, engine, world = mount(scenarios.row_actions)
				local list = Nodes.as(find(node, "Mail_list"), "Frame")
				viewport(Nodes.get(list, "Collection", "ScrollingFrame"), engine, 700, 240)
				local row = Nodes.as(find(list, "Row_m1"), "Frame")
				engine.environment.poke(row, "AbsoluteSize", engine.types.Vector2.new(700, 112))
				local content = Nodes.as(find(row, "Item_m1"), "TextButton")
				expect((action(world.target, "RowActionsToggle"))):toBeNil()
				world.gui.SelectedObject = content
				expect(world.gui.SelectedObject):toBe(content)
				local toggle = assert(action(world.target, "RowActionsToggle"))
				expect(toggle ~= nil):toBe(true)
				local binding = assert(toggle:FindFirstChildWhichIsA("InputBinding"))
				assert(binding and binding:IsA("InputBinding"))
				expect(binding.KeyCode):toBe(engine.types.Enum.KeyCode.Return)
				expect(
					binding.PrimaryModifier == engine.types.Enum.KeyCode.LeftShift
						or binding.PrimaryModifier == engine.types.Enum.KeyCode.RightShift
				):toBe(true)
				expect((find(world.target, "MenuPanel"))):toBeNil()
				engine.environment.fire(VerifyRoblox.assertInstance(toggle), "Pressed")
				local panel = Nodes.as(find(world.target, "MenuPanel"), "Frame")
				expect(panel ~= nil):toBe(true)
				for _, id in { "leading:read", "trailing:delete", "trailing:flag" } do
					expect(find(panel, id) ~= nil):toBe(true)
				end
				expect(contains(panel, "Mark read") and contains(panel, "Delete") and contains(panel, "Flag")):toBe(
					true
				)
				expect(built.report().surfaces.list.read.m1):toBe(false)
				expect(built.report().surfaces.list.count):toBe(6)
				Nodes.fire(Nodes.as(find(panel, "trailing:flag"), "TextButton").Activated)
				expect((find(world.target, "MenuPanel"))):toBeNil()
				expect(built.report().surfaces.list.flagged.m1):toBe(true)
				expect(built.report().surfaces.list.count):toBe(6)
				stop()
			end,
		})

		it("selects a mail table row in edit mode, deletes it from the toolbar and swipes a row open", {
			id = "native_gallery_collections::native gallery collections::selects a mail table row in edit mode, deletes it from the toolbar and swipes a row open",
			run = function()
				local built, node, stop, engine, world = mount(scenarios.row_actions)
				Nodes.fire(Nodes.as(find(node, "table"), "TextButton").Activated)
				local page = Nodes.as(find(node, "Mail_table"), "Frame")
				local tableNode, body =
					Nodes.as(find(page, "Collection"), "Frame"), Nodes.as(find(page, "Body"), "ScrollingFrame")
				engine.environment.poke(tableNode, "AbsoluteSize", engine.types.Vector2.new(800, 440))
				viewport(body, engine, 800, 400)
				nativeDrag.measure(body, engine.environment)
				expect((Nodes.as(find(body, "m2"), "Frame"):FindFirstChild("SelectMark", true))):toBeNil()
				engine.environment.poke(world.input, "PreferredInput", engine.types.Enum.PreferredInput.Touch)
				Nodes.fire(Nodes.as(find(page, "Edit"), "TextButton").Activated)
				expect(Nodes.as(find(assert(find(body, "m2")), "SelectMark"), "Frame").Visible):toBe(true)
				Nodes.fire(
					Nodes.as(find(assert(find(body, "m2")), "RowHit"), "TextButton").Activated,
					{ UserInputType = engine.types.Enum.UserInputType.Touch },
					1
				)
				expect(
					Nodes.as(find(assert(find(assert(find(body, "m2")), "SelectMark")), "Check"), "ImageLabel").Visible
				):toBe(true)
				Nodes.fire(
					Nodes.as(find(page, "DeleteSelected"), "TextButton").Activated,
					{ UserInputType = engine.types.Enum.UserInputType.Touch }
				)
				expect(built.report().surfaces.table.count):toBe(5)
				for _, item in built.report().surfaces.table.rows do
					expect(item.id ~= "m2"):toBe(true)
				end
				expect((find(body, "m2"))):toBeNil()
				Nodes.fire(Nodes.as(find(page, "Edit"), "TextButton").Activated)
				engine.environment.poke(
					world.input,
					"PreferredInput",
					engine.types.Enum.PreferredInput.KeyboardAndMouse
				)
				local order = {}
				for index, item in built.report().surfaces.table.rows do
					order[index] = item.id
				end
				local row = Nodes.as(find(assert(find(body, "m1")), "Row_m1"), "Frame")
				expect(find(row, "trailing")):toBeNil()
				engine.environment.poke(row, "AbsoluteSize", engine.types.Vector2.new(800, 100))
				local detector = assert(
					Nodes.as(row:FindFirstChild("SwipeGrip", true), "TextButton")
						:FindFirstChildWhichIsA("UIDragDetector")
				)
				Nodes.fire(detector.DragStart, engine.types.Vector2.new(700, 50))
				Nodes.fire(detector.DragContinue, engine.types.Vector2.new(520, 50))
				Nodes.fire(detector.DragEnd)
				expect(Nodes.as(find(row, "trailing"), "Frame").Visible):toBe(true)
				expect(find(assert(find(row, "trailing")), "delete") ~= nil):toBe(true)
				expect(built.report().surfaces.table.moves):toBe(0)
				expect(built.report().surfaces.table.count):toBe(5)
				for index, item in built.report().surfaces.table.rows do
					expect(item.id):toBe(order[index])
				end
				expect(built.report().surfaces.table.read.m1):toBe(false)
				stop()
			end,
		})

		it("mounts the virtual mail surface alone and swipes deletes and opens row menus from each input", {
			id = "native_gallery_collections::native gallery collections::mounts the virtual mail surface alone and swipes deletes and opens row menus from each input",
			run = function()
				local built, node, stop, engine, world = mount(scenarios.row_actions)
				expect(Nodes.as(Nodes.as(find(node, "Mail_list"), "Frame").Parent, "Frame").Visible):toBe(true)
				expect((find(node, "Mail_virtual"))):toBeNil()
				Nodes.fire(Nodes.as(find(node, "virtual"), "TextButton").Activated)
				expect(built.report().active):toBe("virtual")
				local page = Nodes.as(find(node, "Mail_virtual"), "Frame")
				expect(Nodes.as(page.Parent, "Frame").Visible):toBe(true)
				expect(Nodes.as(Nodes.as(find(node, "Mail_list"), "Frame").Parent, "Frame").Visible):toBe(false)
				expect((find(node, "Mail_table"))):toBeNil()
				local body = Nodes.as(find(page, "Collection"), "ScrollingFrame")
				expect((body:IsA("ScrollingFrame"))):toBe(true)
				viewport(body, engine, 700, 480)
				expect(built.report().surfaces.virtual.count):toBe(6)
				local row = Nodes.as(find(page, "Row_m1"), "Frame")
				engine.environment.poke(row, "AbsoluteSize", engine.types.Vector2.new(700, 112))
				local detector = assert(
					Nodes.as(row:FindFirstChild("SwipeGrip", true), "TextButton")
						:FindFirstChildWhichIsA("UIDragDetector")
				)
				Nodes.fire(detector.DragStart, engine.types.Vector2.new(650, 50))
				Nodes.fire(detector.DragContinue, engine.types.Vector2.new(520, 50))
				Nodes.fire(detector.DragEnd)
				expect(Nodes.as(find(row, "trailing"), "Frame").Visible):toBe(true)
				expect(built.report().surfaces.virtual.count):toBe(6)
				swipe(Nodes.as(find(page, "Row_m4"), "Frame"), engine, 300, 10)
				expect(built.report().surfaces.virtual.count):toBe(5)
				expect((find(page, "Row_m4"))):toBeNil()
				local content = Nodes.as(find(assert(find(page, "Row_m3")), "Item_m3"), "TextButton")
				world.gui.SelectedObject = content
				local delete = assert(action(world.target, "RowActionsDelete"))
				expect(delete ~= nil):toBe(true)
				engine.environment.fire(VerifyRoblox.assertInstance(delete), "Pressed")
				expect(built.report().surfaces.virtual.count):toBe(4)
				expect((find(page, "Row_m3"))):toBeNil()
				for _, item in built.report().surfaces.virtual.rows do
					expect(item.id ~= "m3" and item.id ~= "m4"):toBe(true)
				end
				local second = Nodes.as(find(assert(find(page, "Row_m2")), "Item_m2"), "TextButton")
				world.gui.SelectedObject = second
				local reveal = assert(action(world.target, "RowActionsReveal"))
				local keys = {}
				for _, binding in reveal:GetChildren() do
					assert(binding:IsA("InputBinding"))
					table.insert(keys, binding.KeyCode.Name)
				end
				table.sort(keys)
				expect(keys):toEqual({ "ButtonX", "Menu" })
				engine.environment.fire(VerifyRoblox.assertInstance(reveal), "Pressed")
				local panel = Nodes.as(find(world.target, "MenuPanel"), "Frame")
				expect(panel ~= nil):toBe(true)
				expect(find(panel, "leading:read") ~= nil and find(panel, "trailing:flag") ~= nil):toBe(true)
				expect(built.report().surfaces.virtual.count):toBe(4)
				local held = Nodes.as(find(page, "Row_m5"), "Frame")
				engine.environment.poke(held, "AbsoluteSize", engine.types.Vector2.new(700, 112))
				local heldDetector = assert(
					Nodes.as(held:FindFirstChild("SwipeGrip", true), "TextButton")
						:FindFirstChildWhichIsA("UIDragDetector")
				)
				Nodes.fire(heldDetector.DragStart, engine.types.Vector2.new(650, 50))
				Nodes.fire(heldDetector.DragContinue, engine.types.Vector2.new(560, 50))
				stop()
				expect((find(world.target, "MenuPanel"))):toBeNil()
				local after = engine.census()
				expect(after.live):toBe(world.baseline.live)
				expect(after.connections):toBe(world.baseline.connections)
			end,
		})

		it("drops the mail heading on a short landscape and keeps the first row on every surface", {
			id = "native_gallery_collections::native gallery collections::drops the mail heading on a short landscape and keeps the first row on every surface",
			run = function()
				local tall, tallNode, stopTall = mount(scenarios.row_actions, { width = 1280, height = 720 })
				expect(Nodes.as(find(assert(find(tallNode, "Mail_list")), "Title"), "TextLabel").Visible):toBe(true)
				expect(tall.report().surfaces.list.count):toBe(6)
				stopTall()
				local built, node, stop, engine, world = mount(scenarios.row_actions, { width = 844, height = 390 })
				for _, kind in { "list", "table", "virtual" } :: { "list" | "table" | "virtual" } do
					Nodes.fire(Nodes.as(find(node, kind), "TextButton").Activated)
					local page = Nodes.as(find(node, "Mail_" .. kind), "Frame")
					local title = Nodes.as(find(assert(find(page, "Toolbar")), "Title"), "TextLabel")
					expect(title.Visible):toBe(false)
					expect(
						assert(Nodes.as(find(page, "Collection"), "GuiObject"):FindFirstChildWhichIsA("UIFlexItem")).FlexMode
					):toBe(engine.types.Enum.UIFlexMode.Fill)
					local body = Nodes.get(page, if kind == "table" then "Body" else "Collection", "ScrollingFrame")
					viewport(body, engine, 844, 200)
					expect(find(body, "Row_m1") ~= nil):toBe(true)
					expect(built.report().surfaces[kind].status.first):toBe(1)
				end
				world.viewport:set({ width = 844, height = 720 })
				expect(Nodes.as(find(assert(find(node, "Mail_virtual")), "Title"), "TextLabel").Visible):toBe(true)
				stop()
			end,
		})
	end)

	describe("file library workbench", function()
		local function file<T>(
			rows: { read [number]: T & { read id: string } },
			key: string | number
		): T & { read id: string }
			for _, item in rows do
				local identified: { read id: string } = item
				if identified.id == tostring(key) then
					return item
				end
			end
			error("Missing file " .. tostring(key))
		end
		it("keeps field permission independent of coarse selection mode with one demo permission toggle", {
			id = "native_gallery_collections::file library workbench::keeps field permission independent of coarse selection mode with one demo permission toggle",
			run = function()
				local built, node, stop, engine, world = mount(scenarios.collection_workbench)
				for _, input in { "KeyboardAndMouse", "Touch", "Gamepad" } do
					engine.environment.poke(
						world.input,
						"PreferredInput",
						assert(engine.types.Enum.PreferredInput:FromName(input))
					)
					for _, mode in { "icons", "list", "details" } do
						Nodes.fire(Nodes.as(find(assert(find(node, "ViewMode")), mode), "TextButton").Activated)
						local collection = Nodes.as(find(node, "primary"), "GuiObject")
						engine.environment.poke(collection, "AbsoluteSize", engine.types.Vector2.new(800, 400))
						viewport(
							Nodes.as(
								if mode == "details" then find(collection, "Body") else collection,
								"ScrollingFrame"
							),
							engine,
							800,
							400
						)
						local coarse = input ~= "KeyboardAndMouse"
						expect(Nodes.as(find(node, "Edit"), "TextButton").Visible):toBe(coarse)
						expect(find(collection, "Rename") ~= nil):toBe(true)
						require("../src/ui/activation").edits(assert(find(collection, "Rename")))[1].onActivate()
						expect(
							assert(
								Nodes.as(find(collection, "Rename"), "Frame"):FindFirstChildWhichIsA("TextBox", true)
							).TextEditable
						):toBe(true)
						if coarse then
							Nodes.fire(Nodes.as(find(node, "Edit"), "TextButton").Activated)
							expect(find(collection, "Rename") ~= nil):toBe(true)
						end
						Nodes.fire(Nodes.as(find(node, "EnableEditing"), "TextButton").Activated)
						expect((built.model.editingEnabled:peek())):toBe(false)
						expect(
							assert(
								Nodes.as(find(collection, "Rename"), "Frame"):FindFirstChildWhichIsA("TextBox", true)
							).TextEditable
						):toBe(false)
						expect(find(collection, "CellActions")):toBeNil()
						expect(Nodes.as(find(node, "Create"), "TextButton").Interactable):toBe(false)
						expect(Nodes.as(find(node, "LabelGreen"), "TextButton").Interactable):toBe(false)
						Nodes.fire(Nodes.as(find(node, "EnableEditing"), "TextButton").Activated)
						expect(find(collection, "CellActions") ~= nil):toBe(coarse)
						if coarse then
							Nodes.fire(Nodes.as(find(node, "Edit"), "TextButton").Activated)
						end
						expect(find(collection, "Rename") ~= nil):toBe(true)
						if mode == "details" then
							expect((contains(collection, "Kind"))):toBe(true)
						end
						if coarse then
							Nodes.fire(Nodes.as(find(node, "Edit"), "TextButton").Activated)
						end
					end
				end
				stop()
			end,
		})

		it("keeps compact icons in multiple columns and binds the grid size slider", {
			id = "native_gallery_collections::file library workbench::keeps compact icons in multiple columns and binds the grid size slider",
			run = function()
				local built, node, stop, engine, world =
					mount(scenarios.collection_workbench, { width = 390, height = 844 })
				engine.environment.poke(world.input, "PreferredInput", engine.types.Enum.PreferredInput.Touch)
				local grid = Nodes.as(find(node, "primary"), "ScrollingFrame")
				viewport(grid, engine, 350, 400)
				local first, second = Nodes.as(find(grid, "1"), "Frame"), Nodes.as(find(grid, "2"), "Frame")
				expect(second.Position.Y.Offset):toBe(first.Position.Y.Offset)
				expect(second.Position.X.Offset > first.Position.X.Offset):toBe(true)
				Nodes.fire(Nodes.as(find(node, "Edit"), "TextButton").Activated)
				expect(Nodes.as(find(first, "Cells"), "Frame").Size.X.Offset):toBe(0)
				Nodes.fire(Nodes.as(find(node, "ShowFilters"), "TextButton").Activated)
				world.gui.SelectedObject = Nodes.as(find(world.target, "GridSize"), "Frame")
				expect(world.gui.SelectedObject):toBeNil()
				engine.environment.poke(
					world.input,
					"PreferredInput",
					engine.types.Enum.PreferredInput.KeyboardAndMouse
				)
				world.gui.SelectedObject = Nodes.as(find(world.target, "GridSize"), "Frame")
				local increase = assert(action(world.target, "Increase"))
				expect(increase ~= nil):toBe(true)
				engine.environment.fire(VerifyRoblox.assertInstance(increase), "Pressed")
				engine.environment.fire(VerifyRoblox.assertInstance(increase), "Released")
				expect((built.model.gridSize:peek())):toBe(160)
				built.model.gridSize:set(260)
				expect(second.Position.Y.Offset > first.Position.Y.Offset):toBe(true)
				built.model.mode:set("list")
				expect(Nodes.as(find(world.target, "GridSize"), "Frame").Visible):toBe(false)
				stop()
			end,
		})

		it("moves selected files through native collection reorder and gates all writes", {
			id = "native_gallery_collections::file library workbench::moves selected files through native collection reorder and gates all writes",
			run = function()
				local built, node, stop, engine, world = mount(scenarios.collection_workbench)
				local model = built.model
				model.mode:set("list")
				local body = Nodes.as(find(node, "primary"), "ScrollingFrame")
				viewport(body, engine, 700, 1200)
				viewport(Nodes.get(node, "FileViewport", "ScrollingFrame"), engine, 700, 1200)
				nativeDrag.measure(body, engine.environment)
				for _, child in body:GetDescendants() do
					if child:IsA("GuiObject") then
						engine.environment.poke(child, "AbsoluteSize", engine.types.Vector2.new(700, 44))
						if child:IsA("TextLabel") or child:IsA("TextButton") or child:IsA("TextBox") then
							engine.environment.poke(child, "TextBounds", engine.types.Vector2.new(#child.Text * 7, 14))
						end
					end
				end
				for _ = 1, 6 do
					engine.heartbeat:Fire(1 / 60)
				end
				engine.environment.poke(world.input, "PreferredInput", engine.types.Enum.PreferredInput.Touch)
				Nodes.fire(Nodes.as(find(node, "Edit"), "TextButton").Activated)
				model.selection:set({ ["1"] = true, ["2"] = true })
				local detector = assert(
					Nodes.as(find(assert(find(body, "1")), "Move"), "TextButton")
						:FindFirstChildWhichIsA("UIDragDetector")
				)
				Nodes.fire(detector.DragStart, engine.types.Vector2.new(10, 10))
				Nodes.fire(detector.DragContinue, engine.types.Vector2.new(10, 1000))
				Nodes.fire(detector.DragEnd)
				expect(model.rows:peek()[4].id ~= "1"):toBe(true)
				local moved: { number } = {}
				for i, item in model.rows:peek() do
					if item.id == "1" or item.id == "2" then
						table.insert(moved, i)
					end
				end
				expect(moved[2]):toBe(moved[1] + 1)
				local hiddenBefore: { string } = {}
				for _, item in model.rows:peek() do
					if not string.find(item.name, "Coast", 1, true) then
						table.insert(hiddenBefore, item.id)
					end
				end
				model.query:set("Coast")
				model.reorder({ "1" }, 0)
				local hiddenAfter: { string }, visible: { string } = {}, {}
				for _, item in model.rows:peek() do
					table.insert(if string.find(item.name, "Coast", 1, true) then visible else hiddenAfter, item.id)
				end
				expect(hiddenAfter):toEqual(hiddenBefore)
				expect(visible[1]):toBe("1")
				expect(visible[2]):toBe("5")
				local before = model.rows:peek()
				Nodes.fire(Nodes.as(find(node, "EnableEditing"), "TextButton").Activated)
				model.change("1", "name", "Blocked")
				model.change(nil, "color", "Green")
				model.remove({ "1" })
				model.reorder({ "1" }, 2)
				built.steps.create()
				built.steps.undo()
				expect((model.rows:peek())):toBe(before)
				stop()
			end,
		})

		it("labels the whole selection across filtering and deletes it once with undo", {
			id = "native_gallery_collections::file library workbench::labels the whole selection across filtering and deletes it once with undo",
			run = function()
				local built, node, stop = mount(scenarios.collection_workbench)
				local model, selected = built.model, {}
				local labeled = 0
				for _, item in model.rows:peek() do
					if item.color ~= "None" then
						labeled += 1
					end
				end
				expect(labeled):toBe(2)
				expect(Nodes.as(find(node, "LabelGreen"), "TextButton").Interactable):toBe(false)
				for i = 1, 10 do
					selected[tostring(i)] = true
				end
				model.selection:set(selected)
				expect(Nodes.as(find(node, "LabelGreen"), "TextButton").Interactable):toBe(true)
				model.query:set("001")
				Nodes.fire(Nodes.as(find(node, "LabelGreen"), "TextButton").Activated)
				for i = 1, 10 do
					expect(file(model.rows:peek(), i).color):toBe("Green")
				end
				model.change("11", "color", "Red")
				expect(file(model.rows:peek(), "11").color):toBe("Red")
				expect(file(model.rows:peek(), "1").color):toBe("Green")
				model.change(nil, "color", "None")
				for i = 1, 10 do
					expect(file(model.rows:peek(), i).color):toBe("None")
				end
				expect((node:FindFirstChild("NoMatches", true))):toBeNil()
				model.query:set("missing")
				expect(Nodes.as(find(node, "NoMatches"), "TextLabel").Text):toBe(
					"No matching files. Clear the filter to see all files."
				)
				Nodes.fire(Nodes.as(find(node, "Delete"), "TextButton").Activated)
				expect(built.report().count):toBe(17)
				expect((next(model.selection:peek()))):toBeNil()
				built.steps.undo()
				expect(built.report().count):toBe(27)
				for i = 1, 10 do
					expect(model.selection:peek()[tostring(i)]):toBe(true)
				end
				stop()
			end,
		})

		it("keeps Linked and Inbox in the visible compact Views menu", {
			id = "native_gallery_collections::file library workbench::keeps Linked and Inbox in the visible compact Views menu",
			run = function()
				local built, node, stop, _, world = mount(scenarios.collection_workbench, { width = 390, height = 844 })
				local menu = Nodes.as(find(node, "ViewOptions"), "Frame")
				expect(assert(menu.Parent).Name):toBe("Toolbar")
				expect(menu.Visible and Nodes.as(menu.Parent, "Frame").Visible):toBe(true)
				expect((find(node, "Filters"))):toBeNil()
				for _, name in { "linked", "inbox" } do
					Nodes.fire(Nodes.as(find(menu, "Trigger"), "TextButton").Activated)
					Nodes.fire(Nodes.as(find(assert(find(world.target, "MenuPanel")), name), "TextButton").Activated)
					expect((find(world.target, "MenuPanel"))):toBeNil()
				end
				expect(built.model.linked:peek() and built.model.transfers:peek()):toBe(true)
				stop()
			end,
		})

		it("opens compact file options in a sheet without consuming the file pane", {
			id = "native_gallery_collections::file library workbench::opens compact file options in a sheet without consuming the file pane",
			run = function()
				local _, node, stop, engine, world =
					mount(scenarios.collection_workbench, { width = 390, height = 640 })
				expect(Nodes.as(find(node, "CollectionWorkbench"), "Frame").AutomaticSize):toBe(
					engine.types.Enum.AutomaticSize.Y
				)
				expect(
					assert(Nodes.as(find(node, "Contents"), "Frame"):FindFirstChildWhichIsA("UISizeConstraint")).MinSize.Y
				):toBe(320)
				expect(Nodes.as(find(node, "Create"), "TextButton").Visible):toBe(false)
				expect(Nodes.as(find(node, "FileActions"), "Frame").Visible):toBe(true)
				Nodes.fire(Nodes.as(find(node, "ShowFilters"), "TextButton").Activated)
				local filters = Nodes.as(find(world.target, "Filters"), "Frame")
				expect(filters ~= nil):toBe(true)
				expect((filters:IsDescendantOf(assert(find(node, "CollectionWorkbench"))))):toBe(false)
				Nodes.fire(Nodes.as(find(world.target, "CloseFileOptions"), "TextButton").Activated)
				expect((find(world.target, "Filters"))):toBeNil()
				stop()
			end,
		})

		it("keeps split panes mounted with independent folder histories", {
			id = "native_gallery_collections::file library workbench::keeps split panes mounted with independent folder histories",
			run = function()
				for _, width in { 1280, 390 } do
					local built, node, stop, engine =
						mount(scenarios.collection_workbench, { width = width, height = 844 })
					local model = built.model
					model.linked:set(true)
					model.transfers:set(true)
					local views, primary =
						Nodes.as(find(node, "Views"), "Frame"), Nodes.as(find(node, "PrimaryViews"), "Frame")
					local linked, inbox =
						Nodes.as(find(node, "LinkedView"), "Frame"), Nodes.as(find(node, "InboxView"), "Frame")
					local linkedTable = Nodes.as(find(linked, "linked"), "Frame")
					local body = Nodes.as(find(linkedTable, "Body"), "ScrollingFrame")
					viewport(body, engine, 440, 200)
					body.CanvasPosition = engine.types.Vector2.new(0, 80)
					local scroll = body.CanvasPosition
					model.openFolder(file(model.rows:peek(), "environments"))
					expect(find(node, "Views")):toBe(views)
					expect(find(node, "PrimaryViews")):toBe(primary)
					expect(find(node, "InboxView")):toBe(inbox)
					expect(find(node, "LinkedView")):toBe(linked)
					expect(find(linked, "linked")):toBe(linkedTable)
					expect(body.CanvasPosition):toBe(scroll)
					expect(#model.linkedPath:peek()):toBe(0)
					expect(Nodes.as(find(node, "Folders"), "Frame"):IsDescendantOf(primary)):toBe(true)
					expect(Nodes.as(find(node, "LinkedFolders"), "Frame"):IsDescendantOf(linked)):toBe(true)
					model.openFolder(file(model.rows:peek(), "materials"), "linked")
					expect(model.path:peek()[1].value):toBe("environments")
					expect(model.linkedPath:peek()[1].value):toBe("materials")
					model.path:set({})
					expect(model.linkedPath:peek()[1].value):toBe("materials")
					model.remove({ "materials" })
					expect(#model.linkedPath:peek()):toBe(0)
					expect(find(node, "Views")):toBe(views)
					stop()
				end
			end,
		})

		it("splits Files Inbox and Linked independently and navigates all three when compact", {
			id = "native_gallery_collections::file library workbench::splits Files Inbox and Linked independently and navigates all three when compact",
			run = function()
				local built, node, stop, engine = mount(scenarios.collection_workbench)
				local views, primary =
					Nodes.as(find(node, "Views"), "Frame"), Nodes.as(find(node, "PrimaryViews"), "Frame")
				built.model.linked:set(true)
				built.model.transfers:set(true)
				engine.environment.poke(views, "AbsoluteSize", engine.types.Vector2.new(1280, 600))
				engine.environment.poke(primary, "AbsoluteSize", engine.types.Vector2.new(760, 600))
				expect(
					Nodes.as(views:FindFirstChild("Resize"), "TextButton").Visible
						and Nodes.as(primary:FindFirstChild("Resize"), "TextButton").Visible
				):toBe(true)
				expect(Nodes.as(views:FindFirstChild("Sidebar"), "Frame").Size.X.Offset):toBe(760)
				local detector = assert(
					Nodes.as(primary:FindFirstChild("Resize"), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
				)
				Nodes.fire(detector.DragStart, engine.types.Vector2.new(360, 200))
				Nodes.fire(detector.DragContinue, engine.types.Vector2.new(400, 200))
				Nodes.fire(detector.DragEnd, engine.types.Vector2.new(400, 200))
				expect(Nodes.as(primary:FindFirstChild("Sidebar"), "Frame").Size.X.Offset):toBe(400)
				expect(Nodes.as(views:FindFirstChild("Sidebar"), "Frame").Size.X.Offset):toBe(760)
				local files, inbox, linked =
					Nodes.as(find(node, "PrimaryView"), "Frame"),
					Nodes.as(find(node, "InboxView"), "Frame"),
					Nodes.as(find(node, "LinkedView"), "Frame")
				engine.environment.poke(views, "AbsoluteSize", engine.types.Vector2.new(390, 700))
				engine.environment.poke(primary, "AbsoluteSize", engine.types.Vector2.new(390, 660))
				expect(
					Nodes.as(views:FindFirstChild("Resize"), "TextButton").Visible
						or Nodes.as(primary:FindFirstChild("Resize"), "TextButton").Visible
				):toBe(false)
				expect(
					Nodes.as(views:FindFirstChild("Sidebar"), "Frame").Visible
						and Nodes.as(primary:FindFirstChild("Sidebar"), "Frame").Visible
				):toBe(true)
				expect(
					(
						Nodes.as(
							find(Nodes.as(views:FindFirstChild("NavigationBar"), "Frame"), "ShowDetail"),
							"TextButton"
						)
							:GetAttribute("label")
					)
				):toBe("Open linked view")
				Nodes.fire(
					Nodes.as(find(Nodes.as(views:FindFirstChild("NavigationBar"), "Frame"), "ShowDetail"), "TextButton").Activated
				)
				expect(
					Nodes.as(views:FindFirstChild("Detail"), "Frame").Visible
						and not Nodes.as(views:FindFirstChild("Sidebar"), "Frame").Visible
				):toBe(true)
				Nodes.fire(
					Nodes.as(find(Nodes.as(views:FindFirstChild("NavigationBar"), "Frame"), "Back"), "TextButton").Activated
				)
				Nodes.fire(
					Nodes.as(
						find(Nodes.as(primary:FindFirstChild("NavigationBar"), "Frame"), "ShowDetail"),
						"TextButton"
					).Activated
				)
				expect(Nodes.as(primary:FindFirstChild("Detail"), "Frame").Visible):toBe(true)
				expect(
					find(node, "PrimaryView") == files
						and find(node, "InboxView") == inbox
						and find(node, "LinkedView") == linked
				):toBe(true)
				built.model.transfers:set(false)
				expect(Nodes.as(primary:FindFirstChild("Sidebar"), "Frame").Visible):toBe(true)
				expect((find(node, "InboxView"))):toBeNil()
				stop()
			end,
		})
	end)

	describe("file library folders", function()
		it("opens folders with desktop double click or touch and gamepad activation, then goes back", {
			id = "native_gallery_collections::file library folders::opens folders with desktop double click or touch and gamepad activation, then goes back",
			run = function()
				for _, inputName in { "MouseButton1", "Touch", "Gamepad1" } do
					local built, node, stop, engine, world = mount(scenarios.collection_workbench)
					local model = built.model
					model.query:set("Environments")
					local body = Nodes.as(find(node, "primary"), "ScrollingFrame")
					viewport(body, engine, 700, 600)
					local hit = Nodes.as(find(assert(find(body, "environments")), "RowHit"), "TextButton")
					local input = {
						UserInputType = if inputName == "MouseButton1"
							then engine.types.Enum.UserInputType.MouseButton1
							elseif inputName == "Touch" then engine.types.Enum.UserInputType.Touch
							else engine.types.Enum.UserInputType.Gamepad1,
					}
					Nodes.fire(hit.Activated, input, 1)
					if inputName == "MouseButton1" then
						expect(#model.path:peek()):toBe(0)
						Nodes.fire(hit.Activated, input, 2)
					end
					expect(model.path:peek()[1].value):toBe("environments")
					expect((next(model.selection:peek()))):toBeNil()
					world.gui.SelectedObject = Nodes.as(find(assert(find(node, "Folders")), "Back"), "TextButton")
					local back = assert(action(world.target, "NavigationBack"))
					expect(back ~= nil):toBe(true)
					engine.environment.fire(VerifyRoblox.assertInstance(back), "Pressed")
					engine.environment.fire(VerifyRoblox.assertInstance(back), "Released")
					expect(#model.path:peek()):toBe(0)
					expect((action(world.target, "NavigationBack"))):toBeNil()
					stop()
				end
			end,
		})
	end);
	(function(verifyHarness: Verify.Harness)
		type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
		type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
		type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
		type MotionLevel = typeof(require("@repo/tools/typecheck/aliases").MotionLevel)
		type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(
			nil :: never
		))
		type Use = <T>(ReadOnlyValue<T>) -> T

		local Facet = require("../src")
		local engineLib = require("./lib/native_engine")
		local fs = require("@std/fs")
		local gallery = require("../examples/gallery/client/screen")
		local playlistExample = require("../examples/gallery/examples/02_playlist_table")
		local Compose: ComposeModule = Facet.Compose

		local find = Nodes.find

		local function within(node: Instance, ...: string): Instance?
			local at: Instance? = node
			for _, name in { ... } do
				at = find(at, name)
				if at == nil then
					return nil
				end
			end
			return at
		end

		local function press(node: ScreenGui, ...: string)
			local target = assert(within(node, ...), `no {table.concat({ ... }, "/")}`)
			Nodes.fire(Nodes.as(target, "TextButton").Activated)
		end

		describe("native parity reference applications", function()
			describe("Tables and radial menus", function()
				local function controlsFor(engine: engineLib.Engine, target: Folder, extra: ControlOptions?)
					local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
					local gui, input = engine.new("GuiService"), engine.new("UserInputService")
					engine.environment.fakeOn(input, "GetFocusedTextBox", function()
						return nil
					end)
					engine.environment.fakeOn(input, "IsKeyDown", function()
						return false
					end)
					local config: ControlOptions = {
						types = engine.types,
						guiService = gui,
						services = { GuiService = gui, UserInputService = input },
						inputParent = target,
						motionLevel = "none",
					}
					Nodes.merge(config, extra)
					return runtime, Facet.controls(runtime, config), gui, input
				end

				local function mountGallery()
					local engine = engineLib.new()
					local target = engine.new("Folder")
					local viewport = Compose.cell({ width = 1280, height = 720 })
					local runtime, UI, gui = controlsFor(engine, target, { viewport = viewport })
					local ctx: ExampleContext = {
						Facet = Facet,
						Compose = Compose,
						runtime = runtime,
						Host = Facet.host(runtime),
						types = engine.types,
						viewport = viewport,
						guiService = gui,
						UI = UI,
					}
					local built: typeof(playlistExample.build(ctx))? = nil
					local stop, node = Nodes.mount(runtime, function()
						local result = playlistExample.build(ctx)
						built = result
						Compose.cleanup(result.dispose)
						return ctx.Host.ScreenGui "DemoScreen" { result.screen() }
					end, target, "ScreenGui")
					return {
						built = assert(built),
						node = node,
						engine = engine,
						target = target,
						stop = function()
							stop()
							runtime:dispose()
						end,
					}
				end

				local function vector(engine: engineLib.Engine, x: number, y: number)
					return engine.types.Vector2.new(x, y)
				end

				type World = typeof(mountGallery())

				describe("Playlist example", function()
					local function prepare(world: World)
						local body = Nodes.as(find(world.node, "Body"), "ScrollingFrame")
						world.engine.environment.poke(body, "AbsoluteSize", vector(world.engine, 900, 288))
						world.engine.environment.poke(
							body,
							"AbsoluteWindowSize",
							vector(world.engine, 900 - body.ScrollBarThickness, 288)
						)
						return body
					end

					local function click(world: World, kind: string, count: number?)
						local E = world.engine.types.Enum
						return {
							UserInputType = if kind == "mouse"
								then E.UserInputType.MouseButton1
								elseif kind == "touch" then E.UserInputType.Touch
								else E.UserInputType.Keyboard,
							KeyCode = if kind == "key" then E.KeyCode.Return else E.KeyCode:FromValue(0),
							UserInputState = E.UserInputState.End,
						},
							count or 1
					end

					it("explains empty filter results and an empty playlist without losing Restore", {
						id = "native_gallery_collections::Playlist example::explains empty filter results and an empty playlist without losing Restore",
						run = function()
							local world = mountGallery()
							prepare(world)
							local message = Nodes.as(find(world.node, "EmptyResult"), "TextLabel")
							expect(message ~= nil):toBe(true)
							expect(message.Visible):toBe(false)
							world.built.filterText:set("zz-no-match")
							expect(#world.built.from:peek()):toBe(0)
							expect(message.Visible):toBe(true)
							expect(message.Text):toBe(
								"No tracks match this filter. Clear the filter to show all tracks."
							)
							expect(message.TextWrapped):toBe(true)
							world.built.filterText:set("")
							expect(message.Visible):toBe(false)
							expect(#world.built.from:peek()):toBe(6)
							for _, id in { "neon", "drift", "turbo", "pit", "photo", "apex" } do
								world.built.removeTrack(id)
							end
							expect(message.Visible):toBe(true)
							expect(message.Text):toBe(
								"No tracks in this playlist. Restore the original playlist to add them again."
							)
							expect(Nodes.as(find(world.node, "Restore"), "TextButton").Visible):toBe(true)
							press(world.node, "Restore")
							expect(message.Visible):toBe(false)
							expect(#world.built.from:peek()):toBe(6)
							world.stop()
						end,
					})

					it("aligns name artist and rating columns under their headers", {
						id = "native_gallery_collections::Playlist example::aligns name artist and rating columns under their headers",
						run = function()
							local world = mountGallery()
							local body = Nodes.as(prepare(world), "ScrollingFrame")
							for _, label in body:GetDescendants() do
								if label:IsA("TextLabel") then
									world.engine.environment.poke(label, "TextFits", true)
								end
							end

							local header = Nodes.as(find(world.node, "Header"), "ScrollingFrame")
							local row = Nodes.as(find(body, "neon"), "Frame")
							local cells = Nodes.as(find(row, "Row"), "Frame")
							expect(header.Position.X.Offset):toBe(
								Nodes.as(find(row, "Cells"), "Frame").Position.X.Offset
							)
							expect(header.Size.X.Offset):toBe(
								body.AbsoluteWindowSize.X + Nodes.as(find(row, "Cells"), "Frame").Size.X.Offset
							)
							local E = world.engine.types.Enum
							local allocated = 0
							for _, id in { "name", "artist", "rating" } do
								local width = Nodes.as(header:FindFirstChild(id), "Frame").Size.X.Offset
								allocated += width
								expect(width >= (if id == "rating" then 144 elseif id == "name" then 90 else 72)):toBe(
									true
								)
								expect(Nodes.as(cells:FindFirstChild(id), "Frame").Size):toBe(
									Nodes.as(header:FindFirstChild(id), "Frame").Size
								)
								expect(
									assert(
										Nodes.as(header:FindFirstChild(id), "Frame")
											:FindFirstChildWhichIsA("UIFlexItem")
									).FlexMode
								):toBe(if id ~= "rating" then E.UIFlexMode.Fill else E.UIFlexMode.None)
							end
							expect(allocated):toBe(header.Size.X.Offset)
							world.built.columnWidths:set({ name = 290 })
							expect(Nodes.as(header:FindFirstChild("name"), "Frame").Size.X.Offset):toBe(290)
							expect(Nodes.as(cells:FindFirstChild("name"), "Frame").Size.X.Offset):toBe(290)
							expect(Nodes.as(cells:FindFirstChild("rating"), "Frame").Size.X.Offset):toBe(144)
							expect(world.built.widths()):toBe("Name 290px · Artist auto · Rating locked")
							world.stop()
						end,
					})

					it("plays on a double click Return or touch tap while a single or slow click only selects", {
						id = "native_gallery_collections::Playlist example::plays on a double click Return or touch tap while a single or slow click only selects",
						run = function()
							local world = mountGallery()
							local body = Nodes.as(prepare(world), "ScrollingFrame")
							local label = Nodes.as(find(world.node, "NowPlaying"), "TextLabel")
							local function hit(id: string)
								return find(Nodes.as(find(body, id), "Frame"), "RowHit")
							end
							local function selected(id: string): boolean
								return Nodes.as(find(Nodes.as(find(body, id), "Frame"), "Row"), "Frame")
									:GetAttribute("FacetSelected") == true
							end
							expect(label.Text):toBe(
								"Nothing playing — double-click a row, or press Return on a focused one"
							)
							Nodes.fire(Nodes.as(hit("neon"), "TextButton").Activated, click(world, "mouse", 1))
							expect((selected("neon"))):toBe(true)
							expect((world.built.nowPlaying:peek())):toBeNil()
							expect(label.Text):toBe(
								"Nothing playing — double-click a row, or press Return on a focused one"
							)
							Nodes.fire(Nodes.as(hit("neon"), "TextButton").Activated, click(world, "mouse", 2))
							expect((world.built.nowPlaying:peek())):toBe("Neon Straightaway")
							expect(label.Text):toBe("Now playing — Neon Straightaway")
							expect((selected("neon"))):toBe(true)
							Nodes.fire(Nodes.as(hit("drift"), "TextButton").Activated, click(world, "mouse", 1))
							Nodes.fire(Nodes.as(hit("drift"), "TextButton").Activated, click(world, "mouse", 1))
							expect(label.Text):toBe("Now playing — Neon Straightaway")
							expect((selected("drift"))):toBe(true)
							expect((selected("neon"))):toBe(false)
							Nodes.fire(Nodes.as(hit("turbo"), "TextButton").Activated, click(world, "touch", 1))
							expect(label.Text):toBe("Now playing — Turbo Cascade")
							Nodes.fire(Nodes.as(hit("pit"), "TextButton").Activated, click(world, "key", 1))
							expect(label.Text):toBe("Now playing — Pit Lane Shuffle")
							press(world.node, "Restore")
							expect((world.built.nowPlaying:peek())):toBeNil()
							expect(label.Text):toBe(
								"Nothing playing — double-click a row, or press Return on a focused one"
							)
							world.stop()
						end,
					})
				end)
			end)
		end)
	end)(verifyHarness)
end
