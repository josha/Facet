--!strict

local process = require("@std/process")
local Verify = require("@verify/src/core")
local Lute = require("@verify/src/lute")
local Paired = require("../facet/lib/perf_paired")
local Retained = require("../facet/lib/perf_retained")
local Json = require("../facet/lib/json")
local Files = require("../facet/lib/files")
local Run = require("../facet/lib/run")

local out = process.args[2] or "artifacts/perf-paired-retained-calibration"
local scenes = if process.args[3] ~= nil then string.split(process.args[3], ",") else Paired.SCENES
for _, scene in scenes do
	assert(table.find(Paired.SCENES, scene), `unknown paired scene {scene}`)
end
Files.makeDirectory(out)
local harness = Verify.createHarness({ source = "retained-memory-calibration", now = os.clock })
for _, scene in scenes do
	harness:case(scene, function(context)
		local reference: { Retained.Reading } = {}
		local unchanged: { Retained.Reading } = {}
		local leaking: { Retained.Reading } = {}
		local holding: { Retained.Reading } = {}
		local arms = {
			{ name = "reference", bytes = 0, mode = "kept", readings = reference },
			{ name = "unchanged", bytes = 0, mode = "kept", readings = unchanged },
			{ name = "leaking", bytes = 8 * 1024 * 1024, mode = "kept", readings = leaking },
			{ name = "holding", bytes = 8 * 1024 * 1024, mode = "released", readings = holding },
		}
		local function measure(round: number, count: number)
			for position = 1, count do
				local arm = arms[Paired.armIndex(round, position, count)]
				local result = Run.capture({
					Run.lute(),
					"run",
					"bench/paired_scene.luau",
					scene,
					"--memory-only",
					tostring(arm.bytes),
					arm.mode,
				}, { timeout = 120 })
				local path = Files.join(out, `{scene}-{round}-{arm.name}`)
				Files.write(path .. ".log", result.stdout .. result.stderr)
				context
					:expect(result.ok)
					:toBeTrueWith(`{scene} {round} {arm.name}: measurement command failed; {path}.log`)
				local row = assert(Paired.sceneRow(result.stdout), "the memory measurement returned no scene row")
				Files.write(path .. ".json", Json.pretty(row))
				context:expect(Json.field(row, "status")):toBe("ok")
				local reading, problem = Retained.read(Json.field(row, "memory"))
				local measured = assert(reading, problem)
				table.insert(arm.readings, measured)
			end
		end
		for round = 1, 3 do
			measure(round, #arms)
		end
		local leaked = Retained.compare(reference, leaking)
		local held = Retained.compare(reference, holding)
		local same = Retained.compare(reference, unchanged)
		local rounds = Retained.unchangedRounds(same)
		if rounds > #reference then
			context:attach(scene .. "-unchanged-checkpoint.json", "application/json", Json.encode(same))
			print(`{scene}: unchanged heap growth after three rounds, continuing through {rounds} paired rounds`)
			for round = #reference + 1, rounds do
				measure(round, 2)
			end
			same = Retained.compare(reference, unchanged)
		end
		context:attach(scene .. "-unchanged.json", "application/json", Json.encode(same))
		context:attach(scene .. "-leaking.json", "application/json", Json.encode(leaked))
		context:attach(scene .. "-holding.json", "application/json", Json.encode(held))
		for _, compared in same do
			context
				:expect(not compared.regressed)
				:toBeTrueWith(`{scene} {compared.metric}: unchanged arms must not flag growth after {rounds} rounds`)
		end
		for _, compared in leaked do
			if compared.metric == "teardown" then
				context
					:expect(compared.regressed)
					:toBeTrueWith(`{scene}: an 8 MiB buffer kept after teardown must flag`)
			end
		end
		for _, compared in held do
			if compared.metric == "mounted" then
				context:expect(compared.regressed):toBeTrueWith(`{scene}: an 8 MiB buffer held while mounted must flag`)
			end
		end
	end)
end
local report = harness:run({
	executor = "lute",
	environment = { proof = "unchanged-leaking-and-holding-8MiB", plantedRounds = "3", unchangedRounds = "3 or 6" },
})
print(Verify.format(report))
Lute.gate.writeReport(Files.join(out, "report.json"), `retained-memory-{os.time()}`, report)
if #scenes == 0 or report.total ~= #scenes or report.passed ~= report.total then
	process.exit(1)
end
