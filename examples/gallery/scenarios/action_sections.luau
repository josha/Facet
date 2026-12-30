--!strict
type StringMenuItem = typeof(require("@repo/tools/typecheck/aliases").StringMenuItem)
type StringMenuChoice = typeof(require("@repo/tools/typecheck/aliases").StringMenuChoice)
type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
type MenuCheck = typeof(require("@repo/tools/typecheck/aliases").MenuCheck)
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ExampleContext = typeof(require("@repo/examples/types").Context)

return function(ctx: ExampleContext)
	local model = require("./action_state")(ctx)
	local UI = model.UI
	local Compose = model.Compose
	local Host = model.Host
	local sceneViewport = model.sceneViewport
	local UDim = model.UDim
	local UDim2 = model.UDim2
	local Vector2 = model.Vector2
	local Color3 = model.Color3
	local Enum = model.Enum
	local ordered = model.ordered
	local wide = model.wide
	local sectionWidth = model.sectionWidth
	local busy = model.busy
	local enabled = model.enabled
	local count = model.count
	local status = model.status
	local favorites = model.favorites
	local weather = model.weather
	local scrollTarget = model.scrollTarget
	local rowVolume = model.rowVolume
	local assist = model.assist
	local confirming = model.confirming
	local driver = model.driver
	local timer = model.timer
	return {
		model = model,
		build = function()
			local rowToggle = UI.Toggle "Assist" {
				label = "Driving assistance",
				value = assist,
				row = { description = "Keep the car stable on rough terrain", icon = "settings" },
			}
			local rowSlider = UI.Slider "Music" {
				label = "Music volume",
				value = rowVolume,
				min = 0,
				max = 100,
				step = 5,
				row = { description = "Balance music against race sounds", icon = "settings" },
			}
			local rowAction = UI.Button "Equipment" {
				label = "Manage equipment",
				row = { description = "Choose a driver for the next race", value = "2 drivers", icon = "person.fill" },
				onActivate = function()
					scrollTarget:set(nil)
					scrollTarget:set("Drivers")
				end,
			}
			local save = UI.Button "Save" {
				label = "Prepare race",
				busy = busy,
				enabled = enabled,
				onActivate = function()
					busy:set(true)
					timer.seconds = 1.5
					status:set("Preparing your race…")
				end,
			}
			if ctx.runService then
				local connection = ctx.runService.Heartbeat:Connect(function(dt)
					if busy:peek() then
						timer.seconds -= dt
						if timer.seconds <= 0 then
							busy:set(false)
							status:set("Your race is ready.")
						end
					end
				end)
				Compose.cleanup(function()
					connection:Disconnect()
				end)
			end
			local repeatButton = UI.Button "Repeat" {
				label = "Add a lap · hold to repeat",
				enabled = enabled,
				repeatDelay = 0.4,
				repeatInterval = 0.1,
				onActivate = function()
					count:set(count:peek() + 1)
				end,
			}
			local shortcut = UI.Button "Shortcut" {
				label = "Restart count · F6",
				shortcut = { keyCode = "F6" },
				enabled = enabled,
				onActivate = function()
					count:set(0)
					status:set("Lap count restarted.")
				end,
			}
			local favoriteItem: MenuCheck = { id = "favorites", label = "Favorites only", checked = favorites }
			local divider: { id: string?, divider: true } = { divider = true }
			local anyWeather: StringMenuChoice =
				{ id = "any", label = "Any weather", selected = weather, value = "any" }
			local dryWeather: StringMenuChoice =
				{ id = "dry", label = "Dry weather", selected = weather, value = "dry" }
			local snowWeather: StringMenuChoice = {
				id = "snow",
				label = "Snow",
				selected = weather,
				value = "snow",
				enabled = false,
				description = "Winter races are closed.",
			}
			local done: MenuCommand = {
				id = "done",
				label = "Apply filters",
				onSelect = function()
					status:set("Filters applied.")
				end,
			}
			local secondDivider: { id: string?, divider: true } = { divider = true }
			local items: { StringMenuItem } =
				{ favoriteItem, divider, anyWeather, dryWeather, snowWeather, secondDivider, done }
			local menu = UI.Menu "Filters" { label = "Race filters", items = items }
			local practice: MenuCommand = {
				id = "practice",
				label = "Practice",
				onSelect = function()
					status:set("Practice started.")
				end,
			}
			local timeTrial: MenuCommand = {
				id = "time",
				label = "Time trial",
				onSelect = function()
					status:set("Time trial started.")
				end,
			}
			local raceModes: { StringMenuItem } = { practice, timeTrial }
			local split = UI.SplitButton "Split" {
				label = "Start race",
				enabled = enabled,
				onActivate = function()
					status:set("Race started.")
				end,
				items = raceModes,
			}
			local actions: { AlertAction } = {
				{
					id = "Cancel",
					label = "Cancel",
					role = "cancel",
					onActivate = function()
						status:set("Race cancelled.")
					end,
				},
				{
					id = "Accept",
					label = "Start",
					role = "default",
					onActivate = function()
						status:set("Race confirmed.")
					end,
				},
			}
			local dialog = UI.Alert "RaceConfirmation" {
				isPresented = confirming,
				title = "Start this race?",
				message = "Your selected driver is ready.",
				actions = actions,
			}
			local function heading(text)
				return UI.Text {
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					text = text,
					textRole = "heading",
					TextWrapped = true,
					TextYAlignment = Enum.TextYAlignment.Top,
					textAlign = "start",
				}
			end

			local drivers: { TextButton } = {}
			for i, name in { "Classic driver", "Trailblazer" } do
				local card = UI.Button {
					Name = "Driver" .. i,
					Size = UDim2.fromScale(1, 1),
					AutomaticSize = Enum.AutomaticSize.None,
					LayoutOrder = i,
					label = name,
					subtitle = "Choose for the next race",
					image = `rbxthumb://type=AvatarHeadShot&id={i}&w=420&h=420`,
					imageAspectRatio = 1,
					imageFraming = "crop",
					enabled = enabled,
					selected = function(use: Use)
						return use(driver) == name
					end,
					onActivate = function()
						driver:set(name)
						status:set(name .. " selected.")
					end,
				}
				table.insert(drivers, card)
			end
			local driverGrid = Host.Frame "Drivers" {
				Size = UDim2.new(1, 0, 0, 0),
				BackgroundTransparency = 1,
				AutomaticSize = Enum.AutomaticSize.Y,
				table.unpack(ordered({
					Host.UIGridLayout {
						CellSize = function(use: Use)
							local columns = if use(sceneViewport).width < 650 then 1 else 2
							return UDim2.new(1 / columns, if columns == 1 then 0 else -8, 0, 240)
						end,
						CellPadding = UDim2.fromOffset(16, 16),
					},
					table.unpack(drivers),
				})),
			}

			local previews: { Frame } = {}
			for _, mode in { "crop", "none" } do
				table.insert(
					previews,
					Host.Frame("Backdrop" .. mode)({
						BackgroundTransparency = 1,
						Size = UDim2.fromScale(1, 1),
						AutomaticSize = Enum.AutomaticSize.None,
						table.unpack(ordered({
							Host.UIListLayout {
								FillDirection = Enum.FillDirection.Vertical,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 8),
							},
							Host.UIPadding {
								PaddingTop = UDim.new(0, 16),
								PaddingBottom = UDim.new(0, 16),
								PaddingLeft = UDim.new(0, 16),
								PaddingRight = UDim.new(0, 16),
							},
							Host.ImageLabel "Preview" {
								Image = "rbxthumb://type=AvatarHeadShot&id=1&w=420&h=420",
								ScaleType = if mode == "crop" then Enum.ScaleType.Crop else Enum.ScaleType.Fit,
								BackgroundTransparency = 1,
								Size = UDim2.new(1, 0, 0, 180),
							},
							UI.Text {
								BackgroundTransparency = 1,
								BorderSizePixel = 0,
								Size = UDim2.new(1, 0, 0, 0),
								AutomaticSize = Enum.AutomaticSize.Y,
								text = if mode == "crop"
									then "Focal crop · keeps the face in view"
									else "Natural pixels · crop as the view shrinks",
								TextWrapped = true,
								TextYAlignment = Enum.TextYAlignment.Top,
								textAlign = "start",
							},
						})),
					})
				)
			end

			local hero = Host.ImageLabel "Hero" {
				Image = "rbxthumb://type=AvatarHeadShot&id=1&w=420&h=420",
				ImageColor3 = Color3.fromRGB(150, 156, 170),
				ScaleType = Enum.ScaleType.Crop,
				BackgroundColor3 = Color3.fromRGB(28, 31, 38),
				BackgroundTransparency = 0,
				ClipsDescendants = true,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Host.UICorner { CornerRadius = UDim.new(0, 12) },
				Host.UISizeConstraint { MinSize = Vector2.new(0, 240) },
				Host.Frame "Scrim" {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.new(0, 0, 0),
					BorderSizePixel = 0,
					Host.UIGradient {
						Transparency = ctx.types.NumberSequence.new({
							ctx.types.NumberSequenceKeypoint.new(0, 0.05),
							ctx.types.NumberSequenceKeypoint.new(0.55, 0.35),
							ctx.types.NumberSequenceKeypoint.new(1, 1),
						}),
					},
				},
				Host.Frame "Copy" {
					Size = UDim2.fromScale(0.62, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					Host.UIListLayout {
						FillDirection = Enum.FillDirection.Vertical,
						SortOrder = Enum.SortOrder.LayoutOrder,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 12),
					},
					Host.UIPadding {
						PaddingLeft = UDim.new(0, 24),
						PaddingRight = UDim.new(0, 12),
						PaddingTop = UDim.new(0, 24),
						PaddingBottom = UDim.new(0, 24),
					},
					UI.Text "HeroTitle" {
						LayoutOrder = 1,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						text = "Your next race starts here",
						textRole = "title",
						TextWrapped = true,
						textAlign = "start",
					},
					UI.Text "HeroBody" {
						LayoutOrder = 2,
						role = "secondary",
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						text = "Choose your driver. Tune your ride. Find your next challenge.",
						TextWrapped = true,
						textAlign = "start",
					},
					UI.Button "ChooseDriver" {
						LayoutOrder = 3,
						label = "Choose a driver",
						appearance = "emphasis",
						onActivate = function()
							scrollTarget:set(nil)
							scrollTarget:set("Drivers")
						end,
					},
				},
			}

			local showroom = Host.Frame "Showroom" {
				BackgroundTransparency = 1,
				Size = sectionWidth,
				AutomaticSize = Enum.AutomaticSize.Y,
				table.unpack(ordered({
					Host.UIListLayout {
						FillDirection = Enum.FillDirection.Vertical,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 16),
					},
					hero,
					heading("Choose your driver"),
					driverGrid,
					heading("Image backgrounds"),
					Host.Frame "Backgrounds" {
						Size = UDim2.new(1, 0, 0, 0),
						BackgroundTransparency = 1,
						AutomaticSize = Enum.AutomaticSize.Y,
						table.unpack(ordered({
							Host.UIGridLayout {
								CellSize = function(use: Use)
									local width = use(sceneViewport).width
									local columns = if width < 650 or (wide(use) and width < 1080) then 1 else 2
									return UDim2.new(1 / columns, if columns == 1 then 0 else -8, 0, 260)
								end,
								CellPadding = UDim2.fromOffset(16, 16),
							},
							table.unpack(previews),
						})),
					},
				})),
			}
			return {
				rowToggle = rowToggle,
				rowSlider = rowSlider,
				rowAction = rowAction,
				save = save,
				repeatButton = repeatButton,
				shortcut = shortcut,
				menu = menu,
				split = split,
				dialog = dialog,
				heading = heading,
				showroom = showroom,
			}
		end,
	}
end
