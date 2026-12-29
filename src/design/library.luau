--!strict

local Compose = require("../vendor/compose/src/core")
local Design = require("../vendor/compose/src/design")
local Types = require("./types")
local controls = require("./controls")
local derived = require("./fields")
local icons = require("../ui/icons")
local ThemeTypes = require("../ui/theme_types")
local Motion = require("./motion")
local robloxTypes = require("../ui/roblox_types")
local updateStyleTags = require("../ui/style_tags")
local visualTarget = require("../ui/visual_target")

type Literal = Design.Literal
type Resolved = Design.Resolved
type Record = { [unknown]: unknown }
type Construct = (props: Record, name: string?) -> unknown

export type Context = Types.Context
export type Dependencies = {
	core: typeof(Compose),
	design: typeof(Design),
	roblox3DSchema: () -> Design.Library,
}

local function bundledRoblox3DSchema(): Design.Library
	return require("../vendor/compose/src/design/roblox-3d-library").schema()
end

local BUNDLED: Dependencies = { core = Compose, design = Design, roblox3DSchema = bundledRoblox3DSchema }

local function noop() end

local function copy(value: unknown): unknown
	if type(value) ~= "table" then
		return value
	end
	local result: Record = {}
	for key, item in value do
		result[key] = copy(item)
	end
	return result
end

local function record(value: unknown): Record?
	return if type(value) == "table" then value :: Record else nil
end

local LITERAL_KINDS: { [string]: string } = {
	string = "string",
	choice = "string",
	color = "string",
	number = "number",
	boolean = "boolean",
}

local INPUT_FIELDS: { [Design.InputType]: Design.FieldType } = {
	string = "string",
	number = "number",
	boolean = "boolean",
	color = "color",
	image = "string",
	vector3 = "vector3",
	list = "value",
	record = "value",
	slot = "content",
}

local function derivedFields(name: string): { [string]: Types.DerivedField }
	local found = derived.controls[name]
	return if found ~= nil then found.fields else {}
end

local ICONS: { string } = {}
for _, set in { icons.BUILTIN, icons.ART } do
	for iconName in set do
		table.insert(ICONS, iconName)
	end
end
table.sort(ICONS)

local CHOICE: Design.FieldType = "choice"

local function iconOptions(theme: ThemeTypes.ReadOnlyThemePackage?): { string }
	local own = if theme ~= nil then theme.icons else nil
	if own == nil then
		return ICONS
	end
	local options = table.clone(ICONS)
	for iconName in own do
		if table.find(options, iconName) == nil then
			table.insert(options, iconName)
		end
	end
	table.sort(options)
	return options
end

local function iconic(key: string, kind: Design.FieldType): boolean
	return kind == "string" and string.match(key, "[iI]con$") ~= nil
end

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
local SUPERSEDED_BY: { [string]: string } = { textRole = "textSize", actionLabel = "actions" }

local function actions(items: unknown, handler: string)
	local list = record(items)
	if list == nil then
		return
	end
	for _, item in list do
		local entry = record(item)
		if entry ~= nil then
			if entry.children ~= nil then
				actions(entry.children, handler)
			elseif not entry.divider and entry[handler] == nil then
				entry[handler] = noop
			end
		end
	end
end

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
	initial: ((value: unknown, values: Record) -> unknown)?,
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
			local primary, menu = record(build.values.primaryAction), record(build.values.menu)
			if primary ~= nil then
				primary.onActivate = noop
			end
			if menu ~= nil then
				actions(menu.items, "onSelect")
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
		initial = function(value, values)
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
			local root, destinations = record(build.values.root), record(build.values.destinations)
			if root ~= nil then
				root.content = build.child(1)
			end
			for index, key in if destinations ~= nil then sortedKeys(destinations) else {} do
				local destination = if destinations ~= nil then record(destinations[key]) else nil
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
			for _, column in record(build.values.columns) or {} do
				local entry = record(column)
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
			local action, presented = record(values.action), build.states.isPresented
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
local LUAU_TYPES: { [string]: string } =
	{ actions = "{ Facet.OverlayAction }", rowActions = "Facet.RowActionsOptions?" }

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

local function designField(
	key: string,
	field: Types.DerivedField | Types.FieldSpec,
	own: { datatype: string?, also: { string }?, group: string?, order: number }
): Design.Field
	local icon = iconic(key, field.type)
	return {
		type = if icon then CHOICE else field.type,
		options = if icon then ICONS else field.options,
		datatype = if field.type == "color" then "Color3" else own.datatype,
		also = own.also,
		group = own.group,
		order = own.order,
	}
end

local function plainFields(source: { [string]: Types.DerivedField }): { [string]: Design.Field }
	local fields: { [string]: Design.Field } = {}
	for order, key in sortedKeys(source) do
		local field = source[key]
		local group = if string.match(key, "^%l") then "Control" else "Roblox"
		fields[key] =
			designField(key, field, { datatype = field.datatype, also = field.also, group = group, order = order })
	end
	return fields
end

local function fieldsOf(name: string, spec: Types.ControlSpec): { [string]: Design.Field }
	local fields: { [string]: Design.Field } = {}
	local order = 1000
	local typed = derivedFields(name)
	local luauTypes: { [string]: string } = (KIND_BEHAVIOR[name] or PLAIN).luauTypes or {}
	for _, key in sortedKeys(typed) do
		local field = typed[key]
		local lower = string.lower(string.sub(key, 1, 1)) .. string.sub(key, 2)
		if lower ~= key and spec.fields[lower] ~= nil and not (name == "Text" and key == "TextSize") then
			continue
		end
		order += 1
		local result =
			designField(key, field, { datatype = field.datatype, also = field.also, group = "More", order = order })
		result.advanced = true
		fields[key] = result
	end
	for key, field in spec.fields do
		local runtime = typed[key]
		local also: { string }? = if field.format == "padding"
			then { "number", "table" }
			elseif field.format == "spacing" then { "number" }
			elseif runtime and runtime.also then table.clone(runtime.also)
			else nil
		local kind = if runtime ~= nil then LITERAL_KINDS[runtime.type] else nil
		if kind ~= nil and kind ~= LITERAL_KINDS[field.type] and (also == nil or table.find(also, kind) == nil) then
			local list = also or {}
			table.insert(list, kind)
			also = list
		end
		local result = designField(key, field, { also = also, order = field.order })
		result.label = field.label
		result.default = field.default
		result.tokens = field.tokens
		result.perRow = field.perRow
		result.luauType = if field.format == "padding" then "Facet.Sides" else luauTypes[key] or LUAU_TYPES[key]
		fields[key] = result
	end
	if spec.content then
		fields[spec.content] = { type = "content", label = "Content", group = "Control" }
	end
	return fields
end

local function seeds(name: string): { Types.Seed }
	local spec = controls[name]
	if spec == nil then
		return {}
	end
	local declared = spec.seeds
	if declared ~= nil then
		return declared
	end
	if spec.container ~= true and spec.content == nil then
		return {}
	end
	local props: { [string]: Types.Literal } = { text = "Make this content yours" }
	local placeholder: Types.Seed = { kind = "Text", props = props }
	return { placeholder }
end

local function color(types: Types.RobloxTypes, value: unknown): unknown
	if type(value) == "string" and string.match(value, "^#%x%x%x%x%x%x$") then
		return types.Color3.fromHex(value)
	end
	return value
end

local function enumItem(types: Types.RobloxTypes, enumName: string, item: string): unknown
	for _, enum in types.Enum:GetEnums() do
		if tostring(enum) == enumName then
			return enum:FromName(item)
		end
	end
	return nil
end

local function native3dKinds(schema: Design.Library): { [string]: Types.DerivedKind }
	local function mapping(source: string): { [string]: string }
		local found: { [string]: string } = {}
		for property, key in string.gmatch(source, "(%w+)=(%w+)") do
			found[property] = assert(key)
		end
		return found
	end
	local light = "Brightness=brightness Range=range Color=color Enabled=enabled Shadows=shadows"
	local decal = "Texture=image Color3=color Transparency=transparency Face=face"
	local mappings: { [string]: { [string]: string } } = {
		Model = {},
		Part = mapping(
			"Size=size Color=color Material=material Transparency=transparency CanCollide=canCollide "
				.. "CanQuery=canQuery CanTouch=canTouch CastShadow=castShadow"
		),
		PointLight = mapping(light),
		SurfaceLight = mapping(light .. " Face=face Angle=angle"),
		Decal = mapping(decal),
		Texture = mapping(
			decal .. " StudsPerTileU=tileU StudsPerTileV=tileV OffsetStudsU=offsetU OffsetStudsV=offsetV"
		),
	}
	local datatypes: { [string]: string } = { Material = "Enum.Material", Size = "Vector3", Face = "Enum.NormalId" }
	local result: { [string]: Types.DerivedKind } = {}
	for name, mapping in mappings do
		local kind = schema.kinds[name]
		local fields: { [string]: Types.DerivedField } = {}
		for property, key in mapping do
			local field = kind.fields[key]
			fields[property] = {
				type = if datatypes[property] then "datatype" else field.type,
				options = field.options,
				datatype = datatypes[property],
			}
		end
		result[name] = { children = kind.children == "list", fields = fields }
	end
	result.Part.fields.CFrame = { type = "datatype", datatype = "CFrame" }
	result.Part.fields.Anchored = { type = "boolean" }
	result.Part.fields.Reflectance = { type = "number" }
	result.Part.fields.MaterialVariant = { type = "string" }
	result.Part.fields.Shape = { type = "datatype", datatype = "Enum.PartType" }
	result.Decal.fields.ZIndex = { type = "number" }
	result.Texture.fields.ZIndex = { type = "number" }
	return result
end

local function create(context: Context, dependencies: Dependencies?): Design.Library
	local using = dependencies or BUNDLED
	local Core, DesignModule = using.core, using.design
	local UI = context.UI :: { [string]: Construct }
	local types = context.types or robloxTypes()

	local function convert(datatype: string, literal: Literal): unknown
		if datatype == "Color3" then
			return color(types, literal)
		end
		local enumName = string.match(datatype, "^Enum%.(.+)$")
		if enumName ~= nil then
			return if type(literal) == "string" then enumItem(types, enumName, literal) else literal
		end
		if type(literal) ~= "table" then
			return literal
		end
		local numbers: { number } = {}
		for _, component in literal do
			if type(component) == "number" then
				table.insert(numbers, component)
			end
		end
		if datatype == "CFrame" then
			local length = 0
			for _ in literal do
				length += 1
			end
			assert(length == #numbers, "CFrame components must be numbers")
			local x, y, z, i, j, k, l, m, n, o, p, q = table.unpack(numbers)
			if length == 0 then
				return types.CFrame.new()
			elseif length == 3 then
				return types.CFrame.new(x, y, z)
			elseif length == 7 then
				return types.CFrame.new(x, y, z, i, j, k, l)
			end
			assert(length == 12, "CFrame needs zero, three, seven or twelve components")
			return types.CFrame.new(x, y, z, i, j, k, l, m, n, o, p, q)
		end
		local a, b, c, d = numbers[1] or 0, numbers[2] or 0, numbers[3] or 0, numbers[4] or 0
		if datatype == "UDim2" then
			return types.UDim2.new(a, b, c, d)
		elseif datatype == "UDim" then
			return types.UDim.new(a, b)
		elseif datatype == "Vector2" then
			return types.Vector2.new(a, b)
		elseif datatype == "Vector3" then
			return types.Vector3.new(a, b, c)
		elseif datatype == "Rect" then
			return types.Rect.new(a, b, c, d)
		elseif datatype == "NumberRange" then
			return types.NumberRange.new(a, b)
		end
		return nil
	end

	local function binding(resolved: Resolved, datatype: string?): unknown
		local source = resolved.readable
		if source ~= nil and datatype ~= nil then
			return function(use: Compose.Use): unknown
				local current = use(source)
				return if current ~= nil then convert(datatype, current) else nil
			end
		end
		return source or resolved.callback or resolved.node or resolved.slot
	end

	local function resolve(resolved: Resolved, datatype: string?): unknown
		local literal = resolved.literal
		if resolved.value ~= nil then
			return resolved.value
		elseif literal ~= nil then
			return if datatype then convert(datatype, literal) else copy(literal)
		end
		return binding(resolved, datatype)
	end

	local function stack(children: { unknown }): unknown
		local props: Record = { gap = "s", width = "fill" }
		for _, child in children do
			props[#props + 1] = child
		end
		return UI.VStack(props, "Content")
	end

	local function content(children: { unknown }): () -> unknown
		return function(): unknown
			return if #children == 1 then children[1] else stack(children)
		end
	end

	local kinds: { [string]: Design.Kind } = {}
	for name, spec in controls do
		local contentKey = spec.content
		local behavior = KIND_BEHAVIOR[name] or PLAIN
		local templated = behavior.template == true
		local bound = templated or name == "Table"
		local kindFields = refine(name, fieldsOf(name, spec))
		kinds[name] = {
			fields = kindFields,
			defaults = spec.defaults,
			seeds = if spec.seeds ~= nil or contentKey ~= nil then seeds(name) else nil,
			children = if bound
				then "template"
				elseif contentKey ~= nil then "slot"
				elseif spec.container then "list"
				else "none",
			slot = contentKey,
			leaf = if spec.container and spec.category ~= "Layout" then true else nil,
			category = spec.category,
			source = if bound then "from" else nil,
			template = if templated then "render" else nil,
			key = if bound then "key" else nil,
			call = "UI." .. name,
			selectionTarget = if name == "Sheet"
					or name == "Dialog"
					or name == "Toast"
				then visualTarget.resolve
				else nil,
			build = function(props: { [string]: Resolved }, children: { unknown }, nodeName: string): unknown
				local values: Record = {}
				local live: Record = {}
				local entry = derived.controls[name]
				local typed = if entry then entry.fields else nil
				for key, value in spec.defaults do
					local authored = SUPERSEDED_BY[key]
					if authored == nil or props[authored] == nil then
						local declared = if typed then typed[key] else nil
						local datatype = if declared and spec.fields[key] == nil then declared.datatype else nil
						values[key] = if datatype ~= nil then convert(datatype, value) else copy(value)
					end
				end
				for key, resolved in props do
					local field = kindFields[key]
					local datatype = if field then field.datatype else nil
					local target = if resolved.value ~= nil or resolved.literal ~= nil then values else live
					target[key] = resolve(resolved, datatype)
				end
				local states: { [string]: Compose.Value<unknown> } = {}
				local function child(index: unknown): () -> unknown
					local found = if type(index) == "number" then children[index] else nil
					return content(if found ~= nil then { found } else {})
				end
				local stateKey, seedState = spec.state, behavior.initial
				for _, key in spec.states or (if stateKey ~= nil then { stateKey } else {}) do
					local initial = values[key]
					if spec.fields[key].format == "color" then
						initial = color(types, initial)
					elseif seedState then
						initial = seedState(initial, values)
					end
					local state = Core.cell(initial)
					states[key] = state
					values[key] = state
				end
				for key, field in spec.fields do
					if field.format == "color" and states[key] == nil and values[key] ~= nil then
						values[key] = color(types, values[key])
					end
				end
				local setter = behavior.setter
				if setter ~= nil then
					local state = states[setter.key]
					if state ~= nil then
						local constant = setter.constant
						values[setter.property] = function(value: unknown)
							state:set(if constant ~= nil then constant else value)
						end
					end
				end
				if behavior.sized or (spec.nativeSize and (values.width ~= nil or values.height ~= nil)) then
					local width, height = values.width, values.height
					local tall = if type(height) == "number" then height else 140
					values.Size = if width == "fill"
						then types.UDim2.new(1, 0, 0, tall)
						else types.UDim2.fromOffset(if type(width) == "number" then width else 240, tall)
					values.width, values.height = nil, nil
				end
				local handled: { [string]: string } = behavior.actions or {}
				for list, handler in handled do
					actions(values[list], handler)
				end
				if contentKey ~= nil then
					local slot = props[contentKey]
					local builder = if slot ~= nil then slot.slot else nil
					if builder ~= nil then
						local build = builder
						values[contentKey] = build
						if name == "Card" then
							values.image = nil
						end
					elseif name ~= "Card" then
						values[contentKey] = content({})
					end
				end
				local paged = behavior.paged
				if paged ~= nil then
					local pages = record(values[paged])
					if pages ~= nil then
						for index, page in pages do
							local entry = record(page)
							if entry ~= nil and type(entry.content) ~= "function" then
								entry.content = child(index)
							end
						end
					end
				end
				if behavior.prepare then
					behavior.prepare({
						values = values,
						live = live,
						props = props,
						states = states,
						defaults = spec.defaults,
						cell = function(value: unknown): Compose.Value<unknown>
							return Core.cell(value)
						end,
						child = child,
						children = function()
							return content(children)
						end,
					})
				end
				local rows = props.from
				if bound and rows ~= nil and rows.rows ~= nil then
					values.from = rows.rows
					if rows.key ~= nil then
						values.key = rows.key
					end
				end
				if templated then
					local row = props.render
					local template = if row ~= nil then row.template else nil
					if template ~= nil then
						values.render = template
					else
						values.render = function(current: Compose.ReadOnlyValue<Record>): unknown
							return UI.Text({
								text = function(use: Compose.Use): string
									local item = use(current)
									return tostring(item.label or item.name or item.id or "Item")
								end,
								TextWrapped = true,
							}, "RowLabel")
						end
					end
				end
				for key, value in live do
					values[key] = value
				end
				if templated or (contentKey == nil and spec.container and not behavior.ownChildren) then
					for _, item in children do
						values[#values + 1] = item
					end
				end
				local anchorKey = spec.anchor
				if anchorKey ~= nil then
					local label = values.anchorLabel or spec.defaults.anchorLabel or "Open"
					values.anchorLabel = nil
					local resolved = props[anchorKey]
					if resolved ~= nil and resolved.node ~= nil then
						values[anchorKey] = Core.sample(resolved.node :: Compose.ReadOnlyValue<unknown>)
					end
					if values[anchorKey] == nil then
						local presented = states.isPresented
						local trigger = UI.Button({
							label = label,
							onActivate = function()
								if presented ~= nil then
									presented:set(true)
								end
							end,
						}, name .. "Anchor")
						values[anchorKey] = trigger
						return UI.VStack({ gap = "s", trigger, UI[name](values, nodeName) }, nodeName .. "Host")
					end
				end
				return UI[name](values, nodeName)
			end,
		}
	end
	local function generic(
		source: { [string]: Types.DerivedField },
		build: (nodeName: string, props: Record) -> unknown
	): (props: { [string]: Resolved }, children: { unknown }, nodeName: string) -> unknown
		return function(props: { [string]: Resolved }, children: { unknown }, nodeName: string): unknown
			local values: Record = {}
			for key, resolved in props do
				local field = source[key]
				local datatype = if field and field.type == "color"
					then "Color3"
					elseif field then field.datatype
					else nil
				values[key] = resolve(resolved, datatype)
			end
			for _, child in children do
				values[#values + 1] = child
			end
			return build(nodeName, values)
		end
	end

	for name, entry in derived.controls do
		if kinds[name] == nil then
			kinds[name] = {
				fields = refine(name, plainFields(entry.fields)),
				children = if entry.children then "list" else "none",
				category = "More",
				call = "UI." .. name,
				build = generic(entry.fields, function(nodeName: string, values: Record): unknown
					return UI[name](values, nodeName)
				end),
			}
		end
	end

	local host = context.host
	if host ~= nil then
		local hostKinds = table.clone(derived.host)
		for className, entry in native3dKinds(using.roblox3DSchema()) do
			hostKinds[className] = entry
		end
		for className, entry in hostKinds do
			if kinds[className] == nil then
				kinds[className] = {
					fields = plainFields(entry.fields),
					children = if entry.children then "list" else "none",
					category = "Roblox",
					call = "Host." .. className,
					build = generic(entry.fields, function(nodeName: string, values: Record): unknown
						return host(className, nodeName, values)
					end),
				}
			end
		end
	end

	local tokens = context.tokens
	local registered = iconOptions(context.theme)
	for _, kind in kinds do
		for _, field in kind.fields do
			if field.options == ICONS then
				field.options = registered
				if tokens ~= nil then
					field.tokens = true
				end
			end
		end
	end
	if tokens ~= nil then
		for _, kind in kinds do
			for key, field in kind.fields do
				if
					field.type == "color"
					or field.type == "number"
					or field.type == "datatype"
					or key == "width"
					or key == "height"
					or string.match(key, "[Gg]ap$")
					or string.match(key, "[Pp]adding")
				then
					field.tokens = true
				end
			end
		end
	end
	local prelude = { 'local Facet = require(game:GetService("ReplicatedStorage").Facet)' }
	if tokens ~= nil then
		table.insert(prelude, tokens.require)
	end
	local appliedTags: { [Instance]: { [string]: true } } = setmetatable({}, { __mode = "ks" })
	local library: Design.Library = {
		name = "Facet",
		parameter = "UI",
		parameterType = "Facet.Controls",
		prelude = prelude,
		token = if tokens ~= nil then tokens.path else nil,
		returnType = if context.space == "3d" then "Instance" else "GuiObject",
		readable = "Facet.ReadOnlyValue",
		cell = "Facet.Value",
		newCell = "Facet.Compose.cell",
		show = "Facet.Compose.show",
		tags = {
			call = "Facet.tag",
			apply = function(built: unknown, tags: { string })
				if typeof(built) == "Instance" then
					appliedTags[built] = updateStyleTags(built, tags, appliedTags[built])
				end
			end,
		},
		keyed = "Facet.Compose.keyed",
		motion = {
			call = "UI.follow",
			roles = Motion.roles,
			animate = if context.motion then context.motion.animate else nil,
		},
		sequence = {
			call = "UI.sequence",
			toward = "UI.toward",
			build = if context.motion then context.motion.sequence else nil,
		},
		space = context.space or "2d",
		containerKind = if context.space == "3d" then "Model" else nil,
		provide = context.provide,
		contentKind = "HStack",
		categories = {
			"Layout",
			"Content",
			"Input",
			"Collections",
			"Navigation",
			"Overlays",
			"Status",
			"More",
			"Roblox",
		},
		kinds = kinds,
	}
	local registrations: { [string]: Types.RegisteredDesign } = context.designs or {}
	for name, registered in registrations do
		local fields: { [string]: Design.Field } = {}
		local defaults: { [string]: Literal } = {}
		for order, input in registered.contract.inputs do
			local field: Design.Field = {
				type = if input.options ~= nil then "choice" else INPUT_FIELDS[input.type],
				options = input.options,
				datatype = if input.type == "color" then "Color3" elseif input.type == "vector3" then "Vector3" else nil,
				luauType = input.luauType,
				order = order,
			}
			fields[input.id] = field
			if input.preview ~= nil then
				defaults[input.id] = input.preview
			end
		end
		for order, output in registered.contract.outputs do
			fields[output.id] = { type = "event", order = #registered.contract.inputs + order }
		end
		local kind: Design.Kind = {
			fields = fields,
			defaults = defaults,
			children = "none",
			category = registered.category or "Game",
			call = registered.call,
			build = function(props: { [string]: Resolved }, _children: { unknown }, nodeName: string): unknown
				local values: { [string]: unknown } = {}
				for key, resolved in props do
					local field = fields[key]
					local datatype = if field then field.datatype else nil
					values[key] = resolve(resolved, datatype)
				end
				for _, input in registered.contract.inputs do
					local resolved = props[input.id]
					if input.kind ~= "value" and resolved ~= nil and resolved.literal ~= nil then
						values[input.id] = Core.cell(values[input.id])
					end
				end
				return registered.build(context.UI, values, nodeName)
			end,
		}
		library = DesignModule.extend(library, { kinds = { [name] = kind }, prelude = registered.prelude })
	end
	return if context.extension ~= nil then DesignModule.extend(library, context.extension) else library
end

return {
	create = create,
	controls = controls,
	seeds = seeds,
}
