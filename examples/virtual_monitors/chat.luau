--!strict
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").StringMenuItem)
type MenuSubmenu = typeof(require("@repo/tools/typecheck/aliases").StringMenuSubmenu)
type MenuCheck = typeof(require("@repo/tools/typecheck/aliases").MenuCheck)
type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
type MenuSpec = typeof(require("@repo/tools/typecheck/aliases").MenuSpec)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
local modelModule = require("./model")
type Context = modelModule.Context

return function(ctx: Context): (GuiObject, GuiObject)
	local parts = require("./chat_messages")(ctx)
	local Compose = parts.Compose
	local Host = parts.Host
	local UI = parts.UI
	local runtime = parts.runtime
	local model = parts.model
	local D2 = parts.D2
	local V2 = parts.V2
	local E = parts.E
	local words = parts.words
	local quiet = parts.quiet
	local button = parts.button
	local chat = parts.chat
	local promptUsed = parts.promptUsed
	local extent = parts.extent
	local width = parts.width
	local short = parts.short
	local measured = parts.measured
	local status = parts.status
	local prompt = parts.prompt
	local sparkle = parts.sparkle
	local reduced = parts.reduced
	local message = parts.message
	local findGame: MenuCommand = {
		id = "FindGame",
		label = "Find a game",
		onSelect = function()
			prompt("What game should I play with friends?")
		end,
	}
	local buildSomething: MenuCommand = {
		id = "BuildSomething",
		label = "Build something",
		onSelect = function()
			prompt("Help me build a game browser")
		end,
	}
	local suggest: MenuSubmenu = { id = "Suggest", label = "Suggest", children = { findGame, buildSomething } }
	local followReplies: MenuCheck = {
		id = "FollowReplies",
		label = "Follow replies",
		checked = model.followChat,
		onChange = function(value: boolean)
			model.followChat:set(value)
		end,
	}
	local divider: { divider: true, id: string? } = { divider = true }
	local clear: MenuCommand = {
		id = "Clear",
		label = "Clear conversation",
		role = "destructive",
		onSelect = chat.clear,
	}
	local conversationItems: { MenuItem } = { suggest, followReplies, divider, clear }
	local function conversationMenu(): GuiObject
		local spec: MenuSpec = {
			trigger = button("ConversationMenu", "Conversation", function() end, {
				compactLabel = "Thread",
				Size = D2.fromOffset(146, 40),
				AutomaticSize = E.AutomaticSize.None,
			}),
			items = conversationItems,
			width = { type = "hug", min = 220, max = 320 },
		}
		return UI.Menu(spec)
	end
	local findGame = button("FindGame", "Find a game", function()
		prompt("What game should I play with friends?")
	end, { TextWrapped = true })
	local buildSomething = button("BuildSomething", "Build something", function()
		prompt("Help me build a game browser")
	end, { TextWrapped = true })
	local send = UI.Button "Send" {
		name = function(use: Use)
			return if use(chat.streaming) then "Stop" else "Send"
		end,
		icon = function(use: Use)
			return if use(chat.streaming) then "close" else "chevron.up"
		end,
		shape = "circle",
		appearance = function(use: Use)
			return if use(chat.streaming) or use(chat.draft):match("%S") then "emphasis" else "soft"
		end,
		onActivate = function()
			if chat.streaming:peek() then
				chat.stop()
			else
				chat.send()
			end
		end,
	}
	local welcome = Compose.show(function(use: Use)
		return #use(chat.messages) == 0
	end, function()
		local entered = Compose.cell(0)
		local motion = runtime.tween(function(use: Use)
			return use(entered)
		end, { seconds = 0.24 })
		entered:set(1)
		local function reveal(use: Use)
			return if reduced(use) then 1 else math.clamp(use(motion), 0, 1)
		end
		return Host.CanvasGroup "Welcome" {
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			GroupTransparency = function(use: Use)
				return 1 - reveal(use)
			end,
			UI.VStack "WelcomeContent" {
				gap = "s",
				AnchorPoint = V2.new(0.5, 0.5),
				Size = D2.new(1, -24, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
				Position = function(use: Use)
					return D2.new(0.5, 0, 0.5, (1 - reveal(use)) * 12)
				end,
				Compose.show(function(use: Use)
					return not use(short)
				end, function()
					return sparkle(40)
				end),
				UI.Text "WelcomeQuestion" {
					text = "What are you working on?",
					textRole = "title",
					TextSize = function(use: Use)
						return if use(short) then 20 else 28
					end,
					TextWrapped = true,
					TextYAlignment = E.TextYAlignment.Top,
					Size = D2.new(1, 0, 0, 0),
					AutomaticSize = E.AutomaticSize.Y,
				},
				Compose.show(function(use: Use)
					return not use(short)
				end, function()
					return quiet("Hint", function(use: Use): string
						return if use(width) < 420 and not use(promptUsed)
							then "Start from a prompt below, then edit it before you send."
							else "Ask a question or try a prompt below."
					end, "body")
				end),
			},
		}
	end)
	local body = UI.VStack "ChatBody" {
		width = "fill",
		height = "fill",
		align = "center",
		UI.VStack "ConversationColumn" {
			width = "fill",
			height = "fill",
			gap = "s",
			Host.UISizeConstraint { MaxSize = V2.new(960, math.huge) },
			UI.Notice "Disclaimer" {
				placement = "affixed",
				message = "Simulated responses · No messages leave this device",
				Visible = function(use: Use)
					return not use(short)
				end,
			},
			UI.HStack "ChatToolbar" {
				width = "fill",
				gap = "s",
				align = "center",
				quiet(
					"Status",
					function(use: Use)
						local count = #use(chat.messages)
						return if use(chat.streaming)
							then "Writing a reply…"
							elseif count == 0 then "New conversation"
							else `{count} messages`
					end,
					"label",
					{
						Size = D2.fromOffset(0, 22),
						AutomaticSize = E.AutomaticSize.None,
						TextWrapped = false,
						TextTruncate = E.TextTruncate.AtEnd,
						UI.fill(),
					}
				),
				button("NewChat", "New chat", function()
					local kept = chat.draft:peek()
					chat.clear()
					chat.draft:set(kept)
				end, {
					icon = "edit",
					appearance = "utility",
					Size = D2.fromOffset(0, 40),
					AutomaticSize = E.AutomaticSize.X,
					Visible = function(use: Use)
						return #use(chat.messages) > 0
					end,
				}),
				conversationMenu(),
			},
			UI.ZStack "Thread" {
				ClipsDescendants = true,
				Size = D2.fromScale(1, 0),
				AutomaticSize = E.AutomaticSize.None,
				UI.fill(),
				Compose.keyed({
					from = function(use: Use): { boolean }
						return { use(model.followChat) }
					end,
					key = function(value: boolean): string
						return tostring(value)
					end,
					render = function(current: ReadOnlyValue<boolean>): GuiObject
						return ctx.collection(model.chatScroll, function(canvas: ((Use) -> Vector2)?): ScrollingFrame
							return UI.VirtualList "Messages" {
								from = chat.messages,
								key = "id",
								recycle = false,
								render = message,
								itemSize = 110,
								gap = 12,
								measured = measured,
								follow = if current:peek() then "end" else "none",
								followThreshold = 48,
								status = status,
								Size = D2.fromScale(1, 1),
								BackgroundTransparency = 1,
								ScrollBarThickness = 5,
								CanvasPosition = canvas,
							}
						end)
					end,
				}),
				welcome,
			},
			UI.VStack "Composer" {
				width = "fill",
				gap = "s",
				UI.Grid "Suggestions" {
					columns = function(use: Use)
						return if use(width) < 420 then 1 else 2
					end,
					gap = "s",
					cellHeight = 44,
					Visible = function(use: Use)
						return not use(short) and #use(chat.messages) == 0
					end,
					findGame,
					buildSomething,
				},
				UI.TextInput "Draft" {
					value = chat.draft,
					placeholder = "Reply to Assistant…",
					corners = "pill",
					trailing = send,
					onChange = function(value: string)
						chat.draft:set(value)
					end,
					onCommit = function(_: string, reason: "focusLost" | "submit")
						if reason == "submit" then
							chat.send()
						end
					end,
					Size = D2.new(1, 0, 0, 0),
					AutomaticSize = E.AutomaticSize.Y,
				},
			},
		},
	}
	ctx.measure(body, extent)
	local callout = UI.Callout "PromptHint" {
		anchor = findGame,
		edge = "top",
		align = "leading",
		featureUsed = promptUsed,
		isPresented = function(use: Use)
			return #use(chat.messages) == 0 and not use(promptUsed) and not use(short) and use(width) >= 420
		end,
		onRetire = function()
			promptUsed:set(true)
		end,
		content = function(): Instance
			return words("PromptTip", "Start from a prompt, then edit it before you send.", "label")
		end,
	}
	return body, UI.ZStack "Overlays" {
		width = "fill",
		height = "fill",
		callout,
		ctx.toastFor("Chat"),
	}
end
