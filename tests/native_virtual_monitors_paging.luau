--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local nativeDrag = require("./lib/native_drag")
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local modelModule = require("../examples/virtual_monitors/model")
	local screens = require("../examples/virtual_monitors/screens")
	local engineModule = require("./lib/native_engine")
	local withModel = require("./native_virtual_monitors_fixtures").withModel
	local find = require("./native_virtual_monitors_fixtures").find
	local withScreens = require("./native_virtual_monitors_fixtures").withScreens
	local case = Cases.harness(verifyHarness, "native_virtual_monitors::native virtual monitors::")

	case("NVM-9 pages a bounded native grid and preserves saved order and notes across shelves", function()
		withScreens(function(world)
			local model, discover, types = world.model, world.Discover, world.types
			local grid = Nodes.as(find(discover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(grid, "AbsoluteWindowSize", types.Vector2.new(850, 260))
			grid.CanvasPosition = types.Vector2.new(0, 2200)
			model.step(0.1, false)
			Verify.expect(#model.catalog.items:peek()):toBe(72)
			local mounted = 0
			for _, node in grid:GetDescendants() do
				if node.Name:match("^Game_%d+$") then
					mounted += 1
				end
			end
			Verify.expect(mounted > 0 and mounted < 20):toBe(true)
			model.toggleSaved("1")
			model.toggleSaved("2")
			model.toggleSaved("3")
			Nodes.fire(Nodes.as(find(discover, "Saved"), "TextButton").Activated)
			local saved = Nodes.as(find(discover, "SavedGames"), "Frame")
			local body, header =
				Nodes.as(find(saved, "Body"), "ScrollingFrame"), Nodes.as(find(saved, "Header"), "ScrollingFrame")
			world.engine.environment.poke(assert(body), "AbsoluteWindowSize", types.Vector2.new(900, 300))
			nativeDrag.measure(Nodes.as(body, "ScrollingFrame"), world.engine.environment)
			for _, column in { "title", "genre", "rating" } do
				Nodes.fire(Nodes.as(find(assert(find(header, column)), "Sort"), "TextButton").Activated)
				Verify.expect(assert(model.savedSort:peek()).column):toBe(column)
				Nodes.fire(Nodes.as(find(assert(find(header, column)), "Sort"), "TextButton").Activated)
				Verify.expect(assert(model.savedSort:peek()).direction):toBe("descending")
			end
			model.savedSort:set(nil)
			local handle = Nodes.as(find(assert(find(body, "2")), "Move"), "TextButton")
			local detector = assert(handle:FindFirstChildWhichIsA("UIDragDetector"))
			Nodes.fire(detector.DragStart, types.Vector2.new(10, 75))
			Nodes.fire(detector.DragContinue, types.Vector2.new(10, 0))
			Nodes.fire(detector.DragEnd)
			Verify.expect(model.savedOrder:peek()[1]):toBe("2")
			local note = Nodes.as(find(saved, "Note_2"), "TextBox")
			note:CaptureFocus()
			note.Text = "Play Friday"
			note:ReleaseFocus(true)
			Verify.expect(model.notes:peek()["2"]):toBe("Play Friday")
			note:CaptureFocus()
			note.Text = "Discard this"
			Nodes.fire(note.FocusLost, false, { KeyCode = types.Enum.KeyCode.Escape })
			Verify.expect(note.Text):toBe("Play Friday")
			Verify.expect(model.notes:peek()["2"]):toBe("Play Friday")
			Nodes.fire(Nodes.as(find(discover, "Browse"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(discover, "Saved"), "TextButton").Activated)
			saved = find(discover, "SavedGames")
			body = find(saved, "Body")
			world.engine.environment.poke(assert(body), "AbsoluteWindowSize", types.Vector2.new(900, 300))
			nativeDrag.measure(Nodes.as(body, "ScrollingFrame"), world.engine.environment)
			Verify.expect(Nodes.as(find(saved, "Note_2"), "TextBox").Text):toBe("Play Friday")
			Nodes.fire(Nodes.as(find(assert(find(body, "2")), "RowHit"), "TextButton").Activated)
			Verify.expect(model.savedSelection:peek()["2"]):toBe(true)
			Verify.expect(assert(model.selectedGame:peek()).id):toBe("2")
		end)
	end)

	case("NVM-10 follows growing conversation tails and respects a reader who scrolled away", function()
		withScreens(function(world)
			local history = {}
			for index = 1, 24 do
				table.insert(
					history,
					{ id = index, role = typed<<"assistant">>("assistant"), content = "Message " .. index }
				)
			end
			world.model.chat.messages:set(history)
			local feed = Nodes.as(find(world.Chat, "Messages"), "ScrollingFrame")
			world.engine.environment.poke(feed, "AbsoluteWindowSize", world.types.Vector2.new(850, 260))
			local initial = feed.CanvasPosition.Y
			Verify.expect(initial > 0):toBe(true)
			local nextHistory = table.clone(history)
			table.insert(nextHistory, { id = 25, role = typed<<"assistant">>("assistant"), content = "Latest reply" })
			world.model.chat.messages:set(nextHistory)
			Verify.expect(feed.CanvasPosition.Y > initial):toBe(true)
			local row = Nodes.as(find(feed, "MessageRow_25"), "Frame")
			local previous = feed.CanvasPosition.Y
			world.engine.environment.poke(row, "AbsoluteSize", world.types.Vector2.new(800, 400))
			Verify.expect(feed.CanvasPosition.Y > previous):toBe(true)
			feed.CanvasPosition = world.types.Vector2.new(0, 120)
			local appended = table.clone(nextHistory)
			table.insert(appended, { id = 26, role = typed<<"assistant">>("assistant"), content = "Another reply" })
			world.model.chat.messages:set(appended)
			Verify.expect(feed.CanvasPosition.Y):toBe(120)
		end)
	end)

	case("builds genre card media and decorations before the first painted frame", function()
		withScreens(function(world)
			local grid = Nodes.as(find(world.Discover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(grid, "AbsoluteSize", world.types.Vector2.new(390, 500))
			world.engine.environment.poke(grid, "AbsoluteWindowSize", world.types.Vector2.new(390, 500))
			for _, genre in { "Adventure", "all", "Racing", "all" } do
				local chip = Nodes.as(find(world.Discover, "Genre_" .. genre), "TextButton")
				Nodes.fire(chip.Activated)
				Verify.expect(`chip {genre} selected {chip:HasTag("facet-selected")}`)
					:toBe(`chip {genre} selected true`)
				world.engine.environment.poke(world.target, "AbsoluteSize", world.types.Vector2.new(390, 500))
				local exposed = 0
				for _ = 1, 12 do
					for _, node in world.Discover:GetDescendants() do
						if node:IsA("GuiObject") then
							world.engine.environment.poke(
								node,
								"AbsoluteSize",
								if node.Name == "LayoutUnit" or node.Name == "MeasurementUnit"
									then world.types.Vector2.new(1, 1)
									else world.types.Vector2.new(100, 44)
							)
							if node:IsA("ScrollingFrame") then
								world.engine.environment.poke(
									node,
									"AbsoluteWindowSize",
									world.types.Vector2.new(390, 500)
								)
							end
							if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
								world.engine.environment.poke(
									node,
									"TextBounds",
									world.types.Vector2.new(#node.Text * 7, 16)
								)
							end
						end
					end
					world.engine.heartbeat:Fire(1 / 60)
					exposed = 0
					local candidates = 0
					for _, node in grid:GetDescendants() do
						if string.sub(node.Name, 1, 5) == "Game_" then
							candidates += 1
							local row = assert(node:FindFirstAncestorWhichIsA("CanvasGroup"))
							if row == nil or row.GroupTransparency == 0 then
								exposed += 1
								local stage = Nodes.as(find(node, "Scene"), "ViewportFrame")
								Verify.expect(`stage {genre} built {stage:GetAttribute("FacetBuilt")}`)
									:toBe(`stage {genre} built true`)
								Verify.expect(`model {genre} {node.Name} ready {find(stage, "CompleteModel") ~= nil}`)
									:toBe(`model {genre} {node.Name} ready true`)
								Verify.expect(`decoration {genre} {node.Name} ready {find(node, "LiveDot") ~= nil}`)
									:toBe(`decoration {genre} {node.Name} ready true`)
								Verify.expect(
									`preview {genre} {node.Name} {Nodes.as(find(node, "Preview"), "Frame").AbsoluteSize.X > 0}`
								):toBe(`preview {genre} {node.Name} true`)
							end
						end
					end
					Verify.expect(`genre {genre} candidates {candidates > 0}`):toBe(`genre {genre} candidates true`)
				end
				local pending = {}
				for _, child in if exposed == 0 then grid:GetDescendants() else {} do
					if child:GetAttribute("FacetBuilt") == false then
						table.insert(pending, child:GetFullName() .. " unbuilt")
					end
					if
						child:IsA("TextLabel")
						and child.Visible
						and child.Text ~= ""
						and (child.AbsoluteSize.X <= 0 or child.TextBounds.X <= 0)
					then
						table.insert(
							pending,
							child:GetFullName()
								.. " text "
								.. tostring(child.AbsoluteSize)
								.. "/"
								.. tostring(child.TextBounds)
						)
					end
				end
				Verify.expect(`genre {genre} exposed {exposed > 0}: {table.concat(pending, ";")}`)
					:toBe(`genre {genre} exposed true: `)
			end
		end, {
			gameContent = function()
				return function(runtime, world)
					local Host = Facet.host(runtime)
					return runtime.mount(function()
						return Host.Model "CompleteModel" { Host.Part "Island" {} }
					end, world)
				end
			end,
		})
	end)

	case("keeps the Discover grid mounted through genre changes", function()
		withScreens(function(world)
			local grid = Nodes.as(find(world.Discover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(grid, "AbsoluteWindowSize", world.types.Vector2.new(390, 500))
			local retained = Nodes.as(find(grid, "Game_1"), "Frame")
			local artwork = Nodes.as(find(retained, "Artwork"), "ImageLabel")
			for _, genre in { "Adventure", "all", "Racing", "all" } do
				Nodes.fire(Nodes.as(find(world.Discover, "Genre_" .. genre), "TextButton").Activated)
				Verify.expect(find(world.Discover, "Games") == grid):toBe(true)
				Verify.expect(grid.Parent ~= nil):toBe(true)
				Verify.expect(grid.AbsoluteWindowSize):toBe(world.types.Vector2.new(390, 500))
				if genre == "Adventure" then
					Verify.expect(find(grid, "Game_1") == retained):toBe(true)
					Verify.expect(find(retained, "Artwork") == artwork):toBe(true)
				end
			end
		end)
	end)

	case("starts filtered results at the top without retaining the previous collection anchor", function()
		withScreens(function(world)
			local grid = Nodes.as(find(world.Discover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(grid, "AbsoluteWindowSize", world.types.Vector2.new(390, 500))
			grid.CanvasPosition = world.types.Vector2.new(0, 472)
			world.model.query:set("Circuit")
			local filtered = Nodes.as(find(world.Discover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(filtered, "AbsoluteWindowSize", world.types.Vector2.new(390, 500))
			Verify.expect(filtered == grid):toBe(true)
			Verify.expect(grid.Parent ~= nil):toBe(true)
			Verify.expect(filtered.CanvasPosition.Y):toBe(0)
			Verify.expect((world.model.discoveryScroll:peek())):toBe(0)
		end)
	end)

	case("NVM-11 restores screen scroll from the shared model after presentation remount", function()
		withScreens(function(world)
			local types = world.types
			local grid = Nodes.as(find(world.Discover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(grid, "AbsoluteWindowSize", types.Vector2.new(850, 260))
			grid.CanvasPosition = types.Vector2.new(0, 800)
			Verify.expect((world.model.discoveryScroll:peek())):toBe(800)
			world.stops.Discover()
			world.model.toggleMode()
			local _, nextDiscover = Nodes.mount(world.runtime, world.views.Discover, world.target, "Frame")
			local restored = Nodes.as(find(nextDiscover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(restored, "AbsoluteWindowSize", types.Vector2.new(600, 260))
			Verify.expect(restored.CanvasPosition.Y):toBe(800)
			local history = {}
			for index = 1, 24 do
				table.insert(
					history,
					{ id = index, role = typed<<"assistant">>("assistant"), content = "Message " .. index }
				)
			end
			world.model.chat.messages:set(history)
			local feed = Nodes.as(find(world.Chat, "Messages"), "ScrollingFrame")
			world.engine.environment.poke(feed, "AbsoluteWindowSize", types.Vector2.new(850, 260))
			feed.CanvasPosition = types.Vector2.new(0, 240)
			world.stops.Chat()
			world.model.toggleMode()
			local _, nextChat = Nodes.mount(world.runtime, world.views.Chat, world.target, "Frame")
			local restoredFeed = Nodes.as(find(nextChat, "Messages"), "ScrollingFrame")
			world.engine.environment.poke(restoredFeed, "AbsoluteWindowSize", types.Vector2.new(600, 260))
			Verify.expect(restoredFeed.CanvasPosition.Y):toBe(240)
		end)
	end)

	case("NVM-12 native modals capture selection and restore the launching control", function()
		withScreens(function(world)
			world.engine.environment.fakeOn(world.input, "GetLastInputType", function()
				return world.types.Enum.UserInputType.Keyboard
			end)
			world.engine.environment.poke(
				assert(find(world.Discover, "Games")),
				"AbsoluteWindowSize",
				world.types.Vector2.new(850, 260)
			)
			Nodes.fire(Nodes.as(find(world.Avatar, "MotionRow"), "TextButton").Activated)
			local open = Nodes.as(find(assert(find(world.Discover, "Game_1")), "Body"), "TextButton")
			world.gui.SelectedObject = open
			Nodes.fire(open.Activated)
			Verify.expect(world.gui.SelectedObject == open):toBe(false)
			Verify.expect(assert(world.gui.SelectedObject):IsDescendantOf(assert(find(world.target, "AlertModal"))))
				:toBe(true)
			Nodes.fire(Nodes.as(find(world.Avatar, "TurnRight"), "TextButton").Activated)
			Verify.expect((world.model.angle:peek())):toBe(-15)
			Nodes.fire(Nodes.as(find(world.target, "close"), "TextButton").Activated)
			Verify.expect(world.gui.SelectedObject):toBe(open)
		end)
	end)

	case("NVM-19 grows a game card into the screen and returns to its retained card and scroll", function()
		withScreens(function(world)
			local grid = Nodes.as(find(world.Discover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(grid, "AbsoluteWindowSize", world.types.Vector2.new(850, 260))
			grid.CanvasPosition = world.types.Vector2.new(0, 236)
			local card = Nodes.as(find(world.Discover, "Game_4"), "Frame")
			local open = Nodes.as(find(card, "Body"), "TextButton")
			local sourceParent = card.Parent
			world.engine.environment.poke(card, "AbsolutePosition", world.types.Vector2.new(100, 190))
			world.engine.environment.poke(card, "AbsoluteSize", world.types.Vector2.new(270, 224))
			world.gui.SelectedObject = open
			local position = grid.CanvasPosition
			Verify.expect(position.Y > 0):toBe(true)
			Nodes.fire(open.Activated)
			local selected = world.model.selectedGame:peek()
			local panel = Nodes.as(find(world.target, "AlertPanel"), "Frame")
			world.engine.environment.poke(
				assert(find(world.target, "AlertModal")),
				"AbsoluteSize",
				world.types.Vector2.new(920, 640)
			)
			local detail = Nodes.as(find(panel, "GameDetails"), "Frame")
			local snapshot = Nodes.as(find(panel, "SourceSnapshot"), "Frame")
			Verify.expect(panel.Size.X.Offset):toBe(270)
			Verify.expect(panel.Size.Y.Offset):toBe(224)
			Verify.expect(panel.Position.X.Offset):toBe(100)
			Verify.expect(panel.Position.Y.Offset):toBe(190)
			world.engine.heartbeat:Fire(0.12)
			Verify.expect(panel.Size.X.Offset > 270 and panel.Size.X.Offset < 920):toBe(true)
			Verify.expect(panel.Size.Y.Offset > 224 and panel.Size.Y.Offset < 640):toBe(true)
			world.engine.heartbeat:Fire(0.2)
			Verify.expect(panel.Size.X.Offset):toBe(920)
			Verify.expect(panel.Size.Y.Offset):toBe(640)
			Nodes.fire(Nodes.as(find(panel, "close"), "TextButton").Activated)
			Verify.expect((world.model.selectedGame:peek())):toBe(nil)
			Verify.expect((find(panel, "GameDetails"))):toBe(detail)
			world.engine.heartbeat:Fire(0.1)
			local departingSize = panel.Size
			world.model.selectGame(selected)
			Verify.expect((find(world.target, "AlertPanel"))):toBe(panel)
			Verify.expect(panel.Size):toBe(departingSize)
			world.engine.heartbeat:Fire(0.32)
			Nodes.fire(Nodes.as(find(panel, "close"), "TextButton").Activated)
			world.engine.heartbeat:Fire(0.32)
			Verify.expect((find(world.target, "AlertPanel"))):toBe(nil)
			Verify.expect((Nodes.isDestroyed(snapshot))):toBe(true)
			Verify.expect(card.Parent):toBe(sourceParent)
			Verify.expect((Nodes.isDestroyed(card))):toBe(false)
			Verify.expect(grid.CanvasPosition):toBe(position)
			Verify.expect(world.gui.SelectedObject):toBe(open)
		end, { motionLevel = "normal" })
	end)

	case("NVM-13 desktop tab transitions reclaim interrupted content and release departing owners", function()
		local desktop = require("../examples/virtual_monitors/desktop")
		local engine = engineModule.new()
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local mounted: { [string]: number } = {}
		local released: { [string]: number } = {}
		local target = engine.new("ScreenGui")
		local lifetime = Compose.createRootOwner(function()
			local model = modelModule.new(Compose)
			Compose.cleanup(model.dispose)
			local views: { [string]: () -> Instance } = {}
			for _, name in screens.APPS do
				views[name] = function(): Instance
					mounted[name] = (mounted[name] or 0) + 1
					Compose.cleanup(function()
						released[name] = (released[name] or 0) + 1
					end)
					return Facet.host(runtime).Frame({
						Name = name .. "Content",
					})
				end
			end
			local stop, root = Nodes.mount(
				runtime,
				desktop.create(Facet, runtime, views, model, Compose.cell(1), { types = engine.types }),
				target,
				"CanvasGroup"
			)
			local first = Nodes.as(find(root, "DiscoverContent"), "Frame")
			Verify.expect(Nodes.as(find(root, "Flap"), "TextButton"):GetAttribute("FacetLabel")):toBe("Flap")
			for _ = 1, 20 do
				engine.heartbeat:Fire(1 / 60)
			end
			model.selectedTab:set("Avatar")
			engine.heartbeat:Fire(0.04)
			Verify.expect(find(root, "AvatarContent") ~= nil):toBe(true)
			Verify.expect((find(root, "DiscoverContent"))):toBe(first)
			model.selectedTab:set("Discover")
			Verify.expect((find(root, "DiscoverContent"))):toBe(first)
			for _ = 1, 30 do
				engine.heartbeat:Fire(1 / 60)
			end
			Verify.expect((find(root, "AvatarContent"))):toBe(nil)
			Verify.expect(released.Avatar):toBe(1)
			Verify.expect(mounted.Discover):toBe(1)
			stop()
			Verify.expect(released.Discover):toBe(1)
		end, runtime.reactor)
		lifetime.dispose()
		runtime:dispose()
	end)

	case("NVM-14 keeps the selected app and shared avatar state across presentation round trips", function()
		withModel(function(model)
			model.focus("Discover")
			model.toggleMode()
			model.selectedTab:set("Avatar")
			model.avatarSettingsExpanded:set(false)
			model.avatarTipsExpanded:set(true)
			model.avatarSummaryDetent:set("large")
			model.toggleMode()
			Verify.expect((model.focused:peek())):toBe("Avatar")
			Verify.expect((model.selectedTab:peek())):toBe("Avatar")
			model.toggleMode()
			Verify.expect((model.avatarSettingsExpanded:peek())):toBe(false)
			Verify.expect((model.avatarTipsExpanded:peek())):toBe(true)
			Verify.expect((model.avatarSummaryDetent:peek())):toBe("large")
		end)
	end)

	case("NVM-15 keeps six recommendations and the original per-game trend values", function()
		withScreens(function(world)
			local model = world.model
			model.catalog.seen(35)
			model.catalog.step()
			model.selectGame(model.catalog.items:peek()[1])
			local points = Nodes.as(find(assert(find(world.target, "TrendLine")), "Stroke"), "Path2D")
				:GetControlPoints()
			for day = 0, 6 do
				local expected = 1 - (0.25 + 0.5 * ((1 * (day + 1) * 37) % 23) / 23)
				Verify.expect(math.abs(points[day + 1].Position.Y.Scale - expected) < 0.0001):toBe(true)
			end
			Nodes.fire(Nodes.as(find(assert(find(world.target, "DetailSection")), "similar"), "TextButton").Activated)
			local function rows()
				local ids = {}
				for _, node in Nodes.as(find(world.target, "SimilarPage"), "Frame"):GetChildren() do
					local id = node.Name:match("^SimilarRow_(%d+)$")
					if id then
						table.insert(ids, id)
					end
				end
				return ids
			end
			Verify.expect(#rows()):toBe(6)
			local pages = Nodes.as(find(world.target, "SimilarPages"), "Frame")
			Verify.expect((pages:GetAttribute("FacetCount"))):toBe(2)
			Verify.expect((pages:GetAttribute("FacetCurrent"))):toBe(1)
			local first = rows()
			Nodes.fire(Nodes.as(find(pages, "Page-2"), "TextButton").Activated)
			Verify.expect((model.similarPage:peek())):toBe(2)
			Verify.expect((pages:GetAttribute("FacetCurrent"))):toBe(2)
			local second = rows()
			Verify.expect(#second):toBe(5)
			for _, id in second do
				Verify.expect((table.find(first, id))):toBe(nil)
			end
			model.selectGame(model.catalog.items:peek()[2])
			Verify.expect((model.similarPage:peek())):toBe(1)
		end)
	end)
end
