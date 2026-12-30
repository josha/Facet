--!strict
local Nodes = require("./lib/nodes")
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
local Verify = require("@verify/src/core")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local Facet = require("../src")
local styleRules = require("./lib/style_rules")
local ThemeTypes = require("../src/ui/theme_types")
local engines = require("./lib/native_engine")
local Vector2 = require("./lib/native_engine").types.Vector2
local Compose: ComposeModule = Facet.Compose
local themes = Facet.themes
local expect = Verify.expect
local THREE = {
	{ value = "easy", label = "Easy" },
	{ value = "normal", label = "Normal" },
	{ value = "hard", label = "Hard" },
}
type ThemeModule = { read build: (typeof(themes)) -> (Facet.ThemePackage?, ...unknown) }
local SHIPPED: { ThemeModule } = {
	require("../examples/themes/classic_desktop"),
	require("../examples/themes/compact_pointer"),
	require("../examples/themes/fantasy_ornate"),
	require("../examples/themes/fantasy_parchment"),
	require("../examples/themes/glossy_mobile"),
	require("../examples/themes/glossy_touch"),
	require("../examples/themes/pixel_quest"),
	require("../examples/themes/scifi_hud"),
}
type WorldOptions = {
	theme: Facet.Input<Facet.ReadOnlyThemePackage>?,
	controlSize: ("xsmall" | "compact" | "regular" | "large")?,
	textFits: ((node: engines.TextNode) -> boolean?)?,
}
local find = Nodes.find
local function world(build: (Facet.Controls, Facet.Host, engines.Engine) -> Facet.Child, options: WorldOptions?)
	local o: WorldOptions = options or {}
	local engine = engines.new({
		measureText = function(node: engines.TextNode)
			local text = node.Text or ""
			return Vector2.new(#text * 11, if #text > 0 then 20 else 0)
		end,
		textFits = o.textFits,
	})
	local gui = engine.new("GuiService")
	local input = engine.new("UserInputService")
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local UI = Facet.controls(runtime, {
		types = engine.types,
		services = { GuiService = gui, UserInputService = input },
		theme = o.theme,
		controlSize = o.controlSize,
	})
	local stop, screen = Nodes.mount(runtime, function()
		return Facet.host(runtime).ScreenGui({
			build(UI, Facet.host(runtime), engine),
		})
	end, engine.new("Folder"), "ScreenGui")
	return {
		engine = engine,
		gui = gui,
		runtime = runtime,
		screen = screen,
		UI = UI,
		V2 = engine.types.Vector2,
		E = engine.types.Enum,
		step = function(count: number?)
			for _ = 1, count or 1 do
				engine.heartbeat:Fire(1 / 60)
			end
		end,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end
local function width(node: GuiObject): number
	if node:IsA("TextLabel") or node:IsA("TextButton") then
		return math.max(node.Size.X.Offset, #node.Text * 11)
	end
	local widest = node.Size.X.Offset
	for _, child in node:GetChildren() do
		if child:IsA("GuiObject") and child.Visible ~= false then
			widest = math.max(widest, width(child))
		end
	end
	return widest
end
local function placed(row: Instance): { [GuiObject]: { x: number, w: number } }
	local layout = row:FindFirstChildWhichIsA("UIListLayout")
	assert(layout, `{row.Name} places its parts with a list layout`)
	assert(layout.FillDirection.Name == "Horizontal", `{row.Name} is a horizontal row`)
	local parts: { { node: GuiObject, order: number, index: number } } = {}
	for index, child in row:GetChildren() do
		if child:IsA("GuiObject") and child.Visible ~= false then
			table.insert(parts, { node = child, order = child.LayoutOrder, index = index })
		end
	end
	table.sort(parts, function(a: { order: number, index: number }, b: { order: number, index: number })
		return if a.order == b.order then a.index < b.index else a.order < b.order
	end)
	local result: { [GuiObject]: { x: number, w: number } }, x = {}, 0
	for _, part in parts do
		local w = width(part.node)
		result[part.node] = { x = x, w = w }
		x += w + layout.Padding.Offset
	end
	return result
end
local function clear(case: string, found: Instance?, markName: string, edge: string)
	expect(`{case}: row {tostring(found ~= nil)}`):toBe(`{case}: row true`)
	local button = assert(found)
	local row = button:FindFirstChild("Content")
	if row == nil then
		local mark = Nodes.as(button:FindFirstChild(markName), "ImageLabel")
		expect(button:IsA("TextButton")):toBe(true)
		expect(Nodes.as(button, "TextButton").Text ~= ""):toBe(true)
		expect(mark.Visible):toBe(true)
		expect(edge):toBe("trailing")
		local padding = assert(button:FindFirstChildWhichIsA("UIPadding"))
		expect(padding.PaddingRight.Offset >= mark.Size.X.Offset + 8):toBe(true)
		expect(mark.AnchorPoint.X):toBe(1)
		expect(mark.Position.X.Scale):toBe(1)
		expect(mark.Position.X.Offset):toBe(padding.PaddingRight.Offset)
		return
	end
	expect(`{case}: content {tostring(row ~= nil)}`):toBe(`{case}: content true`)
	local mark = row:FindFirstChild(markName)
	local label = row:FindFirstChild("Captions") or row:FindFirstChild("Title")
	expect(`{case}: mark in row {tostring(mark ~= nil)}`):toBe(`{case}: mark in row true`)
	expect(`{case}: label in row {tostring(label ~= nil)}`):toBe(`{case}: label in row true`)
	local at = placed(row)
	local m, l = at[Nodes.as(mark, "GuiObject")], at[Nodes.as(label, "GuiObject")]
	expect(m.w):toBeGreaterThan(0)
	if edge == "leading" then
		expect(`{case}: {tostring(l.x >= m.x + m.w)}`):toBe(`{case}: true`)
	else
		expect(`{case}: {tostring(m.x >= l.x + l.w)}`):toBe(`{case}: true`)
	end
end
type World = typeof(world(error("type only")))
type ThemeOptions = ThemeTypes.ThemeOptions
local function sheetFor(w: World, package: Facet.ReadOnlyThemePackage, options: Nodes.Fields?): StyleSheet
	local settings: ThemeOptions = { types = w.engine.types, preferredTransparency = 1, motionLevel = "normal" }
	Nodes.merge(settings, options)
	local _, sheet = Nodes.mount(w.runtime, function()
		return themes.createStyleSheet(w.runtime, package, settings)
	end, w.engine.new("Folder"), "StyleSheet")
	return sheet
end
local function offsetOf(sheet: StyleSheet, node: Instance, property: string): number
	local value = styleRules.resolve(sheet, node, property, "UIPadding")
	assert(typeof(value) == "UDim", property .. " is not a UDim")
	return value.Offset
end
local function rule(sheet: StyleSheet, selector: string)
	local found
	for _, node in sheet:GetChildren() do
		if table.find(string.split(Nodes.as(node, "StyleRule").Selector, ", "), selector) ~= nil then
			found = node
		end
	end
	return found
end

return {
	Compose = Compose,
	themes = themes,
	expect = expect,
	THREE = THREE,
	SHIPPED = SHIPPED,
	find = find,
	world = world,
	width = width,
	placed = placed,
	clear = clear,
	sheetFor = sheetFor,
	offsetOf = offsetOf,
	rule = rule,
}
