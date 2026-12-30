--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type EditableRadialItem = T.RadialItem & { labelStyle: ("icon" | "text")? }
type RadialLabProps = T.RadialMenuSpec & { labelStyle: ("icon" | "text")?, items: { EditableRadialItem } }

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local workspace = helpers.native.workspace
	local NONE = helpers.NONE
	local DEFAULT = helpers.DEFAULT
	local ART = helpers.ART
	local LONG = helpers.LONG
	local axis = helpers.axis
	local state = helpers.state
	local liveState = helpers.liveState
	local cellState = helpers.cellState
	local logState = helpers.logState
	local items = helpers.items
	local fixed = helpers.fixed
	local merged = helpers.merged
	local menuItems = helpers.menuItems
	local SIZES = helpers.SIZES
	local CORNERS = helpers.CORNERS
	local DISABLED = helpers.DISABLED
	local nativeGlyph = helpers.nativeGlyph
	local hintPages = helpers.hintPages
	local pages: { [string]: PageDefinition } = {
		Button = {
			family = "actions",
			alias = "Button · IconButton · Link · ButtonGroup",
			purpose = "Starts an action; appearance sets emphasis, role carries meaning.",
			alternatives = "Toggle for an on/off setting; Picker for choosing one value; Menu for many actions.",
			scenarios = { "action_controls", "shortcut_hint" },
			snippet = 'UI.Button { label = "Save", appearance = "emphasis", onActivate = save }',
			base = function(c)
				return { label = "Button", onActivate = c.log("onActivate") }
			end,
			axes = {
				axis("appearance", { "standard", "emphasis", "soft", "utility", "link", "inverse" }),
				SIZES,
				CORNERS,
				axis("role", { "default", "destructive", "cancel", "onIndicator" }),
				axis("shape", { DEFAULT, "rect", "circle" }, nil, nil, { circle = { icon = "settings" } }),
			},
			states = {
				state("grows in its row", { grow = 1 }),
				liveState("native glyph", nativeGlyph),
				state("circle with caption", { shape = "circle", icon = "settings", caption = "Settings" }),
				liveState("shortcut hint", hintPages.buttonHint),
				liveState("circle with shortcut hint", hintPages.circleHint),
				state("discloses a truncated label", merged(fixed(120, 44), { label = LONG, disclose = true })),
				state("fixed 140×64", fixed(140, 64)),
				liveState("reactive width (tap to change)", function(c: Context)
					return require("./button_width_demo")(c, false)
				end),
				liveState("reactive width with subtitle", function(c: Context)
					return require("./button_width_demo")(c, true)
				end),
				state("compact label (short room)", merged(fixed(110, 44), { label = LONG, compactLabel = "Save" })),
				state("image button", { image = ART, subtitle = "12 playing", imageAspectRatio = 16 / 9 }),
				state("image, crop framing", { image = ART, imageFraming = "crop", imageAspectRatio = 1 }),
				state(
					"settings row",
					{ row = { description = "Shown in the garage", icon = "settings", value = "On" } }
				),
				state("hint line", { hint = "Saves your setup" }),
				state("thumb target (touch)", { label = "DRIFT", target = "thumb" }),
				liveState("inline target (touch)", function(c: Context)
					return merged(
						merged(
							fixed(24, 44),
							{ label = "", target = "inline", controlSize = "xsmall", name = "Page one" }
						),
						nativeGlyph(c)
					)
				end),
				state(
					"subtitle in a fixed 117 width (wraps)",
					merged(fixed(117), { label = "Boost Board", subtitle = "HELP · 2 energy", icon = "settings" })
				),
				state("pop on press", { pop = true }),
				state("cooldown (3 of 8 left)", { cooldown = { remaining = 3, total = 8 } }),
				state("cooldown with 2 charges", { cooldown = { remaining = 3, total = 8 }, charges = 2 }),
				state(
					"icon cooldown (3 of 8 left)",
					{ icon = "settings", shape = "circle", name = "Settings", cooldown = { remaining = 3, total = 8 } }
				),
				state("icon cooldown with 2 charges", {
					icon = "settings",
					shape = "circle",
					name = "Settings",
					cooldown = { remaining = 6, total = 8 },
					charges = 2,
				}),
				state("haptic", { haptic = true }),
				state("hold repeats", { repeatDelay = 0.4, repeatInterval = 0.1 }),
				state("shortcut S", { shortcut = { keyCode = "S" } }),
				state("dialog default (Return)", { dialogAction = "default" }),
				state("help plate", { help = "Saves your setup" }),
				state("help: title, shortcut, top edge", {
					help = {
						title = "Save",
						body = "Saves your setup",
						shortcut = { { "Ctrl", "S" } },
						edge = "top",
						align = "start",
					},
				}),
				logState("pointer reported", { "onPointerDown", "onPointerUp", "onPointerCancel" }),
				state("label text size", { textSize = "label" }),
				liveState("reactive numeric text size", function(c: Context)
					local size = c.cell("buttonTextSize", 16)
					return {
						label = "Change text size",
						textSize = size,
						onActivate = function()
							size:set(if size:peek() == 16 then 24 else 16)
						end,
					}
				end),
				state("named icon (circle)", { icon = "settings", shape = "circle", name = "Settings" }),
				DISABLED,
				state("disabled (alias)", { disabled = true }),
				state("selected", { selected = true }),
				state("busy", { busy = true }),
				state("icon", { icon = "settings" }),
				state("trailing icon", { trailingIcon = "chevron.trailing" }),
				state("underline always", { appearance = "link", underline = "always" }),
				state("underline on hover", { appearance = "link", underline = "hover" }),
				state("long text", { label = LONG }),
			},
			valid = function(p: Properties)
				local forms = (if p.image then 1 else 0) + (if p.row then 1 else 0)
				return not (p.shape == "circle" and (p.icon == nil or p.trailingIcon ~= nil or forms > 0))
					and not (p.underline ~= nil and (p.icon or p.image or p.row or p.shape == "circle" or p.compactLabel))
					and forms <= 1
					and not (forms == 1 and (p.icon ~= nil or p.trailingIcon ~= nil or p.compactLabel ~= nil))
			end,
		},
		SplitButton = {
			family = "actions",
			alias = "Button + Menu (composed)",
			purpose = "A primary action beside a menu of related alternatives.",
			alternatives = "Button when there is one action; Menu when no action is primary.",
			scenarios = { "action_controls", "menu" },
			snippet = 'UI.SplitButton { label = "Start", onActivate = start, items = { … } }',
			base = function(c)
				return { label = "Start race", onActivate = c.log("onActivate"), items = menuItems(c) }
			end,
			axes = {},
			states = {
				state("menu label", { menuLabel = "More start options" }),
				state("shortcut R", { shortcut = { keyCode = "R" } }),
				DISABLED,
				state("busy", { busy = true }),
				state("long text", { label = LONG }),
			},
		},
		Menu = {
			family = "actions",
			matrix = false,
			alias = "Menu · Dropdown menu",
			purpose = "Actions from a trigger, with icons, roles, sections, shortcuts, badges and submenus.",
			alternatives = "Picker (menu) to choose a value; RadialMenu for quick gamepad actions.",
			scenarios = { "menu" },
			snippet = 'UI.Menu { label = "More", items = { { id = "edit", label = "Edit", onSelect = edit } } }',
			base = function(c)
				return { label = "Actions", items = menuItems(c) }
			end,
			axes = {
				axis("edge", { "bottom", "top", "leading", "trailing" }, false),
				axis("align", { "start", "center", "end" }, false),
				axis("presentation", { "automatic", "menu", "sheet" }, false),
			},
			states = {
				state("Close shown", { closeButton = true }),
				state("Close hidden", { closeButton = false }),
				liveState("diagnostics controls", function(c: Context)
					local controls: { diagnostics: (() -> { string })? } = {}
					return {
						controls = controls,
						onOpen = function()
							if controls.diagnostics then
								c.log("diagnostics")(table.concat(controls.diagnostics(), "; "))
							end
						end,
					}
				end),
				liveState("custom trigger", function(c: Context)
					return { label = NONE, trigger = c.UI.Button { label = "More", icon = "more", shape = "circle" } }
				end),
				state("disclosure chevron", { disclosure = true }),
				state("opens on activate + secondary only", { triggers = { "activate", "secondary" } }),
				state("sheet back label", { presentation = "sheet", backLabel = "Previous" }),
				logState("open / close reported", { "onOpen", "onClose" }),
				cellState("controlled open", "isPresented", "menuOpen", false),
				DISABLED,
				liveState("avatar, badge, meta, sections, disabled row", function(c: Context)
					return {
						items = items {
							{
								id = "ada",
								label = "Ada Quill",
								avatar = { name = "Ada Quill" },
								onSelect = c.log("ada"),
							},
							{ id = "d1", divider = true },
							{ id = "inbox", label = "Inbox", icon = "flag", badge = 3, onSelect = c.log("inbox") },
							{
								id = "size",
								label = "Garage",
								meta = "12 cars",
								description = "Your saved builds",
								onSelect = c.log("garage"),
							},
							{
								id = "rename",
								label = "Rename",
								sectionTitle = "Edit",
								icon = "edit",
								onSelect = c.log("rename"),
							},
							{
								id = "locked",
								label = "Locked item",
								icon = "settings",
								enabled = false,
								onSelect = c.log("locked"),
							},
						},
					}
				end),
				liveState("checked + selected items", function(c: Context)
					local mode = c.cell("menuMode", "rally")
					return {
						items = items {
							{ id = "grid", label = "Show grid", checked = c.cell("menuGrid", true) },
							{ id = "d1", divider = true },
							{ id = "road", label = "Road", selected = mode, value = "road" },
							{ id = "rally", label = "Rally", selected = mode, value = "rally" },
						},
					}
				end),
				state("width 320", { width = 320 }),
				state("maxHeight 140", { maxHeight = 140 }),
				cellState("searchable", "query", "menuQuery", ""),
				liveState("submenu + shortcuts", function(c: Context)
					return {
						items = items {
							{ id = "copy", label = "Copy", shortcutLabel = "Ctrl+C", onSelect = c.log("copy") },
							{ id = "paste", label = "Paste", shortcutLabel = "Ctrl+V", onSelect = c.log("paste") },
							{ id = "share", label = "Share", children = menuItems(c) },
						},
					}
				end),
			},
		},
		RadialMenu = {
			family = "actions",
			matrix = false,
			alias = "(Facet-only)",
			purpose = "Quick actions for sticks and touch, opened from a launcher or world anchor.",
			alternatives = "Menu for long or text-heavy lists.",
			scenarios = { "radial_menu" },
			cellWidth = 240,
			cellHeight = 480,
			snippet = 'UI.RadialMenu { label = "Quick actions", items = { … } }',
			base = function(c)
				local list: Properties = {}
				for _, name in { "settings", "edit", "flag", "trash", "person", "calendar" } do
					list[#list + 1] = { id = name, label = name, icon = name, onSelect = c.log(`onSelect {name}`) }
				end
				list[1] = {
					id = "settings",
					label = "settings",
					icon = "settings",
					children = items {
						{ id = "sound", label = "Sound", icon = "edit", onSelect = c.log("onSelect sound") },
						{ id = "video", label = "Video", icon = "flag", onSelect = c.log("onSelect video") },
						{ id = "input", label = "Input", icon = "person", onSelect = c.log("onSelect input") },
					},
				}
				return { label = "Quick actions", icon = "menu", items = list, launcher = true }
			end,
			make = function(UI: FacetControls, p: RadialLabProps): Instance
				local style = p.labelStyle
				p.labelStyle = nil
				if style ~= nil then
					local list: { EditableRadialItem } = {}
					for _, item in p.items do
						local copy = table.clone(item)
						copy.labelStyle = style
						table.insert(list, copy)
					end
					p.items = list
				end
				local radial: T.RadialMenuBuilder = UI.RadialMenu
				return radial<<string>>(p)
			end,
			demonstrates = { "labelStyle" },
			axes = {
				axis("preset", { "donut", "top-left", "top-right", "bottom-left", "bottom-right" }, false),
				axis("appearance", { "wedges", "buttons" }, false),
				axis("distribution", { "even", "compass" }, false, nil, {
					compass = function(c)
						local list: Properties = {}
						local names = { "settings", "edit", "flag", "trash", "person", "calendar" }
						for i, slot in { "N", "E", "S", "W", "NE", "SW" } do
							list[i] = {
								id = names[i],
								label = names[i],
								icon = names[i],
								slot = slot,
								onSelect = c.log(`onSelect {names[i]}`),
							}
						end
						return { items = list }
					end,
				}),
				axis("center", { "back", "root", "close", "content", "empty" }, false),
				axis("ringWidth", { DEFAULT, "narrow", "regular", "wide" }, false),
				axis("contentFit", { "radial", "both", "angular", "none" }, false),
				axis("buttonSurface", { DEFAULT, "native", "none" }, false),
				axis("labelStyle", { DEFAULT, "text", "icon" }, false),
				axis("navigation", { "replace", "expand" }, false),
				axis("expansion", { "fan", "ring" }, false),
				axis("completion", { "close", "stay", "root", "back" }, false),
				axis("gestureSelection", { "bounded", "direction" }, false),
				axis("scrim", { "dark", "light", "none" }, false),
				axis("follow", { "idle", "always", "fixed" }, false),
			},
			valid = function(p: Properties)
				return not (p.distribution == "compass" and p.preset ~= nil and p.preset ~= "donut")
					and not (p.buttonSurface ~= nil and p.appearance ~= "buttons")
					and not (p.center == "content" and p.centerContent == nil)
			end,
			states = {
				DISABLED,
				liveState("list form (crowded ring)", function(c: Context)
					local list: Properties = {}
					for i = 1, 20 do
						list[i] = { id = `emote{i}`, label = `Emote {i}`, onSelect = c.log(`onSelect emote{i}`) }
					end
					return { items = list }
				end),
				state("centre label", { centerLabel = "Pick one" }),
				liveState("centre content", function(c: Context)
					return {
						center = "content",
						centerContent = c.UI.Label { title = "Kart", icon = "person", presentation = "iconOnly" },
					}
				end),
				state("centre passes presses through", { centerPassThrough = true }),
				state(
					"captions below the buttons",
					{ appearance = "buttons", captions = true, captionPlacement = "below" },
					false
				),
				state("icon size 32", { iconSize = 32 }),
				state("clearance 40", { clearance = 40 }),
				state("no motion", { transition = false }),
				cellState("no launcher (controlled)", "isPresented", "radialOpen", true, { launcher = false }),
				logState("open / close reported", { "onOpen", "onClose" }),
				liveState("hold action (InputAction)", function(c: Context)
					local action = c.Host.InputAction { Name = "LabRadialHold" }
					c.Host.InputContext { Name = "LabRadialContext", Parent = workspace, action }
					return { holdAction = action }
				end),
				state("anchored at a point", { anchor = { x = 400, y = 300, visible = true } }),
				state("skinned slots", { skin = { item = { default = ART }, center = { default = ART } } }),
			},
		},
		ShortcutHint = hintPages.ShortcutHint,
		ButtonGuide = hintPages.ButtonGuide,
	}
	return pages
end
