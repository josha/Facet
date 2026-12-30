--!strict
local Files = require("./files")
local Luau = require("./luau")

export type Module = {
	path: string,
	source: string,
	parsed: Luau.Parsed,
	types: { [string]: Luau.Node },
	statements: { [string]: Luau.Node },
	imports: { [string]: string },
}
export type Field = { text: string, owner: Module }
export type Fields = { named: { [string]: Field }, indexer: Field?, union: boolean }
type Bound = { [string]: string }

local MAX_DEPTH = 12

local TypeFields = {}

local function resolve(root: string, from: string, target: string): string?
	local base = Files.join(Files.parent(from), target)
	for _, path in { base .. ".luau", Files.join(base, "init.luau") } do
		if Files.isFile(Files.join(root, path)) then
			return Files.collapse(path)
		end
	end
	return nil
end

function TypeFields.load(root: string, cache: { [string]: Module }, path: string): Module
	local known = cache[path]
	if known then
		return known
	end
	local source = Files.text(Files.join(root, path))
	local parsed, problem = Luau.parse(source)
	assert(parsed, `cannot parse {path}: {problem}`)
	local module: Module = { path = path, source = source, parsed = parsed, types = {}, statements = {}, imports = {} }
	cache[path] = module
	for alias, target in string.gmatch(source, 'local ([%w_]+) = require%("(%.%.?/[^"]+)"%)') do
		module.imports[assert(alias)] = resolve(root, path, assert(target))
	end
	for _, statement in Luau.items(parsed.root, "statements") do
		local key, value = Luau.tokenText(statement, "name"), Luau.child(statement, "type")
		if Luau.tag(statement) == "typealias" and key and value then
			module.types[key], module.statements[key] = value, statement
		end
	end
	return module
end

function TypeFields.text(owner: Module, node: Luau.Node): string
	local at = Luau.location(node)
	return string.sub(
		owner.source,
		Luau.offset(owner.parsed, at.beginLine, at.beginColumn),
		Luau.offset(owner.parsed, at.endLine, at.endColumn) - 1
	)
end

local function substitute(text: string, bound: Bound): string
	if next(bound) == nil then
		return text
	end
	return (string.gsub(text, "%f[%w_.][%a_][%w_]*", function(word: string): string
		return bound[word] or word
	end))
end

function TypeFields.fields(root: string, cache: { [string]: Module }, path: string, name: string): Fields?
	local collect: (Module, Luau.Node, Bound, number) -> Fields
	local function composed(owner: Module, forms: Luau.Node, name: string, depth: number): Fields
		local call = owner.types[assert(Luau.tokenText(forms, "name"))]
		local parameters = Luau.items(assert(call, name), "parameters")
		local declared: { [string]: Luau.Node } = {}
		for _, entry in Luau.items(parameters[1], "entries") do
			local key, value = Luau.tokenText(entry, "key"), Luau.child(entry, "value")
			if key and value then
				declared[key] = value
			end
		end
		local class = string.gsub(string.gsub(name, "Props$", ""), "Native$", "")
		if class ~= name and declared[class] then
			local found = collect(owner, declared[class], {}, depth + 1)
			if string.sub(name, -11) == "NativeProps" then
				found.named.ref = nil
			end
			return found
		end
		local own = string.gsub(name, "Input$", "")
		local found = collect(owner, assert(declared[own], own), {}, depth + 1)
		local reads = if own ~= name then declared[name] else nil
		if reads then
			for key, field in collect(owner, reads, {}, depth + 1).named do
				found.named[key] = field
			end
		end
		return found
	end
	collect = function(owner: Module, node: Luau.Node, bound: Bound, depth: number): Fields
		local found: Fields = { named = {}, indexer = nil, union = false }
		if depth > MAX_DEPTH then
			return found
		end
		local tag = Luau.tag(node)
		if tag == "table" then
			for _, entry in Luau.items(node, "entries") do
				local value = Luau.child(entry, "value")
				if value then
					local field: Field = { text = substitute(TypeFields.text(owner, value), bound), owner = owner }
					local key = Luau.tokenText(entry, "key")
					if entry.indexerOpen ~= nil then
						found.indexer = field
					elseif key then
						found.named[key] = field
					end
				end
			end
		elseif tag == "intersection" then
			for _, part in Luau.items(node, "types") do
				local fields = collect(owner, part, bound, depth + 1)
				for key, field in fields.named do
					found.named[key] = field
				end
				found.indexer = fields.indexer or found.indexer
				found.union = found.union or fields.union
			end
		elseif tag == "union" then
			for _, part in Luau.items(node, "types") do
				local fields = collect(owner, part, bound, depth + 1)
				for key, field in fields.named do
					local other = found.named[key]
					found.named[key] = if other == nil
						then field
						elseif string.find(` | {other.text} | `, ` | {field.text} | `, 1, true) then other
						else { text = `{other.text} | {field.text}`, owner = field.owner }
				end
				found.indexer = fields.indexer or found.indexer
			end
			found.union = true
		elseif tag == "reference" then
			local target, key = owner, assert(Luau.tokenText(node, "name"))
			local parameters = Luau.items(node, "parameters")
			if key == "index" and #parameters == 2 then
				return composed(owner, parameters[1], assert(Luau.tokenText(parameters[2], "value")), depth)
			end
			local prefix = Luau.tokenText(node, "prefix")
			if prefix then
				local import = owner.imports[prefix]
				if import == nil then
					return found
				end
				target = TypeFields.load(root, cache, import)
			end
			local value = target.types[key]
			if value then
				local inner: Bound = {}
				for index, generic in Luau.items(target.statements[key], "generics") do
					local parameter = parameters[index]
					if parameter then
						inner[assert(Luau.tokenText(generic, "name"))] =
							substitute(TypeFields.text(owner, parameter), bound)
					end
				end
				return collect(target, value, inner, depth + 1)
			end
		end
		return found
	end
	local owner = TypeFields.load(root, cache, path)
	local node = owner.types[name]
	return if node then collect(owner, node, {}, 0) else nil
end

return TypeFields
