--!strict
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
	local makeWorld = require("./native_games_fixtures").makeWorld
	local mountGame = require("./native_games_fixtures").mountGame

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
			return find(assert(ctx.node), "tile" .. assert(id))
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
			local case = Cases.bdd(it, "native_games::examples/07 native Match3 parity::")
			case("keeps tile identity while a valid swap travels between endpoints", function()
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
			end)

			case("fades retiring tiles then drops survivors and introduces new tiles above the board", function()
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
				local board = Nodes.as(find(assert(ctx.node), "board"), "Frame")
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
			end)

			case("reverts a refused swap and keeps the board and move budget unchanged", function()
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
			end)

			case("keeps deterministic results under native reduced motion and changes paint immediately", function()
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
			end)

			case("retries failed artwork through native controls without replacing tile identity", function()
				local game, ctx, dispose = newGame()
				local original = assert(tile(ctx, game.tileIdAt(1, 1)))
				local image = Nodes.as(find(original, "img"), "ImageLabel")
				local asset = image.Image
				Nodes.fire(Nodes.as(find(assert(ctx.node), "Break"), "TextButton").Activated)
				expect(image.Image):toBe(game.pendingImage)
				expect(string.find(game.artStatusText(), "failed", 1, true) ~= nil):toBe(true)
				expect(Nodes.as(find(original, "hit"), "TextButton").Text ~= ""):toBe(true)
				Nodes.fire(Nodes.as(find(assert(ctx.node), "Reload"), "TextButton").Activated)
				expect(string.find(game.artStatusText(), "loading 5", 1, true) ~= nil):toBe(true)
				Nodes.fire(Nodes.as(find(assert(ctx.node), "Deliver"), "TextButton").Activated)
				expect(image.Image):toBe(asset)
				expect((game.artStatusText())):toBe("Artwork: all 5 ready")
				expect((tile(ctx, game.tileIdAt(1, 1)))):toBe(original)
				expect(Nodes.as(find(original, "hit"), "TextButton").Text):toBe("")
				dispose()
			end)

			case("selects detector taps once and swaps adjacent tiles with mouse and touch", function()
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
			end)

			case("uses detector release position and preserves the next keyboard activation after dragging", function()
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
			end)

			case("cancels uncaptured releases, outside taps and drags that return to their start", function()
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
			end)

			case("selects with native keyboard and gamepad events and keeps grid neighbors current", function()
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
						expect(hit.NextSelectionRight):toBe(find(assert(tile(ctx, game.tileIdAt(row, col + 1))), "hit"))
					end
				end
				dispose()
			end)
		end)
	end
end
