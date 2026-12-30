--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type ReadOnlyValue<T> = T.ReadOnlyValue<T>
type Value<T> = T.Value<T>
type StackProps = T.StackProps
type Presented = { isPresented: T.BooleanCell, onPresentedChange: (boolean) -> () }
type AlertLabProps = T.NamedAlertSpec & {
	form: string?,
	item: Value<{ name: string }?>?,
	title: ((data: { name: string }) -> string)?,
	isPresented: T.BooleanCell?,
	presenting: { name: string }?,
}

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local UDim2 = helpers.native.UDim2
	local Color3 = helpers.native.Color3
	local Vector3 = helpers.native.Vector3
	local CFrame = helpers.native.CFrame
	local game = helpers.native.game
	local NONE = helpers.NONE
	local ART = helpers.ART
	local LONG = helpers.LONG
	local axis = helpers.axis
	local state = helpers.state
	local liveState = helpers.liveState
	local cellState = helpers.cellState
	local logState = helpers.logState
	local items = helpers.items
	local wrapText = helpers.wrapText
	local trigger = helpers.trigger
	local hintPages = helpers.hintPages
	local pages: { [string]: PageDefinition } = {
		Stage = {
			family = "status",
			alias = "Stage (3D preview)",
			purpose = "A native ViewportFrame with a camera and 3D content Compose owns; lazy build in scroll feeds.",
			alternatives = "Image for a flat picture.",
			scenarios = { "cards", "card_rail" },
			snippet = "UI.Stage { camera = CFrame.new(0, 2, 6), content = function(runtime, world, live) … end }",
			base = function(c)
				return {
					Size = UDim2.fromOffset(240, 135),
					camera = CFrame.lookAt(Vector3.new(4, 3, 6), Vector3.zero),
					content = function(
						_runtime: T.ComposeRuntime,
						world: WorldModel,
						live: ReadOnlyValue<boolean>
					): (() -> ())?
						local part = c.Host.Part {
							Size = Vector3.new(2, 2, 2),
							Color = Color3.fromRGB(60, 94, 246),
							Anchored = true,
						}
						part.Parent = world
						local spin = game:GetService("RunService").Heartbeat:Connect(function(dt)
							if live:peek() then
								part.CFrame *= CFrame.Angles(0, dt, 0)
							end
						end)
						return function()
							spin:Disconnect()
						end
					end,
				}
			end,
			axes = { axis("fieldOfView", { 40, 70 }) },
			states = { state("lazy", { lazy = true }) },
		},
		Alert = {
			family = "overlays",
			matrix = false,
			alias = "Dialog (confirmation)",
			purpose = "A brief modal decision with one to three role-placed actions.",
			alternatives = "Dialog for richer content; Notice for non-blocking status.",
			scenarios = { "alert" },
			snippet = 'UI.Alert { isPresented = open, title = "Leave?", message = "…", actions = { … } }',
			base = function(c)
				return {
					title = "Start this race?",
					message = "Your selected driver is ready.",
					actions = {
						{ id = "Cancel", label = "Cancel", role = "cancel", onActivate = c.log("cancel") },
						{ id = "Start", label = "Start", role = "default", onActivate = c.log("start") },
					},
				}
			end,
			axes = {
				axis("severity", { "information", "warning", "critical" }),
				axis("form", { "isPresented", "item", "presenting" }, false),
			},
			states = {
				state("icon", { icon = "status.warning" }),
				liveState("custom content", function(c: Context)
					return {
						content = function(): Instance
							return c.UI.Text { text = "3 laps · Coastal Circuit", role = "secondary" }
						end,
					}
				end),
				state("narrow (maxWidth 280)", { maxWidth = 280 }),
				state("roomy padding 24", { padding = 24 }),
				state("full screen", { surface = "fullScreen" }),
				state("no motion", { transition = false }),
				cellState("error cell cleared on dismiss", "error", "alertError", "Save failed"),
				liveState("destructive + shortcut", function(c: Context)
					return {
						actions = {
							{
								id = "Cancel",
								label = "Cancel",
								role = "cancel",
								shortcut = "cancelAction",
								onActivate = c.log("cancel"),
							},
							{
								id = "Delete",
								label = "Delete",
								role = "destructive",
								shortcut = "defaultAction",
								onActivate = c.log("delete"),
							},
						},
					}
				end),
				state("long text", { message = LONG .. ". " .. LONG }),
				liveState("don't ask again", function(c: Context)
					return { suppression = { isSuppressed = c.cell("suppressed", false), label = "Don't ask again" } }
				end),
			},
			demonstrates = { "isPresented", "item", "presenting" },
			make = function(UI: FacetControls, p: AlertLabProps, c: Context): Instance
				local alert: T.AlertBuilder = UI.Alert
				local form = p.form or "isPresented"
				p.form = nil
				if form == "item" then
					local item = c.Compose.cell<<{ name: string }?>>(nil)
					p.item = item
					p.title = function(data: { name: string }): string
						return `Delete {data.name}?`
					end
					local body: StackProps = {
						gap = "xs",
						UI.Button {
							label = "Show for an item",
							onActivate = function()
								item:set({ name = "Coastal Circuit" })
							end,
						},
						alert<<{ name: string }>>(p),
					}
					return UI.VStack(body)
				end
				return trigger(c, "Show alert", function(open)
					p.isPresented = open
					if form == "presenting" then
						p.presenting = { name = "Canyon Run" }
						p.title = function(data: { name: string }): string
							return `Start {data.name}?`
						end
					end
					return alert<<{ name: string }>>(p)
				end)
			end,
		},
		Dialog = {
			family = "overlays",
			demonstrates = { "isPresented", "onPresentedChange", "onDismiss" },
			matrix = false,
			alias = "Dialog (Title · Content · Actions · HeroMedia)",
			purpose = "A modal surface with title, content, hero media and actions.",
			alternatives = "Alert for a short decision; Sheet for a task panel.",
			scenarios = { "overlays" },
			snippet = 'UI.Dialog { isPresented = open, title = "Terms", content = body, actions = { … } }',
			base = function(c)
				return {
					title = "Leave the lobby?",
					content = function(): Instance
						return wrapText(c.UI, "Your spot will be given to another player.")
					end,
					actions = {
						{ id = "Stay", label = "Stay", role = "cancel", onActivate = c.log("stay") },
						{ id = "Leave", label = "Leave", role = "destructive", onActivate = c.log("leave") },
					},
					closeButton = false,
				}
			end,
			axes = {
				axis("width", { "automatic", "narrow", "wide" }),
				axis("align", { "start", "center", "end" }),
				axis("actionLayout", { "automatic", "row", "stacked" }),
			},
			states = {
				state("close button", { closeButton = true }),
				state("no scrim", { scrim = false }),
				liveState("Apply keeps it open", function(c: Context)
					return {
						actions = items {
							{ id = "Stay", label = "Stay", role = "cancel", onActivate = c.log("stay") },
							{
								id = "Apply",
								label = "Apply",
								role = "default",
								keepOpen = true,
								onActivate = c.log("apply (stays open)"),
							},
							{ id = "Leave", label = "Leave", role = "destructive", onActivate = c.log("leave") },
						},
					}
				end),
				state("hero", { hero = { image = ART, aspectRatio = 2, scaleMode = "crop" } }),
				state("action label", { actionLabel = "Choose carefully: this cannot be undone." }),
				liveState("inset, a scrolling body 160 high", function(c: Context)
					return {
						presentation = "inset",
						bodyHeight = 160,
						content = function(): Instance
							local rows: T.ScrollViewProps = { width = "fill", height = "fill", gap = "xs" }
							for index = 1, 12 do
								table.insert(rows, c.UI.Text { text = `Player {index} is in the lobby` })
							end
							return c.UI.ScrollView(rows)
						end,
					}
				end),
				liveState("long rich body (selectable)", function(c: Context)
					return {
						contentSelectable = true,
						content = function(): Instance
							return wrapText(c.UI, string.rep("<b>Rule.</b> " .. LONG .. ". ", 12), nil, true)
						end,
					}
				end),
			},
			make = function(
				UI: FacetControls,
				p: T.DialogSpec & Presented & { onDismiss: ((...unknown) -> ())? },
				c: Context
			): Instance
				return trigger(c, "Show dialog", function(open)
					p.isPresented, p.onDismiss = open, c.log("onDismiss")
					p.onPresentedChange = function(v)
						c.log("onPresentedChange")(v)
						open:set(v)
					end
					return UI.Dialog(p)
				end)
			end,
		},
		Sheet = {
			family = "overlays",
			demonstrates = { "isPresented", "transition", "onPresentedChange" },
			matrix = false,
			alias = "Sheet (Root · Header · Content · Actions · FullBleed)",
			purpose = "A draggable panel with detents; bottom, side, centre or adaptive placement.",
			alternatives = "Dialog for a short modal; Popover for anchored content.",
			scenarios = { "sheet" },
			snippet = 'UI.Sheet { title = "Filters", isPresented = open, detent = detent, content = body }',
			base = function(c)
				return {
					title = "Filters",
					detent = c.cell("detent", "medium"),
					detents = { "medium", "large" },
					content = function(): Instance
						local toggle: T.ToggleCellProps = { label = "Only friends", value = c.cell("friends", false) }
						local slider: T.SliderCellProps = {
							Name = "Distance",
							label = "Distance",
							value = c.cell("dist", 5),
							min = 0,
							max = 10,
							Size = UDim2.fromScale(1, 0),
						}
						local body: StackProps = { width = "fill", gap = "s", c.UI.Toggle(toggle), c.UI.Slider(slider) }
						return c.UI.VStack(body)
					end,
				}
			end,
			axes = {
				axis("placement", { "adaptive", "automatic", "bottom", "side", "center" }),
				axis("width", { "automatic", "narrow", "wide" }),
				axis("dragIndicator", { "automatic", "visible", "hidden" }),
			},
			states = {
				state("no interactive dismiss", { interactiveDismissDisabled = true, closeButton = true }),
				liveState("stacked actions", function(c: Context)
					return {
						actionLayout = "stacked",
						actions = items {
							{ id = "Apply", label = "Apply", role = "default", onActivate = c.log("apply") },
							{ id = "Reset", label = "Reset", onActivate = c.log("reset") },
						},
					}
				end),
				state("body pans the sheet", { scrollPolicy = "atLargestDetent" }),
				state("close button", { closeButton = true }),
				state("no scrim", { scrim = false }),
				state("starts on Distance", { initialFocus = "Distance" }),
				state("close label", { closeButton = "Close" }),
				state("no content inset", { contentInset = "none" }),
				state("full-bleed hero (sticky)", { hero = { image = ART, aspectRatio = 2, sticky = true } }),
				liveState("custom header", function(c: Context)
					return {
						header = function()
							return c.UI.Text { text = "Custom header", textRole = "heading" }
						end,
					}
				end),
				state("no header", { header = false }),
				liveState("live header", require("./sheet_header_demo")),
				liveState("live body height", require("./sheet_content_demo")),
				cellState("hug + fraction + fixed detents", "detent", "hugDetent", "hug", {
					detents = { "hug", { id = "third", fraction = 0.33 }, { id = "tall", height = 520 } },
				}),
				state("left edge", { placement = "side", edge = "left" }),
				state("no scrim", { scrim = false }),
				liveState("button guide", hintPages.sheetGuide),
			},
			valid = function(p: Properties)
				return p.edge == nil or p.placement == "side" or p.placement == "adaptive"
			end,
			make = function(
				UI: FacetControls,
				p: T.SheetSpec & Presented & { edge: string?, placement: string? },
				c: Context
			): Instance
				local shown = trigger(c, "Show sheet", function(open)
					p.isPresented = open
					p.onPresentedChange = function(nextValue: boolean)
						c.log("presentation requested")(nextValue)
						open:set(nextValue)
					end
					return UI.Sheet(p)
				end)
				if p.placement == "bottom" then
					local body: StackProps = { gap = "xs", shown, require("./sheet_glass_demo")(c) }
					return UI.VStack(body)
				end
				return shown
			end,
		},
		Popover = {
			family = "overlays",
			matrix = false,
			alias = "Popover (Anchor · Content · Root)",
			purpose = "Anchored content that stays attached to its trigger; becomes a sheet on compact touch screens.",
			alternatives = "Callout for teaching; Menu for actions.",
			scenarios = { "overlays" },
			snippet = "UI.Popover { isPresented = open, trigger = button, content = body }",
			base = function(c)
				local open = c.cell("open", false)
				return {
					isPresented = open,
					onPresentedChange = function(v)
						open:set(v)
					end,
					trigger = c.UI.Button { label = "About" },
					content = function(): Instance
						return wrapText(c.UI, "Anchored content with a tail.")
					end,
					maxWidth = 280,
				}
			end,
			axes = {
				axis("edge", { "bottom", "top", "leading", "trailing" }),
				axis("align", { "start", "center", "end" }),
			},
			states = {
				state("Close shown", { closeButton = true }),
				state("Close hidden", { closeButton = false }),
				state("HUD settings (non-modal on touch)", { modal = false, compact = "popover", closeButton = true }),
				state("cancel policy none", { cancelPolicy = "none" }),
				logState("dismiss reported", { "onDismiss" }),
				state("gap 24", { gap = 24 }),
				liveState("bounded height (scrolls)", function(c: Context)
					return {
						maxHeight = 120,
						content = function(): Instance
							return wrapText(c.UI, string.rep("Anchored content with a tail. ", 12))
						end,
					}
				end),
				state("no tail", { tail = false }),
				state("stays a popover on touch", { compact = "popover" }),
				state("sheet title (compact touch)", { title = "About scoring" }),
				state("cross offset 24", { crossOffset = 24 }),
				cellState(
					"rect source",
					"isPresented",
					"open",
					false,
					{ trigger = NONE, source = { rect = { x = 600, y = 300, w = 40, h = 40 } } }
				),
			},
			make = function(UI: FacetControls, p: T.PopoverSpec & { read isPresented: Value<boolean> }): Instance
				if p.trigger == nil then
					local open = p.isPresented
					local body: StackProps = {
						gap = "xs",
						UI.Button {
							label = "Open at a rect",
							onActivate = function()
								open:set(true)
							end,
						},
						UI.Popover(p),
					}
					return UI.VStack(body)
				end
				return UI.Popover(p)
			end,
			demonstrates = { "source" },
		},
	}
	return pages
end
