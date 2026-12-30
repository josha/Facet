--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
local Facet = require("../src")
local Roblox = require("./lib/native_engine").types
local engineLib = require("./lib/native_engine")
local Compose: ComposeModule = Facet.Compose
local expect = Verify.expect
local Color3 = Roblox.Color3
local V2 = Roblox.Vector2.new
local colorValue = require("../src/ui/color_value")({ Color3 = Color3, BrickColor = Roblox.BrickColor })
local function hex(c: Color3): string
	return if c == nil then "nil" else colorValue.hex(c)
end
local deep = Nodes.find
local function under(root: Instance, path: string): Instance?
	local at: Instance? = root
	for name in string.gmatch(path, "[^/]+") do
		if at == nil then
			return nil
		end
		at = deep(at, name)
	end
	return at
end
local function caller(initial: Color3, accept: boolean?): (Facet.Value<Color3>, { Color3 }, (Color3) -> ())
	local cell = Compose.cell(initial)
	local seen: { Color3 } = {}
	return cell,
		seen,
		function(next: Color3)
			table.insert(seen, next)
			if accept ~= false then
				cell:set(next)
			end
		end
end
type WorldOptions = {
	tenFoot: boolean?,
	preferred: Enum.PreferredInput?,
	theme: typeof(require("@repo/tools/typecheck/aliases").ThemePackage)?,
	build: ((FacetControls, RobloxHost) -> Instance)?,
}
local function world(spec: typeof(require("@repo/tools/typecheck/aliases").ColorPickerProps), options: WorldOptions?)
	local o: WorldOptions = options or {}
	local engine: engineLib.Engine = engineLib.new()
	local E = engine.types.Enum
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	if o.tenFoot then
		engine.environment.fakeOn(gui, "IsTenFootInterface", function()
			return true
		end)
	end
	local input = engine.new("UserInputService")
	engine.environment.poke(input, "PreferredInput", o.preferred or E.PreferredInput.KeyboardAndMouse)
	engine.environment.fakeOn(input, "IsKeyDown", function()
		return false
	end)
	engine.environment.fakeOn(input, "IsGamepadButtonDown", function()
		return false
	end)
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)

	local types = engine.types
	local UI: FacetControls = Facet.controls(runtime, {
		types = types,
		services = { GuiService = gui, UserInputService = input },
		guiService = gui,
		theme = o.theme,
	})
	local target = engine.new("Folder")
	local Host = Facet.host(runtime)
	local stop, screen = Nodes.mount(runtime, function()
		return Host.ScreenGui {
			Host.Frame "Col" {
				if o.build then o.build(UI, Host) else UI.ColorPicker "P"(spec),
				UI.Button "Other" { label = "Other" },
			},
		}
	end, target, "ScreenGui")
	local root = deep(screen, "P")
	local w = {
		engine = engine,
		runtime = runtime,
		gui = gui,
		input = input,
		screen = screen,
		E = E,
		UI = UI,
		root = root,
	}
	function w.find(name: string): Instance?
		return under(screen, name)
	end
	function w.attr(name: string): unknown
		return assert(root):GetAttribute(name)
	end
	function w.level(name: string): number
		return assert(tonumber(w.attr(name)))
	end
	local function whole(name: string): number
		return math.floor(w.level(name) + 0.5)
	end
	function w.hsv(): string
		return `{whole("hue")},{whole("saturation")},{whole("brightness")}`
	end
	function w.open()
		Nodes.fire(Nodes.as(w.find("Well"), "TextButton").Activated)
	end
	function w.cells(name: string?): { GuiButton }
		local grid = Nodes.as(w.find(name or "Swatches"), "Frame")
		local out: { GuiButton } = {}
		for _, child in grid:GetChildren() do
			if child:IsA("GuiButton") and child.Name ~= "LayoutUnit" then
				table.insert(out, child)
			end
		end
		table.sort(out, function(a: { LayoutOrder: number }, b: { LayoutOrder: number })
			return a.LayoutOrder < b.LayoutOrder
		end)
		return out
	end
	function w.action(name: string): InputAction?
		for _, context in screen:GetChildren() do
			if context:IsA("InputContext") and context.Enabled then
				local found = context:FindFirstChild(name)
				if found then
					return Nodes.as(found, "InputAction")
				end
			end
		end
		return nil
	end
	function w.press(name: string, count: number?): number
		local pressed = 0
		for _ = 1, count or 1 do
			local found = w.action(name)
			if found then
				Nodes.fire(found.Pressed)
				Nodes.fire(found.Released)
				pressed += 1
			end
		end
		return pressed
	end
	function w.size(node: Instance?, width: number, height: number, x: number?, y: number?)
		w.engine.environment.poke(assert(node), "AbsoluteSize", V2(width, height))
		w.engine.environment.poke(assert(node), "AbsolutePosition", V2(x or 0, y or 0))
	end
	function w.typeInto(field: TextBox, text: string)
		field:CaptureFocus()
		field.Text = text
		field:ReleaseFocus(true)
	end
	function w.stop()
		stop()
		runtime:dispose()
	end
	return w
end

return {
	Compose = Compose,
	expect = expect,
	Color3 = Color3,
	V2 = V2,
	hex = hex,
	deep = deep,
	under = under,
	caller = caller,
	world = world,
}
