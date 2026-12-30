--!strict

local Types = require("./types")
local Schema = require("./controls_schema")
local input = require("./controls_input")
local navigation = require("./controls_navigation")

local schema, seed, placeholder = Schema.schema, Schema.seed, Schema.placeholder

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
	Composition = {
		category = "Layout",
		container = true,
		seeds = {
			seed("Region", { rank = 1, zone = "center" }, { placeholder() }),
		},
		defaults = { gap = "m", padding = "m" },
		fields = schema("+4; gap spacing 1; padding padding 2; topbar boolean 3 Top bar"),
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
	Group = {
		category = "Layout",
		container = true,
		defaults = { height = 160, width = "fill", groupTransparency = 0 },
		fields = schema([[
			groupTransparency number 1; width extent 2; height extent 3; padding inset 4;
			maxWidth number 5 Maximum width; corners @corners 6; grow number 40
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
	Skeleton = {
		category = "Content",
		defaults = { form = "line", lines = 3 },
		fields = schema("+4; form =box,circle,line 1; lines number 2; controlSize @size 3 Size"),
	},
	Spacer = {
		category = "Layout",
		defaults = { minLength = 16 },
		fields = schema("+2; minLength number 1 Minimum length"),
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
for _, family in { input, navigation } do
	for name, spec in family do
		controls[name] = spec
	end
end

return controls
