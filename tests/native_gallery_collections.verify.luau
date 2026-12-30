--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local scenarios = require("./native_gallery_collections_fixtures").scenarios
	local find = require("./native_gallery_collections_fixtures").find
	local mount = require("./native_gallery_collections_fixtures").mount
	local action = require("./native_gallery_collections_fixtures").action
	local contains = require("./native_gallery_collections_fixtures").contains
	local viewport = require("./native_gallery_collections_fixtures").viewport

	describe("native gallery collections", function()
		require("./native_gallery_collections_table_commands")(verifyHarness)
	end)

	describe("file library workbench", function()
		local case = Cases.bdd(it, "native_gallery_collections::file library workbench::")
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
		case("keeps field permission independent of coarse selection mode with one demo permission toggle", function()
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
						Nodes.as(if mode == "details" then find(collection, "Body") else collection, "ScrollingFrame"),
						engine,
						800,
						400
					)
					local coarse = input ~= "KeyboardAndMouse"
					expect(Nodes.as(find(node, "Edit"), "TextButton").Visible):toBe(coarse)
					expect(find(collection, "Rename") ~= nil):toBe(true)
					require("../src/ui/activation").edits(assert(find(collection, "Rename")))[1].onActivate()
					expect(
						assert(Nodes.as(find(collection, "Rename"), "Frame"):FindFirstChildWhichIsA("TextBox", true)).TextEditable
					):toBe(true)
					if coarse then
						Nodes.fire(Nodes.as(find(node, "Edit"), "TextButton").Activated)
						expect(find(collection, "Rename") ~= nil):toBe(true)
					end
					Nodes.fire(Nodes.as(find(node, "EnableEditing"), "TextButton").Activated)
					expect((built.model.editingEnabled:peek())):toBe(false)
					expect(
						assert(Nodes.as(find(collection, "Rename"), "Frame"):FindFirstChildWhichIsA("TextBox", true)).TextEditable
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
		end)

		case("keeps compact icons in multiple columns and binds the grid size slider", function()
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
			engine.environment.poke(world.input, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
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
		end)

		case("moves selected files through native collection reorder and gates all writes", function()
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
				Nodes.as(find(assert(find(body, "1")), "Move"), "TextButton"):FindFirstChildWhichIsA("UIDragDetector")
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
		end)

		case("labels the whole selection across filtering and deletes it once with undo", function()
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
		end)

		case("keeps Linked and Inbox in the visible compact Views menu", function()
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
		end)

		case("opens compact file options in a sheet without consuming the file pane", function()
			local _, node, stop, engine, world = mount(scenarios.collection_workbench, { width = 390, height = 640 })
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
		end)

		case("keeps split panes mounted with independent folder histories", function()
			for _, width in { 1280, 390 } do
				local built, node, stop, engine = mount(scenarios.collection_workbench, { width = width, height = 844 })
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
		end)

		case("splits Files Inbox and Linked independently and navigates all three when compact", function()
			local built, node, stop, engine = mount(scenarios.collection_workbench)
			local views, primary = Nodes.as(find(node, "Views"), "Frame"), Nodes.as(find(node, "PrimaryViews"), "Frame")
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
					Nodes.as(find(Nodes.as(views:FindFirstChild("NavigationBar"), "Frame"), "ShowDetail"), "TextButton")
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
				Nodes.as(find(Nodes.as(primary:FindFirstChild("NavigationBar"), "Frame"), "ShowDetail"), "TextButton").Activated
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
		end)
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
	end)

	require("./native_gallery_collections_reference_apps")(verifyHarness)
end
