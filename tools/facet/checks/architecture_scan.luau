--!strict
local stringext = require("@std/stringext")
local Files = require("../lib/files")
local LabBoundary = require("../lib/lab_boundary")
local Luau = require("../lib/luau")
local Rule = require("../lib/rule")
local Run = require("../lib/run")

local EXTERNAL = { "@std/", "@lute/", "@verify/" }
local SCANNED = { "src", "examples", "bench" }
local PUBLIC = { "examples", "bench" }
local DEPENDENCY_ROOTS = { "src", "examples", "bench", "tests", "tools" }
local REMOVED_API: { [string]: boolean } = {
	["Facet.new"] = true,
	["Facet.createHost"] = true,
	["Facet.newPresenter"] = true,
	["Facet.newActionSystem"] = true,
	["Facet.newFocusGraph"] = true,
}
local REMOVED_FILES = {
	"src/client/application.luau",
	"src/render/compose_scene.luau",
	"src/render/renderer.luau",
	"src/core/services.luau",
}
local FORBIDDEN_DEPENDENCIES = {
	{ name = "Fusion", needle = "fusion", reason = "Fusion is retired; Compose is the only reactive runtime" },
}
local APPROVED_VENDORS: { [string]: boolean } = { ["src/vendor"] = true }
local SKIPPED_DIRECTORIES: { [string]: boolean } = {
	[".git"] = true,
	[".claude"] = true,
	[".lpm"] = true,
	node_modules = true,
	__pycache__ = true,
	build = true,
	[".venv"] = true,
}

export type Resolution = "external" | "missing" | "resolved"

type Source = {
	parsed: Luau.Parsed?,
	problem: string?,
	text: string,
}

type Scan = {
	context: Rule.Context,
	sources: { [string]: Source },
	imports: { [string]: { string } },
	resolutions: { [string]: { resolution: Resolution, resolved: string? } },
}

local function source(scan: Scan, relative: string): Source
	local cached = scan.sources[relative]
	if cached ~= nil then
		return cached
	end
	local text = Files.text(scan.context.path(relative))
	local parsed, problem = Luau.parse(text)
	local entry: Source = { parsed = parsed, problem = problem, text = text }
	scan.sources[relative] = entry
	return entry
end

local function imports(scan: Scan, relative: string): { string }
	local cached = scan.imports[relative]
	if cached ~= nil then
		return cached
	end
	local entry = source(scan, relative)
	local found: { string } = {}
	if entry.parsed ~= nil then
		for _, request in Luau.requires(entry.parsed) do
			table.insert(found, (if request.dynamic then "dynamic:" else "") .. request.path)
		end
	end
	scan.imports[relative] = found
	return found
end

local function isInit(relative: string): boolean
	return Files.name(relative) == "init.luau"
end

local function resolveUncached(scan: Scan, relative: string, requested: string): (Resolution, string?)
	local dynamic = stringext.hasPrefix(requested, "dynamic:")
	local target = if dynamic then string.sub(requested, 9) else requested
	for _, prefix in EXTERNAL do
		if stringext.hasPrefix(target, prefix) then
			return "external", nil
		end
	end
	local base: string
	if stringext.hasPrefix(target, "@self/") then
		local rest = string.sub(target, 7)
		local anchor = if isInit(relative) then Files.parent(relative) else string.gsub(relative, "%.luau?$", "")
		base = Files.collapse(anchor .. "/" .. rest)
	elseif stringext.hasPrefix(target, ".") then
		local directory = Files.parent(relative)
		local anchor = if isInit(relative) then Files.parent(directory) else directory
		base = Files.collapse(anchor .. "/" .. target)
	else
		return "missing", nil
	end
	local context = scan.context
	if dynamic then
		if Files.isDirectory(context.path(base)) then
			return "external", nil
		end
		local prefix = Files.name(base)
		for _, entry in Files.list(context.path(Files.parent(base))) do
			if stringext.hasPrefix(entry.name, prefix) and string.sub(entry.name, -5) == ".luau" then
				return "external", nil
			end
		end
	end
	if string.sub(target, -1) == "/" and Files.isDirectory(context.path(base)) then
		return "external", nil
	end
	for _, candidate in { base .. ".luau", base .. ".lua", base .. "/init.luau" } do
		if Files.isFile(context.path(candidate)) then
			return "resolved", Files.collapse(candidate)
		end
	end
	return "missing", nil
end

local function resolve(scan: Scan, relative: string, requested: string): (Resolution, string?)
	local key = relative .. "|" .. requested
	local cached = scan.resolutions[key]
	if cached == nil then
		local resolution: Resolution, resolved: string? = resolveUncached(scan, relative, requested)
		local entry: { resolution: Resolution, resolved: string? } = { resolution = resolution, resolved = resolved }
		scan.resolutions[key] = entry
		return resolution, resolved
	end
	return cached.resolution, cached.resolved
end

local function missingDependencies(
	scan: Scan,
	relative: string,
	visited: { [string]: boolean },
	missing: { [string]: boolean }
)
	if visited[relative] then
		return
	end
	visited[relative] = true
	local entry = source(scan, relative)
	if entry.parsed == nil then
		missing[("%s: cannot parse: %s"):format(relative, entry.problem or "")] = true
		return
	end
	for _, requested in imports(scan, relative) do
		local resolution, resolved = resolve(scan, relative, requested)
		if resolution == "missing" then
			missing[("%s: %s"):format(relative, requested)] = true
		elseif resolved ~= nil and string.find(resolved, "vendor/compose", 1, true) == nil then
			missingDependencies(scan, resolved, visited, missing)
		end
	end
end

local function luauFiles(context: Rule.Context, folder: string): { string }
	local found: { string } = {}
	for _, relative in Files.walk(context.path(folder)) do
		if string.sub(relative, -5) == ".luau" then
			table.insert(found, folder .. "/" .. relative)
		end
	end
	return found
end

local function constructorAlias(entry: Source): number?
	local parsed = entry.parsed
	if parsed == nil then
		return nil
	end
	local lines = Files.lines(entry.text)
	local found: number? = nil
	Luau.walk(parsed.root, function(node)
		if found == nil and Luau.kind(node) == "stat" and Luau.tag(node) == "local" then
			for _, variable in Luau.items(node, "variables") do
				if Luau.tokenText(variable, "name") == "H" then
					local line = Luau.line(node)
					local text = lines[line] or ""
					local after = string.match(text, "=(.*)$") or ""
					if string.find(after, "constructors", 1, true) ~= nil then
						found = line
					end
				end
			end
		end
		return found == nil
	end)
	return found
end

local function removedCalls(entry: Source): { number }
	local lines: { number } = {}
	if entry.parsed == nil then
		return lines
	end
	for _, call in Luau.calls(entry.parsed) do
		if call.callee ~= nil and REMOVED_API[call.callee] then
			table.insert(lines, call.line)
		end
	end
	return lines
end

local function forbiddenDependencies(entry: Source, relative: string, findings: { [string]: boolean })
	local parsed = entry.parsed
	if parsed == nil then
		return
	end
	for _, dependency in FORBIDDEN_DEPENDENCIES do
		for _, request in Luau.requires(parsed) do
			if string.find(string.lower(request.path), dependency.needle, 1, true) ~= nil then
				findings[("%s:%d: requires %s (%s)"):format(relative, request.line, request.path, dependency.reason)] =
					true
			end
		end
		Luau.walk(parsed.root, function(node)
			local tag = Luau.tag(node)
			local name = if Luau.kind(node) == "expr" and tag == "global"
				then Luau.tokenText(node, "name")
				elseif Luau.kind(node) == "local" then Luau.tokenText(node, "name")
				else nil
			if name == dependency.name then
				findings[("%s:%d: names %s (%s)"):format(relative, Luau.line(node), dependency.name, dependency.reason)] =
					true
			end
			return true
		end)
	end
end

local function trackedDirectories(context: Rule.Context): { string }?
	local listed = Run.git({ "ls-files", "-z", "--cached", "--others", "--exclude-standard" }, context.root)
	if not listed.ok or Run.gitOutput({ "rev-parse", "--show-prefix" }, context.root) ~= "" then
		return nil
	end
	local directories: { [string]: boolean } = {}
	for _, path in string.split(listed.stdout, string.char(0)) do
		local current = Files.normalize(path)
		while true do
			local parent = string.match(current, "^(.*)/[^/]*$")
			if parent == nil or parent == "" or directories[parent] then
				break
			end
			directories[parent] = true
			current = parent
		end
	end
	local sorted: { string } = {}
	for directory in directories do
		table.insert(sorted, directory)
	end
	table.sort(sorted)
	return sorted
end

local function vendorDirectories(context: Rule.Context): { string }
	local candidates = trackedDirectories(context)
		or Files.walk(context.root, {
			directories = true,
			skip = SKIPPED_DIRECTORIES,
			prune = function(path: string): boolean
				return path == "artifacts/verify/tmp"
			end,
		})
	local found: { string } = {}
	for _, relative in candidates do
		if Files.name(relative) == "vendor" and not APPROVED_VENDORS[relative] then
			local inside = false
			for approved in APPROVED_VENDORS do
				if Files.within(relative, approved) then
					inside = true
				end
			end
			if not inside then
				table.insert(found, relative)
			end
		end
	end
	return found
end

local function check(context: Rule.Context): { string }
	local scan: Scan = { context = context, sources = {}, imports = {}, resolutions = {} }
	local failures: { [string]: boolean } = {}
	for _, folder in SCANNED do
		for _, relative in luauFiles(context, folder) do
			if string.find(relative, "vendor/compose", 1, true) ~= nil then
				continue
			end
			local missing: { [string]: boolean } = {}
			missingDependencies(scan, relative, {}, missing)
			for finding in missing do
				failures[finding] = true
			end
			local entry = source(scan, relative)
			if #removedCalls(entry) > 0 then
				failures[relative .. ": removed Facet scaffolding API"] = true
			end
			if constructorAlias(entry) ~= nil then
				failures[relative .. ": use Host for Roblox constructors"] = true
			end
		end
	end
	for _, folder in PUBLIC do
		for _, relative in luauFiles(context, folder) do
			for _, requested in imports(scan, relative) do
				local resolution, resolved = resolve(scan, relative, requested)
				if
					resolution == "resolved"
					and resolved ~= nil
					and stringext.hasPrefix(resolved, "src/")
					and resolved ~= "src/init.luau"
				then
					failures[("%s: requires private Facet module %s"):format(relative, resolved)] = true
				end
			end
		end
	end
	for _, entry in Files.list(context.path("src/vendor")) do
		if entry.name ~= "compose" then
			failures[("src/vendor/%s: unapproved vendor"):format(entry.name)] = true
		end
	end
	for _, removed in REMOVED_FILES do
		if Files.exists(context.path(removed)) then
			failures[removed .. ": removed architecture still exists"] = true
		end
	end
	for _, folder in DEPENDENCY_ROOTS do
		for _, relative in luauFiles(context, folder) do
			if not Files.vendored(relative) then
				forbiddenDependencies(source(scan, relative), relative, failures)
			end
		end
	end
	for _, directory in vendorDirectories(context) do
		failures[directory .. ": unexpected vendor directory"] = true
	end
	if Files.isDirectory(context.path(LabBoundary.LAB)) then
		for _, problem in LabBoundary.check(context.root, {}) do
			failures["lab boundary: " .. problem] = true
		end
	end
	local sorted: { string } = {}
	for finding in failures do
		table.insert(sorted, finding)
	end
	table.sort(sorted)
	return sorted
end

return { check = check, imports = imports, missingDependencies = missingDependencies }
