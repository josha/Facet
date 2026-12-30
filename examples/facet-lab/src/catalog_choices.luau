--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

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

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local UDim2 = helpers.native.UDim2
	local Color3 = helpers.native.Color3
	local NONE = helpers.NONE
	local DEFAULT = helpers.DEFAULT
	local ART = helpers.ART
	local LONG = helpers.LONG
	local axis = helpers.axis
	local state = helpers.state
	local liveState = helpers.liveState
	local cellState = helpers.cellState
	local logState = helpers.logState
	local changeState = helpers.changeState
	local items = helpers.items
	local fixed = helpers.fixed
	local SIZES = helpers.SIZES
	local CORNERS = helpers.CORNERS
	local DISABLED = helpers.DISABLED
	local strips = helpers.strips
	local pages: { [string]: PageDefinition } = {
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
				cellState(
					"menu placeholder",
					"selected",
					"none",
					nil,
					{ style = "menu", placeholder = "Choose a mode" }
				),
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
						{
							value = "ada",
							label = "Ada Quill",
							avatar = { name = "Ada Quill" },
							sectionTitle = "Friends",
						},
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
				state(
					"long text",
					{ options = { { value = "a", label = LONG }, { value = "rally", label = "Rally" } } }
				),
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
	}
	return pages
end
