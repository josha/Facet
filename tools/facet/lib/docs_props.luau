--!strict
local Props = {}
local Reference = require("./docs_props_reference")
export type Option = Reference.Option

Props.ICONS_NODE = Reference.ICONS_NODE
Props.ICON_USES = Reference.ICON_USES
Props.iconNames = Reference.iconNames
Props.iconProblems = Reference.iconProblems
Props.icons = Reference.icons
Props.load = Reference.load
Props.render = Reference.render

local cellControls = Reference.cellControls
local loadOptions = Reference.loadOptions

local quickOptions = {
	"Composition gap padding rows topbar",
	"Region zone rank leading trailing mayDrop reveal label icon",
	"VStack width height maxWidth gap padding align distribute surface",
	"HStack width height maxWidth gap padding align distribute surface wrap",
	"ZStack width height padding alignH alignV",
	"AdaptiveStack width gap axis",
	"Grid width minCellWidth gap",
	"Spacer minLength",
	"Sheet title isPresented onPresentedChange placement width detents scrim actions closeButton content",
	"Dialog title isPresented onPresentedChange scrim content actions",
	"Popover isPresented onPresentedChange trigger source closeButton content",
	"Callout anchor title content steps actions closeButton onRetire",
	"NavigationStack path root destinations backLabel",
	"Card title caption image artwork glyph badges onActivate primaryAction reveal",
	"Stage content camera",
	"RadialMenu label items isPresented holdAction launcher",
	"Button label icon name appearance enabled selected shortcut onActivate onPointerDown onPointerUp",
	"Text text textRole wrap",
	"Stat value label icon format decimals prefix suffix layout surface status",
	"Label icon iconRole title",
	"Badge label status",
	"Picker options selected onChange style sizing",
	"Slider value min max step onChange label",
	"Toggle value onChange label presentation",
	"Chip label selected onToggle",
	"ProgressView value",
	"Avatar name userId icon",
	"TextInput value placeholder presentation",
	"Divider orientation axis",
}

local SKILL_ABBREVIATIONS = {
	{
		"(GuiObject | (GuiButton | TextButton | ImageButton) | GuiLabel | TextLabel | ImageLabel | Frame | ScrollingFrame | CanvasGroup | TextBox | ViewportFrame | VideoFrame)",
		"GuiObject",
	},
	{
		"(GuiButton | TextButton | ImageButton)",
		"GuiButton",
	},
	{
		'("medium" | "large" | "hug" | { read id: string, read fraction: number, read height: nil } | { read id: string, read fraction: nil, read height: number })',
		"Detent",
	},
	{
		'(number | ("xs" | "s" | "m" | "l" | "xl") | string)',
		"Space",
	},
	{
		'(number | "fill" | "hug")',
		"Size",
	},
	{
		'("start" | "center" | "end" | "stretch")',
		"Align",
	},
	{
		'("start" | "center" | "end" | "spaceBetween" | "spaceAround" | "spaceEvenly")',
		"Dist",
	},
	{
		'("surface" | "panel" | "pane")',
		"Surface",
	},
	{
		'("caption" | "label" | "body" | "heading" | "title" | "control" | "strong" | "numeral")',
		"TextRole",
	},
	{
		'("info" | "success" | "warning" | "error" | "danger" | "accent" | "neutral" | "contrast")',
		"Role",
	},
	{
		'("neutral" | "info" | "success" | "warning" | "error" | "danger" | "accent" | "voice" | "contrast")',
		"Status",
	},
	{
		'("topLeft" | "top" | "topRight" | "left" | "center" | "right" | "bottomLeft" | "bottom" | "bottomRight" | "topbar" | "action")',
		"Zone",
	},
	{
		'("automatic" | "adaptive" | "bottom" | "side" | "center")',
		"Placement",
	},
	{
		'("automatic" | "menu" | "navigationLink" | "segmented" | "inline" | "radioGroup" | "cards")',
		"PickerStyle",
	},
	{
		"(Instance | GuiObject | (() -> Instance)) | (() -> Child)",
		"Gui | () -> Child",
	},
	{
		"(Instance | GuiObject | (() -> Instance))",
		"Gui | () -> Instance",
	},
	{
		"(() -> Instance) | (() -> Child)",
		"() -> Child",
	},
	{
		"(( runtime: Runtime, world: WorldModel, live: ReadOnlyValue<boolean> ) -> (() -> ())?)",
		"(rt, world, live) -> (() -> ())?",
	},
	{
		'(("featureUsed" | "seen" | "dismissed" | "tapAway" | "action")) -> ()',
		"(reason: string) -> ()",
	},
	{
		"((InputObject?, number?) -> ())",
		"() -> ()",
	},
	{
		"((input: InputObject?) -> ())",
		"() -> ()",
	},
	{
		"(ValueString | Input<string?>)",
		"Str",
	},
	{
		"StatValue",
		"Num | Str",
	},
	{
		"ValueString",
		"Str",
	},
	{
		"ValueNumber",
		"Num",
	},
	{
		"ValueBoolean",
		"Bool",
	},
	{
		'(boolean | "dark" | "light" | "none")',
		"Scrim",
	},
	{
		"(Enum.KeyCode | ShortcutBinding)",
		"Shortcut",
	},
	{
		"read [number]: ",
		"",
	},
}

local function compactSkillType(signature: string): string
	local text = signature
	for _, pair in SKILL_ABBREVIATIONS do
		local from, to = pair[1], pair[2]
		local start = string.find(text, from, 1, true)
		while start ~= nil do
			text = string.sub(text, 1, start - 1) .. to .. string.sub(text, start + #from)
			start = string.find(text, from, start + #to, true)
		end
	end
	text = string.gsub(text, "Input<([^<>]+)>", "%1")
	text = string.gsub(text, "%(([^()|]+)%)%?", "%1?")
	return text
end

function Props.skill(root: string, source: string): string
	local options = loadOptions(root, true)
	local legend =
		'Props accept static values or reactive fns/cells (`(cell)` takes `C.cell(...)`, including `actions` on `Dialog`/`Sheet`/`Callout`). `Space`=num|`"xs"|"s"|"m"|"l"|"xl"`; `Size`=num|`"fill"`|`"hug"`; `Align`=`start|center|end|stretch`; `Dist`=`start|center|end|spaceBetween|spaceAround|spaceEvenly`; `Surface`=`surface|panel|pane`; `TextRole`=`caption|label|body|heading|title|control|strong|numeral`; `Zone`=`topLeft|top|topRight|left|center|right|bottomLeft|bottom|bottomRight|topbar|action`; `Placement`=`automatic|adaptive|bottom|side|center`; `Detent`=`medium|large|hug|{id,fraction|height}`; `Scrim`=`bool|"dark"|"light"|"none"`; `Shortcut`=`KeyCode|{key?,gamepad?,showHint?}`; `Action`/`DialogAction`=`{id,label,role?:"default"|"cancel"|"destructive",enabled?,onActivate}`; `PickerOption`=`{value,label,icon?}`; `RadialItem`=`{id,label,icon?,onSelect}`.'
	local rows = { legend, "", "| Control | Selected Facet props |", "| --- | --- |" }
	for _, selection in quickOptions do
		local fields = string.split(selection, " ")
		local control = assert(table.remove(fields, 1))
		local types: { [string]: string } = {}
		for _, option in assert(options[control], control) do
			types[option.name] = option.type
		end
		for index, field in fields do
			local signature = compactSkillType(assert(types[field], control .. "." .. field))
			fields[index] = "`" .. field .. ": " .. string.gsub(signature, "|", "\\|") .. "`"
		end
		local variant = if cellControls[control] then " (cell)" else ""
		table.insert(rows, "| `UI." .. control .. "`" .. variant .. " | " .. table.concat(fields, ", ") .. " |")
	end
	local names = Props.iconNames(root)
	local icons = ("### Valid `Icons.names` (%d public names)\n\n`%s`"):format(#names, table.concat(names, "`, `"))
	local start = assert((string.find(source, "### Core controls", 1, true)))
	local after = assert((string.find(source, "### Using controls", start, true)))
	local list = assert((string.find(source, "### Valid `Icons.names`", after, true)))
	local rest = assert((string.find(source, "\n## 1.", list, true)))
	return string.sub(source, 1, start - 1)
		.. "### Core controls\n\n"
		.. table.concat(rows, "\n")
		.. "\n\n"
		.. string.sub(source, after, list - 1)
		.. icons
		.. ". Register custom icons in your theme.\n"
		.. string.sub(source, rest)
end

return Props
