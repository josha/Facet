--!strict
local fs = require("@std/fs")
local json = require("@std/json")
local task = require("@std/task")
local Lute = require("@verify/src/lute")
local Verify = require("@verify/src/core")
local gate = require("../facet/lib/gate")
local AssistantSandbox = require("../facet/lib/assistant_sandbox")
local Cli = require("../facet/lib/cli")
local Json = require("../facet/lib/json")
local LiveSource = require("../facet/lib/live_source")
local Packages = require("../facet/lib/packages")
local GatePart = require("./verify_integration_gate")

local harness = GatePart.harness
local directory = GatePart.directory
local source = GatePart.source
local worker = GatePart.worker
local tests = GatePart.tests
local command = GatePart.command
local descendant = GatePart.descendant
local runGate = GatePart.runGate
local record = GatePart.record
local status = GatePart.status
local case = GatePart.case

harness:suite("Suite execution through the Verify gate", function()
	harness:case("fails missing, load, registration, non-function and empty sources by name", function(context)
		local outcome = runGate({
			tests("missing", { `{directory}/missing.luau` }),
			tests("broken", { source("broken", 'error("broken source")') }),
			tests("registration", { source("registration", 'return function() error("broken registration") end') }),
			tests("value", { source("value", "return {}") }),
			tests("empty", { source("empty", "return function() end") }),
			tests(
				"passing",
				{ source("passing", 'return function(h) h:case("one",{id="one",run=function() end}) end') }
			),
		})
		for _, id in { "missing", "broken", "registration", "value", "empty" } do
			context:expect(`{id}: {status(outcome, id)}`):toBe(`{id}: failed`)
		end
		context:expect(status(outcome, "passing")):toBe("passed")
		context:expect(outcome.acceptance.verdict):toBe("failed")
	end)
	harness:case("preserves case and cleanup failures independently", function(context)
		local outcome = runGate({
			tests("cleanup", {
				source(
					"cleanup",
					'return function(h) h:case("fails", { id="fails", run=function(c) c:defer(function() error("cleanup failure") end) error("body failure") end }) end'
				),
			}),
		})
		local result = case(outcome, "fails")
		context:expect(status(outcome, "cleanup")):toBe("failed")
		context:expect(result.status):toBe("failed")
		context:expect(#result.failures):toBe(2)
		context:expect(result.failures[1].phase):toBe("case")
		context:expect(result.failures[2].phase):toBe("cleanup")
	end)
	harness:case("rejects duplicate IDs, unapproved skips and census drift", function(context)
		local one = 'return function(h) h:case("one",{id="one",run=function(c) c:expect(1):toBe(1) end}) end'
		local outcome = runGate({
			tests("duplicate", {
				source(
					"duplicate",
					'return function(h) h:case("one",{id="same",run=function() end}) h:case("two",{id="same",run=function() end}) end'
				),
			}),
			tests("skipped", { source("skipped", 'return function(h) h:skip("absent", "no setup") end') }),
			tests("exact", { source("exact", one) }, { "one" }),
			tests("unexpected", {
				source(
					"unexpected",
					'return function(h) h:case("one",{id="one",run=function() end}) h:case("extra",{id="extra",run=function() end}) end'
				),
			}, { "one" }),
			tests("absent", { source("absent", one) }, { "one", "two" }),
		})
		context:expect(status(outcome, "exact")):toBe("passed")
		for _, id in { "duplicate", "skipped", "unexpected", "absent" } do
			context:expect(`{id}: {status(outcome, id)}`):toBe(`{id}: failed`)
		end
	end)
	harness:case("keeps the release-only case out of lower tiers and requires it at release", function(context)
		local entries = {
			tests("tiered", {
				source(
					"tiered",
					'return function(h) h:case("always",{id="always",run=function() end}) h:case("ramp",{id="ramp",tags={"tier:release"},run=function(c) c:expect(true):toBe(true) end}) end'
				),
			}, { "always", "ramp" }),
		}
		local lower = runGate(entries, { tier = "fast" })
		context:expect(status(lower, "tiered")):toBe("passed")
		context:expect(record(lower, "tiered").deselected):toEqual({ "ramp" })
		context:expect(case(lower, "ramp").status):toBe("skipped")
		context:expect(lower.scope.complete):toBe(false)
		context:expect(lower.acceptance.releasable):toBe(false)
		local release = runGate(entries, { tier = "release" })
		context:expect(case(release, "ramp").status):toBe("passed")
		context:expect(record(release, "tiered").deselected):toEqual({})
		context:expect(release.acceptance.releasable):toBe(true)
		local broken = runGate({
			tests("tiered", {
				source(
					"failing-ramp",
					'return function(h) h:case("ramp",{id="ramp",tags={"tier:release"},run=function() error("ramp failed") end}) h:case("always",{id="always",run=function() end}) end'
				),
			}, { "always", "ramp" }),
		}, { tier = "release" })
		context:expect(status(broken, "tiered")):toBe("failed")
		local inBody = runGate({
			tests("tiered", {
				source(
					"in-body",
					'return function(h) h:case("ramp",{id="ramp",run=function(c) c:skip("tier:release") end}) end'
				),
			}, { "ramp" }),
		}, { tier = "fast" })
		context:expect(status(inBody, "tiered")):toBe("failed")
	end)
	harness:case("rejects missing, empty, malformed and invalid worker reports", function(context)
		local locator = source("receipt", "return function() end")
		local faults: { [string]: string } = {
			silent = "",
			empty = 'fs.writeStringToFile(output, "")',
			malformed = 'fs.writeStringToFile(output, "{ not json")',
			invalid = "fs.writeStringToFile(output, Lute.encode({ total = 5 }))",
		}
		local entries = {
			tests(
				"accepted",
				{ locator },
				nil,
				worker("accepted", "fs.writeStringToFile(output, Lute.encode(report))")
			),
		}
		for name, body in faults do
			table.insert(entries, tests(name, { locator }, nil, worker(name, body)))
		end
		local outcome = runGate(entries)
		context:expect(status(outcome, "accepted")):toBe("passed")
		for name in faults do
			context:expect(`{name}: {status(outcome, name)}`):toBe(`{name}: failed`)
		end
	end)
	harness:case("stops a timed-out worker and its descendants", function(context)
		local marker = `{directory}/descendant-survived`
		local hung =
			tests("hang", { source("hang", "return function() end") }, nil, worker("hang", descendant("hang", marker)))
		assert(hung.producer).deadlineSeconds = 1
		local outcome = runGate({ hung })
		context:expect(status(outcome, "hang") ~= "passed"):toBe(true)
		context:expect(outcome.execution.report.timedOut + outcome.execution.report.failed > 0):toBe(true)
		task.wait(4)
		context:expect(fs.exists(marker)):toBe(false)
	end)
end)

harness:suite("Facet live CI policy", function()
	harness:case("required complete gates reject queries and focused runs before execution", function(context)
		for _, arguments in
			{
				{ "full", "--require-complete", "--list" },
				{ "full", "--require-complete", "--only", "studio-live" },
				{ "full", "--require-complete", "--rerun" },
				{ "fast", "--require-complete" },
				{ "spec", "native", "--require-complete" },
			}
		do
			context:expect(gate.main(arguments)):toBe(2)
		end
	end)
	local function studioCommand(report: Verify.Report, onRun: ((string) -> ())?, sourcePlan: string?): Cli.Command
		local native = (table.clone(Lute) :: unknown) :: { [string]: unknown }
		native.studio = {
			run = function(options: { code: string })
				if onRun then
					onRun(options.code)
				end
				return { status = "returned", report = report }
			end,
		}
		local environment: { [string]: unknown }
		environment = {
			print = function() end,
			require = function(module: string): unknown
				if module == "@std/fs" then
					return {
						readFileToString = function(path: string): string
							return if sourcePlan and path == "tools/studio/live/plan.json"
								then sourcePlan
								else fs.readFileToString(path)
						end,
						exists = function()
							return true
						end,
						listDirectory = function()
							return {}
						end,
						writeStringToFile = function() end,
						remove = function() end,
					}
				elseif module == "@std/process" then
					return {
						pid = function()
							return 1
						end,
						run = function()
							return { ok = true, stdout = "revision", stderr = "" }
						end,
					}
				elseif module == "@std/json" then
					return json
				elseif module == "../lib/json" or module == "./json" then
					return Json
				elseif module == "./packages" or module == "../lib/packages" then
					return Packages
				elseif module == "@verify/src/lute" then
					return native
				elseif module == "@verify/src/core" then
					return Verify
				elseif module == "../lib/live_project" then
					return (
						Lute.chunk.load(fs.readFileToString("tools/facet/lib/live_project.luau"), {
							environment = environment,
						})()
					)
				elseif module == "../lib/live_source" then
					return LiveSource
				elseif module == "../../studio/live/attachment_limits" then
					return {}
				elseif module == "../lib/assistant_sandbox" then
					return AssistantSandbox
				end
				return {}
			end,
		}
		return Lute.chunk.load(
				fs.readFileToString("tools/facet/commands/studio.luau"),
				{ environment = environment }
			)() :: Cli.Command
	end
	harness:case("all mode runs the committed source plan and keeps haptics in one session", function(context)
		local cases = Verify.createHarness({ source = "fixture", now = os.clock, prefixIds = false })
		cases:case("passed", { id = "passed", run = function() end })
		local report = cases:run({ executor = "fixture", environment = {} })
		local codes: { string } = {}
		local command = studioCommand(
			report,
			function(code)
				table.insert(codes, code)
			end,
			Lute.encode({
				units = {
					{ id = "included", locator = "tools/studio/live/suites/included.luau" },
					{ id = "haptics_setup", locator = "tools/studio/live/suites/haptics_setup.luau" },
					{ id = "haptics_verify", locator = "tools/studio/live/suites/haptics_verify.luau" },
				},
			})
		)
		context:expect(command.run(Cli.parse({ "studio", "live", "--all", "--complete" }))):toBe(0)
		context:expect(#codes):toBe(2)
		context:expect(string.find(codes[1], 'drive(live, "haptics_pair"', 1, true) ~= nil):toBe(true)
		context:expect(string.find(codes[2], 'drive(live, "included"', 1, true) ~= nil):toBe(true)
	end)
	harness:case("complete commands fail unsupported and empty reports and reject narrowing", function(context)
		local cases = Verify.createHarness({ source = "command-fixture", now = os.clock, prefixIds = false })
		cases:case("passed", { id = "passed", run = function() end })
		cases:case("hook", { id = "hook", requires = { "native-hook" }, run = function() end })
		local report = cases:run({ executor = "fixture", environment = {} })
		context:expect(studioCommand(report).run(Cli.parse({ "studio", "live", "mixed", "--complete" }))):toBe(1)
		context:expect(studioCommand(report).run(Cli.parse({ "studio", "live", "mixed" }))):toBe(0)
		local empty = Verify.createHarness({ source = "empty", now = os.clock })
			:run({ executor = "fixture", environment = {} })
		context:expect(studioCommand(empty).run(Cli.parse({ "studio", "live", "empty", "--complete" }))):toBe(1)
		for _, filter in { { "--only", "part" }, { "--case", "passed" }, { "--resume-run", "old" }, { "--place" } } do
			local arguments = { "studio", "live", "mixed", "--complete" }
			for _, argument in filter do
				table.insert(arguments, argument)
			end
			context
				:expect(function()
					studioCommand(report).run(Cli.parse(arguments))
				end)
				:toThrow()
		end
	end)
	local function driver(tree: boolean?): (unknown, string, { [string]: unknown }) -> Verify.Report
		local parts = setmetatable({}, {
			__index = function(_: unknown, name: string): unknown
				return if tree then { Name = name, Parent = { Name = "parts" } } else `part:{name}`
			end,
		})
		local storage: { [string]: unknown } = { FacetLive = { zoom_travel_drivers = "travel", parts = parts } }
		storage.WaitForChild = function(_: unknown, name: string): unknown
			return if name == "core" then "verify" else storage
		end
		local services: { [string]: unknown } = {
			ReplicatedStorage = storage,
			Players = {},
			GuiService = {},
			RunService = {},
			UserInputService = { KeyboardEnabled = true, MouseEnabled = true, PreferredInput = "keyboard" },
			HttpService = {},
		}
		local environment: { [string]: unknown }
		environment = {
			game = {
				ReplicatedStorage = storage,
				GetService = function(_: unknown, name: string): unknown
					return assert(services[name], name)
				end,
			},
			Enum = { PreferredInput = { Gamepad = "gamepad" } },
			typeof = function(value: unknown): string
				return if type(value) == "table" then "Instance" else type(value)
			end,
			require = function(module: unknown): unknown
				assert(type(module) ~= "table", "a tree part came from the place")
				local part = if type(module) == "string" then string.match(module, "^part:(.+)$") else nil
				if part then
					local path = `tools/studio/live/parts/{part}.luau`
					return (Lute.chunk.load(fs.readFileToString(path), { environment = environment })())
				end
				return if module == "verify"
					then Verify
					else function(): { [string]: unknown }
						return {}
					end
			end,
		}
		local path = "tools/studio/live/interactive.luau"
		local source = if tree then "return " .. LiveSource.expression(path, "nil") else fs.readFileToString(path)
		local load = Lute.chunk.load(source, { environment = environment })
		return load() :: (unknown, string, { [string]: unknown }) -> Verify.Report
	end
	harness:case("complete mixed suites retain automatic and unsupported interactive registrations", function(context)
		local selected: unknown = nil
		local automatic = Verify.createHarness({ source = "mixed", now = os.clock, prefixIds = false })
		automatic:case("automatic", { id = "automatic", run = function() end })
		local report = driver()({
			cases = function(): { unknown }
				return {
					{ id = "automatic", run = function() end },
					{ id = "tray-grows-with-text-size", setup = function() end },
				}
			end,
			report = function(_: string, options: { ids: { string } })
				selected = options.ids
				return automatic:run({ executor = "fixture", environment = {} })
			end,
		}, "mixed", { complete = true, device = "keep" })
		context:expect(selected):toEqual({ "automatic" })
		context:expect(report.total):toBe(2)
		context:expect(report.passed):toBe(1)
		context:expect(report.unsupported):toBe(1)
		context:expect(report.results[2].id):toBe("tray-grows-with-text-size")
	end)
	harness:case("working-tree live source loads its parts from the tree instead of the place", function(context)
		local registry: unknown = driver(true)({}, "", { registerOnly = true, device = "keep" })
		assert(type(registry) == "table")
		local kinds: { [string]: string } = {}
		for field, value in registry do
			if field == "drivers" and type(value) == "table" then
				for id, run in value do
					kinds[tostring(id)] = type(run)
				end
			end
		end
		for _, id in { "header-sort-keys", "color-ten-foot-center", "reward-gamepad" } do
			context:expect(kinds[id]):toBe("function")
		end
	end)
	harness:case("complete mode rejects a suite with no registrations", function(context)
		context
			:expect(function()
				driver()({
					cases = function()
						return {}
					end,
				}, "empty", { complete = true, device = "keep" })
			end)
			:toThrow()
	end)
	harness:case("portable hosts defer declared Studio coverage without running it", function(context)
		local entry = command("native", 1, "studio")
		entry.capabilities = { "native-studio" }
		local outcome = runGate({ entry })
		context:expect(status(outcome, "native")):toBe("deferred")
		context:expect(outcome.acceptance.releasable):toBe(false)
	end)
end)

return {}
