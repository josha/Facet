--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local visibleNamed = Kit.visibleNamed
local overlap = Kit.overlap
type PaletteExtra = typeof(require("@repo/tools/typecheck/aliases").PaletteExtra)
type StringMenuItem = typeof(require("@repo/tools/typecheck/aliases").StringMenuItem)
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type PickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

local function styled(node: Instance, property: string): unknown
	local ok, value = pcall(function()
		return node:GetStyled(property)
	end)
	if ok and value ~= nil then
		return value
	end
	return ((node :: unknown) :: { [string]: unknown })[property]
end

local function numberOf(node: Instance, property: string): number
	local value = styled(node, property)
	assert(type(value) == "number", `{node.Name} {property} is not a number`)
	return value
end

local function point(node: GuiObject): { number }
	local inset = GuiService:GetGuiInset()
	local at, size = node.AbsolutePosition, node.AbsoluteSize
	return { math.floor(at.X + size.X / 2 + inset.X + 0.5), math.floor(at.Y + size.Y / 2 + inset.Y + 0.5) }
end

local function define(
	t: LiveTest,
	name: string,
	fields: {
		read metrics: index<ThemeDefinition, "metrics">,
		read style: index<ThemeDefinition, "style">,
	}
): LiveTheme
	local themes = t.Facet.themes
	local spec: ThemeDefinition = {
		base = themes.neutralPackage(),
		identity = { id = string.lower(name), displayName = name, schemaVersion = themes.SCHEMA, version = "1.0.0" },
		metrics = fields.metrics,
		style = fields.style,
	}
	local package, report = themes.define(spec)
	return assert(package, `{name} theme: {report.errors[1] and report.errors[1].message}`)
end

local function authored(t: LiveTest, name: string, extra: PaletteExtra, palette: string?): LiveTheme
	local neutral = t.Facet.themes.neutralPackage()
	local chosen = neutral.style.themes[1]
	for _, entry in neutral.style.themes do
		if palette and entry.name == palette then
			chosen = entry
		end
	end
	local merged = table.clone(assert(chosen.extra))
	merged.selection = extra.selection or merged.selection
	merged.onSelection = extra.onSelection or merged.onSelection
	merged.dimDisabledPlates = extra.dimDisabledPlates or merged.dimDisabledPlates
	return define(t, name, {
		style = { defaultTheme = name, themes = { { name = name, colors = chosen.colors, extra = merged } } },
	})
end

local function desktop(t: LiveTest)
	local simulator = game:GetService("StudioDeviceSimulatorService")
	pcall(function()
		simulator:StopSimulationAsync()
	end)
	t.settle(30)
end

local function inputFacts()
	return {
		touch = UserInputService.TouchEnabled,
		gamepad = UserInputService.GamepadEnabled,
		mouse = UserInputService.MouseEnabled,
		preferred = tostring(UserInputService.PreferredInput),
	}
end

local MENU_ROWS = { "a", "b", "c" }
local PICKER_ROWS = { "slow", "normal", "fast" }

type MenuValue = {
	open: BooleanCell,
	chosen: string?,
	stage: Frame?,
	panel: GuiObject?,
	pickerPanel: GuiObject?,
	target: { number }?,
	trigger: { number }?,
}
type RowRect = { id: string, node: GuiObject?, rect: LiveRect? }

local function rowRects(t: LiveTest, panel: Instance?, ids: { string }): { RowRect }
	local out: { RowRect } = {}
	for _, id in ids do
		local row = t.maybe(panel and panel:FindFirstChild(id, true), "GuiObject")
		table.insert(out, { id = id, node = row, rect = if row then t.rect(row) else nil })
	end
	return out
end

local function checkRows(t: LiveTest, where: string, panel: GuiObject?, ids: { string }, height: number)
	t.check(`{where} panel is open`, panel ~= nil)
	if not panel then
		return
	end
	t.stable(panel)
	local rows = rowRects(t, panel, ids)
	for index, row in rows do
		local rect = row.rect
		if not rect then
			t.check(`{where} row {row.id} found`, false)
			continue
		end
		t.near(`{where} row {row.id} is {height} px`, rect.h, height, 0.5)
		local following = rows[index + 1]
		local below = following and following.rect
		if following and below then
			t.check(`{where} rows {row.id} and {following.id} do not overlap`, not overlap(rect, below), {
				rect.y,
				rect.b,
				below.y,
			})
		end
	end
end

interactive(
	"dense-menu-and-picker-rows",
	{},
	"setup opens the Menu under mouse-only input; step pointer; click the middle of row b; step clicked; step touch; step gamepad; step desktop; click the Picker trigger; step picker; step pickertouch",
	function(t: LiveTest)
		desktop(t)
		local open: BooleanCell = t.Facet.Compose.cell(true)
		local value: MenuValue = { open = open }
		local dense = define(t, "Dense", { metrics = { targetSizes = { minimum = 44, pointer = 28 } } })
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local function item(id: string, label: string): StringMenuItem
				return {
					id = id,
					label = label,
					onSelect = function()
						value.chosen = id
					end,
				}
			end
			return Host.Frame "Board" {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				UI.Menu {
					Name = "Options",
					label = "Options",
					items = { item("a", "Alpha"), item("b", "Beta"), item("c", "Gamma") },
					isPresented = open,
					Position = UDim2.fromOffset(120, 80),
				},
				UI.Picker {
					Name = "Speed",
					style = "menu" :: "menu",
					selected = Compose.cell("normal"),
					options = {
						{ value = "slow", label = "Slow" } :: PickerOption,
						{ value = "normal", label = "Normal" } :: PickerOption,
						{ value = "fast", label = "Fast" } :: PickerOption,
					},
					Position = UDim2.fromOffset(480, 80),
					Size = UDim2.fromOffset(200, 44),
				},
			}
		end, { theme = dense, size = Vector2.new(800, 600), frames = 20 })
		value.stage = stage
		t.settle(20)
		value.panel = visibleNamed(t, stage, "MenuPanel")
		return value
	end,
	{
		pointer = function(t: LiveTest, value: MenuValue)
			t.note("pointer input", inputFacts())
			t.check(
				"the input is pointer-only",
				not UserInputService.TouchEnabled and not UserInputService.GamepadEnabled,
				inputFacts()
			)
			checkRows(t, "pointer menu", value.panel, MENU_ROWS, 28)
			local row = value.panel and value.panel:FindFirstChild("b", true)
			value.target = if row then point(t.as(row, "GuiObject")) else nil
			t.note("row b click point", value.target)
		end,
		clicked = function(t: LiveTest, value: MenuValue)
			t.check("the click on row b chose b", value.chosen == "b", value.chosen)
			value.open:set(true)
			t.settle(20)
			value.panel = visibleNamed(t, assert(value.stage), "MenuPanel")
		end,
		touch = function(t: LiveTest, value: MenuValue)
			t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, restore = "xbox" })
			t.note("touch input", inputFacts())
			t.check("touch is available", UserInputService.TouchEnabled, inputFacts())
			checkRows(t, "touch menu (same panel)", value.panel, MENU_ROWS, 44)
			t.check(
				"the panel stayed open",
				value.panel ~= nil and value.panel.Parent ~= nil and t.visible(value.panel)
			)
		end,
		gamepad = function(t: LiveTest, value: MenuValue)
			t.device({ device = "xbox", input = Enum.PreferredInput.Gamepad })
			t.note("gamepad input", inputFacts())
			t.check("a gamepad is available", UserInputService.GamepadEnabled, inputFacts())
			local tenFoot = GuiService:IsTenFootInterface()
			t.note("ten-foot interface", tenFoot)
			checkRows(t, "gamepad menu (same panel)", value.panel, MENU_ROWS, if tenFoot then 44 * 1.5 else 44)
		end,
		desktop = function(t: LiveTest, value: MenuValue)
			desktop(t)
			t.note("desktop input", inputFacts())
			checkRows(t, "back to pointer menu (same panel)", value.panel, MENU_ROWS, 28)
			value.open:set(false)
			t.settle(20)
			local speed = t.find(assert(value.stage), "Speed")
			local trigger = t.maybe(speed and speed:FindFirstChild("Trigger", true), "GuiObject")
			value.trigger = if trigger then point(trigger) else nil
			t.note("picker trigger point", value.trigger)
		end,
		picker = function(t: LiveTest, value: MenuValue)
			value.pickerPanel = visibleNamed(t, assert(value.stage), "MenuPanel")
			checkRows(t, "pointer picker", value.pickerPanel, PICKER_ROWS, 28)
		end,
		pickertouch = function(t: LiveTest, value: MenuValue)
			t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, restore = "xbox" })
			checkRows(t, "touch picker (same panel)", value.pickerPanel, PICKER_ROWS, 44)
		end,
	}
)

local OPTIONS = {
	{ value = "slow", label = "Slow" },
	{ value = "normal", label = "Normal" },
	{ value = "fast", label = "Fast" },
}

local function startPicker(t: LiveTest, size: Vector2)
	return t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Toolbar" {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			UI.HStack "Bar" {
				gap = "s",
				align = "center" :: "center",
				UI.Picker "Motion" {
					label = "Motion",
					style = "menu" :: "menu",
					valueAlignment = "start" :: "start",
					sizing = "hug" :: "hug",
					controlSize = "compact" :: "compact",
					options = OPTIONS,
					selected = Compose.cell("normal"),
				},
				UI.Button "Reset" { label = "Reset" },
			},
		}
	end, { size = size, frames = 20 })
end

add("picker-start-inline", {}, function(t: LiveTest)
	desktop(t)
	local stage = startPicker(t, Vector2.new(1280, 700))
	local picker = t.maybe(t.find(stage, "Motion"), "Frame")
	local label = picker and picker:FindFirstChild("Label", true)
	local trigger = picker and picker:FindFirstChild("Trigger", true)
	t.check("the picker has a title and a trigger", label ~= nil and trigger ~= nil)
	if not (picker and label and trigger) then
		return
	end
	t.stable(picker)
	local l, g, p = t.rect(t.as(label, "GuiObject")), t.rect(t.as(trigger, "GuiObject")), t.rect(picker)
	t.note("rects", { label = { l.x, l.y, l.w, l.h }, trigger = { g.x, g.y, g.w, g.h }, pair = { p.x, p.y, p.w, p.h } })
	t.near("title and trigger share one midline", l.y + l.h / 2, g.y + g.h / 2, 1)
	t.check("the trigger is right of the title", g.x >= l.r - 0.5, { l.r, g.x })
	t.check("the gap is less than 32 px", g.x - l.r < 32, g.x - l.r)
	t.check("the pair is less than 400 px wide", p.w < 400, p.w)
	t.check("the title fits", t.fits(t.as(label, "TextLabel")), t.as(label, "TextLabel").TextBounds)
	t.note("preferred text size", tostring(GuiService.PreferredTextSize))
end)

add("picker-touch-row", {}, function(t: LiveTest)
	t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, restore = "xbox" })
	local stage = startPicker(t, Vector2.new(390, 400))
	local picker = t.maybe(t.find(stage, "Motion"), "Frame")
	local label = picker and picker:FindFirstChild("Label", true)
	local trigger = picker and picker:FindFirstChild("Trigger", true)
	t.check("touch input", UserInputService.TouchEnabled, inputFacts())
	t.check("the picker has a title and a trigger", label ~= nil and trigger ~= nil)
	if not (picker and label and trigger) then
		return
	end
	t.stable(picker)
	local l, g = t.rect(t.as(label, "GuiObject")), t.rect(t.as(trigger, "GuiObject"))
	t.note("rects", { label = { l.x, l.y, l.w, l.h }, trigger = { g.x, g.y, g.w, g.h } })
	t.check("the trigger is wider than 48 px", g.w > 48, g.w)
	t.check(
		"the trigger sits next to the title",
		g.x >= l.r - 0.5 and math.abs((l.y + l.h / 2) - (g.y + g.h / 2)) <= 1,
		{
			l.r,
			g.x,
		}
	)
	local shown = 0
	for _, node in trigger:GetDescendants() do
		if node:IsA("TextLabel") and node.ContentText == "Normal" and t.visible(node) then
			shown += 1
			t.check("the whole value shows", t.fits(node), { node.TextBounds, node.AbsoluteSize })
		end
	end
	if trigger:IsA("TextButton") and trigger.ContentText ~= "" then
		shown += 1
		t.check(
			"the whole value shows",
			t.fits(trigger) and string.find(trigger.ContentText, "Normal", 1, true) ~= nil,
			{
				trigger.ContentText,
				trigger.TextBounds,
				trigger.AbsoluteSize,
			}
		)
	end
	t.check("the value text is drawn", shown > 0)
end)

return {
	authored = authored,
	cases = cases,
	define = define,
	desktop = desktop,
	inputFacts = inputFacts,
	numberOf = numberOf,
	point = point,
	styled = styled,
}
