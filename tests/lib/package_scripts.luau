--!strict

local FILES = table.freeze({ "docs/guide/getting-started.md", "docs/reference/api.md" })

local function holds(code: string): boolean
	return string.find(code, '"@facet/compose_mount"', 1, true) ~= nil
		or string.find(code, "Headless.mountEach", 1, true) ~= nil
end

local function listed(file: string): boolean
	return table.find(FILES, file) ~= nil
end

local function collect(text: string): { string }
	local found: { string } = {}
	for code in string.gmatch((string.gsub(text, "\r\n", "\n")), "```luau\n(.-)```") do
		if holds(code) then
			table.insert(found, code)
		end
	end
	return found
end

return table.freeze({ files = FILES, holds = holds, listed = listed, collect = collect })
