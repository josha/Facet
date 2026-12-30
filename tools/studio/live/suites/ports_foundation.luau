--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local sameColor = Kit.sameColor
local contrast = Kit.contrast
local Pickers = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_foundation_pickers)
local Tabs = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_foundation_tabs)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type ButtonProps = typeof(require("@repo/tools/typecheck/aliases").ButtonProps)
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local styled = Pickers.styled
local numberOf = Pickers.numberOf
local point = Pickers.point
local define = Pickers.define
local authored = Pickers.authored
local desktop = Pickers.desktop
local cases: { Case } = Kit.joined({ Pickers.cases, Tabs.cases })

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

local function toColor(value: Color3 | { read r: number, read g: number, read b: number }): Color3
	if typeof(value) == "Color3" then
		return value
	end
	return Color3.new(value.r, value.g, value.b)
end

local function distance(a: Color3, b: Color3): number
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B)
end

local function colorOf(node: Instance, property: string): Color3
	local value = styled(node, property)
	assert(typeof(value) == "Color3", `{node.Name} {property} is not a colour`)
	return value
end

local function paddingOf(node: Instance, property: string): UDim
	local value = styled(node, property)
	assert(typeof(value) == "UDim", `{node.Name} {property} is not a UDim`)
	return value
end

local function paletteNamed(package: LiveTheme, name: string)
	for _, entry in package.style.themes do
		if entry.name == name then
			return entry
		end
	end
	return package.style.themes[1]
end

local function rulesOf(stage: Instance)
	local found = {}
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local link: StyleLink? = if gui then gui:FindFirstChildWhichIsA("StyleLink") :: StyleLink? else nil
	local sheet: Instance? = if link and link.StyleSheet
		then link.StyleSheet
		elseif gui then gui:FindFirstChildWhichIsA("StyleSheet")
		else nil
	local descendants: { Instance } = if sheet then sheet:GetDescendants() else {}
	for _, node in descendants do
		if node:IsA("StyleRule") then
			for selector in string.gmatch(node.Selector, "[^,]+") do
				found[string.match(selector, "^%s*(.-)%s*$") :: string] = node
			end
		end
	end
	return found
end
type InverseValue = {
	buttons: { [string]: GuiObject },
	rest: { [string]: Color3 },
	points: { [string]: { number } },
}
type XsmallValue = { clicks: number, chosen: BooleanCell, Tiny: { number }?, TinyChip: { number }? }

interactive(
	"inverse-paint",
	{},
	"setup mounts the inverse Button in Neutral Dark and Light; move the mouse over Dark; step darkhover; mouse down; step darkpress; mouse up and move over Light; step lighthover",
	function(t: LiveTest)
		desktop(t)
		local value: InverseValue = { buttons = {}, rest = {}, points = {} }
		local neutral = t.themes[1].package
		local palettes: { string } = {}
		for _, entry in neutral.style.themes do
			table.insert(palettes, entry.name)
		end
		t.note("palettes", palettes)
		local dark, light = "Dark", "Light"
		for index, name in { dark, light } do
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame "Board" {
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
					UI.Button "Inv" {
						label = "Invert",
						appearance = "inverse",
						Position = UDim2.fromOffset(100 + (index - 1) * 400, 200),
					},
				}
			end, { palette = name, size = Vector2.new(800, 600), frames = 20 })
			local button = t.get(stage, "Inv", "TextButton")
			value.buttons[name] = button
			local colors = paletteNamed(neutral, name).colors
			local plate, text = colorOf(button, "BackgroundColor3"), colorOf(button, "TextColor3")
			t.check(`{name} plate is contentStrong`, sameColor(plate, toColor(colors.contentStrong)), tostring(plate))
			t.check(`{name} text is surface`, sameColor(text, toColor(colors.surface)), tostring(text))
			t.check(`{name} plate is opaque`, styled(button, "BackgroundTransparency") == 0)
			value.rest[name] = plate
			value.points[name] = point(button)
		end
		t.note("points", { value.points.Dark, value.points.Light })
		return value
	end,
	(function(): { [string]: (LiveTest, InverseValue) -> () }
		local function stateCheck(name: string, state: Enum.GuiState, label: string)
			return function(t: LiveTest, value: InverseValue)
				local button = value.buttons[name]
				t.check(`{name} is {label}`, button.GuiState == state, tostring(button.GuiState))
				local plate, text = colorOf(button, "BackgroundColor3"), colorOf(button, "TextColor3")
				local rest = value.rest[name]
				t.note(`{name} {label}`, { plate = tostring(plate), text = tostring(text) })
				t.check(
					`{name} {label} plate moves from rest toward the text colour`,
					distance(plate, text) < distance(rest, text) - 0.02,
					{ state = distance(plate, text), rest = distance(rest, text) }
				)
				t.check(`{name} {label} text stays readable`, contrast(plate, text) >= 4.5, contrast(plate, text))
			end
		end
		return {
			darkhover = stateCheck("Dark", Enum.GuiState.Hover, "hover"),
			darkpress = stateCheck("Dark", Enum.GuiState.Press, "press"),
			lighthover = stateCheck("Light", Enum.GuiState.Hover, "hover"),
			lightpress = stateCheck("Light", Enum.GuiState.Press, "press"),
		}
	end)()
)

add("strong-divider-and-pane", {}, function(t: LiveTest)
	desktop(t)
	local stage = t.mount(function(_, Host: RobloxHost)
		local hairline = Host.Frame "Hairline" { Size = UDim2.fromOffset(400, 1), Position = UDim2.fromOffset(20, 40) }
		hairline:AddTag("facet-divider")
		local strong = Host.Frame "Strong" { Size = UDim2.fromOffset(400, 1), Position = UDim2.fromOffset(20, 80) }
		strong:AddTag("facet-divider")
		strong:AddTag("facet-divider-strong")
		local pane = Host.Frame "Pane" { Size = UDim2.fromOffset(240, 160), Position = UDim2.fromOffset(20, 120) }
		pane:AddTag("facet-pane")
		return Host.Frame "Board" {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			hairline,
			strong,
			pane,
		}
	end, { size = Vector2.new(800, 600), frames = 20 })
	local hairline, strong, pane =
		t.maybe(t.find(stage, "Hairline"), "Frame"),
		t.maybe(t.find(stage, "Strong"), "Frame"),
		t.maybe(t.find(stage, "Pane"), "Frame")
	t.check("fixtures found", hairline ~= nil and strong ~= nil and pane ~= nil)
	if not (hairline and strong and pane) then
		return
	end
	t.check("the strong divider has its tag", strong:HasTag("facet-divider-strong"), strong:GetTags())
	local a, b = numberOf(hairline, "BackgroundTransparency"), numberOf(strong, "BackgroundTransparency")
	t.note("divider transparency", { hairline = a, strong = b })
	t.check("the strong divider is heavier than the hairline", b < a - 0.05, { hairline = a, strong = b })
	t.near("the strong divider is 0.76 transparent", b, 0.76, 0.005)
	local colors = t.themes[1].package.style.themes[1].colors
	local fill = styled(pane, "BackgroundColor3")
	t.check("the pane fill is surfaceStrong", sameColor(fill, toColor(colors.surfaceStrong)), tostring(fill))
	t.check("the pane is opaque", styled(pane, "BackgroundTransparency") == 0, styled(pane, "BackgroundTransparency"))
	local rules = rulesOf(stage)
	local decorated = {}
	for selector in rules do
		if string.find(selector, "facet-pane::", 1, true) then
			table.insert(decorated, selector)
		end
	end
	t.check("no rule gives the pane a corner or a stroke", #decorated == 0, decorated)
	t.check(
		"the pane has no corner or stroke child",
		pane:FindFirstChildWhichIsA("UICorner") == nil and pane:FindFirstChildWhichIsA("UIStroke") == nil
	)
end)

add("dim-disabled-plates", {}, function(t: LiveTest)
	desktop(t)
	local package = authored(t, "Dim", { dimDisabledPlates = true })
	local colors = package.style.themes[1].colors
	local looks: { { name: string, props: ButtonProps } } = {
		{ name = "Standard", props = {} },
		{ name = "Emphasis", props = { appearance = "emphasis" } },
		{ name = "Soft", props = { appearance = "soft" } },
		{ name = "Inverse", props = { appearance = "inverse" } },
		{ name = "Destructive", props = { role = "destructive" :: "destructive" } },
	}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local rows: StackProps = { Name = "Board", gap = "s" }
		for _, look in looks do
			for _, on in { true, false } do
				local props: ButtonProps = {
					Name = look.name .. (if on then "On" else "Off"),
					label = look.name,
					enabled = on,
					appearance = look.props.appearance,
					role = look.props.role,
				}
				rows[#rows + 1] = UI.Button(props)
			end
		end
		rows[#rows + 1] =
			UI.Toggle "BoxOn" { label = "Box", presentation = "checkbox" :: "checkbox", value = Compose.cell(true) }
		rows[#rows + 1] = UI.Toggle "BoxOff" {
			label = "Box",
			presentation = "checkbox" :: "checkbox",
			value = Compose.cell(true),
			enabled = false,
		}
		return UI.VStack(rows)
	end, { theme = package, size = Vector2.new(800, 900), frames = 30 })
	local page = toColor(colors.surface)
	local function compare(where: string, on: Instance?, off: Instance?)
		t.check(`{where} found`, on ~= nil and off ~= nil)
		if not (on and off) then
			return
		end
		local a, b = colorOf(on, "BackgroundColor3"), colorOf(off, "BackgroundColor3")
		t.note(where, { enabled = tostring(a), disabled = tostring(b) })
		t.check(
			`{where} disabled plate is nearer the page`,
			distance(b, page) < distance(a, page) - 0.02,
			{ enabled = distance(a, page), disabled = distance(b, page) }
		)
	end
	for _, look in looks do
		local on, off =
			t.maybe(t.find(stage, look.name .. "On"), "TextButton"),
			t.maybe(t.find(stage, look.name .. "Off"), "TextButton")
		compare(look.name, on, off)
		if on and off then
			local ta, tb = numberOf(on, "TextTransparency"), numberOf(off, "TextTransparency")
			local ca, cb = styled(on, "TextColor3"), styled(off, "TextColor3")
			t.check(
				`{look.name} label fades with the plate`,
				tb > ta + 0.05 or not sameColor(ca, cb),
				{ enabled = { ta, tostring(ca) }, disabled = { tb, tostring(cb) } }
			)
		end
	end
	local boxOn, boxOff = t.find(stage, "BoxOn"), t.find(stage, "BoxOff")
	compare(
		"checked checkbox",
		boxOn and boxOn:FindFirstChild("Indicator", true),
		boxOff and boxOff:FindFirstChild("Indicator", true)
	)
end)

interactive(
	"xsmall-rung",
	{},
	"setup mounts an xsmall Button with an icon and an xsmall Chip; click the button; step button; click the chip; step chip",
	function(t: LiveTest)
		desktop(t)
		local chosen: BooleanCell = t.Facet.Compose.cell(false)
		local value: XsmallValue = { clicks = 0, chosen = chosen }
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame "Board" {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				UI.Button "Tiny" {
					label = "Go",
					icon = "close",
					controlSize = "xsmall" :: "xsmall",
					Position = UDim2.fromOffset(200, 200),
					onActivate = function()
						value.clicks += 1
					end,
				},
				UI.Chip "TinyChip" {
					label = "Tag",
					controlSize = "xsmall" :: "xsmall",
					selected = chosen,
					onToggle = function(next: boolean)
						chosen:set(next)
					end,
					Position = UDim2.fromOffset(200, 300),
				},
			}
		end, { size = Vector2.new(800, 600), frames = 20 })
		for _, name in { "Tiny", "TinyChip" } do
			local node = t.maybe(t.find(stage, name), "TextButton")
			t.check(`{name} found`, node ~= nil)
			if node then
				t.near(`{name} plate is 28 px`, node.AbsoluteSize.Y, 28, 0.5)
				t.check(`{name} carries xsmall`, node:GetAttribute("controlSize") == "xsmall")
				local padding = node:FindFirstChildWhichIsA("UIPadding")
				local left: UDim? = if padding
					then paddingOf(padding, "PaddingLeft")
					else node:GetStyled("PaddingLeft", "::UIPadding")
				local right: UDim? = if padding
					then paddingOf(padding, "PaddingRight")
					else node:GetStyled("PaddingRight", "::UIPadding")
				t.check(
					`{name} side padding is 4 px`,
					left ~= nil and right ~= nil and left.Offset == 4 and right.Offset == 4,
					{ left = left and left.Offset, right = right and right.Offset }
				)
				if name == "Tiny" then
					value.Tiny = point(node)
				else
					value.TinyChip = point(node)
				end
			end
		end
		local tiny = t.find(stage, "Tiny")
		local icon = tiny and tiny:FindFirstChild("LeadingIcon", true)
		t.check("the xsmall icon exists", icon ~= nil)
		if icon then
			t.near("the icon is 12 px", t.as(icon, "ImageLabel").AbsoluteSize.X, 12, 0.5)
			t.near("the icon is 12 px high", t.as(icon, "ImageLabel").AbsoluteSize.Y, 12, 0.5)
		end
		t.note("points", { button = value.Tiny, chip = value.TinyChip })
		return value
	end,
	{
		button = function(t: LiveTest, value: XsmallValue)
			t.check("the mouse click activated the xsmall button", value.clicks == 1, value.clicks)
		end,
		chip = function(t: LiveTest, value: XsmallValue)
			t.check("the mouse click toggled the xsmall chip", value.chosen:peek() == true, value.chosen:peek())
		end,
	}
)

add("utility-stroke", {}, function(t: LiveTest)
	desktop(t)
	local package = define(t, "Utility", { metrics = { strokes = { hairline = 1, utility = 2 } } })
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Board" {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			UI.Button "Util" { label = "Utility", appearance = "utility", Position = UDim2.fromOffset(200, 200) },
			UI.Button "Plain" { label = "Standard", Position = UDim2.fromOffset(400, 200) },
		}
	end, { theme = package, size = Vector2.new(800, 600), frames = 20 })
	local button = t.maybe(t.find(stage, "Util"), "TextButton")
	t.check("the utility button exists", button ~= nil)
	if not button then
		return
	end
	t.check("it carries the utility tag", button:HasTag("facet-appearance-utility"), button:GetTags())
	local rule = rulesOf(stage)[".facet-appearance-utility::UIStroke"]
	t.check("the live sheet has the utility outline rule", rule ~= nil)
	if rule then
		t.check("the outline is 2 px", rule:GetProperty("Thickness") == 2, rule:GetProperties())
		t.check(
			"the outline is visible",
			(rule:GetProperty("Transparency") :: number) < 1,
			rule:GetProperty("Transparency")
		)
	end
	local b = t.rect(button)
	local label = if button:IsA("TextButton") and button.ContentText ~= ""
		then button
		else t.maybe(button:FindFirstChild("Title", true), "TextLabel")
	t.check("the label exists", label ~= nil)
	if label then
		t.check("the label fits", t.fits(label), { label.TextBounds, label.AbsoluteSize })
		local bounds = label.TextBounds
		local lx = label.AbsolutePosition.X + (label.AbsoluteSize.X - bounds.X) / 2
		t.check(
			"the label text clears the 2 px outline",
			lx >= b.x + 2 and lx + bounds.X <= b.r - 2,
			{ text = { lx, lx + bounds.X }, plate = { b.x, b.r } }
		)
	end
end)

return cases
