--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local styleProperties = require("./lib/style_properties")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local nativeDrag = require("./lib/native_drag")

	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FrameConstructor = typeof(require("@repo/tools/typecheck/aliases").FrameConstructor)
	type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
	type Use = <T>(ReadOnlyValue<T>) -> T

	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local SharedTypes = require("../src/ui/types")
	local modelModule = require("../examples/virtual_monitors/model")
	local screens = require("../examples/virtual_monitors/screens")
	local theme = require("../examples/virtual_monitors/theme")
	local engineModule = require("./lib/native_engine")

	local function withModel(body)
		local root = Compose.createRootOwner(function()
			local model = modelModule.new(Compose)
			Compose.cleanup(model.dispose)
			body(model)
		end)
		root.dispose()
	end

	local find = Nodes.find

	local function rule(sheet: StyleSheet, selector: string)
		for _, node in sheet:GetChildren() do
			if node:IsA("StyleRule") and table.find(string.split(node.Selector, ", "), selector) ~= nil then
				return styleProperties(node)
			end
		end
		error("No rule: " .. selector)
	end

	local function engage(card: Instance?): Frame
		local frame = Nodes.as(card, "Frame")
		Nodes.fire(frame.MouseEnter)
		return frame
	end

	local function saveCard(source: Instance?)
		local card = engage(source)
		Nodes.fire(Nodes.as(find(card, "Primary"), "TextButton").Activated)
		Nodes.fire(card.MouseLeave)
	end

	local function rate(node: ScreenGui, value: number, engine: engineModule.Engine)
		local types = engine.types
		local control = Nodes.as(find(node, "Stars"), "TextButton")
		engine.environment.poke(control, "AbsolutePosition", types.Vector2.new(0, 0))
		engine.environment.poke(control, "AbsoluteSize", types.Vector2.new(220, 44))
		Nodes.fire(control.Activated, { Position = types.Vector3.new((value - 0.5) * 44, 20, 0) })
	end

	type World = {
		model: typeof(modelModule.new(Compose)),
		runtime: ComposeRuntime,
		engine: engineModule.Engine,
		target: ScreenGui,
		gui: GuiService,
		input: UserInputService,
		types: typeof(engineModule.types),
		views: typeof(screens.create(Facet, nil :: never, nil :: never)),
		stops: { [string]: () -> () },
		mounted: { [string]: Frame },
		Discover: Frame,
		Avatar: Frame,
		Chat: Frame,
		Flap: Frame,
	}
	type ScreenOptions = { read smokeSize: { number }?, read [string]: unknown }

	local function withScreens(body: (World) -> (), options: ScreenOptions?)
		local engine = engineModule.new()
		local hapticCapture = engine.environment.onCreate(function(effect)
			if effect:IsA("HapticEffect") then
				for _, method in { "Play", "Stop" } do
					engine.environment.fakeOn(effect, method, function() end)
				end
			end
		end)
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local target = engine.new("ScreenGui")
		local gui, input = engine.new("GuiService"), engine.new("UserInputService")
		local size = if options then options.smokeSize else nil
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		engine.environment.fakeOn(input, "IsKeyDown", function()
			return false
		end)
		local lifetime = Compose.createRootOwner(function()
			Compose.cleanup(function()
				hapticCapture:Disconnect()
			end)
			local model = modelModule.new(Compose)
			Compose.cleanup(model.dispose)
			local services: SharedTypes.Services = { GuiService = gui, UserInputService = input }
			local config: modelModule.Actions = {
				model = model,
				types = engine.types,
				services = services,
				motionLevel = "none",
			}
			if size then
				local workspace, camera = engine.new("Workspace"), engine.new("Camera")
				engine.environment.poke(camera, "ViewportSize", engine.types.Vector2.new(size[1], size[2]))
				workspace.CurrentCamera = camera
				services.Workspace = workspace
			end
			Nodes.merge(config, options)
			local views = screens.create(Facet, runtime, config)
			local stops: { [string]: () -> () } = {}
			local mounted: { [string]: Frame } = {}
			for _, name in screens.APPS do
				local stop, node = Nodes.mount(runtime, views[name], target, "Frame")
				mounted[name] = node
				stops[name] = stop
			end
			body({
				model = model,
				runtime = runtime,
				engine = engine,
				target = target,
				gui = gui,
				input = input,
				types = engine.types,
				views = views,
				stops = stops,
				mounted = mounted,
				Discover = mounted.Discover,
				Avatar = mounted.Avatar,
				Chat = mounted.Chat,
				Flap = mounted.Flap,
			})
		end, runtime.reactor)
		lifetime.dispose()
		Verify.expect(#target:GetChildren()):toBe(0)
		runtime:dispose()
	end

	verifyHarness:suite("native virtual monitors", function()
		verifyHarness:case("mounts every app at the smoke viewports", {
			id = "native_virtual_monitors::native virtual monitors::mounts every app at the smoke viewports",
			run = function()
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
			end,
		})

		verifyHarness:case("retains overlapping flight tiles and bounds an endless scrolling world", {
			id = "native_virtual_monitors::native virtual monitors::retains overlapping flight tiles and bounds an endless scrolling world",
			run = function()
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
			end,
		})

		verifyHarness:case("preserves saved order notes ratings and settings across mode changes", {
			id = "native_virtual_monitors::native virtual monitors::preserves saved order notes ratings and settings across mode changes",
			run = function()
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
			end,
		})

		verifyHarness:case("streams replies and preserves the conversation through presentation changes", {
			id = "native_virtual_monitors::native virtual monitors::streams replies and preserves the conversation through presentation changes",
			run = function()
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
			end,
		})

		verifyHarness:case("mounts the actual three screens and drives their controls through native events", {
			id = "native_virtual_monitors::native virtual monitors::mounts the actual three screens and drives their controls through native events",
			run = function()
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
					Verify.expect(Nodes.as(find(assert(find(chat, "Header")), "Title"), "TextLabel").Text)
						:toBe("Assistant")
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
						(
							Nodes.as(find(assert(find(discovery, "Game_2")), "Caption"), "TextLabel")
								:HasTag("facet-secondary")
						)
					):toBe(true)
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
					Nodes.fire(
						Nodes.as(alternatives:FindFirstChild("Trigger", true) or alternatives, "TextButton").Activated
					)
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
			end,
		})
		verifyHarness:case("NVM-1 wakes monitors repeatedly without activating sleeping content", {
			id = "native_virtual_monitors::native virtual monitors::NVM-1 wakes monitors repeatedly without activating sleeping content",
			run = function()
				withScreens(function(world)
					local model, discover, avatar, chat = world.model, world.Discover, world.Avatar, world.Chat
					for _, name in { "Discover", "Chat", "Discover", "Avatar" } do
						local node = world.mounted[name]
						Verify.expect(Nodes.as(find(node, "WakeMonitor"), "TextButton").Visible):toBe(true)
						Verify.expect(
							Nodes.as(Nodes.as(find(node, "Page"), "Frame"):FindFirstChild("Content"), "Frame").Interactable
						):toBe(false)
						Nodes.fire(Nodes.as(find(node, "WakeMonitor"), "TextButton").Activated)
						Verify.expect((model.focused:peek())):toBe(name)
						Verify.expect(Nodes.as(find(node, "Focus"), "TextButton").Text):toBe("All monitors")
						Verify.expect(
							Nodes.as(Nodes.as(find(node, "Page"), "Frame"):FindFirstChild("Content"), "Frame").Interactable
						):toBe(true)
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
			end,
		})

		verifyHarness:case("NVM-2 retains native avatar controls across narrow layouts and expands live HUD", {
			id = "native_virtual_monitors::native virtual monitors::NVM-2 retains native avatar controls across narrow layouts and expands live HUD",
			run = function()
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
						Nodes.as(find(avatar, "PreviewPanel"), "Frame"),
						Nodes.as(find(avatar, "AvatarSettings"), "Frame")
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
							local stacked = preview.Size.Y.Offset
								+ 16
								+ settings.Size.Y.Scale * 610
								+ settings.Size.Y.Offset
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
						{ Palette = "Iris", Hat = "Off", Rotation = "30°", TurnStep = "45°", AutoSpin = "Medium" } :: { [string]: string }
					do
						Verify.expect(
							Nodes.as(find(assert(find(world.target, "Summary" .. id)), "Value"), "TextLabel").Text
						)
							:toBe(expected)
					end
					model.angle:set(45)
					Verify.expect(
						Nodes.as(find(assert(find(world.target, "SummaryRotation")), "Value"), "TextLabel").Text
					)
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
					Nodes.fire(
						Nodes.as(find(assert(find(avatar, "SettingsDisclosure")), "Header"), "TextButton").Activated
					)
					Verify.expect((model.avatarSettingsExpanded:peek())):toBe(false)
					Verify.expect((find(avatar, "AppearanceSettings"))):toBe(nil)
					Nodes.fire(
						Nodes.as(find(assert(find(avatar, "SettingsDisclosure")), "Header"), "TextButton").Activated
					)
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
			end,
		})

		verifyHarness:case("NVM-3 adapts chrome and featured content while keeping menu actions functional", {
			id = "native_virtual_monitors::native virtual monitors::NVM-3 adapts chrome and featured content while keeping menu actions functional",
			run = function()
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
					Verify.expect((Nodes.as(find(genres, "Genre_all"), "TextButton"):GetAttribute("selected")))
						:toBe(true)
					Nodes.fire(Nodes.as(find(genres, "Genre_Racing"), "TextButton").Activated)
					Verify.expect((model.genre:peek())):toBe("Racing")
					Verify.expect((Nodes.as(find(genres, "Genre_Racing"), "TextButton"):GetAttribute("selected")))
						:toBe(true)
					Verify.expect((Nodes.as(find(genres, "Genre_all"), "TextButton"):GetAttribute("selected")))
						:toBe(false)
					Nodes.fire(Nodes.as(find(assert(find(discover, "Sort")), "Trigger"), "TextButton").Activated)
					Nodes.fire(
						Nodes.as(find(assert(find(world.target, "MenuPanel")), "rating"), "TextButton").Activated
					)
					Verify.expect((model.sort:peek())):toBe("rating")
					model.query:set("definitely absent")
					Verify.expect((Nodes.as(find(discover, "NoResults"), "Frame"):GetAttribute("NoticeSeverity")))
						:toBe("info")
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
						string.find(Nodes.as(find(dialog, "AboutVersion"), "TextLabel").Text, "Facet 0.", 1, true)
							~= nil
					)
						:toBe(true)
					Nodes.fire(Nodes.as(find(dialog, "done"), "TextButton").Activated)
					Verify.expect((find(world.target, "DialogModal"))):toBe(nil)
				end)
			end,
		})

		verifyHarness:case(
			"NVM-23 gives a short screen one toolbar row and collapses the header while the grid scrolls",
			{
				id = "native_virtual_monitors::native virtual monitors::NVM-23 gives a short screen one toolbar row and collapses the header while the grid scrolls",
				run = function()
					withScreens(function(world)
						local discover, model, types = world.Discover, world.model, world.types
						local body = Nodes.as(find(discover, "DiscoverBody"), "Frame")
						local header, genres =
							Nodes.as(find(discover, "Header"), "Frame"),
							Nodes.as(find(discover, "Genres"), "ScrollingFrame")
						local controls, shelves =
							Nodes.as(find(discover, "SearchControls"), "Frame"),
							Nodes.as(find(discover, "Shelves"), "Frame")
						Verify.expect(shelves.Parent):toBe(controls)
						world.engine.environment.poke(discover, "AbsoluteSize", types.Vector2.new(574, 369))
						world.engine.environment.poke(body, "AbsoluteSize", types.Vector2.new(542, 300))
						Verify.expect(Nodes.as(find(controls, "Search"), "Frame").Size.X.Scale):toBe(0)
						Verify.expect(Nodes.as(find(controls, "Sort"), "Frame").Size)
							:toBe(types.UDim2.fromOffset(150, 44))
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
				end,
			}
		)

		verifyHarness:case(
			"opens from the entire catalog card while preserving preview save drag and native identity",
			{
				id = "native_virtual_monitors::native virtual monitors::opens from the entire catalog card while preserving preview save drag and native identity",
				run = function()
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
						local body, preview =
							Nodes.as(find(card, "Body"), "TextButton"), Nodes.as(find(card, "Preview"), "Frame")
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
						local actions = Nodes.as(
							find(assert(find(assert(find(discover, "Header")), "Trailing")), "HeaderActions"),
							"Frame"
						)
						local chrome, menu, profile =
							Nodes.as(find(actions, "Chrome"), "Frame"),
							Nodes.as(find(actions, "ActionsMenu"), "TextButton"),
							Nodes.as(find(actions, "Profile"), "TextButton")
						Verify.expect(chrome.LayoutOrder < menu.LayoutOrder and menu.LayoutOrder < profile.LayoutOrder)
							:toBe(true)
						Verify.expect(chrome.Visible):toBe(true)
						Verify.expect(menu.Visible):toBe(false)
					end, { theme = theme.create(Facet, "Discover") })
				end,
			}
		)

		verifyHarness:case(
			"NVM-20 offers Share, Not interested and Report from each card and undoes a save or a hide",
			{
				id = "native_virtual_monitors::native virtual monitors::NVM-20 offers Share, Not interested and Report from each card and undoes a save or a hide",
				run = function()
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
						Verify.expect((Nodes.as(find(panel, "Report"), "TextButton"):GetAttribute("role")))
							:toBe("destructive")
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
						Nodes.fire(
							Nodes.as(find(assert(find(world.target, "Snack")), "Action"), "TextButton").Activated
						)
						Verify.expect(model.saved:peek()["2"]):toBe(nil)
						local badge = Nodes.as(find(discover, "Saved+badge"), "Frame")
						Verify.expect(badge ~= nil):toBe(true)
						Verify.expect((find(badge, "CornerBadge"))):toBe(nil)
						model.toggleSaved("5")
						local seal = Nodes.as(find(badge, "CornerBadge"), "TextLabel")
						Verify.expect(seal ~= nil):toBe(true)
						Verify.expect(seal.Text):toBe("1")
					end)
				end,
			}
		)

		verifyHarness:case(
			"NVM-21 sets presence, schedules a session, types an exact angle and counts unread replies",
			{
				id = "native_virtual_monitors::native virtual monitors::NVM-21 sets presence, schedules a session, types an exact angle and counts unread replies",
				run = function()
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
						Verify.expect(
							(Nodes.as(find(world.Chat, "Profile"), "TextButton"):GetAttribute("AccessibleLabel"))
						)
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
				end,
			}
		)

		verifyHarness:case("NVM-22 contains a malformed pose in Avatar and restores the app on Try again", {
			id = "native_virtual_monitors::native virtual monitors::NVM-22 contains a malformed pose in Avatar and restores the app on Try again",
			run = function()
				withScreens(function(world)
					local model = world.model
					model.angle:set("15deg" :: never)
					local boundary = Nodes.as(find(world.Avatar, "AppBoundary"), "Frame")
					Verify.expect(boundary:GetAttribute("FacetError") ~= nil):toBe(true)
					Verify.expect((find(world.Avatar, "AvatarBody"))):toBe(nil)
					Verify.expect(
						Nodes.as(find(assert(find(world.Avatar, "AppFailure")), "FailureTitle"), "TextLabel").Text
					)
						:toBe("Avatar stopped")
					Verify.expect(find(world.Discover, "DiscoverBody") ~= nil):toBe(true)
					Verify.expect(find(world.Chat, "ChatBody") ~= nil):toBe(true)
					Verify.expect(find(world.Avatar, "Header") ~= nil):toBe(true)
					model.angle:set(30)
					Nodes.fire(
						Nodes.as(find(assert(find(world.Avatar, "AppFailure")), "Retry"), "TextButton").Activated
					)
					Verify.expect((boundary:GetAttribute("FacetError"))):toBe(nil)
					Verify.expect(find(world.Avatar, "AvatarBody") ~= nil):toBe(true)
					Verify.expect(find(world.Avatar, "LookRich") ~= nil):toBe(true)
				end, { onError = function() end })
			end,
		})

		verifyHarness:case("NVM-4 loads creator thumbnails with owned shimmer and stable native sparklines", {
			id = "native_virtual_monitors::native virtual monitors::NVM-4 loads creator thumbnails with owned shimmer and stable native sparklines",
			run = function()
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
					Verify.expect((Nodes.as(find(world.Discover, "GameDetail"), "Frame"):GetAttribute("FacetError")))
						:toBe(nil)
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
			end,
		})

		verifyHarness:case("NVM-5 supports native card drop saving and similar-game contextual saving", {
			id = "native_virtual_monitors::native virtual monitors::NVM-5 supports native card drop saving and similar-game contextual saving",
			run = function()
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
					local body, preview =
						Nodes.as(find(card, "Body"), "TextButton"), Nodes.as(find(card, "Preview"), "Frame")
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
					Nodes.fire(
						Nodes.as(find(assert(find(world.target, "DetailSection")), "similar"), "TextButton").Activated
					)
					local row = Nodes.as(find(world.target, "SimilarRow_7"), "Frame")
					Nodes.fire(row.TouchLongPress, {}, types.Enum.UserInputState.Begin)
					Nodes.fire(Nodes.as(find(world.target, "trailing:SaveSimilar"), "TextButton").Activated)
					Verify.expect(model.saved:peek()["7"]):toBe(true)
					Nodes.fire(Nodes.as(find(world.target, "Similar_7"), "TextButton").Activated)
					Verify.expect(assert(model.selectedGame:peek()).id):toBe("7")
					Verify.expect((model.detailTab:peek())):toBe("about")
				end)
			end,
		})

		verifyHarness:case("opens a card on a tap while a drag of its preview or a canceled drag never opens it", {
			id = "native_virtual_monitors::native virtual monitors::opens a card on a tap while a drag of its preview or a canceled drag never opens it",
			run = function()
				withScreens(function(world)
					local types, model, input = world.types, world.model, world.input
					world.engine.environment.poke(
						assert(find(world.Discover, "Games")),
						"AbsoluteWindowSize",
						types.Vector2.new(820, 260)
					)
					local shelves = Nodes.as(find(world.Discover, "Shelves"), "Frame")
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
					local card = Nodes.as(find(world.Discover, "Game_1"), "Frame")
					local body, preview =
						Nodes.as(find(card, "Body"), "TextButton"), Nodes.as(find(card, "Preview"), "Frame")
					local opened, selectGame = 0, model.selectGame
					model.selectGame = function(item)
						opened += 1
						selectGame(item)
					end
					local function press()
						local mouse = world.engine.new("InputObject")
						mouse.UserInputType = types.Enum.UserInputType.MouseButton1
						mouse.UserInputState = types.Enum.UserInputState.Begin
						mouse.Position = types.Vector3.new(60, 260, 0)
						nativeDrag.press(preview, mouse)
						return mouse
					end
					local function move(y: number)
						nativeDrag.move(input, {
							UserInputType = types.Enum.UserInputType.MouseMovement,
							UserInputState = nil,
							Position = types.Vector3.new(50, y, 0),
						})
					end
					local function release(mouse: InputObject, y: number, state: Enum.UserInputState?)
						mouse.UserInputState = state or types.Enum.UserInputState.End
						mouse.Position = types.Vector3.new(50, y, 0)
						nativeDrag.finish(input, mouse)
					end
					local click = Nodes.as(press(), "InputObject")
					release(click, 262)
					Nodes.fire(body.Activated, click)
					Verify.expect(opened):toBe(1)
					Nodes.fire(Nodes.as(find(world.target, "close"), "TextButton").Activated)
					local dragged = press()
					move(300)
					release(dragged, 300)
					Nodes.fire(body.Activated, dragged)
					Verify.expect(opened):toBe(1)
					Verify.expect(model.saved:peek()["1"]):toBe(nil)
					local saved = press()
					move(95)
					release(saved, 95)
					Nodes.fire(body.Activated, saved)
					Verify.expect(opened):toBe(1)
					Verify.expect(model.saved:peek()["1"]):toBe(true)
					model.toggleSaved("1")
					local canceled = press()
					move(95)
					release(canceled, 95, types.Enum.UserInputState.Cancel)
					Nodes.fire(body.Activated, canceled)
					Verify.expect(opened):toBe(1)
					Verify.expect(model.saved:peek()["1"]):toBe(nil)
					local blurred = press()
					move(95)
					Nodes.fire(input.WindowFocusReleased)
					release(blurred, 95)
					Verify.expect(model.saved:peek()["1"]):toBe(nil)
					Verify.expect((find(world.target, "DragGhost"))):toBe(nil)
					Nodes.fire(body.Activated)
					Verify.expect(opened):toBe(2)
				end)
			end,
		})

		verifyHarness:case(
			"keeps touch scrolling available until the native long press and saves only the held contact on release",
			{
				id = "native_virtual_monitors::native virtual monitors::keeps touch scrolling available until the native long press and saves only the held contact on release",
				run = function()
					withScreens(function(world)
						local types, model, input = world.types, world.model, world.input
						local states = types.Enum.UserInputState
						local games = Nodes.as(find(world.Discover, "Games"), "ScrollingFrame")
						world.engine.environment.poke(games, "AbsoluteWindowSize", types.Vector2.new(820, 260))
						games.ScrollingEnabled = true
						local shelves = Nodes.as(find(world.Discover, "Shelves"), "Frame")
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
						local card = Nodes.as(find(world.Discover, "Game_1"), "Frame")
						local body, preview =
							Nodes.as(find(card, "Body"), "TextButton"), Nodes.as(find(card, "Preview"), "Frame")
						local scroller = assert(preview:FindFirstAncestorWhichIsA("ScrollingFrame"))
						local function contact()
							local value = world.engine.new("InputObject")
							value.UserInputType = types.Enum.UserInputType.Touch
							value.UserInputState = states.Begin
							value.Position = types.Vector3.new(60, 260, 0)
							nativeDrag.press(preview, value)
							return value
						end
						local function hold(value: InputObject)
							Nodes.fire(preview.TouchLongPress, { types.Vector2.new(60, 260) }, states.Begin)
							Verify.expect(scroller.ScrollingEnabled):toBe(false)
						end
						local function release(value: InputObject, state: Enum.UserInputState?)
							value.UserInputState = state or states.End
							nativeDrag.finish(input, value)
						end
						local flick = Nodes.as(contact(), "InputObject")
						flick.Position = types.Vector3.new(50, 95, 0)
						nativeDrag.move(input, flick)
						Verify.expect(scroller.ScrollingEnabled):toBe(true)
						release(flick)
						Verify.expect(model.saved:peek()["1"]):toBe(nil)
						local held = Nodes.as(contact(), "InputObject")
						hold(held)
						held.Position = types.Vector3.new(50, 95, 0)
						nativeDrag.move(input, held)
						local other = world.engine.new("InputObject")
						other.UserInputType = types.Enum.UserInputType.Touch
						other.Position = types.Vector3.new(50, 95, 0)
						release(other)
						Verify.expect(scroller.ScrollingEnabled):toBe(false)
						Verify.expect(model.saved:peek()["1"]):toBe(nil)
						release(held)
						Verify.expect(scroller.ScrollingEnabled):toBe(true)
						Verify.expect(model.saved:peek()["1"]):toBe(true)
						Nodes.fire(body.Activated, held)
						Verify.expect((model.selectedGame:peek())):toBe(nil)
						model.toggleSaved("1")
						local canceled = Nodes.as(contact(), "InputObject")
						hold(canceled)
						canceled.Position = types.Vector3.new(50, 95, 0)
						release(canceled, states.Cancel)
						Verify.expect(scroller.ScrollingEnabled):toBe(true)
						Verify.expect(model.saved:peek()["1"]):toBe(nil)
						local blurred = Nodes.as(contact(), "InputObject")
						hold(blurred)
						Nodes.fire(input.WindowFocusReleased)
						Verify.expect(scroller.ScrollingEnabled):toBe(true)
						scroller.ScrollingEnabled = false
						local locked = Nodes.as(contact(), "InputObject")
						Nodes.fire(preview.TouchLongPress, { types.Vector2.new(60, 260) }, states.Begin)
						release(locked, states.Cancel)
						Verify.expect(scroller.ScrollingEnabled):toBe(false)
						scroller.ScrollingEnabled = true
						local departing = Nodes.as(contact(), "InputObject")
						hold(departing)
						world.stops.Discover()
						Verify.expect(scroller.ScrollingEnabled):toBe(true)
					end)
				end,
			}
		)

		verifyHarness:case("NVM-6 keeps quick palette shared and adapts its button ring to a phone list", {
			id = "native_virtual_monitors::native virtual monitors::NVM-6 keeps quick palette shared and adapts its button ring to a phone list",
			run = function()
				withScreens(function(world)
					Nodes.fire(
						Nodes.as(find(assert(find(world.Avatar, "QuickPalette")), "Launcher"), "TextButton").Activated
					)
					local modal = Nodes.as(find(world.target, "Modal"), "Frame")
					world.engine.environment.poke(modal, "AbsoluteSize", world.types.Vector2.new(920, 640))
					local panel = Nodes.as(find(world.target, "RadialPanel"), "ScrollingFrame")
					Verify.expect(Nodes.as(find(assert(find(panel, "Sector-iris")), "Paint"), "Frame").Visible)
						:toBe(false)
					Verify.expect(Nodes.as(find(panel, "iris"), "TextButton").ClassName):toBe("TextButton")
					world.engine.environment.poke(modal, "AbsoluteSize", world.types.Vector2.new(320, 420))
					Verify.expect(panel.ClassName):toBe("ScrollingFrame")
					Nodes.fire(Nodes.as(find(panel, "iris"), "TextButton").Activated)
					Verify.expect((world.model.palette:peek())):toBe("iris")
					Verify.expect(
						Nodes.as(find(world.Avatar, "LookRich"), "TextLabel").Text:find("Iris", 1, true) ~= nil
					)
						:toBe(true)
				end)
			end,
		})

		verifyHarness:case("NVM-Avatar restores the shared preset ladder slider increment and zeroable spin control", {
			id = "native_virtual_monitors::native virtual monitors::NVM-Avatar restores the shared preset ladder slider increment and zeroable spin control",
			run = function()
				withScreens(function(world)
					local model, avatar = world.model, world.Avatar
					local stop, other = Nodes.mount(world.runtime, world.views.Avatar, world.target, "Frame")
					Nodes.fire(
						Nodes.as(find(assert(find(avatar, "SettingsDisclosure")), "Header"), "TextButton").Activated
					)
					Verify.expect((find(other, "AppearanceSettings"))):toBe(nil)
					Nodes.fire(
						Nodes.as(find(assert(find(other, "SettingsDisclosure")), "Header"), "TextButton").Activated
					)
					Verify.expect(find(avatar, "AppearanceSettings") ~= nil):toBe(true)
					Nodes.fire(Nodes.as(find(avatar, "MotionRow"), "TextButton").Activated)
					Verify.expect(find(other, "TurnStep") ~= nil):toBe(true)
					local stepper = Nodes.as(find(avatar, "TurnStep"), "Frame")
					Nodes.fire(Nodes.as(find(stepper, "Increase"), "TextButton").Activated)
					Verify.expect((model.turnStep:peek())):toBe(45)
					Nodes.fire(Nodes.as(find(stepper, "Increase"), "TextButton").Activated)
					Verify.expect((model.turnStep:peek())):toBe(90)
					Nodes.fire(Nodes.as(find(stepper, "Decrease"), "TextButton").Activated)
					Verify.expect((model.turnStep:peek())):toBe(45)
					model.angle:set(0)
					world.gui.SelectedObject = Nodes.as(find(avatar, "Rotation"), "Frame")
					Nodes.fire(
						Nodes.as(
							Nodes.as(find(world.target, "FacetIncrease"), "InputContext"):FindFirstChild("Increase"),
							"InputAction"
						).Pressed
					)
					Verify.expect((model.angle:peek())):toBe(45)
					model.turnStep:set(15)
					Nodes.fire(
						Nodes.as(
							Nodes.as(find(world.target, "FacetIncrease"), "InputContext"):FindFirstChild("Increase"),
							"InputAction"
						).Pressed
					)
					Verify.expect((model.angle:peek())):toBe(60)
					model.autoSpin:set(3)
					local levels = Nodes.as(find(avatar, "AutoSpin"), "TextButton")
					Verify.expect(levels.ClassName):toBe("TextButton")
					Verify.expect(find(levels, "Level3") ~= nil):toBe(true)
					world.gui.SelectedObject = levels
					for expected = 2, 0, -1 do
						Nodes.fire(
							Nodes.as(
								Nodes.as(find(world.target, "FacetDecrease"), "InputContext"):FindFirstChild("Decrease"),
								"InputAction"
							).Pressed
						)
						Verify.expect((model.autoSpin:peek())):toBe(expected)
					end
					stop()
				end)
			end,
		})

		verifyHarness:case("NVM-7 contains failed stage content and keeps detail controls usable", {
			id = "native_virtual_monitors::native virtual monitors::NVM-7 contains failed stage content and keeps detail controls usable",
			run = function()
				withScreens(function(world)
					world.model.selectGame(world.model.catalog.items:peek()[1])
					Verify.expect(Nodes.as(find(world.target, "DetailSceneUnavailable"), "TextLabel").Text)
						:toBe("Preview unavailable")
					rate(world.target, 2, world.engine)
					Verify.expect(world.model.ratings:peek()["1"]):toBe(2)
					Nodes.fire(Nodes.as(find(world.target, "close"), "TextButton").Activated)
					Verify.expect((world.model.selectedGame:peek())):toBe(nil)
				end, {
					gameContent = function()
						return function()
							error("preview fixture")
						end
					end,
				})
			end,
		})

		verifyHarness:case("NVM-8 conversation menus stream progress and expose destructive touch actions", {
			id = "native_virtual_monitors::native virtual monitors::NVM-8 conversation menus stream progress and expose destructive touch actions",
			run = function()
				withScreens(function(world)
					local chat, model = world.Chat, world.model
					Nodes.fire(Nodes.as(find(chat, "ConversationMenu"), "TextButton").Activated)
					Nodes.fire(
						Nodes.as(find(assert(find(world.target, "MenuPanel")), "Suggest"), "TextButton").Activated
					)
					Nodes.fire(
						Nodes.as(find(assert(find(world.target, "MenuPanel")), "FindGame"), "TextButton").Activated
					)
					Verify.expect((model.chat.draft:peek())):toBe("What game should I play with friends?")
					Verify.expect((model.chatPromptUsed:peek())):toBe(true)
					local send = Nodes.as(find(chat, "Send"), "TextButton")
					Verify.expect((send:HasTag("facet-shape-circle"))):toBe(true)
					Verify.expect((send:GetAttribute("label"))):toBe("Send")
					Nodes.fire(send.Activated)
					Verify.expect((send:GetAttribute("label"))):toBe("Stop")
					local messages = Nodes.as(find(chat, "Messages"), "ScrollingFrame")
					world.engine.environment.poke(messages, "AbsoluteWindowSize", world.types.Vector2.new(850, 300))
					Verify.expect(find(assert(find(chat, "Message_2")), "Thinking") ~= nil):toBe(true)
					Verify.expect((find(assert(find(chat, "Message_2")), "MessageTools"))):toBe(nil)
					model.step(0.1, false)
					model.step(0.1, false)
					model.step(0.1, false)
					Verify.expect(model.chat.streamedChars:peek() > 0):toBe(true)
					Verify.expect((find(assert(find(chat, "Message_2")), "Thinking"))):toBe(nil)
					Nodes.fire(send.Activated)
					Verify.expect((model.chat.streaming:peek())):toBe(false)
					Verify.expect((send:GetAttribute("label"))):toBe("Send")
					local messageRow = Nodes.as(find(chat, "MessageActions_1"), "Frame")
					local user = Nodes.as(find(messageRow, "Message_1"), "Frame")
					local assistant = Nodes.as(find(chat, "Message_2"), "Frame")
					Verify.expect((user:HasTag("facet-track"))):toBe(true)
					Verify.expect((user:HasTag("facet-layout"))):toBe(true)
					Verify.expect(
						assert(
							Nodes.as(find(messageRow, "MessageRow_1"), "Frame"):FindFirstChildWhichIsA("UIListLayout")
						).HorizontalAlignment
					):toBe(world.types.Enum.HorizontalAlignment.Right)
					Verify.expect((assistant:HasTag("facet-layout"))):toBe(true)
					Verify.expect((find(user, "Role"))):toBe(nil)
					Verify.expect((find(assistant, "Role"))):toBe(nil)
					Verify.expect(
						Nodes.as(find(assert(find(chat, "MessageRow_2")), "AssistantMark"), "Path2D").ClassName
					)
						:toBe("Path2D")
					local tools = Nodes.as(find(assistant, "MessageTools"), "Frame")
					local vote = Nodes.as(find(tools, "Feedback"), "Frame")
					Verify.expect((vote:GetAttribute("FacetValue"))):toBe("none")
					Nodes.fire(Nodes.as(find(vote, "Opt1"), "TextButton").Activated)
					Verify.expect(model.chat.feedback:peek()[2]):toBe("up")
					Verify.expect((vote:GetAttribute("FacetValue"))):toBe("up")
					Verify.expect((Nodes.as(find(vote, "Opt1"), "TextButton"):HasTag("facet-segment-current")))
						:toBe(true)
					Nodes.fire(Nodes.as(find(vote, "Opt2"), "TextButton").Activated)
					Verify.expect(model.chat.feedback:peek()[2]):toBe("down")
					Nodes.fire(Nodes.as(find(vote, "Opt2"), "TextButton").Activated)
					Verify.expect(model.chat.feedback:peek()[2]):toBe(nil)
					Verify.expect((vote:GetAttribute("FacetValue"))):toBe("none")
					Nodes.fire(Nodes.as(find(vote, "Opt2"), "TextButton").Activated)
					Nodes.fire(Nodes.as(find(tools, "Retry"), "TextButton").Activated)
					Verify.expect((model.chat.streaming:peek())):toBe(true)
					Verify.expect(model.chat.messages:peek()[2].content):toBe("")
					Verify.expect(model.chat.feedback:peek()[2]):toBe(nil)
					Verify.expect(#model.chat.messages:peek()):toBe(2)
					Nodes.fire(send.Activated)
					Nodes.fire(messageRow.TouchLongPress, {}, world.types.Enum.UserInputState.Begin)
					Nodes.fire(Nodes.as(find(world.target, "trailing:DeleteMessage"), "TextButton").Activated)
					Verify.expect(#model.chat.messages:peek()):toBe(1)
					local snack = Nodes.as(find(world.target, "Snack"), "Frame")
					Verify.expect(Nodes.as(find(snack, "Message"), "TextLabel").Text):toBe("Message deleted")
					Nodes.fire(Nodes.as(find(snack, "Action"), "TextButton").Activated)
					Verify.expect(#model.chat.messages:peek()):toBe(2)
					Verify.expect(model.chat.messages:peek()[1].content):toBe("What game should I play with friends?")
					Verify.expect((model.toasts.Chat:peek())):toBe(nil)
					Nodes.fire(
						Nodes.as(find(chat, "MessageActions_1"), "Frame").TouchLongPress,
						{},
						world.types.Enum.UserInputState.Begin
					)
					Nodes.fire(Nodes.as(find(world.target, "trailing:DeleteMessage"), "TextButton").Activated)
					Verify.expect(#model.chat.messages:peek()):toBe(1)
					Nodes.fire(Nodes.as(find(chat, "ConversationMenu"), "TextButton").Activated)
					local clear = Nodes.as(find(assert(find(world.target, "MenuPanel")), "Clear"), "TextButton")
					Verify.expect((clear:GetAttribute("role"))):toBe("destructive")
					Nodes.fire(clear.Activated)
					Verify.expect(#model.chat.messages:peek()):toBe(0)
					Verify.expect((find(chat, "Messages"))):toBe(messages)
					Verify.expect(find(chat, "Suggestions") ~= nil):toBe(true)
				end)
			end,
		})
		verifyHarness:case("edits a sent prompt back into the draft and removes the turns after it", {
			id = "native_virtual_monitors::native virtual monitors::edits a sent prompt back into the draft and removes the turns after it",
			run = function()
				withScreens(function(world)
					local chat, model = world.Chat, world.model
					model.chat.draft:set("First question")
					Nodes.fire(Nodes.as(find(chat, "Send"), "TextButton").Activated)
					Nodes.fire(Nodes.as(find(chat, "Send"), "TextButton").Activated)
					model.chat.draft:set("Second question")
					Nodes.fire(Nodes.as(find(chat, "Send"), "TextButton").Activated)
					Nodes.fire(Nodes.as(find(chat, "Send"), "TextButton").Activated)
					Verify.expect(#model.chat.messages:peek()):toBe(4)
					world.engine.environment.poke(
						assert(find(chat, "Messages")),
						"AbsoluteWindowSize",
						world.types.Vector2.new(850, 600)
					)
					local second = Nodes.as(find(chat, "MessageActions_3"), "Frame")
					Nodes.fire(second.TouchLongPress, {}, world.types.Enum.UserInputState.Begin)
					Nodes.fire(Nodes.as(find(world.target, "trailing:EditMessage"), "TextButton").Activated)
					Verify.expect((model.chat.draft:peek())):toBe("Second question")
					Verify.expect(#model.chat.messages:peek()):toBe(2)
					Verify.expect(model.chat.messages:peek()[1].content):toBe("First question")
					Verify.expect((model.chat.streaming:peek())):toBe(false)
				end)
			end,
		})
		verifyHarness:case(
			"restores editable streaming drafts and fresh sends with persistent responsive chat prompts",
			{
				id = "native_virtual_monitors::native virtual monitors::restores editable streaming drafts and fresh sends with persistent responsive chat prompts",
				run = function()
					withScreens(function(world)
						Verify.expect(
							(Nodes.as(find(world.Chat, "WelcomeQuestion"), "TextLabel"):HasTag("facet-type-title"))
						)
							:toBe(true)
						local chat, model, types = world.Chat, world.model, world.types
						local body, column =
							Nodes.as(find(chat, "ChatBody"), "Frame"),
							Nodes.as(find(chat, "ConversationColumn"), "Frame")
						local prompts, composer =
							Nodes.as(find(chat, "Suggestions"), "Frame"), Nodes.as(find(chat, "Composer"), "Frame")
						local field, send =
							Nodes.as(find(chat, "Draft"), "Frame"), Nodes.as(find(chat, "Send"), "TextButton")
						local draft = Nodes.as(find(field, "Field"), "TextBox")
						local feed = Nodes.as(find(chat, "Messages"), "ScrollingFrame")
						local thread = Nodes.as(find(chat, "Thread"), "Frame")
						Verify.expect(assert(column:FindFirstChildWhichIsA("UISizeConstraint")).MaxSize.X):toBe(960)
						Verify.expect(assert(body:FindFirstChildWhichIsA("UIListLayout")).HorizontalAlignment)
							:toBe(types.Enum.HorizontalAlignment.Center)
						Verify.expect(assert(thread:FindFirstChildWhichIsA("UIFlexItem")).FlexMode)
							:toBe(types.Enum.UIFlexMode.Fill)
						Verify.expect(thread.ClipsDescendants):toBe(true)
						Verify.expect(thread.LayoutOrder < composer.LayoutOrder):toBe(true)
						Verify.expect(assert(prompts:FindFirstChildWhichIsA("UIGridLayout")).FillDirectionMaxCells)
							:toBe(2)
						Verify.expect(Nodes.as(find(chat, "FindGame"), "TextButton").TextWrapped):toBe(true)
						Verify.expect(Nodes.as(find(chat, "BuildSomething"), "TextButton").TextWrapped):toBe(true)
						Verify.expect((send:IsDescendantOf(field))):toBe(true)
						Verify.expect(find(field, "Corners") ~= nil):toBe(true)
						local disclaimer = Nodes.as(find(chat, "Disclaimer"), "Frame")
						Verify.expect((disclaimer:GetAttribute("NoticeSeverity"))):toBe("info")
						Verify.expect(Nodes.as(find(disclaimer, "Message"), "TextLabel").Text)
							:toBe("Simulated responses · No messages leave this device")
						Verify.expect(disclaimer.LayoutOrder < thread.LayoutOrder):toBe(true)
						world.engine.environment.poke(body, "AbsoluteSize", types.Vector2.new(320, 240))
						Verify.expect(prompts.Visible):toBe(false)
						Verify.expect(disclaimer.Visible):toBe(false)
						Verify.expect(assert(prompts:FindFirstChildWhichIsA("UIGridLayout")).FillDirectionMaxCells)
							:toBe(1)
						Verify.expect((find(assert(find(chat, "Welcome")), "AssistantIcon"))):toBe(nil)
						Verify.expect((find(assert(find(chat, "Welcome")), "Hint"))):toBe(nil)
						Verify.expect(Nodes.as(find(chat, "WelcomeQuestion"), "TextLabel").TextSize):toBe(20)
						world.engine.environment.poke(body, "AbsoluteSize", types.Vector2.new(1400, 700))
						Verify.expect(prompts.Visible):toBe(true)
						Verify.expect(disclaimer.Visible):toBe(true)
						Nodes.fire(Nodes.as(find(chat, "BuildSomething"), "TextButton").Activated)
						Verify.expect((model.chatPromptUsed:peek())):toBe(true)
						Verify.expect((find(world.target, "CalloutPanel"))):toBe(nil)
						Nodes.fire(send.Activated)
						Verify.expect((model.chat.streaming:peek())):toBe(true)
						Verify.expect((find(chat, "Messages"))):toBe(feed)
						draft:CaptureFocus()
						draft.Text = "Keep this next question"
						Verify.expect((model.chat.draft:peek())):toBe("Keep this next question")
						Verify.expect(draft.TextEditable):toBe(true)
						draft:ReleaseFocus(false)
						Verify.expect((model.chat.streaming:peek())):toBe(true)
						Verify.expect(Nodes.as(find(chat, "NewChat"), "TextButton").Visible):toBe(true)
						Nodes.fire(Nodes.as(find(chat, "NewChat"), "TextButton").Activated)
						Verify.expect(#model.chat.messages:peek()):toBe(0)
						Verify.expect((model.chat.draft:peek())):toBe("Keep this next question")
						Verify.expect(Nodes.as(find(chat, "NewChat"), "TextButton").Visible):toBe(false)
						Nodes.fire(send.Activated)
						Verify.expect(#model.chat.messages:peek()):toBe(2)
						Verify.expect(model.chat.messages:peek()[1].content):toBe("Keep this next question")
						Verify.expect((model.chat.draft:peek())):toBe("")
						Verify.expect((model.chat.streaming:peek())):toBe(true)
						Verify.expect(Nodes.as(find(chat, "Suggestions"), "Frame").Visible):toBe(false)
						Nodes.fire(Nodes.as(find(chat, "ConversationMenu"), "TextButton").Activated)
						Nodes.fire(
							Nodes.as(find(assert(find(world.target, "MenuPanel")), "Suggest"), "TextButton").Activated
						)
						Nodes.fire(
							Nodes.as(find(assert(find(world.target, "MenuPanel")), "BuildSomething"), "TextButton").Activated
						)
						Verify.expect((model.chat.draft:peek())):toBe("Help me build a game browser")
						Nodes.fire(Nodes.as(find(chat, "ConversationMenu"), "TextButton").Activated)
						local follow =
							Nodes.as(find(assert(find(world.target, "MenuPanel")), "FollowReplies"), "TextButton")
						Verify.expect((follow:GetAttribute("selected"))):toBe(true)
						Nodes.fire(follow.Activated)
						Verify.expect((model.followChat:peek())):toBe(false)
						Verify.expect((follow:GetAttribute("selected"))):toBe(false)
						Nodes.fire(follow.Activated)
						Verify.expect((model.followChat:peek())):toBe(true)
						Nodes.fire(
							Nodes.as(find(assert(find(world.target, "MenuPanel")), "Clear"), "TextButton").Activated
						)
						Verify.expect((model.chat.draft:peek())):toBe("Help me build a game browser")
						Verify.expect((find(world.target, "CalloutPanel"))):toBe(nil)
						Verify.expect(find(chat, "BuildSomething") ~= nil):toBe(true)
					end)
				end,
			}
		)
		verifyHarness:case("NVM-9 pages a bounded native grid and preserves saved order and notes across shelves", {
			id = "native_virtual_monitors::native virtual monitors::NVM-9 pages a bounded native grid and preserves saved order and notes across shelves",
			run = function()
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
						Nodes.as(find(saved, "Body"), "ScrollingFrame"),
						Nodes.as(find(saved, "Header"), "ScrollingFrame")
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
			end,
		})

		verifyHarness:case("NVM-10 follows growing conversation tails and respects a reader who scrolled away", {
			id = "native_virtual_monitors::native virtual monitors::NVM-10 follows growing conversation tails and respects a reader who scrolled away",
			run = function()
				withScreens(function(world)
					local history = {}
					for index = 1, 24 do
						table.insert(
							history,
							{ id = index, role = "assistant" :: "assistant", content = "Message " .. index }
						)
					end
					world.model.chat.messages:set(history)
					local feed = Nodes.as(find(world.Chat, "Messages"), "ScrollingFrame")
					world.engine.environment.poke(feed, "AbsoluteWindowSize", world.types.Vector2.new(850, 260))
					local initial = feed.CanvasPosition.Y
					Verify.expect(initial > 0):toBe(true)
					local nextHistory = table.clone(history)
					table.insert(nextHistory, { id = 25, role = "assistant" :: "assistant", content = "Latest reply" })
					world.model.chat.messages:set(nextHistory)
					Verify.expect(feed.CanvasPosition.Y > initial):toBe(true)
					local row = Nodes.as(find(feed, "MessageRow_25"), "Frame")
					local previous = feed.CanvasPosition.Y
					world.engine.environment.poke(row, "AbsoluteSize", world.types.Vector2.new(800, 400))
					Verify.expect(feed.CanvasPosition.Y > previous):toBe(true)
					feed.CanvasPosition = world.types.Vector2.new(0, 120)
					local appended = table.clone(nextHistory)
					table.insert(appended, { id = 26, role = "assistant" :: "assistant", content = "Another reply" })
					world.model.chat.messages:set(appended)
					Verify.expect(feed.CanvasPosition.Y):toBe(120)
				end)
			end,
		})

		verifyHarness:case("builds genre card media and decorations before the first painted frame", {
			id = "native_virtual_monitors::native virtual monitors::builds genre card media and decorations before the first painted frame",
			run = function()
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
										Verify.expect(
											`model {genre} {node.Name} ready {find(stage, "CompleteModel") ~= nil}`
										)
											:toBe(`model {genre} {node.Name} ready true`)
										Verify.expect(
											`decoration {genre} {node.Name} ready {find(node, "LiveDot") ~= nil}`
										)
											:toBe(`decoration {genre} {node.Name} ready true`)
										Verify.expect(
											`preview {genre} {node.Name} {Nodes.as(find(node, "Preview"), "Frame").AbsoluteSize.X > 0}`
										):toBe(`preview {genre} {node.Name} true`)
									end
								end
							end
							Verify.expect(`genre {genre} candidates {candidates > 0}`)
								:toBe(`genre {genre} candidates true`)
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
			end,
		})

		verifyHarness:case("keeps the Discover grid mounted through genre changes", {
			id = "native_virtual_monitors::native virtual monitors::keeps the Discover grid mounted through genre changes",
			run = function()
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
			end,
		})

		verifyHarness:case("starts filtered results at the top without retaining the previous collection anchor", {
			id = "native_virtual_monitors::native virtual monitors::starts filtered results at the top without retaining the previous collection anchor",
			run = function()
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
			end,
		})

		verifyHarness:case("NVM-11 restores screen scroll from the shared model after presentation remount", {
			id = "native_virtual_monitors::native virtual monitors::NVM-11 restores screen scroll from the shared model after presentation remount",
			run = function()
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
							{ id = index, role = "assistant" :: "assistant", content = "Message " .. index }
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
			end,
		})

		verifyHarness:case("NVM-12 native modals capture selection and restore the launching control", {
			id = "native_virtual_monitors::native virtual monitors::NVM-12 native modals capture selection and restore the launching control",
			run = function()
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
					Verify.expect(
						assert(world.gui.SelectedObject):IsDescendantOf(assert(find(world.target, "AlertModal")))
					)
						:toBe(true)
					Nodes.fire(Nodes.as(find(world.Avatar, "TurnRight"), "TextButton").Activated)
					Verify.expect((world.model.angle:peek())):toBe(-15)
					Nodes.fire(Nodes.as(find(world.target, "close"), "TextButton").Activated)
					Verify.expect(world.gui.SelectedObject):toBe(open)
				end)
			end,
		})

		verifyHarness:case("NVM-19 grows a game card into the screen and returns to its retained card and scroll", {
			id = "native_virtual_monitors::native virtual monitors::NVM-19 grows a game card into the screen and returns to its retained card and scroll",
			run = function()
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
			end,
		})

		verifyHarness:case("NVM-13 desktop tab transitions reclaim interrupted content and release departing owners", {
			id = "native_virtual_monitors::native virtual monitors::NVM-13 desktop tab transitions reclaim interrupted content and release departing owners",
			run = function()
				local desktop = require("../examples/virtual_monitors/desktop")
				local engine = engineModule.new()
				local runtime: ComposeRuntime = Roblox.createRuntime(engine)
				local mounted: { [string]: number } = {}
				local released: { [string]: number } = {}
				local now = 0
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
			end,
		})
		verifyHarness:case("NVM-14 keeps the selected app and shared avatar state across presentation round trips", {
			id = "native_virtual_monitors::native virtual monitors::NVM-14 keeps the selected app and shared avatar state across presentation round trips",
			run = function()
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
			end,
		})
		verifyHarness:case("NVM-15 keeps six recommendations and the original per-game trend values", {
			id = "native_virtual_monitors::native virtual monitors::NVM-15 keeps six recommendations and the original per-game trend values",
			run = function()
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
					Nodes.fire(
						Nodes.as(find(assert(find(world.target, "DetailSection")), "similar"), "TextButton").Activated
					)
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
			end,
		})

		verifyHarness:case("NVM-16 permits only the active presentation to publish native scrolling", {
			id = "native_virtual_monitors::native virtual monitors::NVM-16 permits only the active presentation to publish native scrolling",
			run = function()
				withScreens(function(world)
					local model, types = world.model, world.types
					local spatial = Nodes.as(find(world.Discover, "Games"), "ScrollingFrame")
					world.engine.environment.poke(spatial, "AbsoluteWindowSize", types.Vector2.new(820, 260))
					spatial.CanvasPosition = types.Vector2.new(0, 800)
					local views = screens.create(
						require("../src"),
						world.runtime,
						{ model = model, types = types, spatial = false, motionLevel = "none" }
					)
					local stop, desktop = Nodes.mount(world.runtime, views.Discover, world.target, "Frame")
					local flat = Nodes.as(find(desktop, "Games"), "ScrollingFrame")
					world.engine.environment.poke(flat, "AbsoluteWindowSize", types.Vector2.new(600, 400))
					flat.CanvasPosition = types.Vector2.new(0, 120)
					Verify.expect((model.discoveryScroll:peek())):toBe(800)
					model.mode:set("Screen")
					spatial.CanvasPosition = types.Vector2.new(0, 160)
					Verify.expect((model.discoveryScroll:peek())):toBe(800)
					flat.CanvasPosition = types.Vector2.new(0, 400)
					Verify.expect((model.discoveryScroll:peek())):toBe(400)
					stop()
				end, { spatial = true })
			end,
		})

		verifyHarness:case(
			"NVM-Accent swaps the native accent paint from the Accent picker and the quick accent menu",
			{
				id = "native_virtual_monitors::native virtual monitors::NVM-Accent swaps the native accent paint from the Accent picker and the quick accent menu",
				run = function()
					withScreens(function(world)
						local model, types = world.model, world.types
						local package = theme.create(Facet, "Avatar")
						local sheet: StyleSheet
						local stop = world.runtime.mount(function()
							sheet = Facet.themes.createStyleSheet(world.runtime, package, {
								types = types,
								motionLevel = "none",
								theme = function(use: Use): string
									return theme.paletteName(use(model.palette), use(model.dark))
								end,
							})
							return sheet
						end, world.target)
						local function expectAccent(id: string, dark: boolean)
							for _, entry in theme.ACCENTS do
								if entry.id == id then
									local value = if dark then entry.dark else entry.light
									local expected = types.Color3.new(value.r, value.g, value.b)
									Verify.expect(rule(sheet, ".facet-accent").BackgroundColor3):toBe(expected)
									Verify.expect(rule(sheet, ".facet-selected").BackgroundColor3):toBe(expected)
									Verify.expect(rule(sheet, ".facet-toggle-on").BackgroundColor3):toBe(expected)
								end
							end
						end
						local avatar = world.Avatar
						Verify.expect(Nodes.as(find(avatar, "PaletteLabel"), "TextLabel").Text):toBe("Accent")
						for _, dark in { true, false } do
							model.dark:set(dark)
							model.palette:set("sage")
							expectAccent("sage", dark)
							Nodes.fire(Nodes.as(find(assert(find(avatar, "Palette")), "clay"), "TextButton").Activated)
							Verify.expect((model.palette:peek())):toBe("clay")
							expectAccent("clay", dark)
							model.palette:set("iris")
							expectAccent("iris", dark)
						end
						model.hatTint:set({ 46, 52, 64 })
						model.palette:set("clay")
						Verify.expect(model.hatTint:peek()[1]):toBe(46)
						Nodes.fire(Nodes.as(find(avatar, "Summary"), "TextButton").Activated)
						local fact = Nodes.as(find(world.target, "SummaryPalette"), "Frame")
						Verify.expect(Nodes.as(find(fact, "Label"), "TextLabel").Text):toBe("Accent")
						Verify.expect(Nodes.as(find(fact, "Value"), "TextLabel").Text):toBe("Clay")
						Nodes.fire(Nodes.as(find(world.target, "Done"), "TextButton").Activated)
						model.resetAvatarPresented:set(true)
						Nodes.fire(Nodes.as(find(world.target, "reset"), "TextButton").Activated)
						Verify.expect((model.palette:peek())):toBe("sage")
						expectAccent("sage", false)
						Nodes.fire(
							Nodes.as(find(assert(find(avatar, "QuickPalette")), "Launcher"), "TextButton").Activated
						)
						Nodes.fire(
							Nodes.as(find(assert(find(world.target, "RadialPanel")), "iris"), "TextButton").Activated
						)
						Verify.expect((model.palette:peek())):toBe("iris")
						expectAccent("iris", false)
						stop()
					end)
				end,
			}
		)
	end)
end
