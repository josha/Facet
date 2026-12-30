--!strict
local fs = require("@std/fs")
local json = require("@std/json")
local process = require("@std/process")
local task = require("@std/task")
local Lute = require("@verify/src/lute")
local Verify = require("@verify/src/core")
local Gate = require("@verify/src/gate")
local Files = require("../facet/lib/files")
local gate = require("../facet/lib/gate")
local GatePart = require("./verify_integration_gate")
require("./verify_integration_live")

local harness = GatePart.harness
local directory = GatePart.directory
local LUTE = GatePart.LUTE
local source = GatePart.source
local command = GatePart.command
local descendant = GatePart.descendant
local reporter = GatePart.reporter
local widen = GatePart.widen
local runGate = GatePart.runGate
local completeTier = GatePart.completeTier
local status = GatePart.status

harness:suite("Facet gate through Verify", function()
	harness:case("classifies pass, failure and environment deferral by producer class", function(context)
		local entries = {
			command("pass", 0),
			command("failure", 1),
			command("unclassified", 2),
			command("live", 2, "studio"),
			command("device", 2, "device"),
			command("timing", 2, "perf"),
			command("live-broken", 1, "studio"),
		}
		local outcome = runGate(entries)
		context:expect(status(outcome, "pass")):toBe("passed")
		context:expect(status(outcome, "failure")):toBe("failed")
		context:expect(status(outcome, "unclassified")):toBe("failed")
		context:expect(status(outcome, "live")):toBe("deferred")
		context:expect(status(outcome, "device")):toBe("deferred")
		context:expect(status(outcome, "timing")):toBe("deferred")
		context:expect(status(outcome, "live-broken")):toBe("failed")
		context:expect(outcome.acceptance.verdict):toBe("failed")
		local reference = runGate(entries, { referenceHost = true })
		context:expect(status(reference, "timing")):toBe("failed")
		context:expect(status(reference, "live")):toBe("deferred")
	end)
	harness:case("separates focused, complete, deferred and releasable outcomes", function(context)
		local clean = {
			command("fast", 0),
			command("full", 0, nil, "full"),
			command("gate", 0, nil, "release"),
		}
		local release = runGate(clean, { tier = "release" })
		context:expect(release.acceptance.releasable):toBe(true)
		context:expect(gate.releasable(0, "release", release)):toBe(0)
		local full = runGate(clean, { tier = "full" })
		context:expect(full.acceptance.verdict):toBe("selected")
		context:expect(full.acceptance.releasable):toBe(false)
		context:expect(completeTier(full)):toBe(true)
		context:expect(status(full, "gate")):toBe("not_selected")
		context:expect(gate.releasable(0, "full", full)):toBe(0)
		context:expect(gate.releasable(0, "full", full, true)):toBe(0)
		context:expect(gate.releasable(0, "release", full)):toBe(1)
		local focused = runGate(clean, { tier = "full", rerun = "fast" })
		context:expect(completeTier(focused)):toBe(false)
		context:expect(focused.acceptance.verdict):toBe("selected")
		context:expect(gate.releasable(0, "full", focused, true)):toBe(1)
		local deferred = { command("fast", 0), command("live", 2, "studio", "full") }
		local lower = runGate(deferred, { tier = "full" })
		context:expect(lower.acceptance.deferred):toEqual({ "live" })
		context:expect(lower.acceptance.verdict ~= "failed"):toBe(true)
		context:expect(gate.releasable(0, "full", lower, true)):toBe(1)
		context:expect(gate.releasable(0, "full", nil, true)):toBe(1)
		local blocked = runGate(deferred, { tier = "release" })
		context:expect(blocked.acceptance.verdict):toBe("deferred")
		context:expect(blocked.acceptance.releasable):toBe(false)
		context:expect(gate.releasable(0, "release", blocked)):toBe(1)
		local failed = runGate({ command("fast", 1) }, { tier = "fast" })
		context:expect(failed.acceptance.verdict):toBe("failed")
		context
			:expect(function()
				runGate(clean, { tier = "full", rerun = "absent" })
			end)
			:toThrow()
	end)
	harness:case("rejects missing, empty, malformed, stale, short and contradictory producer reports", function(context)
		local outcome = runGate({
			reporter("accepted", "valid", { minimum = 1, cases = { "one" } }),
			reporter("missing", "missing"),
			reporter("empty", "empty"),
			reporter("malformed", "malformed"),
			reporter("stale", "stale"),
			reporter("short", "valid", { minimum = 2 }),
			reporter("absent-case", "valid", { cases = { "one", "two" } }),
			reporter("failing", "failing"),
			reporter("unsupported", "unsupported"),
			reporter("contradicts", "contradicts"),
		})
		context:expect(status(outcome, "accepted")):toBe("passed")
		context:expect(status(outcome, "unsupported") ~= "passed"):toBe(true)
		for _, id in { "missing", "empty", "malformed", "stale", "short", "absent-case", "failing", "contradicts" } do
			context:expect(`{id}: {status(outcome, id)}`):toBe(`{id}: failed`)
		end
		local ids = {}
		for _, result in outcome.execution.report.results do
			ids[result.id] = result.status
		end
		context:expect(ids["accepted:one"]):toBe("passed")
		context:expect(ids["failing:one"]):toBe("failed")
	end)
	harness:case("blocks dependents and stops a timed-out producer with its descendants", function(context)
		local marker = `{directory}/gate-descendant-survived`
		local hung = command("hung", 0)
		assert(hung.producer).argv = { LUTE, "run", source("gate-hung", descendant("gate-hung", marker)) }
		assert(hung.producer).deadlineSeconds = 1
		local dependent = command("dependent", 0)
		dependent.after = { "hung" }
		local outcome = runGate({ hung, dependent })
		context:expect(status(outcome, "hung")):toBe("timed_out")
		context:expect(status(outcome, "dependent")):toBe("blocked")
		context:expect(outcome.acceptance.verdict):toBe("failed")
		task.wait(4)
		context:expect(fs.exists(marker)):toBe(false)
	end)
	harness:case("overlaps independent checks before starting an exclusive producer", function(context)
		local entries: { gate.Entry } = {}
		for _, id in { "types", "suite" } do
			local other = if id == "types" then "suite" else "types"
			local path = source(
				"parallel-" .. id,
				table.concat({
					'local fs = require("@std/fs")',
					'local task = require("@std/task")',
					`fs.writeStringToFile("{directory}/{id}.started", "started")`,
					"local deadline = os.clock() + 30",
					`while not fs.exists("{directory}/{other}.started") and os.clock() < deadline do task.wait(0.01) end`,
					`assert(fs.exists("{directory}/{other}.started"), "the independent producer did not start")`,
					`fs.writeStringToFile("{directory}/{id}.done", "done")`,
				}, "\n")
			)
			local entry: gate.Entry = {
				id = id,
				tier = "fast",
				why = "independent producer concurrency",
				exclusive = false,
				producer = { id = id, kind = "command", argv = { LUTE, "run", path } },
			}
			table.insert(entries, entry)
		end
		local path = source(
			"exclusive",
			table.concat({
				'local fs = require("@std/fs")',
				`assert(fs.exists("{directory}/types.done"), "types is still running")`,
				`assert(fs.exists("{directory}/suite.done"), "suite is still running")`,
			}, "\n")
		)
		local exclusive: gate.Entry = {
			id = "exclusive",
			tier = "fast",
			why = "exclusive producer isolation",
			producer = { id = "exclusive", kind = "command", argv = { LUTE, "run", path } },
		}
		table.insert(entries, exclusive)
		local outcome = runGate(entries)
		for _, id in { "types", "suite", "exclusive" } do
			context:expect(status(outcome, id)):toBe("passed")
		end
	end)
	harness:case("declares every committed producer once with its tier and suite plan", function(context)
		local tiers: { [string]: number } = { fast = 0, full = 0, release = 0 }
		local seen: { [string]: Gate.ProducerDraft } = {}
		local definition = gate.draft(false)
		for _, producer in definition.producers do
			context:expect(seen[producer.id]):toBeNil()
			seen[producer.id] = producer
			tiers[producer.tier :: string] += 1
		end
		context:expect(tiers):toEqual({ fast = 23, full = 25, release = 3 })
		context:expect(seen["input-routes"].tier):toBe("fast")
		context:expect(seen["input-routes"].argv):toEqual({ "lute", "run", "tools/facet", "check", "input-routes" })
		context:expect(seen["source-lint"].tier):toBe("fast")
		context:expect(seen["source-lint"].argv):toEqual({ "lute", "run", "tools/facet", "lint", "--repository" })
		context:expect(seen["group-costs"].tier):toBe("full")
		context:expect(seen["environments"].tier):toBe("fast")
		context:expect(seen["register-limit"].tier):toBe("fast")
		context:expect(seen["register-limit"].argv):toEqual({ "lute", "run", "tools/facet", "check", "register-limit" })
		context:expect(seen["environments"].argv):toEqual({ "lute", "run", "tools/facet", "check", "environments" })
		context:expect(seen["studio-live"].requires):toEqual({ "native-studio" })
		context:expect(seen["studio-live"].report):toEqual({ minimum = 1 })
		context:expect(seen["run-comparison"].tier):toBe("release")
		context:expect(seen["docs-nodes"].tier):toBe("fast")
		context:expect(seen["text-encoding"].tier):toBe("fast")
		context:expect(seen["perf"].tier):toBe("full")
		context:expect(seen["perf-memory"].tier):toBe("full")
		context:expect(seen["perf-footprint"].tier):toBe("full")
		context:expect(seen["perf-memory"].after):toEqual({ "perf" })
		local order: { [string]: number } = {}
		for index, producer in definition.producers do
			order[producer.id] = index
		end
		context:expect(order["perf"] < order["perf-memory"]):toBe(true)
		context:expect(assert(definition.policy).concurrency):toBe(2)
		context:expect(order["types"] + 1):toBe(order["suite"])
		for id, producer in seen do
			context:expect(producer.exclusive):toBe(id ~= "suite" and id ~= "types")
		end
		for _, removed in
			{
				"types-selftest",
				"public-surface-selftest",
				"prove-perf-memory-gate",
				"verify-vendor",
				"reference-builds",
				"consumer-build",
				"gallery-build",
				"monitors-build",
				"performance-build",
				"theme-builds",
				"model-build",
				"package-verify",
				"package-purity",
				"plate-samples",
				"perf-scenes-themes",
				"perf-budgets",
				"perf-metrics",
				"doctor",
				"experiment-markers",
			}
		do
			context:expect(seen[removed]):toBeNil()
		end
		context:expect(seen["prove-perf-gate"].tier):toBe("release")
		context:expect(seen["prove-retained-memory"].tier):toBe("release")
		context
			:expect(seen["prove-retained-memory"].argv)
			:toEqual({ "lute", "run", "tools/facet", "perf", "prove-retained-memory" })
		context:expect(seen["facetbench"].tier):toBe("fast")
		local plan =
			Lute.parse(fs.readFileToString("tests/plan.json")) :: { units: { { locator: string, requires: { string }? } } }
		local locators = {}
		local toolLocators = {}
		for _, unit in plan.units do
			local lute = unit.requires ~= nil and table.find(unit.requires, "lute") ~= nil
			table.insert(if lute then toolLocators else locators, unit.locator)
		end
		context:expect(#locators > 0):toBe(true)
		context:expect(#toolLocators > 0):toBe(true)
		context:expect(seen["suite"].locators):toEqual(locators)
		context:expect(seen["suite"].worker):toBe("tests/worker.luau")
		context:expect(seen["tool-specs"].locators):toEqual(toolLocators)
		context:expect(seen["tool-specs"].worker):toBe("tests/lute/worker.luau")
		context:expect(seen["tool-specs"].command):toBeNil()
		context:expect(seen["suite"].cases):toBeNil()
		context:expect(seen["suite"].isolate):toBe(true)
		context:expect(seen["suite"].sourceDeadlineSeconds):toBe(600)
		local deferrals = assert(assert(definition.policy).deferrals)
		context:expect(deferrals["perf-place"] ~= nil):toBe(true)
		context:expect(deferrals["bench"] ~= nil):toBe(true)
		context:expect(assert(assert(gate.draft(true).policy).deferrals)["bench"]):toBeNil()
		context:expect(deferrals["suite"]):toBeNil()
		local order = {}
		for index, producer in definition.producers do
			order[producer.id] = index
		end
		context:expect(seen["plan"].argv):toEqual({ "lute", "run", "tools/facet", "check", "plan" })
		for _, producer in definition.producers do
			context:expect(table.find(producer.argv or {}, "python3")):toBeNil()
		end
		for _, reader in { "perf-scenes" } do
			context:expect(order["perf"] < order[reader]):toBe(true)
		end
		context:expect(order["package-build"] < order["package-canary"]):toBe(true)
		context:expect(seen["vendor"].argv):toEqual({ "lute", "run", "tools/facet", "check", "vendor" })
		context:expect(seen["standalone-builds"].argv):toEqual({ "lute", "run", "tools/facet", "build", "standalone" })
		context
			:expect(seen["package-build"].argv)
			:toEqual({ "lute", "run", "tools/facet", "package", "build", "--verify" })
	end)
	harness:case("binds the gate to the commit, tree, clean state and package source hash", function(context)
		local build = gate.build()
		context:expect(string.match(build.commit, "^%x+$") ~= nil and #build.commit == 40):toBe(true)
		context:expect(string.match(build.tree, "^%x+$") ~= nil and #build.tree == 40):toBe(true)
		context:expect(type(build.clean)):toBe("boolean")
		context:expect(string.match(build.digest, "^%x+$") ~= nil and #build.digest == 64):toBe(true)
		local bound = Lute.gate.run(
			Gate.define(gate.define({ command("fast", 0) }, false, "fixture-build")),
			{ directory = `{directory}/gate`, build = build }
		)
		context:expect(assert(bound.build).commit):toBe(build.commit)
		context:expect(assert(bound.build).digest):toBe(build.digest)
		context:expect(assert(bound.build).clean):toBe(build.clean)
	end)
	harness:case("rejects malformed reports and conflicting transport segments", function(context)
		context
			:expect(function()
				Verify.decode({})
			end)
			:toThrow()
		local pieces = Verify.segment("a report payload", 4)
		local whole = widen(pieces)
		context:expect((Verify.reassembleSegments(whole))):toBe("a report payload")
		local changed = table.clone(pieces)
		changed[1] = table.clone(changed[1])
		changed[1].payload = "bad bytes"
		local altered = widen(changed)
		context:expect((Verify.reassembleSegments(altered))):toBeNil()
		local absent = table.clone(pieces)
		table.remove(absent)
		local missing = widen(absent)
		context:expect((Verify.reassembleSegments(missing))):toBeNil()
	end)
end)

harness:suite("Native fixture", function()
	harness:case("delegates native fixture hierarchy, clone and UI storage to Verify", function(context)
		local NativeEngine = require("../../tests/lib/native_engine")
		local engine, bridge = NativeEngine.new()
		local tracking = bridge.track()
		context:defer(tracking.stop)
		local model = engine.new("Model")
		local part = engine.new("Part")
		part.Parent = model
		model.PrimaryPart = part
		part:AddTag("fixture")
		part:SetAttribute("ordinal", 7)
		local excluded = engine.new("Folder")
		excluded.Parent = model
		excluded.Archivable = false
		local copy = assert(model:Clone())
		local clonedPart = assert(copy:FindFirstChildWhichIsA("BasePart", true))
		context:expect(copy.PrimaryPart):toBe(clonedPart)
		context:expect(clonedPart:FindFirstAncestorWhichIsA("Model")):toBe(copy)
		context:expect(clonedPart:HasTag("fixture")):toBe(true)
		context:expect(clonedPart:GetAttribute("ordinal")):toBe(7)
		context:expect(#copy:GetChildren()):toBe(1)
		context:expect(clonedPart.Size):toBe(part.Size)
		local field = engine.new("TextBox")
		field.ClearTextOnFocus = false
		field.Text = "retained"
		field:CaptureFocus()
		context:expect(field:IsFocused()):toBe(true)
		context:expect(field.Text):toBe("retained")
		field:ReleaseFocus(true)
		context:expect(field:IsFocused()):toBe(false)
		local rule = engine.new("StyleRule")
		rule:SetProperties({ BackgroundTransparency = 0.25 })
		local values = rule:GetProperties()
		values.BackgroundTransparency = 1
		context:expect(rule:GetProperties().BackgroundTransparency):toBe(0.25)
		local clonedRule = assert(rule:Clone())
		context:expect(clonedRule:GetProperties().BackgroundTransparency):toBe(0.25)
		clonedRule:SetProperties({ BackgroundTransparency = 0.75 })
		context:expect(rule:GetProperties().BackgroundTransparency):toBe(0.25)
		local path = engine.new("Path2D")
		path:SetControlPoints({ engine.types.Path2DControlPoint.new(engine.types.UDim2.new()) })
		context:expect(#path:GetControlPoints()):toBe(1)
		local clonedPath = assert(path:Clone())
		context:expect(#clonedPath:GetControlPoints()):toBe(1)
		local viewport = engine.new("ViewportFrame")
		viewport.CurrentCamera = engine.new("Camera")
		context:expect(assert(viewport:Clone()).CurrentCamera):toBe(nil)
		for _, node in tracking.created do
			if node:IsA("Instance") then
				((node :: unknown) :: Instance):Destroy()
			end
		end
		context:expect(engine.census().connections):toBe(0)
	end)
end)

local report = harness:run({ executor = "facet-lute", environment = { tier = "full" } })
print(Verify.format(report))
local document: unknown = report
Files.write(`{directory}/selftest.json`, json.serialize(document :: json.Value, true))
if report.total == 0 or report.passed ~= report.total then
	process.exit(1)
end
