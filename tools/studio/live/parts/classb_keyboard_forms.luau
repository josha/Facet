--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local grown = Kit.grown
local selectedName = Kit.selectedName
local Traversal = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_keyboard_traversal)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type HudBuilt = typeof(require("@repo/tools/typecheck/live").ScenarioBuilds.hud)
type Selection = Traversal.Selection

local OFFSETS = Traversal.OFFSETS
local PSEUDO_ACTION = Traversal.PSEUDO_ACTION
local themeNamed = Traversal.themeNamed
local within = Traversal.within
local watchSelection = Traversal.watchSelection
local visitedNames = Traversal.visitedNames
local traversals = Traversal.traversals
local newTraversal = Traversal.newTraversal
local tab = Traversal.tab
local button = Traversal.button
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.interactive(cases)

type HudValue = {
	stage: Frame,
	built: HudBuilt,
	health: number,
	vertical: boolean,
	trigger: Instance?,
	selection: Selection,
}

local PSEUDO = "Şéţţíñĝş áñð áúðíó óþţíóñş ·········"
local PSEUDO_SECONDARY = "Ñóţ ñóŵ ··"

local function ordered(parent: Instance): { Instance }
	local children = parent:GetChildren()
	local sorted = false
	for _, child in children do
		if child:IsA("UIGridStyleLayout") and child.SortOrder == Enum.SortOrder.LayoutOrder then
			sorted = true
		end
	end
	if not sorted then
		return children
	end
	local index: { [Instance]: number } = {}
	for position, child in children do
		index[child] = position
	end
	table.sort(children, function(a: Instance, b: Instance): boolean
		local left = if a:IsA("GuiObject") then a.LayoutOrder else 0
		local right = if b:IsA("GuiObject") then b.LayoutOrder else 0
		if left ~= right then
			return left < right
		end
		return index[a] < index[b]
	end)
	return children
end

local function stops(root: Instance, into: { string }, rects: boolean)
	if root:IsA("GuiObject") then
		if not root.Visible or not root.Interactable then
			return
		end
		if root.Selectable then
			local a, s = root.AbsolutePosition, root.AbsoluteSize
			table.insert(
				into,
				if rects then string.format("%s@%d,%d,%dx%d", root.Name, a.X, a.Y, s.X, s.Y) else root.Name
			)
		end
	end
	for _, child in ordered(root) do
		stops(child, into, rects)
	end
end

local function bindings(live: { InputContext }): string
	local contexts, actions, keys = 0, 0, {}
	for _, context in live do
		if context.Enabled then
			contexts += 1
		end
		for _, node in context:GetDescendants() do
			if node:IsA("InputAction") and node.Enabled then
				actions += 1
			elseif node:IsA("InputBinding") then
				table.insert(keys, node.KeyCode.Name)
			end
		end
	end
	table.sort(keys)
	return `contexts={contexts} actions={actions} keys={table.concat(keys, ",")} traversal={#traversals(live)}`
end

interactive("slider-between-controls-by-arrows", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.Screen "S" {
			UI.HStack "VolumeRow" { gap = "s", button(UI, "Volume"), button(UI, "Mute") },
			UI.Slider "Brightness" {
				label = "Brightness",
				value = Compose.cell(40),
				min = 0,
				max = 100,
				Size = UDim2.fromOffset(400, 0),
			},
			UI.HStack "QualityRow" { gap = "s", button(UI, "Quality"), button(UI, "Apply") },
		}
	end, { size = Vector2.new(700, 400), frames = 12 })
	value.stage = stage
	local track, volume = t.get(stage, "Track", "GuiBase2d"), t.get(stage, "Volume", "GuiBase2d")
	t.note("track x range", { track.AbsolutePosition.X, track.AbsolutePosition.X + track.AbsoluteSize.X })
	t.note("Volume x range", { volume.AbsolutePosition.X, volume.AbsolutePosition.X + volume.AbsoluteSize.X })
	GuiService.SelectedObject = t.get(stage, "Mute", "GuiObject")
	t.settle(2)
	return value
end, {
	afterDown = function(t, value)
		local selected = GuiService.SelectedObject
		t.check("Down from Mute reaches the Brightness track", within(selected, "Brightness"), selectedName())
		GuiService.SelectedObject = t.get(value.stage, "Apply", "GuiObject")
		t.settle(2)
	end,
	afterUp = function(t, value)
		local selected = GuiService.SelectedObject
		t.check("Up from Apply reaches the Brightness track", within(selected, "Brightness"), selectedName())
		GuiService.SelectedObject = t.get(value.stage, "Volume", "GuiObject")
		t.settle(2)
	end,
	afterVolumeDown = function(t)
		t.note("Down from Volume, left of the track column, selects", selectedName())
		GuiService.SelectedObject = nil
	end,
})

local LANDSCAPE, PORTRAIT = Vector2.new(844, 390), Vector2.new(390, 844)

add("hud-sequence-equals-fresh-mount", {}, function(t)
	local function census(stage: Frame, action: InputAction): (string, string, string)
		local rects = {}
		stops(stage, rects, true)
		local ring = {}
		GuiService.SelectedObject = nil
		t.settle(2)
		local first
		for _ = 1, 60 do
			tab(t, action)
			local name = selectedName()
			if first == nil then
				first = name
			elseif name == first then
				break
			end
			table.insert(ring, name)
		end
		GuiService.SelectedObject = nil
		return table.concat(rects, " "), table.concat(ring, ","), bindings(t.inputContexts())
	end
	local before = traversals(t.inputContexts())
	local fresh, freshBuilt = t.openScenario("hud", { size = LANDSCAPE })
	local freshAction = newTraversal(t, t.inputContexts(), before)
	t.check("the fresh mount owns a Tab traversal action", freshAction ~= nil)
	if not freshAction then
		return
	end
	t.stable(fresh)
	local wantRects, wantRing, wantBound = census(fresh, freshAction)
	t.check("the fresh ring has entries", #wantRing > 0, wantRing)
	t.note("fresh ring", wantRing)
	t.note("fresh bindings", wantBound)
	t.check("the fresh HUD reports landscape forms", freshBuilt.report().urlBar == false)
	t.cleanup()
	before = traversals(t.inputContexts())
	local size = t.Facet.Compose.cell(LANDSCAPE)
	local live, built = t.openScenario("hud", { size = size })
	local action = newTraversal(t, t.inputContexts(), before)
	t.stable(live)
	local startRects = {}
	stops(live, startRects, true)
	built.steps.openUrlBar()
	t.settle(6)
	size:set(PORTRAIT)
	t.stable(live)
	t.settle(10)
	local midRects = {}
	stops(live, midRects, true)
	t.near("the portrait leg is at the portrait width", live.AbsoluteSize.X, PORTRAIT.X, 0.5)
	t.check("the portrait leg differs from landscape", table.concat(midRects, " ") ~= table.concat(startRects, " "))
	built.steps.closeUrlBar()
	t.settle(6)
	size:set(LANDSCAPE)
	t.stable(live)
	t.settle(10)
	t.near("the restored leg is at the landscape width", live.AbsoluteSize.X, LANDSCAPE.X, 0.5)
	local gotRects, gotRing, gotBound = census(live, assert(action))
	t.check("the selection stops and their rects equal the fresh mount", gotRects == wantRects, {
		got = gotRects,
		want = wantRects,
	})
	t.check("the Tab ring equals the fresh mount", gotRing == wantRing, { got = gotRing, want = wantRing })
	t.check("the input bindings equal the fresh mount", gotBound == wantBound, { got = gotBound, want = wantBound })
end)

local function hudDpad(size: Vector2)
	return function(t: LiveTest)
		local stage, built = t.openScenario("hud", { size = size })
		t.stable(stage)
		local health = built.report().health
		local vertical = built.report().forms.Rounds == "column"
		local suffix = if vertical then "Column" else ""
		local report = t.maybe(t.find(stage, "Report" .. suffix), "TextButton")
		local trigger = t.find(stage, "HudActions" .. suffix .. "Trigger")
		GuiService.SelectedObject = report
		t.settle(2)
		t.check(
			"Report holds the selection at the start",
			report ~= nil and GuiService.SelectedObject == report,
			selectedName()
		)
		local value: HudValue = {
			stage = stage,
			built = built,
			health = health,
			vertical = vertical,
			trigger = trigger,
			selection = watchSelection(),
		}
		return value
	end
end

local hudSteps = {
	afterWalk = function(t: LiveTest, value: HudValue)
		local names = visitedNames(value.selection)
		t.note("arrow visits", names)
		t.check(
			"the arrows reach the HUD actions trigger",
			value.trigger ~= nil and table.find(names, value.trigger.Name) ~= nil,
			names
		)
		t.check(
			"the trigger holds the selection",
			value.trigger ~= nil and GuiService.SelectedObject == value.trigger,
			selectedName()
		)
	end,
	afterOpen = function(t: LiveTest, value: HudValue)
		local selected = GuiService.SelectedObject
		t.note("selected after Return", selectedName())
		t.check(
			"Return opens the menu with the selection on its first row",
			selected ~= nil and within(selected, "damage")
				or (selected ~= nil and string.find(selected.Name, "damage", 1, true) ~= nil),
			selectedName()
		)
	end,
	afterPick = function(t: LiveTest, value: HudValue)
		value.selection.connection:Disconnect()
		t.check(
			"Return on the first row takes damage",
			value.built.report().health < value.health,
			value.built.report().health
		)
		t.check(
			"the selection returns to the trigger",
			value.trigger ~= nil and GuiService.SelectedObject == value.trigger,
			selectedName()
		)
		GuiService.SelectedObject = nil
	end,
}

interactive("hud-dpad-reaches-actions-390", {}, hudDpad(Vector2.new(390, 844)), hudSteps)
interactive("hud-dpad-reaches-actions-1920", {}, hudDpad(Vector2.new(1920, 1080)), hudSteps)

local VIEWPORTS = { Vector2.new(390, 844), Vector2.new(667, 375) }

local function formScreen(UI: FacetControls, Compose: ComposeModule): GuiObject
	return UI.Screen "S" {
		UI.ScrollView "Form" {
			gap = "s",
			UI.Text "Heading" { text = PSEUDO, TextWrapped = true, Size = UDim2.new(1, 0, 0, 0) },
			UI.TextInput "Name" { value = Compose.cell(""), placeholder = PSEUDO, Size = UDim2.new(1, 0, 0, 44) },
			UI.Slider "Volume" { label = PSEUDO, value = Compose.cell(0.5), min = 0, max = 1, step = 0.1 },
			UI.TextInput "Email" {
				value = Compose.cell(""),
				placeholder = PSEUDO_SECONDARY,
				Size = UDim2.new(1, 0, 0, 44),
			},
			UI.Text "Note" { text = PSEUDO, TextWrapped = true, Size = UDim2.new(1, 0, 0, 0) },
			UI.TextInput "City" {
				value = Compose.cell(""),
				placeholder = PSEUDO_SECONDARY,
				Size = UDim2.new(1, 0, 0, 44),
			},
			UI.TextInput "Team" {
				value = Compose.cell(""),
				placeholder = PSEUDO_SECONDARY,
				Size = UDim2.new(1, 0, 0, 44),
			},
			UI.Text "Terms" { text = PSEUDO, TextWrapped = true, Size = UDim2.new(1, 0, 0, 0) },
			UI.Toggle "Sound" { label = PSEUDO, value = Compose.cell(true) },
			UI.HStack "Actions" {
				gap = "s",
				wrap = true,
				width = "fill" :: "fill",
				UI.Button "Save" { label = PSEUDO_ACTION, TextWrapped = true },
				UI.Button "Later" { label = PSEUDO_SECONDARY, TextWrapped = true },
			},
		},
	}
end

add("form-reflows-then-scrolls", {}, function(t)
	local scrolled = false
	for _, viewport in VIEWPORTS do
		for _, themeName in { "Neutral", "fantasy_parchment" } do
			local base = themeNamed(t, themeName)
			local previous, window = 0, nil
			for _, offset in OFFSETS do
				local where = `{viewport.X}x{viewport.Y} {themeName} +{offset}`
				local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
					return formScreen(UI, Compose)
				end, { size = viewport, theme = grown(t, base, offset), frames = 16 })
				local form = t.get(stage, "Form", "ScrollingFrame")
				t.stable(t.get(stage, "Later", "GuiBase2d"))
				local found = t.offenders(stage, stage)
				t.check(`{where} no text is clipped`, #found.clipped == 0, found.clipped)
				t.check(`{where} nothing crosses a lateral edge`, #found.lateral == 0, found.lateral)
				for _, name in { "Save", "Later" } do
					local node = t.get(stage, name, "TextButton")
					t.check(`{where} {name} shows its whole label`, t.fits(node), {
						bounds = node.TextBounds,
						size = node.AbsoluteSize,
					})
					t.inside(`{where} {name} inside the form width`, {
						x = node.AbsolutePosition.X,
						y = 0,
						w = 0,
						h = 0,
						r = node.AbsolutePosition.X + node.AbsoluteSize.X,
						b = 0,
					}, {
						x = form.AbsolutePosition.X,
						y = 0,
						w = 0,
						h = 0,
						r = form.AbsolutePosition.X + form.AbsoluteWindowSize.X,
						b = 0,
					})
				end
				local content = form.AbsoluteCanvasSize.Y
				t.check(`{where} the content grows or holds`, content >= previous - 0.5, {
					previous = previous,
					now = content,
				})
				previous = content
				if window == nil then
					window = form.AbsoluteSize.Y
				else
					t.near(`{where} the form viewport keeps its height`, form.AbsoluteSize.Y, window, 0.5)
				end
				if content > form.AbsoluteWindowSize.Y + 0.5 then
					scrolled = true
				end
				t.cleanup()
			end
			t.check(`{viewport.X}x{viewport.Y} {themeName} the content grew`, previous > 0)
		end
	end
	t.check("at least one row needs to scroll, so the scroll rung is reached", scrolled)
end)

add("form-geometry-identical-under-reduced-motion", {}, function(t)
	for _, viewport in VIEWPORTS do
		for _, offset in { 0, 14 } do
			local package = grown(t, themeNamed(t, "Neutral"), offset)
			local shapes = {}
			for _, reduced in { false, true } do
				local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
					return formScreen(UI, Compose)
				end, {
					size = viewport,
					theme = package,
					motionLevel = if reduced then "none" else "normal",
					frames = 16,
				})
				t.stable(t.get(stage, "Later", "GuiBase2d"))
				t.settle(30)
				local lines = {}
				for _, node in stage:GetDescendants() do
					if node:IsA("GuiObject") then
						table.insert(
							lines,
							string.format(
								"%s@%.1f,%.1f,%.1fx%.1f",
								node:GetFullName():sub(#stage:GetFullName() + 1),
								node.AbsolutePosition.X,
								node.AbsolutePosition.Y,
								node.AbsoluteSize.X,
								node.AbsoluteSize.Y
							)
						)
					end
				end
				table.sort(lines)
				table.insert(shapes, table.concat(lines, "\n"))
				t.cleanup()
			end
			t.check(
				`{viewport.X}x{viewport.Y} +{offset} every rect is identical with and without reduced motion`,
				shapes[1] == shapes[2] and #shapes[1] > 0
			)
		end
	end
end)

add("action-label-wraps-before-truncating", {}, function(t)
	local sawWrap = false
	for _, themeName in { "Neutral", "fantasy_parchment" } do
		local base = themeNamed(t, themeName)
		local last = 0
		for _, offset in OFFSETS do
			local where = `{themeName} +{offset}`
			local stage = t.mount(function(UI: FacetControls)
				return UI.Screen "S" {
					UI.Button "Go" {
						label = PSEUDO_ACTION,
						TextWrapped = true,
						Size = UDim2.fromOffset(150, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
					},
				}
			end, { size = Vector2.new(390, 400), theme = grown(t, base, offset), frames = 12 })
			local go = t.get(stage, "Go", "TextButton")
			t.stable(go)
			t.near(`{where} the action keeps its 150 px width`, go.AbsoluteSize.X, 150, 0.5)
			t.check(`{where} the action shows its whole label`, go.TextFits and t.fits(go), {
				bounds = go.TextBounds,
				size = go.AbsoluteSize,
				fits = go.TextFits,
			})
			t.check(`{where} the box grows with the text`, go.AbsoluteSize.Y >= last - 0.5, {
				last = last,
				now = go.AbsoluteSize.Y,
			})
			local line = go.TextSize * 1.5
			if go.TextBounds.Y > line then
				sawWrap = true
			end
			last = go.AbsoluteSize.Y
			t.cleanup()
		end
	end
	t.check("the sweep reaches a wrapped action", sawWrap)
end)

add("fixed-px-action-draws-compact-form", {}, function(t)
	local base = themeNamed(t, "fantasy_parchment")
	local clipped = {}
	local once = false
	for _, offset in OFFSETS do
		local stage = t.mount(function(UI: FacetControls)
			return UI.Screen "S" {
				UI.Button "Save" {
					label = PSEUDO_ACTION,
					compactLabel = "OK",
					Size = UDim2.fromOffset(88, 44),
					AutomaticSize = Enum.AutomaticSize.None,
				},
			}
		end, { size = Vector2.new(390, 300), theme = grown(t, base, offset), frames = 12 })
		local save = t.get(stage, "Save", "TextButton")
		t.settle(6)
		t.check(`+{offset} the 88 px action draws the compact form`, save.ContentText == "OK", save.ContentText)
		local cut = not t.fits(save)
		t.check(`+{offset} a clip never recovers at a larger preference`, not (once and not cut), {
			bounds = save.TextBounds,
			size = save.AbsoluteSize,
		})
		once = once or cut
		if cut then
			table.insert(clipped, offset)
		end
		t.cleanup()
	end
	t.note("offsets where the fixed 88 px width clips the compact form", clipped)
end)

return { cases = cases }
