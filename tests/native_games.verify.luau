--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Games = require("./native_games_fixtures")
	type World = Games.World
	local find = require("./native_games_fixtures").find
	local findPath = require("./native_games_fixtures").findPath
	local tap = require("./native_games_fixtures").tap
	local makeWorld = require("./native_games_fixtures").makeWorld
	local mountGame = require("./native_games_fixtures").mountGame

	do
		local wordGame = require("../examples/gallery/examples/05_word_game")
		type Game = typeof(wordGame.build(error("type only")))
		local rules = wordGame.rules
		local READER_SEED = (function(): number
			for seed = 1, 100000 do
				if rules.solutionForSeed(seed) == "READER" then
					return seed
				end
			end
			error("example_word_game.spec: no seed in 1..100000 plays READER — the answer set no longer holds it", 0)
		end)()

		local function newGame(ctx: World)
			local game, dispose = mountGame(ctx, wordGame)
			game.restart(READER_SEED)
			return game, dispose
		end
		local function typeWord(game: Game, word: string)
			for i = 1, #word do
				game.press(word:sub(i, i))
			end
		end

		local function guess(game: Game, word: string)
			typeWord(game, word)
			game.press("Return")
		end

		local function states(game: Game, row: number): { string }
			local out = {}
			for c = 1, rules.COLS do
				out[c] = game.state(row, c)
			end
			return out
		end

		local function expectStates(game: Game, row: number, expected: { string })
			local actual = states(game, row)
			for c = 1, rules.COLS do
				if actual[c] ~= expected[c] then
					error(
						`row {row} column {c}: expected '{expected[c]}' but the board says '{actual[c]}' `
							.. `(whole row: {table.concat(actual, ",")})`,
						2
					)
				end
			end
		end

		describe("examples/05 word game — the key ladder is monotonic", function()
			local case = Cases.bdd(it, "native_games::examples/05 word game — the key ladder is monotonic::")
			case("mergeKeys returns a NEW table and keeps the strongest per letter", function()
				local first = rules.mergeKeys({}, "RULERS", rules.evaluate("RULERS", "READER"))
				expect(first.R):toBe("correct")
				expect(first.E):toBe("present")
				expect(first.U):toBe("absent")

				local second = rules.mergeKeys(first, "READER", rules.evaluate("READER", "READER"))
				expect(second.E):toBe("correct")
				expect(second.R):toBe("correct")
				expect(first.E):toBe("present")
			end)

			case("a later guess that re-tests a solved letter cannot downgrade it", function()
				local keys = rules.mergeKeys({}, "READER", rules.evaluate("READER", "READER"))
				expect(keys.R):toBe("correct")
				local after = rules.mergeKeys(keys, "ERRORS", rules.evaluate("ERRORS", "READER"))
				expect(after.R):toBe("correct")
			end)
		end)

		describe("examples/05 word game — the state machine", function()
			local case = Cases.bdd(it, "native_games::examples/05 word game — the state machine::")
			case("paints key and tile state through theme status tags and outlines the active row", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				guess(game, "RULERS")
				local function key(letter)
					return findPath(assert(ctx.node), game.keyPath(letter))
				end
				expect((Nodes.as(key("R"), "TextButton"):HasTag("facet-status-success"))):toBe(true)
				expect((Nodes.as(key("E"), "TextButton"):HasTag("facet-status-warning"))):toBe(true)
				expect((Nodes.as(key("U"), "TextButton"):HasTag("facet-status-neutral"))):toBe(true)
				expect((Nodes.as(key("U"), "TextButton"):HasTag("facet-status-success"))):toBe(false)
				for _, status in typed<<{ "neutral" | "success" | "warning" }>>({ "success", "warning", "neutral" }) do
					expect((Nodes.as(key("Z"), "TextButton"):HasTag("facet-status-" .. status))):toBe(false)
				end
				local function fill(r, c)
					return findPath(assert(ctx.node), game.tilePath(r, c) .. "/fill")
				end
				expect((Nodes.as(fill(1, 1), "Frame"):HasTag("facet-status-success"))):toBe(true)
				expect((Nodes.as(fill(1, 4), "Frame"):HasTag("facet-status-warning"))):toBe(true)
				expect((Nodes.as(fill(1, 2), "Frame"):HasTag("facet-status-neutral"))):toBe(true)
				expect((Nodes.as(fill(2, 1), "Frame"):HasTag("facet-control"))):toBe(true)
				expect((Nodes.as(fill(2, 1), "Frame"):HasTag("facet-status-neutral"))):toBe(false)
				local function outline(r, c)
					return findPath(assert(ctx.node), game.tilePath(r, c) .. "/Cursor")
				end
				expect((Nodes.as(outline(2, 1), "UIStroke"):HasTag("facet-status-ring"))):toBe(true)
				expect((assert(Nodes.as(outline(2, 1), "UIStroke").Parent):HasTag("facet-status-accent"))):toBe(true)
				expect(Nodes.as(outline(2, 1), "UIStroke").Enabled):toBe(true)
				expect(Nodes.as(outline(2, 2), "UIStroke").Enabled):toBe(false)
				expect(Nodes.as(outline(1, 1), "UIStroke").Enabled):toBe(false)
				guess(game, "ERRORS")
				expect(Nodes.as(outline(2, 1), "UIStroke").Enabled):toBe(false)
				expect(Nodes.as(outline(3, 1), "UIStroke").Enabled):toBe(true)
				dispose()
			end)

			case("letters land in the ACTIVE row only", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				typeWord(game, "RULERS")
				expect((game.row(1))):toBe("RULERS")
				expect((game.row(2))):toBe("")

				game.press("X")
				expect((game.row(1))):toBe("RULERS")
				game.press("Return")
				expect((game.activeRow())):toBe(2)
				typeWord(game, "AB")
				expect((game.row(1))):toBe("RULERS")
				expect((game.row(2))):toBe("AB")
				dispose()
			end)

			case("a SHORT guess is refused with a message and does not consume a row", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				typeWord(game, "REA")
				game.press("Return")
				expect((game.activeRow())):toBe(1)
				expect((game.row(1))):toBe("REA")
				expect(string.find(game.status(), "Not enough letters") ~= nil):toBe(true)
				expect((game.state(1, 1))):toBe("filled")
				dispose()
			end)

			case("an INVALID guess is refused with a different message and does not consume a row", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				typeWord(game, "ZZZZZZ")
				game.press("Return")
				expect((game.activeRow())):toBe(1)
				expect((game.row(1))):toBe("ZZZZZZ")

				expect(string.find(game.status(), "this game doesn't know that word") ~= nil):toBe(true)
				expect(string.find(game.status(), "ZZZZZZ", 1, true) ~= nil):toBe(true)
				expect((string.find(game.status(), "word list"))):toBeNil()
				expect((game.state(1, 3))):toBe("filled")

				game.press("Backspace")
				expect((string.find(game.status(), "this game doesn't know that word"))):toBeNil()
				dispose()
			end)

			case("a rejected guess consumes NO row, and an ordinary word the old list refused plays on", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				typeWord(game, "PLZTKZ")
				game.press("Return")
				expect((game.activeRow())):toBe(1)
				expect((game.phase())):toBe("playing")
				expect((game.state(1, 1))):toBe("filled")
				expect(string.find(game.status(), "this game doesn't know that word") ~= nil):toBe(true)

				for _ = 1, rules.COLS do
					game.press("Backspace")
				end
				guess(game, "COCOAS")
				expect((game.activeRow())):toBe(2)
				expect((game.row(1))):toBe("COCOAS")

				expectStates(game, 1, { "absent", "absent", "absent", "absent", "present", "absent" })
				dispose()
			end)

			case("four words the old thirty-four-word list rejected now play end to end", function()
				for _, word in { "COLOUR", "CENTRE", "FAVOUR", "LITRES" } do
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					guess(game, word)
					if game.activeRow() ~= 2 then
						error(
							`"{word}" was refused: the board is still on row {game.activeRow()} and says "{game.status()}"`,
							2
						)
					end
					expect((game.row(1))):toBe(word)

					for c = 1, rules.COLS do
						local state = game.state(1, c)
						expect(state == "correct" or state == "present" or state == "absent"):toBe(true)
					end

					expect(game.keyState(string.sub(word, 1, 1)) ~= nil):toBe(true)
					dispose()
				end
			end)

			case("backspace deletes from the active row and stops at empty", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				typeWord(game, "RE")
				game.press("Backspace")
				expect((game.row(1))):toBe("R")
				game.press("Backspace")
				game.press("Backspace")
				expect((game.row(1))):toBe("")
				expect((game.state(1, 1))):toBe("caret")
				dispose()
			end)

			case("key state accumulates monotonically and never downgrades", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				guess(game, "RULERS")
				expect((game.keyState("R"))):toBe("correct")
				expect((game.keyState("E"))):toBe("present")
				expect((game.keyState("U"))):toBe("absent")
				expect((game.keyState("Z"))):toBeNil()
				guess(game, "ERRORS")
				expect((game.keyState("R"))):toBe("correct")
				expect((game.keyState("E"))):toBe("present")
				guess(game, "READER")
				expect((game.keyState("E"))):toBe("correct")
				expect((game.keyState("U"))):toBe("absent")
				dispose()
			end)

			case("a refused guess does NOT count toward the seven", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				for _, word in { "RULERS", "ERRORS", "ALWAYS", "LEVELS", "SOLVED", "WALNUT" } do
					guess(game, word)
				end
				expect((game.activeRow())):toBe(7)
				guess(game, "ZZZZZZ")
				expect((game.activeRow())):toBe(7)
				expect((game.phase())):toBe("playing")
				for _ = 1, rules.COLS do
					game.press("Backspace")
				end
				guess(game, "TILING")
				expect((game.phase())):toBe("lost")
				dispose()
			end)

			case("input is dead after the game ends, except restart", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				guess(game, "READER")
				expect((game.phase())):toBe("won")
				local before = game.row(1)
				game.press("Z")
				tap(ctx, game.keyPath("Z"))
				game.press("Backspace")
				game.press("Return")
				expect((game.row(1))):toBe(before)
				expect((game.row(2))):toBe("")
				expect((game.phase())):toBe("won")
				expect(Nodes.as(findPath(assert(ctx.node), game.keyPath("Z")), "TextButton").Interactable):toBe(false)
				expect(Nodes.as(findPath(assert(ctx.node), game.keyPath("Enter")), "TextButton").Interactable):toBe(
					false
				)
				expect(Nodes.as(findPath(assert(ctx.node), "/WordGuess/page/Restart"), "TextButton").Interactable):toBe(
					false
				)
				tap(ctx, "/Close")
				expect(Nodes.as(findPath(assert(ctx.node), "/WordGuess/page/Restart"), "TextButton").Interactable):toBe(
					true
				)
				tap(ctx, "/WordGuess/page/Restart")
				expect((game.phase())):toBe("playing")
				dispose()
			end)

			case("restart is deterministic: the same seed replays the same word", function()
				local ctx = makeWorld()
				local game, dispose = mountGame(ctx, wordGame)
				expect((game.seed())):toBe(1)
				expect((game.solution())):toBe(rules.solutionForSeed(1))
				guess(game, "RULERS")
				game.restart()
				expect((game.seed())):toBe(2)
				expect((game.solution())):toBe(rules.solutionForSeed(2))

				expect((game.row(1))):toBe("")
				expect((game.activeRow())):toBe(1)
				expect((game.phase())):toBe("playing")
				expect((game.keyState("R"))):toBeNil()
				expect((game.state(1, 1))):toBe("caret")
				expect((game.state(1, 2))):toBe("empty")

				game.restart(4)
				local first = game.solution()
				guess(game, "RULERS")
				game.restart(4)
				expect((game.solution())):toBe(first)
				expect((game.row(1))):toBe("")
				dispose()
			end)

			case("restart after a loss closes the results card and re-enables the keyboard", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				for _, word in { "RULERS", "ERRORS", "ALWAYS", "LEVELS", "SOLVED", "TILING", "WALNUT" } do
					guess(game, word)
				end
				expect((game.resultsOpen())):toBe(true)
				expect((if game.resultsOpen() then 2 else 1)):toBe(2)

				tap(ctx, "/WordGuess/page/Restart")
				expect((game.resultsOpen())):toBe(true)
				expect((game.phase())):toBe("lost")
				tap(ctx, "/Close")
				expect((if game.resultsOpen() then 2 else 1)):toBe(1)
				tap(ctx, "/WordGuess/page/Restart")
				expect((game.resultsOpen())):toBe(false)
				expect((game.phase())):toBe("playing")
				expect(Nodes.as(findPath(assert(ctx.node), game.keyPath("Z")), "TextButton").Interactable):toBe(true)
				typeWord(game, "AB")
				expect((game.row(1))):toBe("AB")
				dispose()
			end)

			case("the results card's Close button actually closes it", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				guess(game, "READER")
				expect((if game.resultsOpen() then 2 else 1)):toBe(2)
				expect(find(assert(ctx.node), "Close") ~= nil):toBe(true)
				tap(ctx, "/Close")
				expect((game.resultsOpen())):toBe(false)
				expect((if game.resultsOpen() then 2 else 1)):toBe(1)

				expect((game.phase())):toBe("won")
				expect((game.state(1, 1))):toBe("correct")
				dispose()
			end)

			case("the results card's New game button restarts from inside the card", function()
				local ctx = makeWorld()
				local game, dispose = newGame(ctx)
				guess(game, "READER")
				tap(ctx, "/Again")
				expect((if game.resultsOpen() then 2 else 1)):toBe(1)
				expect((game.phase())):toBe("playing")

				expect((game.seed())):toBe(READER_SEED + 1)
				expect((game.solution())):toBe(rules.solutionForSeed(READER_SEED + 1))
				dispose()
			end)

			case("tears down to a registry baseline after dispose", function()
				local ctx = makeWorld()
				local baseline = #ctx.target:GetChildren()
				local game, dispose = newGame(ctx)
				guess(game, "RULERS")
				guess(game, "READER")
				dispose()
				local after = #ctx.target:GetChildren()
				expect(after):toBe(baseline)
			end)
		end)
	end

	do
		require("./native_games_crossword")(verifyHarness)
	end

	require("./native_games_gallery")(verifyHarness)
end
