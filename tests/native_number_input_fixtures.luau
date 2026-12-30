--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local engineLib = require("./lib/native_engine")
local pointerInput = require("./lib/pointer_input")
local expect = Verify.expect
local function find(root: Instance, path: string): Instance?
	local at: Instance? = root
	for name in string.gmatch(path, "[^/]+") do
		if at == nil then
			return nil
		end
		local found: Instance? = nil
		for _, child in at:GetChildren() do
			if child.Name == name then
				found = child
				break
			end
		end
		at = found
	end
	return at
end
local function foundationEnded(): number
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local gui, input = engine.new("GuiService"), engine.new("UserInputService")
	engine.environment.poke(input, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
	local UI = Facet.controls(runtime, {
		types = engine.types,
		services = { GuiService = gui, UserInputService = input },
		guiService = gui,
	})
	local stop = runtime.mount(function()
		return Facet.host(runtime).Frame({ UI.Button "Plain" { label = "Plain" } })
	end, engine.new("ScreenGui"))
	local count = engineLib.connections(input.InputEnded)
	stop()
	runtime:dispose()
	return count
end
type NumberOptions = {
	read draft: string?,
	read number: number?,
	read pointer: boolean?,
	read [string]: unknown,
}
local function numberWorld(spec: NumberOptions?)
	local o: NumberOptions = spec or {}
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local gui, input = engine.new("GuiService"), engine.new("UserInputService")
	engine.environment.poke(input, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
	local pointerHost = if o.pointer then pointerInput.parent(engine) else nil
	local UI = Facet.controls(runtime, {
		types = engine.types,
		services = { GuiService = gui, UserInputService = input },
		guiService = gui,
		inputParent = pointerHost,
	})
	local commits: { { value: number, reason: string } } = {}
	local changes: { string } = {}
	local draft = Compose.cell(o.draft or "3")
	local number = Compose.cell(o.number or 3)
	local visible = Compose.cell(true)
	local props: Facet.NumberInputCellProps = {
		value = draft,
		numericValue = number,
		onCommit = function(value: number, reason: string)
			table.insert(commits, { value = value, reason = reason })
		end,
		onChange = function(text: string)
			table.insert(changes, text)
			draft:set(text)
		end,
	}
	for key, entry in o do
		if key ~= "draft" and key ~= "number" and key ~= "pointer" then
			Nodes.merge(props, { [key] = entry })
		end
	end
	local screen = engine.new("ScreenGui")
	local stop = runtime.mount(function()
		return Facet.host(runtime).Frame({
			Name = "Host",
			Compose.show(visible, function()
				return UI.NumberInput "Laps"(props)
			end),
		})
	end, screen)
	local node = assert(find(screen, "Host/Laps"))
	return {
		engine = engine,
		runtime = runtime,
		input = input,
		pointerHost = pointerHost,
		E = engine.types.Enum,
		draft = draft,
		number = number,
		commits = commits,
		changes = changes,
		visible = visible,
		screen = screen,
		stop = stop,
		node = node,
		field = Nodes.as(if node:IsA("TextBox") then node else find(node, "Input/Field"), "TextBox"),
	}
end
type World = typeof(numberWorld())
local function editAndCommit(w: World, text: string)
	w.field:CaptureFocus()
	w.field.Text = text
	w.field:ReleaseFocus(true)
end
local function press(w: World, name: string)
	Nodes.fire(Nodes.as(find(w.node, "Input/" .. name), "TextButton").Activated)
end

return {
	expect = expect,
	find = find,
	foundationEnded = foundationEnded,
	numberWorld = numberWorld,
	editAndCommit = editAndCommit,
	press = press,
}
