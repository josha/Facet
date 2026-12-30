--!strict

local Schema = require("./controls_schema")
local Types = require("./types")

local schema, placeholder = Schema.schema, Schema.placeholder

local controls: { [string]: Types.ControlSpec } = {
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
			presentation =automatic,inset 16; bodyHeight =fill 17; align =start,center,end 18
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
}

return controls
