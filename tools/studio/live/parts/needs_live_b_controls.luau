--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local visibleNamed = Kit.visibleNamed
local overlap = Kit.overlap
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

type Built = (() -> unknown) | { screen: () -> unknown }

local function alertCase(
	t: LiveTest,
	where: string,
	size: Vector2,
	message: string,
	actions: { AlertAction },
	theme: LiveTheme?
): GuiObject?
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.Alert {
			isPresented = Compose.cell(true),
			title = "Replace the save?",
			message = message,
			actions = actions,
		}
	end, { size = size, theme = theme, frames = 4 })
	local panel = t.maybe(t.find(stage, "AlertPanel"), "Frame")
	if panel then
		t.stable(panel)
	end
	if not panel or not t.visible(panel) then
		t.check(where .. " alert shown", false)
		return nil
	end
	local p = t.rect(panel)
	t.inside(where .. " card inside the screen", p, stage, 1)
	local buttons = {}
	for _, node in panel:GetDescendants() do
		if node:IsA("GuiButton") and t.visible(node) and node.Name ~= "AlertMessage" then
			local scroller = node:FindFirstAncestorWhichIsA("ScrollingFrame")
			local r = t.rect(node)
			if scroller and scroller:IsDescendantOf(panel) then
				t.check(
					`{where} {node.Name} inside the card or its scroll region`,
					r.x >= p.x - 1 and r.r <= p.r + 1,
					r
				)
			else
				t.inside(`{where} {node.Name} inside the card`, r, p, 1)
			end
			table.insert(buttons, r)
		end
	end
	for i = 1, #buttons do
		for j = i + 1, #buttons do
			t.check(
				`{where} actions {i} and {j} do not overlap`,
				not overlap(buttons[i], buttons[j]),
				{ buttons[i], buttons[j] }
			)
		end
	end
	return panel
end

add("alert-actions-inside-card", {}, function(t)
	local long = string.rep("Your changes to this slot are not saved yet. ", 40)
	local panel = alertCase(t, "640x320 long", Vector2.new(640, 320), long, {
		{ id = "cancel", label = "Cancel", role = "cancel" :: "cancel" },
		{ id = "continue", label = "Continue" },
	})
	local message = panel and t.find(panel, "AlertMessage")
	if message and message:IsA("ScrollingFrame") then
		t.check("long message scrolls", message.AbsoluteCanvasSize.Y > message.AbsoluteWindowSize.Y, {
			canvas = message.AbsoluteCanvasSize,
			window = message.AbsoluteWindowSize,
		})
	end
	t.cleanup()
	panel = alertCase(t, "749x235 short", Vector2.new(749, 235), "The older save is lost.", {
		{ id = "keep", label = "Keep previous", role = "cancel" :: "cancel" },
		{ id = "replace", label = "Replace save", role = "destructive" :: "destructive" },
	})
	message = panel and t.find(panel, "AlertMessage")
	if message and message:IsA("ScrollingFrame") then
		t.check("short message does not scroll", message.AbsoluteCanvasSize.Y <= message.AbsoluteWindowSize.Y + 0.5, {
			canvas = message.AbsoluteCanvasSize,
			window = message.AbsoluteWindowSize,
		})
	end
end)

add("alert-themes-and-viewports", {}, function(t)
	for _, theme in t.themes do
		for _, size in { Vector2.new(375, 667), Vector2.new(667, 375), Vector2.new(1280, 720) } do
			alertCase(t, `{theme.name} {size.X}x{size.Y}`, size, string.rep("Leave the match now? ", 6), {
				{ id = "stay", label = "Stay", role = "cancel" :: "cancel" },
				{ id = "save", label = "Save and leave" },
				{ id = "leave", label = "Leave without saving", role = "destructive" :: "destructive" },
			}, theme.package)
			t.cleanup()
		end
	end
	t.note("preferred text size", t.environment.preferredTextSize)
end)

add("disclosure-description-header", {}, function(t)
	local description: StringCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		description = Compose.cell("Configure the current race")
		return Host.Frame "Column" {
			Size = UDim2.fromOffset(390, 400),
			BackgroundTransparency = 1,
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
			UI.DisclosureGroup "With" {
				LayoutOrder = 1,
				label = "Details",
				description = description,
				chevronPosition = "trailing" :: "trailing",
				appearance = "contained" :: "contained",
				expanded = Compose.cell(false),
				content = function(): Instance
					return UI.Text { text = "Body" }
				end,
			},
			UI.DisclosureGroup "Without" {
				LayoutOrder = 2,
				label = "Details",
				chevronPosition = "trailing" :: "trailing",
				appearance = "contained" :: "contained",
				expanded = Compose.cell(false),
				content = function(): Instance
					return UI.Text { text = "Body" }
				end,
			},
		}
	end, { size = Vector2.new(390, 400) })
	local with, without = assert(t.find(stage, "With")), assert(t.find(stage, "Without"))
	local hw, hn = t.get(with, "Header", "TextButton"), t.get(without, "Header", "TextButton")
	t.check("header with a description is taller", hw.AbsoluteSize.Y > hn.AbsoluteSize.Y, {
		with = hw.AbsoluteSize.Y,
		without = hn.AbsoluteSize.Y,
	})
	t.note("header without description", hn.AbsoluteSize.Y)
	local function inside(where: string)
		for _, name in { "Title", "Description" } do
			local node = t.maybe(t.find(hw, name), "TextLabel")
			if node then
				t.inside(`{where} {name} inside the header`, node, hw, 1)
			else
				t.check(`{where} {name} found`, false)
			end
		end
	end
	inside("short")
	description:set("Configure the current race, the weather and the number of laps for every driver")
	t.settle(8)
	inside("long")
end)

add("toggle-sizes-around-label", {}, function(t)
	for _, theme in t.themes do
		for _, presentation in { "switch", "checkbox" } :: { "checkbox" | "switch" } do
			for _, position in { "leading", "trailing" } :: { "leading" | "trailing" } do
				local label: StringCell
				local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
					label = Compose.cell("Rain")
					return UI.Toggle "Toggle" {
						label = label,
						value = Compose.cell(true),
						presentation = presentation :: "checkbox" | "switch",
						indicatorPosition = position :: "leading" | "trailing",
					}
				end, { theme = theme.package, size = Vector2.new(600, 200) })
				local where = `{theme.name} {presentation} {position}`
				local toggle = t.get(stage, "Toggle", "TextButton")
				local indicator = t.maybe(t.find(toggle, "Indicator"), "Frame")
				t.stable(toggle)
				local before, bounds = toggle.AbsoluteSize.X, toggle.TextBounds.X
				if indicator then
					local i, g = t.rect(indicator), t.rect(toggle)
					t.inside(where .. " indicator inside the toggle", i, g, 1)
					t.check(where .. " toggle wider than label and indicator", g.w >= bounds + i.w + 8 - 1, {
						toggle = g.w,
						text = bounds,
						indicator = i.w,
					})
				else
					t.check(where .. " indicator found", false)
				end
				label:set("Night vision assistance")
				t.stable(toggle)
				local grown = t.rect(toggle)
				local mark = if indicator then t.rect(indicator) else nil
				t.check(
					where .. " toggle grows with the longer label",
					grown.w > before,
					{ before = before, after = grown.w }
				)
				if mark then
					t.inside(where .. " indicator inside the grown toggle", mark, grown, 1)
					t.check(
						where .. " grown toggle holds the label and the indicator",
						grown.w >= toggle.TextBounds.X + mark.w + 8 - 1,
						{ toggle = grown.w, text = toggle.TextBounds.X, indicator = mark.w }
					)
				end
				t.check(where .. " longer label fits", t.fits(toggle), toggle.TextBounds)
				t.cleanup()
			end
		end
	end
end)

add("step-and-clear-targets", {}, function(t)
	for _, theme in t.themes do
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Column" {
				Size = UDim2.fromOffset(360, 300),
				BackgroundTransparency = 1,
				Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
				UI.Stepper "Stepper" { value = Compose.cell(2), max = 5, LayoutOrder = 1 },
				UI.TextInput "Search" {
					value = Compose.cell("racers"),
					clearButton = true,
					clearButtonMode = "always" :: "always",
					LayoutOrder = 2,
				},
			}
		end, { theme = theme.package, size = Vector2.new(360, 300) })
		for _, name in { "Decrease", "Increase", "Clear" } do
			local node = visibleNamed(t, stage, name)
			if node then
				local input = game:GetService("UserInputService")
				if name == "Clear" and not (input.TouchEnabled or input.GamepadEnabled) then
					t.near(
						`{theme.name} Clear is 28 px high inside the text line for a pointer`,
						node.AbsoluteSize.Y,
						28,
						0.5
					)
				else
					t.check(`{theme.name} {name} at least 44 px high`, node.AbsoluteSize.Y >= 43.5, node.AbsoluteSize)
				end
			else
				t.check(`{theme.name} {name} found`, false)
			end
		end
		t.cleanup()
	end
end)

add("picker-long-labels", {}, function(t)
	local sets: { [string]: { StringPickerOption } } = {
		long = {
			{ value = "a", label = "Automatic transmission mode" },
			{ value = "b", label = "Manual transmission override" },
			{ value = "c", label = "Sequential paddle shift gear" },
			{ value = "d", label = "Assisted launch control mode" },
		},
		short = {
			{ value = "a", label = "Auto" },
			{ value = "b", label = "Manual" },
			{ value = "c", label = "Paddle" },
			{ value = "d", label = "Launch" },
		},
	}
	for name, options in sets do
		for _, width in { 360, 380, 400 } do
			local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
				return UI.Picker "Auto" {
					selected = Compose.cell("a"),
					Size = UDim2.fromOffset(width, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					options = options,
				}
			end, { size = Vector2.new(width, 300) })
			local picker = t.get(stage, "Auto", "Frame")
			t.stable(picker)
			local presentation = visibleNamed(t, picker, "Presentation")
			local segmented = presentation ~= nil and presentation:HasTag("facet-segmented")
			local clipped, labels = 0, 0
			for _, node in picker:GetDescendants() do
				if (node:IsA("TextButton") or node:IsA("TextLabel")) and t.visible(node) and node.Text ~= "" then
					labels += 1
					if not t.fits(node) then
						clipped += 1
					end
				end
			end
			t.note(`{name} {width} segmented`, segmented)
			t.check(
				`{name} {width} no label clips`,
				clipped == 0 and labels > 0,
				{ clipped = clipped, labels = labels }
			)
			t.check(
				`{name} {width} presentation follows the label fit`,
				segmented == (name == "short"),
				{ segmented = segmented }
			)
			t.inside(`{name} {width} picker inside its width`, picker, stage, 1)
			t.cleanup()
		end
	end
end)

return { cases = cases }
