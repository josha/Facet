--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	type RobloxTypes = typeof(require("@repo/tools/typecheck/aliases").RobloxTypes)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
	type Use = <T>(ReadOnlyValue<T>) -> T

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local gallery = require("../examples/gallery/client/screen")
	local Compose: ComposeModule = Facet.Compose
	local ComposeTypes = require("../src/vendor/compose/src/core/reactive/types")
	local words = require("../examples/gallery/examples/words")
	type Size = { width: number, height: number }
	type Fixture = {
		engine: engineLib.Engine,
		target: Folder,
		node: ScreenGui,
		viewport: Facet.Value<Size>,
	}
	type World = ExampleContext & Fixture
	local find = Nodes.find
	local function findPath(root: Instance, path: string): Instance?
		local cursor: Instance = root
		for name in string.gmatch(path, "[^/]+") do
			local hit = find(cursor, name)
			if hit then
				cursor = hit
			end
		end
		return if cursor.Name == path:match("([^/]+)$") then cursor else nil
	end
	local function tap(ctx: World, path: string)
		local node = Nodes.as(findPath(ctx.node, path), "TextButton")
		Nodes.fire(node.Activated)
	end
	local function makeWorld(): World
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local target = engine.new("Folder")
		local viewport = Compose.cell({ width = 800, height = 600 })
		local ctx = Nodes.context {
			Facet = Facet,
			Compose = Compose,
			runtime = runtime,
			Host = Facet.host(runtime),
			types = engine.types,
			inputTarget = target,
			worldTarget = engine.new("Folder"),
			guiService = engine.new("GuiService"),
			viewport = viewport,
			runService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService"),
		}
		local fixture: Fixture = {
			engine = engine,
			target = target,
			node = nil :: never,
			viewport = viewport,
		}
		return Nodes.extend(ctx, fixture)
	end
	type GameScreen = { read screen: () -> Instance }
	local function mountGame<G>(
		ctx: World,
		definition: { read build: (ExampleContext) -> G & GameScreen }
	): (G & GameScreen, () -> ())
		local game: (G & GameScreen)? = nil
		local stop, node = Nodes.mount(ctx.runtime, function()
			gallery.configure(ctx)
			ctx.UI = Facet.controls(ctx.runtime, {
				types = ctx.types,
				environment = {
					viewportSize = Compose.formula(function(use: Use): Vector2?
						local v = use(ctx.viewport)
						return ctx.types.Vector2.new(v.width, v.height)
					end),
				},
				motionLevel = Compose.formula(function(use: Use): "normal" | "limited" | "none"
					return if ctx.reducedMotion and use(ctx.reducedMotion) then "none" else "normal"
				end),
			})
			local built = definition.build(ctx)
			game = built
			return ctx.Host.ScreenGui "GameScreen" { built.screen() }
		end, ctx.target, "ScreenGui")
		ctx.node = node
		return assert(game), function()
			stop()
			ctx.runtime:dispose()
		end
	end
	do
		local wordGame = require("../examples/gallery/examples/05_word_game")
		type Game = typeof(wordGame.build(nil :: never))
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
			it("mergeKeys returns a NEW table and keeps the strongest per letter", {
				id = "native_games::examples/05 word game — the key ladder is monotonic::mergeKeys returns a NEW table and keeps the strongest per letter",
				run = function()
					local first = rules.mergeKeys({}, "RULERS", rules.evaluate("RULERS", "READER"))
					expect(first.R):toBe("correct")
					expect(first.E):toBe("present")
					expect(first.U):toBe("absent")

					local second = rules.mergeKeys(first, "READER", rules.evaluate("READER", "READER"))
					expect(second.E):toBe("correct")
					expect(second.R):toBe("correct")
					expect(first.E):toBe("present")
				end,
			})

			it("a later guess that re-tests a solved letter cannot downgrade it", {
				id = "native_games::examples/05 word game — the key ladder is monotonic::a later guess that re-tests a solved letter cannot downgrade it",
				run = function()
					local keys = rules.mergeKeys({}, "READER", rules.evaluate("READER", "READER"))
					expect(keys.R):toBe("correct")
					local after = rules.mergeKeys(keys, "ERRORS", rules.evaluate("ERRORS", "READER"))
					expect(after.R):toBe("correct")
				end,
			})
		end)

		describe("examples/05 word game — the state machine", function()
			it("paints key and tile state through theme status tags and outlines the active row", {
				id = "native_games::examples/05 word game — the state machine::paints key and tile state through theme status tags and outlines the active row",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					guess(game, "RULERS")
					local function key(letter)
						return findPath(ctx.node, game.keyPath(letter))
					end
					expect((Nodes.as(key("R"), "TextButton"):HasTag("facet-status-success"))):toBe(true)
					expect((Nodes.as(key("E"), "TextButton"):HasTag("facet-status-warning"))):toBe(true)
					expect((Nodes.as(key("U"), "TextButton"):HasTag("facet-status-neutral"))):toBe(true)
					expect((Nodes.as(key("U"), "TextButton"):HasTag("facet-status-success"))):toBe(false)
					for _, status in { "success", "warning", "neutral" } :: { "neutral" | "success" | "warning" } do
						expect((Nodes.as(key("Z"), "TextButton"):HasTag("facet-status-" .. status))):toBe(false)
					end
					local function fill(r, c)
						return findPath(ctx.node, game.tilePath(r, c) .. "/fill")
					end
					expect((Nodes.as(fill(1, 1), "Frame"):HasTag("facet-status-success"))):toBe(true)
					expect((Nodes.as(fill(1, 4), "Frame"):HasTag("facet-status-warning"))):toBe(true)
					expect((Nodes.as(fill(1, 2), "Frame"):HasTag("facet-status-neutral"))):toBe(true)
					expect((Nodes.as(fill(2, 1), "Frame"):HasTag("facet-control"))):toBe(true)
					expect((Nodes.as(fill(2, 1), "Frame"):HasTag("facet-status-neutral"))):toBe(false)
					local function outline(r, c)
						return findPath(ctx.node, game.tilePath(r, c) .. "/Cursor")
					end
					expect((Nodes.as(outline(2, 1), "UIStroke"):HasTag("facet-status-ring"))):toBe(true)
					expect((assert(Nodes.as(outline(2, 1), "UIStroke").Parent):HasTag("facet-status-accent"))):toBe(
						true
					)
					expect(Nodes.as(outline(2, 1), "UIStroke").Enabled):toBe(true)
					expect(Nodes.as(outline(2, 2), "UIStroke").Enabled):toBe(false)
					expect(Nodes.as(outline(1, 1), "UIStroke").Enabled):toBe(false)
					guess(game, "ERRORS")
					expect(Nodes.as(outline(2, 1), "UIStroke").Enabled):toBe(false)
					expect(Nodes.as(outline(3, 1), "UIStroke").Enabled):toBe(true)
					dispose()
				end,
			})

			it("letters land in the ACTIVE row only", {
				id = "native_games::examples/05 word game — the state machine::letters land in the ACTIVE row only",
				run = function()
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
				end,
			})

			it("a SHORT guess is refused with a message and does not consume a row", {
				id = "native_games::examples/05 word game — the state machine::a SHORT guess is refused with a message and does not consume a row",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					typeWord(game, "REA")
					game.press("Return")
					expect((game.activeRow())):toBe(1)
					expect((game.row(1))):toBe("REA")
					expect(string.find(game.status(), "Not enough letters") ~= nil):toBe(true)
					expect((game.state(1, 1))):toBe("filled")
					dispose()
				end,
			})

			it("an INVALID guess is refused with a different message and does not consume a row", {
				id = "native_games::examples/05 word game — the state machine::an INVALID guess is refused with a different message and does not consume a row",
				run = function()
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
				end,
			})

			it("a rejected guess consumes NO row, and an ordinary word the old list refused plays on", {
				id = "native_games::examples/05 word game — the state machine::a rejected guess consumes NO row, and an ordinary word the old list refused plays on",
				run = function()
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
				end,
			})

			it("four words the old thirty-four-word list rejected now play end to end", {
				id = "native_games::examples/05 word game — the state machine::four words the old thirty-four-word list rejected now play end to end",
				run = function()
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
				end,
			})

			it("backspace deletes from the active row and stops at empty", {
				id = "native_games::examples/05 word game — the state machine::backspace deletes from the active row and stops at empty",
				run = function()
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
				end,
			})

			it("key state accumulates monotonically and never downgrades", {
				id = "native_games::examples/05 word game — the state machine::key state accumulates monotonically and never downgrades",
				run = function()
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
				end,
			})

			it("a refused guess does NOT count toward the seven", {
				id = "native_games::examples/05 word game — the state machine::a refused guess does NOT count toward the seven",
				run = function()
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
				end,
			})

			it("input is dead after the game ends, except restart", {
				id = "native_games::examples/05 word game — the state machine::input is dead after the game ends, except restart",
				run = function()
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
					expect(Nodes.as(findPath(ctx.node, game.keyPath("Z")), "TextButton").Interactable):toBe(false)
					expect(Nodes.as(findPath(ctx.node, game.keyPath("Enter")), "TextButton").Interactable):toBe(false)
					expect(Nodes.as(findPath(ctx.node, "/WordGuess/page/Restart"), "TextButton").Interactable):toBe(
						false
					)
					tap(ctx, "/Close")
					expect(Nodes.as(findPath(ctx.node, "/WordGuess/page/Restart"), "TextButton").Interactable):toBe(
						true
					)
					tap(ctx, "/WordGuess/page/Restart")
					expect((game.phase())):toBe("playing")
					dispose()
				end,
			})

			it("restart is deterministic: the same seed replays the same word", {
				id = "native_games::examples/05 word game — the state machine::restart is deterministic: the same seed replays the same word",
				run = function()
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
				end,
			})

			it("restart after a loss closes the results card and re-enables the keyboard", {
				id = "native_games::examples/05 word game — the state machine::restart after a loss closes the results card and re-enables the keyboard",
				run = function()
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
					expect(Nodes.as(findPath(ctx.node, game.keyPath("Z")), "TextButton").Interactable):toBe(true)
					typeWord(game, "AB")
					expect((game.row(1))):toBe("AB")
					dispose()
				end,
			})

			it("the results card's Close button actually closes it", {
				id = "native_games::examples/05 word game — the state machine::the results card's Close button actually closes it",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					guess(game, "READER")
					expect((if game.resultsOpen() then 2 else 1)):toBe(2)
					expect(find(ctx.node, "Close") ~= nil):toBe(true)
					tap(ctx, "/Close")
					expect((game.resultsOpen())):toBe(false)
					expect((if game.resultsOpen() then 2 else 1)):toBe(1)

					expect((game.phase())):toBe("won")
					expect((game.state(1, 1))):toBe("correct")
					dispose()
				end,
			})

			it("the results card's New game button restarts from inside the card", {
				id = "native_games::examples/05 word game — the state machine::the results card's New game button restarts from inside the card",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					guess(game, "READER")
					tap(ctx, "/Again")
					expect((if game.resultsOpen() then 2 else 1)):toBe(1)
					expect((game.phase())):toBe("playing")

					expect((game.seed())):toBe(READER_SEED + 1)
					expect((game.solution())):toBe(rules.solutionForSeed(READER_SEED + 1))
					dispose()
				end,
			})

			it("tears down to a registry baseline after dispose", {
				id = "native_games::examples/05 word game — the state machine::tears down to a registry baseline after dispose",
				run = function()
					local ctx = makeWorld()
					local baseline = #ctx.target:GetChildren()
					local game, dispose = newGame(ctx)
					guess(game, "RULERS")
					guess(game, "READER")
					dispose()
					local after = #ctx.target:GetChildren()
					expect(after):toBe(baseline)
				end,
			})
		end)
	end
	do
		local tileGame = require("../examples/gallery/examples/06_tile_game")
		type Game = typeof(tileGame.build(nil :: never))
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

		describe("examples/06 crossword — axis, run and connection", function()
			it("connection is ORTHOGONAL: touching diagonally is not touching", {
				id = "native_games::examples/06 crossword — axis, run and connection::connection is ORTHOGONAL: touching diagonally is not touching",
				run = function()
					local seeded =
						boardOf({ ".......", ".......", ".......", "..DON..", ".......", ".......", "......." })

					local orthogonal =
						rules.validate(seeded, placedOf({ { 5, 3, "O" }, { 5, 4, "N" }, { 5, 5, "E" } }), 2)
					expect(orthogonal.ok):toBe(true)

					local floating = rules.validate(seeded, placedOf({ { 6, 6, "A" }, { 6, 7, "N" } }), 2)
					expect(floating.ok):toBe(false)
					expect(floating.code):toBe("connect")
					expect(floating.message):toBe(rules.SAY.connect)

					local diagonal = rules.validate(seeded, placedOf({ { 5, 6, "A" }, { 5, 7, "N" } }), 2)
					expect(diagonal.ok):toBe(false)
					expect(diagonal.code):toBe("connect")
				end,
			})
		end)

		describe("examples/06 crossword — every word a turn creates", function()
			local DON = boardOf({ ".......", ".......", ".......", "..DON..", ".......", ".......", "......." })
		end)

		describe("examples/06 crossword — nine refusals, nine sentences, on screen", function()
			local function said(game: Game): string
				return game.wordText()
			end

			local function hint(game: Game): string
				return game.hintText()
			end

			it("1 — the first turn misses the centre", {
				id = "native_games::examples/06 crossword — nine refusals, nine sentences, on screen::1 — the first turn misses the centre",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)

					game.select(1)
					game.place(1, 1)
					game.select(2)
					game.place(1, 2)
					game.submit()
					expect((said(game))):toBe("Your first word has to cover the starred centre square.")
					expect((game.turn())):toBe(1)
					dispose()
				end,
			})

			it("2 — the tiles are not in one line", {
				id = "native_games::examples/06 crossword — nine refusals, nine sentences, on screen::2 — the tiles are not in one line",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					game.select(1)
					game.place(4, 4)
					game.select(2)
					game.place(5, 5)
					game.submit()
					expect((said(game))):toBe("The tiles you place in a turn go in a single row or a single column.")
					dispose()
				end,
			})

			it("3 — a gap in the run", {
				id = "native_games::examples/06 crossword — nine refusals, nine sentences, on screen::3 — a gap in the run",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					game.select(1)
					game.place(4, 4)
					game.select(2)
					game.place(4, 7)
					game.submit()
					expect((said(game))):toBe(
						"Leave no gaps — your tiles and the letters already on the board have to make one unbroken run."
					)
					dispose()
				end,
			})

			it("4 — a later turn touches nothing", {
				id = "native_games::examples/06 crossword — nine refusals, nine sentences, on screen::4 — a later turn touches nothing",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					play(game, WIN_SCRIPT, 1)
					expect((game.turn())):toBe(2)

					game.select(1)
					game.place(7, 1)
					game.select(2)
					game.place(7, 2)
					game.submit()
					expect((said(game))):toBe(
						"After the first turn, a word has to touch a letter already on the board."
					)
					dispose()
				end,
			})

			it("5 — the main word is unknown, and the sentence names it", {
				id = "native_games::examples/06 crossword — nine refusals, nine sentences, on screen::5 — the main word is unknown, and the sentence names it",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)

					game.select(1)
					game.place(4, 4)
					game.select(2)
					game.place(4, 5)
					game.select(3)
					game.place(4, 6)
					game.submit()
					expect((said(game))):toBe("EDA isn't a word this game knows.")

					expect((rules.sayUnknown("PLZTK"))):toBe("PLZTK isn't a word this game knows.")
					dispose()
				end,
			})

			it("6 — a crossing word is unknown, and the sentence names it AND its direction", {
				id = "native_games::examples/06 crossword — nine refusals, nine sentences, on screen::6 — a crossing word is unknown, and the sentence names it AND its direction",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					play(game, WIN_SCRIPT, 1)

					game.select(5)
					game.place(5, 1)
					game.select(4)
					game.place(5, 2)
					game.submit()
					expect((said(game))):toBe("That would make EA downward, and that isn't a word this game knows.")

					expect((game.pendingAt(5, 1))):toBe("A")
					expect((game.pendingAt(5, 2))):toBe("I")
					expect((game.turn())):toBe(2)
					dispose()
				end,
			})

			it("8 — placing on an occupied square", {
				id = "native_games::examples/06 crossword — nine refusals, nine sentences, on screen::8 — placing on an occupied square",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					game.select(1)
					game.place(4, 4)
					game.select(2)
					game.place(4, 4)
					expect((said(game))):toBe("That square already has a letter.")

					expect((game.selected())):toBe(2)
					dispose()
				end,
			})

			it("8b — an off-board square takes nothing, so a stray call cannot beach a tile", {
				id = "native_games::examples/06 crossword — nine refusals, nine sentences, on screen::8b — an off-board square takes nothing, so a stray call cannot beach a tile",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					game.select(1)
					game.place(9, 9)

					expect((game.selected())):toBe(1)
					game.place(4, 4)
					expect((game.selected())):toBe(nil)
					dispose()
				end,
			})

			it("...and an uncommitted tile CAN be picked back up, which is what makes 9 a rule", {
				id = "native_games::examples/06 crossword — nine refusals, nine sentences, on screen::...and an uncommitted tile CAN be picked back up, which is what makes 9 a rule",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					local letter = game.rackLetter(1)
					game.select(1)
					game.place(4, 4)
					expect((game.pendingAt(4, 4))):toBe(letter)
					expect((game.rackLetter(1))):toBeNil()
					game.place(4, 4)
					expect((game.pendingAt(4, 4))):toBeNil()
					expect((game.rackLetter(1))):toBe(letter)
					expect((said(game))):toBe("No tiles placed this turn.")
					dispose()
				end,
			})

			it("the instruction line names the held tile, and clears on a placement", {
				id = "native_games::examples/06 crossword — nine refusals, nine sentences, on screen::the instruction line names the held tile, and clears on a placement",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					expect((hint(game))):toBe("Cover the starred square with a word to begin.")
					local letter = game.rackLetter(1)
					game.select(1)
					expect((hint(game))):toBe(`Placing {letter} — choose a square.`)
					game.place(4, 4)
					expect((hint(game))):toBe("Cover the starred square with a word to begin.")
					expect((said(game))):toBe(`{letter} isn't a word this game knows.`)
					dispose()
				end,
			})
		end)

		describe("examples/06 crossword — commit, refill, undo, budget", function()
			it("undo returns exactly the uncommitted tiles, to the slots they came from", {
				id = "native_games::examples/06 crossword — commit, refill, undo, budget::undo returns exactly the uncommitted tiles, to the slots they came from",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					play(game, WIN_SCRIPT, 1)
					local before = game.dump()
					local rackBefore = {}
					for slot = 1, 7 do
						rackBefore[slot] = game.rackLetter(slot)
					end

					game.select(4)
					game.place(2, 5)
					game.select(3)
					game.place(3, 5)
					game.select(6)
					game.place(5, 5)
					expect((game.rackCount())):toBe(4)
					game.undo()
					expect((game.rackCount())):toBe(7)
					for slot = 1, 7 do
						expect((game.rackLetter(slot))):toBe(rackBefore[slot])
					end
					expect((game.dump())):toBe(before)

					expect((game.selected())):toBeNil()
					game.select(4)
					game.place(3, 4)
					expect(game.pendingAt(3, 4) ~= nil):toBe(true)
					dispose()
				end,
			})

			it("A REFUSED SUBMIT CHANGES NOTHING — every tile stays where the player put it", {
				id = "native_games::examples/06 crossword — commit, refill, undo, budget::A REFUSED SUBMIT CHANGES NOTHING — every tile stays where the player put it",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					game.select(1)
					game.place(4, 4)
					game.select(2)
					game.place(4, 5)
					game.select(3)
					game.place(4, 6)
					local before = game.dump()
					local counters = #ctx.target:GetChildren()
					game.submit()
					expect((game.dump())):toBe(before)
					expect((game.score())):toBe(0)
					expect((game.turn())):toBe(1)
					expect((game.rackCount())):toBe(4)
					expect(game.pendingAt(4, 4) ~= nil):toBe(true)
					expect(game.pendingAt(4, 5) ~= nil):toBe(true)
					expect(game.pendingAt(4, 6) ~= nil):toBe(true)
					expect((game.committedAt(4, 4))):toBeNil()

					for _ = 1, 20 do
						game.submit()
					end
					expect((game.dump())):toBe(before)
					expect(#ctx.target:GetChildren()):toBe(counters)
					dispose()
				end,
			})

			it("the turn budget decrements only on a commit", {
				id = "native_games::examples/06 crossword — commit, refill, undo, budget::the turn budget decrements only on a commit",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					expect((game.turnsLeft())):toBe(6)
					game.submit()
					expect((game.turnsLeft())):toBe(6)
					game.select(1)
					game.place(4, 4)
					game.select(2)
					game.place(4, 5)
					game.submit()
					expect((game.turnsLeft())):toBe(6)
					game.undo()
					expect((game.turnsLeft())):toBe(6)
					play(game, WIN_SCRIPT, 1)
					expect((game.turnsLeft())):toBe(5)
					dispose()
				end,
			})

			it("the legal-next-cell cue follows the rules, and locks with the axis", {
				id = "native_games::examples/06 crossword — commit, refill, undo, budget::the legal-next-cell cue follows the rules, and locks with the axis",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)

					expect((game.cellState(4, 4))):toBe("centre")
					expect((game.cellState(1, 1))):toBe("idle")
					game.select(1)
					game.place(4, 4)

					expect((game.cellState(4, 3))):toBe("legal")
					expect((game.cellState(3, 4))):toBe("legal")
					game.select(2)
					game.place(4, 5)

					expect((game.cellState(4, 3))):toBe("legal")
					expect((game.cellState(3, 4))):toBe("idle")
					expect((game.cellState(4, 4))):toBe("pending")
					dispose()
				end,
			})
		end)

		describe("examples/06 crossword — both endings, and the way back", function()
			it("reaching the goal wins, and the screen says which ending it was", {
				id = "native_games::examples/06 crossword — both endings, and the way back::reaching the goal wins, and the screen says which ending it was",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					play(game, WIN_SCRIPT)
					expect((game.phase())):toBe("won")
					expect((game.score())):toBe(67)
					expect(game.score() >= rules.GOAL):toBe(true)
					local hint = Nodes.as(findPath(ctx.node, game.hintPath), "TextLabel").Text
					expect(string.find(hint, "you win!", 1, true) ~= nil):toBe(true)
					expect(string.find(hint, "67 points", 1, true) ~= nil):toBe(true)
					expect(string.find(hint, "4 of 6 turns", 1, true) ~= nil):toBe(true)

					local dump = game.dump()
					game.select(1)
					game.place(1, 1)
					game.submit()
					expect((game.dump())):toBe(dump)

					tap(ctx, game.resetPath)
					expect((game.phase())):toBe("playing")
					expect((game.score())):toBe(0)
					dispose()
				end,
			})

			it("spending the budget without reaching the goal loses, and says so", {
				id = "native_games::examples/06 crossword — both endings, and the way back::spending the budget without reaching the goal loses, and says so",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					play(game, LOSS_SCRIPT)
					expect((game.phase())):toBe("lost")
					expect((game.score())):toBe(14)
					expect((game.turnsLeft())):toBe(0)
					local hint = Nodes.as(findPath(ctx.node, game.hintPath), "TextLabel").Text
					expect(hint):toBe("Out of turns at 14 of 60 points. Press Start over to play again.")
					tap(ctx, game.resetPath)
					expect((game.phase())):toBe("playing")
					expect((game.turnsLeft())):toBe(6)
					dispose()
				end,
			})

			it("restart returns EVERY observable to its seeded start", {
				id = "native_games::examples/06 crossword — both endings, and the way back::restart returns EVERY observable to its seeded start",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					local start = game.dump()
					local startHint = game.hintText()
					local startWord = game.wordText()
					play(game, WIN_SCRIPT, 2)
					game.select(1)
					game.place(1, 1)
					game.select(2)
					game.place(4, 1)
					expect(game.score() > 0):toBe(true)
					tap(ctx, game.resetPath)
					expect((game.dump())):toBe(start)
					expect((game.hintText())):toBe(startHint)
					expect((game.wordText())):toBe(startWord)
					expect((game.selected())):toBeNil()
					expect((game.turn())):toBe(1)

					play(game, WIN_SCRIPT, 1)
					expect((game.score())):toBe(16)
					dispose()
				end,
			})
		end)

		describe("examples/06 crossword — robustness", function()
			it("rapid alternating input leaves no stale selection or held tile", {
				id = "native_games::examples/06 crossword — robustness::rapid alternating input leaves no stale selection or held tile",
				run = function()
					local ctx = makeWorld()
					local game, dispose = newGame(ctx)
					for _ = 1, 20 do
						tap(ctx, game.rackPath(1))
						tap(ctx, game.cellPath(4, 4))
						tap(ctx, game.cellPath(4, 4))
						tap(ctx, game.submitPath)
						tap(ctx, game.undoPath)
						tap(ctx, game.rackPath(2))
						tap(ctx, game.rackPath(2))
						tap(ctx, game.resetPath)
					end
					expect((game.selected())):toBeNil()
					expect((game.rackCount())):toBe(7)
					expect((game.score())):toBe(0)
					expect((game.turn())):toBe(1)
					expect((game.phase())):toBe("playing")
					dispose()
				end,
			})

			it("tears down to a registry baseline after dispose", {
				id = "native_games::examples/06 crossword — robustness::tears down to a registry baseline after dispose",
				run = function()
					local ctx = makeWorld()
					local baseline = #ctx.target:GetChildren()
					local game, dispose = newGame(ctx)
					play(game, WIN_SCRIPT, 2)
					tap(ctx, game.rackPath(1))
					tap(ctx, game.cellPath(1, 1))
					dispose()
					local after = #ctx.target:GetChildren()
					expect(after):toBe(baseline)
				end,
			})
		end)
	end

	do
		local match3 = require("../examples/gallery/examples/07_match3")
		local swapBoard = {
			{ "a", "a", "b", "c", "d", "e" },
			{ "c", "d", "a", "e", "b", "c" },
			{ "e", "b", "c", "d", "a", "b" },
			{ "b", "c", "d", "e", "c", "a" },
			{ "d", "e", "b", "a", "e", "d" },
			{ "a", "c", "e", "b", "d", "c" },
		}
		local dropBoard = {
			{ "b", "c", "d", "e", "a", "b" },
			{ "c", "d", "e", "a", "b", "c" },
			{ "a", "a", "b", "d", "e", "a" },
			{ "d", "e", "a", "b", "c", "d" },
			{ "e", "a", "b", "c", "d", "e" },
			{ "a", "b", "c", "d", "e", "a" },
		}
		local function newGame(board: { { string } }?, reduced: boolean?)
			local ctx = makeWorld()
			ctx.engine.environment.poke(assert(ctx.guiService), "ReducedMotionEnabled", reduced == true)
			local game, dispose = mountGame(ctx, match3)
			game.debugSetBoard(board or swapBoard)
			return game, ctx, dispose
		end
		local function tile(ctx: World, id: number?)
			return find(ctx.node, "tile" .. assert(id))
		end
		local function advanceTo(game: { read phase: () -> string }, ctx: World, phase: string)
			for _ = 1, 2400 do
				if game.phase() == phase then
					return
				end
				ctx.engine.heartbeat:Fire(0.01)
			end
			error("Match3 did not reach " .. phase)
		end
		local function sameArray<T>(actual: { read [number]: T }, expected: { read [number]: T })
			expect(#actual):toBe(#expected)
			for index, value in expected do
				expect(actual[index]):toBe(value)
			end
		end
		describe("examples/07 native Match3 parity", function()
			it("keeps tile identity while a valid swap travels between endpoints", {
				id = "native_games::examples/07 native Match3 parity::keeps tile identity while a valid swap travels between endpoints",
				run = function()
					local game, ctx, dispose = newGame()
					local id = game.tileIdAt(1, 3)
					local original = Nodes.as(tile(ctx, id), "CanvasGroup")
					expect(original.Position.Y.Offset):toBe(0)
					game.swap(1, 3, 2, 3)
					expect((game.tileIdAt(2, 3))):toBe(id)
					expect((tile(ctx, id))):toBe(original)
					ctx.engine.heartbeat:Fire(0.05)
					expect(original.Position.Y.Offset > 0 and original.Position.Y.Offset < 48):toBe(true)
					expect((game.phase())):toBe("swap")
					dispose()
					expect((Nodes.isDestroyed(original))):toBe(true)
					expect((engineLib.connections(ctx.engine.heartbeat))):toBe(0)
				end,
			})

			it("fades retiring tiles then drops survivors and introduces new tiles above the board", {
				id = "native_games::examples/07 native Match3 parity::fades retiring tiles then drops survivors and introduces new tiles above the board",
				run = function()
					local game, ctx, dispose = newGame(dropBoard)
					local oldIds = game.tileIds()
					local removed = Nodes.as(tile(ctx, game.tileIdAt(3, 1)), "CanvasGroup")
					local survivorId = game.tileIdAt(2, 1)
					local survivor = Nodes.as(tile(ctx, survivorId), "CanvasGroup")
					game.swap(3, 3, 4, 3)
					advanceTo(game, ctx, "remove")
					expect((game.tileIdAt(3, 1))):toBe(nil)
					expect((Nodes.isDestroyed(removed))):toBe(false)
					ctx.engine.heartbeat:Fire(0.04)
					expect(removed.GroupTransparency > 0 and removed.GroupTransparency < 1):toBe(true)
					advanceTo(game, ctx, "gravity")
					expect((Nodes.isDestroyed(removed))):toBe(true)
					expect((game.tileIdAt(3, 1))):toBe(survivorId)
					ctx.engine.heartbeat:Fire(0.04)
					expect(survivor.Position.Y.Offset > 48 and survivor.Position.Y.Offset < 96):toBe(true)
					advanceTo(game, ctx, "refill")
					local newId = assert(game.tileIdAt(1, 1))
					local arrived = Nodes.as(tile(ctx, newId), "CanvasGroup")
					expect((table.find(oldIds, newId))):toBe(nil)
					expect(arrived.Position.Y.Offset < 0):toBe(true)
					local board = Nodes.as(find(ctx.node, "board"), "Frame")
					expect(board.ClipsDescendants):toBe(true)
					expect(arrived:IsDescendantOf(board)):toBe(true)
					local startY = arrived.Position.Y.Offset
					advanceTo(game, ctx, "land")
					ctx.engine.heartbeat:Fire(0.04)
					expect(arrived.Position.Y.Offset > startY and arrived.Position.Y.Offset < 0):toBe(true)
					advanceTo(game, ctx, "idle")
					expect(#game.tileIds()):toBe(36)
					expect((game.moves())):toBe(1)
					expect(game.score() >= 3):toBe(true)
					dispose()
					expect((engineLib.connections(ctx.engine.heartbeat))):toBe(0)
				end,
			})

			it("reverts a refused swap and keeps the board and move budget unchanged", {
				id = "native_games::examples/07 native Match3 parity::reverts a refused swap and keeps the board and move budget unchanged",
				run = function()
					local game, ctx, dispose = newGame()
					local before = game.boardSnapshot()
					local id = game.tileIdAt(1, 1)
					local original = Nodes.as(tile(ctx, id), "CanvasGroup")
					game.swap(1, 1, 1, 2)
					ctx.engine.heartbeat:Fire(0.05)
					expect(original.Position.X.Offset > 0 and original.Position.X.Offset < 48):toBe(true)
					advanceTo(game, ctx, "revert")
					local departingX = original.Position.X.Offset
					ctx.engine.heartbeat:Fire(0.05)
					expect(original.Position.X.Offset < departingX):toBe(true)
					advanceTo(game, ctx, "idle")
					sameArray(game.boardSnapshot(), before)
					expect((game.tileIdAt(1, 1))):toBe(id)
					expect((game.moves())):toBe(0)
					expect(string.find(game.hintText(), "no run", 1, true) ~= nil):toBe(true)
					dispose()
				end,
			})

			it("keeps deterministic results under native reduced motion and changes paint immediately", {
				id = "native_games::examples/07 native Match3 parity::keeps deterministic results under native reduced motion and changes paint immediately",
				run = function()
					local outcomes: { { board: { string }, score: number, moves: number, log: { string }, ids: { number } } } =
						{}
					for _, reduced in { false, true } do
						local game, ctx, dispose = newGame(swapBoard, reduced)
						local moving = Nodes.as(tile(ctx, game.tileIdAt(1, 3)), "CanvasGroup")
						game.swap(1, 3, 2, 3)
						expect(moving.Position.Y.Offset):toBe(if reduced then 48 else 0)
						advanceTo(game, ctx, "idle")
						table.insert(outcomes, {
							board = game.boardSnapshot(),
							score = game.score(),
							moves = game.moves(),
							log = game.phaseLog(),
							ids = game.tileIds(),
						})
						dispose()
					end
					sameArray(outcomes[1].board, outcomes[2].board)
					sameArray(outcomes[1].log, outcomes[2].log)
					sameArray(outcomes[1].ids, outcomes[2].ids)
					expect(outcomes[1].score):toBe(outcomes[2].score)
					expect(outcomes[1].moves):toBe(outcomes[2].moves)
					local game, ctx, dispose = newGame()
					local moving = Nodes.as(tile(ctx, game.tileIdAt(1, 3)), "CanvasGroup")
					game.swap(1, 3, 2, 3)
					ctx.engine.heartbeat:Fire(0.03)
					ctx.engine.environment.poke(assert(ctx.guiService), "ReducedMotionEnabled", true)
					expect(moving.Position.Y.Offset):toBe(48)
					dispose()
					expect(
						(
							engineLib.connections(
								Nodes.as(ctx.guiService, "GuiService"):GetPropertyChangedSignal("ReducedMotionEnabled")
							)
						)
					):toBe(0)
				end,
			})

			it("retries failed artwork through native controls without replacing tile identity", {
				id = "native_games::examples/07 native Match3 parity::retries failed artwork through native controls without replacing tile identity",
				run = function()
					local game, ctx, dispose = newGame()
					local original = assert(tile(ctx, game.tileIdAt(1, 1)))
					local image = Nodes.as(find(original, "img"), "ImageLabel")
					local asset = image.Image
					Nodes.fire(Nodes.as(find(ctx.node, "Break"), "TextButton").Activated)
					expect(image.Image):toBe(game.pendingImage)
					expect(string.find(game.artStatusText(), "failed", 1, true) ~= nil):toBe(true)
					expect(Nodes.as(find(original, "hit"), "TextButton").Text ~= ""):toBe(true)
					Nodes.fire(Nodes.as(find(ctx.node, "Reload"), "TextButton").Activated)
					expect(string.find(game.artStatusText(), "loading 5", 1, true) ~= nil):toBe(true)
					Nodes.fire(Nodes.as(find(ctx.node, "Deliver"), "TextButton").Activated)
					expect(image.Image):toBe(asset)
					expect((game.artStatusText())):toBe("Artwork: all 5 ready")
					expect((tile(ctx, game.tileIdAt(1, 1)))):toBe(original)
					expect(Nodes.as(find(original, "hit"), "TextButton").Text):toBe("")
					dispose()
				end,
			})

			it("selects detector taps once and swaps adjacent tiles with mouse and touch", {
				id = "native_games::examples/07 native Match3 parity::selects detector taps once and swaps adjacent tiles with mouse and touch",
				run = function()
					local game, ctx, dispose = newGame()
					local first = Nodes.as(find(assert(tile(ctx, game.tileIdAt(1, 3))), "hit"), "TextButton")
					local second = Nodes.as(find(assert(tile(ctx, game.tileIdAt(2, 3))), "hit"), "TextButton")
					for _, hit in { first, second } do
						ctx.engine.environment.poke(hit, "AbsolutePosition", ctx.types.Vector2.new(100, 100))
						ctx.engine.environment.poke(hit, "AbsoluteSize", ctx.types.Vector2.new(44, 44))
					end
					local origin = ctx.types.Vector2.new(120, 120)
					local mouse = { UserInputType = ctx.types.Enum.UserInputType.MouseButton1 }
					local touch = { UserInputType = ctx.types.Enum.UserInputType.Touch }
					local firstDrag = Nodes.as(find(first, "SwapDrag"), "UIDragDetector")
					Nodes.fire(firstDrag.DragStart, origin)
					Nodes.fire(firstDrag.DragEnd, origin)
					expect((first:GetAttribute("selected"))):toBe(true)
					Nodes.fire(first.Activated, mouse)
					expect((first:GetAttribute("selected"))):toBe(true)
					Nodes.fire(firstDrag.DragStart, origin)
					Nodes.fire(firstDrag.DragEnd, origin)
					Nodes.fire(first.Activated, mouse)
					expect((first:GetAttribute("selected"))):toBe(false)
					Nodes.fire(firstDrag.DragStart, origin)
					Nodes.fire(firstDrag.DragEnd, origin)
					local secondDrag = Nodes.as(find(second, "SwapDrag"), "UIDragDetector")
					Nodes.fire(secondDrag.DragStart, origin)
					Nodes.fire(secondDrag.DragContinue, origin + ctx.types.Vector2.new(3, 2))
					Nodes.fire(secondDrag.DragEnd, origin + ctx.types.Vector2.new(3, 2))
					Nodes.fire(second.Activated, touch)
					expect((game.isResolving())):toBe(true)
					advanceTo(game, ctx, "idle")
					expect((game.moves())):toBe(1)
					expect(game.score() >= 3):toBe(true)
					dispose()
				end,
			})

			it("uses detector release position and preserves the next keyboard activation after dragging", {
				id = "native_games::examples/07 native Match3 parity::uses detector release position and preserves the next keyboard activation after dragging",
				run = function()
					local game, ctx, dispose = newGame()
					local first = Nodes.as(find(assert(tile(ctx, game.tileIdAt(1, 1))), "hit"), "TextButton")
					local drag = Nodes.as(find(first, "SwapDrag"), "UIDragDetector")
					Nodes.fire(drag.DragStart, ctx.types.Vector2.new(20, 20))
					Nodes.fire(drag.DragEnd, ctx.types.Vector2.new(52, 20))
					Nodes.fire(first.Activated, { UserInputType = ctx.types.Enum.UserInputType.MouseButton1 })
					expect((game.isResolving())):toBe(true)
					advanceTo(game, ctx, "idle")
					expect((game.moves())):toBe(0)
					Nodes.fire(first.SelectionGained)
					Nodes.fire(Nodes.as(find(ctx.target, "Activate"), "InputAction").Pressed)
					expect((first:GetAttribute("selected"))):toBe(true)
					Nodes.fire(first.Activated, { UserInputType = ctx.types.Enum.UserInputType.Gamepad1 })
					expect((first:GetAttribute("selected"))):toBe(false)
					dispose()
				end,
			})

			it("cancels uncaptured releases, outside taps and drags that return to their start", {
				id = "native_games::examples/07 native Match3 parity::cancels uncaptured releases, outside taps and drags that return to their start",
				run = function()
					local game, ctx, dispose = newGame()
					local first = Nodes.as(find(assert(tile(ctx, game.tileIdAt(1, 1))), "hit"), "TextButton")
					ctx.engine.environment.poke(first, "AbsolutePosition", ctx.types.Vector2.new(100, 100))
					ctx.engine.environment.poke(first, "AbsoluteSize", ctx.types.Vector2.new(44, 44))
					local drag = Nodes.as(find(first, "SwapDrag"), "UIDragDetector")
					local origin = ctx.types.Vector2.new(140, 120)
					Nodes.fire(drag.DragEnd, origin)
					expect((first:GetAttribute("selected"))):toBe(false)
					Nodes.fire(drag.DragStart, origin)
					Nodes.fire(drag.DragEnd, origin + ctx.types.Vector2.new(8, 0))
					expect((first:GetAttribute("selected"))):toBe(false)
					Nodes.fire(drag.DragStart, origin)
					Nodes.fire(drag.DragContinue, origin + ctx.types.Vector2.new(32, 0))
					Nodes.fire(drag.DragEnd, origin)
					expect((first:GetAttribute("selected"))):toBe(false)
					expect((game.isResolving())):toBe(false)
					expect((game.moves())):toBe(0)
					dispose()
				end,
			})

			it("selects with native keyboard and gamepad events and keeps grid neighbors current", {
				id = "native_games::examples/07 native Match3 parity::selects with native keyboard and gamepad events and keeps grid neighbors current",
				run = function()
					local game, ctx, dispose = newGame()
					local first = Nodes.as(find(assert(tile(ctx, game.tileIdAt(1, 3))), "hit"), "TextButton")
					local second = Nodes.as(find(assert(tile(ctx, game.tileIdAt(2, 3))), "hit"), "TextButton")
					expect(first.NextSelectionDown):toBe(second)
					expect(first.NextSelectionRight):toBe(find(assert(tile(ctx, game.tileIdAt(1, 4))), "hit"))
					Nodes.fire(first.SelectionGained)
					local action = Nodes.as(find(ctx.target, "Activate"), "InputAction")
					expect(action ~= nil):toBe(true)
					Nodes.fire(action.Pressed)
					expect((first:GetAttribute("selected"))):toBe(true)
					Nodes.fire(first.SelectionLost)
					Nodes.fire(second.Activated, {
						UserInputType = ctx.types.Enum.UserInputType.Gamepad1,
						KeyCode = ctx.types.Enum.KeyCode.ButtonA,
					})
					expect((game.isResolving())):toBe(true)
					expect(game.tileIdAt(2, 3) ~= nil):toBe(true)
					advanceTo(game, ctx, "idle")
					for row = 1, 6 do
						for col = 1, 5 do
							local hit = Nodes.as(find(assert(tile(ctx, game.tileIdAt(row, col))), "hit"), "TextButton")
							expect(hit.NextSelectionRight):toBe(
								find(assert(tile(ctx, game.tileIdAt(row, col + 1))), "hit")
							)
						end
					end
					dispose()
				end,
			})
		end)
	end
end
