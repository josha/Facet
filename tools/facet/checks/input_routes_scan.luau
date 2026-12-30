--!strict
local Files = require("../lib/files")
local Rule = require("../lib/rule")

type Fallback = { members: { [string]: number }, measured: string }

local FALLBACKS: { [string]: Fallback } = {
	["src/ui/reserved_keys.luau"] = {
		members = { InputBegan = 1, InputEnded = 1 },
		measured = "Escape never reaches an InputAction (the Roblox menu takes it and no sink stops it); Tab reaches one only with the PlayerList CoreGui off (Studio 0.749, 2026-12-07)",
	},
	["src/ui/selection_keys.luau"] = {
		members = {
			InputBegan = 1,
			InputEnded = 1,
			InputChanged = 1,
			IsKeyDown = 1,
			IsGamepadButtonDown = 1,
			GetGamepadState = 1,
		},
		measured = "with a GuiObject selected, native navigation takes arrows, Return, W/A/S/D, D-pad, stick, ButtonA and ButtonR2 before IAS and no sink stops it; when SelectedObject changes only the live key and stick state is already right (Studio 0.749, 2026-12-07)",
	},
	["src/ui/outside_press.luau"] = {
		members = { InputBegan = 1, InputEnded = 1, InputChanged = 1, GetMouseButtonsPressed = 1 },
		measured = "a press or touch that begins on an Active GuiObject, a button or a TextBox never reaches IAS; IAS gives the wheel only as delta over frame time, so its amount (Position.Z) is lost; FacetPointer is inert in a plugin host, so a followed mouse press moves on InputChanged there (Studio 0.749, 2026-12-07 and 2026-12-08)",
	},
	["src/ui/multi_touch.luau"] = {
		members = {
			InputBegan = 1,
			InputChanged = 1,
			InputEnded = 2,
			TouchStarted = 1,
			TouchEnded = 1,
			TouchLongPress = 1,
			TouchPan = 1,
			TouchPinch = 1,
		},
		measured = "a touch that begins in a ScrollingFrame or on an Active GuiObject never reaches IAS; a second finger drops every Touch position and Bool action; IAS gives TouchPinch only as a rate, without centre or ratio; GuiObject.TouchLongPress fires only on Active objects (Studio 0.749, 2026-12-07)",
	},
	["src/ui/preferred_input.luau"] = {
		members = { GetKeysPressed = 1, GetMouseButtonsPressed = 1, InputBegan = 1, InputChanged = 1 },
		measured = "not a control's input route: it holds back a PreferredInput change to KeyboardAndMouse while only modifiers are down, and IAS cannot see a mouse button that is held over a control (owner decision)",
	},
}

local ONLY: { string } = {
	"IsKeyDown",
	"IsGamepadButtonDown",
	"IsMouseButtonPressed",
	"GetMouseButtonsPressed",
	"GetKeysPressed",
	"GetGamepadState",
	"GetMouseLocation",
	"GetMouseDelta",
	"TouchStarted",
	"TouchMoved",
	"TouchDrag",
	"TouchTapInWorld",
	"PointerAction",
	"JumpRequest",
	"BindAction",
	"BindActionAtPriority",
	"BindActivate",
	"BindActionToInputTypes",
}

local SHARED: { string } = {
	"InputBegan",
	"InputChanged",
	"InputEnded",
	"TouchEnded",
	"TouchLongPress",
	"TouchPan",
	"TouchPinch",
	"TouchRotate",
	"TouchSwipe",
	"TouchTap",
}

local TOKENS: { string } = { "userInputService", "UserInputService" }
local WORD = "[%a_][%w_]*"
local PRESENCE: { string } = { "^%s*[~=]=%s*nil%f[^%w_]", "^%s+then%f[^%w_]", "^%s+and%f[^%w_]" }

type Hit = { line: number, member: string, alias: string? }

local function isShared(member: string): boolean
	return table.find(SHARED, member) ~= nil
end

local function isOnly(member: string): boolean
	return table.find(ONLY, member) ~= nil
end

local function hasToken(text: string): boolean
	for _, token in TOKENS do
		if string.find(text, token, 1, true) ~= nil then
			return true
		end
	end
	return false
end

local function aliasIn(text: string, aliases: { [string]: boolean }): string?
	local from = 1
	while true do
		local start, finish = string.find(text, WORD, from)
		if start == nil or finish == nil then
			return nil
		end
		local name = string.sub(text, start, finish)
		local before = string.sub(text, start - 1, start - 1)
		if aliases[name] and before ~= "." and before ~= ":" then
			return name
		end
		from = finish + 1
	end
end

local function receiver(text: string, aliases: { [string]: boolean }): (boolean, string?)
	if hasToken(text) then
		return true, nil
	end
	local alias = aliasIn(text, aliases)
	return alias ~= nil, alias
end

local function initializer(text: string, aliases: { [string]: boolean }): boolean
	local trimmed = string.gsub(text, "^%s*(.-)%s*$", "%1")
	if hasToken(trimmed) then
		return string.find(trimmed, "InputService%s*:") == nil and string.find(trimmed, "inputService%s*:") == nil
	end
	local rest = " " .. trimmed .. " "
	for term in string.gmatch(rest, "%s(" .. WORD .. ")%s") do
		if aliases[term] then
			return true
		end
	end
	return false
end

local function collectAliases(lines: { string }): { [string]: boolean }
	local aliases: { [string]: boolean } = {}
	for _, text in lines do
		for name in string.gmatch(text, "(" .. WORD .. ")%s*:%s*UserInputService%f[^%w_]") do
			aliases[name] = true
		end
	end
	local changed = true
	while changed do
		changed = false
		for _, text in lines do
			local name, value = string.match(text, "^%s*local%s+(" .. WORD .. ")[^=]*=%s*([^=].*)$")
			if name == nil then
				name, value = string.match(text, "^%s*(" .. WORD .. ")%s*=%s*([^=].*)$")
			end
			if name ~= nil and value ~= nil and not aliases[name] and initializer(value, aliases) then
				aliases[name] = true
				changed = true
			end
		end
	end
	return aliases
end

local function lineAt(source: string, position: number): number
	local _, count = string.gsub(string.sub(source, 1, position - 1), "\n", "")
	return count + 1
end

local function presence(rest: string): boolean
	for _, pattern in PRESENCE do
		if string.find(rest, pattern) ~= nil then
			return true
		end
	end
	return false
end

local function scanOnly(text: string, number: number, hits: { Hit })
	for _, member in ONLY do
		local from = 1
		while true do
			local start, finish, access = string.find(text, "([%.:])%s*" .. member .. "%f[^%w_]", from)
			if start == nil or finish == nil then
				break
			end
			if not (access == "." and presence(string.sub(text, finish + 1))) then
				table.insert(hits, { line = number, member = member })
			end
			from = finish + 1
		end
		for _ in string.gmatch(text, "%[%s*[\"']" .. member .. "[\"']%s*%]") do
			table.insert(hits, { line = number, member = member })
		end
	end
end

local function scanShared(text: string, number: number, aliases: { [string]: boolean }, hits: { Hit })
	for _, member in SHARED do
		local from = 1
		while true do
			local start, finish, expression, verb =
				string.find(text, "([%w_%.:%(%)\"'%[%]]+)%." .. member .. "%s*:%s*(%u%l+)%(", from)
			if start == nil or finish == nil then
				break
			end
			if verb == "Connect" or verb == "Once" or verb == "Wait" then
				local isUis, alias = receiver(expression, aliases)
				if isUis then
					table.insert(hits, { line = number, member = member, alias = alias })
				end
			end
			from = finish + 1
		end
		for expression in string.gmatch(text, "([%w_%.:%(%)\"'%[%]]+):" .. member .. "%(") do
			local isUis, alias = receiver(expression, aliases)
			if isUis then
				table.insert(hits, { line = number, member = member, alias = alias })
			end
		end
	end
end

local function scan(source: string): { Hit }
	local hits: { Hit } = {}
	local lines = string.split(source, "\n")
	local aliases = collectAliases(lines)

	for number, text in lines do
		scanOnly(text, number, hits)
		scanShared(text, number, aliases, hits)
	end

	local from = 1
	while true do
		local start, finish, target, member =
			string.find(source, "connect%(%s*([^,]-)%s*,%s*[\"'](" .. WORD .. ")[\"']", from)
		if start == nil or finish == nil then
			break
		end
		local line = lineAt(source, finish - #member)
		if isOnly(member) then
			table.insert(hits, { line = line, member = member })
		elseif isShared(member) then
			local isUis, alias = receiver(target, aliases)
			if isUis then
				table.insert(hits, { line = line, member = member, alias = alias })
			end
		end
		from = finish + 1
	end

	table.sort(hits, function(a: Hit, b: Hit): boolean
		if a.line ~= b.line then
			return a.line < b.line
		end
		return a.member < b.member
	end)
	return hits
end

local function check(context: Rule.Context): { string }
	local findings: { string } = {}
	for _, relative in Files.walk(context.path("src")) do
		local path = "src/" .. relative
		if Files.vendored(path) or Files.extension(path) ~= ".luau" then
			continue
		end
		local fallback = FALLBACKS[path]
		local used: { [string]: number } = {}
		for _, hit in scan(Files.read(context.path(path))) do
			local allowed = if fallback ~= nil then fallback.members[hit.member] else nil
			used[hit.member] = (used[hit.member] or 0) + 1
			local advice = if hit.alias ~= nil
				then (" (receiver %s is a UserInputService alias in this file; a GuiObject must not reuse that name, rename it)"):format(
					hit.alias
				)
				else ""
			if allowed == nil then
				table.insert(
					findings,
					("%s:%d: %s is a UserInputService or ContextActionService input route; use an InputAction, a control event or a shared fallback module, or measure the gap in Studio and add a fallback to FALLBACKS in tools/facet/checks/input_routes.luau%s"):format(
						path,
						hit.line,
						hit.member,
						advice
					)
				)
			elseif used[hit.member] > allowed then
				table.insert(
					findings,
					("%s:%d: %s is used more than the %d allowed here; the fallback is: %s%s"):format(
						path,
						hit.line,
						hit.member,
						allowed,
						if fallback ~= nil then fallback.measured else "",
						advice
					)
				)
			end
		end
		if fallback ~= nil then
			local names: { string } = {}
			for member in fallback.members do
				table.insert(names, member)
			end
			table.sort(names)
			for _, member in names do
				local count = used[member] or 0
				if count < fallback.members[member] then
					table.insert(
						findings,
						("%s: %s is allowed %d times but used %d; lower its count in FALLBACKS in tools/facet/checks/input_routes.luau"):format(
							path,
							member,
							fallback.members[member],
							count
						)
					)
				end
			end
		end
	end
	return findings
end

return { FALLBACKS = FALLBACKS, ONLY = ONLY, check = check }
