--!strict

export type Files = {
	exists: (path: string) -> boolean,
	readFile: (path: string) -> string,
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

local function files(facet: string, compose: string, base: Files): Files
	local resolve = resolver(facet, compose)
	return {
		exists = function(path: string): boolean
			return base.exists(resolve(path))
		end,
		readFile = function(path: string): string
			return base.readFile(resolve(path))
		end,
	}
end

return table.freeze({
	path = MOUNT,
	resolve = resolver,
	files = files,
})
