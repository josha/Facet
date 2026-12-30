--!strict

local Compose = require("../vendor/compose/src/core")
local Design = require("../vendor/compose/src/design/types")

type Literal = Design.Literal
type Resolved = Design.Resolved
type Record = { [unknown]: unknown }

local function noop() end

local REQUIRES: { [string]: { [string]: { Literal } } } = {
	corners = { surface = {} },
	tail = { surface = { "panel" } },
	sliceCenter = { scaleMode = { "slice" } },
	sliceScale = { scaleMode = { "slice" }, sliceCenter = {} },
	visibleLines = { multiline = { true } },
	hug = { mode = { "all" } },
	indicatorPosition = { style = { "radioGroup" } },
	needle = { presentation = { "gauge" } },
	sweep = { presentation = { "gauge" } },
	segments = { presentation = { "bar" } },
	leading = { zone = { "topbar" } },
	trailing = { zone = { "topbar" } },
	edge = { placement = { "side", "adaptive" } },
	alpha = { onAlphaChange = {} },
}

local ON_BY_DEFAULT: { [string]: true } = { Visible = true, Interactable = true, AutoLocalize = true, enabled = true }

local function sortedKeys<K, V>(source: { [K]: V }): { string }
	local keys: { string } = {}
	for key in source do
		if type(key) == "string" then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	return keys
end

type Build = {
	values: Record,
	live: Record,
	props: { [string]: Resolved },
	states: { [string]: Compose.Value<unknown> },
	defaults: { [string]: Literal },
	child: (index: number) -> () -> unknown,
	children: () -> () -> unknown,
	cell: (value: unknown) -> Compose.Value<unknown>,
	record: (value: unknown) -> Record?,
	actions: (items: unknown, handler: string) -> (),
}
type Behavior = {
	template: boolean?,
	ownChildren: boolean?,
	paged: string?,
	sized: boolean?,
	setter: { key: string, property: string, constant: boolean? }?,
	actions: { [string]: string }?,
	luauTypes: { [string]: string }?,
	requires: { [string]: { [string]: { Literal } } }?,
	defaults: { [string]: Literal }?,
	refused: { [string]: boolean }?,
	initial: ((value: unknown, values: Record, record: (value: unknown) -> Record?) -> unknown)?,
	prepare: ((build: Build) -> ())?,
}

local LISTED: { [string]: { Literal } } = { style = { "automatic", "menu", "navigationLink" } }
local TEXT: Behavior = { refused = { TextXAlignment = true, TextDirection = true } }
local STACK: Behavior = { refused = { plate = true } }
local LIST: Behavior = { template = true, ownChildren = true }
local ITEMS: { [string]: string } = { items = "onSelect" }
local ACTIONS: { [string]: string } = { actions = "onActivate" }

local KIND_BEHAVIOR: { [string]: Behavior } = {
	Alert = { actions = ACTIONS, luauTypes = { actions = "{ Facet.AlertAction }" } },
	Button = {
		prepare = function(build)
			if build.props.label == nil and (build.props.icon ~= nil or build.props.glyph ~= nil) then
				build.values.label = nil
			end
		end,
	},
	Callout = {
		setter = { key = "isPresented", property = "onRetire", constant = false },
		actions = ACTIONS,
	},
	Card = {
		refused = { plate = true },
		prepare = function(build)
			local primary, menu = build.record(build.values.primaryAction), build.record(build.values.menu)
			if primary ~= nil then
				primary.onActivate = noop
			end
			if menu ~= nil then
				build.actions(menu.items, "onSelect")
			end
		end,
	},
	CellEditor = { setter = { key = "value", property = "onChange" } },
	ComboBox = {
		luauTypes = { options = "{ Facet.PickerOption<string> }" },
		prepare = function(build)
			build.values.acceptCustom = function(value: unknown): (boolean, unknown)
				return true, value
			end
		end,
	},
	DateTimePicker = {
		setter = { key = "value", property = "onChange" },
		initial = function(value, values, record)
			local moment = record(value)
			if moment ~= nil and values.time == true then
				moment.hour = moment.hour or 0
				moment.minute = moment.minute or 0
			end
			return value
		end,
	},
	Dialog = {
		setter = { key = "isPresented", property = "onPresentedChange" },
		actions = ACTIONS,
		luauTypes = { actions = "{ Facet.DialogAction }" },
	},
	ErrorBoundary = {
		ownChildren = true,
		prepare = function(build)
			build.values.view, build.values.fallback = build.children(), build.child(0)
		end,
	},
	HStack = STACK,
	Image = { sized = true, defaults = { sliceCenter = { x0 = 0, y0 = 0, x1 = 1, y1 = 1 } } },
	LevelPicker = {
		prepare = function(build)
			local values = build.values
			if values.segment == "image" and values.images == nil then
				values.segment = "glyph"
			end
			values.images = if values.segment == "image" then values.images else nil
			values.glyphs = if values.segment == "glyph" then values.glyphs else nil
		end,
	},
	Menu = {
		actions = ITEMS,
		prepare = function(build)
			local values = build.values
			if (values.trigger ~= nil or build.live.trigger ~= nil) and values.label == build.defaults.label then
				values.label = nil
			end
		end,
	},
	NavBar = {
		prepare = function(build)
			build.values.onBack = noop
		end,
	},
	NavigationSplitView = {
		ownChildren = true,
		defaults = { maxSidebarWidth = 480 },
		prepare = function(build)
			build.values.sidebar, build.values.detail = build.child(1), build.child(2)
		end,
	},
	NavigationStack = {
		ownChildren = true,
		prepare = function(build)
			local root, destinations = build.record(build.values.root), build.record(build.values.destinations)
			if root ~= nil then
				root.content = build.child(1)
			end
			for index, key in if destinations ~= nil then sortedKeys(destinations) else {} do
				local destination = if destinations ~= nil then build.record(destinations[key]) else nil
				if destination ~= nil then
					destination.content = build.child(index + 1)
				end
			end
		end,
	},
	Notice = { actions = ACTIONS },
	NumberInput = {
		prepare = function(build)
			build.values.value = build.cell(tostring(build.values.numericValue or 0))
		end,
	},
	Outline = LIST,
	PageView = { ownChildren = true, paged = "pages" },
	Pagination = { setter = { key = "page", property = "onChange" } },
	Picker = {
		luauTypes = { options = "{ Facet.PickerOption<string> }" },
		requires = { maxHeight = LISTED, query = LISTED },
		prepare = function(build)
			if type(build.values.query) == "string" then
				build.values.query = build.cell(build.values.query)
			end
		end,
	},
	Popover = { setter = { key = "isPresented", property = "onPresentedChange" } },
	ProgressView = {
		requires = { diameter = { presentation = { "circular", "gauge", "spinner" } } },
		defaults = { min = 0, sweep = 240 },
	},
	RadialMenu = { actions = ITEMS },
	RowActions = {
		actions = { leading = "onActivate", trailing = "onActivate" },
		luauTypes = { leading = "{ Facet.RowAction }", trailing = "{ Facet.RowAction }" },
	},
	Sheet = { actions = ACTIONS, luauTypes = { detents = "{ Facet.SheetDetent }" } },
	Skeleton = {
		prepare = function(build)
			build.values.lines = if build.values.form == "line" then build.values.lines else nil
		end,
	},
	SplitButton = { actions = ITEMS },
	StepIndicator = { setter = { key = "current", property = "onSelect" } },
	Table = {
		ownChildren = true,
		luauTypes = { columns = "{ Facet.TableColumn<$Item, $Key> }" },
		prepare = function(build)
			for _, column in build.record(build.values.columns) or {} do
				local entry = build.record(column)
				if entry ~= nil then
					local field = entry.field or entry.id
					entry.value = function(item: Record): unknown
						return item[field]
					end
					entry.field = nil
				end
			end
		end,
	},
	TabView = { ownChildren = true, paged = "tabs", luauTypes = { tabs = "{ Facet.Tab }" } },
	Text = TEXT,
	Timer = TEXT,
	Toast = {
		setter = { key = "isPresented", property = "onPresentedChange" },
		prepare = function(build)
			local values, props = build.values, build.props
			if props.position ~= nil or props.width ~= nil or props.fade ~= nil then
				values.action, values.closeButton = nil, nil
			end
			local action, presented = build.record(values.action), build.states.isPresented
			if action ~= nil and presented ~= nil then
				action.onActivate = function()
					presented:set(false)
				end
			end
		end,
	},
	Toggle = {
		requires = { mixed = { presentation = { "checkbox" } } },
		prepare = function(build)
			local state = build.states.value
			if build.values.mixed ~= nil and state ~= nil then
				build.values.onChange = function(value: unknown)
					state:set(value)
				end
			end
		end,
	},
	Typewriter = TEXT,
	VirtualGrid = LIST,
	VirtualList = LIST,
	Vote = { setter = { key = "value", property = "onChange" } },
	VStack = STACK,
}
local PLAIN: Behavior = {}

local function refine(name: string, fields: { [string]: Design.Field }): { [string]: Design.Field }
	local behavior = KIND_BEHAVIOR[name] or PLAIN
	local own: { [string]: { [string]: { Literal } } } = behavior.requires or {}
	local defaults: { [string]: Literal } = behavior.defaults or {}
	local refused: { [string]: boolean } = behavior.refused or {}
	for key in refused do
		fields[key] = nil
	end
	for key, field in fields do
		local requires = own[key] or REQUIRES[key]
		if requires ~= nil then
			local known = true
			for other in requires do
				known = known and fields[other] ~= nil
			end
			if known then
				field.requires = requires
			end
		end
		if defaults[key] ~= nil then
			field.default = defaults[key]
		elseif field.default == nil and field.type == "boolean" and ON_BY_DEFAULT[key] then
			field.default = true
		end
	end
	return fields
end

return {
	noop = noop,
	sortedKeys = sortedKeys,
	kinds = KIND_BEHAVIOR,
	plain = PLAIN,
	refine = refine,
}
