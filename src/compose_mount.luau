--!strict

export type Files = {
	exists: (path: string) -> boolean,
	readFile: (path: string) -> string,
}

export type RojoComposeSrc = {
	["$path"]: string,
}

export type RojoComposeFolder = {
	["$className"]: "Folder",
	src: RojoComposeSrc,
}

export type RojoVendorFolder = {
	["$className"]: "Folder",
	compose: RojoComposeFolder,
}

export type RojoTree = {
	["$path"]: string,
	vendor: RojoVendorFolder,
}

local MOUNT = "vendor/compose"

local function directory(path: string): string
	local trimmed = string.gsub((string.gsub(path, "^%./", "")), "/+$", "")
	return if trimmed == "." then "" else trimmed
end

local function resolver(facet: string, compose: string): (path: string) -> string
	local root = directory(facet)
	local mount = if root == "" then MOUNT else root .. "/" .. MOUNT
	local target = directory(compose)
	return function(path: string): string
		local request = string.gsub(path, "^%./", "")
		if request == mount then
			return target
		elseif string.sub(request, 1, #mount + 1) == mount .. "/" then
			local rest = string.sub(request, #mount + 2)
			return if target == "" then rest else target .. "/" .. rest
		end
		return path
	end
end

local function parent(path: string): string
	return string.match(path, "^(.*)/[^/]*$") or ""
end

local function files(facet: string, compose: string, base: Files): Files
	local resolve = resolver(facet, compose)
	return {
		exists = function(path: string): boolean
			return base.exists(resolve(path))
		end,
		readFile = function(path: string): string
			local resolved = resolve(path)
			if resolved == path then
				return base.readFile(path)
			end
			local module = string.gsub(path, "%.luau$", "")
			local folder = string.match(module, "^(.*)/init$")
			local from = if folder ~= nil then parent(folder) else parent(module)
			local _, depth = string.gsub(from, "[^/]+", "")
			local prefix = if depth == 0 then "./" else string.rep("../", depth)
			return `return require("{prefix}{resolve(folder or module)}")\n`
		end,
	}
end

local function preload(paths: { string }, base: Files): Files
	local sources: { [string]: string } = {}
	for _, path in paths do
		local request = string.gsub(path, "^%./", "")
		sources[request] = base.readFile(path)
	end
	return {
		exists = function(path: string): boolean
			return sources[(string.gsub(path, "^%./", ""))] ~= nil
		end,
		readFile = function(path: string): string
			local source = sources[(string.gsub(path, "^%./", ""))]
			if source == nil then
				error(`Facet compose_mount.preload: {path} was not preloaded; add it to the paths`, 2)
			end
			return source
		end,
	}
end

local function rojoTree(facet: string, compose: string): RojoTree
	local facetPath = directory(facet)
	assert(facetPath ~= "", "Facet compose_mount.rojoTree: facet path must not be empty")
	local composePath = directory(compose)
	assert(composePath ~= "", "Facet compose_mount.rojoTree: compose path must not be empty")
	local srcPath = if string.sub(composePath, -4) == "/src" or composePath == "src"
		then composePath
		else composePath .. "/src"
	return {
		["$path"] = facetPath,
		vendor = {
			["$className"] = "Folder",
			compose = {
				["$className"] = "Folder",
				src = {
					["$path"] = srcPath,
				},
			},
		},
	}
end

return table.freeze({
	path = MOUNT,
	resolve = resolver,
	files = files,
	preload = preload,
	rojoTree = rojoTree,
})
