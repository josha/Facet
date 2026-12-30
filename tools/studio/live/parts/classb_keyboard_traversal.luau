--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type ThemeEntry = typeof(require("@repo/tools/typecheck/live").ThemeEntry)
type HudBuilt = typeof(require("@repo/tools/typecheck/live").ScenarioBuilds.hud)

local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.interactive(cases)

export type Selection = { visited: { GuiObject | false }, connection: RBXScriptConnection }
type SettingsValue = {
	stage: Frame,
	built: HudBuilt,
	suffix: string,
	trigger: Instance?,
	outside: Instance?,
	close: GuiObject?,
}

local SHIPPED = {
	"Neutral",
	"classic_desktop",
	"compact_pointer",
	"fantasy_ornate",
	"fantasy_parchment",
	"glossy_mobile",
	"glossy_touch",
	"pixel_quest",
	"scifi_hud",
}

local OFFSETS = { 0, 4, 10, 14 }
local PSEUDO_ACTION = "Şáṽé çĥáñĝéş ····"

local function shipped(t: LiveTest): { ThemeEntry }
	local out: { ThemeEntry } = {}
	for _, name in SHIPPED do
		for _, entry in t.themes do
			if entry.name == name then
				table.insert(out, entry)
			end
		end
	end
	return out
end

local function themeNamed(t: LiveTest, name: string): LiveTheme
	for _, entry in t.themes do
		if entry.name == name then
			return entry.package
		end
	end
	error("no theme " .. name)
end

local function within(node: Instance?, name: string): boolean
	local at = node
	while at do
		if at.Name == name then
			return true
		end
		at = at.Parent
	end
	return false
end

local function watchSelection(): Selection
	local visited: { GuiObject | false } = {}
	return {
		visited = visited,
		connection = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			local selected = GuiService.SelectedObject
			visited[#visited + 1] = if selected then selected else false
		end),
	}
end

local function visitedNames(selection: Selection): { string }
	local names: { string } = {}
	for _, node in selection.visited do
		table.insert(names, if node then node.Name else "nil")
	end
	return names
end

local function traversals(contexts: { InputContext }): { Instance }
	local out: { Instance } = {}
	for _, node in contexts do
		if node.Name == "FacetTraversal" then
			table.insert(out, node)
		end
	end
	return out
end

local function newTraversal(t: LiveTest, contexts: { InputContext }, before: { Instance }): InputAction?
	for _, node in traversals(contexts) do
		if not table.find(before, node) then
			return t.maybe(node:FindFirstChild("Traverse"), "InputAction")
		end
	end
	return nil
end

local function tab(t: LiveTest, action: InputAction)
	action:Fire(true)
	action:Fire(false)
	t.settle(3)
end

for _, width in { 390, 1280 } do
	interactive("hud-settings-nonmodal-" .. width, {}, function(t)
		local stage, built = t.openScenario("hud", { size = Vector2.new(width, 844) })
		t.stable(stage)
		local trigger = t.maybe(t.find(stage, "HudSettingsTrigger"), "TextButton")
		local suffix = if t.visible(assert(trigger)) then "" else "Column"
		local value: SettingsValue = {
			stage = stage,
			built = built,
			suffix = suffix,
			trigger = t.find(stage, "HudSettings" .. suffix .. "Trigger"),
			outside = t.find(stage, "UrlBar"),
		}
		return value
	end, {
		afterOpen = function(t: LiveTest, value: SettingsValue)
			local toggle = t.maybe(t.find(value.stage, "SettingsUrlBar" .. value.suffix), "TextButton")
			t.check("settings content is visible", t.visible(assert(toggle)))
			t.inside("settings stay inside the offered screen", assert(toggle), value.stage)
			value.close = t.get(value.stage, "CloseCommand", "TextButton")
			local panel = t.as(assert(assert(toggle):FindFirstAncestor("Panel")), "Frame")
			local close = assert(value.close)
			t.near("Close is square", close.AbsoluteSize.X, close.AbsoluteSize.Y, 0.5)
			t.check("Close is a small corner control", close.AbsoluteSize.X < panel.AbsoluteSize.X / 3)
			t.check(
				"Close is aligned at the right",
				close.AbsolutePosition.X > panel.AbsolutePosition.X + panel.AbsoluteSize.X / 2
			)
			t.check("the native theme owns the panel corner", panel:FindFirstChildOfClass("UICorner") == nil)
		end,
		afterOutside = function(t: LiveTest, value: SettingsValue)
			t.check("outside input changes the shared setting", value.built.report().urlBar == true)
			t.check(
				"outside input leaves settings open",
				t.visible(assert(t.find(value.stage, "SettingsUrlBar" .. value.suffix)))
			)
		end,
		afterClose = function(t: LiveTest, value: SettingsValue)
			local toggle = value.stage:FindFirstChild("SettingsUrlBar" .. value.suffix, true)
			t.check("Close dismisses settings", toggle == nil or not t.visible(toggle))
		end,
	})
end

local function button(UI: FacetControls, name: string, label: string?): TextButton
	return UI.Button(name)({ label = label or name })
end

interactive("chrome-strips-dpad", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls)
		return UI.Screen "Page" {
			gap = "m",
			UI.HStack "Bar" { gap = "s", button(UI, "Left"), button(UI, "Right") },
			button(UI, "A", "Content A"),
			button(UI, "B", "Content B"),
			UI.HStack "Foot" { gap = "s", button(UI, "FootLeft", "Left"), button(UI, "FootRight", "Right") },
		}
	end, { size = Vector2.new(900, 600), frames = 12 })
	value.stage = stage
	GuiService.SelectedObject = t.get(stage, "A", "TextButton")
	t.settle(2)
	t.check("content A holds the selection at the start", selectedName() == "A", selectedName())
	return value
end, {
	afterUp = function(t)
		t.check("Up from the first content row lands on the top strip", selectedName() == "Left", selectedName())
	end,
	afterRight = function(t)
		t.check("Right walks along the strip", selectedName() == "Right", selectedName())
	end,
	afterLeft = function(t)
		t.check("Left walks back along the strip", selectedName() == "Left", selectedName())
	end,
	afterDown = function(t)
		t.check("Down from the first chip leaves the strip for the content", selectedName() == "A", selectedName())
	end,
	afterDown2 = function(t)
		t.check("Down walks the content", selectedName() == "B", selectedName())
	end,
	afterDown3 = function(t)
		t.check(
			"Down off the end of the content reaches the bottom strip",
			selectedName() == "FootLeft",
			selectedName()
		)
	end,
	afterRight2 = function(t)
		t.check("Right walks along the bottom strip", selectedName() == "FootRight", selectedName())
		GuiService.SelectedObject = nil
	end,
})

add("tab-scrolls-host-to-selection", {}, function(t)
	local before = traversals(t.inputContexts())
	local stage = t.mount(function(UI: FacetControls)
		local rows: { Instance } = {}
		for index = 1, 12 do
			rows[index] = UI.Button {
				Name = "Btn" .. index,
				label = "Row " .. index,
				Size = UDim2.new(1, 0, 0, 40),
				AutomaticSize = Enum.AutomaticSize.None,
			}
		end
		return UI.Screen "S" {
			UI.ScrollView "List" { height = 160, width = 300, table.unpack(rows) },
		}
	end, { size = Vector2.new(400, 300), frames = 12 })
	local action = newTraversal(t, t.inputContexts(), before)
	t.check("the mount owns a Tab traversal action", action ~= nil)
	if not action then
		return
	end
	local list = t.get(stage, "List", "ScrollingFrame")
	GuiService.SelectedObject = t.get(stage, "Btn1", "TextButton")
	t.settle(2)
	t.near("the list starts unscrolled", list.CanvasPosition.Y, 0, 0.5)
	local outside = {}
	for press = 1, 8 do
		tab(t, action)
		t.settle(4)
		local selected = GuiService.SelectedObject
		local expected = "Btn" .. (press + 1)
		t.check(`Tab {press} selects {expected}`, selectedName() == expected, selectedName())
		if selected then
			local s, w = t.rect(selected), t.rect(list)
			if s.y < w.y - 0.5 or s.b > w.b + 0.5 then
				table.insert(outside, { selected.Name, s.y, s.b, w.y, w.b })
			end
		end
	end
	t.check("every Tab stop lies fully inside the scroll window", #outside == 0, outside)
	t.check("the host scrolled to keep focus visible", list.CanvasPosition.Y > 0, list.CanvasPosition)
	t.note("canvas after eight Tabs", list.CanvasPosition)
	GuiService.SelectedObject = nil
end)

add("slider-selection-ring-on-track", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.Screen "S" {
			UI.Button "Before" { label = "Before" },
			UI.Slider "Vol" {
				label = "Volume",
				value = Compose.cell(0.5),
				min = 0,
				max = 1,
				step = 0.1,
				Size = UDim2.fromOffset(360, 0),
			},
		}
	end, { size = Vector2.new(600, 300), frames = 12 })
	local track, thumb, before =
		t.maybe(t.find(stage, "Track"), "Frame"),
		t.maybe(t.find(stage, "Thumb"), "Frame"),
		t.get(stage, "Before", "TextButton")
	t.check("the slider has a track and a thumb", track ~= nil and thumb ~= nil)
	if not (track and thumb) then
		return
	end
	local slider = t.get(stage, "Vol", "Frame")
	t.check("the slider is the selection stop", slider.Selectable == true)
	local extra = {}
	for _, node in slider:GetDescendants() do
		if node:IsA("GuiObject") and node.Selectable then
			table.insert(extra, node.Name)
		end
	end
	t.check("no other part of the slider is a stop", #extra == 0, extra)
	local custom = {}
	local at: Instance? = track
	while at do
		if at:IsA("GuiObject") and (at.SelectionImageObject :: GuiObject?) ~= nil then
			table.insert(custom, at.Name)
		end
		at = at.Parent
	end
	t.check("the track and its ancestors keep the engine selection ring", #custom == 0, custom)
	t.check(
		"the Button and the slider draw the same engine ring",
		before.SelectionImageObject == nil and track.SelectionImageObject == nil
	)
	GuiService.SelectedObject = before
	t.settle(2)
	GuiService.SelectedObject = slider
	t.settle(4)
	t.check("the selection lands on the slider", GuiService.SelectedObject == slider, selectedName())
	local tr, th = t.rect(track), t.rect(thumb)
	t.check(
		"the ring around the track encloses the thumb vertically",
		th.y >= tr.y - 0.5 and th.b <= tr.b + 0.5,
		{ thumb = { th.y, th.b }, track = { tr.y, tr.b } }
	)
	t.check("the track is a full 44 px target", track.AbsoluteSize.Y >= 43.5, track.AbsoluteSize)
	t.check("the thumb is visible while the slider holds the selection", t.visible(thumb))
	GuiService.SelectedObject = before
	t.settle(2)
	t.check("the selection leaves the slider", GuiService.SelectedObject == before, selectedName())
	GuiService.SelectedObject = nil
end)

interactive("form-controls-reach-by-arrows", {}, function(t)
	local stage = t.openScenario("selection_controls", { size = Vector2.new(900, 700) })
	GuiService.SelectedObject = t.get(stage, "Reset", "GuiObject")
	t.settle(2)
	t.check("Reset holds the selection at the start", selectedName() == "Reset", selectedName())
	return { stage = stage, selection = watchSelection() }
end, {
	afterDowns = function(t: LiveTest, value: { stage: Frame, selection: Selection })
		value.selection.connection:Disconnect()
		local checkbox, join = false, false
		for _, node in value.selection.visited do
			if node then
				checkbox = checkbox or within(node, "Checkbox")
				join = join or within(node, "Join")
			end
		end
		t.note("Down visits", visitedNames(value.selection))
		t.check("Down reaches the checkbox", checkbox, visitedNames(value.selection))
		t.check("Down reaches the Join button", join, visitedNames(value.selection))
		GuiService.SelectedObject = nil
	end,
})

return {
	OFFSETS = OFFSETS,
	PSEUDO_ACTION = PSEUDO_ACTION,
	button = button,
	cases = cases,
	newTraversal = newTraversal,
	shipped = shipped,
	tab = tab,
	themeNamed = themeNamed,
	traversals = traversals,
	visitedNames = visitedNames,
	watchSelection = watchSelection,
	within = within,
}
