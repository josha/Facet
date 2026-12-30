--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local Compose: ComposeModule = Facet.Compose
local function compositionEnv(): { [string]: unknown }
	return require("./lib/fenv")(require("../src/ui/composition"))
end
local function make(options: Nodes.Fields?)
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = Nodes.as((engine.new("GuiService")), "GuiService")
	local T = engine.types
	engine.environment.fakeOn(gui, "GetGuiInset", function()
		return T.Vector2.new(0, 58), T.Vector2.zero
	end)
	engine.environment.fakeOn(gui, "GetInsetArea", function()
		return T.Rect.new(0, 0, 1280, 720)
	end)
	engine.environment.poke(gui, "TopbarInset", T.Rect.new(0, 0, 0, 0))
	local config: ControlOptions = { types = T, guiService = gui, services = { GuiService = gui } }
	local given: Nodes.Fields = options or {}
	for key, value in given do
		if key == "tenFootInterface" then
			engine.environment.fakeOn(gui, "IsTenFootInterface", function()
				return value == true
			end)
		elseif key == "studio" then
			config.services = {
				GuiService = gui,
				RunService = Nodes.service({
					Heartbeat = engine.heartbeat,
					IsStudio = function(): boolean
						return value == true
					end,
				}, "RunService"),
			}
		else
			Nodes.merge(config, { [key] = value })
		end
	end
	return engine, runtime, Facet.controls(runtime, config), gui
end
local function sized(engine: engineLib.Engine, node: Instance?, width: number, height: number)
	engine.environment.poke(assert(node), "AbsoluteSize", engine.types.Vector2.new(width, height))
end
local function parentOf(node: Instance): Instance
	return assert(node.Parent)
end
local function slotOf(node: Instance): GuiObject
	local parent = parentOf(node)
	assert(parent:IsA("GuiObject"))
	return parent
end
local function form(Host: RobloxHost, name: string)
	return Host.Frame { Name = name }
end
local NAMES = { "Rounds", "Tasks", "Health", "Clock", "Strip", "Rail", "Readout", "Actions" }
type Form = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type Topbar = boolean | typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
local function hud(UI: FacetControls, Host: RobloxHost, forms: { [string]: Form }, topbar: Topbar?)
	local function region(name: string, spec: Facet.RegionProps)
		Nodes.merge(spec, { form = forms[name], Name = name })
		return UI.Region(spec)
	end
	return UI.Composition "Hud" {
		gap = 8,
		padding = 0,
		topbar = topbar,
		region("Rounds", { zone = "topLeft", rank = 1, form(Host, "RoundsFull") }),
		region("Tasks", {
			zone = "left",
			rank = 7,
			mayDrop = true,
			form(Host, "TasksFull"),
			form(Host, "TasksChip"),
		}),
		region("Health", { zone = "bottomLeft", rank = 5, form(Host, "HealthFull"), form(Host, "HealthChip") }),
		region("Clock", { zone = "top", rank = 2, form(Host, "ClockFull"), form(Host, "ClockChip") }),
		region("Strip", { zone = "topbar", rank = 6, form(Host, "Objective") }),
		region("Rail", { zone = "topRight", rank = 4, form(Host, "RailFull"), form(Host, "RailChip") }),
		region("Readout", { zone = "topRight", rank = 9, mayDrop = true, form(Host, "ReadoutText") }),
		region("Actions", { zone = "bottomRight", rank = 3, form(Host, "ActionsFull") }),
	}
end
local SIZES: { [string]: { number } } = {
	RoundsFull = { 120, 44 },
	TasksFull = { 240, 130 },
	TasksChip = { 90, 44 },
	HealthFull = { 150, 40 },
	HealthChip = { 60, 44 },
	ClockFull = { 170, 60 },
	ClockChip = { 80, 44 },
	Objective = { 130, 32 },
	RailFull = { 130, 132 },
	RailChip = { 80, 44 },
	ReadoutText = { 110, 16 },
	ActionsFull = { 44, 148 },
}
type Forms = { cells: { [string]: Form }, peek: () -> { [string]: number } }
local function mount(
	options: Nodes.Fields?,
	topbar: Topbar?
): (GuiObject, engineLib.Engine, Forms, GuiService, () -> ())
	local engine, runtime, UI, gui = make(options)
	local cells: { [string]: Form } = {}
	for _, name in NAMES do
		cells[name] = Compose.cell(1)
	end
	local forms = {
		cells = cells,
		peek = function(): { [string]: number }
			local chosen: { [string]: number } = {}
			for name, cell in cells do
				chosen[name] = cell:peek()
			end
			return chosen
		end,
	}
	local layer = engine.new("ScreenGui")
	layer.Parent = engine.new("Folder")
	local _, root = Nodes.mount(runtime, function()
		return hud(UI, Facet.host(runtime), cells, topbar)
	end, layer, "Frame")
	for name, size in SIZES do
		sized(engine, Nodes.as(root:FindFirstChild(name, true), "Frame"), size[1], size[2])
	end
	for _, node in root:GetDescendants() do
		if node.Name == "Reveal" then
			sized(engine, Nodes.as(node, "Frame"), 28, 20)
		end
	end
	return root, engine, forms, gui, function()
		runtime:dispose()
	end
end
type RowOptions = {
	captions: boolean,
	padding: Facet.Padding?,
	mayDrop: boolean?,
	reveal: boolean?,
	form: typeof(require("@repo/tools/typecheck/aliases").NumberCell)?,
	shown: typeof(require("@repo/tools/typecheck/aliases").BooleanCell)?,
	studio: boolean?,
}
local function actionRow(options: RowOptions)
	local engine, runtime, UI = make(if options.studio then { studio = true } else nil)
	local layer = engine.new("ScreenGui")
	layer.Parent = engine.new("Folder")
	local root: Frame
	runtime.mount(function()
		local function circle(name: string)
			return UI.Button(name)({
				name = name,
				icon = "view.grid",
				shape = "circle",
				caption = if options.captions then name else nil,
				controlSize = "regular",
			})
		end
		root = UI.Composition "Hud" {
			gap = 8,
			padding = 0,
			topbar = false,
			UI.Region "Actions" {
				zone = "bottomLeft",
				rank = 2,
				mayDrop = options.mayDrop,
				reveal = options.reveal,
				form = options.form,
				Visible = options.shown,
				UI.HStack "Circles" {
					gap = 12,
					padding = options.padding,
					circle("Shop"),
					circle("Garage"),
					circle("Pass"),
				},
			},
			UI.Region "Go" { zone = "bottomRight", rank = 1, UI.Button "Race" { label = "Race" } },
		}
		return root
	end, layer)
	local V2 = engine.types.Vector2
	local tall = if options.padding then 64 else 44
	local row = Nodes.as(root:FindFirstChild("Circles", true), "Frame")
	engine.environment.poke(row, "AbsolutePosition", V2.new(0, 700 - tall))
	sized(engine, row, 156, tall)
	sized(engine, Nodes.as(root:FindFirstChild("Race", true), "TextButton"), 80, 44)
	for index, name in { "Shop", "Garage", "Pass" } do
		local caption = Nodes.maybe(
			(Nodes.as(root:FindFirstChild(name, true), "TextButton")):FindFirstChild("Caption"),
			"TextLabel"
		)
		if caption then
			engine.environment.poke(caption, "AbsolutePosition", V2.new(56 * index - 54, 748 - tall))
			sized(engine, caption, 40, 14)
		end
	end
	sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 390, 700)
	return root, engine, function()
		runtime:dispose()
	end
end

return {
	Compose = Compose,
	compositionEnv = compositionEnv,
	make = make,
	sized = sized,
	parentOf = parentOf,
	slotOf = slotOf,
	form = form,
	NAMES = NAMES,
	hud = hud,
	SIZES = SIZES,
	mount = mount,
	actionRow = actionRow,
}
