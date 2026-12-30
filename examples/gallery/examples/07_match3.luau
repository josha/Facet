--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)

local assets = require("./assets")

type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)

local ROWS = 6
local COLS = 6

local function build(ctx: ExampleContext)
	local round = require("./match_phases")(ctx, function()
		return ctx.runService or game:GetService("RunService")
	end)

	local UI = round.gridState.UI
	local Compose = round.gridState.Compose
	local Host = round.gridState.Host
	local UDim2 = round.gridState.UDim2
	local Vector2 = round.gridState.Vector2
	local Color3 = round.gridState.Color3
	local Enum = round.gridState.Enum
	local board = round.gridState.board
	local findMatches = round.gridState.findMatches
	local hasLegalMove = round.gridState.hasLegalMove
	local syncSelection = round.gridState.syncSelection
	local items = round.gridState.items
	local syncKinds = round.gridState.syncKinds
	local score = round.gridState.score
	local moves = round.gridState.moves
	local message = round.gridState.message
	local resolving = round.gridState.resolving
	local selected = round.gridState.selected
	local kindHandle = round.gridState.kindHandle
	local PENDING = round.gridState.PENDING
	local deliverArt = round.gridState.deliverArt
	local reloadArt = round.gridState.reloadArt
	local failArt = round.gridState.failArt
	local artStatus = round.gridState.artStatus
	local tilesById = round.gridState.tilesById
	local link = round.gridState.link
	local phaseLog = round.phaseLog
	local stopTicking = round.stopTicking
	local beginSwap = round.beginSwap
	local activateTile = round.activateTile
	local reset = round.reset
	local slots: { [string]: GuiObject } = {}
	local function TileView(item: ReadOnlyValue<{ id: number }>)
		local tile = tilesById[item:peek().id]
		local kind = Compose.cell(tile.kind)
		local position = Compose.cell({
			row = if tile.spawnRow ~= nil then tile.spawnRow else tile.row,
			col = tile.col,
		})
		local marked = Compose.cell(false)

		local dragOrigin: Vector2?, dragDelta: Vector2?
		local dragMoved = false
		function tile.setKind(value)
			kind:set(value)
		end
		function tile.setPosition(value)
			position:set(value)
		end
		function tile.setMarked(value)
			marked:set(value)
		end
		local isLeaving = Compose.cell(false)
		function tile.setLeaving(value)
			isLeaving:set(value)
		end
		Compose.cleanup(function()
			tile.setKind, tile.setPosition, tile.setMarked, tile.setLeaving, tile.hit = nil, nil, nil, nil, nil
		end)
		local image = Compose.formula(function(use: Use)
			local handle = kindHandle[use(kind)]
			if use(handle.state) ~= "ready" then
				return PENDING
			end
			local resolved = use(handle.value)
			return if resolved ~= nil then resolved else PENDING
		end)

		local fallbackLabel = Compose.formula(function(use: Use)
			local current = use(kind)
			local ready = use(kindHandle[current].state) == "ready"
			return if ready then "" else assets.match3Tiles[current].label
		end)
		local picked = Compose.formula(function(use: Use)
			if use(marked) then
				return true
			end
			local sel = use(selected)
			local at = use(position)
			return sel ~= nil and sel[1] == at.row and sel[2] == at.col
		end)
		local targetTransparency = Compose.formula(function(use: Use)
			return if use(isLeaving) then 1 else 0
		end)
		local plate = Host.CanvasGroup(`tile{tile.id}`)({
			Size = UDim2.fromOffset(44, 44),
			(function()
				local art = Host.ImageLabel "img" {
					BackgroundTransparency = 1,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(0.7, 0.7),
					Image = image,
				}
				local previous: string? = nil
				Compose.watch(function(use: Use)
					local tag = "facet-icon-" .. assets.match3Tints[use(kind)]
					if previous then
						art:RemoveTag(previous)
					end
					art:AddTag(tag)
					previous = tag
				end)
				return art
			end)(),
			UI.Button "hit" {
				ref = function(node)
					tile.hit = node
				end,
				NextSelectionLeft = link(tile.id, "left"),
				NextSelectionRight = link(tile.id, "right"),
				NextSelectionUp = link(tile.id, "up"),
				NextSelectionDown = link(tile.id, "down"),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutomaticSize = Enum.AutomaticSize.None,
				Size = UDim2.fromScale(1, 1),
				label = fallbackLabel,
				name = function(use: Use)
					return assets.match3Tiles[use(kind)].name
				end,
				selected = picked,
				TextSize = 16,
				Host.UIStroke "Selection" {
					Thickness = 3,
					Color = Color3.new(1, 1, 1),
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Transparency = function(use: Use)
						return if use(picked) then 0 else 1
					end,
				},
				onActivate = function(input: InputObject?, _clicks: number?)
					if
						input
						and (
							input.UserInputType == Enum.UserInputType.MouseButton1
							or input.UserInputType == Enum.UserInputType.Touch
						)
					then
						return
					end
					activateTile(tile)
				end,
				Host.UIDragDetector "SwapDrag" {
					ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset,
					Enabled = function(use: Use)
						return not use(resolving)
					end,
					DragStart = function(at: Vector2)
						dragOrigin = if resolving:peek() then nil else at
						dragDelta = nil
						dragMoved = false
					end,
					DragContinue = function(at: Vector2)
						if dragOrigin then
							local delta = at - dragOrigin
							dragDelta = delta
							dragMoved = dragMoved or delta.Magnitude >= 16
						end
					end,
					DragEnd = function(at: Vector2?)
						local origin = dragOrigin
						local delta = if origin and at then at - origin else dragDelta
						dragOrigin, dragDelta = nil, nil
						local hit = tile.hit
						if not origin or resolving:peek() or not hit then
							return
						end
						if delta and delta.Magnitude >= 16 then
							local horizontal = math.abs(delta.X) > math.abs(delta.Y)
							local r = tile.row + (if horizontal then 0 else (if delta.Y > 0 then 1 else -1))
							local c = tile.col + (if horizontal then (if delta.X > 0 then 1 else -1) else 0)
							if r >= 1 and r <= ROWS and c >= 1 and c <= COLS then
								selected:set(nil)
								beginSwap(tile.row, tile.col, r, c)
							end
						elseif at and not dragMoved then
							local position, size = hit.AbsolutePosition, hit.AbsoluteSize
							if
								at.X >= position.X
								and at.Y >= position.Y
								and at.X < position.X + size.X
								and at.Y < position.Y + size.Y
							then
								activateTile(tile)
							end
						end
					end,
				},
			},
		})
		plate:AddTag("facet-control")
		return UI.Travel {
			motion = "spring",
			transparency = targetTransparency,
			destination = function(use: Use): GuiObject
				local at = use(position)
				return assert(slots[`{at.row},{at.col}`])
			end,
			content = function(): GuiObject
				return plate
			end,
		}
	end
	local function boardView()
		local children: { Child } = {}
		for row = -ROWS, ROWS do
			for col = 1, COLS do
				local slot = Host.Frame {
					Name = `slot{row}_{col}`,
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(44, 44),
					Position = UDim2.fromOffset((col - 1) * 48, (row - 1) * 48),
				}
				slots[`{row},{col}`] = slot
				table.insert(children, slot)
			end
		end
		local node = UI.ZStack "board" {
			ClipsDescendants = true,
			width = COLS * 48,
			height = ROWS * 48,
			Host.Frame {
				Name = "slots",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				table.unpack(children),
			},
			Compose.OrderedCollection {
				from = items,
				key = function(item: { id: number })
					return item.id
				end,
				render = TileView,
			},
		}
		syncSelection()
		return node
	end
	local hintSig: ReadOnlyValue<string>? = nil
	local function Match3()
		local hint = Compose.formula(function(use: Use): string
			local said = use(message)
			if said ~= "" then
				return said
			end
			if use(resolving) then
				return "The board is settling — tiles are clearing, dropping and refilling."
			end
			if use(selected) == nil then
				return "Drag a tile onto a neighbor, or select two neighboring tiles. Three in a row clears."
			end
			return "Now tap a tile next to it — or tap the same tile again to put it down."
		end)
		hintSig = hint
		local scoreText = Compose.formula(function(use: Use)
			return `Score {use(score)}`
		end)
		local movesText = Compose.formula(function(use: Use)
			return if use(moves) == 1 then "1 swap" else `{use(moves)} swaps`
		end)
		return UI.Screen "Match3" {
			align = "center",
			UI.ScrollView "Page" {
				gap = "s",
				align = "stretch",
				maxWidth = 480,
				UI.Text "Title" { text = "Facet Match-3", textRole = "title", TextWrapped = true },
				UI.Text "Hint" { text = hint, TextWrapped = true },
				UI.HStack "Stats" {
					gap = "m",
					wrap = true,
					UI.Text "Score" { text = scoreText },
					UI.Text "Moves" { text = movesText },
				},
				boardView(),
				UI.Text "ArtStatus" { text = artStatus, TextWrapped = true },
				UI.HStack "Art" {
					wrap = true,
					gap = "s",
					UI.Button "Reload" { label = "Reload art", onActivate = reloadArt },
					UI.Button "Deliver" {
						label = "Deliver art",
						onActivate = function()
							local n = deliverArt()
							message:set(
								if n > 0 then `Delivered {n} tile pictures.` else "Nothing was waiting to be delivered."
							)
						end,
					},
					UI.Button "Break" { label = "Fail a load", onActivate = failArt },
				},
				UI.Button "Reset" { label = "New board", onActivate = reset },
			},
		}
	end
	local function tilePath(id: number): string
		return `/Match3/Page/board/tiles/tile{id}`
	end

	return {
		title = "Match-3",
		screen = Match3,
		pendingImage = PENDING,
		rows = ROWS,
		cols = COLS,
		kindAt = function(r: number, c: number): string
			local tile = board[r][c]
			return if tile ~= nil then tile.kind else ""
		end,
		boardSnapshot = function(): { string }
			local out: { string } = {}
			for r = 1, ROWS do
				for c = 1, COLS do
					local tile = board[r][c]
					table.insert(out, if tile ~= nil then tile.kind else "")
				end
			end
			return out
		end,
		score = function(): number
			return score:peek()
		end,
		moves = function(): number
			return moves:peek()
		end,
		hintText = function(): string
			return assert(hintSig):peek()
		end,
		artStatusText = function(): string
			return artStatus:peek()
		end,
		hasLegalMove = hasLegalMove,
		findMatches = findMatches,
		reset = reset,
		deliverArt = deliverArt,
		tileIdAt = function(r: number, c: number): number?
			local tile = board[r][c]
			return if tile ~= nil then tile.id else nil
		end,
		tileIds = function(): { number }
			local out: { number } = {}
			for r = 1, ROWS do
				for c = 1, COLS do
					local tile = board[r][c]
					if tile ~= nil then
						table.insert(out, tile.id)
					end
				end
			end
			return out
		end,
		tilePath = tilePath,
		phase = round.phase,
		phaseLog = function(): { string }
			return table.clone(phaseLog)
		end,
		isResolving = function(): boolean
			return resolving:peek()
		end,
		tickHookActive = round.tickHookActive,
		cellPath = function(r: number, c: number): string
			local tile = board[r][c]
			return if tile ~= nil then `{tilePath(tile.id)}/hit` else "/Match3/Page/board/tiles/none/hit"
		end,
		imagePath = function(r: number, c: number): string
			local tile = board[r][c]
			return if tile ~= nil then `{tilePath(tile.id)}/img` else "/Match3/Page/board/tiles/none/img"
		end,
		hintPath = "/Match3/Page/Hint",
		artStatusPath = "/Match3/Page/ArtStatus",
		reloadPath = "/Match3/Page/Art/Reload",
		deliverPath = "/Match3/Page/Art/Deliver",
		breakPath = "/Match3/Page/Art/Break",
		resetPath = "/Match3/Page/Reset",
		swap = function(r1: number, c1: number, r2: number, c2: number)
			if resolving:peek() then
				return
			end
			beginSwap(r1, c1, r2, c2)
		end,
		debugSetBoard = function(board2d: { { string } })
			for r = 1, ROWS do
				for c = 1, COLS do
					local tile = board[r][c]
					if tile ~= nil then
						tile.kind = board2d[r][c]
					end
				end
			end
			syncKinds()
		end,
		dispose = function()
			stopTicking()
		end,
	}
end
return {
	title = "Match-3",
	build = build,
}
