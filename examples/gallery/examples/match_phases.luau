--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
local ROWS = 6
local COLS = 6
local PHASE_SECONDS: { [string]: number } = {
	swap = 0.2,
	revert = 0.2,
	mark = 0.16,
	remove = 0.24,
	gravity = 0.26,
	refill = 0.1,
	land = 0.26,
}

type Tile = {
	id: number,
	kind: string,
	row: number,
	col: number,
	spawnRow: number?,
	setKind: ((string) -> ())?,
	setPosition: (({ row: number, col: number }) -> ())?,
	setMarked: ((boolean) -> ())?,
	setLeaving: ((boolean) -> ())?,
	hit: GuiObject?,
}

return function(ctx: ExampleContext, runService: () -> RunService)
	local gridState = require("./match_board")(ctx)
	local cellOf = gridState.cellOf
	local Compose = gridState.Compose
	local nextKind = gridState.nextKind
	local dealKinds = gridState.dealKinds
	local board = gridState.board
	local newTile = gridState.newTile
	local findMatches = gridState.findMatches
	local hasLegalMove = gridState.hasLegalMove
	local leaving = gridState.leaving
	local publish = gridState.publish
	local syncPositions = gridState.syncPositions
	local score = gridState.score
	local moves = gridState.moves
	local message = gridState.message
	local resolving = gridState.resolving
	local selected = gridState.selected
	local tilesById = gridState.tilesById
	local resetRng = gridState.resetRng
	local function dealBoard()
		local grid = dealKinds()
		table.clear(tilesById)
		table.clear(leaving)
		for r = 1, ROWS do
			for c = 1, COLS do
				local tile = newTile(grid[r][c], r, c)
				board[r][c] = tile
				tilesById[tile.id] = tile
			end
		end
		publish()
	end
	dealBoard()
	local phase = "idle"
	local elapsed = 0
	local phaseLog: { string } = {}
	local pendingSwap: { number }? = nil
	local unsubTick: (() -> ())? = nil
	local enterPhase: (name: string) -> ()
	local function stopTicking()
		if unsubTick ~= nil then
			unsubTick()
			unsubTick = nil
		end
	end
	Compose.cleanup(stopTicking)
	local function tileAt(r: number, c: number): Tile?
		return board[r][c]
	end
	local clearedThisRun = 0
	local swapScored = false
	local function settleMessage()
		if not swapScored then
			return
		end
		local cleared = clearedThisRun
		message:set(`Cleared {cleared} tiles.`)
		if not hasLegalMove() then
			dealBoard()
			message:set(`Cleared {cleared} tiles — no moves left, so the board was re-dealt.`)
		end
	end
	local PHASE_ACTION: { [string]: () -> () } = {
		swap = function()
			local move = assert(pendingSwap)
			ctx.runtime:batch(function()
				local a, b = assert(tileAt(move[1], move[2])), assert(tileAt(move[3], move[4]))
				a.row, a.col, b.row, b.col = b.row, b.col, a.row, a.col
				board[a.row][a.col], board[b.row][b.col] = a, b
				syncPositions()
				publish()
			end)
		end,
		revert = function()
			local move = assert(pendingSwap)
			ctx.runtime:batch(function()
				local a, b = assert(tileAt(move[1], move[2])), assert(tileAt(move[3], move[4]))
				a.row, a.col, b.row, b.col = b.row, b.col, a.row, a.col
				board[a.row][a.col], board[b.row][b.col] = a, b
				syncPositions()
				publish()
			end)
			message:set("That swap makes no run of three. Try a different pair.")
		end,
		mark = function()
			for key in findMatches() do
				local r, c = cellOf(key)
				local tile = board[r][c]
				if tile ~= nil and tile.setMarked ~= nil then
					tile.setMarked(true)
				end
			end
		end,
		remove = function()
			local cleared = 0
			for key in findMatches() do
				local r, c = cellOf(key)
				local tile = board[r][c]
				if tile ~= nil then
					tilesById[tile.id] = nil
					board[r][c] = nil
					table.insert(leaving, tile)
					if tile.setLeaving ~= nil then
						tile.setLeaving(true)
					end
					cleared += 1
				end
			end
			clearedThisRun += cleared
			if cleared > 0 then
				score:set(score:peek() + cleared)
			end
			publish()
			phaseLog[#phaseLog] = `remove:{cleared}`
		end,
		gravity = function()
			ctx.runtime:batch(function()
				table.clear(leaving)
				for c = 1, COLS do
					local stack: { Tile } = {}
					for r = ROWS, 1, -1 do
						local tile = board[r][c]
						if tile ~= nil then
							table.insert(stack, tile)
						end
						board[r][c] = nil
					end
					for i, tile in stack do
						local r = ROWS - i + 1
						tile.row = r
						board[r][c] = tile
					end
				end
				syncPositions()
				publish()
			end)
		end,
		refill = function()
			local added = 0
			for c = 1, COLS do
				local holes = 0
				for r = 1, ROWS do
					if board[r][c] == nil then
						holes += 1
					end
				end
				for r = holes, 1, -1 do
					local tile = newTile(nextKind(), r, c)
					tile.spawnRow = r - holes
					board[r][c] = tile
					tilesById[tile.id] = tile
					added += 1
				end
			end
			publish()
			phaseLog[#phaseLog] = `refill:{added}`
		end,
		land = function()
			ctx.runtime:batch(function()
				for r = 1, ROWS do
					for c = 1, COLS do
						local tile = board[r][c]
						if tile ~= nil then
							tile.spawnRow = nil
						end
					end
				end
				syncPositions()
			end)
		end,
		idle = function()
			pendingSwap = nil
			stopTicking()
			resolving:set(false)
			settleMessage()
			clearedThisRun = 0
			swapScored = false
		end,
	}
	enterPhase = function(name: string)
		phase = name
		elapsed = 0
		table.insert(phaseLog, name)
		local action = PHASE_ACTION[name]
		if action ~= nil then
			action()
		end
	end
	local function advance()
		if phase == "swap" then
			if next(findMatches()) ~= nil then
				moves:set(moves:peek() + 1)
				swapScored = true
				enterPhase("mark")
			else
				enterPhase("revert")
			end
		elseif phase == "revert" then
			enterPhase("idle")
		elseif phase == "mark" then
			enterPhase("remove")
		elseif phase == "remove" then
			enterPhase("gravity")
		elseif phase == "gravity" then
			enterPhase("refill")
		elseif phase == "refill" then
			enterPhase("land")
		elseif phase == "land" then
			if next(findMatches()) ~= nil then
				enterPhase("mark")
			else
				enterPhase("idle")
			end
		end
	end
	local function onFrame(dt: number)
		local duration = PHASE_SECONDS[phase]
		if duration == nil then
			return
		end
		elapsed += dt
		if elapsed >= duration then
			advance()
		end
	end
	local function beginSwap(r1: number, c1: number, r2: number, c2: number)
		pendingSwap = { r1, c1, r2, c2 }
		clearedThisRun = 0
		swapScored = false
		resolving:set(true)
		if unsubTick == nil then
			local connection = runService().Heartbeat:Connect(onFrame)
			unsubTick = function()
				connection:Disconnect()
			end
		end
		enterPhase("swap")
	end
	local function activateTile(tile: Tile)
		if resolving:peek() then
			message:set("The board is still settling — wait for the tiles to land.")
			return
		end
		local r, c = tile.row, tile.col
		local sel = selected:peek()
		if sel == nil then
			selected:set({ r, c })
			message:set("")
		elseif sel[1] == r and sel[2] == c then
			selected:set(nil)
			message:set("")
		elseif math.abs(sel[1] - r) + math.abs(sel[2] - c) == 1 then
			selected:set(nil)
			message:set("")
			beginSwap(sel[1], sel[2], r, c)
		else
			selected:set({ r, c })
			message:set("Tiles have to touch to swap. Pick a neighbour of the tile you chose.")
		end
	end
	local function reset()
		stopTicking()
		phase = "idle"
		elapsed = 0
		pendingSwap = nil
		clearedThisRun = 0
		swapScored = false
		table.clear(phaseLog)
		resolving:set(false)
		selected:set(nil)
		score:set(0)
		moves:set(0)
		resetRng()
		dealBoard()
		message:set("")
	end

	return {
		gridState = gridState,
		phase = function()
			return phase
		end,
		phaseLog = phaseLog,
		tickHookActive = function()
			return unsubTick ~= nil
		end,
		stopTicking = stopTicking,
		beginSwap = beginSwap,
		activateTile = activateTile,
		reset = reset,
	}
end
