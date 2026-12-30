--!strict

local Design = require("../vendor/compose/src/design/types")
local Types = require("./types")
local controls = require("./controls")
local derived = require("./fields")
local behaviors = require("./library_behaviors")
local icons = require("../ui/icons")
local ThemeTypes = require("../ui/theme_types")

local sortedKeys = behaviors.sortedKeys

local LITERAL_KINDS: { [string]: string } = {
	string = "string",
	choice = "string",
	color = "string",
	number = "number",
	boolean = "boolean",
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

local LUAU_TYPES: { [string]: string } =
	{ actions = "{ Facet.OverlayAction }", rowActions = "Facet.RowActionsOptions?" }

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
	local luauTypes: { [string]: string } = (behaviors.kinds[name] or behaviors.plain).luauTypes or {}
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

local function registeredFields(
	registered: Types.RegisteredDesign
): ({ [string]: Design.Field }, { [string]: Design.Literal })
	local fields: { [string]: Design.Field } = {}
	local defaults: { [string]: Design.Literal } = {}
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
	return fields, defaults
end

local function markTokens(kinds: { [string]: Design.Kind })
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

local function enumItem(types: Types.RobloxTypes, enumName: string, item: string): unknown
	for _, enum in types.Enum:GetEnums() do
		if tostring(enum) == enumName then
			return enum:FromName(item)
		end
	end
	return nil
end

local function convert(types: Types.RobloxTypes, datatype: string, literal: Design.Literal): unknown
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

return {
	ICONS = ICONS,
	iconOptions = iconOptions,
	plainFields = plainFields,
	fieldsOf = fieldsOf,
	seeds = seeds,
	convert = convert,
	native3dKinds = native3dKinds,
	registeredFields = registeredFields,
	markTokens = markTokens,
}
