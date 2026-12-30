--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local engineLib = require("./lib/native_engine")
local expect = Verify.expect
local find = Nodes.find
type Band = { lower: number, upper: number }
type Options = { engine: engineLib.Engine?, preferred: Enum.PreferredInput? }
local function world(spec: Nodes.Fields, options: Options?)
	local o: Options = options or {}
	local engine = o.engine or engineLib.new()
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local gui, input = engine.new("GuiService"), engine.new("UserInputService")
	local E = engine.types.Enum
	engine.environment.poke(input, "PreferredInput", o.preferred or E.PreferredInput.KeyboardAndMouse)
	engine.environment.fakeOn(input, "GetLastInputType", function()
		return E.UserInputType.MouseMovement
	end)
	local held: { [string]: boolean } = {}
	engine.environment.fakeOn(input, "IsKeyDown", function(_: unknown, key: Enum.KeyCode)
		return held[key.Name] == true
	end)
	engine.environment.fakeOn(input, "IsGamepadButtonDown", function(_: unknown, _pad: unknown, key: Enum.KeyCode)
		return held[key.Name] == true
	end)
	local UI = Facet.controls(runtime, {
		types = engine.types,
		services = { GuiService = gui, UserInputService = input },
		guiService = gui,
	})
	local commits: { string } = {}
	local visible = Compose.cell(true)
	local merged: { [string]: unknown } = {}
	Nodes.merge(merged, spec)
	merged.min = merged.min or 0
	merged.max = merged.max or 100
	if merged.range and merged.value == nil then
		merged.value = Compose.cell({ lower = 20, upper = 60 })
	elseif merged.value == nil then
		merged.value = Compose.cell(50)
	end
	if merged.onCommit == nil then
		merged.onCommit = function(value: number | Band, info: { thumb: string }?)
			local text = if type(value) == "table" then `{value.lower}-{value.upper}` else tostring(value)
			table.insert(commits, if info then `{info.thumb}:{text}` else text)
		end
	end
	local screen = engine.new("ScreenGui")
	local props = merged
	local stop = runtime.mount(function()
		return Facet.host(runtime).Frame({
			Name = "Host",
			Compose.show(visible, function()
				return Nodes.named(UI.Slider "Vol", props)
			end),
		})
	end, screen)
	local node = Nodes.get(screen, "Vol", "Frame")
	local track = Nodes.get(node, "Track", "Frame")
	engine.environment.poke(
		track,
		"AbsoluteSize",
		engine.types.Vector2.new(if merged.axis == "y" then 44 else 200, if merged.axis == "y" then 200 else 44)
	)
	engine.environment.poke(track, "AbsolutePosition", engine.types.Vector2.new(0, 0))
	return {
		engine = engine,
		runtime = runtime,
		gui = gui,
		input = input,
		held = held,
		E = E,
		commits = commits,
		visible = visible,
		value = Nodes.fixtures().cell(merged.value),
		screen = screen,
		stop = stop,
		node = node,
		track = track,
	}
end
type World = typeof(world(error("type only")))
local function v(w: World, x: number, y: number)
	return w.engine.types.Vector2.new(x, y)
end
local function action(w: World, name: string): InputAction?
	for _, child in w.screen:GetChildren() do
		if child:IsA("InputContext") and child.Enabled then
			local found = child:FindFirstChild(name)
			if found then
				return Nodes.as(found, "InputAction")
			end
		end
	end
	return nil
end
local function press(w: World, name: string): boolean
	local found = action(w, name)
	if found == nil then
		return false
	end
	Nodes.fire(found.Pressed)
	Nodes.fire(found.Released)
	return true
end
local function bindings(w: World, name: string): string
	local found = action(w, name)
	local keys = {}
	for _, binding in if found then found:GetChildren() else {} do
		table.insert(keys, Nodes.as(binding, "InputBinding").KeyCode.Name)
	end
	table.sort(keys)
	return table.concat(keys, " ")
end
local function drag(w: World, node: Frame, from: Vector2, to: { Vector2 }?)
	local detector = assert(node:FindFirstChildWhichIsA("UIDragDetector"))
	Nodes.fire(detector.DragStart, from)
	local points: { Vector2 } = to or {}
	for _, point in points do
		Nodes.fire(detector.DragContinue, point)
	end
	Nodes.fire(detector.DragEnd)
end
local function band(w: World): Band
	local value = w.value:peek()
	assert(type(value) == "table", "the value is not a band")
	local fields = Nodes.fields(value)
	local lower, upper = fields.lower, fields.upper
	assert(type(lower) == "number" and type(upper) == "number")
	return { lower = lower, upper = upper }
end
local function pair(w: World): string
	local value = band(w)
	return `{value.lower}/{value.upper}`
end

return {
	expect = expect,
	find = find,
	world = world,
	v = v,
	action = action,
	press = press,
	bindings = bindings,
	drag = drag,
	band = band,
	pair = pair,
}
