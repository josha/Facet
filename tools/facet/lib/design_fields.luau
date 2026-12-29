--!strict
local Files = require("./files")
local Luau = require("./luau")
local TypeFields = require("./type_fields")

export type Field = { type: string, options: { string }?, datatype: string?, also: { string }? }

local OUTPUT = "src/design/fields.luau"
local HOST_CLASSES = {
	"BillboardGui",
	"CanvasGroup",
	"Frame",
	"ImageButton",
	"ImageLabel",
	"ScrollingFrame",
	"SurfaceGui",
	"TextBox",
	"TextButton",
	"TextLabel",
	"UIAspectRatioConstraint",
	"UICorner",
	"UIFlexItem",
	"UIGradient",
	"UIGridLayout",
	"UIListLayout",
	"UIPadding",
	"UIScale",
	"UISizeConstraint",
	"UIStroke",
	"ViewportFrame",
}
local CONTROLS = "src/ui/control_types.luau"
local ENGINE = "src/ui/engine_types.luau"

local VALUE_FIELDS: { [string]: string } = {
	Boolean = "boolean",
	String = "string",
	Number = "number",
	Color3 = "color",
	ColorSequence = "value",
	NumberSequence = "value",
}

local NODES: { [string]: boolean } = {
	Attachment = true,
	BasePart = true,
	GuiInstance = true,
	Instance = true,
	Model = true,
	PVInstance = true,
}

local DATATYPES: { [string]: boolean } = {
	Font = true,
	UDim2 = true,
	UDim = true,
	Vector2 = true,
	Vector3 = true,
	Rect = true,
	NumberRange = true,
}

local function trim(text: string): string
	return (string.gsub(text, "^%s+", ""):gsub("%s+$", ""))
end

local function unwrap(text: string): string
	local current = trim(text)
	while true do
		local optional = string.match(current, "^(.-)%?$")
		if optional then
			current = trim(optional)
		end
		local inner = string.match(current, "^%((.*)%)$")
		if inner and not string.find(inner, "->", 1, true) then
			current = trim(inner)
		elseif optional == nil then
			return current
		end
	end
end

local function splitUnion(text: string): { string }
	local parts: { string } = {}
	local depth, start = 0, 1
	for index = 1, #text do
		local character = string.sub(text, index, index)
		if character == "(" or character == "<" or character == "{" then
			depth += 1
		elseif character == ")" or character == ">" or character == "}" then
			depth -= 1
		elseif character == "|" and depth == 0 then
			table.insert(parts, trim(string.sub(text, start, index - 1)))
			start = index + 1
		end
	end
	table.insert(parts, trim(string.sub(text, start)))
	return parts
end

type Module = { aliases: { [string]: string }, requires: { [string]: string } }

local modules: { [string]: Module } = {}
local resolving: { [string]: boolean } = {}
local currentFile = ""

local classify: (key: string, text: string) -> Field?

local function classifyOne(key: string, text: string): Field?
	local current = unwrap(text)
	local wrapped = string.match(current, "^[%w_]+%.Input<(.*)>$")
		or string.match(current, "^Input<(.*)>$")
		or string.match(current, "^[%w_]+%.ReadOnlyValue<(.*)>$")
	if wrapped then
		local inner = unwrap(wrapped)
		if (string.match(inner, "^[%w_]+%.([%w_]+)$") or inner) == "GuiObject" then
			return { type = "node" }
		end
		return classify(key, wrapped)
	end
	local valueName = string.match(current, "^[%w_]+%.Value([%w_]+)$") or string.match(current, "^Value([%w_]+)$")
	if valueName then
		local enum = string.match(valueName, "^Enum(%w+)$")
		if enum then
			return { type = "datatype", datatype = "Enum." .. enum }
		elseif VALUE_FIELDS[valueName] then
			return { type = VALUE_FIELDS[valueName] }
		elseif DATATYPES[valueName] then
			return { type = "datatype", datatype = valueName }
		end
		return nil
	end
	local bare = string.match(current, "^[%w_]+%.([%w_]+)$") or current
	if NODES[bare] then
		return { type = "node" }
	elseif bare == "Color3" then
		return { type = "color" }
	end
	if current == "boolean" or current == "string" or current == "number" then
		local scalar: string = current
		return { type = scalar }
	end
	local enumName = string.match(current, "^Enum%.(%w+)$")
	if enumName then
		return { type = "datatype", datatype = "Enum." .. enumName }
	end
	if DATATYPES[current] then
		return { type = "datatype", datatype = current }
	elseif VALUE_FIELDS[current] == "value" then
		return { type = "value" }
	end
	local plainName = string.gsub(current, "^([%w_%.]+)<.*>$", "%1")
	local qualifier, qualified = string.match(plainName, "^([%w_]+)%.([%w_]+)$")
	local here = modules[currentFile]
	local target = if qualifier and here then here.requires[qualifier] elseif qualifier then nil else currentFile
	local aliasName = qualified or string.match(plainName, "^([%w_]+)$")
	local info = if target then modules[target] else nil
	local aliased = if info and aliasName then info.aliases[aliasName] else nil
	if target and aliasName and aliased then
		local marker = target .. ":" .. aliasName
		if not resolving[marker] then
			resolving[marker] = true
			local saved = currentFile
			currentFile = target
			local field = classify(key, aliased)
			currentFile = saved
			resolving[marker] = nil
			return field
		end
	end
	return nil
end

local classifyKnown: (key: string, text: string) -> Field?

classify = function(key: string, text: string): Field?
	local current = unwrap(text)
	local parts = splitUnion(current)
	if #parts > 1 and string.find(current, "->", 1, true) then
		for _, part in parts do
			local field = classify(key, part)
			if field ~= nil and field.type == "content" then
				return field
			end
		end
	end
	if string.find(current, "->", 1, true) then
		if string.match(key, "^on%u") then
			return { type = "event" }
		elseif string.match(current, "^%(?%(%)%s*%->%s*[%w_%.]*GuiObject%)?$") then
			return { type = "content" }
		end
		return nil
	end
	local known = classifyKnown(key, current)
	if known ~= nil then
		return known
	end
	return if string.match(key, "^%l") then { type = "value" } else nil
end

classifyKnown = function(key: string, current: string): Field?
	local parts = splitUnion(current)
	if #parts == 1 then
		return classifyOne(key, parts[1])
	end
	local options: { string } = {}
	local found: Field? = nil
	for _, part in parts do
		local option = string.match(part, '^"([^"]*)"$')
		if option ~= nil then
			table.insert(options, option)
		else
			local field = classifyOne(key, part)
			if field ~= nil and field.type == "choice" then
				local choices: { string } = field.options or {}
				for _, choice in choices do
					table.insert(options, choice)
				end
			elseif field ~= nil and (found == nil or (found.type ~= "string" and field.type == "string")) then
				found = field
			end
		end
	end
	if #options == 0 or (found ~= nil and found.type == "string") then
		return found
	elseif found ~= nil and found.type == "number" then
		return { type = "choice", options = options, also = { "number" } }
	end
	return { type = "choice", options = options }
end

local function dirname(path: string): string
	return string.match(path, "^(.*)/[^/]*$") or ""
end

local function normalize(path: string): string
	local parts: { string } = {}
	for part in string.gmatch(path, "[^/]+") do
		if part == ".." then
			table.remove(parts)
		elseif part ~= "." then
			table.insert(parts, part)
		end
	end
	return table.concat(parts, "/")
end

local function resolveRequire(root: string, from: string, spec: string): string?
	local directory = dirname(from)
	local isInit = string.match(from, "/init%.luau$") ~= nil
	local base
	if string.sub(spec, 1, 6) == "@self/" then
		base = directory .. "/" .. string.sub(spec, 7)
	elseif isInit then
		base = dirname(directory) .. "/" .. spec
	else
		base = directory .. "/" .. spec
	end
	local path = normalize(base)
	if Files.isFile(Files.join(root, path .. ".luau")) then
		return path .. ".luau"
	elseif Files.isFile(Files.join(root, path, "init.luau")) then
		return path .. "/init.luau"
	end
	return nil
end

local function scan(root: string, path: string)
	local source = Files.text(Files.join(root, path))
	local info: Module = { aliases = {}, requires = {} }
	modules[path] = info
	for line in string.gmatch(source, "[^\n]+") do
		local alias, spec = string.match(line, '^local ([%w_]+)[^=]*= require%(?%s*"([^"]+)"')
		if alias and spec then
			local resolved = resolveRequire(root, path, spec)
			if resolved then
				info.requires[alias] = resolved
			end
		end
	end
	if not string.find(source, "type", 1, true) then
		return
	end
	local parsed = Luau.parse(source)
	if parsed == nil then
		return
	end
	for _, statement in Luau.items(parsed.root, "statements") do
		local key, value = Luau.tokenText(statement, "name"), Luau.child(statement, "type")
		if Luau.tag(statement) == "typealias" and key and value then
			if Luau.tag(value) ~= "table" then
				local location = Luau.location(value)
				local first = Luau.offset(parsed, location.beginLine, location.beginColumn)
				local last = Luau.offset(parsed, location.endLine, location.endColumn) - 1
				info.aliases[key] = string.sub(source, first, last)
			end
		end
	end
end

local function scanModules(root: string)
	table.clear(modules)
	for _, entry in Files.list(Files.join(root, "src/ui")) do
		if string.match(entry.name, "%.luau$") then
			scan(root, "src/ui/" .. entry.name)
		end
	end
	for _, relative in Files.walk(Files.join(root, "src/vendor/compose/src/core")) do
		if string.match(relative, "%.luau$") then
			scan(root, "src/vendor/compose/src/core/" .. relative)
		end
	end
end

local function constructors(root: string): { [string]: { path: string, name: string } }
	local text = Files.text(Files.join(root, CONTROLS))
	local imports: { [string]: string } = {}
	for line in string.gmatch(text, "[^\n]+") do
		local alias, module = string.match(line, '^local ([%w_]+) = require%("%./([%w_]+)"%)')
		if alias and module then
			imports[alias] = module
		end
	end
	local kinds: { [string]: { path: string, name: string } } = {}
	local aliases = assert(modules[CONTROLS]).aliases
	for line in string.gmatch(text, "[^\n]+") do
		local kind, alias, typeName = string.match(line, "^\t(%u[%w]*): Constructor<([%w_]+)%.([%w_]+)")
		if kind == nil then
			local named, constructor = string.match(line, "^\t(%u[%w]*): ([%w_]+)Constructor,$")
			if named and constructor then
				local declaration = aliases[constructor .. "Constructor"]
				local seen: { [string]: boolean } = {}
				while declaration and not seen[declaration] do
					seen[declaration] = true
					local specAlias, specName = string.match(declaration, "([%w_]+)%.([%w_]+)")
					if specAlias then
						kind, alias, typeName = named, specAlias, specName
						break
					end
					declaration = aliases[trim(declaration)]
				end
				assert(kind ~= nil, `Design fields cannot resolve {named}'s constructor properties`)
			end
		end
		local module = if alias then imports[alias] else nil
		if kind and module and typeName and kinds[kind] == nil then
			kinds[kind] = { path = `src/ui/{module}.luau`, name = typeName }
		end
	end
	return kinds
end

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
		currentFile = declared.owner.path
		local field = classify(key, declared.text)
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
