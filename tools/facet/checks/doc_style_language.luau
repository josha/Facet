--!strict
local stringext = require("@std/stringext")

local SCANNED_DIRECTORIES = { "docs/guide", "docs/extending" }
local SCANNED_FILES = { "README.md", "docs/MAINTAINERS.md" }
local GUIDE = "docs/guide/"

local ARCHAEOLOGY_EXEMPT: { [string]: boolean } = {
	["docs/guide/choosing-facet.md"] = true,
	["docs/guide/device-verification.md"] = true,
}

type Archaeology = { pattern: string, folded: boolean, reason: string }

local ARCHAEOLOGY: { Archaeology } = {
	{
		pattern = "%f[%w_]20%d%d%-%d%d%-%d%d%f[^%w_]",
		folded = false,
		reason = "a date literal dates the page; say what is true instead of when it became true",
	},
	{
		pattern = "%f[%w_]directors?%f[^%w_]",
		folded = true,
		reason = "names an internal reviewer; state the rule, not who asked for it",
	},
	{
		pattern = "%f[%w_]rulings?%f[^%w_]",
		folded = true,
		reason = "internal process vocabulary; call it a rule, or just state it",
	},
	{
		pattern = "%f[%w_]missions?%f[^%w_]",
		folded = true,
		reason = "internal process vocabulary; say what the work produced",
	},
}

local MAX_INSTRUCTION_WORDS = 20
local MAX_SENTENCE_WORDS = 25

local COMMON: { [string]: boolean } = {}
for _, word in
	string.split(
		"UI API ID IDS URL URI JSON XML HTML CSS CPU GPU RAM KB MB GB MS FPS DPI PPI RGB HTTP HTTPS IP USB TV VR AR "
			.. "OS PNG JPG SVG ASCII UTF LZ CSV CLI SDK IDE HUD TODO FAQ WASD DPAD LED AI NPC",
		" "
	)
do
	COMMON[word] = true
end

local NEEDS_EXPANSION: { [string]: string } = {
	IAS = "Input Action System",
	CAS = "ContextActionService",
	UIS = "UserInputService",
	MCP = "Model Context Protocol",
	VM = "virtual machine",
	REPL = "read-eval-print loop",
	CDN = "content delivery network",
	GA = "general availability",
	SF = "the framework icon set",
}

local SHORTHAND_ALLOW: { [string]: boolean } = {
	L1 = true,
	L2 = true,
	R1 = true,
	R2 = true,
	F6 = true,
	F10 = true,
	P1 = true,
	UTF8 = true,
	["UTF-8"] = true,
	["UTF-16"] = true,
}

local AUXILIARIES: { [string]: boolean } = {
	is = true,
	are = true,
	was = true,
	were = true,
	be = true,
	been = true,
	being = true,
}

local PASSIVE_SKIP: { [string]: boolean } = {
	used = true,
	based = true,
	named = true,
	called = true,
	fixed = true,
	closed = true,
	open = true,
	needed = true,
	allowed = true,
	supposed = true,
	intended = true,
	limited = true,
}

local EM_DASH = "\u{2014}"

export type Report = { failures: { string }, warnings: { string } }

local function isWordByte(byte: number?): boolean
	if byte == nil then
		return false
	end
	return (byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte == 95
end

local function isUpperByte(byte: number?): boolean
	return byte ~= nil and byte >= 65 and byte <= 90
end

local function isDigitByte(byte: number?): boolean
	return byte ~= nil and byte >= 48 and byte <= 57
end

local function isSpaceByte(byte: number?): boolean
	return byte ~= nil and (byte == 32 or (byte >= 9 and byte <= 13))
end

local function wordEnd(text: string, start: number): number
	local finish = start
	while isWordByte(string.byte(text, finish)) do
		finish += 1
	end
	return finish
end

local function skipSpaces(text: string, position: number): number
	local cursor = position
	while isSpaceByte(string.byte(text, cursor)) do
		cursor += 1
	end
	return cursor
end

local function replacePlain(text: string, needle: string): string
	local escaped = string.gsub(needle, "%p", "%%%0")
	local replaced = string.gsub(text, escaped, "")
	return replaced
end

local function readableLines(text: string): { string }
	local readable: { string } = {}
	local fenced = false
	for index, raw in string.split(text, "\n") do
		local stripped = string.match(raw, "^%s*(.*)$") or raw
		if string.sub(stripped, 1, 3) == "```" then
			fenced = not fenced
			readable[index] = ""
		elseif fenced then
			readable[index] = ""
		else
			local prose = string.gsub(raw, "`[^`]*`", "CODE")
			prose = string.gsub(prose, "<kbd>[^<]*</kbd>", "KEY")
			prose = string.gsub(prose, "%[([^%]]*)%]%([^)]*%)", "%1")
			prose = string.gsub(prose, "<https?://[^>]*>", "LINK")
			prose = string.gsub(prose, "https?://%S+", "LINK")
			prose = string.gsub(prose, "<!%-%-.-%-%->", "")
			prose = replacePlain(prose, "**")
			prose = replacePlain(prose, "__")
			readable[index] = prose
		end
	end
	return readable
end

local function countWords(text: string): number
	local count = 0
	for _ in string.gmatch(text, "[%w][%w'/._%-]*") do
		count += 1
	end
	return count
end

local function boundedAt(text: string, start: number, finish: number): boolean
	return not isWordByte(string.byte(text, start - 1)) and not isWordByte(string.byte(text, finish + 1))
end

local function expansionBefore(flat: string, acronym: string, expansion: string): number?
	local searched = string.lower(flat)
	local loweredAcronym = string.lower(acronym)
	local loweredExpansion = string.lower(expansion)
	local earliest: number? = nil
	local cursor = 1
	while true do
		local start, finish = string.find(searched, loweredExpansion, cursor, true)
		if start == nil or finish == nil then
			break
		end
		local position = skipSpaces(searched, finish + 1)
		if string.sub(searched, position, position) == "(" then
			position = skipSpaces(searched, position + 1)
			if string.sub(searched, position, position + #loweredAcronym - 1) == loweredAcronym then
				position = skipSpaces(searched, position + #loweredAcronym)
				if string.sub(searched, position, position) == ")" then
					earliest = start
					break
				end
			end
		end
		cursor = start + 1
	end
	cursor = 1
	while true do
		local start, finish = string.find(searched, loweredAcronym, cursor, true)
		if start == nil or finish == nil then
			break
		end
		if earliest ~= nil and start >= earliest then
			break
		end
		if boundedAt(searched, start, finish) then
			local position = skipSpaces(searched, finish + 1)
			if string.sub(searched, position, position + #EM_DASH - 1) == EM_DASH then
				position += #EM_DASH
			elseif string.sub(searched, position, position) == "-" then
				position += 1
			end
			position = skipSpaces(searched, position)
			if string.sub(searched, position, position) == "(" then
				position = skipSpaces(searched, position + 1)
				if string.sub(searched, position, position + #loweredExpansion - 1) == loweredExpansion then
					earliest = start
					break
				end
			end
		end
		cursor = start + 1
	end
	return earliest
end

local function expansionLines(readable: { string }): { [string]: number }
	local offsets: { number } = {}
	local position = 1
	for index, prose in readable do
		offsets[index] = position
		position += #prose + 1
	end
	local flat = table.concat(readable, " ")
	local found: { [string]: number } = {}
	for acronym, expansion in NEEDS_EXPANSION do
		local start = expansionBefore(flat, acronym, expansion)
		if start ~= nil then
			local line = 1
			for index, offset in offsets do
				if offset <= start then
					line = index
				else
					break
				end
			end
			found[acronym] = line
		end
	end
	return found
end

local function acronyms(prose: string): { string }
	local found: { string } = {}
	for token in string.gmatch(prose, "%f[%w_](%u+)%f[^%w_]") do
		if #token >= 2 and #token <= 6 then
			table.insert(found, token)
		end
	end
	return found
end

type Shorthand = { token: string, stem: string }

local function shorthandAt(prose: string, start: number): (Shorthand?, number)
	local letters = 0
	while letters < 5 and isUpperByte(string.byte(prose, start + letters)) do
		letters += 1
	end
	for stemLength = letters, 1, -1 do
		local afterStem = start + stemLength
		local hyphenOptions: { number } = if string.sub(prose, afterStem, afterStem) == "-" then { 1, 0 } else { 0 }
		for _, hyphen in hyphenOptions do
			local afterHyphen = afterStem + hyphen
			local letterOptions: { number } = if isUpperByte(string.byte(prose, afterHyphen)) then { 1, 0 } else { 0 }
			for _, letter in letterOptions do
				local digitsStart = afterHyphen + letter
				local digits = 0
				while digits < 3 and isDigitByte(string.byte(prose, digitsStart + digits)) do
					digits += 1
				end
				for digitCount = digits, 1, -1 do
					local finish = digitsStart + digitCount - 1
					if not isWordByte(string.byte(prose, finish + 1)) then
						return {
							token = string.sub(prose, start, finish),
							stem = string.sub(prose, start, start + stemLength - 1),
						},
							finish + 1
					end
				end
			end
		end
	end
	return nil, start + 1
end

local function shorthands(prose: string): { Shorthand }
	local found: { Shorthand } = {}
	local cursor = 1
	while cursor <= #prose do
		local byte = string.byte(prose, cursor)
		if isUpperByte(byte) and not isWordByte(string.byte(prose, cursor - 1)) then
			local match, nextCursor = shorthandAt(prose, cursor)
			if match ~= nil then
				table.insert(found, match)
			end
			cursor = nextCursor
		else
			cursor += 1
		end
	end
	return found
end

local function sentences(prose: string): { string }
	local text = stringext.trim(prose)
	local found: { string } = {}
	local start = 1
	local cursor = 1
	while cursor <= #text do
		local byte = string.byte(text, cursor)
		if isSpaceByte(byte) then
			local previous = string.sub(text, cursor - 1, cursor - 1)
			local finish = skipSpaces(text, cursor)
			if previous == "." or previous == "!" or previous == "?" then
				table.insert(found, string.sub(text, start, cursor - 1))
				start = finish
			end
			cursor = finish
		else
			cursor += 1
		end
	end
	table.insert(found, string.sub(text, start))
	return found
end

local function endsWith(word: string, suffix: string): boolean
	return string.sub(string.lower(word), -#suffix) == suffix
end

local function participle(word: string): boolean
	return #word >= 3 and (endsWith(word, "ed") or endsWith(word, "en"))
end

type Passive = { phrase: string, verb: string }

local function passiveAt(prose: string, start: number): (Passive?, number)
	local auxiliaryEnd = wordEnd(prose, start)
	local auxiliary = string.lower(string.sub(prose, start, auxiliaryEnd - 1))
	if not AUXILIARIES[auxiliary] or not isSpaceByte(string.byte(prose, auxiliaryEnd)) then
		return nil, auxiliaryEnd
	end
	local secondStart = skipSpaces(prose, auxiliaryEnd)
	local secondEnd = wordEnd(prose, secondStart)
	local second = string.sub(prose, secondStart, secondEnd - 1)
	if second == "" then
		return nil, auxiliaryEnd
	end
	if #second >= 3 and endsWith(second, "ly") and isSpaceByte(string.byte(prose, secondEnd)) then
		local thirdStart = skipSpaces(prose, secondEnd)
		local thirdEnd = wordEnd(prose, thirdStart)
		local third = string.sub(prose, thirdStart, thirdEnd - 1)
		if participle(third) then
			return { phrase = string.sub(prose, start, thirdEnd - 1), verb = third }, thirdEnd
		end
	end
	if participle(second) then
		return { phrase = string.sub(prose, start, secondEnd - 1), verb = second }, secondEnd
	end
	return nil, auxiliaryEnd
end

local function passives(prose: string): { Passive }
	local found: { Passive } = {}
	local cursor = 1
	while cursor <= #prose do
		if isWordByte(string.byte(prose, cursor)) and not isWordByte(string.byte(prose, cursor - 1)) then
			local match, nextCursor = passiveAt(prose, cursor)
			if match ~= nil then
				table.insert(found, match)
				cursor = nextCursor
			else
				cursor += 1
			end
		else
			cursor += 1
		end
	end
	return found
end

return {
	ARCHAEOLOGY = ARCHAEOLOGY,
	ARCHAEOLOGY_EXEMPT = ARCHAEOLOGY_EXEMPT,
	COMMON = COMMON,
	EM_DASH = EM_DASH,
	GUIDE = GUIDE,
	MAX_INSTRUCTION_WORDS = MAX_INSTRUCTION_WORDS,
	MAX_SENTENCE_WORDS = MAX_SENTENCE_WORDS,
	NEEDS_EXPANSION = NEEDS_EXPANSION,
	PASSIVE_SKIP = PASSIVE_SKIP,
	SCANNED_DIRECTORIES = SCANNED_DIRECTORIES,
	SCANNED_FILES = SCANNED_FILES,
	SHORTHAND_ALLOW = SHORTHAND_ALLOW,
	acronyms = acronyms,
	countWords = countWords,
	expansionLines = expansionLines,
	passives = passives,
	readableLines = readableLines,
	sentences = sentences,
	shorthands = shorthands,
}
