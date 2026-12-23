--!strict
type TextProps = typeof(require("@repo/tools/typecheck/aliases").TextProps)
type TextSizeInput = index<TextProps, "textSize">
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ThemeCell = typeof(require("@repo/tools/typecheck/aliases").ThemeCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type Typography = typeof(require("@repo/tools/typecheck/aliases").TypographyPatch)
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveEnvironment = typeof(require("@repo/tools/typecheck/live").MountEnvironment)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Built = (() -> unknown) | { screen: () -> unknown }
local GuiService = game:GetService("GuiService")

local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run })
end

local function interactive<V>(
	id: string,
	contracts: { string },
	plan: string,
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () }
)
	table.insert(cases, { id = id, contracts = contracts, plan = plan, setup = setup, steps = steps })
end

local function selectedName(): string
	local selected = GuiService.SelectedObject
	return if selected then selected.Name else "nil"
end

local function grown(t: LiveTest, base: LiveTheme, offset: number): LiveTheme
	if offset == 0 then
		return base
	end
	local typography: { [string]: Typography } = {}
	for _, role in t.Facet.themes.TYPE_ROLES do
		local entry = base.metrics.typography[role]
		if entry then
			typography[role] = { size = entry.size + offset, font = entry.font, lineHeight = entry.lineHeight }
		end
	end
	local definition: ThemeDefinition = {
		base = base,
		identity = { id = `{base.identity.id}-plus-{offset}` },
		metrics = { typography = typography },
	}
	local package, report = t.Facet.themes.define(definition)
	return assert(package, report.errors[1] and report.errors[1].message)
end

local function overlap(a: LiveRect, b: LiveRect): boolean
	local w = math.min(a.r, b.r) - math.max(a.x, b.x)
	local h = math.min(a.b, b.b) - math.max(a.y, b.y)
	return w > 0.5 and h > 0.5
end

local ELLIPSIS = "\u{2026}"
local COASTAL = "Coastal circuit reverse night endurance race lap 14"

local function labelHolder(t: LiveTest, text: string, width: number | NumberCell)
	return t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame {
			Name = "Holder",
			BackgroundTransparency = 1,
			Size = function(use: Use)
				local value = if type(width) == "number" then width else use(width)
				return UDim2.fromOffset(value, 40)
			end,
			UI.Text { Name = "Cut", text = text, truncate = "middle" },
		}
	end, { size = Vector2.new(800, 400) })
end

add("label-middle-truncation-real-bounds", {}, function(t)
	local Compose: ComposeModule = t.Facet.Compose
	local width = Compose.cell(60)
	local stage = labelHolder(t, COASTAL, width)
	local label = t.maybe(t.find(stage, "Cut"), "TextLabel")
	t.check("the middle-cut label mounts as a TextLabel", label ~= nil and label:IsA("TextLabel"))
	if not label then
		return
	end
	for _, w in { 60, 120, 200 } do
		width:set(w)
		t.settle(6)
		local text = label.ContentText
		t.note(`{w} px painted`, { text, label.TextBounds, label.AbsoluteSize })
		t.check(`{w} px: the box is the offered width`, math.abs(label.AbsoluteSize.X - w) <= 0.5, label.AbsoluteSize)
		t.check(`{w} px: the painted line fits the width`, label.TextBounds.X <= w + 0.5, label.TextBounds)
		t.check(`{w} px: an ellipsis stands between head and tail`, string.find(text, ELLIPSIS, 1, true) ~= nil, text)
		t.check(`{w} px: the head is kept`, string.sub(text, 1, 1) == "C", text)
		t.check(`{w} px: the tail is kept`, string.sub(text, -2) == "14", text)
		t.check(`{w} px: one line`, label.TextBounds.Y <= label.AbsoluteSize.Y + 0.5 and not label.TextWrapped)
	end
	width:set(400)
	t.settle(6)
	t.check("the whole value paints when it fits", label.ContentText == COASTAL, label.ContentText)
	t.check("the full value exceeds every truncation offer", label.TextBounds.X > 200, label.TextBounds)
	width:set(1)
	t.settle(6)
	t.check("only the ellipsis paints when nothing fits", label.ContentText == ELLIPSIS, label.ContentText)
	width:set(120)
	t.settle(6)
	local narrow = label.ContentText
	local changes = 0
	local connection = label:GetPropertyChangedSignal("Text"):Connect(function()
		changes += 1
	end)
	t.settle(20)
	t.check("nothing is re-measured while the width, text and size stay", changes == 0, changes)
	width:set(240)
	t.settle(6)
	connection:Disconnect()
	t.check("a width change re-measures the cut", changes > 0 and label.ContentText ~= narrow, {
		changes = changes,
		before = narrow,
		after = label.ContentText,
	})
	t.check("the wider cut still fits", label.TextBounds.X <= 240.5, label.TextBounds)
	t.cleanup()
	local back = Compose.cell(60)
	local restore = labelHolder(t, "Coastal circuit", back)
	local short = t.maybe(t.find(restore, "Cut"), "TextLabel")
	t.check(
		"a narrow box cuts the short value",
		short ~= nil and short.ContentText ~= "Coastal circuit",
		short and short.ContentText
	)
	back:set(560)
	t.settle(6)
	t.check(
		"the whole value is restored when the box grows back",
		short ~= nil and short.ContentText == "Coastal circuit",
		short and short.ContentText
	)
	t.cleanup()
	local accented = "Piloté circuit côtier — réservé"
	local multi = labelHolder(t, accented, 90)
	local cut = t.maybe(t.find(multi, "Cut"), "TextLabel")
	t.check(
		"a cut never splits a multi-byte character",
		cut ~= nil and utf8.len(cut.ContentText) ~= nil and string.find(cut.ContentText, ELLIPSIS, 1, true) ~= nil,
		cut and cut.ContentText
	)
	t.check("the accented cut fits 90 px", cut ~= nil and cut.TextBounds.X <= 90.5, cut and cut.TextBounds)
end)

add("label-middle-truncation-follows-a-theme-text-change", {}, function(t)
	local Compose: ComposeModule = t.Facet.Compose
	local base = t.themes[1].package
	local themeCell: ThemeCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, _, env: LiveEnvironment)
		themeCell = env.theme
		return Host.Frame {
			Name = "Holder",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(160, 60),
			UI.Text { Name = "Cut", text = COASTAL, truncate = "middle" },
		}
	end, { size = Vector2.new(800, 400) })
	local label = t.maybe(t.find(stage, "Cut"), "TextLabel")
	t.check("the label mounts", label ~= nil)
	if not label then
		return
	end
	local before = { label.ContentText, label.TextBounds }
	t.check("the base cut fits 160 px", label.TextBounds.X <= 160.5, before)
	themeCell:set(grown(t, base, 14))
	t.settle(10)
	local after = { label.ContentText, label.TextBounds, label:GetStyled("TextSize") }
	t.note("cut before and after the +14 theme", { before = before, after = after })
	t.check("a grown theme text size re-derives the cut", label.ContentText ~= before[1], after)
	t.check("the grown cut still fits 160 px", label.TextBounds.X <= 160.5, after)
	t.check(
		"the grown cut keeps the head and the tail",
		string.sub(label.ContentText, 1, 1) == "C" and string.sub(label.ContentText, -2) == "14",
		after
	)
	themeCell:set(base)
	t.settle(10)
	t.check("the base theme restores the base cut", label.ContentText == before[1], { label.ContentText, before[1] })
	local _ = Compose
end)

local TextService = game:GetService("TextService")
local SPONSOR = "Sponsor a Race"

local function boundsAt(label: TextLabel, size: number, width: number?): Vector2
	local params = Instance.new("GetTextBoundsParams")
	params.Text = label.ContentText
	params.Font = label:GetStyled("FontFace")
	params.Size = size
	params.Width = width or label.AbsoluteSize.X
	local bounds = TextService:GetTextBoundsAsync(params)
	params:Destroy()
	return bounds
end

local function paintedSize(label: TextLabel): number
	local target = label.TextBounds
	local probe = Instance.new("TextLabel")
	probe.Text = label.ContentText
	probe.FontFace = label:GetStyled("FontFace") :: Font
	probe.LineHeight = label:GetStyled("LineHeight") :: number
	probe.TextWrapped = label.TextWrapped
	probe.Size = UDim2.fromOffset(label.AbsoluteSize.X, label.AbsoluteSize.Y)
	probe.TextTransparency = 1
	probe.Parent = label.Parent
	local band = label:FindFirstChildOfClass("UITextSizeConstraint")
	local best, gap = 0, math.huge
	for size = 1, if band then band.MaxTextSize else 100 do
		probe.TextSize = size
		game:GetService("RunService").RenderStepped:Wait()
		local b = probe.TextBounds
		local miss = math.abs(b.X - target.X) + math.abs(b.Y - target.Y)
		if probe.TextFits == label.TextFits and miss < gap then
			best, gap = size, miss
		end
	end
	probe:Destroy()
	assert(gap == 0, "painted bounds must match a native fixed-size label")
	return best
end

local function fitsAt(label: TextLabel, size: number): boolean
	local b = boundsAt(label, size)
	return b.X <= label.AbsoluteSize.X + 0.5 and b.Y <= label.AbsoluteSize.Y + 0.5
end

local function fitBox(t: LiveTest, text: string, w: number, h: number, textSize: TextSizeInput, theme: LiveTheme?)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame {
			Name = "Box",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(w, h),
			UI.Text { Name = "Cta", text = text, textSize = textSize },
		}
	end, { size = Vector2.new(800, 400), theme = theme })
	return t.find(stage, "Cta")
end

add("label-text-size-fit-real-engine", {}, function(t)
	local base = t.themes[1].package
	local body = base.metrics.typography.body.size
	local caption = base.metrics.typography.caption.size
	local title = base.metrics.typography.title.size
	local offset = 14
	local fitWidth, grownWidth, grownBlockedWidth = 0, 0, 0
	t.note("theme role sizes", { body = body, caption = caption, title = title })
	local go = t.maybe(fitBox(t, "Go", 240, 52, "fit"), "TextLabel")
	t.check("a fitting label mounts with TextScaled", go ~= nil and go.TextScaled == true)
	if go then
		local painted = paintedSize(go)
		t.note("Go painted", { painted, go.TextBounds, go.AbsoluteSize, go.TextFits })
		t.near("a label that fits paints the cap (body)", painted, body, 0)
	end
	t.cleanup()
	local blocked = t.maybe(fitBox(t, SPONSOR, 80, 24, "fit"), "TextLabel")
	if blocked then
		local floorBounds = boundsAt(blocked, caption, 0)
		fitWidth = math.floor((floorBounds.X + boundsAt(blocked, body, 0).X) / 2)
		grownWidth = math.floor((boundsAt(blocked, caption + offset, 0).X + boundsAt(blocked, body + offset, 0).X) / 2)
		grownBlockedWidth = math.max(1, math.floor(boundsAt(blocked, caption + offset, 0).X) - 1)
		local band = blocked:FindFirstChildOfClass("UITextSizeConstraint")
		t.check("the caption floor cannot fit the original 80 px box", floorBounds.X > 80, floorBounds)
		t.check("an impossible box preserves the native caption floor", band ~= nil and band.MinTextSize == caption)
		t.check("an impossible box reports its overflow", not blocked.TextFits, blocked.TextBounds)
	end
	t.cleanup()
	local long = t.maybe(fitBox(t, SPONSOR, fitWidth, 24, "fit"), "TextLabel")
	if long then
		local painted = paintedSize(long)
		t.note("Sponsor painted in the feasible band", { painted, long.TextBounds, long.AbsoluteSize, long.TextFits })
		t.check("the size comes down from the cap", painted < body, { painted = painted, cap = body })
		t.check("the painted size fits the reserved box", fitsAt(long, painted) and long.TextFits, long.TextBounds)
		t.check("one size larger would not fit, so it is the largest that fits", not fitsAt(long, painted + 1), painted)
		t.check("the painted size never goes under the caption floor", painted >= caption, painted)
		t.inside("the reserved box holds the painted line", {
			x = long.AbsolutePosition.X,
			y = long.AbsolutePosition.Y,
			w = long.TextBounds.X,
			h = long.TextBounds.Y,
			r = long.AbsolutePosition.X + long.TextBounds.X,
			b = long.AbsolutePosition.Y + long.TextBounds.Y,
		}, long)
	end
	t.cleanup()
	local fitting = t.maybe(fitBox(t, SPONSOR, fitWidth, 24, "fit"), "TextLabel")
	if fitting then
		local painted = paintedSize(fitting)
		t.note(
			"Sponsor in a box between the floor and cap widths",
			{ painted, fitting.TextBounds, fitting.AbsoluteSize, fitting.TextFits }
		)
		t.check(
			"the full caption fits when the box can hold the floor",
			fitting.TextFits and fitsAt(fitting, painted),
			fitting.TextBounds
		)
		t.check(
			"the fitting caption uses the largest allowed size",
			painted == body or not fitsAt(fitting, painted + 1),
			painted
		)
		t.check("the fitting caption stays in the theme band", painted >= caption and painted <= body, painted)
	end
	t.cleanup()
	local floored = t.maybe(fitBox(t, "Sponsorship", 40, 52, { fit = { cap = "title", floor = 12 } }), "TextLabel")
	if floored then
		local painted = paintedSize(floored)
		t.note("floored painted", { painted, floored.TextBounds, floored.AbsoluteSize, floored.TextFits })
		t.note("explicit floor 12 estimated painted size", painted)
		local band = floored:FindFirstChildOfClass("UITextSizeConstraint")
		t.check(
			"the explicit band reaches the engine as 12..title",
			band ~= nil and band.MinTextSize == 12 and band.MaxTextSize == title,
			band and { band.MinTextSize, band.MaxTextSize }
		)
	end
	t.cleanup()
	local capped = t.maybe(fitBox(t, "Go", 240, 52, { fit = { cap = "caption" } }), "TextLabel")
	if capped then
		t.near("a cap named by role paints that role's size", paintedSize(capped), caption, 0)
	end
	t.cleanup()
	local tiny = t.maybe(fitBox(t, "Sponsorship", 20, 52, "fit"), "TextLabel")
	if tiny then
		t.note("default floor estimated painted size", { paintedSize(tiny), tiny.TextBounds, tiny.TextFits })
		local band = tiny:FindFirstChildOfClass("UITextSizeConstraint")
		t.check(
			"the default floor reaches the engine as the caption role",
			band ~= nil and band.MinTextSize == caption,
			band and band.MinTextSize
		)
	end
	t.cleanup()
	local raised = grown(t, base, offset)
	local raisedGo = t.maybe(fitBox(t, "Go", 240, 52, "fit", raised), "TextLabel")
	if raisedGo then
		t.near("under the +14 theme a fitting label paints the grown cap", paintedSize(raisedGo), body + offset, 0)
	end
	t.cleanup()
	local raisedBlocked = t.maybe(fitBox(t, SPONSOR, grownBlockedWidth, 52, "fit", raised), "TextLabel")
	if raisedBlocked then
		local band = raisedBlocked:FindFirstChildOfClass("UITextSizeConstraint")
		t.check(
			"the grown caption floor cannot fit the reserved box",
			boundsAt(raisedBlocked, caption + offset, 0).X > grownBlockedWidth
		)
		t.check("the grown impossible box preserves its floor", band ~= nil and band.MinTextSize == caption + offset)
		t.check("the grown impossible box reports its overflow", not raisedBlocked.TextFits, raisedBlocked.TextBounds)
	end
	t.cleanup()
	local plain = t.maybe(fitBox(t, SPONSOR, grownWidth, 52, "fit"), "TextLabel")
	local plainSize = if plain then paintedSize(plain) else 0
	t.cleanup()
	local raisedLong = t.maybe(fitBox(t, SPONSOR, grownWidth, 52, "fit", raised), "TextLabel")
	if raisedLong then
		local painted = paintedSize(raisedLong)
		t.note(
			"Sponsor at the grown width plain and +14",
			{ plain = plainSize, raised = painted, bounds = raisedLong.TextBounds }
		)
		t.check("the +14 theme grows the painted size above the plain one", painted > plainSize, { plainSize, painted })
		t.check(
			"the +14 theme steps down below its grown cap when the box cannot hold it",
			painted < body + offset,
			painted
		)
		t.check(
			"the grown painted text still fits its reserved box",
			raisedLong.TextFits and fitsAt(raisedLong, painted),
			raisedLong.TextBounds
		)
	end
end)

add("uicorner-per-corner-probe", {}, function(t)
	local corner = Instance.new("UICorner")
	local found: { [string]: string | boolean } = {}
	for _, name in
		{
			"CornerRadius",
			"TopLeftRadius",
			"TopRightRadius",
			"BottomLeftRadius",
			"BottomRightRadius",
			"TopLeft",
			"TopRight",
			"BottomLeft",
			"BottomRight",
		}
	do
		local ok, value = pcall(function()
			return ((corner :: unknown) :: { [string]: unknown })[name]
		end)
		found[name] = if ok then tostring(value) else false
	end
	corner:Destroy()
	t.note("UICorner properties", found)
	local perCorner = found.TopLeftRadius ~= false or found.TopLeft ~= false
	t.note("per-corner radii available", perCorner)
	t.check("the UICorner property probe ran and CornerRadius exists", found.CornerRadius ~= false, found)
end)

local _ = interactive
local _ = selectedName
local _ = overlap

return cases
