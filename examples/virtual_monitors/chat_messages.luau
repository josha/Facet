--!strict
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type CollectionStatus = typeof(require("@repo/tools/typecheck/aliases").CollectionStatus)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
local modelModule = require("./model")
local chatModule = require("./chat_model")
type Context = modelModule.Context
type TextExtras = modelModule.TextExtras
type Message = chatModule.Message
type Vote = chatModule.Vote

return function(ctx: Context)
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

	return {
		Compose = Compose,
		Host = Host,
		UI = UI,
		runtime = runtime,
		model = model,
		D2 = D2,
		V2 = V2,
		E = E,
		words = words,
		quiet = quiet,
		button = button,
		chat = chat,
		promptUsed = promptUsed,
		extent = extent,
		width = width,
		short = short,
		measured = measured,
		status = status,
		prompt = prompt,
		sparkle = sparkle,
		motion = motion,
		reduced = reduced,
		message = message,
	}
end
