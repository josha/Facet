--!strict
local Nodes = require("./lib/nodes")
local NativeEngine = require("./lib/native_engine")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local nativeApp = require("../bench/native_app")
	local lab = require("../examples/performance/lab/perf_lab")
	local modules = {
		sensory = require("../examples/performance/lab/sensory"),
		dataset = require("../examples/performance/lab/dataset"),
		rows = require("../examples/performance/lab/rows"),
		capture = require("../examples/performance/lab/capture"),
		workloads = require("../examples/performance/lab/workloads"),
	}
	type Extras = {
		hapticCalls: { [string]: number },
		heartbeat: RBXScriptSignal<number>,
		captureFacts: () -> { [string]: unknown },
		probe: (lab.Probe) -> (),
		setTheme: ((string) -> ())?,
	}
	local function fixture()
		local world = nativeApp()
		local hapticCalls: { [string]: number } = {}
		local hapticCapture = world.engine.environment.onCreate(function(effect)
			if effect:IsA("HapticEffect") then
				for _, method in { "Play", "Stop" } do
					world.engine.environment.fakeOn(effect, method, function()
						hapticCalls[method] = (hapticCalls[method] or 0) + 1
					end)
				end
			end
		end)
		local dispose = world.dispose
		world.dispose = function()
			hapticCapture:Disconnect()
			dispose()
		end
		local probe: lab.Probe? = nil
		local extras: Extras = {
			hapticCalls = hapticCalls,
			heartbeat = Nodes.signal(world.engine.heartbeat),
			captureFacts = function(): { [string]: unknown }
				return {
					evidenceClass = "lute",
					capturedAtIso = "2026-09-23T00:00:00Z",
					sourceStamp = "test",
					placeName = "headless",
					viewport = "800x600",
					orientation = "landscape",
					graphicsQualityLevel = "n/a",
					frameTarget = "n/a",
					studioVersion = "n/a",
					deviceLabel = "lute",
					thermalNote = "n/a",
				}
			end,
			probe = function(value: lab.Probe)
				probe = value
			end,
		}
		local context = Nodes.extend(world, extras)
		world.runtime.mount(function()
			return world.Host.ScreenGui { lab.build(context, modules) }
		end, world.target)
		return context, assert(probe)
	end

	describe("native performance lab", function()
		it("keeps the original dense row controls and keyed edits through virtual eviction", {
			id = "native_perf_lab::native performance lab::keeps the original dense row controls and keyed edits through virtual eviction",
			run = function()
				local world, probe = fixture()
				probe.select("dense-scroll", 200)
				local active = assert(probe.state().active)
				local list, models = assert(active.list), assert(active.rowModels)
				local item = assert(active.rows):peek()[1]
				local row = Nodes.as(list:FindFirstChild(tostring(item.id), true), "Frame")
				expect(row ~= nil):toBe(true)
				expect(Nodes.as(row:FindFirstChild("Portrait", true), "Frame").ClassName):toBe("Frame")
				expect(Nodes.as(row:FindFirstChild("Title", true), "TextLabel").Text):toBe(item.name)
				expect(Nodes.as(row:FindFirstChild("Detail", true), "TextLabel").Text):toBe(item.detail)
				local value = models.values[item.id]
				local checked = models.toggles[item.id]
				value:set(0.2)
				local previous = checked:peek()
				Nodes.fire(Nodes.as(row:FindFirstChild("Ready", true), "TextButton").Activated)
				Nodes.fire(
					Nodes.as(
						Nodes.as(row:FindFirstChild("Rate", true), "Frame"):FindFirstChild("Increase", true),
						"TextButton"
					).Activated
				)
				expect((checked:peek())):toBe(not previous)
				expect((value:peek())):toBe(0.25)
				Nodes.fire(Nodes.as(row:FindFirstChild("Open", true), "TextButton").Activated)
				local close = Nodes.as(world.target:FindFirstChild("close", true), "TextButton")
				expect(close ~= nil):toBe(true)
				local disclosure = assert(world.target:FindFirstChild("AlertContent", true))
				expect(Nodes.as(disclosure:FindFirstChild("Title", true), "TextLabel").Text):toBe(item.name)
				expect(Nodes.as(disclosure:FindFirstChild("Message", true), "TextLabel").Text):toBe(item.detail)
				Nodes.fire(close.Activated)
				list.CanvasPosition = world.types.Vector2.new(0, 10000)
				list.CanvasPosition = world.types.Vector2.zero
				row = Nodes.as(list:FindFirstChild(tostring(item.id), true), "Frame")
				expect(models.values[item.id]):toBe(value)
				expect(models.toggles[item.id]):toBe(checked)
				expect(
					Nodes.as(assert(row:FindFirstChild("Rate", true)):FindFirstChild("Value", true), "TextLabel").Text
				):toBe("25%")
				expect((checked:peek())):toBe(not previous)
				world.dispose()
			end,
		})

		it("runs bounded row windows and releases the previous workload on selection", {
			id = "native_perf_lab::native performance lab::runs bounded row windows and releases the previous workload on selection",
			run = function()
				local world, probe = fixture()
				probe.select("dense-scroll", 20000)
				local previous = assert(probe.state().active).list
				expect(assert(assert(probe.state().active).status):peek().retained < 30):toBe(true)
				for _ = 1, 12 do
					probe.step(1 / 60)
				end
				expect(assert(assert(probe.state().active).status):peek().retained < 30):toBe(true)
				probe.select("table-unified", 100)
				expect((Nodes.isDestroyed(assert(previous)))):toBe(true)
				probe.reset()
				expect(probe.state().selected):toBe("idle-baseline")
				expect(probe.state().playing):toBe(false)
				world.dispose()
				expect((NativeEngine.connections(world.engine.heartbeat))):toBe(0)
			end,
		})
		it("keeps the mounted workload when the capture mode or the theme changes", {
			id = "native_perf_lab::native performance lab::keeps the mounted workload when the capture mode or the theme changes",
			run = function()
				local world, probe = fixture()
				world.setTheme = function() end
				probe.select("dense-scroll-native", 300)
				local active = assert(probe.state().active)
				for _ = 1, 5 do
					world.engine.heartbeat:Fire(1 / 60)
				end
				expect(probe.state().ready):toBe(true)
				probe.clean(true)
				expect(probe.state().active):toBe(active)
				expect(probe.state().ready):toBe(true)
				probe.theme("facet-neutral")
				expect(probe.state().active):toBe(active)
				probe.step(1 / 60)
				expect(probe.state().iterations):toBe(1)
				probe.select("dense-scroll-native", 300)
				expect(probe.state().active ~= active):toBe(true)
				world.dispose()
			end,
		})

		it("exports conditioned captures and refuses missing or relabelled device facts", {
			id = "native_perf_lab::native performance lab::exports conditioned captures and refuses missing or relabelled device facts",
			run = function()
				local world, probe = fixture()
				probe.select("dense-scroll", 100)
				probe.step(1 / 60)
				local row = probe.capture()
				expect(#modules.capture.problems(row)):toBe(0)
				expect(row.rows):toBe(100)
				expect(row.datasetDigest):toBe(modules.dataset.digest(modules.dataset.build({ count = 100, seed = 1 })))
				row.viewport = nil
				expect(#modules.capture.problems(row) > 0):toBe(true)
				row.evidenceClass = "phone-physical"
				row.studioVersion = "0.732"
				expect(string.find(table.concat(modules.capture.problems(row), ";"), "retail client has none") ~= nil):toBe(
					true
				)
				world.dispose()
			end,
		})
		it("sweeps every workload and stops a ramp between iterations", {
			id = "native_perf_lab::native performance lab::sweeps every workload and stops a ramp between iterations",
			run = function()
				local world, probe = fixture()
				probe.select("idle-baseline", 20)
				probe.select("table-unified", 20)
				for _ = 1, 40 do
					probe.step(1 / 60)
				end
				local seen = {}
				for _, row in assert(assert(probe.state().active).rows):peek() do
					expect(seen[row.id]):toBe(nil)
					seen[row.id] = true
				end
				expect(#assert(assert(probe.state().active).rows):peek()):toBe(20)
				probe.sweep()
				for _ = 1, #lab.WORKLOADS do
					world.frame()
				end
				expect(probe.state().queued):toBe(0)
				expect(probe.state().captures):toBe(#lab.WORKLOADS)
				expect(probe.state().playing):toBe(false)
				probe.ramp()
				world.frame()
				expect(probe.state().rows):toBe(100)
				probe.stop()
				world.frame()
				expect(probe.state().rows):toBe(100)
				expect(probe.state().queued):toBe(0)
				world.dispose()
			end,
		})
		it("measures variable row extents and changes only the edited row model", {
			id = "native_perf_lab::native performance lab::measures variable row extents and changes only the edited row model",
			run = function()
				local world, probe = fixture()
				probe.select("variable-extents", 100)
				local before = assert(assert(probe.state().active).status):peek().extent
				probe.step(1 / 60)
				expect(assert(assert(probe.state().active).status):peek().extent > before):toBe(true)
				probe.select("edit-locality", 100)
				probe.step(1 / 60)
				local edited = 0
				for _, value in assert(assert(probe.state().active).values) do
					if value:peek() == "Edited 1" then
						edited += 1
					end
				end
				expect(edited):toBe(1)
				world.dispose()
			end,
		})
		it("drives all four native feedback arms and constructs nothing while disabled", {
			id = "native_perf_lab::native performance lab::drives all four native feedback arms and constructs nothing while disabled",
			run = function()
				local world, probe = fixture()
				probe.select("sensory-cascade", 120)
				local active = assert(probe.state().active)
				active.step()
				expect(assert(active.counters).built):toBe(0)
				expect(assert(active.counters).requests):toBe(0)
				expect(assert(active.counters).presses):toBe(32)
				assert(active.setEnabled)(true)
				active.step()
				expect(assert(active.counters).built):toBe(121)
				expect(assert(active.counters).requests):toBe(16)
				expect(world.hapticCalls.Play):toBe(16)
				expect(world.hapticCalls.Stop):toBe(121)
				for _, arm in assert(active.counters).arms do
					expect(arm.rows):toBe(120)
					expect(arm.pressesDriven):toBe(8)
				end
				expect(assert(active.counters).arms.sharedEffect.effectsBuilt):toBe(1)
				expect(assert(active.counters).arms.perLeafEffect.effectsBuilt):toBe(120)
				expect(assert(active.counters).physicalOutputMeasured):toBe(false)
				assert(active.setEnabled)(false)
				active.step()
				expect(assert(active.counters).requests):toBe(0)
				expect(assert(active.counters).built):toBe(0)
				world.dispose()
			end,
		})
	end)
end
