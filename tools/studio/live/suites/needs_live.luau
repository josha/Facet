--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local Hud = require(game:GetService("ReplicatedStorage").FacetLive.parts.needs_live_hud)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type LapTableColumn = typeof(require("@repo/tools/typecheck/aliases").LapTableColumn)
type RowActionsShape = typeof(require("@repo/tools/typecheck/aliases").RowActionsShape)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type LapsCell = typeof(require("@repo/src/vendor/compose/src/core").cell({ { id = "", name = "", laps = 0 } }))
type StepsBuild = typeof(require("@repo/tools/typecheck/live").ScenarioBuilds.callout)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = Kit.joined({ Hud.cases })

local add = Kit.add(cases)

type Lap = { id: string, name: string, laps: number }
type ShapeOptions = { editing: boolean?, narrow: boolean?, scrolls: boolean?, reorderable: boolean?, actions: boolean? }

add("circular-value-inside-gauge", {}, function(t)
	local stage = t.mount(function(UI: FacetControls)
		return UI.ProgressView "Ring" {
			value = 0.75,
			presentation = "circular" :: "circular",
			diameter = 120,
			showValue = true,
		}
	end, { size = Vector2.new(300, 300) })
	local value, gauge = t.maybe(t.find(stage, "Value"), "TextLabel"), t.maybe(t.find(stage, "Gauge"), "Frame")
	if not (value and gauge) then
		t.check("circular value mounted", false)
		return
	end
	local v, g = t.rect(value), t.rect(gauge)
	t.note("value text", value.Text)
	t.check("value text is at most 72px wide", value.TextBounds.X <= 72, value.TextBounds)
	t.check("value is centred on its anchor", value.AnchorPoint == Vector2.new(0.5, 0.5), value.AnchorPoint)
	t.check(
		"value inside the gauge width",
		v.x >= g.x - 0.5 and v.r <= g.r + 0.5,
		{ value = { v.x, v.r }, gauge = { g.x, g.r } }
	)
end)

add("large-text-gauge-value-below-ring", {}, function(t)
	t.note("preferred text size", t.environment.preferredTextSize)
	local stage = t.mount(function(UI: FacetControls)
		return UI.ProgressView "Ring" {
			value = 1,
			presentation = "circular" :: "circular",
			diameter = 80,
			showValue = true,
			format = function()
				return "10000 / 10000"
			end,
		}
	end, { size = Vector2.new(400, 300) })
	local value, gauge = t.maybe(t.find(stage, "Value"), "TextLabel"), t.maybe(t.find(stage, "Gauge"), "Frame")
	local indicator = t.maybe(t.find(stage, "Indicator"), "Frame")
	if not (value and gauge and indicator) then
		t.check("gauge mounted", false)
		return
	end
	local v, g, ring = t.rect(value), t.rect(gauge), t.rect(indicator)
	t.check("value is visible", t.visible(value))
	t.check("value text fits", t.fits(value), { bounds = value.TextBounds, size = value.AbsoluteSize })
	t.check("value is wider than the ring", value.TextBounds.X > 80, value.TextBounds)
	t.check(
		"gauge is at least as wide as the value",
		g.w >= value.TextBounds.X - 0.5,
		{ gauge = g.w, text = value.TextBounds.X }
	)
	t.check("value shows below the ring", v.y >= ring.b - 0.5, { value = v.y, ring = ring.b })
end)

local function columnsMatch(t: LiveTest, where: string, grid: Instance, ids: { string })
	local header = t.find(grid, "Header")
	if not header then
		t.check(where .. " header mounted", false)
		return
	end
	local rows = 0
	for _, row in grid:GetDescendants() do
		if row.Name == "Row" and row:IsA("GuiObject") and t.visible(row) then
			rows += 1
			for _, id in ids do
				local head, cell =
					t.maybe(header:FindFirstChild(id), "Frame"), t.maybe(row:FindFirstChild(id, true), "Frame")
				if head and cell and t.visible(head) and t.visible(cell) then
					local h, c = t.rect(head), t.rect(cell)
					t.check(
						`{where} row {rows} {id} x matches the header`,
						math.abs(h.x - c.x) <= 0.5,
						{ header = h.x, cell = c.x }
					)
					t.check(
						`{where} row {rows} {id} width matches the header`,
						math.abs(h.w - c.w) <= 0.5,
						{ header = h.w, cell = c.w }
					)
				end
			end
		end
	end
	t.check(where .. " rows compared", rows > 0, rows)
end

local LAPS = {
	{ id = "1", name = "Ari Foyer", laps = 12 },
	{
		id = "2",
		name = "A driver with a very long name that has to wrap across more than one line in the cell",
		laps = 9,
	},
	{ id = "3", name = "Rally", laps = 4 },
}

add("table-columns-follow-the-header", {}, function(t)
	local shapes: { { name: string, options: ShapeOptions } } = {
		{ name = "viewport", options = {} },
		{ name = "content", options = { scrolls = false } },
		{ name = "reorderable", options = { reorderable = true, editing = true, actions = true } },
		{ name = "collapsed", options = { narrow = true } },
	}
	for _, theme in t.themes do
		for _, shape in shapes do
			local editing: BooleanCell
			local rows: LapsCell
			local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
				editing = Compose.cell(shape.options.editing == true)
				rows = Compose.cell(table.clone(LAPS))
				return UI.Table "Grid" {
					from = rows,
					key = function(item: Lap)
						return item.id
					end,
					columns = ({
						{
							id = "name",
							label = "Name",
							value = function(item: Lap)
								return item.name
							end,
						} :: LapTableColumn?,
						{
							id = "laps",
							label = "Laps",
							width = 64,
							value = function(item: Lap)
								return item.laps
							end,
						} :: LapTableColumn?,
						if shape.options.narrow
							then {
								id = "team",
								label = "Team",
								width = 150,
								priority = 2,
								value = function()
									return "Glade"
								end,
							}
							else nil,
					} :: unknown) :: { LapTableColumn },
					scrolls = shape.options.scrolls,
					reorderable = shape.options.reorderable,
					editing = editing,
					rowActions = if shape.options.actions
						then function(): RowActionsShape
							return {
								trailing = {
									{
										id = "delete",
										label = "Delete",
										role = "destructive" :: "destructive",
										onActivate = function() end,
									},
								},
							}
						end
						else nil,
					Size = UDim2.fromScale(1, if shape.options.scrolls == false then 0 else 1),
				}
			end, {
				theme = theme.package,
				size = if shape.options.narrow then Vector2.new(260, 300) else Vector2.new(520, 320),
				frames = 12,
			})
			local grid = t.get(stage, "Grid", "Frame")
			columnsMatch(t, `{theme.name} {shape.name}`, grid, { "name", "laps", "team" })
			if shape.name == "reorderable" then
				local body = grid:FindFirstChildWhichIsA("ScrollingFrame", true)
				if body then
					body.CanvasPosition = Vector2.new(40, body.CanvasPosition.Y)
					t.settle(6)
					columnsMatch(t, `{theme.name} {shape.name} after a horizontal scroll`, grid, { "name", "laps" })
				end
			end
			if shape.name == "viewport" and theme.name == "Neutral" then
				local grown = table.clone(LAPS)
				grown[1] = { id = "1", name = string.rep("Longer name ", 8), laps = 12 }
				rows:set(grown)
				t.settle(8)
				columnsMatch(t, "Neutral viewport after a row grows", grid, { "name", "laps" })
			end
			t.cleanup()
		end
	end
end)

add("collapsed-column-details-target", {}, function(t)
	local stage = t.mount(function(UI: FacetControls)
		return UI.Table "Grid" {
			from = LAPS,
			key = function(item: Lap)
				return item.id
			end,
			columns = {
				{
					id = "a",
					label = "Alpha",
					width = 150,
					value = function(item: Lap)
						return item.name
					end,
				} :: LapTableColumn,
				{
					id = "b",
					label = "Beta",
					width = 150,
					priority = 2,
					value = function(item: Lap)
						return item.laps
					end,
				} :: LapTableColumn,
				{
					id = "c",
					label = "Gamma",
					width = 150,
					priority = 1,
					value = function()
						return "Glade"
					end,
				} :: LapTableColumn,
			},
			Size = UDim2.fromScale(1, 1),
		}
	end, { size = Vector2.new(240, 320), frames = 12 })
	local found = 0
	for _, node in stage:GetDescendants() do
		if node.Name == "Details" and node:IsA("GuiObject") and t.visible(node) then
			local button = node:FindFirstChildWhichIsA("GuiButton", true) or node
			found += 1
			t.check(`Details {found} meets the 44px touch height`, button.AbsoluteSize.Y >= 43.5, button.AbsoluteSize)
		end
	end
	t.note("touch", t.environment.touch)
	t.check("a collapsed column shows Details", found > 0, found)
end)

add("playlist-resize-grip-touch-target", {}, function(t)
	t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch })
	local api = assert(workspace:WaitForChild("FacetShowcaseAPI"))
	local result = t.invoke(api, "show", "ex02")
	t.settle(20)
	t.check("gallery shows the playlist", result.ok == true, result)
	local gui = (game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):WaitForChild(
		"FacetGallery"
	)
	local header
	for _ = 1, 120 do
		for _, node in gui:GetDescendants() do
			if node.Name == "Header" and node:IsA("GuiObject") and t.visible(node) and node:FindFirstChild("name") then
				header = node
			end
		end
		if header then
			break
		end
		t.settle(1)
	end
	t.settle(6)
	local cell = header and header:FindFirstChild("name")
	local grip = cell and cell:FindFirstChild("Resize", true)
	if not grip then
		t.check("Name column resize grip found", false)
		return
	end
	local g, c = t.rect(t.as(grip, "GuiObject")), t.rect(t.as(cell, "GuiObject"))
	t.note("touch", t.environment.touch)
	t.check("grip is at least 44 wide on touch", g.w >= 43.5, g.w)
	t.check("grip is at least 44 tall on touch", g.h >= 43.5, g.h)
	t.near("grip straddles the header cell right edge", g.x + g.w / 2, c.r, 0.5)
end)

add("gallery-current-tab-fill-at-first-frame", {}, function(t)
	local api = assert(workspace:WaitForChild("FacetShowcaseAPI"))
	local gui = (game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):WaitForChild(
		"FacetGallery"
	)
	local function shallowest(root: Instance, name: string): Instance?
		local queue = { root }
		while #queue > 0 do
			local node = table.remove(queue, 1) :: Instance
			for _, child in node:GetChildren() do
				if child.Name == name then
					return child
				end
				table.insert(queue, child)
			end
		end
		return nil
	end
	local function check(where: string)
		local categories
		for _, node in gui:GetDescendants() do
			if node.Name == "Categories" and node:FindFirstAncestor("all-controls") and t.visible(node) then
				categories = node
				break
			end
		end
		local tabs = categories and shallowest(categories, "Tabs")
		local tab = tabs and tabs:FindFirstChild("inputs", true)
		if not tab then
			t.check(where .. " all-controls Inputs category tab visible", false)
			return
		end
		t.check(where .. " tab is tagged current", tab:HasTag("facet-tab-current"), tab:GetTags())
		t.check(where .. " tab is tagged filled", tab:HasTag("facet-tab-filled"), tab:GetTags())
		t.check(
			where .. " tab has a non-empty size",
			(tab :: GuiObject).AbsoluteSize.X > 0 and (tab :: GuiObject).AbsoluteSize.Y > 0,
			(tab :: GuiObject).AbsoluteSize
		)
		local transparency = tab:GetStyled("BackgroundTransparency")
		t.check(where .. " tab shows its fill", transparency < 1, transparency)
		t.note(where .. " fill", tab:GetStyled("BackgroundColor3"))
	end
	t.invoke(api, "show", "all-controls")
	t.settle(10)
	check("first")
	t.invoke(api, "show", "collections")
	t.settle(10)
	t.invoke(api, "show", "all-controls")
	t.settle(10)
	check("after a round trip")
end)

add("coach-mark-clear-of-share-and-reset-floor", {}, function(t)
	local built: StepsBuild
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		built = t.scenario("callout").build(t.context(UI, Host, Compose, env))
		return built.screen()
	end, { frames = 12 })
	local share = t.maybe(t.find(stage, "Share"), "TextButton")
	if not share then
		t.check("Share mounted", false)
		return
	end
	local page = share:FindFirstAncestorWhichIsA("ScrollingFrame")
	if page then
		page.CanvasPosition = Vector2.new(0, math.max(0, share.AbsolutePosition.Y - page.AbsolutePosition.Y - 40))
		t.settle(4)
	end
	game:GetService("GuiService").SelectedObject = t.as(share, "TextButton")
	local function plates(where: string)
		local s = t.rect(share)
		local count = 0
		for _, node in t.as(stage.Parent, "ScreenGui"):GetDescendants() do
			if node.Name == "CalloutPanel" and node:IsA("GuiObject") and t.visible(node) then
				count += 1
				local p = t.rect(node)
				local w = math.min(p.r, s.r) - math.max(p.x, s.x)
				local h = math.min(p.b, s.b) - math.max(p.y, s.y)
				t.check(
					`{where} plate {count} does not cover Share`,
					not (w > 0.5 and h > 0.5),
					{ plate = p, share = s }
				)
			end
		end
		t.note(where .. " plates", count)
	end
	built.steps.show()
	t.settle(10)
	plates("after show")
	built.steps.use()
	t.settle(10)
	plates("after use")
	built.steps.reset()
	t.settle(10)
	built.steps.show()
	t.settle(10)
	plates("after reset and show")
	local reset = t.maybe(t.find(stage, "Reset"), "TextButton")
	t.check("Reset meets the 44px floor", reset ~= nil and reset.AbsoluteSize.Y >= 43.5, reset and reset.AbsoluteSize)
	game:GetService("GuiService").SelectedObject = nil
end)

return cases
