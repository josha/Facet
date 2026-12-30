--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Lifts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_lifts)
type Step = typeof(require("@repo/tools/typecheck/aliases").Step)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)

local paginationText = Lifts.paginationText
local settledText = Lifts.settledText
local cases: { Case } = {}

local add = Kit.add(cases)

type PaginationExtra = {
	read pageCount: number?,
	read form: "label"?,
	read direction: "rtl"?,
	read hasNext: boolean?,
	read hasPrevious: boolean?,
}

add("pagination-arrows-hold-still", {}, function(t)
	local specs: { { name: string, extra: PaginationExtra, from: number, to: number } } = {
		{ name = "KnownLtr", extra = { pageCount = 12, form = "label" }, from = 9, to = 10 },
		{ name = "KnownRtl", extra = { pageCount = 12, form = "label", direction = "rtl" }, from = 9, to = 10 },
		{ name = "UnknownLtr", extra = { hasNext = true, hasPrevious = true }, from = 9, to = 10 },
		{
			name = "UnknownRtl",
			extra = { hasNext = true, hasPrevious = true, direction = "rtl" },
			from = 99,
			to = 100,
		},
	}
	local pages: { [string]: NumberCell } = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local children: { Child } = {
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
		}
		for index, entry in specs do
			local initialPage: number = entry.from
			local page = Compose.cell(initialPage)
			pages[entry.name] = page
			local extra = entry.extra
			table.insert(
				children,
				UI.Pagination {
					Name = entry.name,
					LayoutOrder = index,
					page = page,
					pageCount = extra.pageCount,
					form = extra.form,
					direction = extra.direction,
					hasNext = extra.hasNext,
					hasPrevious = extra.hasPrevious,
					onChange = function(nextPage: number)
						page:set(nextPage)
					end,
				}
			)
		end
		return Host.Frame {
			Name = "Column",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(600, 400),
			table.unpack(children),
		}
	end, { size = Vector2.new(1280, 720), frames = 12 })
	for _, entry in specs do
		local root = t.find(stage, entry.name)
		t.check(`{entry.name} mounts`, root ~= nil)
		if root then
			settledText(t, root)
			local row = t.maybe(root:FindFirstChild("Row"), "ScrollingFrame")
			local nextArrow, previousArrow = row and row:FindFirstChild("Next"), row and row:FindFirstChild("Previous")
			t.check(`{entry.name} has Next and Previous`, nextArrow ~= nil and previousArrow ~= nil)
			if nextArrow and previousArrow then
				local beforeText = paginationText(root)
				local a, b =
					t.as(nextArrow, "TextButton").AbsolutePosition.X,
					t.as(previousArrow, "TextButton").AbsolutePosition.X
				pages[entry.name]:set(entry.to)
				local afterText = settledText(t, root)
				t.note(`{entry.name} label`, { beforeText, afterText })
				t.near(
					`{entry.name} Next holds still from {entry.from} to {entry.to}`,
					t.as(nextArrow, "TextButton").AbsolutePosition.X,
					a,
					0.5
				)
				t.near(
					`{entry.name} Previous holds still from {entry.from} to {entry.to}`,
					t.as(previousArrow, "TextButton").AbsolutePosition.X,
					b,
					0.5
				)
				local label = t.maybe(assert(assert(row):FindFirstChild("Label")), "TextLabel")
				if label then
					t.check(`{entry.name} label text fits its reservation`, label.TextFits == true, {
						label.ContentText,
						label.TextBounds,
						label.AbsoluteSize,
					})
				end
			end
		end
	end
end)

local STEP_IDS = { "cart", "ship", "pay", "review" }

local function stepCells(t: LiveTest, indicator: Instance): { [string]: GuiObject? }
	local out: { [string]: GuiObject? } = {}
	for _, id in STEP_IDS do
		out[id] = t.maybe(t.find(indicator, "Step-" .. id), "GuiObject")
	end
	return out
end

local function underlineCheck(t: LiveTest, where: string, indicator: Instance, id: string)
	local cells = stepCells(t, indicator)
	local cell, line, strip =
		cells[id], t.maybe(t.find(indicator, "Underline"), "Frame"), t.maybe(t.find(indicator, "Strip"), "Frame")
	t.check(`{where} {id} cell and underline found`, cell ~= nil and line ~= nil and strip ~= nil)
	if not (cell and line and strip) then
		return
	end
	local c, u, s = t.rect(cell), t.rect(line), t.rect(strip)
	t.check(`{where} the underline shows`, line.Visible == true)
	t.near(`{where} the underline starts under {id}`, u.x, c.x, 1)
	t.near(`{where} the underline spans {id}`, u.w, c.w, 1)
	t.near(`{where} the underline sits on the strip's bottom line under {id}`, u.b, s.b, 1)
	t.check(
		`{where} the underline sits in the band under {id}'s column`,
		u.x >= c.x - 1 and u.r <= c.r + 1 and u.y >= c.b - 0.5 and u.b <= s.b + 1,
		{
			underline = { u.x, u.y, u.w, u.h },
			cell = { c.x, c.y, c.w, c.h },
			strip = { s.x, s.y, s.w, s.h },
		}
	)
end

add("steps-underline-follows-and-springs", {}, function(t)
	local stage, built = t.openScenario("steps", { size = Vector2.new(1280, 720), motionLevel = "normal" })
	local indicator = t.find(stage, "Checkout")
	t.check("the Checkout indicator mounts", indicator ~= nil)
	if not indicator then
		return
	end
	t.check(
		"Checkout shows the row at 1280 px",
		indicator:GetAttribute("FacetForm") == "row",
		indicator:GetAttribute("FacetForm")
	)
	local cells = stepCells(t, indicator)
	local first = cells.cart and t.rect(cells.cart)
	for _, id in STEP_IDS do
		local cell = cells[id]
		t.check(`{id} cell found`, cell ~= nil)
		if cell and first then
			local r = t.rect(cell)
			t.near(`{id} shares the row's top edge`, r.y, first.y, 0.5)
			t.near(`{id} shares the row's height`, r.h, first.h, 0.5)
		end
	end
	local spring = assert(t.themes[1].package.metrics.motion.springs).control
	local function settledUnderline(where: string, id: string)
		local line, cell = t.maybe(t.find(indicator, "Underline"), "Frame"), cells[id]
		local started, calm, frames = os.clock(), 0, 0
		local limit = spring.period * 8 * math.max(spring.damping, 1 / spring.damping)
		repeat
			t.settle(1)
			frames += 1
			local aligned = line ~= nil
				and cell ~= nil
				and math.abs(line.AbsolutePosition.X - cell.AbsolutePosition.X) <= 0.5
				and math.abs(line.AbsoluteSize.X - cell.AbsoluteSize.X) <= 0.5
			calm = if aligned then calm + 1 else 0
		until calm >= 4 or os.clock() - started >= limit
		t.note(
			`{where} {id} underline settlement`,
			{ seconds = os.clock() - started, frames = frames, spring = spring }
		)
		t.check(`{where} {id} underline reaches its native target within the theme spring deadline`, calm >= 4)
	end
	for _, id in STEP_IDS do
		built.steps.select(id)
		settledUnderline("motion on", id)
		underlineCheck(t, "motion on", indicator, id)
	end
	local line = t.maybe(t.find(indicator, "Underline"), "Frame")
	if GuiService.ReducedMotionEnabled then
		t.note("not checked", "the spring: GuiService.ReducedMotionEnabled is on in this session")
	elseif line and cells.cart and cells.review then
		local start, finish = line.AbsolutePosition.X, cells.cart.AbsolutePosition.X
		built.steps.select("cart")
		local between = {}
		for _ = 1, 40 do
			t.settle(1)
			local x = line.AbsolutePosition.X
			if math.abs(x - start) > 1 and math.abs(x - finish) > 1 then
				between[math.floor(x + 0.5)] = true
			end
		end
		local count = 0
		for _ in between do
			count += 1
		end
		t.note("underline positions between review and cart", count)
		t.check("the underline passes through several positions on its way to Cart", count >= 3, count)
		settledUnderline("after the spring", "cart")
		underlineCheck(t, "after the spring", indicator, "cart")
	end
	t.cleanup()
	local reducedStage, reducedBuilt = t.openScenario("steps", { size = Vector2.new(1280, 720) })
	local reduced = t.find(reducedStage, "Checkout")
	local reducedLine = reduced and t.find(reduced, "Underline")
	local reducedCells = reduced and stepCells(t, reduced)
	t.check("the reduced-motion copy mounts", reducedLine ~= nil and reducedCells ~= nil)
	if reducedLine and reducedCells and reducedCells.pay then
		reducedBuilt.steps.select("pay")
		t.settle(3)
		local reducedPay = reducedCells.pay :: GuiObject
		t.near(
			"under reduced motion the underline lands under Payment at once",
			t.as(reducedLine, "Frame").AbsolutePosition.X,
			reducedPay.AbsolutePosition.X,
			1
		)
		t.near(
			"under reduced motion the underline takes Payment's width at once",
			t.as(reducedLine, "Frame").AbsoluteSize.X,
			reducedPay.AbsoluteSize.X,
			1
		)
		reducedBuilt.steps.refuse()
		local x = t.as(reducedLine, "Frame").AbsolutePosition.X
		reducedBuilt.steps.select("cart")
		t.settle(6)
		t.near(
			"a refused selection leaves the underline where it was",
			t.as(reducedLine, "Frame").AbsolutePosition.X,
			x,
			0.5
		)
	end
end)

add("steps-number-marker-is-a-circle", {}, function(t)
	local stage = t.openScenario("steps", { size = Vector2.new(1280, 720) })
	local indicator = t.find(stage, "Checkout")
	t.check("the Checkout indicator mounts", indicator ~= nil)
	if not indicator then
		return
	end
	t.note("preferred text size", t.environment.preferredTextSize)
	if t.environment.preferredTextSize ~= "Enum.PreferredTextSize.Largest" then
		t.note(
			"not checked",
			"the largest preferred text size: scripts cannot set it; this run checks the circle at the current size"
		)
	end
	local circles = 0
	for _, id in STEP_IDS do
		local cell = t.find(indicator, "Step-" .. id)
		local cue = cell and t.find(cell, "Cue")
		t.check(`{id} marker found`, cue ~= nil)
		if cue then
			local side = t.as(cue, "Frame").AbsoluteSize
			t.note(`{id} marker size`, side)
			t.near(`{id} marker is square`, side.X, side.Y, 0.5)
			local circle = t.maybe(cue:FindFirstChild("Circle"), "Frame")
			local number = circle and circle:FindFirstChild("Number")
			if circle and circle.Visible and number then
				circles += 1
				t.near(`{id} circle is round`, circle.AbsoluteSize.X, circle.AbsoluteSize.Y, 0.5)
				local bounds = t.as(number, "TextLabel").TextBounds
				t.note(`{id} cue declared`, {
					size = tostring(t.as(cue, "Frame").Size),
					textSize = t.as(number, "TextLabel").TextSize,
					styled = number:GetStyled("TextSize"),
					bounds = bounds,
					circle = circle.AbsoluteSize,
					parent = cue.Parent and t.as(cue.Parent, "GuiObject").AbsoluteSize,
				})
				t.check(`{id} circle holds its number with room`, side.X >= math.max(bounds.X, bounds.Y) + 7.5, {
					side = side,
					bounds = bounds,
				})
			end
		end
	end
	t.check("at least one numbered circle shows", circles >= 1, circles)
end)

local function checkoutSteps(): { Step }
	return {
		{ id = "cart", label = "Cart", state = "complete", navigable = true },
		{ id = "ship", label = "Shipping", description = "Address and speed", navigable = true },
		{ id = "pay", label = "Payment", description = "Card declined", state = "error", navigable = true },
		{ id = "review", label = "Review" },
	}
end

add("steps-form-fits-the-offer", {}, function(t)
	for _, entry in
		{ { size = Vector2.new(1280, 720), form = "row" }, { size = Vector2.new(390, 844), form = "summary" } }
	do
		local where = `{entry.size.X}x{entry.size.Y}`
		local stage = t.openScenario("steps", { size = entry.size })
		local checkout, compact = t.find(stage, "Checkout"), t.find(stage, "Compact")
		t.check(`{where} Checkout and Compact mount`, checkout ~= nil and compact ~= nil)
		if checkout and compact then
			local form = checkout:GetAttribute("FacetForm")
			t.note(`{where} Checkout form`, form)
			if entry.form == "row" then
				t.check(`{where} Checkout shows the row`, form == "row", form)
			end
			local strip, summary =
				t.maybe(t.find(checkout, "Strip"), "Frame"), t.maybe(t.find(checkout, "SummaryRow"), "Frame")
			if form == "row" then
				t.check(
					`{where} the row shows and the summary hides`,
					strip and strip.Visible and summary and not summary.Visible
				)
				for _, id in STEP_IDS do
					local cell = t.find(checkout, "Step-" .. id)
					local label = cell and t.find(cell, "Label")
					t.check(
						`{where} the row shows {id}'s label whole`,
						label ~= nil and t.as(label, "TextLabel").TextFits == true,
						label
							and {
								t.as(label, "TextLabel").ContentText,
								t.as(label, "TextLabel").TextBounds,
								t.as(label, "TextLabel").AbsoluteSize,
							}
					)
				end
			else
				t.check(
					`{where} the summary shows and the row hides`,
					strip and not strip.Visible and summary and summary.Visible
				)
			end
			t.note(`{where} Narrow copy form`, compact:GetAttribute("FacetForm"))
			if entry.form == "summary" then
				t.check("the Narrow copy shows the summary", compact:GetAttribute("FacetForm") == "summary")
				local menu = t.find(compact, "ShowSteps")
				t.check("the Narrow copy shows its Steps menu", menu ~= nil and t.visible(menu))
			end
			local section = t.as(checkout.Parent, "Frame")
			local forms = { checkout:GetAttribute("FacetForm"), compact:GetAttribute("FacetForm") }
			section.AutomaticSize = Enum.AutomaticSize.XY
			t.settle(12)
			t.check(
				`{where} a hugging section shows the same Checkout form`,
				checkout:GetAttribute("FacetForm") == forms[1],
				{
					forms[1],
					checkout:GetAttribute("FacetForm"),
				}
			)
			t.check(
				`{where} a hugging section shows the same Narrow form`,
				compact:GetAttribute("FacetForm") == forms[2],
				{
					forms[2],
					compact:GetAttribute("FacetForm"),
				}
			)
		end
		t.cleanup()
	end
	local width: NumberCell, probe: NumberCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		width = Compose.cell(900)
		probe = Compose.cell(900)
		local current = Compose.cell("ship")
		local children: { Child } = {
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
		}
		for index, kind in { "Fill", "Hug" } :: { "Fill" | "Hug" } do
			table.insert(
				children,
				Host.Frame {
					Name = kind .. "Holder",
					LayoutOrder = index,
					BackgroundTransparency = 1,
					Size = function(use: Use)
						return UDim2.fromOffset(use(width), if kind == "Fill" then 120 else 0)
					end,
					AutomaticSize = if kind == "Fill" then Enum.AutomaticSize.None else Enum.AutomaticSize.XY,
					UI.StepIndicator {
						Name = kind :: "Fill" | "Hug",
						steps = checkoutSteps(),
						current = current,
						onSelect = function(id: string)
							current:set(id)
						end,
					},
				}
			)
		end
		table.insert(
			children,
			Host.Frame {
				Name = "SizedHolder",
				LayoutOrder = 3,
				BackgroundTransparency = 1,
				Size = function(use: Use)
					return UDim2.fromOffset(use(width), 120)
				end,
				UI.StepIndicator {
					Name = "Sized",
					sizing = "hug" :: "hug",
					steps = checkoutSteps(),
					current = current,
					onSelect = function(id: string)
						current:set(id)
					end,
				},
			}
		)
		table.insert(
			children,
			Host.Frame {
				Name = "ProbeHolder",
				LayoutOrder = 4,
				BackgroundTransparency = 1,
				Size = function(use: Use)
					return UDim2.fromOffset(use(probe), 120)
				end,
				UI.StepIndicator {
					Name = "Probe",
					steps = checkoutSteps(),
					current = current,
					onSelect = function(id: string)
						current:set(id)
					end,
				},
			}
		)
		return Host.Frame {
			Name = "Column",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1000, 700),
			table.unpack(children),
		}
	end, { size = Vector2.new(1280, 720), frames = 12 })
	local fill, hug, sized, probed =
		t.find(stage, "Fill"), t.maybe(t.find(stage, "Hug"), "Frame"), t.find(stage, "Sized"), t.find(stage, "Probe")
	t.check("the fixture indicators mount", fill ~= nil and hug ~= nil and sized ~= nil and probed ~= nil)
	if not (fill and hug and sized and probed) then
		return
	end
	local seen: { string } = {}
	for _, w in { 900, 250, 900 } do
		width:set(w)
		t.settle(12)
		local settled = t.as(hug.Parent, "Frame").AbsoluteSize.X
		probe:set(settled)
		t.settle(12)
		t.note(`{w} px forms`, {
			fill = fill:GetAttribute("FacetForm"),
			hug = hug:GetAttribute("FacetForm"),
			hugWidth = settled,
		})
		t.check(
			`{w} px: a hugging parent shows the form a filling one shows at the hug's settled width`,
			probed:GetAttribute("FacetForm") == hug:GetAttribute("FacetForm"),
			{ probe = probed:GetAttribute("FacetForm"), hug = hug:GetAttribute("FacetForm"), width = settled }
		)
		local form = sized:GetAttribute("FacetForm")
		assert(type(form) == "string")
		table.insert(seen, form)
	end
	t.check(
		"hug sizing narrows to the summary and widens back to the row",
		seen[1] == "row" and seen[2] == "summary" and seen[3] == "row",
		seen
	)
end)

return { cases = cases }
