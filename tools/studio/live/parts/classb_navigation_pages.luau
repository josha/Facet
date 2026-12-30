--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local Segments = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_navigation_segments)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type NavigationEntry = typeof(require("@repo/tools/typecheck/aliases").NavigationEntry)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type PickerOption = typeof(require("@repo/tools/typecheck/aliases").PickerOption)
type Destination = typeof(require("@repo/tools/typecheck/aliases").Destination)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type NavigationStackSpec = typeof(require("@repo/tools/typecheck/aliases").NavigationStackSpec)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type MountSize = typeof(require("@repo/tools/typecheck/live").MountOptions.size)
type Use = Segments.Use

local tagged = Segments.tagged
local sheetRule = Segments.sheetRule
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.interactive(cases)

type Pager = { pageNodes: { [string]: GuiObject }, selection: StringCell }

local function shown(node: Instance): boolean
	local at: Instance? = node
	while at and at:IsA("GuiObject") do
		if at:GetStyled("Visible") == false then
			return false
		end
		at = at.Parent
	end
	return true
end

interactive("navigation-back-pointer", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		value.path = Compose.cell({ { id = "step", value = 1 } } :: { NavigationEntry })
		local props: NavigationStackSpec = {
			path = value.path,
			root = {
				title = "Start",
				content = function(): Instance
					return UI.Text { text = "Root" }
				end,
			},
			destinations = {
				step = {
					title = "Step",
					content = function(): Instance
						return UI.Button "Other" { label = "Other" }
					end,
				} :: Destination,
			},
			backLabel = "Back",
			transition = false :: false,
		}
		return UI.NavigationStack "Nav"(props)
	end, { size = Vector2.new(800, 600), frames = 20 })
	local back: GuiButton?
	for _, node: Instance in stage:GetDescendants() do
		if node.Name == "Back" and node:IsA("GuiButton") and t.visible(node) then
			back = node
		end
	end
	value.back = back
	t.check("the Back chrome shows on the pushed page", back ~= nil)
	if back then
		t.check("Back is at least 44 px wide", back.AbsoluteSize.X >= 43.5, back.AbsoluteSize)
		t.check("Back is at least 44 px tall", back.AbsoluteSize.Y >= 43.5, back.AbsoluteSize)
		t.check("Back starts idle", back.GuiState == Enum.GuiState.Idle, back.GuiState)
		t.note("back path", back:GetFullName())
	end
	return value
end, {
	hovered = function(t, value)
		t.check(
			"the pointer over Back puts it in the Hover state",
			value.back.GuiState == Enum.GuiState.Hover,
			value.back.GuiState
		)
	end,
	clicked = function(t, value)
		local path: { unknown } = value.path:peek()
		t.check("a click on Back pops the page", #path == 0, #path)
	end,
})

local function pager(t: LiveTest, size: MountSize, reduced: boolean): (Frame, Pager)
	local value: Pager = { pageNodes = {}, selection = t.Facet.Compose.cell("one") }
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local pages: { Tab } = {}
		for _, id in { "one", "two", "three" } do
			local page = Host.Frame(id)({
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				UI.Button "Play" { label = "Play " .. id },
			})
			value.pageNodes[id] = page
			table.insert(pages, {
				id = id,
				label = id,
				content = page,
			})
		end
		return UI.PageView "Pager" { selection = value.selection, pages = pages }
	end, { size = size, motionLevel = if reduced then "none" else "normal", frames = 12 })
	return stage, value
end

add("pageview-resize-during-travel", {}, function(t)
	local size = t.Facet.Compose.cell(Vector2.new(600, 400))
	local stage, value = pager(t, size, false)
	local pages = t.get(stage, "Pages", "ScrollingFrame")
	local three = value.pageNodes.three
	local before = pages.CanvasPosition.X
	value.selection:set("three")
	t.settle(2)
	local travel = pages.CanvasPosition.X
	t.check(
		"the pager animates page travel",
		travel > before + 0.5 and travel < pages.AbsoluteWindowSize.X * 2 - 0.5,
		{ before = before, travel = travel, target = pages.AbsoluteWindowSize.X * 2 }
	)
	size:set(Vector2.new(400, 600))
	t.settle(90)
	t.check("the requested page survives the resize", value.selection:peek() == "three", value.selection:peek())
	t.near("the layout rests on the requested page", pages.CanvasPosition.X, pages.AbsoluteWindowSize.X * 2, 0.5)
	t.check("the page is the same instance", three:IsDescendantOf(pages))
	t.near("the page fills the new width", three.AbsoluteSize.X, 400, 0.5)
	t.near("the requested page is on screen", three.AbsolutePosition.X, pages.AbsolutePosition.X, 0.5)
	size:set(Vector2.new(900, 500))
	value.selection:set("two")
	t.settle(3)
	size:set(Vector2.new(500, 700))
	t.settle(90)
	local two = value.pageNodes.two
	t.check(
		"a second travel keeps its page through a class flip",
		value.selection:peek() == "two" and math.abs(pages.CanvasPosition.X - pages.AbsoluteWindowSize.X) <= 0.5,
		{ selection = value.selection:peek(), canvas = pages.CanvasPosition }
	)
	t.near("the second page is on screen", two.AbsolutePosition.X, pages.AbsolutePosition.X, 0.5)
	t.near("the second page fills the portrait width", two.AbsoluteSize.X, 500, 0.5)
end)

add("pageview-fixed-in-scroller", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.ScrollView "Outer" {
			width = "fill" :: "fill",
			height = "fill" :: "fill",
			UI.PageView "Pager" {
				selection = Compose.cell("one"),
				Size = UDim2.new(1, 0, 0, 360),
				pages = {
					{
						id = "one",
						title = "One",
						content = function(): Instance
							return UI.Text { text = "Course details" }
						end,
					} :: Tab,
				},
			},
		}
	end, { size = Vector2.new(600, 400), frames = 12 })
	local outer = t.get(stage, "Outer", "ScrollingFrame")
	local pagerNode = t.get(stage, "Pager", "Frame")
	local pages = t.get(pagerNode, "Pages", "ScrollingFrame")
	local one = t.get(pages, "one", "Frame")
	t.near("the pager keeps its fixed 360 px height", pagerNode.AbsoluteSize.Y, 360, 0.5)
	t.check(
		"the page viewport is bounded and positive",
		pages.AbsoluteSize.Y > 0 and pages.AbsoluteSize.Y <= 360,
		pages.AbsoluteSize
	)
	t.near("the page fills the page viewport", one.AbsoluteSize.Y, pages.AbsoluteSize.Y, 0.5)
	t.inside("the page viewport stays inside the pager", pages, pagerNode, 0.5)
	t.check(
		"the outer canvas holds the pager and no more",
		outer.AbsoluteCanvasSize.Y >= 359.5 and outer.AbsoluteCanvasSize.Y <= 360 + 64,
		outer.AbsoluteCanvasSize
	)
end)

local function selectedArt(package: LiveTheme): boolean
	local chrome = package.chrome
	local plate = chrome and chrome.control
	if not plate then
		return false
	end
	for _, layer in if plate.kind == "layered" then plate.layers or {} else { plate } do
		if type(layer.asset) == "table" and layer.asset.selected ~= nil then
			return true
		end
	end
	return false
end

add("segment-accent-plate-image-themes", {}, function(t)
	for _, entry in t.themes do
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			local props: StringPickerSpec = {
				selected = Compose.cell("full"),
				style = "segmented" :: "segmented",
				Size = UDim2.fromOffset(360, 44),
				options = {
					{ value = "full", label = "Full" } :: PickerOption,
					{ value = "reduced", label = "Reduced" } :: PickerOption,
				},
			}
			return UI.Picker "Motion"(props)
		end, { size = Vector2.new(600, 200), theme = entry.package, motionLevel = "normal", frames = 10 })
		local current = tagged(stage, "facet-segment-current")
		local plate = sheetRule(stage, ".facet-segment-current")
		local ink = sheetRule(stage, ".facet-segment-current >> .facet-button-caption")
		local selectedInk = sheetRule(stage, ".facet-skinned.facet-selected >> .facet-button-caption")
		local art = selectedArt(entry.package)
		t.check(`{entry.name}: one segment is current`, #current == 1, #current)
		local captioned = current[1] ~= nil and tagged(current[1], "facet-button-caption")[1] ~= nil
		if current[1] and plate and (ink or not captioned) then
			local segment = t.as(current[1], "TextButton")
			local fill = t.maybe(t.find(stage, "SelectionFill"), "Frame")
			local covering = {}
			for _, node in segment:GetDescendants() do
				if
					node:IsA("ImageLabel")
					and shown(node)
					and node:GetStyled("ImageTransparency") < 1
					and node.AbsoluteSize.X >= segment.AbsoluteSize.X - 1
				then
					table.insert(covering, node.Name)
				end
			end
			local caption = tagged(segment, "facet-button-caption")[1]
			local reader = caption or segment
			if art then
				t.check(
					`{entry.name}: the selected art replaces the sliding fill`,
					fill == nil or not (fill.Visible and shown(fill)),
					fill and { fill.Visible, fill:GetStyled("Visible") }
				)
				t.check(`{entry.name}: the current segment keeps its selected art`, #covering > 0, covering)
				t.check(
					`{entry.name}: the current segment paints no flat plate under the art`,
					segment:GetStyled("BackgroundTransparency") == 1,
					segment:GetStyled("BackgroundTransparency")
				)
				local expected = if caption and selectedInk then selectedInk.TextColor3 else nil
				t.check(
					`{entry.name}: the label reads onSelected on the art`,
					expected ~= nil and reader:GetStyled("TextColor3") == expected,
					{ tostring(reader:GetStyled("TextColor3")), tostring(expected) }
				)
			else
				t.check(
					`{entry.name}: the selection fill shows`,
					fill ~= nil and fill.Visible and shown(fill),
					fill and { fill.Visible, fill:GetStyled("Visible") }
				)
				if fill then
					t.check(
						`{entry.name}: the selection fill paints an opaque plate`,
						fill:GetStyled("BackgroundTransparency") == 0,
						fill:GetStyled("BackgroundTransparency")
					)
					t.check(
						`{entry.name}: the plate is the accent`,
						fill:GetStyled("BackgroundColor3") == plate.BackgroundColor3,
						{ tostring(fill:GetStyled("BackgroundColor3")), tostring(plate.BackgroundColor3) }
					)
					local f, c = t.rect(fill), t.rect(segment)
					t.check(
						`{entry.name}: the plate lies under the current segment`,
						math.abs(f.x - c.x) <= 1
							and math.abs(f.y - c.y) <= 1
							and math.abs(f.w - c.w) <= 1
							and math.abs(f.h - c.h) <= 1,
						{ fill = { f.x, f.y, f.w, f.h }, segment = { c.x, c.y, c.w, c.h } }
					)
				end
				t.check(
					`{entry.name}: the current segment leaves its plate to the fill`,
					segment:GetStyled("BackgroundTransparency") == 1,
					segment:GetStyled("BackgroundTransparency")
				)
				local expected = if caption then assert(ink).TextColor3 else plate.TextColor3
				t.check(
					`{entry.name}: the label reads onAccent on the plate`,
					reader:GetStyled("TextColor3") == expected,
					{ tostring(reader:GetStyled("TextColor3")), tostring(expected) }
				)
				t.check(`{entry.name}: no art covers the plate`, #covering == 0, covering)
			end
			local other: Instance?
			for _, node: Instance in tagged(stage, "facet-segment") do
				if not node:HasTag("facet-segment-current") then
					other = node
				end
			end
			t.check(
				`{entry.name}: the neighbour paints no plate`,
				other ~= nil and other:GetStyled("BackgroundTransparency") == 1,
				other and other:GetStyled("BackgroundTransparency")
			)
		else
			t.check(`{entry.name}: the plate rules compile`, false, { plate ~= nil, ink ~= nil, captioned })
		end
		t.cleanup()
	end
end)

add("underline-follows-rehomed-strip", {}, function(t)
	local atTop: BooleanCell
	local selected: StringCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		atTop = Compose.cell(true)
		selected = Compose.cell("a")
		local function strip()
			local props: StringPickerSpec = {
				selected = selected,
				style = "inline" :: "inline",
				indicator = "underline" :: "underline",
				axis = "x" :: "x",
				options = {
					{ value = "a", label = "Alpha" } :: PickerOption,
					{ value = "b", label = "Beta" } :: PickerOption,
				},
			}
			return UI.Picker "Tabs"(props)
		end
		return UI.VStack "Page" {
			gap = 0,
			width = "fill" :: "fill",
			Compose.show(atTop, strip),
			UI.VStack "Body" { Size = UDim2.new(1, 0, 0, 100) },
			Compose.show(function(use: Use)
				return not use(atTop)
			end, strip),
		}
	end, { size = Vector2.new(600, 400), frames = 12 })
	local function bar(): Instance?
		for _, node in stage:GetDescendants() do
			if node.Name == "SelectionIndicator" and t.visible(node) then
				return node
			end
		end
		return nil
	end
	local function check(label: string, id: string)
		local line = t.maybe(bar(), "Frame")
		t.check(label .. ": one underline shows", line ~= nil)
		if line then
			local button = t.as(line.Parent, "TextButton")
			t.check(label .. ": the underline is inside the chosen option", button.Name == id, button.Name)
			local a, b = t.rect(line), t.rect(button)
			local pad = button:FindFirstChildWhichIsA("UIPadding")
			local leftInset = if pad
				then pad:GetStyled("PaddingLeft")
				else button:GetStyled("PaddingLeft", "::UIPadding")
			local rightInset = if pad
				then pad:GetStyled("PaddingRight")
				else button:GetStyled("PaddingRight", "::UIPadding")
			local left = leftInset.Scale * b.w + leftInset.Offset
			local right = rightInset.Scale * b.w + rightInset.Offset
			t.near(label .. ": the underline starts at the option's content edge", a.x, b.x + left, 0.5)
			t.near(label .. ": the underline spans the option's content box", a.w, b.w - left - right, 0.5)
			t.near(label .. ": the underline sits on the option's bottom edge", a.b, b.b, 0.5)
		end
		return line
	end
	local first = t.maybe(check("top home", "a"), "Frame")
	local topY = first and first.AbsolutePosition.Y
	atTop:set(false)
	t.settle(10)
	local moved = t.maybe(check("bottom home", "a"), "Frame")
	t.check(
		"the underline moved down with the strip",
		moved ~= nil and topY ~= nil and moved.AbsolutePosition.Y > topY + 99,
		{ topY, moved and moved.AbsolutePosition.Y }
	)
	selected:set("b")
	t.settle(10)
	check("bottom home after a new selection", "b")
end)

return { cases = cases }
