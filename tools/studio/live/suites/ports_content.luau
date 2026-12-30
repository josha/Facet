--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Lifts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_lifts)
local Pagination = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_pagination)
local Steps = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_steps)
local Cards = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_cards)
local Menus = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_menus)
local Recipes = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_recipes)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local centre = Lifts.centre
local screenPoint = Lifts.screenPoint
local cases: { Case } =
	Kit.joined({ Lifts.cases, Pagination.cases, Steps.cases, Cards.cases, Menus.cases, Recipes.cases })

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

interactive(
	"badge-seal-sits-on-the-corner",
	{},
	"afterInbox: click the point noted as 'Inbox seal point'; afterAlerts: click the point noted as 'Alerts seal point'",
	function(t)
		local presses: { [string]: number } = { Inbox = 0, Alerts = 0 }
		local connections: { RBXScriptConnection } = {}
		local value = { presses = presses, connections = connections }
		local stage = t.openScenario("status_family", { size = Vector2.new(1280, 720) })
		local scroller: ScrollingFrame? = nil
		for _, node in stage:GetDescendants() do
			if node.Name == "Content" and node:IsA("ScrollingFrame") and t.find(node, "Inbox+badge") then
				scroller = node
				break
			end
		end
		local anchor = scroller and t.find(scroller, "Inbox+badge")
		t.check("the badge hosts are found", scroller ~= nil and anchor ~= nil)
		if not (scroller and anchor) then
			return value
		end
		local top = t.as(anchor, "Frame").AbsolutePosition.Y
			- scroller.AbsolutePosition.Y
			+ scroller.CanvasPosition.Y
			- 120
		scroller.CanvasPosition = Vector2.new(0, math.max(0, top))
		t.settle(10)
		for _, name in { "Inbox", "Alerts", "Friend" } do
			local wrapper = t.maybe(t.find(scroller, name .. "+badge"), "Frame")
			local host = wrapper and wrapper:FindFirstChild(name)
			local folder = wrapper and wrapper:FindFirstChild("Seal")
			local cornerFrame = folder and folder:FindFirstChild("Corner")
			local seal = cornerFrame and t.find(cornerFrame, if name == "Alerts" then "CornerDot" else "CornerBadge")
			t.check(`{name} host and seal found`, host ~= nil and seal ~= nil)
			if host and seal and cornerFrame then
				local h, s = t.rect(t.as(host, "GuiObject")), t.rect(t.as(seal, "GuiObject"))
				local c = centre(s)
				t.near(`{name} seal is centred on the host's right edge`, c.X, h.r, 1.5)
				t.near(`{name} seal is centred on the host's top edge`, c.Y, h.y, 1.5)
				t.check(
					`{name} seal draws above its host`,
					t.as(cornerFrame, "GuiObject").ZIndex > t.as(host, "GuiObject").ZIndex
						and t.as(seal, "GuiObject").ZIndex > t.as(host, "GuiObject").ZIndex,
					{
						corner = t.as(cornerFrame, "Frame").ZIndex,
						seal = t.as(seal, "TextLabel").ZIndex,
						host = t.as(host, "TextButton").ZIndex,
					}
				)
				t.near(`{name} wrapper keeps the host's width`, assert(wrapper).AbsoluteSize.X, h.w, 0.5)
				t.near(`{name} wrapper keeps the host's height`, assert(wrapper).AbsoluteSize.Y, h.h, 0.5)
				local sinks = 0
				for _, part in cornerFrame:GetDescendants() do
					if part:IsA("GuiButton") or (part:IsA("GuiObject") and (part.Active or part.Selectable)) then
						sinks += 1
					end
				end
				t.check(`{name} seal takes no input`, sinks == 0, sinks)
				if name ~= "Friend" then
					local point = screenPoint(h.r - 3, h.y + 3)
					t.check(
						`{name} press point lies on the seal`,
						h.r - 3 >= s.x and h.r - 3 <= s.r and h.y + 3 >= s.y and h.y + 3 <= s.b,
						{ seal = { s.x, s.y, s.w, s.h } }
					)
					t.note(`{name} seal point`, point)
					local connection: RBXScriptConnection = t.as(host, "TextButton").Activated:Connect(function()
						value.presses[name] = (value.presses[name] or 0) + 1
					end)
					table.insert(value.connections, connection)
				end
			end
		end
		return value
	end,
	{
		afterInbox = function(t, value)
			t.settle(4)
			t.check("a click on the Inbox seal presses Inbox", value.presses.Inbox == 1, value.presses)
		end,
		afterAlerts = function(t, value)
			t.settle(4)
			t.check("a click on the Alerts seal presses Alerts", value.presses.Alerts == 1, value.presses)
			for _, connection in value.connections do
				connection:Disconnect()
			end
			GuiService.SelectedObject = nil
		end,
	}
)

add("recipe-dividers-start-at-the-text", {}, function(t)
	local stage = t.openScenario("recipes_common", { size = Vector2.new(390, 844), frames = 30 })
	local card = t.maybe(t.find(stage, "Dividers"), "Frame")
	t.check("the divider card mounts", card ~= nil)
	if not card then
		return
	end
	local scroller = card:FindFirstAncestorWhichIsA("ScrollingFrame")
	if scroller then
		scroller.CanvasPosition = Vector2.new(
			0,
			math.max(0, card.AbsolutePosition.Y - scroller.AbsolutePosition.Y + scroller.CanvasPosition.Y - 40)
		)
		t.settle(10)
	end
	local box = t.rect(card)
	t.check("one bounded card holds every line: at most 360 wide", box.w <= 360.5, box.w)
	t.check("the card is on the 390 px screen", box.x >= -0.5 and box.r <= 390.5, box)
	local function line(name: string)
		local divider = t.find(card, name)
		return divider and t.find(divider, "Line")
	end
	local full, leading, trailing, both, heavy =
		t.maybe(line("DividerFull"), "Frame"),
		t.maybe(line("DividerLeading"), "Frame"),
		t.maybe(line("DividerTrailing"), "Frame"),
		t.maybe(line("DividerBoth"), "Frame"),
		t.maybe(line("DividerHeavy"), "Frame")
	local leadingRow = t.maybe(t.find(card, "DividerLeading"), "Frame")
	local text = leadingRow and t.find(assert(t.find(leadingRow, "Row")), "Title")
	t.check(
		"every line and the leading title are found",
		(full and leading and trailing and both and heavy and text) ~= nil
	)
	if not (full and leading and trailing and both and heavy and text) then
		return
	end
	local f, l, r, b, h = t.rect(full), t.rect(leading), t.rect(trailing), t.rect(both), t.rect(heavy)
	local inset = t.rect(t.as(text, "GuiObject")).x - t.rect(t.get(assert(leadingRow), "Row", "GuiObject")).x
	local function nativeInset(name: string): number
		local row = t.get(assert(t.find(card, name)), "Row", "Frame")
		local title = t.get(row, "Title", "TextLabel")
		return UDim.new(0, math.max(0, title.AbsolutePosition.X - row.AbsolutePosition.X)).Offset
	end
	local leadingInset, trailingInset, bothInset =
		nativeInset("DividerLeading"), nativeInset("DividerTrailing"), nativeInset("DividerBoth")
	t.note("text inset", inset)
	t.note("native text offsets", { leading = leadingInset, trailing = trailingInset, both = bothInset })
	t.check("the inset is the icon and its gap, not zero", inset > 8, inset)
	t.near(
		"a leading inset starts at the native text offset",
		l.x,
		t.rect(t.get(assert(leadingRow), "Row", "Frame")).x + leadingInset,
		0.5
	)
	t.near("a leading inset starts one native icon and gap in", l.x - f.x, leadingInset, 0.5)
	t.near("a leading inset keeps the full trailing end", l.r, f.r, 0.5)
	t.near("a trailing inset keeps the full leading start", r.x, f.x, 0.5)
	t.near("a trailing inset stops one native icon and gap short", r.r, f.r - trailingInset, 0.5)
	t.near("both insets start at their row's native text offset", b.x, f.x + bothInset, 0.5)
	t.near("both insets end at their row's native trailing offset", b.r, f.r - bothInset, 0.5)
	t.check("the full line sits inside the card", f.x >= box.x - 0.5 and f.r <= box.r + 0.5, { f, box })
	t.near("the heavy line is three hairlines", h.h, 3 * f.h, 0.5)
end)

return cases
