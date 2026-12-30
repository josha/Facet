--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type OptionalNumberCell = typeof(require("@repo/tools/typecheck/aliases").OptionalNumberCell)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)

local rules = require("./tile_rules")

return function(ctx: ExampleContext)
	local RACK_SIZE = rules.RACK_SIZE
	local TURNS = rules.TURNS
	local GOAL = rules.GOAL
	local DEFAULT_SEED = rules.DEFAULT_SEED
	local UI, Compose, Host = ctx.UI, ctx.Compose, ctx.Host
	local UDim2, Vector2, Color3, Enum = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Color3, ctx.types.Enum
	local function paletteColor(use: Use, role: string): Color3
		local package = if ctx.theme then use(ctx.theme) else ctx.Facet.themes.neutralPackage()
		local mode = if ctx.themeMode then use(ctx.themeMode) else package.style.defaultTheme
		local chosen = package.style.themes[1]
		for _, candidate in package.style.themes do
			if candidate.name == mode then
				chosen = candidate
			end
		end
		local extra = (chosen.extra or {})[role]
		if chosen.colors[role] == nil and type(extra) == "table" then
			local r, g, b = extra.r, extra.g, extra.b
			if type(r) == "number" and type(g) == "number" and type(b) == "number" then
				return Color3.new(r, g, b)
			end
		end
		local rgb = chosen.colors[role] or chosen.colors.content
		return Color3.new(rgb.r, rgb.g, rgb.b)
	end

	local seedSig = Compose.cell(DEFAULT_SEED)
	local noLetters: { [string]: string } = {}
	local noPending: { [string]: string } = {}
	local noRack: { [number]: string } = {}
	local noOrigins: { [string]: number } = {}
	local boardSig = Compose.cell(noLetters)
	local pendingSig = Compose.cell(noPending)
	local rackSig = Compose.cell(noRack)
	local originSig = Compose.cell(noOrigins)
	type MovingTile = { id: number, letter: string, slot: number?, cell: string? }
	local noTiles: { MovingTile } = {}
	local movingTiles = Compose.cell(noTiles)
	local nextTileId = 0
	local function newMovingTile(letter: string, slot: number): MovingTile
		nextTileId += 1
		return { id = nextTileId, letter = letter, slot = slot }
	end
	local noSlot: number? = nil
	local selectedSig: OptionalNumberCell = Compose.cell(noSlot)
	local scoreSig = Compose.cell(0)
	local turnSig = Compose.cell(1)
	local phaseSig = Compose.cell("playing")
	local noticeSig = Compose.cell("")
	local bag: { string } = {}
	local bagAt = 1
	local opening: string? = nil
	local dealAttempts = 0
	local function playing(): boolean
		return phaseSig:peek() == "playing"
	end
	local function restart(seed: number?)
		local nextSeed = if seed ~= nil then math.floor(seed) else seedSig:peek()
		local rng = rules.makeRng(nextSeed)
		local dealt = rules.deal(rng)
		bag = dealt.bag
		bagAt = 1
		opening = dealt.opening
		dealAttempts = dealt.attempts
		local rack: { [number]: string } = {}
		for i = 1, RACK_SIZE do
			rack[i] = dealt.rack[i]
		end
		local visuals: { MovingTile } = {}
		for slot, letter in rack do
			table.insert(visuals, newMovingTile(letter, slot))
		end
		ctx.runtime:batch(function()
			movingTiles:set(visuals)
			seedSig:set(nextSeed)
			boardSig:set({})
			pendingSig:set({})
			originSig:set({})
			rackSig:set(rack)
			selectedSig:set(nil)
			scoreSig:set(0)
			turnSig:set(1)
			phaseSig:set("playing")
			noticeSig:set("")
		end)
	end
	local function selectSlot(slot: number)
		if not playing() then
			return
		end
		if rackSig:peek()[slot] == nil then
			return
		end
		ctx.runtime:batch(function()
			selectedSig:set(if selectedSig:peek() == slot then nil else slot)
			noticeSig:set("")
		end)
	end
	local function activateCell(r: number, c: number)
		if not playing() then
			return
		end
		if not rules.onBoard(r, c) then
			return
		end
		local key = rules.key(r, c)
		local slot = selectedSig:peek()
		local committed = boardSig:peek()[key]
		local pendingLetter = pendingSig:peek()[key]
		if slot == nil then
			if committed ~= nil then
				noticeSig:set(rules.SAY.committed)
				return
			end
			if pendingLetter ~= nil then
				local origin = table.clone(originSig:peek())
				local rack = table.clone(rackSig:peek())
				local pending = table.clone(pendingSig:peek())
				rack[origin[key]] = pendingLetter
				pending[key] = nil
				origin[key] = nil
				ctx.runtime:batch(function()
					rackSig:set(rack)
					pendingSig:set(pending)
					originSig:set(origin)
					noticeSig:set("")
				end)
				return
			end
			noticeSig:set(rules.SAY.nothingHeld)
			return
		end
		if committed ~= nil or pendingLetter ~= nil then
			noticeSig:set(rules.SAY.occupied)
			return
		end
		local letter = rackSig:peek()[slot]
		if letter == nil then
			return
		end
		local rack = table.clone(rackSig:peek())
		local pending = table.clone(pendingSig:peek())
		local origin = table.clone(originSig:peek())
		rack[slot] = nil
		pending[key] = letter
		origin[key] = slot
		ctx.runtime:batch(function()
			rackSig:set(rack)
			pendingSig:set(pending)
			originSig:set(origin)
			selectedSig:set(nil)
			noticeSig:set("")
		end)
	end
	local function undo()
		if not playing() then
			return
		end
		local pending = pendingSig:peek()
		if next(pending) == nil then
			noticeSig:set(rules.SAY.nothingPlaced)
			return
		end
		local rack = table.clone(rackSig:peek())
		local origin = originSig:peek()
		for key, letter in pending do
			rack[origin[key]] = letter
		end
		ctx.runtime:batch(function()
			rackSig:set(rack)
			pendingSig:set({})
			originSig:set({})
			selectedSig:set(nil)
			noticeSig:set("")
		end)
	end
	local function submit()
		if not playing() then
			return
		end
		local board = boardSig:peek()
		local pending = pendingSig:peek()
		local verdict = rules.validate(board, pending, turnSig:peek())
		if not verdict.ok then
			noticeSig:set(verdict.message)
			return
		end
		local nextBoard = table.clone(board)
		for key, letter in pending do
			nextBoard[key] = letter
		end
		local rack = table.clone(rackSig:peek())
		for slot = 1, RACK_SIZE do
			if rack[slot] == nil and bagAt <= #bag then
				rack[slot] = bag[bagAt]
				bagAt += 1
			end
		end
		local nextScore = scoreSig:peek() + (verdict.score or 0)
		local nextTurn = turnSig:peek() + 1
		local phase = "playing"
		if nextScore >= GOAL then
			phase = "won"
		elseif nextTurn > TURNS then
			phase = "lost"
		end
		ctx.runtime:batch(function()
			local visuals = table.clone(movingTiles:peek())
			local occupied: { [number]: boolean } = {}
			for index, tile in visuals do
				if tile.slot then
					local placed: string? = nil
					for key, slot in originSig:peek() do
						if slot == tile.slot then
							placed = key
						end
					end
					if placed then
						visuals[index] = { id = tile.id, letter = tile.letter, cell = placed }
					else
						occupied[tile.slot] = true
					end
				end
			end
			for slot, letter in rack do
				if not occupied[slot] then
					table.insert(visuals, newMovingTile(letter, slot))
				end
			end
			movingTiles:set(visuals)
			boardSig:set(nextBoard)
			pendingSig:set({})
			originSig:set({})
			rackSig:set(rack)
			selectedSig:set(nil)
			scoreSig:set(nextScore)
			turnSig:set(nextTurn)
			phaseSig:set(phase)
			noticeSig:set(verdict.message)
		end)
	end
	restart(DEFAULT_SEED)

	local function openingWord()
		return opening
	end
	local function attempts()
		return dealAttempts
	end

	return {
		UI = UI,
		Compose = Compose,
		Host = Host,
		UDim2 = UDim2,
		Vector2 = Vector2,
		Enum = Enum,
		paletteColor = paletteColor,
		seedSig = seedSig,
		boardSig = boardSig,
		pendingSig = pendingSig,
		rackSig = rackSig,
		originSig = originSig,
		movingTiles = movingTiles,
		selectedSig = selectedSig,
		scoreSig = scoreSig,
		turnSig = turnSig,
		phaseSig = phaseSig,
		noticeSig = noticeSig,
		openingWord = openingWord,
		attempts = attempts,
		playing = playing,
		restart = restart,
		selectSlot = selectSlot,
		activateCell = activateCell,
		undo = undo,
		submit = submit,
	}
end
