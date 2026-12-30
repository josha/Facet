--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local partOf = Kit.partOf
local found = Kit.found
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_fields)
local Dates = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_dates)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type StringReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").StringReadOnlyValue)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type ChipRequestProps = typeof(require("@repo/tools/typecheck/aliases").ChipRequestProps)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local sameRect = Fields.sameRect
local styled = Fields.styled
local numberOf = Fields.numberOf
local themeNamed = Fields.themeNamed
local layerOf = Fields.layerOf
local singleSpec = Dates.singleSpec
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

interactive(
	"dtp-menu-centred",
	{},
	"afterReturn: press Return once (the Year menu button holds the selection)",
	function(t)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Holder" {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(40, 40),
				Size = UDim2.fromOffset(360, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				UI.DateTimePicker(singleSpec(Compose, { style = "inline" :: "inline" }), "Date"),
			}
		end, { frames = 20 })
		local year = t.get(stage, "Year", "TextButton")
		local value = { layer = assert(layerOf(stage)), year = year }
		if not found(t, "the Year menu button was found", { "year" }, { year = year }) then
			return value
		end
		GuiService.SelectedObject = year
		t.settle(4)
		t.check("the Year button holds the selection", GuiService.SelectedObject == year, selectedName())
		t.note("input", "Native Return activates the selected Year button.")
		return value
	end,
	{
		afterReturn = function(t: LiveTest, value: { layer: LayerCollector, year: GuiObject })
			t.settle(10)
			local panel = visibleNamed(t, value.layer, "MenuPanel")
			if not panel then
				t.check("the Year menu opened", false)
				return
			end
			t.stable(panel)
			local rows = partOf(panel, "MenuRows")
			local count = 0
			if rows then
				for _, child in rows:GetChildren() do
					if child:IsA("GuiButton") then
						count += 1
					end
				end
			end
			t.note("year rows", count)
			local selected = GuiService.SelectedObject
			t.check(
				"the shown year 2026 holds the selection",
				selected ~= nil and selected.Name == "2026",
				selectedName()
			)
			if selected then
				local window = partOf(panel, "MenuScroll")
				t.check("the Year menu has a native scrolling window", window ~= nil and window:IsA("ScrollingFrame"))
				if not window or not window:IsA("ScrollingFrame") then
					return
				end
				local p, s = window.AbsolutePosition, t.rect(selected)
				local bottom = p.Y + window.AbsoluteWindowSize.Y
				t.check("the 2026 row is scrolled into view", s.y >= p.Y - 0.5 and s.b <= bottom + 0.5, {
					row = { s.y, s.b },
					window = { p.Y, bottom },
				})
			end
			t.inside("the Year menu stays inside the screen", panel, value.layer, 1)
			GuiService.SelectedObject = nil
		end,
	}
)

local function contentStart(t: LiveTest, row: Instance): number
	local left = math.huge
	for _, node in row:GetDescendants() do
		if node:IsA("GuiObject") and t.visible(node) and node.AbsoluteSize.X > 0.5 and node.AbsoluteSize.Y > 0.5 then
			local text = (node:IsA("TextLabel") and node.ContentText ~= "")
			local skinned = node:FindFirstAncestor("SkinBoundary") ~= nil or node.Name == "SkinBoundary"
			if not skinned and (text or node:IsA("ImageLabel") or node.Name == "Indicator") then
				left = math.min(left, node.AbsolutePosition.X)
			end
		end
	end
	return left
end

local function labelX(row: Instance, words: string): number?
	for _, node in row:GetDescendants() do
		if node:IsA("TextLabel") and node.ContentText == words then
			return node.AbsolutePosition.X
		end
	end
	return nil
end

add("toggle-row-align", {}, function(t)
	for _, themeName in { "Neutral", "PixelQuest", "FantasyOrnate" } do
		local package = themeNamed(t, themeName)
		if not package then
			t.note(`{themeName}`, "theme package is not in ReplicatedStorage.FacetThemes; skipped")
			continue
		end
		local stage = t.openScenario("action_controls", { size = Vector2.new(932, 900), theme = package })
		local rows = {
			{ node = t.find(stage, "Equipment"), words = "Manage equipment" },
			{ node = t.find(stage, "Assist"), words = "Driving assistance" },
			{ node = t.find(stage, "Music"), words = "Music volume" },
		}
		if
			not found(
				t,
				`{themeName}: the Button, Toggle and Slider rows were found`,
				{ "button", "toggle", "slider" },
				{
					button = rows[1].node,
					toggle = rows[2].node,
					slider = rows[3].node,
				}
			)
		then
			t.cleanup()
			continue
		end
		t.stable(t.as(rows[3].node, "Frame"))
		local starts, labels = {}, {}
		for index, row in rows do
			starts[index] = contentStart(t, assert(row.node))
			labels[index] = labelX(assert(row.node), row.words) or -1
		end
		t.note(`{themeName} content start x`, starts)
		t.note(`{themeName} label x`, labels)
		t.check(
			`{themeName}: the three rows start their icon column at the same x`,
			math.abs(starts[1] - starts[2]) <= 1 and math.abs(starts[1] - starts[3]) <= 1,
			starts
		)
		t.check(
			`{themeName}: the three rows start their labels at the same x`,
			math.abs(labels[1] - labels[2]) <= 1 and math.abs(labels[1] - labels[3]) <= 1,
			labels
		)
		local toggle = t.as(rows[2].node, "TextButton")
		t.check(
			`{themeName}: the switch row shows no plate at rest`,
			numberOf(toggle, "BackgroundTransparency") >= 0.99,
			styled(toggle, "BackgroundTransparency")
		)
		GuiService.SelectedObject = toggle
		t.settle(6)
		t.check(
			`{themeName}: the switch row shows no plate when selected`,
			numberOf(toggle, "BackgroundTransparency") >= 0.99,
			styled(toggle, "BackgroundTransparency")
		)
		GuiService.SelectedObject = nil
		t.cleanup()
	end
	t.note("not checked", "the hover state needs a pointer over the row")
end)

interactive(
	"chip-edit-live",
	{},
	"afterDelete: press Delete or ButtonX once (the Friends chip holds the selection)",
	function(t)
		local value = {}
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			value.tokens = Compose.cell({ "Rain", "No assists", "Friends" } :: { string })
			local editing: BooleanCell = Compose.cell(true)
			local initialChosen: { [string]: boolean } = {}
			local chosen = Compose.cell(initialChosen)
			return Host.ScrollingFrame "Tokens" {
				Position = UDim2.fromOffset(40, 40),
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(700, 60),
				AutomaticCanvasSize = Enum.AutomaticSize.X,
				CanvasSize = UDim2.new(),
				ScrollBarThickness = 6,
				Host.Frame "Row" {
					BackgroundTransparency = 1,
					Size = UDim2.new(),
					AutomaticSize = Enum.AutomaticSize.XY,
					Host.UIListLayout {
						FillDirection = Enum.FillDirection.Horizontal,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					},
					Compose.OrderedCollection {
						from = value.tokens,
						key = function(item: string): string
							return item
						end,
						render = function(current: StringReadOnlyValue): GuiObject
							local item = current:peek()
							local spec: ChipRequestProps = {
								label = item,
								controlSize = "compact" :: "compact",
								selected = function(use: Use)
									return use(chosen)[item] == true
								end,
								onToggle = function(next: boolean)
									local copy = table.clone(chosen:peek())
									copy[item] = next
									chosen:set(copy)
								end,
								editing = editing,
								onRemove = function()
									local rest = {}
									for _, entry in value.tokens:peek() do
										if entry ~= item then
											table.insert(rest, entry)
										end
									end
									value.tokens:set(rest)
								end,
							}
							return UI.Chip(spec, item)
						end,
					},
				},
			}
		end, { size = Vector2.new(800, 200), frames = 20 })
		local row = t.get(stage, "Row", "Frame")
		if not found(t, "the chip row was found", { "row" }, { row = row }) then
			return value
		end
		t.stable(row)
		for _, name in { "Rain", "No assists", "Friends" } do
			local chip = t.maybe(row:FindFirstChild(name), "TextButton")
			local mark = partOf(chip, "Remove")
			if
				not found(
					t,
					`{name} chip and its Remove mark were found`,
					{ "chip", "mark" },
					{ chip = chip, mark = mark }
				)
			then
				continue
			end
			t.check(`{name}: the Remove mark shows while editing`, t.visible(assert(mark)), assert(mark).Visible)
			t.inside(`{name}: the Remove mark lies inside the chip`, assert(mark), assert(chip), 0.5)
			local stops = {}
			for _, node in assert(chip):GetDescendants() do
				if node:IsA("GuiObject") and node.Selectable then
					table.insert(stops, node.Name)
				end
			end
			t.check(`{name}: the chip keeps one selection stop`, assert(chip).Selectable and #stops == 0, stops)
		end
		GuiService.SelectedObject = t.as(row:FindFirstChild("Friends"), "TextButton")
		t.settle(4)
		t.check("the last chip Friends holds the selection", selectedName() == "Friends", selectedName())
		t.note("removal key", "the driver presses Delete or ButtonX; live.press records the delivered input")
		return value
	end,
	{
		afterDelete = function(t, value)
			t.settle(6)
			local tokens = value.tokens:peek()
			t.check("Delete removes exactly one chip", #tokens == 2, tokens)
			t.check("the removed chip is Friends", table.find(tokens, "Friends") == nil, tokens)
			t.check("the new last chip No assists takes the selection", selectedName() == "No assists", selectedName())
			GuiService.SelectedObject = nil
		end,
	}
)

add("picker-field-live", {}, function(t)
	local stage, built = t.openScenario("selection_controls", { size = Vector2.new(1280, 720) })
	local driver = t.find(stage, "Driver")
	local control = partOf(driver, "Control")
	local label = t.maybe(control and control:FindFirstChild("Label") or partOf(control, "Label"), "TextLabel")
	local trigger = partOf(control, "Trigger")
	if
		not found(
			t,
			"Driver has Control, Label and Trigger",
			{ "control", "label", "trigger" },
			{ control = control, label = label, trigger = trigger }
		)
	then
		return
	end
	t.stable(trigger)
	local l, tr = t.rect(assert(label)), t.rect(assert(trigger))
	t.check("the Trigger sits below the Label", tr.y >= l.b - 0.5, { trigger = tr.y, label = l.b })
	t.near("the Trigger starts at the Label left edge", tr.x, l.x, 1)
	t.check("the Trigger is narrower than 400 px", tr.w < 400, tr.w)
	t.check(
		"the required mark rides the label",
		string.sub(t.as(label, "TextLabel").ContentText, -2) == " *",
		t.as(label, "TextLabel").ContentText
	)
	local result = built.steps.driverError()
	t.settle(6)
	t.stable(trigger)
	t.check("the error is on", result.error ~= "", result)
	t.check(
		"the error does not move the Trigger",
		sameRect(t.rect(assert(trigger)), tr),
		{ before = tr, after = t.rect(assert(trigger)) }
	)
	t.check("the Trigger takes the danger paint", assert(trigger):HasTag("facet-invalid"), assert(trigger):GetTags())
	local words = t.maybe(partOf(driver, "Validation"), "TextLabel")
	t.check(
		"the error replaces the hint",
		words ~= nil and words.ContentText == result.error,
		words and words.ContentText
	)
	local stroke = assert(trigger):FindFirstChildWhichIsA("UIStroke", true)
	t.note(
		"trigger stroke colour with the error",
		if stroke then tostring(styled(stroke, "Color")) else "no UIStroke instance"
	)
	built.steps.driverError()
	t.settle(6)
	t.check(
		"clearing the error removes the danger paint",
		not assert(trigger):HasTag("facet-invalid"),
		assert(trigger):GetTags()
	)
end)

return { cases = cases }
