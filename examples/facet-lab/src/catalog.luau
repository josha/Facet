--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type Builder = T.Builder
export type Source = T.Source
export type Axis = T.Axis
export type State = T.State
export type Make = T.Make
export type Valid = T.Valid
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type Use = T.Use
type ReadOnlyValue<T> = T.ReadOnlyValue<T>
type Value<T> = T.Value<T>
type StackProps = T.StackProps
type SheetDetent = T.SheetDetent
type EditableRadialItem = T.RadialItem & { labelStyle: ("icon" | "text")? }
type RadialLabProps = T.RadialMenuSpec & { labelStyle: ("icon" | "text")?, items: { EditableRadialItem } }
type ControlStateProps = { controlSize: T.ControlSize?, enabled: boolean? }
type Presented = { isPresented: T.BooleanCell, onPresentedChange: (boolean) -> () }
type AlertLabProps = T.NamedAlertSpec & {
	form: string?,
	item: Value<{ name: string }?>?,
	title: ((data: { name: string }) -> string)?,
	isPresented: T.BooleanCell?,
	presenting: { name: string }?,
}
type DisclosureLabProps = T.DisclosureGroupSpec & {
	singleOpen: boolean?,
	label: string,
	expanded: T.BooleanCell?,
	onToggle: ((boolean) -> ())?,
}
type CardLabProps = T.CardSpec & {
	row: boolean?,
	title: string,
	onActivate: ((...unknown) -> ())?,
	primaryAction: { label: string, onActivate: (...unknown) -> () }?,
}
type PickerValidity = {
	style: string?,
	appearance: string?,
	iconOnly: boolean?,
	options: { { icon: string? } }?,
	maxHeight: number?,
	required: boolean?,
	indicatorPosition: string?,
	valueAlignment: string?,
}
type FieldGroupProps = {
	layout: ("column" | "wrap")?,
	controlSize: T.ControlSize?,
	indicatorPosition: ("leading" | "trailing")?,
	hints: boolean?,
	enabled: boolean?,
}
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

local catalog = {}
local empty: Properties = {}
catalog.NONE = table.freeze(empty)
local NONE = catalog.NONE
catalog.DEFAULT = "(default)"
local DEFAULT = catalog.DEFAULT
local ART = "rbxassetid://75342910516929"
local LONG = "A deliberately long label that has to wrap or truncate honestly in every theme"
local VIRTUAL_DEMOS =
	{ "selectionFrom", "selectionIndicator", "rowActions", "minColumnWidth", "minColumns", "slots", "slotControls" }
local ROWS: { Row } = {
	{ id = "1", name = "Coastal Circuit", laps = 3 },
	{ id = "2", name = "Canyon Run", laps = 5 },
	{ id = "3", name = "City Loop", laps = 4 },
	{ id = "4", name = "Glacier Pass", laps = 2 },
	{ id = "5", name = "Harbour Sprint", laps = 6 },
	{ id = "6", name = "Desert Dunes", laps = 3 },
}

local function EMPTY(): Properties
	return {}
end
local function axis(
	key: string,
	values: { unknown },
	matrix: boolean?,
	props: Source?,
	implies: { [string]: Source }?
): Axis
	return { key = key, values = values, matrix = matrix, props = props, implies = implies }
end
local function state(
	name: string,
	props: Properties,
	across: (string | boolean)?,
	cw: number?,
	ch: number?,
	matrixOnly: boolean?
): State
	return { name = name, props = props, across = across, cellWidth = cw, cellHeight = ch, matrixOnly = matrixOnly }
end
local function liveState(name: string, fn: Builder, across: (string | boolean)?, cw: number?, ch: number?): State
	return { name = name, props = fn, across = across, cellWidth = cw, cellHeight = ch }
end
local function cellState(
	name: string,
	prop: string,
	key: string,
	init: unknown,
	extra: Properties?,
	across: (string | boolean)?
): State
	return liveState(name, function(c)
		local out: Properties = if extra then table.clone(extra) else {}
		out[prop] = c.cell(key, init)
		return out
	end, across)
end
local function logState(name: string, events: { string }, extra: Properties?): State
	return liveState(name, function(c)
		local out: Properties = if extra then table.clone(extra) else {}
		for _, event in events do
			out[event] = c.log(event)
		end
		return out
	end)
end
local function changeState(
	name: string,
	cb: string,
	key: string,
	init: unknown,
	prop: string?,
	extra: Properties?
): State
	return liveState(name, function(c)
		local cell = c.cell(key, init)
		local out: Properties = if extra then table.clone(extra) else {}
		if prop then
			out[prop] = cell
		end
		out[cb] = function(v: unknown)
			cell:set(v)
			c.log(cb)(v)
		end
		return out
	end)
end
local function items(list: { Properties }): { Properties }
	return list
end
local function fixed(w: number, h: number?): Properties
	return {
		Size = UDim2.fromOffset(w, h or 0),
		AutomaticSize = if h then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
	}
end
local function merged(a: Properties, b: Properties): Properties
	local out = table.clone(a)
	for k, v in b do
		out[k] = v
	end
	return out
end
local function plate(c: Context, tag: string, w: number, h: number): Frame
	local node = c.Host.Frame { Size = UDim2.fromOffset(w, h), BorderSizePixel = 0 }
	node:AddTag(tag)
	return node
end
local function wrapText(
	UI: FacetControls,
	text: string,
	role: T.TextRole?,
	rich: boolean?,
	textAlign: ("start" | "center")?
): GuiObject
	return UI.Text {
		text = text,
		role = role,
		textAlign = textAlign,
		rich = rich,
		wrap = true,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}
end
local function stackDemo(c: Context, props: Properties): Properties
	props.gap, props.padding = props.gap or "s", props.padding or "s"
	for _, size in { { 40, 24 }, { 72, 48 }, { 56, 32 } } do
		props[#props + 1] = plate(c, "facet-control", size[1], size[2])
	end
	props.ref = function(node: Instance)
		node:AddTag("facet-panel")
	end
	return props
end
local function menuItems(c: Context): { Properties }
	return {
		{ id = "edit", label = "Edit", icon = "edit", onSelect = c.log("onSelect edit") },
		{ id = "flag", label = "Report", icon = "flag", onSelect = c.log("onSelect flag") },
		{ id = "d1", divider = true },
		{ id = "delete", label = "Delete", icon = "trash", role = "destructive", onSelect = c.log("onSelect delete") },
	}
end
local function trigger(c: Context, label: string, overlay: (T.BooleanCell) -> Instance): Instance
	local open = c.cell("open", false)
	local body: StackProps = {
		gap = "xs",
		c.UI.Button {
			label = label,
			onActivate = function()
				open:set(true)
			end,
		},
		overlay(open),
	}
	return c.UI.VStack(body)
end
local function presentedState(cellName: string): State
	return liveState("presented by the caller", function(c: Context)
		local open = c.cell(cellName, false)
		return {
			isPresented = open,
			onPresentedChange = function(v)
				open:set(v)
			end,
			onDismiss = c.log("onDismiss"),
		}
	end)
end
local function sharedResourceState(extra: Properties?): State
	return liveState("shared resource", function(c: Context)
		local out: Properties = if extra then table.clone(extra) else {}
		out.resource = c.Compose.createSharedResource(function()
			return { value = c.Compose.cell(ART), state = c.Compose.cell("ready") }, nil
		end)
		return out
	end)
end
local function reorderRows(c: Context, rows: Value<{ Row }>)
	return function(keys: { string }, slot: number)
		local remaining: { Row }, moved: { Row } = {}, {}
		for _, row in rows:peek() do
			table.insert(if table.find(keys, row.id) then moved else remaining, row)
		end
		for index, row in moved do
			table.insert(remaining, slot + index, row)
		end
		rows:set(remaining)
		c.log("onReorder")(keys, slot)
	end
end
local function deleteRows(c: Context, rows: Value<{ Row }>)
	return function(keys: { string })
		local gone: { [string]: boolean }, kept: { Row } = {}, {}
		for _, key in keys do
			gone[key] = true
		end
		for _, r in rows:peek() do
			if not gone[r.id] then
				table.insert(kept, r)
			end
		end
		rows:set(kept)
		c.log("onDelete")()
	end
end
local function transferState(c: Context): Properties
	return require("./collection_transfer_state")(c, ROWS)
end
local function rowDropState(c: Context): Properties
	local rows: Value<{ Row }> = c.cell("lapCopies", ROWS)
	local function rowLabel(item: Row): string
		return `{item.name} · {item.laps} laps`
	end
	return {
		from = rows,
		rowLabel = rowLabel,
		render = function(current: ReadOnlyValue<Row>)
			return c.UI.Text {
				text = function(use: Use)
					return rowLabel(use(current))
				end,
				Size = UDim2.fromScale(1, 1),
				wrap = true,
			}
		end,
		drag = function(list: { Row })
			return { payload = { route = list[1] }, operations = { "apply" } }
		end,
		rowDrop = function(current: ReadOnlyValue<Row>, key: string)
			return {
				label = function(use: Use)
					return use(current).name
				end,
				operation = "apply",
				accepts = function(payload)
					return type(payload) == "table" and payload.route ~= nil and payload.route.id ~= key
				end,
				onDrop = function(payload)
					local nextRows = table.clone(rows:peek())
					for index, item in nextRows do
						if item.id == key then
							nextRows[index] = { id = key, name = item.name, laps = payload.route.laps }
						end
					end
					rows:set(nextRows)
					c.log("copiedLaps")(key, payload.route.laps)
					return true
				end,
			}
		end,
	}
end
local function emptyStatus(c: Context)
	return c.cell("status", {
		mode = "windowed",
		direction = "vertical",
		total = 0,
		retained = 0,
		first = 0,
		last = 0,
		firstRow = 0,
		lastRow = 0,
		rowCount = 0,
		extent = 0,
		following = false,
		measured = 0,
	})
end
local function fieldGroup(
	UI: FacetControls,
	p: FieldGroupProps,
	c: Context,
	presentation: "checkbox" | "switch"
): Instance
	local group: StackProps =
		{ width = "fill", gap = if p.layout == "wrap" then "s" else "xs", wrap = p.layout == "wrap" }
	for i, label in { "Tire wear", "Fuel use", "Damage" } do
		local spec: T.ToggleCellProps = {
			label = label,
			presentation = presentation,
			value = c.cell(`{presentation}{i}`, i == 1),
			controlSize = p.controlSize,
			indicatorPosition = p.indicatorPosition,
			hint = if p.hints then "Shown in the pit panel" else nil,
			enabled = p.enabled,
			Size = if p.layout == "wrap" then nil else UDim2.fromScale(1, 0),
		}
		group[#group + 1] = UI.Toggle(spec)
	end
	return UI.VStack {
		width = 260,
		gap = "xs",
		UI.Text { text = "Show in race", textRole = "label", role = "secondary" },
		if p.layout == "wrap" then UI.HStack(group) else UI.VStack(group),
	}
end
local function renderSlider(UI: FacetControls, p: T.SliderProps): Frame
	return if p.range == true then UI.Slider(p) elseif p.onChange then UI.Slider(p) else UI.Slider(p)
end

catalog.FAMILIES = table.freeze({
	{ id = "actions", label = "Actions" },
	{ id = "inputs", label = "Inputs" },
	{ id = "selection", label = "Selection" },
	{ id = "status", label = "Status & identity" },
	{ id = "overlays", label = "Overlays" },
	{ id = "navigation", label = "Navigation" },
	{ id = "collections", label = "Collections" },
	{ id = "layout", label = "Layout & primitives" },
	{ id = "facet", label = "Facet capabilities" },
})

local SIZES = axis("controlSize", { DEFAULT, "xsmall", "compact", "regular", "large" })
local CORNERS = axis("corners", { DEFAULT, "pill", "square" })
local FIELD_APPEARANCE = axis("appearance", { "standard", "contrast", "utility" })
local DISABLED = state("disabled", { enabled = false })
local ALIGN = axis("align", { "start", "center", "end", "stretch" })
local DISTRIBUTE = axis("distribute", { "start", "center", "end", "spaceBetween", "spaceAround", "spaceEvenly" })
local GAP = axis("gap", { "xs", "s", "m", "l", "xl" })

local nativeGlyph = require("./native_glyph")
local splitBack = require("./split_back_demo")
local panes = require("./split_panes")
local hintPages = require("./hint_pages")({ sizes = SIZES, none = NONE, state = state, liveState = liveState })
local strips = require("./strip_overflow")(NONE)

local PAGE_DATA: { [string]: PageDefinition } = {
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
			state("settings row", { row = { description = "Shown in the garage", icon = "settings", value = "On" } }),
			state("hint line", { hint = "Saves your setup" }),
			state("thumb target (touch)", { label = "DRIFT", target = "thumb" }),
			liveState("inline target (touch)", function(c: Context)
				return merged(
					merged(fixed(24, 44), { label = "", target = "inline", controlSize = "xsmall", name = "Page one" }),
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
						{ id = "ada", label = "Ada Quill", avatar = { name = "Ada Quill" }, onSelect = c.log("ada") },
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
				c.Host.InputContext { Name = "LabRadialContext", Parent = workspace :: Instance, action }
				return { holdAction = action }
			end),
			state("anchored at a point", { anchor = { x = 400, y = 300, visible = true } }),
			state("skinned slots", { skin = { item = { default = ART }, center = { default = ART } } }),
		},
	},
	ShortcutHint = hintPages.ShortcutHint,
	ButtonGuide = hintPages.ButtonGuide,
	TextInput = {
		family = "inputs",
		valid = function(p: Properties)
			local presentation = p.presentation
			return not (presentation == "number" and p.multiline)
				and not (presentation == "search" and p.leading ~= nil)
				and not (p.visibleLines ~= nil and not p.multiline)
				and not ((p.stepButtons or p.prefix or p.scrub) and presentation ~= "number")
		end,
		cellWidth = 200,
		alias = "TextInput · TextArea · SearchInput · InputLabel",
		purpose = "Edits text with a label, hint, error, leading/trailing content and a clear button.",
		alternatives = "NumberInput for numbers; ComboBox to pick-or-type; Picker for a closed list.",
		scenarios = { "text_controls" },
		snippet = 'UI.TextInput { label = "Name", value = name, placeholder = "Your name" }',
		base = function(c)
			return {
				label = "Label",
				value = c.cell("value", "Value"),
				placeholder = "Placeholder",
				Size = UDim2.fromScale(1, 0),
			}
		end,
		axes = {
			FIELD_APPEARANCE,
			SIZES,
			CORNERS,
			axis("presentation", { "plain", "search", "number" }, nil, nil, {
				number = function(c)
					return { value = c.cell("draft", "42"), numericValue = c.cell("number", 42) }
				end,
			}),
		},
		states = {
			state("min height 64", { minHeight = 64 }),
			DISABLED,
			state("disabled (alias)", { disabled = true }),
			state("read only", { readOnly = true }),
			state("error", { errorText = "That name is taken" }),
			cellState("invalid (readable)", "invalid", "invalid", true),
			state("hint + required", { hint = "Shown to other players", requiredMark = "required" }),
			state("optional mark", { requiredMark = "optional" }),
			cellState("empty", "value", "empty", ""),
			state("clear button", { clearButton = true }),
			state("clear while editing", { clearButton = true, clearButtonMode = "whileEditing" }),
			liveState("leading + trailing", function(c: Context)
				return {
					leading = c.UI.Label { title = "Name", icon = "person", presentation = "iconOnly" },
					trailing = c.UI.Text { text = "kg", role = "secondary" },
				}
			end),
			state("select all on focus", { selectOnFocus = "all" }),
			state("max 10 characters", { maxLength = 10 }),
			state("validate: letters only", {
				validate = function(text)
					return if string.find(text, "%d") then nil else text
				end,
			}),
			logState("change, commit, cancel reported", { "onChange", "onCommit", "onCancel" }),
			state("multiline, 3 lines", { multiline = true, visibleLines = 3 }),
			liveState("number bounds + format", function(c: Context)
				return {
					presentation = "number",
					value = c.cell("bounded", "5"),
					numericValue = c.cell("boundedNumber", 5),
					min = 0,
					max = 10,
					format = function(n)
						return string.format("%.1f", n)
					end,
					parse = tonumber,
				}
			end),
			cellState("long text", "value", "long", LONG, { label = LONG }),
		},
	},
	NumberInput = {
		family = "inputs",
		cellWidth = 200,
		alias = "NumberInput",
		purpose = "Edits a number with bounds, step buttons, prefix/suffix and scrub.",
		alternatives = "Stepper for small integer ranges; Slider for approximate values.",
		scenarios = { "text_controls" },
		snippet = "UI.NumberInput { value = draft, numericValue = speed, min = 0, max = 300, step = 5 }",
		base = function(c)
			return {
				label = "Speed",
				value = c.cell("draft", "120"),
				numericValue = c.cell("number", 120),
				min = 0,
				max = 300,
				step = 5,
				Size = UDim2.fromScale(1, 0),
			}
		end,
		axes = { FIELD_APPEARANCE, SIZES },
		states = {
			state("min height 64", { minHeight = 64 }),
			DISABLED,
			state("step buttons", { stepButtons = true }),
			state("prefix/suffix", { prefix = "$", suffix = "km/h" }),
			state("error", { errorText = "Out of range" }),
			state("scrub (drag)", { scrub = true }),
			state("precision 2", { precision = 2, step = 0.25 }),
			liveState("arithmetic parse (Facet.recipes)", function(c: Context)
				return { parse = c.Facet.recipes.arithmetic.parse, hint = "Try 2*60+5" }
			end),
			logState("commit reported", { "onCommit" }),
			state("select all on focus", { selectOnFocus = "all" }),
		},
	},
	ComboBox = {
		family = "inputs",
		cellWidth = 200,
		alias = "Dropdown (editable)",
		purpose = "Pick from suggestions or type a custom value the model accepts or refuses.",
		alternatives = "Picker (menu) when typing is not allowed.",
		scenarios = { "selection_controls" },
		snippet = "UI.ComboBox { value = id, text = text, options = optionList { … }, acceptCustom = validate }",
		base = function(c)
			return {
				value = c.cell("value", "road"),
				text = c.cell("text", "Road"),
				options = {
					{ value = "road", label = "Road" },
					{ value = "rally", label = "Rally" },
					{ value = "kart", label = "Kart" },
				},
				acceptCustom = function(text: string)
					return #text >= 3, "Use at least 3 characters."
				end,
				placeholder = "Vehicle",
				Size = UDim2.fromScale(1, 0),
			}
		end,
		axes = {},
		states = {
			DISABLED,
			logState("change reported, commit on focus lost", { "onChange" }, { commitOnFocusLost = true }),
		},
	},
	Slider = {
		family = "inputs",
		cellWidth = 240,
		alias = "Slider · SliderKnob · Knob",
		purpose = "Adjusts a value along a track; range mode has two thumbs, a vertical axis and a turned track.",
		alternatives = "Stepper or NumberInput when exact values matter.",
		scenarios = { "adaptive_controls" },
		snippet = 'UI.Slider { label = "Volume", value = volume, min = 0, max = 100 }',
		base = function(c)
			return { label = "Volume", value = c.cell("value", 40), min = 0, max = 100, Size = UDim2.fromScale(1, 0) }
		end,
		make = function(UI: FacetControls, p: T.SliderProps, c: Context): Instance
			local rotation = p.rotation or 0
			assert(type(rotation) == "number", "Lab slider rotation must be a number")
			if rotation % 180 == 0 then
				return renderSlider(UI, p)
			end
			p.AnchorPoint, p.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			local stage = c.Host.Frame {
				Name = "RotationStage",
				Size = UDim2.fromScale(1, 0),
				BackgroundTransparency = 1,
				renderSlider(UI, p),
			}
			local area = UI.environment(stage)
			c.app.runtime.decorate(stage, {
				Size = function(use: Use)
					local w = math.max(use(area.viewportSize).X, 240)
					return UDim2.new(1, 0, 0, math.ceil(w * math.abs(math.sin(math.rad(rotation)))) + 64)
				end,
			})
			return stage
		end,
		axes = {
			SIZES,
			axis("thumb", { "always", "auto", "none" }),
			axis("contained", { false, true }),
			axis("rotation", { 0, 15, 45, 90 }),
		},
		states = {
			state("settings row", { row = { description = "Master volume", icon = "settings" } }),
			state("percent format", {
				format = function(v)
					return `{math.round(v)}%`
				end,
			}),
			state("no tap-to-position", { tapToPosition = false }),
			logState("change and commit reported", { "onChange", "onCommit" }),
			cellState(
				"range, min gap 20",
				"value",
				"gapRange",
				{ lower = 20, upper = 70 },
				{ range = true, minGap = 20 }
			),
			state("image knob and track", { thumbImage = ART, trackImage = ART }),
			DISABLED,
			state("stepped", { step = 10 }),
			liveState("custom knob", function(c: Context)
				return {
					thumbContent = function()
						return c.UI.Badge { label = "♦", appearance = "status", status = "accent" }
					end,
				}
			end),
			liveState("colour track", function(c: Context)
				return {
					trackContent = function()
						return c.Host.Frame {
							Size = UDim2.new(1, 0, 0, 6),
							BorderSizePixel = 0,
							BackgroundColor3 = Color3.new(1, 1, 1),
							c.Host.UIGradient {
								Color = ColorSequence.new({
									ColorSequenceKeypoint.new(0, Color3.fromRGB(230, 57, 70)),
									ColorSequenceKeypoint.new(0.5, Color3.fromRGB(242, 176, 30)),
									ColorSequenceKeypoint.new(1, Color3.fromRGB(63, 184, 113)),
								}),
							},
						}
					end,
				}
			end),
			cellState("range", "value", "range", { lower = 20, upper = 70 }, { range = true }),
			state("vertical", { axis = "y", Size = UDim2.fromOffset(80, 200) }),
		},
		valid = function(p: Properties)
			return not (p.thumbContent and p.thumbImage)
				and not (p.trackContent and p.trackImage)
				and not (p.axis == "y" and p.row ~= nil)
		end,
	},
	Stepper = {
		family = "inputs",
		cellWidth = 240,
		alias = "Stepper",
		purpose = "Increments or decrements a bounded number; hold repeats.",
		alternatives = "NumberInput for typed values; StepIndicator for workflow steps (different control).",
		scenarios = { "adaptive_controls", "level_picker" },
		snippet = 'UI.Stepper { label = "Laps", value = laps, min = 1, max = 10 }',
		base = function(c)
			return { label = "Laps", value = c.cell("value", 3), min = 1, max = 10 }
		end,
		axes = {},
		states = {
			state("step 2", { step = 2 }),
			state("slow repeat (1 s, then 0.5 s)", { repeatDelay = 1, repeatInterval = 0.5 }),
			changeState("format + change reported", "onChange", "value", 3, nil, {
				format = function(v)
					return `{v} laps`
				end,
			}),
			DISABLED,
			cellState("at minimum", "value", "min", 1),
		},
	},
	ColorPicker = {
		family = "inputs",
		cellWidth = 300,
		alias = "ColorPicker",
		purpose = "Chooses a colour through swatches, spectrum, sliders or brick colours; optional alpha and draft.",
		alternatives = "A Picker of named swatches for a small palette.",
		scenarios = { "pickers" },
		snippet = 'UI.ColorPicker { label = "Accent", value = color, onChange = function(v) color:set(v) end }',
		base = function(c)
			local value = c.cell("color", Color3.fromRGB(60, 94, 246))
			return {
				label = "Accent",
				value = value,
				onChange = function(v)
					value:set(v)
					c.log("onChange")(v)
				end,
				Size = UDim2.fromScale(1, 0),
			}
		end,
		axes = { FIELD_APPEARANCE, SIZES, axis("style", { "automatic", "inline" }) },
		states = {
			state(
				"label, hint, required",
				{ label = "Team colour", hint = "Shown on your kart", requiredMark = "required" }
			),
			cellState(
				"empty with placeholder",
				"value",
				"emptyColor",
				nil,
				{ allowEmpty = true, placeholder = "No colour" }
			),
			state("square corners", { corners = "square" }),
			logState("saved swatches", { "onSaveSwatch", "onRemoveSwatch" }, {
				swatches = {
					Color3.fromRGB(220, 60, 60) :: Color3 | { color: Color3, label: string },
					{ color = Color3.fromRGB(60, 160, 90), label = "Pit green" },
				},
			}),
			logState("commit reported", { "onCommit" }),
			presentedState("pickerOpen"),
			DISABLED,
			state("read only", { readOnly = true }),
			state("error", { errorText = "Too dark" }),
			state("draft (Cancel / Apply)", { draft = true }),
			state("brick colours", { modes = { "swatches", "brick" } }),
			state("all colour modes", { modes = { "swatches", "spectrum", "sliders", "brick" } }),
			changeState("alpha", "onAlphaChange", "alpha", 0.8, "alpha"),
		},
	},
	DateTimePicker = {
		family = "inputs",
		valid = function(p: Properties)
			return not (p.selection == "range" and p.time)
		end,
		cellWidth = 320,
		alias = "DateTimePicker",
		purpose = "Chooses a civil date, date-time or range; dual-pane range, presets, controller calendar.",
		alternatives = "A Picker of preset dates when only a few days apply.",
		scenarios = { "pickers" },
		snippet = 'UI.DateTimePicker { label = "Race day", value = day, onChange = function(v) day:set(v) end }',
		base = function(c)
			local value = c.cell("date", { year = 2026, month = 9, day = 24 })
			return {
				label = "Race day",
				value = value,
				onChange = function(v)
					value:set(v)
					c.log("onChange")(if v then `{v.year}-{v.month}-{v.day}` else "nil")
				end,
				clock = function()
					return { year = 2026, month = 9, day = 24 }
				end,
				Size = UDim2.fromScale(1, 0),
			}
		end,
		axes = { FIELD_APPEARANCE, SIZES, axis("style", { "automatic", "inline" }) },
		states = {
			state("day-first locale", { locale = { order = "dmy", separator = "." } }),
			logState("commit reported", { "onCommit" }),
			state("24-hour time", { time = true, hourCycle = 24 }),
			liveState("weekends disabled", function(c: Context)
				return {
					isDateDisabled = function(d)
						local w = c.Facet.civilDate.weekday(d)
						return w == 1 or w == 7
					end,
				}
			end),
			state("week starts Monday", { weekStart = 2 }),
			state("custom field format", {
				format = function(d)
					return `{d.day}/{d.month}/{d.year}`
				end,
			}),
			presentedState("dateOpen"),
			state("read only", { readOnly = true }),
			state("hint + required", { hint = "Pick a race day", requiredMark = "required" }),
			state("square corners", { corners = "square" }),
			DISABLED,
			liveState("time, 15-minute grid", function(c: Context)
				local v = c.cell("datetime", { year = 2026, month = 9, day = 24, hour = 14, minute = 30 })
				return {
					time = true,
					minuteStep = 15,
					value = v,
					onChange = function(x)
						v:set(x)
					end,
				}
			end),
			state("error", { errorText = "Pick a weekday" }),
			cellState("empty", "value", "none", nil, { placeholder = "No date" }),
			state(
				"min/max (Sep 10–30)",
				{ min = { year = 2026, month = 9, day = 10 }, max = { year = 2026, month = 9, day = 30 } }
			),
			cellState("empty, opens on March", "value", "noneRef", nil, {
				placeholder = "No date",
				referenceDate = { year = 2027, month = 3, day = 1 },
			}),
			liveState("range presets + draft", function(c: Context)
				local range = c.cell(
					"presetRange",
					{ start = { year = 2026, month = 9, day = 20 }, finish = { year = 2026, month = 9, day = 27 } }
				)
				return {
					selection = "range",
					value = NONE,
					onChange = NONE,
					range = range,
					draft = true,
					presets = {
						{
							id = "week",
							label = "Next 7 days",
							range = function(today)
								return { start = today, finish = c.Facet.civilDate.addDays(today, 6) }
							end,
						},
					},
					onRangeChange = function(r)
						range:set(r)
					end,
					onRangeCommit = c.log("onRangeCommit"),
				}
			end),
			changeState(
				"range",
				"onRangeChange",
				"range",
				{ start = { year = 2026, month = 9, day = 20 }, finish = { year = 2026, month = 9, day = 27 } },
				"range",
				{
					selection = "range",
					value = NONE,
					onChange = NONE,
				}
			),
		},
	},
	Toggle = {
		family = "selection",
		cellWidth = 180,
		alias = "Toggle · Switch · Checkbox · ToggleButton",
		purpose = "Turns one setting on or off. A checkbox is not a separate control: it is this Toggle with "
			.. '`presentation = "checkbox"` (pick it under Controls; "mixed" is the indeterminate state). '
			.. '`presentation = "button"` is a toggle button.',
		alternatives = "Button for a one-shot action; Picker for exclusive choices.",
		scenarios = { "selection_controls" },
		snippet = 'UI.Toggle { label = "Music", value = music }',
		base = function(c)
			return { label = "Label", value = c.cell("value", true) }
		end,
		axes = {
			axis("presentation", { "switch", "checkbox", "button" }),
			SIZES,
			axis("indicatorPosition", { DEFAULT, "leading", "trailing" }),
			axis("appearance", { DEFAULT, "plain" }),
		},
		states = {
			state("fixed width 220", fixed(220)),
			state("settings row", { row = { description = "Plays in menus", icon = "settings" } }),
			state("label text size", { textSize = "label" }),
			changeState("change reported", "onChange", "value", true),
			DISABLED,
			cellState("off", "value", "off", false),
			cellState("mixed", "mixed", "mixed", true, { presentation = "checkbox" }),
			state("hint", { hint = "Hint text" }),
			state("icon", { icon = "settings" }),
			state("long text", { label = LONG, Size = UDim2.fromScale(1, 0) }),
		},
		valid = function(p: { presentation: string?, mixed: boolean?, appearance: string? })
			local shape: string = p.presentation or "switch"
			return (p.mixed == nil or shape == "checkbox") and not (shape == "button" and p.appearance == "plain")
		end,
	},
	Chip = {
		family = "selection",
		demonstrates = { "removeFocusFallback" },
		alias = "Chip · InputChip · FilterChip",
		purpose = "A compact selectable or removable token.",
		alternatives = "Toggle for a labelled setting; Badge for read-only status.",
		scenarios = { "selection_controls", "action_controls" },
		snippet = 'UI.Chip { label = "Rally", selected = rally }',
		base = function(c)
			return { label = "Chip", selected = c.cell("selected", false) }
		end,
		axes = { axis("appearance", { "standard", "utility" }), SIZES, CORNERS },
		states = {
			changeState("toggle reported", "onToggle", "selected", false),
			DISABLED,
			cellState("selected", "selected", "on", true),
			liveState("leading + trailing", function(c: Context)
				return {
					leading = c.UI.Label { title = "Rally", icon = "flag", presentation = "iconOnly" },
					trailing = c.UI.Label { title = "More", icon = "chevron.trailing", presentation = "iconOnly" },
				}
			end),
			logState("removable (always editing)", { "onRemove" }, { selected = NONE }),
			liveState("selectable + removable in edit mode", function(c: Context)
				return {
					onRemove = c.log("onRemove"),
					editing = c.cell("editing", true),
					removeLabel = "Remove Rally",
					removeFocusFallback = c.cell("fallback", nil),
				}
			end),
			state("long text", { label = LONG }),
		},
	},
	Picker = {
		family = "selection",
		cellWidth = 300,
		alias = "SegmentedControl · RadioGroup · Select · OptionCards",
		purpose = "Chooses one value (or several) from a set; style picks segmented, radio, menu, inline, link or cards.",
		alternatives = "ComboBox when typing is allowed; TabView for destination pages.",
		scenarios = { "selection_controls", "pickers" },
		snippet = 'UI.Picker { label = "Mode", selected = mode, style = "segmented", options = { … } }',
		base = function(c)
			return {
				label = "Mode",
				selected = c.cell("selected", "rally"),
				options = {
					{ value = "road", label = "Road" },
					{ value = "rally", label = "Rally" },
					{ value = "drift", label = "Drift" },
				},
			}
		end,
		axes = {
			axis("style", { "automatic", "segmented", "radioGroup", "menu", "inline", "navigationLink", "cards" }),
			axis("controlSize", SIZES.values, nil, { style = "segmented" }),
			axis("appearance", { DEFAULT, "standard", "contrast", "utility", "filled", "stroke" }, nil, nil, {
				filled = { style = "segmented" },
				stroke = { style = "segmented" },
			}),
		},
		valid = function(p: PickerValidity)
			local style: string, word = p.style or "automatic", p.appearance
			if p.iconOnly then
				for _, option in p.options or {} do
					if option.icon == nil then
						return false
					end
				end
				if style == "radioGroup" then
					return false
				end
			end
			if
				(p.maxHeight ~= nil and style ~= "menu" and style ~= "navigationLink" and style ~= "automatic")
				or (p.required == false and style ~= "cards")
				or (p.indicatorPosition ~= nil and style ~= "radioGroup")
				or (p.valueAlignment ~= nil and style ~= "menu")
			then
				return false
			end
			if word == nil then
				return true
			elseif style == "segmented" then
				return word == "filled" or word == "stroke" or word == "utility"
			elseif style == "menu" or style == "navigationLink" then
				return word == "standard" or word == "contrast" or word == "utility"
			end
			return style == "automatic"
		end,
		states = {
			liveState("change vetoed (Drift)", function(c: Context)
				return {
					onChanging = function(new, old)
						c.log("onChanging")(new, old)
						return new ~= "drift"
					end,
					onChange = c.log("onChange"),
				}
			end),
			state("menu value at start", { style = "menu", valueAlignment = "start" }),
			cellState("searchable", "query", "pickerQuery", ""),
			cellState("menu placeholder", "selected", "none", nil, { style = "menu", placeholder = "Choose a mode" }),
			state("text size 13", { textSize = 13 }),
			state("required mark", { requiredMark = "required" }),
			state("pill corners", { style = "segmented", corners = "pill" }),
			DISABLED,
			state("error", { errorText = "Pick a mode" }),
			state("hint", { hint = "You can change this later" }),
			state("menu sizes", { style = "menu" }, "controlSize", nil, nil, true),
			state("underline indicator", { indicator = "underline" }),
			cellState("multiple", "selected", "many", { road = true, drift = true }, { multiple = true }),
			cellState("controlled open", "isPresented", "pickerOpen", false, { style = "menu" }),
			state("menu: bounded, rich rows", {
				style = "menu",
				maxHeight = 180,
				options = items {
					{ value = "ada", label = "Ada Quill", avatar = { name = "Ada Quill" }, sectionTitle = "Friends" },
					{ value = "rally", label = "Rally", badge = 2, indicator = { status = "success" } },
					{ value = "road", label = "Road", meta = "12 km" },
					{ value = "kart", label = "Kart (locked)", enabled = false, sectionTitle = "Locked" },
					{ value = "drift", label = "Drift", description = "Hold the slide" },
				},
			}, false),
			state("cards: meta, reselect clears", {
				style = "cards",
				required = false,
				options = items {
					{
						value = "road",
						label = "Road",
						icon = "edit",
						meta = "12 km",
						description = "Smooth tarmac",
						badge = "New",
					},
					{ value = "rally", label = "Rally", icon = "flag", meta = "8 km", description = "Gravel" },
				},
			}, false),
			state("radio mark trailing", { style = "radioGroup", indicatorPosition = "trailing" }, false),
			state("vertical", { axis = "y" }),
			state("hug", { sizing = "hug" }),
			liveState("strip scrolls", strips.scrolls, false),
			state("icon only", {
				iconOnly = true,
				options = {
					{ value = "road", label = "Road", icon = "edit" },
					{ value = "rally", label = "Rally", icon = "flag" },
					{ value = "drift", label = "Drift", icon = "settings" },
				},
			}),
			state("long text", { options = { { value = "a", label = LONG }, { value = "rally", label = "Rally" } } }),
		},
		demonstrates = { "Style" },
	},
	Rating = {
		family = "selection",
		alias = "Rating",
		purpose = "Chooses a star rating, or shows one read-only.",
		alternatives = "Vote for up/down reactions.",
		scenarios = { "selection_controls" },
		snippet = "UI.Rating { value = stars, count = 5 }",
		base = function(c)
			return { value = c.cell("value", 3), count = 5 }
		end,
		axes = { axis("starSize", { "small", "medium", "large" }) },
		states = {
			state("custom glyphs", { glyphs = { filled = "♥", empty = "♡" } }),
			changeState("change reported", "onChange", "value", 3),
			DISABLED,
			state("read only", { readOnly = true }),
			cellState("zero, no zero allowed", "value", "zero", 1, { allowZero = false }),
			state("ten stars", { count = 10 }),
		},
	},
	Vote = {
		family = "selection",
		alias = "(Facet-only) up/down vote",
		purpose = "Up/down reaction with a summary; the model may refuse a vote.",
		alternatives = "Rating for a scale.",
		scenarios = { "selection_controls" },
		snippet = "UI.Vote { value = vote, onChange = function(v) vote:set(v) end }",
		base = function(c)
			local value = c.cell("vote", "none")
			return {
				value = value,
				summary = "98% liked this",
				onChange = function(v)
					value:set(v)
					c.log("onChange")(v)
				end,
			}
		end,
		axes = { SIZES },
		states = {
			DISABLED,
			state("read only", { readOnly = true }),
			liveState("diagnostics table", function(_: Context): Properties
				return { controls = {} }
			end),
		},
	},
	LevelPicker = {
		family = "selection",
		cellWidth = 280,
		alias = "(Facet-only) level bar",
		purpose = "Chooses a level from a row of segments (bars, glyphs or images).",
		alternatives = "Slider for continuous values.",
		scenarios = { "level_picker" },
		snippet = "UI.LevelPicker { value = level, count = 5 }",
		base = function(c)
			return { value = c.cell("value", 3), count = 5 }
		end,
		axes = {
			axis(
				"segment",
				{ "bar", "glyph", "image" },
				nil,
				nil,
				{ image = { images = { filled = ART, empty = ART } } }
			),
			axis("segmentSize", { "small", "medium", "large" }, nil, { segment = "glyph" }),
		},
		states = {
			DISABLED,
			state("read only", { readOnly = true }),
			state("custom glyphs", { segment = "glyph", glyphs = { filled = "●", empty = "○" } }),
			state(
				"tint pair",
				{ tint = { filled = Color3.fromRGB(63, 184, 113), empty = Color3.fromRGB(80, 80, 90) } }
			),
			state("no zero", { allowZero = false }),
			changeState("change reported", "onChange", "value", 3),
		},
		valid = function(p: Properties)
			return (p.glyphs == nil or p.segment == "glyph")
				and (p.images == nil or p.segment == "image")
				and not (p.segment == "image" and p.images == nil)
		end,
	},
	Badge = {
		family = "status",
		alias = "Badge · StatusBadge",
		purpose = "A short read-only label or status seal.",
		alternatives = "StatusIndicator for a dot/count; Chip when it can be selected.",
		scenarios = { "badge", "status_family" },
		snippet = 'UI.Badge { label = "New", appearance = "status", status = "success" }',
		base = function()
			return { label = "Badge" }
		end,
		axes = {
			axis("appearance", { "standard", "status", "utility" }),
			SIZES,
			axis("corners", { DEFAULT, "square", "rounded", "capsule", 4 }),
		},
		states = {
			state("icon only (named)", { label = "", icon = "checkmark", name = "Verified" }),
			state("success", { appearance = "status", status = "success" }),
			state("warning", { appearance = "status", status = "warning" }),
			state("error", { appearance = "status", status = "error" }),
			state("info", { appearance = "status", status = "info" }),
			state("accent", { appearance = "status", status = "accent" }),
			state("neutral", { appearance = "status", status = "neutral" }),
			state("voice", { appearance = "status", status = "voice" }),
			state("contrast", { appearance = "status", status = "contrast" }),
			state("icon", { icon = "checkmark" }),
			state("trailing icon", { icon = "checkmark", iconPosition = "trailing" }),
			state("bound empty label (hidden)", {
				label = function(): string?
					return nil
				end,
			}),
		},
	},
	badged = {
		host = "Badge",
		family = "status",
		alias = "Badge placement A (corner seal)",
		purpose = "Puts a count or a dot on the corner of a Button, icon Button or Avatar without moving its box.",
		alternatives = "An inline Badge in a row.",
		scenarios = { "badge" },
		snippet = 'UI.badged(UI.Button { icon = "flag", shape = "circle", label = "Inbox" }, count)',
		base = EMPTY,
		axes = { axis("value", { 3, 120, "1.2K", true, 0 }), axis("host", { "icon button", "button", "avatar" }) },
		states = { state("right to left", { direction = "rtl" }), state("accent status", { status = "accent" }) },
		make = function(
			UI: FacetControls,
			p: {
				host: string?,
				value: (string | number | boolean)?,
				direction: ("ltr" | "rtl")?,
				status: T.Status?,
			}
		): Instance
			local host = if p.host == "button"
				then UI.Button { label = "Inbox" }
				elseif p.host == "avatar" then UI.Avatar { name = "Ada Quill" }
				else UI.Button { label = "Inbox", icon = "flag", shape = "circle" }
			return UI.badged(host, p.value, { direction = p.direction, status = p.status })
		end,
	},
	StatusIndicator = {
		family = "status",
		alias = "StatusIndicator",
		purpose = "A dot, ring, square or dash in a status colour, optionally with a count.",
		alternatives = "Badge for words.",
		scenarios = { "status_indicator", "status_family" },
		snippet = 'UI.StatusIndicator { status = "success" }',
		base = function()
			return { status = "success", name = "Online" }
		end,
		axes = {
			axis("form", { "dot", "ring", "square", "dash" }),
			SIZES,
			axis("status", { "neutral", "info", "success", "warning", "error", "accent", "voice", "contrast" }),
		},
		states = {
			state("diameter 28", { diameter = 28 }),
			state("count", { count = 7 }),
			state("count over max", { count = 150, max = 99 }),
			state("cutout", { cutout = true }),
		},
		stateAxis = "status",
	},
	ProgressView = {
		family = "status",
		cellWidth = 240,
		alias = "Progress · Loading",
		purpose = "Determinate or indeterminate progress: a bar, ring, needle gauge or spinner; segments and a damage trail.",
		alternatives = "Skeleton for content that is still loading.",
		scenarios = { "progress_ring" },
		snippet = 'UI.ProgressView { value = 0.4, presentation = "bar" }',
		base = function()
			return { value = 0.4, label = "Uploading", Size = UDim2.fromScale(1, 0) }
		end,
		axes = {
			axis("presentation", { "bar", "circular", "gauge", "spinner" }, nil, nil, { spinner = { value = NONE } }),
			SIZES,
		},
		states = {
			state("indeterminate", { value = NONE }),
			state("value shown", { showValue = true }),
			state("end label", { endLabel = "3 of 7 files" }),
			state("complete", { value = 1 }),
			state("success role", { role = "success" }),
			state("danger role", { role = "danger" }),
			state("min/max 0–200, formatted", {
				value = 120,
				min = 0,
				max = 200,
				showValue = true,
				format = function(v)
					return `{v} HP`
				end,
			}),
			state("segments 5", { segments = 5 }),
			state("thickness 10", { thickness = 10 }),
			state("damage trail", { trail = { delay = 0.3, duration = 0.6 } }),
			state("ring sizes", { presentation = "circular" }, "controlSize", nil, nil, true),
			state("spinner sizes", { presentation = "spinner", value = NONE }, "controlSize", nil, nil, true),
			state(
				"ring diameter 96, value shown",
				{ presentation = "circular", diameter = 96, showValue = true },
				false,
				nil,
				nil,
				true
			),
			state("gauge, value shown", { presentation = "gauge", showValue = true }),
			state("gauge sweep 180", { presentation = "gauge", sweep = 180 }),
			state("gauge sweep 300", { presentation = "gauge", sweep = 300 }),
			state("gauge without needle", { presentation = "gauge", needle = false }),
			state("gauge sizes", { presentation = "gauge" }, "controlSize", nil, nil, true),
		},
		valid = function(p: Properties)
			local shape = p.presentation or "bar"
			return not (shape == "spinner" and p.value ~= nil)
				and not (shape == "gauge" and p.value == nil)
				and not ((p.sweep ~= nil or p.needle ~= nil) and shape ~= "gauge")
				and not (p.showValue and p.value == nil)
				and not (p.segments ~= nil and shape ~= "bar")
				and not (p.diameter ~= nil and shape ~= "bar")
				and not (shape == "bar" and p.controlSize ~= nil and p.thickness ~= nil)
				and not (p.trail ~= nil and p.value == nil)
		end,
	},
	Skeleton = {
		family = "status",
		alias = "Skeleton",
		purpose = "Placeholder shapes while content loads; stops its clock when hidden or reduced.",
		alternatives = "ProgressView when progress is known.",
		scenarios = { "skeleton" },
		snippet = 'UI.Skeleton { form = "line", lines = 3 }',
		base = function()
			return merged(fixed(200), { form = "line" })
		end,
		axes = {
			axis("form", { "box", "line", "circle" }, nil, nil, {
				circle = { Size = UDim2.fromOffset(64, 64) },
				box = { Size = UDim2.fromOffset(200, 64) },
			}),
			SIZES,
			axis("corners", { DEFAULT, "square", 4, "control", "panel", "pill" }),
		},
		states = { state("3 lines", { lines = 3 }) },
	},
	Avatar = {
		family = "status",
		valid = function(p: Properties)
			local faces = (if p.content ~= nil and p.content ~= "initials" then 1 else 0)
				+ (if p.image ~= nil then 1 else 0)
				+ (if p.resource ~= nil then 1 else 0)
			return faces <= 1
				and not (p.form == "icon" and p.presence ~= nil)
				and not (p.diameter ~= nil and p.controlSize ~= nil)
				and not (p.presenceLabel ~= nil and p.presence == nil)
		end,
		alias = "Avatar · AvatarIcon",
		purpose = "A person's picture or initials with an optional presence mark.",
		alternatives = "Image for decorative pictures.",
		scenarios = { "avatar", "identity" },
		snippet = 'UI.Avatar { name = "Ada Lovelace", presence = "online" }',
		base = function()
			return { name = "Ada Lovelace" }
		end,
		axes = {
			axis("content", { "initials", "image", "icon", "userId", "failed" }),
			SIZES,
			axis("form", { "standard", "icon" }),
			axis("presence", { DEFAULT, "online", "away", "busy", "offline", "inExperience" }),
		},
		make = function(UI: FacetControls, p: T.AvatarProps & { content: string? }): Instance
			local content = p.content
			p.content = nil
			if content == "image" then
				p.image = ART
			elseif content == "icon" then
				p.icon = "person"
			elseif content == "userId" then
				p.userId = 156
			elseif content == "failed" then
				p.image = "rbxassetid://999999999999999"
			end
			return UI.Avatar(p)
		end,
		demonstrates = { "image", "userId", "icon" },
		states = {
			state("diameter 72", { diameter = 72, controlSize = NONE }),
			state("localized presence", { presence = "online", presenceLabel = "En ligne" }),
			state("no presence mark", { presence = "online", presenceMark = false }),
			state("backplate", { backplate = true }),
			state("background: accent", { background = "accent" }),
			state("background: success", { background = "success" }),
			logState("activatable", { "onActivate" }),
			logState("custom loader + status", { "onStatus" }, {
				image = ART,
				loader = function(source, resolve)
					task.delay(0.5, resolve, source)
					return nil
				end,
			}),
			sharedResourceState(),
		},
	},
	AvatarGroup = {
		family = "status",
		alias = "AvatarGroup · AvatarIconGroup",
		purpose = "Several avatars stacked or spread, with an overflow count.",
		alternatives = "A list of Avatars when every person matters.",
		scenarios = { "avatar_group" },
		snippet = "UI.AvatarGroup { items = members, max = 3 }",
		base = function()
			local members: { T.AvatarMember } = {}
			for i, name in { "Ada", "Grace", "Linus", "Margaret", "Alan", "Barbara" } do
				table.insert(members, { id = tostring(i), name = name })
			end
			members[1].image, members[2].userId, members[3].presence, members[4].icon = ART, 156, "online", "person"
			return { items = members, max = 4 }
		end,
		axes = {
			axis("layout", { "stacked", "spread" }),
			axis("overflow", { "count", "ellipsis" }),
			SIZES,
			axis("form", { "standard", "icon" }),
		},
		states = {
			state("diameter 48", { diameter = 48 }),
			state("localized overflow", { overflowLabel = "et 2 autres" }),
			logState("activatable overflow", { "onOverflow" }),
		},
		valid = function(p: Properties)
			return not (p.diameter ~= nil and p.controlSize ~= nil)
		end,
	},
	Label = {
		family = "status",
		alias = "InputLabel (icon + title) · Icon",
		purpose = "An icon beside a title, with presentation rules for compact spaces.",
		alternatives = "Text alone when no icon is needed.",
		scenarios = { "identity" },
		snippet = 'UI.Label { title = "Settings", icon = "settings" }',
		base = function()
			return { title = "Settings", icon = "settings" }
		end,
		axes = {
			axis("presentation", { "titleAndIcon", "titleOnly", "iconOnly" }),
			axis("iconPosition", { "leading", "trailing" }),
			axis("icon", {
				"settings",
				"star",
				"heart",
				"chat",
				"gift",
				"coin",
				"gem",
				"bag",
				"trophy",
				"crown",
				"lock",
				"bolt",
				"wrench",
				"timer",
				"car",
			}, nil, { presentation = "iconOnly" }),
		},
		states = {
			state("large icon", { iconSize = 32 }),
			state("grows between 80 and 200 px", { title = LONG, grow = 1, minWidth = 80, maxWidth = 200 }),
			state("wide gap", { gap = "m" }),
			state("long text", { title = LONG }),
			state("strong", { textSize = "strong" }),
			state("heading", { textSize = "heading" }),
			state("filled icon", { icon = "person.fill" }),
			state("error icon role", { icon = "heart", iconRole = "error" }),
		},
	},
	Notice = {
		family = "status",
		cellWidth = 320,
		alias = "BannerContext · Alert (inline)",
		purpose = "Inline or affixed status message with severity, link, actions and dismiss.",
		alternatives = "Toast for transient confirmation; Alert/Dialog for decisions.",
		scenarios = { "notice" },
		snippet = 'UI.Notice { severity = "warning", message = "Low storage" }',
		base = function()
			return { title = "Update available", message = "A new track pack is ready.", Size = UDim2.fromScale(1, 0) }
		end,
		axes = {
			axis("severity", { "info", "success", "warning", "error" }),
			axis("appearance", { "standard", "emphasis" }),
			axis("placement", { "inline", "affixed" }, false),
			axis("controlSize", SIZES.values, nil, function(c)
				return { actions = { { id = "install", label = "Install", onActivate = c.log("install") } } }
			end),
		},
		states = {
			state("no icon", { icon = false }),
			state("custom icon", { icon = "flag" }),
			liveState("actions + link", function(c: Context)
				return {
					link = { label = "Release notes", onActivate = c.log("link") },
					actions = { { id = "install", label = "Install", onActivate = c.log("install") } },
				}
			end),
			logState("dismissable", { "onDismiss" }),
			state("long text", { message = LONG .. ". " .. LONG }),
		},
	},
	AsyncImage = {
		family = "status",
		alias = "Image (async)",
		purpose = "An image with loading and failure states, a placeholder and an optional loader or shared resource.",
		alternatives = "Image for already-available content.",
		scenarios = { "async_images" },
		snippet = 'UI.AsyncImage { source = id, failureLabel = "Picture unavailable" }',
		base = function()
			return { source = "rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150", Size = UDim2.fromOffset(150, 84) }
		end,
		axes = {},
		states = {
			state("fit mode (imageProperties)", { imageProperties = { ScaleType = Enum.ScaleType.Fit } }),
			state("dimmed", { dimmed = true }),
			state(
				"unavailable + label",
				{ source = "rbxassetid://999999999999999", failureLabel = "Picture unavailable" }
			),
			state("image key", { source = NONE, image = ART }),
			liveState("custom placeholder", function(c: Context)
				return {
					source = "rbxassetid://999999999999998",
					placeholder = function(stateNow)
						return c.UI.Text {
							text = function(use: Use)
								return `state: {use(stateNow)}`
							end,
							textRole = "caption",
						}
					end,
				}
			end),
			logState("slow loader + status", { "onStatus" }, {
				loader = function(source, resolve)
					task.delay(1, resolve, source)
					return nil
				end,
			}),
			sharedResourceState({ source = NONE }),
		},
	},
	Image = {
		family = "status",
		alias = "Image · Images · Icon",
		purpose = "Images with framing, scale modes, tint, circle shape and resampling.",
		alternatives = "Avatar for people; AsyncImage for loaded images.",
		scenarios = { "leaf_capabilities" },
		snippet = 'UI.Image { image = "rbxassetid://…", scaleMode = "crop" }',
		base = function()
			return { image = ART, Size = UDim2.fromOffset(120, 80) }
		end,
		axes = { axis("scaleMode", { "fit", "fill", "crop", "stretch" }) },
		states = {
			state("pixelated", { resample = "pixelated" }),
			state("tinted", { tint = Color3.fromRGB(60, 94, 246) }),
			state("width 160, height 90", { Size = NONE, width = 160, height = 90 }, false),
			state("width 200, aspect ratio 2", { Size = NONE, width = 200, aspectRatio = 2 }, false),
			state(
				"paint rect (the bounds for review and a ground)",
				{ paintRect = { x0 = 16, y0 = 16, x1 = 240, y1 = 240, width = 256, height = 256 } },
				false
			),
			state("circle", { shape = "circle", Size = UDim2.fromOffset(80, 80) }, false),
			state("tiled 40x40", { scaleMode = "tile", tileSize = { width = 40, height = 40 } }, false),
			state(
				"nine-slice",
				{ scaleMode = "slice", sliceCenter = { x0 = 64, y0 = 64, x1 = 192, y1 = 192 }, sliceScale = 0.5 },
				false
			),
		},
		valid = function(p: Properties)
			return (p.tileSize ~= nil) == (p.scaleMode == "tile") and (p.sliceCenter ~= nil) == (p.scaleMode == "slice")
		end,
	},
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
				local item = c.Compose.cell(nil :: { name: string }?)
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
				detents = { "medium", "large" } :: { SheetDetent },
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
				detents = { "hug" :: SheetDetent, { id = "third", fraction = 0.33 }, { id = "tall", height = 520 } } :: { SheetDetent },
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
		axes = { axis("edge", { "bottom", "top", "leading", "trailing" }), axis("align", { "start", "center", "end" }) },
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
	Callout = {
		family = "overlays",
		cellHeight = 220,
		matrix = false,
		alias = "EducationalTooltip · Coachmark",
		purpose = "Teaches a feature anchored to a control, with steps, media, actions and retirement rules.",
		alternatives = "help on a Button for a hover/focus tooltip; Popover for arbitrary content.",
		scenarios = { "callout" },
		snippet = 'UI.Callout { anchor = button, title = "New!", onRetire = retire }',
		base = function(c)
			return {
				title = "New: lap counter",
				content = function(): Instance
					return c.UI.Text { text = "Press Plus to add a lap." }
				end,
				onRetire = c.log("onRetire"),
			}
		end,
		make = function(UI: FacetControls, p: T.CalloutSpec & { anchor: GuiObject }, c: Context): Instance
			local anchor = UI.Button { label = "Plus", onActivate = c.log("plus") }
			p.anchor = anchor
			local body: StackProps = { gap = "xs", padding = { top = 60, bottom = 60 }, anchor, UI.Callout(p) }
			return UI.VStack(body)
		end,
		demonstrates = { "anchor" },
		axes = {
			axis("edge", { "bottom", "top", "leading", "trailing" }),
			axis("align", { "leading", "center", "trailing" }),
		},
		states = {
			state("dismiss label", { dismissLabel = "Got it!" }),
			state("priority 2", { priority = 2 }),
			logState("show / hide reported", { "onShow", "onHide" }),
			state("already seen (retired)", { seen = true }),
			state("after 2 sessions (not yet)", { sessions = 1, afterSessions = 2 }),
			state("feature used (retired)", { featureUsed = true }),
			state("steps", { steps = { index = 1, count = 3 } }),
			state("close button", { closeButton = true }),
			state("no scrim", { scrim = false }),
			state("media", { media = { image = ART, aspectRatio = 2 } }),
			liveState("two actions", function(c: Context)
				return {
					actions = items {
						{ id = "Try", label = "Try it", role = "default", onActivate = c.log("try") },
						{ id = "Later", label = "Later", onActivate = c.log("later") },
					},
				}
			end),
			state("no tail", { tail = false }),
			cellState("controlled presentation", "isPresented", "calloutShown", true),
		},
	},
	TabView = {
		family = "navigation",
		cellWidth = 280,
		cellHeight = 220,
		alias = "Tabs · SideNav",
		purpose = "Peer destinations with lazy pages; adaptive placement (sidebar, top, bottom), sections and customization.",
		alternatives = "Picker (segmented) for a value inside a page; NavigationStack for drill-down.",
		scenarios = { "containers", "all_controls" },
		snippet = 'UI.TabView { selection = tab, tabs = { { id = "a", label = "A", content = pageA } } }',
		base = function(c)
			local function page(text: string)
				return function()
					return c.UI.Text { text = text }
				end
			end
			return {
				selection = c.cell("tab", "one"),
				tabs = items {
					{ id = "one", label = "One", icon = "flag", content = page("First page") },
					{ id = "two", label = "Two", icon = "edit", badge = 3, content = page("Second page") },
					{
						id = "three",
						label = "Three",
						icon = "person",
						indicator = { status = "success" },
						content = page("Third page"),
					},
				},
				Size = UDim2.fromScale(1, 1),
			}
		end,
		axes = {
			axis("indicator", { "automatic", "underline", "pill", "none" }),
			SIZES,
			axis("placement", { "automatic", "topBar", "bottomBar", "bottomBarCompact", "sidebar" }),
		},
		states = {
			state("floating phone track and icon mark", {
				track = "floating",
				indicator = "mark",
				placement = "bottomBar",
				labelPlacement = "belowIcon",
				controlSize = "compact",
			}, false),
			state(
				"floating rail and inset selection",
				{ track = "floating", indicator = "mark", placement = "sidebar", railWidth = 120 },
				false
			),
			liveState("floating mark and bottom badge anchor", function(c: Context)
				return {
					selection = c.cell("tab", "one"),
					track = "floating",
					indicator = "mark",
					indicatorPlacement = "belowIcon",
					placement = "bottomBar",
					labelPlacement = "belowIcon",
					tabs = items {
						{
							id = "one",
							label = "Games",
							icon = "view.grid",
							badge = 3,
							badgeAnchor = "bottomTrailing",
							content = function()
								return c.UI.Text {
									text = "The badge is below the icon. The mark has its own label gap.",
									wrap = true,
								}
							end,
						},
						{
							id = "two",
							label = "Profile",
							icon = "person",
							content = function()
								return c.UI.Text { text = "Profile page" }
							end,
						},
					},
				}
			end, false),
			state("labels below icons", { labelPlacement = "belowIcon" }),
			state("labels beside icons", { labelPlacement = "besideIcon" }),
			cellState(
				"sidebar adaptable, expanded at ten feet",
				"sidebarExpanded",
				"expanded",
				true,
				{ style = "sidebarAdaptable" },
				false
			),
			DISABLED,
			state("icon only", { iconOnly = true }),
			state("text size 12", { textSize = 12 }),
			state("sidebar adaptable", { style = "sidebarAdaptable", railWidth = 120 }, false),
			state("collapsible", { style = "collapsible" }, false),
			state("retain only the top page", { retention = "top" }),
			state("no motion", { transition = false }),
			state("slow crossfade", { transition = { seconds = 0.6 } }),
			liveState("sections + customization", function(c: Context)
				return {
					style = "sidebarAdaptable",
					sidebarPreference = "sidebar",
					sections = { { id = "main", label = "Main" } },
					customization = { order = { "three", "one", "two" }, hidden = {} },
					accessories = {
						foot = function()
							return c.UI.Button { label = "Edit", appearance = "utility" }
						end,
					},
				}
			end, false),
			state("shoulders move the content", { shoulderNavigation = "content" }),
			state("no scroll/focus restore", { restoreScroll = false, restoreFocus = false }),
			logState("change reported", { "onChange" }),
		},
		valid = function(p: Properties)
			local placement = p.placement or "automatic"
			return not ((p.style == "sidebarAdaptable" or p.style == "collapsible") and placement ~= "automatic")
				and not (p.sidebarPreference ~= nil and p.style ~= "sidebarAdaptable")
		end,
	},
	NavigationSplitView = {
		family = "navigation",
		cellWidth = 760,
		cellHeight = 420,
		alias = "(Facet) related panes",
		purpose = "Shows panes side by side or stacked top/bottom, with a resize divider and compact navigation.",
		alternatives = "NavigationStack for a hierarchy; TabView for peer destinations.",
		scenarios = { "collection_workbench" },
		snippet = "UI.NavigationSplitView { sidebar = files, detail = linkedFiles }",
		base = function(c)
			local p = panes(c.UI)
			return {
				preferredCompactColumn = c.cell("column", "sidebar"),
				backLabel = "Files",
				detailLabel = "Linked files",
				sidebarWidth = c.cell("width", 320),
				sidebarHeight = c.cell("height", 220),
				sidebar = p.sidebar,
				detail = p.detail,
			}
		end,
		axes = {
			axis("axis", { "x", "y" }),
			axis("resizable", { true, false }),
			axis("alwaysShowResizeHandle", { true, false }),
		},
		states = {
			liveState("compact: Files opens detail, no Show detail row", splitBack(false), nil, 380),
			liveState("compact: the detail NavBar owns Back (compactBack)", splitBack(true), nil, 380),
			liveState("compact: zoom between columns", splitBack(false, true), nil, 380),
		},
	},
	NavigationStack = {
		family = "navigation",
		cellWidth = 320,
		cellHeight = 200,
		alias = "(Facet) drill-down navigation",
		purpose = "Pushes detail screens with Back; a spring slide by default, or a crossfade.",
		alternatives = "TabView for peers.",
		scenarios = { "navigation_stack" },
		snippet = 'UI.NavigationStack { path = path, root = { title = "Garage", content = list }, destinations = { … } }',
		base = function(c)
			local path = c.cell("path", {})
			return {
				path = path,
				backLabel = "Back",
				Size = UDim2.fromScale(1, 1),
				root = {
					title = "Garage",
					content = function(): Instance
						return c.UI.Button {
							label = "Open car",
							onActivate = function()
								path:set({ { id = "car", value = "Rally 7" } })
								c.log("push car")()
							end,
						}
					end,
				},
				destinations = {
					car = {
						title = "Car",
						content = function(entry): Instance
							return c.UI.Button { label = `Drive {entry and entry.value or "?"}` }
						end,
					},
				},
			}
		end,
		axes = { axis("transition", { DEFAULT, false }, false) },
		states = {
			state("crossfade 0.3 s", { transition = { seconds = 0.3 } }),
			liveState("page owns its header", function(c: Context)
				local path = c.cell("path", {})
				return {
					chrome = "hidden",
					destinations = {
						car = {
							chrome = "hidden",
							initialFocus = "Drive",
							content = function(): Instance
								return c.UI.VStack {
									width = "fill",
									height = "fill",
									c.UI.Text { text = "My page header", textRole = "heading" },
									c.UI.Button {
										label = "Back",
										onActivate = function()
											path:set({})
										end,
									},
									c.UI.Button "Drive" { label = "Drive (initialFocus selects it)" },
									c.UI.Text {
										text = "This page uses the whole stack rectangle. Back also uses Escape, B or a right swipe from the left edge.",
										TextWrapped = true,
									},
								}
							end,
						},
					},
				}
			end, false),
		},
	},
	NavBar = {
		family = "navigation",
		cellWidth = 360,
		alias = "HeaderBar (Leading · Content · Trailing · Actions)",
		purpose = "A header row with back, title and leading/centre/trailing slots.",
		alternatives = "A plain HStack when there is no navigation.",
		scenarios = { "overlays" },
		snippet = 'UI.NavBar { title = "Garage", onBack = back, trailing = tools }',
		base = function(c)
			return {
				title = "Garage",
				onBack = c.log("onBack"),
				backLabel = "Back",
				trailing = c.UI.Button { label = "Edit", appearance = "utility", onActivate = c.log("edit") },
				Size = UDim2.fromScale(1, 0),
			}
		end,
		axes = { axis("surface", { DEFAULT, "surface", "panel", "pane" }) },
		states = {
			state("heading title size", { titleSize = "heading" }),
			state("wide gap + padding", { gap = 24, padding = 16 }),
			state("long title", { title = LONG }),
			state("no back", { onBack = NONE }),
			cellState("back from a cell", "onBack", "navBack", true),
			liveState("leading slot", function(c: Context)
				return { leading = c.UI.Label { title = "Garage", icon = "settings", presentation = "iconOnly" } }
			end),
			liveState("centre slot", function(c: Context)
				local spec: T.StringSinglePickerSpec = {
					selected = c.cell("navSeg", "a"),
					style = "segmented",
					options = { { value = "a", label = "Cars" }, { value = "b", label = "Parts" } },
				}
				return { center = c.UI.Picker(spec) }
			end),
		},
	},
	PageView = {
		family = "navigation",
		cellWidth = 360,
		cellHeight = 220,
		alias = "(Facet) paged carousel",
		purpose = "Swipeable pages with indicators, summary and previous/next controls.",
		alternatives = "Pagination for result pages.",
		scenarios = { "page_view" },
		snippet = 'UI.PageView { selection = page, pages = { { id = "a", label = "A", content = view } } }',
		base = require("./page_view_demo"),
		axes = {},
		states = {
			state(
				"rotating carousel",
				{ autoAdvanceSeconds = 20, scrollWheel = true, controls = false, summary = false }
			),
			state("no summary", { summary = false }),
			state("no controls", { controls = false }),
			state("no indicators", { indicators = false }),
			state("overlay indicators", { indicatorPlacement = "overlay", summary = false, controls = false }),
			state(
				"overlay indicators over full-bleed content",
				{ indicatorPlacement = "overlay", indicatorInset = false, summary = false, controls = false }
			),
		},
	},
	StepIndicator = {
		family = "navigation",
		cellWidth = 420,
		alias = "(Facet) workflow steps",
		purpose = "Shows progress through a multi-step workflow; steps may be navigable or in error.",
		alternatives = "Stepper is a numeric control, not this.",
		scenarios = { "steps" },
		snippet = "UI.StepIndicator { steps = steps, current = current, onSelect = select }",
		base = function(c)
			local current, logSelect = c.cell("current", "ship"), c.log("onSelect")
			return {
				steps = items {
					{ id = "cart", label = "Cart", state = "complete", navigable = true },
					{ id = "ship", label = "Shipping", description = "Address and speed", navigable = true },
					{ id = "pay", label = "Payment", state = "error", navigable = true },
					{ id = "review", label = "Review", enabled = false },
				},
				current = current,
				onSelect = function(id)
					current:set(id)
					logSelect(id)
				end,
				Size = UDim2.fromScale(1, 0),
			}
		end,
		axes = { SIZES, axis("sizing", { "fill", "hug" }) },
		states = {
			DISABLED,
			state("list label (narrow)", { listLabel = "All steps", Size = UDim2.fromOffset(200, 0) }),
			state("diagnostics table", { controls = {} }),
		},
	},
	DisclosureGroup = {
		family = "navigation",
		cellWidth = 280,
		alias = "Accordion (Item · Root) · Outline row",
		purpose = "Shows and hides a section of content under a labelled header.",
		alternatives = "CollapsibleView for a single expandable panel with its own chrome.",
		scenarios = { "containers", "collapsible_view" },
		snippet = 'UI.DisclosureGroup { label = "Race rules", expanded = open, outsideDismiss = true, content = body }',
		base = function(c)
			return {
				label = "Race rules",
				expanded = c.cell("expanded", true),
				content = function(): Instance
					local t1: T.ToggleCellProps =
						{ label = "Collisions", value = c.cell("collisions", true), Size = UDim2.fromScale(1, 0) }
					local t2: T.ToggleCellProps =
						{ label = "Catch-up boost", value = c.cell("boost", false), Size = UDim2.fromScale(1, 0) }
					local body: StackProps = {
						width = "fill",
						gap = "xs",
						c.UI.Toggle(t1),
						c.UI.Toggle(t2),
						wrapText(
							c.UI,
							"Laps and items follow the track's defaults unless a host changes them.",
							"secondary"
						),
					}
					return c.UI.VStack(body)
				end,
				Size = UDim2.fromScale(1, 0),
			}
		end,
		axes = {
			axis("appearance", { "plain", "contained", "divided", "outline" }),
			axis("chevronPosition", { "leading", "trailing" }),
		},
		states = {
			DISABLED,
			cellState("collapsed", "expanded", "shut", false),
			state("description", { description = "Three settings" }),
			state("icon", { icon = "settings" }),
			state("outline row type + indent", { textSize = "label", indent = "m" }),
			logState("toggle reported", { "onToggle" }),
			state("single-open group", { singleOpen = true }, false),
		},
		make = function(UI: FacetControls, p: DisclosureLabProps, c: Context): Instance
			if not p.singleOpen then
				return UI.DisclosureGroup(p)
			end
			p.singleOpen = nil
			local sections, cells = { "Rules", "Rewards", "Credits" }, {}
			for _, name in sections do
				cells[name] = c.cell(`open{name}`, name == "Rules")
			end
			local list: StackProps = { width = "fill", gap = "xs" }
			for _, name in sections do
				local spec = table.clone(p)
				spec.label, spec.expanded = name, cells[name]
				spec.onToggle = function(open)
					if open then
						c.app.runtime:batch(function()
							for other, cell in cells do
								if other ~= name then
									cell:set(false)
								end
							end
						end)
					end
				end
				table.insert(list, UI.DisclosureGroup(spec))
			end
			return UI.VStack(list)
		end,
	},
	CollapsibleView = {
		family = "navigation",
		alias = "(Facet) collapsible panel",
		purpose = "A button that expands into a larger presented panel, restoring focus when it collapses.",
		alternatives = "DisclosureGroup inside lists.",
		scenarios = { "collapsible_view" },
		snippet = 'UI.CollapsibleView { label = "Filters", expanded = open, content = body }',
		base = function(c)
			return {
				label = "Filters",
				expanded = c.cell("expanded", false),
				content = function(): Instance
					return c.UI.VStack {
						gap = "s",
						padding = "m",
						c.UI.Text { text = "Panel content" },
						c.UI.Button "Apply" { label = "Apply" },
					}
				end,
			}
		end,
		axes = { axis("appearance", { "standard", "emphasis", "soft", "utility" }) },
		states = {
			liveState("native glyph", nativeGlyph),
			DISABLED,
			state("icon", { icon = "settings" }),
			state("dismiss button", { dismissButton = true }),
			state("outside dismissal disabled", { outsideDismiss = false }),
			state("selected", { selected = true }),
			state("initial focus: Apply", { initialFocus = "Apply" }),
			logState("activation reported", { "onActivate" }),
		},
	},
	Card = {
		family = "collections",
		cellWidth = 240,
		alias = "(Facet) media card with action reveal",
		purpose = "Artwork, title and caption with a primary action and a More menu revealed on hover/focus.",
		alternatives = "Image Button for a single action.",
		scenarios = { "cards", "card_rail" },
		snippet = 'UI.Card { image = art, title = "Coast", primaryAction = { label = "Play", onActivate = play } }',
		base = function(c)
			return {
				image = ART,
				title = "Coastal Circuit",
				caption = "12 playing",
				onActivate = c.log("onActivate"),
				primaryAction = { label = "Play", icon = "flag", onActivate = c.log("play") },
				menu = { items = menuItems(c), label = "More" },
				Size = UDim2.fromScale(1, 0),
			}
		end,
		axes = { axis("reveal", { "automatic", "always" }), axis("ringTarget", { "card", "media" }) },
		states = {
			DISABLED,
			state("long title", { title = LONG }),
			state("square artwork", { imageAspectRatio = 1 }),
			state("fit framing", { imageFraming = "fit" }),
			state("informational (no body action)", { onActivate = NONE }),
			state("no actions (ends at the body)", { primaryAction = NONE, menu = NONE }),
			state("badges", {
				badges = {
					leading = { label = "Rare", status = "accent" },
					trailing = { label = "Owned", status = "success", icon = "checkmark" },
				},
			}),
			liveState("3D artwork", function(c: Context)
				return {
					artwork = function()
						return c.UI.Stage { camera = CFrame.lookAt(Vector3.new(4, 3, 6), Vector3.zero) }
					end,
				}
			end),
			state("controls table", { controls = {} }),
			state("row layout", { layout = "row", menu = NONE }, nil, 420),
			state(
				"row layout, action beside the title",
				{ layout = "row", reveal = "always", menu = NONE, onActivate = NONE },
				false,
				420
			),
			state(
				"row layout, glyph for the picture",
				{ image = NONE, glyph = "star", layout = "row", menu = NONE },
				nil,
				420
			),
			state("row of cards", { row = true }, false, 740),
		},
		demonstrates = { "browseTarget" },
		make = function(UI: FacetControls, p: CardLabProps, c: Context): Instance
			if not p.row then
				return UI.Card(p)
			end
			p.row = nil
			local cards: T.GridProps = {
				gap = "m",
				columns = c.Facet.adaptive.columnsFor(720, 200, 16),
				cellHeight = 240,
				Size = UDim2.fromOffset(720, 0),
			}
			for i, name in { "Coastal Circuit", "Canyon Run", "City Loop" } do
				local spec = table.clone(p)
				spec.title, spec.onActivate = name, c.log(`open {i}`)
				spec.primaryAction = { label = "Play", onActivate = c.log(`play {i}`) }
				table.insert(cards, UI.Card(spec))
			end
			return UI.Grid(cards)
		end,
	},
	CellEditor = {
		family = "collections",
		cellWidth = 280,
		cellHeight = 90,
		purpose = "A row label that becomes a text field while renaming, with durable drafts and commit validation.",
		alternatives = "TextInput for immediate text changes.",
		scenarios = { "table_virtualized" },
		snippet = 'UI.CellEditor { editor = "text", value = name, draft = draft, onChange = save }',
		base = function(c)
			local value = c.cell("value", "Coast")
			return {
				editor = "text",
				label = "File name",
				value = value,
				draft = c.cell("draft", nil),
				onChange = function(v)
					value:set(v)
				end,
				Size = UDim2.fromScale(1, 1),
			}
		end,
		states = {
			DISABLED,
			state("pending", { busy = true }),
			state("custom edit action", { editLabel = "Edit title" }),
			cellState("renaming", "editing", "cellEditing", true),
			state("validation", {
				validate = function(v)
					return if v == "" then "Enter a name." else nil
				end,
			}),
			changeState(
				"number",
				"onChange",
				"number",
				10,
				"value",
				{ editor = "number", min = 0, max = 100, step = 1 }
			),
			changeState("menu", "onChange", "menu", "Blue", "value", {
				editor = "menu",
				draft = NONE,
				options = { { value = "Blue", label = "Blue" }, { value = "Coral", label = "Coral" } },
			}),
			changeState("toggle", "onChange", "flag", true, "value", { editor = "toggle", draft = NONE }),
		},
	},
	Table = {
		family = "collections",
		demonstrates = {
			"selectionFrom",
			"selectionIndicator",
			"rowActions",
			"focusPolicy",
			"initialFocus",
			"autoFocus",
			"wrapFocus",
			"maxRetained",
			"onReachEnd",
		},
		cellWidth = 460,
		cellHeight = 260,
		alias = "(Facet) table",
		purpose = "Columns with sorting, resizing, selection, reorder, row actions, priority collapse and virtualization.",
		alternatives = "VirtualList for a single column.",
		scenarios = { "table_virtualized", "row_actions", "collections" },
		snippet = 'UI.Table { from = rows, key = "id", columns = { { id = "name", label = "Track", value = … } } }',
		base = function(c)
			return {
				from = c.cell("rows", ROWS),
				key = "id",
				columns = items {
					{
						id = "name",
						label = "Track",
						value = function(r)
							return r.name
						end,
					},
					{
						id = "laps",
						label = "Laps",
						width = 72,
						priority = 2,
						value = function(r)
							return r.laps
						end,
					},
				},
				Size = UDim2.fromScale(1, 1),
			}
		end,
		axes = { axis("selectionMode", { "none", "single", "multiple" }, false) },
		states = {
			state("no focus restore", { restoreFocus = false }),
			liveState("copy rows by dragging into this collection", transferState),
			liveState("custom cell render", function(c: Context)
				return {
					columns = items {
						{
							id = "name",
							label = "Track",
							render = function(current: ReadOnlyValue<Row>): GuiObject
								return c.UI.Text {
									text = function(use: Use)
										return `▸ {use(current).name}`
									end,
								}
							end,
						},
						{
							id = "laps",
							label = "Laps",
							width = 72,
							value = function(r)
								return r.laps
							end,
						},
					},
				}
			end),
			state("tall rows, header 56, gap 4", { itemSize = 56, headerHeight = 56, gap = 4 }),
			liveState("sorted (controlled)", function(c: Context)
				local sort = c.cell("sort", { column = "laps", direction = "descending" })
				return {
					sort = sort,
					onSortChange = function(s)
						sort:set(s)
						c.log("onSortChange")(s.column, s.direction)
					end,
				}
			end),
			changeState("widths (controlled)", "onWidthsChange", "widths", { name = 220, laps = 90 }, "widths", {
				columns = items {
					{
						id = "name",
						label = "Track",
						minWidth = 120,
						maxWidth = 320,
						value = function(r)
							return r.name
						end,
					},
					{
						id = "laps",
						label = "Laps",
						resizable = false,
						sortable = false,
						value = function(r)
							return r.laps
						end,
					},
				},
			}),
			state("page scrolls (all rows)", { scrolls = false, Size = UDim2.fromScale(1, 0) }),
			state("alternating rows", { alternatingRows = true }),
			liveState("reorderable (drag label)", function(c: Context)
				local rows = c.cell("rows", ROWS)
				return {
					reorderable = true,
					movable = function(r)
						return r.id ~= "1"
					end,
					onReorder = reorderRows(c, rows),
					dragLabel = function(r)
						return r.name
					end,
					from = rows,
				}
			end),
			liveState("reorder + delete (drag, Delete key; Edit on touch/pad)", function(c: Context)
				local rows = c.cell("editRows", ROWS)
				return {
					from = rows,
					selectionMode = "multiple",
					reorderable = true,
					onReorder = reorderRows(c, rows),
					deletable = true,
					rowDeletable = function(r)
						return r.id ~= "1"
					end,
					onDelete = deleteRows(c, rows),
				}
			end),
			liveState("activation + edit mode", function(c: Context)
				return {
					selectionMode = "single",
					onActivate = c.log("onActivate"),
					editing = c.cell("tableEditing", true),
				}
			end),
			liveState("row actions", function(c: Context)
				return {
					rowActions = function()
						return {
							trailing = {
								{
									id = "delete",
									label = "Delete",
									icon = "trash",
									role = "destructive",
									onActivate = c.log("delete"),
								},
							},
						}
					end,
				}
			end),
			changeState(
				"selection (controlled), row 3 unselectable, row 4 disabled",
				"onSelectionChange",
				"selected",
				{ ["2"] = true },
				"selection",
				{
					selectionMode = "multiple",
					selectable = function(r)
						return r.id ~= "3"
					end,
					disabled = function(r)
						return r.id == "4"
					end,
				}
			),
			state("no header", { header = false }),
			state("windowed, overscan 1", { mode = "windowed", overscan = 1 }),
			state("measured rows", { measure = true }),
			state("snap to rows", { snap = "item" }),
			state("follows the end", { follow = "end", followThreshold = 24, arrival = "rise" }),
			state("rebuilt rows", { recycle = false, arrival = "rise" }),
			liveState("status + controls + focus", function(c: Context)
				return { status = emptyStatus(c), controls = {}, focus = {} }
			end),
			state("measured map", { measured = { ["1"] = 72 } }),
			state("reduced motion", { reducedMotion = true }),
			liveState("editable cells", function(c: Context)
				local rows = c.cell("editRows", {
					{ id = "1", name = "Coastal Circuit", laps = 3, night = false, surface = "road" },
					{ id = "2", name = "Canyon Run", laps = 5, night = true, surface = "dirt" },
					{ id = "3", name = "City Loop", laps = 4, night = false, surface = "road" },
				})
				return {
					from = rows,
					columns = items {
						{ id = "name", label = "Track", editor = "text", editLabel = "Rename track" },
						{ id = "laps", label = "Laps", width = 96, editor = "number", min = 1, max = 9, step = 1 },
						{
							id = "night",
							label = "Night",
							width = 64,
							editor = "toggle",
							editable = function(item)
								return item.id ~= "2"
							end,
						},
						{
							id = "surface",
							label = "Surface",
							width = 110,
							editor = "menu",
							options = { { value = "road", label = "Road" }, { value = "dirt", label = "Dirt" } },
						},
					},
					onCellChange = function(key, column, value)
						local nextRows = {}
						for _, row in rows:peek() do
							if row.id == key then
								row = table.clone(row)
								row[column] = value
							end
							table.insert(nextRows, row)
						end
						rows:set(nextRows)
						c.log("onCellChange")(key, column, value)
					end,
				}
			end),
			cellState("empty", "from", "none", {}),
		},
	},
	VirtualList = {
		family = "collections",
		demonstrates = VIRTUAL_DEMOS,
		cellWidth = 280,
		cellHeight = 220,
		alias = "List",
		purpose = "Windowed rows for large data; selection, reorder, row focus and native scroll.",
		alternatives = "A plain VStack for a few rows.",
		scenarios = { "collection_demo", "card_rail", "collections" },
		snippet = 'UI.VirtualList { from = rows, key = "id", render = function(current) … end }',
		base = function(c)
			return {
				from = c.cell("rows", ROWS),
				key = "id",
				itemSize = 44,
				Size = UDim2.fromScale(1, 1),
				onActivate = function(r: Row)
					c.log("onActivate")(r.name)
				end,
				render = function(current: ReadOnlyValue<Row>): GuiObject
					return c.UI.Text {
						text = function(use: Use)
							return use(current).name
						end,
						Size = UDim2.new(1, 0, 0, 44),
					}
				end,
			}
		end,
		axes = {
			axis("selectionMode", { "none", "single", "multiple" }, false),
			axis("snap", { "none", "item" }, false),
			axis("mode", { "windowed", "all" }, false),
		},
		states = {
			state("no focus restore", { restoreFocus = false }),
			state("content clipped", { contentOverflow = "clip" }),
			state("content visible", { contentOverflow = "visible" }),
			state("at most 260 by 160 px", { maxWidth = 260, maxHeight = 160 }),
			state("grows with weight 1", { grow = 1 }),
			liveState("copy rows by dragging into this collection", transferState),
			state("no reorder autoscroll", { reorderable = true, autoscroll = false }),
			state("focus stays on the index", { focusPolicy = "index" }),
			state(
				"cards rail",
				{ direction = "horizontal", itemSize = "cards", cards = { perView = 2, peek = 24 } },
				false
			),
			state("horizontal", { direction = "horizontal", itemSize = 120 }),
			state("measured rows", { measure = true }),
			state("gap 8, overscan 3", { gap = 8, overscan = 3 }),
			state("follows the end", { follow = "end", followThreshold = 24, arrival = "rise" }),
			state("rebuilt rows", { recycle = false }),
			changeState("selection reported", "onSelectionChange", "selection", {}, "selection"),
			liveState("reorder (row 1 fixed)", function(c: Context)
				local rows = c.cell("rows", ROWS)
				return {
					from = rows,
					reorderable = true,
					onReorder = reorderRows(c, rows),
					movable = function(r)
						return r.id ~= "1"
					end,
					dragLabel = function(r)
						return r.name
					end,
				}
			end),
			liveState("reorder + delete (caller Edit)", function(c: Context)
				local rows = c.cell("listEditRows", ROWS)
				return {
					from = rows,
					selectionMode = "multiple",
					reorderable = true,
					onReorder = reorderRows(c, rows),
					deletable = true,
					editing = c.cell("listEditing", false),
					onDelete = deleteRows(c, rows),
				}
			end),
			liveState("row focus + wrap", function(_: Context): Properties
				return { focus = {}, initialFocus = "2", autoFocus = false, wrapFocus = true }
			end),
			state("row 3 unselectable, row 4 disabled", {
				selectionMode = "single",
				selectable = function(r)
					return r.id ~= "3"
				end,
				disabled = function(r)
					return r.id == "4"
				end,
			}),
			logState("reach end reported", { "onReachEnd" }),
			liveState("status + controls", function(c: Context)
				return { status = emptyStatus(c), controls = {}, maxRetained = 8 }
			end),
			state("measured map", { measured = { ["1"] = 72 } }),
			state("reduced motion", { reducedMotion = true }),
			state("cross gap 4", { crossGap = 4 }),
		},
	},
	VirtualGrid = {
		family = "collections",
		demonstrates = VIRTUAL_DEMOS,
		cellWidth = 460,
		cellHeight = 148,
		alias = "Grid (virtualized)",
		purpose = "Windowed grid of cells for large collections.",
		alternatives = "UI.Grid for a few cells.",
		scenarios = { "virtual_grid", "virtual_hgrid", "cards" },
		snippet = 'UI.VirtualGrid { from = games, key = "id", columns = 3, itemSize = 208, render = … }',
		base = function(c)
			return {
				from = c.cell("rows", ROWS),
				key = "id",
				columns = 3,
				itemSize = 64,
				gap = 8,
				Size = UDim2.fromScale(1, 1),
				onActivate = function(r: Row)
					c.log("onActivate")(r.name)
				end,
				render = function(current: ReadOnlyValue<Row>): GuiObject
					return c.UI.Button {
						label = function(use: Use)
							return use(current).name
						end,
						Size = UDim2.fromScale(1, 1),
					}
				end,
			}
		end,
		axes = { axis("columns", { 3, 2, 1 }), axis("snap", { "none", "item" }, false) },
		states = {
			state("no focus restore", { restoreFocus = false }),
			state("rebuilt rows", { recycle = false }),
			state("content clipped", { contentOverflow = "clip" }),
			state("content visible", { contentOverflow = "visible" }),
			state("at most 260 by 160 px", { maxWidth = 260, maxHeight = 160 }),
			state("grows with weight 1", { grow = 1 }),
			liveState("copy rows by dragging into this collection", transferState),
			state("horizontal", { direction = "horizontal", columns = 2, itemSize = 140 }, false),
			state("cross gap 16", { crossGap = 16 }),
			liveState("hug", require("./hug_state")(ROWS, NONE)),
			liveState("selected cards", require("./card_selection_state")(ART)),
			state("minColumns 2", { columns = NONE, minColumnWidth = 260, minColumns = 2 }, false),
		},
	},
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
				UI.VStack "Detail" { gap = "xs", UI.Button { label = "Detail one" }, UI.Button { label = "Detail two" } },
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
			local shown = c.Compose.cell({} :: { { n: number, spec: T.ToastSpec } })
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
	adjustable = {
		host = "HStack",
		family = "inputs",
		alias = "Adjustable game control",
		purpose = "A game control takes the Slider's key and pad adjustment: shoulders, Comma/Period and arrows.",
		snippet = 'UI.adjustable(row, { onAdjust = turn, axis = "none", repeats = true })',
		demonstrates = { "onAdjust", "canAdjust", "enabled", "disabled", "busy" },
		base = EMPTY,
		axes = { axis("axis", { "horizontal", "vertical", "none" }) },
		states = { state("repeats when held", { repeats = true }) },
		make = function(UI: FacetControls, p: T.AdjustableOptions, c: Context): Instance
			local angle, readout = 0, UI.Text { text = "0°" } :: TextLabel
			local row = UI.HStack { gap = "xs", UI.Button { label = "Dial" }, readout }
			UI.adjustable(row, {
				axis = p.axis,
				repeats = p.repeats,
				onAdjust = function(direction)
					angle += direction * 15
					readout.Text = `{angle}°`
					c.log("onAdjust")(direction)
				end,
			})
			return row
		end,
	},
	feedback = {
		host = "VStack",
		family = "inputs",
		alias = "Haptic feedback",
		purpose = "Plays a named feedback kind on the engine HapticEffect: selection, impact, success, warning or error.",
		snippet = 'UI.feedback("success")',
		base = EMPTY,
		axes = { axis("kind", { "selection", "impact", "success", "warning", "error" }) },
		make = function(UI: FacetControls, p: { kind: T.HapticKind? }, c: Context): Instance
			local kind = p.kind or "success"
			return UI.VStack {
				gap = "xs",
				UI.Button {
					label = `Play {kind}`,
					onActivate = function()
						UI.feedback(kind)
						c.log("feedback")(kind)
					end,
				},
				UI.Button { label = `Press plays {kind}`, haptic = kind },
			}
		end,
	},
	responder = {
		host = "VStack",
		family = "navigation",
		alias = "First responder",
		purpose = "A passive surface leaves Tab and Space to the game until the player selects or taps into it.",
		snippet = "UI.responder(hud, { gameplayGuard = true })",
		demonstrates = { "passive", "gameplayGuard", "traversalWrap" },
		base = EMPTY,
		make = function(UI: FacetControls, _: Properties, c: Context): Instance
			local hud = UI.VStack { gap = "xs", UI.Button { label = "Map" }, UI.Button { label = "Bag" } }
			local responder = UI.responder(hud, { passive = true, gameplayGuard = true, traversalWrap = false })
			return UI.VStack {
				gap = "xs",
				UI.Button {
					label = "Engage",
					onActivate = function()
						responder.engage()
						c.log("engaged")(true)
					end,
				},
				hud,
			}
		end,
	},
	scrollTo = {
		host = "ScrollView",
		family = "layout",
		alias = "Scroll to top / bottom",
		purpose = "Moves a ScrollingFrame to a position (animated unless reduced motion).",
		alternatives = "scrollToVisible to reveal a node.",
		snippet = 'UI.scrollTo(frame, "bottom")',
		base = EMPTY,
		axes = { axis("position", { "top", "bottom" }) },
		states = { state("instant", { animated = false }) },
		make = function(UI: FacetControls, p: { position: ("top" | "bottom")?, animated: boolean? }): Instance
			local list: T.ScrollViewProps = { Name = "List", width = 220, height = 140, gap = "xs" }
			for i = 1, 20 do
				table.insert(list, UI.Text { text = `Line {i}` })
			end
			local view = UI.ScrollView(list)
			return UI.VStack {
				gap = "xs",
				UI.Button {
					label = `Scroll to {p.position or "top"}`,
					onActivate = function()
						UI.scrollTo(view, p.position or "top", { animated = p.animated })
					end,
				},
				view,
			}
		end,
	},
	scrollToVisible = {
		host = "ScrollView",
		family = "layout",
		alias = "Scroll into view",
		purpose = "Brings a node (or a rect of it) into view through every scrolling ancestor.",
		alternatives = "scrollTo for a fixed position.",
		snippet = "UI.scrollToVisible(node)",
		base = EMPTY,
		axes = { axis("target", { 5, 15, 20 }) },
		states = { state("instant", { animated = false }) },
		make = function(UI: FacetControls, p: { target: number?, animated: boolean? }): Instance
			local target
			local list: T.ScrollViewProps = { width = 220, height = 140, gap = "xs" }
			for i = 1, 20 do
				local line = UI.Text { text = `Line {i}` }
				if i == (p.target or 5) then
					target = line
				end
				table.insert(list, line)
			end
			return UI.VStack {
				gap = "xs",
				UI.Button {
					label = `Reveal line {p.target or 5}`,
					onActivate = function()
						UI.scrollToVisible(assert(target), nil, { animated = p.animated })
					end,
				},
				UI.ScrollView(list),
			}
		end,
	},
	Text = {
		family = "layout",
		alias = "Text",
		purpose = "Text with type roles, secondary role, wrap, truncation (end or middle), fit, rich text, direction and tint.",
		alternatives = "Label for icon + title.",
		scenarios = { "text_degrade", "text_controls" },
		snippet = 'UI.Text { text = "Hello", textRole = "body" }',
		base = function()
			return { text = "The quick brown fox" }
		end,
		axes = {
			axis("textRole", { "caption", "label", "body", "control", "strong", "numeral", "heading", "title" }),
			axis("role", { "content", "secondary" }),
		},
		states = {
			state("reveal auto (marquee)", { text = LONG, reveal = "auto", Size = UDim2.fromOffset(200, 24) }),
			state("discloses a truncated value", { text = LONG, disclose = true, Size = UDim2.fromOffset(200, 24) }),
			state("accent tint", { tint = Color3.fromRGB(60, 94, 246) }),
			state(
				"grows between 120 and 240 px",
				{ text = LONG, wrap = true, grow = 1, minWidth = 120, maxWidth = 240 }
			),
			state("centred", merged(fixed(220), { textAlign = "center" })),
			state("wraps", merged(fixed(220), { text = LONG, wrap = true })),
			state("truncate end", merged(fixed(220, 24), { text = LONG, truncate = "end" })),
			state("rich", { rich = true, text = "Plain, <b>bold</b> and <i>italic</i>" }),
			state("at most 2 lines", { text = LONG .. ". " .. LONG, lines = 2, Size = UDim2.fromOffset(220, 0) }),
			state(
				"truncate middle",
				{ text = "Coastal circuit — practice lap 14", truncate = "middle", Size = UDim2.fromOffset(160, 0) }
			),
			state("size 22 px", { textSize = 22, textRole = NONE }),
			state(
				"fit to box",
				{ textSize = { fit = { cap = "title", floor = "caption" } }, Size = UDim2.fromOffset(160, 40) },
				false
			),
			state("right to left", { text = "مرحبا بالعالم", direction = "rtl" }),
		},
		valid = function(p: Properties)
			return not (p.textSize ~= nil and type(p.textSize) == "string" and p.textRole ~= nil)
		end,
	},
	environment = require("./environment_page"),
	themeFinish = require("./finish_page"),
	worldAnchor = {
		host = "RadialMenu",
		family = "facet",
		alias = "World anchor (RadialMenu / markers)",
		purpose = "Projects a world object to a screen anchor each frame after the camera moves, for a RadialMenu anchor or a marker.",
		alternatives = "A GuiObject anchor for on-screen UI.",
		scenarios = { "world_markers", "radial_menu" },
		snippet = "local binding = UI.worldAnchor({ target = crate }); binding.anchor",
		base = EMPTY,
		axes = { axis("offscreen", { "hide", "retain" }) },
		states = { state("occlusion ray", { occlusion = true }), state("padding 0.5", { padding = 0.5 }) },
		make = function(UI: FacetControls, p: T.WorldAnchorOptions, c: Context): Instance
			local part: Part? = workspace:FindFirstChild("LabAnchorPart") :: Part?
			if part == nil then
				local created = Instance.new("Part")
				created.Name, created.Anchored = "LabAnchorPart", true
				created.Size, created.Position, created.Parent = Vector3.new(4, 4, 4), Vector3.new(0, 4, -20), workspace
				part = created
			end
			local binding = UI.worldAnchor({
				target = assert(part) :: BasePart,
				offscreen = p.offscreen,
				occlusion = p.occlusion,
				padding = p.padding,
				camera = workspace.CurrentCamera,
			})
			c.Compose.cleanup(binding.dispose)
			return UI.Text {
				text = function(use: Use)
					local a = use(binding.anchor)
					return `x {math.floor(a.x or 0)} y {math.floor(a.y or 0)} clearance {math.floor(a.clearance or 0)} visible {tostring(
						a.visible
					)} onscreen {tostring(a.onscreen)}`
				end,
			}
		end,
		demonstrates = { "target", "offscreen", "occlusion", "padding", "camera" },
		surface = "UI.worldAnchor",
	},
	gameplayInput = {
		host = "VStack",
		family = "navigation",
		alias = "Gameplay input gate",
		purpose = "Turns gameplay input off while a modal surface or a focused text field owns input, and restores it afterwards.",
		alternatives = "environment.gameplaySuspended to pause the game itself.",
		snippet = "UI.gameplayInput(driving, { enabled = inVehicle })",
		demonstrates = { "enabled" },
		base = EMPTY,
		make = function(UI: FacetControls, _: Properties, c: Context): Instance
			local wanted, live, open = c.Compose.cell(true), c.Compose.cell(true), c.Compose.cell(false)
			UI.gameplayInput(function(enabled: boolean)
				live:set(enabled)
			end, { enabled = wanted })
			local body: StackProps = {
				gap = "xs",
				UI.Text {
					text = function(use: Use)
						return `Gameplay input is {if use(live) then "on" else "off"}`
					end,
				},
				UI.Toggle { label = "The game wants input", value = wanted },
				UI.TextInput { value = c.Compose.cell(""), placeholder = "Focus here to own input" },
				UI.Button {
					label = "Open a dialog",
					onActivate = function()
						open:set(true)
					end,
				},
				UI.Dialog {
					isPresented = open,
					title = "UI owns input",
					content = function(): Instance
						return UI.Text { text = "Close this with Back or Escape." }
					end,
				},
			}
			return UI.VStack(body)
		end,
	},
	Compose = {
		facet = true,
		family = "facet",
		alias = "Structure (show · switch · keyed · presence)",
		purpose = "Compose mounts and unmounts tree parts: a condition, keyed branch, keyed list and exit phase.",
		alternatives = "Visible = false when the node must keep its place.",
		snippet = "Compose.show(loaded, content, placeholder) · Compose.switch(mode, { a = …, b = … }) · Compose.keyed { from, key, render } · Compose.presence(open, build, { exit })",
		surface = "Facet.Compose",
		base = EMPTY,
		axes = { axis("structure", { "show", "switch", "keyed", "presence" }) },
		states = {},
		make = function(UI: FacetControls, p: Properties, c: Context): Instance
			local Compose, kind = c.Compose, p.structure or "show"
			if kind == "show" then
				local loaded = Compose.cell(false)
				local toggle: T.ToggleCellProps = { label = "Loaded", value = loaded }
				local body: StackProps = {
					gap = "s",
					UI.Toggle(toggle),
					Compose.show(loaded, function()
						return UI.Text { text = "Coastal Circuit · 3 laps" }
					end, function()
						return UI.Skeleton {
							form = "line",
							Size = UDim2.fromOffset(180, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
						}
					end),
				}
				return UI.VStack(body)
			elseif kind == "switch" then
				local mode = Compose.cell("road")
				local picker: T.StringSinglePickerSpec = {
					selected = mode,
					style = "segmented",
					options = { { value = "road", label = "Road" }, { value = "rally", label = "Rally" } },
				}
				local body: StackProps = {
					gap = "s",
					UI.Picker(picker),
					Compose.switch(mode, {
						road = function()
							return UI.Text { text = "Smooth tarmac" }
						end,
						rally = function()
							return UI.Badge { label = "Gravel", appearance = "status", status = "warning" }
						end,
					}),
				}
				return UI.VStack(body)
			elseif kind == "keyed" then
				local listCell = Compose.cell({ ROWS[1], ROWS[2], ROWS[3] })
				local body: StackProps = {
					gap = "xs",
					UI.Button {
						label = "Rotate",
						controlSize = "compact",
						onActivate = function()
							local list = table.clone(listCell:peek())
							table.insert(list, assert(table.remove(list, 1)))
							listCell:set(list)
						end,
					},
					Compose.keyed({
						from = listCell,
						key = function(item: Row): string
							return item.id
						end,
						render = function(value: ReadOnlyValue<Row>, index: ReadOnlyValue<number>): GuiObject
							return UI.Text {
								LayoutOrder = index,
								text = function(use: Use)
									return `{use(value).name} · {use(value).laps} laps`
								end,
							}
						end,
					}),
				}
				return UI.VStack(body)
			end
			local open = Compose.cell(true)
			local toggle: T.ToggleCellProps = { label = "Shown", value = open }
			local body: StackProps = {
				gap = "s",
				UI.Toggle(toggle),
				Compose.presence(open, function(phase)
					local fade = c.app.runtime.tween(function(use: Use)
						return if use(phase.exiting) then 1 else 0
					end, { seconds = 0.3 })
					return UI.Text { text = "I fade out before I leave", TextTransparency = fade }
				end, {
					exit = function()
						local done = Compose.cell(false)
						task.delay(0.3, function()
							done:set(true)
						end)
						local completed: ReadOnlyValue<boolean> = done
						return { completed = completed }
					end,
				}),
			}
			return UI.VStack(body)
		end,
	},
	Motion = {
		facet = true,
		family = "facet",
		alias = "Motion (runtime.tween · runtime.spring)",
		purpose = "Compose motion on any bound property: a tween with easing or a spring; reduced motion is an option.",
		alternatives = "The controls' own motion needs nothing.",
		scenarios = { "component_motion", "with_animation", "time_curves" },
		snippet = "Size = runtime.spring(function(use: Use) return use(open) and 1 or 0 end, { period = 0.3 })",
		surface = "app.runtime.tween / app.runtime.spring",
		base = EMPTY,
		axes = { axis("kind", { "tween", "spring" }), axis("reducedMotion", { false, true }) },
		states = {},
		make = function(UI: FacetControls, p: Properties, c: Context): Instance
			local runtime, at, reduced = c.app.runtime, c.Compose.cell(false), c.Compose.cell(p.reducedMotion == true)
			local function body(use: Use): number
				return if use(at) then 1 else 0
			end
			local motion: ReadOnlyValue<number> = if p.kind == "spring"
				then runtime.spring(body, { period = 0.4, damping = 0.6, reducedMotion = reduced })
				else runtime.tween(
					body,
					{ seconds = 0.4, ease = c.Compose.easing.outQuad, reducedMotion = reduced }
				)
			local track = UI.ZStack {
				width = 300,
				height = 40,
				UI.Badge {
					label = "●",
					appearance = "status",
					status = "accent",
					Position = function(use: Use)
						return UDim2.new(use(motion) * 0.8, 0, 0, 0)
					end,
				},
			}
			track:AddTag("facet-track")
			return UI.VStack {
				gap = "s",
				UI.Button {
					label = "Move",
					onActivate = function()
						at:set(not at:peek())
					end,
				},
				track,
			}
		end,
	},
	adaptive = {
		facet = true,
		family = "facet",
		cellWidth = 360,
		alias = "Facet.adaptive (pure decisions)",
		purpose = "Size class, height class, orientation, axis and column decisions from numbers, never a device name.",
		alternatives = "UI.environment for the live facts these decide from.",
		surface = "Facet.adaptive",
		snippet = "Facet.adaptive.sizeClass(width) · axisFor(width) · columnsFor(available, 200, 16)",
		base = EMPTY,
		axes = { axis("width", { 360, 700, 1200 }) },
		states = {},
		make = function(UI: FacetControls, p: { width: number? }, c: Context): Instance
			local a, w = c.Facet.adaptive, p.width or 360
			return wrapText(
				UI,
				`sizeClass({w}) = {a.sizeClass(w)} · heightClass({w}) = {a.heightClass(w)} · orientationFor({w}, 600) = {a.orientationFor(
					w,
					600
				)} · axisFor = {a.axisFor(w)} · columnsFor(…, 200, 16) = {a.columnsFor(w, 200, 16)} · atLeast regular = {tostring(
					a.sizeClassAtLeast(a.sizeClass(w), "regular")
				)} · breakpoints {a.BREAKPOINTS.regular}/{a.BREAKPOINTS.wide}`
			)
		end,
	},
	civilDate = {
		facet = true,
		family = "facet",
		cellWidth = 360,
		alias = "Facet.civilDate (calendar arithmetic)",
		purpose = "Civil dates with no time zone: arithmetic, words (format/parse in a locale) and fixed-offset instants.",
		alternatives = "DateTimePicker for the player's choice.",
		surface = "Facet.civilDate",
		snippet = "civil.format(civil.addDays({ year = 2026, month = 2, day = 27 }, 3))",
		base = EMPTY,
		axes = { axis("order", { "mdy", "dmy", "ymd" }) },
		states = {},
		make = function(UI: FacetControls, p: { order: ("mdy" | "dmy" | "ymd")? }, c: Context): Instance
			local civil, d: T.CivilDate = c.Facet.civilDate, { year = 2026, month = 2, day = 27 }
			local locale: T.CivilLocale = { order = p.order or "mdy", separator = "/" }
			local parsed, why = civil.parse("02/30/2026")
			return wrapText(
				UI,
				table.concat({
					`format(+3 days) = {civil.format(civil.addDays(d, 3), locale)}`,
					`addMonths(Jan 31, 1) = {civil.format(
						civil.addMonths({ year = 2026, month = 1, day = 31 }, 1),
						locale
					)}`,
					`weekday = {civil.weekday(d)} · isLeap(2028) = {tostring(civil.isLeap(2028))} · daysIn(Feb) = {civil.daysIn(
						2026,
						2
					)}`,
					`parse("02/30/2026") = {tostring(parsed)} ({tostring(why)})`,
					`formatTime 14:05 (12h) = {civil.formatTime(
						{ year = 2026, month = 1, day = 1, hour = 14, minute = 5 },
						12
					)}`,
				}, "\n")
			)
		end,
	},
	ButtonGroup = {
		recipe = true,
		family = "actions",
		alias = "ButtonGroup",
		purpose = "Two or three related actions in one row or column.",
		alternatives = "Dialog/Sheet `actions` inside an overlay; a Menu for many actions.",
		snippet = 'UI.HStack { gap = "s", UI.Button { label = "Cancel" }, UI.Button { label = "Save", appearance = "emphasis" } }',
		base = EMPTY,
		axes = { axis("axis", { "x", "y" }), axis("sizing", { "fit", "fill" }), axis("count", { 2, 3 }) },
		states = {},
		make = function(UI: FacetControls, p: { sizing: string?, axis: string?, count: number? }, c: Context): Instance
			local grow = p.sizing == "fill"
			local function button(spec: T.ButtonProps)
				if grow then
					table.insert(spec, UI.fill())
				end
				return UI.Button(spec)
			end
			local group: StackProps = {
				gap = "s",
				width = if grow then 320 else "hug",
				align = if grow and p.axis == "y" then "stretch" else nil,
				button({ label = "Cancel", onActivate = c.log("cancel") }),
				button({ label = "Save", appearance = "emphasis" :: string, onActivate = c.log("save") }),
			}
			if p.count == 3 then
				table.insert(
					group,
					button({
						label = "Delete",
						role = "destructive",
						appearance = "utility",
						onActivate = c.log("delete"),
					})
				)
			end
			return if p.axis == "y" then UI.VStack(group) else UI.HStack(group)
		end,
	},
	CheckboxGroup = {
		recipe = true,
		family = "selection",
		alias = "CheckboxGroup",
		purpose = "A legend over independent checkboxes sharing one rung and side.",
		alternatives = "Picker radioGroup when exactly one may be chosen.",
		snippet = 'UI.VStack { UI.Text { text = "Show" }, UI.Toggle { presentation = "checkbox", … }, … }',
		base = EMPTY,
		axes = { SIZES, axis("indicatorPosition", { "leading", "trailing" }), axis("layout", { "column", "wrap" }) },
		states = { DISABLED, state("hints", { hints = true }) },
		make = function(UI: FacetControls, p: FieldGroupProps, c: Context): Instance
			return fieldGroup(UI, p, c, "checkbox")
		end,
	},
	ToggleGroup = {
		recipe = true,
		family = "selection",
		alias = "ToggleGroup",
		purpose = "A legend over switches sharing one rung and side.",
		alternatives = "CheckboxGroup for choices applied later.",
		snippet = 'UI.VStack { UI.Text { text = "Audio" }, UI.Toggle { label = "Music", value = music }, … }',
		base = EMPTY,
		axes = { SIZES, axis("indicatorPosition", { "leading", "trailing" }), axis("layout", { "column", "wrap" }) },
		states = { DISABLED, state("hints", { hints = true }) },
		make = function(UI: FacetControls, p: FieldGroupProps, c: Context): Instance
			return fieldGroup(UI, p, c, "switch")
		end,
	},
	ChipGroup = {
		recipe = true,
		family = "selection",
		alias = "ChipGroup",
		purpose = "Filter chips in a wrapping block or one scrolling rail.",
		alternatives = "Picker segmented for one exclusive choice.",
		snippet = 'UI.HStack { wrap = true, gap = "s", UI.Chip { label = "Rain", selected = rain }, … }',
		base = EMPTY,
		axes = { axis("layout", { "wrap", "scroll" }), SIZES },
		states = { DISABLED },
		make = function(UI: FacetControls, p: ControlStateProps & { layout: string? }, c: Context): Instance
			local chips: { GuiObject } = {}
			for _, tag in { "Rain", "Night", "Mirror", "Reverse", "Traffic", "Fog" } do
				local spec: T.ChipCellProps = {
					label = tag,
					selected = c.cell(`chip{tag}`, tag == "Night"),
					controlSize = p.controlSize,
					enabled = p.enabled,
				}
				table.insert(chips, UI.Chip(spec))
			end
			if p.layout == "scroll" then
				return UI.ScrollView { axis = "x", gap = "s", width = 240, height = 56, table.unpack(chips) }
			end
			return UI.HStack { wrap = true, gap = "s", width = 240, table.unpack(chips) }
		end,
	},
	HeaderBarActions = {
		recipe = true,
		family = "navigation",
		title = "HeaderBar.Actions",
		cellWidth = 360,
		alias = "HeaderBar.Actions",
		purpose = "A header's trailing row of icon actions: an HStack of icon Buttons in NavBar `trailing`.",
		alternatives = "A More Menu when there are more than three actions.",
		snippet = 'UI.NavBar { title = "Garage", trailing = UI.HStack { UI.Button { label = "Edit", icon = "edit", shape = "circle" }, … } }',
		base = EMPTY,
		axes = { axis("count", { 1, 2, 3 }) },
		states = {},
		make = function(UI: FacetControls, p: { count: number? }, c: Context): Instance
			local row: StackProps = { gap = "xs" }
			for i, icon in { "settings", "edit", "flag" } do
				if i <= (p.count or 1) then
					table.insert(
						row,
						UI.Button {
							label = icon,
							icon = icon,
							shape = "circle",
							appearance = "utility",
							onActivate = c.log(`action {icon}`),
						}
					)
				end
			end
			return UI.NavBar { title = "Garage", trailing = UI.HStack(row) :: GuiObject, Size = UDim2.fromScale(1, 0) }
		end,
	},
	Empty = {
		recipe = true,
		family = "status",
		cellWidth = 280,
		alias = "Empty state",
		purpose = "A region placeholder: icon, title, message and one next action.",
		alternatives = "Skeleton while loading; Notice for a transient condition.",
		snippet = 'UI.VStack { align = "center", UI.Label { icon = "flag", … }, UI.Text { … }, UI.Button { appearance = "soft" } }',
		base = EMPTY,
		axes = { axis("kind", { "empty", "no results", "failed" }) },
		states = {},
		make = function(UI: FacetControls, p: Properties, c: Context): Instance
			local copy = ({
				empty = { "flag", "No tracks yet", "Create one to race it with friends.", "Create" },
				["no results"] = { "menu", "No matches", "Nothing matches your filters.", "Clear search" },
				failed = { "status.warning", "Couldn't load", "Check your connection and try again.", "Retry" },
			})[p.kind or "empty"]
			return UI.VStack {
				width = "fill",
				align = "center",
				gap = "s",
				padding = "m",
				UI.Label { title = copy[2], icon = copy[1], presentation = "iconOnly", iconSize = 32 },
				UI.Text { text = copy[2], textRole = "strong", textAlign = "center" },
				wrapText(UI, copy[3], "secondary", nil, "center"),
				UI.Button { label = copy[4], appearance = "soft", onActivate = c.log(copy[4]) },
			}
		end,
	},
	Tooltip = {
		recipe = true,
		family = "overlays",
		alias = "Tooltip",
		purpose = "Hover/focus help: `help` on a Button (title, body, shortcut, edge, align). Nothing on touch, by design.",
		alternatives = "Callout to teach a feature; Popover for interactive content.",
		snippet = 'UI.Button { label = "Plus", help = { title = "Laps", body = "Adds a lap", shortcut = { { "L" } } } }',
		base = EMPTY,
		axes = { axis("edge", { "bottom", "top", "leading", "trailing" }), axis("align", { "start", "center", "end" }) },
		states = { state("one sentence", { plain = true }, false) },
		make = function(
			UI: FacetControls,
			p: {
				plain: boolean?,
				edge: ("top" | "bottom" | "leading" | "trailing")?,
				align: ("start" | "center" | "end")?,
			},
			c: Context
		): Instance
			if p.plain then
				return UI.Button { label = "Plus", help = "Adds a lap", onActivate = c.log("plus") }
			end
			return UI.Button {
				label = "Plus",
				onActivate = c.log("plus"),
				help = {
					title = "Laps",
					body = "Adds a lap to the race.",
					shortcut = { { "L" } },
					edge = p.edge,
					align = p.align,
				},
			}
		end,
	},
	SearchForm = {
		recipe = true,
		family = "inputs",
		title = "Search",
		cellWidth = 280,
		alias = "SearchInput (search form)",
		purpose = 'A search field filtering a list live: `TextInput { presentation = "search" }` has the leading mark and a clear button.',
		alternatives = "ComboBox to pick one suggestion; Picker with `query` for a searchable choice.",
		scenarios = { "text_controls" },
		snippet = 'UI.TextInput { presentation = "search", value = query, onCommit = run }',
		base = EMPTY,
		axes = { FIELD_APPEARANCE, SIZES, CORNERS },
		states = { DISABLED },
		make = function(
			UI: FacetControls,
			p: ControlStateProps & { appearance: string?, corners: ("pill" | "square")? },
			c: Context
		): Instance
			local query = c.cell("query", "")
			local function matches(use: Use, row: Row): boolean
				local q = string.lower(use(query))
				return q == "" or string.find(string.lower(row.name), q, 1, true) ~= nil
			end
			local list: StackProps = { width = "fill", gap = "xs" }
			for _, row in ROWS do
				table.insert(
					list,
					UI.Text {
						text = `{row.name} · {row.laps} laps`,
						Visible = function(use: Use)
							return matches(use, row)
						end,
					}
				)
			end
			local search: T.TextInputCellProps = {
				presentation = "search",
				value = query,
				placeholder = "Search tracks",
				clearButton = true,
				onCommit = c.log("onCommit"),
				appearance = p.appearance,
				controlSize = p.controlSize,
				corners = p.corners,
				enabled = p.enabled,
				Size = UDim2.fromScale(1, 0),
			}
			local body: StackProps = {
				width = "fill",
				gap = "s",
				UI.TextInput(search),
				UI.VStack(list),
				c.Compose.show(function(use: Use)
					for _, row in ROWS do
						if matches(use, row) then
							return false
						end
					end
					return true
				end, function()
					return UI.Text { text = "No tracks match", role = "secondary" }
				end),
			}
			return UI.VStack(body)
		end,
	},
	SettingsRows = {
		recipe = true,
		family = "selection",
		title = "Settings rows",
		cellWidth = 360,
		alias = "List (settings rows)",
		purpose = "Button, Toggle and Slider rows share one leading edge: a settings list from public row options.",
		alternatives = "Table for data.",
		snippet = 'UI.Button { row = { title = "Garage", value = "12" } } · UI.Toggle { row = { … } } · UI.Slider { row = { … } }',
		base = EMPTY,
		axes = { SIZES },
		states = { DISABLED },
		make = function(UI: FacetControls, p: ControlStateProps, c: Context): Instance
			local toggle: T.ToggleCellProps = {
				label = "Music",
				row = { description = "Plays in menus", icon = "edit" },
				value = c.cell("music", true),
				enabled = p.enabled,
				controlSize = p.controlSize,
			}
			local slider: T.SliderCellProps = {
				label = "Volume",
				row = { description = "Master", icon = "flag" },
				value = c.cell("volume", 60),
				min = 0,
				max = 100,
				enabled = p.enabled,
				Size = UDim2.fromScale(1, 0),
			}
			local body: StackProps = {
				width = "fill",
				gap = 0,
				UI.Button {
					label = "Garage",
					row = { description = "12 cars", icon = "settings", value = "Open" },
					onActivate = c.log("garage"),
					enabled = p.enabled,
					controlSize = p.controlSize,
				},
				UI.Divider {},
				UI.Toggle(toggle),
				UI.Divider {},
				UI.Slider(slider),
			}
			return UI.VStack(body)
		end,
	},
}

local kit: T.Kit = {
	SIZES = SIZES,
	DISABLED = DISABLED,
	ALIGN = ALIGN,
	DISTRIBUTE = DISTRIBUTE,
	GAP = GAP,
	DEFAULT = DEFAULT,
	NONE = NONE,
	ART = ART,
	EMPTY = EMPTY,
	plate = plate,
	stackDemo = stackDemo,
	strips = strips,
	state = state,
	liveState = liveState,
	axis = axis,
	Color3 = Color3,
	Enum = Enum,
	UDim2 = UDim2,
}
require("./catalog_groups")(PAGE_DATA, kit)
require("./catalog_layout")(PAGE_DATA, kit)
local outlines = require("./catalog_outline")(PAGE_DATA, kit)
PAGE_DATA.Outline = outlines.outline
local rewardPage: PageDefinition = outlines.rewardSequence

for _, name in { "VirtualList", "VirtualGrid", "Outline" } do
	table.insert(assert(PAGE_DATA[name].axes), axis("scrollReset", { "start", "once", "twice" }, false))
	table.insert(
		assert(PAGE_DATA[name].states),
		state("reserved key slot", {
			slots = if name == "Outline" then { "folder", "reserved" } else { "1", "reserved", "2" },
			slotControls = {},
		})
	)
end
for _, name in { "VirtualList", "VirtualGrid", "Table", "Outline" } do
	table.insert(
		assert(PAGE_DATA[name].states),
		liveState("drop a row onto another to copy its lap count", function(c: Context)
			local props = rowDropState(c)
			if name == "Table" then
				props.render = nil
			end
			return props
		end)
	)
end
for _, name in
	{
		"Screen",
		"Group",
		"VStack",
		"HStack",
		"ZStack",
		"ScrollView",
		"Grid",
		"AdaptiveStack",
		"ViewThatFits",
		"ErrorBoundary",
	}
do
	table.insert(
		assert(PAGE_DATA[name].states),
		state("width 480 capped at 280", { width = 480, maxWidth = 280, Size = NONE })
	)
end

PAGE_DATA.gestureArbiter = {
	host = "ScrollView",
	family = "layout",
	alias = "Shared gesture decision",
	purpose = "Keep a child drag and a parent pan from using the same contact.",
	alternatives = "ZoomView and draggable consult this policy directly.",
	snippet = "local gesture = UI.gestureArbiter(surface)",
	demonstrates = { "begin", "move", "claim", "get", "finish" },
	axes = {},
	states = {},
	make = function(UI: FacetControls, _: Properties, c: Context): Instance
		local surface = require("./container_transfer_demo")(UI, c.Host, c.Compose, c.types, { scrolled = true })
		UI.gestureArbiter(surface)
		return surface
	end,
}

PAGE_DATA.DiegeticScreen = require("./diegetic_demo")
PAGE_DATA.cameraRig = PAGE_DATA.DiegeticScreen
require("./game_hud_demo")(PAGE_DATA)
PAGE_DATA.Minimap = require("./minimap_demo").page
PAGE_DATA.ZoomView = require("./zoom_page")
PAGE_DATA.SpatialGrid = require("./spatial_grid_demo")
PAGE_DATA.CustomTransitions = require("./custom_transition_demo")
local travelPage: PageDefinition = {
	family = "layout",
	purpose = "Move one tile between clipped rows and show its destination.",
	alternatives = "Use Travel for every item slot change.",
	snippet = 'UI.Travel { destination = destination, path = "arc", content = Tile }',
	base = function(): Properties
		return { path = "arc", many = false, shuffle = false, recycle = false }
	end,
	axes = {
		axis("path", { "straight", "arc" }),
		axis("many", { false, true }),
		axis("shuffle", { false, true }),
		axis("recycle", { false, true }),
	},
	states = {
		state("recycled destinations", { recycle = true }),
		state("shuffle a row", { shuffle = true }),
		state("many items, same container", { many = true }),
		state("straight", { path = "straight" }),
		state("arc", { path = "arc" }),
	},
	make = function(UI: FacetControls, p: Properties, c: Context): Instance
		if p.recycle then
			return require("./travel_recycle_demo")(UI, c.Host, c.Compose)
		end
		local demo = require("./zoom_travel_demo")
		if p.shuffle then
			return demo.shuffle(UI, c.Host, c.Compose)
		elseif p.many then
			return demo.many(UI, c.Host, c.Compose)
		end
		return demo.travel(UI, c.Host, c.Compose, if p.path == "straight" then "straight" else "arc")
	end,
}
PAGE_DATA.Travel = travelPage
PAGE_DATA.RewardSequence = rewardPage
PAGE_DATA.sequence = rewardPage
PAGE_DATA.shake = require("./shake_demo")
local motionPages = require("./motion_pages")
PAGE_DATA.countUp, PAGE_DATA.follow, PAGE_DATA.toward = motionPages.countUp, motionPages.follow, motionPages.toward
PAGE_DATA.Flash = {
	family = "media",
	purpose = "Pulse or sweep over a GUI target.",
	alternatives = "Use a game-owned state for a lasting highlight.",
	snippet = "UI.Flash { target = slot, progress = progress }",
	axes = {},
	states = {},
	make = rewardPage.make,
}
PAGE_DATA.format = {
	facet = true,
	family = "media",
	purpose = "Read currency and XP totals in a HUD counter strip.",
	surface = "Facet.format",
	alternatives = "Use grouped for an exact wallet total.",
	snippet = "UI.Text { text = Facet.format.compact(93210) }",
	axes = {},
	states = {},
	make = function(_UI: FacetControls, _p: Properties, c: Context): Instance
		return require("./hud_demo").counters(c)
	end,
}
PAGE_DATA.Timer = {
	family = "media",
	purpose = "Track a round deadline and show its completion.",
	alternatives = "Use Facet.format.duration for a fixed duration.",
	snippet = "UI.Timer { deadline = roundDeadline, now = os.clock }",
	demonstrates = { "deadline", "start", "now", "onComplete", "textRole", "controls" },
	axes = { axis("hours", { false, true }), axis("elapsed", { false, true }) },
	states = {},
	make = function(_UI: FacetControls, p: Properties, c: Context): Instance
		return require("./hud_demo").timer(c, p.hours == true, p.elapsed == true)
	end,
}
PAGE_DATA.Stat = {
	family = "media",
	purpose = "Show a primary gameplay readout with prominent numeral hierarchy and automatic number formatting.",
	alternatives = "Use UI.Text for prose or UI.Badge for a short status pill.",
	snippet = 'UI.Stat { icon = "coin", label = "Coins", value = coins, surface = "panel" }',
	demonstrates = {
		"value",
		"label",
		"icon",
		"format",
		"decimals",
		"prefix",
		"suffix",
		"layout",
		"tier",
		"surface",
		"status",
	},
	axes = {
		axis("layout", { "stacked", "inline" }),
		axis("format", { "grouped", "compact", "integer", "duration" }),
		axis("tier", { "primary", "secondary" }),
	},
	states = {},
	make = function(_UI: FacetControls, p: Properties, c: Context): Instance
		local layout: "inline" | "stacked" = if p.layout == "inline" then "inline" else "stacked"
		local fmt: "grouped" | "compact" | "integer" | "duration" = if p.format == "compact"
			then "compact"
			elseif p.format == "integer" then "integer"
			elseif p.format == "duration" then "duration"
			else "grouped"
		local tier: ("primary" | "secondary")? = if p.tier == "primary"
			then "primary"
			elseif p.tier == "secondary" then "secondary"
			else nil
		return require("./hud_demo").stat(c, layout, fmt, tier)
	end,
}
PAGE_DATA.Typewriter = {
	family = "media",
	purpose = "Read an NPC dialogue line as it appears, or skip the reveal.",
	alternatives = "Use Text to show the full line at once.",
	snippet = "UI.Typewriter { text = dialogueLine, controls = reveal }",
	demonstrates = { "controls", "onRevealed" },
	axes = {},
	states = {},
	make = function(_UI: FacetControls, _p: Properties, c: Context): Instance
		return require("./hud_demo").dialogue(c)
	end,
}

local function kindOf(id: string, data: PageDefinition?, UI: { read [string]: unknown }): string
	if UI[id] ~= nil then
		return "control"
	end
	return if data and data.recipe then "recipe" elseif data and data.facet then "facet" else "stale"
end

export type Page = { id: string, title: string, family: string, kind: string, data: PageDefinition, helpers: { Page }? }

function catalog.build(UI: { read [string]: unknown })
	local pages: { [string]: Page }, missing: { string }, stale: { string }, ids: { string } = {}, {}, {}, {}
	for id in UI do
		table.insert(ids, id)
	end
	for id in PAGE_DATA do
		if UI[id] == nil then
			table.insert(ids, id)
		end
	end
	for _, id in ids do
		local data: PageDefinition? = PAGE_DATA[id]
		local kind = kindOf(id, data, UI)
		if kind == "stale" then
			table.insert(stale, id)
			continue
		end
		if data == nil then
			table.insert(missing, id)
			local fallback: PageDefinition = {
				family = "layout",
				purpose = "No lab data yet: a public capability the lab does not show (coverage fails).",
				axes = {},
				states = {},
			}
			data = fallback
		end
		local def = assert(data)
		pages[id] = { id = id, title = def.title or id, family = def.family, kind = kind, data = def }
	end
	for id, page in pages do
		local host = if page.data.host then pages[page.data.host] else nil
		if host then
			local helpers = host.helpers or {}
			host.helpers = helpers
			table.insert(helpers, page)
			table.sort(helpers, function(a: Page, b: Page)
				return a.id < b.id
			end)
			pages[id] = nil
		end
	end
	local families = {}
	for _, family in catalog.FAMILIES do
		local members: { Page } = {}
		for _, page in pages do
			if page.family == family.id then
				table.insert(members, page)
			end
		end
		table.sort(members, function(a, b)
			return string.lower(a.title) < string.lower(b.title)
		end)
		table.insert(families, { id = family.id, label = family.label, pages = members })
	end
	table.sort(missing)
	table.sort(stale)
	return { families = families, pages = pages, missing = missing, stale = stale }
end

catalog.PAGE_DATA = PAGE_DATA
return catalog
