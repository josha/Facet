--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

local noSelection: { [string]: boolean } = {}

local function cell(Host: RobloxHost, name: string, size: UDim2)
	return Host.Frame(name)({ Size = size, BackgroundTransparency = 0.5 })
end

add("play-probe-swipes-inactive-scroller-above-backdrop", {}, function(t)
	local loadProbe: (ModuleScript) -> typeof(require("@repo/tools/play/engine/probe")) = require
	local probe = loadProbe(
		game:GetService("ReplicatedStorage")
			:WaitForChild("FacetPlayProbe")
			:WaitForChild("tools")
			:WaitForChild("play")
			:WaitForChild("engine")
			:WaitForChild("probe") :: ModuleScript
	)
	t.device({ device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait })
	local activated = 0
	local stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
		return Host.Frame "ScrollProbeFixture" {
			Size = UDim2.fromOffset(300, 220),
			Host.Frame { Size = UDim2.fromScale(1, 1), Active = true, ZIndex = 1 },
			Host.ScrollingFrame "InactiveScroll" {
				Size = UDim2.fromScale(1, 1),
				CanvasSize = UDim2.fromOffset(0, 900),
				ScrollingDirection = Enum.ScrollingDirection.Y,
				Active = false,
				ScrollingEnabled = true,
				ZIndex = 2,
				Host.TextButton {
					Text = "Probe last scroll action",
					Size = UDim2.fromOffset(220, 44),
					Position = UDim2.fromOffset(20, 800),
					ZIndex = 3,
					Activated = function()
						activated += 1
					end,
				},
			},
		}
	end, { size = Vector2.new(320, 260) })
	t.settle(10)
	local http = game:GetService("HttpService")
	local query = { exact = "Probe last scroll action", role = "button" }
	local revealed = http:JSONDecode(probe.call(http:JSONEncode({ command = "reveal", query = query, mode = "touch" })))
	t.check("touch reveals the action above the backdrop", revealed.ok and revealed.value.revealed, revealed)
	local list = t.get(stage, "InactiveScroll", "ScrollingFrame")
	t.check("native scrolling moved without changing Active", list.CanvasPosition.Y > 0 and list.Active == false)
	local tapped = http:JSONDecode(probe.call(http:JSONEncode({ command = "tap", query = query })))
	t.check("the revealed action receives native input", tapped.ok and activated == 1, tapped)
end)

add("scroll-view-canvas-covers-rows-and-gaps", {}, function(t: LiveTest)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return UI.ScrollView "List" {
			gap = 10,
			Size = UDim2.fromOffset(300, 100),
			cell(Host, "A", UDim2.fromOffset(300, 40)),
			cell(Host, "B", UDim2.fromOffset(300, 40)),
			cell(Host, "C", UDim2.fromOffset(300, 40)),
		}
	end, { size = Vector2.new(400, 400) })
	t.settle(10)
	local list = t.get(stage, "List", "ScrollingFrame")
	local a, c = t.get(list, "A", "Frame"), t.get(list, "C", "Frame")
	local padding = list:FindFirstChildWhichIsA("UIPadding")
	local vertical = if padding
		then padding:GetStyled("PaddingTop").Offset + padding:GetStyled("PaddingBottom").Offset
		else 0
	t.near("the canvas holds three rows and two gaps", list.AbsoluteCanvasSize.Y, 140 + vertical, 1)
	t.near("rows advance by their height plus the gap", c.AbsolutePosition.Y - a.AbsolutePosition.Y, 100, 1)
	t.check("the overflowing list scrolls", list.AbsoluteCanvasSize.Y > list.AbsoluteWindowSize.Y)
end)

add("horizontal-scroll-view-steps-along-x", {}, function(t: LiveTest)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local cells: { Instance } = {}
		for index = 1, 5 do
			table.insert(cells, cell(Host, "Cell" .. index, UDim2.new(0, 60, 1, 0)))
		end
		return UI.ScrollView "Rail" {
			axis = "x" :: "x",
			gap = 10,
			Size = UDim2.fromOffset(200, 120),
			table.unpack(cells),
		}
	end, { size = Vector2.new(400, 400) })
	t.settle(10)
	local rail = t.get(stage, "Rail", "ScrollingFrame")
	local first, second = t.get(rail, "Cell1", "Frame"), t.get(rail, "Cell2", "Frame")
	local padding = rail:FindFirstChildWhichIsA("UIPadding")
	local horizontal = if padding
		then padding:GetStyled("PaddingLeft").Offset + padding:GetStyled("PaddingRight").Offset
		else 0
	t.near("cells advance along x by width plus gap", second.AbsolutePosition.X - first.AbsolutePosition.X, 70, 1)
	t.near("the canvas extent is horizontal", rail.AbsoluteCanvasSize.X, 340 + horizontal, 1)
	t.near("a full-height cell fills the window height", first.AbsoluteSize.Y, rail.AbsoluteWindowSize.Y, 1)
	t.check("the rail scrolls sideways, not down", rail.AbsoluteCanvasSize.Y <= rail.AbsoluteWindowSize.Y + 1, {
		canvas = rail.AbsoluteCanvasSize,
		window = rail.AbsoluteWindowSize,
	})
end)

add("fill-stack-preserves-overflow-and-recovers", {}, function(t: LiveTest)
	for _, theme in t.themes do
		local C = t.Facet.Compose
		local size = C.cell(Vector2.new(390, 600))
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return UI.ScrollView "Viewport" {
				UI.VStack "Page" {
					width = "fill" :: "fill",
					height = "fill" :: "fill",
					gap = 0,
					UI.fill(),
					Host.Frame { Name = "Header", Size = UDim2.new(1, 0, 0, 500) },
					UI.VStack "Pane" {
						width = "fill" :: "fill",
						height = "fill" :: "fill",
						UI.fill(),
						Host.UISizeConstraint { MinSize = Vector2.new(0, 320) },
						UI.Button { Name = "Last", label = "Last item" },
					},
				},
			}
		end, { theme = theme.package, size = size })
		local viewport, page, pane =
			t.get(stage, "Viewport", "ScrollingFrame"),
			t.get(stage, "Page", "GuiBase2d"),
			t.get(stage, "Pane", "GuiBase2d")
		for _, height in { 600, 1000, 400, 600 } do
			size:set(Vector2.new(390, height))
			t.settle(30)
			local label = theme.name .. " height " .. height
			t.check(label .. " pane minimum", pane.AbsoluteSize.Y >= 320)
			t.check(label .. " page covers content", page.AbsoluteSize.Y >= 820)
			t.check(label .. " canvas covers page", viewport.AbsoluteCanvasSize.Y >= page.AbsoluteSize.Y - 1)
			local before = page.AbsoluteSize.Y
			t.settle(30)
			t.near(label .. " size settles", page.AbsoluteSize.Y, before)
			viewport.CanvasPosition = Vector2.new(0, 10000)
			t.settle()
			t.check(
				label .. " pane bottom reachable",
				pane.AbsolutePosition.Y + pane.AbsoluteSize.Y
					<= viewport.AbsolutePosition.Y + viewport.AbsoluteWindowSize.Y + 1
			)
		end
	end
end)

add("sheet-content-clears-theme-frame", {}, function(t: LiveTest)
	for _, theme in t.themes do
		if theme.name ~= "Neutral" and theme.name ~= "fantasy_parchment" and theme.name ~= "fantasy_ornate" then
			continue
		end
		for _, placement in { "bottom", "side" } do
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, C: ComposeModule)
				return UI.Sheet {
					title = "Search & options with a title that wraps",
					placement = placement :: "side" | "bottom",
					isPresented = C.cell(true),
					detent = C.cell("large"),
					detents = { "large" :: "large" },
					contentInset = "none" :: "none",
					content = function(): Instance
						return Host.Frame { Size = UDim2.new(1, 0, 0, 1000) }
					end,
					actions = { { id = "Done", label = "Done", onActivate = function() end } },
				}
			end, { theme = theme.package, size = Vector2.new(390, 640) })
			t.settle(20)
			local panel = t.get(assert(stage.Parent), "SheetPanel", "Frame")
			local title = t.maybe(t.find(panel, "Title"), "TextLabel")
			if t.visible(assert(title)) then
				assert(title).TextSize = 32
				t.settle(12)
				t.inside(
					theme.name .. placement .. " enlarged title",
					assert(title),
					t.as(assert(title).Parent, "Frame")
				)
			else
				local caption = t.get(panel, "PlaqueCaption", "TextLabel")
				t.check(
					theme.name .. placement .. " skin paints the title",
					t.visible(caption) and caption.Text == assert(title).Text
				)
				t.check(theme.name .. placement .. " skin title fits", t.fits(caption))
				t.inside(theme.name .. placement .. " skin title stays on screen", caption, stage)
			end
			local chrome = theme.package.chrome
			local skin = chrome and chrome.panel
			local carve: { left: number?, right: number? } = if skin then skin.contentInsets or {} else {}
			for _, name in { "Header", "SheetContent", "Actions" } do
				local node = t.get(panel, name, "GuiObject")
				local label = theme.name .. " " .. placement .. " " .. name
				t.check(
					label .. " clears left art and spacing",
					node.AbsolutePosition.X - panel.AbsolutePosition.X >= (carve.left or 0) + 16 - 1
				)
				t.check(
					label .. " clears right art and spacing",
					node.AbsolutePosition.X + node.AbsoluteSize.X
						<= panel.AbsolutePosition.X + panel.AbsoluteSize.X - (carve.right or 0) - 16 + 1
				)
				t.inside(label .. " stays in panel", node, panel)
			end
		end
	end
end)

return { cases = cases, noSelection = noSelection }
