--!strict

local Design = require("../vendor/compose/src/design/types")
local Types = require("./types")

type Literal = Types.Literal
type Kind = { type: Design.FieldType, format: string?, options: string? }

local KINDS: { [string]: Kind } = {
	string = { type = "string" },
	number = { type = "number" },
	boolean = { type = "boolean" },
	event = { type = "event" },
	content = { type = "content" },
	color = { type = "color", format = "color" },
	json = { type = "value", format = "json" },
	extent = { type = "value", format = "extent" },
	inset = { type = "value", format = "padding" },
	spacing = { type = "choice", format = "spacing", options = "xs,s,m,l,xl" },
	padding = { type = "choice", format = "padding", options = "xs,s,m,l,xl" },
	["@size"] = { type = "choice", options = "xsmall,compact,regular,large" },
	["@align"] = { type = "choice", options = "start,center,end,stretch" },
	["@edges"] = { type = "choice", options = "start,center,end" },
	["@distribute"] = { type = "choice", options = "start,center,end,spaceBetween,spaceAround,spaceEvenly" },
	["@role"] = { type = "choice", options = "default,cancel,destructive,onIndicator" },
	["@status"] = { type = "choice", options = "neutral,info,success,warning,error,accent" },
	["@field"] = { type = "choice", options = "standard,contrast,utility" },
	["@selection"] = { type = "choice", options = "none,single,multiple" },
	["@indicator"] = { type = "choice", options = "automatic,pill,underline,none" },
	["@corners"] = { type = "choice", options = "pill,square,control,panel" },
	["@clear"] = { type = "choice", options = "never,always,whileEditing,unlessEditing" },
}
local NATIVE = "BackgroundColor3 color 0 Background color; BackgroundTransparency number 1; Visible boolean 2; "
	.. "Rotation number 3; ClipsDescendants boolean 4 Clip contents; LayoutOrder number 5"

local function humanize(key: string): string
	local rest = string.gsub(string.sub(key, 2), "%u", function(letter: string): string
		return " " .. string.lower(letter)
	end)
	return string.upper(string.sub(key, 1, 1)) .. rest
end

local function schema(source: string): { [string]: Types.FieldSpec }
	local fields: { [string]: Types.FieldSpec } = {}
	local native, entries = string.match(source, "^%s*%+(%d+);(.*)$")
	for entry in string.gmatch(entries or source, "[^;]+") do
		local key, kind, order, flags, label = string.match(entry, "^%s*(%w+) (%S+) (%d+)(%S*) ?(.-)%s*$")
		assert(key and kind and flags and label, "Malformed design field: " .. entry)
		local listed = string.match(kind, "^=(.+)$")
		local spec: Kind = if listed then { type = "choice", options = listed } else KINDS[kind]
		fields[key] = {
			type = spec.type,
			label = if label == "" then humanize(key) else label,
			order = assert(tonumber(order), entry),
			options = if spec.options then string.split(spec.options, ",") else nil,
			format = spec.format,
			default = tonumber(string.match(flags, "!default=(%d+)")),
			perRow = if string.find(flags, "!perRow", 1, true) then true else nil,
			tokens = if string.find(flags, "!tokens", 1, true) then true else nil,
		}
	end
	if native then
		for key, field in schema(NATIVE) do
			field.order += assert(tonumber(native))
			fields[key] = field
		end
	end
	return fields
end

local function seed(kind: string, props: { [string]: Literal }, children: { Types.Seed }): Types.Seed
	return { kind = kind, props = props, children = children }
end

local function placeholder(): Types.Seed
	return seed("Text", { text = "Make this content yours", wrap = true }, {})
end

return {
	schema = schema,
	seed = seed,
	placeholder = placeholder,
}
