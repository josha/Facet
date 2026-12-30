--!strict

local CONTROL_TYPES = "src/ui/control_types.luau"
local FACET_INIT = "src/init.luau"

local SCANNED_ROOTS = { "examples/", "bench/", "tests/", "docs/" }

local EXCLUDED_TREES = { "artifacts/", "docs/superpowers/", "docs/plans/", ".superpowers/" }

type AllowEntry = { path: string, pattern: string, plain: boolean, reason: string }

local ALLOWLIST: { AllowEntry } = {
	{
		path = "tests/native_public_surface.verify.luau",
		pattern = "toBeNil()",
		plain = true,
		reason = "the public-surface spec asserts that each removed name is nil",
	},
	{
		path = "tests/native_registration.verify.luau",
		pattern = "%f[%w_]UI%.ProofControl%f[^%w_]",
		plain = false,
		reason = "the registration spec generates ProofControl into an edited copy of src/ui/init.luau and proves the new constructor is exported",
	},
	{
		path = "tests/scenario_require_paths.verify.luau",
		pattern = 'GetService("ReplicatedStorage").Facet.tokens.chrome_slots',
		plain = true,
		reason = "a planted require line for the require-path checker names an Instance path under ReplicatedStorage, not the Facet table",
	},
}

local APP_MEMBERS: { [string]: boolean } = {
	controls = true,
	presentModal = true,
	installTheme = true,
	environment = true,
	core = true,
	present = true,
}

local SCAFFOLDING: { [string]: boolean } = {
	newPresenter = true,
	newActionSystem = true,
	newFocusGraph = true,
	newCore = true,
	createHost = true,
}

export type Surface = { controls: { [string]: boolean }, members: { [string]: boolean } }

export type Hit = { position: number, message: string }

local function isWord(byte: number?): boolean
	if byte == nil then
		return false
	end
	return (byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte == 95
end

local function isIdentifierStart(byte: number?): boolean
	return byte ~= nil and isWord(byte) and not (byte >= 48 and byte <= 57)
end

local function isUpper(byte: number?): boolean
	return byte ~= nil and byte >= 65 and byte <= 90
end

local function isSpace(byte: number?): boolean
	return byte ~= nil and (byte == 32 or (byte >= 9 and byte <= 13))
end

local function wordEnd(text: string, start: number): number
	local finish = start
	while isWord(string.byte(text, finish)) do
		finish += 1
	end
	return finish
end

local function skipSpaces(text: string, position: number): number
	local cursor = position
	while isSpace(string.byte(text, cursor)) do
		cursor += 1
	end
	return cursor
end

local function identifierAt(text: string, position: number): (string?, number)
	if not isIdentifierStart(string.byte(text, position)) then
		return nil, position
	end
	local finish = wordEnd(text, position)
	return string.sub(text, position, finish - 1), finish
end

local DOUBLE_QUOTE = string.byte('"')
local DOT = string.byte(".")

local function uiHits(code: string, controls: { [string]: boolean }, hits: { Hit })
	local cursor = 1
	while cursor <= #code do
		local before = string.byte(code, cursor - 1)
		if
			not isIdentifierStart(string.byte(code, cursor))
			or isWord(before)
			or before == DOT
			or before == DOUBLE_QUOTE
		then
			cursor += 1
			continue
		end
		local finish = wordEnd(code, cursor)
		local member: string? = nil
		local matchEnd = cursor
		if string.sub(code, finish, finish + 3) == ".UI." then
			member, matchEnd = identifierAt(code, finish + 4)
		end
		if member == nil and string.sub(code, cursor, cursor + 2) == "UI." then
			member, matchEnd = identifierAt(code, cursor + 3)
		end
		if type(member) == "string" then
			if not controls[member] then
				table.insert(hits, {
					position = cursor,
					message = ("`UI.%s` is not a constructor on Facet.controls(runtime)"):format(member),
				})
			end
			cursor = matchEnd
		else
			cursor = finish
		end
	end
end

local function facetHits(code: string, members: { [string]: boolean }, hits: { Hit })
	local cursor = 1
	while true do
		local start = string.find(code, "Facet.", cursor, true)
		if start == nil then
			return
		end
		local before = string.byte(code, start - 1)
		local member, finish = identifierAt(code, start + 6)
		if member ~= nil and not isWord(before) and before ~= DOUBLE_QUOTE then
			if not members[member] then
				table.insert(hits, {
					position = start,
					message = ("`Facet.%s` is not exported by %s"):format(member, FACET_INIT),
				})
			end
			cursor = finish
		else
			cursor = start + 1
		end
	end
end

local function appHits(code: string, hits: { Hit })
	local cursor = 1
	while true do
		local start = string.find(code, "app.", cursor, true)
		if start == nil then
			return
		end
		local before = string.byte(code, start - 1)
		local finish = wordEnd(code, start + 4)
		local member = string.sub(code, start + 4, finish - 1)
		if not isWord(before) and before ~= DOT and APP_MEMBERS[member] then
			table.insert(hits, {
				position = start,
				message = ("`app.%s` belongs to the removed Facet application object"):format(member),
			})
			cursor = finish
		else
			cursor = start + 1
		end
	end
end

local function eachMatch(code: string, pattern: string, visit: (start: number, finish: number) -> ())
	local cursor = 1
	while true do
		local start, finish = string.find(code, pattern, cursor)
		if start == nil or finish == nil then
			return
		end
		visit(start, finish)
		cursor = math.max(finish, start) + 1
	end
end

local function scaffoldHits(code: string, hits: { Hit })
	eachMatch(code, "[%a_][%w_]*", function(start, finish)
		local name = string.sub(code, start, finish)
		if not SCAFFOLDING[name] or isWord(string.byte(code, start - 1)) then
			return
		end
		local after = skipSpaces(code, finish + 1)
		if string.sub(code, after, after) ~= "(" then
			return
		end
		if name == "createHost" and string.sub(code, math.max(1, start - 7), start - 1) == "Roblox." then
			return
		end
		table.insert(hits, { position = start, message = ("`%s(` is removed Facet scaffolding"):format(name) })
	end)
end

local function flatBuilderAt(code: string, start: number, runEnd: number): (Hit?, number)
	for dot = runEnd - 1, start + 1, -1 do
		if string.sub(code, dot, dot + 3) ~= ".new" or not isUpper(string.byte(code, dot + 4)) then
			continue
		end
		local base = string.sub(code, start, dot - 1)
		local nameEnd = wordEnd(code, dot + 4)
		local position = skipSpaces(code, nameEnd)
		if string.sub(code, position, position) ~= "(" then
			continue
		end
		position = skipSpaces(code, position + 1)
		if string.sub(code, position, position + #base - 1) ~= base then
			continue
		end
		position = skipSpaces(code, position + #base)
		if string.sub(code, position, position) ~= "," then
			continue
		end
		local name = string.sub(code, dot + 4, nameEnd - 1)
		return {
			position = start,
			message = ("flat builder `%s.new%s(%s, ...)` was removed"):format(base, name, base),
		},
			position + 1
	end
	return nil, start + 1
end

local function flatBuilderHits(code: string, hits: { Hit })
	local cursor = 1
	eachMatch(code, "[%w_.]+", function(runStart, runFinish)
		if string.find(string.sub(code, runStart, runFinish), "%.new%u") == nil then
			return
		end
		local runEnd = runFinish + 1
		local start = math.max(runStart, cursor)
		while start < runEnd do
			if not isIdentifierStart(string.byte(code, start)) then
				start += 1
				continue
			end
			local hit, nextCursor = flatBuilderAt(code, start, runEnd)
			if hit ~= nil then
				table.insert(hits, hit)
				cursor = nextCursor
				break
			end
			start += 1
		end
	end)
end

local function colonHits(code: string, hits: { Hit })
	eachMatch(code, ":new%u[%w_]*", function(start, finish)
		local after = skipSpaces(code, finish + 1)
		if string.sub(code, after, after) == "(" then
			table.insert(hits, { position = start, message = "colon builder `:new<Name>(` was removed" })
		end
	end)
end

return {
	ALLOWLIST = ALLOWLIST,
	CONTROL_TYPES = CONTROL_TYPES,
	EXCLUDED_TREES = EXCLUDED_TREES,
	FACET_INIT = FACET_INIT,
	SCANNED_ROOTS = SCANNED_ROOTS,
	appHits = appHits,
	colonHits = colonHits,
	facetHits = facetHits,
	flatBuilderHits = flatBuilderHits,
	scaffoldHits = scaffoldHits,
	uiHits = uiHits,
}
