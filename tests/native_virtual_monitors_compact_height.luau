--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local nativeDrag = require("./lib/native_drag")
	local theme = require("../examples/virtual_monitors/theme")
	local find = require("./native_virtual_monitors_fixtures").find
	local engage = require("./native_virtual_monitors_fixtures").engage
	local saveCard = require("./native_virtual_monitors_fixtures").saveCard
	local withScreens = require("./native_virtual_monitors_fixtures").withScreens
	local case = Cases.harness(verifyHarness, "native_virtual_monitors::native virtual monitors::")

	case("NVM-23 gives a short screen one toolbar row and collapses the header while the grid scrolls", function()
		withScreens(function(world)
			local discover, model, types = world.Discover, world.model, world.types
			local body = Nodes.as(find(discover, "DiscoverBody"), "Frame")
			local header, genres =
				Nodes.as(find(discover, "Header"), "Frame"), Nodes.as(find(discover, "Genres"), "ScrollingFrame")
			local controls, shelves =
				Nodes.as(find(discover, "SearchControls"), "Frame"), Nodes.as(find(discover, "Shelves"), "Frame")
			Verify.expect(shelves.Parent):toBe(controls)
			world.engine.environment.poke(discover, "AbsoluteSize", types.Vector2.new(574, 369))
			world.engine.environment.poke(body, "AbsoluteSize", types.Vector2.new(542, 300))
			Verify.expect(Nodes.as(find(controls, "Search"), "Frame").Size.X.Scale):toBe(0)
			Verify.expect(Nodes.as(find(controls, "Sort"), "Frame").Size):toBe(types.UDim2.fromOffset(150, 44))
			Verify.expect(shelves.Size.X.Scale):toBe(0)
			Verify.expect(shelves.AutomaticSize):toBe(types.Enum.AutomaticSize.XY)
			Verify.expect(Nodes.as(find(shelves, "Count"), "TextLabel").Visible):toBe(false)
			Verify.expect(header.Visible):toBe(true)
			local grid = Nodes.as(find(discover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(grid, "AbsoluteWindowSize", types.Vector2.new(542, 180))
			grid.CanvasPosition = types.Vector2.new(0, 30)
			Verify.expect(header.Visible):toBe(true)
			grid.CanvasPosition = types.Vector2.new(0, 120)
			Verify.expect(header.Visible):toBe(false)
			Verify.expect(genres.Visible):toBe(false)
			Verify.expect(controls.Visible):toBe(true)
			grid.CanvasPosition = types.Vector2.new(0, 30)
			Verify.expect(header.Visible):toBe(false)
			grid.CanvasPosition = types.Vector2.new(0, 0)
			Verify.expect(header.Visible):toBe(true)
			Verify.expect(genres.Visible):toBe(true)
			grid.CanvasPosition = types.Vector2.new(0, 120)
			Verify.expect(header.Visible):toBe(false)
			model.shelf:set("saved")
			Verify.expect(header.Visible):toBe(true)
			model.shelf:set("browse")
			world.engine.environment.poke(discover, "AbsoluteSize", types.Vector2.new(390, 780))
			world.engine.environment.poke(body, "AbsoluteSize", types.Vector2.new(358, 640))
			Verify.expect(header.Visible):toBe(true)
			Verify.expect(Nodes.as(find(controls, "Search"), "Frame").Size.X.Scale):toBe(1)
			Verify.expect(Nodes.as(find(controls, "Sort"), "Frame").Size.X.Scale):toBe(1)
			Verify.expect(shelves.Size.X.Scale):toBe(1)
			Verify.expect(Nodes.as(find(shelves, "Count"), "TextLabel").Visible):toBe(false)
			model.shelf:set("saved")
			Verify.expect(Nodes.as(find(shelves, "Count"), "TextLabel").Visible):toBe(true)
			model.shelf:set("browse")
			local tall = Nodes.as(find(discover, "Games"), "ScrollingFrame")
			world.engine.environment.poke(tall, "AbsoluteWindowSize", types.Vector2.new(358, 420))
			tall.CanvasPosition = types.Vector2.new(0, 400)
			Verify.expect(header.Visible):toBe(true)
			Verify.expect(genres.Visible):toBe(true)
		end)
	end)

	case("opens from the entire catalog card while preserving preview save drag and native identity", function()
		withScreens(function(world)
			local discover, model, types = world.Discover, world.model, world.types
			world.engine.environment.poke(
				assert(find(discover, "Games")),
				"AbsoluteWindowSize",
				types.Vector2.new(820, 260)
			)
			for _ = 1, 4 do
				world.engine.heartbeat:Fire(1 / 60)
			end
			local item = model.catalog.items:peek()[1]
			local card = Nodes.as(find(discover, "Game_1"), "Frame")
			local body, preview = Nodes.as(find(card, "Body"), "TextButton"), Nodes.as(find(card, "Preview"), "Frame")
			local scene = assert(preview:FindFirstChildWhichIsA("ViewportFrame"))
			Verify.expect(card.ClassName):toBe("Frame")
			Verify.expect((card:GetAttribute("FacetBody"))):toBe("button")
			Verify.expect(body.ClassName):toBe("TextButton")
			Verify.expect(body.Selectable):toBe(true)
			Verify.expect(assert(preview.Parent).Name):toBe("Artwork")
			Verify.expect(preview.Size):toBe(types.UDim2.fromScale(1, 1))
			Verify.expect(preview.ClipsDescendants):toBe(true)
			Verify.expect(scene.Active):toBe(false)
			Verify.expect((find(card, "Open"))):toBe(nil)
			Verify.expect(Nodes.as(find(card, "Title"), "TextLabel").Text):toBe(item.title)
			Verify.expect(Nodes.as(find(card, "Caption"), "TextLabel").Text)
				:toBe(item.rating .. "  ·  " .. item.players)
			Verify.expect(find(preview, "LiveDot") ~= nil):toBe(true)
			Verify.expect((card:GetAttribute("FacetRevealed"))):toBe(false)
			engage(card)
			Verify.expect((card:GetAttribute("FacetRevealed"))):toBe(true)
			local save = Nodes.as(find(card, "Primary"), "TextButton")
			Verify.expect((save:GetAttribute("label"))):toBe("Save")
			local icon = assert(save:FindFirstChildWhichIsA("ImageLabel", true))
			local unsavedImage = icon.Image
			Nodes.fire(save.Activated)
			Verify.expect(model.saved:peek()["1"]):toBe(true)
			Verify.expect((save:GetAttribute("label"))):toBe("Saved")
			Verify.expect(icon.Image ~= unsavedImage):toBe(true)
			Verify.expect((model.selectedGame:peek())):toBe(nil)
			Nodes.fire(body.Activated)
			Verify.expect(assert(model.selectedGame:peek()).id):toBe("1")
			Verify.expect(find(world.target, "AlertModal") ~= nil):toBe(true)
			Nodes.fire(Nodes.as(find(world.target, "close"), "TextButton").Activated)
			model.catalog.items:update(function(items)
				local next = table.clone(items)
				next[1] = table.clone(next[1])
				next[1].title = "Afterlight revisited"
				return next
			end)
			Verify.expect((find(discover, "Game_1"))):toBe(card)
			Verify.expect((preview:FindFirstChildWhichIsA("ViewportFrame"))):toBe(scene)
			Verify.expect(Nodes.as(find(card, "Title"), "TextLabel").Text):toBe("Afterlight revisited")
			Nodes.fire(body.Activated)
			Verify.expect(assert(model.selectedGame:peek()).title):toBe("Afterlight revisited")
			local actions =
				Nodes.as(find(assert(find(assert(find(discover, "Header")), "Trailing")), "HeaderActions"), "Frame")
			local chrome, menu, profile =
				Nodes.as(find(actions, "Chrome"), "Frame"),
				Nodes.as(find(actions, "ActionsMenu"), "TextButton"),
				Nodes.as(find(actions, "Profile"), "TextButton")
			Verify.expect(chrome.LayoutOrder < menu.LayoutOrder and menu.LayoutOrder < profile.LayoutOrder):toBe(true)
			Verify.expect(chrome.Visible):toBe(true)
			Verify.expect(menu.Visible):toBe(false)
		end, { theme = theme.create(Facet, "Discover") })
	end)

	case("NVM-20 offers Share, Not interested and Report from each card and undoes a save or a hide", function()
		withScreens(function(world)
			local discover, model, types = world.Discover, world.model, world.types
			world.engine.environment.poke(
				assert(find(discover, "Games")),
				"AbsoluteWindowSize",
				types.Vector2.new(820, 260)
			)
			local card = engage(find(discover, "Game_3"))
			Nodes.fire(Nodes.as(find(card, "More"), "TextButton").Activated)
			local panel = Nodes.as(find(world.target, "MenuPanel"), "Frame")
			Verify.expect(find(panel, "Share") ~= nil):toBe(true)
			Verify.expect((Nodes.as(find(panel, "Report"), "TextButton"):GetAttribute("role"))):toBe("destructive")
			Nodes.fire(Nodes.as(find(panel, "Hide"), "TextButton").Activated)
			Verify.expect(model.hidden:peek()["3"]):toBe(true)
			for _, game in model.visibleGames:peek() do
				Verify.expect(game.id ~= "3"):toBe(true)
			end
			local toast = Nodes.as(find(discover, "DiscoverToast"), "Frame")
			Verify.expect(toast ~= nil):toBe(true)
			local snack = Nodes.as(find(world.target, "Snack"), "Frame")
			Verify.expect(Nodes.as(find(snack, "Message"), "TextLabel").Text):toBe("Terrarium is hidden")
			Nodes.fire(Nodes.as(find(snack, "Action"), "TextButton").Activated)
			Verify.expect(model.hidden:peek()["3"]):toBe(nil)
			Verify.expect((model.toasts.Discover:peek())):toBe(nil)
			saveCard((find(discover, "Game_2")))
			Verify.expect(model.saved:peek()["2"]):toBe(true)
			Verify.expect(Nodes.as(find(assert(find(world.target, "Snack")), "Message"), "TextLabel").Text)
				:toBe("Saved Circuit")
			Nodes.fire(Nodes.as(find(assert(find(world.target, "Snack")), "Action"), "TextButton").Activated)
			Verify.expect(model.saved:peek()["2"]):toBe(nil)
			local badge = Nodes.as(find(discover, "Saved+badge"), "Frame")
			Verify.expect(badge ~= nil):toBe(true)
			Verify.expect((find(badge, "CornerBadge"))):toBe(nil)
			model.toggleSaved("5")
			local seal = Nodes.as(find(badge, "CornerBadge"), "TextLabel")
			Verify.expect(seal ~= nil):toBe(true)
			Verify.expect(seal.Text):toBe("1")
		end)
	end)

	case("NVM-21 sets presence, schedules a session, types an exact angle and counts unread replies", function()
		withScreens(function(world)
			local model, types = world.model, world.types
			local profile = Nodes.as(find(world.Discover, "Profile"), "TextButton")
			Nodes.fire(profile.Activated)
			local card = Nodes.as(find(world.target, "PresenceCard"), "Frame")
			Verify.expect(card ~= nil):toBe(true)
			local dot = Nodes.as(find(card, "PresenceDot"), "TextLabel")
			Verify.expect((dot:GetAttribute("AccessibleLabel"))):toBe("Online")
			Verify.expect((profile:GetAttribute("AccessibleLabel"))):toBe("You, online")
			Nodes.fire(Nodes.as(find(assert(find(card, "Presence")), "away"), "TextButton").Activated)
			Verify.expect((model.presence:peek())):toBe("away")
			Verify.expect((find(world.target, "PresenceCard"))):toBe(nil)
			Verify.expect((profile:GetAttribute("AccessibleLabel"))):toBe("You, away")
			Verify.expect((Nodes.as(find(world.Chat, "Profile"), "TextButton"):GetAttribute("AccessibleLabel")))
				:toBe("You, away")
			local first = model.catalog.items:peek()[1]
			model.selectGame(first)
			local session = Nodes.as(find(world.target, "Session"), "Frame")
			Verify.expect((session:HasTag("facet-date-time-picker"))):toBe(true)
			local entry = Nodes.as(find(session, "Entry"), "TextBox")
			entry:CaptureFocus()
			entry.Text = "10/03/2030 7:30 PM"
			Nodes.fire(entry.FocusLost, true)
			local scheduled = model.sessions:peek()[first.id]
			Verify.expect(scheduled.year):toBe(2030)
			Verify.expect(scheduled.month):toBe(10)
			Verify.expect(scheduled.day):toBe(3)
			Verify.expect(scheduled.hour):toBe(19)
			Verify.expect(scheduled.minute):toBe(30)
			Verify.expect(
				string.find(
					Nodes.as(find(assert(find(session, "Message")), "Validation"), "TextLabel").Text,
					"10/03/2030",
					1,
					true
				) ~= nil
			):toBe(true)
			Nodes.fire(Nodes.as(find(world.target, "close"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(world.Avatar, "MotionRow"), "TextButton").Activated)
			local exact = Nodes.as(find(world.Avatar, "ExactAngle"), "Frame")
			Verify.expect(Nodes.as(find(exact, "Suffix"), "TextLabel").Text):toBe("°")
			local field = Nodes.as(find(exact, "Field"), "TextBox")
			field:CaptureFocus()
			field.Text = "90+45"
			Nodes.fire(field.FocusLost, true)
			Verify.expect((model.angle:peek())):toBe(135)
			model.angle:set(-30)
			Verify.expect(field.Text):toBe("-30")
			model.mode:set("Screen")
			model.selectedTab:set("Discover")
			model.chat.draft:set("What game should I play with friends?")
			model.chat.send()
			for _ = 1, 80 do
				model.step(0.1, false)
			end
			Verify.expect((model.chat.streaming:peek())):toBe(false)
			Verify.expect((model.chatUnread:peek())):toBe(1)
			model.selectedTab:set("Chat")
			Verify.expect((model.chatUnread:peek())):toBe(0)
			local _ = types
		end)
	end)

	case("NVM-22 contains a malformed pose in Avatar and restores the app on Try again", function()
		withScreens(function(world)
			local model = world.model
			Nodes.invoke(model.angle.set, model.angle, "15deg")
			local boundary = Nodes.as(find(world.Avatar, "AppBoundary"), "Frame")
			Verify.expect(boundary:GetAttribute("FacetError") ~= nil):toBe(true)
			Verify.expect((find(world.Avatar, "AvatarBody"))):toBe(nil)
			Verify.expect(Nodes.as(find(assert(find(world.Avatar, "AppFailure")), "FailureTitle"), "TextLabel").Text)
				:toBe("Avatar stopped")
			Verify.expect(find(world.Discover, "DiscoverBody") ~= nil):toBe(true)
			Verify.expect(find(world.Chat, "ChatBody") ~= nil):toBe(true)
			Verify.expect(find(world.Avatar, "Header") ~= nil):toBe(true)
			model.angle:set(30)
			Nodes.fire(Nodes.as(find(assert(find(world.Avatar, "AppFailure")), "Retry"), "TextButton").Activated)
			Verify.expect((boundary:GetAttribute("FacetError"))):toBe(nil)
			Verify.expect(find(world.Avatar, "AvatarBody") ~= nil):toBe(true)
			Verify.expect(find(world.Avatar, "LookRich") ~= nil):toBe(true)
		end, { onError = function() end })
	end)

	case("NVM-4 loads creator thumbnails with owned shimmer and stable native sparklines", function()
		local pending, canceled = {}, {}
		withScreens(function(world)
			local model = world.model
			local first, second = model.catalog.items:peek()[1], model.catalog.items:peek()[2]
			model.dark:set(false)
			model.dark:set(true)
			world.engine.environment.poke(
				assert(find(world.Discover, "Games")),
				"AbsoluteWindowSize",
				world.types.Vector2.new(850, 260)
			)
			Nodes.fire(
				Nodes.as(find(assert(find(world.Discover, "Game_" .. first.id)), "Body"), "TextButton").Activated
			)
			Verify.expect((Nodes.as(find(world.Discover, "GameDetail"), "Frame"):GetAttribute("FacetError"))):toBe(nil)
			Verify.expect(find(world.target, "AlertModal") ~= nil):toBe(true)
			Verify.expect((model.selectedGame:peek())):toBe(first)
			local trend = Nodes.as(find(assert(find(world.target, "TrendLine")), "Stroke"), "Path2D")
			Verify.expect(trend.ClassName):toBe("Path2D")
			Verify.expect((trend:HasTag("facet-path-accent"))):toBe(true)
			Verify.expect(#trend:GetControlPoints()):toBe(7)
			local arc = Nodes.as(find(assert(find(world.target, "RatingArc")), "Stroke"), "Path2D")
			Verify.expect((arc:HasTag("facet-path-secondary"))):toBe(true)
			model.dark:set(false)
			Verify.expect((find(assert(find(world.target, "TrendLine")), "Stroke"))):toBe(trend)
			local mark = Nodes.as(find(world.Chat, "AssistantMark"), "Path2D")
			Verify.expect(mark.Color3):toBe(world.types.Color3.fromRGB(91, 70, 140))
			Verify.expect(mark.Closed):toBe(true)
			Verify.expect(#mark:GetControlPoints()):toBe(8)
			model.dark:set(true)
			Verify.expect(mark.Color3):toBe(world.types.Color3.fromRGB(192, 172, 255))
			local image = Nodes.as(find(world.target, "CreatorAvatar"), "Frame")
			Verify.expect(find(image, "CreatorShimmer") ~= nil):toBe(true)
			pending[first.creatorImage](first.creatorImage)
			Verify.expect((find(image, "CreatorShimmer"))):toBe(nil)
			Verify.expect(Nodes.as(find(image, "Image"), "ImageLabel").Image):toBe(first.creatorImage)
			Verify.expect(
				#Nodes.as(find(assert(find(world.target, "TrendLine")), "Stroke"), "Path2D"):GetControlPoints()
			)
				:toBe(7)
			local point = Nodes.as(find(assert(find(world.target, "TrendLine")), "Stroke"), "Path2D")
				:GetControlPoints()[1].Position.Y.Scale
			model.selectGame(second)
			Verify.expect(canceled[first.creatorImage]):toBe(true)
			Verify.expect((Nodes.isDestroyed(image))):toBe(true)
			Verify.expect(
				Nodes.as(find(assert(find(world.target, "TrendLine")), "Stroke"), "Path2D")
					:GetControlPoints()[1].Position.Y.Scale ~= point
			):toBe(true)
			model.selectGame(first)
			Verify.expect(
				Nodes.as(find(assert(find(world.target, "TrendLine")), "Stroke"), "Path2D")
					:GetControlPoints()[1].Position.Y.Scale
			):toBe(point)
			Nodes.fire(Nodes.as(find(world.target, "AboutRating"), "TextButton").Activated)
			local panel = Nodes.as(find(world.target, "CalloutPanel"), "Frame")
			Verify.expect(find(panel, "RatingMeaning") ~= nil):toBe(true)
			Nodes.fire(Nodes.as(find(panel, "Dismiss"), "TextButton").Activated)
			Verify.expect((Nodes.isDestroyed(panel))):toBe(true)
			Verify.expect((find(world.target, "RatingMeaning"))):toBe(nil)
		end, {
			creatorImageLoader = function(source, resolve)
				pending[source] = resolve
				return function()
					canceled[source] = true
				end
			end,
		})
	end)

	case("NVM-5 supports native card drop saving and similar-game contextual saving", function()
		withScreens(function(world)
			local discover, model, types = world.Discover, world.model, world.types
			world.engine.environment.poke(
				assert(find(discover, "Games")),
				"AbsoluteWindowSize",
				types.Vector2.new(820, 260)
			)
			local shelves = Nodes.as(find(discover, "Shelves"), "Frame")
			world.engine.environment.poke(
				FixtureRoblox.assertInstance(shelves),
				"AbsolutePosition",
				types.Vector2.new(20, 80)
			)
			world.engine.environment.poke(
				FixtureRoblox.assertInstance(shelves),
				"AbsoluteSize",
				types.Vector2.new(600, 40)
			)
			nativeDrag.measure(shelves, world.engine.environment)
			local card = Nodes.as(find(discover, "Game_1"), "Frame")
			local body, preview = Nodes.as(find(card, "Body"), "TextButton"), Nodes.as(find(card, "Preview"), "Frame")
			local function dragTo(y: number)
				local mouse = world.engine.new("InputObject")
				mouse.UserInputType = types.Enum.UserInputType.MouseButton1
				mouse.Position = types.Vector3.new(60, 260, 0)
				nativeDrag.press(preview, mouse)
				nativeDrag.move(world.input, {
					UserInputType = types.Enum.UserInputType.MouseMovement,
					UserInputState = nil,
					Position = types.Vector3.new(50, y, 0),
				})
				nativeDrag.finish(world.input, {
					UserInputType = types.Enum.UserInputType.MouseButton1,
					UserInputState = types.Enum.UserInputState.End,
					Position = types.Vector3.new(50, y, 0),
				})
			end
			dragTo(95)
			Verify.expect(model.saved:peek()["1"]):toBe(true)

			dragTo(95)
			Verify.expect(model.saved:peek()["1"]):toBe(true)
			Verify.expect(#model.savedOrder:peek()):toBe(1)
			Nodes.fire(body.Activated)
			Nodes.fire(Nodes.as(find(assert(find(world.target, "DetailSection")), "similar"), "TextButton").Activated)
			local row = Nodes.as(find(world.target, "SimilarRow_7"), "Frame")
			Nodes.fire(row.TouchLongPress, {}, types.Enum.UserInputState.Begin)
			Nodes.fire(Nodes.as(find(world.target, "trailing:SaveSimilar"), "TextButton").Activated)
			Verify.expect(model.saved:peek()["7"]):toBe(true)
			Nodes.fire(Nodes.as(find(world.target, "Similar_7"), "TextButton").Activated)
			Verify.expect(assert(model.selectedGame:peek()).id):toBe("7")
			Verify.expect((model.detailTab:peek())):toBe("about")
		end)
	end)
end
