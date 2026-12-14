--!strict

local Types = require "./types"

export type Need = {
	id: string,
	field: string,
	kind: string,
	node: string,
	nodeKind: string,
	size: { number }?,
}
export type Resolve = (id: string, field: string) -> Types.Literal?

local PREFIX = "asset:"

local function semanticId(value: Types.Literal?): string?
	if type(value) ~= "string" or string.sub(value, 1, #PREFIX) ~= PREFIX then
		return nil
	end
	local id = string.sub(value, #PREFIX + 1)
	return if string.match(id, "^[%w][%w%._%-]*$") then id else nil
end

local function size(value: Types.Value?): { number }?
	local literal = if value then value.literal else nil
	if type(literal) ~= "table" then
		return nil
	end
	local out: { number } = {}
	for index = 1, 3 do
		local component = literal[index]
		if type(component) ~= "number" then
			return nil
		end
		out[index] = component
	end
	return out
end

local function needs(document: Types.Document, kinds: { [string]: string }?): { Need }
	local found: { Need } = {}
	local mapped: { [string]: string } = kinds or {}
	local function visit(node: Types.Node)
		local fields: { string } = {}
		for field in node.props do
			table.insert(fields, field)
		end
		table.sort(fields)
		for _, field in fields do
			local id = semanticId(node.props[field].literal)
			if id then
				table.insert(found, {
					id = id,
					field = field,
					kind = mapped[field] or field,
					node = node.name,
					nodeKind = node.kind,
					size = size(node.props.size),
				})
			end
		end
		for _, child in node.children do
			visit(child)
		end
	end
	visit(document.root)
	return found
end

local function library(base: Types.Library, resolve: Resolve): Types.Library
	local kinds: { [string]: Types.Kind } = {}
	for name, kind in base.kinds do
		local build = kind.build
		local wrapped = table.clone(kind)
		wrapped.build = function(props: { [string]: Types.Resolved }, children: { unknown }, label: string): unknown
			local resolved = props
			for field, property in props do
				local id = semanticId(property.literal)
				if id then
					if resolved == props then
						resolved = table.clone(props)
					end
					local value = resolve(id, field)
					if value == nil then
						resolved[field] = nil
					else
						local copy = table.clone(property)
						copy.literal = value
						resolved[field] = copy
					end
				end
			end
			return build(resolved, children, label)
		end
		kinds[name] = wrapped
	end
	local out = table.clone(base)
	out.kinds = kinds
	return out
end

return table.freeze { prefix = PREFIX, semanticId = semanticId, needs = needs, library = library }
