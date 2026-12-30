--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local modelModule = require("../examples/virtual_monitors/model")
	local screens = require("../examples/virtual_monitors/screens")
	local engineModule = require("./lib/native_engine")
	local withModel = require("./native_virtual_monitors_fixtures").withModel
	local find = require("./native_virtual_monitors_fixtures").find
	local saveCard = require("./native_virtual_monitors_fixtures").saveCard
	local rate = require("./native_virtual_monitors_fixtures").rate
	local withScreens = require("./native_virtual_monitors_fixtures").withScreens
	local case = Cases.harness(verifyHarness, "native_virtual_monitors::native virtual monitors::")

	case("mounts every app at the smoke viewports", function()
		for _, size in { { 389, 762 }, { 430, 932 }, { 1280, 720 } } do
			withScreens(function(world)
				world.model.mode:set("Screen")
				for _, name in screens.APPS do
					world.model.selectedTab:set(name)
					world.engine.heartbeat:Fire(1 / 60)
					Verify.expect(world.mounted[name].Parent):toBe(world.target)
					Verify.expect(#world.mounted[name]:GetDescendants() > 0):toBe(true)
				end
			end, { smokeSize = size })
		end
	end)

	case("retains overlapping flight tiles and bounds an endless scrolling world", function()
		withScreens(function(world)
			world.model.mode:set("Screen")
			world.model.selectedTab:set("Flap")
			local tiles = Nodes.as(find(world.Flap, "TileWorld"), "Frame")
			Verify.expect(tiles ~= nil):toBe(true)
			local retained = Nodes.as(find(tiles, "Tile_1_12"), "Frame")
			Nodes.fire(Nodes.as(find(world.Flap, "FlapTouch"), "TextButton").Activated)
			Verify.expect(world.model.flap.state:peek().phase):toBe("playing")
			world.model.step(0.05, true)
			Verify.expect((find(tiles, "Tile_1_12"))):toBe(retained)
			for column = 1, 1000 do
				local current = world.model.flap.state:peek()
				local state = table.clone(current)
				state.x = column * 32
				world.model.flap.state:set(state)
				Verify.expect(#tiles:GetChildren() <= 130):toBe(true)
			end
			Verify.expect(retained.Parent == nil):toBe(true)
			world.model.selectedTab:set("Chat")
			Verify.expect(world.model.flap.state:peek().phase):toBe("paused")
			local paused = world.model.flap.state:peek()
			world.model.flapPress()
			world.model.step(0.05, false)
			Verify.expect((world.model.flap.state:peek())):toBe(paused)
			world.model.selectedTab:set("Flap")
			world.model.flapPress()
			Verify.expect(world.model.flap.state:peek().phase):toBe("playing")
		end)
	end)

	case("preserves saved order notes ratings and settings across mode changes", function()
		withModel(function(model)
			model.toggleSaved("1")
			model.toggleSaved("2")
			model.setNote("1", "Play with friends")
			model.rate("1", 3)
			model.reorderSaved({ "2" }, 0)
			Verify.expect(model.savedGames:peek()[1].id):toBe("2")
			model.palette:set("iris")
			model.focus("Avatar")
			model.toggleMode()
			Verify.expect((model.mode:peek())):toBe("Screen")
			Verify.expect((model.selectedTab:peek())):toBe("Avatar")
			model.toggleMode()
			Verify.expect(model.notes:peek()["1"]):toBe("Play with friends")
			Verify.expect(model.ratings:peek()["1"]):toBe(3)
			Verify.expect((model.palette:peek())):toBe("iris")
			model.toggleSaved("2")
			Verify.expect(#model.savedGames:peek()):toBe(1)
			Verify.expect(model.savedGames:peek()[1].id):toBe("1")
		end)
	end)

	case("streams replies and preserves the conversation through presentation changes", function()
		withModel(function(model)
			model.prompt("What game should I play with friends?")
			Verify.expect((model.chat.send())):toBe(true)
			for _ = 1, 8 do
				model.step(0.1, false)
			end
			local messages = model.chat.messages:peek()
			Verify.expect(#messages):toBe(2)
			Verify.expect(#messages[2].content > 0):toBe(true)
			model.toggleMode()
			Verify.expect(#model.chat.messages:peek()):toBe(2)
			model.chat.stop()
			local content = model.chat.messages:peek()[2].content
			model.step(0.1, false)
			Verify.expect(model.chat.messages:peek()[2].content):toBe(content)
			model.chat.remove(messages[1].id)
			Verify.expect(#model.chat.messages:peek()):toBe(1)
			model.chat.clear()
			Verify.expect(#model.chat.messages:peek()):toBe(0)
		end)
	end)

	case("mounts the actual three screens and drives their controls through native events", function()
		local engine = engineModule.new()
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local target = engine.new("ScreenGui")
		local lifetime = Compose.createRootOwner(function()
			local model = modelModule.new(Compose)
			Compose.cleanup(model.dispose)
			local views = screens.create(
				Facet,
				runtime,
				{ model = model, types = engine.types, spatial = true, motionLevel = "none" }
			)
			local _, discovery = Nodes.mount(runtime, views.Discover, target, "Frame")
			local _, avatar = Nodes.mount(runtime, views.Avatar, target, "Frame")
			local _, chat = Nodes.mount(runtime, views.Chat, target, "Frame")
			Verify.expect(discovery.ClassName):toBe("Frame")
			Verify.expect(avatar.ClassName):toBe("Frame")
			Verify.expect(chat.ClassName):toBe("Frame")
			for _, surface in { discovery, avatar, chat } do
				Verify.expect((surface:HasTag("facet-surface"))):toBe(true)
				local title = Nodes.as(find(assert(find(surface, "Header")), "Title"), "TextLabel")
				Verify.expect((title:HasTag("facet-text"))):toBe(true)
				Verify.expect((title:HasTag("facet-type-heading"))):toBe(true)
			end
			Verify.expect(Nodes.as(find(assert(find(chat, "Header")), "Title"), "TextLabel").Text):toBe("Assistant")
			Nodes.fire(Nodes.as(find(discovery, "WakeMonitor"), "TextButton").Activated)
			Verify.expect(find(assert(find(discovery, "HeaderActions")), "Profile") ~= nil):toBe(true)
			Verify.expect(find(discovery, "SearchShortcut") ~= nil):toBe(true)
			local focusSearch = Nodes.as(find(discovery, "FocusSearch"), "InputAction")
			Verify.expect(focusSearch.ClassName):toBe("InputAction")
			local editor = Nodes.as(find(assert(find(discovery, "Search")), "Editor"), "TextBox")
			local focused = false
			editor.Focused:Connect(function()
				focused = true
			end)
			Nodes.fire(focusSearch.Released)
			Verify.expect(focused or editor:IsFocused()):toBe(true)
			editor:ReleaseFocus(false)
			Nodes.as(find(assert(find(discovery, "Search")), "Editor"), "TextBox"):CaptureFocus()
			Nodes.as(find(assert(find(discovery, "Search")), "Editor"), "TextBox").Text = "Circuit"
			Verify.expect((model.query:peek())):toBe("Circuit")
			local grid = Nodes.as(find(discovery, "Games"), "ScrollingFrame")
			engine.environment.poke(grid, "AbsoluteWindowSize", engine.types.Vector2.new(850, 260))
			Verify.expect(find(discovery, "Game_2") ~= nil):toBe(true)
			Verify.expect(
				(Nodes.as(find(assert(find(discovery, "Game_2")), "Body"), "TextButton"):HasTag("facet-panel"))
			)
				:toBe(true)
			Verify.expect(
				(Nodes.as(find(assert(find(discovery, "Game_2")), "Caption"), "TextLabel"):HasTag("facet-secondary"))
			)
				:toBe(true)
			saveCard((find(discovery, "Game_2")))
			Verify.expect(model.saved:peek()["2"]):toBe(true)
			Nodes.fire(Nodes.as(find(assert(find(discovery, "Game_2")), "Body"), "TextButton").Activated)
			Verify.expect(assert(model.selectedGame:peek()).id):toBe("2")
			Verify.expect(find(target, "GameDetails") ~= nil):toBe(true)
			local play = Nodes.as(find(target, "Play"), "Frame")
			Nodes.fire(Nodes.as(find(play, "Primary"), "TextButton").Activated)
			Verify.expect(assert(model.launch:peek()).id):toBe("2")
			Verify.expect(assert(model.launch:peek()).mode):toBe("Joining a public server")
			Verify.expect(Nodes.as(find(target, "LaunchStatus"), "TextLabel").Text)
				:toBe("Joining a public server… (simulated)")
			local steps = Nodes.as(find(target, "LaunchSteps"), "Frame")
			Verify.expect((steps:GetAttribute("FacetCurrent"))):toBe("find")
			for _ = 1, 10 do
				model.step(0.1, false)
			end
			Verify.expect((steps:GetAttribute("FacetCurrent"))):toBe("load")
			for _ = 1, 20 do
				model.step(0.1, false)
			end
			Verify.expect(Nodes.as(find(target, "LaunchStatus"), "TextLabel").Text):toBe("Joined (simulated)")
			local alternatives = Nodes.as(find(play, "Alternatives"), "TextButton")
			Nodes.fire(Nodes.as(alternatives:FindFirstChild("Trigger", true) or alternatives, "TextButton").Activated)
			local private
			for _, node in target:GetDescendants() do
				if node.Name == "Private" and node:IsA("GuiButton") then
					private = node
				end
			end
			Nodes.fire(Nodes.as(private, "TextButton").Activated)
			Verify.expect(assert(model.launch:peek()).mode):toBe("Starting a private server")
			rate(target, 3, engine)
			Verify.expect(model.ratings:peek()["2"]):toBe(3)
			Nodes.fire(Nodes.as(find(assert(find(target, "DetailSection")), "similar"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(target, "Similar_8"), "TextButton").Activated)
			Verify.expect(assert(model.selectedGame:peek()).id):toBe("8")
			Nodes.fire(Nodes.as(find(target, "close"), "TextButton").Activated)
			Verify.expect((model.selectedGame:peek())):toBe(nil)
			Nodes.fire(Nodes.as(find(discovery, "Saved"), "TextButton").Activated)
			local saved = Nodes.as(find(discovery, "SavedGames"), "Frame")
			engine.environment.poke(
				assert(find(saved, "Body")),
				"AbsoluteWindowSize",
				engine.types.Vector2.new(850, 260)
			)
			Verify.expect(find(assert(find(saved, "Header")), "genre") ~= nil):toBe(true)
			local note = Nodes.as(find(saved, "Note_2"), "TextBox")
			note:CaptureFocus()
			note.Text = "Try this weekend"
			Nodes.fire(note.FocusLost, true)
			Verify.expect(model.notes:peek()["2"]):toBe("Try this weekend")
			Nodes.fire(Nodes.as(find(avatar, "WakeMonitor"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(avatar, "MotionRow"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(avatar, "TurnRight"), "TextButton").Activated)
			Verify.expect((model.angle:peek())):toBe(15)
			Nodes.fire(Nodes.as(find(chat, "WakeMonitor"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(chat, "FindGame"), "TextButton").Activated)
			Verify.expect((model.chat.draft:peek())):toBe("What game should I play with friends?")
			Nodes.fire(Nodes.as(find(chat, "Send"), "TextButton").Activated)
			Verify.expect((model.chat.streaming:peek())):toBe(true)
		end, runtime.reactor)
		lifetime.dispose()
		Verify.expect(#target:GetChildren()):toBe(0)
		runtime:dispose()
	end)

	case("NVM-1 wakes monitors repeatedly without activating sleeping content", function()
		withScreens(function(world)
			local model, discover = world.model, world.Discover
			for _, name in { "Discover", "Chat", "Discover", "Avatar" } do
				local node = world.mounted[name]
				Verify.expect(Nodes.as(find(node, "WakeMonitor"), "TextButton").Visible):toBe(true)
				Verify.expect(
					Nodes.as(Nodes.as(find(node, "Page"), "Frame"):FindFirstChild("Content"), "Frame").Interactable
				)
					:toBe(false)
				Nodes.fire(Nodes.as(find(node, "WakeMonitor"), "TextButton").Activated)
				Verify.expect((model.focused:peek())):toBe(name)
				Verify.expect(Nodes.as(find(node, "Focus"), "TextButton").Text):toBe("All monitors")
				Verify.expect(
					Nodes.as(Nodes.as(find(node, "Page"), "Frame"):FindFirstChild("Content"), "Frame").Interactable
				)
					:toBe(true)
				Nodes.fire(Nodes.as(find(node, "Focus"), "TextButton").Activated)
				Verify.expect((model.focused:peek())):toBe("Overview")
				Verify.expect(Nodes.as(find(node, "Focus"), "TextButton").Text):toBe("Focus")
			end
			world.engine.environment.poke(
				assert(find(discover, "Games")),
				"AbsoluteWindowSize",
				world.types.Vector2.new(820, 260)
			)
			saveCard((find(discover, "Game_1")))
			Verify.expect((next(model.saved:peek()))):toBe(nil)
			Nodes.fire(Nodes.as(find(discover, "WakeMonitor"), "TextButton").Activated)
			Verify.expect((next(model.saved:peek()))):toBe(nil)
			saveCard((find(discover, "Game_1")))
			Verify.expect(model.saved:peek()["1"]):toBe(true)
			Verify.expect(assert(model.toasts.Discover:peek()).message):toBe("Saved Afterlight")
		end, { spatial = true })
	end)

	case("NVM-2 retains native avatar controls across narrow layouts and expands live HUD", function()
		withScreens(function(world)
			local avatar, model, types = world.Avatar, world.model, world.types
			Verify.expect((find(avatar, "Rotation"))):toBe(nil)
			Nodes.fire(Nodes.as(find(avatar, "MotionRow"), "TextButton").Activated)
			Verify.expect(model.avatarPath:peek()[1].id):toBe("motion")
			Verify.expect(Nodes.as(find(assert(find(avatar, "motion")), "Title"), "TextLabel").Text)
				:toBe("Motion & turning")
			local body, rotation =
				Nodes.as(find(avatar, "AvatarBody"), "Frame"), Nodes.as(find(avatar, "Rotation"), "Frame")
			local preview, settings =
				Nodes.as(find(avatar, "PreviewPanel"), "Frame"), Nodes.as(find(avatar, "AvatarSettings"), "Frame")
			for _, width in { 920, 760, 759, 393, 360, 320, 920 } do
				world.engine.environment.poke(body, "AbsoluteSize", types.Vector2.new(width, 610))
				Verify.expect((find(avatar, "Rotation"))):toBe(rotation)
				Verify.expect(Nodes.as(find(avatar, "SettingsPage"), "ScrollingFrame").ScrollingDirection)
					:toBe(types.Enum.ScrollingDirection.Y)
				Verify.expect(Nodes.as(find(avatar, "MotionPage"), "ScrollingFrame").ScrollingDirection)
					:toBe(types.Enum.ScrollingDirection.Y)
				Verify.expect(find(avatar, "LookRich") ~= nil):toBe(width >= 760)
				local flow = assert(body:FindFirstChildWhichIsA("UIListLayout"))
				Verify.expect(flow.Wraps):toBe(true)
				Verify.expect(flow.Padding.Offset):toBe(16)
				Verify.expect(flow.FillDirection):toBe(types.Enum.FillDirection.Horizontal)
				Verify.expect(preview.LayoutOrder < settings.LayoutOrder):toBe(true)
				if width >= 760 then
					local edge = preview.Size.X.Scale * width + preview.Size.X.Offset
					local span = settings.Size.X.Scale * width + settings.Size.X.Offset
					Verify.expect(math.abs(edge + 16 + span - width) < 0.001):toBe(true)
					Verify.expect(settings.Size.Y.Scale):toBe(1)
				else
					Verify.expect(preview.Size.X.Scale):toBe(1)
					Verify.expect(settings.Size.X.Scale):toBe(1)
					local stacked = preview.Size.Y.Offset + 16 + settings.Size.Y.Scale * 610 + settings.Size.Y.Offset
					Verify.expect(math.abs(stacked - 610) < 0.001):toBe(true)
				end
			end
			Verify.expect(settings.SelectionGroup):toBe(true)
			for _, behavior in
				{
					settings.SelectionBehaviorUp,
					settings.SelectionBehaviorDown,
					settings.SelectionBehaviorLeft,
					settings.SelectionBehaviorRight,
				}
			do
				Verify.expect(behavior):toBe(types.Enum.SelectionBehavior.Escape)
			end
			Verify.expect((settings:HasTag("facet-panel"))):toBe(true)
			Verify.expect((preview:HasTag("facet-panel"))):toBe(true)
			world.engine.environment.poke(body, "AbsoluteSize", types.Vector2.new(393, 610))
			model.palette:set("iris")
			model.hat:set(false)
			model.turnStep:set(45)
			model.autoSpin:set(2)
			model.angle:set(30)
			Verify.expect(Nodes.as(find(avatar, "ExpandLook"), "TextButton").Text):toBe("Iris")
			Verify.expect(Nodes.as(find(avatar, "ExpandRotation"), "TextButton").Text):toBe("30°")
			Verify.expect(Nodes.as(find(avatar, "ExpandSpin"), "TextButton").Text):toBe("Medium")
			Nodes.fire(Nodes.as(find(avatar, "ExpandLook"), "TextButton").Activated)
			Verify.expect((model.avatarSummary:peek())):toBe(true)
			Verify.expect(find(world.target, "SheetPanel") ~= nil):toBe(true)
			for id, expected in
				typed<<{ [string]: string }>>({
					Palette = "Iris",
					Hat = "Off",
					Rotation = "30°",
					TurnStep = "45°",
					AutoSpin = "Medium",
				})
			do
				Verify.expect(Nodes.as(find(assert(find(world.target, "Summary" .. id)), "Value"), "TextLabel").Text)
					:toBe(expected)
			end
			model.angle:set(45)
			Verify.expect(Nodes.as(find(assert(find(world.target, "SummaryRotation")), "Value"), "TextLabel").Text)
				:toBe("45°")
			model.avatarSummaryDetent:set("large")
			Nodes.fire(Nodes.as(find(world.target, "Done"), "TextButton").Activated)
			Verify.expect((model.avatarSummary:peek())):toBe(false)
			Nodes.fire(Nodes.as(find(assert(find(avatar, "motion")), "Back"), "TextButton").Activated)
			Verify.expect(#model.avatarPath:peek()):toBe(0)
			Nodes.fire(Nodes.as(find(avatar, "Summary"), "TextButton").Activated)
			Verify.expect((model.avatarSummaryDetent:peek())):toBe("large")
			Nodes.fire(Nodes.as(find(world.target, "Done"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(avatar, "MotionRow"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(avatar, "TurnRight"), "TextButton").Activated)
			Verify.expect((model.angle:peek())):toBe(90)
			Nodes.fire(Nodes.as(find(assert(find(avatar, "motion")), "Back"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(avatar, "Tips"), "TextButton").Activated)
			Verify.expect((model.avatarTipsExpanded:peek())):toBe(true)
			Verify.expect(find(world.target, "PreviewTips") ~= nil):toBe(true)
			Nodes.fire(Nodes.as(find(assert(find(world.target, "Expanded")), "Close"), "TextButton").Activated)
			Verify.expect((model.avatarTipsExpanded:peek())):toBe(false)
			Verify.expect((find(world.target, "PreviewTips"))):toBe(nil)
			Nodes.fire(Nodes.as(find(assert(find(avatar, "SettingsDisclosure")), "Header"), "TextButton").Activated)
			Verify.expect((model.avatarSettingsExpanded:peek())):toBe(false)
			Verify.expect((find(avatar, "AppearanceSettings"))):toBe(nil)
			Nodes.fire(Nodes.as(find(assert(find(avatar, "SettingsDisclosure")), "Header"), "TextButton").Activated)
			Verify.expect(find(avatar, "Hat") ~= nil):toBe(true)
			Nodes.fire(Nodes.as(find(avatar, "Reset"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(world.target, "reset"), "TextButton").Activated)
			Verify.expect((model.palette:peek())):toBe("sage")
			Verify.expect((model.hat:peek())):toBe(true)
			Verify.expect((model.angle:peek())):toBe(-15)
			Verify.expect((model.turnStep:peek())):toBe(45)
			Verify.expect(#model.avatarPath:peek()):toBe(0)
			Verify.expect(find(avatar, "MotionRow") ~= nil):toBe(true)
			Verify.expect((model.autoSpin:peek())):toBe(2)
		end)
	end)

	case("NVM-3 adapts chrome and featured content while keeping menu actions functional", function()
		withScreens(function(world)
			local discover, model, types = world.Discover, world.model, world.types
			local body = Nodes.as(find(discover, "DiscoverBody"), "Frame")
			world.engine.environment.poke(body, "AbsoluteSize", types.Vector2.new(1000, 800))
			local featured = Nodes.as(find(discover, "Featured"), "Frame")
			local pages = Nodes.as(find(featured, "Pages"), "ScrollingFrame")
			Verify.expect(pages.ClassName):toBe("ScrollingFrame")
			Verify.expect(pages.ScrollingDirection):toBe(types.Enum.ScrollingDirection.X)
			Verify.expect(find(featured, "FeaturedDescription") ~= nil):toBe(true)
			Verify.expect(find(featured, "FeaturedFacts") ~= nil):toBe(true)
			Nodes.fire(Nodes.as(find(assert(find(featured, "Indicators")), "2"), "TextButton").Activated)
			Verify.expect((model.featuredSelection:peek())):toBe("2")
			Nodes.fire(Nodes.as(find(featured, "ExploreFeatured_2"), "TextButton").Activated)
			Verify.expect(assert(model.selectedGame:peek()).id):toBe("2")
			Nodes.fire(Nodes.as(find(world.target, "close"), "TextButton").Activated)
			local search = Nodes.as(find(discover, "Search"), "Frame")
			world.engine.environment.poke(body, "AbsoluteSize", types.Vector2.new(390, 410))
			Verify.expect((find(discover, "Featured"))):toBe(nil)
			Verify.expect((find(discover, "Search"))):toBe(search)
			Verify.expect(search.Size.Y.Offset):toBe(44)
			Verify.expect(search.Size.X.Scale):toBe(1)
			local controls = Nodes.as(find(discover, "SearchControls"), "Frame")
			Verify.expect(assert(controls:FindFirstChildWhichIsA("UIListLayout")).Wraps):toBe(true)
			Verify.expect(controls.AutomaticSize):toBe(types.Enum.AutomaticSize.Y)
			Verify.expect(Nodes.as(find(controls, "Sort"), "Frame").Size.X.Scale):toBe(1)
			Verify.expect(Nodes.as(find(discover, "SearchShortcut"), "Frame").Visible):toBe(false)
			local genres = Nodes.as(find(discover, "Genres"), "ScrollingFrame")
			Verify.expect(genres.ClassName):toBe("ScrollingFrame")
			Verify.expect(genres.ScrollingDirection):toBe(types.Enum.ScrollingDirection.X)
			Verify.expect(genres.LayoutOrder > controls.LayoutOrder):toBe(true)
			Verify.expect((Nodes.as(find(genres, "Genre_all"), "TextButton"):GetAttribute("selected"))):toBe(true)
			Nodes.fire(Nodes.as(find(genres, "Genre_Racing"), "TextButton").Activated)
			Verify.expect((model.genre:peek())):toBe("Racing")
			Verify.expect((Nodes.as(find(genres, "Genre_Racing"), "TextButton"):GetAttribute("selected"))):toBe(true)
			Verify.expect((Nodes.as(find(genres, "Genre_all"), "TextButton"):GetAttribute("selected"))):toBe(false)
			Nodes.fire(Nodes.as(find(assert(find(discover, "Sort")), "Trigger"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(assert(find(world.target, "MenuPanel")), "rating"), "TextButton").Activated)
			Verify.expect((model.sort:peek())):toBe("rating")
			model.query:set("definitely absent")
			Verify.expect((Nodes.as(find(discover, "NoResults"), "Frame"):GetAttribute("NoticeSeverity"))):toBe("info")
			Verify.expect(Nodes.as(find(assert(find(discover, "NoResults")), "Title"), "TextLabel").Text)
				:toBe("No games match")
			Nodes.fire(Nodes.as(find(discover, "ClearFilters"), "TextButton").Activated)
			Verify.expect((find(discover, "NoResults"))):toBe(nil)
			Verify.expect((model.genre:peek())):toBe("all")
			Verify.expect((model.query:peek())):toBe("")
			local editor = Nodes.as(find(search, "Editor"), "TextBox")
			editor:CaptureFocus()
			editor.Text = "Circuit"
			Verify.expect(find(world.target, "MenuPanel") ~= nil):toBe(true)
			Nodes.fire(Nodes.as(find(assert(find(world.target, "MenuPanel")), "2"), "TextButton").Activated)
			Verify.expect(assert(model.selectedGame:peek()).id):toBe("2")
			Nodes.fire(Nodes.as(find(world.target, "close"), "TextButton").Activated)
			world.engine.environment.poke(discover, "AbsoluteSize", types.Vector2.new(393, 690))
			Verify.expect(Nodes.as(find(discover, "Chrome"), "Frame").Visible):toBe(false)
			local more = Nodes.as(find(discover, "ActionsMenu"), "TextButton")
			Verify.expect((more:GetAttribute("label"))):toBe("Menu")
			Verify.expect(find(more, "LeadingIcon") ~= nil):toBe(true)
			Nodes.fire(more.Activated)
			Nodes.fire(Nodes.as(find(assert(find(world.target, "MenuPanel")), "About"), "TextButton").Activated)
			local dialog = Nodes.as(find(world.target, "DialogModal"), "Frame")
			Verify.expect(dialog ~= nil):toBe(true)
			Verify.expect(find(dialog, "AboutScene") ~= nil):toBe(true)
			Verify.expect(
				string.find(Nodes.as(find(dialog, "AboutVersion"), "TextLabel").Text, "Facet 0.", 1, true) ~= nil
			)
				:toBe(true)
			Nodes.fire(Nodes.as(find(dialog, "done"), "TextButton").Activated)
			Verify.expect((find(world.target, "DialogModal"))):toBe(nil)
		end)
	end)
end
