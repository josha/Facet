--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local overlay = require("./lib/overlay_world")
local expect = Verify.expect
type Readable = Compose.ReadOnlyValue<boolean>
type Probe = { owns: Readable, suspended: Readable }
local function world(build: (FacetControls, RobloxHost) -> Instance)
	local probe: Probe
	local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
		local env = UI.environment()
		probe = { owns = env.ownsInput, suspended = env.gameplaySuspended }
		return build(UI, Host)
	end, { motionLevel = "none" })
	return w, probe
end
local engineLib = require("./lib/native_engine")
type Press = {
	KeyCode: Enum.KeyCode?,
	UserInputType: Enum.UserInputType,
	UserInputState: Enum.UserInputState,
}
type Timed = {
	engine: engineLib.Engine,
	parent: Instance,
	input: UserInputService,
	gui: GuiService,
	owns: Readable,
	suspended: Readable,
	frame: (seconds: number?) -> (),
	settle: () -> (),
	render: () -> (),
	press: (key: string, device: string?) -> Press,
	lift: (event: Press) -> (),
	find: (name: string) -> Instance,
	action: (name: string) -> InputAction?,
	connections: () -> number,
}
local function timed(t: Verify.Context, build: (FacetControls, RobloxHost) -> Instance): Timed
	local engine = engineLib.new()
	local now = 0
	engine.clock = function(): number
		return now
	end
	local E = engine.types.Enum
	local gui = engine.new("GuiService")
	local input = engine.new("UserInputService")
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)
	local beat, draw = engine.environment.newSignal(), engine.environment.newSignal()
	local parent = engine.new("Folder")
	local runtime = Facet.Roblox.createRuntime(engine)
	local app = Facet.app({
		runtime = runtime,
		types = engine.types,
		parent = parent,
		inputParent = parent,
		motionLevel = "none",
		services = {
			GuiService = gui,
			UserInputService = input,
			RunService = Nodes.service({ Heartbeat = beat, PreRender = draw }, "RunService"),
		},
	})
	t:defer(function()
		app.dispose()
		runtime:dispose()
	end)
	local probe: Probe
	app.mount(function(): Instance
		local env = app.UI.environment()
		probe = { owns = env.ownsInput, suspended = env.gameplaySuspended }
		return build(app.UI, Facet.host(runtime))
	end)
	local function frame(seconds: number?)
		local delta = seconds or 1 / 60
		now += delta
		draw:Fire(delta)
		engine.heartbeat:Fire(delta)
		beat:Fire(delta)
	end
	return {
		engine = engine,
		parent = parent,
		input = input,
		gui = gui,
		owns = probe.owns,
		suspended = probe.suspended,
		frame = frame,
		settle = function()
			for _ = 1, 40 do
				frame()
			end
		end,
		render = function()
			draw:Fire(1 / 60)
		end,
		press = function(key: string, device: string?): Press
			local event: Press = {
				KeyCode = assert(E.KeyCode:FromName(key)),
				UserInputType = assert(E.UserInputType:FromName(device or "Keyboard")),
				UserInputState = E.UserInputState.Begin,
			}
			Nodes.fire(input.InputBegan, event, false)
			return event
		end,
		lift = function(event: Press)
			event.UserInputState = E.UserInputState.End
			Nodes.fire(input.InputEnded, event, false)
		end,
		find = function(name: string)
			return assert(parent:FindFirstChild(name, true), `Missing {name}`)
		end,
		action = function(name: string)
			return Nodes.action(parent, name)
		end,
		connections = function(): number
			return engine.environment.connectionsOf(beat) + engine.environment.connectionsOf(draw)
		end,
	}
end
local function confirm(open: BooleanCell): (FacetControls, RobloxHost) -> Instance
	return function(UI: FacetControls, Host: RobloxHost): Instance
		return UI.Dialog "Confirm" {
			isPresented = open,
			title = "Confirm",
			content = function(): Instance
				return Host.TextLabel "Line" { Text = "Line" }
			end,
		}
	end
end

return {
	expect = expect,
	world = world,
	timed = timed,
	confirm = confirm,
}
