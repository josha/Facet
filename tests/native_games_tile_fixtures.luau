--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local Games = require("./native_games_fixtures")
type World = Games.World
local mountGame = require("./native_games_fixtures").mountGame
local tileGame = require("../examples/gallery/examples/06_tile_game")
type Game = typeof(tileGame.build(error("type only")))
local rules = tileGame.rules
local function newGame(ctx: World)
	return mountGame(ctx, tileGame)
end
local function boardOf(rows: { string }): { [string]: string }
	local out: { [string]: string } = {}
	for r, row in rows do
		for c = 1, #row do
			local ch = string.sub(row, c, c)
			if ch ~= "." then
				out[rules.key(r, c)] = ch
			end
		end
	end
	return out
end
local function placedOf(list: { { number | string } }): { [string]: string }
	local out: { [string]: string } = {}
	for _, move in list do
		local row, column, letter = move[1], move[2], move[3]
		assert(type(row) == "number" and type(column) == "number" and type(letter) == "string")
		out[rules.key(row, column)] = letter
	end
	return out
end
local WIN_SCRIPT: { { { number } } } = {
	{ { 1, 4, 1 }, { 3, 4, 2 }, { 5, 4, 3 }, { 6, 4, 4 }, { 2, 4, 5 } },
	{ { 4, 2, 5 }, { 3, 3, 5 }, { 6, 5, 5 }, { 2, 6, 5 }, { 7, 7, 5 } },
	{ { 1, 2, 1 }, { 4, 2, 2 }, { 5, 2, 3 }, { 6, 2, 4 }, { 7, 2, 6 } },
	{ { 2, 5, 4 }, { 1, 5, 6 }, { 6, 5, 7 } },
}
local LOSS_SCRIPT: { { { number } } } = {
	{ { 1, 4, 3 }, { 5, 4, 4 } },
	{ { 6, 3, 4 } },
	{ { 3, 4, 5 } },
	{ { 4, 5, 5 } },
	{ { 2, 5, 6 } },
	{ { 2, 5, 3 } },
}
local function play(game: Game, script: { { { number } } }, upTo: number?)
	for turn, moves in script do
		if upTo ~= nil and turn > upTo then
			return
		end
		for _, move in moves do
			game.select(move[1])
			game.place(move[2], move[3])
		end
		game.submit()
	end
end

return {
	rules = rules,
	newGame = newGame,
	boardOf = boardOf,
	placedOf = placedOf,
	WIN_SCRIPT = WIN_SCRIPT,
	LOSS_SCRIPT = LOSS_SCRIPT,
	play = play,
}
