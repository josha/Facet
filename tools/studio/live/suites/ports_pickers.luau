--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local found = Kit.found
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_fields)
local Inputs = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_inputs)
local Sliders = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_sliders)
local Dates = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_dates)
local DatePanels = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_date_panels)
local Rows = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_rows)
local Choices = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_choices)
local ColorOpen = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_color_open)
local ColorLayout = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_color_layout)
local ColorTouch = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_color_touch)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type CellFactory = { cell: typeof(require("@repo/src/vendor/compose/src/core").cell) }
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Walk = Fields.Walk

local numberOf = Fields.numberOf
local layerOf = Fields.layerOf
local watchSelection = Fields.watchSelection
local openLater = Fields.openLater
local openNow = Fields.openNow
local singleSpec = Dates.singleSpec
local datePicker = Dates.datePicker
local surfaceOf = Dates.surfaceOf
local colorSpec = ColorOpen.colorSpec
local openPanel = ColorOpen.openPanel
local cases: { Case } = Kit.joined({
	Fields.cases,
	Inputs.cases,
	Sliders.cases,
	Dates.cases,
	DatePanels.cases,
	Rows.cases,
	Choices.cases,
	ColorOpen.cases,
	ColorLayout.cases,
	ColorTouch.cases,
})

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

local function tenFootCheck(t: LiveTest): boolean
	t.device({ device = "xbox", width = 1280, height = 720 })
	local tenFoot = GuiService:IsTenFootInterface()
	t.check("the xbox emulator reports IsTenFootInterface() true", tenFoot, tenFoot)
	return tenFoot
end

local function centred(t: LiveTest, name: string, node: GuiObject, layer: GuiBase2d)
	local n, l = t.rect(node), t.rect(layer)
	t.check(
		`{name} is centred on the screen`,
		math.abs((n.x + n.w / 2) - (l.x + l.w / 2)) <= 1.5 and math.abs((n.y + n.h / 2) - (l.y + l.h / 2)) <= 1.5
			or (n.h >= l.h - 17 and math.abs((n.x + n.w / 2) - (l.x + l.w / 2)) <= 1.5),
		{
			node = { n.x, n.y, n.w, n.h },
			layer = { l.x, l.y, l.w, l.h },
		}
	)
end

local function scrimOf(t: LiveTest, name: string, modal: Instance?, layer: GuiBase2d)
	local catcher = t.maybe(modal and modal:FindFirstChild("DismissTarget", true), "TextButton")
	local scrim = t.maybe(modal and modal:FindFirstChild("Scrim", true), "ScrollingFrame")
	if not catcher or not scrim then
		t.check(`{name} scrim found`, false)
		return
	end
	local shade = numberOf(scrim, "BackgroundTransparency")
	t.check(`{name} shows a scrim behind the sheet`, shade < 0.95, shade)
	t.inside(`{name} scrim covers the screen`, layer, scrim, 1)
	t.inside(`{name} dismissal target covers the screen`, layer, catcher, 1)
end

local PRESENT_FRAMES = 60

local function presented(t: LiveTest, modal: Instance)
	for _ = 1, PRESENT_FRAMES do
		local scrim = modal:FindFirstChild("Scrim", true)
		local selected = GuiService.SelectedObject
		if
			scrim
			and numberOf(scrim, "BackgroundTransparency") < 0.95
			and selected ~= nil
			and selected:IsDescendantOf(modal)
		then
			return
		end
		t.settle(1)
	end
end

add("dtp-ten-foot", {}, function(t)
	if not tenFootCheck(t) then
		return
	end
	local _, root, layer = datePicker(t, function(Compose: CellFactory)
		return singleSpec(Compose, { isPresented = openLater(Compose) })
	end)
	local surface = surfaceOf(t, layer)
	local modal = visibleNamed(t, assert(layer), "CalendarModal")
	local done = if surface then visibleNamed(t, surface, "Done") else nil
	if
		not found(t, "the ten-foot calendar, its modal and Done were found", { "surface", "modal", "done" }, {
			surface = surface,
			modal = modal,
			done = done,
		})
	then
		return
	end
	t.check(
		"the calendar routes to a sheet",
		t.as(root, "Frame"):GetAttribute("route") == "sheet",
		t.as(root, "Frame"):GetAttribute("route")
	)
	presented(t, assert(modal))
	centred(t, "the calendar sheet", assert(surface), assert(layer))
	scrimOf(t, "the calendar", modal, assert(layer))
	t.check("Done is shown and selectable", assert(done).Selectable and t.clipped(done) ~= nil, assert(done).Selectable)
	local selected = GuiService.SelectedObject
	t.check(
		"selection lands inside the calendar",
		selected ~= nil and selected:IsDescendantOf(assert(surface)),
		if selected then selected:GetFullName() else "nil"
	)
	GuiService.SelectedObject = nil
	t.note(
		"not checked",
		"B cannot be sent by the input tools, so closing with B and the return of selection to the calendar icon are not checked"
	)
end)

interactive(
	"dtp-ten-foot-pad-open-and-back",
	{},
	"afterOpen: press ButtonA once (the calendar icon holds the selection); afterBack: press ButtonB once",
	function(t)
		local value = {}
		if not tenFootCheck(t) then
			return value
		end
		local stage, root, layer = datePicker(t, function(Compose: CellFactory)
			return singleSpec(Compose, {})
		end)
		value.stage, value.root, value.layer = stage, root, layer
		value.open = if root then visibleNamed(t, root, "Open") else nil
		if not found(t, "the calendar icon was found", { "open" }, { open = value.open }) then
			return value
		end
		GuiService.SelectedObject = value.open
		t.settle(2)
		t.check("the calendar icon holds the selection", GuiService.SelectedObject == value.open, selectedName())
		return value
	end,
	{
		afterOpen = function(t, value)
			t.settle(12)
			local surface = surfaceOf(t, value.layer)
			t.check("ButtonA on the calendar icon opens the calendar", surface ~= nil)
			t.check(
				"the calendar routes to a sheet",
				value.root:GetAttribute("route") == "sheet",
				value.root:GetAttribute("route")
			)
			local selected = GuiService.SelectedObject
			t.check(
				"selection lands inside the calendar",
				surface ~= nil and selected ~= nil and selected:IsDescendantOf(surface),
				if selected then selected:GetFullName() else "nil"
			)
		end,
		afterBack = function(t, value)
			t.settle(12)
			t.check("ButtonB closes the calendar", visibleNamed(t, value.layer, "CalendarSurface") == nil)
			t.check(
				"the selection returns to the calendar icon",
				GuiService.SelectedObject == value.open,
				selectedName()
			)
			GuiService.SelectedObject = nil
		end,
	}
)

interactive(
	"color-ten-foot-pad-open-and-back",
	{},
	"afterOpen: press ButtonA once (the well holds the selection); afterBack: press ButtonB once",
	function(t)
		local value = {}
		if not tenFootCheck(t) then
			return value
		end
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Box" {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(40, 40),
				Size = UDim2.fromOffset(44, 44),
				UI.ColorPicker((colorSpec(Compose, { modes = { "spectrum", "swatches" } })), "Well"),
			}
		end, { frames = 20 })
		value.layer = layerOf(stage)
		value.well = t.find(stage, "Well")
		local target: Instance? = value.well
		if target and not (target:IsA("GuiObject") and target.Selectable) then
			for _, node in target:GetDescendants() do
				if node:IsA("GuiButton") and node.Selectable and t.visible(node) then
					target = node
					break
				end
			end
		end
		value.target = target
		if not found(t, "the well was found", { "target" }, { target = target }) then
			return value
		end
		assert(target and target:IsA("GuiObject"))
		GuiService.SelectedObject = target
		t.settle(2)
		t.check("the well holds the selection", GuiService.SelectedObject == target, selectedName())
		return value
	end,
	{
		afterOpen = function(t, value)
			t.settle(12)
			local panel = openPanel(t, value.layer)
			t.check("ButtonA on the well opens the colour panel", panel ~= nil)
			local selected = GuiService.SelectedObject
			t.check(
				"selection lands inside the panel",
				panel ~= nil and selected ~= nil and selected:IsDescendantOf(panel),
				if selected then selected:GetFullName() else "nil"
			)
		end,
		afterBack = function(t, value)
			t.settle(12)
			t.check("ButtonB closes the colour panel", visibleNamed(t, value.layer, "ColorPickerModal") == nil)
			t.check("the selection returns to the well", GuiService.SelectedObject == value.target, selectedName())
			GuiService.SelectedObject = nil
		end,
	}
)

type PanelWalk = Walk & { done: GuiObject?, surface: GuiObject? }

interactive(
	"color-ten-foot-center",
	{},
	"afterDown: press the Down arrow key 8 times; afterUp: press the Up arrow key 8 times",
	function(t: LiveTest): PanelWalk
		local value: PanelWalk = { visited = {} }
		if not tenFootCheck(t) then
			return value
		end
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Box" {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(40, 40),
				Size = UDim2.fromOffset(44, 44),
				UI.ColorPicker(
					(colorSpec(Compose, { modes = { "spectrum", "swatches" }, isPresented = openLater(Compose) })),
					"Well"
				),
			}
		end, { frames = 20 })
		openNow(t)
		local layer = layerOf(stage)
		local panel = openPanel(t, layer)
		local modal = visibleNamed(t, assert(layer), "ColorPickerModal")
		local done = if panel then visibleNamed(t, panel, "Done") else nil
		local surface = if panel then visibleNamed(t, panel, "Surface") else nil
		if
			not found(
				t,
				"the ten-foot panel, modal, Done and plane were found",
				{ "panel", "modal", "done", "surface" },
				{
					panel = panel,
					modal = modal,
					done = done,
					surface = surface,
				}
			)
		then
			return value
		end
		local root = t.get(stage, "Well", "GuiBase2d")
		t.check(
			"the panel is placed as the centred sheet",
			root:GetAttribute("placement") == "center",
			root:GetAttribute("placement")
		)
		centred(t, "the colour panel", assert(panel), layer)
		scrimOf(t, "the colour panel", modal, layer)
		t.check(
			"Done is shown and selectable",
			assert(done).Selectable and t.clipped(done) ~= nil,
			assert(done).Selectable
		)
		t.check(
			"the plane is selectable",
			assert(surface).Selectable and t.clipped(surface) ~= nil,
			assert(surface).Selectable
		)
		t.note(
			"selection at open",
			if GuiService.SelectedObject then GuiService.SelectedObject:GetFullName() else "nil"
		)
		if GuiService.SelectedObject == nil or not GuiService.SelectedObject:IsDescendantOf(assert(panel)) then
			GuiService.SelectedObject = surface
			t.settle(2)
		end
		value.done, value.surface = done, surface
		watchSelection(value)
		t.note("input", "The driver must deliver native Gamepad1 events.")
		t.note("Back case", "color-ten-foot-pad-open-and-back")
		return value
	end,
	{
		afterDown = function(t: LiveTest, value: PanelWalk)
			t.check("Down reaches Done by gamepad selection", table.find(value.visited, "Done") ~= nil, value.visited)
			watchSelection(value)
		end,
		afterUp = function(t: LiveTest, value: PanelWalk)
			t.check(
				"Up reaches the plane by gamepad selection",
				table.find(value.visited, "Surface") ~= nil,
				value.visited
			)
			if value.connection then
				value.connection:Disconnect()
			end
			GuiService.SelectedObject = nil
		end,
	}
)

return cases
