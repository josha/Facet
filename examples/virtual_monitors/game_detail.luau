--!strict
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").StringMenuItem)
type PickerOption = typeof(require("@repo/tools/typecheck/aliases").PickerOption)
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type Step = typeof(require("@repo/tools/typecheck/aliases").Step)
type PathPoint = typeof(require("@repo/tools/typecheck/aliases").PathPoint)
type CardAction = typeof(require("@repo/tools/typecheck/aliases").CardAction)
type CardMenu = typeof(require("@repo/tools/typecheck/aliases").CardMenu)
type CollectionPlacement = typeof(require("@repo/tools/typecheck/aliases").CollectionPlacement)
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
type RatingProps = typeof(require("@repo/tools/typecheck/aliases").RatingRequestProps)
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
local modelModule = require("./model")
type Game = modelModule.Game
type Actions = modelModule.Actions

return function(
	Facet: FacetModule,
	runtime: Runtime,
	actions: Actions,
	screens: { read CANVAS: { w: number, h: number }, read SHORT_HEIGHT: number }
)
	local chromeView = require("./app_shell")(Facet, runtime, actions, screens)
	local elements = chromeView.elements
	local Compose = elements.Compose
	local Host = elements.Host
	local civil = elements.civil
	local model = elements.model
	local D2 = elements.D2
	local V2 = elements.V2
	local E = elements.E
	local UI = elements.UI
	local clock = elements.clock
	local selectedCard = elements.selectedCard
	local rounded = elements.rounded
	local words = elements.words
	local quiet = elements.quiet
	local button = elements.button
	local stage = elements.stage
	local function saveAction(current: ReadOnlyValue<Game?>): CardAction
		return {
			label = function(use: Use)
				return if use(model.saved)[assert(use(current)).id] then "Saved" else "Save"
			end,
			icon = function(use: Use)
				return if use(model.saved)[assert(use(current)).id] then "checkmark" else "increment"
			end,
			onActivate = function()
				model.save(assert(current:peek()))
			end,
		}
	end
	local function gameMenu(current: ReadOnlyValue<Game>): CardMenu
		local share: MenuCommand = {
			id = "Share",
			label = "Share",
			onSelect = function()
				model.notify("Discover", `Link to {current:peek().title} copied`)
			end,
		}
		local hide: MenuCommand = {
			id = "Hide",
			label = "Not interested",
			onSelect = function()
				model.hide(current:peek())
			end,
		}
		local report: MenuCommand = {
			id = "Report",
			label = "Report",
			role = "destructive",
			onSelect = function()
				model.notify("Discover", `Thanks. We will review {current:peek().title}.`)
			end,
		}
		local divider: { divider: true, id: string? } = { divider = true }
		local items: { MenuItem } = { share, hide, divider, report }
		return { items = items }
	end
	local function gameCard(current: ReadOnlyValue<Game>, placement: ReadOnlyValue<CollectionPlacement>): GuiObject
		local item = current:peek()
		local card: Frame
		local preview: Frame
		local function openCard()
			selectedCard:set(card)
			model.selectGame(current:peek())
		end
		card = UI.Card("Game_" .. item.id)({
			title = function(use: Use)
				return use(current).title
			end,
			caption = function(use: Use)
				local game = use(current)
				return game.rating .. "  ·  " .. game.players
			end,
			artwork = function()
				local decorated = runtime.timeline({ duration = (1 + item.index % 3) / 60 }).completed
				preview = UI.ZStack "Preview" {
					width = "fill",
					height = "fill",
					ClipsDescendants = true,
					rounded(),
					stage("Scene", if actions.gameContent then actions.gameContent(current) else nil, {
						Active = false,
						lazy = true,
					}),
					Compose.show(decorated, function()
						return UI.StatusIndicator "LiveDot" {
							status = "success",
							name = "Live now",
							AnchorPoint = V2.new(0, 0),
							Position = D2.fromOffset(10, 10),
						}
					end),
					Compose.show(function(use: Use)
						return use(decorated) and #use(current).friends > 0
					end, function()
						return UI.AvatarGroup "Friends" {
							items = function(use: Use)
								return use(current).friends
							end,
							max = 3,
							layout = "stacked",
							diameter = 28,
							Position = D2.new(1, -10, 1, -10),
							AnchorPoint = V2.new(1, 1),
						}
					end),
				}

				UI.draggable(preview, {
					payload = function()
						return current:peek()
					end,
				})
				return preview
			end,
			onActivate = openCard,
			primaryAction = saveAction(current),
			menu = gameMenu(current),
		})
		model.catalog.seen(placement:peek().index, #model.visibleGames:peek())
		return card
	end
	local launchSteps = {
		{ id = "find", label = "Find server" },
		{ id = "load", label = "Load world" },
		{ id = "join", label = "Join" },
	}
	local function detailContent(current: ReadOnlyValue<Game?>): GuiObject
		local selected = current:peek()
		if not selected then
			return Host.Frame { BackgroundTransparency = 1 }
		end
		local joinFriends: MenuCommand = {
			id = "Friends",
			label = if #selected.friends > 0 then `Join friends ({#selected.friends})` else "Join friends",
			enabled = #selected.friends > 0,
			onSelect = function()
				model.launchGame(selected.id, "Joining your friends")
			end,
		}
		local privateServer: MenuCommand = {
			id = "Private",
			label = "Start a private server",
			onSelect = function()
				model.launchGame(selected.id, "Starting a private server")
			end,
		}
		local playItems: { MenuItem } = { joinFriends, privateServer }
		local sectionOptions: { PickerOption } = {
			{ value = "about", label = "About" },
			{ value = "similar", label = "Similar games" },
		}
		local ratingPresented = Compose.cell(false)
		local ratingAnchor = button("AboutRating", selected.rating .. " recommend this game", function()
			ratingPresented:set(true)
		end, { Size = D2.new(1, 0, 0, 36), AutomaticSize = E.AutomaticSize.None })
		local function sparkline()
			local points: { PathPoint } = {}
			for day = 0, 6 do
				local wobble = ((selected.index * (day + 1) * 37) % 23) / 23
				table.insert(
					points,
					{ x = day / 6, y = 1 - (0.25 + 0.5 * wobble), inX = 0, inY = 0, outX = 0, outY = 0 }
				)
			end
			return UI.HStack "Sparkline" {
				width = "fill",
				gap = "s",
				align = "center",
				UI.Path "TrendLine" {
					points = points,
					role = "accent",
					thickness = 3,
					Size = D2.new(1, -52, 0, 40),
				},
				UI.Path "RatingArc" {
					points = Facet.pathShapes.arc(0, selected.percent * 3.6, { radius = 0.8 }),
					role = "secondary",
					thickness = 4,
					width = 40,
				},
			}
		end
		local tab = function(use: Use)
			return use(model.detailTab)
		end
		local function launching(use: Use)
			local launch = use(model.launch)
			return if launch and launch.id == selected.id then launch else nil
		end
		local similar: { Game } = {}
		for _, candidate in model.catalog.items:peek() do
			if candidate.genre == selected.genre and candidate.id ~= selected.id then
				table.insert(similar, candidate)
			end
		end
		local perPage = 6
		local sectionProps: StringPickerSpec = {
			selected = model.detailTab,
			onChange = function(value)
				model.detailTab:set(value)
			end,
			style = "segmented",
			sizing = "hug",
			Size = D2.fromOffset(0, 44),
			AutomaticSize = E.AutomaticSize.X,
			options = sectionOptions,
		}
		local pageCount = math.max(1, math.ceil(#similar / perPage))
		return UI.VStack "GameDetails" {
			width = "fill",
			gap = "s",
			stage(
				"DetailScene",
				if actions.gameContent then actions.gameContent(Compose.cell(selected)) else nil,
				{ Size = D2.new(1, 0, 0, 180) }
			),
			UI.HStack "PlayRow" {
				width = "fill",
				gap = "s",
				align = "center",
				UI.SplitButton "Play" {
					label = "Play",
					menuLabel = "More ways to play",
					onActivate = function()
						model.launchGame(selected.id, "Joining a public server")
					end,
					items = playItems,
				},
				quiet("LaunchStatus", function(use: Use)
					local launch = launching(use)
					return if launch == nil
						then ""
						elseif launch.stage > 3 then "Joined (simulated)"
						else `{launch.mode}… (simulated)`
				end, "label", { Size = D2.fromOffset(0, 0), TextWrapped = false, UI.fill() }),
			},
			Compose.show(function(use: Use)
				return launching(use) ~= nil
			end, function()
				return UI.StepIndicator "LaunchSteps" {
					steps = function(use: Use): { Step }
						local stage = assert(launching(use)).stage
						local steps: { Step } = {}
						for index, step in launchSteps do
							local entry: Step = {
								id = step.id,
								label = step.label,
								state = if index < stage
									then "complete"
									elseif index == stage then "current"
									else "upcoming",
							}
							table.insert(steps, entry)
						end
						return steps
					end,
					current = function(use: Use)
						local launch = launching(use)
						return if launch and launch.stage <= 3 then launchSteps[launch.stage].id else nil
					end,
					listLabel = "Launch steps",
				}
			end),
			UI.DateTimePicker "Session" {
				label = "Play session",
				time = true,
				minuteStep = 15,
				clock = clock,
				min = civil.dateOf(clock()),
				placeholder = "Not scheduled",
				value = function(use: Use)
					return use(model.sessions)[selected.id]
				end,
				onChange = function(date)
					model.schedule(selected.id, date)
				end,
				hint = function(use: Use)
					local session = use(model.sessions)[selected.id]
					return if session
						then `Friends see {civil.format(session)} at {civil.formatTime(session, 12)}.`
						else "Pick a time to play with friends."
				end,
			},
			words("Description", selected.description),
			UI.Divider "CreatorRule" {},
			UI.HStack "Creator" {
				width = "fill",
				gap = "s",
				align = "center",
				UI.AsyncImage "CreatorAvatar" {
					source = selected.creatorImage,
					loader = actions.creatorImageLoader,
					Size = D2.fromOffset(40, 40),
					placeholder = function()
						return UI.Skeleton "CreatorShimmer" {
							form = "circle",
							Size = D2.fromOffset(40, 40),
							AutomaticSize = E.AutomaticSize.None,
						}
					end,
				},
				UI.Text "CreatorName" { text = selected.creator, textRole = "label" },
				UI.Spacer {},
			},
			UI.HStack "DetailsTabs" {
				width = "fill",
				gap = "s",
				UI.Picker "DetailSection"(sectionProps),
				UI.Spacer "TabsGap" { minLength = "s" },
				button("SaveDetail", saveAction(current).label, function()
					model.save(assert(current:peek()))
				end),
			},
			Compose.show(function(use: Use)
				return tab(use) == "about"
			end, function()
				local ratingProps: RatingProps = {
					value = function(use: Use)
						return use(model.ratings)[selected.id] or selected.stars
					end,
					count = 5,
					allowZero = false,
					onChange = function(value)
						model.rate(selected.id, value)
					end,
					Size = D2.new(1, 0, 0, 44),
					AutomaticSize = E.AutomaticSize.None,
				}
				return UI.VStack "AboutGame" {
					width = "fill",
					gap = "s",
					ratingAnchor,
					Compose.show(ratingPresented, function()
						return UI.Callout "RatingPopover" {
							priority = 10,
							anchor = ratingAnchor,
							isPresented = ratingPresented,
							content = function(): Instance
								return words(
									"RatingMeaning",
									"The rating is the share of players who would recommend this game to a friend.",
									"label"
								)
							end,
							onRetire = function()
								ratingPresented:set(false)
							end,
						}
					end),
					UI.Label "TrendHeading" { title = "Players this week", icon = "person", textSize = "label" },
					sparkline(),
					quiet("Rating", selected.rating .. " recommend this game · " .. selected.players, "label"),
					words("YourRating", "Your rating", "label"),
					UI.Rating "Stars"(ratingProps),
					quiet(
						"RatingExplanation",
						"The rating is the share of players who would recommend this game to a friend."
					),
				}
			end),
			Compose.show(function(use: Use)
				return tab(use) == "similar"
			end, function()
				local function similarRow(candidate: Game): Frame
					local trailing: { RowAction } = {
						{
							id = "SaveSimilar",
							label = "Save",
							onActivate = function()
								model.save(candidate)
							end,
						},
					}
					return UI.RowActions {
						Name = "SimilarRow_" .. candidate.id,
						Size = D2.new(1, 0, 0, 42),
						content = function(): GuiObject
							return button(
								"Similar_" .. candidate.id,
								candidate.title .. "  ·  " .. candidate.rating,
								function()
									model.selectGame(candidate)
								end,
								{ Size = D2.fromScale(1, 1), AutomaticSize = E.AutomaticSize.None }
							)
						end,
						trailing = trailing,
					}
				end
				return UI.VStack "SimilarGames" {
					width = "fill",
					gap = "s",
					Compose.switch(function(use: Use)
						return math.clamp(use(model.similarPage), 1, pageCount)
					end, {}, function()
						local page = math.clamp(model.similarPage:peek(), 1, pageCount)
						local rows: StackProps = { Name = "SimilarPage", width = "fill", gap = "s" }
						for index = (page - 1) * perPage + 1, math.min(#similar, page * perPage) do
							rows[#rows + 1] = similarRow(similar[index])
						end
						return UI.VStack(rows)
					end),
					Compose.show(function()
						return pageCount > 1
					end, function()
						return UI.Pagination "SimilarPages" {
							page = model.similarPage,
							pageCount = pageCount,
							onChange = function(page)
								model.similarPage:set(page)
							end,
						}
					end),
				}
			end),
		}
	end
	local function layout(region: Value<Vector2>, collapsed: Value<boolean>)
		local dimensions = Compose.cell(V2.new(screens.CANVAS.w, screens.CANVAS.h))
		local function short(use: Use)
			return use(region).Y < screens.SHORT_HEIGHT
		end
		local function compact(use: Use)
			return use(dimensions).X < (if short(use) then 480 else 620)
		end
		Compose.watch(function(use: Use)
			local offset = use(model.discoveryScroll) or 0
			local browsing = short(use) and use(model.shelf) == "browse"
			if not browsing or offset < 8 then
				collapsed:set(false)
			elseif offset > 48 then
				collapsed:set(true)
			end
		end)
		local function featured(use: Use)
			return not compact(use) and use(dimensions).Y >= 682 and use(model.shelf) == "browse"
		end
		return dimensions, short, compact, featured
	end
	local function draggedGame(payload: unknown): Game?
		for _, item in model.catalog.items:peek() do
			if item == payload then
				return item
			end
		end
		return nil
	end

	return {
		layout = layout,
		chromeView = chromeView,
		gameCard = gameCard,
		detailContent = detailContent,
		draggedGame = draggedGame,
	}
end
