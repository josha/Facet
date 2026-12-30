--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local nativeDrag = require("./lib/native_drag")
	local find = require("./native_virtual_monitors_fixtures").find
	local rate = require("./native_virtual_monitors_fixtures").rate
	local withScreens = require("./native_virtual_monitors_fixtures").withScreens
	local case = Cases.harness(verifyHarness, "native_virtual_monitors::native virtual monitors::")

	case("opens a card on a tap while a drag of its preview or a canceled drag never opens it", function()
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
			local body, preview = Nodes.as(find(card, "Body"), "TextButton"), Nodes.as(find(card, "Preview"), "Frame")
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
	end)

	case(
		"keeps touch scrolling available until the native long press and saves only the held contact on release",
		function()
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
		end
	)

	case("NVM-6 keeps quick palette shared and adapts its button ring to a phone list", function()
		withScreens(function(world)
			Nodes.fire(Nodes.as(find(assert(find(world.Avatar, "QuickPalette")), "Launcher"), "TextButton").Activated)
			local modal = Nodes.as(find(world.target, "Modal"), "Frame")
			world.engine.environment.poke(modal, "AbsoluteSize", world.types.Vector2.new(920, 640))
			local panel = Nodes.as(find(world.target, "RadialPanel"), "ScrollingFrame")
			Verify.expect(Nodes.as(find(assert(find(panel, "Sector-iris")), "Paint"), "Frame").Visible):toBe(false)
			Verify.expect(Nodes.as(find(panel, "iris"), "TextButton").ClassName):toBe("TextButton")
			world.engine.environment.poke(modal, "AbsoluteSize", world.types.Vector2.new(320, 420))
			Verify.expect(panel.ClassName):toBe("ScrollingFrame")
			Nodes.fire(Nodes.as(find(panel, "iris"), "TextButton").Activated)
			Verify.expect((world.model.palette:peek())):toBe("iris")
			Verify.expect(Nodes.as(find(world.Avatar, "LookRich"), "TextLabel").Text:find("Iris", 1, true) ~= nil)
				:toBe(true)
		end)
	end)

	case("NVM-Avatar restores the shared preset ladder slider increment and zeroable spin control", function()
		withScreens(function(world)
			local model, avatar = world.model, world.Avatar
			local stop, other = Nodes.mount(world.runtime, world.views.Avatar, world.target, "Frame")
			Nodes.fire(Nodes.as(find(assert(find(avatar, "SettingsDisclosure")), "Header"), "TextButton").Activated)
			Verify.expect((find(other, "AppearanceSettings"))):toBe(nil)
			Nodes.fire(Nodes.as(find(assert(find(other, "SettingsDisclosure")), "Header"), "TextButton").Activated)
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
	end)

	case("NVM-7 contains failed stage content and keeps detail controls usable", function()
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
	end)

	case("NVM-8 conversation menus stream progress and expose destructive touch actions", function()
		withScreens(function(world)
			local chat, model = world.Chat, world.model
			Nodes.fire(Nodes.as(find(chat, "ConversationMenu"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(assert(find(world.target, "MenuPanel")), "Suggest"), "TextButton").Activated)
			Nodes.fire(Nodes.as(find(assert(find(world.target, "MenuPanel")), "FindGame"), "TextButton").Activated)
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
				assert(Nodes.as(find(messageRow, "MessageRow_1"), "Frame"):FindFirstChildWhichIsA("UIListLayout")).HorizontalAlignment
			):toBe(world.types.Enum.HorizontalAlignment.Right)
			Verify.expect((assistant:HasTag("facet-layout"))):toBe(true)
			Verify.expect((find(user, "Role"))):toBe(nil)
			Verify.expect((find(assistant, "Role"))):toBe(nil)
			Verify.expect(Nodes.as(find(assert(find(chat, "MessageRow_2")), "AssistantMark"), "Path2D").ClassName)
				:toBe("Path2D")
			local tools = Nodes.as(find(assistant, "MessageTools"), "Frame")
			local vote = Nodes.as(find(tools, "Feedback"), "Frame")
			Verify.expect((vote:GetAttribute("FacetValue"))):toBe("none")
			Nodes.fire(Nodes.as(find(vote, "Opt1"), "TextButton").Activated)
			Verify.expect(model.chat.feedback:peek()[2]):toBe("up")
			Verify.expect((vote:GetAttribute("FacetValue"))):toBe("up")
			Verify.expect((Nodes.as(find(vote, "Opt1"), "TextButton"):HasTag("facet-segment-current"))):toBe(true)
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
	end)

	case("edits a sent prompt back into the draft and removes the turns after it", function()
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
	end)

	case("restores editable streaming drafts and fresh sends with persistent responsive chat prompts", function()
		withScreens(function(world)
			Verify.expect((Nodes.as(find(world.Chat, "WelcomeQuestion"), "TextLabel"):HasTag("facet-type-title")))
				:toBe(true)
			local chat, model, types = world.Chat, world.model, world.types
			local body, column =
				Nodes.as(find(chat, "ChatBody"), "Frame"), Nodes.as(find(chat, "ConversationColumn"), "Frame")
			local prompts, composer =
				Nodes.as(find(chat, "Suggestions"), "Frame"), Nodes.as(find(chat, "Composer"), "Frame")
			local field, send = Nodes.as(find(chat, "Draft"), "Frame"), Nodes.as(find(chat, "Send"), "TextButton")
			local draft = Nodes.as(find(field, "Field"), "TextBox")
			local feed = Nodes.as(find(chat, "Messages"), "ScrollingFrame")
			local thread = Nodes.as(find(chat, "Thread"), "Frame")
			Verify.expect(assert(column:FindFirstChildWhichIsA("UISizeConstraint")).MaxSize.X):toBe(960)
			Verify.expect(assert(body:FindFirstChildWhichIsA("UIListLayout")).HorizontalAlignment)
				:toBe(types.Enum.HorizontalAlignment.Center)
			Verify.expect(assert(thread:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(types.Enum.UIFlexMode.Fill)
			Verify.expect(thread.ClipsDescendants):toBe(true)
			Verify.expect(thread.LayoutOrder < composer.LayoutOrder):toBe(true)
			Verify.expect(assert(prompts:FindFirstChildWhichIsA("UIGridLayout")).FillDirectionMaxCells):toBe(2)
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
			Verify.expect(assert(prompts:FindFirstChildWhichIsA("UIGridLayout")).FillDirectionMaxCells):toBe(1)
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
			Nodes.fire(Nodes.as(find(assert(find(world.target, "MenuPanel")), "Suggest"), "TextButton").Activated)
			Nodes.fire(
				Nodes.as(find(assert(find(world.target, "MenuPanel")), "BuildSomething"), "TextButton").Activated
			)
			Verify.expect((model.chat.draft:peek())):toBe("Help me build a game browser")
			Nodes.fire(Nodes.as(find(chat, "ConversationMenu"), "TextButton").Activated)
			local follow = Nodes.as(find(assert(find(world.target, "MenuPanel")), "FollowReplies"), "TextButton")
			Verify.expect((follow:GetAttribute("selected"))):toBe(true)
			Nodes.fire(follow.Activated)
			Verify.expect((model.followChat:peek())):toBe(false)
			Verify.expect((follow:GetAttribute("selected"))):toBe(false)
			Nodes.fire(follow.Activated)
			Verify.expect((model.followChat:peek())):toBe(true)
			Nodes.fire(Nodes.as(find(assert(find(world.target, "MenuPanel")), "Clear"), "TextButton").Activated)
			Verify.expect((model.chat.draft:peek())):toBe("Help me build a game browser")
			Verify.expect((find(world.target, "CalloutPanel"))):toBe(nil)
			Verify.expect(find(chat, "BuildSomething") ~= nil):toBe(true)
		end)
	end)
end
