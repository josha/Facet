--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
local assets = require("./assets")

type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)

local ROWS = 6
local COLS = 6
local KINDS = { "a", "b", "c", "d", "e" }
local DEFAULT_SEED = 20260720

type Links = { left: GuiObject?, right: GuiObject?, up: GuiObject?, down: GuiObject? }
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

return function(ctx: ExampleContext)
	local function makeRng(seed: number): () -> number
		local state = seed % 2147483647
		if state <= 0 then
			state += 2147483646
		end
		return function(): number
			state = (state * 16807) % 2147483647
			return state / 2147483647
		end
	end

	local function findMatchesIn(grid: { { string } }): { [string]: boolean }
		local matched: { [string]: boolean } = {}
		local function same(a: string?, b: string?): boolean
			return a ~= nil and a ~= "" and a == b
		end
		for r = 1, ROWS do
			local run = 1
			for c = 2, COLS + 1 do
				if c <= COLS and same(grid[r][c], grid[r][c - 1]) then
					run += 1
				else
					if run >= 3 then
						for k = c - run, c - 1 do
							matched[r .. "," .. k] = true
						end
					end
					run = 1
				end
			end
		end
		for c = 1, COLS do
			local run = 1
			for r = 2, ROWS + 1 do
				if r <= ROWS and same(grid[r][c], grid[r - 1][c]) then
					run += 1
				else
					if run >= 3 then
						for k = r - run, r - 1 do
							matched[k .. "," .. c] = true
						end
					end
					run = 1
				end
			end
		end
		return matched
	end

	local function hasLegalMoveIn(grid: { { string } }): boolean
		local function trySwap(r1: number, c1: number, r2: number, c2: number): boolean
			grid[r1][c1], grid[r2][c2] = grid[r2][c2], grid[r1][c1]
			local found = next(findMatchesIn(grid)) ~= nil
			grid[r1][c1], grid[r2][c2] = grid[r2][c2], grid[r1][c1]
			return found
		end
		for r = 1, ROWS do
			for c = 1, COLS do
				if c < COLS and trySwap(r, c, r, c + 1) then
					return true
				end
				if r < ROWS and trySwap(r, c, r + 1, c) then
					return true
				end
			end
		end
		return false
	end

	local function cellOf(key: string): (number, number)
		local rs, cs = key:match("(%d+),(%d+)")
		return assert(tonumber(rs)), assert(tonumber(cs))
	end

	local UI, Compose, Host = ctx.UI, ctx.Compose, ctx.Host
	local UDim2, Vector2, Color3, Enum = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Color3, ctx.types.Enum
	local seed = DEFAULT_SEED

	local rng = makeRng(seed)
	local function nextKind(): string
		return KINDS[math.floor(rng() * #KINDS) + 1]
	end
	local function collapseIn(grid: { { string } })
		for c = 1, COLS do
			local stack: { string } = {}
			for r = ROWS, 1, -1 do
				if grid[r][c] ~= "" then
					table.insert(stack, grid[r][c])
				end
			end
			for r = ROWS, 1, -1 do
				local idx = ROWS - r + 1
				grid[r][c] = if stack[idx] ~= nil then stack[idx] else nextKind()
			end
		end
	end
	local function dealKinds(): { { string } }
		local grid: { { string } } = {}
		for r = 1, ROWS do
			grid[r] = {}
			for c = 1, COLS do
				grid[r][c] = nextKind()
			end
		end
		for _ = 1, 64 do
			while true do
				local matched = findMatchesIn(grid)
				if next(matched) == nil then
					break
				end
				for key in matched do
					local r, c = cellOf(key)
					grid[r][c] = ""
				end
				collapseIn(grid)
			end
			if hasLegalMoveIn(grid) then
				return grid
			end
			for r = 1, ROWS do
				for c = 1, COLS do
					grid[r][c] = nextKind()
				end
			end
		end
		return grid
	end
	local board: { { Tile? } } = {}
	for r = 1, ROWS do
		board[r] = {}
	end
	local nextTileId = 0
	local function newTile(kind: string, row: number, col: number): Tile
		nextTileId += 1
		return {
			id = nextTileId,
			kind = kind,
			row = row,
			col = col,
			spawnRow = nil,
			setKind = nil,
			setPosition = nil,
			setMarked = nil,
			setLeaving = nil,
		}
	end
	local function kindGrid(): { { string } }
		local grid: { { string } } = {}
		for r = 1, ROWS do
			grid[r] = {}
			for c = 1, COLS do
				local tile = board[r][c]
				grid[r][c] = if tile ~= nil then tile.kind else ""
			end
		end
		return grid
	end
	local function findMatches(): { [string]: boolean }
		return findMatchesIn(kindGrid())
	end
	local function hasLegalMove(): boolean
		return hasLegalMoveIn(kindGrid())
	end
	local syncSelection: () -> ()
	local noItems: { { id: number } } = {}
	local items = Compose.cell(noItems)

	local leaving: { Tile } = {}
	local function publish()
		local out: { { id: number } } = {}
		for _, tile in leaving do
			table.insert(out, { id = tile.id })
		end
		for r = 1, ROWS do
			for c = 1, COLS do
				local tile = board[r][c]
				if tile ~= nil then
					table.insert(out, { id = tile.id })
				end
			end
		end
		items:set(out)
		if syncSelection then
			syncSelection()
		end
	end
	local function syncPositions()
		for r = 1, ROWS do
			for c = 1, COLS do
				local tile = board[r][c]
				if tile ~= nil and tile.setPosition ~= nil then
					tile.setPosition({ row = tile.row, col = tile.col })
				end
			end
		end
	end
	local function syncKinds()
		for r = 1, ROWS do
			for c = 1, COLS do
				local tile = board[r][c]
				if tile ~= nil and tile.setKind ~= nil then
					tile.setKind(tile.kind)
				end
			end
		end
	end
	local score = Compose.cell(0)
	local moves = Compose.cell(0)
	local message = Compose.cell("")
	local resolving = Compose.cell(false)
	local unselected: { number }? = nil
	local selected: Value<{ number }?> = Compose.cell(unselected)
	local kindHandle: { [string]: { state: Value<string>, value: Value<string?> } } = {}
	for _, kind in KINDS do
		local image: string? = assets.match3Tiles[kind].image
		local value: Value<string?> = Compose.cell(image)
		kindHandle[kind] = { state = Compose.cell("ready"), value = value }
	end
	local PENDING = assets.pending
	local function deliverArt()
		local delivered = 0
		for kind, held in kindHandle do
			if held.state:peek() == "pending" then
				held.value:set(assets.match3Tiles[kind].image)
				held.state:set("ready")
				delivered += 1
			end
		end
		return delivered
	end
	local function requestArt(kind: string)
		kindHandle[kind].value:set(nil)
		kindHandle[kind].state:set("pending")
	end
	local function reloadArt()
		for _, kind in KINDS do
			requestArt(kind)
		end
		message:set("Artwork re-requested — the tiles show the loading placeholder until it arrives.")
	end
	local function failArt()
		kindHandle[KINDS[1]].state:set("failed")
		message:set("One tile kind failed to load. Reload art, then deliver art.")
	end
	local artStatus = Compose.formula(function(use: Use)
		local pending, failed, ready = 0, 0, 0
		for _, kind in KINDS do
			local state = use(kindHandle[kind].state)
			if state == "ready" then
				ready += 1
			elseif state == "failed" then
				failed += 1
			else
				pending += 1
			end
		end
		if failed > 0 then
			return `Artwork: {failed} failed, {ready} ready`
		end
		if pending > 0 then
			return `Artwork: loading {pending} of {#KINDS}`
		end
		return `Artwork: all {ready} ready`
	end)
	local tilesById: { [number]: Tile } = {}
	local noLinks: { [number]: Links } = {}
	local links = Compose.cell(noLinks)
	syncSelection = function()
		local nextLinks: { [number]: Links } = {}
		for row = 1, ROWS do
			for col = 1, COLS do
				local tile = board[row][col]
				local hit = if tile then tile.hit else nil
				if tile and hit then
					local left, right = board[row][col - 1], board[row][col + 1]
					local up, down =
						if row > 1 then board[row - 1][col] else nil, if row < ROWS then board[row + 1][col] else nil
					nextLinks[tile.id] = {
						left = if left then left.hit else hit,
						right = if right then right.hit else hit,
						up = if up then up.hit else nil,
						down = if down then down.hit else nil,
					}
				end
			end
		end
		links:set(nextLinks)
	end
	local function link(id: number, side: "left" | "right" | "up" | "down"): (Use) -> GuiObject?
		return function(use: Use): GuiObject?
			local current = use(links)[id]
			if current == nil then
				return nil
			end
			return if side == "left"
				then current.left
				elseif side == "right" then current.right
				elseif side == "up" then current.up
				else current.down
		end
	end

	local function resetRng()
		rng = makeRng(seed)
	end

	return {

		cellOf = cellOf,
		UI = UI,
		Compose = Compose,
		Host = Host,
		UDim2 = UDim2,
		Vector2 = Vector2,
		Color3 = Color3,
		Enum = Enum,
		nextKind = nextKind,
		dealKinds = dealKinds,
		board = board,
		newTile = newTile,
		findMatches = findMatches,
		hasLegalMove = hasLegalMove,
		syncSelection = syncSelection,
		items = items,
		leaving = leaving,
		publish = publish,
		syncPositions = syncPositions,
		syncKinds = syncKinds,
		score = score,
		moves = moves,
		message = message,
		resolving = resolving,
		selected = selected,
		kindHandle = kindHandle,
		PENDING = PENDING,
		deliverArt = deliverArt,
		reloadArt = reloadArt,
		failArt = failArt,
		artStatus = artStatus,
		tilesById = tilesById,
		link = link,
		resetRng = resetRng,
	}
end
