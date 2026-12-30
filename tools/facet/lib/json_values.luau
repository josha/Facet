--!strict
local Json = {}

export type Object = { [string]: unknown }
export type Array = { unknown }

export type EncodeOptions = {
	indent: number?,
	sortKeys: boolean?,
	compact: boolean?,
	ascii: boolean?,
}

local NULL = table.freeze({})
type Orders = { [unknown]: { string } }
type Kinds = { [unknown]: "array" | "object" }

local orders: Orders = {}
local kinds: Kinds = {}
local floats: { [unknown]: number } = {}
setmetatable(orders, { __mode = "k" })
setmetatable(kinds, { __mode = "k" })
setmetatable(floats, { __mode = "k" })

Json.null = NULL

function Json.isNull(value: unknown): boolean
	return value == NULL
end

function Json.float(value: number): unknown
	local marker = table.freeze({})
	floats[marker] = value
	return marker
end

function Json.object(): Object
	local object: Object = {}
	kinds[object] = "object"
	orders[object] = {}
	return object
end

function Json.array<T>(items: { T }?): Array
	local array: Array = if items ~= nil then (table.clone(items) :: unknown) :: Array else {}
	kinds[array] = "array"
	return array
end

function Json.set(object: Object, key: string, value: unknown)
	if object[key] == nil then
		local order = orders[object]
		if order == nil then
			order = {}
			orders[object] = order
			kinds[object] = "object"
		end
		if table.find(order, key) == nil then
			table.insert(order, key)
		end
	end
	object[key] = value
end

function Json.keys(object: Object): { string }
	local order = orders[object]
	local seen: { [string]: boolean } = {}
	local keys: { string } = {}
	if order ~= nil then
		for _, key in order do
			if object[key] ~= nil and not seen[key] then
				seen[key] = true
				table.insert(keys, key)
			end
		end
	end
	local rest: { string } = {}
	for key in object do
		if type(key) == "string" and not seen[key] then
			table.insert(rest, key)
		end
	end
	table.sort(rest)
	for _, key in rest do
		table.insert(keys, key)
	end
	return keys
end

local function isArray(value: { [unknown]: unknown }): boolean
	local kind = kinds[value]
	if kind ~= nil then
		return kind == "array"
	end
	local count = 0
	for key in value do
		if type(key) ~= "number" then
			return false
		end
		count += 1
	end
	return count == #value
end

function Json.asObject(value: unknown): Object?
	if type(value) ~= "table" or value == NULL then
		return nil
	end
	local candidate = value :: { [unknown]: unknown }
	if kinds[candidate] == "array" then
		return nil
	end
	if kinds[candidate] == nil and next(candidate) ~= nil and isArray(candidate) then
		return nil
	end
	return candidate :: Object
end

function Json.asArray(value: unknown): Array?
	if type(value) ~= "table" or value == NULL then
		return nil
	end
	local candidate = value :: { [unknown]: unknown }
	if kinds[candidate] == "object" then
		return nil
	end
	if not isArray(candidate) then
		return nil
	end
	return candidate :: Array
end

function Json.asString(value: unknown): string?
	return if type(value) == "string" then value else nil
end

function Json.asNumber(value: unknown): number?
	return if type(value) == "number" then value else nil
end

function Json.field(value: unknown, key: string): unknown
	local object = Json.asObject(value)
	if object == nil then
		return nil
	end
	local found = object[key]
	if found == NULL then
		return nil
	end
	return found
end

function Json.stringField(value: unknown, key: string): string?
	return Json.asString(Json.field(value, key))
end

function Json.numberField(value: unknown, key: string): number?
	return Json.asNumber(Json.field(value, key))
end

function Json.objectField(value: unknown, key: string): Object?
	return Json.asObject(Json.field(value, key))
end

function Json.arrayField(value: unknown, key: string): Array?
	return Json.asArray(Json.field(value, key))
end

function Json.strings(value: unknown): { string }?
	local array = Json.asArray(value)
	if array == nil then
		return nil
	end
	local strings: { string } = {}
	for _, item in array do
		if type(item) ~= "string" then
			return nil
		end
		table.insert(strings, item)
	end
	return strings
end

return {
	NULL = NULL,
	array = Json.array,
	arrayField = Json.arrayField,
	asArray = Json.asArray,
	asNumber = Json.asNumber,
	asObject = Json.asObject,
	asString = Json.asString,
	field = Json.field,
	float = Json.float,
	floats = floats,
	isArray = isArray,
	isNull = Json.isNull,
	keys = Json.keys,
	kinds = kinds,
	null = Json.null,
	numberField = Json.numberField,
	object = Json.object,
	objectField = Json.objectField,
	set = Json.set,
	stringField = Json.stringField,
	strings = Json.strings,
}
