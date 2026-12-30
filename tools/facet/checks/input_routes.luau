--!strict
local Verify = require("@verify/src/core")
local Files = require("../lib/files")
local Rule = require("../lib/rule")
local Scan = require("./input_routes_scan")

local FALLBACKS = Scan.FALLBACKS
local ONLY = Scan.ONLY
local check = Scan.check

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
