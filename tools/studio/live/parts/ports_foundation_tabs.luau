--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local sameColor = Kit.sameColor
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local Pickers = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_foundation_pickers)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local styled = Pickers.styled
local numberOf = Pickers.numberOf
local point = Pickers.point
local authored = Pickers.authored
local desktop = Pickers.desktop
local inputFacts = Pickers.inputFacts
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

local INK = Color3.new(0.97, 0.97, 0.98)
local ON_INK = Color3.new(0.07, 0.07, 0.08)

local function rgb(color: Color3): { r: number, g: number, b: number }
	return { r = color.R, g = color.G, b = color.B }
end
type LinkValue = { more: TextButton, always: TextButton, target: { number } }

add("tab-rung", {}, function(t: LiveTest)
	desktop(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return UI.TabView "Pages" {
			placement = "topBar" :: "topBar",
			controlSize = "compact" :: "compact",
			selection = Compose.cell("a"),
			tabs = {
				{
					id = "a",
					label = "Alpha",
					content = function()
						return Host.Frame { Name = "PA", BackgroundTransparency = 1 }
					end,
				} :: Tab,
				{
					id = "b",
					label = "Beta",
					content = function()
						return Host.Frame { Name = "PB", BackgroundTransparency = 1 }
					end,
				} :: Tab,
			},
		}
	end, { size = Vector2.new(600, 400), frames = 20 })
	local strip = t.maybe(t.find(stage, "Tabs"), "ScrollingFrame")
	t.check("the strip exists", strip ~= nil)
	if not strip then
		return
	end
	t.stable(strip)
	local s = t.rect(strip)
	t.note("input", inputFacts())
	t.near("the strip is 44 px", s.h, 44, 0.5)
	for _, id in { "a", "b" } do
		local tab = t.maybe(strip:FindFirstChild(id, true), "TextButton")
		t.check(`tab {id} found`, tab ~= nil)
		if tab then
			local r = t.rect(tab)
			t.near(`tab {id} is 36 px`, r.h, 36, 0.5)
			t.near(`tab {id} is centred in the strip`, r.y + r.h / 2, s.y + s.h / 2, 1)
		end
	end
	local indicator = visibleNamed(t, stage, "SelectionIndicator")
	local selected = t.maybe(strip:FindFirstChild("a", true), "TextButton")
	t.check("the underline exists", indicator ~= nil)
	if indicator and selected then
		local u, r = t.rect(indicator), t.rect(selected)
		t.note("underline", { u.x, u.y, u.w, u.h })
		t.near("the underline sits at the bottom of the tab", u.b, r.b, 1)
		t.check("the underline is under the chosen tab", u.x >= r.x - 1 and u.r <= r.r + 1, { u.x, u.r, r.x, r.r })
	end
end)

interactive(
	"sheet-adaptive",
	{},
	"setup presents the adaptive Sheet at 1200x800 with the mouse and samples the slide; step phone; step narrow",
	function(t: LiveTest)
		desktop(t)
		local presented: BooleanCell = t.Facet.Compose.cell(false)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return UI.Sheet "Sheet" {
				isPresented = presented,
				detent = Compose.cell("medium"),
				placement = "adaptive" :: "adaptive",
				title = "Inspector",
				content = function(): Instance
					return Host.Frame { Name = "Copy", BackgroundTransparency = 1, Size = UDim2.fromOffset(200, 120) }
				end,
			}
		end, { size = Vector2.new(1200, 800), motionLevel = "normal", frames = 12 })
		local value = { stage = stage }
		presented:set(true)
		local samples = {}
		for _ = 1, 40 do
			task.wait()
			local panel = visibleNamed(t, stage, "SheetPanel")
			if panel then
				table.insert(samples, panel.AbsolutePosition.X)
			end
		end
		local panel = visibleNamed(t, stage, "SheetPanel")
		t.check("the sheet is shown", panel ~= nil)
		if not panel then
			return value
		end
		t.stable(panel)
		local p, room = t.rect(panel), t.rect(stage)
		t.note(
			"desktop",
			{ panel = { p.x, p.y, p.w, p.h }, room = { room.x, room.y, room.w, room.h }, input = inputFacts() }
		)
		t.check(
			"placement is side",
			panel:GetAttribute("FacetPlacement") == "side",
			panel:GetAttribute("FacetPlacement")
		)
		t.near("the panel right edge is the room right edge", p.r, room.r, 1)
		t.check("the panel is narrower than the room", p.w < room.w - 100, p.w)
		t.note("slide x samples", samples)
		t.check(
			"it slid in from the right edge",
			#samples > 2 and samples[1] > p.x + 20,
			{ first = samples[1], final = p.x }
		)
		return value
	end,
	{
		phone = function(t: LiveTest, value: { stage: Frame })
			t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, restore = "xbox" })
			local panel = visibleNamed(t, value.stage, "SheetPanel")
			t.check("the sheet is shown", panel ~= nil)
			if panel then
				t.stable(panel)
				local p, room = t.rect(panel), t.rect(value.stage)
				t.check(
					"touch moves it to the bottom",
					panel:GetAttribute("FacetPlacement") == "bottom",
					panel:GetAttribute("FacetPlacement")
				)
				t.near("the panel bottom is the room bottom", p.b, room.b, 1)
				t.near("the panel is centred", p.x + p.w / 2, room.x + room.w / 2, 1)
			end
		end,
		narrow = function(t: LiveTest, value: { stage: Frame })
			desktop(t)
			t.cleanup()
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
				return UI.Sheet "Sheet" {
					isPresented = Compose.cell(true),
					detent = Compose.cell("medium"),
					placement = "adaptive" :: "adaptive",
					title = "Inspector",
					content = function(): Instance
						return Host.Frame {
							Name = "Copy",
							BackgroundTransparency = 1,
							Size = UDim2.fromOffset(200, 120),
						}
					end,
				}
			end, { size = Vector2.new(390, 800), frames = 20 })
			local panel = visibleNamed(t, stage, "SheetPanel")
			t.check("the narrow sheet is shown", panel ~= nil)
			if panel then
				t.stable(panel)
				local p, room = t.rect(panel), t.rect(stage)
				t.check("the input is the mouse", not UserInputService.TouchEnabled, inputFacts())
				t.check(
					"390 px keeps the bottom",
					panel:GetAttribute("FacetPlacement") == "bottom",
					panel:GetAttribute("FacetPlacement")
				)
				t.near("the panel bottom is the room bottom", p.b, room.b, 1)
			end
		end,
	}
)

add("outline-indent", {}, function(t: LiveTest)
	desktop(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Board" {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			UI.DisclosureGroup "G" {
				label = "Components",
				appearance = "outline" :: "outline",
				textSize = "label" :: "label",
				indent = "m" :: "m",
				expanded = Compose.cell(true),
				Size = UDim2.fromOffset(320, 0),
				content = function(): Instance
					return Host.TextLabel {
						Name = "Row",
						Text = "Button",
						Size = UDim2.fromOffset(120, 28),
						BackgroundTransparency = 1,
					}
				end,
			},
		}
	end, { size = Vector2.new(600, 400), frames = 30 })
	local group = t.maybe(t.find(stage, "G"), "Frame")
	local row = t.maybe(t.find(stage, "Row"), "TextLabel")
	local header = t.maybe(t.find(stage, "Header"), "TextButton")
	t.check("the group, header and row exist", group ~= nil and row ~= nil and header ~= nil)
	if not (group and row and header) then
		return
	end
	t.stable(row)
	local g, r = t.rect(group), t.rect(row)
	t.note("rects", { group = { g.x, g.y, g.w, g.h }, row = { r.x, r.y, r.w, r.h } })
	t.near("the content is 16 px right of the group edge", r.x - g.x, 16, 0.5)
	t.check("the header has no selected tag", not header:HasTag("facet-selected"), header:GetTags())
	local plate = styled(header, "BackgroundTransparency")
	t.check("the expanded header paints no plate", plate == 1, plate)
	local title = t.maybe(header:FindFirstChild("Title", true), "TextLabel")
	t.check("the header title exists", title ~= nil)
	if title then
		local neutral = t.Facet.themes.neutralPackage()
		local label = neutral.metrics and neutral.metrics.typography and neutral.metrics.typography.label
		local expected = if label then label.size else nil
		local size = numberOf(title, "TextSize")
		t.note("label role", expected)
		t.check("the neutral theme has a label type size", type(expected) == "number", expected)
		t.near("the title is at the label type size", size, expected or 0, 0.01)
	end
end)

add("selection-marks", {}, function(t: LiveTest)
	desktop(t)
	local package = authored(t, "Ink", { selection = rgb(INK), onSelection = rgb(ON_INK) })
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return UI.VStack "Board" {
			gap = "s",
			UI.Chip "Pick" { label = "Pick", selected = Compose.cell(true) },
			UI.Toggle "Check" {
				label = "Check",
				presentation = "checkbox" :: "checkbox",
				value = Compose.cell(true),
			},
			UI.Toggle "Sound" { label = "Sound", value = Compose.cell(true) },
			UI.Slider "Vol" { value = Compose.cell(0.5), min = 0, max = 1 },
			UI.TabView "Pages" {
				placement = "topBar" :: "topBar",
				indicator = "underline" :: "underline",
				selection = Compose.cell("a"),
				Size = UDim2.fromOffset(400, 120),
				tabs = {
					{
						id = "a",
						label = "A",
						content = function()
							return Host.Frame { Name = "PA", BackgroundTransparency = 1 }
						end,
					} :: Tab,
					{
						id = "b",
						label = "B",
						content = function()
							return Host.Frame { Name = "PB", BackgroundTransparency = 1 }
						end,
					} :: Tab,
				},
			},
		}
	end, { theme = package, size = Vector2.new(800, 600), frames = 30 })
	local function paint(where: string, node: Instance?, property: string, want: Color3)
		t.check(`{where} found`, node ~= nil)
		if node then
			local got = styled(node, property)
			t.check(`{where} {property} is the authored ink`, sameColor(got, want), tostring(got))
		end
	end
	local chip = t.find(stage, "Pick")
	paint("chosen Chip plate", chip, "BackgroundColor3", INK)
	paint("chosen Chip text", chip, "TextColor3", ON_INK)
	local check = t.find(stage, "Check")
	local box = check and check:FindFirstChild("Indicator", true)
	paint("checked box", box, "BackgroundColor3", INK)
	local tick = box and box:FindFirstChild("Check")
	t.check("the tick is visible", tick ~= nil and t.visible(tick))
	paint("tick", tick, "ImageColor3", ON_INK)
	local sound = t.find(stage, "Sound")
	local track = sound and sound:FindFirstChild("Indicator", true)
	paint("switch track", track, "BackgroundColor3", INK)
	paint("switch knob", track and track:FindFirstChild("Mark"), "BackgroundColor3", ON_INK)
	local fill = nil
	local vol = t.find(stage, "Vol")
	for _, node in if vol then vol:GetDescendants() else {} do
		if node:HasTag("facet-slider-fill") then
			fill = node
		end
	end
	paint("slider fill", fill, "BackgroundColor3", INK)
	paint("tab underline", visibleNamed(t, stage, "SelectionIndicator"), "BackgroundColor3", INK)
end)

interactive(
	"selection-mark-hover",
	{},
	"setup mounts a chosen Chip under an authored selection; move the mouse over the chip; step hovered",
	function(t: LiveTest)
		desktop(t)
		local package = authored(t, "InkHover", { selection = rgb(INK), onSelection = rgb(ON_INK) })
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Board" {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				UI.Chip "Pick" {
					label = "Pick",
					selected = Compose.cell(true),
					Position = UDim2.fromOffset(200, 200),
				},
			}
		end, { theme = package, size = Vector2.new(800, 600), frames = 20 })
		local chip = t.maybe(t.find(stage, "Pick"), "TextButton")
		local value = { chip = chip, target = if chip then point(chip) else nil }
		t.note("chip point", value.target)
		return value
	end,
	{
		hovered = function(t: LiveTest, value: { chip: TextButton?, target: { number }? })
			local chip = value.chip
			t.check(
				"the chip is hovered",
				chip and chip.GuiState == Enum.GuiState.Hover,
				chip and tostring(chip.GuiState)
			)
			local got = chip and styled(chip, "BackgroundColor3")
			t.check("the hovered chosen chip keeps the ink", sameColor(got, INK), tostring(got))
		end,
	}
)

interactive(
	"underline-live",
	{},
	"setup mounts hover and always link Buttons; step rest; move the mouse over More; step hovered; move the mouse to 20,500; step left; step selected",
	function(t: LiveTest)
		desktop(t)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame "Board" {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				UI.Button "More" {
					label = "Learn more",
					appearance = "link" :: "link",
					underline = "hover" :: "hover",
					Position = UDim2.fromOffset(200, 200),
				},
				UI.Button "Always" {
					label = "Terms",
					appearance = "link" :: "link",
					underline = "always" :: "always",
					Position = UDim2.fromOffset(200, 300),
				},
			}
		end, { size = Vector2.new(800, 600), frames = 20 })
		local more = t.get(stage, "More", "TextButton")
		local always = t.get(stage, "Always", "TextButton")
		local value: LinkValue = { more = more, always = always, target = point(more) }
		t.note("More point", value.target)
		return value
	end,
	{
		rest = function(t: LiveTest, value: LinkValue)
			t.check(
				"hover link has no underline at rest",
				value.more and value.more.Text == "Learn more",
				value.more and value.more.Text
			)
			t.check(
				"always link is underlined at rest",
				value.always and value.always.Text == "<u>Terms</u>" and value.always.RichText,
				value.always and value.always.Text
			)
		end,
		hovered = function(t: LiveTest, value: LinkValue)
			t.check("More is hovered", value.more.GuiState == Enum.GuiState.Hover, tostring(value.more.GuiState))
			t.check("hover underlines the label", value.more.Text == "<u>Learn more</u>", value.more.Text)
		end,
		left = function(t: LiveTest, value: LinkValue)
			t.check("More is idle", value.more.GuiState == Enum.GuiState.Idle, tostring(value.more.GuiState))
			t.check("leaving clears the underline", value.more.Text == "Learn more", value.more.Text)
		end,
		selected = function(t: LiveTest, value: LinkValue)
			GuiService.SelectedObject = value.more
			t.settle(4)
			t.check("More holds the selection", selectedName() == "More", selectedName())
			t.check("selection underlines the label", value.more.Text == "<u>Learn more</u>", value.more.Text)
			GuiService.SelectedObject = nil
			t.settle(4)
			t.check("clearing the selection clears it", value.more.Text == "Learn more", value.more.Text)
		end,
	}
)

return { cases = cases }
