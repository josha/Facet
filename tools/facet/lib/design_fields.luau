--!strict
local TypeFields = require("./type_fields")
local Classify = require("./design_fields_classify")
export type Field = Classify.Field

local OUTPUT = Classify.OUTPUT
local HOST_CLASSES = Classify.HOST_CLASSES
local ENGINE = Classify.ENGINE
local modules = Classify.modules
local classify = Classify.classify
local scanModules = Classify.scanModules
local constructors = Classify.constructors
local classifyFrom = Classify.classifyFrom

type Derived = { fields: { [string]: Field }, children: boolean }

local function packField(field: Field): string
	return table.concat({
		field.type,
		field.datatype or "",
		table.concat(field.also or {}, ","),
		table.concat(field.options or {}, ","),
	}, ":")
end

local function isSubset(base: { [string]: Field }, target: { [string]: Field }): boolean
	for key, field in base do
		local found = target[key]
		if found == nil or packField(found) ~= packField(field) then
			return false
		end
	end
	return true
end

local function fieldCount(fields: { [string]: Field }): number
	local count = 0
	for _ in fields do
		count += 1
	end
	return count
end

local function bestBase(
	target: { [string]: Field },
	candidates: { [string]: Derived },
	exclude: string?
): (string?, number)
	local bestName: string? = nil
	local bestSize = 0
	for name, entry in candidates do
		if name ~= exclude then
			local size = fieldCount(entry.fields)
			if size > bestSize and isSubset(entry.fields, target) then
				bestName = name
				bestSize = size
			elseif size == bestSize and bestName ~= nil and name < bestName and isSubset(entry.fields, target) then
				bestName = name
			end
		end
	end
	return bestName, bestSize
end

local function packFields(fields: { [string]: Field }, base: { [string]: Field }?, codes: { [string]: number }): string
	local groups: { [number]: { string } } = {}
	local order: { number } = {}
	for key, field in fields do
		if base == nil or base[key] == nil then
			local code = codes[packField(field)]
			if groups[code] == nil then
				groups[code] = {}
				table.insert(order, code)
			end
			table.insert(groups[code], key)
		end
	end
	table.sort(order)
	local packed: { string } = {}
	for _, code in order do
		table.sort(groups[code])
		table.insert(packed, `{code}:{table.concat(groups[code], ",")}`)
	end
	return table.concat(packed, " ")
end

local function sortedNames(section: { [string]: Derived }): { string }
	local names: { string } = {}
	for name in section do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

local DECODER = [=[
local fields: { Types.DerivedField } = {}
for line in string.gmatch(FIELDS, "[^\n]+") do
	local parts = string.split(line, ":")
	table.insert(fields, {
		type = assert(TYPES[parts[1]], line),
		datatype = if parts[2] ~= "" then parts[2] else nil,
		also = if parts[3] ~= "" then string.split(parts[3], ",") else nil,
		options = if parts[4] ~= "" then string.split(parts[4], ",") else nil,
	})
end

local function decode(
	source: string,
	bases: { [string]: { [string]: Types.DerivedField } }
): { [string]: Types.DerivedKind }
	local kinds: { [string]: Types.DerivedKind } = {}
	for line in string.gmatch(source, "[^\n]+") do
		local name, children, base, rest = string.match(line, "^(%S+) ([+-])(%S*) ?(.*)$")
		assert(name and base and rest, line)
		local own: { [string]: Types.DerivedField } = if base == "" then {} else table.clone(bases[base])
		for code, keys in string.gmatch(rest, "(%d+):(%S+)") do
			for _, key in string.split(assert(keys), ",") do
				own[key] = assert(fields[assert(tonumber(code))], line)
			end
		end
		bases[name] = bases[name] or own
		kinds[name] = { children = children == "+", fields = own }
	end
	return kinds
end

local host = decode(HOST, {})
local bases: { [string]: { [string]: Types.DerivedField } } = {}
for name, kind in host do
	bases[name] = kind.fields
end
host._Gui = nil

local derived: Types.Derived = { controls = decode(CONTROLS, bases), host = host }

return derived
]=]

local function render(controls: { [string]: Derived }, host: { [string]: Derived }): string
	local types: { [string]: boolean } = {}
	local codes: { [string]: number } = {}
	local packed: { string } = {}
	for _, section in { host, controls } do
		for _, entry in section do
			for _, field in entry.fields do
				local text = packField(field)
				types[field.type] = true
				if codes[text] == nil then
					codes[text] = 0
					table.insert(packed, text)
				end
			end
		end
	end
	table.sort(packed)
	for index, text in packed do
		codes[text] = index
	end

	local bases: { [string]: Derived } = {}
	for kind, entry in host do
		bases[kind] = entry
	end
	local gui: { [string]: Field } = {}
	local frame, label = host.Frame, host.TextLabel
	if frame and label then
		for key, field in frame.fields do
			local other = label.fields[key]
			if other ~= nil and packField(other) == packField(field) then
				gui[key] = field
			end
		end
	end
	if fieldCount(gui) >= 10 then
		bases._Gui = { children = true, fields = gui }
	end

	local hostLines: { string } = {}
	local placed: { [string]: boolean } = {}
	local line: (name: string, entry: Derived, exclude: string?) -> string
	local function place(name: string)
		if not placed[name] then
			placed[name] = true
			table.insert(hostLines, line(name, bases[name], name))
		end
	end
	line = function(name: string, entry: Derived, exclude: string?): string
		local found, size = bestBase(entry.fields, bases, exclude)
		local base: string? = if size >= 5 then found else nil
		if base ~= nil then
			place(base)
		end
		local own = packFields(entry.fields, if base ~= nil then bases[base].fields else nil, codes)
		return `{name} {if entry.children then "+" else "-"}{base or ""} {own}`
	end
	for _, name in sortedNames(bases) do
		place(name)
	end
	local controlLines: { string } = {}
	for _, name in sortedNames(controls) do
		table.insert(controlLines, line(name, controls[name], nil))
	end

	local typeNames: { string } = {}
	for name in types do
		table.insert(typeNames, `{name} = "{name}"`)
	end
	table.sort(typeNames)
	return table.concat({
		"--!strict",
		"",
		'local Design = require("../vendor/compose/src/design/types")',
		'local Types = require("./types")',
		"",
		`local TYPES: \{ [string]: Design.FieldType } = \{ {table.concat(typeNames, ", ")} }`,
		`local FIELDS = [[\n{table.concat(packed, "\n")}\n]]`,
		`local HOST = [[\n{table.concat(hostLines, "\n")}\n]]`,
		`local CONTROLS = [[\n{table.concat(controlLines, "\n")}\n]]`,
		"",
		DECODER,
	}, "\n")
end

local DesignFields = {}

DesignFields.OUTPUT = OUTPUT
DesignFields.classify = classify

local function derive(found: TypeFields.Fields): Derived
	local fields: { [string]: Field } = {}
	for key, declared in found.named do
		local field = classifyFrom(declared.owner.path, key, declared.text)
		if key ~= "Name" and field then
			fields[key] = field
		end
	end
	local indexer = found.indexer
	return { fields = fields, children = indexer ~= nil and string.find(indexer.text, "Child", 1, true) ~= nil }
end

function DesignFields.generate(root: string): string
	scanModules(root)
	local cache: { [string]: TypeFields.Module } = {}
	local function resolve(path: string, name: string): Derived?
		local found = TypeFields.fields(root, cache, path, name)
		return if found == nil or found.union then nil else derive(found)
	end
	local controls: { [string]: Derived } = {}
	local declarations: { [string]: { path: string, name: string } } = constructors(root)
	for kind, declared in declarations do
		controls[kind] = resolve(declared.path, declared.name)
	end
	local host: { [string]: Derived } = {}
	local classes: { string } = if modules[ENGINE] then HOST_CLASSES else {}
	for _, className in classes do
		host[className] = resolve(ENGINE, `{className}Props`)
	end
	return render(controls, host)
end

return DesignFields
