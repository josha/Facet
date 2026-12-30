--!strict
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").StringMenuItem)
type MenuSpec = typeof(require("@repo/tools/typecheck/aliases").MenuSpec)
type MonitorPresenceOption = typeof(require("@repo/tools/typecheck/aliases").MonitorPresenceOption)
type DialogAction = typeof(require("@repo/tools/typecheck/aliases").DialogAction)
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
type MonitorPresencePickerSpec = typeof(require("@repo/tools/typecheck/aliases").MonitorPresencePickerSpec)
local modelModule = require("./model")
type Actions = modelModule.Actions

return function(
	Facet: FacetModule,
	runtime: Runtime,
	actions: Actions,
	screens: { read CANVAS: { w: number, h: number }, read SHORT_HEIGHT: number }
)
	local elements = require("./screen_elements")(Facet, runtime, actions, screens)
	local Compose = elements.Compose
	local Host = elements.Host
	local model = elements.model
	local D2 = elements.D2
	local V2 = elements.V2
	local E = elements.E
	local UI = elements.UI
	local words = elements.words
	local quiet = elements.quiet
	local button = elements.button
	local measure = elements.measure
	local stage = elements.stage
	local function shell(
		name: string,
		build: (Value<Vector2>) -> (Child, Child?),
		collapsed: ReadOnlyValue<boolean>?
	): Frame
		local about = Compose.cell(false)
		local statusOpen = Compose.cell(false)
		local presentationKey = name .. (if actions.spatial then ":Spatial" else ":Screen")
		local presentation = { about = about, status = statusOpen }
		model.presentations[presentationKey] = presentation
		Compose.cleanup(function()
			if model.presentations[presentationKey] == presentation then
				model.presentations[presentationKey] = nil
			end
		end)
		local region = Compose.cell(V2.new(screens.CANVAS.w, screens.CANVAS.h))
		local function wide(use: Use): boolean
			return use(region).X >= 860
		end
		local function switchAppearance()
			model.dark:update(function(value)
				return not value
			end)
		end
		local chrome: StackProps = { Name = "Chrome", gap = "s", align = "center", Visible = wide }
		if actions.spatial then
			chrome[#chrome + 1] = button("Focus", function(use: Use)
				return if use(model.focused) == name then "All monitors" else "Focus"
			end, function()
				model.focus(name)
			end)
		end
		chrome[#chrome + 1] = button("Presentation", function(use: Use)
			return if use(model.mode) == "Spatial" then "Screen mode" else "Spatial mode"
		end, model.toggleMode)
		chrome[#chrome + 1] = button("Appearance", function(use: Use)
			return if use(model.dark) then "Light mode" else "Dark mode"
		end, switchAppearance)
		chrome[#chrome + 1] = button("About", "About", function()
			about:set(true)
		end)
		local player = actions.player
		local displayName = if player then player.DisplayName else "You"
		local profile: GuiObject = UI.Avatar "Profile" {
			name = displayName,
			userId = if player and player.UserId > 0 then player.UserId else nil,
			presence = model.presence,
			diameter = 44,
			onActivate = function()
				statusOpen:set(true)
			end,
		}
		local presenceWords: { [string]: string } = { online = "Online", away = "Away", busy = "Busy" }
		local menuShown = Compose.cell(false)
		local presentation: MenuCommand = {
			id = "Presentation",
			label = "Switch presentation",
			onSelect = model.toggleMode,
		}
		local appearance: MenuCommand = { id = "Appearance", label = "Switch appearance", onSelect = switchAppearance }
		local aboutItem: MenuCommand = {
			id = "About",
			label = "About",
			onSelect = function()
				about:set(true)
			end,
		}
		local menuItems: { MenuItem } = { presentation, appearance, aboutItem }
		if actions.spatial then
			local focusItem: MenuCommand = {
				id = "Focus",
				label = function(use: Use)
					return if use(model.focused) == name then "All monitors" else "Focus"
				end,
				onSelect = function()
					model.focus(name)
				end,
			}
			table.insert(menuItems, focusItem)
		end
		local presenceOptions: { MonitorPresenceOption } = {
			{ value = "online", label = "Online" },
			{ value = "away", label = "Away" },
			{ value = "busy", label = "Busy" },
		}
		local aboutActions: { DialogAction } = {
			{
				id = "done",
				label = "Done",
				role = "cancel",
				onActivate = function()
					about:set(false)
				end,
			},
		}
		local function actionsMenu(): GuiObject
			local spec: MenuSpec = {
				trigger = UI.Button "ActionsMenu" {
					icon = "more",
					name = "Menu",
					shape = "circle",
					appearance = "utility",
				},
				Visible = function(use: Use): boolean
					return not wide(use)
				end,
				onOpen = function()
					menuShown:set(true)
				end,
				onClose = function()
					menuShown:set(false)
				end,
				items = menuItems,
			}
			return UI.Menu(spec)
		end
		local root = UI.ZStack(name)({
			width = "fill",
			height = "fill",
			SelectionGroup = true,
			ClipsDescendants = true,
			UI.Screen "Page" {
				gap = "s",
				padding = { top = "s", right = "m", bottom = "m", left = "m" },
				UI.NavBar "Header" {
					title = if name == "Chat" then "Assistant" elseif name == "Flap" then "Facet Flap" else name,
					titleSize = "heading",
					Visible = function(use: Use)
						return actions.spatial == true or use(menuShown) or not (collapsed and use(collapsed))
					end,
					trailing = UI.AdaptiveStack "HeaderActions" {
						axis = "x",
						gap = "s",
						align = "center",
						UI.ViewThatFits "ChromeFit" { width = "hug", UI.HStack(chrome) },
						actionsMenu(),
						profile,
					},
				},
				Host.Frame "Content" {
					BackgroundTransparency = 1,
					Size = D2.fromScale(1, 0),
					Interactable = function(use: Use)
						return not actions.spatial or use(model.focused) == name
					end,
					UI.fill(),
					UI.ErrorBoundary "AppBoundary" {
						width = "fill",
						height = "fill",
						view = function()
							local body, extra = build(region)
							return UI.ZStack "AppContent" {
								width = "fill",
								height = "fill",
								body,
								extra,
							}
						end,
						fallback = function(failure, retry)
							warn(`{name} stopped: {failure}`)
							return UI.VStack "AppFailure" {
								width = "fill",
								gap = "s",
								padding = "l",
								words(
									"FailureTitle",
									`{if name == "Chat" then "Assistant" else name} stopped`,
									"heading"
								),
								quiet(
									"FailureMessage",
									"Something in this app failed. Your saved games, notes and messages are safe.",
									"label"
								),
								button("Retry", "Try again", retry),
							}
						end,
					},
				},
			},
			button("WakeMonitor", "", function()
				model.focus(name)
			end, {
				Size = D2.fromScale(1, 1),
				BackgroundTransparency = 1,
				TextTransparency = 1,
				ZIndex = 100,
				AutomaticSize = E.AutomaticSize.None,
				Visible = function(use: Use)
					return actions.spatial == true and use(model.focused) ~= name
				end,
			}),
			UI.Popover "StatusPopover" {
				title = "Status",
				source = { node = profile },
				isPresented = statusOpen,
				onPresentedChange = function(value)
					statusOpen:set(value)
				end,
				edge = "bottom",
				align = "end",
				maxWidth = 280,
				content = function(): Instance
					local presenceProps: MonitorPresencePickerSpec = {
						selected = model.presence,
						onChange = function()
							statusOpen:set(false)
						end,
						style = "radioGroup",
						options = presenceOptions,
					}
					return UI.VStack "PresenceCard" {
						width = "fill",
						gap = "s",
						UI.HStack "Identity" {
							gap = "s",
							align = "center",
							UI.StatusIndicator "PresenceDot" {
								status = function(use: Use): "success" | "warning" | "error"
									local presence = use(model.presence)
									return if presence == "online"
										then "success"
										elseif presence == "away" then "warning"
										else "error"
								end,
								name = function(use: Use)
									return presenceWords[use(model.presence) or ""] or ""
								end,
							},
							UI.Text "DisplayName" {
								text = "Signed in as <b>" .. Facet.richText.escape(displayName) .. "</b>",
								rich = true,
							},
						},
						UI.Picker "Presence"(presenceProps),
					}
				end,
			},
			UI.Dialog "AboutDialog" {
				isPresented = about,
				onPresentedChange = function(value)
					about:set(value)
				end,
				title = "About Virtual Monitors",
				content = function(): Instance
					return UI.VStack "AboutCopy" {
						width = "fill",
						gap = "s",
						stage("AboutScene", actions.discoveryContent, { Size = D2.new(1, 0, 0, 150) }),
						words(
							"AboutMessage",
							"Four apps, shared between a spatial desktop and a flat screen. Compose owns every scene and lifetime; Facet supplies controls; Roblox supplies layout and rendering."
						),
						quiet(
							"AboutVersion",
							`Facet {Facet.VERSION} · Compose {string.sub(Facet.COMPOSE_COMMIT, 1, 7)}`,
							"caption"
						),
					}
				end,
				actions = aboutActions,
			},
		})
		root:AddTag("facet-surface")
		measure(root, region)
		return root
	end

	return {
		elements = elements,
		shell = shell,
	}
end
