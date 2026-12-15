--!strict
local Verify = require("@verify/src/core")
local Lute = require("@verify/src/lute")
local Packages = require("../../tools/facet/lib/packages")
local ComposeMount = require("../../src/compose_mount")
local fs = require("@std/fs")

type FacetModule = typeof(require("../../src"))
type CoreModule = typeof(require("../../src/vendor/compose/core"))

local COMPOSE = assert(Packages.fromLock(require("../../pkg.lock"), "compose")).directory .. "/src"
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
		local loader = Lute.loader.new({ files = installed, globals = { game = { Name = "Game" } } })
		local ok, failure = pcall(loader.require, "src")
		Verify.expect(ok):toBe(false)
		Verify.expect(string.find(tostring(failure), "no module at src/vendor/compose/core", 1, true) ~= nil):toBe(true)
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
			globals = { game = { Name = "Game" } },
		})
		local Facet = loader.require("src") :: FacetModule
		local core = loader.require("src/vendor/compose/core") :: CoreModule
		Verify.expect(type(Facet.VERSION)):toBe("string")
		Verify.expect(Facet.Compose):toBe(core)
		Verify.expect(Facet.design().Design):toBe(loader.require("src/vendor/compose/design"))
		local composeReads = 0
		for _, path in reads do
			Verify.expect(string.sub(path, 1, #MOUNTED) ~= MOUNTED):toBe(true)
			if string.sub(path, 1, #COMPOSE + 1) == COMPOSE .. "/" then
				composeReads += 1
			end
		end
		Verify.expect(composeReads > 0):toBe(true)
	end)

	harness:case("the compose mount maps only paths under vendor/compose", function()
		local resolve = ComposeMount.resolve("./.lpm/facet@v1/", ".lpm/compose@v1/src/")
		Verify.expect(resolve(".lpm/facet@v1/vendor/compose/core/init.luau")):toBe(".lpm/compose@v1/src/core/init.luau")
		Verify.expect(resolve(".lpm/facet@v1/vendor/compose")):toBe(".lpm/compose@v1/src")
		Verify.expect(resolve(".lpm/facet@v1/vendor/composer.luau")):toBe(".lpm/facet@v1/vendor/composer.luau")
		Verify.expect(resolve(".lpm/facet@v1/init.luau")):toBe(".lpm/facet@v1/init.luau")
		Verify.expect(ComposeMount.resolve("", "compose")("vendor/compose/core.luau")):toBe("compose/core.luau")
	end)
end
