--!strict
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type PickerOption = typeof(require("@repo/tools/typecheck/aliases").PickerOption)
type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
type TableColumn = typeof(require("@repo/tools/typecheck/aliases").TableColumnOf<<Game, string>>())
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type ScrollViewProps = typeof(require("@repo/tools/typecheck/aliases").ScrollViewProps)
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ChipRequestProps = typeof(require("@repo/tools/typecheck/aliases").ChipRequestProps)
type ShortcutHintActionProps = typeof(require("@repo/tools/typecheck/aliases").ShortcutHintActionProps)
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type TextInputCellProps = typeof(require("@repo/tools/typecheck/aliases").TextInputCellProps)
local modelModule = require("./model")
type Game = modelModule.Game
type Actions = modelModule.Actions

return function(
	Facet: FacetModule,
	runtime: Runtime,
	actions: Actions,
	screens: { read CANVAS: { w: number, h: number }, read SHORT_HEIGHT: number }
)
	local details = require("./game_detail")(Facet, runtime, actions, screens)
	local layout = details.layout
	local elements = details.chromeView.elements
	local Compose = elements.Compose
	local Host = elements.Host
	local civil = elements.civil
	local model = elements.model
	local D2 = elements.D2
	local V2 = elements.V2
	local E = elements.E
	local UI = elements.UI
	local touchEnabled = elements.touchEnabled
	local selectedCard = elements.selectedCard
	local words = elements.words
	local quiet = elements.quiet
	local button = elements.button
	local measure = elements.measure
	local collection = elements.collection
	local stage = elements.stage
	local toastFor = elements.toastFor
	local gameCard = details.gameCard
	local detailContent = details.detailContent
	local draggedGame = details.draggedGame
	local function discoverContent(
		region: Value<Vector2>,
		collapsed: Value<boolean>,
		searchBinding: () -> InputBinding
	): (Frame, Frame)
		local dimensions, short, compact, featured = layout(region, collapsed)
		local genreOptions: { { value: string, label: string } } = { { value = "all", label = "All" } }
		for _, name in require("./catalog").genres do
			table.insert(genreOptions, { value = name, label = name })
		end
		local body: Frame
		local focusSearch = Host.InputAction "FocusSearch" {
			Type = E.InputActionType.Bool,
			Enabled = function(use: Use)
				return if actions.spatial then use(model.mode) == "Spatial" else use(model.mode) == "Screen"
			end,
			Released = function()
				local editor = body:FindFirstChild("Editor", true)
				if editor and editor:IsA("TextBox") then
					(editor :: TextBox):CaptureFocus()
				end
			end,
			searchBinding(),
		}
		local chips: ScrollViewProps = {
			Name = "Genres",
			axis = "x",
			gap = "s",
			ScrollBarThickness = 2,
			Visible = function(use: Use)
				return not use(collapsed)
			end,
		}
		for _, option in genreOptions do
			local value = option.value
			local chipProps: ChipRequestProps = {
				Name = "Genre_" .. value,
				label = option.label,
				selected = function(use: Use)
					return use(model.genre) == value
				end,
				onToggle = function()
					model.genre:set(value)
				end,
			}
			chips[#chips + 1] = UI.Chip(chipProps)
		end
		local savedShelf = button("Saved", "Saved", function()
			model.shelf:set("saved")
		end, {
			selected = function(use: Use)
				return use(model.shelf) == "saved"
			end,
		})
		local shelves = UI.HStack "Shelves" {
			width = function(use: Use): "hug" | "fill"
				return if short(use) and not compact(use) then "hug" else "fill"
			end,
			gap = "s",
			align = "center",
			button("Browse", "Browse", function()
				model.shelf:set("browse")
			end, {
				selected = function(use: Use)
					return use(model.shelf) == "browse"
				end,
			}),
			UI.badged(savedShelf, function(use: Use)
				return #use(model.savedGames)
			end),
			UI.Text "Count" {
				text = function(use: Use)
					return `{#use(model.savedGames)} saved`
				end,
				textRole = "caption",
				role = "secondary",
				textAlign = "end",
				Visible = function(use: Use)
					return not short(use) and use(model.shelf) == "saved"
				end,
				UI.fill(),
			},
		}
		UI.dropTarget(shelves, {
			accepts = function(payload: unknown): (boolean, string?)
				local game = draggedGame(payload)
				return game ~= nil and not model.saved:peek()[game.id], nil
			end,
			onDrop = function(payload: unknown)
				local game = draggedGame(payload)
				if game then
					model.save(game)
				end
			end,
		})
		local sortOptions: { PickerOption } = {
			{ value = "recommended", label = "Recommended" },
			{ value = "rating", label = "Top rated" },
			{ value = "playing", label = "Most playing" },
		}
		local detailActions: { AlertAction } = {
			{ id = "close", label = "Done", role = "cancel" },
		}
		local lastTitle = ""
		local detailTitle = Compose.formula(function(use: Use): string
			local selected = use(model.selectedGame)
			if selected then
				lastTitle = selected.title
			end
			return lastTitle
		end)
		local function feedFrame(child: Instance): Frame
			return Host.Frame "Feed" {
				BackgroundTransparency = 1,
				Size = D2.fromScale(1, 0),
				UI.fill(),
				child,
			}
		end
		local sortProps: StringPickerSpec = {
			selected = model.sort,
			onChange = function(value)
				model.sort:set(value)
			end,
			options = sortOptions,
			style = "menu",
			Size = function(use: Use)
				return if compact(use) then D2.new(1, 0, 0, 44) else D2.fromOffset(if short(use) then 150 else 180, 44)
			end,
			AutomaticSize = E.AutomaticSize.None,
		}
		local shortcutProps: ShortcutHintActionProps = {
			action = focusSearch,
			Visible = function(use: Use)
				return not compact(use) and not use(touchEnabled)
			end,
		}
		body = UI.VStack "DiscoverBody" {
			width = "fill",
			height = "fill",
			gap = "s",
			Host.InputContext "DiscoverShortcuts" { focusSearch },
			UI.HStack "SearchControls" {
				width = "fill",
				gap = "s",
				align = "center",
				wrap = true,
				UI.ComboBox "Search" {
					value = model.searchSelection,
					text = model.query,
					acceptCustom = function()
						return true, nil
					end,
					options = function(use: Use): { StringPickerOption }
						local query, choices: { StringPickerOption } = use(model.query):lower(), {}
						if query ~= "" then
							for _, item in use(model.catalog.items) do
								if item.title:lower():find(query, 1, true) then
									table.insert(choices, { value = item.id, label = item.title })
									if #choices == 8 then
										break
									end
								end
							end
						end
						return choices
					end,
					onChange = function(id)
						for _, item in model.catalog.items:peek() do
							if item.id == id then
								model.selectGame(item)
								break
							end
						end
					end,
					placeholder = "Search games",
					Size = function(use: Use)
						return if compact(use) then D2.new(1, 0, 0, 44) else D2.fromOffset(0, 44)
					end,
					AutomaticSize = E.AutomaticSize.None,
					Host.UIFlexItem {
						FlexMode = function(use: Use)
							return if compact(use) then E.UIFlexMode.None else E.UIFlexMode.Fill
						end,
					},
				},
				UI.ShortcutHint "SearchShortcut"(shortcutProps),
				UI.Picker "Sort"(sortProps),
				shelves,
			},
			UI.ScrollView(chips),
			Compose.show(featured, function()
				local pages: { Tab } = {}
				for index = 1, 3 do
					local item = model.catalog.items:peek()[index]
					table.insert(pages, {
						id = item.id,
						label = item.title,
						content = function(): Instance
							local card: TextButton
							card = button("ExploreFeatured_" .. item.id, "", function()
								selectedCard:set(card)
								model.selectGame(item)
							end, {
								Size = D2.fromScale(1, 1),
								AutomaticSize = E.AutomaticSize.None,
								stage(
									"FeaturedScene",
									if item.index == 1
										then actions.discoveryContent
										elseif actions.gameContent then actions.gameContent(Compose.cell(item))
										else nil,
									{ Position = D2.fromOffset(12, 12), Size = D2.new(0.42, -18, 1, -24) }
								),
								UI.VStack "FeaturedCopy" {
									gap = "xs",
									Position = D2.new(0.42, 8, 0, 18),
									Size = D2.new(0.58, -28, 0, 0),
									AutomaticSize = E.AutomaticSize.Y,
									Host.UISizeConstraint { MaxSize = V2.new(520, 1000000) },
									quiet("FeaturedGenre", item.genre),
									words("FeaturedTitle", item.title, "heading"),
									quiet("FeaturedDescription", item.description, "body"),
									quiet("FeaturedFacts", item.rating .. " recommend  ·  " .. item.players),
									UI.HStack "FeaturedCreator" {
										gap = "xs",
										align = "center",
										UI.Image "FeaturedCreatorImage" {
											image = item.creatorImage,
											shape = "circle",
											scaleMode = "crop",
											Size = D2.fromOffset(24, 24),
										},
										quiet("FeaturedCreatorName", item.creator, "label", {
											Size = D2.fromOffset(0, 0),
											AutomaticSize = E.AutomaticSize.XY,
											TextWrapped = false,
										}),
									},
								},
								UI.Badge "FeaturedBadge" {
									label = "Featured",
									AnchorPoint = V2.new(1, 0),
									Position = D2.new(1, -12, 0, 8),
								},
							})
							card:AddTag("facet-panel")
							return card
						end,
					})
				end
				return UI.PageView "Featured" {
					pages = pages,
					selection = model.featuredSelection,
					summary = false,
					controls = false,
					Size = D2.new(1, 0, 0, 284),
				}
			end),
			Compose.show(function(use: Use)
				return use(model.shelf) == "browse" and #use(model.visibleGames) == 0
			end, function()
				local noResultActions: { OverlayAction } = {
					{
						id = "ClearFilters",
						label = "Clear filters",
						onActivate = function()
							model.genre:set("all")
							model.query:set("")
							model.searchSelection:set("")
						end,
					},
				}
				return UI.Notice "NoResults" {
					title = "No games match",
					message = "Try another genre or a shorter search.",
					actions = noResultActions,
				}
			end),
			Compose.show(function(use: Use)
				return use(model.shelf) == "saved" and #use(model.savedGames) == 0
			end, function()
				return UI.VStack "Empty" {
					width = "fill",
					gap = "xs",
					padding = "m",
					words("EmptyTitle", "Nothing saved yet", "heading"),
					quiet("EmptyMessage", "Save a game from its page, or drag a card onto Saved.", "label"),
				}
			end),
			Compose.show(function(use: Use)
				return use(model.shelf) == "browse"
			end, function()
				return feedFrame(collection(model.discoveryScroll, function(canvas)
					local gridProps = {
						scrollReset = function(use: Use)
							return use(model.sort) .. "\0" .. use(model.genre) .. "\0" .. use(model.query)
						end,
						from = model.visibleGames,
						key = "id",
						columns = function(use: Use)
							return math.max(1, math.floor((use(dimensions).X + 16) / 280))
						end,
						itemSize = 250,
						measure = true,
						gap = 16,
						overscan = 2,
						render = gameCard,
						Size = D2.fromScale(1, 1),
						BackgroundTransparency = 1,
						ScrollBarThickness = 5,
						CanvasPosition = canvas,
					}
					return UI.VirtualGrid "Games"(gridProps)
				end))
			end),
			Compose.show(function(use: Use)
				return use(model.shelf) == "saved" and #use(model.savedGames) > 0
			end, function()
				local savedColumns: { TableColumn } = {
					{
						id = "title",
						label = "Game",
						minWidth = 140,
						value = function(item)
							return item.title
						end,
					},
					{
						id = "genre",
						label = "Genre",
						width = 120,
						value = function(item)
							return item.genre
						end,
					},
					{
						id = "session",
						label = "Session",
						width = 120,
						value = function(item: Game)
							local session = model.sessions:peek()[item.id]
							return if session then civil.format(session) else "—"
						end,
					},
					{
						id = "rating",
						label = "Rating",
						width = 80,
						value = function(item)
							return item.rating
						end,
					},
					{
						id = "note",
						label = "Note",
						width = 160,
						sortable = false,
						priority = "always",
						render = function(current): GuiObject
							local id = current:peek().id
							local draft = Compose.cell(model.notes:peek()[id] or "")
							local noteProps: TextInputCellProps = {
								Name = "Note_" .. id,
								value = draft,
								placeholder = "Add a note",
								Size = D2.new(1, 0, 1, -12),
								AutomaticSize = E.AutomaticSize.None,
								onCommit = function(value)
									model.setNote(id, value)
								end,
								onCancel = function()
									draft:set(model.notes:peek()[id] or "")
								end,
							}
							return UI.TextInput(noteProps)
						end,
					},
				}
				local savedTable = UI.Table<<Game, string>>({
					from = model.savedGames,
					key = "id",
					selection = model.savedSelection,
					selectionMode = "single",
					sort = model.savedSort,
					widths = model.savedWidths,
					itemSize = 60,
					reorderable = true,
					onReorder = model.reorderSaved,
					dragLabel = function(item: Game)
						return item.title
					end,
					onActivate = function(item: Game)
						model.shelf:set("browse")
						model.selectGame(item)
					end,
					Size = D2.fromScale(1, 1),
					columns = savedColumns,
				}, "SavedGames")
				return feedFrame(savedTable)
			end),
		}
		measure(body, dimensions)
		local gameDetail = UI.Alert "GameDetail" {
			surface = "fullScreen",
			transition = { source = selectedCard, seconds = 0.32, ease = Compose.easing.outCubic },
			item = model.selectedGame,
			title = detailTitle,
			content = function(payload): Instance
				local presentedGame = Compose.cell(payload)
				Compose.watch(function(use: Use)
					local selected = use(model.selectedGame)
					if selected then
						presentedGame:set(selected)
					end
				end)
				return Host.Frame "DetailSelection" {
					BackgroundTransparency = 1,
					Size = D2.new(1, 0, 0, 0),
					AutomaticSize = E.AutomaticSize.Y,
					Compose.keyed({
						from = function(use: Use): { Game }
							return { use(presentedGame) }
						end,
						key = function(item: Game): string
							return item.id
						end,
						render = detailContent,
					}),
				}
			end,
			actions = detailActions,
		}
		return body,
			UI.ZStack "Overlays" {
				width = "fill",
				height = "fill",
				gameDetail,
				toastFor("Discover"),
			}
	end

	return {
		details = details,
		discoverContent = discoverContent,
	}
end
