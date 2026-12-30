--!strict
local process = require("@std/process")
local task = require("@std/task")
local Lute = require("@verify/src/lute")
local Devices = require("./devices")
local Actions = require("./actions")
local QA = require("./qa")
local Options = require("./play_options")
type HostOptions = Options.HostOptions
type DevicePerf = Options.DevicePerf
type Host = Options.Host

local ROOT_NAME = Options.ROOT_NAME
local PROBE = Options.PROBE
local ensure = Options.ensure
local simulatorCode = Options.simulatorCode

local function open(options: HostOptions): Host
	ensure(options.outputs)
	ensure(options.captures)
	local build = options.outputs .. "/build"
	ensure(build)
	local placePath = build .. "/play.rbxlx"
	local lines: { string } = {}
	local shots: { QA.Shot } = {}
	local built = false
	local timings: { [string]: number } = {}
	local buildProblem: string? = nil
	local launched: Lute.StudioLaunched? = nil
	local launchProblem: string? = nil
	local current: { device: string, qa: QA.QA, navigation: Actions.Navigation? }? = nil
	local playing = false
	local perf: { [string]: DevicePerf } = {}

	local function probe(qa: QA.QA, fields: { [string]: unknown }, required: boolean?): { [string]: unknown }?
		local ok, value = pcall(function(): unknown
			return qa:call("perf", fields)
		end)
		if not ok and required then
			error(value, 0)
		end
		return if ok and type(value) == "table" then value :: { [string]: unknown } else nil
	end

	local function finishDevice(): boolean
		if options.performance == false and not options.reusePlay then
			return false
		end
		local active = current
		if active ~= nil and perf[active.device] ~= nil then
			local record = perf[active.device]
			if active.navigation == nil then
				record.returned = false
				record.returnProblem = "the initial interface did not settle; root navigation was not captured"
				return false
			end
			local ok, returned, detail = pcall(function()
				return Actions.returnToRoot(active.qa, active.navigation)
			end)
			record.returned = ok and returned == true
			record.returnProblem = if record.returned then nil else if ok then detail else tostring(returned)
			if ok and record.returned and options.performance ~= false then
				active.qa:sleep(5)
				record.final = probe(active.qa, { action = "idle", seconds = 2 })
			end
			return ok and record.returned == true
		end
		return false
	end
	local problems: { [string]: string } = {}

	local function log(line: string)
		if not options.quiet then
			print(line)
		end
		table.insert(lines, line)
	end

	local function session(): Lute.StudioSession
		return (launched :: Lute.StudioLaunched).session
	end

	local function stopPlay()
		local started = os.clock()
		if playing and launched ~= nil then
			local response = session().play(false)
			if not response.ok then
				log("play: stopping play failed: " .. tostring(response.detail))
			end
			playing = false
			if options.performance ~= false then
				task.wait(2)
			end
		end
		timings.stop = (timings.stop or 0) + os.clock() - started
	end

	local function buildPlace(): (boolean, string?)
		local started = os.clock()
		local project = options.workspace .. "/" .. (options.project or "default.project.json")
		local output = options.basePlace or build .. "/game.rbxlx"
		if options.basePlace == nil then
			local result = process.run({ "rojo", "build", project, "-o", output }, { cwd = options.workspace })
			if not result.ok then
				buildProblem = "rojo build failed: " .. result.stderr .. result.stdout
				return false, buildProblem
			end
		end
		local ok, problem = pcall(function(): boolean
			Lute.place.build({
				output = placePath,
				basePlace = output,
				roots = {},
				modules = { PROBE },
				rootName = ROOT_NAME,
			})
			return true
		end)
		if not ok then
			buildProblem = "the probe could not be mounted: " .. tostring(problem)
			return false, buildProblem
		end
		built = true
		timings.build = os.clock() - started
		return true, nil
	end

	local function start(device: Devices.Device): QA.QA
		if not built then
			error("blocked: the workspace did not build: " .. tostring(buildProblem), 0)
		end
		if launched == nil and launchProblem == nil then
			local started = os.clock()
			local opened, problem = Lute.studio.launch({
				place = placePath,
				directory = options.outputs .. "/studio",
				runSeconds = 3600,
				callSeconds = 120,
				launchSeconds = 240,
			})
			launched = opened
			timings.launch = os.clock() - started
			launchProblem = problem
			if opened ~= nil then
				log(("play: Studio %d opened %s"):format(opened.pid, opened.name))
			end
		end
		if launched == nil then
			error("blocked: Studio is not available: " .. tostring(launchProblem), 0)
		end
		local previous = current
		local resetStarted = os.clock()
		local returned = finishDevice()
		timings.reset = (timings.reset or 0) + os.clock() - resetStarted
		local reused = returned
			and options.reusePlay == true
			and playing
			and previous ~= nil
			and previous.qa.device.mode ~= "gamepad"
			and device.mode ~= "gamepad"
		if not reused then
			stopPlay()
		end
		current = nil
		local setupStarted = os.clock()
		local simulated = session().execute(if reused then "Client" else "Edit", simulatorCode(device))
		if not simulated.ok then
			error("the device simulator did not accept " .. device.preset .. ": " .. tostring(simulated.detail), 0)
		end
		timings.setup = (timings.setup or 0) + os.clock() - setupStarted
		if not reused then
			local playCall = os.clock()
			local started = session().play(true)
			timings.play = (timings.play or 0) + os.clock() - playCall
			if not started.ok then
				error("play did not start: " .. tostring(started.detail), 0)
			end
		end
		playing = true
		local playStarted = os.clock()
		local context: QA.Context = {
			session = session(),
			probe = Lute.place.moduleExpression(PROBE, ROOT_NAME),
			probeRoot = ('game:GetService("ReplicatedStorage"):WaitForChild(%q)'):format(ROOT_NAME),
			outputs = options.outputs,
			captures = options.captures,
			scratch = options.outputs .. "/raw-captures",
			shots = shots,
			log = log,
		}
		local qa = QA.create(context, device)
		local deadline = os.clock() + 120
		local ready: { [string]: unknown }? = nil
		local lastProblem = ""
		while os.clock() < deadline do
			local ok, value = pcall(function(): unknown
				return qa:call("ping")
			end)
			if ok and type(value) == "table" then
				ready = value :: { [string]: unknown }
				break
			end
			lastProblem = tostring(value)
			task.wait(1)
		end
		if ready == nil then
			error("the client did not become ready: " .. lastProblem, 0)
		end
		local settle = os.clock() + 20
		while os.clock() < settle do
			local value = qa:call("ping")
			if QA.viewportReady(value) and QA.interfaceMounted(value, options.requireInterface) then
				break
			end
			task.wait(0.5)
		end
		if options.performance ~= false then
			task.wait(2)
		end
		local final = qa:call("ping")
		local fields: { [string]: unknown } = if type(final) == "table" then final :: { [string]: unknown } else {}
		if not QA.viewportReady(fields) then
			error("blocked: Studio has no rendered viewport; wake and maximize the window before evaluating", 0)
		end
		if options.requireInterface and not QA.interfaceMounted(fields, true) then
			local errors = if type(fields.errors) == "table" then fields.errors :: { unknown } else {}
			local first = errors[1]
			qa.mountProblem = "interface did not mount; dependent steps stopped"
				.. (if type(first) == "string" then "; client error: " .. first else "")
			current = { device = device.id, qa = qa }
			return qa
		end
		local viewport: { [string]: unknown } = if type(fields.viewport) == "table"
			then fields.viewport :: { [string]: unknown }
			else {}
		qa.viewport = {
			width = tonumber(viewport.screenWidth) or 0,
			height = tonumber(viewport.screenHeight) or 0,
		}
		log(
			("play: %s ready, screen %dx%d, inputs %s"):format(
				device.id,
				qa.viewport.width,
				qa.viewport.height,
				Lute.encode(fields.inputs)
			)
		)
		local portrait = qa.viewport.height > qa.viewport.width
		if device.orientation == "portrait" and not portrait then
			error("the screen is not in portrait; the game must allow portrait on phones", 0)
		elseif device.orientation == "landscape" and portrait then
			error("the screen is not in landscape", 0)
		end
		local prepared, inputProblem = Actions.prepareInput(qa)
		if not prepared then
			error("input preparation failed: " .. inputProblem, 0)
		end
		local settleCalled = os.clock()
		local settled = probe(qa, {
			action = "settle",
			quiet = if options.performance == false then 0.1 else 1,
			limit = 20,
			compareLegacy = options.compareMount == true,
		}, true)
		local record: DevicePerf = { screens = {}, mount = settled }
		if settled ~= nil and type(settled.seconds) == "number" then
			record.mountSeconds = settleCalled - playStarted + (settled.seconds :: number)
			if type(settled.legacySeconds) == "number" then
				record.legacyMountSeconds = settleCalled - playStarted + (settled.legacySeconds :: number)
			end
			if settled.timedOut == true then
				log("play: " .. device.id .. " mount hit the 20-second settle limit")
			end
		end
		local navigation = if settled ~= nil and settled.timedOut == false then Actions.captureRoot(qa) else nil
		if options.performance ~= false then
			record.idle = probe(qa, { action = "idle", seconds = 2.5 }, true)
		end
		timings.ready = (timings.ready or 0) + os.clock() - playStarted
		perf[device.id] = record
		current = { device = device.id, qa = qa, navigation = navigation }
		return qa
	end

	local function enter(id: string): QA.QA
		local active = current
		if active ~= nil and active.device == id then
			return active.qa
		end
		local known = problems[id]
		if known ~= nil then
			error("blocked: " .. known, 0)
		end
		local ok, result = pcall(start, Devices.get(id))
		if not ok then
			problems[id] = tostring(result)
			current = nil
			error(tostring(result), 0)
		end
		return result :: QA.QA
	end

	local function measure(device: string, screen: string, body: () -> ())
		local active = current
		local record = perf[device]
		if active == nil or active.device ~= device or record == nil then
			body()
			return
		end
		probe(active.qa, { action = "begin" })
		local ok, problem = pcall(function(): boolean
			body()
			return true
		end)
		local ended = probe(active.qa, { action = "end" })
		if ended ~= nil then
			record.screens[screen] = ended
		end
		if not ok then
			error(problem, 0)
		end
	end

	local function close()
		if options.performance ~= false then
			finishDevice()
		end
		stopPlay()
		local opened = launched
		if opened == nil then
			return
		end
		if options.keep then
			log("play: keeping Studio " .. opened.name)
			return
		end
		local closeStarted = os.clock()
		local closed = opened.close()
		timings.teardown = os.clock() - closeStarted
		if not closed.session.acknowledged then
			log("play: Studio cleanup was not acknowledged: " .. tostring(closed.session.detail))
		end
		if #closed.survivors > 0 then
			log("play: Studio processes survived cleanup: " .. table.concat(closed.survivors, ","))
		end
		launched = nil
	end

	return {
		build = buildPlace,
		enter = enter,
		close = close,
		log = log,
		lines = lines,
		timings = timings,
		shots = shots,
		measure = measure,
		perf = perf,
	}
end

return { open = open }
