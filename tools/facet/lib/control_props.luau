--!strict
local Files = require("./files")
local Run = require("./run")
local DesignFields = require("./design_fields")
local TypeFields = require("./type_fields")
local Families = require("./control_props_families")
local Fields = require("./control_props_fields")
type Variant = Families.Variant
type Recipe = Families.Recipe
export type Family = Families.Family
export type Imports = Fields.Imports

local FAMILIES = Families.FAMILIES
local ENGINE = Fields.ENGINE
local tableFields = Fields.tableFields
local declaredFields = Fields.declaredFields
local parsePart = Fields.parsePart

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
