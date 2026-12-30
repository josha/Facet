--!strict
local Verify = require("@verify/src/core")
local json = require("@std/json")
local Path = require("@std/path")
local Cli = require("../lib/cli")
local Props = require("../lib/docs_props")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Run = require("../lib/run")
local Lute = require("@verify/src/lute")
local Markdown = require("../lib/markdown")
local Selftest = require("../lib/selftest")
local PlanPart = require("./kit_plan")
export type Plan = PlanPart.Plan

local USAGE = PlanPart.USAGE
local AUTHOR_MANIFEST = PlanPart.AUTHOR_MANIFEST
local OWNED = PlanPart.OWNED
local resolve = PlanPart.resolve
local plan = PlanPart.plan

local function relocatedLinks(contents: string, source: string, target: string, copies: { [string]: string }): string
	local destinations: { [string]: string } = {}
	for destination, original in copies do
		destinations[Files.collapse(original)] = destination
	end
	local links = Markdown.links(contents)
	for index = #links, 1, -1 do
		local link = links[index]
		local path, fragment = string.match(link.target, "^([^#]*)(.*)$")
		if path == nil or path == "" or Markdown.isExternal(path) or string.sub(path, 1, 1) == "/" then
			continue
		end
		local original = Files.collapse(Files.join(Files.parent(source), path))
		local destination = destinations[original]
		if destination then
			local relative = Files.normalize(
				Path.format(Path.relative(Files.absolute(Files.parent(target)), Files.absolute(destination)))
			)
			local start = assert((string.find(contents, link.target, link.start + #link.label + 2, true)))
			contents = string.sub(contents, 1, start - 1)
				.. relative
				.. (fragment or "")
				.. string.sub(contents, start + #link.target)
		end
	end
	return contents
end

local function write(out: string, chosen: Plan, force: boolean): (boolean, { string })
	if #chosen.problems > 0 then
		return false, chosen.problems
	end
	local present: { string } = {}
	for _, owned in OWNED do
		if Files.exists(Files.join(out, owned)) then
			table.insert(present, owned)
		end
	end
	if #present > 0 and not force then
		return false, { "the kit paths exist in " .. out .. ": " .. table.concat(present, ", ") .. "; give --force" }
	end
	for _, owned in present do
		Files.remove(Files.join(out, owned))
	end
	local count = 0
	for target, source in chosen.copies do
		if Files.extension(source) == ".md" then
			Files.write(Files.join(out, target), relocatedLinks(Files.read(source), source, target, chosen.copies))
		else
			Files.copy(source, Files.join(out, target))
		end
		count += 1
	end
	for target, contents in chosen.writes do
		Files.write(Files.join(out, target), contents)
		count += 1
	end
	local manifest = chosen.copies[AUTHOR_MANIFEST]
	local rokit = Files.join(out, "rokit.toml")
	if manifest and not Files.exists(rokit) and not Files.exists(Files.join(out, "aftman.toml")) then
		Files.copy(manifest, rokit)
		count += 1
	end
	return true, { ("facet kit: wrote %d file(s) into %s"):format(count, out) }
end

local function run(invocation: Cli.Invocation): number
	local unknown = Cli.unknownFlags(invocation, { "out", "force" })
	local out = Cli.flag(invocation, "out")
	if unknown ~= nil or out == nil or #invocation.positional > 0 then
		if unknown ~= nil then
			print("facet kit: unknown flags " .. unknown)
		end
		print(USAGE)
		return 2
	end
	local chosen = plan()
	local ok, lines = write(out :: string, chosen, Cli.switch(invocation, "force"))
	local value: json.Value = { ok = ok, lines = lines }
	Cli.emit(invocation, value, table.concat(lines, "\n"))
	return if ok then 0 else 1
end

local function register(harness: Verify.Harness, prefix: string): ()
	local case = Selftest.cases(harness, prefix)
	case("exported guides link to relocated skills and back", function(test: Verify.Context)
		local root = Files.temporaryDirectory("facet-kit-links")
		test:defer(function()
			Files.remove(root)
		end)
		local original = Files.join(root, "source")
		local out = Files.join(root, "export")
		local guide = "[Theme](../../skills/use-facet/SKILL.md#theme)\n"
		local skill = "[Guide](../../docs/guide/themes.md#art) [Runtime](references/runtime.md)\n"
			.. "[Web](https://example.com/skills/) [Here](#theme)\n`[Code](../../docs/guide/themes.md)`\n"
		local copies = {
			["docs/guide/themes.md"] = Files.join(original, "docs/guide/themes.md"),
			[".agents/skills/use-facet/SKILL.md"] = Files.join(original, "skills/use-facet/SKILL.md"),
			[".agents/skills/use-facet/references/runtime.md"] = Files.join(
				original,
				"skills/use-facet/references/runtime.md"
			),
		}
		Files.write(copies["docs/guide/themes.md"], guide)
		Files.write(copies[".agents/skills/use-facet/SKILL.md"], skill)
		Files.write(copies[".agents/skills/use-facet/references/runtime.md"], "Runtime\n")
		local ok = write(out, { copies = copies, writes = {}, problems = {} }, false)
		Verify.expect(ok):toBe(true)
		Verify.expect(Files.read(Files.join(out, "docs/guide/themes.md")))
			:toBe("[Theme](../../.agents/skills/use-facet/SKILL.md#theme)\n")
		Verify.expect(Files.read(Files.join(out, ".agents/skills/use-facet/SKILL.md"))):toBe(
			"[Guide](../../../docs/guide/themes.md#art) [Runtime](references/runtime.md)\n"
				.. "[Web](https://example.com/skills/) [Here](#theme)\n`[Code](../../docs/guide/themes.md)`\n"
		)
	end)
	harness:case(
		prefix .. "the plan holds the library, the author commands and their libraries, and no maintainer command",
		{
			id = prefix
				.. "the plan holds the library, the author commands and their libraries, and no maintainer command",
			run = function(test: Verify.Context)
				local chosen = plan()
				local init = chosen.writes["tools/facet/commands/init.luau"]
				local block = chosen.writes["examples/blocks/item_store.luau"] or ""
				Verify.expect(string.find(block, "@repo", 1, true) == nil)
					:toBeTrueWith("a block needs private type aliases")
				Verify.expect(string.find(block, "FacetTypes.Use", 1, true) ~= nil)
					:toBeTrueWith("the block has no public Use type")
				Verify.expect(chosen.copies["Packages/Facet/init.luau"] == "src/init.luau")
					:toBeTrueWith("the library entry is missing")
				Verify.expect(chosen.copies["tools/facet/commands/docs.luau"] ~= nil)
					:toBeTrueWith("the docs command is missing")
				Verify.expect(chosen.copies["tools/facet/lib/docs_index.luau"] ~= nil)
					:toBeTrueWith("a command library is missing")
				Verify.expect(chosen.copies["docs/reference/nodes/Map.md"] ~= nil)
					:toBeTrueWith("the documentation map is missing")
				Verify.expect(chosen.copies["tools/facet/lib/markdown.luau"] ~= nil)
					:toBeTrueWith("the node link parser is missing")
				Verify.expect(chosen.copies["docs/reference/nodes/Sheet.detents.md"] ~= nil)
					:toBeTrueWith("an option node is missing")
				Verify.expect(chosen.copies["docs/reference/nodes/Tasks.collection-detail.md"] ~= nil)
					:toBeTrueWith("a task recipe is missing")
				Verify.expect(chosen.copies["tools/facet/commands/gate.luau"] == nil)
					:toBeTrueWith("a maintainer command leaked in")
				Verify.expect(string.find(init, '"@self/lint"', 1, true) ~= nil):toBeTrueWith("lint is not registered")
				Verify.expect(string.find(init, '"@self/gate"', 1, true) == nil):toBeTrueWith("gate is registered")
				Verify.expect(chosen.copies[".agents/skills/use-facet/SKILL.md"] ~= nil)
					:toBeTrueWith("the skill is missing")
				Verify.expect(chosen.copies[".agents/skills/critique-ui/SKILL.md"] ~= nil)
					:toBeTrueWith("the critique-ui skill is missing")
				Verify.expect(chosen.writes["StudioDocs/skills/critique-ui/references/rubric.md.txt"] ~= nil)
					:toBeTrueWith("the rubric is missing from StudioDocs")
				Verify.expect(string.find(init, '"@self/critique"', 1, true) ~= nil)
					:toBeTrueWith("critique is not registered")
				Verify.expect(
					string.find(
						chosen.writes["tools/facet/lib/design_review.luau"] or "",
						"Packages/Facet/ui/review_rules",
						1,
						true
					) ~= nil
				):toBeTrueWith("the kit design review does not load the packaged rules")
				Verify.expect(string.find(chosen.writes["tools/facet/kit.json"] or "", "commit", 1, true) ~= nil)
					:toBeTrueWith("the kit has no source stamp")
			end,
		}
	)
	case("a relative require from an init module resolves from its parent directory", function(test: Verify.Context)
		Verify.expect(resolve("tools/facet/commands/init.luau", "./lib/cli")):toBe("tools/facet/lib/cli.luau")
		Verify.expect(resolve("tools/facet/commands/docs.luau", "../lib/cli")):toBe("tools/facet/lib/cli.luau")
		Verify.expect(resolve("tools/facet/init.luau", "@self/commands")):toBe("tools/facet/commands/init.luau")
	end)
	harness:case(
		prefix .. "a written kit runs the author commands on its own and refuses a second write without --force",
		{
			id = prefix
				.. "a written kit runs the author commands on its own and refuses a second write without --force",
			run = function(test: Verify.Context)
				local out = Files.temporaryDirectory("facet-kit")
				test:defer(function()
					Files.remove(out)
				end)
				local chosen = plan()
				chosen.problems = {}
				local ok, lines = write(out, chosen, false)
				if not ok then
					Files.remove(out)
					error("the kit was not written: " .. table.concat(lines, "; "), 0)
				end
				local docs = Run.capture(
					{ "lute", "run", "tools/facet", "docs", "Button" },
					{ cwd = out, timeout = 120 }
				)
				local help = Run.capture({ Run.lute(), "run", "tools/facet", "help" }, { cwd = out, timeout = 120 })
				Verify.expect(Files.read(Files.join(out, "rokit.toml"))):toBe(Files.read("rokit.toml"))
				Files.write(Files.join(out, "src/client/Probe.client.luau"), '--!strict\nprint("Ready")\n')
				Files.write(
					Files.join(out, "default.project.json"),
					Json.pretty({
						name = "KitProbe",
						tree = {
							["$className"] = "DataModel",
							ReplicatedStorage = { Packages = { ["$path"] = "Packages" } },
							StarterPlayer = { StarterPlayerScripts = { ["$path"] = "src/client" } },
						},
					})
				)
				local static = Run.capture(
					{ "lute", "run", "tools/facet", "verify", "--static" },
					{ cwd = out, timeout = 300 }
				)
				Verify.expect(static.ok):toBeTrueWith(static.stderr .. static.stdout)
				Verify.expect(Files.isFile(Files.join(out, "artifacts/facet-verify/game.rbxlx"))):toBe(true)
				local probeOk, probeProblem = pcall(function(): boolean
					Lute.place.build({
						output = Files.join(out, "probe.rbxlx"),
						roots = {},
						modules = { Files.join(out, "tools/play/engine/probe.luau") },
					})
					return true
				end)
				local again = write(out, plan(), false)
				local missingReferences: { string } = {}
				Files.write(
					Files.join(out, "docs.project.json"),
					Json.pretty({
						name = "KitDocs",
						tree = {
							["$className"] = "DataModel",
							ServerStorage = { FacetDocs = { ["$path"] = "StudioDocs" } },
						},
					})
				)
				local docsBuild = Run.capture({
					"rojo",
					"build",
					Files.join(out, "docs.project.json"),
					"-o",
					Files.join(out, "docs.rbxlx"),
				})
				Verify.expect(docsBuild.ok):toBeTrueWith(docsBuild.stderr .. docsBuild.stdout)
				local installed = Lute.model.read(Files.read(Files.join(out, "docs.rbxlx")))
				for target, contents in chosen.writes do
					if string.sub(target, 1, #"StudioDocs/") == "StudioDocs/" then
						local path = "ServerStorage/FacetDocs/" .. string.sub(target, #"StudioDocs/" + 1, -5)
						local node = Lute.model.find(installed, path)
						if
							node == nil
							or node.className ~= "StringValue"
							or node.properties.Value.value ~= contents
						then
							table.insert(missingReferences, path)
						end
					end
				end
				for _, source in
					{
						"skills/use-facet/SKILL.md",
						"skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md",
						"docs/reference/nodes/Map.md",
						"docs/reference/nodes/Tasks.hud.md",
					}
				do
					local target = Files.join(out, "StudioDocs", source .. ".txt")
					if not Files.isFile(target) or Files.text(target) ~= Files.text(source) then
						table.insert(missingReferences, "StudioDocs/" .. source)
					end
				end
				for name, options in Props.load(".") do
					local target = Files.join(out, "StudioDocs/docs/reference/nodes/" .. name .. ".props.md.txt")
					if not Files.isFile(target) or Files.text(target) ~= Props.render(name, options) then
						table.insert(missingReferences, name .. ".props")
					end
				end
				local icons = Files.join(out, "StudioDocs/docs/reference/nodes/Icons.names.md.txt")
				if not Files.isFile(icons) or Files.text(icons) ~= Props.icons(".") then
					table.insert(missingReferences, "Icons.names")
				end
				for _, relative in Files.walk("skills/use-facet/references") do
					local source = Files.join("skills/use-facet/references", relative)
					local exported = Files.join(".agents/skills/use-facet/references", relative)
					local target = Files.join(out, exported)
					local expected = if Files.extension(source) == ".md"
						then relocatedLinks(Files.read(source), source, exported, chosen.copies)
						else Files.read(source)
					if not Files.isFile(target) or Files.read(target) ~= expected then
						table.insert(missingReferences, relative)
					end
				end
				for _, relative in Files.walk("skills/use-facet") do
					if Files.extension(relative) == ".md" or Files.extension(relative) == ".luau" then
						local source = Files.join("skills/use-facet", relative)
						local target = Files.join(out, "StudioDocs", source .. ".txt")
						if not Files.isFile(target) or Files.read(target) ~= Files.text(source) then
							table.insert(missingReferences, "StudioDocs/" .. source)
						end
					end
				end
				for _, relative in Files.walk("examples/themes") do
					if Files.extension(relative) == ".luau" then
						local source = Files.join("examples/themes", relative)
						local target = Files.join(out, "StudioDocs", source .. ".txt")
						if not Files.isFile(target) or Files.read(target) ~= Files.text(source) then
							table.insert(missingReferences, "StudioDocs/" .. source)
						end
					end
				end
				Files.remove(out)
				Verify.expect(#missingReferences == 0)
					:toBeTrueWith("skill references missing or changed: " .. table.concat(missingReferences, ", "))
				Verify.expect(docs.ok):toBeTrueWith("docs failed in the kit: " .. docs.stderr .. docs.stdout)
				Verify.expect(probeOk)
					:toBeTrueWith("the standalone kit cannot bundle its play probe: " .. tostring(probeProblem))
				Verify.expect(string.find(docs.stdout, "# Button.card", 1, true) ~= nil)
					:toBeTrueWith("docs did not print the Button card")
				Verify.expect(string.find(help.stdout, "lint", 1, true) ~= nil):toBeTrueWith("help does not list lint")
				Verify.expect(string.find(help.stdout, "gate", 1, true) == nil)
					:toBeTrueWith("help lists a maintainer command")
				Verify.expect(not again):toBeTrueWith("a second write replaced the kit without --force")
			end,
		}
	)
	case("a forced kit write preserves consumer tool manifests", function(test: Verify.Context)
		local root = Files.temporaryDirectory("facet-kit-toolchain")
		test:defer(function()
			Files.remove(root)
		end)
		local contents = '[tools]\nlute = "consumer/lute@0.0.0"\n'
		for _, manifest in { "rokit.toml", "aftman.toml" } do
			local out = Files.join(root, manifest)
			local original = Files.join(out, manifest)
			Files.write(original, contents)
			local chosen = { copies = { [AUTHOR_MANIFEST] = "rokit.toml" }, writes = {}, problems = {} }
			Verify.expect((write(out, chosen, false))):toBe(true)
			Verify.expect((write(out, chosen, true))):toBe(true)
			Verify.expect(Files.read(original)):toBe(contents)
			Verify.expect(Files.read(Files.join(out, AUTHOR_MANIFEST))):toBe(Files.read("rokit.toml"))
			Verify.expect(Files.isFile(Files.join(out, "rokit.toml"))):toBe(manifest == "rokit.toml")
		end
	end)
end

local command: Cli.Command = {
	name = "kit",
	summary = "Write the Facet author kit (library, author commands, docs, skills) into a game project.",
	usage = USAGE,
	values = { "out" },
	register = register,
	run = run,
}

return command
