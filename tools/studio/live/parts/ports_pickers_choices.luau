--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local partOf = Kit.partOf
local found = Kit.found
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_fields)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local point = Fields.point
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

local DRIVER_NAMES = { "Ada", "Bo", "Cy", "Dee", "Eli", "Fay", "Gus", "Hal", "Ivy", "Jo", "Kai", "Lu" }

type DriverValue = { driver: StringCell, open: BooleanCell, changes: number }

local function driverPicker(t: LiveTest, first: string): (Frame, DriverValue)
	local value: DriverValue = { driver = t.Facet.Compose.cell(first), open = t.Facet.Compose.cell(false), changes = 0 }
	local stage = t.mount(function(UI: FacetControls)
		local options: { StringPickerOption } = {}
		for i, name in DRIVER_NAMES do
			table.insert(options, {
				value = "d" .. i,
				label = name,
				avatar = { name = name },
				badge = if i == 2 then 3 else nil,
				sectionTitle = if i == 1 then "Crew" elseif i == 5 then "Rivals" else nil,
			})
		end
		return UI.Picker "Driver" {
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(400, 0),
			label = "Driver",
			requiredMark = "required" :: "required",
			hint = "Who takes the wheel for this race.",
			style = "menu" :: "menu",
			maxHeight = 220,
			selected = value.driver,
			options = options,
			isPresented = value.open,
			onChange = function()
				value.changes += 1
			end,
		}
	end, { size = Vector2.new(1280, 720), frames = 20 })
	return stage, value
end

add("picker-menu-scroll-live", {}, function(t)
	local stage, value = driverPicker(t, "d10")
	local trigger = t.get(stage, "Trigger", "TextButton")
	GuiService.SelectedObject = trigger
	value.open:set(true)
	t.settle(20)
	local panel = assert(visibleNamed(t, stage, "MenuPanel"))
	if not found(t, "the Driver menu opened", { "panel" }, { panel = panel }) then
		return
	end
	t.stable(panel)
	local p = t.rect(panel)
	t.check("the menu panel is at most 220 px tall", p.h <= 220.5, p.h)
	local scroller = t.get(panel, "MenuScroll", "ScrollingFrame")
	t.check("the rows scroll inside the panel", scroller.AbsoluteCanvasSize.Y > scroller.AbsoluteWindowSize.Y + 0.5, {
		canvas = scroller.AbsoluteCanvasSize.Y,
		window = scroller.AbsoluteWindowSize.Y,
	})
	local rows = partOf(panel, "MenuRows")
	local cut: { string | { unknown } } = {}
	for i, name in DRIVER_NAMES do
		local row = if rows then rows:FindFirstChild("d" .. i) else nil
		local words = nil
		if row then
			for _, node in row:GetDescendants() do
				if node:IsA("TextLabel") and node.ContentText == name then
					words = node
				end
			end
		end
		if not row or not words then
			table.insert(cut, `{name} missing`)
		elseif not t.fits(words) or t.rect(words).r > p.r - scroller.ScrollBarThickness + 0.5 then
			table.insert(cut, { name, words.TextBounds, words.AbsoluteSize, t.rect(words).r, p.r })
		end
	end
	t.check("every avatar row keeps its name visible with the scroll bar reserved", #cut == 0, cut)
	local selected = GuiService.SelectedObject
	t.check("the chosen row d10 holds the selection", selected ~= nil and selected.Name == "d10", selectedName())
	if selected then
		local s = t.rect(selected)
		local bottom = scroller.AbsolutePosition.Y + scroller.AbsoluteWindowSize.Y
		t.check("the chosen row is scrolled into view", s.y >= p.y - 0.5 and s.b <= bottom + 0.5, {
			row = { s.y, s.b },
			window = { p.y, bottom },
		})
	end
	t.inside("the menu stays inside the screen", panel, stage, 1)
	value.open:set(false)
	GuiService.SelectedObject = nil
	t.note("not checked", "mouse and touch opening routes; this case opens the menu through isPresented")
end)

interactive(
	"pickers-avatar-row-press",
	{},
	"afterClick: left-click once at the screen point noted as avatar (the avatar circle of the second row, Bo)",
	function(t)
		local stage, value = driverPicker(t, "d3")
		value.open:set(true)
		t.settle(20)
		local panel = visibleNamed(t, stage, "MenuPanel")
		local row = if panel then partOf(panel, "d2") else nil
		local avatar = partOf(row, "Avatar")
		if
			not found(
				t,
				"the open menu, row d2 and its Avatar were found",
				{ "panel", "row", "avatar" },
				{ panel = panel, row = row, avatar = avatar }
			)
		then
			return value
		end
		t.stable(panel)
		GuiService.SelectedObject = nil
		t.settle(2)
		local selectable = {}
		for _, node in assert(avatar):GetDescendants() do
			if node:IsA("GuiObject") and node.Selectable then
				table.insert(selectable, node.Name)
			end
		end
		t.check(
			"the avatar never takes gamepad selection",
			not assert(avatar).Selectable and #selectable == 0,
			selectable
		)
		local seen = t.clipped(assert(avatar))
		t.check("the avatar of row d2 is visible in the panel", seen ~= nil, seen)
		t.note("avatar", point(avatar))
		t.note("not checked", "touch tap and gamepad A are not driven; the mouse click proves the press passes through")
		return value
	end,
	{
		afterClick = function(t, value)
			t.settle(8)
			t.check("the click on the avatar selects row d2", value.driver:peek() == "d2", value.driver:peek())
			t.check("the row is selected once", value.changes == 1, value.changes)
			t.check("the menu closes after the choice", value.open:peek() == false, value.open:peek())
		end,
	}
)

add("picker-cards-live", {}, function(t)
	local controls: FacetControls? = nil
	local stage = t.openScenario("selection_controls", {
		size = Vector2.new(390, 844),
		patch = function(context)
			controls = context.UI
		end,
	})
	local UI = assert(controls)
	local mode = t.find(stage, "Mode")
	local cards: { [string]: GuiObject? } = {}
	for _, key in { "sprint", "endurance", "night" } do
		cards[key] = partOf(mode, "Card-" .. key)
	end
	if not found(t, "the three race cards were found", { "sprint", "endurance", "night" }, cards) then
		return
	end
	t.stable(cards.night)
	local rows = {}
	for _, card in cards do
		local r = t.rect(card)
		rows[math.floor(r.y + 0.5)] = true
	end
	for _, key in { "sprint", "endurance", "night" } do
		local card = assert(cards[key])
		UI.scrollToVisible(card, nil, { animated = false })
		t.stable(card)
		local r = t.rect(card)
		t.inside(`{key} card is visible in the screen`, card, stage, 1)
		t.check(`{key} card stays inside the 390 px screen`, r.x >= -0.5 and r.r <= 390.5, { r.x, r.r })
		local description = t.maybe(partOf(card, "Description"), "TextLabel")
		if description then
			t.inside(`{key} description lies inside its card`, description, card, 1)
			t.check(
				`{key} description text fits its box`,
				t.fits(description),
				{ description.TextBounds, description.AbsoluteSize }
			)
		else
			t.check(`{key} description found`, false)
		end
	end
	local count = 0
	for _ in rows do
		count += 1
	end
	t.check("the cards wrap onto more than one line", count > 1, count)
end)

add("picker-segmented-rightmost-stays-put", {}, function(t)
	local selected: StringCell?
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		selected = Compose.cell("street")
		return UI.ScrollView "Inspector" {
			Size = UDim2.fromOffset(360, 400),
			gap = "m",
			UI.Picker "Wheels" {
				label = "Wheels",
				selected = selected,
				options = {
					{ value = "street", label = "Street" },
					{ value = "rally", label = "Rally" },
					{ value = "sport", label = "Sport" },
				},
			},
		}
	end, { size = Vector2.new(480, 480), frames = 20, motionLevel = "normal" })
	local picker = t.get(stage, "Wheels", "Frame")
	local before = picker.AbsoluteSize
	assert(selected):set("sport")
	t.settle(90)
	local after = picker.AbsoluteSize
	t.settle(30)
	local later = picker.AbsoluteSize
	t.check(
		"selecting the rightmost segment keeps the picker width",
		math.abs(after.X - before.X) < 1,
		{ before, after }
	)
	t.check(
		"the picker stops changing size",
		math.abs(later.X - after.X) < 0.5 and math.abs(later.Y - after.Y) < 0.5,
		{ after, later }
	)
	local fill = t.maybe(picker:FindFirstChild("SelectionFill", true), "Frame")
	if fill and fill.Visible then
		t.inside("the selection fill stays inside the picker", fill, picker, 0.5)
	end
end)

add("picker-segmented-garage-rightmost", {}, function(t)
	for _, size in { Vector2.new(1280, 720), Vector2.new(844, 390), Vector2.new(390, 844), Vector2.new(1024, 768) } do
		local stage = t.gallery({ size = size, demo = "garage" })
		t.settle(20)
		for _, pair in { { "Wheels", "sport" }, { "VehicleLineup", "sprint" } } do
			local picker = t.maybe(t.find(stage, pair[1]), "Frame")
			local last = if picker then picker:FindFirstChild(pair[2], true) else nil
			if
				found(
					t,
					`{size} {pair[1]}: the picker and its rightmost option were found`,
					{ "picker", "last" },
					{ picker = picker, last = last }
				)
			then
				local before = assert(picker).AbsoluteSize
				require(game:GetService("ReplicatedStorage").FacetLive).click(t.as(last, "TextButton"))
				t.settle(90)
				local after = assert(picker).AbsoluteSize
				t.settle(60)
				local later = assert(picker).AbsoluteSize
				t.check(
					`{size} {pair[1]}: picking the rightmost option keeps the width`,
					math.abs(after.X - before.X) < 1,
					{ before, after }
				)
				t.check(
					`{size} {pair[1]}: the picker stops changing size`,
					(later - after).Magnitude < 0.5,
					{ after, later }
				)
			end
		end
		t.cleanup()
	end
end)

add("color-picker-hex-selection-settles", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.ColorPicker "Colour" {
			style = "inline",
			Size = UDim2.fromOffset(380, 0),
			value = Compose.cell(Color3.fromRGB(218, 195, 145)),
			modes = { "swatches", "spectrum" } :: { "swatches" | "spectrum" | "sliders" | "brick" },
		}
	end, { size = Vector2.new(600, 600), frames = 30, motionLevel = "normal" })
	local format = t.get(stage, "Format", "ScrollingFrame")
	local fill = t.get(format, "SelectionFill", "Frame")
	local live = require(game:GetService("ReplicatedStorage").FacetLive)
	for _, name in { "hex", "hsv", "rgb", "hex" } do
		local segment = t.as(format:FindFirstChild(name), "TextButton")
		live.click(segment)
		t.settle(60)
		local size, position = segment.AbsoluteSize, segment.AbsolutePosition
		local departures, misaligned, overflow = 0, 0, 0
		for _ = 1, 60 do
			t.settle(1)
			departures += if (segment.AbsoluteSize - size).Magnitude > 0.5
					or (segment.AbsolutePosition - position).Magnitude > 0.5
				then 1
				else 0
			misaligned += if (fill.AbsoluteSize - segment.AbsoluteSize).Magnitude > 1
					or (fill.AbsolutePosition - segment.AbsolutePosition).Magnitude > 1
				then 1
				else 0
			overflow += if format.ScrollingEnabled then 1 else 0
		end
		t.check(name .. " keeps its segment geometry after settling", departures == 0, departures)
		t.check(name .. " keeps the highlight on its segment", misaligned == 0, misaligned)
		t.check(name .. " does not oscillate into overflow", overflow == 0, overflow)
	end
end)

add("color-picker-rightmost-mode-stays-put", {}, function(t)
	for _, size in { Vector2.new(1280, 720), Vector2.new(390, 844) } do
		local stage = t.gallery({ size = size, demo = "garage" })
		t.settle(20)
		local live = require(game:GetService("ReplicatedStorage").FacetLive)
		local paint = t.find(stage, "Paint")
		local well = if paint then paint:FindFirstChildWhichIsA("GuiButton", true) else nil
		if found(t, `{size}: the paint picker opens`, { "paint", "well" }, { paint = paint, well = well }) then
			live.click(assert(well))
			t.settle(40)
			local layer = t.maybe(stage:FindFirstAncestorWhichIsA("ScreenGui"), "ScreenGui")
			local panel = if layer
				then t.maybe(assert(layer.Parent):FindFirstChild("ColorPickerModal", true), "Frame")
				else nil
			local modes = t.maybe(panel and panel:FindFirstChild("Modes", true), "Frame")
			local brick = t.maybe(modes and modes:FindFirstChild("brick", true), "TextButton")
			if
				found(
					t,
					`{size}: the Bricks mode segment exists`,
					{ "panel", "modes", "brick" },
					{ panel = panel, modes = modes, brick = brick }
				)
			then
				live.click(assert(brick))
				local samples: { Vector2 } = {}
				for _ = 1, 15 do
					t.settle(10)
					table.insert(samples, assert(panel).AbsoluteSize)
				end
				local first, last = samples[5], samples[#samples]
				t.check(
					`{size}: the panel stops changing size after picking Bricks`,
					(last - first).Magnitude < 1,
					samples
				)
				t.check(`{size}: the panel fits the screen`, last.X <= size.X and last.Y <= size.Y, last)
			end
		end
		t.cleanup()
	end
end)

add("garage-sprint-kart-growth-probe", {}, function(t)
	for _, size in { Vector2.new(1280, 720), Vector2.new(844, 390), Vector2.new(390, 844) } do
		local stage = t.gallery({ size = size, demo = "garage" })
		t.settle(20)
		local picker = t.find(stage, "VehicleLineup")
		local kart = t.maybe(picker and picker:FindFirstChild("sprint", true), "TextButton")
		if
			found(t, `{size}: the sprint kart option was found`, { "picker", "kart" }, { picker = picker, kart = kart })
		then
			local watched: { GuiObject } = {}
			for _, node in stage:GetDescendants() do
				if node:IsA("GuiObject") then
					table.insert(watched, node)
				end
			end
			require(game:GetService("ReplicatedStorage").FacetLive).click(t.as(kart, "TextButton"))
			t.settle(30)
			local early: { [GuiObject]: Vector2 } = {}
			for _, node in watched do
				early[node] = node.AbsoluteSize
			end
			local parts: { [BasePart]: Vector3 } = {}
			local cameras: { [Camera]: CFrame } = {}
			for _, node in stage:GetDescendants() do
				if node:IsA("BasePart") then
					parts[node] = node.Size
				elseif node:IsA("Camera") then
					cameras[node] = node.CFrame
				end
			end
			t.settle(300)
			local growing: { string } = {}
			for _, node in watched do
				local before, after = early[node], node.AbsoluteSize
				if node.Parent and before and (after.X - before.X > 4 or after.Y - before.Y > 4) then
					table.insert(growing, `{node:GetFullName()}: {before} -> {after}`)
				end
			end
			for part, before in parts do
				if part.Parent and (part.Size - before).Magnitude > 0.05 then
					table.insert(growing, `{part:GetFullName()}: {before} -> {part.Size}`)
				end
			end
			for camera, before in cameras do
				if camera.Parent and (camera.CFrame.Position - before.Position).Magnitude > 0.05 then
					table.insert(growing, `{camera:GetFullName()} moved: {before.Position} -> {camera.CFrame.Position}`)
				end
			end
			t.note(`{size} growing`, growing)
			t.check(`{size}: nothing keeps growing after picking Sprint kart`, #growing == 0, growing)
		end
		t.cleanup()
	end
end)

return { cases = cases }
