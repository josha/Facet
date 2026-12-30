--!strict
local Files = require("./files")
local Luau = require("./luau")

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

return { ENGINE = ENGINE, declaredFields = declaredFields, parsePart = parsePart, tableFields = tableFields }
