--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)

type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)

local rules = require("./tile_rules")

local example = {}
example.title = "Crossword (Scrabble-style)"

example.rules = rules
local letterAt = rules.letterAt
export type Deal = rules.Deal
export type Made = rules.Made
export type Verdict = rules.Verdict
type Tint = { role: string, blend: number }
local cellStyle = require("./tile_style")
local CELL_TINT, CELL_SURFACE, CELL_MARK = cellStyle.tint, cellStyle.surface, cellStyle.mark
function example.build(ctx: ExampleContext)
	type MovingTile = { id: number, letter: string, slot: number?, cell: string? }

	local SIZE = rules.SIZE
	local CENTRE = rules.CENTRE
	local RACK_SIZE = rules.RACK_SIZE
	local TURNS = rules.TURNS
	local GOAL = rules.GOAL
	local DEFAULT_SEED = rules.DEFAULT_SEED
	local parts = require("./tile_round")(ctx)
	local UI = parts.UI
	local Compose = parts.Compose
	local Host = parts.Host
	local UDim2 = parts.UDim2
	local Vector2 = parts.Vector2
	local Enum = parts.Enum
	local paletteColor = parts.paletteColor
	local seedSig = parts.seedSig
	local boardSig = parts.boardSig
	local pendingSig = parts.pendingSig
	local rackSig = parts.rackSig
	local originSig = parts.originSig
	local movingTiles = parts.movingTiles
	local selectedSig = parts.selectedSig
	local scoreSig = parts.scoreSig
	local turnSig = parts.turnSig
	local phaseSig = parts.phaseSig
	local noticeSig = parts.noticeSig
	local openingWord = parts.openingWord
	local attempts = parts.attempts
	local restart = parts.restart
	local selectSlot = parts.selectSlot
	local activateCell = parts.activateCell
	local undo = parts.undo
	local submit = parts.submit
	local turnsLeftSig: ReadOnlyValue<number>? = nil
	local scoreTextSig: ReadOnlyValue<string>? = nil
	local progressTextSig: ReadOnlyValue<string>? = nil
	local verdictSigOf: ReadOnlyValue<Verdict?>? = nil
	local wordTextSig: ReadOnlyValue<string>? = nil
	local hintTextSig: ReadOnlyValue<string>? = nil
	local cellStateOf: { [string]: ReadOnlyValue<string> } = {}
	local function Crossword()
		local turnsLeft = Compose.formula(function(use: Use)
			return math.max(0, TURNS - (use(turnSig) - 1))
		end)
		local scoreText = Compose.formula(function(use: Use)
			return `{use(scoreSig)} of {GOAL} points`
		end)
		local progressText = Compose.formula(function(use: Use)
			local left = use(turnsLeft)
			return `{left} {if left == 1 then "turn" else "turns"} left`
		end)
		local verdictSig = Compose.formula(function(use: Use): Verdict?
			local pending = use(pendingSig)
			if next(pending) == nil then
				return nil
			end
			return rules.validate(use(boardSig), pending, use(turnSig))
		end)
		local wordText = Compose.formula(function(use: Use): string
			local notice = use(noticeSig)
			if notice ~= "" then
				return notice
			end
			local verdict: Verdict? = use(verdictSig)
			if verdict == nil then
				return "No tiles placed this turn."
			end
			return verdict.message
		end)
		local hintText = Compose.formula(function(use: Use): string
			local phase = use(phaseSig)
			if phase == "won" then
				return `You reached {use(scoreSig)} points in {use(turnSig) - 1} of {TURNS} turns — you win! `
					.. "Press Start over to play again."
			elseif phase == "lost" then
				return `Out of turns at {use(scoreSig)} of {GOAL} points. Press Start over to play again.`
			end
			local slot = use(selectedSig)
			if slot ~= nil then
				return `Placing {use(rackSig)[slot]} — choose a square.`
			end
			if use(turnSig) <= 1 and next(use(boardSig)) == nil then
				return "Cover the starred square with a word to begin."
			end
			return "Pick a letter from your rack, then choose a square."
		end)
		turnsLeftSig, scoreTextSig, progressTextSig = turnsLeft, scoreText, progressText
		verdictSigOf, wordTextSig, hintTextSig = verdictSig, wordText, hintText
		local boardSlots: { [string]: GuiObject } = {}
		local rackSlots: { [number]: GuiObject } = {}
		local cells: { Child } = {}
		for r = 1, SIZE do
			for c = 1, SIZE do
				local rr, cc = r, c
				local key = rules.key(r, c)
				local state = Compose.formula(function(use: Use)
					if use(pendingSig)[key] ~= nil then
						return "pending"
					end
					if use(boardSig)[key] ~= nil then
						return "committed"
					end
					if rules.legalCells(use(boardSig), use(pendingSig), use(turnSig))[key] then
						return if rr == CENTRE and cc == CENTRE then "centre" else "legal"
					end
					return if rr == CENTRE and cc == CENTRE then "centre" else "idle"
				end)
				cellStateOf[key] = state
				local label = Compose.formula(function(use: Use)
					return letterAt(use(boardSig), use(pendingSig), rr, cc) or ""
				end)
				local tint = Compose.formula(function(use: Use)
					return CELL_TINT[use(state)]
				end)
				local surface = Compose.formula(function(use: Use)
					return CELL_SURFACE[use(state)]
				end)
				local mark = Compose.formula(function(use: Use)
					return CELL_MARK[use(state)]
				end)
				table.insert(
					cells,
					(function()
						local node = UI.ZStack(`cell{r}_{c}`)({
							width = 44,
							height = 44,
							UI.Text "mark" { text = mark, textRole = "caption" },
							UI.Button "tap" {
								Size = UDim2.fromScale(1, 1),
								label = function(use: Use)
									return use(mark)
								end,
								name = function(use: Use)
									local letter = use(label)
									local base = if letter ~= ""
										then `Row {r}, column {c}, {letter}`
										else `Row {r}, column {c}`
									local current = use(state)
									return if current == "pending"
										then base .. ", not submitted"
										elseif current == "centre" then base .. ", start square"
										else base
								end,
								BackgroundColor3 = function(use: Use)
									local cellTint = use(tint)
									return paletteColor(use, "surface"):Lerp(
										paletteColor(use, cellTint.role),
										cellTint.blend
									)
								end,
								TextColor3 = function(use: Use)
									return paletteColor(use, "contentStrong")
								end,
								TextSize = 16,
								onActivate = function()
									activateCell(rr, cc)
								end,
								Host.UIStroke "Outline" {
									ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
									Color = function(use: Use)
										return paletteColor(use, "contentStrong")
									end,
									Thickness = 2,
									Enabled = function(use: Use)
										return use(surface) == CELL_SURFACE.pending
									end,
								},
								Host.UIPadding {},
							},
						})
						boardSlots[key] = node
						return node
					end)()
				)
			end
		end
		local rackTiles: { Child } = {}
		for i = 1, RACK_SIZE do
			local slot = i
			local letter = Compose.formula(function(use: Use)
				return use(rackSig)[slot]
			end)
			local label = Compose.formula(function(use: Use)
				return use(letter) or "·"
			end)
			local enabled = Compose.formula(function(use: Use)
				return use(letter) ~= nil and use(phaseSig) == "playing"
			end)
			local isSelected = Compose.formula(function(use: Use)
				return use(selectedSig) == slot
			end)
			table.insert(
				rackTiles,
				UI.Button("rt" .. i)({
					ref = function(node: TextButton)
						rackSlots[slot] = node
					end,
					AutomaticSize = Enum.AutomaticSize.None,
					label = "·",
					name = label,
					enabled = enabled,
					selected = isSelected,
					TextSize = 16,
					onActivate = function()
						selectSlot(slot)
					end,
				})
			)
		end
		return UI.Screen "TileGame" {
			align = "center",
			UI.ScrollView "Page" {
				gap = "s",
				align = "stretch",
				maxWidth = 480,
				UI.Text "Title" { text = "Facet Crossword", textRole = "title", TextWrapped = true },
				UI.HStack "Stats" {
					wrap = true,
					gap = "m",
					width = "fill",
					UI.Text "Score" { text = scoreText },
					UI.Text "Progress" { text = progressText },
				},
				UI.Text "Hint" { text = hintText, TextWrapped = true },
				UI.Text "Word" { text = wordText, TextWrapped = true },
				UI.Grid "board" {
					columns = SIZE,
					gap = "xs",
					aspectRatio = 1,
					table.unpack(cells),
				},
				UI.Text "RackLabel" { text = "Your rack", TextWrapped = true },
				UI.Grid "rack" {
					columns = RACK_SIZE,
					gap = "xs",
					cellHeight = 56,
					table.unpack(rackTiles),
				},
				Compose.OrderedCollection {
					from = movingTiles,
					key = function(tile: MovingTile)
						return tile.id
					end,
					render = function(item: ReadOnlyValue<MovingTile>)
						return UI.Travel {
							destination = function(use: Use): GuiObject
								local tile = use(item)
								if tile.cell then
									return assert(boardSlots[tile.cell])
								end
								for key, slot in use(originSig) do
									if slot == tile.slot then
										return assert(boardSlots[key])
									end
								end
								return assert(rackSlots[assert(tile.slot)])
							end,
							content = function(): GuiObject
								return Host.Frame {
									Name = `movingTileBox{item:peek().id}`,
									BackgroundTransparency = 1,
									Size = UDim2.fromScale(1, 1),
									UI.Text {
										Name = `movingTile{item:peek().id}`,
										text = item:peek().letter,
										BackgroundTransparency = 1,
										TextSize = 16,
										AnchorPoint = Vector2.new(0.5, 0.5),
										Position = UDim2.fromScale(0.5, 0.5),
									},
								}
							end,
						}
					end,
				},
				UI.HStack "Actions" {
					gap = "s",
					width = "fill",
					UI.Button "Submit" { label = "Submit word", onActivate = submit, UI.fill() },
					UI.Button "Undo" { label = "Undo turn", onActivate = undo, UI.fill() },
				},
				UI.Button "Reset" {
					label = "Start over",
					onActivate = function()
						restart(DEFAULT_SEED)
					end,
				},
			},
		}
	end

	local focusedCell = function(): (number?, number?)
		local node = ctx.guiService and ctx.guiService.SelectedObject
		local path = if node then node:GetFullName():gsub("%.", "/") else nil
		if type(path) ~= "string" then
			return nil, nil
		end
		local r, c = string.match(path, "/board/cell(%d+)_(%d+)/tap$")
		if r == nil then
			return nil, nil
		end
		return tonumber(r), tonumber(c)
	end
	local function typeLetter(letter: string)
		local r, c = focusedCell()
		if r == nil or c == nil then
			return
		end
		local rack = rackSig:peek()
		for slot = 1, RACK_SIZE do
			if rack[slot] == letter then
				selectedSig:set(slot)
				activateCell(r, c)
				return
			end
		end
		noticeSig:set(`There is no {letter} on your rack.`)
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
	Host.InputContext "CrosswordInput" {
		Parent = ctx.inputTarget,
		Priority = 2000,
		Sink = true,
		table.unpack(bindings),
	}

	return {
		title = example.title,
		screen = Crossword,
		rules = rules,
		press = function(keyCode: string)
			typeLetter(keyCode)
		end,
		select = function(slot: unknown): boolean?
			if type(slot) == "number" then
				selectSlot(slot)
			end
			return nil
		end,
		place = activateCell,
		submit = submit,
		undo = undo,
		reset = function(seed: number?)
			restart(seed or DEFAULT_SEED)
		end,
		seed = function(): number
			return seedSig:peek()
		end,
		opening = function(): string?
			return openingWord()
		end,
		dealAttempts = function(): number
			return attempts()
		end,
		letterAt = function(r: number, c: number): string?
			return letterAt(boardSig:peek(), pendingSig:peek(), r, c)
		end,
		committedAt = function(r: number, c: number): string?
			return boardSig:peek()[rules.key(r, c)]
		end,
		pendingAt = function(r: number, c: number): string?
			return pendingSig:peek()[rules.key(r, c)]
		end,
		cellState = function(r: number, c: number): string
			return cellStateOf[rules.key(r, c)]:peek()
		end,
		cellTint = function(r: number, c: number): Tint
			return CELL_TINT[cellStateOf[rules.key(r, c)]:peek()]
		end,
		cellSurface = function(r: number, c: number): string
			return CELL_SURFACE[cellStateOf[rules.key(r, c)]:peek()]
		end,
		cellMark = function(r: number, c: number): string
			return CELL_MARK[cellStateOf[rules.key(r, c)]:peek()]
		end,
		rackLetter = function(slot: number): string?
			return rackSig:peek()[slot]
		end,
		rackCount = function(): number
			local n = 0
			for slot = 1, RACK_SIZE do
				if rackSig:peek()[slot] ~= nil then
					n += 1
				end
			end
			return n
		end,
		selected = function(): number?
			return selectedSig:peek()
		end,
		score = function(): number
			return scoreSig:peek()
		end,
		turn = function(): number
			return turnSig:peek()
		end,
		turnsLeft = function(): number
			return assert(turnsLeftSig):peek()
		end,
		phase = function(): string
			return phaseSig:peek()
		end,
		hintText = function(): string
			return assert(hintTextSig):peek()
		end,
		wordText = function(): string
			return assert(wordTextSig):peek()
		end,
		scoreText = function(): string
			return assert(scoreTextSig):peek()
		end,
		progressText = function(): string
			return assert(progressTextSig):peek()
		end,
		verdict = function(): Verdict?
			return assert(verdictSigOf):peek()
		end,
		dump = function(): string
			local out: { string } = {}
			for r = 1, SIZE do
				local row: { string } = {}
				for c = 1, SIZE do
					table.insert(row, letterAt(boardSig:peek(), pendingSig:peek(), r, c) or ".")
				end
				table.insert(out, table.concat(row))
			end
			local rack: { string } = {}
			for slot = 1, RACK_SIZE do
				table.insert(rack, rackSig:peek()[slot] or ".")
			end
			return table.concat(out, "/")
				.. `|rack={table.concat(rack)}|score={scoreSig:peek()}|turn={turnSig:peek()}|phase={phaseSig:peek()}`
		end,
		cellPath = function(r: number, c: number): string
			return `/TileGame/Page/board/cell{r}_{c}/tap`
		end,
		platePath = function(r: number, c: number): string
			return `/TileGame/Page/board/cell{r}_{c}/plate`
		end,
		markPath = function(r: number, c: number): string
			return `/TileGame/Page/board/cell{r}_{c}/mark`
		end,
		rackPath = function(slot: number): string
			return `/TileGame/Page/rack/rt{slot}`
		end,
		hintPath = "/TileGame/Page/Hint",
		wordPath = "/TileGame/Page/Word",
		submitPath = "/TileGame/Page/Actions/Submit",
		undoPath = "/TileGame/Page/Actions/Undo",
		resetPath = "/TileGame/Page/Reset",
		dispose = function() end,
	}
end
return example
