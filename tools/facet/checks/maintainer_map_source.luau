--!strict
local stringext = require("@std/stringext")
local Files = require("../lib/files")
local Luau = require("../lib/luau")
local Markdown = require("../lib/markdown")
local Rule = require("../lib/rule")

local MAP = "docs/MAINTAINERS.md"
local MAP_DIRECTORY = "docs"
local SRC = "src"
local TESTS = "tests"
local SCENARIO_DIRECTORY = "examples/gallery/scenarios"
local SCENARIO_INDEX = SCENARIO_DIRECTORY .. "/init.luau"
local PLAYBOOKS = "docs/extending"
local IGNORE_FILE = ".gitignore"
local SURFACE = "tools/public_surface.txt"
local COMMAND_REGISTRY = "tools/facet/commands/init.luau"
local RULE_REGISTRY = "tools/facet/checks/init.luau"
local FACET = "tools/facet"
local EM_DASH = "\u{2014}"

local AREA_MARKER = "<!-- maintainer-map:areas -->"
local PROOF_MARKER = "<!-- maintainer-map:proof -->"
local TREE_MARKER = "<!-- maintainer-map:tree -->"
local QUICK_MARKER = "<!-- maintainer-map:quick -->"

local CHECK_FLAGS: { [string]: boolean } = { selftest = true, all = true, list = true, help = true, json = true }
local CHECK_VALUES: { [string]: boolean } = { root = true }

local OBLIGATIONS = {
	"every module under src/ (read from disk) is owned by exactly one area row",
	"every src path an area row owns exists, and no path has two owners",
	"the area table and the proof table name the same areas in the same order",
	"every spec a proof row names exists and requires, in one hop, a module of that row's area",
	'every Studio scenario named exists and is registered, or the cell says "None ' .. EM_DASH .. ' <reason>"',
	"every top-level directory (read from disk, less .gitignore directories) has a row in the tree table",
	"every repository path in a code span of the map exists",
	"every `lute run tools/facet <command>` in a code span names a registered command, and every `check` names registered rules and flags",
	"every quick answer links the page that carries the rest of the answer",
	"every local link resolves, and a link with an anchor lands on a real heading",
	"every page under docs/extending is linked by the map",
	"every Facet.<name> in the public-seam column is a root member listed in tools/public_surface.txt",
}

export type Row = { cells: { string }, line: number }

export type Ownership = { files: { [string]: string }, directories: { [string]: string } }

type Registered = { actions: { [string]: boolean }, values: { [string]: boolean } }

export type Registry = { commands: { [string]: Registered }, rules: { [string]: Registered } }

export type Counts = {
	areas: number,
	srcModules: number,
	treeEntries: number,
	tests: number,
	scenarios: number,
	seams: number,
	paths: number,
	commands: number,
	links: number,
	playbooks: number,
}

export type Coverage = { area: string, specs: number }

local function backticked(cell: string): { string }
	local found: { string } = {}
	for token in string.gmatch(cell, "`([^`]+)`") do
		table.insert(found, token)
	end
	return found
end

local function areaName(cell: string): string
	local stripped = string.gsub(cell, "%*", "")
	return stringext.trim(stripped)
end

local function tableAfter(lines: { string }, marker: string): { Row }?
	local start: number? = nil
	for index, line in lines do
		if string.find(line, marker, 1, true) ~= nil then
			start = index
			break
		end
	end
	if start == nil then
		return nil
	end
	local rows: { Row } = {}
	local started = false
	for index = start, #lines do
		local line = stringext.trim(lines[index])
		if string.sub(line, 1, 1) == "|" then
			started = true
			if string.match(line, "^[|%s:-]+$") == nil then
				local cells: { string } = {}
				for cell in string.gmatch(line, "|([^|]*)") do
					table.insert(cells, stringext.trim(cell))
				end
				if #cells > 0 and cells[#cells] == "" then
					table.remove(cells)
				end
				table.insert(rows, { cells = cells, line = index })
			end
		elseif started then
			break
		end
	end
	if #rows > 0 then
		table.remove(rows, 1)
	end
	return rows
end

local function sourceModules(context: Rule.Context): { string }
	local found: { string } = {}
	for _, relative in Files.walk(context.path(SRC)) do
		if string.sub(relative, -5) == ".luau" then
			table.insert(found, SRC .. "/" .. relative)
		end
	end
	return found
end

local function ignoredTopLevel(context: Rule.Context): { [string]: boolean }
	local ignored: { [string]: boolean } = {}
	local path = context.path(IGNORE_FILE)
	if not Files.isFile(path) then
		return ignored
	end
	for _, line in Files.lines(Files.text(path)) do
		local name = string.match(stringext.trim(line), "^/?([%w_.-]+)/$")
		if name ~= nil then
			ignored[name] = true
		end
	end
	return ignored
end

local function rootDirectories(context: Rule.Context): { string }
	local found: { string } = {}
	for _, entry in Files.list(context.root) do
		if string.sub(entry.name, 1, 1) ~= "." and Files.isDirectory(context.path(entry.name)) then
			table.insert(found, entry.name)
		end
	end
	return found
end

local function moduleFile(context: Rule.Context, resolved: string): string?
	if Files.isFile(context.path(resolved .. ".luau")) then
		return resolved .. ".luau"
	end
	if Files.isFile(context.path(resolved .. "/init.luau")) then
		return resolved .. "/init.luau"
	end
	return nil
end

local function requiredPaths(source: string): { string }
	local found: { string } = {}
	local parsed = Luau.parse(source)
	if parsed == nil then
		for target in string.gmatch(source, 'require%(%s*"([^"]+)"%s*%)') do
			table.insert(found, target)
		end
		return found
	end
	for _, required in Luau.requires(parsed) do
		if not required.dynamic then
			table.insert(found, required.path)
		end
	end
	return found
end

local function requiredModules(context: Rule.Context, file: string): { string }
	local found: { string } = {}
	local path = context.path(file)
	if not Files.isFile(path) then
		return found
	end
	local directory = Markdown.directoryOf(file)
	for _, target in requiredPaths(Files.text(path)) do
		if string.sub(target, 1, 1) == "@" then
			continue
		end
		local resolved = Markdown.normalize(directory .. "/" .. target)
		if resolved ~= SRC and not stringext.hasPrefix(resolved, SRC .. "/") then
			continue
		end
		local module = moduleFile(context, resolved)
		if module ~= nil then
			table.insert(found, module)
		end
	end
	return found
end

local function ownerOf(ownership: Ownership, file: string): string?
	local direct = ownership.files[file]
	if direct ~= nil then
		return direct
	end
	local best: string? = nil
	local bestLength = 0
	for directory, area in ownership.directories do
		if stringext.hasPrefix(file, directory) and #directory > bestLength then
			best = area
			bestLength = #directory
		end
	end
	return best
end

local function pathExists(context: Rule.Context, word: string): boolean
	local bare = if string.sub(word, -1) == "/" then string.sub(word, 1, -2) else word
	local path = context.path(bare)
	return Files.isFile(path) or Files.isDirectory(path) or Files.isFile(path .. ".luau")
end

local function publicMembers(context: Rule.Context): { [string]: boolean }?
	local path = context.path(SURFACE)
	if not Files.isFile(path) then
		return nil
	end
	local members: { [string]: boolean } = {}
	for _, line in Files.lines(Files.text(path)) do
		local member = string.match(line, "^([%a_][%w_]*) : ")
		if member ~= nil then
			members[member] = true
		end
	end
	return members
end

local function returnedTable(parsed: Luau.Parsed): Luau.Node?
	local statements = Luau.items(parsed.root, "statements")
	local last = statements[#statements]
	if last == nil or Luau.tag(last) ~= "return" then
		return nil
	end
	local returned = Luau.items(last, "expressions")[1]
	if returned == nil then
		return nil
	end
	if Luau.tag(returned) == "table" then
		return returned
	end
	local name = if Luau.tag(returned) == "local"
		then Luau.tokenText(returned, "token")
		elseif Luau.tag(returned) == "global" then Luau.tokenText(returned, "name")
		else nil
	if name == nil then
		return nil
	end
	local found: Luau.Node? = nil
	for _, statement in statements do
		local tag = Luau.tag(statement)
		if tag == "local" then
			local values = Luau.items(statement, "values")
			for index, variable in Luau.items(statement, "variables") do
				local value = values[index]
				if Luau.tokenText(variable, "name") == name and value ~= nil and Luau.tag(value) == "table" then
					found = value
				end
			end
		elseif tag == "assign" then
			local values = Luau.items(statement, "values")
			for index, variable in Luau.items(statement, "variables") do
				local value = values[index]
				local assigned = if Luau.tag(variable) == "local"
					then Luau.tokenText(variable, "token")
					elseif Luau.tag(variable) == "global" then Luau.tokenText(variable, "name")
					else nil
				if assigned == name and value ~= nil and Luau.tag(value) == "table" then
					found = value
				end
			end
		end
	end
	return found
end

local function recordField(tableNode: Luau.Node, key: string): Luau.Node?
	for _, entry in Luau.items(tableNode, "entries") do
		if Luau.kind(entry) == "record" and Luau.tokenText(entry, "key") == key then
			return Luau.child(entry, "value")
		end
	end
	return nil
end

local function recordKeys(tableNode: Luau.Node?): { [string]: boolean }
	local keys: { [string]: boolean } = {}
	if tableNode == nil or Luau.tag(tableNode) ~= "table" then
		return keys
	end
	for _, entry in Luau.items(tableNode, "entries") do
		if Luau.kind(entry) == "record" then
			local key = Luau.tokenText(entry, "key")
			if key ~= nil then
				keys[key] = true
			end
		elseif Luau.kind(entry) == "general" then
			local key = Luau.child(entry, "key")
			local value = if key ~= nil then Luau.stringValue(key) else nil
			if value ~= nil then
				keys[value] = true
			end
		end
	end
	return keys
end

local function listStrings(tableNode: Luau.Node?): { [string]: boolean }
	local strings: { [string]: boolean } = {}
	if tableNode == nil or Luau.tag(tableNode) ~= "table" then
		return strings
	end
	for _, entry in Luau.items(tableNode, "entries") do
		local value = if Luau.kind(entry) == "list" then Luau.child(entry, "value") else nil
		local text = if value ~= nil then Luau.stringValue(value) else nil
		if text ~= nil then
			strings[text] = true
		end
	end
	return strings
end

local function registeredModules(context: Rule.Context, registry: string): { [string]: Registered }
	local found: { [string]: Registered } = {}
	local path = context.path(registry)
	if not Files.isFile(path) then
		return found
	end
	local parsed = Luau.parse(Files.text(path))
	if parsed == nil then
		return found
	end
	local directory = Markdown.directoryOf(registry)
	for _, required in Luau.requires(parsed) do
		local module = string.match(required.path, "^@self/(.+)$") or string.match(required.path, "^%./(.+)$")
		if module == nil or required.dynamic then
			continue
		end
		local file = moduleFile(context, directory .. "/" .. module)
		if file == nil then
			continue
		end
		local moduleParsed = Luau.parse(Files.text(context.path(file)))
		local returned = if moduleParsed ~= nil then returnedTable(moduleParsed) else nil
		if returned == nil then
			continue
		end
		local nameNode = recordField(returned, "name")
		local name = if nameNode ~= nil then Luau.stringValue(nameNode) else nil
		if name ~= nil then
			found[name] = {
				actions = recordKeys(recordField(returned, "actions")),
				values = listStrings(recordField(returned, "values")),
			}
		end
	end
	return found
end

local function registry(context: Rule.Context): Registry
	return {
		commands = registeredModules(context, COMMAND_REGISTRY),
		rules = registeredModules(context, RULE_REGISTRY),
	}
end

local function placeholder(word: string): boolean
	return string.find(word, "[%*<>{}]") ~= nil
end

local function commandProblems(words: { string }, start: number, known: Registry): { string }
	local problems: { string } = {}
	local command = words[start]
	if command == nil or placeholder(command) or command == "help" then
		return problems
	end
	if known.commands[command] == nil then
		table.insert(problems, ("names the facet command '%s', which %s does not register"):format(command, FACET))
		return problems
	end
	if command ~= "check" then
		return problems
	end
	local named: { Registered } = {}
	local flags: { string } = {}
	local valueFlags: { [string]: boolean } = table.clone(CHECK_VALUES)
	for _, registered in known.rules do
		for value in registered.values do
			valueFlags[value] = true
		end
	end
	local index = start + 1
	while index <= #words do
		local word = words[index]
		local flag, assigned = string.match(word, "^%-%-([%w%-]+)(=?)")
		if placeholder(word) then
			index += 1
		elseif flag ~= nil then
			table.insert(flags, flag)
			index += if valueFlags[flag] and assigned == "" then 2 else 1
		else
			local rule = known.rules[word]
			if rule == nil then
				table.insert(problems, ("names the rule '%s', which %s does not register"):format(word, RULE_REGISTRY))
			else
				table.insert(named, rule)
			end
			index += 1
		end
	end
	for _, flag in flags do
		local accepted = CHECK_FLAGS[flag] == true or valueFlags[flag] == true
		for _, rule in named do
			if rule.actions[flag] then
				accepted = true
			end
		end
		if not accepted then
			table.insert(problems, ("passes '--%s' to `check`, which no named rule takes"):format(flag))
		end
	end
	return problems
end

return {
	AREA_MARKER = AREA_MARKER,
	COMMAND_REGISTRY = COMMAND_REGISTRY,
	EM_DASH = EM_DASH,
	FACET = FACET,
	IGNORE_FILE = IGNORE_FILE,
	MAP = MAP,
	MAP_DIRECTORY = MAP_DIRECTORY,
	OBLIGATIONS = OBLIGATIONS,
	PLAYBOOKS = PLAYBOOKS,
	PROOF_MARKER = PROOF_MARKER,
	QUICK_MARKER = QUICK_MARKER,
	RULE_REGISTRY = RULE_REGISTRY,
	SCENARIO_DIRECTORY = SCENARIO_DIRECTORY,
	SCENARIO_INDEX = SCENARIO_INDEX,
	SRC = SRC,
	SURFACE = SURFACE,
	TESTS = TESTS,
	TREE_MARKER = TREE_MARKER,
	areaName = areaName,
	backticked = backticked,
	commandProblems = commandProblems,
	ignoredTopLevel = ignoredTopLevel,
	ownerOf = ownerOf,
	pathExists = pathExists,
	placeholder = placeholder,
	publicMembers = publicMembers,
	registry = registry,
	requiredModules = requiredModules,
	rootDirectories = rootDirectories,
	sourceModules = sourceModules,
	tableAfter = tableAfter,
}
