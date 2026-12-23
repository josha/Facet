--!strict
local Files = require("./files")
local Luau = require("./luau")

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

type Declared = { source: string, node: Luau.Node, parsed: Luau.Parsed, file: string }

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

local function scan(root: string, path: string, found: { [string]: Declared }, module: string?)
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
			if Luau.tag(value) == "table" then
				if module and statement.export ~= nil then
					found[module .. "." .. key] = { source = source, node = value, parsed = parsed, file = path }
				end
			else
				local location = Luau.location(value)
				local first = Luau.offset(parsed, location.beginLine, location.beginColumn)
				local last = Luau.offset(parsed, location.endLine, location.endColumn) - 1
				info.aliases[key] = string.sub(source, first, last)
			end
		end
	end
end

local function exportedTables(root: string): { [string]: Declared }
	local found: { [string]: Declared } = {}
	table.clear(modules)
	for _, entry in Files.list(Files.join(root, "src/ui")) do
		local module = string.match(entry.name, "^(.+)%.luau$")
		if module then
			scan(root, "src/ui/" .. entry.name, found, module)
		end
	end
	for _, relative in Files.walk(Files.join(root, "src/vendor/compose/src/core")) do
		if string.match(relative, "%.luau$") then
			scan(root, "src/vendor/compose/src/core/" .. relative, found, nil)
		end
	end
	return found
end

local function constructors(root: string): { [string]: string }
	local text = Files.text(Files.join(root, CONTROLS))
	local imports: { [string]: string } = {}
	for line in string.gmatch(text, "[^\n]+") do
		local alias, module = string.match(line, '^local ([%w_]+) = require%("%./([%w_]+)"%)')
		if alias and module then
			imports[alias] = module
		end
	end
	local kinds: { [string]: string } = {}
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
			kinds[kind] = module .. "." .. typeName
		end
	end
	return kinds
end

type Derived = { fields: { [string]: Field }, children: boolean }

local function formatField(field: Field): string
	local parts = { `type = "{field.type}"` }
	if field.datatype then
		table.insert(parts, `datatype = "{field.datatype}"`)
	end
	local also = field.also
	if also then
		local quoted: { string } = {}
		for _, kind in also do
			table.insert(quoted, string.format("%q", kind))
		end
		table.insert(parts, "also = { " .. table.concat(quoted, ", ") .. " }")
	end
	local options = field.options
	if options then
		local quoted: { string } = {}
		for _, option in options do
			table.insert(quoted, string.format("%q", option))
		end
		table.insert(parts, "options = { " .. table.concat(quoted, ", ") .. " }")
	end
	return "{ " .. table.concat(parts, ", ") .. " }"
end

local function isSubset(base: { [string]: Field }, target: { [string]: Field }): boolean
	for key, field in base do
		local found = target[key]
		if found == nil or formatField(found) ~= formatField(field) then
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

local function renderFieldMap(
	lines: { string },
	indent: string,
	fields: { [string]: Field },
	base: { [string]: Field }?,
	shared: { [string]: string }
)
	local keys: { string } = {}
	for key in fields do
		if base == nil or base[key] == nil then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	for _, key in keys do
		local rendered = formatField(fields[key])
		local ref = shared[rendered]
		table.insert(lines, indent .. key .. " = " .. (ref or rendered) .. ",")
	end
end

local function render(controls: { [string]: Derived }, host: { [string]: Derived }): string
	local counts: { [string]: number } = {}
	local function tally(section: { [string]: Derived })
		for _, entry in section do
			for _, field in entry.fields do
				local rendered = formatField(field)
				counts[rendered] = (counts[rendered] or 0) + 1
			end
		end
	end
	tally(host)
	tally(controls)

	local sharedList: { string } = {}
	for rendered, count in counts do
		if count >= 4 then
			table.insert(sharedList, rendered)
		end
	end
	table.sort(sharedList)
	local shared: { [string]: string } = {}
	for index, rendered in sharedList do
		shared[rendered] = `F[{index}]`
	end

	local lines = {
		"--!strict",
		"",
		'local Types = require("./types")',
		"",
		"local F: { Types.DerivedField } = {",
	}
	for _, rendered in sharedList do
		table.insert(lines, "\t" .. rendered .. ",")
	end
	table.insert(lines, "}")
	table.insert(lines, "")
	table.insert(
		lines,
		"local function extend(base: { [string]: Types.DerivedField }, extra: { [string]: Types.DerivedField }): { [string]: Types.DerivedField }"
	)
	table.insert(lines, "\tlocal out = table.clone(base)")
	table.insert(lines, "\tfor key, value in extra do")
	table.insert(lines, "\t\tout[key] = value")
	table.insert(lines, "\tend")
	table.insert(lines, "\treturn out")
	table.insert(lines, "end")
	table.insert(lines, "")

	local hostNames: { string } = {}
	for kind in host do
		table.insert(hostNames, kind)
	end
	table.sort(hostNames)

	local bases: { [string]: Derived } = {}
	for kind, entry in host do
		bases[kind] = entry
	end
	local guiBase: { [string]: Field } = {}
	local frameEntry, labelEntry = host.Frame, host.TextLabel
	if frameEntry and labelEntry then
		for key, field in frameEntry.fields do
			local other = labelEntry.fields[key]
			if other ~= nil and formatField(other) == formatField(field) then
				guiBase[key] = field
			end
		end
	end
	local hasGuiBase = fieldCount(guiBase) >= 10
	if hasGuiBase then
		bases._Gui = { children = true, fields = guiBase }
	end

	local hostBases: { [string]: string? } = {}
	for _, kind in hostNames do
		local baseName, size = bestBase(host[kind].fields, bases, kind)
		if baseName and size >= 5 then
			hostBases[kind] = baseName
		end
	end
	local orderedHosts: { string } = {}
	local placed: { [string]: boolean } = {}
	if hasGuiBase then
		placed._Gui = true
	end
	local function placeHost(kind: string)
		if placed[kind] then
			return
		end
		local base = hostBases[kind]
		if base and not placed[base] then
			placeHost(base)
		end
		placed[kind] = true
		table.insert(orderedHosts, kind)
	end
	for _, kind in hostNames do
		placeHost(kind)
	end

	table.insert(lines, "local H: { [string]: { [string]: Types.DerivedField } } = {}")
	if hasGuiBase then
		table.insert(lines, "H._Gui = {")
		renderFieldMap(lines, "\t", guiBase, nil, shared)
		table.insert(lines, "}")
	end
	for _, kind in orderedHosts do
		local entry = host[kind]
		local baseName = hostBases[kind]
		if baseName then
			table.insert(lines, `H.{kind} = extend(H.{baseName}, \{`)
			renderFieldMap(lines, "\t", entry.fields, bases[baseName].fields, shared)
			table.insert(lines, "})")
		else
			table.insert(lines, `H.{kind} = \{`)
			renderFieldMap(lines, "\t", entry.fields, nil, shared)
			table.insert(lines, "}")
		end
	end
	table.insert(lines, "")

	local controlNames: { string } = {}
	for kind in controls do
		table.insert(controlNames, kind)
	end
	table.sort(controlNames)

	table.insert(lines, "local derived: Types.Derived = {")
	table.insert(lines, "\tcontrols = {")
	for _, kind in controlNames do
		local entry = controls[kind]
		local baseName, size = bestBase(entry.fields, bases, nil)
		table.insert(lines, "\t\t" .. kind .. " = {")
		table.insert(lines, `\t\t\tchildren = {tostring(entry.children)},`)
		if baseName and size >= 5 then
			table.insert(lines, `\t\t\tfields = extend(H.{baseName}, \{`)
			renderFieldMap(lines, "\t\t\t\t", entry.fields, bases[baseName].fields, shared)
			table.insert(lines, "\t\t\t}),")
		else
			table.insert(lines, "\t\t\tfields = {")
			renderFieldMap(lines, "\t\t\t\t", entry.fields, nil, shared)
			table.insert(lines, "\t\t\t},")
		end
		table.insert(lines, "\t\t},")
	end
	table.insert(lines, "\t},")
	table.insert(lines, "\thost = {")
	for _, kind in hostNames do
		table.insert(lines, `\t\t{kind} = \{ children = {tostring(host[kind].children)}, fields = H.{kind} },`)
	end
	table.insert(lines, "\t},")
	table.insert(lines, "}")
	table.insert(lines, "")
	table.insert(lines, "return derived")
	table.insert(lines, "")
	return table.concat(lines, "\n")
end

local DesignFields = {}

DesignFields.OUTPUT = OUTPUT
DesignFields.classify = classify

local function derive(declared: Declared): Derived
	currentFile = declared.file
	local fields: { [string]: Field } = {}
	local children = false
	for _, entry in Luau.items(declared.node, "entries") do
		local value = Luau.child(entry, "value")
		if value then
			local location = Luau.location(value)
			local first = Luau.offset(declared.parsed, location.beginLine, location.beginColumn)
			local last = Luau.offset(declared.parsed, location.endLine, location.endColumn) - 1
			local text = string.sub(declared.source, first, last)
			if entry.indexerOpen ~= nil then
				children = children or string.find(text, "Child", 1, true) ~= nil
			else
				local key = Luau.tokenText(entry, "key")
				local field = if key then classify(key, text) else nil
				if key and key ~= "Name" and field then
					fields[key] = field
				end
			end
		end
	end
	return { fields = fields, children = children }
end

function DesignFields.generate(root: string): string
	local tables = exportedTables(root)
	local controls: { [string]: Derived } = {}
	for kind, typeName in constructors(root) do
		local declared = tables[typeName]
		if declared then
			controls[kind] = derive(declared)
		end
	end
	local host: { [string]: Derived } = {}
	for _, className in HOST_CLASSES do
		local declared: Declared? = tables[`engine_types.{className}Props`]
		if declared then
			host[className] = derive(declared)
		end
	end
	return render(controls, host)
end

return DesignFields
