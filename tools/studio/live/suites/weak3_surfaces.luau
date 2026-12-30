--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local partOf = Kit.partOf
local found = Kit.found
local Panels = require(game:GetService("ReplicatedStorage").FacetLive.parts.weak3_surfaces_panels)
local Sliders = require(game:GetService("ReplicatedStorage").FacetLive.parts.weak3_surfaces_sliders)
local Menus = require(game:GetService("ReplicatedStorage").FacetLive.parts.weak3_surfaces_menus)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type NoticeSpec = typeof(require("@repo/tools/typecheck/aliases").NoticeSpec)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local textSizeOf = Panels.textSizeOf
local midline = Panels.midline
local host = Panels.host
local unemulated = Panels.unemulated
local cases: { Case } = Kit.joined({ Panels.cases, Sliders.cases, Menus.cases })

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

type CheckboxValue = { cell: BooleanCell, row: GuiObject? }

local function click(node: GuiObject): { number }
	local at, size = node.AbsolutePosition, node.AbsoluteSize
	return { math.floor(at.X + size.X / 2 + 0.5), math.floor(at.Y + size.Y / 2 + 0.5) }
end

add("tabview-rung-centred", {}, function(t)
	t.note("host", host(t))
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return UI.TabView "Pages" {
			Size = UDim2.fromOffset(600, 400),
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
	local root = t.find(stage, "Pages")
	local strip = partOf(root, "Tabs")
	local nodes: { [string]: GuiObject? } = { strip = strip, a = partOf(strip, "a"), b = partOf(strip, "b") }
	if found(t, "the strip and both tabs were found", { "strip", "a", "b" }, nodes) then
		t.stable(nodes.a)
		local s = t.rect(assert(strip))
		t.note("rects", { strip = s, a = t.rect(assert(nodes.a)), b = t.rect(assert(nodes.b)) })
		t.near("the strip reserves the 44 px floor", s.h, 44, 0.5)
		for _, id in { "a", "b" } do
			local r = t.rect(assert(nodes[id]))
			t.near(`tab {id} paints at the compact 36 px rung`, r.h, 36, 0.5)
			t.near(`tab {id} is centred in the strip`, midline(r), midline(s), 1)
			t.inside(`tab {id} sits inside the strip`, r, s, 0.5)
		end
	end
end)

interactive(
	"plain-checkbox-row-tap",
	{},
	"click: left-click at the point noted as click (the middle of the Box row)",
	function(t)
		unemulated(t)
		local cell: BooleanCell = t.Facet.Compose.cell(false)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame "Col" {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(40, 40),
				Size = UDim2.fromOffset(320, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
				UI.Toggle "Box" {
					label = "Reduced motion",
					presentation = "checkbox" :: "checkbox",
					appearance = "plain",
					controlSize = "compact" :: "compact",
					textSize = "label",
					value = cell,
				},
			}
		end, { size = Vector2.new(400, 300), frames = 20 })
		t.note("host", host(t))
		local row = t.maybe(t.find(stage, "Box"), "TextButton")
		local value: CheckboxValue = { cell = cell, row = row }
		local words: (TextLabel | TextButton)? = if row
				and row:IsA("TextButton")
				and row.ContentText == "Reduced motion"
			then row
			else nil
		if row then
			for _, node in row:GetDescendants() do
				if (node:IsA("TextLabel") or node:IsA("TextButton")) and node.ContentText == "Reduced motion" then
					words = node
				end
			end
		end
		if found(t, "the Box row and its label were found", { "row", "words" }, { row = row, words = words }) then
			t.stable(row)
			t.near("the plain compact row solves at 36 px", assert(row).AbsoluteSize.Y, 36, 0.5)
			t.near(
				"the label draws at the label role",
				textSizeOf(assert(words)),
				t.Facet.themes.neutralPackage().metrics.typography.label.size,
				0.01
			)
			t.check(
				"the label fits its row",
				t.fits(assert(words)) and assert(words.AbsoluteSize).Y <= assert(row).AbsoluteSize.Y + 0.5
			)
			t.check("the row is plain", assert(row):HasTag("facet-toggle-plain"), assert(row):GetTags())
			t.note("click", click(t.as(row, "TextButton")))
		end
		return value
	end,
	{
		click = function(t: LiveTest, value: CheckboxValue)
			t.settle(6)
			t.check("a press on the row toggles the value", value.cell:peek() == true, value.cell:peek())
			local row = value.row
			t.check(
				"the checked row wears no selected wash",
				row ~= nil and not row:HasTag("facet-selected"),
				row and row:GetTags()
			)
			local indicator = row and row:FindFirstChild("Indicator", true)
			t.check(
				"the indicator shows on",
				indicator ~= nil and indicator:HasTag("facet-toggle-on"),
				indicator and indicator:GetTags()
			)
		end,
	}
)

add("notice-preparation-preserves-visible-motion", {}, function(t)
	local stage = t.mount(function(UI: FacetControls)
		local spec: NoticeSpec = {
			title = "Update available",
			message = "A new track pack is ready to install.",
			actions = { { id = "Install", label = "Install", onActivate = function() end } },
		}
		return UI.Notice "Arrival"(spec)
	end, { size = Vector2.new(768, 600), motionLevel = "normal", frames = 0 })
	local notice = assert(stage:FindFirstChild("Arrival", true)) :: Frame
	local first: number? = nil
	local largest = 0
	for _ = 1, 240 do
		t.settle(1)
		if notice.Visible and notice.AbsoluteSize.Y > 0 then
			first = first or notice.AbsoluteSize.Y
			largest = math.max(largest, notice.AbsoluteSize.Y)
		end
	end
	t.check("the prepared notice becomes visible", notice.Visible and largest > 44, largest)
	t.check("the visible notice keeps its arrival motion", first ~= nil and largest - first > 1, { first, largest })
end)

return cases
