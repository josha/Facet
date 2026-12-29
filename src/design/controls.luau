--!strict

local Design = require("../vendor/compose/src/design/types")
local Types = require("./types")

type Literal = Types.Literal
type Kind = { type: Design.FieldType, format: string?, options: string? }

local KINDS: { [string]: Kind } = {
	string = { type = "string" },
	number = { type = "number" },
	boolean = { type = "boolean" },
	event = { type = "event" },
	content = { type = "content" },
	color = { type = "color", format = "color" },
	json = { type = "value", format = "json" },
	extent = { type = "value", format = "extent" },
	inset = { type = "value", format = "padding" },
	spacing = { type = "choice", format = "spacing", options = "xs,s,m,l,xl" },
	padding = { type = "choice", format = "padding", options = "xs,s,m,l,xl" },
	["@size"] = { type = "choice", options = "xsmall,compact,regular,large" },
	["@align"] = { type = "choice", options = "start,center,end,stretch" },
	["@edges"] = { type = "choice", options = "start,center,end" },
	["@distribute"] = { type = "choice", options = "start,center,end,spaceBetween,spaceAround,spaceEvenly" },
	["@role"] = { type = "choice", options = "default,cancel,destructive,onIndicator" },
	["@status"] = { type = "choice", options = "neutral,info,success,warning,error,accent" },
	["@field"] = { type = "choice", options = "standard,contrast,utility" },
	["@selection"] = { type = "choice", options = "none,single,multiple" },
	["@indicator"] = { type = "choice", options = "automatic,pill,underline,none" },
	["@corners"] = { type = "choice", options = "pill,square,control,panel" },
	["@clear"] = { type = "choice", options = "never,always,whileEditing,unlessEditing" },
}
local NATIVE = "BackgroundColor3 color 0 Background color; BackgroundTransparency number 1; Visible boolean 2; "
	.. "Rotation number 3; ClipsDescendants boolean 4 Clip contents; LayoutOrder number 5"

local function humanize(key: string): string
	local rest = string.gsub(string.sub(key, 2), "%u", function(letter: string): string
		return " " .. string.lower(letter)
	end)
	return string.upper(string.sub(key, 1, 1)) .. rest
end

local function schema(source: string): { [string]: Types.FieldSpec }
	local fields: { [string]: Types.FieldSpec } = {}
	local native, entries = string.match(source, "^%s*%+(%d+);(.*)$")
	for entry in string.gmatch(entries or source, "[^;]+") do
		local key, kind, order, flags, label = string.match(entry, "^%s*(%w+) (%S+) (%d+)(%S*) ?(.-)%s*$")
		assert(key and kind and flags and label, "Malformed design field: " .. entry)
		local listed = string.match(kind, "^=(.+)$")
		local spec: Kind = if listed then { type = "choice", options = listed } else KINDS[kind]
		fields[key] = {
			type = spec.type,
			label = if label == "" then humanize(key) else label,
			order = assert(tonumber(order), entry),
			options = if spec.options then string.split(spec.options, ",") else nil,
			format = spec.format,
			default = tonumber(string.match(flags, "!default=(%d+)")),
			perRow = if string.find(flags, "!perRow", 1, true) then true else nil,
			tokens = if string.find(flags, "!tokens", 1, true) then true else nil,
		}
	end
	if native then
		for key, field in schema(NATIVE) do
			field.order += assert(tonumber(native))
			fields[key] = field
		end
	end
	return fields
end

local function seed(kind: string, props: { [string]: Literal }, children: { Types.Seed }): Types.Seed
	return { kind = kind, props = props, children = children }
end

local function placeholder(): Types.Seed
	return seed("Text", { text = "Make this content yours", wrap = true }, {})
end

local controls: { [string]: Types.ControlSpec } = {
	AdaptiveStack = {
		category = "Layout",
		container = true,
		defaults = { gap = "s" },
		fields = schema([[
			+6; width extent 1; height extent 2; gap spacing 3 Spacing; padding padding 4; align @align 5 Alignment;
			maxWidth number 12 Maximum width; distribute @distribute 13 Distribution; axis =x,y 14;
			maxHeight number 17 Maximum height; grow number 40
		]]),
	},
	Alert = {
		category = "Overlays",
		state = "isPresented",
		defaults = {
			actions = { { id = "okay", label = "Continue" } },
			isPresented = true,
			message = "Make this moment yours.",
			severity = "information",
			title = "Ready to continue?",
		},
		fields = schema([[
			+8; isPresented boolean 1 Presented; title string 2; message string 3; actions json 4;
			severity =information,warning,critical 5; surface =dialog,fullScreen 6; maxWidth number 7 Maximum width;
			icon string 14; padding number 15
		]]),
	},
	AsyncImage = {
		category = "Content",
		nativeSize = true,
		defaults = { failureLabel = "Image unavailable", height = 140, source = "rbxassetid://0", width = 240 },
		fields = schema([[
			+7; source string 1 Image URI; failureLabel string 2; dimmed boolean 3; width number 4; height number 5;
			imageProperties json 6
		]]),
	},
	Avatar = {
		category = "Content",
		defaults = { diameter = 52, name = "Alex", presence = "online" },
		fields = schema([[
			+9; name string 1; image string 2 Image URI; userId number 3 User ID;
			presence =online,away,busy,offline,inExperience 4; diameter number 5; presenceMark boolean 6;
			form =standard,icon 7; icon string 8; presenceLabel string 15; backplate boolean 16;
			background =surface,surfaceStrong,control,contentStrong,accent,success,warning,danger 17 Background role;
			controlSize @size 18
		]]),
	},
	AvatarGroup = {
		category = "Content",
		defaults = {
			diameter = 40,
			items = { { id = "alex", name = "Alex" }, { id = "sam", name = "Sam" }, { id = "jo", name = "Jo" } },
			max = 3,
		},
		fields = schema([[
			+6; items json 1 People; max number 2 Maximum visible; diameter number 3; layout =stacked,spread 4;
			overflow =count,ellipsis 5; form =standard,icon 12; overflowLabel string 13; controlSize @size 14
		]]),
	},
	Badge = {
		category = "Status",
		defaults = { label = "NEW", status = "success" },
		fields = schema([[
			+3; label string 1; status @status 2; icon string 9; iconPosition =leading,trailing 10;
			appearance =standard,status,utility 11; controlSize @size 12
		]]),
	},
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
	Callout = {
		category = "Overlays",
		container = true,
		content = "content",
		state = "isPresented",
		anchor = "anchor",
		seeds = { placeholder() },
		defaults = { anchorLabel = "Explore", closeButton = true, isPresented = true, title = "A new possibility" },
		fields = schema([[
			+7; isPresented boolean 1 Presented; title string 2; anchorLabel string 3; closeButton boolean 4;
			edge =top,bottom 5; align =leading,center,trailing 6 Alignment; dismissLabel string 13;
			priority number 14; seen boolean 15; featureUsed boolean 16; sessions number 17;
			afterSessions number 18 Show after sessions; steps json 19 Step progress; media json 20;
			actions json 21
		]]),
	},
	Card = {
		category = "Content",
		container = true,
		content = "artwork",
		defaults = {
			caption = "Your next adventure starts here.",
			image = "rbxassetid://0",
			imageAspectRatio = 1.6,
			title = "A place worth discovering",
		},
		fields = schema([[
			+8; title string 1; caption string 2; image string 3 Image URI; imageAspectRatio number 4 Artwork ratio;
			imageFraming =fit,crop 5; reveal =automatic,always 6; enabled boolean 7; primaryAction json 14;
			menu json 15; ringTarget =card,media 16 Focus ring target; glyph string 17; layout =stack,row 18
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
	CollapsibleView = {
		category = "Navigation",
		container = true,
		content = "content",
		state = "expanded",
		seeds = { placeholder() },
		defaults = { expanded = false, label = "Expand content" },
		fields = schema([[
			+5; label string 1; expanded boolean 2; dismissButton boolean 3;
			appearance =standard,emphasis,soft,utility 4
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
	ComboBox = {
		category = "Navigation",
		states = { "value", "text" },
		defaults = {
			options = { { label = "First option", value = "first" }, { label = "Second option", value = "second" } },
			placeholder = "Choose or type",
			text = "First option",
			value = "first",
		},
		fields = schema([[
			+6; value string 1 Initial value; text string 2 Initial text; options json 3; placeholder string 4;
			commitOnFocusLost boolean 5 Commit on blur; enabled boolean 12
		]]),
	},
	Composition = {
		category = "Layout",
		container = true,
		seeds = {
			seed("Region", { rank = 1, zone = "center" }, { placeholder() }),
		},
		defaults = { gap = "m", padding = "m" },
		fields = schema("+4; gap spacing 1; padding padding 2; topbar boolean 3 Top bar"),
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
	Dialog = {
		category = "Overlays",
		container = true,
		content = "content",
		state = "isPresented",
		seeds = { placeholder() },
		defaults = { actionLabel = "Continue", closeButton = true, isPresented = true, title = "Make it yours" },
		fields = schema([[
			+7; isPresented boolean 1 Presented; title string 2; actionLabel string 3; closeButton boolean 4;
			width =automatic,narrow,wide 5; actionLayout =automatic,row,stacked 6; actions json 13;
			contentSelectable boolean 14 Selectable content; hero json 15 Hero image;
			presentation =automatic,inset 16; bodyHeight =fill 17
		]]),
	},
	DisclosureGroup = {
		category = "Navigation",
		container = true,
		content = "content",
		state = "expanded",
		seeds = { placeholder() },
		defaults = { appearance = "contained", expanded = true, label = "More details" },
		fields = schema([[
			+6; label string 1; description string 2; expanded boolean 3; appearance =plain,contained,divided,outline 4;
			chevronPosition =leading,trailing 5; enabled boolean 12; icon string 13; textSize number 14;
			indent spacing 15
		]]),
	},
	Divider = {
		category = "Layout",
		defaults = {},
		fields = schema("+1; axis =x,y 7; thickness number 8; appearance =standard,strong 9"),
	},
	ErrorBoundary = {
		category = "Layout",
		container = true,
		seeds = { placeholder() },
		defaults = { width = "fill" },
		fields = schema("+2; width extent 1; height extent 8; maxWidth number 9 Maximum width"),
	},
	Grid = {
		category = "Layout",
		container = true,
		defaults = { cellHeight = 72, columns = 2, gap = "s" },
		fields = schema([[
			+4; columns number 1; gap spacing 2 Spacing; cellHeight number 3; width extent 10; height extent 11;
			maxWidth number 12 Maximum width; padding padding 13; rowGap spacing 14 Row spacing;
			aspectRatio number 15 Cell aspect ratio; flow =row,column 16; align @edges 17 Alignment;
			minCellWidth number 18 Minimum cell width; grow number 40
		]]),
	},
	HStack = {
		category = "Layout",
		container = true,
		defaults = { gap = "s" },
		fields = schema([[
			+6; width extent 1; height extent 2; gap spacing 3 Spacing; padding padding 4; align @align 5 Alignment;
			maxWidth number 12 Maximum width; distribute @distribute 13 Distribution; wrap boolean 14 Wrap children;
			maxHeight number 17 Maximum height; grow number 40; accessibleLabel string 41
		]]),
	},
	Image = {
		category = "Content",
		defaults = { height = 140, image = "rbxassetid://0", scaleMode = "crop", width = 240 },
		fields = schema([[
			+5; image string 1 Asset URI; width number 2; height number 3;
			scaleMode =fit,fill,crop,stretch,tile,slice 4 Framing; tint color 11 Image tint;
			resample =default,pixelated 12 Sampling; shape =rect,circle 13; tileSize json 14; sliceCenter json 15;
			sliceScale number 16; paintRect json 17 Painted rectangle
		]]),
	},
	Label = {
		category = "Content",
		defaults = { icon = "settings", title = "Explore" },
		fields = schema([[
			+3; title string 1; icon string 2; presentation =titleAndIcon,titleOnly,iconOnly 9; iconSize number 10;
			textSize number 11; gap spacing 12 Spacing; iconPosition =leading,trailing 13;
			minWidth number 14 Minimum width; maxWidth number 15 Maximum width; grow number 40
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
	Menu = {
		category = "Navigation",
		defaults = {
			items = { { id = "first", label = "Explore" }, { id = "second", label = "Save for later" } },
			label = "Actions",
		},
		fields = schema([[
			+6; label string 1; items json 2 Menu items; presentation =automatic,menu,sheet 3;
			edge =top,bottom,leading,trailing 4; maxHeight number 5 Maximum height;
			disclosure boolean 12 Disclosure indicator; enabled boolean 13; backLabel string 14;
			align @edges 15 Alignment; width number 16 Menu width; triggers json 17 Open gestures
		]]),
	},
	NavBar = {
		category = "Navigation",
		defaults = { backLabel = "Back", surface = "pane", title = "Discover" },
		fields = schema([[
			+7; title string 1; backLabel string 2; surface =surface,panel,pane 3; gap number 4; padding number 5;
			trailing content 6 Trailing content
		]]),
	},
	NavigationSplitView = {
		category = "Navigation",
		container = true,
		states = { "preferredCompactColumn", "sidebarWidth", "sidebarHeight" },
		seeds = { placeholder() },
		defaults = { preferredCompactColumn = "sidebar", resizable = true, sidebarHeight = 240, sidebarWidth = 360 },
		fields = schema([[
			+9; preferredCompactColumn =sidebar,detail 1 Compact column; axis =x,y 2 Split axis; resizable boolean 3;
			alwaysShowResizeHandle boolean 4; sidebarWidth number 5; sidebarHeight number 6; backLabel string 7;
			detailLabel string 8
		]]),
	},
	NavigationStack = {
		category = "Navigation",
		container = true,
		state = "path",
		seeds = { placeholder() },
		defaults = { destinations = { details = { title = "Details" } }, path = {}, root = { title = "Home" } },
		fields = schema([[
			+5; path json 1 Initial route; root json 2 Root page; destinations json 3; backLabel string 4
		]]),
	},
	Notice = {
		category = "Status",
		defaults = {
			message = "Small details make a big difference.",
			severity = "success",
			title = "You’re all set",
		},
		fields = schema([[
			+4; title string 1; message string 2; severity =info,success,warning,error 3;
			appearance =standard,emphasis 10; placement =inline,affixed 11; actions json 12; controlSize @size 13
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
	PageView = {
		category = "Navigation",
		container = true,
		state = "selection",
		seeds = { placeholder() },
		defaults = {
			controls = true,
			indicators = true,
			pages = { { id = "first", label = "Discover" }, { id = "second", label = "Favorites" } },
			selection = "first",
		},
		fields = schema([[
			+6; selection string 1 Initial page; pages json 2; indicators boolean 3;
			controls boolean 4 Navigation controls; summary boolean 5
		]]),
	},
	Pagination = {
		category = "Navigation",
		container = true,
		seeds = {},
		state = "page",
		defaults = { form = "numbers", page = 1, pageCount = 8 },
		fields = schema([[
			+7; page number 1 Initial page; pageCount number 2; form =numbers,arrows,label,step 3 Presentation;
			siblingCount number 4; boundaryCount number 5; showFirstLast boolean 6 First and last;
			controlSize @size 13; enabled boolean 14; grow number 40
		]]),
	},
	Path = {
		category = "Content",
		defaults = {
			height = 100,
			points = {
				{ inX = 0, inY = 1, outX = 0, outY = 1, x = 0, y = 1 },
				{ inX = 1, inY = 0, outX = 1, outY = 0, x = 1, y = 0 },
			},
			thickness = 2,
			width = 240,
		},
		fields = schema([[
			+7; points json 1!tokens Bezier points; width number 2; height number 3; thickness number 4;
			closed boolean 5 Closed path; role =content,secondary,accent 6 Color role; tint color 13 Path color
		]]),
	},
	Picker = {
		category = "Navigation",
		state = "selected",
		defaults = {
			options = {
				{ label = "First option", value = "first", icon = "speaker" },
				{ label = "Second option", value = "second", icon = "volume" },
			},
			selected = "first",
			style = "segmented",
		},
		fields = schema([[
			+8; selected string 1 Initial selection; options json 2;
			style =automatic,menu,navigationLink,segmented,inline,radioGroup,cards 3 Presentation; label string 4;
			placeholder string 5; axis =x,y 6; sizing =fill,hug 7; required boolean 14; enabled boolean 15;
			iconOnly boolean 16 Icons only; textSize number 17; maxHeight number 18 Maximum height;
			indicator @indicator 19; indicatorPosition =leading,trailing 20; valueAlignment =start,end 21;
			hint string 22; errorText string 23; controlSize @size 24; onChange event 25 Changed;
			query string 26 Search text
		]]),
	},
	Popover = {
		category = "Overlays",
		container = true,
		content = "content",
		state = "isPresented",
		anchor = "trigger",
		seeds = { placeholder() },
		defaults = {
			anchorLabel = "Show details",
			edge = "bottom",
			isPresented = false,
			tail = true,
			title = "Details",
		},
		fields = schema([[
			+9; isPresented boolean 1 Presented; title string 2; anchorLabel string 3 Trigger label;
			edge =top,bottom,leading,trailing 4; align @edges 5 Alignment; tail boolean 6; gap number 7;
			compact =sheet,popover 8 Compact form; crossOffset number 15; maxWidth number 16 Maximum width;
			maxHeight number 17 Maximum height; modal boolean 18; cancelPolicy =dismiss,none 19
		]]),
	},
	ProgressView = {
		category = "Status",
		defaults = { label = "Getting ready", presentation = "bar", value = 0.65 },
		fields = schema([[
			+4; value number 1 Progress; label string 2; presentation =bar,circular,gauge,spinner 3;
			min number 10 Minimum; max number 11 Maximum; endLabel string 12; showValue boolean 13;
			diameter number 14; thickness number 15; segments number 16; trail json 17 Progress trail;
			controlSize @size 18
		]]),
	},
	RadialMenu = {
		category = "Navigation",
		state = "isPresented",
		defaults = {
			appearance = "wedges",
			isPresented = false,
			items = { { id = "first", label = "Explore" }, { id = "second", label = "Save for later" } },
			label = "Actions",
			preset = "donut",
		},
		fields = schema([[
			+8; label string 1; items json 2 Radial items; preset =donut,top-left,top-right,bottom-left,bottom-right 3;
			appearance =wedges,buttons 4; distribution =even,compass 5; isPresented boolean 6 Presented;
			scrim =dark,light,none 7; skin json 14!tokens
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
	Region = {
		category = "Layout",
		container = true,
		seeds = { placeholder() },
		defaults = { rank = 1, zone = "center" },
		fields = schema([[
			+5; zone =topLeft,top,topRight,left,center,right,bottomLeft,bottom,bottomRight,topbar 1;
			rank number 2 Priority; mayDrop boolean 3; reveal boolean 4; plate boolean 5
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
	Screen = {
		category = "Layout",
		container = true,
		defaults = { gap = "m" },
		fields = schema([[
			+6; width extent 1; height extent 2; gap spacing 3 Spacing; padding padding 4; align @align 5 Alignment;
			maxWidth number 12 Maximum width; distribute @distribute 13 Distribution
		]]),
	},
	ScrollView = {
		category = "Layout",
		container = true,
		defaults = { gap = "s", height = 240, width = "fill" },
		fields = schema([[
			+6; width extent 1; height extent 2; gap spacing 3 Spacing; padding padding 4; align @align 5 Alignment;
			maxWidth number 12 Maximum width; distribute @distribute 13 Distribution; axis =x,y,xy 14 Scroll axis;
			ScrollBarThickness number 15 Scroll bar width; maxHeight number 16 Maximum height; grow number 40
		]]),
	},
	Sheet = {
		category = "Overlays",
		container = true,
		content = "content",
		states = { "isPresented", "detent" },
		seeds = { placeholder() },
		defaults = { detent = "medium", isPresented = true, title = "A little more detail" },
		fields = schema([[
			+8; isPresented boolean 1 Presented; title string 2; detent =medium,large,hug 3 Initial detent;
			detents json 4 Available detents; placement =automatic,adaptive,bottom,side,center 5;
			interactiveDismissDisabled boolean 6 Disable dismissal; dragIndicator =automatic,visible,hidden 7;
			edge =left,right 14 Side edge; width =automatic,narrow,wide 15; closeButton boolean 16;
			actionLayout =automatic,row,stacked 17; contentInset =standard,none 18;
			scrollPolicy =always,atLargestDetent 19 Scrolling; hero json 20 Hero image; actions json 21;
			initialFocus string 22 Initial focus name
		]]),
	},
	ShortcutHint = {
		category = "Input",
		defaults = { keys = { { "Ctrl", "S" } }, label = "Save" },
		fields = schema([[
			+4; keys json 1 Key combinations; label string 2; labelPosition =start,end 3; controlSize @size 10
		]]),
	},
	Skeleton = {
		category = "Content",
		defaults = { form = "line", lines = 3 },
		fields = schema("+4; form =box,circle,line 1; lines number 2; controlSize @size 3 Size"),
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
	Spacer = {
		category = "Layout",
		defaults = { minLength = 16 },
		fields = schema("+2; minLength number 1 Minimum length"),
	},
	SplitButton = {
		category = "Navigation",
		defaults = {
			items = { { id = "first", label = "Explore" }, { id = "second", label = "Save for later" } },
			label = "Continue",
		},
		fields = schema([[
			+6; label string 1; items json 2 Menu items; menuLabel string 3; enabled boolean 4; busy boolean 5
		]]),
	},
	Stage = {
		category = "Content",
		nativeSize = true,
		defaults = { fieldOfView = 45, height = 180, width = 240 },
		fields = schema("+5; fieldOfView number 1; width number 2; height number 3; lazy boolean 4 Lazy rendering"),
	},
	StatusIndicator = {
		category = "Status",
		defaults = { name = "Online", status = "success" },
		fields = schema([[
			+4; name string 1 Label; status @status 2; form =dot,ring,square,dash 3 Shape; count number 10;
			max number 11 Maximum; diameter number 12; cutout boolean 13; controlSize @size 14
		]]),
	},
	StepIndicator = {
		category = "Navigation",
		state = "current",
		defaults = {
			current = "first",
			steps = {
				{ id = "first", label = "Choose" },
				{ id = "second", label = "Review" },
				{ id = "third", label = "Finish" },
			},
		},
		fields = schema([[
			+5; current string 1 Current step; steps json 2; sizing =fill,hug 3; listLabel string 4 Accessible label;
			controlSize @size 11; enabled boolean 12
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
	TabView = {
		category = "Navigation",
		container = true,
		state = "selection",
		seeds = { placeholder() },
		defaults = {
			placement = "topBar",
			selection = "first",
			tabs = { { id = "first", label = "Discover" }, { id = "second", label = "Favorites" } },
		},
		fields = schema([[
			+8; selection string 1 Initial tab; tabs json 2;
			placement =automatic,topBar,sidebar,bottomBar,bottomBarCompact,none 3;
			style =automatic,sidebarAdaptable,collapsible 4; retention =all,top 5; restoreScroll boolean 6;
			restoreFocus boolean 7; railWidth number 14 Sidebar width;
			sidebarPreference =automatic,topBar,sidebar 15; shoulderNavigation =strip,content 16;
			indicator @indicator 17; iconOnly boolean 18 Icons only; textSize number 19; controlSize @size 20;
			enabled boolean 21; sections json 22; customization json 23 Tab customization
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
	Text = {
		category = "Content",
		container = true,
		seeds = {},
		defaults = { text = "A little possibility", textRole = "body", wrap = true },
		fields = schema([[
			+6; text string 1; textRole =body,title,heading,caption,label,strong,control,numeral 2 Typography;
			role =content,secondary 3 Color role; wrap boolean 4 Wrap text; textAlign @edges 5 Alignment;
			truncate =end,middle 12 Truncation; textSize number 13; lines number 14 Maximum lines;
			rich boolean 15 Rich text; direction =auto,ltr,rtl 16 Text direction; tint color 17 Text color;
			minWidth number 18 Minimum width; maxWidth number 19 Maximum width; grow number 40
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
	Toast = {
		category = "Overlays",
		state = "isPresented",
		defaults = {
			action = { label = "Done" },
			closeButton = true,
			duration = 0,
			isPresented = true,
			message = "Saved. You’re all set.",
		},
		fields = schema([[
			+9; message string 1; action json 2; isPresented boolean 3 Presented; duration number 4;
			closeButton boolean 5; position =top,bottom 6 Position without action;
			width =fill,hug 7 Width without action; fade boolean 8; icon string 15; key string 16 Identity;
			priority number 17; readFloor number 18 Reading time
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
	VStack = {
		category = "Layout",
		container = true,
		defaults = { gap = "s", width = "fill" },
		fields = schema([[
			+6; width extent 1; height extent 2; gap spacing 3 Spacing; padding padding 4; align @align 5 Alignment;
			maxWidth number 12 Maximum width; distribute @distribute 13 Distribution; wrap boolean 14 Wrap children;
			maxHeight number 17 Maximum height; grow number 40; accessibleLabel string 41
		]]),
	},
	ViewThatFits = {
		category = "Layout",
		container = true,
		seeds = { placeholder() },
		defaults = { height = 80, width = "fill" },
		fields = schema("+3; width extent 1; height extent 2; maxWidth number 9 Maximum width"),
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
	Group = {
		category = "Layout",
		container = true,
		defaults = { height = 160, width = "fill", groupTransparency = 0 },
		fields = schema([[
			groupTransparency number 1; width extent 2; height extent 3; padding inset 4;
			maxWidth number 5 Maximum width; corners @corners 6; grow number 40
		]]),
	},
	ZStack = {
		category = "Layout",
		container = true,
		defaults = { height = 160, width = "fill" },
		fields = schema([[
			+6; width extent 1; height extent 2; padding padding 3; alignH @edges 4 Horizontal;
			alignV @edges 5 Vertical; maxWidth number 12 Maximum width; maxHeight number 13 Maximum height;
			corners @corners 14; grow number 40; accessibleLabel string 41
		]]),
	},
}

return controls
