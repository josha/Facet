--!strict
local Verify = require("@verify/src/core")
local Base64 = require("@verify/src/codec/base64")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Microprofiler = require("../lib/microprofiler")
local Footprint = require("../checks/perf_footprint")
local Retained = require("../lib/perf_retained")
local Inputs = require("../lib/perf_inputs")
local Run = require("../lib/run")
local Fixtures = require("./perf_fixtures")
local PairFixtures = require("./perf_pair_fixtures")

local specRows = Fixtures.specRows
local specTable = Fixtures.specTable
local decode = Fixtures.decode
local contains = Fixtures.contains
local expectContains = Fixtures.expectContains
local REGISTRATIONS = PairFixtures.REGISTRATIONS

REGISTRATIONS.aggregate = function(harness: Verify.Harness, prefix: string): ()
	local idPrefix = prefix
	prefix ..= "aggregate::"
	harness:case(prefix .. "aggregate: a dump whose base64 wraps across lines still loads", {
		id = idPrefix .. "aggregate: a dump whose base64 wraps across lines still loads",
		run = function(test: Verify.Context): ()
			local packed = Microprofiler.pack("payload")
			local close = string.find(packed, "-->", 5, true) :: number
			local encoded = string.sub(packed, 5, close - 1)
			local wrapped = string.gsub(encoded, "(" .. string.rep(".", 8) .. ")", "%1\r\n")
			local raw = "<!--" .. wrapped .. string.sub(packed, close)
			Verify.expect(Microprofiler.load("wrapped.html", raw)):toBe("payload")
		end,
	})
	harness:case(prefix .. "aggregate: the synthetic dump decodes its container, header, records and layout record", {
		id = idPrefix .. "aggregate: the synthetic dump decodes its container, header, records and layout record",
		run = function(test: Verify.Context): ()
			local body = Microprofiler.load("synthetic.html", Microprofiler.pack(Microprofiler.synthetic()))
			local dump = Microprofiler.parse(body)
			local byName: { [string]: Microprofiler.Row } = {}
			for _, row in dump.rows do
				byName[row.name] = row
			end
			local kept: { string } = {}
			for _, row in dump.rows do
				if Microprofiler.isFramework(row.name) then
					table.insert(kept, row.name)
				end
			end
			table.sort(kept)
			local records = Microprofiler.layoutRecords(dump.raw)
			Verify.expect(dump.frames):toBe(2)
			Verify.expect(dump.frequency):toBe(1000000000)
			Verify.expect(#dump.rows):toBe(3)
			Verify.expect(byName["Facet/tick"] and byName["Facet/tick"].count):toBe(2)
			Verify.expect(byName["LuauUI/arrange"] and byName["LuauUI/arrange"].total):toBe(20000000)
			Verify.expect(byName.Sleep ~= nil):toBeTrueWith("the decoder lost the scope Sleep")
			Verify.expect(kept):toEqual({ "Facet/tick", "LuauUI/arrange" })
			Verify.expect(#records):toBe(1)
			Verify.expect(records[1] and records[1].relayouts):toBe(3)
			Verify.expect(records[1] and records[1].resizes):toBe(5)
		end,
	})
	harness:case(prefix .. "aggregate: the report prints the tick cross-check, the legacy note and the layout total", {
		id = idPrefix .. "aggregate: the report prints the tick cross-check, the legacy note and the layout total",
		run = function(test: Verify.Context): ()
			local dump = Microprofiler.parse(Microprofiler.synthetic())
			local lines = Microprofiler.render("synthetic.html", dump, { all = false, layout = true })
			local all = Microprofiler.render("synthetic.html", dump, { all = true, layout = false })
			Verify.expect(lines[2]):toBe("=== synthetic.html ===")
			Verify.expect(lines[3]):toBe("  window=2 frames  freq=1000000000  tick==2 (OK)")
			expectContains(lines, "NOTE: 1 of these scopes carry the pre-rename `LuauUI/` prefix")
			Verify.expect(lines[6])
				:toBe("  LuauUI/arrange                  6    3.00      20.00   3.3333    10.000   12.000")
			expectContains(
				lines,
				"  TOTAL                                                          3        4        5"
			)
			Verify.expect(not contains(lines, "Sleep")):toBeTrueWith("a non-framework scope was printed")
			expectContains(all, "  Sleep ")
		end,
	})
	harness:case(prefix .. "aggregate: an empty aggregate window is announced", {
		id = idPrefix .. "aggregate: an empty aggregate window is announced",
		run = function(test: Verify.Context): ()
			local dump = Microprofiler.parse(Microprofiler.synthetic())
			dump.frames = 0
			local lines = Microprofiler.render("empty.html", dump, { all = false, layout = false })
			Verify.expect(lines[3]):toBe("  WINDOW=0 - NO AGGREGATE, THIS CAPTURE HAS NO TIMINGS.")
		end,
	})
	harness:case(prefix .. "aggregate: files that are not MicroProfiler dumps are refused", {
		id = idPrefix .. "aggregate: files that are not MicroProfiler dumps are refused",
		run = function(test: Verify.Context): ()
			local function refusal(raw: string): string
				local ok, failure = pcall(Microprofiler.load, "dump.html", raw)
				return if ok then "decoded" else tostring(failure)
			end
			local packed = Microprofiler.pack("payload")
			local damaged = "<!--"
				.. Base64.encode("GAK\7\0\0\0\0\0\0\0" .. "\x78\x01\x01\x07\x00\xf8\xffpayload\0\0\0\0")
				.. "-->"
			expectContains({ refusal("<html></html>") }, "no leading HTML comment")
			expectContains({ refusal("<!--" .. Base64.encode("ZIP0000000000") .. "-->") }, "bad magic")
			expectContains({ refusal(damaged) }, "Adler-32 checksum does not match")
			expectContains({ refusal(packed) }, "decoded")
		end,
	})
end

REGISTRATIONS["spec-timings"] = function(harness: Verify.Harness, prefix: string): ()
	local idPrefix = prefix
	prefix ..= "spec-timings::"
	harness:case(prefix .. "spec-timings: cases are grouped by spec in first-seen order", {
		id = idPrefix .. "spec-timings: cases are grouped by spec in first-seen order",
		run = function(test: Verify.Context): ()
			local outcome = decode(
				[[{"execution": {"report": {"results": [{"source": "tests/a.verify.luau", "durationMicros": 1500}, {"source": null, "durationMicros": 10}, {"source": "tests/a.verify.luau", "durationMicros": 500}]}}}]]
			)
			Verify.expect(specTable(specRows(outcome)))
				:toBe("spec\tcases\tcases_ms\ntests/a.verify.luau\t2\t2\nunknown\t1\t0.01\n")
		end,
	})
	harness:case(prefix .. "spec-timings: an outcome without results is refused", {
		id = idPrefix .. "spec-timings: an outcome without results is refused",
		run = function(test: Verify.Context): ()
			local ok = pcall(specRows, decode([[{"execution": {}}]]))
			Verify.expect(not ok):toBeTrueWith("an outcome without results was accepted")
		end,
	})
end

local function registerNone(harness: Verify.Harness, prefix: string): () end
REGISTRATIONS.run = function(harness: Verify.Harness, prefix: string): ()
	local idPrefix = prefix
	prefix ..= "run::"
	harness:case(prefix .. "run: an invalid internal timing policy fails before workloads start", {
		id = idPrefix .. "run: an invalid internal timing policy fails before workloads start",
		run = function(test: Verify.Context): ()
			local environment = Run.environment()
			environment.FACET_PERF_TIMING = "invalid"
			local result = Run.capture({ Run.lute(), "run", "tools/facet", "perf", "run" }, { env = environment })
			Verify.expect(result.code):toBe(1)
			expectContains({ result.stdout }, "FACET_PERF_TIMING must be true or false")
		end,
	})
end
REGISTRATIONS.baseline = registerNone
REGISTRATIONS["prove-gate"] = registerNone
REGISTRATIONS.memory = registerNone
REGISTRATIONS.profile = registerNone
REGISTRATIONS.footprint = function(harness: Verify.Harness, prefix: string): ()
	local idPrefix = prefix
	prefix ..= "footprint::"
	local counts = [[{"instances":1,"connections":2,"holdings":3}]]
	local report = Json.decode(
		[[{"schema":"facet-perf-footprint/1","samples":[{"name":"Button","idle":]]
			.. counts
			.. [[,"active":]]
			.. counts
			.. [[,"teardown":{"instances":0,"connections":0,"holdings":0}}]}]]
	)
	harness:case(prefix .. "footprint: counts must be complete, bounded and released", {
		id = idPrefix .. "footprint: counts must be complete, bounded and released",
		run = function(test: Verify.Context): ()
			Verify.expect(Footprint.check(report, Json.decode([[{"Button":]] .. counts .. "}"))):toEqual({})
			Verify.expect(
				#Footprint.check(report, Json.decode([[{"Button":{"instances":0,"connections":2,"holdings":3}}]])) > 0
			)
				:toBeTrueWith("resource growth passed")
			Verify.expect(#Footprint.check(report, Json.decode([[{"Missing":]] .. counts .. "}")) > 0)
				:toBeTrueWith("missing control passed")
			Verify.expect(#Footprint.check(Json.decode("{}"), Json.decode("{}")) > 0)
				:toBeTrueWith("empty report passed")
		end,
	})
end
REGISTRATIONS["prove-memory-gate"] = registerNone
REGISTRATIONS["prove-retained-memory"] = function(harness: Verify.Harness, prefix: string): ()
	harness:case(prefix .. "prove-retained-memory::confirm only apparent growth in unchanged pairs", function(test)
		local reference: { Retained.Reading } = {}
		local unchanged: { Retained.Reading } = {}
		local leaking: { Retained.Reading } = {}
		local mounted = { 675, 781, 715 }
		for round, baseline in { 587, 675, 611 } do
			reference[round] = { mounted = baseline, teardown = 0 }
			unchanged[round] = { mounted = mounted[round], teardown = 0 }
			leaking[round] = { mounted = baseline, teardown = 100 }
		end
		test:expect(Retained.unchangedRounds(Retained.compare(reference, reference))):toBe(3)
		test:expect(Retained.unchangedRounds(Retained.compare(reference, unchanged))):toBe(6)
		test:expect(Retained.unchangedRounds(Retained.compare(reference, leaking))):toBe(6)
		for round = 4, 6 do
			reference[round] = { mounted = 700, teardown = 0 }
			unchanged[round] = { mounted = 700, teardown = 0 }
			leaking[round] = { mounted = 700, teardown = 100 }
		end
		test:expect(Retained.compare(reference, unchanged)[1].regressed):toBe(false)
		test:expect(Retained.compare(reference, leaking)[2].regressed):toBe(true)
	end)
end
REGISTRATIONS.affected = function(harness: Verify.Harness, prefix: string)
	prefix ..= "affected::"
	harness:case(prefix .. "paired performance input coverage", function(context)
		for _, path in
			{
				"src/ui/control.luau",
				"bench/scenarios.luau",
				"bench/paired_workload.luau",
				"examples/themes/data.json",
				"tests/lib/native_engine.luau",
				"tests/behavior.verify.luau",
				"pkg.lock.luau",
				"pkg.luau",
				"tools/facet/lib/perf_retained.luau",
				"tools/engine/retained_memory_proof.luau",
				"eval/data.json",
				"rokit.toml",
				".luaurc",
				"default.project.json",
				".github/workflows/ci.yml",
				"future/code.luau",
				"src/vendor/compose/README.md",
			}
		do
			context:expect(Inputs.affects(path)):toBeTrueWith(path)
		end
		for _, path in { "README.md", "docs/guide/components.md", "skills/use-facet/SKILL.md", "AGENTS.md" } do
			context:expect(not Inputs.affects(path)):toBeTrueWith(path)
		end
	end)
	harness:case(prefix .. "a path the selector cannot prove irrelevant runs paired performance", function(context)
		for _, path in
			{
				".gitattributes",
				"stylua.toml",
				"assets/themes/pixel-quest/atlas.png",
				"package/facet-package.json",
				".github/workflows/release.yml",
				"future/data.json",
			}
		do
			context:expect(Inputs.affects(path)):toBeTrueWith(path)
		end
		for _, path in { "LICENSE", "CHANGELOG.md", ".github/PULL_REQUEST_TEMPLATE.md" } do
			context:expect(not Inputs.affects(path)):toBeTrueWith(path)
		end
	end)
	harness:case(prefix .. "merged document-only changes still skip paired performance", function(context)
		local merged: { [string]: { string } } = {
			["1ad6730a7"] = { "README.md", "docs/performance/facet-vs-bare.md" },
			["a4ed66638"] = { "docs/guide/README.md", "docs/guide/examples.md", "docs/guide/made-with-facet.md" },
			["e0620add7"] = {
				"docs/reference/nodes/Map.md",
				"docs/reference/nodes/Tasks.collection-detail.md",
				"skills/use-facet/SKILL.md",
			},
			["d657ec8e8"] = { "CHANGELOG.md" },
		}
		for name, changed in merged do
			context:expect(#Inputs.select(changed) == 0):toBeTrueWith(name)
		end
	end)
	harness:case(prefix .. "the retained heap proof follows its entry points' requires", function(context)
		local sources = Inputs.retainedSources(".")
		for _, path in
			{
				"tools/engine/retained_memory_proof.luau",
				"bench/paired_scene.luau",
				"bench/paired_workload.luau",
				"tools/facet/lib/perf_retained.luau",
				"tools/facet/lib/perf_paired.luau",
				"tools/facet/lib/json.luau",
				"tests/lib/loader.luau",
				"bench/perf_scenes.luau",
				"pkg.lock.luau",
			}
		do
			context:expect(table.find(sources, path) ~= nil):toBeTrueWith(path)
		end
		for _, path in sources do
			context
				:expect(string.sub(path, 1, 4) ~= "src/" and string.sub(path, 1, 9) ~= "examples/")
				:toBeTrueWith(path)
		end
	end)
	harness:case(prefix .. "merged changes to the retained heap proof's requires run the proof", function(context)
		local sources = Inputs.retainedSources(".")
		local merged: { [string]: { changed: { string }, expected: { string } } } = {
			["#398"] = {
				changed = { "bench/authoring_motion.luau", "bench/perf_runner.luau", "bench/perf_scenes.luau" },
				expected = { "bench/perf_runner.luau", "bench/perf_scenes.luau" },
			},
			["#314"] = {
				changed = { "bench/comparison/measure.luau", "bench/native_app.luau", "src/ui/drag_session.luau" },
				expected = { "bench/native_app.luau" },
			},
			["#384"] = {
				changed = { "CHANGELOG.md", "tests/lib/loader.luau", "src/init.luau" },
				expected = { "tests/lib/loader.luau" },
			},
			["#402"] = {
				changed = { "tools/facet/lib/cli.luau", "tools/facet/lib/files.luau" },
				expected = { "tools/facet/lib/files.luau" },
			},
			["#407"] = {
				changed = { "bench/comparison/surfaces.luau", "tools/facet/lib/json.luau", "src/init.luau" },
				expected = { "tools/facet/lib/json.luau" },
			},
			["#564"] = { changed = { "src/ui/nav_radial_sectors.luau" }, expected = {} },
			["#495"] = { changed = { "docs/guide/examples.md" }, expected = {} },
		}
		for name, case in merged do
			context:expect({ [name] = Inputs.select(case.changed, sources) }):toEqual({ [name] = case.expected })
		end
	end)
end

REGISTRATIONS.publish = function(harness: Verify.Harness, prefix: string)
	harness:case(prefix .. "publish::records pr medians and renders the change from the paired base", function(context)
		local Publish = require("../lib/perf_publish")
		local root = Files.temporaryDirectory("facet-perf-publish-")
		local function paired(name: string, p50: number, base: number): string
			local directory = Files.join(root, name)
			Files.makeDirectory(directory)
			local rows = {}
			for round = 1, 3 do
				for _, label in { "base", "pr" } do
					table.insert(
						rows,
						`\{"label": "{label}", "round": {round}, "row": \{"scene": "settings", "status": "ok", "p50": {if label
								== "base"
							then base
							else p50}, "p95": {p50 * 2}, "memory": \{"mountedKb": 100}}}`
					)
				end
			end
			Files.write(Files.join(directory, "scenes.jsonl"), table.concat(rows, "\n") .. "\n")
			Files.write(
				Files.join(directory, "bench-pr-1.json"),
				`\{"results": [\{"name": "churn", "p50_ms": {p50 / 10}, "p95_ms": {p50 / 5}}, \{"name": "zz-yardstick-cpu", "p50_ms": 1, "p95_ms": 1}]}`
			)
			return directory
		end
		local out = Files.join(root, "published")
		context:expect(Publish.run(out, "aaaaaaaaaaaa", "2026-10-24", { paired("first", 2, 2) })):toBe(0)
		context:expect(Publish.run(out, "bbbbbbbbbbbb", "2026-10-25", { paired("second", 1.1, 1) })):toBe(0)
		local readme = Files.read(Files.join(out, "README.md"))
		context:expect(string.find(readme, "| settings | 1.1000 | 2.2000 | 100 | +10.0% |", 1, true) ~= nil):toBe(true)
		context:expect(string.find(readme, "| churn | 0.1100 | 0.2200 | -45.0% |", 1, true) ~= nil):toBe(true)
		context:expect(string.find(readme, "zz-yardstick-cpu", 1, true) == nil):toBe(true)
		context:expect(string.find(readme, "xychart-beta", 1, true) ~= nil):toBe(true)
		local image = Files.read(Files.join(out, "summary.svg"))
		context:expect(string.find(image, ">settings<", 1, true) ~= nil):toBe(true)
		context:expect(string.find(image, "+10.0%", 1, true) ~= nil):toBe(true)
		context:expect(Publish.run(out, "c", "2026-10-26", { Files.join(root, "missing") })):toBe(1)
	end)
end

return {}
