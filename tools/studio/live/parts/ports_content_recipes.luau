--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local Lifts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_lifts)
local Cards = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_cards)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)

local buttonNamed = Lifts.buttonNamed
local centre = Lifts.centre
local windowRect = Lifts.windowRect
local sameRect = Cards.sameRect
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

interactive(
	"choices-vote-row-inside-the-page",
	{},
	"afterReturn: with the Choices tab selected, press Return once",
	function(t)
		local value = {}
		local stage = t.gallery({ size = Vector2.new(1542, 1067), demo = "all-controls" })
		value.stage = stage
		t.settle(20)
		local tab = buttonNamed(stage, "choices")
		t.check("the Choices tab is found", tab ~= nil and t.visible(tab))
		if tab then
			GuiService.SelectedObject = tab
		end
		t.check("the Choices tab holds the selection", selectedName() == "choices", selectedName())
		t.note("preferred input", tostring(UserInputService.PreferredInput))
		return value
	end,
	{
		afterReturn = function(t: LiveTest, value: { stage: Frame })
			t.settle(30)
			local page = visibleNamed(t, value.stage, "SelectionControls")
			t.check("the Choices page shows", page ~= nil)
			if not page then
				GuiService.SelectedObject = nil
				return
			end
			local scroller = t.maybe(page:FindFirstChild("Content"), "ScrollingFrame")
			local votes = scroller and t.find(scroller, "Votes")
			t.check("the page scroller and the Vote row are found", scroller ~= nil and votes ~= nil)
			if scroller and votes then
				local window = windowRect(scroller)
				t.inside("the page scroller is inside the window", window, value.stage, 1)
				scroller.CanvasPosition =
					Vector2.new(0, math.max(0, scroller.AbsoluteCanvasSize.Y - scroller.AbsoluteWindowSize.Y))
				t.settle(10)
				t.inside(
					"the Vote row is inside the page scroller at its end",
					t.rect(t.as(votes, "Frame")),
					windowRect(scroller),
					1
				)
				t.note("scroller window", window)
			end
			GuiService.SelectedObject = nil
		end,
	}
)

add("outline-section-closes-up", {}, function(t)
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		open = Compose.cell(true)
		local children: { Child } = {
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
		}
		for index = 1, 2 do
			table.insert(
				children,
				UI.DisclosureGroup {
					Name = "G" .. index,
					LayoutOrder = index,
					label = "Group " .. index,
					expanded = if index == 1 then open else Compose.cell(true),
					content = function()
						local rows: { Child } = {
							Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
						}
						for row = 1, 8 do
							table.insert(rows, UI.Button { Name = `B{row}`, label = `Row {row}`, LayoutOrder = row })
						end
						return Host.Frame {
							Name = "Rows",
							BackgroundTransparency = 1,
							Size = UDim2.new(1, 0, 0, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
							table.unpack(rows),
						}
					end,
				}
			)
		end
		return Host.ScrollingFrame {
			Name = "Sc",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(400, 300),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			table.unpack(children),
		}
	end, { size = Vector2.new(600, 500), frames = 12 })
	local scroller, first, second =
		t.maybe(t.find(stage, "Sc"), "ScrollingFrame"),
		t.maybe(t.find(stage, "G1"), "Frame"),
		t.maybe(t.find(stage, "G2"), "Frame")
	t.check("the scroller and both groups mount", scroller ~= nil and first ~= nil and second ~= nil)
	if not (scroller and first and second) then
		return
	end
	local function measure(): { number }
		return { second.AbsolutePosition.Y, scroller.AbsoluteCanvasSize.Y, first.AbsoluteSize.Y }
	end
	local open1 = measure()
	open:set(false)
	t.settle(6)
	t.stable(second)
	local closed = measure()
	local moved, shrank, lost = open1[1] - closed[1], open1[2] - closed[2], open1[3] - closed[3]
	t.note("second group moved up, canvas shrank, first group lost", { moved, shrank, lost })
	t.check("the second group moves up", moved > 40, moved)
	t.near("the canvas shrinks by the same amount", shrank, moved, 1)
	t.near("the first group loses that height", lost, moved, 1)
	open:set(true)
	t.settle(6)
	t.stable(second)
	local reopened = measure()
	t.near("expanding restores the second group", reopened[1], open1[1], 1)
	t.near("expanding restores the canvas", reopened[2], open1[2], 1)
end)

local ALIGN_OFFSET = { start = 0, center = 16, ["end"] = 32 }

add("containers-recipes-draw-as-described", {}, function(t)
	local stage, built = t.openScenario("containers", { size = Vector2.new(1280, 720) })
	local function node(name: string, root: Instance?)
		local found = t.find(root or stage, name)
		t.check(`{name} found`, found ~= nil)
		return found
	end
	local group, activate = t.maybe(node("Group"), "GuiBase2d"), t.maybe(node("Activate"), "GuiObject")
	if group and activate then
		local g, a = t.rect(group), t.rect(activate)
		t.near("01 the group insets its button by 8 on the left", a.x - g.x, 8, 1)
		t.near("01 the group insets its button by 8 on the top", a.y - g.y, 8, 1)
		t.near("01 the group insets its button by 8 on the right", g.r - a.r, 8, 1)
		t.near("01 the group insets its button by 8 on the bottom", g.b - a.b, 8, 1)
		built.steps.disable()
		t.settle(4)
		GuiService.SelectedObject = activate
		t.settle(2)
		local refused = GuiService.SelectedObject ~= activate
		t.note("01 disabled button state", { state = tostring(activate.GuiState), refused = refused })
		t.check(
			"01 disabling the group disables its button by inheritance",
			activate.GuiState == Enum.GuiState.NonInteractable or refused,
			tostring(activate.GuiState)
		)
		GuiService.SelectedObject = nil
	end
	local sizing = t.maybe(node("Sizing"), "GuiBase2d")
	if sizing then
		local fixed, quarter, fill =
			t.maybe(node("Fixed", sizing), "GuiBase2d"),
			t.maybe(node("Quarter", sizing), "GuiBase2d"),
			t.maybe(node("Fill", sizing), "GuiBase2d")
		if fixed and quarter and fill then
			local s = t.rect(sizing)
			t.near("02 the fixed tile is 64 wide", fixed.AbsoluteSize.X, 64, 0.5)
			t.near("02 the quarter tile is a quarter of the row", quarter.AbsoluteSize.X, s.w * 0.25, 1.5)
			t.near("02 the fill tile reaches the row's end", t.rect(fill).r, s.r, 1)
			t.check("02 the fill tile has room", fill.AbsoluteSize.X > 16, fill.AbsoluteSize.X)
		end
	end
	for index, want in { Vector2.new(96, 96), Vector2.new(96, 54), Vector2.new(54, 96) } do
		local offer = t.maybe(node(`Offer{index}`), "GuiBase2d")
		local subject = offer and node("Subject", offer)
		if offer and subject then
			local o, s = t.rect(offer), t.rect(t.as(subject, "GuiBase2d"))
			t.near(`03 offer {index} is 96 wide`, o.w, 96, 0.5)
			t.near(`03 offer {index} is 96 tall`, o.h, 96, 0.5)
			t.near(`03 subject {index} width`, s.w, want.X, 1)
			t.near(`03 subject {index} height`, s.h, want.Y, 1)
			t.inside(`03 subject {index} fits its offer`, s, o, 0.5)
			local a, b = centre(s), centre(o)
			t.check(`03 subject {index} is centred`, math.abs(a.X - b.X) <= 1 and math.abs(a.Y - b.Y) <= 1, { a, b })
		end
	end
	local lefts = {}
	for index, scale in { 0.75, 1, 1.5 } do
		local holder = t.maybe(node(`Scale{index}`), "GuiBase2d")
		local tileNode = holder and node("Tile", holder)
		if holder and tileNode then
			t.near(`04 tile {index} paints at scale {scale}`, t.as(tileNode, "GuiBase2d").AbsoluteSize.X, 32 * scale, 1)
			lefts[index] = holder.AbsolutePosition.X
		end
	end
	if lefts[1] and lefts[2] and lefts[3] then
		t.note("04 slot left edges", lefts)
		t.near("04 the scaled tiles keep evenly spaced slots", lefts[3] - lefts[2], lefts[2] - lefts[1], 1)
	end
	local fadeSize: Vector2? = nil
	for index = 1, 5 do
		local fade = t.maybe(node(`Fade{index}`), "GuiBase2d")
		if fade then
			local fadeRest = fadeSize or fade.AbsoluteSize
			fadeSize = fadeRest
			t.near(`05 fade {index} keeps the group's width`, fade.AbsoluteSize.X, fadeRest.X, 0.5)
			t.near(`05 fade {index} keeps the group's height`, fade.AbsoluteSize.Y, fadeRest.Y, 0.5)
		end
	end
	local kept, removed, after =
		t.maybe(node("Kept"), "GuiBase2d"), t.maybe(node("Removed"), "GuiBase2d"), t.maybe(node("After"), "GuiBase2d")
	if kept and removed and after then
		local k, rm, a = t.rect(kept), t.rect(removed), t.rect(after)
		local gap = rm.x - k.r
		built.steps.hide()
		t.settle(6)
		t.check(
			"05 the transparent group keeps its space",
			sameRect(t.rect(kept), k),
			{ before = k, after = t.rect(kept) }
		)
		t.near("05 the removed node gives its space back", after.AbsolutePosition.X, a.x - rm.w - gap, 1)
	end
	for _, v in { "start", "center", "end" } do
		for _, h in { "start", "center", "end" } do
			local spot = t.maybe(node(`{h}-{v}`), "GuiBase2d")
			local dot = spot and node("Dot", spot)
			if spot and dot then
				local s, d = t.rect(spot), t.rect(t.as(dot, "GuiBase2d"))
				t.near(`06 {h}-{v} dot x`, d.x - s.x, ALIGN_OFFSET[h], 1)
				t.near(`06 {h}-{v} dot y`, d.y - s.y, ALIGN_OFFSET[v], 1)
			end
		end
	end
	local gapRow = t.maybe(node("Gap"), "GuiBase2d")
	if gapRow then
		local a, b, c =
			t.maybe(node("A", gapRow), "GuiBase2d"),
			t.maybe(node("B", gapRow), "GuiBase2d"),
			t.maybe(node("C", gapRow), "GuiBase2d")
		if a and b and c then
			local ra, rb, rc = t.rect(a), t.rect(b), t.rect(c)
			t.check("07 the gap spaces siblings", rb.x - ra.r > 4, rb.x - ra.r)
			t.near("07 the gaps are equal", rc.x - rb.r, rb.x - ra.r, 0.5)
			t.near("07 the gap does not inset the first sibling", ra.x, t.rect(gapRow).x, 0.5)
		end
	end
	local padded = t.maybe(node("Padding"), "GuiBase2d")
	local inset = padded and node("Inset", padded)
	if padded and inset then
		local p, i = t.rect(padded), t.rect(t.as(inset, "GuiBase2d"))
		t.near("07 the left padding moves the child 32", i.x - p.x, 32, 1)
		t.near("07 the top padding moves the child 8", i.y - p.y, 8, 1)
	end
	local wrap = t.maybe(node("Wrap"), "GuiBase2d")
	if wrap then
		local one, two, three =
			t.maybe(node("One", wrap), "GuiBase2d"),
			t.maybe(node("Two", wrap), "GuiBase2d"),
			t.maybe(node("Three", wrap), "GuiBase2d")
		if one and two and three then
			t.near("08 wrap keeps One and Two on the first line", two.AbsolutePosition.Y, one.AbsolutePosition.Y, 0.5)
			t.check("08 wrap moves Three to a second line", three.AbsolutePosition.Y > one.AbsolutePosition.Y + 10, {
				one.AbsolutePosition.Y,
				three.AbsolutePosition.Y,
			})
			t.inside("08 wrapped children stay inside 180 px", t.rect(three), t.rect(wrap), 0.5)
		end
	end
	local noWrap = t.maybe(node("NoWrap"), "GuiBase2d")
	if noWrap then
		local one, three = t.maybe(node("One", noWrap), "GuiBase2d"), t.maybe(node("Three", noWrap), "GuiObject")
		local outer = noWrap:FindFirstAncestorWhichIsA("ScrollingFrame")
		if outer then
			local offset = noWrap.AbsolutePosition.Y - outer.AbsolutePosition.Y + outer.CanvasPosition.Y - 100
			outer.CanvasPosition = Vector2.new(outer.CanvasPosition.X, math.max(0, offset))
			t.settle(6)
		end
		if one and three then
			local w = windowRect(t.as(noWrap, "GuiObject"))
			t.near("08 no wrap keeps one line", three.AbsolutePosition.Y, one.AbsolutePosition.Y, 0.5)
			t.check("08 no wrap overruns 180 px", t.rect(three).r > w.r + 1, { t.rect(three).r, w.r })
			local seen = t.clipped(three)
			t.check("08 the scroller clips at its edge", seen ~= nil and seen.r <= w.r + 0.5, seen)
		end
	end
	local styled = t.maybe(node("Styled"), "GuiBase2d")
	if styled then
		t.near("09 the plate is 120 wide", styled.AbsoluteSize.X, 120, 0.5)
		t.near("09 the plate is 56 tall", styled.AbsoluteSize.Y, 56, 0.5)
		local corner = styled:FindFirstChildWhichIsA("UICorner")
		local stroke = styled:FindFirstChildWhichIsA("UIStroke")
		local radii = corner
			and {
				corner.TopLeftRadius.Offset,
				corner.TopRightRadius.Offset,
				corner.BottomLeftRadius.Offset,
				corner.BottomRightRadius.Offset,
			}
		t.check(
			"09 the plate rounds its top-left and bottom-right corners by 16 and keeps the other two square",
			radii ~= nil and radii[1] == 16 and radii[2] == 0 and radii[3] == 0 and radii[4] == 16,
			radii
		)
		t.check("09 the plate has a 2 px stroke", stroke ~= nil and stroke.Thickness == 2)
		t.check("09 the plate has a shadow", styled:FindFirstChild("Shadow") ~= nil)
		t.note("09 CornerRadius beside the per-corner radii", corner and tostring(corner.CornerRadius))
	end
	t.cleanup()
	local stageTwo = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Fixtures" {
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(600, 400),
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12) },
			UI.HStack {
				Name = "FixedRow",
				LayoutOrder = 1,
				width = 100,
				height = 24,
				Host.Frame { Name = "Wide", Size = UDim2.fromOffset(160, 24), BorderSizePixel = 0 },
			},
			UI.ZStack {
				Name = "HugZ",
				LayoutOrder = 2,
				alignH = "end" :: "end",
				alignV = "end" :: "end",
				Host.Frame { Name = "Dot", Size = UDim2.fromOffset(16, 16), BorderSizePixel = 0 },
			},
			Host.CanvasGroup {
				Name = "Faded",
				LayoutOrder = 3,
				GroupTransparency = 1,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(200, 50),
				UI.Button { Name = "FadedButton", label = "Faded" },
			},
			Host.CanvasGroup {
				Name = "Hidden",
				LayoutOrder = 4,
				Visible = false,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(200, 50),
				UI.Button { Name = "HiddenButton", label = "Hidden" },
			},
		}
	end, { size = Vector2.new(1280, 720), frames = 12 })
	local fixed, wide =
		t.maybe(t.find(stageTwo, "FixedRow"), "GuiBase2d"), t.maybe(t.find(stageTwo, "Wide"), "GuiBase2d")
	if fixed and wide then
		t.near("02 a fixed axis keeps 100 px", fixed.AbsoluteSize.X, 100, 0.5)
		t.check("02 a fixed axis lets its child overflow", t.rect(wide).r > t.rect(fixed).r + 50, {
			row = t.rect(fixed).r,
			child = t.rect(wide).r,
		})
	else
		t.check("02 the fixed row fixture mounts", false)
	end
	local hug = t.maybe(t.find(stageTwo, "HugZ"), "GuiBase2d")
	local dot = hug and t.find(hug, "Dot")
	if hug and dot then
		t.check("06 a hugging parent has no spare room", sameRect(t.rect(hug), t.rect(t.as(dot, "GuiBase2d"))), {
			parent = t.rect(hug),
			dot = t.rect(t.as(dot, "GuiBase2d")),
		})
	else
		t.check("06 the hugging fixture mounts", false)
	end
	local faded, hidden =
		t.maybe(t.find(stageTwo, "FadedButton"), "GuiObject"), t.maybe(t.find(stageTwo, "HiddenButton"), "GuiObject")
	if faded then
		GuiService.SelectedObject = faded
		t.settle(2)
		t.check("05 a fully faded group still takes the selection", GuiService.SelectedObject == faded, selectedName())
	end
	if hidden then
		GuiService.SelectedObject = hidden
		t.settle(2)
		t.check("05 a hidden group never takes the selection", GuiService.SelectedObject ~= hidden, selectedName())
	end
	GuiService.SelectedObject = nil
end)

return { cases = cases }
