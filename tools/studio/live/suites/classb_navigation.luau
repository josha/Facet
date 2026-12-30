--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Segments = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_navigation_segments)
local Pages = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_navigation_pages)
local Tabs = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_navigation_tabs)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = Kit.joined({ Segments.cases, Pages.cases, Tabs.cases })

local add = Kit.add(cases)

local interactive = Kit.interactive(cases)

add("icon-inside-content-box", {}, function(t)
	for _, entry in t.themes do
		for
			_,
			case: {
			key: string,
			size: typeof(UDim2.fromOffset(52, 44))
				| typeof(UDim2.fromOffset(220, 60))
				| typeof(UDim2.fromOffset(20, 20)),
			label: string?,
		}
		in
			{
				{ key = "tight", size = UDim2.fromOffset(52, 44), label = "Go" },
				{ key = "room", size = UDim2.fromOffset(220, 60), label = "Continue" },
				{ key = "icon-only", size = UDim2.fromOffset(20, 20) },
			} :: {
				{
					key: string,
					size: typeof(UDim2.fromOffset(52, 44))
						| typeof(UDim2.fromOffset(220, 60))
						| typeof(UDim2.fromOffset(20, 20)),
					label: string?,
				}
			}
		do
			local where = `{entry.name} {case.key}`
			local stage = t.mount(function(UI: FacetControls)
				return UI.Button "Back" {
					icon = "chevron.leading",
					label = case.label,
					Size = case.size,
					AutomaticSize = Enum.AutomaticSize.None,
				}
			end, { size = Vector2.new(400, 200), theme = entry.package, frames = 8 })
			local button = t.get(stage, "Back", "TextButton")
			local icon = t.maybe(t.find(button, "LeadingIcon"), "ImageLabel")
			if icon then
				local ib = t.rect(icon)
				t.check(where .. " the picture is never zero", ib.w >= 1 and ib.h >= 1, { ib.w, ib.h })
				if case.key == "icon-only" then
					t.note(where .. " icon in a 20 px button", { ib.x, ib.y, ib.w, ib.h })
				else
					local pad = t.maybe(button:FindFirstChildWhichIsA("UIPadding"), "UIPadding")
					local box = t.rect(button)
					local left = if pad then pad:GetStyled("PaddingLeft").Offset else 0
					local right = if pad then pad:GetStyled("PaddingRight").Offset else 0
					local top = if pad then pad:GetStyled("PaddingTop").Offset else 0
					local bottom = if pad then pad:GetStyled("PaddingBottom").Offset else 0
					t.inside(where .. " the picture stays inside the button's content box", icon, {
						x = box.x + left,
						y = box.y + top,
						w = box.w - left - right,
						h = box.h - top - bottom,
						r = box.r - right,
						b = box.b - bottom,
					}, 0.5)
				end
				if case.key == "room" then
					local metric = entry.package.metrics.controls
					local regular = metric and metric.regular
					local rung = if regular then regular.iconSize else nil
					t.note(where .. " icon", { ib.w, ib.h, rung })
					if rung then
						t.near(where .. " a button with room draws the rung untouched", ib.w, rung, 0.5)
					end
				end
			else
				t.check(where .. " the icon mounts", false)
			end
			t.cleanup()
		end
	end
end)

interactive("path-clipped-in-scroll", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local rows: { Frame } = {}
		for index = 1, 6 do
			table.insert(
				rows,
				UI.HStack("Row" .. index)({
					Size = UDim2.new(1, 0, 0, 60),
					UI.ProgressView "Ring" {
						presentation = "circular" :: "circular",
						value = Compose.cell(0.75),
						diameter = 56,
						thickness = 8,
					},
				})
			)
		end
		return UI.ScrollView "List" {
			Size = UDim2.fromOffset(300, 150),
			gap = 0,
			table.unpack(rows),
		}
	end, { size = Vector2.new(600, 400), frames = 15 })
	value.list = t.find(stage, "List")
	local function report(label: string)
		local shown = {}
		for index = 1, 6 do
			local ring = t.maybe(t.find(assert(t.find(assert(value.list), "Row" .. index)), "RingFill"), "Path2D")
			local seen = ring and t.clipped(t.as(ring.Parent, "Frame"))
			shown[index] = if seen == nil
				then "none"
				elseif seen.h >= t.as(assert(ring).Parent, "Frame").AbsoluteSize.Y - 0.5 then "whole"
				else "part"
		end
		t.note(label, shown)
		return shown
	end
	local shown = report("at rest")
	t.check("rows 1 and 2 are whole in the viewport", shown[1] == "whole" and shown[2] == "whole", shown)
	t.check("row 3 crosses the viewport edge", shown[3] == "part", shown)
	t.check("rows 4 to 6 are outside the viewport", shown[4] == "none" and shown[6] == "none", shown)
	t.check("the viewport clips its descendants", t.as(value.list, "ScrollingFrame"):IsA("ScrollingFrame"))
	return value
end, {
	scrolled = function(t, value)
		t.as(value.list, "ScrollingFrame").CanvasPosition = Vector2.new(0, 120)
		t.settle(4)
		local shown = {}
		for index = 1, 6 do
			local ring = t.maybe(t.find(assert(t.find(value.list, "Row" .. index)), "RingFill"), "Path2D")
			local seen = ring and t.clipped(t.as(ring.Parent, "Frame"))
			shown[index] = if seen == nil
				then "none"
				elseif seen.h >= t.as(assert(ring).Parent, "Frame").AbsoluteSize.Y - 0.5 then "whole"
				else "part"
		end
		t.note("after scroll", shown)
		t.check("after a scroll rows 1 and 2 leave the viewport", shown[1] == "none" and shown[2] == "none", shown)
		t.check("after a scroll rows 3 and 4 are whole", shown[3] == "whole" and shown[4] == "whole", shown)
	end,
})

add("pageview-fractional-window-keeps-keyboard-routes", {}, function(t)
	local buttons: { GuiObject } = {}
	local selected: (() -> string)? = nil
	local stage = t.mount(function(UI: FacetControls, _: RobloxHost, Compose: ComposeModule)
		local selection = Compose.cell("one")
		selected = function(): string
			return selection:peek()
		end
		local pages: { Tab } = {}
		for index, id in { "one", "two", "three" } do
			local button = UI.Button(id)({ label = id })
			buttons[index] = button
			pages[index] = { id = id, content = button }
		end
		return UI.PageView {
			selection = selection,
			pages = pages,
			Size = UDim2.fromScale(0.8, 1),
		}
	end, { size = Vector2.new(389, 360) })
	local pages = assert(stage:FindFirstChild("Pages", true)) :: ScrollingFrame
	local live = (require :: (ModuleScript) -> { press: ({ string }, number?) -> string })(
		game:GetService("ReplicatedStorage").FacetLive :: ModuleScript
	)
	GuiService.SelectedObject = buttons[1]
	for index, id in { "two", "three", "two", "one" } do
		live.press({ if index <= 2 then "Right" else "Left" })
		t.settle(30)
		local expected = if id == "one" then 1 elseif id == "two" then 2 else 3
		t.check(`fractional page {index} updates the model`, assert(selected)() == id)
		t.check(`fractional page {index} retains native selection`, GuiService.SelectedObject == buttons[expected])
		if id == "three" then
			t.near(
				"the last fractional page reaches the native canvas end",
				pages.CanvasPosition.X,
				pages.AbsoluteCanvasSize.X - pages.AbsoluteWindowSize.X,
				0.5
			)
		end
	end
	t.cleanup()
end)

return cases
