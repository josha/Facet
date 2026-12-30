--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local scenarios = require("./native_gallery_collections_fixtures").scenarios
	local find = require("./native_gallery_collections_fixtures").find
	local mount = require("./native_gallery_collections_fixtures").mount
	local action = require("./native_gallery_collections_fixtures").action
	local contains = require("./native_gallery_collections_fixtures").contains
	local viewport = require("./native_gallery_collections_fixtures").viewport
	local swipe = require("./native_gallery_collections_fixtures").swipe
	local case = Cases.bdd(it, "native_gallery_collections::native gallery collections::")

	case("mounts table commands while native paint preparation owns the body", function()
		local _, node, stop, engine = mount(scenarios.table_virtualized, nil, true)
		local body = Nodes.as(find(node, "Body"), "ScrollingFrame")
		expect(body:IsA("ScrollingFrame")):toBe(true)
		viewport(body, engine, 800, 440)
		expect(find(node, "ToolbarScroll") ~= nil):toBe(true)
		stop()
	end)

	case("reveals distant entrants selects an unmounted range and moves keyed rows", function()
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
	end)

	case("shows seeded mail state and applies idempotent read visible flag and chosen deletion", function()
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
		expect((Nodes.as(find(assert(find(list, "Row_m1")), "Flag"), "ImageLabel"):IsA("ImageLabel"))):toBe(true)
		expect((Nodes.as(find(assert(find(list, "Row_m1")), "Unread"), "TextLabel"):IsA("GuiObject"))):toBe(true)
		expect((Nodes.as(find(assert(find(list, "Row_m1")), "Subject"), "TextLabel"):HasTag("facet-type-label"))):toBe(
			true
		)
		expect((Nodes.as(find(assert(find(list, "Row_m1")), "Preview"), "TextLabel"):HasTag("facet-type-caption"))):toBe(
			true
		)
		expect((Nodes.as(find(assert(find(list, "Row_m1")), "From"), "TextLabel"):HasTag("facet-type-body"))):toBe(true)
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
	end)

	case("uses mail table activation editing and native row reorder with independent state", function()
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
	end)

	case("changes grid columns and rendered text through relevant native toolbar actions", function()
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
			expect(if name == "virtual_hgrid" then body.CanvasPosition.X > 0 else body.CanvasPosition.Y > 0):toBe(true)
			expect(built.report().status.retained < 100):toBe(true)
			Nodes.fire(Nodes.as(find(node, "Reverse"), "TextButton").Activated)
			expect(built.report().rows[1].id):toBe("5000")
			stop()
		end
	end)

	case("keeps variable and native measured posts anchored across all text offsets", function()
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
					engine.environment.poke(post, "AbsoluteSize", engine.types.Vector2.new(600, 100 + offset * 4))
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
			expect(assert(Nodes.as(find(node, "Actions"), "Frame"):FindFirstChildWhichIsA("UIListLayout")).Wraps):toBe(
				true
			)
			expect(Nodes.as(find(node, "Toolbar"), "Frame").AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
			stop()
		end
	end)

	case("moves the collection toolbar beside the rows when the page is short and wide", function()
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
	end)

	case("renders three racing shelves with measured widths track art and native selection", function()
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
	end)

	case("opens the mail row menu with Shift+Return on a selected row and runs a chosen item", function()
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
		expect(contains(panel, "Mark read") and contains(panel, "Delete") and contains(panel, "Flag")):toBe(true)
		expect(built.report().surfaces.list.read.m1):toBe(false)
		expect(built.report().surfaces.list.count):toBe(6)
		Nodes.fire(Nodes.as(find(panel, "trailing:flag"), "TextButton").Activated)
		expect((find(world.target, "MenuPanel"))):toBeNil()
		expect(built.report().surfaces.list.flagged.m1):toBe(true)
		expect(built.report().surfaces.list.count):toBe(6)
		stop()
	end)

	case("selects a mail table row in edit mode, deletes it from the toolbar and swipes a row open", function()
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
		expect(Nodes.as(find(assert(find(assert(find(body, "m2")), "SelectMark")), "Check"), "ImageLabel").Visible):toBe(
			true
		)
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
		engine.environment.poke(world.input, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
		local order = {}
		for index, item in built.report().surfaces.table.rows do
			order[index] = item.id
		end
		local row = Nodes.as(find(assert(find(body, "m1")), "Row_m1"), "Frame")
		expect(find(row, "trailing")):toBeNil()
		engine.environment.poke(row, "AbsoluteSize", engine.types.Vector2.new(800, 100))
		local detector = assert(
			Nodes.as(row:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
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
	end)

	case("mounts the virtual mail surface alone and swipes deletes and opens row menus from each input", function()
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
			Nodes.as(row:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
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
			Nodes.as(held:FindFirstChild("SwipeGrip", true), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
		)
		Nodes.fire(heldDetector.DragStart, engine.types.Vector2.new(650, 50))
		Nodes.fire(heldDetector.DragContinue, engine.types.Vector2.new(560, 50))
		stop()
		expect((find(world.target, "MenuPanel"))):toBeNil()
		local after = engine.census()
		expect(after.live):toBe(world.baseline.live)
		expect(after.connections):toBe(world.baseline.connections)
	end)

	case("drops the mail heading on a short landscape and keeps the first row on every surface", function()
		local tall, tallNode, stopTall = mount(scenarios.row_actions, { width = 1280, height = 720 })
		expect(Nodes.as(find(assert(find(tallNode, "Mail_list")), "Title"), "TextLabel").Visible):toBe(true)
		expect(tall.report().surfaces.list.count):toBe(6)
		stopTall()
		local built, node, stop, engine, world = mount(scenarios.row_actions, { width = 844, height = 390 })
		for _, kind in typed<<{ "list" | "table" | "virtual" }>>({ "list", "table", "virtual" }) do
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
	end)
end
