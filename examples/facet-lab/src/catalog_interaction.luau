--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type Use = T.Use
type ReadOnlyValue<T> = T.ReadOnlyValue<T>
type StackProps = T.StackProps
type TransferLabProps = {
	worldDrag: boolean?,
	transferScale: number?,
	rejectTransfer: boolean?,
	transferScrolled: boolean?,
	touchPickup: ("immediate" | "longPress")?,
	touchDragAxis: ("X" | "XY" | "Y")?,
	statusLabels: boolean?,
	reserveSlots: boolean?,
}
type Row = { id: string, name: string, laps: number }

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local UDim2 = helpers.native.UDim2
	local EMPTY = helpers.EMPTY
	local axis = helpers.axis
	local state = helpers.state
	local liveState = helpers.liveState
	local cellState = helpers.cellState
	local changeState = helpers.changeState
	local DISABLED = helpers.DISABLED
	local pages: { [string]: PageDefinition } = {
		RowActions = {
			family = "collections",
			demonstrates = { "swipeEnabled", "coordinator" },
			cellWidth = 320,
			cellHeight = 150,
			alias = "(Facet-only) swipe actions",
			purpose = "Leading/trailing swipe actions on a row, reachable by pointer, touch, keyboard and gamepad.",
			alternatives = "A trailing More Menu button when there is one secondary action.",
			scenarios = { "row_actions" },
			snippet = 'UI.RowActions { content = row, trailing = { { id = "delete", label = "Delete", role = "destructive", onActivate = del } } }',
			base = function(c)
				return {
					content = function(): Instance
						return c.UI.Button {
							label = "Swipe or focus this row",
							appearance = "utility",
							Size = UDim2.fromScale(1, 1),
						}
					end,
					leading = { { id = "flag", label = "Flag", icon = "flag", onActivate = c.log("flag") } },
					trailing = {
						{
							id = "delete",
							label = "Delete",
							icon = "trash",
							role = "destructive",
							onActivate = c.log("delete"),
						},
					},
					Size = UDim2.new(1, 0, 0, 52),
				}
			end,
			axes = {},
			states = {
				liveState("bottom item actions", function(c: Context)
					local value = c.cell("cardName", "Environments")
					return {
						actionPlacement = "bottom",
						Size = UDim2.new(1, 0, 0, 120),
						content = function(): Instance
							return c.UI.CellEditor {
								editor = "text",
								label = "File name",
								value = value,
								onChange = function(v)
									if type(v) == "string" then
										value:set(v)
									end
								end,
								Size = UDim2.fromScale(1, 1),
							}
						end,
					}
				end),
				cellState("editing", "editing", "editing", true),
				state("no full swipe", { fullSwipe = false }),
				state("full swipe trailing only", { fullSwipe = { leading = false, trailing = true } }),
				state("action width 120", { actionWidth = 120 }),
				changeState("open (controlled)", "onOpenChange", "open", "trailing", "open"),
				cellState("shared coordinator", "coordinator", "coordinator", nil),
				DISABLED,
				state("reduced motion", { reducedMotion = true }),
			},
		},
		ScrollView = {
			family = "layout",
			alias = "ScrollView",
			purpose = "Native scrolling on one or both axes, with gap, padding, align and distribute.",
			alternatives = "VirtualList for large data.",
			scenarios = { "containers" },
			snippet = 'UI.ScrollView { axis = "y", gap = "s", … }',
			base = function(c)
				local rows: Properties = { width = 240, height = 180, gap = "xs" }
				for i = 1, 12 do
					rows[i] = c.UI.Button { label = `Row {i}`, appearance = "utility" }
				end
				return rows
			end,
			axes = { axis("axis", { "y", "x", "xy" }), axis("align", { "start", "center", "end" }) },
			states = {
				state("padding m", { padding = "m" }),
				state("spread (distribute)", { distribute = "spaceBetween" }),
				state("hug, max height 120", { height = "hug", maxHeight = 120 }, false),
			},
		},
		focusRing = {
			host = "TabView",
			family = "navigation",
			alias = "Focus ring",
			purpose = "One theme focus ring replaces the engine selection glow after keyboard or gamepad input. Press Tab here.",
			snippet = "UI.focusRing(playerGui)",
			base = EMPTY,
			make = function(UI: FacetControls): Instance
				return UI.HStack {
					gap = "s",
					UI.Button { label = "First" },
					UI.Button { label = "Second" },
					UI.Button { label = "Third" },
				}
			end,
		},
		focusSection = {
			host = "TabView",
			family = "navigation",
			alias = "Focus section",
			purpose = "Selection entering the sidebar from the detail returns to its last row (TV Left, arrow keys).",
			snippet = "UI.focusSection(sidebar)",
			base = EMPTY,
			axes = { axis("entry", { "restore", "first", "nearest" }) },
			states = {
				state("preferred Row 3", { preferred = "Row 3" }),
				state("takes the selection on appear, gives it back", { focusOnAppear = true, returnFocus = true }),
			},
			make = function(
				UI: FacetControls,
				p: {
					entry: ("first" | "nearest" | "restore")?,
					preferred: string?,
					focusOnAppear: (boolean | string)?,
					returnFocus: boolean?,
				}
			): Instance
				local rows: StackProps = { Name = "Sidebar", gap = "xs", width = 140, align = "stretch" }
				for index = 1, 4 do
					table.insert(
						rows,
						UI.Button { Name = `Row {index}`, label = `Row {index}`, Size = UDim2.new(1, 0, 0, 0) }
					)
				end
				local sidebar = UI.VStack(rows)
				UI.focusSection(sidebar, {
					entry = p.entry,
					preferred = p.preferred,
					focusOnAppear = p.focusOnAppear,
					returnFocus = p.returnFocus,
				})
				return UI.HStack {
					gap = "m",
					sidebar,
					UI.VStack "Detail" {
						gap = "xs",
						UI.Button { label = "Detail one" },
						UI.Button { label = "Detail two" },
					},
				}
			end,
		},
		Toast = {
			family = "overlays",
			matrix = false,
			alias = "Toast · Snackbar",
			purpose = "A transient message. Without an action it is display-only and stacks per edge; with one it docks "
				.. "bottom one at a time, is pad-reachable, pauses on hover and may be bound to isPresented.",
			alternatives = "Notice for persistent status.",
			scenarios = { "notice", "sponsor_toast" },
			snippet = 'UI.Toast { Name = "Saved", message = "Kart sold", action = { label = "Undo", onActivate = undo } }',
			demonstrates = {
				"message",
				"content",
				"icon",
				"action",
				"closeButton",
				"isPresented",
				"onPresentedChange",
				"key",
				"priority",
				"duration",
				"readFloor",
				"reading",
				"position",
				"width",
				"fade",
				"onDismiss",
			},
			base = EMPTY,
			make = function(UI: FacetControls, _: Properties, c: Context): Instance
				local shown = c.Compose.cell<<{ { n: number, spec: T.ToastSpec } }>>({})
				local count, onDismiss = 0, c.log("onDismiss")
				local function add(spec: T.ToastSpec)
					count += 1
					local list = table.clone(shown:peek())
					table.insert(list, { n = count, spec = spec })
					shown:set(list)
				end
				local body: StackProps = {
					gap = "xs",
					UI.Button {
						label = "Toast (top, 3 s)",
						onActivate = function()
							add({ message = `Saved ({count + 1})`, duration = 3, readFloor = 1, onDismiss = onDismiss })
						end,
					},
					UI.Button {
						label = "Priority toast (bottom, hug, fade)",
						onActivate = function()
							add({
								onDismiss = onDismiss,
								message = "Level up",
								priority = 2,
								position = "bottom",
								width = "hug",
								fade = true,
							})
						end,
					},
					UI.Button {
						label = "Toast with an action (Undo)",
						onActivate = function()
							add({
								onDismiss = onDismiss,
								message = `Kart sold ({count + 1})`,
								icon = "checkmark",
								duration = 6,
								action = { label = "Undo", onActivate = c.log("undo") },
							})
						end,
					},
					UI.Button {
						label = "Bound action toast (caller decides)",
						onActivate = function()
							local open = c.Compose.cell(true)
							add({
								onDismiss = onDismiss,
								message = "Offline: times upload when you reconnect",
								isPresented = open,
								onPresentedChange = function(v)
									c.log("onPresentedChange")(v)
									open:set(v)
								end,
								action = { label = "Retry", onActivate = c.log("retry") },
							})
						end,
					},
					UI.Button {
						label = "Keyed toast (replaces)",
						onActivate = function()
							add({
								onDismiss = onDismiss,
								key = "sync",
								content = function(): Instance
									return UI.Text { text = `Syncing… ({count + 1})` }
								end,
							})
						end,
					},
					c.Compose.keyed({
						from = shown,
						key = function(entry: { n: number, spec: T.ToastSpec }, _index: number): number
							return entry.n
						end,
						render = function(entry: ReadOnlyValue<{ n: number, spec: T.ToastSpec }>): GuiObject
							return UI.Toast(entry:peek().spec)
						end,
					}),
					require("./toast_host_demo")(c),
				}
				return UI.VStack(body)
			end,
		},
		draggable = {
			host = "Button",
			family = "collections",
			alias = "Drag source",
			purpose = "Makes any node a drag source: pointer travel, the touch long press, or A / Return on a selected source.",
			alternatives = "Table and list reorder for rows.",
			snippet = 'UI.draggable(card, { payload = "card" })',
			demonstrates = {
				"payload",
				"world",
				"enabled",
				"armOnTap",
				"touchPickup",
				"touchDragAxis",
				"hitArea",
				"returnTravel",
				"operations",
				"valid",
				"onStart",
				"onEnd",
			},
			axes = {
				axis("transferScale", { 1, 0.75, 1.25 }),
				axis("rejectTransfer", { false, true }),
				axis("transferScrolled", { false, true }),
				axis("reserveSlots", { false, true }),
			},
			states = {
				state("world tile placement", { worldDrag = true }),
				state("without status labels", { statusLabels = false }),
				state("horizontal touch pickup", { touchPickup = "immediate", touchDragAxis = "X" }),
			},
			base = function()
				return { touchPickup = "longPress", touchDragAxis = "XY" }
			end,
			make = function(UI: FacetControls, p: TransferLabProps, c: Context): Instance
				if p.worldDrag then
					return require("./world_drag_demo")(c)
				end
				return require("./container_transfer_demo")(UI, c.Host, c.Compose, c.types, {
					scale = p.transferScale,
					reject = p.rejectTransfer,
					scrolled = p.transferScrolled,
					touchPickup = p.touchPickup,
					touchDragAxis = p.touchDragAxis,
					statusLabels = p.statusLabels,
					reserveSlots = p.reserveSlots,
				})
			end,
		},
		provide = {
			host = "Button",
			family = "actions",
			alias = "Inherited controls",
			purpose = "Use the configured controls inside a portable component.",
			snippet = "UI.provide(Component)",
			axes = {},
			states = {},
			make = function(UI: FacetControls, _p: Properties, c: Context): Instance
				return UI.provide(function()
					return c.Facet.controls(c.app.runtime).Button { label = "Continue", onActivate = c.log("activate") }
				end)
			end,
		},
		commandScope = {
			host = "Frame",
			family = "actions",
			alias = "Board typing scope",
			purpose = "Type one matching rack letter at a focused board cell. Text entry owns keys while chat edits.",
			alternatives = "Button shortcuts for one action; collection focus for a list.",
			demonstrates = { "targets", "commands", "enabled" },
			snippet = "local scope = UI.commandScope(board, { targets = targets, commands = commands })",
			axes = { axis("typingEnabled", { true, false }) },
			states = {
				state("two matching A tiles", {}),
				state("chat takes keys", {}),
				state("commands disabled", { typingEnabled = false }),
			},
			base = function()
				return { typingEnabled = true }
			end,
			make = function(UI: FacetControls, p: { typingEnabled: boolean? }, c: Context): Instance
				return require("./container_transfer_demo")(UI, c.Host, c.Compose, c.types, {
					commandTyping = true,
					typingEnabled = p.typingEnabled,
					duplicateLetters = true,
					reserveSlots = true,
					touchPickup = "immediate",
				})
			end,
		},
		dropTarget = {
			host = "Button",
			family = "collections",
			alias = "Drop target",
			purpose = "Accepts a dragged payload; accepts() gives the legality and a reason, onReject reports a refusal.",
			alternatives = "Table and list reorder for rows.",
			snippet = "UI.dropTarget(slot, { onDrop = place, accepts = legal })",
			demonstrates = {
				"onDrop",
				"travel",
				"landing",
				"worldPlacement",
				"placement",
				"accepts",
				"onReject",
				"onEnter",
				"onLeave",
				"focusTarget",
				"label",
				"onUpdate",
				"operation",
				"passThrough",
			},
			base = EMPTY,
			make = function(UI: FacetControls, _: Properties, c: Context): Instance
				local card, open, full =
					UI.Button { label = "Card" }, UI.Button { label = "Open slot" }, UI.Button { label = "Full slot" }
				UI.draggable(card, { payload = "card" })
				UI.dropTarget(open, {
					travel = true,
					landing = function()
						return {
							x = open.AbsolutePosition.X,
							y = open.AbsolutePosition.Y,
							w = open.AbsoluteSize.X,
							h = open.AbsoluteSize.Y,
						}
					end,
					label = "Open slot",
					focusTarget = open,
					operation = "move",
					passThrough = function(payload)
						return payload == "decoration"
					end,
					onUpdate = c.log("onUpdate"),
					onDrop = c.log("onDrop"),
					onEnter = c.log("onEnter"),
					onLeave = c.log("onLeave"),
				})
				UI.dropTarget(full, {
					accepts = function()
						return false, "FULL"
					end,
					onDrop = c.log("onDrop"),
					onReject = c.log("onReject"),
				})
				return UI.HStack { gap = "l", card, open, full }
			end,
		},
	}
	return pages
end
