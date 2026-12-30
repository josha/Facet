--!strict
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ExampleContext = typeof(require("@repo/examples/types").Context)
type MenuSpec = typeof(require("@repo/tools/typecheck/aliases").MenuSpec)
local copy = require("./hud_copy")
local FORMS: { [string]: { string } } = {
	Strip = { "full", "short" },
	Rounds = { "full", "column" },
	Tasks = { "full", "one", "chip" },
	Health = { "full", "compact" },
	Feed = { "full" },
	Clock = { "full", "timer", "short" },
	Rail = { "full", "chip" },
	Readout = { "full" },
	Actions = { "full", "compact" },
	Weapon = { "full" },
	Radio = { "full" },
}
local LOSSLESS: { [string]: boolean } = { Rounds = true, Actions = true }

return {
	title = "Screen-anchored HUD",
	copy = copy,
	forms = FORMS,
	build = function(ctx: ExampleContext)
		local parts = require("./hud_elements")(ctx, FORMS)
		local Host = parts.Host
		local UI = parts.UI
		local Compose = parts.Compose
		local D = parts.D
		local D2 = parts.D2
		local V2 = parts.V2
		local E = parts.E
		local health = parts.health
		local roundLeft = parts.roundLeft
		local seconds = parts.seconds
		local tasks = parts.tasks
		local urlBar = parts.urlBar
		local ride = parts.ride
		local overflow = parts.overflow
		local reportOpen = parts.reportOpen
		local notice = parts.notice
		local selectedWeapon = parts.selectedWeapon
		local reportActions = parts.reportActions
		local chosen = parts.chosen
		local forms = parts.forms
		local unshown = parts.unshown
		local short = parts.short
		local row = parts.row
		local plate = parts.plate
		local text = parts.text
		local pill = parts.pill
		local disc = parts.disc
		local showNotice = parts.showNotice
		local steps = parts.steps
		local timerText = parts.timerText
		local bar = parts.bar
		local taskRow = parts.taskRow
		local rich = {}
		rich.Strip = function()
			return pill("Objective", copy.objective)
		end
		rich.Tasks = function()
			return plate(
				"TasksFull",
				"panel",
				row(
					"TasksBody",
					{ text("TasksTitle", copy.tasksTitle, "label"), taskRow(1), taskRow(2), taskRow(3) },
					6,
					true
				),
				12,
				10
			)
		end
		rich.Clock = function()
			local ring = UI.ProgressView "TimerRing" {
				value = roundLeft,
				presentation = "circular",
				diameter = 28,
				Size = D2.fromOffset(28, 28),
			}
			return row("ClockFull", {
				pill("ScoreHome", copy.scoreHome, "numeral"),
				plate(
					"TimerPod",
					"control",
					row("TimerRow", {
						ring,
						text("TimerText", function(use: Use)
							return timerText("full", use)
						end, "numeral"),
					}, 8),
					12,
					4
				),
				pill("ScoreAway", copy.scoreAway, "numeral"),
			})
		end
		rich.Rail = function()
			local rows: { GuiObject } = {}
			for index = 1, 3 do
				table.insert(
					rows,
					row("WeaponRow" .. index, {
						UI.Button {
							Name = "Weapon" .. index,
							label = copy["weapon" .. index],
							controlSize = "compact",

							selected = function(use: Use)
								return use(selectedWeapon) == index
							end,
							onActivate = function()
								selectedWeapon:set(index)
							end,
							Host.UISizeConstraint { MinSize = V2.new(76, 0) },
						},
						UI.Badge {
							Name = "Ammo" .. index,
							label = copy["ammo" .. index],
							Host.UISizeConstraint { MinSize = V2.new(52, 0) },
						},
					})
				)
			end
			return row("RailFull", rows, 4, true, E.HorizontalAlignment.Right)
		end
		rich.Health = function()
			return plate(
				"HealthPod",
				"control",
				row("HealthRow", {
					text("HealthNum", function(use: Use)
						return tostring(math.floor(use(health) * 100 + 0.5))
					end, "numeral"),
					bar("HealthBar", health, 96, 4),
				}, 8),
				12,
				4
			)
		end
		rich.Actions = function()
			local node = UI.AdaptiveStack "ActionsFull" {
				axis = function(use: Use): "x" | "y"
					return if use(short) then "x" else "y"
				end,
				gap = "s",
				width = "hug",
				disc("Shop", copy.action1, "more", function()
					showNotice("Shop opened")
				end),
				disc("Squad", copy.action2, "menu", function()
					showNotice("Squad ready")
				end),
				disc("ActionMenu", copy.action3, "checkmark", function()
					steps.openOverflow()
				end),
			}
			return node
		end
		rich.Feed = function()
			return text("FeedText", copy.feed)
		end
		rich.Readout = function()
			return text("ReadoutText", copy.readout)
		end
		rich.Weapon = function()
			return text("WeaponText", copy.weaponName)
		end
		rich.Radio = function()
			local env = UI.environment()
			local faceSide, lineWidth = env.scaled(44, "label"), env.scaled(240, "strong")
			return plate(
				"RadioPlate",
				"panel",
				row("RadioBody", {
					disc("RadioFace", copy.radioName, "person", nil, faceSide),
					row("RadioWords", {
						text("RadioName", copy.radioName, "label"),
						UI.Text "RadioLine" {
							text = copy.radioLine,
							textRole = "strong",
							wrap = true,
							Size = function(use: Use): UDim2
								return D2.fromOffset(math.floor(use(lineWidth) + 0.5), 0)
							end,
							AutomaticSize = E.AutomaticSize.Y,
						},
					}, 2, true),
				}, 8),
				10,
				6
			)
		end
		local menuItems: { MenuItem } = {
			{
				id = "damage",
				label = "Take damage",
				onSelect = function()
					steps.takeDamage()
				end,
			},
			{
				id = "heal",
				label = "Restore health",
				onSelect = function()
					steps.heal()
				end,
			},
			{
				id = "tick",
				label = "Advance clock",
				onSelect = function()
					steps.tickRound()
				end,
			},
			{
				id = "notice",
				label = "Show notification",
				onSelect = function()
					steps.notify()
				end,
			},
		}
		local function actionsMenu(suffix: string): GuiObject
			local spec: MenuSpec = {
				trigger = disc("HudActions" .. suffix .. "Trigger", copy.round1, "menu"),
				items = menuItems,
			}
			return UI.Menu(spec)
		end
		local function rounds(suffix: string, vertical: boolean)
			local settingsOpen = Compose.cell(false)
			return row(if vertical then "RoundsColumn" else "RoundsRow", {
				actionsMenu(suffix),
				disc("Report" .. suffix, copy.round2, "flag", function()
					reportOpen:set(true)
				end),
				UI.Popover("HudSettings" .. suffix)({
					isPresented = settingsOpen,
					onPresentedChange = function(open)
						settingsOpen:set(open)
					end,
					trigger = disc("HudSettings" .. suffix .. "Trigger", "HUD settings", "settings"),
					title = "HUD settings",
					modal = false,
					compact = "popover",
					closeButton = true,
					maxWidth = 280,
					content = function(): Instance
						return UI.VStack {
							width = "fill",
							gap = "s",
							UI.Toggle { Name = "SettingsUrlBar" .. suffix, label = copy.urlBarOn, value = urlBar },
							UI.Toggle { Name = "SettingsRideStrip" .. suffix, label = copy.rideOn, value = ride },
						}
					end,
				}),
			}, 8, vertical)
		end
		local function region(id, zone, rank, mayDrop, ...)
			return UI.Region {
				Name = id,
				zone = zone,
				rank = rank,
				mayDrop = mayDrop,
				form = chosen[id],
				reveal = not LOSSLESS[id],
				...,
			}
		end
		return {
			screen = function()
				local composition = UI.Composition "HudBody" {
					LayoutOrder = 3,
					Size = D2.fromScale(1, 0),
					topbar = ride,
					UI.fill(),
					region("Strip", "topbar", 6, false, rich.Strip(), pill("ObjectiveShort", copy.objectiveShort)),
					region("Rounds", "topLeft", 1, false, rounds("", false), rounds("Column", true)),
					region(
						"Tasks",
						"left",
						7,
						true,
						rich.Tasks(),
						plate(
							"TasksOne",
							"panel",
							row("TasksOneBody", { text("TasksOneName", copy.task1), bar("TasksOneBar", tasks[1], 72) }),
							10,
							6
						),
						pill("TasksCompact", copy.tasksChip, "label")
					),
					region(
						"Health",
						"bottomLeft",
						5,
						true,
						rich.Health(),
						pill("HealthCompact", function(use: Use)
							return tostring(math.floor(use(health) * 100 + 0.5))
						end, "numeral")
					),
					region("Feed", "bottomLeft", 8, true, rich.Feed()),
					region(
						"Clock",
						"top",
						2,
						false,
						rich.Clock(),
						pill("ClockCompact", function(use: Use)
							return timerText("full", use)
						end, "numeral"),
						pill("ClockShort", function(use: Use)
							return timerText("short", use)
						end, "numeral")
					),
					region(
						"Rail",
						"topRight",
						4,
						true,
						rich.Rail(),
						pill("RailCompact", function(use: Use)
							return copy["weapon" .. use(selectedWeapon)]
						end)
					),
					region("Readout", "topRight", 9, true, rich.Readout()),
					region(
						"Actions",
						"bottomRight",
						3,
						false,
						rich.Actions(),
						disc("ActionsCompact", copy.action3, "more", function()
							steps.openOverflow()
						end)
					),
					region("Weapon", "bottomRight", 6, true, rich.Weapon()),
					region("Radio", "bottom", 10, true, rich.Radio()),
				}
				return Host.Frame "HudScreen" {
					Size = D2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Host.UIListLayout { Padding = D.new(0, 4), SortOrder = E.SortOrder.LayoutOrder },
					Host.Frame "BrowserChrome" {
						LayoutOrder = 1,
						Visible = urlBar,
						Size = D2.new(1, 0, 0, 64),
						Host.UIPadding { PaddingLeft = D.new(0, 16), PaddingTop = D.new(0, 12) },
						text("Address", copy.urlBarField, "body"),
					},
					Host.Frame {
						Name = "Notice",
						LayoutOrder = 2,
						Visible = function(use: Use)
							return use(notice) ~= nil
						end,
						Size = D2.new(1, 0, 0, 40),
						BackgroundTransparency = 1,
						UI.Button {
							label = function(use: Use)
								return use(notice) or ""
							end,
							onActivate = steps.clearNotice,
							Size = D2.fromScale(1, 1),
						},
					},
					composition,
					Host.Frame "Drivers" {
						LayoutOrder = 4,
						BackgroundTransparency = 1,
						Size = D2.new(1, 0, 0, 0),
						AutomaticSize = E.AutomaticSize.Y,
						Host.UIPadding {
							PaddingLeft = D.new(0, 8),
							PaddingRight = D.new(0, 8),
							PaddingBottom = D.new(0, 4),
						},
						Host.UIListLayout {
							FillDirection = E.FillDirection.Horizontal,
							Wraps = true,
							VerticalAlignment = E.VerticalAlignment.Center,
							Padding = D.new(0, 16),
							SortOrder = E.SortOrder.LayoutOrder,
						},
						UI.Toggle "UrlBar" { LayoutOrder = 1, label = copy.urlBarOn, value = urlBar },
						UI.Toggle "RideStrip" { LayoutOrder = 2, label = copy.rideOn, value = ride },
						UI.Text "Ladder" {
							LayoutOrder = 3,
							text = copy.ladder,
							textRole = "caption",
							TextWrapped = true,
							Size = D2.new(0, 280, 0, 0),
							AutomaticSize = E.AutomaticSize.Y,
							Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
						},
					},
					UI.Sheet "HudOverflow" {
						isPresented = overflow,
						detent = Compose.cell("large"),
						title = copy.overflowTitle,
						content = function(): Instance
							return Host.ScrollingFrame "OverflowBody" {
								BackgroundTransparency = 1,
								Size = D2.fromScale(1, 1),
								CanvasSize = D2.fromOffset(0, 0),
								AutomaticCanvasSize = E.AutomaticSize.Y,
								ScrollBarThickness = 6,
								Host.UIListLayout { Padding = D.new(0, 16), SortOrder = E.SortOrder.LayoutOrder },
								text("OverflowNote", copy.overflowNote),
								Compose.show(function(use: Use)
									return #use(unshown) == 0
								end, function()
									return text("OverflowEmpty", copy.overflowEmpty)
								end),
								Compose.keyed({
									from = unshown,
									render = function(
										current: ReadOnlyValue<string>,
										index: ReadOnlyValue<number>
									): GuiObject
										return Host.Frame {
											Name = "Rich" .. current:peek(),
											LayoutOrder = index,
											BackgroundTransparency = 1,
											Size = D2.new(),
											AutomaticSize = E.AutomaticSize.XY,
											rich[current:peek()](),
										}
									end,
								}),
							}
						end,
					},
					UI.Alert "ReportDialog" {
						isPresented = reportOpen,
						title = "Round report",
						message = "Your report was recorded.",
						actions = reportActions,
					},
				}
			end,
			steps = steps,
			model = {
				health = health,
				roundLeft = roundLeft,
				seconds = seconds,
				tasks = tasks,
				urlBar = urlBar,
				ride = ride,
				overflow = overflow,
				selectedWeapon = selectedWeapon,
				forms = chosen,
			},
			report = function()
				return {
					health = health:peek(),
					roundLeft = roundLeft:peek(),
					seconds = seconds:peek(),
					forms = forms:peek(),
					unshown = unshown:peek(),
					overflowOpen = overflow:peek(),
					urlBar = urlBar:peek(),
					ride = ride:peek(),
					notice = notice:peek(),
				}
			end,
		}
	end,
}
