--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local overlap = Kit.overlap
local partOf = Kit.partOf
local found = Kit.found
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_fields)
local ColorOpen = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_color_open)
type ColorPickerMode = typeof(require("@repo/tools/typecheck/aliases").ColorPickerMode)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local pointerScreen = Fields.pointerScreen
local layerOf = Fields.layerOf
local openLater = Fields.openLater
local openNow = Fields.openNow
local ALL_MODES = ColorOpen.ALL_MODES
local colorSpec = ColorOpen.colorSpec
local openPanel = ColorOpen.openPanel
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

local SHOWS = { "ShowSwatches", "ShowSpectrum", "ShowSliders", "ShowBricks" }

local function rotated(first: number): { ColorPickerMode }
	local out: { ColorPickerMode } = {}
	for index = 0, #ALL_MODES - 1 do
		table.insert(out, ALL_MODES[(first - 1 + index) % #ALL_MODES + 1])
	end
	return out
end

add("color-hidden-technique-size", {}, function(t)
	for
		_,
		screen: {
		name: string,
		device: {
			device: string,
			width: number?,
			height: number?,
			orientation: typeof(Enum.ScreenOrientation.Portrait)?,
		},
	}
	in
		{
			{ name = "900x900 ten-foot", device = { device = "xbox", width = 900, height = 900 } },
			{
				name = "390x844 touch",
				device = { device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait },
			},
		} :: {
			{
				name: string,
				device: {
					device: string,
					width: number?,
					height: number?,
					orientation: typeof(Enum.ScreenOrientation.Portrait)?,
				},
			}
		}
	do
		t.device(screen.device)
		local opens: { [string | number]: BooleanCell } = {}
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local children: { Child } = {
				Host.UIListLayout {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, 16),
					SortOrder = Enum.SortOrder.LayoutOrder,
				},
			}
			for index = 1, 4 do
				opens[index] = Compose.cell(false)
				table.insert(
					children,
					UI.ColorPicker((colorSpec(Compose, {
						LayoutOrder = index,
						modes = rotated(index),
						isPresented = opens[index],
					})), `Well{index}`)
				)
			end
			return Host.Frame "Wells" {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(16, 16),
				Size = UDim2.new(1, -32, 0, 44),
				table.unpack(children),
			}
		end, { frames = 20 })
		local layer = layerOf(stage)
		local panels, bodies = {}, {}
		for index = 1, 4 do
			opens[index]:set(true)
			local panel = openPanel(t, layer)
			local body = partOf(panel, "Body")
			local technique = partOf(panel, "Technique")
			if
				found(
					t,
					`{screen.name} tab {ALL_MODES[index]}: Panel, Body and Technique were found`,
					{ "panel", "body", "technique" },
					{
						panel = panel,
						body = body,
						technique = technique,
					}
				)
			then
				local sizes = {}
				for _, name in SHOWS do
					local show = t.maybe(assert(technique):FindFirstChild(name), "Frame")
					local height = if show then show.AbsoluteSize.Y else -1
					sizes[name] = { height = height, visible = show and show.Visible }
					if name ~= SHOWS[index] then
						t.check(
							`{screen.name} tab {ALL_MODES[index]}: unvisited {name} is not mounted`,
							show ~= nil and #show:GetChildren() == 0 and height == 0,
							height
						)
					else
						t.check(
							`{screen.name} tab {ALL_MODES[index]}: {name} reports a height while {if show
									and show.Visible
								then "shown"
								else "hidden"}`,
							height > 0.5,
							height
						)
					end
				end
				local shownShow = t.maybe(assert(technique):FindFirstChild(SHOWS[index]), "Frame")
				t.near(
					`{screen.name} tab {ALL_MODES[index]}: Technique is as tall as the shown technique`,
					assert(technique).AbsoluteSize.Y,
					if shownShow then shownShow.AbsoluteSize.Y else -1,
					1
				)
				t.near(
					`{screen.name}: the body reserves six rows at the device target size`,
					assert(body).AbsoluteSize.Y,
					if screen.device.device == "xbox" then 416 else 284,
					1
				)
				panels[index], bodies[index] = assert(panel).AbsoluteSize.Y, assert(body).AbsoluteSize.Y
				t.note(
					`{screen.name} tab {ALL_MODES[index]} heights`,
					{ panel = assert(panel).AbsoluteSize.Y, body = assert(body).AbsoluteSize.Y, shows = sizes }
				)
			end
			opens[index]:set(false)
			t.settle(8)
		end
		local steady = #panels == 4
		for index = 2, #panels do
			steady = steady and math.abs(panels[index] - panels[1]) <= 1 and math.abs(bodies[index] - bodies[1]) <= 1
		end
		t.check(
			`{screen.name}: a tab switch never resizes the panel or its body`,
			steady,
			{ panels = panels, bodies = bodies }
		)
		t.cleanup()
	end
	t.note("tab switch", "each tab is shown by opening a well whose first mode is that tab; the mode set is the same")
end)

add("color-placement-real-layout", {}, function(t)
	for _, screen in { Vector2.new(1542, 1044), Vector2.new(1542, 560) } do
		local where = `{screen.X}x{screen.Y}`
		pointerScreen(t, screen.X, screen.Y)
		local opens: { [string]: BooleanCell } = {}
		local names: { string } = {}
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local children: { Child } = {}
			for _, spot in
				{
					{ name = "Top", anchor = Vector2.new(0, 0), y = UDim.new(0, 16) },
					{ name = "Middle", anchor = Vector2.new(0, 0.5), y = UDim.new(0.5, 0) },
					{ name = "Bottom", anchor = Vector2.new(0, 1), y = UDim.new(1, -16) },
				}
			do
				for _, kind in { "Labelled", "Bare" } :: { "Bare" | "Labelled" } do
					local name = kind .. spot.name
					opens[name] = Compose.cell(false)
					table.insert(names, name)
					table.insert(
						children,
						Host.Frame {
							Name = name .. "Box",
							BackgroundTransparency = 1,
							AnchorPoint = spot.anchor,
							Position = UDim2.new(
								if kind == "Labelled" then 0 else 0.5,
								16,
								spot.y.Scale,
								spot.y.Offset
							),
							Size = UDim2.fromOffset(if kind == "Labelled" then 360 else 44, 44),
							UI.ColorPicker((colorSpec(Compose, {
								label = if kind == "Labelled" then "Kart body" else nil,
								modes = ALL_MODES,
								alpha = true,
								isPresented = opens[name],
							})), name),
						}
					)
				end
			end
			return Host.Frame "Screen" {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				table.unpack(children),
			}
		end, { frames = 20 })
		local layer = layerOf(stage)
		for _, name in names do
			local root = t.get(stage, name, "Frame")
			local well = partOf(root, "Well")
			if not well then
				t.check(`{where} {name}: Well found`, false)
				continue
			end
			if string.sub(name, 1, 4) == "Bare" then
				t.check(
					`{where} {name}: the bare well is at least 44x44`,
					well.AbsoluteSize.X >= 43.5 and well.AbsoluteSize.Y >= 43.5,
					well.AbsoluteSize
				)
			else
				t.check(
					`{where} {name}: the labelled well is at least 44 px tall`,
					well.AbsoluteSize.Y >= 43.5,
					well.AbsoluteSize
				)
			end
			opens[name]:set(true)
			local panel = openPanel(t, layer)
			if panel then
				local placement = root:GetAttribute("placement")
				t.note(`{where} {name} placement`, { placement, t.rect(panel) })
				t.check(`{where} {name}: the panel never covers its well`, not overlap(t.rect(panel), t.rect(well)), {
					panel = t.rect(panel),
					well = t.rect(well),
				})
				t.inside(`{where} {name}: the panel stays inside the screen`, panel, assert(layer), 1)
				if t.rect(assert(layer)).h < 600 and name == "BareMiddle" then
					t.check(
						`{where} {name}: the bare middle well opens beside`,
						placement == "left" or placement == "right",
						placement
					)
				end
				local body = t.maybe(partOf(panel, "Body"), "ScrollingFrame")
				if body then
					t.note(`{where} {name} body scrolls`, body.AbsoluteCanvasSize.Y > body.AbsoluteWindowSize.Y + 0.5)
				end
			else
				t.check(`{where} {name}: the panel opened`, false)
			end
			opens[name]:set(false)
			t.settle(8)
		end
		t.cleanup()
	end
end)

interactive(
	"color-grid-wraps-two-dimensions",
	{},
	"afterDown: press the Down arrow key once; afterRight: press the Right arrow key once",
	function(t)
		t.device({ device = "xbox", width = 900, height = 900 })
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Box" {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(40, 40),
				Size = UDim2.fromOffset(44, 44),
				UI.ColorPicker(
					(colorSpec(Compose, { modes = { "swatches" }, isPresented = openLater(Compose) })),
					"Well"
				),
			}
		end, { frames = 20 })
		openNow(t)
		local panel = openPanel(t, layerOf(stage))
		local grid = partOf(panel, "Swatches")
		local swatches: { GuiButton } = {}
		local value = { cells = swatches }
		if not found(t, "the swatch grid was found", { "panel", "grid" }, { panel = panel, grid = grid }) then
			return value
		end
		for _, child in assert(grid):GetChildren() do
			if child:IsA("GuiButton") then
				table.insert(swatches, child)
			end
		end
		table.sort(swatches, function(a: GuiObject, b: GuiObject)
			return a.LayoutOrder < b.LayoutOrder
		end)
		local cells = swatches
		t.check("the default grid has at least 12 swatches", #cells >= 12, #cells)
		if #cells < 12 then
			return value
		end
		t.near(
			"the grid is 8 cells and 7 gaps wide",
			assert(grid).AbsoluteSize.X,
			8 * cells[1].AbsoluteSize.X + 7 * 4,
			0.5
		)
		local rowOne = true
		for index = 2, 8 do
			rowOne = rowOne and math.abs(cells[index].AbsolutePosition.Y - cells[1].AbsolutePosition.Y) <= 0.5
		end
		t.check("the first 8 cells share one row", rowOne)
		t.check(
			"the 9th cell starts the second row",
			math.abs(cells[9].AbsolutePosition.X - cells[1].AbsolutePosition.X) <= 0.5
		)
		t.near("the rows are 4 px apart", cells[9].AbsolutePosition.Y - t.rect(cells[1]).b, 4, 0.5)
		GuiService.SelectedObject = cells[3]
		t.settle(4)
		t.check("cell 3 holds the selection", GuiService.SelectedObject == cells[3], selectedName())
		t.note("targets", { three = cells[3].Name, eleven = cells[11].Name, twelve = cells[12].Name })
		t.note("input", "The driver must deliver native Gamepad1 events.")
		return value
	end,
	{
		afterDown = function(t: LiveTest, value: { cells: { GuiButton } })
			t.check(
				"Down from cell 3 selects cell 11",
				value.cells[11] ~= nil and GuiService.SelectedObject == value.cells[11],
				selectedName()
			)
		end,
		afterRight = function(t: LiveTest, value: { cells: { GuiButton } })
			t.check(
				"Right from cell 11 selects cell 12",
				value.cells[12] ~= nil and GuiService.SelectedObject == value.cells[12],
				selectedName()
			)
			GuiService.SelectedObject = nil
		end,
	}
)

return { cases = cases }
