--!strict
local Files = require("./files")
local Run = require("./run")
local Luau = require("./luau")
local DesignFields = require("./design_fields")
local TypeFields = require("./type_fields")

type Variant = {
	name: string,
	parts: { string },
	params: string?,
	arguments: string?,
	inputs: { [string]: string }?,
}
type Recipe = {
	name: string,
	params: string?,
	native: string?,
	parts: { string }?,
	variants: { Variant }?,
	alias: string?,
	overrides: { [string]: string }?,
	hidden: boolean?,
	flat: boolean?,
}
export type Family = { output: string, modules: { [string]: string }, recipes: { Recipe } }

local BUTTON = { "Inputs.EnabledOptions", "Inputs.ButtonVisualOptions", "Inputs.ButtonInputOptions" }
local FIELD = { "Inputs.FieldChrome", "Inputs.TextInputOptions", "Inputs.NumberOptions" }

local function with(base: { string }, ...: string): { string }
	local result = table.clone(base)
	for _, part in { ... } do
		table.insert(result, part)
	end
	return result
end

local function keyed(name: string, children: string): Variant
	return { name = name, parts = { children, "Collections.Keyed<V, K>" } }
end

local function identity(name: string, children: string): Variant
	return { name = name, params = "V", arguments = "V, V", parts = { children, "Collections.Identity" } }
end

local FAMILIES: { Family } = {
	{
		output = "src/ui/spatial_grid_props.luau",
		modules = { Spatial = "./spatial_grid_types" },
		recipes = {
			{
				name = "SpatialGridSpec",
				params = "V, K",
				native = "FrameProps",
				parts = { "Spatial.Options<V, K>" },
			},
		},
	},
	{
		output = "src/ui/hud_props.luau",
		modules = { Hud = "./hud_types", Media = "./media_types" },
		recipes = {
			{ name = "TimerProps", native = "TextLabelNativeProps", parts = { "Hud.TimerOptions" } },
			{ name = "StatProps", native = "FrameProps", parts = { "Hud.StatOptions" } },
			{ name = "WorldMarkerProps", native = "FrameProps", parts = { "Hud.WorldMarkerOptions" } },
			{
				name = "TypewriterProps",
				native = "TextLabelNativeProps",
				parts = { "Media.TextOptions", "Hud.TypewriterOptions" },
			},
		},
	},
	{
		output = "src/ui/layout_props.luau",
		modules = { Layout = "./layout_types" },
		recipes = {
			{ name = "GroupProps", native = "CanvasGroupProps", parts = { "Layout.GroupOptions" } },
			{ name = "StackProps", native = "FrameProps", parts = { "Layout.StackOptions" } },
			{ name = "ScreenProps", native = "FrameProps", parts = { "Layout.ScreenOptions" } },
			{ name = "ZStackProps", native = "FrameProps", parts = { "Layout.ZStackOptions" } },
			{ name = "ScrollViewProps", native = "ScrollingFrameProps", parts = { "Layout.ScrollViewOptions" } },
			{ name = "GridProps", native = "FrameProps", parts = { "Layout.GridOptions" } },
			{ name = "AdaptiveStackProps", native = "FrameProps", parts = { "Layout.AdaptiveStackOptions" } },
			{ name = "ViewThatFitsProps", native = "FrameProps", parts = { "Layout.ViewThatFitsOptions" } },
			{ name = "ErrorBoundaryProps", native = "FrameProps", parts = { "Layout.ErrorBoundaryOptions" } },
			{ name = "DividerProps", native = "FrameProps", parts = { "Layout.DividerOptions" } },
			{ name = "SpacerProps", native = "FrameProps", parts = { "Layout.SpacerOptions" } },
			{ name = "RegionProps", native = "FrameProps", parts = { "Layout.RegionOptions" } },
			{ name = "CompositionProps", native = "FrameProps", parts = { "Layout.CompositionOptions" } },
		},
	},
	{
		output = "src/ui/media_props.luau",
		modules = { Media = "./media_types" },
		recipes = {
			{ name = "TextProps", native = "TextLabelNativeProps", parts = { "Media.TextOptions" } },
			{ name = "LabelProps", native = "FrameNativeProps", parts = { "Media.LabelOptions" } },
			{ name = "ImageProps", native = "ImageLabelNativeProps", parts = { "Media.ImageOptions" } },
			{ name = "BadgeProps", native = "TextLabelProps", parts = { "Media.BadgeOptions" } },
			{ name = "StatusIndicatorProps", native = "TextLabelProps", parts = { "Media.StatusIndicatorOptions" } },
			{ name = "PathProps", native = "FrameProps", parts = { "Media.PathOptions" } },
			{ name = "ProgressViewProps", native = "FrameProps", parts = { "Media.ProgressViewOptions" } },
			{ name = "SkeletonProps", native = "FrameProps", parts = { "Media.SkeletonOptions" } },
			{ name = "AsyncImageProps", native = "FrameProps", parts = { "Media.AsyncImageOptions" } },
			{ name = "AvatarProps", native = "TextButtonProps", parts = { "Media.AvatarOptions" } },
			{ name = "AvatarGroupProps", native = "FrameProps", parts = { "Media.AvatarGroupOptions" } },
			{ name = "StageProps", flat = true, native = "ViewportFrameProps", parts = { "Media.StageOptions" } },
		},
	},
	{
		output = "src/ui/input_props.luau",
		modules = {
			Inputs = "./input_types",
			Dates = "./date_time_picker_types",
			Colors = "./color_picker_types",
		},
		recipes = {
			{
				name = "ButtonProps",
				native = "TextButtonProps",
				parts = with(BUTTON, "Inputs.ButtonOptions", "Inputs.TextButtonOptions"),
			},
			{
				name = "ToggleProps",
				native = "TextButtonProps",
				parts = with(BUTTON, "Inputs.ToggleOptions", "Inputs.TextButtonOptions"),
				variants = {
					{ name = "ToggleCellProps", parts = { "Inputs.CellBinding<boolean>" } },
					{ name = "ToggleRequestProps", parts = { "Inputs.RequestBinding<boolean>" } },
				},
			},
			{
				name = "TextInputProps",
				native = "TextBoxProps",
				parts = FIELD,
				variants = {
					{
						name = "TextInputCellProps",
						parts = { "Inputs.CellBinding<string>", "Inputs.TextPresentation" },
					},
					{
						name = "TextInputRequestProps",
						parts = { "Inputs.RequestBinding<string>", "Inputs.TextPresentation" },
					},
					{
						name = "TextInputNumberCellProps",
						parts = { "Inputs.CellBinding<string>", "Inputs.NumberPresentation" },
					},
					{
						name = "TextInputNumberRequestProps",
						parts = { "Inputs.RequestBinding<string>", "Inputs.NumberPresentation" },
					},
				},
			},
			{
				name = "NumberInputProps",
				native = "TextBoxProps",
				parts = with(FIELD, "Inputs.NumberInputModel"),
				variants = {
					{ name = "NumberInputCellProps", parts = { "Inputs.CellBinding<string>" } },
					{ name = "NumberInputRequestProps", parts = { "Inputs.RequestBinding<string>" } },
				},
			},
			{
				name = "StepperProps",
				native = "FrameProps",
				parts = { "Inputs.ValueOptions", "Inputs.StepperOptions" },
				variants = {
					{ name = "StepperCellProps", parts = { "Inputs.CellBinding<number>" } },
					{ name = "StepperRequestProps", parts = { "Inputs.RequestBinding<number>" } },
				},
			},
			{
				name = "SliderProps",
				native = "FrameProps",
				parts = { "Inputs.ValueOptions", "Inputs.SliderOptions" },
				variants = {
					{ name = "SliderCellProps", parts = { "Inputs.SliderCellBinding" } },
					{ name = "SliderRequestProps", parts = { "Inputs.SliderRequestBinding" } },
					{ name = "SliderRangeProps", parts = { "Inputs.SliderRangeBinding" } },
				},
			},
			{
				name = "RatingProps",
				native = "TextButtonProps",
				parts = { "Inputs.RatingOptions" },
				variants = {
					{ name = "RatingCellProps", parts = { "Inputs.LevelCellBinding" } },
					{ name = "RatingRequestProps", parts = { "Inputs.LevelRequestBinding" } },
					{ name = "RatingReadOnlyProps", parts = { "Inputs.LevelReadOnlyBinding" } },
				},
			},
			{
				name = "LevelPickerProps",
				native = "TextButtonProps",
				parts = { "Inputs.LevelPickerOptions" },
				variants = {
					{ name = "LevelPickerCellProps", parts = { "Inputs.LevelCellBinding" } },
					{ name = "LevelPickerRequestProps", parts = { "Inputs.LevelRequestBinding" } },
					{ name = "LevelPickerReadOnlyProps", parts = { "Inputs.LevelReadOnlyBinding" } },
				},
			},
			{
				name = "ChipProps",
				native = "TextButtonNativeProps",
				parts = with(BUTTON, "Inputs.ChipOptions", "Inputs.TextButtonOptions"),
				variants = {
					{ name = "ChipCellProps", parts = { "Inputs.ChipCellSelection" } },
					{ name = "ChipRequestProps", parts = { "Inputs.ChipRequestSelection" } },
					{ name = "ChipRemovableProps", parts = { "Inputs.ChipRemoval" } },
				},
			},
			{
				name = "ShortcutHintProps",
				native = "TextLabelNativeProps",
				parts = { "Inputs.ShortcutHintOptions" },
				variants = {
					{ name = "ShortcutHintKeysProps", parts = { "Inputs.ShortcutKeys" } },
					{ name = "ShortcutHintActionProps", parts = { "Inputs.ShortcutAction" } },
					{ name = "ShortcutHintKeyProps", parts = { "Inputs.ShortcutAdaptiveKey" } },
					{ name = "ShortcutHintGamepadProps", parts = { "Inputs.ShortcutAdaptiveGamepad" } },
				},
			},
			{ name = "ButtonGuideProps", native = "FrameNativeProps", parts = { "Inputs.ButtonGuideOptions" } },
			{ name = "DateTimePickerProps", native = "FrameProps", parts = { "Dates.DateTimePickerOptions" } },
			{ name = "ColorPickerProps", native = "FrameProps", parts = { "Colors.ColorPickerOptions" } },
		},
	},
	{
		output = "src/ui/navigation_props.luau",
		modules = { Nav = "./navigation_types", Inputs = "./input_types" },
		recipes = {
			{
				name = "MenuSpec",
				params = "V = string",
				native = "FrameProps",
				parts = { "Nav.MenuOptions<V>" },
			},
			{
				name = "PickerSpec",
				params = "V = string",
				native = "GuiObjectProps",
				parts = { "Nav.PickerCommon<V>" },
				variants = {
					{ name = "SinglePickerSpec", parts = { "Nav.SingleSelection<V>" } },
					{ name = "MultiplePickerSpec", parts = { "Nav.MultipleSelection<V>" } },
				},
			},
			{
				name = "SplitButtonSpec",
				params = "V = string",
				native = "FrameProps",
				parts = { "Nav.SplitButtonOptions<V>" },
			},
			{ name = "ComboBoxSpec", native = "FrameProps", parts = { "Nav.ComboBoxOptions" } },
			{ name = "DisclosureGroupSpec", native = "FrameProps", parts = { "Nav.DisclosureGroupOptions" } },
			{
				name = "CollapsibleViewSpec",
				native = "TextButtonProps",
				parts = with(BUTTON, "Nav.CollapsibleViewOptions"),
			},
			{
				name = "AlertSpec",
				params = "P = unknown",
				native = "FrameProps",
				parts = { "Nav.AlertOptions<P>" },
			},
			{ name = "SheetSpec", native = "FrameProps", parts = { "Nav.SheetOptions" } },
			{ name = "CalloutSpec", native = "FrameProps", parts = { "Nav.CalloutOptions" } },
			{ name = "TabViewSpec", native = "FrameProps", parts = { "Nav.TabViewOptions" } },
			{
				name = "NavigationStackSpec",
				params = "P = unknown",
				native = "FrameProps",
				parts = { "Nav.NavigationStackOptions<P>" },
			},
			{ name = "PageViewSpec", native = "FrameProps", parts = { "Nav.PageViewOptions" } },
			{
				name = "NavigationSplitViewProps",
				native = "FrameProps",
				parts = { "Nav.NavigationSplitViewOptions" },
			},
		},
	},
	{
		output = "src/ui/radial_props.luau",
		modules = { Radial = "./radial_types" },
		recipes = {
			{
				name = "RadialMenuSpec",
				params = "V = string",
				native = "FrameProps",
				parts = { "Radial.RadialMenuOptions<V>" },
			},
		},
	},
	{
		output = "src/ui/overlay_props.luau",
		modules = { Overlay = "./overlay_types" },
		recipes = {
			{ name = "DialogSpec", native = "FrameProps", parts = { "Overlay.DialogOptions" } },
			{ name = "PopoverSpec", native = "FrameProps", parts = { "Overlay.PopoverOptions" } },
			{ name = "NoticeSpec", native = "FrameProps", parts = { "Overlay.NoticeOptions" } },
			{ name = "NavBarSpec", native = "FrameProps", parts = { "Overlay.NavBarOptions" } },
			{ name = "ToastSpec", native = "FrameProps", parts = { "Overlay.ToastOptions" } },
		},
	},
	{
		output = "src/ui/collection_props.luau",
		modules = { Collections = "./collection_types" },
		recipes = {
			{
				name = "CollectionShape",
				hidden = true,
				params = "V, K",
				overrides = { rowActions = "((current: Compose.ReadOnlyValue<V>, key: K) -> RowActionsOptionsInput?)?" },
				native = "ScrollingFrameProps",
				parts = {
					"Collections.SelectionOptions<V, K>",
					"Collections.ReorderOptions<V, K>",
					"Collections.HierarchyOptions<V, K>",
					"Collections.CollectionOptions<V, K>",
				},
				variants = {
					keyed("KeyedCollectionSpec", "Collections.OptionalChildren<V>"),
					identity("IdentityCollectionSpec", "Collections.OptionalChildren<V>"),
					keyed("KeyedOutlineSpec", "Collections.RequiredChildren<V>"),
					identity("IdentityOutlineSpec", "Collections.RequiredChildren<V>"),
				},
			},
			{ name = "RowActionsOptions", native = "FrameProps", parts = { "Collections.RowActionsFields" } },
			{
				name = "RowActionsSpec",
				native = "FrameProps",
				parts = { "Collections.RowActionsFields", "Collections.RowActionsContent" },
			},
			{ name = "CellEditorSpec", native = "FrameProps", parts = { "Collections.CellEditorOptions" } },
			{
				name = "TableShape",
				hidden = true,
				params = "V, K",
				overrides = { rowActions = "((current: Compose.ReadOnlyValue<V>, key: K) -> RowActionsOptionsInput?)?" },
				native = "FrameProps",
				parts = {
					"Collections.SelectionOptions<V, K>",
					"Collections.ReorderOptions<V, K>",
					"Collections.HierarchyOptions<V, K>",
					"Collections.TableOptions<V, K>",
				},
				variants = {
					{
						name = "KeyedTableSpec",
						parts = { "Collections.OptionalChildren<V>", "Collections.Keyed<V, K>" },
						inputs = { key = "(((item: V, index: number) -> K) | string)?" },
					},
					identity("IdentityTableSpec", "Collections.OptionalChildren<V>"),
				},
			},
			{
				name = "CollectionSpec",
				params = "V, K",
				alias = "KeyedCollectionSpec<V, K> | IdentityCollectionSpec<V>",
			},
			{ name = "OutlineSpec", params = "V, K", alias = "KeyedOutlineSpec<V, K> | IdentityOutlineSpec<V>" },
			{ name = "TableSpec", params = "V, K", alias = "KeyedTableSpec<V, K> | IdentityTableSpec<V>" },
		},
	},
	{
		output = "src/ui/content_props.luau",
		modules = { Content = "./content_types" },
		recipes = {
			{ name = "PaginationSpec", native = "FrameProps", parts = { "Content.PaginationOptions" } },
			{ name = "StepIndicatorSpec", native = "FrameProps", parts = { "Content.StepIndicatorOptions" } },
			{ name = "VoteSpec", native = "FrameProps", parts = { "Content.VoteOptions" } },
			{ name = "CardSpec", native = "FrameProps", parts = { "Content.CardOptions" } },
		},
	},
	{
		output = "src/ui/effect_props.luau",
		modules = { Effects = "./effect_types" },
		recipes = {
			{ name = "FlashProps", native = "FrameProps", parts = { "Effects.FlashOptions" } },
		},
	},
	{
		output = "src/ui/zoom_travel_props.luau",
		modules = { ZoomTravel = "./zoom_travel_types" },
		recipes = {
			{ name = "ZoomViewProps", native = "ScrollingFrameProps", parts = { "ZoomTravel.ZoomViewOptions" } },
			{ name = "TravelProps", native = "FrameProps", parts = { "ZoomTravel.TravelOptions" } },
		},
	},
}

local ENGINE = "src/ui/engine_types.luau"

type FieldReader = (string, string) -> { string }

local function tableFields(): FieldReader
	local modules: { [string]: { [string]: Luau.Node } } = {}
	return function(path: string, name: string): { string }
		local types = modules[path]
		if types == nil then
			local parsed, problem = Luau.parse(Files.text(path))
			assert(parsed, `control_props: cannot parse {path}: {problem}`)
			types = {}
			for _, statement in Luau.items(parsed.root, "statements") do
				if Luau.tag(statement) == "typealias" and statement.export ~= nil then
					local key, value = Luau.tokenText(statement, "name"), Luau.child(statement, "type")
					if key and value then
						types[key] = value
					end
				end
			end
			modules[path] = types
		end
		local node = types[name]
		assert(node, `control_props: {path} has no exported type {name}`)
		assert(Luau.tag(node) == "table", `control_props: {name} in {path} must be one table type`)
		local fields: { string } = {}
		for _, entry in Luau.items(node, "entries") do
			local key = Luau.tokenText(entry, "key")
			if key then
				table.insert(fields, key)
			end
		end
		return fields
	end
end

export type Imports = { aliasOf: { [string]: string }, pathOf: { [string]: string } }

local function splitArguments(text: string?): { string }
	if text == nil then
		return {}
	end
	local inner = assert(string.match(text, "^%s*<(.*)>%s*$"), `control_props: malformed type arguments {text}`)
	local result: { string } = {}
	local depth, start = 0, 1
	for index = 1, #inner do
		local character = string.sub(inner, index, index)
		if character == "<" or character == "{" or character == "(" then
			depth += 1
		elseif character == ">" or character == "}" or character == ")" then
			depth -= 1
		elseif character == "," and depth == 0 then
			table.insert(result, (string.gsub(string.sub(inner, start, index - 1), "^%s*(.-)%s*$", "%1")))
			start = index + 1
		end
	end
	table.insert(result, (string.gsub(string.sub(inner, start), "^%s*(.-)%s*$", "%1")))
	return result
end

type Declared = {
	parsed: Luau.Parsed,
	source: string,
	types: { [string]: Luau.Node },
	exported: { [string]: boolean },
	requires: { [string]: string },
}

local function declaredFields(): (
	string,
	string,
	string?,
	string,
	Imports
) -> ({ [string]: string }, { [string]: string })
	local modules: { [string]: Declared } = {}
	local function load(path: string): Declared
		local found = modules[path]
		if found then
			return found
		end
		local source = Files.text(path)
		local parsed, problem = Luau.parse(source)
		assert(parsed, `control_props: cannot parse {path}: {problem}`)
		local declared: Declared = { parsed = parsed, source = source, types = {}, exported = {}, requires = {} }
		for _, statement in Luau.items(parsed.root, "statements") do
			if Luau.tag(statement) == "typealias" then
				local key = Luau.tokenText(statement, "name")
				if key then
					declared.types[key] = statement
					declared.exported[key] = statement.export ~= nil
				end
			end
		end
		for name, target in string.gmatch(source, '\nlocal ([%a_][%w_]*) = require%("([^"]+)"%)') do
			if name and target then
				declared.requires[name] = target
			end
		end
		modules[path] = declared
		return declared
	end
	local function slice(declared: Declared, node: Luau.Node): (number, number)
		local location = Luau.location(node)
		return Luau.offset(declared.parsed, location.beginLine, location.beginColumn),
			Luau.offset(declared.parsed, location.endLine, location.endColumn) - 1
	end
	return function(
		path: string,
		name: string,
		arguments: string?,
		alias: string,
		imports: Imports
	): ({ [string]: string }, { [string]: string })
		local declared = load(path)
		local statement = assert(declared.types[name], `control_props: {path} has no type {name}`)
		local generics: { [string]: string } = {}
		local values = splitArguments(arguments)
		for index, generic in Luau.items(statement, "generics") do
			local key = assert(Luau.tokenText(generic, "name"), `control_props: {name} has an unnamed generic`)
			generics[key] = values[index] or key
		end
		local function importAlias(prefix: string): string
			local target = declared.requires[prefix]
			if target == nil then
				return prefix
			end
			local existing = imports.aliasOf[target]
			if existing then
				return existing
			end
			assert(imports.pathOf[prefix] == nil, `control_props: alias {prefix} names two modules`)
			imports.aliasOf[target], imports.pathOf[prefix] = prefix, target
			return prefix
		end
		local result: { [string]: string } = {}
		local access: { [string]: string } = {}
		local entries: { Luau.Node } = {}
		local function gather(node: Luau.Node)
			if Luau.tag(node) == "table" then
				for _, entry in Luau.items(node, "entries") do
					table.insert(entries, entry)
				end
			elseif Luau.tag(node) == "intersection" then
				for _, part in Luau.items(node, "types") do
					gather(part)
				end
			elseif Luau.tag(node) == "reference" and Luau.child(node, "prefix") == nil then
				local key = assert(Luau.tokenText(node, "name"))
				local parameters = Luau.items(node, "parameters")
				local target = declared.types[key]
				if key == "index" then
					local class = string.gsub(string.gsub(name, "Props$", ""), "Native$", "")
					local call = assert(declared.types[assert(Luau.tokenText(parameters[1], "name"))], name)
					local forms = Luau.items(assert(Luau.child(call, "type")), "parameters")[1]
					for _, form in Luau.items(forms, "entries") do
						if Luau.tokenText(form, "key") == class then
							gather(assert(Luau.child(form, "value")))
						end
					end
				elseif target then
					for index, generic in Luau.items(target, "generics") do
						local argument = if parameters[index] then Luau.tokenText(parameters[index], "name") else nil
						if argument then
							generics[assert(Luau.tokenText(generic, "name"))] = argument
						end
					end
					gather(assert(Luau.child(target, "type")))
				end
			end
		end
		gather(assert(Luau.child(statement, "type")))
		for _, entry in entries do
			local key = Luau.tokenText(entry, "key")
			local value = Luau.child(entry, "value")
			if key == nil or value == nil or (key == "ref" and string.sub(name, -11) == "NativeProps") then
				continue
			end
			local first, last = slice(declared, value)
			local edits: { { first: number, last: number, text: string } } = {}
			Luau.walk(value, function(node: Luau.Node): boolean
				local tag = Luau.tag(node)
				assert(tag ~= "typeof", `control_props: {name}.{key} uses typeof`)
				if tag ~= "reference" then
					return true
				end
				local nameToken = assert(Luau.child(node, "name"))
				local prefixToken = Luau.child(node, "prefix")
				local text = assert(Luau.text(nameToken))
				local replacement: string? = nil
				if prefixToken then
					replacement = importAlias(assert(Luau.text(prefixToken))) .. "." .. text
				elseif generics[text] then
					replacement = generics[text]
				elseif declared.types[text] then
					assert(declared.exported[text], `control_props: {path} must export {text} for {name}.{key}`)
					replacement = alias .. "." .. text
				end
				if replacement then
					local from = slice(declared, prefixToken or nameToken)
					local _, to = slice(declared, nameToken)
					table.insert(edits, { first = from, last = to, text = replacement })
				end
				return true
			end)
			table.sort(edits, function(a: { first: number }, b: { first: number }): boolean
				return a.first > b.first
			end)
			local text = string.sub(declared.source, first, last)
			for _, edit in edits do
				text = string.sub(text, 1, edit.first - first) .. edit.text .. string.sub(text, edit.last - first + 2)
			end
			result[key] = text
			local mode = Luau.tokenText(entry, "access")
			access[key] = if mode then mode .. " " else ""
		end
		return result, access
	end
end

type Part = { alias: string, name: string, arguments: string?, text: string }

local function parsePart(text: string): Part
	local alias, name, arguments = string.match(text, "^([%a_][%w_]*)%.([%a_][%w_]*)(.*)$")
	assert(alias and name, `control_props: malformed part {text}`)
	return { alias = alias, name = name, arguments = if arguments == "" then nil else arguments, text = text }
end

local function generate(family: Family): string
	local readFields = tableFields()
	local readDeclared = declaredFields()
	local imports: Imports = {
		aliasOf = { ["../vendor/compose/src/core"] = "Compose", ["./engine_types"] = "Engine" },
		pathOf = { Compose = "../vendor/compose/src/core", Engine = "./engine_types" },
	}
	for alias, path in family.modules do
		imports.aliasOf[path], imports.pathOf[alias] = alias, path
	end
	local blocks = {}
	local function readOnly(line: string): string
		local field = string.gsub(string.gsub(line, "^\tread ", "\t"), "^\t", "\tread ")
		return (string.gsub(field, ": { ([%w_.]+) }(%??),$", ": { read [number]: %1 }%2,"))
	end
	local function body(recipe: Recipe, extra: { string }, tail: { string }?): { string }
		local out = {}
		local seen: { [string]: string } = {}
		local native = assert(recipe.native, `control_props: {recipe.name} has no native root props`)
		local nativeTypes = readDeclared(ENGINE, native, nil, "Engine", imports)
		local nativeNames: { string } = {}
		for field in nativeTypes do
			table.insert(nativeNames, field)
		end
		table.sort(nativeNames)
		for _, field in nativeNames do
			seen[field] = native
			table.insert(out, `\t{field}: {nativeTypes[field]},`)
		end
		local parts = table.clone(recipe.parts or {})
		for _, part in extra do
			table.insert(parts, part)
		end
		for _, text in parts do
			local part = parsePart(text)
			local path = family.modules[part.alias]
			assert(path, `control_props: {family.output} has no module alias {part.alias}`)
			local file = "src/ui/" .. string.sub(path, 3) .. ".luau"
			local declared, access = readDeclared(file, part.name, part.arguments, part.alias, imports)
			for _, field in readFields(file, part.name) do
				assert(
					seen[field] == nil,
					`control_props: {recipe.name} receives {field} from {seen[field]} and {text}`
				)
				seen[field] = text
				local override = recipe.overrides and recipe.overrides[field]
				table.insert(out, `\t{access[field]}{field}: {override or declared[field]},`)
			end
		end
		if tail then
			table.move(tail, 1, #tail, #out + 1, out)
		end
		table.insert(out, "\t[number]: Engine.Child?,")
		return out
	end
	local function shapeBlocks(recipe: Recipe, variants: { Variant }, params: string, arguments: string)
		local order: { string } = {}
		local variantTypes: { [string]: { [string]: string } } = {}
		local modes: { [string]: string } = {}
		for _, variant in variants do
			local fields: { [string]: string } = {}
			for _, text in variant.parts do
				local part = parsePart(text)
				local path = family.modules[part.alias]
				assert(path, `control_props: {family.output} has no module alias {part.alias}`)
				local file = "src/ui/" .. string.sub(path, 3) .. ".luau"
				local declared, access = readDeclared(file, part.name, part.arguments, part.alias, imports)
				for _, field in readFields(file, part.name) do
					assert(fields[field] == nil, `control_props: {variant.name} receives {field} twice`)
					if not table.find(order, field) then
						table.insert(order, field)
					end
					assert(
						modes[field] == nil or modes[field] == access[field],
						`control_props: {recipe.name}.{field} has conflicting access modes`
					)
					modes[field] = access[field]
					fields[field] = declared[field]
				end
			end
			variantTypes[variant.name] = fields
		end
		local shape = if recipe.hidden
			then recipe.name
			else string.gsub(string.gsub(recipe.name, "Props$", ""), "Spec$", "") .. "Shape"
		local leading = if recipe.params then string.sub(arguments, 2, -2) .. ", " else ""
		local function named(variant: Variant, suffix: string): string
			local values: { string } = {}
			for _, field in order do
				local own = if suffix == "Input" and variant.inputs then variant.inputs[field] else nil
				table.insert(values, own or variantTypes[variant.name][field] or "nil")
			end
			local given = if variant.arguments then variant.arguments .. ", " else leading
			local declaredParams = if variant.params then `<{variant.params}>` else params
			return `export type {variant.name}{suffix}{declaredParams} = {shape}{suffix}<{given}{table.concat(
				values,
				", "
			)}>`
		end
		local generics: { string } = {}
		local tail: { string } = {}
		for _, field in order do
			local generic = string.upper(string.sub(field, 1, 1)) .. string.sub(field, 2) .. "Field"
			table.insert(generics, generic)
			table.insert(tail, `\t{modes[field]}{field}: {generic},`)
		end
		table.insert(blocks, `type {shape}<{leading}{table.concat(generics, ", ")}> = \{`)
		for _, line in body(recipe, {}, tail) do
			table.insert(blocks, line)
		end
		table.insert(blocks, "}")
		local names: { string } = {}
		local inputs: { string } = {}
		for _, variant in variants do
			table.insert(blocks, named(variant, ""))
			table.insert(names, variant.name .. arguments)
			table.insert(inputs, variant.name .. "Input" .. arguments)
		end
		if not recipe.hidden then
			table.insert(blocks, `export type {recipe.name}{params} = {table.concat(names, " | ")}`)
		end
		table.insert(blocks, `type {shape}Input<{leading}{table.concat(generics, ", ")}> = \{`)
		for _, line in body(recipe, {}, tail) do
			table.insert(blocks, readOnly(line))
		end
		table.insert(blocks, "}")
		for _, variant in variants do
			table.insert(blocks, named(variant, "Input"))
		end
		if not recipe.hidden then
			table.insert(blocks, `export type {recipe.name}Input{params} = {table.concat(inputs, " | ")}`)
		end
	end
	local function claim(
		recipe: Recipe,
		parts: { string },
		seen: { [string]: string },
		modes: { [string]: string }?
	): { string }
		local overrides: { string } = {}
		for _, text in parts do
			local part = parsePart(text)
			local path = family.modules[part.alias]
			assert(path, `control_props: {family.output} has no module alias {part.alias}`)
			local file = "src/ui/" .. string.sub(path, 3) .. ".luau"
			local declared, access = readDeclared(file, part.name, part.arguments, part.alias, imports)
			for _, field in readFields(file, part.name) do
				assert(
					seen[field] == nil,
					`control_props: {recipe.name} receives {field} from {seen[field]} and {text}`
				)
				seen[field] = text
				if modes then
					modes[field] = access[field]
				end
				local item, optional = string.match(declared[field], "^{ ([%w_.]+) }(%??)$")
				if item then
					table.insert(overrides, `read {field}: \{ read [number]: {item} }{optional}`)
				end
			end
		end
		return overrides
	end
	local forms: { string } = {}
	local commons: { string } = {}
	local function composed(recipe: Recipe)
		local native = assert(recipe.native, `control_props: {recipe.name} has no native root props`)
		local seen: { [string]: string } = {}
		for field in readDeclared(ENGINE, native, nil, "Engine", imports) do
			seen[field] = native
		end
		local parts = recipe.parts or {}
		local reads = claim(recipe, parts, seen)
		local class = string.gsub(string.gsub(native, "Props$", ""), "Native$", "")
		local isNative = string.sub(native, -11) == "NativeProps"
		local common = table.concat({ `Engine.{class}Fields`, table.unpack(parts) }, " & ")
		local stem = string.gsub(string.gsub(recipe.name, "Props$", ""), "Spec$", "")
		local variants: { Variant } = recipe.variants or { { name = recipe.name, parts = {} } }
		local order: { string } = {}
		local modes: { [string]: string } = {}
		local owned: { [string]: { [string]: string } } = {}
		for _, variant in variants do
			local fields = table.clone(seen)
			claim(recipe, variant.parts, fields, modes)
			for field in seen do
				fields[field] = nil
			end
			for field in fields do
				if not table.find(order, field) then
					table.insert(order, field)
				end
			end
			owned[variant.name] = fields
		end
		table.sort(order)
		if recipe.variants then
			table.insert(commons, `type {stem}Common = {common}`)
			common = stem .. "Common"
		end
		local names: { string } = {}
		for _, variant in variants do
			local absent: { string } = {}
			for _, field in order do
				if owned[variant.name][field] == nil then
					table.insert(absent, `{modes[field]}{field}: nil`)
				end
			end
			local root = if isNative then `Engine.Leaf<"{variant.name}">` else `Engine.Root<"{variant.name}", {class}>`
			local form = table.concat({ root, common, table.unpack(variant.parts) }, " & ")
			if #absent > 0 then
				form ..= ` & \{ {table.concat(absent, ", ")} }`
			end
			table.insert(forms, `{variant.name}: {form}`)
			if #reads > 0 then
				table.insert(forms, `{variant.name}Input: \{ {table.concat(reads, ", ")} }`)
			end
			table.insert(names, variant.name)
		end
		for _, name in names do
			table.insert(blocks, `export type {name} = index<Forms, "{name}">`)
			table.insert(blocks, `export type {name}Input = index<Forms, "{name}Input">`)
		end
		if recipe.variants then
			table.insert(blocks, `export type {recipe.name} = {table.concat(names, " | ")}`)
			table.insert(blocks, `export type {recipe.name}Input = {table.concat(names, "Input | ")}Input`)
		end
	end
	for _, recipe in family.recipes do
		local params = if recipe.params then `<{recipe.params}>` else ""
		local arguments = if recipe.params
			then "<" .. string.gsub(string.gsub(recipe.params, "%s*=%s*[^,]+", ""), "%s+", " ") .. ">"
			else ""
		if recipe.alias then
			table.insert(blocks, `export type {recipe.name}{params} = {recipe.alias}`)
			local aliasInput = string.gsub(recipe.alias, "[%w_]+", function(name: string): string
				return if string.sub(name, -4) == "Spec" or string.sub(name, -5) == "Props"
					then name .. "Input"
					else name
			end)
			table.insert(blocks, `export type {recipe.name}Input{params} = {aliasInput}`)
		elseif recipe.params == nil and not recipe.flat then
			composed(recipe)
		elseif recipe.variants then
			shapeBlocks(recipe, recipe.variants, params, arguments)
		else
			table.insert(blocks, `export type {recipe.name}{params} = \{`)
			for _, line in body(recipe, {}) do
				table.insert(blocks, line)
			end
			table.insert(blocks, "}")
			table.insert(blocks, `export type {recipe.name}Input{params} = \{`)
			for _, line in body(recipe, {}) do
				table.insert(blocks, readOnly(line))
			end
			table.insert(blocks, "}")
		end
	end
	if #forms > 0 then
		table.insert(blocks, 1, `type Forms = Engine.Forms<\{\n{table.concat(forms, ",\n")},\n}>`)
		table.move(blocks, 1, #blocks, #commons + 1)
		table.move(commons, 1, #commons, 1, blocks)
	end
	local text = table.concat(blocks, "\n")
	local lines = { "--!strict" }
	local aliases: { string } = {}
	for alias in imports.pathOf do
		if string.find(text, "%f[%w_]" .. alias .. "%.") then
			table.insert(aliases, alias)
		end
	end
	table.sort(aliases)
	for _, alias in aliases do
		table.insert(lines, `local {alias} = require("{imports.pathOf[alias]}")`)
	end
	table.insert(lines, "")
	table.insert(lines, text)
	table.insert(lines, "")
	table.insert(lines, "return {}")
	table.insert(lines, "")
	return table.concat(lines, "\n")
end

local function format(text: string, scratch: string): string
	local formatted = text
	for _ = 1, 2 do
		Files.write(scratch, formatted)
		local result = Run.capture({ "stylua", scratch }, { timeout = 120 })
		if not result.ok then
			error(("stylua could not format the generated control props: %s%s"):format(result.stdout, result.stderr), 0)
		end
		formatted = Files.text(scratch)
	end
	Files.remove(scratch)
	return formatted
end

local ControlProps = {}

ControlProps.FAMILIES = FAMILIES

function ControlProps.optionOrigins(root: string): { [string]: { [string]: string } }
	local readFields = tableFields()
	local cache: { [string]: TypeFields.Module } = {}
	local origins: { [string]: { [string]: string } } = {}
	for _, family in FAMILIES do
		local function fields(parts: { string }): { [string]: string }
			local found: { [string]: string } = {}
			for _, text in parts do
				local part = parsePart(text)
				local module = assert(family.modules[part.alias])
				local file = Files.join(root, "src/ui", string.sub(module, 3) .. ".luau")
				for _, field in readFields(file, part.name) do
					if string.match(field, "^[a-z]") then
						found[field] = part.name
					end
				end
			end
			return found
		end
		for _, recipe in family.recipes do
			local base = fields(recipe.parts or {})
			if recipe.native then
				local native = assert(TypeFields.fields(root, cache, ENGINE, recipe.native), recipe.native)
				for field in native.named do
					if string.match(field, "^[a-z]") then
						base[field] = recipe.native
					end
				end
			end
			for field in recipe.overrides or {} do
				base[field] = nil
			end
			if recipe.variants then
				local common = table.clone(base)
				for _, variant in recipe.variants do
					local variantFields = table.clone(common)
					for field, origin in fields(variant.parts) do
						variantFields[field] = origin
						base[field] = origin
					end
					origins[variant.name] = variantFields
				end
			end
			if recipe.alias then
				for name in string.gmatch(recipe.alias, "([%w_]+)[<| ]") do
					for field, origin in origins[name] or {} do
						base[field] = base[field] or origin
					end
				end
			end
			if not recipe.hidden then
				origins[recipe.name] = base
			end
		end
	end
	return origins
end

function ControlProps.generate(family: Family, scratchDirectory: string): string
	local name = assert(string.match(family.output, "[^/]+$"), "control_props: output has no file name")
	return format(generate(family), Files.join(scratchDirectory, name))
end

function ControlProps.stale(scratchDirectory: string): ({ string }, { [string]: string })
	local stale: { string } = {}
	local texts: { [string]: string } = {}
	for _, family in FAMILIES do
		local text = ControlProps.generate(family, scratchDirectory)
		local current = if Files.isFile(family.output) then Files.text(family.output) else nil
		if current ~= text then
			table.insert(stale, family.output)
			texts[family.output] = text
		end
	end
	local fieldsText = format(DesignFields.generate("."), Files.join(scratchDirectory, "fields.luau"))
	local current = if Files.isFile(DesignFields.OUTPUT) then Files.text(DesignFields.OUTPUT) else nil
	if current ~= fieldsText then
		table.insert(stale, DesignFields.OUTPUT)
		texts[DesignFields.OUTPUT] = fieldsText
	end
	return stale, texts
end

return ControlProps
