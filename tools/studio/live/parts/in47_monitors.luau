--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local storage = game:GetService("ReplicatedStorage")
local loadModel: (Instance) -> typeof(require("@repo/examples/virtual_monitors/model")) = require
local loadTheme: (Instance) -> typeof(require("@repo/examples/virtual_monitors/theme")) = require
local loadScreens: (Instance) -> typeof(require("@repo/examples/virtual_monitors/screens")) = require
local gamepadWatch = Kit.gamepadWatch
local device = Kit.device
local centre = Kit.centre
local selectedName = Kit.selectedName
local Dialogs = require(game:GetService("ReplicatedStorage").FacetLive.parts.in47_dialogs)
type IdNameTableSpec = typeof(require("@repo/tools/typecheck/aliases").IdNameTableSpec)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type TableColumn = typeof(require("@repo/tools/typecheck/aliases").IdNameTableColumn)
type NumberMapCell = typeof(require("@repo/tools/typecheck/aliases").NumberMapCell)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type MonitorActions = typeof(require("@repo/tools/typecheck/live").MonitorActions)
type Score = Dialogs.Score

local touch = Dialogs.touch
local temperatureField = Dialogs.temperatureField
local cases: { Case } = {}

local add = Kit.add(cases)

local function interactive<V>(
	id: string,
	contracts: { string },
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () },
	keepGallery: boolean?
)
	table.insert(cases, { id = id, contracts = contracts, setup = setup, steps = steps, keepGallery = keepGallery })
end

local function monitors(t: LiveTest, size: Vector2?, app: string)
	local folder = storage:WaitForChild("VirtualMonitors")
	local screens = loadScreens(folder:WaitForChild("screens"))
	local theme = loadTheme(folder:WaitForChild("theme"))
	local modelModule = loadModel(folder:WaitForChild("model"))
	local package = theme.create(t.Facet, app)
	local value = {}
	value.stage = t.mount(function(_, _, Compose: ComposeModule, env)
		local model = modelModule.new(Compose)
		Compose.cleanup(model.dispose)
		value.model = model
		local actions: MonitorActions = {
			model = model,
			spatial = false,
			theme = package,
			reducedMotion = Compose.cell(true),
			motionLevel = "none",
		}
		local views = screens.create(t.Facet, env.runtime, actions)
		model.selectedTab:set(app)
		return views[app]()
	end, { size = size, theme = package, palette = theme.paletteName("sage", true), frames = 30 })
	t.settle(20)
	return value
end

local function tableProbe(t: LiveTest)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local columns1265: { TableColumn } = {
			{ id = "name", label = "Name", width = 160, minWidth = 60, maxWidth = 300 },
		}
		local scores: { Score } = { { id = "a", name = "Alpha" }, { id = "b", name = "Bravo" } }
		local widths: NumberMapCell = Compose.cell({})
		local spec: IdNameTableSpec = {
			Name = "Scores",
			from = scores,
			key = "id",
			widths = widths,
			Size = UDim2.fromOffset(400, 200),
			columns = columns1265,
		}
		return UI.Table(spec)
	end, { size = Vector2.new(600, 400), frames = 20 })
	return t.find(stage, "Header"), t.find(stage, "Resize")
end

local function readTable(t: LiveTest, where: string, header: Instance?, handle: Instance?, height: number, grip: number)
	t.check(`{where}: the table header mounts`, header ~= nil)
	if header then
		t.near(`{where}: the table header is {height} px`, t.as(header, "GuiBase2d").AbsoluteSize.Y, height, 0.5)
	end
	if handle then
		t.near(`{where}: the column resize grip is {grip} px wide`, t.as(handle, "GuiBase2d").AbsoluteSize.X, grip, 0.5)
	else
		t.check(`{where}: the column resize grip mounts`, false)
	end
end

add("touch-icon-button-reaches-44", {}, function(t)
	touch(t)
	local io = device(t)
	local presses = 0
	local stage = t.mount(function(UI: FacetControls)
		return UI.Button "Close" {
			name = "Close",
			icon = "close",
			controlSize = "compact",
			Position = UDim2.fromOffset(100, 80),
			onActivate = function()
				presses += 1
			end,
		}
	end, { size = Vector2.new(300, 200) })
	t.settle(8)
	local middle = centre(t.get(stage, "Close", "TextButton"))
	local sides: { Vector2 } = { Vector2.new(-1, 0), Vector2.new(1, 0), Vector2.new(0, -1), Vector2.new(0, 1) }
	for _, side in sides do
		presses = 0
		io.click(middle + side * 20)
		t.check(`a tap 20 pixels from the centre activates once at {side}`, presses == 1, presses)
		presses = 0
		io.click(middle + side * 25)
		t.check(`a tap 25 pixels from the centre does nothing at {side}`, presses == 0, presses)
	end
	presses = 0
	io.click(middle)
	t.check("a tap on the plate activates once", presses == 1, presses)
end)

add("touch-icon-button-shows-press", {}, function(t)
	touch(t)
	local io = device(t)
	local stage = t.mount(function(UI: FacetControls)
		return UI.Button "Close" {
			name = "Close",
			icon = "close",
			controlSize = "compact",
			Position = UDim2.fromOffset(100, 80),
			onActivate = function() end,
		}
	end, { size = Vector2.new(300, 200) })
	t.settle(8)
	local node = t.get(stage, "Close", "GuiObject")
	local middle = centre(node)
	io.down(middle)
	t.settle(2)
	t.check("a press on the plate shows on the Button", node.GuiState == Enum.GuiState.Press, node.GuiState)
	io.up(middle)
	t.settle(4)
	local beside = middle + Vector2.new(20, 0)
	io.down(beside)
	t.settle(2)
	t.check("a press beside the plate does not show", node.GuiState == Enum.GuiState.Idle, node.GuiState)
	io.up(beside)
	t.settle(4)
end)

add("touch-vm-tap-leaves-no-ring", {}, function(t: LiveTest)
	touch(t)
	local io = device(t)
	local value = monitors(t, nil, "Discover")
	local card
	for _, node in value.stage:GetDescendants() do
		if
			node:IsA("GuiButton")
			and t.visible(node)
			and string.find(node:GetFullName(), "Games", 1, true)
			and t.clipped(node)
		then
			card = node
			break
		end
	end
	t.check("a feed card is on screen", card ~= nil)
	if not card then
		return
	end
	GuiService.SelectedObject = nil
	t.settle(2)
	local box = assert(t.clipped(card))
	io.click(Vector2.new(box.x + box.w / 2, box.y + box.h / 2))
	t.settle(20)
	t.note("after the tap", { selected = selectedName(), preferred = UserInputService.PreferredInput })
	t.check(
		"the engine reports touch",
		UserInputService.PreferredInput == Enum.PreferredInput.Touch,
		UserInputService.PreferredInput
	)
	t.check(
		"a touch tap selects nothing, so no selection ring is drawn",
		GuiService.SelectedObject == nil,
		selectedName()
	)
end)

interactive("input-fact-follows-device", {}, function(t: LiveTest)
	local simulator = game:GetService("StudioDeviceSimulatorService")
	pcall(function()
		simulator:StopSimulationAsync()
	end)
	t.settle(40)
	local value = { io = device(t), simulator = simulator }
	t.check("a desktop without a pad has no gamepad", not UserInputService.GamepadEnabled)
	t.check(
		"a desktop without a pad prefers keyboard and mouse",
		UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse,
		UserInputService.PreferredInput
	)
	for _ = 1, 3 do
		value.io.click(Vector2.new(300, 300))
	end
	t.check(
		"pointer use keeps keyboard and mouse",
		UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse,
		UserInputService.PreferredInput
	)
	local header, handle = tableProbe(t)
	readTable(t, "desktop", header, handle, 40, 12)
	t.cleanup()
	return value
end, {
	afterPlug = function(t, value)
		t.settle(20)
		t.check("the Controller Emulator connected a gamepad", UserInputService.GamepadEnabled)
		value.io.warm()
		t.check(
			"a pad press makes the pad primary",
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		for index = 1, 10 do
			value.io.move(Vector2.new(200 + index * 7, 300))
		end
		t.settle(10)
		t.check(
			"mouse movement does not take the pad's primacy",
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		local header, handle = tableProbe(t)
		readTable(t, "desktop with a pad", header, handle, 44, 12)
		t.cleanup()
		value.simulator:SetDeviceAsync("xbox")
		t.settle(40)
		t.check("a console has no pointer", not UserInputService.MouseEnabled and not UserInputService.TouchEnabled)
		t.check(
			"a console prefers the pad",
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		local io = device(t)
		io.click(Vector2.new(300, 300))
		t.check(
			"a console stays on the pad whatever else arrives",
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		header, handle = tableProbe(t)
		readTable(t, "console", header, handle, 44, 12)
		t.cleanup()
		value.simulator:SetDeviceAsync("iphone_14")
		t.settle(60)
		t.check(
			"a phone prefers touch",
			UserInputService.PreferredInput == Enum.PreferredInput.Touch,
			UserInputService.PreferredInput
		)
		header, handle = tableProbe(t)
		readTable(t, "phone", header, handle, 44, 44)
		t.cleanup()
		value.simulator:SetDeviceAsync("xbox")
		t.settle(30)
	end,
})

add("pad-vm-navigation-selects", {}, function(t: LiveTest)
	local io = device(t)
	local value = monitors(t, Vector2.new(1280, 720), "Discover")
	io.warm()
	GuiService.SelectedObject = nil
	t.settle(4)
	io.pad("DPadDown")
	t.settle(6)
	local first = GuiService.SelectedObject
	t.note("first selection", first and first:GetFullName())
	t.check(
		"with nothing selected, one DPadDown shows the selection on a Discover control",
		first ~= nil and first:IsDescendantOf(value.stage),
		first and first:GetFullName()
	)
	io.pad("DPadDown")
	t.check(
		"the next DPadDown moves it",
		GuiService.SelectedObject ~= nil and GuiService.SelectedObject ~= first,
		selectedName()
	)
	GuiService.SelectedObject = nil
end)

add("pad-temperature-a-enters-edit", {}, function(t: LiveTest)
	local io = device(t)
	local _, built, field = temperatureField(t)
	if not field then
		return
	end
	io.warm()
	local stop = gamepadWatch()
	GuiService.SelectedObject = field
	t.settle(3)
	io.pad("ButtonA")
	t.check("gamepad A on the selected field enters editing", field:IsFocused())
	io.text("5")
	t.settle(2)
	t.check("typing edits the value", built.fahrenheitText() == "5", built.fahrenheitText())
	local seen = stop()
	t.note("gamepad events", seen)
	t.check("the press arrived as Gamepad1 ButtonA", table.find(seen, "ButtonA") ~= nil, seen)
	t.check("nothing is committed while editing", built.celsius() == nil, built.celsius())
	field:ReleaseFocus()
	t.settle(4)
	GuiService.SelectedObject = nil
end)

return { cases = cases }
