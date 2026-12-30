--!strict
local Files = require("../lib/files")
local Rule = require("../lib/rule")
local Detect = require("./screen_key_bindings_detect")
type Pin = Detect.Pin
type Hit = Detect.Hit
type Detection = Detect.Detection
type Pattern = Detect.Pattern
type Totals = Detect.Totals

local FACET_SOURCES = Detect.FACET_SOURCES
local SCREEN_SOURCES = Detect.SCREEN_SOURCES
local TEACHING_DOCS = Detect.TEACHING_DOCS
local FACET_PATTERNS = Detect.FACET_PATTERNS
local PROBE_PATTERNS = Detect.PROBE_PATTERNS
local SCREEN_PATTERNS = Detect.SCREEN_PATTERNS
local KEY_READ_REASON = Detect.KEY_READ_REASON
local READ_ONLY_PROBES = Detect.READ_ONLY_PROBES
local PINS = Detect.PINS
local detect = Detect.detect

local function offences(label: string, detection: Detection, patterns: { Pattern }, screen: boolean): { string }
	local ordered = table.clone(detection.hits)
	table.sort(ordered, function(left: Hit, right: Hit): boolean
		if left.line ~= right.line then
			return left.line < right.line
		end
		return left.column < right.column
	end)
	local found: { string } = {}
	for _, pattern in patterns do
		for _, hit in ordered do
			if hit.rule == pattern.rule then
				table.insert(
					found,
					("%s:%d: %s `%s` (%s)"):format(label, hit.line, pattern.name, hit.text, pattern.reason)
				)
			end
		end
	end
	if screen then
		for _, hit in ordered do
			if hit.rule == "key" then
				table.insert(found, ("%s:%d: key read `%s` (%s)"):format(label, hit.line, hit.text, KEY_READ_REASON))
			end
		end
	end
	return found
end

local function filesUnder(context: Rule.Context, root: string, suffixes: { [string]: boolean }): { string }
	local base = context.path(root)
	if Files.isFile(base) then
		return if suffixes[Files.extension(root)] then { root } else {}
	end
	local found: { string } = {}
	for _, relative in Files.walk(base) do
		if suffixes[Files.extension(relative)] then
			table.insert(found, root .. "/" .. relative)
		end
	end
	return found
end

type Snippet = { start: number, code: string }

local function snippets(text: string): { Snippet }
	local lines = string.split(text, "\n")
	local found: { Snippet } = {}
	local index = 1
	while index <= #lines do
		local line = lines[index]
		if string.match(line, "^```luau?%s*$") == nil then
			index += 1
			continue
		end
		local first = index + 1
		while first <= #lines and string.match(lines[first], "^%s*$") ~= nil do
			first += 1
		end
		local closing = first
		while closing <= #lines and string.match(lines[closing], "^```%s*$") == nil do
			closing += 1
		end
		if closing > #lines then
			break
		end
		local body = table.concat(lines, "\n", first, closing - 1)
		table.insert(found, {
			start = first - 2,
			code = "\n" .. body .. (if closing > first then "\n" else ""),
		})
		index = closing + 1
	end
	return found
end

local function scan(context: Rule.Context, pins: { Pin }, totals: Totals?): { string }
	local found: { string } = {}
	local sites: { [string]: number } = {}
	for _, root in FACET_SOURCES do
		for _, relative in filesUnder(context, root, { [".luau"] = true }) do
			local patterns = if READ_ONLY_PROBES[relative] then PROBE_PATTERNS else FACET_PATTERNS
			local detection = detect(Files.text(context.path(relative)), false)
			for _, offence in offences(relative, detection, patterns, false) do
				table.insert(found, offence)
			end
		end
	end
	for _, root in SCREEN_SOURCES do
		for _, relative in filesUnder(context, root, { [".luau"] = true, [".lua"] = true }) do
			local detection = detect(Files.text(context.path(relative)), true)
			for _, offence in offences(relative, detection, SCREEN_PATTERNS, true) do
				table.insert(found, offence)
			end
			if detection.sites > 0 then
				sites[relative] = detection.sites
			end
		end
	end
	local seen: { [string]: boolean } = {}
	for _, root in TEACHING_DOCS do
		for _, relative in filesUnder(context, root, { [".md"] = true }) do
			if seen[relative] then
				continue
			end
			seen[relative] = true
			for _, snippet in snippets(Files.text(context.path(relative))) do
				local detection = detect(snippet.code, true)
				local label = ("%s+%d"):format(relative, snippet.start)
				if totals ~= nil then
					totals.snippets += 1
					if not detection.parsed then
						totals.fallbacks += 1
						table.insert(totals.fallbackLabels, label)
					end
				end
				for _, offence in offences(label, detection, SCREEN_PATTERNS, true) do
					table.insert(found, offence)
				end
				if detection.sites > 0 then
					sites[relative] = (sites[relative] or 0) + detection.sites
				end
			end
		end
	end
	local pinned: { [string]: Pin } = {}
	for _, pin in pins do
		pinned[pin.path] = pin
	end
	local sitePaths: { string } = {}
	for path in sites do
		table.insert(sitePaths, path)
	end
	table.sort(sitePaths)
	for _, path in sitePaths do
		local count = sites[path]
		local pin = pinned[path]
		if pin == nil then
			table.insert(
				found,
				("%s: %d unpinned InputBinding declaration site(s); a screen claims keys without an approved pin"):format(
					path,
					count
				)
			)
		elseif pin.count ~= count then
			table.insert(
				found,
				("%s: %d InputBinding declaration site(s); the pin records %d"):format(path, count, pin.count)
			)
		end
	end
	local stale: { string } = {}
	for path in pinned do
		if sites[path] == nil then
			table.insert(stale, path)
		end
	end
	table.sort(stale)
	for _, path in stale do
		table.insert(found, ("%s: pinned InputBinding sites are gone; remove the stale pin"):format(path))
	end
	for _, pin in pins do
		if string.match(pin.reason, "^%s*$") ~= nil or pin.count <= 0 then
			table.insert(found, ("%s: every pin needs a positive count and a reason"):format(pin.path))
		end
	end
	return found
end

local function check(context: Rule.Context): { string }
	return scan(context, PINS)
end

local function serviceSeen(source: string, text: boolean?): boolean
	for _, hit in detect(source, true, text).hits do
		if hit.rule == "service" then
			return true
		end
	end
	return false
end

return { check = check, offences = offences, scan = scan, serviceSeen = serviceSeen }
