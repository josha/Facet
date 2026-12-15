--!strict

type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").StringMenuItem)
type MenuSubmenu = typeof(require("@repo/tools/typecheck/aliases").StringMenuSubmenu)
type MenuCheck = typeof(require("@repo/tools/typecheck/aliases").MenuCheck)
type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
type MenuSpec = typeof(require("@repo/tools/typecheck/aliases").MenuSpec)
type CollectionStatus = typeof(require("@repo/tools/typecheck/aliases").CollectionStatus)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = <T>(ReadOnlyValue<T>) -> T
local modelModule = require("./model")
local chatModule = require("./chat_model")
type Context = modelModule.Context
type TextExtras = modelModule.TextExtras
type Message = chatModule.Message
type Vote = chatModule.Vote
return function(ctx: Context): (GuiObject, GuiObject)
	local Compose, Host, UI, runtime, model = ctx.Compose, ctx.Host, ctx.UI, ctx.runtime, ctx.model
	local D2, V2, C3, E = ctx.D2, ctx.V2, ctx.C3, ctx.E
	local words, quiet, button = ctx.words, ctx.quiet, ctx.button
	local chat, promptUsed = model.chat, model.chatPromptUsed
	local extent = Compose.cell(V2.new(920, 560))
	local width = Compose.formula(function(use: Use)
		return math.min(960, math.max(0, use(extent).X - 24))
	end)
	local short = Compose.formula(function(use: Use)
		return use(extent).Y < 360
	end)
	local noExtents: { [string]: number } = {}
	local measured = Compose.cell(noExtents)
	local initialStatus: CollectionStatus = {
		mode = "windowed",
		direction = "vertical",
		total = 0,
		retained = 0,
		first = 0,
		last = 0,
		firstRow = 0,
		lastRow = 0,
		rowCount = 0,
		extent = 0,
		following = false,
		measured = 0,
	}
	local status = Compose.cell(initialStatus)
	local function voteOf(value: string?): Vote
		if value == "up" then
			return "up"
		elseif value == "down" then
			return "down"
		end
		return "none"
	end
	local function prompt(value: string)
		promptUsed:set(true)
		chat.draft:set(value)
	end
	local function sparkle(size: number): Frame
		local path = Host.Path2D "AssistantMark" {
			Thickness = math.max(2, math.floor(size / 10)),
			Closed = true,
			Color3 = function(use: Use)
				return if use(model.dark) then C3.fromRGB(192, 172, 255) else C3.fromRGB(91, 70, 140)
			end,
		}
		local points: { Path2DControlPoint } = {}
		for corner = 0, 7 do
			local radius = if corner % 2 == 0 then 0.46 else 0.12
			local angle = math.rad(-90 + corner * 45)
			table.insert(
				points,
				ctx.types.Path2DControlPoint.new(
					D2.fromScale(0.5 + math.cos(angle) * radius, 0.5 + math.sin(angle) * radius)
				)
			)
		end
		path:SetControlPoints(points)
		return Host.Frame "AssistantIcon" {
			Size = D2.fromOffset(size, size),
			BackgroundTransparency = 1,
			path,
		}
	end
	local motion = UI.environment().reducedMotion
	local function reduced(use: Use)
		return use(motion)
	end
	local spin = runtime.timeline({ duration = 1.6, repeats = math.huge, autoplay = false })
	Compose.watch(function(use: Use)
		if use(chat.streaming) and not reduced(use) then
			spin:play()
		else
			spin:pause()
		end
	end)
	local textService = (function()
		local ok, service = pcall(function()
			return game:GetService("TextService")
		end)
		return if ok then service else nil
	end)()
	local function measuredHeight(node: GuiObject, hug: (() -> number)?): GuiObject
		local service = textService
		if service == nil or not node:IsA("TextLabel") then
			return node
		end
		local label = node
		local observation = assert(runtime.host.observation)
		local serial = 0
		local function refresh()
			local text = label.ContentText
			local widthNow = if hug then hug() else label.AbsoluteSize.X
			if text == "" or widthNow <= 0 then
				return
			end
			serial += 1
			local ticket = serial
			task.spawn(function()
				local size = label:GetStyled("TextSize")
				local params = Instance.new("GetTextBoundsParams")
				params.Text = text
				params.Font = label:GetStyled("FontFace")
				params.Size = size
				params.Width = widthNow
				local ok, bounds = pcall(function()
					return service:GetTextBoundsAsync(params)
				end)
				if not ok or ticket ~= serial or label.Parent == nil then
					return
				end
				local lines = math.max(1, math.round(bounds.Y / size))
				local height = size + (lines - 1) * size * label:GetStyled("LineHeight")
				if height > 0 then
					label.AutomaticSize = E.AutomaticSize.None
					label.Size = if hug
						then D2.fromOffset(math.min(widthNow, math.ceil(bounds.X) + 1), math.round(height))
						else D2.new(1, 0, 0, math.round(height))
				end
			end)
		end
		Compose.cleanup(observation.observeProperty(label, "ContentText", refresh))
		Compose.cleanup(observation.observeProperty(label, "AbsoluteSize", refresh))
		refresh()
		return label
	end
	local function message(current: ReadOnlyValue<Message>): GuiObject
		local id = current:peek().id
		local isUser = current:peek().role == "user"
		local streamingHere = Compose.formula(function(use: Use)
			return use(chat.active) == id
		end)
		local function content(props: TextExtras): GuiObject
			props.Visible = function(use: Use): boolean
				return use(current).content ~= ""
			end
			return words("Message", function(use: Use)
				return use(current).content
			end, "body", props)
		end
		local rowFrame: GuiObject
		if isUser then
			local card = UI.VStack("Message_" .. id)({
				padding = 14,
				ctx.rounded(18),
				measuredHeight(
					content({
						Size = D2.new(0, 0, 0, 0),
						AutomaticSize = E.AutomaticSize.XY,
						Host.UISizeConstraint {
							MaxSize = function(use: Use)
								return V2.new(math.max(96, math.floor(use(width) * 0.78) - 32), math.huge)
							end,
						},
					}),
					function(): number
						return math.max(96, math.floor(width:peek() * 0.78) - 32)
					end
				),
			})
			card:AddTag("facet-track")
			rowFrame = UI.VStack("MessageRow_" .. id)({
				width = "fill",
				align = "end",
				card,
			})
		else
			local icon = sparkle(22)
			runtime.decorate(icon, {
				Rotation = function(use: Use)
					return if use(streamingHere) and not reduced(use) then use(spin.progress) * 360 else 0
				end,
			})
			rowFrame = UI.HStack("MessageRow_" .. id)({
				width = "fill",
				gap = 12,
				icon,
				UI.VStack("Message_" .. id)({
					gap = "s",
					Size = D2.new(0, 0, 0, 0),
					AutomaticSize = E.AutomaticSize.Y,
					UI.fill(),
					Compose.show(function(use: Use)
						return use(current).content == ""
					end, function()
						return UI.ProgressView "Thinking" {
							presentation = "spinner",
							label = "Thinking",
							diameter = 18,
						}
					end),
					measuredHeight(content({})),
					Compose.show(function(use: Use)
						return use(current).content ~= "" and not use(streamingHere)
					end, function()
						return UI.HStack "MessageTools" {
							gap = "s",
							align = "center",
							UI.Vote "Feedback" {
								value = function(use: Use): Vote
									return voteOf(use(chat.feedback)[id])
								end,
								onChange = function(nextValue: Vote)
									chat.rate(id, nextValue)
								end,
								controlSize = "compact",
							},
							button("Retry", "Retry", function()
								chat.retry(id)
							end, { appearance = "utility", controlSize = "compact" }),
						}
					end),
				}),
			})
		end
		local observation = assert(runtime.host.observation)
		local key = tostring(id)
		local function updateSize()
			local height = rowFrame.AbsoluteSize.Y
			if height > 0 and measured:peek()[key] ~= height then
				measured:update(function(currentSizes)
					local nextSizes = table.clone(currentSizes)
					nextSizes[key] = height
					return nextSizes
				end)
			end
		end
		Compose.cleanup(observation.observeProperty(rowFrame, "AbsoluteSize", updateSize))
		updateSize()
		local trailing: { RowAction } = {
			{
				id = "DeleteMessage",
				label = "Delete",
				role = "destructive",
				onActivate = function()
					model.deleteMessage(id)
				end,
			},
		}
		if isUser then
			table.insert(trailing, 1, {
				id = "EditMessage",
				label = "Edit",
				onActivate = function()
					chat.edit(id)
				end,
			})
		end
		return UI.RowActions {
			Name = "MessageActions_" .. id,
			Size = D2.fromScale(1, 1),
			content = function(): GuiObject
				return rowFrame
			end,
			trailing = trailing,
		}
	end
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
