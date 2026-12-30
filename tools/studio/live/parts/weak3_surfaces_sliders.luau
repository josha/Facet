--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local visibleNamed = Kit.visibleNamed
local layerOf = Kit.layerOf
local partOf = Kit.partOf
local found = Kit.found
local overlap = Kit.overlap
local Panels = require(game:GetService("ReplicatedStorage").FacetLive.parts.weak3_surfaces_panels)
type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type CivilRangeCell = typeof(require("@repo/tools/typecheck/aliases").CivilRangeCell)
type DateRangePreset = typeof(require("@repo/tools/typecheck/aliases").DateRangePreset)
type ColorPickerMode = typeof(require("@repo/tools/typecheck/aliases").ColorPickerMode)
type CivilRange = typeof(require("@repo/tools/typecheck/aliases").CivilRange)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local midline = Panels.midline
local host = Panels.host
local cases: { Case } = {}

local add = Kit.add(cases)

add("slider-custom-knob-footprint", {}, function(t)
	t.note("host", host(t))
	local builds = 0
	local value: NumberCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		value = Compose.cell(50)
		return UI.Slider "Vol" {
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(320, 0),
			value = value,
			onChange = function(next: number)
				value:set(next)
			end,
			min = 0,
			max = 100,
			step = 10,
			thumbContent = function(): Instance
				builds += 1
				return Host.TextLabel "Pip" {
					BackgroundTransparency = 1,
					Text = "x",
					TextSize = 12,
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
				}
			end,
		}
	end, { size = Vector2.new(600, 300), frames = 20 })
	local knob = partOf(stage, "Thumb")
	local mark = knob and partOf(knob, "Pip")
	t.check("the custom knob is built once", builds == 1, builds)
	if found(t, "the Thumb and the caller's Pip were found", { "knob", "mark" }, { knob = knob, mark = mark }) then
		t.stable(knob)
		local k, m = t.rect(assert(knob)), t.rect(assert(mark))
		local floor = assert(knob):FindFirstChildWhichIsA("UISizeConstraint")
		t.note("rects", { knob = k, mark = m, floor = floor and floor.MinSize })
		t.check("the handle is at least as large as the mark", k.w >= m.w - 0.5 and k.h >= m.h - 0.5, { k, m })
		if floor then
			t.near("the handle solves at the control's own floor, not the mark's size", k.w, floor.MinSize.X, 0.5)
		end
		t.inside("the mark is drawn inside the handle", m, k, 0.5)
		value:set(100)
		t.settle(10)
		t.stable(knob)
		t.check("the handle rides the value to the right", assert(knob.AbsolutePosition).X > k.x + 1, {
			before = k.x,
			after = assert(knob.AbsolutePosition).X,
		})
		t.check("setting the value does not rebuild the knob", builds == 1, builds)
	end
end)

add("slider-custom-track-centred", {}, function(t)
	local builds = 0
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local function slider(name: string, vertical: boolean): Frame
			return UI.Slider(name)({
				Position = UDim2.fromOffset(if vertical then 400 else 40, 40),
				Size = if vertical then UDim2.fromOffset(80, 220) else UDim2.fromOffset(320, 0),
				axis = if vertical then "y" else "x",
				value = Compose.cell(40),
				min = 0,
				max = 100,
				trackContent = function(): Instance
					builds += 1
					return Host.Frame "Ramp" {
						Size = if vertical then UDim2.new(0, 6, 1, 0) else UDim2.new(1, 0, 0, 6),
						BorderSizePixel = 0,
						BackgroundColor3 = Color3.new(1, 1, 1),
						Host.UIGradient { Color = ColorSequence.new(Color3.new(1, 0, 0), Color3.new(0, 1, 0)) },
					}
				end,
			})
		end
		return Host.Frame "Sliders" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			slider("Horizontal", false),
			slider("Vertical", true),
		}
	end, { size = Vector2.new(600, 320), frames = 20 })
	for _, name in { "Horizontal", "Vertical" } do
		local slider = t.get(stage, name, "Frame")
		local track, ramp, thumb =
			t.get(slider, "Track", "Frame"), t.get(slider, "Ramp", "Frame"), t.get(slider, "ThumbStop", "Frame")
		for _, extent in { 320, 240 } do
			slider.Size = if name == "Vertical" then UDim2.fromOffset(80, extent) else UDim2.fromOffset(extent, 0)
			t.settle(10)
			local railCenter = ramp.AbsolutePosition + ramp.AbsoluteSize / 2
			local trackCenter = track.AbsolutePosition + track.AbsoluteSize / 2
			local thumbCenter = thumb.AbsolutePosition + thumb.AbsoluteSize / 2
			t.near(name .. " custom track stays centred horizontally", railCenter.X, trackCenter.X, 0.5)
			t.near(name .. " custom track stays centred vertically", railCenter.Y, trackCenter.Y, 0.5)
			if name == "Vertical" then
				t.near("vertical thumb runs on the custom track", thumbCenter.X, railCenter.X, 0.5)
				t.near("vertical custom track keeps its width", ramp.AbsoluteSize.X, 6, 0.5)
			else
				t.near("horizontal thumb runs on the custom track", thumbCenter.Y, railCenter.Y, 0.5)
				t.near("horizontal custom track keeps its height", ramp.AbsoluteSize.Y, 6, 0.5)
			end
		end
	end
	t.check("each custom track is built once", builds == 2, builds)
end)

add("slider-rung-thin-rail-whole-target", {}, function(t)
	t.note("host", host(t))
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Column" {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Host.UIListLayout { Padding = UDim.new(0, 24), SortOrder = Enum.SortOrder.LayoutOrder },
			UI.Slider "Regular" { LayoutOrder = 1, Size = UDim2.fromOffset(320, 0), value = Compose.cell(50) },
			UI.Slider "Compact" {
				LayoutOrder = 2,
				Size = UDim2.fromOffset(320, 0),
				value = Compose.cell(50),
				controlSize = "compact" :: "compact",
			},
		}
	end, { size = Vector2.new(600, 300), frames = 20 })
	local regular, compact = t.find(stage, "Regular"), t.find(stage, "Compact")
	local nodes = {
		thin = partOf(compact, "Rail"),
		normal = partOf(regular, "Rail"),
		track = partOf(compact, "Track"),
		fill = partOf(compact, "Fill"),
	}
	if found(t, "both rails, the compact Track and Fill were found", { "thin", "normal", "track", "fill" }, nodes) then
		t.stable(nodes.track)
		local thin, normal, track =
			t.rect(assert(nodes.thin)), t.rect(assert(nodes.normal)), t.rect(assert(nodes.track))
		t.note("rects", { thin = thin, normal = normal, track = track, fill = t.rect(assert(nodes.fill)) })
		t.check("the compact rail paints thinner than the regular one", thin.h < normal.h - 0.5, { thin.h, normal.h })
		t.check("the compact hit track keeps a whole 44 px target", track.h >= 43.5, track.h)
		t.check(
			"the hit track carries the drag detector",
			assert(nodes.track):FindFirstChildWhichIsA("UIDragDetector") ~= nil,
			assert(nodes.track).ClassName
		)
		t.inside("the thin rail sits inside the whole target", thin, track, 0.5)
		t.near("the thin rail is centred in the target", midline(thin), midline(track), 1)
		t.near("the fill paints at the thin rail height", t.rect(assert(nodes.fill)).h, thin.h, 0.5)
	end
end)

add("dtp-draft-footer-rects", {}, function(t)
	t.note("host", host(t))
	local civil = t.Facet.civilDate
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		open = Compose.cell(false)
		local presets: { DateRangePreset } = {
			{
				id = "week",
				label = "This week",
				range = function(today: CivilDate)
					local start = civil.addDays(today, -(civil.weekday(today) - 1))
					return { start = start, finish = civil.addDays(start, 6) }
				end,
			},
			{
				id = "lastYear",
				label = "Last year",
				range = function(today: CivilDate)
					return {
						start = { year = today.year - 1, month = 1, day = 1 },
						finish = { year = today.year - 1, month = 12, day = 31 },
					}
				end,
			},
		}
		local range = (function(): CivilRangeCell
			return Compose.cell({
				start = { year = 2026, month = 9, day = 1, hour = nil :: number?, minute = nil :: number? },
				finish = { year = 2026, month = 9, day = 3, hour = nil :: number?, minute = nil :: number? },
			} :: CivilRange)
		end)()
		return Host.Frame "Holder" {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(360, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			UI.DateTimePicker "Window" {
				label = "Season window",
				selection = "range" :: "range",
				range = range,
				onRangeChange = function(next: CivilRange?)
					range:set(assert(next))
				end,
				clock = function()
					return { year = 2026, month = 9, day = 23, hour = nil :: number?, minute = nil :: number? }
				end,
				draft = true,
				isPresented = open,
				presets = presets,
			},
		}
	end, { size = Vector2.new(1280, 720), frames = 20 })
	open:set(true)
	t.settle(20)
	local layer = layerOf(stage)
	local surface = visibleNamed(t, assert(layer), "CalendarSurface")
	local actions = surface and partOf(surface, "Actions")
	local nodes = {
		surface = surface,
		actions = actions,
		reset = actions and partOf(actions, "ResetAll"),
		cancel = actions and partOf(actions, "Cancel"),
		apply = actions and partOf(actions, "Apply"),
		preset = surface and partOf(surface, "Preset-week"),
	}
	if
		found(
			t,
			"the draft calendar, its footer and a preset chip were found",
			{ "surface", "actions", "reset", "cancel", "apply", "preset" },
			nodes
		)
	then
		t.stable(nodes.surface)
		local row, reset, cancel, apply =
			t.rect(assert(actions)),
			t.rect(assert(nodes.reset)),
			t.rect(assert(nodes.cancel)),
			t.rect(assert(nodes.apply))
		local chip = t.rect(assert(nodes.preset))
		t.note("rects", { row = row, reset = reset, cancel = cancel, apply = apply, chip = chip })
		t.check("Reset all, then Cancel, then Apply from the leading edge", reset.x < cancel.x and cancel.x < apply.x, {
			reset.x,
			cancel.x,
			apply.x,
		})
		t.near("Reset all starts at the footer's leading edge", reset.x, row.x, 1)
		t.near("Apply ends at the footer's trailing edge", apply.r, row.r, 1)
		t.check("the footer buttons share one line", math.abs(midline(reset) - midline(apply)) <= 1, {
			midline(reset),
			midline(apply),
		})
		t.check("the compact preset chip is shorter than Apply", chip.h < apply.h - 0.5, { chip.h, apply.h })
		t.inside("the footer stays inside the calendar", assert(actions), assert(nodes.surface), 1)
		local rules = { header = partOf(nodes.surface, "HeaderRule"), footer = partOf(nodes.surface, "FooterRule") }
		if found(t, "both rules were found", { "header", "footer" }, rules) then
			t.check("the footer rule is above the footer", t.rect(assert(rules.footer)).b <= row.y + 0.5, {
				rule = t.rect(assert(rules.footer)).b,
				footer = row.y,
			})
		end
	end
	open:set(false)
end)

add("color-swatch-square-cells", {}, function(t)
	t.note("host", host(t))
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		open = Compose.cell(false)
		local value = Compose.cell(Color3.fromRGB(255, 196, 0))
		local swatches: { Color3 | { read color: Color3, read label: string? } } =
			{ { color = Color3.fromRGB(255, 196, 0) }, { color = Color3.fromRGB(20, 20, 24) } }
		return UI.ColorPicker "Trim" {
			Position = UDim2.fromOffset(40, 40),
			value = value,
			onChange = function(next: Color3)
				value:set(next)
			end,
			isPresented = open,
			swatches = swatches,
		}
	end, { size = Vector2.new(1280, 720), frames = 20 })
	open:set(true)
	t.settle(20)
	local layer = layerOf(stage)
	local grid = t.as(visibleNamed(t, assert(layer), "Swatches"), "Frame")
	if found(t, "the swatch grid was found", { "grid" }, { grid = grid }) then
		t.stable(grid)
		local cells: { GuiObject } = {}
		for _, child in grid:GetChildren() do
			if child:IsA("GuiObject") then
				table.insert(cells, child)
			end
		end
		t.check("two swatch cells", #cells == 2, #cells)
		for _, cell in cells do
			local r = t.rect(cell)
			t.check(`{cell.Name} solves square at 44x44`, math.abs(r.w - 44) <= 0.5 and math.abs(r.h - 44) <= 0.5, {
				r.w,
				r.h,
			})
		end
		if #cells == 2 then
			t.check("the two cells do not overlap", not overlap(t.rect(cells[1]), t.rect(cells[2])))
		end
		t.near("the short grid is two cells and one gap wide", grid.AbsoluteSize.X, 2 * 44 + 4, 0.5)
	end
	open:set(false)
end)

add("color-brick-field-above-grid", {}, function(t)
	t.note("host", host(t))
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local value = Compose.cell(Color3.fromRGB(255, 0, 0))
		local modes: { ColorPickerMode } = { "brick" }
		return UI.ColorPicker "Brick" {
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(420, 0),
			value = value,
			onChange = function(next: Color3)
				value:set(next)
			end,
			style = "inline" :: "inline",
			modes = modes,
		}
	end, { size = Vector2.new(1280, 900), frames = 20 })
	local field, grid = partOf(stage, "NameField"), partOf(stage, "BrickGrid")
	local name = field and partOf(field, "BrickName")
	if
		found(
			t,
			"the brick name field and grid were found",
			{ "field", "grid", "name" },
			{ field = field, grid = grid, name = name }
		)
	then
		t.stable(grid)
		local f, g = t.rect(assert(field)), t.rect(assert(grid))
		t.note("rects", { field = f, grid = g })
		t.check("the brick name field is above its grid", f.b <= g.y + 0.5, { field = f.b, grid = g.y })
		t.check("the field and the grid do not overlap", not overlap(f, g))
		t.check("the field is visible", t.visible(assert(field)) and f.h > 0.5, f)
	end
end)

return { cases = cases }
