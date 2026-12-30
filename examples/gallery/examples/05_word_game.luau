--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").NumberAlertAction)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)

type ReadOnlyString = typeof(require("@repo/tools/typecheck/aliases").StringReadOnlyValue)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)

local example = {}
example.title = "Word Guess"

local rules = require("./word_rules")
example.rules = rules
function example.build(ctx: ExampleContext)
	local parts = require("./word_round")(ctx)

	type Row = { letters: string, submitted: boolean, states: { string }? }
	local ROWS = parts.ROWS
	local COLS = parts.COLS
	local STATUS = parts.STATUS
	local TILE_MARK = parts.TILE_MARK
	local KEY_MARK = parts.KEY_MARK
	local KEYBOARD = parts.KEYBOARD
	local tileState = parts.tileState
	local UI = parts.UI
	local Compose = parts.Compose
	local Host = parts.Host
	local UDim2 = parts.UDim2
	local Vector2 = parts.Vector2
	local Enum = parts.Enum
	local theme = parts.theme
	local rowsSig = parts.rowsSig
	local activeSig = parts.activeSig
	local keysSig = parts.keysSig
	local phaseSig = parts.phaseSig
	local noticeSig = parts.noticeSig
	local seedSig = parts.seedSig
	local solutionSig = parts.solutionSig
	local playingSig = parts.playingSig
	local resultOpen = parts.resultOpen
	local resultMessage = parts.resultMessage
	local resultTitle = parts.resultTitle
	local typeLetter = parts.typeLetter
	local backspace = parts.backspace
	local closeResults = parts.closeResults
	local restart = parts.restart
	local submit = parts.submit
	local statusSig: ReadOnlyString? = nil
	local tileStateOf: { [string]: ReadOnlyString } = {}
	local keyPathByLetter: { [string]: string } = {}
	local function statusTag(node: Instance, state: ReadOnlyString): Instance
		local previous: string? = nil
		Compose.watch(function(use: Use)
			local value = use(state)
			local status = if value ~= nil then STATUS[value] else nil
			local tag = if status ~= nil then `facet-status-{status}` else nil
			if tag == previous then
				return
			end
			if previous ~= nil then
				node:RemoveTag(previous)
			end
			if tag ~= nil then
				node:AddTag(tag)
			end
			previous = tag
		end)
		return node
	end

	local function measure(name: string, sample: string, size: number)
		local probe = UI.Text(name)({
			Visible = false,
			text = sample,
			TextSize = size,
			Size = UDim2.new(),
			AutomaticSize = Enum.AutomaticSize.XY,
		})
		local bounds = Compose.cell(Vector2.zero)
		if probe:IsA("TextLabel") then
			local label = probe
			bounds:set(label.TextBounds)
			local connection = label:GetPropertyChangedSignal("TextBounds"):Connect(function()
				bounds:set(label.TextBounds)
			end)
			Compose.cleanup(function()
				connection:Disconnect()
			end)
		end
		return probe, bounds
	end

	local function WordGame()
		local sheet = ctx.Facet.themes.createStyleSheet(ctx.runtime, theme, {
			name = "WordGuessColors",
			types = if ctx.types.Font then ctx.types else nil,
			theme = ctx.themeMode,
			motionLevel = ctx.motionPreference,
		})
		local letterProbe, letterBounds = measure("LetterMeasure", "W", 24)
		local markProbe, markBounds = measure("MarkMeasure", "~", 12)
		local markHeight = Compose.formula(function(use: Use): number
			local bounds: Vector2 = use(markBounds)
			return math.max(14, math.ceil(bounds.Y))
		end)
		local tiles: { Child } = {}
		for r = 1, ROWS do
			for c = 1, COLS do
				local rr, cc = r, c
				local state = Compose.formula(function(use: Use)
					return tileState(use(rowsSig), use(activeSig), rr, cc)
				end)
				tileStateOf[`{rr}:{cc}`] = state
				local fill = Host.Frame "fill" {
					Size = UDim2.fromScale(1, 1),
					Host.UICorner {},
					UI.Text "ch" {
						text = function(use: Use)
							return use(rowsSig)[rr].letters:sub(cc, cc)
						end,
						TextSize = 24,
						AutomaticSize = Enum.AutomaticSize.None,
						Size = function(use: Use)
							return UDim2.new(1, 0, 1, -use(markHeight))
						end,
						textAlign = "center",
					},
					UI.Text "mark" {
						text = function(use: Use)
							return TILE_MARK[use(state)]
						end,
						TextSize = 12,
						AutomaticSize = Enum.AutomaticSize.None,
						Position = function(use: Use)
							return UDim2.new(0, 0, 1, -use(markHeight))
						end,
						Size = function(use: Use)
							return UDim2.new(1, 0, 0, use(markHeight))
						end,
						textAlign = "center",
					},
				}
				fill:AddTag("facet-control")
				statusTag(fill, state)
				local outline = Host.UIStroke "Cursor" {
					Thickness = 1,
					Transparency = 0.35,
					Enabled = function(use: Use)
						return use(playingSig) and use(state) == "caret"
					end,
				}
				outline:AddTag("facet-status-ring")
				local typedRing = Host.UIStroke "TypedRing" { Thickness = 2 }
				typedRing:AddTag("facet-status-ring")
				local typed = Host.Frame "Typed" {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Visible = function(use: Use)
						return use(state) == "filled"
					end,
					Host.UICorner {},
					typedRing,
				}
				typed:AddTag("facet-status-neutral")
				local tile = UI.ZStack(`tile{r}_{c}`)({
					width = "fill",
					height = "fill",
					fill,
					typed,
					outline,
					Host.UICorner {},
				})
				tile:AddTag("facet-status-accent")
				table.insert(tiles, tile)
			end
		end
		local keyRows: { Child } = {}
		for ri, keys in KEYBOARD do
			local units = #keys
			local row: { Child } = {}
			for _, key in keys do
				local isCommand = key == "Enter" or key == "Back"
				local state = Compose.formula(function(use: Use): string
					return if isCommand then "" else use(keysSig)[key] or "unknown"
				end)
				local button = UI.Button("key_" .. key)({
					if ri ~= 3 then nil elseif isCommand then UI.fill(1.5) else UI.fill(),
					Size = if ri == 3
						then UDim2.fromOffset(0, 44)
						else UDim2.new(1 / units, -math.ceil(4 * (units - 1) / units), 0, 44),
					AutomaticSize = Enum.AutomaticSize.None,
					target = "inline",
					TextSize = if isCommand then 14 else 16,
					enabled = playingSig,
					label = function(use: Use): string
						return if key == "Enter"
							then "Enter"
							elseif key == "Back" then "Delete"
							else key .. (KEY_MARK[assert(use(state))] or "")
					end,
					onActivate = function()
						if key == "Enter" then
							submit()
						elseif key == "Back" then
							backspace()
						else
							typeLetter(key)
						end
					end,
				})
				statusTag(button, state)
				table.insert(row, button)
				keyPathByLetter[key] = `/WordGuess/page/kb/kbrow{ri}/key_{key}`
			end
			table.insert(keyRows, UI.HStack("kbrow" .. ri)({ width = "fill", gap = "xs", table.unpack(row) }))
		end
		local status = Compose.formula(function(use: Use): string
			local notice = use(noticeSig)
			if notice ~= "" then
				return notice
			end
			return `Guess the six-letter word — row {math.min(use(activeSig), ROWS)} of {ROWS}.`
		end)
		statusSig = status
		return UI.ScrollView "page" {
			gap = "s",
			align = "center",
			sheet,
			Host.StyleLink { StyleSheet = Compose.static(sheet) },
			UI.Text "Title" { text = "Word Guess", textRole = "title" },
			UI.Text "Status" {
				text = status,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				TextWrapped = true,
				textAlign = "center",
			},
			UI.Grid "board" {
				columns = COLS,
				gap = "xs",
				cellHeight = function(use: Use): number
					local bounds: Vector2 = use(letterBounds)
					local mark: number = use(markHeight)
					return math.max(48, math.ceil(bounds.Y) + mark + 4)
				end,
				width = COLS * 52 - 4,
				table.unpack(tiles),
			},
			letterProbe,
			markProbe,
			UI.Text "Legend" {
				text = "v exact spot   ~ different spot   x absent",
				textRole = "caption",
			},
			UI.VStack "kb" { width = "fill", maxWidth = 640, gap = "s", table.unpack(keyRows) },
			UI.Button "Restart" {
				label = "New game",
				enabled = function(use: Use): boolean
					return not use(resultOpen)
				end,
				onActivate = function()
					restart()
				end,
			},
		}
	end

	local bindings: { Child } = {}
	for i = 0, 25 do
		local letter = string.char(65 + i)
		table.insert(
			bindings,
			Host.InputAction {
				Name = "Type_" .. letter,
				Type = Enum.InputActionType.Bool,
				Pressed = function()
					typeLetter(letter)
				end,
				Host.InputBinding { KeyCode = assert(Enum.KeyCode:FromName(letter)) },
			}
		)
	end
	table.insert(
		bindings,
		Host.InputAction "Submit" {
			Type = Enum.InputActionType.Bool,
			Pressed = submit,
			Host.InputBinding { KeyCode = Enum.KeyCode.Return },
		}
	)
	table.insert(
		bindings,
		Host.InputAction "Backspace" {
			Type = Enum.InputActionType.Bool,
			Pressed = backspace,
			Host.InputBinding { KeyCode = Enum.KeyCode.Backspace },
		}
	)
	Host.InputContext "WordGameInput" {
		Parent = ctx.inputTarget,
		Priority = 2000,
		Sink = true,
		table.unpack(bindings),
	}

	local resultActions: { AlertAction } = {
		{ id = "Again", label = "New game", onActivate = restart },
		{ id = "Close", label = "Close", role = "cancel", onActivate = closeResults },
	}
	return {
		title = example.title,
		screen = function()
			return UI.Screen "WordGuess" {
				WordGame(),
				UI.Alert "WordGuessResult" {
					isPresented = resultOpen,
					title = resultTitle,
					message = resultMessage,
					actions = resultActions,
				},
			}
		end,
		rules = rules,
		press = function(keyCode: string)
			if keyCode == "Return" then
				submit()
			elseif keyCode == "Backspace" then
				backspace()
			else
				typeLetter(keyCode)
			end
		end,
		row = function(i: number): string
			return rowsSig:peek()[i].letters
		end,
		state = function(r: number, c: number): string
			return tileState(rowsSig:peek(), activeSig:peek(), r, c)
		end,
		mark = function(r: number, c: number): string
			return TILE_MARK[tileStateOf[`{r}:{c}`]:peek()]
		end,
		keyState = function(letter: string): string?
			return keysSig:peek()[letter]
		end,
		activeRow = function(): number
			return activeSig:peek()
		end,
		phase = function(): string
			return phaseSig:peek()
		end,
		won = function(): boolean
			return phaseSig:peek() == "won"
		end,
		lost = function(): boolean
			return phaseSig:peek() == "lost"
		end,
		status = function(): string
			return assert(statusSig):peek()
		end,
		seed = function(): number
			return seedSig:peek()
		end,
		solution = function(): string
			return solutionSig:peek()
		end,
		resultsOpen = function(): boolean
			return resultOpen:peek()
		end,
		restart = restart,
		keyPath = function(letter: string): string
			return keyPathByLetter[letter]
		end,
		tilePath = function(r: number, c: number): string
			return `/WordGuess/page/board/tile{r}_{c}`
		end,
		dispose = function()
			closeResults()
		end,
	}
end
return example
