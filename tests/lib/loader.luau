--!strict
local Lute = require("@verify/src/lute")
local Packages = require("../../tools/facet/lib/packages")
local fs = require("@std/fs")

local requireHost = (require :: unknown) :: (string) -> unknown
local ROOTS: { [string]: boolean } = { src = true, examples = true, tests = true, bench = true, tools = true }
local sources: { [string]: string }? = nil
local ComposeMount = require("../../src/compose_mount")
local VERIFY = assert(Packages.fromLock(require("../../pkg.lock"), "verify")).directory
local COMPOSE_PACKAGE = assert(Packages.fromLock(require("../../pkg.lock"), "compose")).directory
local COMPOSE = COMPOSE_PACKAGE .. "/src"
local MOUNTED = "src/" .. ComposeMount.path .. "/"
local INSTALLED = fs.exists(COMPOSE)

local function sourceFiles(): { [string]: string }
	if sources then
		return sources
	end
	local loaded: { [string]: string } = {}
	local roots = { COMPOSE, COMPOSE_PACKAGE .. "/design-editor", COMPOSE_PACKAGE .. "/test-scene" }
	for root in ROOTS do
		table.insert(roots, root)
	end
	for _, root in roots do
		if fs.exists(root) then
			for _, path in
				Lute.corpus.discover({
					listDir = fs.listDirectory,
					rules = { { root = root, pattern = "%.luau$" } },
				})
			do
				local hosted = string.sub(path, 1, 12) == "tools/facet/"
				if not INSTALLED or string.sub(path, 1, #MOUNTED) ~= MOUNTED then
					loaded[path] = if hosted then "" else fs.readFileToString(path)
				end
			end
		end
	end
	sources = loaded
	return loaded
end

local function new(preload: string?, observe: ((path: string) -> ())?): Lute.Loader
	local files = sourceFiles()
	if preload ~= nil then
		files = table.clone(files)
		for _, path in
			Lute.corpus.discover({
				listDir = fs.listDirectory,
				rules = { { root = preload, pattern = "%.luau$" } },
			})
		do
			files[path] = fs.readFileToString(path)
		end
	end
	local base: ComposeMount.Files = {
		exists = function(path: string): boolean
			local root = string.gsub(string.match(path, "^[^/]+") or path, "%.luau$", "")
			if files[path] ~= nil then
				return true
			end
			local cached = preload ~= nil and string.sub(path, 1, #preload + 1) == preload .. "/"
			return not ROOTS[root] and not cached and fs.exists(path)
		end,
		readFile = function(path: string): string
			if observe ~= nil then
				observe(path)
			end
			return files[path] or fs.readFileToString(path)
		end,
	}
	return Lute.loader.new({
		files = if INSTALLED then ComposeMount.files("src", COMPOSE, base) else base,
		aliases = { repo = "", verify = VERIFY, compose = COMPOSE_PACKAGE },
		hostPaths = { VERIFY .. "/", "tools/facet/" },
		requireHost = function(module: string): unknown
			return requireHost("../../" .. module)
		end,
	})
end

local function mounted(): ComposeMount.Files
	local files = sourceFiles()
	local base: ComposeMount.Files = {
		exists = function(path: string): boolean
			return files[path] ~= nil or fs.exists(path)
		end,
		readFile = function(path: string): string
			return files[path] or fs.readFileToString(path)
		end,
	}
	return if INSTALLED then ComposeMount.files("src", COMPOSE, base) else base
end

return { new = new, mounted = mounted, composePackage = COMPOSE_PACKAGE }
