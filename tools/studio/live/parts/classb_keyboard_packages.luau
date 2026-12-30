--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local grown = Kit.grown
local Traversal = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_keyboard_traversal)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local OFFSETS = Traversal.OFFSETS
local PSEUDO_ACTION = Traversal.PSEUDO_ACTION
local shipped = Traversal.shipped
local themeNamed = Traversal.themeNamed
local cases: { Case } = {}

local add = Kit.add(cases)

local CJK = "速度制限標識と設定画面"
local EMOJI = "e\u{0301} 😀 👨\u{200D}👩\u{200D}👧"
local MIXED = `{CJK} {EMOJI} {PSEUDO_ACTION}`

add("mixed-script-lines-grow-monotonically", {}, function(t)
	for _, themeName in { "Neutral", "fantasy_parchment" } do
		local base = themeNamed(t, themeName)
		local previous = {}
		for _, offset in OFFSETS do
			local where = `{themeName} +{offset}`
			local stage = t.mount(function(UI: FacetControls)
				local function line(name: string, text: string): GuiObject
					return UI.Text(name)({ text = text, TextWrapped = true, Size = UDim2.new(1, 0, 0, 0) })
				end
				return UI.Screen "S" { line("Cjk", CJK), line("Emoji", EMOJI), line("Mixed", MIXED) }
			end, { size = Vector2.new(390, 844), theme = grown(t, base, offset), frames = 12 })
			t.settle(6)
			local found = t.offenders(stage, stage)
			t.check(`{where} no mixed-script line is clipped`, #found.clipped == 0, found.clipped)
			t.check(`{where} no mixed-script line crosses an edge`, #found.lateral == 0, found.lateral)
			local boxes = {}
			for _, name in { "Cjk", "Emoji", "Mixed" } do
				local node = t.get(stage, name, "TextLabel")
				boxes[name] = t.rect(node)
				t.check(
					`{where} {name} fits its box`,
					t.fits(node),
					{ bounds = node.TextBounds, size = node.AbsoluteSize }
				)
				if previous[name] then
					t.check(`{where} {name} does not shrink`, node.AbsoluteSize.Y >= previous[name] - 0.5, {
						before = previous[name],
						now = node.AbsoluteSize.Y,
					})
				end
				previous[name] = node.AbsoluteSize.Y
			end
			t.check(
				`{where} the three lines do not overlap`,
				boxes.Cjk.b <= boxes.Emoji.y + 0.5 and boxes.Emoji.b <= boxes.Mixed.y + 0.5
			)
			t.cleanup()
		end
	end
	for _, themeName in { "Neutral", "fantasy_parchment" } do
		local heights = {}
		for _, offset in { 0, 14 } do
			local stage = t.mount(function(UI: FacetControls)
				return UI.Screen "S" {
					UI.Text "Line" { text = MIXED, TextWrapped = true, Size = UDim2.fromOffset(300, 0) },
				}
			end, { size = Vector2.new(390, 400), theme = grown(t, themeNamed(t, themeName), offset), frames = 12 })
			t.settle(4)
			table.insert(heights, t.get(stage, "Line", "GuiBase2d").AbsoluteSize.Y)
			t.cleanup()
		end
		t.check(`{themeName} the largest offset reserves a strictly taller box`, heights[2] > heights[1], heights)
	end
end)

local function sheetRule(stage: Frame, selector: string): StyleRule?
	local gui = stage:FindFirstAncestorWhichIsA("ScreenGui")
	local link: StyleLink? = if gui then gui:FindFirstChildWhichIsA("StyleLink") :: StyleLink? else nil
	local sheet: Instance? = if link and link.StyleSheet
		then link.StyleSheet
		elseif gui then gui:FindFirstChildWhichIsA("StyleSheet")
		else nil
	if not sheet then
		return nil
	end
	local found: StyleRule? = nil
	for _, rule in sheet:GetChildren() do
		if rule:IsA("StyleRule") then
			for part in string.gmatch(rule.Selector, "[^,]+") do
				if string.match(part, "^%s*(.-)%s*$") == selector then
					found = rule
				end
			end
		end
	end
	return found
end

local function same(a: unknown, b: unknown): boolean
	return typeof(a) == "Color3"
		and typeof(b) == "Color3"
		and math.abs(a.R - b.R) < 0.002
		and math.abs(a.G - b.G) < 0.002
		and math.abs(a.B - b.B) < 0.002
end

add("role-fills-win-at-rest", {}, function(t)
	for _, entry in shipped(t) do
		local stage = t.mount(function(UI: FacetControls)
			return UI.Screen "S" {
				UI.Button "Delete" { label = "Delete", role = "destructive" :: "destructive" },
				UI.Button "Cancel" { label = "Cancel", role = "cancel" :: "cancel" },
				UI.Button "Plain" { label = "Plain" },
			}
		end, { size = Vector2.new(400, 300), theme = entry.package, frames = 10 })
		local danger = sheetRule(stage, ".facet-role-destructive")
		local hover = sheetRule(stage, ".facet-role-destructive:Hover")
		local press = sheetRule(stage, ".facet-role-destructive:Press")
		local baseHover = sheetRule(stage, ".facet-button:Hover")
		t.check(
			`{entry.name} the sheet has the role and its own hover and press rules`,
			danger and hover and press ~= nil or false
		)
		if danger and hover and press and baseHover then
			local color = t.ruleValue(danger, "BackgroundColor3")
			local fill = t.get(stage, "Delete", "TextButton"):GetStyled("BackgroundColor3")
			t.check(`{entry.name} the destructive button rests on the danger fill`, same(fill, color), {
				fill = tostring(fill),
				danger = tostring(color),
			})
			t.check(
				`{entry.name} the plain button does not take the danger fill`,
				not same(t.get(stage, "Plain", "TextButton"):GetStyled("BackgroundColor3"), color)
			)
			t.check(
				`{entry.name} the role hover rule paints danger`,
				same(t.ruleValue(hover, "BackgroundColor3"), color)
			)
			t.check(
				`{entry.name} the role press rule paints danger`,
				same(t.ruleValue(press, "BackgroundColor3"), color)
			)
			t.check(
				`{entry.name} the role rules come after the generic state rules`,
				danger.Priority > baseHover.Priority and hover.Priority > baseHover.Priority,
				{ danger = danger.Priority, hover = hover.Priority, base = baseHover.Priority }
			)
		end
		local cancel = sheetRule(stage, ".facet-role-cancel")
		local cancelInk = if cancel then t.ruleValue(cancel, "TextColor3") else nil
		local cancelText = t.get(stage, "Cancel", "TextButton"):GetStyled("TextColor3")
		t.check(`{entry.name} the cancel role paints its secondary text`, same(cancelText, cancelInk), {
			text = tostring(cancelText),
			rule = tostring(cancelInk),
		})
		t.cleanup()
	end
end)

add("circle-corner-wins-in-every-package", {}, function(t)
	for _, entry in shipped(t) do
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			return UI.Screen "S" {
				gap = "s",
				UI.Button "Plain" { label = "x", shape = "circle" :: "circle" },
				UI.Button "Danger" {
					label = "x",
					shape = "circle" :: "circle",
					role = "destructive" :: "destructive",
				},
				UI.Button "Picked" { label = "x", shape = "circle" :: "circle", selected = Compose.cell(true) },
				UI.Button "Soft" { label = "x", shape = "circle" :: "circle", appearance = "soft" },
				UI.Button "Strong" { label = "x", shape = "circle" :: "circle", appearance = "emphasis" },
				UI.Button "Icon" { label = "Close", icon = "close", shape = "circle" :: "circle" },
				UI.Button "Rect" { label = "Save" },
			}
		end, { size = Vector2.new(400, 600), theme = entry.package, frames = 10 })
		for _, name in { "Plain", "Danger", "Picked", "Soft", "Strong", "Icon" } do
			local node = t.get(stage, name, "TextButton")
			local corners: { UICorner } = {}
			for _, child in node:GetChildren() do
				if child:IsA("UICorner") then
					table.insert(corners, child)
				end
			end
			t.check(`{entry.name} {name} has the circle tag`, node:HasTag("facet-shape-circle"))
			t.check(`{entry.name} {name} has one corner modifier`, #corners == 1, #corners)
			if corners[1] then
				local square = entry.package.metrics.radii.pill == 0
				t.check(
					if square
						then `{entry.name} {name} corner is square in a theme with no pill radius`
						else `{entry.name} {name} corner stays fully round`,
					corners[1]:GetStyled("CornerRadius") == (if square then UDim.new(0, 0) else UDim.new(1, 0)),
					tostring(corners[1]:GetStyled("CornerRadius"))
				)
			end
			t.near(`{entry.name} {name} is a 1:1 box`, node.AbsoluteSize.X, node.AbsoluteSize.Y, 0.5)
		end
		t.check(
			`{entry.name} a rect button has no circle tag`,
			not t.get(stage, "Rect", "TextButton"):HasTag("facet-shape-circle")
		)
		t.cleanup()
	end
end)

add("compact-label-ladder-every-package", {}, function(t)
	for _, entry in shipped(t) do
		local heights = {}
		for _, width in { 400, 44 } do
			local stage = t.mount(function(UI: FacetControls)
				return UI.Screen "S" {
					UI.Button "Edit" {
						label = "Edit item",
						compactLabel = "Ed",
						Size = UDim2.fromOffset(width, 44),
						AutomaticSize = Enum.AutomaticSize.None,
					},
				}
			end, { size = Vector2.new(600, 200), theme = entry.package, frames = 10 })
			local node = t.get(stage, "Edit", "TextButton")
			t.settle(6)
			local want = if width == 400 then "Edit item" else "Ed"
			t.check(`{entry.name} at {width} px the button draws {want}`, node.ContentText == want, node.ContentText)
			t.check(
				`{entry.name} at {width} px the drawn label fits one line`,
				t.fits(node) and node.TextBounds.Y <= node:GetStyled("TextSize") * 1.5,
				{
					bounds = node.TextBounds,
					size = node.AbsoluteSize,
				}
			)
			heights[width] = node.AbsoluteSize.Y
			t.cleanup()
		end
		t.near(`{entry.name} the compact form costs no second line`, heights[44], heights[400], 0.5)
	end
end)

add("level-picker-strip-target", {}, function(t)
	for _, entry in shipped(t) do
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			return UI.Screen "S" {
				UI.LevelPicker "Bars" { value = Compose.cell(3), count = 10 },
				UI.LevelPicker "Glyphs" { value = Compose.cell(2), count = 5, segment = "glyph" :: "glyph" },
				UI.Rating "Stars" { value = Compose.cell(3) },
			}
		end, { size = Vector2.new(600, 400), theme = entry.package, frames = 10 })
		for _, name in { "Bars", "Glyphs", "Stars" } do
			local node = t.get(stage, name, "TextButton")
			t.check(`{entry.name} {name} strip is at least 44 px tall`, node.AbsoluteSize.Y >= 43.5, node.AbsoluteSize)
			local marks = 0
			for _, child in node:GetDescendants() do
				if child:IsA("GuiObject") and string.match(child.Name, "^Level%d+$") then
					marks += 1
					t.check(
						`{entry.name} {name} {child.Name} has area`,
						child.AbsoluteSize.X * child.AbsoluteSize.Y > 0,
						child.AbsoluteSize
					)
					t.inside(`{entry.name} {name} {child.Name} inside the strip`, child, node)
				end
			end
			t.check(`{entry.name} {name} has its marks`, marks > 0, marks)
		end
		t.cleanup()
	end
end)

local SHOWCASE = {
	Vector2.new(390, 844),
	Vector2.new(844, 390),
	Vector2.new(768, 1024),
	Vector2.new(1280, 720),
	Vector2.new(1920, 1080),
}

add("level-picker-showcase-marks-have-area", {}, function(t)
	for _, size in SHOWCASE do
		local where = `{size.X}x{size.Y}`
		local stage = t.openScenario("level_picker", { size = size })
		local blank: { string } = {}
		local count: { [string]: number } = {}
		for _, node in stage:GetDescendants() do
			if node:IsA("GuiObject") and string.match(node.Name, "^Level%d+$") then
				local picker = node.Parent and node.Parent.Parent
				local key = if picker then picker.Name else "?"
				count[key] = (count[key] or 0) + 1
				if node.AbsoluteSize.X * node.AbsoluteSize.Y <= 0 or not t.visible(node) then
					table.insert(blank, key .. "/" .. node.Name)
				end
			end
		end
		t.check(`{where} every mark paints a rectangle with area`, #blank == 0, blank)
		local expected: { [string]: number } =
			{ BalancedBars = 10, FidelityBars = 3, TintedBars = 10, DifficultyGlyphs = 5, TrophyIcons = 3 }
		for picker, want in expected do
			t.check(`{where} {picker} has all {want} marks`, count[picker] == want, count[picker])
		end
		t.cleanup()
	end
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local value = Compose.cell(2)
		return UI.Screen "S" {
			UI.HStack "Pair" {
				gap = 8,
				align = "center" :: "center",
				width = "fill" :: "fill",
				UI.LevelPicker "Quality" { value = value, count = 10 },
				UI.Stepper "QualityStep" { value = value, min = 0, max = 10 },
			},
		}
	end, { size = Vector2.new(600, 300), frames = 12 })
	for index = 1, 10 do
		local mark = t.maybe(t.find(assert(t.find(stage, "Quality")), "Level" .. index), "Frame")
		t.check(`beside a stepper Level{index} has area`, mark and mark.AbsoluteSize.X * mark.AbsoluteSize.Y > 0)
	end
end)

return { cases = cases }
