--!strict
local Verify = require("@verify/src/core")

local Files = require("../lib/files")
local Packages = require("../lib/packages")
local Rule = require("../lib/rule")
local Run = require("../lib/run")
local Snapshot = require("../lib/snapshot")

local APPROVED: { [string]: { string } } = {
	["src/vendor"] = { "compose" },
}

local PINNED = { "compose", "verify" }

local function checkDependencies(context: Rule.Context): { string }
	local findings: { string } = {}
	local composeOk, composeMessage = Snapshot.check(context.root, "compose")
	if not composeOk then
		table.insert(findings, composeMessage)
	end
	local notices = if Files.exists(context.path("THIRD_PARTY_NOTICES.md"))
		then Files.read(context.path("THIRD_PARTY_NOTICES.md"))
		else ""
	for _, name in PINNED do
		local locked, problem = Packages.locked(context.root, name)
		if locked == nil then
			table.insert(findings, problem or ("pkg.lock.luau does not pin %s"):format(name))
			continue
		end
		local revision = locked.rev
		if string.find(notices, revision, 1, true) == nil then
			table.insert(findings, ("THIRD_PARTY_NOTICES.md: name the pinned %s revision %s"):format(name, revision))
		end
		if name == "compose" and Files.exists(context.path("src/init.luau")) then
			local commit = revision
			if string.match(revision, "^v%d+%.%d+%.%d+$") then
				local tag = string.gsub(revision, "%.", "%%.")
				local resolved = string.match(notices, "`" .. tag .. "` %(commit `([0-9a-f]+)`%)")
				if resolved == nil or #resolved ~= 40 then
					table.insert(findings, "THIRD_PARTY_NOTICES.md: record the full Compose commit for " .. revision)
					continue
				end
				commit = resolved
				local released = string.sub(revision, 2)
				if
					string.find(Files.read(context.path("src/init.luau")), `COMPOSE_VERSION = "{released}"`, 1, true)
					== nil
				then
					table.insert(
						findings,
						("src/init.luau: COMPOSE_VERSION must be the pinned release %s"):format(released)
					)
				end
			end
			if
				string.find(Files.read(context.path("src/init.luau")), `COMPOSE_COMMIT = "{commit}"`, 1, true) == nil
			then
				table.insert(findings, ("src/init.luau: COMPOSE_COMMIT must be the pinned commit %s"):format(commit))
			end
		end
	end
	for directory, allowed in APPROVED do
		for _, entry in Files.list(context.path(directory)) do
			if table.find(allowed, entry.name) == nil then
				table.insert(
					findings,
					("%s/%s: only the pinned %s dependency is approved"):format(
						directory,
						entry.name,
						table.concat(allowed, ", ")
					)
				)
			end
		end
	end
	if Files.exists(context.path("tools/vendor")) then
		table.insert(findings, "tools/vendor: development dependencies come from lute pkg, not a vendored copy")
	end
	return findings
end

local function check(context: Rule.Context): { string }
	local findings = checkDependencies(context)
	local license = context.path("src/LICENSE")
	if not Files.isFile(license) or Files.read(license) ~= Files.read(context.path("LICENSE")) then
		table.insert(findings, "src/LICENSE must match LICENSE byte for byte. Run cp LICENSE src/LICENSE")
	end
	local listed = Run.capture({ Run.lute(), "pkg", "publish", "--list" }, { cwd = context.root })
	local tracked = Run.git({ "ls-files", "-z", "--", "src" }, context.root)
	if not listed.ok or not tracked.ok then
		table.insert(
			findings,
			if not listed.ok
				then "lute pkg publish --list failed: " .. listed.stderr
				else "git ls-files src failed: " .. tracked.stderr
		)
		return findings
	end
	local allowed: { [string]: boolean } = {}
	for _, path in string.split(tracked.stdout, "\0") do
		allowed[path] = true
	end
	local paths = string.split(string.gsub(listed.stdout, "\r\n", "\n"), "\n")
	for _, required in { "init.luau", "LICENSE" } do
		if not table.find(paths, required) then
			table.insert(findings, "Lute package root is missing " .. required)
		end
	end
	for _, path in paths do
		if path == "" or path == "pkg.luau" or path == "PUBLISHED_README.md" then
			continue
		end
		if string.sub(path, 1, 15) == "vendor/compose/" then
			if allowed["src/" .. path] then
				table.insert(
					findings,
					`src/{path}: the Compose copy is generated and stays untracked; a game mounts its own Compose there`
				)
			end
			continue
		end
		if not allowed["src/" .. path] then
			table.insert(findings, `Lute package entry {path} is not tracked under src/`)
		end
		if (utf8.len(path) or #path) > 64 then
			table.insert(
				findings,
				`{path} exceeds the 64-character Windows package path budget. Upstream Compose paths count too.`
			)
		end
	end
	table.sort(findings)
	return findings
end

local COMPOSE = string.rep("c", 40)
local VERIFY = string.rep("d", 40)

local function lock(compose: string): string
	local function entry(name: string, commit: string): string
		return ('["%s@%s"] = { name = "%s", rev = "%s", source = "https://github.com/voidmeld/%s", sourceKind = "github", installPath = "@pkg/fixture-%s/.", dependencies = {} }'):format(
			name,
			commit,
			name,
			commit,
			name,
			name
		)
	end
	return ('return { version = 5, dependencies = {}, devDependencies = { compose = "compose@%s", verify = "verify@%s" }, packages = { %s, %s } }\n'):format(
		compose,
		VERIFY,
		entry("compose", compose),
		entry("verify", VERIFY)
	)
end

local function tree(composeRevision: string?): { [string]: string }
	local revision = composeRevision or COMPOSE
	local installed = ".lpm/compose@" .. revision .. "/"
	local files: { [string]: string } = {
		["pkg.lock.luau"] = lock(revision),
		["THIRD_PARTY_NOTICES.md"] = ("Compose at commit `%s` and Verify at commit `%s`.\n"):format(COMPOSE, VERIFY),
		["src/init.luau"] = ('local COMPOSE_COMMIT = "%s"\n'):format(COMPOSE),
		["skills/compose/SKILL.md"] = "Compose\n",
		["src/vendor/compose/LICENSE"] = "MIT\n",
		["src/vendor/compose/license.luau"] = ("--!strict\nreturn %q\n"):format("MIT\n"),
		["src/vendor/compose/README.md"] = "Generated.\n",
		[".gitignore"] = "/src/vendor/compose/\n",
		[installed .. "LICENSE"] = "MIT\n",
		[installed .. ".agents/skills/compose/SKILL.md"] = "Compose\n",
		[".lpm/verify@" .. VERIFY .. "/src/core/init.luau"] = "return {}\n",
	}
	for _, member in { "src/core", "src/roblox", "src/design", "design-editor" } do
		files[installed .. member .. "/init.luau"] = "return {}\n"
		files["src/vendor/compose/" .. member .. "/init.luau"] = "return {}\n"
	end
	return files
end

local function register(harness: Verify.Harness, prefix: string): ()
	harness:case(prefix .. "a 65-character package path fails", {
		id = prefix .. "a 65-character package path fails",
		run = function(test: Verify.Context)
			local files = tree()
			local path = string.rep("a", 60) .. ".luau"
			files["pkg.luau"] =
				'return { package = { name = "test/facet", version = "0.1.0", content_root = "src", files = { "**" } } }'
			files["LICENSE"] = "MIT\n"
			files["src/LICENSE"] = files["LICENSE"]
			files["src/" .. path] = "return {}\n"
			Rule.within(test, files, function(context)
				for _, args in { { "init", "-q" }, { "add", "--chmod=-x", "src" } } do
					local result = Run.git(args, context.root)
					Verify.expect(result.ok):toBeTrueWith(result.stderr)
				end
				local findings = check(context)
				Verify.expect(#findings == 1):toBeTrueWith(Rule.describe(findings))
				Verify.expect(Rule.contains(findings, path .. " exceeds the 64-character"))
					:toBeTrueWith(Rule.describe(findings))
			end)
		end,
	})
	harness:case(prefix .. "a tracked Compose copy fails", {
		id = prefix .. "a tracked Compose copy fails",
		run = function(test: Verify.Context)
			local files = tree()
			files[".gitignore"] = nil
			files["pkg.luau"] =
				'return { package = { name = "test/facet", version = "0.1.0", content_root = "src", files = { "**" } } }'
			files["LICENSE"] = "MIT\n"
			files["src/LICENSE"] = files["LICENSE"]
			Rule.within(test, files, function(context)
				for _, args in { { "init", "-q" }, { "add", "--chmod=-x", "src" } } do
					local result = Run.git(args, context.root)
					Verify.expect(result.ok):toBeTrueWith(result.stderr)
				end
				local findings = check(context)
				Verify.expect(Rule.contains(findings, "src/vendor/compose/LICENSE: the Compose copy is generated"))
					:toBeTrueWith(Rule.describe(findings))
			end)
		end,
	})
	harness:case(prefix .. "a notice or COMPOSE_COMMIT that differs from the lock fails", {
		id = prefix .. "a notice or COMPOSE_COMMIT that differs from the lock fails",
		run = function(test: Verify.Context)
			local files = tree()
			files["THIRD_PARTY_NOTICES.md"] = "Compose and Verify at an older commit.\n"
			files["src/init.luau"] = 'local COMPOSE_COMMIT = "old"\n'
			Rule.within(test, files, function(context)
				local findings = table.concat(checkDependencies(context), "\n")
				for _, expected in
					{ "name the pinned compose revision", "name the pinned verify revision", "COMPOSE_COMMIT must be" }
				do
					if string.find(findings, expected, 1, true) == nil then
						error("missing finding: " .. expected, 0)
					end
				end
				return
			end)
		end,
	})
	harness:case(prefix .. "a copy that matches the installed package passes", {
		id = prefix .. "a copy that matches the installed package passes",
		run = function(test: Verify.Context)
			Rule.within(test, tree(), function(context)
				local findings = checkDependencies(context)
				Verify.expect(#findings == 0):toBeTrueWith(Rule.describe(findings))
			end)
		end,
	})
	harness:case(prefix .. "a release tag preserves the full Compose commit", {
		id = prefix .. "a release tag preserves the full Compose commit",
		run = function(test: Verify.Context)
			local tag = "v0.3.0"
			local files = tree(tag)
			files["src/init.luau"] = ('local COMPOSE_COMMIT = "%s"\nlocal COMPOSE_VERSION = "0.3.0"\n'):format(COMPOSE)
			files["THIRD_PARTY_NOTICES.md"] = ("Compose release `%s` (commit `%s`) and Verify at commit `%s`.\n"):format(
				tag,
				COMPOSE,
				VERIFY
			)
			Rule.within(test, files, function(context)
				local findings = checkDependencies(context)
				Verify.expect(#findings == 0):toBeTrueWith(Rule.describe(findings))
				Files.write(
					context.path("src/init.luau"),
					('local COMPOSE_COMMIT = "%s"\nlocal COMPOSE_VERSION = "0.2.9"\n'):format(COMPOSE)
				)
				Verify.expect(
					Rule.contains(checkDependencies(context), "COMPOSE_VERSION must be the pinned release 0.3.0")
				)
					:toBeTrueWith("a stale COMPOSE_VERSION passed")
				Files.write(context.path("src/init.luau"), ('local COMPOSE_COMMIT = "%s"\n'):format(tag))
				Verify.expect(Rule.contains(checkDependencies(context), "COMPOSE_COMMIT must be the pinned commit"))
					:toBeTrueWith("the release tag passed as a commit")
			end)
		end,
	})
	harness:case(prefix .. "a modified vendored file fails", {
		id = prefix .. "a modified vendored file fails",
		run = function(test: Verify.Context)
			Rule.within(test, tree(), function(context)
				Files.write(context.path("src/vendor/compose/src/core/init.luau"), "return { changed = true }\n")
				Verify.expect(
					Rule.contains(checkDependencies(context), "Compose: src/vendor/compose/src/core/init.luau differs")
				)
					:toBeTrueWith("the change passed")
			end)
		end,
	})
	harness:case(prefix .. "a modified copied guide fails", {
		id = prefix .. "a modified copied guide fails",
		run = function(test: Verify.Context)
			Rule.within(test, tree(), function(context)
				Files.write(context.path("skills/compose/SKILL.md"), "Changed\n")
				Verify.expect(Rule.contains(checkDependencies(context), "Compose: skills/compose/SKILL.md differs"))
					:toBeTrueWith("the change passed")
			end)
		end,
	})
	harness:case(prefix .. "an unapproved vendor directory fails", {
		id = prefix .. "an unapproved vendor directory fails",
		run = function(test: Verify.Context)
			local files = tree()
			files["src/vendor/other/init.luau"] = "return {}\n"
			files["tools/vendor/verify/src/core/init.luau"] = "return {}\n"
			Rule.within(test, files, function(context)
				local findings = checkDependencies(context)
				Verify.expect(Rule.contains(findings, "src/vendor/other")):toBeTrueWith("the extra vendor passed")
				Verify.expect(Rule.contains(findings, "tools/vendor:")):toBeTrueWith("a vendored Verify passed")
			end)
		end,
	})
end

local rule: Rule.Rule = {
	name = "vendor",
	summary = "Check dependency pins, the Compose copy, notices and the files that Lute vendors on Windows.",
	check = check,
	register = register,
}

return rule
