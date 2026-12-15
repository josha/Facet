--!strict
local Lute = require("@verify/src/lute")
local Packages = require("../../tools/facet/lib/packages")
local fs = require("@std/fs")

local requireHost = (require :: unknown) :: (string) -> unknown
local ROOTS: { [string]: boolean } = { src = true, examples = true, tests = true, bench = true, tools = true }
local sources: { [string]: string }? = nil
local ComposeMount = require("../../src/compose_mount")
local VERIFY = assert(Packages.fromLock(require("../../pkg.lock"), "verify")).directory
local COMPOSE = assert(Packages.fromLock(require("../../pkg.lock"), "compose")).directory .. "/src"
local MOUNTED = "src/" .. ComposeMount.path .. "/"

local function sourceFiles(): { [string]: string }
	if sources then
		return sources
	end
	local loaded: { [string]: string } = {}
	local roots = { COMPOSE }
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
				if string.sub(path, 1, #MOUNTED) ~= MOUNTED then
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
	return Lute.loader.new({
		files = ComposeMount.files("src", COMPOSE, {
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
		}),
		aliases = { repo = "", verify = VERIFY },
		hostPaths = { VERIFY .. "/", "tools/facet/" },
		requireHost = function(module: string): unknown
			return requireHost("../../" .. module)
		end,
	})
end

return { new = new }
