--!strict
local json = require("@std/json")
local DocsIndex = require("../lib/docs_index")
local Props = require("../lib/docs_props")
local Files = require("../lib/files")
local Hash = require("../lib/hash")
local Json = require("../lib/json")
local Packages = require("../lib/packages")
local Run = require("../lib/run")

local USAGE = [[usage: lute run tools/facet kit --out DIR [--force] [--json]

Writes the Facet author kit into a game project, so that an author or a coding
agent can run the author commands there:

  Packages/Facet/                  the library, from src/
  docs/, examples/blocks/          the API reference, consumer guides and starter blocks
  examples/themes/                optional theme source for adaptation
  tools/facet/                     the author commands: info, docs, lint, preview, audit and critique,
                                   and kit.json with the source commit of the kit
  tools/play/                      the Studio play host that preview and audit use
  tools/vendor/verify/             Verify (MIT), copied from Facet's lute pkg install, which the play host and audit use
  tools/typecheck/roblox.d.luau    the pinned Roblox definitions for lint --types
  rokit.toml                      pinned tools, when no Rokit or Aftman manifest exists
  .agents/skills/                  the use-facet, compose and critique-ui skills
  StudioDocs/                      the documentation and skill source as native StringValues

Map Packages to ReplicatedStorage.Packages in the Rojo project. For Studio-only
authoring, map StudioDocs to ServerStorage.FacetDocs. Its folders follow the
source paths; read a document's Value through Studio MCP in Edit mode.
The kit refuses
to replace a path that exists in DIR unless you give --force. The Roblox
definitions come from the cache that lute run tools/facet types writes.]]

local AUTHOR_COMMANDS = { "info", "docs", "project", "lint", "preview", "audit", "critique", "verify" }
local DEFINITIONS_LOCK = "tools/typecheck/roblox.lock.json"
local DEFINITIONS_CACHE = "artifacts/verify/types/roblox.d.luau"
local AUTHOR_MANIFEST = "tools/facet/rokit.toml"
local KIT_VERIFY = "tools/vendor/verify"
local OWNED = {
	"StudioDocs",
	"examples/themes",
	"Packages/Facet",
	"docs",
	"tools/facet",
	"tools/play",
	"tools/studio/live/frame_stability.luau",
	"tools/vendor/verify",
	"tools/typecheck",
	".agents/skills/use-facet",
	".agents/skills/compose",
	".agents/skills/critique-ui",
}

export type Plan = { copies: { [string]: string }, writes: { [string]: string }, problems: { string } }

local function tree(plan: Plan, source: string, target: string, keep: ((string) -> boolean)?)
	if not Files.isDirectory(source) then
		table.insert(plan.problems, source .. " is missing")
		return
	end
	for _, relative in Files.walk(source) do
		if keep == nil or keep(relative) then
			plan.copies[Files.join(target, relative)] = Files.join(source, relative)
		end
	end
end

local function resolve(from: string, request: string): string?
	local directory = Files.parent(from)
	local base: string
	if string.sub(request, 1, 6) == "@self/" then
		local selfRoot = if Files.name(from) == "init.luau" then directory else directory
		base = Files.join(selfRoot, string.sub(request, 7))
	elseif string.sub(request, 1, 1) == "." then
		local parent = if Files.name(from) == "init.luau" then Files.parent(directory) else directory
		base = Files.collapse(Files.join(parent, request))
	else
		return nil
	end
	for _, candidate in { base, base .. ".luau", base .. "/init.luau" } do
		if Files.isFile(candidate) then
			return Files.collapse(candidate)
		end
	end
	return nil
end

local function closure(roots: { string }): ({ string }, { string })
	local seen: { [string]: boolean } = {}
	local order: { string } = {}
	local missing: { string } = {}
	local queue = table.clone(roots)
	while #queue > 0 do
		local file = table.remove(queue, 1) :: string
		if seen[file] or file == "tools/facet/commands/init.luau" then
			continue
		end
		seen[file] = true
		table.insert(order, file)
		local source = Files.read(file)
		for request in string.gmatch(source, 'require%(%s*"([^"]+)"%s*%)') do
			if string.sub(request, 1, 1) == "@" and string.sub(request, 1, 6) ~= "@self/" then
				continue
			end
			local found = resolve(file, request)
			if found == nil then
				table.insert(missing, ("%s requires %s"):format(file, request))
			elseif not seen[found] then
				table.insert(queue, found)
			end
		end
	end
	table.sort(order)
	return order, missing
end

local function withVerifyCopy(contents: string, target: string): string
	local depth = #string.split(Files.parent(target), "/")
	if Files.name(target) == "init.luau" then
		depth -= 1
	end
	local prefix = if depth <= 0 then "./" else string.rep("../", depth)
	local rewritten = string.gsub(contents, '(require%(%s*")@verify/', "%1" .. prefix .. KIT_VERIFY .. "/")
	return rewritten
end

local function commandsInit(names: { string }): string
	local lines = { "--!strict", "", 'local Cli = require("./lib/cli")', "", "local commands: { Cli.Command } = {" }
	for _, name in names do
		table.insert(lines, ('\trequire("@self/%s"),'):format(name))
	end
	table.insert(lines, "}")
	table.insert(lines, "")
	table.insert(lines, "return table.freeze(commands)")
	return table.concat(lines, "\n") .. "\n"
end

local function definitions(plan: Plan)
	local lock = Json.decode(Files.read(DEFINITIONS_LOCK))
	local digest = Json.stringField(lock, "sha256")
	if not Files.isFile(DEFINITIONS_CACHE) or Hash.sha256(Files.read(DEFINITIONS_CACHE)) ~= digest then
		table.insert(plan.problems, "the Roblox definitions are not cached; run lute run tools/facet types once")
		return
	end
	plan.copies["tools/typecheck/roblox.d.luau"] = DEFINITIONS_CACHE
	plan.copies["tools/typecheck/roblox.lock.json"] = DEFINITIONS_LOCK
end

local function plan(): Plan
	local result: Plan = { copies = {}, writes = {}, problems = {} }
	tree(result, "src", "Packages/Facet", function(relative: string): boolean
		return string.find(relative, "%.verify%.luau$") == nil
	end)
	local compose = Packages.directory(".", "compose")
	tree(result, compose .. "/src", "Packages/Facet/vendor/compose/src", function(relative: string): boolean
		return string.find(relative, "%.verify%.luau$") == nil
	end)
	if Files.isFile(compose .. "/LICENSE") then
		result.copies["Packages/Facet/vendor/compose/LICENSE"] = compose .. "/LICENSE"
	end
	tree(result, "docs/reference", "docs/reference")
	tree(result, "examples/themes", "examples/themes")
	tree(result, "docs/guide", "docs/guide", DocsIndex.consumerGuide)
	if Files.isDirectory("examples/blocks") then
		tree(result, "examples/blocks", "examples/blocks")
		for _, file in Files.walk("examples/blocks") do
			if Files.extension(file) == ".luau" then
				local target = Files.join("examples/blocks", file)
				local source = Files.read(target)
				source = string.gsub(
					source,
					'require%("../../src"%)',
					'require(game:GetService("ReplicatedStorage").Packages.Facet)'
				)
				result.copies[target] = nil
				result.writes[target] = source
			end
		end
	end
	local roots: { string } = { "tools/facet/init.luau", "tools/play/engine/probe.luau" }
	local present: { string } = {}
	for _, name in AUTHOR_COMMANDS do
		local path = ("tools/facet/commands/%s.luau"):format(name)
		if Files.isFile(path) then
			table.insert(roots, path)
			table.insert(present, name)
		else
			table.insert(result.problems, path .. " is missing")
		end
	end
	local files, missing = closure(roots)
	for _, problem in missing do
		table.insert(result.problems, problem)
	end
	for _, file in files do
		if string.sub(file, 1, 4) ~= "src/" then
			result.copies[file] = file
		end
	end
	local reviewTool = "tools/facet/lib/design_review.luau"
	if result.copies[reviewTool] ~= nil then
		result.copies[reviewTool] = nil
		result.writes[reviewTool] = (
			string.gsub(
				Files.text(reviewTool),
				'require%("%.%./%.%./%.%./src/ui/review_rules"%)',
				'require("../../../Packages/Facet/ui/review_rules")'
			)
		)
	end
	result.writes["tools/facet/commands/init.luau"] = commandsInit(present)
	result.copies[AUTHOR_MANIFEST] = "rokit.toml"
	result.writes["tools/facet/README.md"] = [[# Facet author tools

Start with `.agents/skills/use-facet/SKILL.md`. Choose one complete task and give
it the game's visual identity. Retrieve a card or option node only for a missing contract.
In Studio, read the same skill and example source under `ServerStorage.FacetDocs`.
Theme builders are optional references to adapt to the game's existing app.
Do not reread a node.
Run the commands from the game root containing `tools/facet` and the Rojo project.
The kit seeds `rokit.toml` when the destination has no Rokit or Aftman manifest.
Keep an existing manifest and use the pins in `tools/facet/rokit.toml` for Lute,
Rojo and luau-lsp. With Rokit, run `rokit install` from the game root.
Use `lute run tools/facet project [directory]` to find application files.
These commands need neither rg nor a Git checkout.
Run `lute run tools/facet verify --tap TEXT...` for types, lint, build,
audit and screenshot paths. Use `--static` when Studio is unavailable.
Run `lute run tools/facet critique` with `.agents/skills/critique-ui/SKILL.md`
to have a fresh reviewer judge how a screen looks.
]]
	local head = Run.capture({ "git", "rev-parse", "HEAD" })
	local status = Run.capture({ "git", "status", "--porcelain", "--untracked-files=no" })
	local stamp: json.Value = {
		commit = if head.ok then (string.gsub(head.stdout, "%s+$", "")) else "unknown",
		changed = not status.ok or status.stdout ~= "",
	}
	result.writes["tools/facet/kit.json"] = json.serialize(stamp, true) .. "\n"
	if Files.isDirectory("tools/play") then
		tree(result, "tools/play", "tools/play")
	end
	local verify = Packages.verify(".")
	tree(result, verify .. "/src", KIT_VERIFY .. "/src")
	result.copies[KIT_VERIFY .. "/LICENSE"] = verify .. "/LICENSE"
	for target, source in table.clone(result.copies) do
		if Files.extension(source) == ".luau" and string.sub(target, 1, #KIT_VERIFY + 1) ~= KIT_VERIFY .. "/" then
			local contents = Files.text(source)
			local rewritten = withVerifyCopy(contents, target)
			if rewritten ~= contents then
				result.copies[target] = nil
				result.writes[target] = rewritten
			end
		end
	end
	for target, contents in table.clone(result.writes) do
		if Files.extension(target) == ".luau" then
			result.writes[target] = withVerifyCopy(contents, target)
		end
	end
	definitions(result)
	tree(result, "skills/use-facet", ".agents/skills/use-facet")
	tree(result, "skills/compose", ".agents/skills/compose")
	tree(result, "skills/critique-ui", ".agents/skills/critique-ui")
	for _, source in result.copies do
		local extension = Files.extension(source)
		if
			(extension == ".md" and (string.sub(source, 1, 5) == "docs/" or string.sub(source, 1, 7) == "skills/"))
			or (
				extension == ".luau"
				and (
					string.sub(source, 1, #"skills/use-facet/") == "skills/use-facet/"
					or string.sub(source, 1, #"examples/themes/") == "examples/themes/"
				)
			)
		then
			result.writes[Files.join("StudioDocs", source .. ".txt")] = Files.text(source)
		end
	end
	for name, options in Props.load(".") do
		result.writes["StudioDocs/docs/reference/nodes/" .. name .. ".props.md.txt"] = Props.render(name, options)
	end
	result.writes["StudioDocs/search.luau.txt"] = Files.text("tools/facet/lib/studio_docs_search.luau")
	return result
end

return { AUTHOR_MANIFEST = AUTHOR_MANIFEST, OWNED = OWNED, USAGE = USAGE, plan = plan, resolve = resolve }
