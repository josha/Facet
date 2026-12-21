--!strict
local Verify = require("@verify/src/core")
local Lute = require("@verify/src/lute")
local Packages = require("../../tools/facet/lib/packages")
local ComposeMount = require("../../src/compose_mount")
local fs = require("@std/fs")

local COMPOSE = assert(Packages.fromLock(require("../../pkg.lock"), "compose")).directory
local MOUNTED = "src/" .. ComposeMount.path .. "/"

local installed: ComposeMount.Files = {
	exists = function(path: string): boolean
		return string.sub(path, 1, #MOUNTED) ~= MOUNTED and fs.exists(path)
	end,
	readFile = function(path: string): string
		assert(string.sub(path, 1, #MOUNTED) ~= MOUNTED, "the installed package has no " .. MOUNTED)
		return fs.readFileToString(path)
	end,
}

return function(harness: Verify.Harness)
	harness:case("the installed package does not resolve Compose without the mount", function()
		local loader = Lute.loader.new({ files = installed })
		local ok, failure = pcall(loader.require, "src")
		Verify.expect(ok):toBe(false)
		Verify.expect(string.find(tostring(failure), "no module at src/vendor/compose/src/core", 1, true) ~= nil)
			:toBe(true)
	end)

	harness:case("the compose mount loads the installed package with the Compose beside it", function()
		local reads: { string } = {}
		local loader = Lute.loader.new({
			files = ComposeMount.files("src", COMPOSE, {
				exists = installed.exists,
				readFile = function(path: string): string
					table.insert(reads, path)
					return installed.readFile(path)
				end,
			}),
		})
		local probe = tostring(loader.require("tests/fixtures/installed_probe"))
		Verify.expect(string.match(probe, "^version=%d+%.%d+%.%d+ compose=mounted design=mounted$")):toBe(probe)
		local composeReads = 0
		for _, path in reads do
			Verify.expect(string.sub(path, 1, #MOUNTED) ~= MOUNTED):toBe(true)
			if string.sub(path, 1, #COMPOSE + 1) == COMPOSE .. "/" then
				composeReads += 1
			end
		end
		Verify.expect(composeReads > 0):toBe(true)
	end)

	harness:case("the installed package mounts screens headless with the Compose and Verify beside it", function()
		local paths: { string } = {}
		for _, path in
			Lute.corpus.discover({
				listDir = fs.listDirectory,
				rules = {
					{ root = "src", pattern = "%.luau$" },
					{ root = COMPOSE .. "/src", pattern = "%.luau$" },
					{ root = "tests/fixtures", pattern = "%.luau$" },
				},
			})
		do
			if string.sub(path, 1, #MOUNTED) ~= MOUNTED then
				table.insert(paths, path)
			end
		end
		local hostReads = 0
		local preloaded = ComposeMount.preload(paths, {
			exists = installed.exists,
			readFile = function(path: string): string
				hostReads += 1
				return installed.readFile(path)
			end,
		})
		Verify.expect(hostReads):toBe(#paths)
		local loader = Lute.loader.new({ files = ComposeMount.files("src", COMPOSE, preloaded) })
		local probe = loader.require("tests/fixtures/installed_headless") :: (unknown) -> unknown
		local text = probe({ lute = Lute, roblox = require("@verify/src/roblox") })
		Verify.expect(tostring(text)):toBe("ok Hello\nok Shop")
		Verify.expect(hostReads):toBe(#paths)
		Verify.expect(preloaded.exists("./src/init.luau")):toBe(true)
		Verify.expect(preloaded.exists("src/absent.luau")):toBe(false)
		local missing, failure = pcall(preloaded.readFile, "src/absent.luau")
		Verify.expect(missing):toBe(false)
		Verify.expect(string.find(tostring(failure), "src/absent.luau was not preloaded", 1, true) ~= nil):toBe(true)
	end)

	harness:case("the compose mount maps only paths under vendor/compose", function()
		local resolve = ComposeMount.resolve("./.lpm/facet@v1/", ".lpm/compose@v1/")
		Verify.expect(resolve(".lpm/facet@v1/vendor/compose/src/core/init.luau"))
			:toBe(".lpm/compose@v1/src/core/init.luau")
		Verify.expect(resolve(".lpm/facet@v1/vendor/compose/design-editor")):toBe(".lpm/compose@v1/design-editor")
		Verify.expect(resolve(".lpm/facet@v1/vendor/compose")):toBe(".lpm/compose@v1")
		Verify.expect(resolve(".lpm/facet@v1/vendor/composer.luau")):toBe(".lpm/facet@v1/vendor/composer.luau")
		Verify.expect(resolve(".lpm/facet@v1/init.luau")):toBe(".lpm/facet@v1/init.luau")
		Verify.expect(ComposeMount.resolve("", "compose")("vendor/compose/src/core.luau")):toBe("compose/src/core.luau")
	end)
end
