--!strict
local stringext = require("@std/stringext")
local Files = require("../lib/files")
local Luau = require("../lib/luau")
local Markdown = require("../lib/markdown")
local Rule = require("../lib/rule")
local Source = require("./maintainer_map_source")
type Row = Source.Row
type Ownership = Source.Ownership
type Registry = Source.Registry
type Counts = Source.Counts

local MAP = Source.MAP
local MAP_DIRECTORY = Source.MAP_DIRECTORY
local SRC = Source.SRC
local SCENARIO_DIRECTORY = Source.SCENARIO_DIRECTORY
local SCENARIO_INDEX = Source.SCENARIO_INDEX
local PLAYBOOKS = Source.PLAYBOOKS
local SURFACE = Source.SURFACE
local FACET = Source.FACET
local EM_DASH = Source.EM_DASH
local AREA_MARKER = Source.AREA_MARKER
local PROOF_MARKER = Source.PROOF_MARKER
local TREE_MARKER = Source.TREE_MARKER
local QUICK_MARKER = Source.QUICK_MARKER
local backticked = Source.backticked
local areaName = Source.areaName
local tableAfter = Source.tableAfter
local sourceModules = Source.sourceModules
local ignoredTopLevel = Source.ignoredTopLevel
local rootDirectories = Source.rootDirectories
local requiredModules = Source.requiredModules
local ownerOf = Source.ownerOf
local pathExists = Source.pathExists
local publicMembers = Source.publicMembers
local registry = Source.registry
local placeholder = Source.placeholder
local commandProblems = Source.commandProblems

local function inspect(context: Rule.Context): ({ string }, Counts)
	local problems: { string } = {}
	local counts: Counts = {
		areas = 0,
		srcModules = 0,
		treeEntries = 0,
		tests = 0,
		scenarios = 0,
		seams = 0,
		paths = 0,
		commands = 0,
		links = 0,
		playbooks = 0,
	}
	local function problem(line: number?, what: string, fix: string)
		local location = if line ~= nil then ("%s:%d"):format(MAP, line) else MAP
		table.insert(problems, ("%s: %s. Fix: %s."):format(location, what, fix))
	end

	local mapPath = context.path(MAP)
	if not Files.isFile(mapPath) then
		problem(nil, "the maintainer map is missing", "write " .. MAP)
		return problems, counts
	end
	local source = Files.text(mapPath)
	local lines = string.split(source, "\n")

	local areaRows = tableAfter(lines, AREA_MARKER)
	local proofRows = tableAfter(lines, PROOF_MARKER)
	local treeRows = tableAfter(lines, TREE_MARKER)
	local quickRows = tableAfter(lines, QUICK_MARKER)
	if areaRows == nil or proofRows == nil or treeRows == nil or quickRows == nil then
		problem(
			nil,
			"a table marker is missing, so a table could not be found",
			("keep %s, %s, %s and %s above their tables"):format(AREA_MARKER, PROOF_MARKER, TREE_MARKER, QUICK_MARKER)
		)
		return problems, counts
	end

	local members = publicMembers(context)
	if members == nil then
		problem(
			nil,
			("%s is missing, so the public seams cannot be checked"):format(SURFACE),
			"restore it with the public-surface producer"
		)
	end

	local ownership: Ownership = { files = {}, directories = {} }
	local areaOrder: { string } = {}
	for _, row in areaRows do
		local cells = row.cells
		if #cells < 4 then
			problem(
				row.line,
				("the area row '%s' does not have four columns"):format(cells[1] or ""),
				"give it: area, owns, responsibility, public seam"
			)
			continue
		end
		local area = areaName(cells[1])
		table.insert(areaOrder, area)
		for _, token in backticked(cells[2]) do
			if not stringext.hasPrefix(token, SRC .. "/") then
				problem(
					row.line,
					("the '%s' row owns '%s', which is not under src/"):format(area, token),
					"claim only src modules and directories"
				)
				continue
			end
			if string.sub(token, -1) == "/" then
				if not Files.isDirectory(context.path(string.sub(token, 1, -2))) then
					problem(
						row.line,
						("the '%s' row owns '%s', which does not exist"):format(area, token),
						"delete the claim, or restore the directory"
					)
				end
				local previous = ownership.directories[token]
				if previous ~= nil then
					problem(
						row.line,
						("'%s' is owned by both '%s' and '%s'"):format(token, previous, area),
						"give it one owner"
					)
				end
				ownership.directories[token] = area
			else
				if not Files.isFile(context.path(token)) then
					problem(
						row.line,
						("the '%s' row owns '%s', which does not exist"):format(area, token),
						"delete the claim, or restore the module"
					)
				end
				local previous = ownership.files[token]
				if previous ~= nil then
					problem(
						row.line,
						("'%s' is owned by both '%s' and '%s'"):format(token, previous, area),
						"give it one owner"
					)
				end
				ownership.files[token] = area
			end
		end
		for member in string.gmatch(cells[4], "`Facet%.([%w_]+)") do
			counts.seams += 1
			if members ~= nil and not members[member] then
				problem(
					row.line,
					("the '%s' row advertises the seam 'Facet.%s', which the library does not export"):format(
						area,
						member
					),
					"name an export the library has, or delete the claim"
				)
			end
		end
	end
	counts.areas = #areaOrder

	local ownedFiles: { string } = {}
	for file in ownership.files do
		table.insert(ownedFiles, file)
	end
	table.sort(ownedFiles)
	local ownedDirectories: { string } = {}
	for directory in ownership.directories do
		table.insert(ownedDirectories, directory)
	end
	table.sort(ownedDirectories)
	for _, file in ownedFiles do
		for _, directory in ownedDirectories do
			if stringext.hasPrefix(file, directory) then
				problem(nil, ("'%s' is owned directly and through '%s'"):format(file, directory), "give it one owner")
			end
		end
	end

	for _, file in sourceModules(context) do
		counts.srcModules += 1
		if ownerOf(ownership, file) == nil then
			problem(nil, ("%s is not owned by any area row"):format(file), "add it to the area that owns it")
		end
	end

	local proofByArea: { [string]: Row } = {}
	local proofOrder: { string } = {}
	for _, row in proofRows do
		if #row.cells < 1 then
			continue
		end
		local area = areaName(row.cells[1])
		table.insert(proofOrder, area)
		proofByArea[area] = row
	end
	if #proofOrder ~= #areaOrder then
		problem(
			nil,
			("the area table has %d rows and the proof table has %d"):format(#areaOrder, #proofOrder),
			"give every area one row in each table"
		)
	end
	for index, area in areaOrder do
		if proofOrder[index] ~= area then
			problem(
				nil,
				("row %d is '%s' in the area table and '%s' in the proof table"):format(
					index,
					area,
					tostring(proofOrder[index])
				),
				"keep both tables in the same order"
			)
		end
	end

	local registeredScenarios: { [string]: boolean } = {}
	local indexPath = context.path(SCENARIO_INDEX)
	if Files.isFile(indexPath) then
		local indexSource = Files.text(indexPath)
		local parsed = Luau.parse(indexSource)
		if parsed ~= nil then
			for _, literal in Luau.strings(parsed) do
				registeredScenarios[literal.value] = true
			end
		else
			for name in string.gmatch(indexSource, '"([^"\n]*)"') do
				registeredScenarios[name] = true
			end
		end
	end

	for _, area in areaOrder do
		local row = proofByArea[area]
		if row == nil or #row.cells < 4 then
			problem(
				if row then row.line else nil,
				("the proof row for '%s' does not have four columns"):format(area),
				"give it: area, tests, scenario, extend via"
			)
			continue
		end
		local tests, scenario = row.cells[2], row.cells[3]
		local named = 0
		for _, token in backticked(tests) do
			if string.sub(token, -12) ~= ".verify.luau" then
				continue
			end
			named += 1
			counts.tests += 1
			if not Files.isFile(context.path(token)) then
				problem(
					row.line,
					("the '%s' row names '%s', which does not exist"):format(area, token),
					"name a spec file that exists"
				)
				continue
			end
			local covers = false
			for _, file in requiredModules(context, token) do
				if ownerOf(ownership, file) == area then
					covers = true
					break
				end
			end
			if not covers then
				problem(
					row.line,
					("the '%s' row names '%s', which requires no module of that area"):format(area, token),
					"name a spec whose own requires reach this area"
				)
			end
		end
		if named == 0 then
			problem(
				row.line,
				("the '%s' row names no covering spec"):format(area),
				"name at least one spec that requires this area"
			)
		end
		local scenarioTokens = backticked(scenario)
		if #scenarioTokens == 0 then
			local reasoned = string.match(scenario, "^[Nn]one%s*%-") ~= nil
				or string.match(scenario, "^[Nn]one%s*" .. EM_DASH) ~= nil
			if not reasoned then
				problem(
					row.line,
					("the '%s' row names no Studio scenario and gives no reason"):format(area),
					('name a scenario, or write "None %s <reason>"'):format(EM_DASH)
				)
			end
		else
			for _, token in scenarioTokens do
				counts.scenarios += 1
				if not Files.isFile(context.path(("%s/%s.luau"):format(SCENARIO_DIRECTORY, token))) then
					problem(
						row.line,
						("the '%s' row names the scenario '%s', which is not a module in %s"):format(
							area,
							token,
							SCENARIO_DIRECTORY
						),
						"name a scenario that exists"
					)
				elseif not registeredScenarios[token] then
					problem(
						row.line,
						("the scenario '%s' is not registered in %s"):format(token, SCENARIO_INDEX),
						"register it, or name another"
					)
				end
			end
		end
	end

	local claimedTop: { [string]: boolean } = {}
	for _, row in treeRows do
		for _, token in backticked(row.cells[1] or "") do
			local name = string.match(token, "^([%w_.-]+)/$")
			if name == nil then
				problem(
					row.line,
					("the tree row claims '%s', which is not a top-level directory"):format(token),
					"write it as `<name>/`"
				)
				continue
			end
			claimedTop[name] = true
		end
	end
	local ignored = ignoredTopLevel(context)
	local roots: { [string]: boolean } = {}
	for _, name in rootDirectories(context) do
		roots[name] = true
		if ignored[name] then
			continue
		end
		counts.treeEntries += 1
		if not claimedTop[name] then
			problem(
				nil,
				("%s/ is a top-level directory that the tree table does not claim"):format(name),
				"add a row for it"
			)
		end
	end

	local known: Registry? = nil
	local spanCursor = 1
	while true do
		local start, finish, token = string.find(source, "`([^`]+)`", spanCursor)
		if start == nil or finish == nil or token == nil then
			break
		end
		spanCursor = finish + 1
		local line = Luau.lineOf(source, start)
		local words: { string } = {}
		for word in string.gmatch(token, "%S+") do
			table.insert(words, word)
		end
		for _, word in words do
			local head = string.match(word, "^([%w_.-]+)/")
			if head == nil or not roots[head] or placeholder(word) then
				continue
			end
			counts.paths += 1
			if not pathExists(context, word) then
				problem(
					line,
					("names the path '%s', which does not exist"):format(word),
					"fix the path, or restore the file"
				)
			end
		end
		for index = 1, #words - 2 do
			if words[index] == "lute" and words[index + 1] == "run" and words[index + 2] == FACET then
				counts.commands += 1
				if known == nil then
					known = registry(context)
				end
				for _, found in commandProblems(words, index + 3, known :: Registry) do
					problem(line, ("`%s` %s"):format(token, found), "name a registered command, rule or action")
				end
			end
		end
	end

	for index, row in quickRows do
		local cells = row.cells
		if #cells < 3 or string.find(cells[3], "](", 1, true) == nil then
			problem(
				row.line,
				("quick answer %d does not link the page that carries the rest of the answer"):format(index),
				"end it with a link"
			)
		end
	end

	local linkedPlaybooks: { [string]: boolean } = {}
	local anchorCache: { [string]: { [string]: boolean } } = {}
	local linkCursor = 1
	while true do
		local start, finish, target = string.find(source, "%]%(([^)]+)%)", linkCursor)
		if start == nil or finish == nil or target == nil then
			break
		end
		linkCursor = finish + 1
		if stringext.hasPrefix(target, "http") or stringext.hasPrefix(target, "#") then
			continue
		end
		counts.links += 1
		local line = Luau.lineOf(source, start)
		local path, anchor = string.match(target, "^([^#]*)#(.+)$")
		local resolved = Markdown.normalize(MAP_DIRECTORY .. "/" .. (path or target))
		local absolute = context.path(resolved)
		if not Files.isFile(absolute) and not Files.isDirectory(absolute) then
			problem(
				line,
				("links '%s', which resolves to '%s' and does not exist"):format(target, resolved),
				"fix the link"
			)
			continue
		end
		if string.match(resolved, "^docs/extending/.+%.md$") ~= nil then
			linkedPlaybooks[resolved] = true
		end
		if anchor ~= nil and string.sub(resolved, -3) == ".md" and Files.isFile(absolute) then
			local anchors = anchorCache[resolved]
			if anchors == nil then
				anchors = Markdown.anchors(Files.text(absolute))
				anchorCache[resolved] = anchors
			end
			if not anchors[anchor] then
				problem(
					line,
					("links '%s', but '%s' has no heading with that anchor"):format(target, resolved),
					"link a real heading"
				)
			end
		end
	end

	for _, entry in Files.list(context.path(PLAYBOOKS)) do
		if string.sub(entry.name, -3) ~= ".md" then
			continue
		end
		counts.playbooks += 1
		local playbook = PLAYBOOKS .. "/" .. entry.name
		if not linkedPlaybooks[playbook] then
			problem(nil, ("%s is an extension playbook that the map does not link"):format(playbook), "link it")
		end
	end

	return problems, counts
end

local function check(context: Rule.Context): { string }
	local problems = inspect(context)
	return problems
end

return { check = check, inspect = inspect }
