--!strict

local Schema = require("./controls_schema")
local Types = require("./types")

local schema, placeholder = Schema.schema, Schema.placeholder

local controls: { [string]: Types.ControlSpec } = {
	Button = {
		category = "Input",
		container = true,
		seeds = {},
		defaults = { appearance = "emphasis", label = "Continue" },
		fields = schema([[
			+6; label string 1; appearance =standard,emphasis,soft,utility,link,inverse 2; enabled boolean 3;
			icon string 4; corners =pill,square 5; subtitle string 12; hint string 13; trailingIcon string 14;
			image string 15 Image URI; imageAspectRatio number 16 Image ratio; imageFraming =fit,crop 17;
			compactLabel string 18; busy boolean 19; shape =rect,circle 20; role @role 21;
			disclose boolean 22 Disclosure indicator; textSize number 23; help json 24; row json 25 Row content;
			controlSize @size 26; cooldown json 35; charges number 36; MouseEnter event 37 Pointer entered;
			MouseLeave event 38 Pointer left; SelectionGained event 39 Focus gained; grow number 40
		]]),
	},
	CellEditor = {
		category = "Collections",
		state = "value",
		defaults = { editor = "text", value = "Name" },
		fields = schema("+4; editor =text 1; value string 2 Initial text; label string 3 Field label"),
	},
	Chip = {
		category = "Input",
		state = "selected",
		defaults = { label = "Adventure", selected = false },
		fields = schema([[
			+4; label string 1; icon string 2; selected boolean 3; subtitle string 10; hint string 11;
			trailingIcon string 12; image string 13 Image URI; imageAspectRatio number 14 Image ratio;
			imageFraming =fit,crop 15; compactLabel string 16; busy boolean 17; enabled boolean 18;
			shape =rect,circle 19; role @role 20; disclose boolean 21 Disclosure indicator; textSize number 22;
			help string 23; row json 24 Row content; controlSize @size 25
		]]),
	},
	ColorPicker = {
		category = "Input",
		state = "value",
		defaults = { label = "Accent color", style = "automatic", value = "#3B82F6" },
		fields = schema([[
			+8; value color 1 Initial color; label string 2; style =automatic,inline 3 Presentation;
			draft boolean 4 Apply and cancel; alpha number 5; readOnly boolean 6; modes json 7; enabled boolean 14;
			hint string 15; errorText string 16; requiredMark =required,optional 17 Requirement;
			appearance @field 18; corners =pill,square 19; controlSize @size 20; allowEmpty boolean 21;
			placeholder string 22
		]]),
	},
	DateTimePicker = {
		category = "Input",
		state = "value",
		defaults = {
			label = "Date",
			style = "automatic",
			value = { day = 30, hour = 0, minute = 0, month = 9, year = 2026 },
		},
		fields = schema([[
			+10; value json 1 Initial civil date; label string 2; style =automatic,inline 3 Presentation;
			time boolean 4 Include time; draft boolean 5 Apply and cancel; minuteStep number 6;
			weekStart number 7 Week starts; min json 8 Earliest date; max json 9 Latest date; enabled boolean 16;
			readOnly boolean 17; hint string 18; errorText string 19;
			requiredMark =required,optional 20 Requirement; appearance @field 21; corners =pill,square 22;
			controlSize @size 23; hourCycle number 24!default=12; placeholder string 25; referenceDate json 26;
			locale json 27 Date words
		]]),
	},
	LevelPicker = {
		category = "Input",
		state = "value",
		defaults = { count = 5, glyphs = { empty = "☆", filled = "★" }, segment = "bar", value = 3 },
		fields = schema([[
			+7; value number 1 Initial value; count number 2 Segments; segment =bar,glyph,image 3;
			images json 4 Segment images; glyphs json 5 Segment glyphs; allowZero boolean 6; readOnly boolean 13;
			enabled boolean 14; segmentSize =small,medium,large 15
		]]),
	},
	NumberInput = {
		category = "Input",
		state = "numericValue",
		defaults = { max = 100, min = 0, numericValue = 3 },
		fields = schema([[
			+5; numericValue number 1 Initial value; min number 2 Minimum; max number 3 Maximum; step number 4;
			enabled boolean 11; readOnly boolean 12; hint string 13; errorText string 14;
			requiredMark =required,optional 15 Requirement; appearance @field 16; corners =pill,square 17;
			label string 18; placeholder string 19; maxLength number 21 Maximum length; clearButton boolean 22;
			clearButtonMode @clear 23; selectOnFocus =none,all,end 24; precision number 25; stepButtons boolean 26;
			prefix string 27; suffix string 28; scrub boolean 29; controlSize @size 30
		]]),
	},
	Outline = {
		category = "Collections",
		container = true,
		nativeSize = true,
		defaults = {
			children = "children",
			from = {
				{ children = { { id = "child", label = "Child item" } }, id = "one", label = "Folder" },
				{ id = "two", label = "Second item" },
				{ id = "three", label = "Third item" },
			},
			gap = 6,
			itemSize = 44,
			key = "id",
			Size = { 0, 320, 0, 220 },
		},
		fields = schema([[
			+13; from json 1 Rows; children string 2 Children field; indent number 3 Indentation;
			key string 4 Identity field; itemSize number 5 Row height; gap number 6; overscan number 7;
			selectionMode @selection 8; reorderable boolean 9 Reorder rows; deletable boolean 10 Delete rows;
			editing boolean 19; measure boolean 20 Measure rows; reducedMotion boolean 21;
			follow =end,none 22 Follow additions; followThreshold number 23; snap =none,item 24 Snapping;
			autoscroll boolean 25 Drag scrolling; maxRetained number 26 Retained rows; focusPolicy =key,index 27;
			autoFocus boolean 28 Initial focus; wrapFocus boolean 29; initialFocus string 30 Initial focus key;
			grow number 40
		]]),
	},
	Rating = {
		category = "Input",
		state = "value",
		defaults = { count = 5, value = 4 },
		fields = schema([[
			+3; value number 1 Initial value; count number 2 Stars; readOnly boolean 9; enabled boolean 10;
			allowZero boolean 11; glyphs json 12 Star glyphs; starSize =small,medium,large 13
		]]),
	},
	RowActions = {
		category = "Collections",
		container = true,
		content = "content",
		seeds = { placeholder() },
		defaults = {
			trailing = {
				{ id = "archive", label = "Archive" },
				{ id = "delete", label = "Delete", role = "destructive" },
			},
		},
		fields = schema([[
			+6; leading json 1 Leading actions; trailing json 2 Trailing actions; actionWidth number 3;
			fullSwipe boolean 4; editing boolean 5; enabled boolean 12; reducedMotion boolean 13
		]]),
	},
	ShortcutHint = {
		category = "Input",
		defaults = { keys = { { "Ctrl", "S" } }, label = "Save" },
		fields = schema([[
			+4; keys json 1 Key combinations; label string 2; labelPosition =start,end 3; controlSize @size 10
		]]),
	},
	Slider = {
		category = "Input",
		state = "value",
		defaults = { max = 1, min = 0, value = 0.65 },
		fields = schema([[
			+5; value number 1 Initial value; min number 2 Minimum; max number 3 Maximum; step number 4;
			enabled boolean 11; label string 12; tapToPosition boolean 13 Tap to set; axis =x,y 14;
			thumb =always,auto,none 15; contained boolean 16; rotation number 17; thumbImage string 18;
			trackImage string 19; controlSize @size 20
		]]),
	},
	Stepper = {
		category = "Input",
		state = "value",
		defaults = { max = 10, min = 0, value = 3 },
		fields = schema([[
			+5; value number 1 Initial value; min number 2 Minimum; max number 3 Maximum; step number 4;
			enabled boolean 11; label string 12; repeatDelay number 13; repeatInterval number 14
		]]),
	},
	Table = {
		category = "Collections",
		container = true,
		nativeSize = true,
		defaults = {
			columns = {
				{ id = "label", label = "Player", width = 160 },
				{ id = "score", label = "Score", width = 100 },
			},
			from = {
				{ id = "one", label = "First item", score = 120 },
				{ id = "two", label = "Second item", score = 95 },
			},
			itemSize = 44,
			key = "id",
			Size = { 0, 320, 0, 240 },
		},
		fields = schema([[
			+10; from json 1 Rows; columns json 2; key string 3 Identity field; itemSize number 4 Row height;
			headerHeight number 5; header boolean 6 Show header; alternatingRows boolean 7; overscan number 16;
			gap number 17 Spacing; editing boolean 18; measure boolean 19 Measure rows; reducedMotion boolean 20;
			follow =end,none 21 Follow additions; followThreshold number 22; snap =none,item 23 Snapping;
			reorderable boolean 24 Reorder rows; deletable boolean 25 Delete rows; scrolls boolean 26 Scrollable;
			selectionMode @selection 27; rowActions json 30!perRow
		]]),
	},
	TextInput = {
		category = "Input",
		state = "value",
		defaults = { placeholder = "Your name", value = "" },
		fields = schema([[
			+7; value string 1 Initial text; placeholder string 2; label string 3 Field label; hint string 4;
			multiline boolean 5; clearButton boolean 6; enabled boolean 13; readOnly boolean 14;
			errorText string 15; requiredMark =required,optional 16 Requirement; appearance @field 17;
			corners =pill,square 18; visibleLines number 19; maxLength number 20 Maximum length;
			clearButtonMode @clear 21; selectOnFocus =none,all,end 22; presentation =plain,search 23;
			controlSize @size 24; onChange event 25 Text changed; Focused event 26; onCommit event 27 Committed;
			trailing content 27 Trailing content
		]]),
	},
	Toggle = {
		category = "Input",
		state = "value",
		defaults = { label = "Notifications", value = true },
		fields = schema([[
			+4; label string 1; value boolean 2 Initial value; presentation =switch,checkbox,button 3;
			subtitle string 10; hint string 11; trailingIcon string 12; image string 13 Image URI;
			imageAspectRatio number 14 Image ratio; imageFraming =fit,crop 15; compactLabel string 16;
			busy boolean 17; enabled boolean 18; shape =rect,circle 19; role @role 20;
			disclose boolean 21 Disclosure indicator; textSize number 22; help string 23; row json 24 Row content;
			mixed boolean 25 Mixed value; indicatorPosition =leading,trailing 26; controlSize @size 27;
			onChange event 28 Change requested
		]]),
	},
	VirtualGrid = {
		category = "Collections",
		container = true,
		nativeSize = true,
		defaults = {
			columns = 2,
			from = {
				{ id = "one", label = "First item" },
				{ id = "two", label = "Second item" },
				{ id = "three", label = "Third item" },
			},
			gap = 6,
			itemSize = 80,
			key = "id",
			Size = { 0, 320, 0, 220 },
		},
		fields = schema([[
			+10; from json 1 Items; key string 2 Identity field; itemSize number 3 Cell height; columns number 4;
			gap number 5; crossGap number 6 Column gap; selectionMode @selection 7; overscan number 16;
			editing boolean 17; measure boolean 18 Measure rows; reducedMotion boolean 19;
			follow =end,none 20 Follow additions; followThreshold number 21; snap =none,item 22 Snapping;
			reorderable boolean 23 Reorder rows; deletable boolean 24 Delete rows;
			autoscroll boolean 25 Drag scrolling; maxRetained number 26 Retained rows; focusPolicy =key,index 27;
			autoFocus boolean 28 Initial focus; wrapFocus boolean 29; initialFocus string 30 Initial focus key;
			maxWidth number 31 Maximum width; maxHeight number 32 Maximum height; grow number 40
		]]),
	},
	VirtualList = {
		category = "Collections",
		container = true,
		nativeSize = true,
		defaults = {
			from = {
				{ id = "one", label = "First item" },
				{ id = "two", label = "Second item" },
				{ id = "three", label = "Third item" },
			},
			gap = 6,
			itemSize = 44,
			key = "id",
			Size = { 0, 320, 0, 220 },
		},
		fields = schema([[
			+11; from json 1 Rows; key string 2 Identity field; itemSize number 3 Row height; gap number 4;
			overscan number 5; selectionMode @selection 6; reorderable boolean 7 Reorder rows;
			deletable boolean 8 Delete rows; editing boolean 17; measure boolean 18 Measure rows;
			reducedMotion boolean 19; follow =end,none 20 Follow additions; followThreshold number 21;
			snap =none,item 22 Snapping; autoscroll boolean 23 Drag scrolling; maxRetained number 24 Retained rows;
			focusPolicy =key,index 25; autoFocus boolean 26 Initial focus; wrapFocus boolean 27;
			initialFocus string 28 Initial focus key; grow number 40
		]]),
	},
	Vote = {
		category = "Input",
		state = "value",
		defaults = { summary = "Was this helpful?", value = "none" },
		fields = schema([[
			+4; value =up,down,none 1 Initial vote; summary string 2; readOnly boolean 3; controlSize @size 10
		]]),
	},
}

return controls
