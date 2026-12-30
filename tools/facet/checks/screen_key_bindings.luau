--!strict
local Verify = require("@verify/src/core")
local Cli = require("../lib/cli")
local Luau = require("../lib/luau")
local Rule = require("../lib/rule")
local Selftest = require("../lib/selftest")
local Detect = require("./screen_key_bindings_detect")
local Scan = require("./screen_key_bindings_scan")
type Pin = Detect.Pin
type Totals = Detect.Totals

local SCREEN_PATTERNS = Detect.SCREEN_PATTERNS
local PINS = Detect.PINS
local blankComments = Detect.blankComments
local detect = Detect.detect
local offences = Scan.offences
local scan = Scan.scan
local check = Scan.check
local serviceSeen = Scan.serviceSeen

local function red(source: string, text: boolean?): boolean
	return #offences("case", detect(source, true, text), SCREEN_PATTERNS, true) > 0
end

type Expectation = { name: string, source: string, expected: boolean }

type SiteExpectation = { name: string, source: string, expected: number }

local LEXER_CASES: { Expectation } = {
	{ name = "a line comment is stripped", source = "x = 1 -- ContextActionService\n", expected = false },
	{
		name = "a block comment is stripped",
		source = "--[[\n\tContextActionService priority\n]]\n",
		expected = false,
	},
	{ name = "a level-2 long comment is stripped", source = "--[==[\nContextActionService\n]==]\n", expected = false },
	{
		name = "a level-1 close does not close a level-2 comment",
		source = "--[==[\n]]\nContextActionService\n]==]\n",
		expected = false,
	},
	{
		name = "an unterminated block comment blanks to the end",
		source = "--[[\nContextActionService\n",
		expected = false,
	},
	{
		name = "an inline block comment is stripped",
		source = "a --[[ ContextActionService ]] b = 1\n",
		expected = false,
	},
	{
		name = "a service name in a string is seen",
		source = 'local s = game:GetService("ContextActionService")\n',
		expected = true,
	},
	{
		name = "code after a block comment is seen",
		source = "--[[ prose ]]\nlocal u = ContextActionService\n",
		expected = true,
	},
	{
		name = "code before a trailing comment is seen",
		source = "local u = ContextActionService -- why\n",
		expected = true,
	},
	{
		name = "a dash pair inside a string does not open a comment",
		source = 'local d = "--" .. ContextActionService\n',
		expected = true,
	},
	{ name = "long comments do not nest", source = "--[[ [[ ]] ContextActionService ]]\n", expected = true },
	{ name = "long string contents stay visible", source = "local s = [[ContextActionService]]\n", expected = true },
	{
		name = "an escaped quote does not end the string",
		source = 'local s = "a\\"-- " .. ContextActionService\n',
		expected = true,
	},
	{
		name = "an interpolated string does not swallow the line",
		source = "local s = `a{b}` .. ContextActionService\n",
		expected = true,
	},
}

local RULE_CASES: { Expectation } = {
	{ name = "a key comparison is red", source = "if input.KeyCode == Enum.KeyCode.Q then end\n", expected = true },
	{
		name = "a reversed key comparison is red",
		source = "if Enum.KeyCode.Q == event.KeyCode then end\n",
		expected = true,
	},
	{ name = "a key table lookup is red", source = "local f = handlers[input.KeyCode]\n", expected = true },
	{ name = "IsKeyDown polling is red", source = "local down = service:IsKeyDown(Enum.KeyCode.W)\n", expected = true },
	{
		name = "a keyboard device test is red",
		source = "if input.UserInputType == Enum.UserInputType.Keyboard then end\n",
		expected = true,
	},
	{
		name = "a ContextActionService bind is red",
		source = "cas:BindAction('Jump', jump, false, Enum.KeyCode.Space)\n",
		expected = true,
	},
	{
		name = "a raw InputBinding Instance is red",
		source = 'local b = Instance.new("InputBinding")\n',
		expected = true,
	},
	{
		name = "an enum value in a declaration is clean",
		source = "Host.InputBinding({ KeyCode = Enum.KeyCode.Return })\n",
		expected = false,
	},
	{ name = "an aliased enum value is clean", source = "local k = E.KeyCode.Return\n", expected = false },
	{ name = "a field-path enum is clean", source = "local k = types.Enum.KeyCode.Return\n", expected = false },
	{
		name = "a pointer device test is clean",
		source = "if input.UserInputType == E.UserInputType.Touch then end\n",
		expected = false,
	},
	{
		name = "a commented key comparison is clean",
		source = "-- if input.KeyCode == Enum.KeyCode.Q then end\n",
		expected = false,
	},
	{
		name = "a gamepad device test is red",
		source = "local pad = input.UserInputType == Enum.UserInputType.Gamepad1\n",
		expected = true,
	},
	{
		name = "a prioritized core bind is red",
		source = "cas:BindCoreActionAtPriority('Jump', jump, false, 1)\n",
		expected = true,
	},
}

local SITE_CASES: { SiteExpectation } = {
	{
		name = "a commented declaration does not count",
		source = "-- Host.InputBinding({ KeyCode = Enum.KeyCode.Tab })\n",
		expected = 0,
	},
	{
		name = "a class name string does not count",
		source = 'action:FindFirstChildWhichIsA("InputBinding")\n',
		expected = 0,
	},
	{
		name = "a call declaration counts",
		source = "Host.InputBinding({ KeyCode = Enum.KeyCode.Tab })\n",
		expected = 1,
	},
	{
		name = "a table-call declaration counts",
		source = "Host.InputBinding { KeyCode = Enum.KeyCode.Tab }\n",
		expected = 1,
	},
	{
		name = "two declarations on one line count twice",
		source = "local t = { Host.InputBinding({}), Host.InputBinding({}) }\n",
		expected = 2,
	},
}

type Plant = { name: string, path: string, content: string }

local PLANTS: { Plant } = {
	{
		name = "a raw key handler",
		path = "examples/gallery/scenarios/planted.luau",
		content = '--!strict\nlocal uis = game:GetService("UserInputService")\nuis.InputBegan:Connect(function(input)\n\tif input.KeyCode == Enum.KeyCode.Q then\n\t\tprint("q")\n\tend\nend)\n',
	},
	{
		name = "an unpinned native binding",
		path = "examples/consumer/src/planted.luau",
		content = "--!strict\nreturn function(Host)\n\treturn Host.InputBinding({ KeyCode = Enum.KeyCode.Q })\nend\n",
	},
	{
		name = "a ContextActionService bind in Facet",
		path = "src/ui/planted.luau",
		content = '--!strict\nlocal cas = game:GetService("ContextActionService")\nreturn cas\n',
	},
	{
		name = "a key comparison in a teaching snippet",
		path = "docs/guide/planted.md",
		content = "# Planted\n\n```luau\nif input.KeyCode == Enum.KeyCode.Q then\nend\n```\n",
	},
	{
		name = "a key comparison in an unparsable teaching snippet",
		path = "docs/reference/planted.md",
		content = "# Planted\n\n```lua\nif input.KeyCode == Enum.KeyCode.Q then\n```\n",
	},
}

local BASELINE: { [string]: string } = {
	["src/init.luau"] = "--!strict\nreturn {}\n",
	["src/ui/gamepad_contention.luau"] = '--!strict\nlocal cas = game:GetService("ContextActionService")\nreturn cas\n',
	["examples/gallery/scenarios/keys.luau"] = "--!strict\nreturn function(Host)\n\treturn Host.InputBinding({ KeyCode = Enum.KeyCode.Return })\nend\n",
	["docs/guide/input.md"] = "# Input\n\n```luau\nlocal action = Host.InputAction({})\n```\n",
	["README.md"] = "# Readme\n",
}

local BASELINE_PINS: { Pin } = {
	{ path = "examples/gallery/scenarios/keys.luau", count = 1, reason = "the fixture owns one Return binding" },
}

local function register(harness: Verify.Harness, prefix: string): ()
	local case = Selftest.cases(harness, prefix)
	for _, expectation in LEXER_CASES do
		case("lexer: " .. expectation.name, function(test: Verify.Context)
			local blanked = blankComments(expectation.source)
			local _, sourceLines = string.gsub(expectation.source, "\n", "")
			local _, blankedLines = string.gsub(blanked, "\n", "")
			Verify.expect(serviceSeen(expectation.source, true)):toBe(expectation.expected)
			Verify.expect(serviceSeen(expectation.source)):toBe(expectation.expected)
			Verify.expect(#blanked):toBe(#expectation.source)
			Verify.expect(blankedLines):toBe(sourceLines)
		end)
	end
	for _, expectation in RULE_CASES do
		case("rule: " .. expectation.name, function(test: Verify.Context)
			local parsed = Luau.parse(expectation.source)
			Verify.expect(parsed ~= nil):toBeTrueWith("the case source must parse")
			Verify.expect(red(expectation.source)):toBe(expectation.expected)
			Verify.expect(red(expectation.source, true)):toBe(expectation.expected)
		end)
	end
	for _, expectation in SITE_CASES do
		case("site: " .. expectation.name, function(test: Verify.Context)
			Verify.expect(detect(expectation.source, true).sites):toBe(expectation.expected)
			Verify.expect(detect(expectation.source, true, true).sites):toBe(expectation.expected)
		end)
	end
	case("the read-only probe may name the service but not bind", function(test: Verify.Context)
		Rule.within(test, {
			["src/ui/gamepad_contention.luau"] = '--!strict\nlocal cas = game:GetService("ContextActionService")\ncas:BindAction("x", f, false)\nreturn cas\n',
		}, function(context)
			Verify.expect(scan(context, {})):toEqual({
				"src/ui/gamepad_contention.luau:3: BindAction `:BindAction(` (ContextActionService binding is a second input system)",
			})
		end)
	end)
	case("Facet sources may read key codes but not create input Instances", function(test: Verify.Context)
		Rule.within(test, {
			["src/ui/field.luau"] = '--!strict\nlocal k = input.KeyCode\nlocal b = types.Instance.new("InputContext")\n',
		}, function(context)
			Verify.expect(scan(context, {})):toEqual({
				'src/ui/field.luau:3: raw input Instance `Instance.new("InputContext")` (Compose owns input Instances through the host constructors)',
			})
		end)
	end)
	case("snippet labels and lines point at the Markdown line", function(test: Verify.Context)
		Rule.within(test, {
			["docs/guide/keys.md"] = "# Keys\n\n```luau\n\nlocal a = 1\nlocal k = input.KeyCode\n```\n\n```lua\nif input.KeyCode then\n```\n",
		}, function(context)
			Verify.expect(scan(context, {})):toEqual({
				"docs/guide/keys.md+3:3: key read `input.KeyCode` (a screen inspects raw key codes itself)",
				"docs/guide/keys.md+8:2: key read `input.KeyCode` (a screen inspects raw key codes itself)",
			})
		end)
	end)
	case("the fixture baseline is clean", function(test: Verify.Context)
		Rule.within(test, BASELINE, function(context)
			Verify.expect(scan(context, BASELINE_PINS)):toEqual({})
		end)
	end)
	for _, plant in PLANTS do
		case("plant: " .. plant.name, function(test: Verify.Context)
			local files = table.clone(BASELINE)
			files[plant.path] = plant.content
			Rule.within(test, files, function(context)
				local findings = scan(context, BASELINE_PINS)
				Verify.expect(Rule.contains(findings, plant.path))
					:toBeTrueWith(("the plant stayed green: %s"):format(Rule.describe(findings)))
			end)
		end)
	end
	case("pins must match their sites", function(test: Verify.Context)
		Rule.within(test, BASELINE, function(context)
			Verify.expect(scan(context, {
				{ path = "examples/gallery/scenarios/keys.luau", count = 2, reason = "two bindings" },
				{ path = "examples/gone.luau", count = 1, reason = "a removed screen" },
				{ path = "examples/empty.luau", count = 0, reason = " " },
			})):toEqual({
				"examples/gallery/scenarios/keys.luau: 1 InputBinding declaration site(s); the pin records 2",
				"examples/empty.luau: pinned InputBinding sites are gone; remove the stale pin",
				"examples/gone.luau: pinned InputBinding sites are gone; remove the stale pin",
				"examples/empty.luau: every pin needs a positive count and a reason",
			})
		end)
	end)
	case("an unpinned site is reported with its count", function(test: Verify.Context)
		Rule.within(test, BASELINE, function(context)
			Verify.expect(scan(context, {})):toEqual({
				"examples/gallery/scenarios/keys.luau: 1 unpinned InputBinding declaration site(s); a screen claims keys without an approved pin",
			})
		end)
	end)
end

local function report(context: Rule.Context, _invocation: Cli.Invocation): number
	local totals: Totals = { snippets = 0, fallbacks = 0, fallbackLabels = {} }
	local findings = scan(context, PINS, totals)
	print(
		("screen-key-bindings: %d teaching snippets; %d parse, %d use the comment-blanking text scan"):format(
			totals.snippets,
			totals.snippets - totals.fallbacks,
			totals.fallbacks
		)
	)
	for _, label in totals.fallbackLabels do
		print("  text scan: " .. label)
	end
	return if #findings == 0 then 0 else 1
end

local rule: Rule.Rule = {
	name = "screen-key-bindings",
	summary = "Screens reach keys only through Facet controls or a pinned native InputContext declaration.",
	check = check,
	register = register,
	actions = {
		snippets = {
			summary = "Count the teaching snippets that parse and the ones that use the text scan.",
			run = report,
		},
	},
}

return rule
