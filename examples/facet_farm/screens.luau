--!strict
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Host = typeof(require("@repo/tools/typecheck/aliases").Host)
type Constructors = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime.constructors)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type ToolOption = typeof(require("@repo/examples/facet_farm/types").ToolPickerOption)
type NumberValue = typeof(require("@repo/tools/typecheck/aliases").NumberReadOnlyValue)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
local modelModule = require("./model")
local theme = require("./theme")

type Farm = modelModule.Farm
type Types = {
	UDim: typeof(UDim),
	UDim2: typeof(UDim2),
	Vector2: typeof(Vector2),
	Color3: typeof(Color3),
	Enum: typeof(Enum),
}

local screens = {}

local TOOLS: { ToolOption } = {
	{ value = "plow", label = "Plow" },
	{ value = "plant", label = "Plant" },
	{ value = "harvest", label = "Harvest" },
}

function screens.farm(Facet: FacetModule, UI: FacetControls, Host: Constructors, types: Types, farm: Farm)
	local parts = require("./farm_plots")(Facet, UI, Host, types, farm, TOOLS)
	local Compose = parts.Compose
	local D2 = parts.D2
	local E = parts.E
	local paint = parts.paint
	local plots = parts.plots
	local seedOptions = parts.seedOptions
	local toolItems = parts.toolItems
	local marketRows = parts.marketRows
	local env = parts.env
	local RadialMenu: typeof(require("@repo/tools/typecheck/aliases").RadialMenuBuilder) = UI.RadialMenu
	local function blend(use: Use): number
		if farm.blend then
			return use(farm.blend)
		end
		return if use(farm.view) == "3d" then 1 else 0
	end
	local GAP, INSET = 8, 14
	local function short(use: Use): boolean
		return use(env.viewportHeight) < 520
	end
	local function narrow(use: Use): boolean
		return not short(use) and use(env.viewportWidth) < 640
	end
	local function stacked(use: Use): boolean
		return short(use) or narrow(use)
	end
	local function cell(use: Use): number
		local width, height = use(env.viewportWidth), use(env.viewportHeight)
		local rows, columns = modelModule.ROWS, modelModule.COLUMNS
		if short(use) then
			local down = (height - 20 - 2 * INSET - (rows - 1) * GAP) / rows
			local across = (width - 28 - 352 - 2 * INSET - (columns - 1) * GAP) / columns
			return math.floor(math.clamp(math.min(down, across), 30, 118))
		end
		local across = math.min(820, width - 48) - 2 * INSET - (columns - 1) * GAP
		local down = height - (if narrow(use) then 420 else 230) - 2 * INSET - (rows - 1) * GAP
		return math.floor(math.clamp(math.min(across / columns, down / rows), 36, 118))
	end
	local function coins()
		return UI.Badge "Coins" {
			label = function(use: Use)
				return `{use(farm.coins)} coins`
			end,
			status = "warning",
			appearance = "status",
		}
	end
	local function level()
		return UI.Badge "Level" {
			label = function(use: Use)
				return `Level {use(farm.level)}`
			end,
			status = "success",
			appearance = "status",
		}
	end
	local function experience(width: number)
		return UI.ProgressView "Experience" {
			Size = D2.fromOffset(width, 0),
			value = function(use: Use)
				local xp, current = use(farm.xp), use(farm.level)
				local low, high = modelModule.xpFor(current), modelModule.xpFor(current + 1)
				return (xp - low) / math.max(1, high - low)
			end,
			label = function(use: Use)
				local current = use(farm.level)
				return `{use(farm.xp)} / {modelModule.xpFor(current + 1)} XP`
			end,
		}
	end
	local function fill(): Child
		return Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill }
	end
	local levelUpActions: { AlertAction } = {
		{ id = "ok", label = "Keep farming" },
	}

	return UI.ZStack "FarmRoot" {
		width = "fill",
		height = "fill",
		UI.Screen "Farm" {
			gap = "s",
			padding = { top = "s", right = "m", bottom = "s", left = "m" },
			UI.HStack "Hud" {
				width = "fill",
				gap = "m",
				align = "center",
				padding = "s",
				BackgroundColor3 = paint("meadow"),
				BackgroundTransparency = function(use: Use)
					return if use(farm.view) == "3d" then 0.1 else 1
				end,
				Host.UICorner { CornerRadius = types.UDim.new(0, 14) },
				Visible = function(use: Use)
					return not stacked(use)
				end,
				UI.VStack "Brand" {
					gap = "xs",
					UI.Text "Title" { text = "Facet Farm", textRole = "title" },
					UI.Text "Tagline" {
						text = "Plow · Plant · Harvest",
						role = "secondary",
						textRole = "label",
					},
				},
				UI.Spacer {},
				UI.HStack "Stats" {
					gap = "s",
					align = "center",
					coins(),
					level(),
					experience(240),
				},
			},
			Host.Frame "Arena" {
				BackgroundTransparency = 1,
				Size = D2.fromScale(1, 0),
				fill(),
				Host.UIListLayout {
					FillDirection = function(use: Use)
						return if short(use) then E.FillDirection.Horizontal else E.FillDirection.Vertical
					end,
					HorizontalAlignment = function(use: Use)
						return if blend(use) >= 0.35 and short(use)
							then E.HorizontalAlignment.Right
							else E.HorizontalAlignment.Center
					end,
					VerticalAlignment = function(use: Use)
						return if blend(use) >= 0.35 and not short(use)
							then E.VerticalAlignment.Bottom
							else E.VerticalAlignment.Center
					end,
					SortOrder = E.SortOrder.LayoutOrder,
					Padding = types.UDim.new(0, 12),
				},
				UI.ZStack "Board" {
					LayoutOrder = 1,
					Visible = function(use: Use)
						return blend(use) < 0.35
					end,
					Host.UIScale {
						Scale = function(use: Use)
							return 1 - 0.25 * math.clamp(blend(use) / 0.35, 0, 1)
						end,
					},
					Host.Frame "Fence" {
						Size = D2.fromScale(1, 1),
						BorderSizePixel = 0,
						BackgroundColor3 = paint("fence"),
						Host.UICorner { CornerRadius = types.UDim.new(0, 22) },
						Host.UIStroke { Thickness = 4, Color = paint("fenceEdge") },
					},
					UI.VStack "Plots" {
						padding = INSET,
						UI.Grid "Field" {
							columns = modelModule.COLUMNS,
							gap = GAP,
							cellHeight = cell,
							width = function(use: Use)
								return cell(use) * modelModule.COLUMNS + (modelModule.COLUMNS - 1) * GAP
							end,
							table.unpack(plots),
						},
					},
				},
				Host.Frame "Controls" {
					LayoutOrder = 2,
					BackgroundColor3 = paint("meadow"),
					BackgroundTransparency = function(use: Use)
						return if blend(use) >= 0.35 then 0.1 else 1
					end,
					Host.UICorner { CornerRadius = types.UDim.new(0, 16) },
					Host.UIPadding {
						PaddingLeft = types.UDim.new(0, 10),
						PaddingRight = types.UDim.new(0, 10),
						PaddingTop = types.UDim.new(0, 8),
						PaddingBottom = types.UDim.new(0, 8),
					},
					AutomaticSize = E.AutomaticSize.XY,
					Size = D2.fromOffset(0, 0),
					Host.UIListLayout {
						FillDirection = function(use: Use)
							return if stacked(use) then E.FillDirection.Vertical else E.FillDirection.Horizontal
						end,
						HorizontalAlignment = E.HorizontalAlignment.Center,
						VerticalAlignment = E.VerticalAlignment.Center,
						SortOrder = E.SortOrder.LayoutOrder,
						Padding = types.UDim.new(0, 8),
					},
					UI.VStack "PocketStats" {
						LayoutOrder = 0,
						gap = "xs",
						padding = "s",
						BackgroundColor3 = paint("meadow"),
						BackgroundTransparency = function(use: Use)
							return if use(farm.view) == "3d" then 0.1 else 1
						end,
						Host.UICorner { CornerRadius = types.UDim.new(0, 12) },
						Visible = stacked,
						UI.Text "PocketTitle" { text = "Facet Farm", textRole = "heading" },
						UI.HStack "PocketBadges" { gap = "xs", coins(), level() },
						experience(200),
					},
					UI.Picker "Tool" {
						LayoutOrder = 1,
						selected = farm.tool,
						style = "segmented",
						options = TOOLS,
						Size = function(use: Use)
							return D2.fromOffset(if short(use) then 264 else 330, 44)
						end,
						AutomaticSize = E.AutomaticSize.None,
					},
					UI.HStack "Actions" {
						LayoutOrder = 2,
						gap = "s",
						align = "center",
						UI.Picker "Seed" {
							selected = farm.seed,
							style = "menu",
							options = seedOptions,
						},
						UI.Button "HarvestAll" {
							label = "Harvest all",
							icon = "checkmark",
							onActivate = function()
								farm.harvestAll()
							end,
						},
					},
					Host.Frame "More" {
						LayoutOrder = 3,
						BackgroundTransparency = 1,
						AutomaticSize = E.AutomaticSize.XY,
						Size = D2.fromOffset(0, 0),
						Host.UIListLayout {
							FillDirection = function(use: Use)
								return if stacked(use) then E.FillDirection.Vertical else E.FillDirection.Horizontal
							end,
							HorizontalAlignment = E.HorizontalAlignment.Center,
							VerticalAlignment = E.VerticalAlignment.Center,
							SortOrder = E.SortOrder.LayoutOrder,
							Padding = types.UDim.new(0, 8),
						},
						UI.HStack "Shop" {
							LayoutOrder = 1,
							gap = "s",
							align = "center",
							UI.Button "Market" {
								label = function(use: Use)
									return if short(use) then "Market" else "Seed market"
								end,
								appearance = "accent",
								onActivate = function()
									farm.marketOpen:set(true)
								end,
							},
							RadialMenu<<"harvest" | "plant" | "plow">>({
								label = "Tools",
								items = toolItems,
							}, "QuickTools"),
						},
						UI.HStack "Settings" {
							LayoutOrder = 2,
							gap = "s",
							align = "center",
							UI.Toggle "Music" { label = "Music", value = farm.music },
							UI.Button "View" {
								Host.Frame "WidthReserve" {
									BackgroundTransparency = 1,
									Size = D2.fromOffset(0, 0),
									AutomaticSize = E.AutomaticSize.XY,
									UI.Text "BoardWidth" {
										text = "2D board",
										textRole = "control",
										TextTransparency = 1,
									},
									UI.Text "FarmWidth" {
										text = "3D farm",
										textRole = "control",
										TextTransparency = 1,
									},
								},
								label = function(use: Use)
									return if use(farm.view) == "3d" then "2D board" else "3D farm"
								end,
								onActivate = function()
									farm.view:set(if farm.view:peek() == "3d" then "2d" else "3d")
								end,
							},
						},
					},
				},
			},
			UI.Sheet "SeedMarket" {
				title = "Seed market",
				closeButton = true,
				isPresented = farm.marketOpen,
				detent = Compose.cell("medium"),
				content = function(): Instance
					return UI.VStack "Seeds" {
						width = "fill",
						gap = "s",
						table.unpack(marketRows()),
					}
				end,
			},
			UI.Alert "LevelUp" {
				isPresented = farm.levelUp,
				title = function()
					return `Level {farm.level:peek()}!`
				end,
				message = "New seeds may be waiting in the market.",
				actions = levelUpActions,
			},
			Compose.keyed({
				from = function(use: Use): { number }
					local toast = use(farm.toast)
					return if toast then { toast.serial } else {}
				end,
				render = function(current: NumberValue): GuiObject
					local serial = current:peek()
					return UI.Toast("Toast" .. serial)({
						isPresented = function(use: Use)
							local toast = use(farm.toast)
							return toast ~= nil and toast.serial == serial
						end,
						onPresentedChange = function(value)
							if not value then
								local toast = farm.toast:peek()
								if toast and toast.serial == serial then
									farm.toast:set(nil)
								end
							end
						end,
						message = function()
							local toast = farm.toast:peek()
							return if toast then toast.message else ""
						end,
						duration = 3,
					})
				end,
			}),
		},
	}
end

function screens.backdrop(Host: Host, types: Types, farm: Farm)
	local function blend(use: Use): number
		if farm.blend then
			return use(farm.blend)
		end
		return if use(farm.view) == "3d" then 1 else 0
	end
	return Host.Frame "Meadow" {
		Visible = function(use: Use)
			return blend(use) < 1
		end,
		BackgroundTransparency = function(use: Use)
			return math.clamp(blend(use) / 0.35, 0, 1)
		end,
		Size = types.UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = theme.color(types.Color3, "meadow"),
	}
end

return screens
