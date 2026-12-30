--!strict
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type Corner = "bottom-left" | "bottom-right" | "top-right" | "top-left"
type Center = "empty" | "back"
type Scrim = "none" | "dark" | "light"
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ExampleContext = typeof(require("@repo/examples/types").Context)

return {
	title = "Quick actions",
	ledgerRows = {},
	build = function(ctx: ExampleContext)
		local parts = require("./radial_scene")(ctx)
		local UI = parts.UI
		local Host = parts.Host
		local Compose = parts.Compose
		local UDim = parts.UDim
		local UDim2 = parts.UDim2
		local Enum = parts.Enum
		local selected = parts.selected
		local status = parts.status
		local glow = parts.glow
		local moving = parts.moving
		local skinned = parts.skinned
		local separate = parts.separate
		local corner = parts.corner
		local corners = parts.corners
		local fitting = parts.fitting
		local fitModes = parts.fitModes
		local fitNames = parts.fitNames
		local advanced = parts.advanced
		local passThrough = parts.passThrough
		local centerPolicy = parts.centerPolicy
		local dim = parts.dim
		local lastAction = parts.lastAction
		local scenes = parts.scenes
		local scene = parts.scene
		local presentation = parts.presentation
		local worldNow = parts.worldNow
		local modes: { StringPickerOption } = {
			{ value = "corner", label = "Corner commands" },
			{ value = "gestures", label = "Quick gestures" },
			{ value = "character", label = "Character commands" },
			{ value = "world", label = "Nearby item" },
		}
		local instruction = Compose.formula(function(use: Use)
			local tab = use(selected)
			return if tab == "gestures"
				then "Tap •••, then choose. Or press, slide to an action, and release."
				elseif tab == "corner" then "Open the corner menu. Pack takes you into your supplies."
				elseif tab == "world" then "Open the pack’s actions, then inspect, unpack, or pick it up."
				else "Open your commands. Equipment leads to Tools. The explorer stays in view."
		end)
		local disclosure = UI.DisclosureGroup "Advanced" {
			LayoutOrder = 5,
			label = "More options",
			expanded = advanced,
			content = function(): Instance
				local children: { Child } = {
					Host.UIListLayout {
						FillDirection = Enum.FillDirection.Vertical,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					},
					UI.Button "ContentFit" {
						label = Compose.formula(function(use: Use)
							return "Arc shape: " .. fitNames[use(fitting)]
						end),
						onActivate = function()
							fitting:set(fitModes[assert(table.find(fitModes, fitting:peek())) % #fitModes + 1])
						end,
					},
					UI.Button "CornerPosition" {
						label = Compose.formula(function(use: Use)
							return "Corner: " .. use(corner)
						end),
						onActivate = function()
							corner:set(corners[assert(table.find(corners, corner:peek())) % #corners + 1])
						end,
					},
					UI.Toggle "Separate" {
						label = "Separate character icons",
						value = separate,
					},
					UI.Toggle "Skin" { label = "Jewel buttons", value = skinned },
					UI.Toggle "Move" { label = "Let the explorer wander", value = moving },
					UI.Toggle "PassThrough" {
						label = "Allow taps through the center",
						value = passThrough,
					},
					UI.Button "Scrim" {
						label = Compose.formula(function(use: Use)
							return "Page dim: " .. use(dim)
						end),
						onActivate = function()
							local order: { Scrim } = { "none", "dark", "light" }
							dim:set(order[assert(table.find(order, dim:peek())) % #order + 1])
						end,
					},
					UI.Button "CenterPolicy" {
						label = Compose.formula(function(use: Use)
							return "Center: " .. use(centerPolicy)
						end),
						onActivate = function()
							centerPolicy:set(if centerPolicy:peek() == "empty" then "back" else "empty")
						end,
					},
				}
				return Host.Frame {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					table.unpack(children),
				}
			end,
		}
		local function sceneRows()
			return Compose.OrderedCollection {
				from = function(use: Use)
					return use(scenes)
				end,
				key = function(s)
					return s.id
				end,
				render = scene,
			}
		end
		local function controls(): { Child }
			return {
				UI.Picker "Tabs" {
					LayoutOrder = 1,
					selected = selected,
					options = modes,
				},
				Host.Frame "InstructionPlate" {
					LayoutOrder = 2,
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					UI.Text "Instruction" {
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						text = instruction,
						textRole = "caption",
						TextWrapped = true,
						TextYAlignment = Enum.TextYAlignment.Top,
						textAlign = "start",
					},
				},
				Host.Frame "ResultPlate" {
					LayoutOrder = 4,
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					UI.Text "Result" {
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						text = status,
						textRole = "body",
						TextWrapped = true,
						TextYAlignment = Enum.TextYAlignment.Top,
						textAlign = "start",
					},
				},
				disclosure,
			}
		end
		local function screen()
			local content = controls()
			table.insert(content, 3, sceneRows())
			return UI.ScrollView "RadialMenu" {
				padding = 16,
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ScrollBarThickness = 6,
				Host.Frame "Body" {
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
					AutomaticSize = Enum.AutomaticSize.Y,
					Host.UIListLayout {
						FillDirection = Enum.FillDirection.Vertical,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 12),
					},
					table.unpack(content),
				},
			}
		end
		return {
			screen = screen,
			steps = {
				world = function()
					selected:set("world")
				end,
				fitBoth = function()
					fitting:set("both")
				end,
				fitRadial = function()
					fitting:set("radial")
				end,
				fitAngular = function()
					fitting:set("angular")
				end,
				fitNone = function()
					fitting:set("none")
				end,
				corner = function()
					selected:set("corner")
				end,
				gestures = function()
					selected:set("gestures")
				end,
				orbit = function()
					selected:set("character")
					separate:set(true)
				end,
				wedges = function()
					separate:set(false)
				end,
				skin = function()
					skinned:set(true)
				end,
				native = function()
					skinned:set(false)
				end,
				move = function()
					moving:set(true)
				end,
				still = function()
					moving:set(false)
				end,
				passThrough = function()
					passThrough:set(true)
				end,
				centerBack = function()
					centerPolicy:set("back")
				end,
				close = function()
					local presented = presentation()
					if presented then
						presented:set(false)
					end
				end,
				open = function()
					local presented = presentation()
					if presented then
						presented:set(true)
					end
				end,
				character = function()
					selected:set("character")
				end,
				reset = function()
					local presented = presentation()
					if presented then
						presented:set(false)
					end
					selected:set("gestures")
					glow:set(false)
					moving:set(false)
					skinned:set(false)
					separate:set(false)
					passThrough:set(false)
					centerPolicy:set("empty")
					advanced:set(false)
					fitting:set("both")
					status:set("Ready for a little adventure")
					lastAction:set("ready")
				end,
			},
			report = function()
				return {
					tab = selected:peek(),
					status = status:peek(),
					menu = if presentation() then { isPresented = assert(presentation()):peek() } else nil,
					world = if worldNow() then assert(worldNow())() else nil,
				}
			end,
		}
	end,
}
