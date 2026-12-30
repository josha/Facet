--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local Segments = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_navigation_segments)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type StringListCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<{ string }>>({}))
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type ProgressViewProps = typeof(require("@repo/tools/typecheck/aliases").ProgressViewProps)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Use = Segments.Use

local tagged = Segments.tagged
local cases: { Case } = {}

local add = Kit.add(cases)

local function themed(t: LiveTest, name: string): LiveTheme?
	for _, entry in t.themes do
		if entry.name == name then
			return entry.package
		end
	end
	return nil
end

add("tab-reorder-keeps-page-geometry", {}, function(t)
	local order: StringListCell
	local builds = 0
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		order = Compose.cell({ "home", "feed", "me" })
		return UI.TabView "TabsFixture" {
			selection = Compose.cell("home"),
			style = "sidebarAdaptable" :: "sidebarAdaptable",
			placement = "bottomBar" :: "bottomBar",
			customization = function(use: Use): { order: { string }?, hidden: { string }? }
				return { order = use(order) }
			end,
			tabs = {
				{
					id = "home",
					label = "Home",
					content = function(): Instance
						builds += 1
						return UI.VStack "HomeBody" {
							width = "fill" :: "fill",
							UI.Button "First" { label = "First" },
							UI.Button "Second" { label = "Second" },
						}
					end,
				} :: Tab,
				{
					id = "feed",
					label = "Feed",
					content = function(): Instance
						return UI.Text { text = "Feed" }
					end,
				} :: Tab,
				{
					id = "me",
					label = "Me",
					content = function(): Instance
						return UI.Text { text = "Me" }
					end,
				} :: Tab,
			},
		}
	end, { size = Vector2.new(390, 700), frames = 15 })
	local strip = t.as(t.get(stage, "TabsFixture", "Frame"):FindFirstChild("Strip", true), "Frame")
	local body = t.get(stage, "HomeBody", "Frame")
	local content = t.get(stage, "Content", "Frame")
	local buttons = {
		home = assert(strip:FindFirstChild("home")),
		feed = assert(strip:FindFirstChild("feed")),
		me = assert(strip:FindFirstChild("me")),
	}
	local function snapshot(): { [string]: LiveRect }
		local out: { [string]: LiveRect } = {}
		for _, node in body:GetDescendants() do
			if node:IsA("GuiObject") then
				out[node:GetFullName()] = t.rect(node)
			end
		end
		out.content = t.rect(content)
		out.body = t.rect(body)
		return out
	end
	local before = snapshot()
	local xs = {
		home = t.as(buttons.home, "TextButton").AbsolutePosition.X,
		me = t.as(buttons.me, "TextButton").AbsolutePosition.X,
	}
	order:set({ "me", "feed", "home" })
	t.settle(10)
	t.check(
		"the strip keeps the same tab buttons",
		strip:FindFirstChild("home") == buttons.home and strip:FindFirstChild("me") == buttons.me
	)
	t.check(
		"the reordered strip puts Me first",
		t.as(buttons.me, "TextButton").AbsolutePosition.X < t.as(buttons.feed, "TextButton").AbsolutePosition.X
			and t.as(buttons.feed, "TextButton").AbsolutePosition.X
				< t.as(buttons.home, "TextButton").AbsolutePosition.X,
		{
			t.as(buttons.me, "TextButton").AbsolutePosition.X,
			t.as(buttons.feed, "TextButton").AbsolutePosition.X,
			t.as(buttons.home, "TextButton").AbsolutePosition.X,
		}
	)
	t.near("Me takes the leading slot", t.as(buttons.me, "TextButton").AbsolutePosition.X, xs.home, 0.5)
	t.near("Home takes the trailing slot", t.as(buttons.home, "TextButton").AbsolutePosition.X, xs.me, 0.5)
	t.check("the page was built once", builds == 1, builds)
	local after = snapshot()
	local moved = {}
	for key, rect in before do
		local now = after[key]
		if
			not now
			or math.abs(now.x - rect.x) > 0.5
			or math.abs(now.y - rect.y) > 0.5
			or math.abs(now.w - rect.w) > 0.5
			or math.abs(now.h - rect.h) > 0.5
		then
			table.insert(moved, key)
		end
	end
	t.check("no page geometry changes outside the strip", #moved == 0, moved)
	t.inside("the strip stays inside the TabView", strip, t.get(stage, "Tabs", "ScrollingFrame"), 0.5)
end)

add("tab-content-stretches-page", {}, function(t)
	for _, size in { Vector2.new(390, 844), Vector2.new(1280, 720) } do
		local where = `{size.X}x{size.Y}`
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			return UI.TabView "TabsFixture" {
				selection = Compose.cell("home"),
				style = "sidebarAdaptable" :: "sidebarAdaptable",
				tabs = {
					{
						id = "home",
						label = "Home",
						content = function(): Instance
							return UI.HStack "HomeBody" {
								UI.Text { text = "a considerably wider body than a phone offers" },
								UI.Text { text = "and a second one after it, for good measure" },
							}
						end,
					} :: Tab,
					{
						id = "feed",
						label = "Feed",
						content = function(): Instance
							return UI.Text { text = "Feed" }
						end,
					} :: Tab,
				},
			}
		end, { size = size, frames = 15 })
		local root = t.get(stage, "TabsFixture", "Frame")
		local content = t.maybe(root:FindFirstChild("Content"), "Frame")
		local layer = content and content:FindFirstChild("home")
		t.check(where .. " the page layer mounts", layer ~= nil)
		if content and layer then
			local c, l = t.rect(content), t.rect(t.as(layer, "Frame"))
			t.near(where .. " the page layer is as wide as the content region", l.w, c.w, 0.5)
			t.near(where .. " the page layer is as tall as the content region", l.h, c.h, 0.5)
			t.near(where .. " the page layer starts at the region", l.x, c.x, 0.5)
			t.inside(where .. " the content region stays inside the TabView", content, root, 0.5)
			t.check(where .. " the region clips a wider page", content.ClipsDescendants == true)
			local body = t.get(layer, "HomeBody", "Frame")
			local seen = t.clipped(body)
			t.check(
				where .. " the visible part of the page stays inside the region",
				seen ~= nil and seen.x >= c.x - 0.5 and seen.r <= c.r + 0.5,
				seen
			)
			local strip = t.maybe(root:FindFirstChild("Tabs", true), "ScrollingFrame")
			t.check(
				where .. " the page does not cover the strip",
				strip ~= nil
					and (
						strip.AbsolutePosition.Y >= c.b - 0.5
						or strip.AbsolutePosition.X + strip.AbsoluteSize.X <= c.x + 0.5
						or strip.AbsolutePosition.Y + strip.AbsoluteSize.Y <= c.y + 0.5
					),
				{ t.rect(assert(strip)), c }
			)
		end
		t.cleanup()
	end
end)

add("progress-track-centring", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.VStack "Column" {
			width = "fill" :: "fill",
			gap = 16,
			UI.ProgressView "Down" { label = "Download", value = Compose.cell(0.35), showValue = true },
			UI.Text "Cap" { text = "Save changes", AutomaticSize = Enum.AutomaticSize.XY },
		}
	end, { size = Vector2.new(400, 400), frames = 12 })
	local root = t.get(stage, "Down", "Frame")
	local track = tagged(root, "facet-track")[1]
	local header = t.find(root, "Header")
	local value = t.maybe(t.find(root, "Value"), "TextLabel")
	t.check("the bar has a track and a header", track ~= nil and header ~= nil and value ~= nil)
	if track and header and value then
		local r, tr = t.rect(root), t.rect(t.as(track, "Frame"))
		t.near("the track starts at the row's leading edge", tr.x, r.x, 0.5)
		t.near("the track ends at the row's trailing edge", tr.r, r.r, 0.5)
		t.check("the track lies on whole pixels", tr.y % 1 == 0 and tr.h % 1 == 0, { tr.y, tr.h })
		local title: TextLabel?
		for _, node in header:GetChildren() do
			if node:IsA("TextLabel") and node ~= value then
				title = node
			end
		end
		if title then
			local a, b = t.rect(title), t.rect(value)
			t.near("the value centres on the label's midline", b.y + b.h / 2, a.y + a.h / 2, 0.5)
		end
	end
	local cap = t.get(stage, "Cap", "TextLabel")
	local box = t.rect(cap)
	local bounds = cap.TextBounds
	t.check("the label title has glyphs", bounds.X > 0)
	local lead = if cap:GetStyled("TextXAlignment") == Enum.TextXAlignment.Center then (box.w - bounds.X) / 2 else 0
	t.near("the title's glyphs are centred in its own box", lead, (box.w - bounds.X) / 2, 0.5)
end)

add("progress-track-beside-trailing-copy", {}, function(t)
	local package = themed(t, "fantasy_ornate") or t.themes[1].package
	for _, width in { 280, 200 } do
		for
			_,
			spec: {
			key: string,
			value: number?,
			segments: number?,
			showValue: boolean?,
			endLabel: string,
			label: string?,
		}
		in
			{
				{ key = "segmented", value = 0.4, segments = 5, showValue = true, endLabel = "2 of 5" },
				{ key = "ordinary", value = 0.4, showValue = true, endLabel = "Waiting for the next checkpoint" },
				{ key = "busy", endLabel = "Waiting for the next checkpoint" },
				{
					key = "labelled",
					label = "Loading",
					value = 0.4,
					showValue = true,
					endLabel = "Waiting for the next checkpoint",
				},
			} :: {
				{
					key: string,
					value: number?,
					segments: number?,
					showValue: boolean?,
					endLabel: string,
					label: string?,
				}
			}
		do
			if spec.key == "labelled" and width < 280 then
				continue
			end
			local where = `{width} {spec.key}`
			local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
				local props: ProgressViewProps = {
					value = if spec.value ~= nil then Compose.cell(spec.value) else nil,
					label = spec.label,
					segments = spec.segments,
					showValue = spec.showValue,
					endLabel = spec.endLabel,
				}
				return UI.VStack "Column" { width = "fill" :: "fill", UI.ProgressView "Progress"(props) }
			end, { size = Vector2.new(width, 500), theme = package, frames = 12 })
			local root = assert(t.find(stage, "Progress"))
			local track = tagged(root, "facet-track")[1]
			local fill = t.maybe(t.find(root, "Fill1"), "Frame")
			local ending = t.maybe(t.find(root, "EndLabel"), "TextLabel")
			t.check(
				where .. " the track is visible and at least 4 px wide",
				track ~= nil and t.visible(track) and t.as(track, "Frame").AbsoluteSize.X >= 4,
				track and t.as(track, "Frame").AbsoluteSize
			)
			local samples = if spec.value == nil then 10 else 1
			local blank = {}
			for sample = 1, samples do
				local seen = fill and t.clipped(fill)
				if seen == nil or seen.w <= 0 then
					table.insert(blank, sample)
				end
				if samples > 1 then
					t.settle(8)
				end
			end
			t.check(where .. " the fill shows inside the track at every sample", #blank == 0, blank)
			t.check(
				where .. " the end copy shows its words",
				ending ~= nil and ending.ContentText == spec.endLabel,
				ending and ending.ContentText
			)
			if ending then
				t.inside(where .. " the end copy stays on screen", ending, stage, 0.5)
				t.check(
					where .. " the end copy is not clipped",
					t.fits(ending) or ending:GetStyled("TextTruncate") ~= Enum.TextTruncate.None,
					{ ending.TextBounds, ending.AbsoluteSize }
				)
			end
			if spec.segments then
				local first = t.maybe(t.find(root, "Fill1"), "Frame")
				t.check(
					where .. " the first segment has width",
					first ~= nil and first.AbsoluteSize.X > 0,
					first and first.AbsoluteSize
				)
			end
			t.cleanup()
		end
	end
end)

return { cases = cases }
