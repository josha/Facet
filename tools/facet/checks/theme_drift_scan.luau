--!strict
local stringext = require("@std/stringext")
local Luau = require("../lib/luau")

type Literal = { text: string, line: number, column: number }

type Finding = {
	path: string,
	line: number,
	rule: string,
	text: string,
	hint: string,
	order: { number },
}

type Pair = { name: string, line: number, column: number, value: Luau.Node }

export type Metrics = { [string]: { [number]: string } }

local ALLOWLIST = "tools/theme_drift_allowlist.json"
local THEME = "src/ui/themes.luau"
local EXCLUDED = "src/vendor/"

local STATUSES: { [string]: string } = {
	structural = "derived from the part's own geometry or an invisible structural surface",
	["no-metric"] = "the theme package defines no metric or role for this sub-part",
	authored = "the value is the caller's authored override, not default paint",
}

local STATUS_LIST = "['authored', 'no-metric', 'structural']"

local FAMILIES = { "radius", "stroke", "type-size" }

local SECTIONS: { [string]: string } = { radius = "radii", stroke = "strokes", ["type-size"] = "typography" }

local REACTIVE: { [string]: string } = {
	TextSize = "type-size",
	LineHeight = "type-size",
	CornerRadius = "radius",
	Thickness = "stroke",
}

local COLOR_CONSTRUCTORS: { [string]: boolean } = { new = true, fromRGB = true, fromHex = true, fromHSV = true }

local FONT_CONSTRUCTORS = { "new", "fromEnum", "fromName", "fromId" }

local ORDER: { [string]: number } = {
	["paint-color"] = 1,
	["paint-opacity"] = 2,
	["type-size"] = 3,
	["type-face"] = 4,
	udim = 5,
	corner = 6,
	stroke = 7,
	reactive = 8,
}

local function decimal(text: string): boolean
	return string.find(text, "^%d+$") ~= nil or string.find(text, "^%d+%.%d+$") ~= nil
end

local function numberText(node: Luau.Node?): string?
	if node == nil then
		return nil
	end
	local tag = Luau.tag(node)
	if Luau.kind(node) ~= "expr" or (tag ~= "number" and tag ~= "integer") then
		return nil
	end
	return Luau.tokenText(node, "token")
end

local function leading(expression: Luau.Node): Luau.Node
	local current = expression
	while true do
		local tag = Luau.tag(current)
		local inner = if tag == "binary"
			then Luau.child(current, "lhsOperand")
			elseif tag == "cast" then Luau.child(current, "operand")
			else nil
		if inner == nil then
			return current
		end
		current = inner
	end
end

local function segments(expression: Luau.Node?): { string }
	local dotted = Luau.dotted(expression)
	if dotted == nil then
		return {}
	end
	local normalized = string.gsub(dotted, ":", ".")
	return string.split(normalized, ".")
end

local function nameOf(expression: Luau.Node): Luau.Node?
	local tag = Luau.tag(expression)
	if tag == "indexname" then
		return Luau.child(expression, "index")
	elseif tag == "global" then
		return Luau.child(expression, "name")
	elseif tag == "local" then
		return Luau.child(expression, "token")
	end
	return nil
end

local function pairsOf(parsed: Luau.Parsed): { Pair }
	local found: { Pair } = {}
	local function add(token: Luau.Node?, value: Luau.Node?)
		local name = Luau.text(token)
		if token == nil or name == nil or value == nil then
			return
		end
		local location = Luau.location(token)
		table.insert(found, { name = name, line = location.beginLine, column = location.beginColumn, value = value })
	end
	Luau.walk(parsed.root, function(node)
		local kind, tag = Luau.kind(node), Luau.tag(node)
		if kind == "record" then
			add(Luau.child(node, "key"), Luau.child(node, "value"))
		elseif kind == "stat" and tag == "assign" then
			local values = Luau.items(node, "values")
			for index, variable in Luau.items(node, "variables") do
				add(nameOf(variable), values[index])
			end
		elseif kind == "stat" and (tag == "local" or tag == "const") then
			local values = Luau.items(node, "values")
			for index, variable in Luau.items(node, "variables") do
				add(Luau.child(variable, "name"), values[index])
			end
		end
		return true
	end)
	table.sort(found, function(left: Pair, right: Pair): boolean
		if left.line ~= right.line then
			return left.line < right.line
		end
		return left.column < right.column
	end)
	return found
end

local function literals(root: Luau.Node, after: number?, before: number?): { Literal }
	local found: { Literal } = {}
	Luau.walk(root, function(node)
		local text = numberText(node)
		if text ~= nil and decimal(text) then
			local value = tonumber(text)
			local location = Luau.location(node)
			local inside = (after == nil or location.beginLine > after)
				and (before == nil or location.beginLine < before)
			if value ~= 0 and value ~= 1 and inside then
				table.insert(found, { text = text, line = location.beginLine, column = location.beginColumn })
			end
		end
		return true
	end)
	table.sort(found, function(left: Literal, right: Literal): boolean
		if left.line ~= right.line then
			return left.line < right.line
		end
		return left.column < right.column
	end)
	return found
end

local function metricValues(parsed: Luau.Parsed): { [string]: { [number]: string }? }
	local tables: { [string]: Luau.Node } = {}
	for _, pair in pairsOf(parsed) do
		local value = pair.value
		if Luau.tag(value) == "table" then
			for family, section in SECTIONS do
				if section == pair.name and family ~= "type-size" and tables[family] == nil then
					tables[family] = value
				end
			end
		end
	end
	local typography: Luau.Node? = nil
	local first = math.huge
	Luau.walk(parsed.root, function(node)
		if Luau.kind(node) == "expr" and Luau.tag(node) == "table" then
			local entry = Luau.items(node, "entries")[1]
			if entry ~= nil and Luau.kind(entry) == "record" and Luau.tokenText(entry, "key") == "caption" then
				local location = Luau.location(node)
				local position = location.beginLine * 1e6 + location.beginColumn
				if position < first then
					first = position
					typography = node
				end
			end
		end
		return true
	end)
	if typography ~= nil then
		tables["type-size"] = typography
	end
	local values: { [string]: { [number]: string }? } = {}
	for _, family in FAMILIES do
		local found = tables[family]
		if found == nil then
			continue
		end
		local labels: { [number]: { string } } = {}
		local order: { number } = {}
		for _, entry in Luau.items(found, "entries") do
			local key = Luau.tokenText(entry, "key")
			local text = numberText(Luau.child(entry, "value"))
			if Luau.kind(entry) == "record" and key ~= nil and text ~= nil and decimal(text) then
				local number = tonumber(text) :: number
				if labels[number] == nil then
					labels[number] = {}
					table.insert(order, number)
				end
				table.insert(labels[number], SECTIONS[family] .. "." .. key)
			end
		end
		local joined: { [number]: string } = {}
		for _, number in order do
			joined[number] = table.concat(labels[number], " or ")
		end
		values[family] = joined
	end
	return values
end

local function scanSource(relative: string, source: string, parsed: Luau.Parsed, metrics: Metrics): { Finding }
	local lines = string.split(source, "\n")
	local found: { Finding } = {}
	local function add(line: number, rule: string, order: { number }, values: { string })
		local hints: { string } = {}
		local table_ = metrics[rule] or {}
		for _, value in values do
			local name = table_[tonumber(value) :: number]
			if name ~= nil then
				table.insert(hints, ("%s is the neutral %s"):format(value, name))
			end
		end
		table.insert(found, {
			path = relative,
			line = line,
			rule = rule,
			text = stringext.trim(lines[line] or ""),
			hint = table.concat(hints, "; "),
			order = order,
		})
	end
	local colorLines: { [number]: boolean } = {}
	local fontLines: { [number]: boolean } = {}
	local reactiveLines: { [number]: boolean } = {}
	Luau.walk(parsed.root, function(node)
		if Luau.kind(node) ~= "expr" or Luau.tag(node) ~= "call" or Luau.child(node, "openParens") == nil then
			return true
		end
		local func = Luau.child(node, "func")
		local parts = segments(func)
		local count = #parts
		local location = Luau.location(node)
		local line = location.beginLine
		if count >= 2 then
			local owner, member = parts[count - 1], parts[count]
			if (owner == "Color3" and COLOR_CONSTRUCTORS[member]) or owner == "BrickColor" then
				if not colorLines[line] then
					colorLines[line] = true
					add(line, "paint-color", { line, ORDER["paint-color"], line, location.beginColumn }, {})
				end
			end
			if owner == "ctx" and member == "corner" then
				local values: { string } = {}
				for _, argument in Luau.items(node, "arguments") do
					for _, literal in literals(argument) do
						table.insert(values, literal.text)
					end
				end
				if #values > 0 then
					add(line, "radius", { line, ORDER.corner, line, location.beginColumn }, values)
				end
			end
		end
		return true
	end)
	for _, pair in pairsOf(parsed) do
		local value = leading(pair.value)
		local tag = Luau.tag(value)
		local text = numberText(value)
		local line = pair.line
		local function order(rule: string): { number }
			return { line, ORDER[rule], line, pair.column }
		end
		if string.sub(pair.name, -12) == "Transparency" and text ~= nil and string.find(text, "^0?%.%d+$") ~= nil then
			local number = tonumber(text) :: number
			if number > 0 and number < 1 then
				add(line, "paint-opacity", order("paint-opacity"), {})
			end
		end
		if pair.name == "TextSize" and text ~= nil and decimal(text) then
			add(line, "type-size", order("type-size"), { text })
		end
		if pair.name == "FontFace" or pair.name == "Font" then
			local reference = if tag == "call" then Luau.child(value, "func") else value
			local parts = segments(reference)
			local matched = false
			for index = 1, #parts - 1 do
				local current, following = parts[index], parts[index + 1]
				if pair.name == "FontFace" and string.sub(current, -4) == "Font" then
					for _, constructor in FONT_CONSTRUCTORS do
						if string.sub(following, 1, #constructor) == constructor then
							matched = true
						end
					end
				elseif
					pair.name == "Font"
					and string.sub(current, -4) == "Enum"
					and following == "Font"
					and parts[index + 2] ~= nil
				then
					matched = true
				end
			end
			if matched and not fontLines[line] then
				fontLines[line] = true
				add(line, "type-face", order("type-face"), {})
			end
		end
		if pair.name == "CornerRadius" and tag == "call" and Luau.child(value, "openParens") ~= nil then
			local parts = segments(Luau.child(value, "func"))
			local arguments = Luau.items(value, "arguments")
			local firstTag = if arguments[1] ~= nil then Luau.tag(arguments[1]) else ""
			local radius = numberText(arguments[2])
			if
				#parts >= 2
				and parts[#parts] == "new"
				and #arguments == 2
				and firstTag ~= "call"
				and firstTag ~= "group"
				and firstTag ~= "function"
				and firstTag ~= "table"
				and radius ~= nil
				and decimal(radius)
				and tonumber(radius) ~= 0
			then
				add(line, "radius", order("udim"), { radius })
			end
		end
		if pair.name == "Thickness" and text ~= nil and decimal(text) then
			add(line, "stroke", order("stroke"), { text })
		end
		local family = REACTIVE[pair.name]
		if family ~= nil and tag == "function" and not reactiveLines[line] then
			reactiveLines[line] = true
			local body = Luau.child(value, "body")
			local ending = Luau.child(value, "endKeyword")
			if body ~= nil and ending ~= nil then
				local grouped: { [number]: { string } } = {}
				local bodyLines: { number } = {}
				for _, literal in literals(body, line, Luau.line(ending)) do
					if grouped[literal.line] == nil then
						grouped[literal.line] = {}
						table.insert(bodyLines, literal.line)
					end
					table.insert(grouped[literal.line], literal.text)
				end
				for _, bodyLine in bodyLines do
					add(bodyLine, family, { line, ORDER.reactive, bodyLine, 0 }, grouped[bodyLine])
				end
			end
		end
	end
	table.sort(found, function(left: Finding, right: Finding): boolean
		for index = 1, 4 do
			if left.order[index] ~= right.order[index] then
				return left.order[index] < right.order[index]
			end
		end
		return false
	end)
	return found
end

return {
	ALLOWLIST = ALLOWLIST,
	EXCLUDED = EXCLUDED,
	FAMILIES = FAMILIES,
	SECTIONS = SECTIONS,
	STATUSES = STATUSES,
	STATUS_LIST = STATUS_LIST,
	THEME = THEME,
	metricValues = metricValues,
	scanSource = scanSource,
}
