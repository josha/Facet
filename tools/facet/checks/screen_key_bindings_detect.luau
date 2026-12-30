--!strict
local Luau = require("../lib/luau")

export type Pin = { path: string, count: number, reason: string }

export type Hit = { rule: string, line: number, column: number, text: string }

export type Detection = { hits: { Hit }, sites: number, parsed: boolean }

export type Pattern = { rule: string, name: string, reason: string }

export type Totals = { snippets: number, fallbacks: number, fallbackLabels: { string } }

local FACET_SOURCES = { "src/ui", "src/init.luau" }
local SCREEN_SOURCES = { "examples" }
local TEACHING_DOCS = { "README.md", "docs/guide", "docs/reference", "docs/extending", "examples", "skills" }

local SERVICE = "ContextActionService"

local SERVICE_PATTERN: Pattern = {
	rule = "service",
	name = "ContextActionService",
	reason = "Facet controls bind keys only through native InputContext and InputAction",
}
local BIND_PATTERN: Pattern = {
	rule = "bind",
	name = "BindAction",
	reason = "ContextActionService binding is a second input system",
}
local INSTANCE_PATTERN: Pattern = {
	rule = "instance",
	name = "raw input Instance",
	reason = "Compose owns input Instances through the host constructors",
}
local POLLING_PATTERN: Pattern = {
	rule = "polling",
	name = "key polling",
	reason = "a screen polls the keyboard or gamepad itself",
}
local DEVICE_PATTERN: Pattern = {
	rule = "device",
	name = "key device test",
	reason = "a screen classifies raw key input itself",
}

local FACET_PATTERNS = { SERVICE_PATTERN, BIND_PATTERN, INSTANCE_PATTERN }
local PROBE_PATTERNS = { BIND_PATTERN, INSTANCE_PATTERN }
local SCREEN_PATTERNS = { SERVICE_PATTERN, BIND_PATTERN, INSTANCE_PATTERN, POLLING_PATTERN, DEVICE_PATTERN }

local KEY_READ_REASON = "a screen inspects raw key codes itself"

local READ_ONLY_PROBES: { [string]: string } = {
	["src/ui/gamepad_contention.luau"] = "Facet.gamepadContention reads the legacy player scripts' ContextActionService bindings and can unbind their jumpAction; it binds no key",
}

local PINS: { Pin } = {
	{
		path = "examples/facet-lab/src/game_hud_demo.luau",
		count = 2,
		reason = "the action slot recipe owns E and ButtonX bindings in its InputContext, enabled only with a ready cooldown, a charge and gameplay input not suspended",
	},
	{
		path = "examples/facet-lab/src/minimap_demo.luau",
		count = 2,
		reason = "the minimap recipe owns M and ButtonY bindings in its game InputContext, enabled only while the HUD is available and gameplay input is not suspended",
	},
	{
		path = "docs/reference/nodes/Tasks.shortcut.md",
		count = 2,
		reason = "the shortcut recipe teaches one Bag InputAction with a B and a ButtonY InputBinding in the game's own InputContext, the hotkey that a HUD Button shows with shortcutHint",
	},
	{
		path = "skills/use-facet/references/game-screens.md",
		count = 2,
		reason = "the quick wheel teaches one QuickChat InputAction with a Q and a ButtonY InputBinding in the game's own InputContext, the hotkey that opens its RadialMenu overlay",
	},
	{
		path = "examples/facet-lab/src/hint_pages.luau",
		count = 3,
		reason = "the ShortcutHint variant describes one native F2 InputBinding and the Button shortcutHint states describe a ButtonX and a B InputBinding, each on a detached InputAction; they do not capture screen input",
	},
	{
		path = "examples/gallery/examples/05_word_game.luau",
		count = 3,
		reason = "the word game declares letter, Submit and Backspace keys in its own sinking InputContext under ctx.inputTarget, the documented seam for game hotkeys",
	},
	{
		path = "examples/gallery/examples/06_tile_game.luau",
		count = 1,
		reason = "the crossword declares its letter keys in its own sinking InputContext under ctx.inputTarget",
	},
	{
		path = "examples/virtual_monitors/screens.luau",
		count = 1,
		reason = "Discover owns the Slash InputAction that its ShortcutHint describes and that focuses the search field, as docs/reference/api.md documents for the hint's action option",
	},
	{
		path = "examples/gallery/scenarios/shortcut_hint.luau",
		count = 3,
		reason = "the ShortcutHint recipe owns the InputAction that the hint describes, as docs/reference/api.md documents for its action option",
	},
	{
		path = "examples/gallery/client/screen.luau",
		count = 1,
		reason = "the Showcase chrome declares LB and backquote through one InputBinding factory in owned InputContexts; CollapsibleView owns cancellation",
	},
	{
		path = "examples/virtual_monitors/main.client.luau",
		count = 2,
		reason = "the View button switches presentation and Space flaps only in the active game; both use owned InputContexts at Facet.inputPriority.belowControls",
	},
	{
		path = "examples/gallery/scenarios/outpost_terminal.luau",
		count = 2,
		reason = "the world terminal declares LeaveConsole on Escape and ButtonB while engaged, in its own InputContext under ctx.inputTarget",
	},
}

local BIND_METHODS: { [string]: boolean } = {
	BindAction = true,
	BindCoreAction = true,
	BindActionAtPriority = true,
	BindCoreActionAtPriority = true,
}

local POLLING_METHODS: { [string]: boolean } = {
	IsKeyDown = true,
	GetKeysPressed = true,
	IsGamepadButtonDown = true,
	GetGamepadState = true,
}

local INPUT_CLASSES: { [string]: boolean } = { InputBinding = true, InputAction = true, InputContext = true }

local ENUM_ALIASES: { [string]: boolean } = { Enum = true, E = true }

local function wordByte(byte: number?): boolean
	if byte == nil then
		return false
	end
	return byte >= 0x80
		or byte == 0x5F
		or (byte >= 0x30 and byte <= 0x39)
		or (byte >= 0x41 and byte <= 0x5A)
		or (byte >= 0x61 and byte <= 0x7A)
end

local function closeLong(source: string, from: number, level: number): number
	local closer = "]" .. string.rep("=", level) .. "]"
	local found = string.find(source, closer, from, true)
	if found == nil then
		return #source + 1
	end
	return found + #closer
end

local function blankComments(source: string): string
	local parts: { string } = {}
	local length = #source
	local index = 1
	while index <= length do
		local char = string.sub(source, index, index)
		if char == "-" and string.sub(source, index, index + 1) == "--" then
			local level = string.match(source, "^%[(=*)%[", index + 2)
			local stop: number
			if level ~= nil then
				stop = closeLong(source, index + 2 + #level + 2, #level)
			else
				stop = string.find(source, "\n", index, true) or length + 1
			end
			local blanked = string.gsub(string.sub(source, index, stop - 1), "[^\n]", " ")
			table.insert(parts, blanked)
			index = stop
		elseif char == "[" then
			local level = string.match(source, "^%[(=*)%[", index)
			if level ~= nil then
				local stop = closeLong(source, index + #level + 2, #level)
				table.insert(parts, string.sub(source, index, stop - 1))
				index = stop
			else
				table.insert(parts, char)
				index += 1
			end
		elseif char == '"' or char == "'" or char == "`" then
			local cursor = index + 1
			while cursor <= length and string.sub(source, cursor, cursor) ~= char do
				local current = string.sub(source, cursor, cursor)
				if current == "\\" then
					cursor += 2
				elseif current == "\n" and char ~= "`" then
					break
				else
					cursor += 1
				end
			end
			local stop = math.min(cursor + 1, length + 1)
			table.insert(parts, string.sub(source, index, stop - 1))
			index = stop
		else
			table.insert(parts, char)
			index += 1
		end
	end
	return table.concat(parts)
end

local function lineStarts(code: string): { number }
	local starts = { 1 }
	local index = 1
	while true do
		local newline = string.find(code, "\n", index, true)
		if newline == nil then
			break
		end
		table.insert(starts, newline + 1)
		index = newline + 1
	end
	return starts
end

local function lineAt(starts: { number }, offset: number): number
	local low, high = 1, #starts
	while low < high do
		local middle = (low + high + 1) // 2
		if starts[middle] <= offset then
			low = middle
		else
			high = middle - 1
		end
	end
	return low
end

local function skipSpace(code: string, index: number): number
	return string.find(code, "[^%s]", index) or #code + 1
end

local function methodAt(code: string, colon: number, names: { [string]: boolean }): string?
	local start = skipSpace(code, colon + 1)
	local name = string.match(code, "^[%a_][%w_]*", start)
	if name == nil or not names[name] then
		return nil
	end
	local after = skipSpace(code, start + #name)
	if string.sub(code, after, after) ~= "(" then
		return nil
	end
	return string.sub(code, colon, after)
end

local function textDetection(code: string, screen: boolean): Detection
	local hits: { Hit } = {}
	local starts = lineStarts(code)
	local function add(rule: string, offset: number, text: string)
		table.insert(hits, { rule = rule, line = lineAt(starts, offset), column = offset, text = text })
	end
	local index = 1
	while true do
		local found = string.find(code, SERVICE, index, true)
		if found == nil then
			break
		end
		add("service", found, SERVICE)
		index = found + #SERVICE
	end
	index = 1
	while true do
		local colon = string.find(code, ":", index, true)
		if colon == nil then
			break
		end
		local bind = methodAt(code, colon, BIND_METHODS)
		if bind ~= nil then
			add("bind", colon, bind)
		end
		local polling = methodAt(code, colon, POLLING_METHODS)
		if polling ~= nil then
			add("polling", colon, polling)
		end
		index = colon + 1
	end
	index = 1
	while true do
		local found = string.find(code, "Instance.new(", index, true)
		if found == nil then
			break
		end
		local quote = skipSpace(code, found + 13)
		local opener = string.sub(code, quote, quote)
		if opener == '"' or opener == "'" or opener == "`" then
			local class = string.match(code, "^Input%a+", quote + 1)
			local closer = if class then string.sub(code, quote + 1 + #class, quote + 1 + #class) else ""
			if class ~= nil and INPUT_CLASSES[class] and (closer == '"' or closer == "'" or closer == "`") then
				add("instance", found, string.sub(code, found, quote + 1 + #class))
			end
		end
		index = found + 1
	end
	index = 1
	while true do
		local found = string.find(code, "UserInputType.", index, true)
		if found == nil then
			break
		end
		local member = found + 14
		local keyboard = string.sub(code, member, member + 7) == "Keyboard"
			and not wordByte(string.byte(code, member + 8))
		local gamepad = string.match(code, "^Gamepad[%w_\128-\255]*", member)
		if keyboard then
			add("device", found, "UserInputType.Keyboard")
		elseif gamepad ~= nil then
			add("device", found, "UserInputType." .. gamepad)
		end
		index = found + 1
	end
	local sites = 0
	index = 1
	while true do
		local found = string.find(code, "InputBinding", index, true)
		if found == nil then
			break
		end
		if not wordByte(string.byte(code, found - 1)) then
			local after = skipSpace(code, found + 12)
			local next = string.sub(code, after, after)
			if next == "(" or next == "{" then
				sites += 1
			end
		end
		index = found + 1
	end
	if screen then
		index = 1
		while true do
			local found = string.find(code, ".KeyCode", index, true)
			if found == nil then
				break
			end
			index = found + 1
			if wordByte(string.byte(code, found + 8)) then
				continue
			end
			local start = found
			while start > 1 and wordByte(string.byte(code, start - 1)) do
				start -= 1
			end
			local name = string.sub(code, start, found - 1)
			local before = string.sub(code, start - 1, start - 1)
			if
				name ~= ""
				and string.match(name, "^[%a_]") ~= nil
				and (start == 1 or before ~= ".")
				and not ENUM_ALIASES[name]
			then
				add("key", start, name .. ".KeyCode")
			end
		end
	end
	return { hits = hits, sites = sites, parsed = false }
end

local function plainName(expression: Luau.Node?): string?
	if expression == nil then
		return nil
	end
	local tag = Luau.tag(expression)
	if tag == "global" then
		return Luau.tokenText(expression, "name")
	elseif tag == "local" then
		return Luau.tokenText(expression, "token")
	end
	return nil
end

local function lastName(expression: Luau.Node?): string?
	if expression ~= nil and Luau.tag(expression) == "indexname" then
		return Luau.tokenText(expression, "index")
	end
	return plainName(expression)
end

local function astDetection(parsed: Luau.Parsed, screen: boolean): Detection
	local hits: { Hit } = {}
	local sites = 0
	local handled: { [Luau.Node]: boolean } = {}
	local function add(rule: string, node: Luau.Node, text: string)
		local location = Luau.location(node)
		table.insert(hits, { rule = rule, line = location.beginLine, column = location.beginColumn, text = text })
	end
	local function service(node: Luau.Node, text: string?)
		if text ~= nil and string.find(text, SERVICE, 1, true) ~= nil then
			add("service", node, SERVICE)
		end
	end
	Luau.walk(parsed.root, function(node)
		local kind, tag = Luau.kind(node), Luau.tag(node)
		if kind == "token" then
			if not handled[node] then
				service(node, Luau.text(node))
			end
			return true
		end
		if kind ~= "expr" then
			return true
		end
		if tag == "string" then
			local value = Luau.child(node, "value")
			if value ~= nil then
				handled[value] = true
			end
			service(node, Luau.stringValue(node))
		elseif tag == "interpolatedstring" then
			for _, piece in Luau.items(node, "strings") do
				handled[piece] = true
				service(piece, Luau.text(piece))
			end
		elseif tag == "call" then
			local func = Luau.child(node, "func")
			local arguments = Luau.items(node, "arguments")
			if node.self == true and func ~= nil and Luau.tag(func) == "indexname" then
				local method = Luau.tokenText(func, "index") or ""
				if BIND_METHODS[method] then
					add("bind", node, ":" .. method .. "(")
				elseif POLLING_METHODS[method] then
					add("polling", node, ":" .. method .. "(")
				end
			end
			local callee = Luau.dotted(func) or ""
			if callee == "Instance.new" or string.sub(callee, -13) == ".Instance.new" then
				local first = arguments[1]
				local class: string? = if first ~= nil then Luau.stringValue(first) else nil
				if class ~= nil and INPUT_CLASSES[class] then
					add("instance", node, ('Instance.new("%s")'):format(class))
				end
			end
			if lastName(func) == "InputBinding" then
				local first = arguments[1]
				if Luau.child(node, "openParens") ~= nil or (first ~= nil and Luau.tag(first) == "table") then
					sites += 1
				end
			end
		elseif tag == "indexname" then
			local index = Luau.tokenText(node, "index") or ""
			local accessor = Luau.tokenText(node, "accessor")
			local base = Luau.child(node, "expression")
			if
				accessor == "."
				and (index == "Keyboard" or string.sub(index, 1, 7) == "Gamepad")
				and lastName(base) == "UserInputType"
			then
				add("device", node, "UserInputType." .. index)
			end
			if screen and accessor == "." and index == "KeyCode" then
				local name = plainName(base)
				if name ~= nil and not ENUM_ALIASES[name] then
					add("key", node, name .. ".KeyCode")
				end
			end
		end
		return true
	end)
	return { hits = hits, sites = sites, parsed = true }
end

local function detect(source: string, screen: boolean, text: boolean?): Detection
	if not text then
		local parsed = Luau.parse(source)
		if parsed ~= nil then
			return astDetection(parsed, screen)
		end
	end
	return textDetection(blankComments(source), screen)
end

return {
	FACET_PATTERNS = FACET_PATTERNS,
	FACET_SOURCES = FACET_SOURCES,
	KEY_READ_REASON = KEY_READ_REASON,
	PINS = PINS,
	PROBE_PATTERNS = PROBE_PATTERNS,
	READ_ONLY_PROBES = READ_ONLY_PROBES,
	SCREEN_PATTERNS = SCREEN_PATTERNS,
	SCREEN_SOURCES = SCREEN_SOURCES,
	TEACHING_DOCS = TEACHING_DOCS,
	blankComments = blankComments,
	detect = detect,
}
