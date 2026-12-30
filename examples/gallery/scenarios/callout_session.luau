--!strict
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type ExampleContext = typeof(require("@repo/examples/types").Context)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type Mark = { id: string, requested: BooleanCell, showing: BooleanCell, retired: BooleanCell }

local COPY = {
	title = "Two plates, and who raised them",
	intro = "A tooltip is pulled by the player and shows nothing on touch. A coach mark is pushed by the app and shows on every input class.",
	plus = "+",
	plusName = "Post to Marketplace",
	share = "Share",
	tipTitle = "Post Avatars to Marketplace",
	tipSub = "Anyone can wear it",
	secondTitle = "Share your build",
	secondSub = "Friends can try it on",
	dismiss = "Got it",
	show = "Show the coach mark",
	showSecond = "Ask for a second one",
	use = "I used the feature",
	reset = "Start a fresh session",
	resetNote = "A retired coach mark never comes back — that is the contract, not a bug. The only thing that brings one back is a new session, so this button is what a new session IS: the save file is cleared and a fresh pair of coach marks is built. Without it this screen could be tested exactly once per launch.",
	pressed = "Presses on the + underneath: ",
	queueTitle = "The queue",
	stateTitle = "What the framework reports",
	saveTitle = "What THIS app chose to save",
	saveNothing = "nothing yet — the framework has written none of it",
	helpTitle = "Help is pulled, and it is never the only route",
	helpPlus = "Posts this avatar to the Marketplace",
	helpShare = "Shares this build with your friends",
	helpNote = "Hover the two buttons above with a pointer, or put the ring on them. On touch neither says anything — which is why both sentences are also printed here: Posts this avatar to the Marketplace. Shares this build with your friends.",
	note = "The coach mark never blocks: the + keeps counting presses underneath it, and one arrow press reaches the Got it row.",
}

return function(ctx: ExampleContext)
	local UI, Compose: ComposeModule = ctx.UI, ctx.Compose
	local Host = ctx.Host
	local nativeTypes = ctx.types
	local UDim, UDim2, Vector2, Color3, Enum =
		nativeTypes.UDim, nativeTypes.UDim2, nativeTypes.Vector2, nativeTypes.Color3, nativeTypes.Enum

	local seen = Compose.cell(false)
	local featureUsed = Compose.cell(false)
	local saved = Compose.cell(COPY.saveNothing)
	local reported = Compose.cell("—")
	local presses = Compose.cell(0)
	local pressLine = Compose.formula(function(use: Use)
		return COPY.pressed .. tostring(use(presses))
	end)

	local function plate(title: string, sub: string): Frame
		return Host.Frame "Body" {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Host.UIListLayout {
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 4),
			},
			UI.Text "Title" {
				LayoutOrder = 1,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				text = title,
				textRole = "body",
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				textAlign = "start",
			},
			UI.Text "Sub" {
				LayoutOrder = 2,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				text = sub,
				textRole = "caption",
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				textAlign = "start",
			},
		}
	end

	local generation = Compose.cell(1)

	local function mark(id: string): Mark
		return {
			id = id,
			requested = Compose.cell(false),
			showing = Compose.cell(false),
			retired = Compose.cell(false),
		}
	end
	local tip, second = mark("AvatarTip"), mark("ShareTip")
	local function stateOf(entry: Mark): string
		if entry.retired:peek() then
			return "retired"
		elseif entry.showing:peek() then
			return "showing"
		elseif entry.requested:peek() then
			return "queued"
		end
		return "waiting"
	end
	local function ask(entry: Mark)
		if not entry.retired:peek() then
			entry.requested:set(true)
		end
	end
	local function callbacks(entry: Mark, onRetire: (string) -> ())
		return {
			onShow = function()
				entry.showing:set(true)
			end,
			onHide = function(reason: string)
				entry.showing:set(false)

				if reason ~= "hidden" then
					entry.requested:set(false)
				end
			end,
			onRetire = function(reason: string)
				entry.retired:set(true)
				entry.requested:set(false)
				onRetire(reason)
			end,
		}
	end

	local function avatarTip()
		local events = callbacks(tip, function(reason: string)
			reported:set(reason)

			seen:set(true)
			saved:set(`seen = true (because the framework reported "{reason}")`)
		end)
		local anchor = UI.Button "Plus" {
			label = COPY.plus,
			name = COPY.plusName,
			help = COPY.helpPlus,
			onActivate = function()
				presses:set(presses:peek() + 1)
			end,
		}
		return Host.Frame "PlusSlot" {
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Host.UIListLayout {
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 0),
			},
			anchor,
			Compose.keyed({
				from = function(use: Use)
					return { use(generation) }
				end,
				render = function(): GuiObject
					return UI.Callout "AvatarTip" {
						LayoutOrder = 2,
						anchor = anchor,
						content = function(): Instance
							return plate(COPY.tipTitle, COPY.tipSub)
						end,
						dismissLabel = COPY.dismiss,
						isPresented = tip.requested,
						seen = seen,
						featureUsed = featureUsed,
						priority = 1,
						onShow = events.onShow,
						onHide = events.onHide,
						onRetire = events.onRetire,
						AnchorPoint = Vector2.new(0, 0),
						Position = UDim2.new(0, 0, 0, 0),
					}
				end,
			}),
		}
	end

	local function shareTip()
		local events = callbacks(second, function() end)
		local anchor = UI.Button "Share" {
			label = COPY.share,
			help = COPY.helpShare,
			onActivate = function() end,
		}
		return Host.Frame "ShareSlot" {
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.new(0, 0, 0, 0),
			Host.UIListLayout {
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 0),
			},
			anchor,
			Compose.keyed({
				from = function(use: Use)
					return { use(generation) }
				end,
				render = function(): GuiObject
					return UI.Callout "ShareTip" {
						LayoutOrder = 2,
						anchor = anchor,
						content = function(): Instance
							return plate(COPY.secondTitle, COPY.secondSub)
						end,
						dismissLabel = COPY.dismiss,
						isPresented = second.requested,
						priority = 0,
						onShow = events.onShow,
						onHide = events.onHide,
						onRetire = events.onRetire,
						AnchorPoint = Vector2.new(0, 0),
						Position = UDim2.new(0, 0, 0, 0),
					}
				end,
			}),
		}
	end

	local queueLine = Compose.cell("—")
	local stateLine = Compose.cell("—")
	local function queue()
		local showing, waiting
		for _, entry in { tip, second } do
			if entry.showing:peek() then
				showing = entry.id
			elseif entry.requested:peek() then
				waiting = entry.id
			end
		end
		return {
			showing = showing,
			waiting = waiting,
			text = `Showing: {showing or "none"}; waiting: {waiting or "none"}`,
		}
	end
	local function readState()
		queueLine:set(queue().text)
		stateLine:set(`{tip.id}: {stateOf(tip)}\n{second.id}: {stateOf(second)}`)
	end
	Compose.watch(function(use: Use)
		for _, entry in { tip, second } do
			use(entry.retired)
			use(entry.showing)
			use(entry.requested)
		end
		readState()
	end)

	local function resetSession()
		seen:set(false)
		featureUsed:set(false)
		saved:set(COPY.saveNothing)
		reported:set("—")
		for _, entry in { tip, second } do
			entry.requested:set(false)
			entry.showing:set(false)
			entry.retired:set(false)
		end
		generation:set(generation:peek() + 1)
	end

	local function pick(id: string, label: string, onPress: () -> ()): TextButton
		return UI.Button {
			Name = id,
			label = label,
			onActivate = function()
				onPress()
				readState()
			end,
		}
	end

	return {
		UI = UI,
		Host = Host,
		UDim = UDim,
		UDim2 = UDim2,
		Enum = Enum,
		seen = seen,
		featureUsed = featureUsed,
		saved = saved,
		reported = reported,
		presses = presses,
		pressLine = pressLine,
		generation = generation,
		tip = tip,
		second = second,
		stateOf = stateOf,
		ask = ask,
		avatarTip = avatarTip,
		shareTip = shareTip,
		queueLine = queueLine,
		stateLine = stateLine,
		queue = queue,
		readState = readState,
		resetSession = resetSession,
		pick = pick,
	}
end
