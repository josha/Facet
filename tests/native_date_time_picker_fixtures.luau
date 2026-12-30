--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local Facet = require("../src")
local controls = require("../src/ui")
local civil = require("../src/ui/civil_date")
local engines = require("./lib/native_engine")
local pointerInput = require("./lib/pointer_input")
local expect = Verify.expect
local TODAY: CivilDate = { year = 2026, month = 9, day = 23 }
local function clock(): CivilDate
	return TODAY
end
local function D(y: number, m: number, d: number): CivilDate
	return { year = y, month = m, day = d }
end
local function iso(d: CivilDate?): string
	if d == nil then
		return "nil"
	end
	local out = string.format("%04d-%02d-%02d", d.year, d.month, d.day)
	if d.hour ~= nil then
		out ..= string.format(" %02d:%02d", d.hour, assert(d.minute))
	end
	return out
end
local function span(cell: Facet.Value<Facet.CivilRange>): string
	local r = cell:peek()
	return `{iso(r.start)}..{iso(r.finish)}`
end
local find = Nodes.find
local function must(root: Instance, name: string): Instance
	local found = find(root, name)
	assert(found ~= nil, `nothing named {name}`)
	return found
end
local function shown(node: GuiObject): boolean
	local at: Instance? = node
	while at do
		if at:IsA("GuiObject") and at.Visible == false then
			return false
		end
		at = at.Parent
	end
	return true
end
local function recorder<T>(initial: T, accept: boolean?): (Facet.Value<T>, { T }, (T) -> ())
	local cell = Compose.cell(initial)
	local seen: { T } = {}
	return cell,
		seen,
		function(next: T)
			table.insert(seen, next)
			if accept ~= false then
				cell:set(next)
			end
		end
end
local function caller(
	initial: CivilDate?,
	accept: boolean?
): (Facet.Value<CivilDate?>, { CivilDate? }, (CivilDate?) -> ())
	return recorder(initial, accept)
end
local function rangeCaller(
	initial: Facet.CivilRange,
	accept: boolean?
): (Facet.Value<Facet.CivilRange>, { Facet.CivilRange }, (Facet.CivilRange) -> ())
	return recorder(initial, accept)
end
local PREFERRED: { [string]: string } = { pointer = "KeyboardAndMouse", touch = "Touch", pad = "Gamepad" }
type WorldOptions = {
	read input: string?,
	read tenFoot: boolean?,
	read pointer: boolean?,
	read theme: Facet.Input<Facet.ReadOnlyThemePackage>?,
	read viewport: { read w: number, read h: number }?,
}
local function world(build: (FacetControls, RobloxHost) -> Instance, options: WorldOptions?)
	local o: WorldOptions = options or {}
	local engine = engines.new()
	local gui = engine.new("GuiService")
	local input = engine.new("UserInputService")
	local E = engine.types.Enum
	engine.environment.poke(input, "PreferredInput", assert(E.PreferredInput:FromName(PREFERRED[o.input or "pointer"])))
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)
	if o.tenFoot then
		engine.environment.fakeOn(gui, "IsTenFootInterface", function()
			return true
		end)
	end
	local runtime: ComposeRuntime = Roblox.createRuntime(engine)
	local errors: { unknown } = {}
	local inputParent = if o.pointer then pointerInput.parent(engine) else nil
	local UI: FacetControls = controls(Compose, runtime, {
		types = engine.types,
		theme = o.theme,
		services = { GuiService = gui, UserInputService = input },
		inputParent = inputParent,
		onError = function(message: unknown)
			table.insert(errors, message)
		end,
	})
	local target = engine.new("Folder")
	local view = o.viewport or { w = 600, h = 900 }
	local Host = Facet.host(runtime)
	local stop, screen = Nodes.mount(runtime, function()
		local content: Instance = build(UI, Host)
		return Host.ScreenGui { content }
	end, target, "ScreenGui")
	engine.environment.poke(screen, "AbsoluteSize", engine.types.Vector2.new(view.w, view.h))
	local w = {
		engine = engine,
		gui = gui,
		input = input,
		runtime = runtime,
		screen = screen,
		E = E,
		errors = errors,
		inputParent = inputParent,
		V2 = engine.types.Vector2,
		V3 = engine.types.Vector3,
		weekStart = 1,
	}
	function w.stop()
		stop()
		runtime:dispose()
	end
	function w.picker(name: string?): Frame
		return Nodes.as(must(screen, name or "P"), "Frame")
	end
	function w.attr(key: string, name: string?): unknown
		return w.picker(name):GetAttribute(key)
	end
	function w.month(name: string?): string
		return tostring(w.attr("month", name))
	end
	function w.opener(name: string?): TextButton
		return Nodes.as(must(must(w.picker(name), "Field"), "Open"), "TextButton")
	end
	function w.open(name: string?)
		Nodes.fire(w.opener(name).Activated)
	end
	function w.panel(name: string?): GuiObject
		if w.attr("route", name) == "inline" then
			return Nodes.as(must(w.picker(name), "Calendar"), "Frame")
		end
		return Nodes.as(must(must(screen, "CalendarModal"), "Calendar"), "Frame")
	end
	function w.cellAt(i: number, k: number?, name: string?): TextButton
		return Nodes.as(must(must(must(w.panel(name), `Pane{k or 1}`), "Days"), `D{i}`), "TextButton")
	end
	function w.cellOf(d: CivilDate, k: number?, name: string?): TextButton
		local y, m = string.match(w.month(name), "^(%d+)%-(%d+)$")
		local first = civil.addMonths(D(assert(tonumber(y)), assert(tonumber(m)), 1), (k or 1) - 1)
		for i, day in civil.monthGrid(first.year, first.month, w.weekStart) do
			if civil.compare(day, d) == 0 then
				return w.cellAt(i, k, name)
			end
		end
		error(`{iso(d)} is not on pane {k or 1}`)
	end
	function w.press(name: string, within: Instance?)
		Nodes.fire(Nodes.as(must(within or screen, name), "InputAction").Pressed)
	end
	function w.enabled(name: string, within: Instance?): boolean
		return Nodes.as(must(within or screen, "Facet" .. name), "InputContext").Enabled
	end
	function w.selected(): GuiObject?
		return gui.SelectedObject
	end
	function w.select(node: GuiObject?)
		gui.SelectedObject = node
	end
	return w
end
type World = typeof(world(error("type only")))
local function mount(
	spec: typeof(require("@repo/tools/typecheck/aliases").DateTimePickerProps),
	options: WorldOptions?
): World
	local full: typeof(require("@repo/tools/typecheck/aliases").DateTimePickerProps) = table.clone(spec)
	full.clock = full.clock or clock
	local w = world(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame {
			Name = "Col",
			Host.UIListLayout {},
			UI.DateTimePicker "P"(full),
			UI.Button "Other" { label = "Other" },
		}
	end, options)
	w.weekStart = full.weekStart or 1
	return w
end
local function disc(cell: TextButton): boolean
	return shown(Nodes.as(must(cell, "Disc"), "Frame"))
end
local function typeInto(w: World, box: TextBox, text: string)
	box:CaptureFocus()
	box.Text = text
	box:ReleaseFocus(true)
end

return {
	expect = expect,
	TODAY = TODAY,
	clock = clock,
	D = D,
	iso = iso,
	span = span,
	find = find,
	must = must,
	shown = shown,
	recorder = recorder,
	caller = caller,
	rangeCaller = rangeCaller,
	PREFERRED = PREFERRED,
	world = world,
	mount = mount,
	disc = disc,
	typeInto = typeInto,
}
