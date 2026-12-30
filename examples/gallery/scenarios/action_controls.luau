--!strict
type ChipRequestProps = typeof(require("@repo/tools/typecheck/aliases").ChipRequestProps)
type ControlSize = "xsmall" | "compact" | "regular" | "large"
type Report = {
	tokenCount: number,
	editingTags: boolean,
	controlSize: ControlSize?,
	count: number,
	settings: { assistance: boolean, music: number },
	scrollProgress: number,
	heroVisible: boolean,
	busy: boolean,
	status: string,
}
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ExampleContext = typeof(require("@repo/examples/types").Context)

return {
	title = "Actions and menus",
	ledgerRows = { "CONTROL-ACTIONS" },
	build = function(ctx: ExampleContext)
		local sections = require("./action_sections")(ctx)
		local UI = sections.model.UI
		local Compose = sections.model.Compose
		local Host = sections.model.Host
		local UDim = sections.model.UDim
		local UDim2 = sections.model.UDim2
		local Vector2 = sections.model.Vector2
		local Enum = sections.model.Enum
		local ordered = sections.model.ordered
		local wide = sections.model.wide
		local sectionWidth = sections.model.sectionWidth
		local busy = sections.model.busy
		local enabled = sections.model.enabled
		local count = sections.model.count
		local status = sections.model.status
		local favorites = sections.model.favorites
		local weather = sections.model.weather
		local scrollTarget = sections.model.scrollTarget
		local scrollProgress = sections.model.scrollProgress
		local heroVisible = sections.model.heroVisible
		local rowVolume = sections.model.rowVolume
		local assist = sections.model.assist
		local tokens = sections.model.tokens
		local editingTags = sections.model.editingTags
		local chosenTags = sections.model.chosenTags
		local timer = sections.model.timer
		local VocabularySection = sections.model.VocabularySection
		local openDialog = sections.model.openDialog
		local reset = sections.model.reset
		local sizeNow = sections.model.sizeNow
		local chooseSize = sections.model.chooseSize
		local function Example()
			timer.mounted = true
			Compose.cleanup(function()
				timer.mounted = false
			end)
			local elements = sections.build()
			local rowToggle = elements.rowToggle
			local rowSlider = elements.rowSlider
			local rowAction = elements.rowAction
			local save = elements.save
			local repeatButton = elements.repeatButton
			local shortcut = elements.shortcut
			local menu = elements.menu
			local split = elements.split
			local dialog = elements.dialog
			local heading = elements.heading
			local showroom = elements.showroom
			local raceSetup = Host.Frame "RaceSetup" {
				BackgroundTransparency = 1,
				Size = sectionWidth,
				AutomaticSize = Enum.AutomaticSize.Y,
				table.unpack(ordered({
					Host.UIListLayout {
						FillDirection = Enum.FillDirection.Vertical,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 16),
					},
					Host.Frame "SettingsRows" {
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						table.unpack(ordered({
							Host.UIListLayout {
								FillDirection = Enum.FillDirection.Vertical,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 16),
							},
							rowAction,
							rowToggle,
							rowSlider,
						})),
					},
					Host.Frame "TagsHeader" {
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						Host.UIListLayout {
							FillDirection = Enum.FillDirection.Horizontal,
							VerticalAlignment = Enum.VerticalAlignment.Center,
							SortOrder = Enum.SortOrder.LayoutOrder,
						},
						UI.Text {
							LayoutOrder = 1,
							BackgroundTransparency = 1,
							Size = UDim2.new(0, 0, 0, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
							text = "Race tags",
							textRole = "heading",
							textAlign = "start",
							Host.UIFlexItem { FlexMode = Enum.UIFlexMode.Fill },
						},
						UI.Button "EditTags" {
							LayoutOrder = 2,
							label = function(use: Use)
								return if use(editingTags) then "Done" else "Edit"
							end,
							appearance = "soft",
							controlSize = "compact",
							onActivate = function()
								editingTags:set(not editingTags:peek())
							end,
						},
					},
					Host.ScrollingFrame "Tokens" {
						BackgroundTransparency = 1,
						Selectable = false,
						ScrollingDirection = Enum.ScrollingDirection.X,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						AutomaticCanvasSize = Enum.AutomaticSize.X,
						CanvasSize = UDim2.new(),
						ScrollBarThickness = 6,
						Host.Frame "Row" {
							BackgroundTransparency = 1,
							Size = UDim2.new(0, 0, 0, 0),
							AutomaticSize = Enum.AutomaticSize.XY,
							Host.UIListLayout {
								FillDirection = Enum.FillDirection.Horizontal,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 8),
							},
							Compose.OrderedCollection {
								from = tokens,
								key = function(item)
									return item
								end,
								render = function(current: ReadOnlyValue<string>, placement, key: string): GuiObject
									local item = current:peek()
									local props: ChipRequestProps = {
										label = item,
										controlSize = "compact",
										selected = function(use: Use)
											return use(chosenTags)[item] == true
										end,
										onToggle = function(value)
											local nextChosen = table.clone(chosenTags:peek())
											nextChosen[item] = value
											chosenTags:set(nextChosen)
										end,
										editing = editingTags,
										onRemove = function()
											local nextItems = {}
											for _, value in tokens:peek() do
												if value ~= item then
													table.insert(nextItems, value)
												end
											end
											tokens:set(nextItems)
										end,
									}
									return UI.Chip "Token"(props)
								end,
							},
						},
					},
					heading("Prepare a race"),
					save,
					UI.Text "Status" {
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						text = status,
						TextWrapped = true,
						TextYAlignment = Enum.TextYAlignment.Top,
						textAlign = "start",
					},
					heading("Set the lap count"),
					repeatButton,
					UI.Text "Count" {
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						text = Compose.formula(function(use: Use)
							return tostring(use(count)) .. " laps"
						end),
						TextWrapped = true,
						TextYAlignment = Enum.TextYAlignment.Top,
						textAlign = "start",
					},
					shortcut,
					heading("Filter the grid"),
					menu,
					UI.Text {
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						text = Compose.formula(function(use: Use)
							return (if use(favorites) then "Favorites" else "All races")
								.. " · "
								.. use(weather)
								.. " weather"
						end),
						TextWrapped = true,
						TextYAlignment = Enum.TextYAlignment.Top,
						textAlign = "start",
					},
					heading("Start or choose a mode"),
					UI.Text "CapSplit" {
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						text = "Split button · one control: the action, and its menu (pointer: split; touch: long-press, with a chevron)",
						textRole = "caption",
						TextWrapped = true,
						TextYAlignment = Enum.TextYAlignment.Top,
						textAlign = "start",
					},
					split,
					UI.Button "Confirm" {
						label = "Confirm race…",
						enabled = enabled,
						onActivate = openDialog,
					},
				})),
			}
			local body = Host.Frame "Sections" {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				table.unpack(ordered({
					Host.UIListLayout {
						FillDirection = function(use: Use)
							return if wide(use) then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
						end,
						VerticalAlignment = Enum.VerticalAlignment.Top,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 24),
					},
					showroom,
					raceSetup,
				})),
			}
			local page = Host.Frame {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				table.unpack(ordered({
					Host.UIListLayout {
						FillDirection = Enum.FillDirection.Vertical,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 16),
					},
					UI.Text {
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						text = "Actions and menus",
						textRole = "title",
						TextWrapped = true,
						TextYAlignment = Enum.TextYAlignment.Top,
						textAlign = "start",
					},
					Host.Frame "Toolbar" {
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						table.unpack(ordered({
							Host.UIListLayout {
								FillDirection = Enum.FillDirection.Horizontal,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 8),
								Wraps = true,
							},
							UI.Button "Reset" { label = "Reset", onActivate = reset },
							UI.Button "Enable" {
								label = "Toggle enabled",
								onActivate = function()
									enabled:set(not enabled:peek())
								end,
							},
						})),
					},
					body,
					UI.Text {
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						text = "Size and emphasis",
						textRole = "heading",
						TextWrapped = true,
						TextYAlignment = Enum.TextYAlignment.Top,
						textAlign = "start",
					},
					VocabularySection(),
				})),
			}
			local scroller = UI.ScrollView "Content" {
				padding = 16,
				BorderSizePixel = 0,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 1, 0),
				ScrollBarThickness = 6,
				page,
			}
			Compose.watch(function(use: Use)
				local selected = use(scrollTarget)
				local node = selected and scroller:FindFirstChild(selected, true)
				if node and node:IsA("GuiObject") then
					scroller.CanvasPosition = Vector2.new(
						0,
						node.AbsolutePosition.Y - scroller.AbsolutePosition.Y + scroller.CanvasPosition.Y
					)
				end
			end)
			local connection = scroller:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				local span = math.max(1, scroller.AbsoluteCanvasSize.Y - scroller.AbsoluteWindowSize.Y)
				scrollProgress:set(math.clamp(scroller.CanvasPosition.Y / span, 0, 1))
			end)
			Compose.cleanup(function()
				connection:Disconnect()
			end)
			return Host.Frame "ActionControls" {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 1, 0),
				table.unpack(ordered({
					scroller,
					dialog,
				})),
			}
		end

		return {
			screen = Example,
			states = function(): { { id: string, kind: "dialog" | "busy", open: () -> boolean } }
				return {
					{
						id = "confirmation",
						kind = "dialog",
						open = function()
							openDialog()
							return true
						end,
					},
					{
						id = "busy",
						kind = "busy",
						open = function()
							busy:set(true)
							return true
						end,
					},
				}
			end,
			steps = {
				sizeCompact = function()
					chooseSize("compact")
				end,
				sizeRegular = function()
					chooseSize("regular")
				end,
				sizeLarge = function()
					chooseSize("large")
				end,
				showDrivers = function()
					scrollTarget:set(nil)
					scrollTarget:set("Drivers")
				end,
				showHero = function()
					scrollTarget:set(nil)
					scrollTarget:set("Hero")
				end,
				showSettings = function()
					scrollTarget:set(nil)
					scrollTarget:set("SettingsRows")
				end,
				reset = reset,
				disable = function()
					enabled:set(false)
				end,
				busy = function()
					busy:set(true)
					timer.seconds = 1.5
				end,
			},
			report = function(): Report?
				if not timer.mounted then
					return nil
				end
				return {
					tokenCount = #tokens:peek(),
					editingTags = editingTags:peek(),
					controlSize = sizeNow(),
					count = count:peek(),
					settings = { assistance = assist:peek(), music = rowVolume:peek() },
					scrollProgress = scrollProgress:peek(),
					heroVisible = heroVisible:peek(),
					busy = busy:peek(),
					status = status:peek(),
				}
			end,
			dispose = function() end,
		}
	end,
}
