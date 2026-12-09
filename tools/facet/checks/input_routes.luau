--!strict
local Verify = require("@verify/src/core")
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

local function register(harness: Verify.Harness, prefix: string)
	harness:case(prefix .. "every UserInputService-only member fails on any receiver", function(test)
		local files: { [string]: string } = {}
		for index, member in ONLY do
			files[("src/ui/only_%d.luau"):format(index)] = ("local value = thing.%s\n"):format(member)
		end
		Rule.within(test, files, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(#ONLY)
			for index, member in ONLY do
				Verify.expect(Rule.contains(findings, ("src/ui/only_%d.luau:1: %s"):format(index, member))):toBe(true)
			end
		end)
	end)
	harness:case(prefix .. "calls, connect strings and indexing of the only members fail", function(test)
		Rule.within(test, {
			["src/ui/calls.luau"] = 'local down = keys:IsKeyDown(code)\nconnect(service, "TouchStarted", handler)\nlocal at = service["GetMouseLocation"](service)\n',
		}, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(3)
			Verify.expect(Rule.contains(findings, "src/ui/calls.luau:1: IsKeyDown")):toBe(true)
			Verify.expect(Rule.contains(findings, "src/ui/calls.luau:2: TouchStarted")):toBe(true)
			Verify.expect(Rule.contains(findings, "src/ui/calls.luau:3: GetMouseLocation")):toBe(true)
		end)
	end)
	harness:case(prefix .. "a direct connect on the service fails", function(test)
		Rule.within(test, {
			["src/ui/direct.luau"] = 'local UserInputService = game:GetService("UserInputService")\nUserInputService.InputBegan:Connect(handler)\nUserInputService.TouchEnded:Connect(handler)\n',
			["src/ui/configured.luau"] = "ctx.config.userInputService.InputChanged:Connect(handler)\n",
		}, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(3)
			Verify.expect(Rule.contains(findings, "src/ui/direct.luau:2: InputBegan")):toBe(true)
			Verify.expect(Rule.contains(findings, "src/ui/direct.luau:3: TouchEnded")):toBe(true)
			Verify.expect(Rule.contains(findings, "src/ui/configured.luau:1: InputChanged")):toBe(true)
		end)
	end)
	harness:case(prefix .. "a connect on a local alias of the configured service fails", function(test)
		Rule.within(test, {
			["src/ui/alias.luau"] = 'local input = ctx.config.userInputService\nruntime.connect(input, "InputBegan", handler)\n',
			["src/ui/wrapped.luau"] = 'local input = ctx.config.userInputService\nctx.runtime.connect(\n\tinput,\n\t"InputEnded",\n\thandler\n)\n',
		}, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(2)
			Verify.expect(Rule.contains(findings, "src/ui/alias.luau:2: InputBegan")):toBe(true)
			Verify.expect(Rule.contains(findings, "src/ui/wrapped.luau:4: InputEnded")):toBe(true)
		end)
	end)
	harness:case(prefix .. "a service resolved by name fails", function(test)
		Rule.within(test, {
			["src/ui/named.luau"] = 'surfaces.service("UserInputService").InputEnded:Connect(handler)\n',
			["src/ui/got.luau"] = 'game:GetService("UserInputService").InputBegan:Once(handler)\n',
			["src/ui/table.luau"] = "services.UserInputService.TouchLongPress:Connect(handler)\n",
		}, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(3)
			Verify.expect(Rule.contains(findings, "src/ui/named.luau:1: InputEnded")):toBe(true)
			Verify.expect(Rule.contains(findings, "src/ui/got.luau:1: InputBegan")):toBe(true)
			Verify.expect(Rule.contains(findings, "src/ui/table.luau:1: TouchLongPress")):toBe(true)
		end)
	end)
	harness:case(prefix .. "a parameter typed UserInputService fails", function(test)
		Rule.within(test, {
			["src/ui/typed.luau"] = "local function bind(service: UserInputService)\n\treturn service.InputChanged:Connect(handler)\nend\n",
		}, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(1)
			Verify.expect(Rule.contains(findings, "src/ui/typed.luau:2: InputChanged")):toBe(true)
		end)
	end)
	harness:case(prefix .. "an alias of an alias fails", function(test)
		Rule.within(test, {
			["src/ui/chain.luau"] = 'local input = ctx.config.userInputService\nlocal keys = input\nconnect(keys, "InputBegan", handler)\n',
		}, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(1)
			Verify.expect(Rule.contains(findings, "src/ui/chain.luau:3: InputBegan")):toBe(true)
			Verify.expect(Rule.contains(findings, "alias")):toBe(true)
		end)
	end)
	harness:case(prefix .. "an or expression with an alias fails", function(test)
		Rule.within(test, {
			["src/ui/either.luau"] = 'local inputService: UserInputService? = nil\nconnect(inputService or panel, "InputChanged", handler)\n',
		}, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(1)
			Verify.expect(Rule.contains(findings, "src/ui/either.luau:2: InputChanged")):toBe(true)
		end)
	end)
	harness:case(prefix .. "a ContextActionService binding fails", function(test)
		Rule.within(test, {
			["src/ui/context.luau"] = 'local service = game:GetService("ContextActionService")\nservice:BindAction("Jump", handler, false, key)\nservice:BindActionAtPriority("Menu", handler, false, 3000, key)\n',
		}, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(2)
			Verify.expect(Rule.contains(findings, "src/ui/context.luau:2: BindAction ")):toBe(true)
			Verify.expect(Rule.contains(findings, "src/ui/context.luau:3: BindActionAtPriority")):toBe(true)
		end)
	end)
	harness:case(prefix .. "an allow-listed file fails one use over its count and names the measurement", function(test)
		Rule.within(test, {
			["src/ui/reserved_keys.luau"] = 'local input = ctx.config.userInputService\nconnect(input, "InputBegan", a)\nconnect(input, "InputEnded", b)\n',
			["src/ui/selection_keys.luau"] = 'local input = ctx.config.userInputService\nconnect(input, "InputBegan", a)\nconnect(input, "InputBegan", b)\nconnect(input, "InputChanged", c)\nconnect(input, "InputEnded", d)\nconnect(input, "TouchTap", e)\nlocal down = input:IsKeyDown(k)\nlocal pad = input:IsGamepadButtonDown(p, k)\nlocal state = input:GetGamepadState(p)\nlocal again = input:GetGamepadState(p)\n',
		}, function(context)
			local findings = check(context)
			Verify.expect(Rule.contains(findings, "src/ui/reserved_keys.luau")):toBe(false)
			Verify.expect(
				Rule.contains(findings, "src/ui/selection_keys.luau:3: InputBegan is used more than the 1 allowed")
			)
				:toBe(true)
			Verify.expect(
				Rule.contains(
					findings,
					"src/ui/selection_keys.luau:10: GetGamepadState is used more than the 1 allowed"
				)
			)
				:toBe(true)
			Verify.expect(Rule.contains(findings, "native navigation takes arrows")):toBe(true)
			Verify.expect(Rule.contains(findings, "src/ui/selection_keys.luau:6: TouchTap")):toBe(true)
			Verify.expect(#findings):toBe(3)
		end)
	end)
	harness:case(prefix .. "an allow-listed file that uses fewer than its count fails", function(test)
		Rule.within(test, {
			["src/ui/reserved_keys.luau"] = 'local input = ctx.config.userInputService\nconnect(input, "InputBegan", a)\n',
		}, function(context)
			local findings = check(context)
			Verify.expect(#findings):toBe(1)
			Verify.expect(
				Rule.contains(findings, "src/ui/reserved_keys.luau: InputEnded is allowed 1 times but used 0")
			)
				:toBe(true)
		end)
	end)
	harness:case(prefix .. "GuiObject and BasePart receivers of the shared members pass", function(test)
		Rule.within(test, {
			["src/ui/gui.luau"] = 'connect(root, "InputBegan", handler)\nbutton.TouchLongPress:Connect(handler)\nroot.InputEnded:Wait()\nconnect(\n\tpanel,\n\t"TouchTap",\n\thandler\n)\npart.TouchEnded:Connect(handler)\n',
			["src/ui/declared.luau"] = "type Part = {\n\tread TouchEnded: ((BasePart) -> ())?,\n\tread TouchStarted: (() -> ())?,\n}\n",
		}, function(context)
			Verify.expect(check(context)):toEqual({})
		end)
	end)
	harness:case(prefix .. "service state, focus, keyboard and presence reads pass", function(test)
		Rule.within(test, {
			["src/ui/other.luau"] = table.concat({
				"local input = ctx.config.userInputService",
				"if input == nil or not ctx.config.userInputService then return end",
				"local box = input:GetFocusedTextBox()",
				"local last = input:GetLastInputType()",
				"local preferred = input.PreferredInput",
				"local touch = input.TouchEnabled and input.MouseEnabled",
				"local name = input:GetStringForKeyCode(code)",
				"local pads = input:GetNavigationGamepads()",
				"connect(input.WindowFocusReleased, handler)",
				"input.WindowFocused:Connect(handler)",
				'connect(input, "TextBoxFocused", handler)',
				"input.TextBoxFocusReleased:Connect(handler)",
				"input.GamepadConnected:Connect(handler)",
				"input.GamepadDisconnected:Connect(handler)",
				'input:GetPropertyChangedSignal("OnScreenKeyboardVisible"):Connect(handler)',
				"local size = input.OnScreenKeyboardSize",
				"local supported = input.IsKeyDown ~= nil and input.GetGamepadState == nil",
				"if input.GetMouseButtonsPressed then return end",
				"local polled = input.IsGamepadButtonDown and true",
				"",
			}, "\n"),
			["src/ui/contention.luau"] = 'local actions = game:GetService("ContextActionService")\nlocal bound = actions:GetAllBoundActionInfo()\nactions:UnbindAction("jumpAction")\nlocal text = "A BindActionAtPriority claim is not a route"\n',
		}, function(context)
			Verify.expect(check(context)):toEqual({})
		end)
	end)
	harness:case(prefix .. "vendor, tests, examples and tools pass", function(test)
		Rule.within(test, {
			["src/vendor/compose/host.luau"] = "local down = service:IsKeyDown(key)\n",
			["tests/probe.luau"] = "local down = service:IsKeyDown(key)\n",
			["examples/game.luau"] = 'game:GetService("UserInputService").InputBegan:Connect(handler)\n',
			["tools/driver.luau"] = 'game:GetService("UserInputService").InputBegan:Connect(handler)\n',
			["src/ui/clean.luau"] = "return {}\n",
		}, function(context)
			Verify.expect(check(context)):toEqual({})
		end)
	end)
	harness:case(prefix .. "the repository has no findings and every fallback file exists", function(test)
		local context = Rule.context(".")
		local findings = check(context)
		Verify.expect(if #findings == 0 then nil else table.concat(findings, "\n")):toBeNil()
		for path in FALLBACKS do
			Verify.expect(Files.isFile(context.path(path))):toBe(true)
		end
	end)
end

local rule: Rule.Rule = {
	name = "input-routes",
	summary = "Facet takes input through InputActions or control events; UserInputService input members appear only in measured fallbacks.",
	check = check,
	register = register,
}

return rule
