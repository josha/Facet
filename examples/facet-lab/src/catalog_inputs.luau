--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type Use = T.Use
type Value<T> = T.Value<T>

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local UDim2 = helpers.native.UDim2
	local Color3 = helpers.native.Color3
	local Vector2 = helpers.native.Vector2
	local ColorSequence = helpers.native.ColorSequence
	local ColorSequenceKeypoint = helpers.native.ColorSequenceKeypoint
	local NONE = helpers.NONE
	local ART = helpers.ART
	local LONG = helpers.LONG
	local axis = helpers.axis
	local state = helpers.state
	local liveState = helpers.liveState
	local cellState = helpers.cellState
	local logState = helpers.logState
	local changeState = helpers.changeState
	local presentedState = helpers.presentedState
	local renderSlider = helpers.renderSlider
	local SIZES = helpers.SIZES
	local CORNERS = helpers.CORNERS
	local FIELD_APPEARANCE = helpers.FIELD_APPEARANCE
	local DISABLED = helpers.DISABLED
	local pages: { [string]: PageDefinition } = {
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
				return {
					label = "Volume",
					value = c.cell("value", 40),
					min = 0,
					max = 100,
					Size = UDim2.fromScale(1, 0),
				}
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
						Color3.fromRGB(220, 60, 60),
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
	}
	return pages
end
